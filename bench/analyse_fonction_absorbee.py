#!/usr/bin/env python3
"""Analyse de la mesure P2-477 : la fonction de la liste fermée est-elle
absorbée dans le jeton de nom (donc invisible du rapport de risque) ?

Chemin mesuré : `Ecluse.redact` avec `riskReference` ; le rapport est calculé
sur le texte masqué (ce que reçoit le LLM). « Absorbée » : la fonction écrite
n'apparaît plus dans le texte masqué. « Signalée » : le rapport porte un
indice dont l'extrait recouvre la fonction.

Usage :
    python3 bench/analyse_fonction_absorbee.py corpus.jsonl sortie.jsonl
"""

import json
import sys
from collections import defaultdict



def wilson(k, n, z=1.959964):
    """Intervalle de Wilson à 95 % (en pourcentage)."""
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


def concorde(forme, extrait):
    a, b = forme.lower(), extrait.lower()
    return a in b or b in a


def analyse(corpus, sortie):
    par_id = {s["id"]: s for s in sortie}
    total = {"n": 0, "absorbee": 0, "signalee": 0, "aveugle": 0}
    par_forme = defaultdict(lambda: {"n": 0, "absorbee": 0, "signalee": 0})
    par_fonction = defaultdict(lambda: {"n": 0, "absorbee": 0, "signalee": 0})
    for d in corpus:
        s = par_id[d["id"]]
        f = d["attendu"][0]
        absorbee = f.lower() not in s["masque"].lower()
        signalee = any(concorde(f, i["extrait"]) for i in s["indices"])
        for c in (total, par_forme[d["forme"]], par_fonction[f]):
            c["n"] += 1
            c["absorbee"] += absorbee
            c["signalee"] += signalee
        total["aveugle"] += (not signalee)
    return total, par_forme, par_fonction


def par_groupe(corpus, sortie):
    """Même décompte par groupe (`croise`, `sigle_cible`) du corpus."""
    out = {}
    for g in sorted({d.get("groupe", "-") for d in corpus}):
        sous = [d for d in corpus if d.get("groupe", "-") == g]
        out[g] = analyse(sous, sortie)[0]
    return out


def ligne(nom, c):
    lo, hi = wilson(c["absorbee"], c["n"])
    return (f"{nom} : absorbée {c['absorbee']}/{c['n']} "
            f"({100 * c['absorbee'] / c['n']:.1f} %, IC95 % {lo:.1f} à "
            f"{hi:.1f}) ; signalée {c['signalee']}/{c['n']}")


if __name__ == "__main__":
    total, forme, fonction = analyse(charge(sys.argv[1]), charge(sys.argv[2]))
    print(ligne("TOTAL", total))
    print(f"rapport aveugle (aucun indice sur la fonction) : "
          f"{total['aveugle']}/{total['n']}")
    print("--- par groupe")
    for g, c in par_groupe(charge(sys.argv[1]), charge(sys.argv[2])).items():
        print("  " + ligne(g, c))
    print("--- par forme de rattachement")
    for k, v in sorted(forme.items()):
        print("  " + ligne(k, v))
    print("--- par fonction")
    for k, v in sorted(fonction.items()):
        if v["absorbee"] or v["signalee"] < v["n"]:
            print("  " + ligne(k, v))
