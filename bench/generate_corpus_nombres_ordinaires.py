#!/usr/bin/env python3
"""Témoin « nombres ordinaires de 9 et 11 chiffres avec une lettre d'OCR » (P2-837).

Mesure le coût de la règle W de `agent/specs/P2-824.md` (FINESS, RPPS ou SIREN
lu avec une lettre d'OCR et sans libellé) : des nombres de neuf ou onze
chiffres **tirés au hasard** (références de commande, de lot, de facture, de
pièce), sans donnée personnelle, avec au moins une lettre d'OCR. Un nombre
tiré au hasard a une chance sur dix d'avoir une clé de Luhn juste : aucune
clé n'est filtrée ici, c'est le point.

Chaque document a une `ecriture` : `usuelle` (neuf : collé, 3-3-3 ou 2-3-3-1 ;
onze : collé ou 5-5-1, séparés par des blancs : ce que lit la règle W) ou
`autre` (4-4-1, 3-6, 2-3-3-3, 4-4-3, 4-5 : jamais lues). La part d'écritures
usuelles est fixée par le générateur (60 % neuf chiffres, 50 % onze) : elle est
un choix du témoin, pas une fréquence observée. `entities` est toujours vide :
toute prédiction est un masquage en trop.

Usage :
    python3 generate_corpus_nombres_ordinaires.py --n 1000 --seed 42 --out flou/corpus_nombres_ordinaires.jsonl
"""

import argparse
import json
import random

ECRITURES = {
    9: {"usuelle": [(9,), (3, 3, 3), (2, 3, 3, 1)],
        "autre": [(4, 4, 1), (3, 6), (4, 5)]},
    11: {"usuelle": [(11,), (5, 5, 1)],
         "autre": [(2, 3, 3, 3), (4, 4, 3), (3, 4, 4)]},
}
PART_USUELLE = {9: 0.6, 11: 0.5}

PHRASES = {
    "commande": ["Commande {v} expédiée, colis suivi sous la référence indiquée.",
                 "Bon de commande n° {v} à rapprocher de la facture."],
    "lot": ["Lot {v} reçu, contrôle visuel effectué.",
            "Le lot {v} est mis en quarantaine jusqu'à vérification."],
    "facture": ["Facture {v} réglée par virement le mois dernier.",
                "Avoir {v} émis pour le retour de marchandise."],
    "piece": ["Numéro de pièce {v} gravé sur le capot, côté droit.",
              "Pièce détachée {v} commandée auprès du fournisseur."],
}


def abime(chiffres, rng):
    """Remplace au moins un 0 ou un 1 par O, o, l ou I ; None si aucun."""
    pos = [i for i, c in enumerate(chiffres) if c in "01"]
    if not pos:
        return None
    choisies = {rng.choice(pos)} | {p for p in pos if rng.random() < 0.5}
    sortie = []
    for i, c in enumerate(chiffres):
        if i not in choisies:
            sortie.append(c)
        elif c == "0":
            sortie.append(rng.choice("Oo"))
        else:
            sortie.append(rng.choice("lI"))
    return "".join(sortie)


def groupe(s, tailles):
    morceaux, i = [], 0
    for t in tailles:
        morceaux.append(s[i:i + t])
        i += t
    return " ".join(morceaux)


def document(longueur, famille, rng):
    while True:
        chiffres = "".join(rng.choice("0123456789") for _ in range(longueur))
        lettre = abime(chiffres, rng)
        if lettre is not None:
            break
    usuelle = rng.random() < PART_USUELLE[longueur]
    nom = "usuelle" if usuelle else "autre"
    valeur = groupe(lettre, rng.choice(ECRITURES[longueur][nom]))
    return {"text": rng.choice(PHRASES[famille]).format(v=valeur),
            "entities": [], "longueur": longueur, "famille": famille,
            "ecriture": nom}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--n", type=int, default=1000,
                   help="documents par longueur (9 et 11)")
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", required=True)
    a = p.parse_args()
    rng = random.Random(a.seed)
    familles = list(PHRASES)
    docs = [document(longueur, familles[i % len(familles)], rng)
            for longueur in (9, 11) for i in range(a.n)]
    for i, d in enumerate(docs):
        d["id"] = i
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} documents -> {a.out}")


if __name__ == "__main__":
    main()
