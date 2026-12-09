#!/usr/bin/env python3
"""Corpus synthétique pour la mesure P2-476 : indices médico-sociaux du rapport
de risque (P2-471), rappel et faux signalements.

200 textes, graine fixe, cinq familles (le champ `famille`) :

- `liste_fonction` (60) : une fonction de la liste fermée de
  `indices_medico_social.dart` (moniteur d'atelier, éducateur spécialisé,
  référent éducatif, AES, AMP, mandataire judiciaire, tuteur, curateur, ...),
  formes variées (casse, pluriel, féminin) ; `attendu` = la forme écrite ;
- `liste_protection` (20) : une mention de mesure de protection de la liste ;
- `hors_liste` (60) : une fonction courante du médico-social ABSENTE de la
  liste (psychologue, assistante sociale, AESH, éducateur de jeunes enfants,
  moniteur-éducateur, ...). `attendu` = la forme écrite : un lecteur humain
  y verrait un indice identifiant ; le chiffre dit ce que la liste ne couvre
  pas, pas un défaut de code ;
- `faux_signal` (40) : un mot de la liste employé dans un autre sens
  (« tuteur de stage », « tutelle du ministère », « AES » = accident
  d'exposition au sang, « tuteur » de plante, ...) ; `attendu` vide : tout
  signalement est un faux ;
- `temoin` (20) : un texte médico-social sans aucune fonction ni mesure.

Construit, pas observé : une phrase par gabarit, sans fréquence réelle. Les
noms sont inventés (listes courtes ci-dessous), les structures sont
fictives. Aucune donnée réelle.

Usage :
    python3 bench/generate_corpus_indices_medico_social.py --seed 42 \\
        --out bench/qi/corpus_indices_medico_social.jsonl
"""

import argparse
import json
import os
import random

PRENOMS = ["Camille", "Noé", "Inès", "Hugo", "Léa", "Malo", "Zoé", "Yanis",
           "Alix", "Jules", "Nora", "Gabin", "Maëlle", "Théo", "Lola"]
NOMS = ["Varenne", "Duplessis", "Marchetti", "Lefranc", "Tessier", "Bouvard",
        "Corbeau", "Delmas", "Fauvel", "Gaubert", "Hérisson", "Jolivet"]
STRUCTURES = ["le foyer Les Tilleuls", "l'ESAT Les Sources", "l'IME Les Cèdres",
              "la MAS du Val", "le foyer de vie Les Hirondelles",
              "le SAVS Horizon", "la résidence Les Mimosas"]

# (forme écrite, formes) : la liste fermée, avec variantes de forme.
LISTE_FONCTION = [
    "moniteur d'atelier", "monitrice d'atelier", "Moniteur d'atelier",
    "moniteurs d'atelier", "moniteur éducateur", "monitrice éducatrice",
    "éducateur spécialisé", "éducatrice spécialisée", "Éducateur spécialisé",
    "éducateur technique spécialisé", "référent éducatif",
    "référente éducative", "AES", "AMP", "mandataire judiciaire",
    "tuteur", "tutrice", "curateur", "curatrice",
]
LISTE_PROTECTION = [
    "sous tutelle", "sous curatelle", "mesure de protection",
    "mesure de protection juridique", "sauvegarde de justice",
    "habilitation familiale", "protection juridique des majeurs",
    "curatelle renforcée",
]
# Fonctions courantes du médico-social absentes de la liste fermée.
HORS_LISTE = [
    "psychologue", "assistante sociale", "assistant de service social",
    "AESH", "AVS", "éducateur de jeunes enfants", "moniteur-éducateur",
    "monitrice-éducatrice", "chef de service éducatif",
    "directeur du foyer", "directrice adjointe", "veilleur de nuit",
    "surveillant de nuit", "maître de maison", "infirmière coordinatrice",
    "conseillère en économie sociale et familiale", "CESF",
    "animateur socio-éducatif", "ergothérapeute", "éducateur sportif",
    "aide médico-psychologique", "accompagnant éducatif et social",
    "délégué à la tutelle", "personne de confiance", "assistant familial",
    "technicien de l'intervention sociale et familiale",
    "coordinatrice de parcours", "responsable d'atelier",
    "chargée d'insertion", "psychomotricienne",
]
FAUX = [
    ("Le tuteur de stage a validé la convention.", []),
    ("Elle est tuteur de stage pour deux étudiants.", []),
    ("La structure est placée sous la tutelle du ministère.", []),
    ("Un tuteur en bois soutient le jeune plant.", []),
    ("Tuteur de projet nommé pour la refonte du site.", []),
    ("Après un AES (accident d'exposition au sang), le protocole est lancé.", []),
    ("L'AMP cyclique est mesuré dans le sang.", []),
    ("La mesure de protection des données personnelles est décrite en annexe.", []),
    ("Une mesure de protection contre le froid a été prise pour la cour.", []),
    ("Le contrat prévoit une protection juridique des locataires.", []),
    ("La tutelle financière de l'État s'exerce sur la collectivité.", []),
    ("Le curateur du musée a présenté l'exposition.", []),
]
TEMOINS = [
    "Le repas est servi à midi dans la salle commune.",
    "Une sortie à la piscine est prévue mercredi après-midi.",
    "Le planning de la semaine a été affiché au rez-de-chaussée.",
    "La réunion d'équipe aura lieu jeudi à 14 heures.",
    "Les ateliers de peinture reprennent lundi matin.",
    "Le minibus est en révision jusqu'à vendredi.",
    "Le projet d'établissement a été relu en conseil de la vie sociale.",
    "La personne accompagnée apprécie la musique et les promenades.",
]

