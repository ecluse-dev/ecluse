#!/usr/bin/env python3
"""D'où viennent les masquages à tort sur les témoins OCR (P2-858).

Lit un corpus et les prédictions d'`Ecluse.redact` (`run_redact_bench.dart
--confiance`), ne garde que les documents **sans aucune entité annotée**, et
compte leurs prédictions par lettre relue (O/o, l, I) et par contexte. Aucun
corpus n'est modifié ; la sortie ne contient que des comptes, jamais un texte.

Contexte : le champ `famille` du corpus s'il existe, sinon les deux premiers
mots du document, écrits sans chiffres ; les gabarits des corpus témoins
étant synthétiques, ces mots ne désignent personne.

Une prédiction est dite « lecture OCR » quand sa portion contient au moins une
lettre O, o, l ou I : les détecteurs stricts exigent des chiffres. La sortie
`run_redact_bench` ne porte pas la provenance, d'où cette règle de lecture.

Usage :
    python3 analyse_faux_positifs_ocr.py CORPUS:PREDICTIONS [CORPUS:PREDICTIONS …]
"""

import argparse
import json
import re
import sys
from collections import Counter

LETTRES = (("O/o", "Oo"), ("l", "l"), ("I", "I"))


def lettres_de(portion):
    """Ensemble des lettres relues présentes, p. ex. « O/o+I »."""
    vues = [nom for nom, car in LETTRES if any(c in portion for c in car)]
    return "+".join(vues) if vues else "aucune"


def contexte_de(doc):
    if doc.get("famille"):
        return doc["famille"]
    mots = re.findall(r"[^\W\d_]{2,}", doc["text"])[:2]
    return " ".join(mots) or "(aucun mot)"


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return {d["id"]: d for d in map(json.loads, filter(str.strip, f))}


def analyse(corpus, preds):
    """Comptes sur les documents témoins (sans entité annotée)."""
    temoins = [i for i, d in corpus.items() if not d.get("entities")]
    absents = [i for i in temoins if i not in preds]
    if absents:
        raise ValueError(f"{len(absents)} documents témoins sans prédiction")
    r = {"temoins": len(temoins), "touches": 0, "ocr": 0, "autres": Counter(),
         "lettre": Counter(), "contexte": Counter(), "type": Counter(),
         "docs_contexte": Counter(), "n_contexte": Counter()}
    for i in temoins:
        doc = corpus[i]
        ctx = contexte_de(doc)
        r["n_contexte"][ctx] += 1
        entites = preds[i].get("entities", [])
        if entites:
            r["touches"] += 1
            r["docs_contexte"][ctx] += 1
        for e in entites:
            portion = doc["text"][e["start"]:e["end"]]
            lettres = lettres_de(portion)
            if lettres == "aucune":
                r["autres"][e["type"]] += 1
                continue
            r["ocr"] += 1
            r["lettre"][lettres] += 1
            r["type"][e["type"]] += 1
            r["contexte"][ctx] += 1
    return r


def imprime(nom, r):
    print(f"## {nom} : {r['touches']} / {r['temoins']} documents témoins avec "
          f"une prédiction ; {r['ocr']} entités en lecture OCR")
    for titre, cle in (("lettres relues", "lettre"), ("type", "type"),
                       ("autres (sans lettre relue)", "autres")):
        print(f"  {titre} : " + (", ".join(
            f"{k} {v}" for k, v in sorted(r[cle].items(),
                                          key=lambda kv: (-kv[1], kv[0])))
            or "rien"))
    print("  contexte (documents touchés / témoins du contexte) :")
    for ctx, v in sorted(r["docs_contexte"].items(),
                         key=lambda kv: (-kv[1], kv[0]))[:12]:
        print(f"    {ctx} : {v} / {r['n_contexte'][ctx]}")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("couples", nargs="+", help="CORPUS:PREDICTIONS")
    args = ap.parse_args(argv)
    for couple in args.couples:
        corpus, preds = couple.split(":", 1)
        try:
            r = analyse(charge(corpus), charge(preds))
        except (OSError, ValueError, KeyError) as e:
            print(f"ÉCHEC : {type(e).__name__}", file=sys.stderr)
            return 1
        imprime(preds.rsplit("/", 1)[-1], r)
    return 0


if __name__ == "__main__":
    sys.exit(main())
