#!/usr/bin/env python3
"""Scoreur des témoins « identifiant suivi d'un nombre ordinaire » (P2-366).

D'après des prédictions au format de `run_redact_bench.dart` (donc
**`Ecluse.redact`**, ce que reçoit le LLM), pour chaque document :

- `suite_masquee` : au moins un chiffre de la suite (le nombre ordinaire) est
  sous une détection : un sur-masquage, l'objet de la mesure ;
- `id_en_clair` : au moins un caractère non blanc de l'identifiant n'est sous
  aucune détection : une fuite.

Usage :
    python3 score_morceau_ecarte.py --corpus c.jsonl --pred p.jsonl
"""

import argparse
import collections
import json


def juge(doc, pred):
    texte = doc["text"]
    couverts = set()
    for p in pred.get("entities", []):
        couverts.update(range(p["start"], p["end"]))
    e = doc["entities"][0]
    s = doc["suite"]
    chiffres_suite = [] if s is None else [
        i for i in range(s["start"], s["end"]) if texte[i].isdigit()]
    return {
        "suite_masquee": any(i in couverts for i in chiffres_suite),
        "id_en_clair": any(i not in couverts
                           for i in range(e["start"], e["end"])
                           if not texte[i].isspace()),
    }


def mesure(corpus, pred):
    preds = {d["id"]: d for d in pred}
    total = collections.Counter()
    par_famille = collections.defaultdict(collections.Counter)
    for doc in corpus:
        r = juge(doc, preds[doc["id"]])
        total["documents"] += 1
        par_famille[doc["famille"]]["documents"] += 1
        for k in ("suite_masquee", "id_en_clair"):
            total[k] += r[k]
            par_famille[doc["famille"]][k] += r[k]
    return total, par_famille


def affiche(total, par_famille):
    print(f"morceau écarté : {total['documents']} documents, "
          f"{total['suite_masquee']} nombre(s) ordinaire(s) masqué(s) à tort, "
          f"{total['id_en_clair']} identifiant(s) en clair")
    for f in sorted(par_famille):
        c = par_famille[f]
        print(f"  famille={f} : {c['suite_masquee']} / {c['documents']} "
              f"nombre(s) masqué(s) à tort, {c['id_en_clair']} identifiant(s) "
              f"en clair")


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
