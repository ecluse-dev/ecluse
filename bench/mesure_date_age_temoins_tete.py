#!/usr/bin/env python3
"""P2-523 (mesure préalable) : témoins de la forme « X - D - N ans » en tête de
ligne, avec l'option « date + âge », et plafond que permet la règle INSEE.

La sonde de #874 a mesuré 64 faux positifs nouveaux sur 115 témoins (jours et
mois, sigles, mots d'usage, communes…) : la date est masquée alors que X n'est
pas une personne. La fiche P2-523 demande de passer chaque famille sous 10 %
**sans** démasquer un nom possible : « tout mot présent dans les fichiers INSEE
(`patronymes_effectifs.tsv.gz`, `first_names_effectifs.tsv.gz`) reste traité
comme un nom possible ». Ce script chiffre les deux à la fois :

 1. le taux de faux positifs de `main`, par famille (témoin : date 12/03/2016,
    « 10 ans », la coïncidence que la sonde provoquait) ;
 2. le **plancher** de faux positifs atteignable si l'on retire du masquage
    tous les mots qui ne sont ni patronyme ni prénom INSEE, et aucun autre ;
 3. le même plancher si l'on n'épargnait que les mots INSEE d'effectif faible
    (seuils 100, 1 000 : choix du mainteneur, rien n'est décidé ici) ;
 4. le rappel de `main` sur des **noms réels** (patronymes INSEE qui sont aussi
    des communes ou des mots d'usage) en tête de ligne, date de naissance
    cohérente : c'est ce qu'un resserrement ferait perdre.

Données 100 % synthétiques, graine explicite (42), aucune horloge (date de
référence 31/12/2026 du runner `bench/mesure_date_age_option.dart`) :

    python3 bench/mesure_date_age_temoins_tete.py generer --out CORPUS
    dart run --packages=.dart_tool/package_config.json \\
        bench/mesure_date_age_option.dart CORPUS SORTIE
    python3 bench/mesure_date_age_temoins_tete.py scorer CORPUS SORTIE

Chemin : `Ecluse.redact` via la démo et le sas (comme P2-494), option activée.
Les mots des témoins sont ceux que la sonde de #874 a publiés (mots communs,
noms de communes, sigles) ; aucune donnée personnelle. Aucun texte de document
n'est imprimé hors de ces mots de témoin.
"""

import argparse
import gzip
import json
import random
import sys
import unicodedata
from pathlib import Path

from score_dates_sans_naissance import lire

RACINE = Path(__file__).resolve().parent.parent
ASSETS = RACINE / "packages" / "ecluse_reference" / "assets"

# Familles de la sonde de #874 (mots publiés dans son compte rendu).
TEMOINS = {
    "mots_usage": "Bilan Historique Rappel Note Synthèse Point Objet Réunion "
                  "Travaux Partenariat Jumelage Adhésion Inauguration "
                  "Anniversaire Ancienneté".split(),
    "jours_mois": "Lundi Mardi Mercredi Jeudi Vendredi Samedi Dimanche "
                  "Janvier Mars Septembre Décembre Printemps".split(),
    "communes": ["Besançon", "Vesoul", "Dole", "Montbéliard", "Pontarlier",
                 "Belfort", "Lure", "Gray", "Morteau", "Champagnole",
                 "Saint Claude"],
    "sigles": "ESAT SAVS CVS IME MAS FAM SESSAD CCAS CPAM ARS SAMSAH "
              "UNESCO".split(),
    "sigle_mot": ["ESAT Atelier", "IME Soleil", "CCAS Ville", "MAS Horizon",
                  "FAM Oasis", "SAVS Nord", "CVS Bilan", "EHPAD Accueil",
                  "PMI Centre", "ARS Rapport"],
    "objets_durees": "Toiture Ascenseur Chaufferie Concession Formation Prêt "
                     "Accord Bureau Engagement Service Association "
                     "Entreprise".split(),
}
# Familles de noms réels (rappel). Tirées avec la graine des fichiers INSEE.
REELS = ["reels_communes", "reels_mots_usage"]
SEUILS = [0, 100, 1000]  # effectif INSEE au-dessous duquel un mot est épargné


def norm(s):
    s = unicodedata.normalize("NFD", s.upper())
    return "".join(c for c in s if unicodedata.category(c) != "Mn")


def _effectifs(nom_fichier):
    d = {}
    with gzip.open(ASSETS / nom_fichier, "rt", encoding="utf-8") as fh:
        for l in fh:
            if l.startswith("#") or "\t" not in l:
                continue
            mot, eff = l.rstrip("\n").split("\t")[:2]
            d[norm(mot)] = d.get(norm(mot), 0) + int(eff)
    return d


def effectif_insee(mot, patros, prenoms):
    """Effectif INSEE maximal du mot, patronyme ou prénom (0 si absent)."""
    return max(patros.get(norm(mot), 0), prenoms.get(norm(mot), 0))


