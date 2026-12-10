#!/usr/bin/env python3
"""Corpus de P2-494 (mesure ; rien n'est corrigé) : phrases qui ne sont PAS
des naissances mais où une date et « N ans » voisinent, pour mesurer les
faux positifs de la règle « date + âge » (option désactivée par défaut).

Familles (schéma du corpus de P2-470 : `id`, `contexte`, `forme`, `date`,
`text`, `gabarit`) :
 - `duree_marquee` : durée explicite (« depuis », « d'ancienneté »), âge
   numériquement cohérent avec la date : la règle doit s'abstenir ;
 - `age_d_une_chose` : âge d'un objet ou d'un bâtiment, cohérent avec la
   date, sans mot de durée : le cas le plus exposé ;
 - `age_patient_evenement` : âge d'un patient et date d'un événement récent
   (incohérents entre eux) : témoin négatif ;
 - `age_patient_evenement_ancien` : âge d'un patient et date d'événement de
   vie ancienne, cohérents seulement par coïncidence numérique.
Date de référence supposée : 31/12/2026 (âge cohérent = 2026 − année).
Données 100 % synthétiques, graine explicite (42 par défaut), aucune horloge.

Usage : python3 bench/generate_corpus_date_age_faux_positifs.py --n 200 --seed 42 --out CORPUS
"""

import argparse
import datetime
import json
import random

from generate_corpus_dates_sans_naissance import FORMES, ecrit

GABARITS = {
    "duree_marquee": [
        "Résident depuis le {d}, soit {a} ans de présence.",
        "Embauchée le {d}, {a} ans d'ancienneté.",
        "Mariage célébré le {d} : {a} ans de vie commune.",
        "Le contrat du {d} court depuis {a} ans.",
    ],
    "age_d_une_chose": [
        "Bâtiment construit le {d}, il a {a} ans.",
        "Véhicule mis en circulation le {d} : {a} ans.",
        "Le dossier ouvert le {d} a {a} ans.",
        "Chaudière installée le {d} ({a} ans).",
    ],
    "age_patient_evenement": [
        "Patient de {a} ans admis le {d}.",
        "Mme Quenelle, {a} ans, est sortie le {d}.",
        "Le {d}, consultation d'un résident de {a} ans.",
    ],
    "age_patient_evenement_ancien": [
        "Mme Quenelle, {a} ans, a été opérée le {d}.",
        "M. Zorglub, {a} ans, est veuf depuis le {d}.",
        "Le {d}, la famille de Mme Quenelle ({a} ans) a déménagé.",
    ],
}

PLAGES = {  # années de la date
    "duree_marquee": (1990, 2022),
    "age_d_une_chose": (1990, 2022),
    "age_patient_evenement": (2019, 2026),
    "age_patient_evenement_ancien": (1936, 2005),
}


def generer(n, graine):
    rng = random.Random(graine)
    docs = []
    for ctx, gabarits in GABARITS.items():
        debut, fin = PLAGES[ctx]
        for i in range(n):
            date = datetime.date(rng.randint(debut, fin), rng.randint(1, 12),
                                 rng.randint(1, 28))
            forme = FORMES[i % len(FORMES)]
            if ctx.startswith("age_patient"):
                age = rng.randint(60, 95)
            else:
                age = 2026 - date.year
            d = ecrit(date, forme)
            gabarit = rng.choice(gabarits)
            texte = gabarit.format(d=d, a=age)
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
