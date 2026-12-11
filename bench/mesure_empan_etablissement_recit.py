#!/usr/bin/env python3
"""Mesure P2-540 : combien de mots du récit l'empan `etablissement` absorbe-t-il
derrière un type d'établissement ou un sigle, sur des phrases **sans nom
d'établissement ni donnée personnelle** ?

Pourquoi. Le tableau de P2-533 montre que « type seul dans une phrase » et
« sigle dans une phrase » posent un jeton d'établissement (« Retour au foyer
après la sortie », « Le SAMSAH et le SSIAD se coordonnent chaque semaine »).
Il compte les mots masqués, pas ce que l'empan avale : quand l'empan dépasse
le type, des mots du récit disparaissent du texte envoyé au LLM, qui perd du
sens. Ce script chiffre cette absorption, par type et par sigle.

Définitions. Pour une phrase, les « mots absorbés » sont les mots recouverts
par un empan `etablissement` **en dehors** du type ou du sigle lui-même
(ponctuation de bord retirée, comme P2-533). La phrase est « touchée » si au
moins un mot est absorbé ; elle a « un jeton » si un empan `etablissement`
existe, même limité au type. Aucune phrase ne contient de nom propre : tout
mot absorbé est donc du récit.

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »). Ce que reçoit le LLM est le texte masqué de `Ecluse.redact`.
Aucune correction : une absorption n'est pas ici jugée, elle est comptée.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_empan_etablissement_recit.sh [graine]
"""

import argparse
import json
import random
import sys
from collections import defaultdict

import mesure_surmasquage_temoins as m

# (mot, genre) : « m » ou « f ». Les sigles prennent l'article « le ».
TYPES = [("foyer", "m"), ("résidence", "f"), ("clinique", "f"),
         ("hôpital", "m"), ("maison", "f"), ("crèche", "f"),
         ("polyclinique", "f"), ("pharmacie", "f"), ("centre", "m")]
SIGLES = ["EHPAD", "MAS", "ESAT", "FAM", "SAMSAH", "SSIAD", "CHU", "IME",
          "SESSAD", "CCAS", "MDPH", "ARS"]
# Gabarits de récit, sans aucun nom : {Le}/{le} article, {au} « au / à la »,
# {du} « du / de la », {T} le type ou le sigle.
GABARITS = [
    "Retour {au} {T} après la sortie.",
    "{Le} {T} est fermé pendant les travaux.",
    "{Le} {T} ouvre à 8 h le lundi.",
    "Passage {au} {T} puis retour à la maison.",
    "Réunion {au} {T} jeudi matin.",
    "{Le} {T} et le service se coordonnent chaque semaine.",
    "Sortie {du} {T} prévue après le repas.",
    "Visite {au} {T} avec la famille demain.",
    "{Le} {T} accueille douze personnes.",
    "Transfert vers {le} {T} samedi.",
    "{Le} {T} organise une fête en décembre.",
    "Le courrier {du} {T} arrive le matin.",
]


def articles(genre):
    if genre == "f":
        return {"Le": "La", "le": "la", "au": "à la", "du": "de la"}
    return {"Le": "Le", "le": "le", "au": "au", "du": "du"}


def temoins(seed, par_type=8):
    """`par_type` gabarits tirés (graine) pour chaque type et chaque sigle."""
    rng = random.Random(seed)
    sortie = []
    for categorie, liste in (("type", TYPES),
                             ("sigle", [(s, "m") for s in SIGLES])):
        for mot, genre in liste:
            for g in rng.sample(GABARITS, par_type):
                texte = g.format(T=mot, **articles(genre))
                sortie.append({"id": f"{categorie}-{len(sortie):04d}",
                               "categorie": categorie, "mot": mot,
                               "gabarit": g, "text": texte})
    return sortie


