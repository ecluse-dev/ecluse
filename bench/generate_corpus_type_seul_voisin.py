#!/usr/bin/env python3
"""Corpus synthétique pour la mesure P2-538 : nom de personne voisin d'un type
d'établissement seul (« Retour au Foyer avec Ferrandou »).

Question : quand le type est SEUL (« le foyer », « la clinique »), sans nom
d'établissement derrière, un nom de personne qui le suit reste-t-il en clair
dans la sortie de `Ecluse.redact` (ce que reçoit le LLM) ? Le type seul
n'identifie personne ; le nom de personne qui le suit, si.

Formes (trois, chacune en casse normale et en minuscules) :
- `mot_recit` : type + mot du récit + nom (« Retour au Foyer puis Ferrandou ») ;
- `avec` : type + « avec » + nom (« Retour au Foyer avec Ferrandou ») ;
- `temoin_sans_type` : « Retour avec Ferrandou » (même nom, aucun type
  d'établissement) : sépare ce que coûte le voisinage du type de ce que coûte
  un nom de famille isolé, sans prénom ni civilité ;
- `temoin_sans_nom` : le même texte sans nom (le témoin : tout jeton de nom y
  est un masquage en trop).

`attendu` : le nom de personne. Noms de famille INVENTÉS (aucune personne
réelle), types courants, graine fixe : le chiffre dit un pire cas de forme, pas
une proportion de dossiers.

Usage :
    python3 bench/generate_corpus_type_seul_voisin.py --seed 42 \\
        --out bench/qi/corpus_type_seul_voisin.jsonl
"""

import argparse
import json
import os
import random

NOMS = ["Ferrandou", "Girardot", "Beaulieu-Marchal", "Vaucelles", "Tardieux",
        "Montrelay", "Cassegrain", "Pellevoisin", "Duchaumont", "Larbalestier",
        "Rochebrune", "Mazenod", "Vignaudet", "Chantemerle", "Bouchardeau"]
# type -> préposition + article (« au foyer », « à la clinique », « à l'hôpital »)
TYPES = {"foyer": "au ", "résidence": "à la ", "clinique": "à la ",
         "centre": "au ", "hôpital": "à l'", "lycée": "au "}
MOTS_RECIT = ["puis", "ensuite", "hier", "aussi", "ce matin", "enfin"]
DEBUTS = ["Retour {a}{t}", "Elle est {a}{t}", "Rendez-vous {a}{t}",
          "Passage {a}{t}"]
N_PAR_CASSE = 60



def construire(seed):
    rng = random.Random(seed)
    docs = []

    def ajoute(famille, casse, texte, attendu):
        docs.append({"id": f"ts-{len(docs):03d}", "famille": famille,
                     "casse": casse, "text": texte, "attendu": attendu})

    for casse in ("normale", "minuscules"):
        for famille in ("mot_recit", "avec", "temoin_sans_type",
                        "temoin_sans_nom"):
            for i in range(N_PAR_CASSE):
                t = list(TYPES)[i % len(TYPES)]
                debut = DEBUTS[(i // len(TYPES)) % len(DEBUTS)]
                nom = rng.choice(NOMS)
                cap = t.capitalize() if casse == "normale" else t
                tete = debut.format(a=TYPES[t], t=cap)
                if famille == "mot_recit":
                    mot = MOTS_RECIT[i % len(MOTS_RECIT)]
                    texte = f"{tete} {mot} {nom if casse == 'normale' else nom.lower()}."
                    attendu = [nom]
                elif famille == "avec":
                    texte = f"{tete} avec {nom if casse == 'normale' else nom.lower()}."
                    attendu = [nom]
                elif famille == "temoin_sans_type":
                    debut_sans = debut.split("{a}")[0].strip()
                    texte = (f"{debut_sans} avec "
                             f"{nom if casse == 'normale' else nom.lower()}.")
                    attendu = [nom]
                else:
                    mot = MOTS_RECIT[i % len(MOTS_RECIT)]
                    texte = f"{tete} {mot}."
                    attendu = []
                if casse == "minuscules":
                    texte = texte[0].lower() + texte[1:]
                ajoute(famille, casse, texte, attendu)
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