GABARITS = [
    "{P} {N} est suivi(e) par {sujet}, qui passe chaque semaine à {S}.",
    "Compte rendu : {sujet} a rencontré {P} {N} à {S} ce matin.",
    "À {S}, {sujet} a signalé que {P} dormait mal depuis lundi.",
    "{Sujet} a réuni l'équipe de {S} pour parler de {P} {N}.",
    "Note du jour : {P} a demandé à voir {sujet} avant le déjeuner.",
]


def _phrase(rng, forme, famille):
    p, n, s = rng.choice(PRENOMS), rng.choice(NOMS), rng.choice(STRUCTURES)
    if famille == "liste_protection":
        return (f"Dans le dossier de {p} {n}, qui vit à {s}, figure la mention "
                f"« {forme} ».", [forme])
    g = rng.choice(GABARITS)
    sujet = f"le {forme}" if forme[0].islower() else forme
    # Une forme déjà féminine ou plurielle garde l'article neutre « le » :
    # le texte reste synthétique, la grammaire n'est pas l'objet.
    texte = g.format(P=p, N=n, S=s, sujet=sujet,
                     Sujet=sujet[0].upper() + sujet[1:])
    return texte, [forme]


def construire(seed):
    rng = random.Random(seed)
    docs = []

    def ajoute(famille, texte, attendu):
        docs.append({"id": f"ims-{len(docs):03d}", "famille": famille,
                     "text": texte, "attendu": attendu})

    for i in range(60):
        forme = LISTE_FONCTION[i % len(LISTE_FONCTION)]
        t, a = _phrase(rng, forme, "liste_fonction")
        ajoute("liste_fonction", t, a)
    for i in range(20):
        forme = LISTE_PROTECTION[i % len(LISTE_PROTECTION)]
        t, a = _phrase(rng, forme, "liste_protection")
        ajoute("liste_protection", t, a)
    for i in range(60):
        forme = HORS_LISTE[i % len(HORS_LISTE)]
        t, a = _phrase(rng, forme, "hors_liste")
        ajoute("hors_liste", t, a)
    for i in range(40):
        base, a = FAUX[i % len(FAUX)]
        p, s = rng.choice(PRENOMS), rng.choice(STRUCTURES)
        ajoute("faux_signal", f"{base} {p} est accueilli à {s}.", a)
    for i in range(20):
        base = TEMOINS[i % len(TEMOINS)]
        p, n, s = rng.choice(PRENOMS), rng.choice(NOMS), rng.choice(STRUCTURES)
        ajoute("temoin", f"{base} {p} {n} est accueilli à {s}.", [])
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
