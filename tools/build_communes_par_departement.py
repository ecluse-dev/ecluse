#!/usr/bin/env python3
"""Construit `communes_par_departement.dart` (paquet `ecluse_redact`) a partir
du referentiel des communes deja versionne (P2-386).

Pourquoi une table embarquee : `AdresseDetector` est un detecteur pur et
synchrone, appele par `Ecluse.redact` sans option ; il ne peut ni charger un
asset ni attendre. La regle de P2-386 (« code postal seul sur sa ligne, puis
une ligne qui est exactement une commune du departement de ce code postal »)
a besoin de **toutes** les communes (34 875), pas seulement des grandes : la
forme seule d'un mot a majuscule ne distingue pas « Besancon » de « Bon »
(P2-385, 182 temoins sur 280 masques a tort). Le departement du code postal
est le filtre qui rend la table assez selective.

Cle d'une commune : la colonne `NORM` (ou, pour un libelle a ligature, `LIBELLE` ;
voir `cle_libelle`), toute ponctuation remplacee par une
espace, « ST » / « STE » lus « SAINT » / « SAINTE », article initial (LE, LA,
LES, L) retire quand le nom compte un autre mot. `AdresseDetector` applique
la meme normalisation a la ligne lue (`cleCommune`).

Sortie : une chaine par departement, une cle par ligne, triee, dedoublonnee ;
departements dans l'ordre. Deterministe, aucun acces reseau.

Source : `packages/ecluse_reference/assets/geo_communes.csv.gz` (INSEE, Code
officiel geographique, Licence Ouverte v2.0 : `DATA_SOURCES.md`).

Usage, depuis la racine :
    python3 tools/build_communes_par_departement.py
    python3 tools/build_communes_par_departement.py --verifie  # code 1 si perime
"""

import argparse
import gzip
import os
import re
import sys
import unicodedata

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
COMMUNES = os.path.join(RACINE, "packages", "ecluse_reference", "assets",
                        "geo_communes.csv.gz")
SORTIE = os.path.join(RACINE, "packages", "ecluse_redact", "lib", "src",
                      "heuristics", "communes_par_departement.dart")
ARTICLES = {"LE", "LA", "LES", "L"}
ABREVIATIONS = {"ST": "SAINT", "STE": "SAINTE"}


def cle(norm):
    """« L ABERGEMENT (ST) X » -> « ABERGEMENT SAINT X » (voir l'en-tete)."""
    mots = re.sub(r"[^A-Z0-9]+", " ", norm.upper()).split()
    mots = [ABREVIATIONS.get(m, m) for m in mots]
    if len(mots) > 1 and mots[0] in ARTICLES:
        mots = mots[1:]
    return " ".join(mots)


def cle_libelle(libelle):
    """Cle d'une commune dont le libelle porte une ligature (« Œuilly »).

    La colonne `NORM` du referentiel perd la ligature (« UILLY ») alors que
    `normName` cote Dart la lit « OE » (« OEUILLY ») : 109 communes n'etaient
    jamais retrouvees (sonde sur #696, P2-391). La cle est donc calculee depuis
    `LIBELLE` : ligatures developpees, accents retires, puis `cle`.
    """
    t = libelle.replace("œ", "oe").replace("Œ", "OE")
    t = t.replace("æ", "ae").replace("Æ", "AE")
    t = unicodedata.normalize("NFD", t)
    t = "".join(c for c in t if not unicodedata.combining(c))
    return cle(t)


def par_departement(lignes):
    """{departement: [cles triees]} pour des lignes `COM;DEP;REG;PMUN;NORM;...`."""
    table = {}
    for ligne in lignes:
        champs = ligne.rstrip("\n").split(";")
        if len(champs) < 6 or not champs[1] or not champs[4]:
            continue
        ligature = any(c in champs[5] for c in "œŒæÆ")
        k = cle_libelle(champs[5]) if ligature else cle(champs[4])
        if k:
            table.setdefault(champs[1], set()).add(k)
    return {d: sorted(table[d]) for d in sorted(table)}


def rend_dart(table):
    total = sum(len(v) for v in table.values())
    lignes = [
        "// FICHIER GENERE par tools/build_communes_par_departement.py : ne pas",
        "// le modifier a la main. Regenerer apres tout changement du referentiel",
        "// des communes ; un test en verifie la parite.",
        "",
        "/// Communes de France par departement (P2-386) : "
        f"{total} cles dans {len(table)}",
        "/// departements, une cle par ligne. Cle : nom du referentiel public",
        "/// (INSEE, Code officiel geographique, Licence Ouverte v2.0) en",
        "/// capitales sans accent, ponctuation remplacee par une espace,",
        "/// « ST » lu « SAINT », article initial retire.",
        "///",
        "/// Interne au paquet : non exporte par `ecluse_redact.dart`.",
        "const Map<String, String> communesParDepartement = {",
    ]
    for dep, cles in table.items():
        lignes.append(f"  '{dep}': '''")
        lignes += cles
        lignes.append("''',")
    lignes += ["};", ""]
    return "\n".join(lignes)


def construit():
    with gzip.open(COMMUNES, "rt", encoding="utf-8") as f:
        next(f)
        table = par_departement(f)
    if not table:
        raise ValueError("aucune commune retenue : referentiel illisible ?")
    return rend_dart(table)


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--verifie", action="store_true",
                   help="ne rien ecrire ; code 1 si le fichier est perime")
    a = p.parse_args()
    contenu = construit()
    if a.verifie:
        with open(SORTIE, encoding="utf-8") as f:
            if f.read() != contenu:
                print("communes_par_departement.dart est perime : relancer "
                      "tools/build_communes_par_departement.py")
                sys.exit(1)
        print("communes_par_departement.dart est a jour")
        return
    with open(SORTIE, "w", encoding="utf-8") as f:
        f.write(contenu)
    print(f"{os.path.relpath(SORTIE, RACINE)} : {len(contenu)} octets")


if __name__ == "__main__":
    main()
