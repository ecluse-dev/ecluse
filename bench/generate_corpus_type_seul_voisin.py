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

`attendu` : le nom de personne. Noms de famille fabriqués ou statistiques
(aucune personne réelle), moitié présents au fichier INSEE des patronymes
(`source` = `present`), moitié absents des fichiers de patronymes et de prénoms
(`source` = `absent`, P2-552), types courants, graine fixe : le chiffre dit un pire cas de forme, pas
une proportion de dossiers.

Usage :
    python3 bench/generate_corpus_type_seul_voisin.py --seed 42 \\
        --out bench/qi/corpus_type_seul_voisin.jsonl
"""

import argparse
import json
import os
import random

# P2-552 : la liste unique de P2-538 mêlait deux sources (10 noms sur 15 sont
# des patronymes du fichier INSEE). Elle est scindée ; chaque liste est
# vérifiée par `test_analyse_type_seul_voisin.py` contre les fichiers de
# patronymes et de prénoms du dépôt.
# Noms PRÉSENTS dans `patronymes_effectifs.tsv.gz` (toutes les parties).
NOMS_PRESENTS = ["Girardot", "Beaulieu-Marchal", "Vaucelles", "Tardieux",
                 "Montrelay", "Cassegrain", "Pellevoisin", "Mazenod",
                 "Chantemerle", "Bouchardeau"]
# Noms ABSENTS des trois fichiers (patronymes, prénoms avec effectifs, prénoms).
NOMS_ABSENTS = ["Ferrandou", "Duchaumont", "Larbalestier", "Rochebrune",
                "Vignaudet", "Quenouillet", "Lombardel", "Brancillac",
                "Ravenoux", "Sauvetrain"]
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

    def ajoute(famille, casse, texte, attendu, source):
        docs.append({"id": f"ts-{len(docs):03d}", "famille": famille,
                     "casse": casse, "source": source, "text": texte,
                     "attendu": attendu})

    for casse in ("normale", "minuscules"):
        for famille in ("mot_recit", "avec", "temoin_sans_type",
                        "temoin_sans_nom"):
            for i in range(N_PAR_CASSE):
                t = list(TYPES)[i % len(TYPES)]
                debut = DEBUTS[(i // len(TYPES)) % len(DEBUTS)]
                # une moitié de noms présents, une moitié absents (i pair/impair)
                source = "present" if i % 2 == 0 else "absent"
                nom = rng.choice(NOMS_PRESENTS if source == "present"
                                 else NOMS_ABSENTS)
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
                    source = "sans_objet"
                if casse == "minuscules":
                    texte = texte[0].lower() + texte[1:]
                ajoute(famille, casse, texte, attendu, source)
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
