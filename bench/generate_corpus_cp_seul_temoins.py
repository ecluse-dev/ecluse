#!/usr/bin/env python3
"""Corpus TEMOIN « nombre a cinq chiffres seul sur sa ligne » (P2-368).

Des documents multilignes ordinaires (tableaux, scores, montants, numeros de
dossier, resultats) ou un nombre de cinq chiffres occupe **seul** une ligne,
suivie d'une ligne qui commence par un mot a majuscule (« Score :⏎12345⏎Bon »).
Ce n'est **pas** un code postal : aucune entite n'est annotee
(`"entities": []`), toute adresse predite est un faux positif. La regle
« code postal seul sur sa ligne, puis commune » (P2-363) prenait ces formes
pour une adresse quand la ligne d'avant finissait par « : », contenait un
chiffre, ou quand le nombre ouvrait le texte (rapport de la sonde sur #660 :
13 temoins sur 28).

Axes (champs du document) :
- `contexte` : `deux_points` (« Score : »), `chiffre` (une ligne qui contient
  un chiffre), `debut` (une ligne vide ouvre le texte ; le nombre en toute premiere ligne
  est un cout accepte, `LIMITES.md`), `vide` (ligne vide avant),
  `libelle` (un libelle sans « : ») ;
- `suite` : mot isole a majuscule (« Bon »), deux mots (« Patient Stable »),
  trois mots (« Hors Taxes Annuel »).

Les 14 cas « faux positif nouveau » du rapport de la sonde figurent en tete
(`fixe: true`). Les mots de suite viennent d'un lexique general (mots de
tableau, d'etat, de jour, de reponse), jamais choisis d'apres ce que le
detecteur connait. Donnees entierement synthetiques, graine fixe.

Usage :
    python3 generate_corpus_cp_seul_temoins.py --n 480 --seed 42 \\
        --out flou/corpus_flou_cp_seul_temoins.jsonl
"""

import argparse
import json
import random

# Les 14 cas de la sonde (#660), « ⏎ » = saut de ligne.
SONDE = [
    "Total :\n54321\nRemarques",
    "\n12000\nLivraison Rapide",
    "Montant :\n25000\nHors Taxes",
    "Score :\n12345\nBon",
    "Note :\n12345\nVoir Annexe",
    "\n99999\nFin",
    "Dossier :\n12345\nLundi",
    "Question 2 :\n10000\nOui",
    "Compteur :\n12345\nOk",
    "Réunion :\n10000\nMerci",
    "Budget 2025 :\n30000\nAccepté",
    "Résultat :\n12345\nPatient Stable",
    "Code :\n54321\nValide",
    "Total :\n54321\nDurand",
]

LIBELLES_DEUX_POINTS = [
    "Score", "Total", "Montant", "Dossier", "Résultat", "Code", "Compteur",
    "Note", "Réunion", "Budget", "Référence", "Numéro de lot", "Solde",
    "Quantité", "Indice", "Poids", "Distance", "Identifiant interne",
]
LIBELLES_CHIFFRE = [
    "Ligne 3", "Question 2", "Budget 2025", "Lot 7", "Étape 4", "Page 12",
    "Tableau 2", "Semaine 48", "Ref 2024", "Q3 2026",
]
LIBELLES_SANS_POINTS = [
    "Total général", "Sous-total", "Montant HT", "Reste à payer", "Cumul",
    "Score final", "Dossier suivi", "Moyenne",
]
SUITES_1 = [
    "Remarques", "Bon", "Valide", "Lundi", "Oui", "Ok", "Merci", "Fin",
    "Accepté", "Terminé", "Archivé", "Total", "Stable", "Moyen", "Urgent",
    "Mardi", "Refusé", "Annexe", "Neutre", "Positif",
]
SUITES_2 = [
    "Livraison Rapide", "Hors Taxes", "Voir Annexe", "Patient Stable",
    "Bon Niveau", "Reste Dû", "Date Limite", "Sans Suite", "Très Bien",
    "Contrôle Annuel", "Mise À Jour", "Premier Trimestre",
]
SUITES_3 = [
    "Hors Taxes Annuel", "Suivi Mensuel Prévu", "Bilan Du Mois",
    "Reste À Charge", "Contrôle De Qualité",
]
CONTEXTES = ("deux_points", "chiffre", "debut", "vide", "libelle")
SUITES = {"un": SUITES_1, "deux": SUITES_2, "trois": SUITES_3}
FIN = ["", "", "\nMerci de confirmer.", "\nFin du relevé."]


def nombre5(rng):
    return str(rng.randrange(10_000, 99_999))


def construit_document(rng, contexte, suite):
    n = nombre5(rng)
    mot = rng.choice(SUITES[suite])
    if contexte == "deux_points":
        avant = f"{rng.choice(LIBELLES_DEUX_POINTS)} :\n"
    elif contexte == "chiffre":
        avant = f"{rng.choice(LIBELLES_CHIFFRE)} :\n"
    elif contexte == "debut":
        # ligne vide en tete (forme de la sonde) ; le nombre en toute premiere
        # ligne est un cout accepte (LIMITES.md), pas un temoin
        avant = "\n"
    elif contexte == "vide":
        avant = f"{rng.choice(LIBELLES_DEUX_POINTS)} soumis.\n\n"
    else:
        avant = f"{rng.choice(LIBELLES_SANS_POINTS)}\n"
    return f"{avant}{n}\n{mot}{rng.choice(FIN)}"


def construit(n, seed):
    rng = random.Random(f"{seed}-cp-seul-temoins")
    docs = []
    for texte in SONDE:
        docs.append({"text": texte, "entities": [], "contexte": "sonde",
                     "suite": "sonde", "fixe": True})
    axes = [(c, s) for c in CONTEXTES for s in SUITES]
    i = 0
    while len(docs) < n:
        c, s = axes[i % len(axes)]
        i += 1
        docs.append({"text": construit_document(rng, c, s), "entities": [],
                     "contexte": c, "suite": s, "fixe": False})
    for i, d in enumerate(docs):
        d["id"] = i
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--n", type=int, default=480)
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", default="corpus_flou_cp_seul_temoins.jsonl")
    a = p.parse_args()
    docs = construit(a.n, a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{a.out} : {len(docs)} documents, 0 entite annotee")


if __name__ == "__main__":
    main()
