#!/usr/bin/env python3
"""Corpus « code postal et commune sous une ligne de nom ou d'établissement » (P2-382).

Fuites anciennes relevées par la sonde sur #669, identiques sur `main` :
« Mme Durand⏎25290⏎Montfaucon », « EHPAD Les Tilleuls⏎25290⏎Montfaucon »,
« BP 42⏎25290⏎Montfaucon », « Né le 12/03/1950⏎25290⏎Montfaucon »,
« Adresse :⏎Hugo Roux⏎25290⏎Montfaucon ». Ce corpus mesure, famille de ligne
précédente par famille, ce que `Ecluse.redact` fait du code postal et de la
commune qui suivent sur leurs propres lignes. Rien n'est corrigé ici
(décision 46) ; l'exception inverse (laisser en clair) est abandonnée
(décision 43) : on ne cherche qu'à masquer davantage.

Groupes :
- `cp_sous_ligne` : une ligne précédente, puis le code postal seul sur sa
  ligne, puis (selon `forme`) la commune sur la ligne suivante. Annotations :
  `cp` (les cinq chiffres), `commune` (si présente), `avant` (la ligne
  précédente, type `nom` ou `etablissement` quand elle en porte un).
- `temoin_nombre` : le **témoin de faux positifs** de la correction à venir.
  Même ligne précédente, mais un nombre à cinq chiffres qui n'est pas un code
  postal (score, quantité, numéro de lot…), seul sur sa ligne, suivi d'un mot
  courant. Toute règle qui masquerait davantage le code postal sous une ligne
  de nom doit être mesurée contre lui (un nombre masqué à tort ne coûte que de
  la lisibilité, une adresse laissée en clair est une fuite).

Axes (tous équilibrés) :
- `famille` : `nom` (« Hugo Roux »), `civilite_nom` (« Mme Durand »),
  `etablissement` (« EHPAD Les Tilleuls »), `bp` (« BP 42 »), `complement`
  (« Bâtiment B », « Le Bourg », « ZA des Prés »), `date` (« Né le
  12/03/1950 »), `libelle` (« Adresse : »), `libelle_nom` (« Adresse :⏎Hugo
  Roux », deux lignes) ;
- `vide` : `non` ou `oui` (une ligne vide entre la ligne précédente et le code
  postal) ;
- `forme` : `cp_commune` (code postal puis commune en clair) ou `cp_seul` ;
- `casse` : `mixte` ou `capitales` (la commune, et le nom s'il y en a un) ;
- `suite` : `rien` (le texte s'arrête) ou `ligne` (une ligne de prose suit).

Valeurs synthétiques (noms de `generate_corpus.py`, établissements génériques,
communes réelles de Franche-Comté : des noms de lieux, pas des données
personnelles). Graine fixe.

Usage :
    python3 bench/generate_corpus_cp_sous_ligne.py --seed 42 \\
        --out bench/flou/corpus_cp_sous_ligne.jsonl [--par-forme 10]
"""

import argparse
import json
import os
import random

from generate_corpus import NOMS, PRENOMS

FAMILLES = ["nom", "civilite_nom", "etablissement", "bp", "complement", "date",
            "libelle", "libelle_nom"]
CASSES = ["mixte", "capitales"]
VIDES = ["non", "oui"]
FORMES = ["cp_commune", "cp_seul"]
SUITES = ["rien", "ligne"]

COMMUNES = [("25290", "Montfaucon"), ("25000", "Besançon"),
            ("70000", "Vesoul"), ("39100", "Dole"), ("90000", "Belfort"),
            ("25300", "Pontarlier"), ("70200", "Lure"), ("39000", "Lons-le-Saunier"),
            ("70400", "Héricourt"), ("25200", "Montbéliard")]
ETABLISSEMENTS = ["EHPAD Les Tilleuls", "Clinique Saint-Michel",
                  "Foyer Les Glycines", "Résidence Les Charmilles",
                  "Centre hospitalier de Vesoul", "MAS Les Hirondelles"]
COMPLEMENTS = ["Bâtiment B", "Résidence des Tilleuls", "Le Bourg",
               "ZA des Prés", "Lieu-dit Les Fins", "Appartement 12"]
LIBELLES = ["Adresse :", "Domicile :", "Courrier :", "Suivi :", "Coordonnées :"]
CIVILITES = ["M.", "Mme", "Mlle", "Monsieur", "Madame"]
FEMININ = {"Mme", "Mlle", "Madame"}
FEMININS = {"Fatou", "Inès", "Léa", "Chloé", "Nadia", "Sofia", "Margaux"}
MOTS_SUIVANTS = ["Bon", "Merci", "Stable", "Fin", "Total", "Reçu", "Oui"]
PROSE = ["Merci de confirmer la réception.", "Le dossier est complet.",
         "Rendez-vous à prévoir."]


def une_date(rng):
    return f"{rng.randint(1, 28):02d}/{rng.randint(1, 12):02d}/{rng.randint(1925, 2005)}"


