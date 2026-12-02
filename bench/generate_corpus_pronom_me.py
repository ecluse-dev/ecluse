#!/usr/bin/env python3
"""Corpus « pronom me, mot prof, mgr » sans aucune personne (P2-345).

Témoin de faux positifs pour les civilités « me » (maître), « mgr » et « prof »
du détecteur des noms en minuscules : le pronom « me » (« il me dit »,
« il me marie »), « prof » mot courant (« le prof principal ») et « mgr » seul.
Aucun document ne contient de nom de personne : **tout** masquage de type nom
est un masquage à tort. Aucune annotation (`entities` vide).

Trois groupes : `pronom` (« me » + verbe ou mot courant), `homographe`
(« me » suivi d'un mot qui est aussi un prénom du gazetteer : « il me marie »,
le cas le plus exposé) et `prof` (« prof » + mot courant). Valeurs
synthétiques, graine fixe, bibliothèque standard seule.

Usage :
    python3 bench/generate_corpus_pronom_me.py --seed 42 \\
        --out /tmp/pronom_me.jsonl [--n 360]
Mesure (chemin `Ecluse.redact`) :
    cd packages/ecluse_redact && dart run bin/run_temoin_ocr.dart \\
        /tmp/pronom_me.jsonl /tmp/pronom_me.out.jsonl
"""

import argparse
import json
import random

SUJETS = ["il", "elle", "le patient", "la résidente", "son fils", "l'équipe",
          "le médecin", "la famille", "on", "le référent"]
VERBES = ["dit", "demande", "parle", "rappelle", "renvoie", "aide", "semble",
          "paraît", "confirme", "transmet", "propose", "explique", "montre",
          "répond", "envoie", "signale", "indique", "décrit", "raconte",
          "précise"]
SUITES = ["que tout va bien", "de la visite", "un verre d'eau", "le dossier",
          "ce matin", "le compte rendu", "de son traitement", "l'heure"]
# Mots qui sont aussi des prénoms du gazetteer (« il me marie »).
HOMOGRAPHES = ["marie", "claire", "aimé", "constant", "rose", "blanche",
               "lucie", "justine"]
# Suites sans mot outil : la garde de « me » ne les écarte pas (limite mesurée).
SUITES_NUES = ["lundi", "souvent", "patience", "ordonnance", "difficulté"]
PROF_SUITES = ["principal", "stagiaire", "référent", "de sport", "remplaçant",
               "titulaire", "d'anglais", "absent"]
GABARITS_PROF = ["le prof {s} est arrivé.", "un prof {s} suit le résident.",
                 "rdv avec le prof {s} demain", "prof {s} le mardi"]


def construit(seed, n=360):
    rnd = random.Random(seed)
    docs = []
    for i in range(n):
        g = ("pronom", "homographe", "prof")[i % 3]
        if g == "pronom":
            t = (f"{rnd.choice(SUJETS)} me {rnd.choice(VERBES)} "
                 f"{rnd.choice(SUITES)}")
        elif g == "homographe":
            suite = rnd.choice(SUITES + SUITES_NUES)
            t = f"{rnd.choice(SUJETS)} me {rnd.choice(HOMOGRAPHES)} {suite}"
        else:
            t = rnd.choice(GABARITS_PROF).format(s=rnd.choice(PROF_SUITES))
        if rnd.random() < 0.5:
            t = t[0].upper() + t[1:]
        docs.append({"id": i, "text": t, "entities": [], "groupe": g})
    return docs


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--n", type=int, default=360)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construit(a.seed, a.n)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} documents écrits dans {a.out} (aucune personne)")


if __name__ == "__main__":
    main()
