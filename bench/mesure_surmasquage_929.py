#!/usr/bin/env python3
"""Mesure P2-566 : sur-masquage accepté de #929 (P2-544), par famille de la
sonde, en minuscules et en capitales (chemin `Ecluse.redact`).

Pourquoi. #929 prolonge un nom d'établissement lu en texte sans casse
(« foyer entre loue et doubs »). Faute de lexique, la règle masque aussi des
mots sans rien de personnel (« le foyer entre rires et larmes ») : la sonde de
#929 (2e passage) l'a chiffré **contre la base de la PR**, famille par
famille, et le mainteneur a accepté ce sur-masquage. Ce script chiffre ce que
`main` fait aujourd'hui, en **valeur absolue** (pas « nouveau contre la
base »), avec une grille propre, à graine explicite. Aucune correction : le
tableau ne dit pas qu'un masquage est à retirer.

Familles (celles du tableau « FAUX POSITIF NOUVEAU par famille » de la sonde) :
mots d'usage dans les listes, mots d'usage hors liste, nombres en lettres,
sigles dans la liste, sigles hors liste avec voyelle, jours et mois,
établissements génériques (« entre la clinique et l'ehpad »), nom
d'établissement + espace insécable + mot courant, étiquettes « nom »,
« prénom », « patient », « résident » suivies de leur donnée, et
`temoin_sans_nom` du banc (corpus de P2-478, graine 42).

Ce qui est compté. Un texte de ces familles ne contient aucune donnée
personnelle : tout mot masqué y est en trop. Pour chaque famille et chaque
casse : textes touchés, mots masqués sur mots, et les **mots visés** (les deux
mots autour de « et », le mot courant après l'insécable, l'étiquette) masqués
sur mots visés. Pour les étiquettes, le nom fictif qui suit n'est jamais
compté : il est personnel, son masquage est voulu ; seule l'étiquette l'est.
Les mots du type d'établissement (« foyer ») sont comptés dans « mots masqués »
mais pas dans les mots visés : leur masquage est une autre limite
(LIMITES.md, type seul).

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`). Ce que
reçoit le LLM est le texte masqué de `Ecluse.redact` : ni le moteur seul
(`ecluse_core`), ni `run_ecluse.dart`. Les empans sont ceux de
`RedactResult.entities`.

Données : textes entièrement fabriqués ; les noms de l'étiquette sont des noms
inventés ; aucun numéro, aucune date de naissance, aucune adresse de
personne. Les communes sont des communes (lieux publics).

Usage (racine du dépôt, après `melos bootstrap`) :
    python3 bench/mesure_surmasquage_929.py generer --seed 42 --out /tmp/t.jsonl
    dart --packages=.dart_tool/package_config.json bench/run_spans.dart \\
        /tmp/t.jsonl /tmp/spans.jsonl
    python3 bench/mesure_surmasquage_929.py score /tmp/t.jsonl /tmp/spans.jsonl
ou, en une commande : `bash bench/mesure_surmasquage_929.sh`.
"""

import argparse
import json
import random
import string
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import generate_corpus_etablissement_sans_sigle as sans_sigle  # noqa: E402
from mesure_surmasquage_temoins import (  # noqa: E402
    charge_spans, mots_du_texte, recouvre, wilson,
)

NBSP = " "
TYPES = ["foyer", "centre", "clinique", "ehpad", "hôpital"]

