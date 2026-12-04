#!/usr/bin/env python3
"""Témoins « identifiant suivi d'un nombre ordinaire » (P2-366).

P2-362 a fait garder, à la résolution des chevauchements, le morceau qui dépasse
d'un candidat structurel écarté (« 12 » d'un FINESS devant un RPPS plus long).
Le revers : un nombre ordinaire collé à un identifiant (un montant, une durée,
un âge, une quantité) peut être avalé par une fenêtre RPPS qui passe Luhn par
hasard, et le morceau gardé le masque à tort (« RPPS : 3.82.11.67.34.21 829
euros » → « [RPPS_1] [RPPS_2] euros »).

Chaque document porte un identifiant (annoté dans `entities`) suivi, sur la même
ligne ou la suivante, d'un nombre ordinaire (`suite`, jamais annoté : il doit
rester lisible). Les familles d'identifiant couvrent les cas où le gagnant d'un
chevauchement est moins sûr que l'écarté : NIR à clé fausse (0,3), FINESS ou
SIRET sans libellé (0,5), RPPS contre RPPS (0,9), et le cas que P2-362 doit
garder (FINESS libellé, `fuite_p2_362` : il doit rester entièrement masqué).

Données entièrement synthétiques (clés calculées), graine fixe.

Usage :
    python3 generate_corpus_morceau_ecarte.py --n 60 --seed 42 \\
        --out flou/corpus_morceau_ecarte.jsonl
"""

import argparse
import json
import random

from generate_corpus import (luhn_digit, make_finess, make_nir, make_rpps,
                             trap_nir_bad_key)

NOMS_PERSONNES = ["Durand, Paul", "MARTIN Claire", "Mme Leroy Anne",
                  "Bernard Louis"]
UNITES = ["euros", "jours", "ans", "kg", "comprimés", "séances", "minutes",
          "lits"]
SEPARATEURS = {"espace": " ", "ligne": "\n"}


def rpps_pointe(rng):
    r = make_rpps(rng)
    return "RPPS : ", ".".join([r[0], r[1:3], r[3:5], r[5:7], r[7:9], r[9:11]]), "rpps"


def rpps_espace(rng):
    r = make_rpps(rng)
    return "N° RPPS : ", f"{r[:5]} {r[5:10]} {r[10]}", "rpps"


def nir_cle_fausse(rng):
    # Séparateurs réguliers seulement : le groupe 2 59 11 75 951 680 18.
    while True:
        v = trap_nir_bad_key(rng)
        if v.replace(" ", "").replace(".", "").isdigit() and " " in v:
            return "NIR : ", v, "nir"


def finess_libelle(rng):
    f = make_finess(rng)
    return "N° FINESS : ", f"{f[:2]} {f[2:5]} {f[5:8]} {f[8]}", "finess"


def finess_nu(rng):
    f = make_finess(rng)
    return rng.choice(NOMS_PERSONNES) + "\n", f"{f[:2]} {f[2:5]} {f[5:8]} {f[8]}", "finess"


def siret_nu(rng):
    s = luhn_digit("".join(rng.choice("0123456789") for _ in range(13)))
    return "Entreprise ", f"{s[:3]} {s[3:6]} {s[6:9]} {s[9:]}", "siren"


# (nom, fabrique) ; le nom est l'axe `famille` du scoreur.
FAMILLES = {
    "rpps_pointe": rpps_pointe,
    "rpps_espace": rpps_espace,
    "nir_cle_fausse": nir_cle_fausse,
    "finess_libelle": finess_libelle,
    "finess_nu": finess_nu,
    "siret_nu": siret_nu,
}

def _date(rng):
    return f"{rng.randrange(1, 29):02d}/{rng.randrange(1, 13):02d}/{rng.randrange(1990, 2027)}"


def finess_date(rng):
    """FINESS libellé précédé d'une date collée (P2-371) : la date est lue
    comme un téléphone, le FINESS écarté doit garder sa queue."""
    f = make_finess(rng)
    return ("Finess : " + _date(rng) + " ",
            f"{f[:2]} {f[2:5]} {f[5:8]} {f[8]}", "finess")


def rpps_groupe_nombre(rng):
    """RPPS libellé groupé 1-2-2-2-2-2 précédé d'un nombre (P2-371)."""
    r = make_rpps(rng)
    return (f"RPPS : {rng.randrange(10, 100)} ",
            f"{r[0]} {r[1:3]} {r[3:5]} {r[5:7]} {r[7:9]} {r[9:11]}", "rpps")


# Familles « date ou nombre AVANT l'identifiant », sans nombre voisin après :
# le scoreur ne mesure que l'identifiant resté en clair. Séparateurs propres,
# ajoutés après les autres familles pour ne pas déplacer leur flux aléatoire.
FAMILLES_AVANT = {
    "finess_date": finess_date,
    "rpps_groupe_nombre": rpps_groupe_nombre,
}
SEPARATEURS_AVANT = {"espace": " ", "insecable": "\u00a0", "tabulation": "\t",
                     "ligne": "\n"}

# Les familles où le nombre voisin est un témoin ordinaire à ne pas masquer ;
# `finess_libelle` est la fuite de P2-362 : l'identifiant doit rester couvert.


def suite(rng):
    nombre = rng.choice([rng.randrange(10, 1000), rng.randrange(1000, 10000),
                         rng.choice([150, 829, 463, 1250, 3645, 72])])
    return f"{nombre} {rng.choice(UNITES)}"


def construit(n, seed):
    """`n` documents par (famille, séparateur), dans un ordre stable."""
    rng = random.Random(seed)
    docs = []
    for famille, fabrique in FAMILLES.items():
        for nom_sep, sep in SEPARATEURS.items():
            for _ in range(n):
                debut_phrase, valeur, type_id = fabrique(rng)
                s = suite(rng)
                texte = f"{debut_phrase}{valeur}{sep}{s} noté au dossier."
                start = len(debut_phrase)
                end = start + len(valeur)
                s_start = end + len(sep)
                docs.append({
                    "id": len(docs),
                    "text": texte,
                    "entities": [{"type": type_id, "start": start, "end": end}],
                    "suite": {"start": s_start, "end": s_start + len(s)},
                    "type_id": type_id,
                    "famille": famille,
                    "separateur": nom_sep,
                })
    for famille, fabrique in FAMILLES_AVANT.items():
        for nom_sep, sep in SEPARATEURS_AVANT.items():
            for _ in range(n):
                debut_phrase, valeur, type_id = fabrique(rng)
                # Le séparateur remplace l'espace final du préfixe.
                prefixe = debut_phrase[:-1] + sep
                start = len(prefixe)
                end = start + len(valeur)
                docs.append({
                    "id": len(docs),
                    "text": f"{prefixe}{valeur} noté au dossier.",
                    "entities": [{"type": type_id, "start": start, "end": end}],
                    "suite": None,
                    "type_id": type_id,
                    "famille": famille,
                    "separateur": nom_sep,
                })
    return docs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=60,
                    help="documents par (famille, séparateur)")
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
