#!/usr/bin/env python3
"""Synthèse de la mesure P2-326 : par condition, documents avec au moins un
masquage, détail par type, avertissements par type, refus avec motif, et au
plus 20 exemples de masquages à tort (textes synthétiques du témoin).

Chemin mesuré : les sorties de `bin/run_temoin_ocr.dart`, qui appelle
`Ecluse.redact` (chemin du produit), pas le moteur seul.

Usage :
    python3 bench/analyse_temoin_ocr.py DOSSIER [--cumul]   # contient <cond>.jsonl et <cond>.out.jsonl
"""

import collections
import json
import re
import sys
from pathlib import Path

from generate_corpus_temoin_ocr import COMBINAISONS, CONDITIONS


def type_avertissement(w):
    """Type d'un avertissement : le texte sans ses nombres ni ses guillemets,
    pour regrouper « ligne 3 » et « ligne 12 »."""
    return re.sub(r"\d+", "N", re.sub(r"[«\"].*?[»\"]", "«…»", w))


def lit(chemin):
    return [json.loads(l) for l in Path(chemin).read_text(encoding="utf-8").splitlines() if l.strip()]


def resume_condition(docs, sorties):
    par_id = {d["id"]: d for d in docs}
    if len(sorties) != len(docs) or {s["id"] for s in sorties} != set(par_id):
        raise ValueError("sorties et corpus ne couvrent pas les mêmes documents")
    types = collections.Counter()
    avert = collections.Counter()
    refus = collections.Counter()
    docs_masques = docs_avert = 0
    exemples = []
    for s in sorties:
        if "refus" in s:
            refus[(s["refus"], s.get("motif", ""))] += 1
            continue
        if s["entities"]:
            docs_masques += 1
            for e in s["entities"]:
                types[e["type"]] += 1
                if len(exemples) < 20:
                    t = par_id[s["id"]]["text"]
                    exemples.append((s["id"], par_id[s["id"]]["famille"],
                                     e["type"], t[e["start"]:e["end"]]))
        if s["warnings"]:
            docs_avert += 1
            for w in set(type_avertissement(x) for x in s["warnings"]):
                avert[w] += 1
    return {"documents": len(docs),
            "modifies": sum(1 for d in docs if d["modifie"]),
            "docs_masques": docs_masques, "masques_par_type": dict(types),
            "docs_avertis": docs_avert, "avertissements_par_type": dict(avert),
            "refus": {f"{k[0]} : {k[1]}".rstrip(" :"): v for k, v in refus.items()},
            "exemples": exemples}


def main():
    dossier = Path(sys.argv[1])
    noms = COMBINAISONS if "--cumul" in sys.argv[2:] else CONDITIONS
    for c in noms:
        r = resume_condition(lit(dossier / f"{c}.jsonl"), lit(dossier / f"{c}.out.jsonl"))
        print(f"{c} : {r['documents']} documents, {r['modifies']} modifiés ; "
              f"avec masquage {r['docs_masques']} {r['masques_par_type']} ; "
              f"avec avertissement {r['docs_avertis']} {r['avertissements_par_type']} ; "
              f"refus {r['refus']}")
        for ex in r["exemples"]:
            print(f"   exemple {ex}")


if __name__ == "__main__":
    main()