# (famille, paires « X et Y »). Les familles « liste » reprennent des mots des
# listes fermées de `etablissement_detector.dart` ; les familles « hors
# liste » des mots qui n'y sont pas (vérifié par le test).
PAIRES = {
    "mots_usage_liste": [
        ("ville", "campagne"), ("ciel", "terre"), ("chien", "loup"),
        ("repas", "sieste"), ("mer", "montagne"), ("jour", "nuit"),
        ("midi", "deux"), ("hommes", "femmes"),
    ],
    "mots_usage_hors_liste": [
        ("rires", "larmes"), ("théorie", "pratique"),
        ("médecins", "infirmiers"), ("printemps", "été"), ("pain", "vin"),
        ("ombre", "lumière"), ("corps", "esprit"), ("haut", "bas"),
        ("travail", "loisirs"), ("santé", "maladie"),
    ],
    "nombres_en_lettres": [
        ("quatorze", "seize"), ("treize", "dix-sept"),
        ("dix-huit", "vingt-deux"), ("trente-cinq", "quarante-deux"),
        ("soixante-dix", "quatre-vingts"), ("premier", "deuxième"),
    ],
    "sigles_liste": [
        ("caf", "mdph"), ("ars", "cpam"), ("ime", "esat"),
        ("sessad", "itep"), ("cmp", "cmpp"), ("samsah", "savs"),
    ],
    "sigles_hors_liste_voyelle": [
        ("anah", "ademe"), ("onisep", "crous"), ("udaf", "atih"),
        ("uriopss", "fehap"), ("anesm", "afnor"), ("inpi", "inrap"),
    ],
    "jours_mois": [
        ("lundi", "mardi"), ("mercredi", "jeudi"), ("samedi", "dimanche"),
        ("mars", "avril"), ("juin", "juillet"), ("janvier", "février"),
    ],
}
GABARITS_ENTRE = [
    "le {t} entre {x} et {y} est fermé.",
    "on hésite entre {x} et {y} au {t}.",
]
# « entre la clinique et l'ehpad » : établissements génériques de part et
# d'autre, sans nom propre.
GENERIQUES = [
    ("la clinique", "l'ehpad"), ("l'hôpital", "le foyer"),
    ("la crèche", "l'école"), ("la mairie", "la poste"),
    ("le collège", "le lycée"), ("la pharmacie", "le cabinet"),
]
GABARITS_GENERIQUE = [
    "le {t} est situé entre {x} et {y}.",
    "le trajet passe entre {x} et {y}, près du {t}.",
]
# nom d'établissement + espace insécable + mot courant (« val⍽puis »).
NOMS_ETAB = ["val", "les cèdres", "la source", "les pins"]
MOTS_COURANTS = ["puis", "chaque", "souvent", "hier", "alors"]
GABARIT_INSECABLE = "elle vit au {t} {n}" + NBSP + "{m} rentre."
# étiquette + nom inventé : seule l'étiquette est visée.
ETIQUETTES = ["nom", "prénom", "patient", "résident"]
NOMS_INVENTES = ["ferrandou", "odile", "marcelin", "vauthier"]
GABARITS_ETIQUETTE = [
    "le {t} entre loue et {e} {n}.",
    "elle vit au {t} les cèdres" + NBSP + "{e} {n}.",
]


def compose(gabarit, **valeurs):
    """Texte de `gabarit` et position [début, fin] de chaque valeur insérée
    (clé -> position). Les positions valent pour les deux casses : passer en
    minuscules ou en capitales ne change pas la longueur (vérifié)."""
    texte, pos = "", {}
    for litteral, champ, _, _ in string.Formatter().parse(gabarit):
        texte += litteral
        if champ is not None:
            pos[champ] = [len(texte), len(texte) + len(valeurs[champ])]
            texte += valeurs[champ]
    return texte, pos


def _ajoute(sortie, famille, gabarit, valeurs, vises, pr, perso=()):
    """Ajoute le témoin en minuscules et en capitales. `vises` : champs dont
    on mesure le masquage (mots sans donnée personnelle) ; `perso` : champs qui
    sont une donnée personnelle inventée (leur masquage est voulu, leur
    lecture en clair est une fuite) ; le champ `t` (type d'établissement) est
    toujours relevé à part."""
    base, pos = compose(gabarit, **valeurs)
    for casse in ("minuscules", "capitales"):
        texte = base.lower() if casse == "minuscules" else base.upper()
        if len(texte) != len(base):
            raise ValueError("la casse change la longueur : offsets faux")
        sortie.append({
            "id": f"{famille}-{casse}", "famille": famille, "casse": casse,
            "pr": pr, "text": texte,
            "type": pos.get("t"),
            "vises": [pos[c] for c in vises],
            "perso": [pos[c] for c in perso],
        })


def temoins(seed):
    rng = random.Random(seed)
    sortie = []
    for famille, paires in PAIRES.items():
        for t in TYPES:
            for x, y in paires:
                gab = GABARITS_ENTRE[rng.randrange(2)]
                _ajoute(sortie, famille, gab, dict(t=t, x=x, y=y),
                        ["x", "y"], "#929")
    for t in TYPES:
        for x, y in GENERIQUES:
            gab = GABARITS_GENERIQUE[rng.randrange(2)]
            _ajoute(sortie, "etablissements_generiques", gab,
                    dict(t=t, x=x, y=y), ["x", "y"], "#929")
    combos = [(t, n, m) for t in TYPES for n in NOMS_ETAB
              for m in MOTS_COURANTS]
    rng.shuffle(combos)
    for t, n, m in combos[:60]:
        _ajoute(sortie, "nom_etab_insecable_mot_courant", GABARIT_INSECABLE,
                dict(t=t, n=n, m=m), ["m"], "#929")
    for t in TYPES:
        for e in ETIQUETTES:
            for n in NOMS_INVENTES:
                gab = GABARITS_ETIQUETTE[rng.randrange(2)]
                _ajoute(sortie, "etiquettes_nom_prenom", gab,
                        dict(t=t, e=e, n=n), ["e"], "#929", perso=["n"])
    # `temoin_sans_nom` du banc de P2-478 : le type seul, sans donnée. Le
    # texte du banc est pris tel quel ; aucun mot visé, pas de type relevé.
    for d in sans_sigle.construire(seed):
        if d["famille"] == "temoin_sans_nom":
            _ajoute(sortie, "temoin_sans_nom", "{texte}",
                    dict(texte=d["text"]), [], "P2-478")
    for i, t in enumerate(sortie):
        t["id"] = f"{i:04d}-{t['id']}"
    return sortie


