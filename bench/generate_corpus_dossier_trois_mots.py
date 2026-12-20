#!/usr/bin/env python3
"""Corpus synthétique pour P2-800 : nom de trois mots, majuscule initiale.

Question : « Dossier de Marie Vasseur Perrot » (prénom + deux noms, chaque mot
à majuscule initiale) laisse-t-il le troisième mot en clair dans la sortie de
`Ecluse.redact` (ce que reçoit le LLM) ? Même question pour « prénom + nom + de
+ nom ». Et combien de mots voisins qui ne font pas partie du nom (jour, mois,
commune, mot d'usage) sont avalés à tort par l'extension ?

Contextes de la spec P2-735 § 4 pour K1, 40 textes chacun par forme :
« dossier de », « à la demande de », « entretien avec ».

Familles (`N_PAR_FAMILLE` textes chacune, graine explicite) :
- `trois_mots` : `{p} {a} {b}` ;
- `nom_particule` : `{p} {a} de {b}` ;
- `temoin_voisin` : `{p} {a}` suivi d'UN mot à majuscule initiale qui n'est PAS
  un nom (`visible` : ce mot doit rester lisible) ; les gabarits finissent le
  mot par une virgule ou un point, comme dans un vrai texte.

Les noms viennent de `generate_corpus_nom_apres_avec.py` (mêmes listes) ; les
prénoms sont de simples prénoms courants, jamais associés à autre chose qu'un
gabarit fabriqué. Aucune personne réelle. Le chiffre dit un pire cas de forme,
pas une proportion de dossiers.

Usage :
    python3 bench/generate_corpus_dossier_trois_mots.py --seed 42 \\
        --out bench/qi/corpus_dossier_trois_mots.jsonl
"""

import argparse
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_corpus_nom_apres_avec as base  # noqa: E402

PRENOMS = ["Marie", "Jean", "Claire", "Paul", "Sophie", "Julien", "Nadia",
           "Hélène", "Antoine", "Camille", "Lucie", "Thomas", "Emma",
           "Pierre", "Sarah", "Louis", "Inès", "Hugo"]
CONTEXTES = ["Dossier de", "À la demande de", "Entretien avec"]
FINS = [", à classer.", ". Bilan fait.", " est incomplet.", ", transmis hier.",
        " a été reçu ce matin."]
# Mots à majuscule initiale qui suivent un nom sans en faire partie.
VOISINS = ["Lundi", "Mardi", "Vendredi", "Janvier", "Mars", "Août", "Décembre",
           "Besançon", "Vesoul", "Dole", "Pontarlier", "Avenue", "Boulevard",
           "Bilan", "Rapport", "Foyer", "Hôpital", "Urgences", "Courrier",
           "Madame"]
N_PAR_FAMILLE = 120
FAMILLES = ("trois_mots", "nom_particule", "temoin_voisin")


def construire(seed):
    rng = random.Random(seed)
    ref = base.charge_patronymes()
    docs = []
    for famille in FAMILLES:
        du_ref = base.noms_du_referentiel(ref, rng, N_PAR_FAMILLE)
        autres = base.noms_du_referentiel(ref, rng, N_PAR_FAMILLE)
        for i in range(N_PAR_FAMILLE):
            # Moitié des textes avec des noms du référentiel, moitié inventés.
            if i % 2 == 0:
                a, b, source = du_ref[i], autres[i], "referentiel"
            else:
                a = rng.choice(base.NOMS_INVENTES)
                b = rng.choice(base.NOMS_INVENTES)
                source = "invente"
            if a == b:
                b = autres[i]
            p = PRENOMS[i % len(PRENOMS)]
            ctx = CONTEXTES[i % len(CONTEXTES)]
            fin = FINS[(i // len(CONTEXTES)) % len(FINS)]
            visible = []
            if famille == "trois_mots":
                nom, attendu = f"{p} {a} {b}", [a, b]
            elif famille == "nom_particule":
                nom, attendu = f"{p} {a} de {b}", [a, b]
            else:
                v = VOISINS[i % len(VOISINS)]
                nom, attendu, visible = f"{p} {a} {v}", [a], [v]
                source = "sans_objet"
            if ctx == "Entretien avec" and fin.startswith(" est"):
                fin = ", à classer."
            docs.append({"id": f"d3m-{len(docs):04d}", "famille": famille,
                         "contexte": ctx, "source": source,
                         "text": f"{ctx} {nom}{fin}", "attendu": attendu,
                         "visible": visible})
    return docs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construire(a.seed)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} textes -> {a.out}")


if __name__ == "__main__":
    main()
