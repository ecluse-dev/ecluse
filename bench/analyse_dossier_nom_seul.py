#!/usr/bin/env python3
"""Analyse de la mesure P2-799 : nom d'un seul mot derrière « dossier de ».

Chemin mesuré : `Ecluse.redact` (le texte masqué est ce que reçoit le LLM), via
`bench/run_masque.dart`. Fuite : le nom ENTIER visible dans le texte masqué (casse
ignorée), en documents. Faux positif : document d'une famille témoin où un jeton
`[NOM` apparaît. La sortie ne contient que des comptes et des étiquettes.

Usage :
    python3 bench/analyse_dossier_nom_seul.py corpus.jsonl sortie.jsonl
"""

import os
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import analyse_nom_apres_avec as base  # noqa: E402


def analyse(corpus, sortie):
    par_id = {s["id"]: s for s in sortie}
    c = defaultdict(lambda: {"n": 0, "fuite": 0, "nom": 0})
    for d in corpus:
        m = par_id[d["id"]]["masque"]
        v = c[(d["famille"], d["casse"], d["source"])]
        v["n"] += 1
        if any(base.mot_visible(nom, m) for nom in d["attendu"]):
            v["fuite"] += 1
        if "[NOM" in m:
            v["nom"] += 1
    return c


def main():
    corpus = base.charge(sys.argv[1])
    c = analyse(corpus, base.charge(sys.argv[2]))
    for (fam, casse, source), v in sorted(c.items()):
        mesure = v["fuite"] if fam == "nom" else v["nom"]
        lib = "en clair" if fam == "nom" else "masqués à tort"
        print(f"{fam:18} {casse:11} {source:12} {mesure:3} / {v['n']:3} {lib}")
    for fam in ("nom", "temoin_mot_usage", "temoin_sans_nom"):
        n = sum(v["n"] for k, v in c.items() if k[0] == fam)
        k = sum(v["fuite" if fam == "nom" else "nom"]
                for kk, v in c.items() if kk[0] == fam)
        print(f"TOTAL {fam:18} {k} / {n}")


if __name__ == "__main__":
    main()
