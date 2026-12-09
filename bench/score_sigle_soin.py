#!/usr/bin/env python3
"""Scoreur du corpus « sigle du soin + mot » (P2-485).

D'apres des predictions au format de `run_redact_bench.dart` (donc
**`Ecluse.redact`**, ce que recoit le LLM). Les blancs ne comptent pas. Un mot
est « masque » des qu'un de ses caracteres est sous une detection, quel qu'en
soit le type.

Par famille et par position :

- familles `masque` : mots masques (gain) et mots en clair (fuite) ;
- familles `temoin` : mots masques, c'est-a-dire des **faux positifs** ;
  « en clair attendu » : le sigle suivi d'un jour, d'un mois ou d'un
  qualificatif n'est pas un etablissement (P2-463).

Avec `--pred-avant` (rejeu de la base sur le meme corpus), compte aussi, par
famille, les documents **moins masques** (mot masque avant, en clair apres :
ce que `bench/garde_couverture.sh` signale), **plus masques**, et les faux
positifs nouveaux des temoins avec le budget de la decision 88 (< 10 %). Le
code de sortie reste 0 : c'est une mesure, pas une garde.

N'imprime que des comptes, jamais un texte ni une valeur.

Usage :
    python3 score_sigle_soin.py --corpus c.jsonl --pred apres.jsonl \\
        [--pred-avant avant.jsonl]
"""

import argparse
import collections
import json

BUDGET = 0.10  # decision 88 : part de faux positifs nouveaux par famille


def couverts(pred):
    c = set()
    for p in pred.get("entities", []):
        c.update(range(p["start"], p["end"]))
    return c


def mot_masque(doc, cv):
    d, f = doc["mot"]
    return any(i in cv for i in range(d, f) if not doc["text"][i].isspace())


def compte(corpus, preds, preds_avant=None):
    stats = collections.defaultdict(collections.Counter)
    refus = 0
    for doc in corpus:
        pred = preds.get(doc["id"], {"entities": []})
        avant = (preds_avant or {}).get(doc["id"], {"entities": []})
        if pred.get("refuse") or avant.get("refuse"):
            refus += 1
            continue
        apres_m = mot_masque(doc, couverts(pred))
        avant_m = preds_avant is not None and mot_masque(doc, couverts(avant))
        for cle in (doc["famille"], f"{doc['famille']}/{doc['position']}"):
            c = stats[cle]
            c["documents"] += 1
            c["mot_masque"] += apres_m
            if preds_avant is not None:
                c["moins_masque"] += avant_m and not apres_m
                c["plus_masque"] += apres_m and not avant_m
    return stats, refus


def lignes(stats, refus, avec_avant, attendus):
    familles = sorted({k.split("/")[0] for k in stats},
                      key=lambda f: (attendus.get(f) != "masque", f))
    out = []
    for f in familles:
        c = stats[f]
        n = c["documents"]
        if attendus.get(f) == "masque":
            ligne = (f"{f} : {n} documents, {c['mot_masque']} mots masqués, "
                     f"{n - c['mot_masque']} en clair")
        else:
            ligne = (f"{f} (témoin) : {n} documents, {c['mot_masque']} faux "
                     "positifs")
        if avec_avant:
            ligne += (f" ; moins masqués : {c['moins_masque']}, plus "
                      f"masqués : {c['plus_masque']}")
            if attendus.get(f) != "masque":
                part = c["plus_masque"] / n if n else 0
                ligne += (f" ; faux positifs nouveaux {100 * part:.1f} % "
                          f"(budget < {100 * BUDGET:.0f} % : "
                          f"{'tenu' if part < BUDGET else 'DÉPASSÉ'})")
        out.append(ligne)
        for k in sorted(k for k in stats if k.startswith(f + "/")):
            s = stats[k]
            out.append(f"  {k.split('/')[1]} : {s['documents']} documents, "
                       f"{s['mot_masque']} mots masqués"
                       + (f", {s['moins_masque']} moins masqués"
                          if avec_avant else ""))
    total = sum(stats[f]["documents"] for f in familles)
    out.append(f"total : {total} documents jugés, {refus} refus "
               "(Ecluse.redact)")
    return out


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(ligne) for ligne in f if ligne.strip()]


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--corpus", required=True)
    p.add_argument("--pred", required=True)
    p.add_argument("--pred-avant")
    a = p.parse_args()
    corpus = lit(a.corpus)
    avant = ({d["id"]: d for d in lit(a.pred_avant)}
             if a.pred_avant else None)
    stats, refus = compte(corpus, {d["id"]: d for d in lit(a.pred)}, avant)
    attendus = {d["famille"]: d["attendu"] for d in corpus}
    print("\n".join(lignes(stats, refus, avant is not None, attendus)))


if __name__ == "__main__":
    main()
