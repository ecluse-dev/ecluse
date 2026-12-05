#!/usr/bin/env python3
"""Corpus de VOISINS d'un code postal seul sur sa ligne (P2-375, décision 59).

Règle permanente (décision 59) : une tâche dont l'objet est un faux positif
ne retire un masquage qu'avec 0 régression mesurée sur un corpus de voisins
(nom, adresse, identifiant, établissement, sur la même ligne et les lignes
voisines) ÉCRIT AVANT LA CORRECTION. Ce corpus est ce corpus : il est
généré, jamais copié d'une source réelle, et il a été exécuté sur `main`
avant que `adresse_detector.dart` ne soit touché.

Un document est : [voisins avant] + [annonce] + code postal seul sur sa
ligne + ligne de « commune » + [voisins après]. Chaque document déclare ses
valeurs sensibles (`sensibles`, avec leur famille) ; `mesure_cp_seul_voisins.dart`
rend le texte masqué ; `compare_cp_seul_voisins.py` dit quelles valeurs sont
en clair sur une branche alors qu'elles étaient masquées sur `main`
(régression) et l'inverse (gain).

Familles de valeurs : `cp`, `commune` (nom réel du département du code
postal, ou grande commune), `nom`, `voie`, `etablissement`, `telephone`,
`courriel`, `nir`, `iban`. Les « mots courants » sous le nombre (`Merci`,
`Bon`…) ne sont PAS sensibles : ils sont suivis à part (`mots`), c'est
précisément ce que la tâche cesse de masquer.

Données entièrement synthétiques : noms inventés, clés NIR et IBAN calculées,
communes réelles (noms de lieux). Graine fixe.

Usage :
    python3 generate_corpus_cp_seul_voisins.py --seed 42 --out cp_seul_voisins.jsonl
"""

import argparse
import json
import random

# (code postal, commune, vrai) : communes réelles du département du code postal.
COMMUNES = [
    ("25290", "Montfaucon"),
    ("25500", "Morteau"),
    ("25120", "Saint-Hippolyte"),
    ("25130", "Villers-le-Lac"),
    ("39100", "Dole"),
    ("70000", "Vesoul"),
    ("90000", "Belfort"),
    ("75001", "Paris"),
    ("69003", "Lyon"),
    ("37000", "Tours"),
    ("84100", "Orange"),
]
# Mots courants sous un nombre : à ne PAS masquer (un nombre n'est pas une commune).
MOTS = ["Merci", "Bon", "Fin", "Oui", "Stable", "Total", "Lundi", "Suite",
        "Cordialement", "Signature", "Néant", "Voir Annexe", "Les Fins",
        "Urgent", "Valide"]

ANNONCES = [
    "", "Adresse :", "Domicile :", "Adr :", "Coordonnées :", "Contact :",
    "Lieu de vie :", "Vit à :", "Personne de confiance :", "Code postal :",
    "CP :", "Ville :", "Commune :", "Demeurant :", "Habitant à :",
    "Livraison :", "Expéditeur :", "Réf :", "Courrier :", "Score :",
    "Total :", "Lot 7 :", "Résultat :", "Destinataire :",
]
VIDES = ["", "\n"]  # une ligne vide entre l'annonce et le code postal ou non

NOMS = ["Hugo Roux", "Mme Durand", "Inès SCHMITT", "M. Hugo Roux",
        "Famille Roux", "Dr Léa Petit", "Monsieur et Madame Roux"]
VOIES = ["12 rue des Lilas", "3 avenue de la Gare", "12 Grande Rue",
         "4 Rés. Les Pins", "12 Clos des Vignes", "BP 42"]
ETABS = ["EHPAD Les Tilleuls", "Clinique Les Acacias",
         "Hospitalisé à la Clinique Les Acacias"]
TEL = "06 12 34 56 78"
MAIL = "hugo.roux@exemple.fr"


def nir_valide() -> str:
    base = "1850578006084"  # synthétique : 1, 85, 05, 78, 006, 084
    cle = 97 - (int(base) % 97)
    return f"{base}{cle:02d}"


def iban_fr_valide() -> str:
    bban = "30006000011234567890189"  # clé RIB synthétique non vérifiée : seule la clé IBAN compte
    cle = 98 - (int(bban + "152700") % 97)  # FR = 15 27, + 00
    return f"FR{cle:02d}{bban}"