def une_ligne_avant(rng, famille, casse):
    """(texte, type annoté ou None, sous-plage annotée) de la ligne précédente.

    La sous-plage donne l'étendue de ce qui est sensible dans la ligne (le nom
    avec sa civilité, l'établissement) ; elle sert à savoir si la ligne
    précédente elle-même est masquée, ce que le scoreur note à titre
    d'information, sans en faire le sujet de la mesure.
    """
    prenom, nom = rng.choice(PRENOMS), rng.choice(NOMS)
    capitales = casse == "capitales"
    nom_complet = f"{prenom} {nom}"
    if capitales:
        nom_complet = nom_complet.upper()
    if famille == "nom":
        return nom_complet, "nom", (0, len(nom_complet))
    if famille == "civilite_nom":
        feminin = prenom in FEMININS or (prenom == "Camille"
                                         and rng.random() < 0.5)
        civ = rng.choice([c for c in CIVILITES if (c in FEMININ) == feminin])
        if capitales:
            civ = civ.upper()
            texte = f"{civ} {nom.upper()}"
        else:
            texte = f"{civ} {nom}"
        return texte, "nom", (0, len(texte))
    if famille == "etablissement":
        e = rng.choice(ETABLISSEMENTS)
        e = e.upper() if capitales else e
        return e, "etablissement", (0, len(e))
    if famille == "bp":
        return f"BP {rng.randint(2, 99)}", None, None
    if famille == "complement":
        c = rng.choice(COMPLEMENTS)
        return (c.upper() if capitales else c), None, None
    if famille == "date":
        return f"Né le {une_date(rng)}", None, None
    if famille == "libelle":
        lib = rng.choice(LIBELLES)
        return (lib.upper() if capitales else lib), None, None
    if famille == "libelle_nom":
        lib = rng.choice(LIBELLES)
        lib = lib.upper() if capitales else lib
        return f"{lib}\n{nom_complet}", "nom", (len(lib) + 1,
                                               len(lib) + 1 + len(nom_complet))
    raise ValueError(famille)


def un_doc(rng, groupe, famille, vide, forme, casse, suite):
    avant, type_avant, plage = une_ligne_avant(rng, famille, casse)
    cp, commune = rng.choice(COMMUNES)
    if groupe == "temoin_nombre":
        # Même forme, mais un nombre à cinq chiffres tiré au hasard (score,
        # quantité, lot…), suivi d'un mot courant : le témoin ne porte aucune
        # annotation d'adresse, il compte ce que `main` masque à tort.
        cp = str(rng.randint(10000, 99999))
        commune = rng.choice(MOTS_SUIVANTS)
    commune_t = commune.upper() if casse == "capitales" else commune
    separateur = "\n\n" if vide == "oui" else "\n"
    texte = f"{avant}{separateur}{cp}"
    d_cp = len(avant) + len(separateur)
    doc = {"groupe": groupe, "famille": famille, "vide": vide, "forme": forme,
           "casse": casse, "suite": suite, "entities": [],
           "cp": {"start": d_cp, "end": d_cp + 5}}
    if forme == "cp_commune" and groupe == "cp_sous_ligne":
        d_c = len(texte) + 1
        texte += f"\n{commune_t}"
        doc["commune"] = {"start": d_c, "end": d_c + len(commune_t)}
    elif groupe == "temoin_nombre":
        texte += f"\n{commune_t}"  # le mot courant d'après
    if suite == "ligne":
        texte += "\n" + rng.choice(PROSE)
    if type_avant:
        doc["avant"] = {"type": type_avant, "start": plage[0], "end": plage[1]}
    doc["text"] = texte
    # Annotation de référence (jamais lue par le scoreur : il lit `cp`,
    # `commune` et `avant`) : le code postal et la commune forment une adresse.
    if groupe == "cp_sous_ligne":
        fin = doc["commune"]["end"] if "commune" in doc else d_cp + 5
        doc["entities"] = [{"type": "adresse", "start": d_cp, "end": fin}]
    return doc


def formes():
    return [(f, v, fo, c, s) for f in FAMILLES for v in VIDES for fo in FORMES
            for c in CASSES for s in SUITES]


def construit(seed, par_forme=10):
    rng = random.Random(f"{seed}:cp_sous_ligne")
    docs = []
    for f in formes():
        for _ in range(par_forme):
            docs.append(un_doc(rng, "cp_sous_ligne", *f))
    # Témoin : la commune n'existe pas (un mot courant suit), `forme` y vaut
    # toujours `cp_commune` ; on ne garde que les axes qui ont un sens.
    for f in FAMILLES:
        for v in VIDES:
            for c in CASSES:
                for s in SUITES:
                    for _ in range(par_forme):
                        docs.append(un_doc(rng, "temoin_nombre", f, v,
                                           "cp_commune", c, s))
    for i, d in enumerate(docs):
        d["id"] = i
    return docs


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--par-forme", type=int, default=10)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construit(a.seed, a.par_forme)
    dossier = os.path.dirname(a.out)
    if dossier:
        os.makedirs(dossier, exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} documents écrits dans {a.out}")


if __name__ == "__main__":
    main()