def calcule(corpus, spans, avant=None):
    """Agrège par (famille, casse). Un « mot » est une suite de non-blancs
    (ponctuation de bord retirée). Le mot du type d'établissement est compté
    à part : son masquage est une autre limite (type seul)."""
    agg = defaultdict(lambda: defaultdict(int))
    types = defaultdict(lambda: defaultdict(int))
    ordre = []
    for t in corpus:
        cle = (t["famille"], t["casse"])
        if cle not in ordre:
            ordre.append(cle)
        s = spans[t["id"]]["defaut"]
        sp = [(e[1], e[2]) for e in s]
        for e in s:
            types[cle][e[0]] += 1
        ty = tuple(t["type"]) if t.get("type") else None
        perso = [tuple(p) for p in t.get("perso", [])]
        # mots sans donnée personnelle, type exclu : tout masquage y est en trop
        mots = [m for m in mots_du_texte(t["text"])
                if m != ty and not any(m[0] < p[1] and p[0] < m[1]
                                       for p in perso)]
        masques = [m for m in mots if recouvre(m, sp)]
        a = agg[cle]
        if avant is not None:
            spa = [(e[1], e[2]) for e in avant[t["id"]]["defaut"]]
            ma = [m for m in mots if recouvre(m, spa)]
            a["avant_masques"] += len(ma)
            a["avant_touches"] += 1 if ma else 0
            a["nouveaux"] += len([m for m in masques if m not in ma])
            a["retires"] += len([m for m in ma if m not in masques])
        a["textes"] += 1
        a["textes_touches"] += 1 if masques else 0
        a["mots"] += len(mots)
        a["mots_masques"] += len(masques)
        if ty is not None:
            a["types"] += 1
            a["types_masques"] += 1 if recouvre(ty, sp) else 0
        for d, f in t["vises"]:
            a["vises"] += 1
            a["vises_masques"] += 1 if recouvre((d, f), sp) else 0
        for d, f in t.get("perso", []):
            a["perso"] += 1
            a["perso_clair"] += 0 if recouvre((d, f), sp) else 1
            if avant is not None:
                spa = [(e[1], e[2]) for e in avant[t["id"]]["defaut"]]
                a["avant_perso_clair"] += 0 if recouvre((d, f), spa) else 1
    return agg, types, ordre


def pct(k, n):
    return f"{100 * k / n:.1f} %" if n else "—"


def tableau(corpus, spans, avant=None):
    agg, types, ordre = calcule(corpus, spans, avant)
    lignes = [
        "| Famille | casse | textes | textes touchés | mots sans donnée "
        "(hors type) | masqués (IC95) | dont mots visés | type masqué | "
        "données inventées en clair | entités posées |",
        "|---|---|---:|---:|---:|---|---:|---:|---:|---|",
    ]
    tot = defaultdict(int)
    for cle in ordre:
        a = agg[cle]
        lo, hi = wilson(a["mots_masques"], a["mots"])
        vises = (f"{a['vises_masques']}/{a['vises']} "
                 f"({pct(a['vises_masques'], a['vises'])})"
                 if a["vises"] else "—")
        typ = f"{a['types_masques']}/{a['types']}" if a["types"] else "—"
        perso = f"{a['perso_clair']}/{a['perso']}" if a["perso"] else "—"
        ty = ", ".join(f"{k} {v}" for k, v in sorted(types[cle].items()))
        lignes.append(
            f"| {cle[0]} | {cle[1]} | {a['textes']} | "
            f"{a['textes_touches']} ({pct(a['textes_touches'], a['textes'])}) "
            f"| {a['mots']} | {a['mots_masques']} "
            f"({pct(a['mots_masques'], a['mots'])} ; {lo:.1f} à {hi:.1f}) | "
            f"{vises} | {typ} | {perso} | {ty or '—'} |")
        for k, v in a.items():
            tot[(cle[1], k)] += v
    for casse in ("minuscules", "capitales"):
        lo, hi = wilson(tot[(casse, "mots_masques")], tot[(casse, "mots")])
        lignes.append(
            f"| **ensemble** | {casse} | {tot[(casse, 'textes')]} | "
            f"{tot[(casse, 'textes_touches')]} "
            f"({pct(tot[(casse, 'textes_touches')], tot[(casse, 'textes')])})"
            f" | {tot[(casse, 'mots')]} | {tot[(casse, 'mots_masques')]} "
            f"({pct(tot[(casse, 'mots_masques')], tot[(casse, 'mots')])} ; "
            f"{lo:.1f} à {hi:.1f}) | "
            f"{tot[(casse, 'vises_masques')]}/{tot[(casse, 'vises')]} | "
            f"{tot[(casse, 'types_masques')]}/{tot[(casse, 'types')]} | "
            f"{tot[(casse, 'perso_clair')]}/{tot[(casse, 'perso')]} | — |")
    return "\n".join(lignes)


