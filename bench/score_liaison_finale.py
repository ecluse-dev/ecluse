#!/usr/bin/env python3
"""Scoreur du balayage « liaison finale suivie d'un nom » (P2-352).

D'apres des predictions au format de `run_redact_bench.dart` (donc
**`Ecluse.redact`**, ce que recoit le LLM). Les blancs ne comptent pas.

- **voisin en clair** (fuite, principe 0) : documents dont au moins un
  caractere non blanc du nom ou de l'etablissement voisin n'est sous aucune
  detection ; le compte de caracteres en clair est donne aussi ;
- **adresse en clair** (garde-fou) : documents dont au moins un caractere de
  l'adresse annotee n'est sous aucune detection.

N'imprime que des comptes, jamais un texte.

Usage :
    python3 score_liaison_finale.py --corpus c.jsonl --pred p.jsonl
"""

import argparse
import collections
import json

AXES = ("famille", "ecriture", "liaison", "cadre")


def utiles(texte, debut, fin):
    return [i for i in range(debut, fin) if not texte[i].isspace()]


def juge(doc, pred):
    """Rend (caracteres de voisin en clair, adresse en clair ?)."""
    texte = doc["text"]
    couverts = set()
    for p in pred.get("entities", []):
        couverts.update(range(p["start"], p["end"]))
    voisin = sum(1 for i in utiles(texte, *doc["voisin"]) if i not in couverts)
    clair = False
    if doc["entities"]:
        e = doc["entities"][0]
        clair = any(i not in couverts
                    for i in utiles(texte, e["start"], e["end"]))
    return voisin, clair


def compte(corpus, preds):
    stats = collections.defaultdict(collections.Counter)
    refus = 0
    for doc in corpus:
        pred = preds.get(doc["id"], {"entities": []})
        if pred.get("refuse"):
            refus += 1
            continue
        voisin, clair = juge(doc, pred)
        for axe in ("tout",) + AXES:
            c = stats[(axe, doc[axe] if axe != "tout" else "")]
            c["documents"] += 1
            c["voisin_clair"] += voisin > 0
            c["caracteres_clair"] += voisin
            c["adresse_clair"] += clair
    return stats, refus


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(ligne) for ligne in f if ligne.strip()]


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--corpus", required=True)
    p.add_argument("--pred", required=True)
    a = p.parse_args()
    stats, refus = compte(lit(a.corpus), {d["id"]: d for d in lit(a.pred)})
    t = stats[("tout", "")]
    print(f"liaison finale : {t['documents']} documents, "
          f"{t['voisin_clair']} à voisin en partie en clair "
          f"({t['caracteres_clair']} caractères), {t['adresse_clair']} "
          f"adresse(s) en partie en clair, {refus} refus (Ecluse.redact)")
    for axe in AXES:
        for (a_, v), c in sorted(stats.items()):
            if a_ == axe:
                print(f"  {axe}={v} : {c['voisin_clair']} / {c['documents']} "
                      f"documents à voisin en clair, {c['adresse_clair']} "
                      f"adresse(s) en clair")


if __name__ == "__main__":
    main()
