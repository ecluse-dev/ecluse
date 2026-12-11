#!/usr/bin/env python3
"""Mesure P2-558 : la règle de #902 (P2-531) par FORME : faux positifs et vrais
noms gagnés.

Pourquoi. #902 masque un à trois mots en tête de ligne suivis d'un séparateur
et d'une date (« Nom Prénom - 12/03/2026 »). P2-548 a attribué à cette seule
règle la baisse de précision du flou (99,3 → 97,5 % sur `nom`, 49,7 → 43,8 %
en capitales) sans dire QUELLES formes la coûtent et lesquelles rapportent.
Ce script classe chaque empan `nom` ajouté par la règle selon sa forme et dit,
par forme, combien sont de vrais noms (recouvrent un nom annoté) et combien
sont des faux positifs (aucun nom annoté dessous).

Méthode. Mêmes textes, deux arbres : le PARENT de la fusion de #902 et la
fusion elle-même (seule différence : la règle). Un empan « ajouté » est un
empan `nom` présent après et absent avant (mêmes bornes). Les empans retirés
sont comptés à part (la règle n'en doit retirer aucun). Formes :
- mots : 1, 2 ou 3 mots (particules comprises) ;
- casse : CAPITALES, Initiales (chaque mot capitalisé, particules libres),
  minuscules, mixte ;
- séparateur : le caractère entre le nom et la date ;
- date : jj/mm/aaaa (séparateurs / . -), aaaa-mm-jj, « jj mois aaaa » ;
- ligne : première ligne du texte ou ligne suivante.
Corpus : les 13 du flou de `etat.sh` (graine 42), le témoin durci élargi de
P2-268 (5 000 documents sans donnée personnelle) et un corpus de VRAIS noms en
tête de ligne fabriqué ici (`generer`, graine 42) : les 14 premiers ne
contiennent aucun nom de ce genre, sans lui « vrais noms gagnés » vaudrait 0
par construction. Chemin mesuré :
`Ecluse.redact` (`bin/run_redact_bench.dart`), ce que reçoit le LLM. Rien
n'est corrigé ; aucun texte n'est imprimé, seulement des effectifs.

Usage : bash bench/mesure_regle_902_par_forme.sh
"""

import argparse
import json
import re
import sys
from collections import defaultdict

SEPARATEURS = "-–—:;,|/"
MOIS = ("janvier|février|fevrier|mars|avril|mai|juin|juillet|août|aout|"
        "septembre|octobre|novembre|décembre|decembre")
DATE_NUM = re.compile(r"\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}")
DATE_ISO = re.compile(r"\d{4}-\d{2}-\d{2}")
DATE_LONGUE = re.compile(r"\d{1,2}(?:er)?[ \t  ]+(?:%s)[ \t  ]+\d{4}" % MOIS)
PARTICULES = {"de", "du", "des", "le", "la", "les", "van", "von", "der",
              "den", "el", "al", "da", "das", "do", "dos", "di", "del",
              "della", "ben", "bin", "bint", "ibn", "ter", "ten", "zu", "af"}
BLANCS = " \t  "


def casse(nom):
    lettres = [c for c in nom if c.isalpha()]
    if lettres and all(c.isupper() for c in lettres):
        return "CAPITALES"
    if lettres and all(c.islower() for c in lettres):
        return "minuscules"
    mots = [w for w in re.split("[%s]+" % BLANCS, nom) if w]
    if all(w[0].isupper() or w.lower() in PARTICULES
           or w[:2].lower() in ("d'", "l'", "d’", "l’") for w in mots):
        return "Initiales"
    return "mixte"


def forme(texte, debut, fin):
    """Forme d'un empan ajouté : (mots, casse, séparateur, date, ligne).
    Le texte après l'empan est « blancs, séparateur, blancs, date »."""
    nom = texte[debut:fin]
    mots = len([w for w in re.split("[%s]+" % BLANCS, nom) if w])
    i = fin
    while i < len(texte) and texte[i] in BLANCS:
        i += 1
    sep = texte[i] if i < len(texte) and texte[i] in SEPARATEURS else "?"
    i += 1
    while i < len(texte) and texte[i] in BLANCS:
        i += 1
    reste = texte[i:]
    if DATE_ISO.match(reste):
        date = "aaaa-mm-jj"
    elif DATE_NUM.match(reste):
        date = "jj/mm/aaaa"
    elif DATE_LONGUE.match(reste):
        date = "jj mois aaaa"
    else:
        date = "autre"
    ligne = "première ligne" if "\n" not in texte[:debut] else "ligne suivante"
    return (min(mots, 3) if mots else 0, casse(nom), sep, date, ligne)


