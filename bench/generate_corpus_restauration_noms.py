#!/usr/bin/env python3
"""Corpus de restauration de noms partagés (P2-408).

Chaque document mêle 2 à 4 mentions d'un même patronyme sous des formes
différentes (« Hugo Roux », « Famille Roux », « Mme Roux », « Roux, Hugo »,
listes de prénoms…) : c'est ce qui faisait partager un jeton à deux mentions
avant P2-400. La mesure est `restore_ok` de `mesure_cp_seul_voisins.dart`
(`Ecluse.restore(masqué, correspondance) == texte`).

Données entièrement synthétiques, graine fixe, aucune dépendance au réseau.

Usage :
    python3 generate_corpus_restauration_noms.py --seed 42 --n 6000 --out r.jsonl
"""

import argparse
import json
import random

PRENOMS = ["Hugo", "Albane", "Joris", "Maëlle", "Ysaline", "Pierre", "Rose", "Louis"]
NOMS = ["Roux", "Querlin", "Tessier", "Martin", "Durand", "Bernard", "Petit", "Lemoine"]
FORMES = [
    "{p} {n}", "Famille {n}", "Mme {n}", "M. {p} {n}", "{n} {p}", "{n}, {p}",
    "Dr {n}", "les {n}", "{p} {n} et {p2} {n}", "{p}, {p2} et {p3} {n}",
    "M. {n}", "{n}", "{p}", "la famille {n}", "Mme {p} {n}", "{N} {p}",
    "Mme {n} et M. {p} {n}",
]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=6000)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    r = random.Random(a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for i in range(a.n):
            n = r.choice(NOMS)
            p = r.sample(PRENOMS, 3)
            k = r.sample(range(len(FORMES)), r.randint(2, 4))
            formes = [FORMES[j] for j in k]
            parts = [x.format(p=p[0], p2=p[1], p3=p[2], n=n, N=n.upper()) for x in formes]
            texte = " ; ".join(parts) + " ont été vus au service. " + r.choice(
                ["", "Contact : 03 81 12 34 56.", ""])
            f.write(json.dumps({"id": f"rs-{i:05d}", "text": texte, "formes": formes},
                               ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
