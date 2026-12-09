#!/usr/bin/env python3
"""Analyse de la mesure P2-476 : rappel et faux signalements des indices
médico-sociaux du rapport de risque (P2-471).

Entrées : le corpus (`generate_corpus_indices_medico_social.py`) et la sortie
du runner (`run_indices_medico_social.dart`). Chemin mesuré : `Ecluse.redact`
avec `riskReference` ; le rapport est calculé sur le texte masqué.

Usage :
    python3 bench/analyse_indices_medico_social.py corpus.jsonl sortie.jsonl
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
    """Un indice concorde avec la forme attendue s'il la couvre ou y est inclus
    (« curatelle » pour « curatelle renforcée »)."""
    a, b = forme.lower(), extrait.lower()
    return a in b or b in a


def analyse(corpus, sortie):
    par_id = {s["id"]: s for s in sortie}
    fam = defaultdict(lambda: {"n": 0, "trouve": 0, "signale": 0,
                               "absent_masque": 0, "formes": defaultdict(
                                   lambda: [0, 0])})
    for d in corpus:
        s = par_id[d["id"]]
        f = fam[d["famille"]]
        f["n"] += 1
        extraits = [i["extrait"] for i in s["indices"]]
        if extraits:
            f["signale"] += 1
        if d["attendu"]:
            forme = d["attendu"][0]
            ok = any(concorde(forme, e) for e in extraits)
            f["trouve"] += ok
            f["formes"][forme][0] += 1
            f["formes"][forme][1] += ok
            if forme.lower() not in s["masque"].lower():
                f["absent_masque"] += 1
    return fam


def rapport(fam):
    out = []
    for nom in ["liste_fonction", "liste_protection", "hors_liste"]:
        f = fam[nom]
        lo, hi = wilson(f["trouve"], f["n"])
        out.append(f"{nom} : rappel {f['trouve']}/{f['n']} "
                   f"({100 * f['trouve'] / f['n']:.1f} %, IC95 % "
                   f"{lo:.1f} à {hi:.1f}) ; forme absente du texte masqué : "
                   f"{f['absent_masque']}")
        manquees = [(k, v[0], v[1]) for k, v in sorted(f["formes"].items())
                    if v[1] < v[0]]
        for k, n, t in manquees:
            out.append(f"    non vue : « {k} » ({t}/{n})")
    for nom in ["faux_signal", "temoin"]:
        f = fam[nom]
        lo, hi = wilson(f["signale"], f["n"])
        out.append(f"{nom} : textes signalés {f['signale']}/{f['n']} "
                   f"({100 * f['signale'] / f['n']:.1f} %, IC95 % "
                   f"{lo:.1f} à {hi:.1f})")
    return "\n".join(out)


def faux_par_gabarit(corpus, sortie):
    par_id = {s["id"]: s for s in sortie}
    c = defaultdict(lambda: [0, 0])
    for d in corpus:
        if d["famille"] != "faux_signal":
            continue
        base = d["text"][: d["text"].rfind(" est accueilli")]
        base = base[: base.rfind(" ")]  # retire le prénom
        c[base][0] += 1
        c[base][1] += bool(par_id[d["id"]]["indices"])
    return c


if __name__ == "__main__":
    corpus, sortie = charge(sys.argv[1]), charge(sys.argv[2])
    print(rapport(analyse(corpus, sortie)))
    print("--- faux signalements par gabarit (gabarit : signalés/textes)")
    gab = faux_par_gabarit(corpus, sortie)
    for base, (n, k) in sorted(gab.items()):
        print(f"  {k}/{n} : {base}")
    kg = sum(1 for n, k in gab.values() if k == n)
    lo, hi = wilson(kg, len(gab))
    print(f"gabarits toujours signalés : {kg}/{len(gab)} "
          f"(IC95 % {lo:.1f} à {hi:.1f}) : le nombre de gabarits, pas celui "
          "des textes, mesure la variété ; les textes d'un même gabarit "
          "ne sont pas indépendants")
