#!/usr/bin/env python3
"""Score du témoin « nombres ordinaires » (P2-837) : masquages en trop.

Chemin mesuré : celui des prédictions fournies (`run_redact_bench.dart` =
`Ecluse.redact`, ce que reçoit le LLM). Compte les documents où au moins une
prédiction apparaît (le corpus n'a aucune entité annotée), par longueur et par
écriture. Avec `--pred-avant`, compte aussi les documents masqués **en plus**
(masqués après, pas avant) et ceux masqués en moins. Ne lit ni n'imprime aucun
texte.

Usage :
    python3 score_nombres_ordinaires.py --corpus flou/corpus_nombres_ordinaires.jsonl \
        --pred flou/pred_nombres_apres.jsonl [--pred-avant flou/pred_nombres_avant.jsonl]
"""

import argparse
import collections
import json


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def predit(preds, doc_id):
    return bool(preds[doc_id].get("entities"))


def score(corpus, apres, avant=None):
    """Retourne {(longueur, ecriture): [documents, masqués, en plus, en moins]}."""
    sortie = collections.defaultdict(lambda: [0, 0, 0, 0])
    for doc in corpus:
        cle = (doc["longueur"], doc["ecriture"])
        ligne = sortie[cle]
        ap = predit(apres, doc["id"])
        ligne[0] += 1
        ligne[1] += ap
        if avant is not None:
            av = predit(avant, doc["id"])
            ligne[2] += ap and not av
            ligne[3] += av and not ap
    return sortie


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--corpus", required=True)
    p.add_argument("--pred", required=True)
    p.add_argument("--pred-avant")
    a = p.parse_args()
    corpus = lit(a.corpus)
    apres = {d["id"]: d for d in lit(a.pred)}
    avant = {d["id"]: d for d in lit(a.pred_avant)} if a.pred_avant else None
    s = score(corpus, apres, avant)
    total = [0, 0, 0, 0]
    for (longueur, ecriture), l in sorted(s.items()):
        print(f"{longueur} chiffres, écriture {ecriture} : {l[1]} / {l[0]} "
              f"masqués à tort, {l[2]} en plus, {l[3]} en moins")
        total = [x + y for x, y in zip(total, l)]
    print(f"TOTAL nombres ordinaires : {total[1]} / {total[0]} masqués à tort, "
          f"{total[2]} en plus, {total[3]} en moins")


if __name__ == "__main__":
    main()