# Noms inventés (aucune personne visée), absents des référentiels : la règle de
# forme est alors la seule raison pour laquelle ils seraient masqués.
NOMS = {
    1: ["Zorglub", "Quenelle", "Tarvenic", "Malorvin", "Brisquet", "Vorlande"],
    2: ["Zorglub Quenelle", "Malorvin Tarvenic", "Brisquet Vorlande",
        "Tarvenic Zorglub", "Quenelle Brisquet", "Vorlande Malorvin"],
    3: ["Jean Malorvin Tarvenic", "Marie Brisquet Vorlande",
        "Zorglub de Quenelle", "Anne Tarvenic Zorglub",
        "Paul Vorlande Quenelle", "Rose Malorvin Brisquet"],
}
DATES = {
    "jj/mm/aaaa": ["12/03/1950", "04.11.1948", "02-02/1949"],
    "aaaa-mm-jj": ["1951-07-02", "1948-11-04", "1950-03-12"],
    "jj mois aaaa": ["1er mars 1952", "12 mars 1950", "4 novembre 1948"],
}


def met_en_casse(nom, casse_voulue):
    if casse_voulue == "CAPITALES":
        return nom.upper()
    if casse_voulue == "minuscules":
        return nom.lower()
    return nom


def generer_noms(seed):
    """Documents « {nom} {séparateur} {date} - 76 ans », avec le nom annoté.
    Grille complète sur (mots, casse, séparateur, date) ; nom et date tirés
    avec la graine ; une ligne de tête sur deux est précédée d'un titre."""
    import random
    rng = random.Random(seed)
    docs = []
    for k in (1, 2, 3):
        for cas in ("CAPITALES", "Initiales", "minuscules"):
            for sep in SEPARATEURS:
                for fmt, dates in DATES.items():
                    nom = met_en_casse(rng.choice(NOMS[k]), cas)
                    date = rng.choice(dates)
                    tete = rng.choice(["", "Liste\n"])
                    texte = "%s%s %s %s - 76 ans" % (tete, nom, sep, date)
                    d = len(tete)
                    docs.append({"id": len(docs), "text": texte,
                                 "entities": [{"type": "nom", "start": d,
                                               "end": d + len(nom)}]})
    return docs


def spans_nom(entites):
    return {(e["start"], e["end"]) for e in entites if e["type"] == "nom"}


def compare(doc, avant, apres):
    """(ajoutés, retirés) pour un document : listes d'empans `nom`."""
    a, b = spans_nom(avant), spans_nom(apres)
    return sorted(b - a), sorted(a - b)


def recouvre(sp, entites_or):
    return any(d < sp[1] and sp[0] < f for d, f in entites_or)


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def analyse(corpus, avant, apres, nom_corpus, agg):
    """Ajoute à `agg` les effectifs par forme. Rend (ajoutés, retirés)."""
    pa = {d["id"]: d["entities"] for d in avant}
    pb = {d["id"]: d["entities"] for d in apres}
    tot_aj = tot_re = 0
    for doc in corpus:
        i = doc["id"]
        ajoutes, retires = compare(doc, pa[i], pb[i])
        tot_re += len(retires)
        gold = [(e["start"], e["end"]) for e in doc["entities"]
                if e["type"] == "nom"]
        for sp in ajoutes:
            tot_aj += 1
            vrai = recouvre(sp, gold)
            f = forme(doc["text"], *sp)
            axes = {"mots": str(f[0]), "casse": f[1], "séparateur": f[2],
                    "date": f[3], "ligne": f[4],
                    "forme complète": "%d mot%s, %s, « %s », %s" % (
                        f[0], "s" if f[0] > 1 else "", f[1], f[2], f[3])}
            for axe, val in axes.items():
                a = agg[(axe, val)]
                a["ajoutes"] += 1
                a["vrais"] += vrai
                a["faux"] += not vrai
            c = agg[("corpus", nom_corpus)]
            c["ajoutes"] += 1
            c["vrais"] += vrai
            c["faux"] += not vrai
    return tot_aj, tot_re


def couvert(sp, entites):
    """Le nom annoté est masqué en entier : chaque position est sous un empan
    (de n'importe quel type)."""
    return all(any(e["start"] <= i < e["end"] for e in entites)
               for i in range(*sp))


def noms_masques(corpus, avant, apres, agg):
    """Corpus de vrais noms : par forme, noms entièrement masqués avant et
    après la règle (la règle peut aussi y être redondante : un nom déjà
    masqué avant n'est pas « gagné »)."""
    pa = {d["id"]: d["entities"] for d in avant}
    pb = {d["id"]: d["entities"] for d in apres}
    for doc in corpus:
        for g in doc["entities"]:
            if g["type"] != "nom":
                continue
            sp = (g["start"], g["end"])
            f = forme(doc["text"], *sp)
            for axe, val in (("mots", str(f[0])), ("casse", f[1]),
                             ("séparateur", f[2]), ("date", f[3]),
                             ("ligne", f[4]), ("total", "tous")):
                a = agg[(axe, val)]
                a["n"] += 1
                a["avant"] += couvert(sp, pa[doc["id"]])
                a["apres"] += couvert(sp, pb[doc["id"]])


