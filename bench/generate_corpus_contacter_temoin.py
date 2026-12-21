#!/usr/bin/env python3
"""Témoin « contacter + deux mots d'usage » (P2-835) : aucune donnée personnelle.

Mesure les faux positifs que la règle « deux mots derrière contacter » ajoute :
chaque document contient « contacter » suivi de deux mots courants (service,
lieu, fonction) qui ne sont PAS des noms. Aucune entité annotée : tout masque
« nom » est un masquage à tort. Données synthétiques, graine explicite.

    python3 bench/generate_corpus_contacter_temoin.py --n 400 --seed 42 \
        --out bench/flou/corpus_contacter_temoin.jsonl
"""
import argparse
import json
import random

# Jeux de paires « contacter + deux mots qui ne sont pas un nom » (tout masque
# « nom » est un masquage à tort). Reprise de P2-835 : un jeu par cause de
# sur-masquage, pour dire ce que la règle coûte et d'où vient le reste.
JEUX = {
    # Paires dont un mot est dans la liste fermée sans homonyme du détecteur.
    "liste": [
        "secrétariat médical", "équipe mobile", "accueil central", "pharmacie hospitalière",
        "cabinet médical", "standard général", "service technique", "direction générale",
        "ligne directe", "banque alimentaire", "maison départementale", "laboratoire central",
        "assistante sociale", "kinésithérapeute libéral", "ambulance privée", "taxi conventionné",
    ],
    # Mots d'usage ABSENTS des listes, sans équivalent dans le fichier INSEE : ce
    # que la règle masque encore faute de lexique du français.
    "hors_liste": [
        "lingerie interne", "atelier cuisine", "pôle gériatrie", "infirmerie nuit",
        "médiathèque municipale", "piscine couverte", "garage voisin", "boulangerie voisine",
        "cantine scolaire", "magasin matériel", "hall entrée", "salle réunion",
        "gare routière", "cuisine centrale", "jardin partagé", "foyer résidence",
    ],
    # Deux mots d'usage dont un patronyme INSEE : écartés seulement si les deux
    # sont des mots d'usage connus.
    "homonymes": [
        "salle commune", "centre ville", "bureau annexe", "maison garde",
        "mairie annexe", "hall entrée", "gare ville", "foyer cuisine",
    ],
    "sigles": [
        "ars bfc", "cnil france", "dsi interne", "hdj adultes", "ddcs jura", "hdj psy",
        "cmp adultes", "chu nord", "sdis doubs", "drh siège",
    ],
    "communes": [
        "belfort gare", "ornans bourg", "luxeuil bains", "vesoul centre", "pontarlier gare",
        "dole ville", "morteau mairie", "lons gare",
    ],
}
DEBUTS = ["", "il faut ", "à ", "pensez à ", "merci de ", "penser à "]
FINS = [" demain.", " avant midi.", " dès que possible.", " ce matin.", " pour confirmer."]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=400)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", required=True)
    ap.add_argument("--jeu", choices=tuple(JEUX), default="liste")
    a = ap.parse_args()
    rng = random.Random(a.seed)
    paires = JEUX[a.jeu]
    with open(a.out, "w", encoding="utf-8") as f:
        for i in range(a.n):
            texte = rng.choice(DEBUTS) + "contacter " + rng.choice(paires) + rng.choice(FINS)
            if rng.random() < 0.5:
                texte = texte.upper()
            f.write(json.dumps({"id": i, "text": texte, "entities": []}, ensure_ascii=False) + "\n")
    print(f"{a.out} : {a.n} documents")


if __name__ == "__main__":
    main()
