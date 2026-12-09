#!/usr/bin/env python3
"""Corpus synthétique pour la mesure P2-478 : établissements médico-sociaux
nommés **sans sigle** (« foyer Les Tilleuls », « clinique des Cerisiers »).

Question : le mot distinctif du nom reste-t-il en clair dans la sortie de
`Ecluse.redact` (ce que reçoit le LLM), par type de structure ? Un nom
d'établissement est un indice fort (à lui seul, souvent, il circonscrit un
petit nombre de personnes).

Familles :
- `sans_sigle_minuscule` et `sans_sigle_capitalise` : sept types (foyer, foyer
  de vie, MAS écrite « maison d'accueil spécialisée », IME écrit « institut
  médico-éducatif », ESAT écrit « établissement et service d'aide par le
  travail », clinique, résidence), type écrit en minuscules (« le foyer Les
  Tilleuls ») ou capitalisé (« le Foyer Les Tilleuls »), nom distinctif
  fictif, six contextes. Les détecteurs d'établissement lisent la capitale
  (`LIMITES.md`) : sans cette séparation, un chiffre unique mélangerait deux
  comportements ;
- `temoin_sigle` : les mêmes noms avec le sigle (MAS, IME, ESAT, SESSAD) : ce
  que le détecteur sait déjà lire (hors périmètre de la mesure, c'est le
  témoin de comparaison) ;
- `temoin_sans_nom` : le type seul (« le foyer »), qui n'identifie personne :
  tout masquage y est en trop.

`attendu` : le mot distinctif ; fuite = ce mot visible dans le texte masqué.
Noms fictifs, construits, sans fréquence réelle ; le chiffre dit un pire cas
de forme, pas une proportion de dossiers. Graine fixe.

Usage :
    python3 bench/generate_corpus_etablissement_sans_sigle.py --seed 42 \\
        --out bench/qi/corpus_etablissement_sans_sigle.jsonl
"""

import argparse
import json
import os
import random

NOMS = [  # (nom avec article, mot distinctif)
    ("Les Tilleuls", "Tilleuls"), ("Les Cèdres", "Cèdres"),
    ("Les Mimosas", "Mimosas"), ("Les Hirondelles", "Hirondelles"),
    ("Les Cerisiers", "Cerisiers"), ("des Cerisiers", "Cerisiers"),
    ("du Val", "Val"), ("Horizon", "Horizon"), ("La Source", "Source"),
    ("Les Glycines", "Glycines"), ("Saint-Éloi", "Éloi"),
    ("Le Clos Fleuri", "Fleuri"), ("des Lilas", "Lilas"),
    ("Les Alizés", "Alizés"), ("La Pinède", "Pinède"),
    ("Les Bruyères", "Bruyères"),
]
TYPES = {  # type -> (écriture en minuscules, écriture capitalisée)
    "foyer": ("le foyer {n}", "le Foyer {n}"),
    "foyer_de_vie": ("le foyer de vie {n}", "le Foyer de Vie {n}"),
    "mas": ("la maison d'accueil spécialisée {n}",
            "la Maison d'Accueil Spécialisée {n}"),
    "ime": ("l'institut médico-éducatif {n}", "l'Institut Médico-Éducatif {n}"),
    "esat": ("l'établissement et service d'aide par le travail {n}",
             "l'Établissement et Service d'Aide par le Travail {n}"),
    "clinique": ("la clinique {n}", "la Clinique {n}"),
    "residence": ("la résidence {n}", "la Résidence {n}"),
}
SIGLES = {"MAS": "la MAS {n}", "IME": "l'IME {n}", "ESAT": "l'ESAT {n}",
          "SESSAD": "le SESSAD {n}"}
CONTEXTES = [
    "Camille Varenne est accueillie dans {e}.",
    "Compte rendu de la visite dans {e} ce matin.",
    "Le dossier a été transmis, destinataire : {e}.",
    "Elle travaille depuis deux ans dans {e}, en équipe de jour.",
    "Orientation vers {e} après la sortie de l'hôpital.",
    "Réunion de synthèse prévue dans {e} jeudi.",
]
SANS_NOM = ["le foyer", "la clinique", "la résidence", "l'ESAT", "l'IME",
            "la maison d'accueil"]


def _maj(s):
    return s[0].upper() + s[1:]


def construire(seed):
    rng = random.Random(seed)
    docs = []

    def ajoute(famille, type_, texte, attendu):
        docs.append({"id": f"es-{len(docs):03d}", "famille": famille,
                     "type": type_, "text": texte, "attendu": attendu})

    for t, (bas, cap) in TYPES.items():
        for casse, gab in (("minuscule", bas), ("capitalise", cap)):
            for i in range(30):
                n, mot = NOMS[(i + len(t)) % len(NOMS)]
                e = gab.format(n=n)
                ctx = CONTEXTES[i % len(CONTEXTES)]
                ajoute("sans_sigle_" + casse, t, ctx.format(e=e), [mot])
    for t, gab in SIGLES.items():
        for i in range(15):
            n, mot = rng.choice(NOMS)
            ctx = rng.choice(CONTEXTES)
            ajoute("temoin_sigle", t, ctx.format(e=gab.format(n=n)), [mot])
    for i in range(30):
        e = SANS_NOM[i % len(SANS_NOM)]
        ajoute("temoin_sans_nom", "sans_nom",
               CONTEXTES[(i + i // 6) % len(CONTEXTES)].format(e=e), [])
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