def tableau_noms(agg):
    out = ["| forme | noms | masqués en entier avant (parent de #902) "
           "| masqués en entier après (fusion) |", "|---|---:|---:|---:|"]
    for (axe, val), v in sorted(agg.items()):
        out.append("| %s : %s | %d | %d (%.1f %%) | %d (%.1f %%) |" % (
            axe, val.replace("|", "\\|"), v["n"], v["avant"], 100 * v["avant"] / v["n"],
            v["apres"], 100 * v["apres"] / v["n"]))
    return "\n".join(out)


def tableau(agg, axe, cles=None):
    lignes = sorted((k[1], v) for k, v in agg.items() if k[0] == axe)
    if cles:
        lignes = sorted(lignes, key=lambda x: cles.index(x[0])
                        if x[0] in cles else 99)
    out = ["| %s | empans ajoutés | vrais noms gagnés | faux positifs | "
           "part de faux positifs |" % axe, "|---|---:|---:|---:|---:|"]
    if axe == "forme complète":
        # La grille complète compte plus de cent formes : seules celles qui
        # ont au moins un faux positif sont détaillées, le reste est regroupé.
        reste = {"ajoutes": 0, "vrais": 0, "faux": 0}
        gardees = []
        for val, v in lignes:
            if v["faux"]:
                gardees.append((val, v))
            else:
                for c in reste:
                    reste[c] += v[c]
        lignes = gardees + [("toutes les formes sans faux positif", reste)]
    for val, v in lignes:
        val = val.replace("|", "\\|")
        out.append("| %s | %d | %d | %d | %.1f %% |" % (
            val, v["ajoutes"], v["vrais"], v["faux"],
            100 * v["faux"] / v["ajoutes"] if v["ajoutes"] else 0.0))
    t = [v for k, v in agg.items() if k[0] == axe]
    aj, vr, fx = (sum(v[c] for v in t) for c in ("ajoutes", "vrais", "faux"))
    out.append("| **total** | %d | %d | %d | %.1f %% |" % (
        aj, vr, fx, 100 * fx / aj if aj else 0.0))
    return "\n".join(out)


def nouvel_agg():
    return defaultdict(lambda: {"ajoutes": 0, "vrais": 0, "faux": 0})


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "generer":
        g = argparse.ArgumentParser()
        g.add_argument("cmd")
        g.add_argument("--seed", type=int, required=True)
        g.add_argument("--out", required=True)
        a = g.parse_args()
        docs = generer_noms(a.seed)
        with open(a.out, "w", encoding="utf-8") as f:
            for d in docs:
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
        print("%d documents écrits dans %s (graine %d)" % (
            len(docs), a.out, a.seed))
        return 0
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--corpus-dir", required=True)
    ap.add_argument("--avant-dir", required=True)
    ap.add_argument("--apres-dir", required=True)
    ap.add_argument("--noms", nargs="+", required=True)
    a = ap.parse_args()
    agg = nouvel_agg()
    agg_noms = defaultdict(lambda: {"n": 0, "avant": 0, "apres": 0})
    retires = {}
    for nom in a.noms:
        corpus = charge("%s/%s.jsonl" % (a.corpus_dir, nom))
        avant = charge("%s/%s.jsonl" % (a.avant_dir, nom))
        apres = charge("%s/%s.jsonl" % (a.apres_dir, nom))
        if not (len(corpus) == len(avant) == len(apres)):
            print("ÉCHEC : effectifs différents pour %s" % nom,
                  file=sys.stderr)
            return 1
        _, retires[nom] = analyse(corpus, avant, apres, nom, agg)
        if nom.endswith("nom_tete"):
            noms_masques(corpus, avant, apres, agg_noms)
    print("Empans `nom` retirés par la règle (attendu 0) : %d" %
          sum(retires.values()))
    for axe in ("mots", "casse", "séparateur", "date", "ligne"):
        print("\n### Par %s\n" % axe)
        print(tableau(agg, axe))
    print("\n### Par forme complète\n")
    print(tableau(agg, "forme complète"))
    print("\n### Corpus de vrais noms en tête de ligne : masqués en entier "
          "avant / après la règle\n")
    print(tableau_noms(agg_noms))
    print("\n### Par corpus\n")
    print(tableau(agg, "corpus", a.noms))
    return 0


if __name__ == "__main__":
    sys.exit(main())
