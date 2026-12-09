#!/usr/bin/env python3
"""Corpus synthétique pour la mesure P2-477 : la fonction de la liste
fermée (P2-471) est-elle absorbée dans le jeton de nom ?

Constat de départ : « L'AMP Sophie Brunet » peut devenir `[NOM_1]` : la
fonction part avec le nom, le rapport de risque (calculé sur le texte masqué)
ne la voit plus. Ce corpus donne 231 textes, une fonction de la liste par
texte, neuf formes de rattachement au nom (le champ `forme`) :

 1 `fonction_prenom_nom`  « le moniteur d'atelier Hugo Varenne a ... »
 2 `nom_virgule_fonction` « Hugo Varenne, moniteur d'atelier, a ... »
 3 `civilite_nom_fonction` « Mme Varenne, éducatrice spécialisée, a ... »
 4 `fonction_deux_points`  « Référent éducatif : Hugo Varenne »
 5 `fonction_civilite_nom` « l'AES Mme Varenne a ... »
 6 `nom_parentheses`       « Hugo Varenne (AMP) a ... »
 7 `fonction_nom_seul`     « le tuteur Varenne a ... »
 8 `fonction_de_nom`       « le curateur de Hugo Varenne a ... »
 9 `fonction_prenom_nom_debut` « L'AMP Hugo Varenne a ... » (début de phrase)

Construit, pas observé : la fréquence de chaque forme dans de vrais dossiers
est inconnue ; le chiffre dit, forme par forme, ce que le masquage retire au
rapport. Noms inventés, graine fixe.

Usage :
    python3 bench/generate_corpus_fonction_absorbee.py --seed 42 \\
        --out bench/qi/corpus_fonction_absorbee.jsonl
"""

import argparse
import json
import os
import random

PRENOMS = ["Camille", "Noé", "Inès", "Hugo", "Léa", "Malo", "Zoé", "Yanis",
           "Alix", "Jules", "Nora", "Gabin", "Maëlle", "Théo", "Lola"]
NOMS = ["Varenne", "Duplessis", "Marchetti", "Lefranc", "Tessier", "Bouvard",
        "Corbeau", "Delmas", "Fauvel", "Gaubert", "Hérisson", "Jolivet"]
# La liste fermée de `indices_medico_social.dart`, sous des formes variées.
LISTE_FONCTION = [
    "moniteur d'atelier", "monitrice d'atelier", "Moniteur d'atelier",
    "moniteurs d'atelier", "moniteur éducateur", "monitrice éducatrice",
    "éducateur spécialisé", "éducatrice spécialisée", "Éducateur spécialisé",
    "éducateur technique spécialisé", "référent éducatif",
    "référente éducative", "AES", "AMP", "mandataire judiciaire",
    "tuteur", "tutrice", "curateur", "curatrice",
]

FORMES = {
    "fonction_prenom_nom": "Hier, {art}{F} {P} {N} a appelé la famille.",
    "nom_virgule_fonction": "{P} {N}, {F}, a appelé la famille hier.",
    "civilite_nom_fonction": "{C} {N}, {F}, a appelé la famille hier.",
    "fonction_deux_points": "Contact de la semaine, {F} : {P} {N}.",
    "fonction_civilite_nom": "Hier, {art}{F} {C} {N} a appelé la famille.",
    "nom_parentheses": "{P} {N} ({F}) a appelé la famille hier.",
    "fonction_nom_seul": "Hier, {art}{F} {N} a appelé la famille.",
    "fonction_de_nom": "Hier, {art}{F} de {P} {N} a appelé la famille.",
    "fonction_prenom_nom_debut": "{art}{F} {P} {N} a appelé la famille.",
}


def _art(forme):
    f = forme.lower()
    if f[0] in "aeiouéèh" or forme in ("AES", "AMP"):
        return "l'"
    return "le "


def construire(seed):
    """171 textes croisés (19 fonctions × 9 formes) puis 60 textes ciblés :
    les sigles AES et AMP dans les cinq formes à article (6 tirages de nom
    chacun). Le ciblage vient d'un sondage préalable : « L'AMP Sophie Brunet »
    est absorbé, « le tuteur Marc Dupré » ne l'est pas ; le croisement seul
    sous-représentait ce cas (1 texte sur 200 dans un premier essai)."""
    rng = random.Random(seed)
    docs = []
    formes = list(FORMES)

    def ajoute(groupe, f, cle):
        p, n = rng.choice(PRENOMS), rng.choice(NOMS)
        c = rng.choice(["Mme", "M."])
        art = _art(f)
        if cle.endswith("_debut"):
            art = art.capitalize()
        texte = FORMES[cle].format(art=art, F=f, P=p, N=n, C=c)
        docs.append({"id": f"fa-{len(docs):03d}", "famille": "fonction_absorbee",
                     "groupe": groupe, "forme": cle, "text": texte,
                     "attendu": [f]})

    for f in LISTE_FONCTION:
        for cle in formes:
            ajoute("croise", f, cle)
    a_article = [k for k in formes if "{art}" in FORMES[k]]
    for f in ("AES", "AMP"):
        for cle in a_article:
            for _ in range(6):
                ajoute("sigle_cible", f, cle)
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
