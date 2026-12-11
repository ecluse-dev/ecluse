#!/usr/bin/env python3
"""Corpus de la garde : espaces insecables (P2-519).

Pourquoi : rejouee entre le parent de P2-487 (#854) et sa tete, la garde de
couverture rapportait 0 document moins masque, 0 plus masque, 493 078
identiques, alors que la sonde de #854 changeait 40 phrases (« Foyer⍽Les
Tilleuls »). Aucun corpus de la garde ne contenait une espace insecable
(U+00A0) ou insecable fine (U+202F) : les ecritures de traitement de texte et
d'OCR qui les produisent (« Foyer⍽Les Tilleuls », « 12⍽rue⍽des Lilas »,
« 3⍽mars 2021 ») echappaient a la garde. Ce generateur fournit ces ecritures.

Chaque document est une phrase synthetique avec UNE donnee personnelle ou un
nom d'etablissement dont au moins un blanc est remplace par U+00A0 ou U+202F.
Familles (champ `famille`) et lieu de l'insecable (champ `lieu`) :

- `etablissement` : derriere un mot-cle d'etablissement (Foyer, Clinique,
  Centre Hospitalier, Residence...) et derriere un sigle du soin (Ehpad...) ;
  `lieu` = `apres_mot_cle` ou `dans_le_nom` ;
- `nom` : entre prenom et nom, derriere une civilite, dans un nom a
  particule ; `lieu` = `prenom_nom`, `civilite`, `particule` ;
- `adresse` : entre le numero et la voie, dans le nom de voie, entre code
  postal et commune ; `lieu` = `numero_voie`, `nom_de_voie`, `cp_commune` ;
- `date` : entre jour, mois et annee ; `lieu` = `jour_mois`, `mois_annee` ;
- `identifiant` : groupes d'un NIR (cle mod 97), d'un IBAN FR (ISO 7064),
  d'un telephone ; `lieu` = `nir`, `iban`, `telephone`.

Donnees synthetiques uniquement : prenoms et particules generiques, noms
inventes par syllabes, etablissements fictifs, identifiants calcules. Graine
fixe, generation deterministe. Le corpus ne porte pas de score : la garde ne
lit que les identifiants et compare deux revisions.

Usage :
    python3 generate_corpus_insecable.py --n 400 --seed 42 \\
        --out flou/corpus_flou_insecable.jsonl
"""

import argparse
import json
import random

from generate_corpus import make_iban, make_nir

NBSP = " "
NNBSP = " "
BLANCS = (NBSP, NNBSP)

PRENOMS = ["Claire", "Julien", "Marie", "Pierre", "Sophie", "Louis",
           "Hélène", "Marc", "Camille", "Nadia", "Paul", "Léa"]
DEBUTS = ["Var", "Bel", "Cor", "Dal", "Fer", "Gal", "Lor", "Mar", "Ner",
          "Pel", "Ros", "Tal", "Ver", "Bru", "Cal"]
MILIEUX = ["ne", "va", "mi", "lo", "ri", "de", "sa", "tu"]
FINS = ["lot", "ard", "ier", "et", "ot", "ane", "ieux", "aud", "on", "elle"]
PARTICULES = ["LE FORT", "DE LA ROCHE", "VAN DER BERG", "DU BOIS",
              "DE FABRE", "LE GALL"]
CIVILITES = ["Mme", "M.", "Dr", "Mlle"]
# Noms d'etablissements fictifs.
NOMS_ETAB = ["Les Tilleuls", "Les Glycines", "Pasteur", "Saint-Exupéry",
             "Les Mésanges", "Le Clos Fleuri", "Bellevue", "Les Aubépines"]
MOTS_CLES = ["Foyer", "Clinique", "Résidence", "Centre Hospitalier",
             "Maison", "Hôpital", "Institut", "Foyer de vie"]
SIGLES = ["EHPAD", "SAVS", "IME", "ESAT", "SESSAD", "CMP"]
VOIES = [("rue", "des Lilas"), ("avenue", "de la Gare"),
         ("chemin", "du Moulin"), ("place", "de l'Église"),
         ("impasse", "des Acacias"), ("boulevard", "Jean Moulin")]
COMMUNES = [("70000", "Vesoul"), ("39100", "Dole"), ("25300", "Pontarlier"),
            ("70200", "Lure"), ("25500", "Morteau"), ("90000", "Belfort")]
MOIS = ["janvier", "mars", "avril", "juin", "août", "octobre", "décembre"]

