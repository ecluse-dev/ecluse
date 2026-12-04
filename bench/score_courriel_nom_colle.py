#!/usr/bin/env python3
"""Scoreur des témoins « nom collé à un courriel » (P2-367).

D'après des prédictions au format de `run_redact_bench.dart` (donc
**`Ecluse.redact`**), pour chaque document : `courriel_en_clair` si au moins
un caractère non blanc du courriel n'est sous aucune détection (une fuite), et
`fragmente` si le courriel est couvert par plus d'une détection ou par une
autre qu'un `email` (type faux, rien ne fuit).

Usage :
    python3 score_courriel_nom_colle.py --corpus c.jsonl --pred p.jsonl
"""

import argparse
import collections
import json


def juge(doc, pred):
    texte = doc["text"]
    e = doc["entities"][0]
    preds = pred.get("entities", [])
    couverts = set()
    for p in preds:
        couverts.update(range(p["start"], p["end"]))
    sur = [p for p in preds if p["start"] < e["end"] and e["start"] < p["end"]]
    return {
        "courriel_en_clair": any(i not in couverts
                                 for i in range(e["start"], e["end"])
                                 if not texte[i].isspace()),
        "fragmente": len(sur) > 1 or any(p["type"] != "email" for p in sur),
    }


def mesure(corpus, pred):
    preds = {d["id"]: d for d in pred}
    total = collections.Counter()
    par_famille = collections.defaultdict(collections.Counter)
    for doc in corpus:
        r = juge(doc, preds[doc["id"]])
        for c in (total, par_famille[doc["famille"]]):
            c["documents"] += 1
            c["courriel_en_clair"] += r["courriel_en_clair"]
            c["fragmente"] += r["fragmente"]
    return total, par_famille


def affiche(total, par_famille):
    print(f"courriel collé à un nom : {total['documents']} documents, "
          f"{total['courriel_en_clair']} courriel(s) en partie en clair, "
          f"{total['fragmente']} fragmenté(s) ou de type faux")
    for f in sorted(par_famille):
        c = par_famille[f]
        print(f"  famille={f} : {c['courriel_en_clair']} / {c['documents']} "
              f"en partie en clair, {c['fragmente']} fragmenté(s)")


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", required=True)
    ap.add_argument("--pred", required=True)
    args = ap.parse_args()
    affiche(*mesure(charge(args.corpus), charge(args.pred)))


if __name__ == "__main__":
    main()
