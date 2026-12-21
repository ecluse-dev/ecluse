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

PAIRES = [
    "secrétariat médical", "équipe mobile", "accueil central", "pharmacie hospitalière",
    "cabinet médical", "bureau central", "standard général", "unité mobile",
    "plateforme régionale", "médecin traitant", "assistante sociale", "kinésithérapeute libéral",
    "ambulance privée", "taxi conventionné", "mairie annexe", "guichet unique",
    "pôle emploi", "centre médico-psychologique", "service technique", "comptabilité générale",
    "direction générale", "cellule crise", "ligne directe", "permanence téléphonique",
    "laboratoire central", "banque alimentaire", "maison départementale", "association tutélaire",
    "ergothérapeute libérale", "diététicienne hospitalière", "agence postale", "syndic bénévole",
]
# Mots d'usage ABSENTS de la liste fermée du détecteur (jeu « hors_liste ») :
# le sur-masquage résiduel que la liste ne couvre pas.
PAIRES_HORS_LISTE = [
    "salle commune", "atelier cuisine", "jardin partagé", "foyer résidence",
    "lingerie interne", "service cuisine", "pôle gériatrie", "infirmerie nuit",
    "salle réunion", "magasin matériel", "hall entrée", "cantine scolaire",
    "médiathèque municipale", "piscine couverte", "garage voisin", "boulangerie voisine",
]
DEBUTS = ["", "il faut ", "à ", "pensez à ", "merci de ", "penser à "]
FINS = [" demain.", " avant midi.", " dès que possible.", " ce matin.", " pour confirmer."]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=400)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", required=True)
    ap.add_argument("--jeu", choices=("liste", "hors_liste"), default="liste")
    a = ap.parse_args()
    rng = random.Random(a.seed)
    paires = PAIRES if a.jeu == "liste" else PAIRES_HORS_LISTE
    with open(a.out, "w", encoding="utf-8") as f:
        for i in range(a.n):
            texte = rng.choice(DEBUTS) + "contacter " + rng.choice(paires) + rng.choice(FINS)
            if rng.random() < 0.5:
                texte = texte.upper()
            f.write(json.dumps({"id": i, "text": texte, "entities": []}, ensure_ascii=False) + "\n")
    print(f"{a.out} : {a.n} documents")


if __name__ == "__main__":
    main()