def mots_absorbes(texte, mot, spans):
    """(a_un_jeton, nombre de mots du récit couverts par un empan
    etablissement, mots eux-mêmes). Le type ou le sigle (sa première
    occurrence) n'est pas du récit."""
    emp = [(e[1], e[2]) for e in spans if e[0] == "etablissement"]
    i = texte.index(mot)
    type_mot = (i, i + len(mot))
    pris = [w for w in m.mots_du_texte(texte)
            if m.recouvre(w, emp) and not (type_mot[0] <= w[0]
                                           and w[1] <= type_mot[1])]
    return bool(emp), len(pris), [texte[a:b] for a, b in pris]


def agrege(corpus, spans):
    par_mot = defaultdict(lambda: defaultdict(int))
    exemples = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        jeton, n, mots = mots_absorbes(t["text"], t["mot"],
                                       spans[t["id"]]["defaut"])
        for cle in ((t["categorie"], t["mot"]), (t["categorie"], "*"),
                    ("tous", "*")):
            a = par_mot[cle]
            a["phrases"] += 1
            a["jeton"] += 1 if jeton else 0
            a["touchees"] += 1 if n else 0
            a["absorbes"] += n
        if n:
            exemples[t["categorie"]][" ".join(mots)] += 1
    return par_mot, exemples


def tableau(par_mot, corpus):
    out = ["| Catégorie | Type ou sigle | phrases | avec jeton | "
           "touchées (mots du récit absorbés) | part touchée (IC95) | "
           "mots absorbés | moyenne par phrase | moyenne par phrase touchée |",
           "|---|---|---:|---:|---:|---|---:|---:|---:|"]
    ordre = []
    for t in corpus:
        c = (t["categorie"], t["mot"])
        if c not in ordre:
            ordre.append(c)
    lignes = ordre + [("type", "*"), ("sigle", "*"), ("tous", "*")]
    for cle in lignes:
        a = par_mot[cle]
        if not a["phrases"]:
            continue
        lo, hi = m.wilson(a["touchees"], a["phrases"])
        mt = a["absorbes"] / a["touchees"] if a["touchees"] else 0.0
        nom = "**ensemble**" if cle[1] == "*" else cle[1]
        cat = cle[0] if cle[0] != "tous" else "tous"
        out.append(
            f"| {cat} | {nom} | {a['phrases']} | {a['jeton']} | "
            f"{a['touchees']} | {100 * a['touchees'] / a['phrases']:.1f} % "
            f"({lo:.1f} à {hi:.1f}) | {a['absorbes']} | "
            f"{a['absorbes'] / a['phrases']:.2f} | {mt:.2f} |")
    return "\n".join(out)


def par_gabarit(corpus, spans):
    agg = defaultdict(lambda: [0, 0, 0])
    for t in corpus:
        jeton, n, _ = mots_absorbes(t["text"], t["mot"],
                                    spans[t["id"]]["defaut"])
        a = agg[t["gabarit"]]
        a[0] += 1
        a[1] += 1 if n else 0
        a[2] += n
    out = ["| Gabarit | phrases | touchées | mots absorbés |", "|---|---:|---:|---:|"]
    for g, (p, tch, n) in sorted(agg.items(), key=lambda x: -x[1][2]):
        out.append(f"| {g} | {p} | {tch} | {n} |")
    return "\n".join(out)


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print(f"{len(corpus)} témoins écrits dans {args.out} (graine {args.seed})")


def cmd_score(args):
    corpus = [json.loads(x) for x in open(args.corpus, encoding="utf-8")
              if x.strip()]
    spans = m.charge_spans(args.spans)
    if [t for t in corpus if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    par_mot, exemples = agrege(corpus, spans)
    print("### Chemin `Ecluse.redact` sans option\n")
    print(tableau(par_mot, corpus))
    print("\n### Par gabarit de récit (tous types et sigles)\n")
    print(par_gabarit(corpus, spans))
    print("\n### Mots du récit absorbés les plus fréquents (mots synthétiques)\n")
    for cat in ("type", "sigle"):
        top = sorted(exemples[cat].items(), key=lambda x: -x[1])[:8]
        print(f"- {cat} : " + " ; ".join(f"« {k} » ×{v}" for k, v in top))
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = p.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    a = p.parse_args()
    return {"generer": cmd_generer, "score": cmd_score}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
