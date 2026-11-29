#!/usr/bin/env python3
"""Synthèse de la mesure P2-332 : par groupe, nature du lieu et forme
d'élision, la part des noms entièrement en clair, la fuite au caractère, les
documents avec avertissement et la casse rendue par `casseDuTexte`.

Chemin mesuré : les sorties de `bin/run_elision_capitale.dart`, qui appelle
`Ecluse.redact` (chemin du produit), pas le moteur seul.

Usage :
    python3 bench/analyse_elision_capitale.py corpus.jsonl sortie.jsonl \\
        [--par apostrophe|espace]
"""

import argparse
import collections
import json


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def fuite(doc, sortie):
    """(nom entièrement en clair ?, caractères du nom en clair, longueur)."""
    d, f = doc["nom"]["start"], doc["nom"]["end"]
    couverts = set()
    for e in sortie.get("entities", []):
        couverts.update(range(max(e["start"], d), min(e["end"], f)))
    return len(couverts) == 0, (f - d) - len(couverts), f - d


def synthese(docs, sorties, cle):
    par_id = {s["id"]: s for s in sorties}
    if len(sorties) != len(docs) or set(par_id) != {d["id"] for d in docs}:
        raise ValueError("sorties et corpus ne couvrent pas les mêmes documents")
    lignes = collections.OrderedDict()
    for d in docs:
        s = par_id[d["id"]]
        L = lignes.setdefault(cle(d), {
            "docs": 0, "clair": 0, "chars": 0, "total": 0, "avert": 0,
            "refus": 0, "casse": collections.Counter()})
        L["docs"] += 1
        if "refus" in s:
            L["refus"] += 1
            continue
        entier, clair, total = fuite(d, s)
        L["clair"] += entier
        L["chars"] += clair
        L["total"] += total
        L["avert"] += bool(s["warnings"])
        L["casse"][s["casse"]] += 1
    return lignes


def tableau(lignes):
    sortie = ["| groupe | lieu | forme | docs | nom entièrement en clair | "
              "fuite au caractère | avec avertissement | refus | casse rendue |",
              "|---|---|---|---|---|---|---|---|---|"]
    for (groupe, lieu, forme), L in lignes.items():
        casse = ", ".join(f"{c} {n}" for c, n in sorted(L["casse"].items()))
        pc = lambda a, b: f"{100 * a / b:.1f} %" if b else "—"
        sortie.append(
            f"| {groupe} | {lieu} | {forme} | {L['docs']} | "
            f"{L['clair']} ({pc(L['clair'], L['docs'])}) | "
            f"{L['chars']}/{L['total']} ({pc(L['chars'], L['total'])}) | "
            f"{L['avert']} | {L['refus']} | {casse} |")
    return "\n".join(sortie)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("corpus")
    ap.add_argument("sortie")
    ap.add_argument("--par", choices=["apostrophe", "espace"], default=None)
    a = ap.parse_args()
    docs, sorties = lit(a.corpus), lit(a.sortie)
    if a.par:
        cle = lambda d: (d["groupe"], d["lieu"], f"{d['forme']} / {d[a.par]}")
    else:
        cle = lambda d: (d["groupe"], d["lieu"], d["forme"])
    ordre = lambda kv: (kv[0][1] != "sigle", kv[0][0] != "elision", kv[0][2])
    lignes = collections.OrderedDict(sorted(
        synthese(docs, sorties, cle).items(), key=ordre))
    print(tableau(lignes))


if __name__ == "__main__":
    main()
