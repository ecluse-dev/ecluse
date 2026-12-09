#!/usr/bin/env python3
"""Corpus de P2-480 (mesure ; rien n'est corrigé) : documents à plusieurs
personnes, avec l'attribution des quasi-identifiants (QI) à chaque personne.

`bench/qi/corpus_qi_adversarial.jsonl` sait combien de personnes un texte porte
mais pas à qui appartient chaque QI. Ce corpus l'écrit : le champ `groupes`
liste, pour chaque personne, ses QI (`type`, `texte`) ; le champ `noms` dit
combien de personnes sont **nommées** dans le texte (un jeton `[NOM_n]` après
masquage). Cinq formes (le champ `forme`) :

- `phrase_serree` : « Le Dr Nom, cardiologue à Dole, 54 ans. » enchaînés ;
- `parentheses` : « Mme Nom (72 ans, Dole) et M. Nom (65 ans, Vesoul). » ;
- `liste` : une personne par ligne, « - Mme Nom : 72 ans, habite à Dole » ;
- `proche_non_nomme` : « Mme Nom, 72 ans, vit à Dole. Sa fille, 45 ans, habite
  à Vesoul. » (la seconde personne n'a pas de nom) ;
- `pronom` : « Mme Nom habite à Dole. Elle a 72 ans. » (une personne, deux
  types : le cas qui ne devrait pas poser de problème, témoin).

Construit, pas observé : la fréquence de chaque forme dans de vrais dossiers
est inconnue. Les noms sont inventés ; les communes sont celles de
`generate_corpus_qi.py` (géographie publique). Graine fixe.

Usage :
    python3 bench/generate_corpus_qi_plusieurs_personnes.py --n 200 --seed 42 \\
        --out bench/qi/corpus_qi_plusieurs_personnes.jsonl
"""

import argparse
import json
import os
import random

from generate_corpus_flou import CIVILITES_F, CIVILITES_M, NOMS
from generate_corpus_qi import COMMUNES, PROFESSIONS

FORMES = ["phrase_serree", "parentheses", "liste", "proche_non_nomme",
          "pronom"]
# Professions du périmètre d'`ecluse_reid` qui s'écrivent sans article.
PROFS = [p for p in PROFESSIONS if " " not in p and "-" not in p][:8]


def _pers(rng):
    civ = rng.choice(CIVILITES_F + CIVILITES_M)
    return civ, rng.choice(NOMS)


def _distincts(rng, n, pool):
    return rng.sample(pool, n)


def construire_un(rng, forme, i):
    n = rng.randint(2, 3)
    noms = _distincts(rng, n, NOMS)
    lieux = _distincts(rng, n, COMMUNES)
    ages = [rng.randint(30, 90) for _ in range(n)]
    profs = _distincts(rng, n, PROFS)
    groupes, morceaux = [], []
    nommes = n
    if forme == "phrase_serree":
        for k in range(n):
            morceaux.append(f"Le Dr {noms[k]}, {profs[k]} à {lieux[k]}, "
                            f"{ages[k]} ans.")
            groupes.append([("profession", profs[k]), ("lieu", lieux[k]),
                            ("age", f"{ages[k]} ans")])
        texte = "Compte rendu. " + " ".join(morceaux)
    elif forme == "parentheses":
        for k in range(n):
            civ = rng.choice(CIVILITES_F + CIVILITES_M)
            morceaux.append(f"{civ} {noms[k]} ({ages[k]} ans, {lieux[k]})")
            groupes.append([("age", f"{ages[k]} ans"), ("lieu", lieux[k])])
        texte = "Présents : " + " et ".join(morceaux) + "."
    elif forme == "liste":
        lignes = []
        for k in range(n):
            civ = rng.choice(CIVILITES_F + CIVILITES_M)
            lignes.append(f"- {civ} {noms[k]} : {ages[k]} ans, habite à "
                          f"{lieux[k]}")
            groupes.append([("age", f"{ages[k]} ans"), ("lieu", lieux[k])])
        texte = "Liste de suivi :\n" + "\n".join(lignes) + "\n"
    elif forme == "proche_non_nomme":
        civ = rng.choice(CIVILITES_F + CIVILITES_M)
        texte = (f"{civ} {noms[0]}, {ages[0]} ans, vit à {lieux[0]}. "
                 f"Son fils, {ages[1] - 20 if ages[1] > 50 else ages[1]} ans, "
                 f"habite à {lieux[1]}.")
        age2 = ages[1] - 20 if ages[1] > 50 else ages[1]
        groupes = [[("age", f"{ages[0]} ans"), ("lieu", lieux[0])],
                   [("age", f"{age2} ans"), ("lieu", lieux[1])]]
        nommes = 1
    else:  # pronom
        civ = rng.choice(CIVILITES_F + CIVILITES_M)
        texte = (f"{civ} {noms[0]} habite à {lieux[0]}. Elle a "
                 f"{ages[0]} ans.")
        groupes = [[("lieu", lieux[0]), ("age", f"{ages[0]} ans")]]
        nommes = 1
    return {"id": f"qp-{i:04d}", "forme": forme, "text": texte,
            "noms": nommes,
            "groupes": [[{"type": t, "texte": x} for t, x in g]
                        for g in groupes]}


def construire(n, seed):
    rng = random.Random(seed)
    return [construire_un(rng, FORMES[i % len(FORMES)], i) for i in range(n)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=200)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construire(a.n, a.seed)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} textes -> {a.out}")


if __name__ == "__main__":
    main()
