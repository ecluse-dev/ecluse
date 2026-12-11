#!/usr/bin/env python3
"""Analyse de la mesure P2-538 : nom de personne en clair derrière un type
d'établissement seul.

Chemin mesuré : `Ecluse.redact` (le texte masqué est ce que reçoit le LLM),
via `bench/run_masque.dart` avec `Dossier(regle: RegleNoms.inclusion)`, comme
P2-478. Fuite : le nom en entier visible dans le texte masqué (casse ignorée) ;
on compte les caractères du nom restés en clair. Sur `temoin_sans_nom`, tout
jeton `[NOM` est un masquage en trop.

Limite écrite : un nom coupé par un masque partiel n'est pas compté (la mesure
cherche le nom entier) ; sur ce corpus les masques couvrent un mot entier.

Usage :
    python3 bench/analyse_type_seul_voisin.py corpus.jsonl sortie.jsonl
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
    """Le mot en entier (pas un fragment d'un autre mot), casse ignorée."""
    return re.search(r"(?<![\w])" + re.escape(mot) + r"(?![\w])", texte,
                     re.IGNORECASE) is not None


def analyse(corpus, sortie, ventile=False):
    par_id = {s["id"]: s for s in sortie}
    c = defaultdict(lambda: {"n": 0, "fuite": 0, "car": 0, "car_tot": 0,
                             "jeton": 0})
    for d in corpus:
        m = par_id[d["id"]]["masque"]
        cles = [(d["famille"], d["casse"])]
        if ventile and d.get("source") in ("present", "absent"):
            cles.append((d["famille"], d["casse"] + "/" + d["source"]))
        for cle in cles:
            v = c[cle]
            v["n"] += 1
            for nom in d["attendu"]:
                v["car_tot"] += len(nom)
                if mot_visible(nom, m):
                    v["fuite"] += 1
                    v["car"] += len(nom)
            if "[NOM" in m:
                v["jeton"] += 1
    return c


def ligne(nom, v, cle="fuite"):
    lo, hi = wilson(v[cle], v["n"])
    return (f"{nom} : {cle} {v[cle]}/{v['n']} "
            f"({100 * v[cle] / v['n']:.1f} %, IC95 % {lo:.1f} à {hi:.1f})")


if __name__ == "__main__":
    # P2-552 : avec `source` dans le corpus, une ligne de plus par moitié
    # (nom présent / absent des référentiels de patronymes et de prénoms).
    c = analyse(charge(sys.argv[1]), charge(sys.argv[2]), ventile=True)
    for (f, casse), v in sorted(c.items()):
        if f == "temoin_sans_nom":
            print(ligne(f"{f}/{casse} (jetons de nom en trop)", v, "jeton"))
        else:
            print(ligne(f"{f}/{casse}", v) +
                  f" ; {v['car']}/{v['car_tot']} caractères de nom en clair")
    for fam in ("mot_recit", "avec", "temoin_sans_type"):
        car = sum(v["car"] for (f, k), v in c.items()
                  if f == fam and "/" not in k)
        tot = sum(v["car_tot"] for (f, k), v in c.items()
                  if f == fam and "/" not in k)
        print(f"TOTAL {fam} : {car}/{tot} caractères de nom en clair")
