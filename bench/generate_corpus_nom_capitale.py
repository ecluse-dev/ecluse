#!/usr/bin/env python3
"""Corpus « nom en minuscules + un autre mot à capitale » (P2-334).

P2-332 (`agent/specs/P2-332.md`) a montré, en plus du défaut d'élision, une
limite plus générale : dans une phrase en casse de phrase, un nom de personne
écrit en minuscules reste entièrement en clair, sans avertissement, dès qu'un
autre mot porte une capitale hors début de phrase (« à Hôpital »), parce que
`casseDuTexte` (`ecluse_redact`, `lib/src/heuristics/casse.dart`) rend alors
`ordinaire`. Ce générateur mesure, forme par forme, ce que fait le produit
quand le **seul** mot à capitale (hors initiale du texte) est :

- `commune` : un nom de commune (« à Dijon ») ;
- `jour` : un jour écrit avec capitale (« Lundi ») ;
- `mois` : un mois écrit avec capitale (« en Mars ») ;
- `etab_mot` : un type d'établissement écrit normalement, une capitale
  (« au Centre hospitalier ») ;
- `etab_nom` : un nom d'établissement à plusieurs capitales
  (« à la Résidence Les Tilleuls ») ;
- `sigle` : un sigle seul, sans élision (« au SSIAD ») ;
- `titre_dr`, `titre_dr_point`, `titre_civ` : un titre à capitale juste
  avant le nom en minuscules (« Dr julien chevrier », « Dr. », « Mme ») ;
- `titre_me`, `titre_mgr`, `titre_prof` (P2-338) : « Me », « Mgr », « Prof. ».

Le groupe `temoin` écrit le **même** élément **en minuscules** (« à dijon »,
« lundi », « dr ») : le texte n'a alors aucune capitale hors initiale. Il
dit ce que le produit fait du même nom quand le texte est entièrement en
casse de phrase. Les champs sont ceux de P2-332 (`groupe`, `lieu` = forme,
`forme` = « — ») : `bin/run_elision_capitale.dart` et
`analyse_elision_capitale.py` s'appliquent tels quels.

Valeurs synthétiques : aucune personne réelle, aucun texte réel. Graine fixe,
aucune dépendance autre que la bibliothèque standard et `generate_corpus.py`.

Usage :
    python3 bench/generate_corpus_nom_capitale.py --seed 42 \\
        --out /tmp/nom_capitale.jsonl [--par-forme 120]
"""

import argparse
import json
import random

from generate_corpus import NOMS, PRENOMS

FEMININS = {"fatou", "inès", "léa", "nadia", "sofia", "margaux", "chloé"}

# forme -> éléments (écrits avec leur capitale ; le témoin les met en bas de casse)
ELEMENTS = {
    "commune": [f"à {c}" for c in
                ["Dijon", "Lyon", "Nantes", "Rennes", "Lille", "Metz",
                 "Tours", "Reims"]],
    "jour": ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi"],
    "mois": [f"en {m}" for m in
             ["Mars", "Avril", "Juin", "Octobre", "Novembre"]],
    "etab_mot": ["au Centre hospitalier", "au Foyer", "à la Clinique",
                 "à l'Hôpital de jour"],
    "etab_nom": ["à la Résidence Les Tilleuls", "à la Clinique Les Acacias",
                 "au Foyer Les Mimosas", "à la Résidence Les Lilas"],
    "sigle": ["au SSIAD", "au CMP", "au CHU", "au SAMSAH"],
}
TITRES = {"titre_dr": ["Dr"], "titre_dr_point": ["Dr."],
          "titre_civ": ["Mme", "M."],
          # P2-338 : titres ajoutés en fin de liste, pour que les documents des
          # formes précédentes (P2-334) restent identiques à graine égale.
          "titre_me": ["Me"], "titre_mgr": ["Mgr"], "titre_prof": ["Prof."]}

# Gabarits : « {el} » est l'élément, « {civ} » la civilité ou le titre.
GABARITS_ELEMENT = [
    "Rdv avec {civ} {nom} {el}.",
    "Retour de {civ} {nom} {el} matin.",
    "Rappeler {nom} {el} avant mardi.",
]
GABARITS_JOUR = [
    "Rdv avec {civ} {nom} {el}.",
    "Retour de {civ} {nom} {el} matin.",
    "Rappeler {nom} {el}.",
]
GABARITS_TITRE = [
    "Rdv avec {civ} {nom} lundi.",
    "Retour de {civ} {nom} demain matin.",
    "Rappeler {civ} {nom} avant mardi.",
]

FORMES = list(ELEMENTS) + list(TITRES)


def civilite(rng, prenom):
    """Civilité accordée au prénom (« camille » est mixte : tirage)."""
    if prenom in FEMININS:
        return "mme"
    if prenom == "camille":
        return rng.choice(["m.", "mme"])
    return "m."


def un_doc(rng, forme, groupe):
    prenom = rng.choice(PRENOMS).lower()
    nom = f"{prenom} {rng.choice(NOMS).lower()}"
    civ = civilite(rng, prenom)
    bas = groupe == "temoin"
    if forme in TITRES:
        titre = rng.choice(TITRES[forme])
        if titre in ("Mme", "M."):  # accordé au prénom
            titre = "Mme" if civ == "mme" else "M."
        civ = titre.lower() if bas else titre
        gabarit, el = rng.choice(GABARITS_TITRE), ""
    else:
        el = rng.choice(ELEMENTS[forme])
        el = el.lower() if bas else el
        gabarit = rng.choice(GABARITS_JOUR if forme == "jour"
                             else GABARITS_ELEMENT)
    texte = gabarit.format(civ=civ, nom=nom, el=el)
    debut = texte.index(nom)
    return {
        "text": texte,
        "groupe": groupe,
        "forme": "—",
        "apostrophe": "—",
        "espace": "normal",
        "lieu": forme,
        "entities": [{"type": "nom", "start": debut,
                      "end": debut + len(nom)}],
        "nom": {"start": debut, "end": debut + len(nom)},
    }


def construit(seed, par_forme=120):
    """Documents : pour chaque forme, `par_forme` en `capitale` puis autant en
    `temoin` (même élément en minuscules)."""
    rng = random.Random(f"{seed}:nom_capitale")
    docs = []
    for forme in FORMES:
        for groupe in ("capitale", "temoin"):
            for _ in range(par_forme):
                docs.append(un_doc(rng, forme, groupe))
    for i, d in enumerate(docs):
        d["id"] = i
    return docs


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--par-forme", type=int, default=120)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construit(a.seed, a.par_forme)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} documents écrits dans {a.out} (une personne en "
          "minuscules annotée chacun)")


if __name__ == "__main__":
    main()
