#!/usr/bin/env python3
"""Corpus de P2-470 (mesure ; rien n'est corrigé) : dates plausibles sans
indice de naissance.

Une phrase, une date. Chaque phrase appartient à un TYPE DE CONTEXTE :
 - `naissance_explicite` : témoin (« née le », « Date de naissance : »), la
   date doit être masquée ;
 - `naissance_implicite` : une date de naissance sans mot de naissance
   (« 12/03/1950 (73 ans) ») ;
 - `evenement_soin` : admission, sortie, consultation, décès, intervention ;
 - `administratif` : contrat, facture, échéance, réunion, rendez-vous ;
 - `tableau_colonne_nue` : ligne CSV dont l'en-tête est « Date » ;
 - `date_seule` : une date seule sur sa ligne ou dans un nom de fichier.
Données 100 % synthétiques, graine explicite (42 par défaut), aucune horloge.

Usage : python3 bench/generate_corpus_dates_sans_naissance.py --n 200 --seed 42 --out CORPUS
"""

import argparse
import datetime
import json
import random

MOIS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet",
        "août", "septembre", "octobre", "novembre", "décembre"]
FORMES = ["numerique", "lettres", "iso"]

# Gabarits : `{d}` est la date, `{a}` un âge (naissance implicite seulement).
GABARITS = {
    "naissance_explicite": [
        "Madame Quenelle est née le {d}.",
        "Date de naissance : {d}",
        "Le patient, né le {d}, est suivi en consultation.",
        "Naissance : {d}",
    ],
    "naissance_implicite": [
        "Mme Quenelle, {d}, {a} ans, vit seule.",
        "Le résident ({d}) a {a} ans.",
        "Quenelle Zorglub - {d} - {a} ans - tutelle en cours.",
        "Âgée de {a} ans ({d}), elle ne se déplace plus seule.",
    ],
    "evenement_soin": [
        "Admission le {d} en secteur B.",
        "Sortie d'hospitalisation le {d}.",
        "Consultation du {d} : état stable.",
        "Décès constaté le {d}.",
        "Intervention programmée le {d}.",
        "Entrée en établissement le {d}.",
    ],
    "administratif": [
        "Contrat signé le {d}.",
        "Facture du {d}, à régler sous trente jours.",
        "Échéance fixée au {d}.",
        "Réunion de service le {d}.",
        "Rendez-vous le {d} au secrétariat.",
    ],
    "tableau_colonne_nue": [
        "Dossier;Date;Service\n{n};{d};Accueil",
        "Date,Motif\n{d},Contrôle",
    ],
    "date_seule": [
        "{d}",
        "Fichier export_{iso}.csv déposé.",
        "Mis à jour : {d}",
    ],
}

# Années : naissance (1930-2008), reste (2019-2026).
ANNEES = {"naissance_explicite": (1930, 2008), "naissance_implicite": (1930, 2008)}
ANNEES_DEFAUT = (2019, 2026)


def ecrit(date, forme):
    if forme == "numerique":
        return f"{date.day:02d}/{date.month:02d}/{date.year}"
    if forme == "lettres":
        jour = "1er" if date.day == 1 else str(date.day)
        return f"{jour} {MOIS[date.month - 1]} {date.year}"
    return f"{date.year}-{date.month:02d}-{date.day:02d}"


def generer(n, graine):
    """`n` phrases par type de contexte, dans un ordre fixe."""
    rng = random.Random(graine)
    docs = []
    for ctx, gabarits in GABARITS.items():
        debut, fin = ANNEES.get(ctx, ANNEES_DEFAUT)
        for i in range(n):
            annee = rng.randint(debut, fin)
            mois = rng.randint(1, 12)
            jour = rng.randint(1, 28)
            date = datetime.date(annee, mois, jour)
            forme = FORMES[i % len(FORMES)]
            d = ecrit(date, forme)
            age = 2026 - annee
            gabarit = rng.choice(gabarits)
            if "{d}" not in gabarit:
                # Gabarit à date ISO seule (nom de fichier) : la date écrite
                # est la forme ISO, jamais une valeur absente du texte.
                d, forme = ecrit(date, "iso"), "iso"
            texte = gabarit.format(d=d, a=age, iso=ecrit(date, "iso"),
                                   n=1000 + i)
            assert d in texte
            docs.append({"id": f"{ctx}-{i:04d}", "contexte": ctx,
                         "forme": forme, "date": d, "text": texte,
                         "gabarit": gabarit})
    return docs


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
