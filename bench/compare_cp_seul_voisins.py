#!/usr/bin/env python3
"""Compare deux sorties de `mesure_cp_seul_voisins.dart` (P2-375, décision 59).

Pour chaque document du corpus de voisins : une valeur sensible est « en
clair » si elle apparaît telle quelle dans le texte masqué. Régression =
en clair sur la branche, masquée sur `main`. Gain = l'inverse. Les « mots
courants » (`mots`) sont comptés à part : leur passage en clair est le but.

Usage : compare_cp_seul_voisins.py corpus.jsonl main.jsonl branche.jsonl
Sortie : comptes par famille, puis les identifiants des documents en
régression (jamais leur texte).
"""
import collections
import json
import sys


def lire(p):
    with open(p, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def clair(doc, masque):
    return {(s["famille"], s["valeur"]) for s in doc["sensibles"]
            if s["valeur"] in masque}


def compare(corpus, base, tete):
    reg, gain = collections.Counter(), collections.Counter()
    ids = []
    mots_dem, mots_clair, restore_ko = 0, 0, 0
    for d, b, t in zip(corpus, base, tete):
        assert d["id"] == b["id"] == t["id"]
        cb, ct = clair(d, b["masked"]), clair(d, t["masked"])
        for fam, _ in ct - cb:
            reg[fam] += 1
        for fam, _ in cb - ct:
            gain[fam] += 1
        if ct - cb:
            ids.append(d["id"])
        for m in d["mots"]:
            mots_dem += 1
            if m in t["masked"] and m not in b["masked"]:
                mots_clair += 1
        restore_ko += not t["restore_ok"]
    return reg, gain, ids, mots_dem, mots_clair, restore_ko


def main():
    corpus, base, tete = (lire(a) for a in sys.argv[1:4])
    reg, gain, ids, md, mc, rk = compare(corpus, base, tete)
    print(f"documents : {len(corpus)}")
    print(f"régressions (valeur masquée sur main, en clair sur la branche) : "
          f"{sum(reg.values())} {dict(reg)}")
    print(f"gains (en clair sur main, masquée sur la branche) : "
          f"{sum(gain.values())} {dict(gain)}")
    print(f"mots courants devenus lisibles : {mc} sur {md}")
    print(f"restaurations fausses sur la branche : {rk}")
    if ids:
        print("documents en régression :", " ".join(ids[:200]))


if __name__ == "__main__":
    main()