def tableau_attribution(corpus, spans, avant):
    """Part du sur-masquage de `main` qui vient de #929 : mots masqués sur
    `main` et lisibles sur le parent de #929 (« nouveaux »), et l'inverse
    (« retirés », attendu 0 : la règle n'ajoute que du masquage)."""
    agg, _, ordre = calcule(corpus, spans, avant)
    lignes = [
        "| Famille | casse | mots (hors type) | masqués avant #929 | "
        "masqués sur main | nouveaux (#929) | taux nouveau (IC95) | retirés | "
        "noms inventés en clair avant → main |",
        "|---|---|---:|---:|---:|---:|---|---:|---|",
    ]
    tot = defaultdict(int)
    for cle in ordre:
        a = agg[cle]
        lo, hi = wilson(a["nouveaux"], a["mots"])
        lignes.append(
            f"| {cle[0]} | {cle[1]} | {a['mots']} | {a['avant_masques']} | "
            f"{a['mots_masques']} | {a['nouveaux']} | "
            f"{pct(a['nouveaux'], a['mots'])} ({lo:.1f} à {hi:.1f}) | "
            f"{a['retires']} | "
            + (f"{a['avant_perso_clair']}/{a['perso']} → "
               f"{a['perso_clair']}/{a['perso']}" if a["perso"] else "—")
            + " |")
        for k, v in a.items():
            tot[(cle[1], k)] += v
    for casse in ("minuscules", "capitales"):
        lo, hi = wilson(tot[(casse, "nouveaux")], tot[(casse, "mots")])
        lignes.append(
            f"| **ensemble** | {casse} | {tot[(casse, 'mots')]} | "
            f"{tot[(casse, 'avant_masques')]} | {tot[(casse, 'mots_masques')]}"
            f" | {tot[(casse, 'nouveaux')]} | "
            f"{pct(tot[(casse, 'nouveaux')], tot[(casse, 'mots')])} "
            f"({lo:.1f} à {hi:.1f}) | {tot[(casse, 'retires')]} | "
            f"{tot[(casse, 'avant_perso_clair')]}/{tot[(casse, 'perso')]} → "
            f"{tot[(casse, 'perso_clair')]}/{tot[(casse, 'perso')]} |")
    return "\n".join(lignes)


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print(f"{len(corpus)} témoins écrits dans {args.out} (graine {args.seed})",
          file=sys.stderr)


def cmd_score(args):
    corpus = [json.loads(ligne) for ligne in
              open(args.corpus, encoding="utf-8") if ligne.strip()]
    spans = charge_spans(args.spans)
    manquants = [t["id"] for t in corpus if t["id"] not in spans]
    if manquants:
        print(f"ÉCHEC : {len(manquants)} témoins sans résultat",
              file=sys.stderr)
        return 1
    print("### Chemin `Ecluse.redact` sans option (arbre mesuré)\n")
    print(tableau(corpus, spans))
    if args.avant:
        avant = charge_spans(args.avant)
        print("\n### Part de #929 : arbre mesuré contre le parent de la "
              "fusion (mêmes témoins)\n")
        print(tableau_attribution(corpus, spans, avant))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("generer")
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--out", required=True)
    g.set_defaults(fn=cmd_generer)
    s = sub.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    s.add_argument("--avant", help="empans du parent de #929 (même corpus)")
    s.set_defaults(fn=cmd_score)
    args = ap.parse_args()
    return args.fn(args) or 0


if __name__ == "__main__":
    sys.exit(main())