def voisins(rng: random.Random):
    """Un voisin (famille, ligne, sensible) tiré au hasard."""
    f = rng.choice(["nom", "voie", "etablissement", "telephone", "courriel",
                    "nir", "iban"])
    if f == "nom":
        v = rng.choice(NOMS)
        return f, v, v.split()[-1]
    if f == "voie":
        v = rng.choice(VOIES)
        return f, v, v
    if f == "etablissement":
        v = rng.choice(ETABS)
        return f, v, v.split()[-1]
    if f == "telephone":
        return f, f"Tél {TEL}", TEL
    if f == "courriel":
        return f, f"Courriel : {MAIL}", MAIL
    if f == "nir":
        n = nir_valide()
        return f, f"NIR {n}", n
    n = iban_fr_valide()
    return f, f"IBAN {n}", n


def construire(rng: random.Random, i: int):
    cp, commune = rng.choice(COMMUNES)
    mot = rng.choice(MOTS)
    # Trois formes de la ligne sous le code postal : vraie commune, mot
    # courant, ou vraie commune suivie d'un voisin sur la MÊME ligne.
    forme = rng.choice(["commune", "commune", "mot", "commune_meme_ligne",
                        "mot_meme_ligne", "cp_seul_fin", "commune_puis_mot",
                        "mot_puis_commune", "commune_puis_nom",
                        "nom_puis_commune"])
    annonce = rng.choice(ANNONCES)
    vide = rng.choice(VIDES)
    avant, apres = [], []
    sensibles = [("cp", cp)]
    for _ in range(rng.choice([0, 1, 1, 2])):
        f, ligne, s = voisins(rng)
        avant.append(ligne)
        sensibles.append((f, s))
    for _ in range(rng.choice([0, 1, 1, 2])):
        f, ligne, s = voisins(rng)
        apres.append(ligne)
        sensibles.append((f, s))
    lignes = list(avant)
    if annonce:
        lignes.append(annonce)
    if vide:
        lignes.append("")
    lignes.append(cp)
    mots = []
    if forme == "commune":
        lignes.append(commune)
        sensibles.append(("commune", commune))
    elif forme == "mot":
        lignes.append(mot)
        mots.append(mot)
    elif forme == "commune_meme_ligne":
        extra = rng.choice([("telephone", f"Tél {TEL}", TEL),
                            ("nom", "Mme Durand", "Durand"),
                            ("courriel", MAIL, MAIL)])
        lignes.append(f"{commune}, {extra[1]}")
        sensibles.append(("commune", commune))
        sensibles.append((extra[0], extra[2]))
    elif forme == "commune_puis_mot":  # « Montfaucon Merci »
        lignes.append(f"{commune} {mot}")
        sensibles.append(("commune", commune))
        mots.append(mot)
    elif forme == "mot_puis_commune":  # « Bon Montfaucon »
        lignes.append(f"{mot} {commune}")
        sensibles.append(("commune", commune))
        mots.append(mot)
    elif forme == "commune_puis_nom":  # « Montfaucon Mme Durand »
        lignes.append(f"{commune} {rng.choice(['Mme Durand', 'Durand', 'M. Roux'])}")
        sensibles.append(("commune", commune))
        sensibles.append(("nom", "Durand" if "Durand" in lignes[-1] else "Roux"))
    elif forme == "nom_puis_commune":  # « Mme Durand Montfaucon »
        lignes.append(f"{rng.choice(['Mme Durand', 'Hugo Roux'])} {commune}")
        sensibles.append(("commune", commune))
        sensibles.append(("nom", "Durand" if "Durand" in lignes[-1] else "Roux"))
    elif forme == "mot_meme_ligne":
        extra = rng.choice(["Mme Durand", f"Tél {TEL}"])
        lignes.append(f"{mot} {extra}")
        mots.append(mot)
        sensibles.append(("nom", "Durand") if extra.startswith("Mme")
                         else ("telephone", TEL))
    # « cp_seul_fin » : le code postal est la dernière ligne
    lignes.extend(apres)
    return {
        "id": f"cpv-{i:05d}",
        "text": "\n".join(lignes),
        "forme": forme,
        "annonce": annonce or "(aucune)",
        "sensibles": [{"famille": f, "valeur": v} for f, v in sensibles],
        "mots": mots,
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=3000)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    rng = random.Random(a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for i in range(a.n):
            f.write(json.dumps(construire(rng, i), ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
