#!/usr/bin/env python3
"""Scoreur du corpus « prénom devant un patronyme » (P2-406).

D'apres des predictions au format de `run_redact_bench.dart`, donc
**`Ecluse.redact`** (ce que recoit le LLM). Une mention (prenom ou patro) est
« en clair » si un de ses caracteres n'est sous aucune detection, quel qu'en
soit le type. Par forme, suite et type de prenom : mentions de prenom et de
patronyme en clair ; documents ou le prenom seul est en clair (patronyme
masque : la fuite de #725), ou le patronyme seul, ou les deux, ou aucun.
Groupe temoin : documents ou une detection existe (masquage a tort).
N'imprime que des comptes ; `--exemples N` ajoute le texte masque des N
premiers documents en defaut par forme (synthetiques).

Usage :
    python3 score_prenom_devant_nom.py --corpus c.jsonl --pred p.jsonl
        [--exemples N]
"""

import argparse
import collections
import json

AXES = ("forme", "forme x prenom", "suite", "prenom", "tout")
CLASSES = ("prenom_seul", "patro_seul", "les_deux", "aucun")


def mention_en_clair(texte, m, couverts):
    return any(not texte[i].isspace() and i not in couverts
               for i in range(m["start"], m["end"]))


def juge(doc, pred):
    """Rend (prenoms en clair, prenoms, patros en clair, patros, classe)."""
    couverts = set()
    for p in pred.get("entities", []):
        couverts.update(range(p["start"], p["end"]))
    tot = collections.Counter()
    clair = collections.Counter()
    for m in doc["mentions"]:
        tot[m["type"]] += 1
        clair[m["type"]] += mention_en_clair(doc["text"], m, couverts)
    pr, pa = clair["prenom"] > 0, clair["patro"] > 0
    classe = ("les_deux" if pr and pa else "prenom_seul" if pr else
              "patro_seul" if pa else "aucun")
    return clair["prenom"], tot["prenom"], clair["patro"], tot["patro"], classe


def masque(doc, pred):
    texte = doc["text"]
    for p in sorted(pred.get("entities", []), key=lambda p: -p["start"]):
        texte = (texte[:p["start"]] + f"[{p['type'].upper()}]"
                 + texte[p["end"]:])
    return texte.replace("\n", "⏎")


def compte(corpus, preds):
    stats = collections.defaultdict(collections.Counter)
    exemples = collections.defaultdict(list)
    temoins = collections.Counter()
    refus = 0
    for doc in corpus:
        pred = preds.get(doc["id"])
        if pred is None:
            raise SystemExit(f"prediction absente pour le document {doc['id']}")
        if pred.get("refuse"):
            refus += 1
            continue
        if doc["groupe"] == "temoin":
            temoins["documents"] += 1
            temoins["masques_a_tort"] += bool(pred.get("entities"))
            if pred.get("entities"):
                exemples["temoin"].append((doc, pred))
            continue
        pc, pt, ac, at, classe = juge(doc, pred)
        if classe != "aucun":
            exemples[doc["forme"]].append((doc, pred))
        for axe in AXES:
            valeur = ("tout" if axe == "tout" else
                      f"{doc['forme']} / {doc['prenom']}"
                      if axe == "forme x prenom" else doc[axe])
            c = stats[(axe, valeur)]
            c["documents"] += 1
            c["prenoms"] += pt
            c["prenoms_clair"] += pc
            c["patros"] += at
            c["patros_clair"] += ac
            c[classe] += 1
    return stats, temoins, refus, exemples


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--corpus", required=True)
    p.add_argument("--pred", required=True)
    p.add_argument("--exemples", type=int, default=0)
    a = p.parse_args()
    corpus = lit(a.corpus)
    preds = {d["id"]: d for d in lit(a.pred)}
    stats, temoins, refus, exemples = compte(corpus, preds)
    print(f"prénom devant patronyme (Ecluse.redact) : {len(corpus)} "
          f"documents, {refus} refus.")
    print("Prénoms et patronymes : mentions en clair / mentions. "
          "Classes : documents.")
    for axe in AXES:
        print(f"\n== par {axe} ==")
        print(f"{'':30} {'docs':>5} {'prénoms':>9} {'patros':>9} "
              + " ".join(f"{k:>12}" for k in CLASSES))
        for (ax, val), c in sorted(stats.items()):
            if ax != axe:
                continue
            print(f"{val:30} {c['documents']:>5} "
                  f"{c['prenoms_clair']:>4}/{c['prenoms']:<4} "
                  f"{c['patros_clair']:>4}/{c['patros']:<4} "
                  + " ".join(f"{c[k]:>12}" for k in CLASSES))
    print(f"\n== témoin (mots courants, aucune personne) ==\n"
          f"{temoins['masques_a_tort']} masqués à tort sur "
          f"{temoins['documents']} documents")
    if a.exemples:
        print("\n== exemples (texte masqué) ==")
        for forme, liste in sorted(exemples.items()):
            for doc, pred in liste[:a.exemples]:
                print(f"[{forme}/{doc['suite']}/{doc['prenom']}] "
                      f"{masque(doc, pred)}")


if __name__ == "__main__":
    main()
