#!/usr/bin/env python3
"""Corpus « identifiant groupé précédé d'un nombre ou d'une date » (P2-381).

Au 2e passage de la sonde sur #664, des FINESS, RPPS et NIR sont restés en
clair, en tout ou en partie, quand un nombre ou une date les précède
(« FINESS 05/12/2023⏎031 051 832 », « Ch. 7085 1.89.10.97.79.76 »). Ce corpus
sert à mesurer ces fuites **par famille**, sans rien corriger (décision 46) :
le chiffre par famille dit où une tâche de code rapporterait le plus.

Chaque document porte un identifiant **valide** (clé calculée par
`generate_corpus`, jamais copiée d'une source réelle) annoté dans `entities`.
Le nombre ou la date qui précède est repéré dans `avant_pos` ; il n'est
jamais annoté comme entité. Les axes permettent au scoreur de situer le
défaut :

- type_id : `finess`, `rpps`, `nir` ;
- format : la façon dont l'identifiant est groupé (voir `FORMATS`) ;
- avant : `aucun` (témoin : rien ne précède), `nombre` (4 chiffres), `nombre_court` (2 chiffres), `date_chiffres`
  (« 12/03/2024 »), `date_lettres` (« 12 mars 2024 »), `ch_nombre`
  (« Ch. 7085 ») ;
- separateur : `espace`, `ligne` (retour à la ligne), `insecable` (U+00A0),
  `tabulation` ;
- contexte : `mot_cle` (le libellé « FINESS », « RPPS », « NIR » précède le
  nombre) ou `nu` (un mot neutre).

Données entièrement synthétiques, graine fixe.

Usage :
    python3 generate_corpus_identifiant_groupe.py --n 20 --seed 42 \\
        --out flou/corpus_identifiant_groupe.jsonl
"""

import argparse
import json
import random

from generate_corpus import make_finess, make_nir, make_rpps

# Découpe en groupes de chiffres, par type : (nom du format, tailles, séparateur
# entre groupes). Le format `brut` n'a qu'un groupe.
FORMATS = {
    "finess": [("brut", [9], ""), ("g333", [3, 3, 3], " "),
               ("g2331", [2, 3, 3, 1], " ")],
    "rpps": [("brut", [11], ""), ("g551", [5, 5, 1], " "),
             ("g122222", [1, 2, 2, 2, 2, 2], " "),
             ("g122222_point", [1, 2, 2, 2, 2, 2], ".")],
    "nir": [("brut", [15], ""), ("g_nir_espace", [1, 2, 2, 2, 3, 3, 2], " "),
            ("g_nir_point", [1, 2, 2, 2, 3, 3, 2], ".")],
}
FABRIQUES = {"finess": make_finess, "rpps": make_rpps, "nir": make_nir}

# Début de phrase par type et contexte. Le libellé précède le nombre.
INTRODUCTIONS = {
    "finess": {"mot_cle": "FINESS ", "nu": "Établissement "},
    "rpps": {"mot_cle": "RPPS ", "nu": "Prescripteur "},
    "nir": {"mot_cle": "NIR ", "nu": "Assuré "},
}

SEPARATEURS = {"espace": " ", "ligne": "\n", "insecable": " ",
               "tabulation": "\t"}
# `aucun` est le témoin : rien ne précède l'identifiant (le libellé seul). Il
# dit si la fuite vient du format de l'identifiant ou de ce qui le précède.
AVANTS = ("aucun", "nombre", "nombre_court", "date_chiffres", "date_lettres",
          "ch_nombre")
MOIS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet",
        "août", "septembre", "octobre", "novembre", "décembre"]


def groupe(chiffres, tailles, sep):
    """Découpe `chiffres` selon `tailles`, groupes joints par `sep`."""
    assert sum(tailles) == len(chiffres)
    morceaux, i = [], 0
    for t in tailles:
        morceaux.append(chiffres[i:i + t])
        i += t
    return sep.join(morceaux)


def avant(famille, rng):
    """Rend le nombre ou la date qui précède l'identifiant."""
    j, m, a = rng.randrange(1, 29), rng.randrange(1, 13), rng.randrange(2019, 2027)
    if famille == "aucun":
        return ""
    if famille == "nombre":
        return str(rng.randrange(1000, 10000))
    if famille == "nombre_court":
        return str(rng.randrange(10, 100))
    if famille == "date_chiffres":
        s = rng.choice(["/", "/", ".", "-"])
        return f"{j:02d}{s}{m:02d}{s}{a}"
    if famille == "date_lettres":
        return f"{j} {MOIS[m - 1]} {a}"
    return f"Ch. {rng.randrange(1000, 10000)}"


def construit(n, seed):
    """`n` documents par (type, format, avant, séparateur, contexte), dans un
    ordre stable."""
    rng = random.Random(seed)
    docs = []
    for type_id, formats in FORMATS.items():
        for nom_format, tailles, sep_g in formats:
            for fam in AVANTS:
                for nom_sep, sep in SEPARATEURS.items():
                    if fam == "aucun" and nom_sep != "espace":
                        continue  # sans nombre, le séparateur n'existe pas
                    if fam == "aucun":
                        sep = ""
                    for contexte in ("mot_cle", "nu"):
                        for _ in range(n):
                            chiffres = FABRIQUES[type_id](rng)
                            valeur = groupe(chiffres, tailles, sep_g)
                            prefixe = INTRODUCTIONS[type_id][contexte]
                            nombre = avant(fam, rng)
                            texte = (f"{prefixe}{nombre}{sep}{valeur}"
                                     " noté au dossier.")
                            a0 = len(prefixe)
                            start = a0 + len(nombre) + len(sep)
                            docs.append({
                                "id": len(docs),
                                "text": texte,
                                "entities": [{"type": type_id, "start": start,
                                              "end": start + len(valeur)}],
                                "avant_pos": {"start": a0,
                                              "end": a0 + len(nombre)},
                                "type_id": type_id,
                                "format": nom_format,
                                "avant": fam,
                                "separateur": nom_sep,
                                "contexte": contexte,
                            })
    return docs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=20,
                    help="documents par (type, format, avant, séparateur, contexte)")
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    docs = construit(args.n, args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} documents écrits dans {args.out}")


if __name__ == "__main__":
    main()
