#!/usr/bin/env python3
"""Scoreur du corpus « identifiant groupé précédé d'un nombre » (P2-381).

Pour chaque document, d'après des prédictions au format de
`run_redact_bench.dart` (donc **`Ecluse.redact`**, ce que reçoit le LLM, et non
le moteur seul) :

- `refuse` : le document a été refusé (rien n'est envoyé) : pas une fuite ;
- `en_clair_tout` : aucun chiffre de l'identifiant n'est sous une détection ;
- `en_clair_partie` : au moins un chiffre, mais pas tous, est sous une
  détection (les autres chiffres restent lisibles) ;
- `couvert` : tous les chiffres sont sous une détection, quel qu'en soit le
  type ;
- `type_juste` : couvert, et toute détection qui touche l'identifiant porte
  son type ;
- `avant_masque` : une détection touche le nombre ou la date qui précède.

Un caractère « en clair » (chiffre, ou lettre 2A/2B d'un NIR corse) est un
caractère de l'identifiant que ne recouvre aucune entité : c'est ce que lirait
le LLM. Les séparateurs (espaces, points) ne comptent pas. Aucune valeur tirée d'un texte n'est affichée.

Usage :
    python3 score_identifiant_groupe.py --corpus c.jsonl --pred p.jsonl
"""

import argparse
import collections
import json

AXES = ("type_id", "format", "avant", "separateur", "contexte")


def juge(doc, pred):
    """Rend un dict de résultats pour un document."""
    if pred.get("refuse"):
        return {"refuse": True, "en_clair_tout": False,
                "en_clair_partie": False, "couvert": True,
                "type_juste": True, "avant_masque": False,
                "types_predits": [], "chiffres_clair": 0}
    texte = doc["text"]
    e = doc["entities"][0]
    a = doc["avant_pos"]
    preds = pred.get("entities", [])
    couverts = set()
    for p in preds:
        couverts.update(range(p["start"], p["end"]))
    chiffres = [i for i in range(e["start"], e["end"]) if texte[i].isalnum()]
    clair = [i for i in chiffres if i not in couverts]

    def touche(p, x, y):
        return p["start"] < y and x < p["end"]

    sur_id = [p for p in preds if touche(p, e["start"], e["end"])]
    couvert = not clair
    return {
        "refuse": False,
        "en_clair_tout": len(clair) == len(chiffres),
        "en_clair_partie": 0 < len(clair) < len(chiffres),
        "couvert": couvert,
        "type_juste": couvert and all(p["type"] == e["type"] for p in sur_id),
        "avant_masque": any(touche(p, a["start"], a["end"]) for p in preds),
        "types_predits": sorted({p["type"] for p in sur_id}),
        "chiffres_clair": len(clair),
    }


def mesure(corpus, pred):
    """Rend (total, par_axe, par_famille). `par_famille` croise type, format,
    avant, séparateur et contexte ; `par_axe` ne garde qu'un axe."""
    preds = {d["id"]: d for d in pred}
    total = collections.Counter()
    par_axe = {a: collections.defaultdict(collections.Counter) for a in AXES}
    par_famille = collections.defaultdict(collections.Counter)
    for doc in corpus:
        r = juge(doc, preds[doc["id"]])
        cles = ("refuse", "en_clair_tout", "en_clair_partie", "couvert",
                "type_juste", "avant_masque")
        total["documents"] += 1
        for k in cles:
            total[k] += r[k]
        total["chiffres_clair"] += r["chiffres_clair"]
        cibles = [par_axe[a][doc[a]] for a in AXES]
        cibles.append(par_famille[(doc["type_id"], doc["format"], doc["avant"])])
        for c in cibles:
            c["documents"] += 1
            for k in ("refuse", "en_clair_tout", "en_clair_partie",
                      "type_juste"):
                c[k] += r[k]
    return total, par_axe, par_famille


def pct(a, b):
    return f"{100 * a / b:.1f} %" if b else "-"


def affiche(total, par_axe, par_famille):
    n = total["documents"]
    print(f"identifiant groupé : {n} documents, {total['en_clair_tout']} "
          f"identifiant(s) entièrement en clair, {total['en_clair_partie']} "
          f"en partie, {total['refuse']} refus, "
          f"{n - total['type_juste']} type(s) faux ou non couvert(s)")
    for a in AXES:
        for v in sorted(par_axe[a]):
            c = par_axe[a][v]
            print(f"  {a}={v} : {c['en_clair_tout']} en clair, "
                  f"{c['en_clair_partie']} en partie / {c['documents']} "
                  f"({pct(c['en_clair_tout'] + c['en_clair_partie'], c['documents'])})")
    print("  par famille (type, format, avant) :")
    for cle, c in sorted(par_famille.items(),
                         key=lambda x: (-(x[1]["en_clair_tout"]
                                          + x[1]["en_clair_partie"]), x[0])):
        if c["en_clair_tout"] + c["en_clair_partie"]:
            print(f"    {'/'.join(cle)} : {c['en_clair_tout']} en clair, "
                  f"{c['en_clair_partie']} en partie / {c['documents']}")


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
