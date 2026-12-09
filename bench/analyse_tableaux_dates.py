#!/usr/bin/env python3
"""Analyse de la mesure P2-479 : colonne « Date » nue par le chemin tableau
d'`ecluse_ingest`, comparée au texte brut (P2-470).

Chemins mesurés : `ingest` = `ingestFile` puis `Ecluse.redact` (ce que reçoit
le LLM pour un fichier déposé) ; `brut` = le fichier relu comme texte UTF-8 puis
`Ecluse.redact` (chemin de P2-470, sans `ingestFile`). « En clair » : la date
écrite apparaît telle quelle dans le texte masqué. « En partie visible » : la
date entière a disparu mais ses trois premiers caractères (le jour, souvent)
restent, parce qu'un autre détecteur (téléphone) en a pris la fin. Unité : la date (cellule) ;
les trois dates d'un tableau ne sont pas indépendantes, l'IC95 % de Wilson est
donc indicatif (il suppose l'indépendance) ; la colonne `tableaux` compte les
tableaux dont au moins une date est en clair.

Usage :
    python3 bench/analyse_tableaux_dates.py manifeste.jsonl sortie.jsonl
"""

import json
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


def analyse(manifeste, sortie):
    par_id = {s["id"]: s for s in sortie}
    c = defaultdict(lambda: {"tableaux": 0, "refus": 0, "dates": 0,
                             "clair": 0, "partiel": 0, "tab_clair": 0, "identique": 0,
                             "comparables": 0})
    for e in manifeste:
        s = par_id[e["id"]]
        for chemin in ("ingest", "brut"):
            if chemin == "brut" and "brut" not in s:
                continue
            k = c[(e["groupe"], e["format"], chemin)]
            k["tableaux"] += 1
            if chemin == "ingest" and "refus" in s:
                k["refus"] += 1
                continue
            texte = s.get(chemin)
            if texte is None:
                k["refus"] += 1
                continue
            visibles = sum(d in texte for d in e["dates"])
            k["dates"] += len(e["dates"])
            k["clair"] += visibles
            k["partiel"] += sum(d not in texte and d[:3] in texte
                                for d in e["dates"])
            k["tab_clair"] += visibles > 0
            if chemin == "ingest" and "brut" in s:
                k["comparables"] += 1
                k["identique"] += s["ingest"] == s["brut"]
    return c


def ligne(cle, k):
    lo, hi = wilson(k["clair"], k["dates"])
    taux = 100 * k["clair"] / k["dates"] if k["dates"] else float("nan")
    return (f"{cle[0]:17s} {cle[1]:5s} {cle[2]:6s} dates en clair "
            f"{k['clair']}/{k['dates']} ({taux:.1f} %, IC95 % {lo:.1f} à "
            f"{hi:.1f}) ; en partie visibles {k['partiel']} ; tableaux avec une date en clair {k['tab_clair']}/"
            f"{k['tableaux']} ; refus {k['refus']}")


if __name__ == "__main__":
    c = analyse(charge(sys.argv[1]), charge(sys.argv[2]))
    for cle in sorted(c):
        print(ligne(cle, c[cle]))
    for cle in sorted(c):
        k = c[cle]
        if cle[2] == "ingest" and k["comparables"]:
            print(f"ingest ≡ brut (texte masqué identique) {cle[0]} "
                  f"{cle[1]} : {k['identique']}/{k['comparables']}")
