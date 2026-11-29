#!/usr/bin/env python3
"""Corpus « élision devant une capitale » en casse de phrase (P2-332).

Défaut trouvé par P2-331 (#609, `LIMITES.md` § 5.2.4) : dans un texte en casse
de phrase, un mot comme « l'EHPAD » contient une minuscule et une capitale ;
`casseDuTexte` (`ecluse_redact`, `lib/src/heuristics/casse.dart`) rend alors
`ordinaire`, les détecteurs des textes sans majuscule ne s'appliquent plus, et
un nom écrit en minuscules reste en clair.

Ce générateur rend la mesure reproductible. Chaque document est une phrase en
casse de phrase (une seule majuscule en début de phrase, plus le sigle ou le
mot en capitale étudié) qui cite **une personne en minuscules** (prénom et
patronyme des listes du corpus principal) ; l'entité annotée `nom` couvre le
prénom et le patronyme. Deux groupes, mesurés dans les mêmes conditions :

- `elision` : une élision colle une capitale au mot précédent. Formes :
  `l'`, `d'`, `1'` (le « l » lu « 1 » par un OCR), `qu'`, `jusqu'` ;
  apostrophe droite (U+0027) ou typographique (U+2019) ; espace ordinaire ou
  insécable (U+00A0) avant l'élision. `jusqu'` devant un sigle n'est pas une
  tournure courante : il est là pour mesurer la forme, pas pour imiter l'usage.
- `temoin` : le même texte, **sans l'élision** (le sigle suit directement le
  mot précédent), pour chaque forme et chaque espace. Il dit ce que le
  détecteur fait quand la seule différence est l'élision.

Deux natures de mot en capitale (`lieu`) : `sigle` (tout en capitales : EHPAD,
IME, SSIAD…) et `mot` (initiale capitale : Hôpital, Clinique…). Un mot à
initiale capitale hors début de phrase classe déjà le texte en casse ordinaire
**sans** élision : le groupe `mot` mesure donc autre chose que `sigle` (voir
la spec) et ne sert pas de critère de réussite de P2-333.

Valeurs synthétiques : aucune personne réelle, aucun texte réel. Graine fixe,
aucune dépendance autre que la bibliothèque standard et `generate_corpus.py`.

Usage :
    python3 bench/generate_corpus_elision_capitale.py --seed 42 \\
        --out /tmp/elision.jsonl [--par-cellule 60]
"""

import argparse
import json
import random

from generate_corpus import NOMS, PRENOMS

NBSP = "\u00a0"
FEMININS = {"fatou", "inès", "léa", "nadia", "sofia", "margaux", "chloé"}

# forme -> (mot qui précède l'élision dans la phrase ou "", élision sans apostrophe)
# Le texte est « {avant}{sep}{élision}{apostrophe}{lieu}{après} » : `sep` est
# l'espace (ordinaire ou insécable) juste avant l'élision.
FORMES = {
    "l": ("à", "l"),
    "d": ("venu", "d"),
    "1": ("à", "1"),
    "qu": ("précise", "qu"),
    "jusqu": ("", "jusqu"),
}
APOSTROPHES = {"droite": "'", "typo": "’"}
SEPARATEURS = {"normal": " ", "insecable": NBSP}

# Tous les lieux commencent par une voyelle : l'élision est correcte en
# français (« l'EHPAD », « d'Institut »), le seul écart avec le témoin est
# l'élision elle-même.
SIGLES = ["EHPAD", "IME", "ESAT", "ITEP", "USLD", "UHCD"]
MOTS = ["Hôpital", "Établissement", "Institut", "Unité", "Accueil", "Atelier"]
LIEUX = {"sigle": SIGLES, "mot": MOTS}

# Gabarits de phrase en casse de phrase : « {civ} » est « m. » ou « mme »
# (abréviation en minuscules), « {nom} » la personne, « {avant} » le mot qui
# précède l'élision (vide pour `jusqu'`), « {esp}{groupe} » l'espace et le
# groupe mot + élision + lieu (voir `phrase`).
# Les gabarits sont écrits pour que le texte ne porte aucune capitale hors
# début de phrase, hors le lieu étudié.
GABARITS = [
    "Rdv avec {civ} {nom}{esp}{groupe} lundi.",
    "Retour de {civ} {nom}{esp}{groupe} demain matin.",
    "Rappeler {nom}{esp}{groupe} avant mardi.",
]


def phrase(gabarit, civ, nom, avant, sep, elision, lieu):
    """Texte et début de `nom` ; `elision` vide = groupe témoin.

    Avec un mot `avant`, `sep` le sépare de l'élision (ou du lieu, pour le
    témoin) ; sans mot (« jusqu' »), `sep` remplace l'espace du gabarit qui
    précède le groupe : l'espace avant l'élision est ainsi toujours `sep`."""
    if avant:
        esp, groupe = " ", f"{avant}{sep}{elision}{lieu}"
    else:
        esp, groupe = sep, f"{elision}{lieu}"
    texte = gabarit.format(civ=civ, nom=nom, esp=esp, groupe=groupe)
    texte = texte[0].upper() + texte[1:]
    return texte, texte.index(nom)


def construit(seed, par_cellule=60):
    """Liste de documents (dicts) : groupe `elision` puis `temoin`."""
    rng = random.Random(f"{seed}:elision_capitale")
    docs = []

    def un_doc(forme, apos, sep, lieu_nature, groupe):
        avant, base = FORMES[forme]
        prenom = rng.choice(PRENOMS).lower()
        patro = rng.choice(NOMS).lower()
        nom = f"{prenom} {patro}"
        # Civilité accordée au prénom (Camille est mixte : tirage).
        if prenom in FEMININS:
            civ = "mme"
        elif prenom == "camille":
            civ = rng.choice(["m.", "mme"])
        else:
            civ = "m."
        lieu = rng.choice(LIEUX[lieu_nature])
        elision = base + APOSTROPHES[apos] if groupe == "elision" else ""
        gabarit = rng.choice(GABARITS)
        texte, debut = phrase(gabarit, civ, nom, avant, SEPARATEURS[sep],
                              elision, lieu)
        return {
            "text": texte,
            "groupe": groupe,
            "forme": forme,
            "apostrophe": apos if groupe == "elision" else "—",
            "espace": sep,
            "lieu": lieu_nature,
            "entities": [{"type": "nom", "start": debut,
                          "end": debut + len(nom)}],
            "nom": {"start": debut, "end": debut + len(nom)},
        }

    for lieu_nature, n in (("sigle", par_cellule),
                           ("mot", max(1, par_cellule // 2))):
        for forme in FORMES:
            for sep in SEPARATEURS:
                for apos in APOSTROPHES:
                    for _ in range(n):
                        docs.append(un_doc(forme, apos, sep, lieu_nature,
                                           "elision"))
                for _ in range(n):
                    docs.append(un_doc(forme, "droite", sep, lieu_nature,
                                       "temoin"))
    for i, d in enumerate(docs):
        d["id"] = i
    return docs


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--par-cellule", type=int, default=60)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construit(a.seed, a.par_cellule)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} documents écrits dans {a.out} (une personne en "
          "minuscules annotée chacun)")


if __name__ == "__main__":
    main()
