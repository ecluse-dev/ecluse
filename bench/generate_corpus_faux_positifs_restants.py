#!/usr/bin/env python3
"""Corpus de P2-495 (mesure ; rien n'est corrigé) : faux positifs restants
après #824 et #826, par famille de mots.

Réutilise le montage de `generate_corpus_mot_particule.py` (P2-468) : un
patronyme à particule en capitales, un séparateur, un MOT qui n'est pas un nom,
puis une suite. Ajoute deux familles que ce corpus n'avait pas :
 - `qualificatif` : adjectifs de classement d'un document (Urgent, Prioritaire…) ;
 - `saison` : Printemps, Été, Automne, Hiver.
Garde les familles `etiquette` (étiquette de formulaire suivie de sa donnée),
`usage`, `calendrier` (jours et mois), `commune`, `etablissement` et `sigle`.

Deux contextes par mot, pour séparer l'effet du voisin de celui du mot :
 - `derriere_patronyme` : le montage de P2-468 ;
 - `sans_personne` : le même texte privé de son préfixe, de « Prénom NOM » et de
   son séparateur (le mot ouvre le document). Aucune personne n'y figure : tout
   masquage y est un faux positif du mot seul.
Seuls les témoins sont écrits. Données 100 % synthétiques, graine explicite.

Usage : python3 bench/generate_corpus_faux_positifs_restants.py --n 200 --seed 42 --out CORPUS
(`--n` documents par famille et par contexte.)
"""

import argparse
import json

import generate_corpus_mot_particule as base

QUALIFICATIFS = ["Urgent", "Prioritaire", "Confidentiel", "Provisoire",
                 "Définitif", "Complémentaire", "Annexe", "Initial",
                 "Récent", "Ancien", "Principal", "Secondaire"]
SUITES_QUALIFICATIF = [" à traiter.", " (voir ci-dessous).", " pour demain.",
                       ""]
SAISONS = ["Printemps", "Été", "Automne", "Hiver"]
SUITES_SAISON = [" prochain.", " dernier, bilan à faire.", " 2025.", ""]

TEMOINS = base.TEMOINS + (
    ("qualificatif", QUALIFICATIFS, SUITES_QUALIFICATIF),
    ("saison", SAISONS, SUITES_SAISON),
)
FAMILLES = tuple(f for f, _, _ in TEMOINS)


def sans_personne(doc):
    """Même document sans préfixe (« Mme »…), sans « Prénom NOM » ni
    séparateur : le mot ouvre le texte ; positions décalées."""
    decal = doc["mot"][0]
    nouveau = dict(doc)
    nouveau["text"] = doc["text"][decal:]
    nouveau["mot"] = [doc["mot"][0] - decal, doc["mot"][1] - decal]
    if "donnee" in doc:
        nouveau["donnee"] = [doc["donnee"][0] - decal, doc["donnee"][1] - decal]
    nouveau["entities"] = [dict(e, start=e["start"] - decal,
                                end=e["end"] - decal)
                           for e in doc["entities"][1:]]
    return nouveau


def generer(n, graine):
    """`n` documents par famille et par contexte, ordre fixe."""
    base_temoins = base.TEMOINS
    base.TEMOINS = TEMOINS  # `construit` lit TEMOINS à l'appel
    try:
        docs = [d for d in base.construit(2 * n * len(TEMOINS), graine)
                if d["attendu"] == "temoin"]
    finally:
        base.TEMOINS = base_temoins
    out = []
    for i, d in enumerate(docs):
        d = dict(d, id=f"derriere_patronyme-{i:05d}",
                 contexte="derriere_patronyme")
        out.append(d)
        s = sans_personne(d)
        s.update(id=f"sans_personne-{i:05d}", contexte="sans_personne")
        out.append(s)
    return out


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--n", type=int, default=200)
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", required=True)
    a = p.parse_args()
    with open(a.out, "w", encoding="utf-8") as fh:
        for d in generer(a.n, a.seed):
            fh.write(json.dumps(d, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
