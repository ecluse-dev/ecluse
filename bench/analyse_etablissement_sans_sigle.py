#!/usr/bin/env python3
"""Analyse de la mesure P2-478 : établissements nommés sans sigle laissés en
clair, par type de structure.

Chemin mesuré : `Ecluse.redact` (le texte masqué est ce que reçoit le LLM).
Fuite : le mot distinctif du nom visible dans le texte masqué. Sur
`temoin_sans_nom`, tout jeton d'établissement est un masquage en trop.

Usage :
    python3 bench/analyse_etablissement_sans_sigle.py corpus.jsonl sortie.jsonl
"""

import json
import re
import sys
from collections import defaultdict


def wilson(k, n, z=1.959964):
    if n == 0:
        return (0.0, 0.0)
    p = k / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * ((p * (1 - p) / n + z * z / (4 * n * n)) ** 0.5) / d
    return (100 * max(0.0, c - h), 100 * min(1.0, c + h))


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def mot_visible(mot, texte):
    """Le mot en entier (pas « Val » dans un autre mot), casse ignorée."""
    return re.search(r"(?<![\w])" + re.escape(mot) + r"(?![\w])", texte,
                     re.IGNORECASE) is not None


def analyse(corpus, sortie):
    par_id = {s["id"]: s for s in sortie}
    c = defaultdict(lambda: {"n": 0, "fuite": 0, "jeton": 0})
    for d in corpus:
        m = par_id[d["id"]]["masque"]
        cle = (d["famille"], d["type"])
        c[cle]["n"] += 1
        if d["attendu"] and mot_visible(d["attendu"][0], m):
            c[cle]["fuite"] += 1
        if "[ETABLISSEMENT" in m:
            c[cle]["jeton"] += 1
    return c


def ligne(nom, v, cle="fuite"):
    lo, hi = wilson(v[cle], v["n"])
    return (f"{nom} : {cle} {v[cle]}/{v['n']} "
            f"({100 * v[cle] / v['n']:.1f} %, IC95 % {lo:.1f} à {hi:.1f})")


if __name__ == "__main__":
    c = analyse(charge(sys.argv[1]), charge(sys.argv[2]))
    for fam in ("sans_sigle_minuscule", "sans_sigle_capitalise",
                "temoin_sigle"):
        tot = {"n": 0, "fuite": 0, "jeton": 0}
        for (f, t), v in sorted(c.items()):
            if f == fam:
                print("  " + ligne(f"{f}/{t}", v))
                for k in tot:
                    tot[k] += v[k]
        print(ligne(f"TOTAL {fam}", tot))
    for (f, t), v in c.items():
        if f == "temoin_sans_nom":
            print(ligne("temoin_sans_nom (masqués en trop)", v, "jeton"))
