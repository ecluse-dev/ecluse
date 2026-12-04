#!/usr/bin/env python3
"""Corpus « nom en capitales borné par un mot grammatical » (P2-359).

P2-352 a laissé un défaut visible : « ENTRE NOËL ET » est masqué comme un nom
(le détecteur de noms en capitales prend « NOËL » pour un prénom et le mot
grammatical voisin pour un second mot), et « SAINT MARTIN DE » de même. Ce
corpus mesure, forme par forme, les deux erreurs :

- groupe `nom` : une vraie personne en capitales (« JEAN DUPONT ») dont un mot
  grammatical (et, de, du, des, en, sur, entre, saint) précède ou suit le nom.
  Mesure : caractères du nom restés en clair (fuite) et caractères de texte
  ordinaire masqués en trop autour du nom (le mot grammatical avalé) ;
- groupe `temoin` : **aucun nom**. Un mot qui peut passer pour un prénom ou un
  patronyme (« NOËL », « MARTIN », « ROSE ») est borné par le même mot
  grammatical. Tout caractère masqué est un caractère ordinaire masqué en trop.

Forme = `<mot>_<position>` (`avant` : le mot grammatical précède le nom ;
`apres` : il le suit) ; `aucun` n'a pas de mot grammatical (référence). Le mot
« saint » n'a que la position `avant` (« SAINT MARTIN DE CRAU »).

Deux cadres, mesurés séparément : `caps` (texte entièrement en capitales, le
cas de P2-352) et `mixte` (la zone seule en capitales dans une phrase en casse
ordinaire). Le mot de contexte et la suite sont séparés de la zone par une
ponctuation (« : » avant, « , » après) : sans elle, le détecteur colle les mots
en capitales voisins au nom, même sans mot grammatical (forme `aucun`), et la
mesure ne dirait plus rien du mot grammatical. `aucun` reste la référence. Valeurs synthétiques : aucune personne réelle ; les mots
ambigus sont des prénoms et des noms de communes ou de fêtes ordinaires. Graine
fixe ; bibliothèque standard et `generate_corpus.py` seulement.

Usage :
    python3 bench/generate_corpus_capitales_grammaticales.py --seed 42 \\
        --out bench/flou/corpus_capitales_grammaticales.jsonl [--par-forme 40]
"""

import argparse
import json
import random

from generate_corpus import NOMS, PRENOMS

MOTS = ["et", "de", "du", "des", "en", "sur", "entre", "saint"]
# « saint » : position avant seulement.
POSITIONS = {"saint": ["avant"]}

# Mots qui passent pour un prénom ou un patronyme sans en être ici.
AMBIGUS = ["NOËL", "MARTIN", "ROSE", "JULIEN", "PAUL", "LAURENT", "ROBERT",
           "CLAIRE", "LÉON", "ÉTIENNE", "MAURICE", "BARBE", "MARIE", "FRANCE"]
# Mots ordinaires en capitales qui entourent la zone (aucun n'est un nom).
CONTEXTES = ["Compte rendu", "Rappel", "Courrier", "Rendez-vous", "Suivi",
             "Dossier", "Convocation", "Ordre du jour"]
SUITES = ["le lundi.", "à confirmer.", "sans suite.", "pour information.",
          "avant vendredi."]
CADRES = ["caps", "mixte"]


def un_doc(rng, groupe, forme, cadre):
    mot, _, position = forme.partition("_")
    ctx, suite = rng.choice(CONTEXTES), rng.choice(SUITES)
    if groupe == "nom":
        sujet = (f"{rng.choice(PRENOMS)} {rng.choice(NOMS)}").upper()
    else:
        sujet = rng.choice(AMBIGUS)
    gram = "" if mot == "aucun" else mot.upper()
    if position == "avant" or mot == "aucun":
        milieu = f"{gram} {sujet}".strip()
    else:
        milieu = f"{sujet} {gram}"
    if cadre == "caps":
        texte = f"{ctx.upper()} : {milieu}, {suite.upper()}"
    else:
        texte = f"{ctx} : {milieu}, {suite}"
    doc = {"text": texte, "groupe": groupe, "forme": forme, "cadre": cadre,
           "ordinaire_debut": texte.index(milieu), "entities": []}
    d = texte.index(sujet)
    doc["sujet"] = {"start": d, "end": d + len(sujet)}
    if groupe == "nom":
        doc["entities"] = [{"type": "nom", "start": d, "end": d + len(sujet)}]
        doc["nom"] = {"start": d, "end": d + len(sujet)}
    return doc


def formes():
    sortie = ["aucun"]
    for mot in MOTS:
        for pos in POSITIONS.get(mot, ["avant", "apres"]):
            sortie.append(f"{mot}_{pos}")
    return sortie


def construit(seed, par_forme=40):
    rng = random.Random(f"{seed}:capitales_grammaticales")
    docs = []
    for cadre in CADRES:
        for groupe in ("nom", "temoin"):
            for forme in formes():
                for _ in range(par_forme):
                    docs.append(un_doc(rng, groupe, forme, cadre))
    for i, d in enumerate(docs):
        d["id"] = i
    return docs


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--par-forme", type=int, default=40)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construit(a.seed, a.par_forme)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} documents écrits dans {a.out}")


if __name__ == "__main__":
    main()