FAMILLES = ("etablissement", "nom", "adresse", "date", "identifiant")
LIEUX = {
    "etablissement": ("apres_mot_cle", "dans_le_nom"),
    "nom": ("prenom_nom", "civilite", "particule"),
    "adresse": ("numero_voie", "nom_de_voie", "cp_commune"),
    "date": ("jour_mois", "mois_annee"),
    "identifiant": ("nir", "iban", "telephone"),
}
GABARITS = ["{x} a été vue ce matin.", "Dossier de {x}, à relancer.",
            "Courrier reçu : {x}.", "Objet : suivi. {x}",
            "Transmis au médecin traitant — {x} — merci."]


def patronyme(rng):
    corps = rng.choice(DEBUTS)
    if rng.random() < 0.5:
        corps += rng.choice(MILIEUX)
    return corps + rng.choice(FINS)


def groupes(chiffres, tailles):
    sortie, i = [], 0
    for t in tailles:
        sortie.append(chiffres[i:i + t])
        i += t
    return sortie


def donnee(famille, lieu, rng):
    """Rend (liste de segments, type annote ou None). Les segments sont
    joints par le blanc choisi aux positions d'insecable ; les autres blancs
    sont des espaces ordinaires, portes par le segment lui-meme."""
    if famille == "etablissement":
        nom = rng.choice(NOMS_ETAB)
        if lieu == "apres_mot_cle":
            cle = rng.choice(MOTS_CLES + SIGLES)
            return [cle, nom], "etablissement"
        # Nom a deux mots au moins : l'insecable tombe ENTRE ses mots.
        nom = rng.choice([x for x in NOMS_ETAB if " " in x])
        mots = nom.split(" ", 1)
        return [rng.choice(MOTS_CLES) + " " + mots[0], mots[1]], "etablissement"
    if famille == "nom":
        prenom, pat = rng.choice(PRENOMS), patronyme(rng)
        if lieu == "prenom_nom":
            return [prenom, pat], "nom"
        if lieu == "civilite":
            return [rng.choice(CIVILITES), f"{prenom} {pat}"], "nom"
        particule, reste = rng.choice(PARTICULES).split(" ", 1)
        return [f"{prenom} {particule}", reste], "nom"
    if famille == "adresse":
        type_voie, nom_voie = rng.choice(VOIES)
        cp, commune = rng.choice(COMMUNES)
        num = str(rng.randrange(1, 90))
        if lieu == "numero_voie":
            return [num, f"{type_voie} {nom_voie}, {cp} {commune}"], "adresse"
        if lieu == "nom_de_voie":
            mots = nom_voie.split(" ", 1)
            return [f"{num} {type_voie} {mots[0]}",
                    f"{mots[1] if len(mots) > 1 else 'Nord'}, "
                    f"{cp} {commune}"], "adresse"
        return [f"{num} {type_voie} {nom_voie},", cp, commune], "adresse"
    if famille == "date":
        jour, mois = rng.randrange(1, 29), rng.choice(MOIS)
        annee = rng.randrange(1930, 2005)
        if lieu == "jour_mois":
            return [str(jour), f"{mois} {annee}"], "date"
        return [f"{jour} {mois}", str(annee)], "date"
    if lieu == "nir":
        n = make_nir(rng)
        return groupes(n, (1, 2, 2, 2, 3, 3, 2)), "nir"
    if lieu == "iban":
        i = make_iban(rng)
        return groupes(i, (4, 4, 4, 4, 4, 4, 3)), "iban"
    t = "0" + rng.choice("67") + "".join(rng.choice("0123456789")
                                          for _ in range(8))
    return groupes(t, (2, 2, 2, 2, 2)), "telephone"


def construit(n, seed):
    rng = random.Random(f"{seed}-insecable")
    combos = [(f, lieu) for f in FAMILLES for lieu in LIEUX[f]]
    docs = []
    for i in range(n):
        famille, lieu = combos[i % len(combos)]
        segments, type_ = donnee(famille, lieu, rng)
        # Un blanc insecable a chaque jointure, de l'un ou l'autre type ; un
        # document sur quatre en mele deux (tableur, OCR).
        blanc = rng.choice(BLANCS)
        valeur = segments[0]
        for s in segments[1:]:
            b = rng.choice(BLANCS) if i % 4 == 3 else blanc
            valeur += b + s
        gabarit = GABARITS[(i // len(combos)) % len(GABARITS)]
        avant = gabarit.split("{x}")[0]
        texte = gabarit.replace("{x}", valeur)
        docs.append({
            "id": i, "text": texte, "famille": famille, "lieu": lieu,
            "entities": [{"type": type_, "start": len(avant),
                          "end": len(avant) + len(valeur)}],
        })
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--n", type=int, default=400)
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", default="corpus_flou_insecable.jsonl")
    a = p.parse_args()
    docs = construit(a.n, a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{a.out} : {len(docs)} documents avec espace insécable")


if __name__ == "__main__":
    main()