def _communes():
    noms = set()
    with gzip.open(ASSETS / "geo_communes.csv.gz", "rt", encoding="utf-8") as fh:
        next(fh)
        for l in fh:
            noms.add(l.rstrip("\n").split(";")[4])
    return noms


def generer(graine=42, n_reels=40):
    rng = random.Random(graine)
    patros, prenoms = _effectifs("patronymes_effectifs.tsv.gz"), _effectifs(
        "first_names_effectifs.tsv.gz")
    docs = []
    for fam, mots in TEMOINS.items():
        for i, mot in enumerate(mots):
            # Témoin : durée qui coïncide avec le temps écoulé depuis la date.
            docs.append({"id": f"{fam}-{i:03d}", "famille": fam, "mots": mot,
                         "date": "12/03/2016",
                         "text": f"{mot} - 12/03/2016 - 10 ans"})
    communes = _communes()
    candidats = sorted(m for m, e in patros.items()
                       if e >= 300 and m in communes and " " not in m
                       and m.isalpha() and len(m) >= 4)
    usage = [m for m in TEMOINS["mots_usage"] + TEMOINS["jours_mois"]
             if patros.get(norm(m), 0) > 0]
    for fam, source in (("reels_communes", candidats),
                        ("reels_mots_usage", usage)):
        choisis = rng.sample(source, min(n_reels, len(source)))
        for i, mot in enumerate(sorted(choisis)):
            mot = mot[:1].upper() + mot[1:].lower()
            annee = rng.randint(1935, 2000)
            d = f"{rng.randint(1, 28):02d}/{rng.randint(1, 12):02d}/{annee}"
            docs.append({"id": f"{fam}-{i:03d}", "famille": fam, "mots": mot,
                         "date": d,
                         "text": f"{mot} - {d} - {2026 - annee} ans"})
    return docs


def plancher(docs, seuil, patros, prenoms, masquees):
    """Faux positifs restants (sur les documents masqués par `main`) si on
    épargne tout mot dont l'effectif INSEE est inférieur à `seuil` (seuil 0 :
    seuls les mots absents des fichiers INSEE sont épargnés). Un document est
    épargné dès qu'un de ses mots l'est (la règle actuelle refuse un nom si
    l'un de ses deux mots est exclu)."""
    k = 0
    for d in docs:
        if d["id"] not in masquees:
            continue
        mots = d["mots"].split()
        epargne = any(effectif_insee(m, patros, prenoms) < max(seuil, 1)
                      for m in mots)
        k += not epargne
    return k


def scorer(chemin_corpus, chemin_sortie):
    docs, sorties = lire(chemin_corpus), lire(chemin_sortie)
    par_id = {s["id"]: s for s in sorties}
    manquants = [d["id"] for d in docs if d["id"] not in par_id]
    if manquants:
        raise SystemExit(f"ÉCHEC : {len(manquants)} document(s) sans sortie")
    patros, prenoms = _effectifs("patronymes_effectifs.tsv.gz"), _effectifs(
        "first_names_effectifs.tsv.gz")
    print("# chemin : Ecluse.redact (démo et sas), option « date + âge » "
          "activée, date de référence 31/12/2026")
    print("# faux positifs = date masquée sur un témoin qui n'est pas une "
          "personne ; rappel = date masquée sur un nom réel")
    ecart = 0
    for chemin in ("demo", "sas"):
        print(f"## chemin {chemin}")
        for fam in list(TEMOINS) + REELS:
            ds = [d for d in docs if d["famille"] == fam]
            masquees = {d["id"] for d in ds
                        if d["date"] not in par_id[d["id"]][f"{chemin}_on"]}
            clair_off = sum(d["date"] not in par_id[d["id"]][f"{chemin}_off"]
                            for d in ds)
            ecart += clair_off  # sans l'option, jamais masquée sur ces formes
            n, k = len(ds), len(masquees)
            if fam in TEMOINS:
                planchers = " ; ".join(
                    f"seuil {s}: {plancher(ds, s, patros, prenoms, masquees)}"
                    f"/{n}" for s in SEUILS)
                print(f"{fam:<17} faux positifs main {k:>2}/{n:<2} "
                      f"({100 * k / n:4.0f} %) | plancher INSEE : {planchers}")
            else:
                print(f"{fam:<17} date masquée (rappel) {k:>2}/{n:<2} "
                      f"({100 * k / n:4.0f} %)")
    print(f"## masquages sans l'option sur ces formes : {ecart} (attendu 0)")
    return 0 if ecart == 0 else 1


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--out", required=True)
    s = sp.add_parser("scorer")
    s.add_argument("corpus")
    s.add_argument("sortie")
    a = ap.parse_args(argv[1:])
    if a.cmd == "generer":
        docs = generer(a.seed)
        with open(a.out, "w", encoding="utf-8") as fh:
            for d in docs:
                fh.write(json.dumps(d, ensure_ascii=False) + "\n")
        print(f"{a.out} : {len(docs)} documents")
        return 0
    return scorer(a.corpus, a.sortie)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
