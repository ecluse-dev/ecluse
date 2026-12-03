#!/usr/bin/env python3
"""Corpus de civilite (P2-353, spec P2-348 § 5.1) : dossiers de 2 a 4 mentions
d'une meme personne, ecrites avec des civilites differentes.

Defaut mesure (P2-348 § 1) : une personne mentionnee plusieurs fois recoit un
seul jeton `[NOM_1]`, restaure avec la forme la plus complete rencontree,
civilite comprise ; la seconde mention gagne un « Mme » qu'elle n'avait pas.
Ce corpus ne depend d'aucun moteur : il porte le texte d'origine, les mentions
(positions exactes, forme exacte attendue) et rien d'autre ; `banc_civilite.py`
en derive les textes masques de chaque ecriture du suffixe et les transforme.
Le meme `text` peut aussi passer par `Ecluse.redact` (`run_redact_bench.dart`)
pour mesurer le defaut d'aujourd'hui sur le chemin du produit.

Trois familles (spec § 5.1) :
- `variantes` (400) : une personne, 2 a 4 mentions, au moins deux ecritures
  differentes de la civilite (le cas du defaut) ;
- `couple` (100) : meme patronyme, un homme (« M. ») et une femme (« Mme »),
  deux mentions chacun, ecrites de facon a ne pas se confondre : le suffixe ne
  doit pas fusionner deux personnes ;
- `temoin` (100) : une personne, 2 a 4 mentions ecrites **pareil** : le suffixe
  ne doit rien changer.

Civilites de la spec : « Mme », « M. », « Madame », aucune, « Dr ». Le titre
professionnel « Dr » reste en clair par decision du 30 novembre (point 19) : il
est ecrit **devant** la mention mais n'en fait pas partie (champ `forme` sans
« Dr »), il ne cree donc pas de variante ; il sert a verifier que les
transformations ne le touchent pas. Une personne est une femme (« Mme »,
« Madame ») ou un homme (« M. ») : aucune civilite ne contredit un prenom.

Prenoms et noms fabriques, phrases ecrites pour le corpus : aucune donnee
personnelle. Graine fixe.

Usage :
    python3 generate_corpus_civilite.py --seed 42 --out civilite/corpus_civilite.jsonl
"""

import argparse
import json
import os
import random

PRENOMS_F = ["Sophie", "Camille", "Hélène", "Nadia", "Élodie", "Claire",
             "Juliette", "Mathilde"]
PRENOMS_H = ["Julien", "Marc", "Thomas", "Hugo", "Antoine", "Nicolas",
             "Bastien", "Étienne"]
NOMS = ["Verdier", "Marchand", "Delorme", "Garnier", "Lefèvre", "Aubry",
        "Chauvet", "Brunet", "Reynaud", "Fabre"]
# Civilites par genre ; la civilite vide est une ecriture a part entiere.
CIVILITES_F = ["Mme", "Madame", ""]
CIVILITES_H = ["M.", ""]
# Phrases a un seul emplacement {m}, finissant par un point ou une virgule.
PHRASES = [
    "{m} a appelé ce matin.",
    "Le rendez-vous de {m} est confirmé pour mardi.",
    "On a revu {m} hier après-midi.",
    "Le courrier est adressé à {m}, comme convenu.",
    "{m} rappellera en fin de semaine.",
    "Le dossier de {m} reste ouvert.",
    "Un message a été laissé pour {m} sur son répondeur.",
    "Suite au dernier échange avec {m}, rien à signaler.",
]


def forme(civilite, prenom, nom):
    return f"{civilite} {prenom} {nom}".strip()


def ecrit_mentions(rng, personnes, ordre):
    """Rend (texte, mentions). `ordre` : liste de (index de personne, civilite,
    avec_titre). Une phrase par mention ; le titre « Dr » precede la mention
    sans en faire partie."""
    texte, mentions = "", []
    phrases = rng.sample(PHRASES, len(ordre))
    for (p, civilite, titre), phrase in zip(ordre, phrases):
        prenom, nom = personnes[p]
        m = forme(civilite, prenom, nom)
        avant, apres = phrase.split("{m}")
        if texte:
            texte += " "
        texte += avant
        if titre:
            texte += "Dr "
        debut = len(texte)
        texte += m
        mentions.append({"personne": p, "start": debut, "end": len(texte),
                         "forme": m})
        texte += apres
    return texte, mentions


def dossier_variantes(rng, i):
    femme = rng.random() < 0.6
    prenom = rng.choice(PRENOMS_F if femme else PRENOMS_H)
    nom = rng.choice(NOMS)
    civilites = CIVILITES_F if femme else CIVILITES_H
    n = rng.randint(2, 4)
    while True:
        tirage = [rng.choice(civilites) for _ in range(n)]
        if len(set(tirage)) >= 2:
            break
    ordre = [(0, c, rng.random() < 0.15) for c in tirage]
    texte, mentions = ecrit_mentions(rng, [(prenom, nom)], ordre)
    return {"id": i, "kind": "variantes", "text": texte, "mentions": mentions}


def dossier_couple(rng, i):
    nom = rng.choice(NOMS)
    personnes = [(rng.choice(PRENOMS_H), nom), (rng.choice(PRENOMS_F), nom)]
    # Chacun deux mentions : une avec civilite, une sans ; ordre entremele.
    ordre = [(0, "M.", False), (1, "Mme", False), (0, "", False),
             (1, "", False)]
    if rng.random() < 0.5:
        ordre = [ordre[1], ordre[0], ordre[3], ordre[2]]
    texte, mentions = ecrit_mentions(rng, personnes, ordre)
    return {"id": i, "kind": "couple", "text": texte, "mentions": mentions}


def dossier_temoin(rng, i):
    femme = rng.random() < 0.5
    prenom = rng.choice(PRENOMS_F if femme else PRENOMS_H)
    nom = rng.choice(NOMS)
    civilite = rng.choice(CIVILITES_F if femme else CIVILITES_H)
    n = rng.randint(2, 4)
    ordre = [(0, civilite, rng.random() < 0.15) for _ in range(n)]
    texte, mentions = ecrit_mentions(rng, [(prenom, nom)], ordre)
    return {"id": i, "kind": "temoin", "text": texte, "mentions": mentions}


def construit(seed, n_variantes=400, n_couples=100, n_temoins=100):
    rng = random.Random(f"{seed}-civilite")
    docs = []
    for fabrique, n in ((dossier_variantes, n_variantes),
                        (dossier_couple, n_couples),
                        (dossier_temoin, n_temoins)):
        for _ in range(n):
            docs.append(fabrique(rng, len(docs)))
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", default="corpus_civilite.jsonl")
    a = p.parse_args()
    docs = construit(a.seed)
    dossier = os.path.dirname(a.out)
    if dossier:
        os.makedirs(dossier, exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{a.out} : {len(docs)} dossiers, "
          f"{sum(len(d['mentions']) for d in docs)} mentions")


if __name__ == "__main__":
    main()
