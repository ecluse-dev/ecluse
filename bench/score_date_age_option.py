#!/usr/bin/env python3
"""Scoreur de P2-494 (mesure ; rien n'est corrigé) : option « date + âge »
désactivée / activée, par le chemin de la démo et celui du sas.

Entrée : le corpus de `generate_corpus_dates_sans_naissance.py` (graine 42,
n = 200 par contexte) et la sortie de `mesure_date_age_option.dart`.
Une date est « en clair » si sa valeur écrite figure telle quelle dans le
texte reçu par le LLM. Pour les contextes qui ne sont pas des naissances, une
date masquée est un faux positif (une date utile au LLM disparaît). Intervalle
de Wilson à 95 %. Aucune valeur de document n'est imprimée.

Usage : python3 bench/score_date_age_option.py CORPUS SORTIE
"""

import json
import sys
from collections import defaultdict

from score_dates_sans_naissance import lire, wilson

CONDITIONS = ["demo_off", "demo_on", "sas_off", "sas_on"]
NAISSANCES = ("naissance_explicite", "naissance_implicite")


def compte(docs, sorties):
    """{(condition, contexte): [n, en_clair]} et {(condition, ctx, gabarit): ...}"""
    par_id = {s["id"]: s for s in sorties}
    manquants = [d["id"] for d in docs if d["id"] not in par_id]
    if manquants:
        raise SystemExit(f"ÉCHEC : {len(manquants)} document(s) sans sortie")
    ctx = defaultdict(lambda: [0, 0])
    gab = defaultdict(lambda: [0, 0])
    for d in docs:
        for c in CONDITIONS:
            clair = int(d["date"] in par_id[d["id"]][c])
            for cle, table in (((c, d["contexte"]), ctx),
                               ((c, d["contexte"], d["gabarit"]), gab)):
                table[cle][0] += 1
                table[cle][1] += clair
    return ctx, gab


def ligne(nom, n, k, mot):
    lo, hi = wilson(k, n)
    return (f"{nom:<44} {k:>4}/{n:<4} {mot} {100 * k / n:5.1f} %"
            f"  IC95 [{100 * lo:.1f} ; {100 * hi:.1f}]")


def main(argv):
    if len(argv) != 3:
        print(__doc__)
        return 64
    docs, sorties = lire(argv[1]), lire(argv[2])
    ctx, gab = compte(docs, sorties)
    print("# naissances en clair (plus bas = mieux), texte reçu par le LLM")
    for (c, nom), (n, k) in ctx.items():
        if nom in NAISSANCES:
            print(ligne(f"{c}/{nom}", n, k, "en clair"))
    print("# dates qui ne sont pas des naissances, MASQUÉES (faux positifs)")
    for (c, nom), (n, k) in ctx.items():
        if nom not in NAISSANCES:
            print(ligne(f"{c}/{nom}", n, n - k, "masquées"))
    print("# naissance implicite par gabarit, en clair")
    for (c, nom, g), (n, k) in gab.items():
        if nom == "naissance_implicite":
            print(ligne(f"{c}: {g.replace('{d}', 'D').replace('{a}', 'A')}"[:44], n, k, "en clair"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
