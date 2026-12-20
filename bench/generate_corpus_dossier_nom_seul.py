#!/usr/bin/env python3
"""Corpus synthétique pour P2-799 : un nom d'un seul mot derrière « dossier de ».

Question : « dossier de rousseau. » (nom de famille seul, sans prénom ni
civilité, sans capitale) reste-t-il en clair dans la sortie de `Ecluse.redact`
(ce que reçoit le LLM) ? Et combien de compléments de dossier courants
(« dossier de bilan ») sont masqués à tort ?

Familles, chacune en minuscules et en capitales (la majuscule initiale est déjà
couverte par le détecteur de noms, P2-793 § 3), `N_PAR_CASSE` textes par case :
- `nom` : un nom de famille à la place `{x}` ; moitié PRÉSENTS au fichier INSEE
  des patronymes (`source` = `referentiel`), moitié INVENTÉS (`invente`) ;
- `temoin_mot_usage` : un mot d'usage d'un dossier de la liste fermée
  `MOTS_USAGE` (« bilan », « mesure », « travail », « annuel »…) : tout jeton
  de nom y est en trop ;
- `temoin_sans_nom` : « la voisine » à la place (aucun nom).

Les noms viennent de `generate_corpus_nom_apres_avec.py` (mêmes listes, mêmes
tirages) : aucun nom de personne rencontrée, jamais associés à autre chose
qu'un gabarit fabriqué. Le chiffre dit un pire cas de forme, pas une proportion
de dossiers.

Usage :
    python3 bench/generate_corpus_dossier_nom_seul.py --seed 42 \\
        --out bench/qi/corpus_dossier_nom_seul.jsonl
"""

import argparse
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_corpus_nom_apres_avec as base  # noqa: E402

GABARITS = ["dossier de {x}. bilan fait.", "Le dossier de {x} est incomplet.",
            "dossier de {x}, à classer.",
            "Le dossier de {x} a été transmis hier.",
            "Merci de préparer le dossier de {x}."]
# Liste fermée : compléments courants d'un dossier (P2-799).
MOTS_USAGE = ["bilan", "mesure", "travail", "annuel", "presse", "projet",
              "formation", "évaluation", "réunion", "demande", "stage",
              "recours", "inscription", "réorientation", "orientation",
              "accueil", "signalement", "partenariat", "sécurité", "qualité"]
SANS_NOM = "la voisine"
N_PAR_CASSE = 60
FAMILLES = ("nom", "temoin_mot_usage", "temoin_sans_nom")


def construire(seed):
    rng = random.Random(seed)
    ref = base.charge_patronymes()
    moitie = N_PAR_CASSE // 2
    docs = []
    for casse in ("minuscules", "capitales"):
        for famille in FAMILLES:
            du_ref = base.noms_du_referentiel(ref, rng, moitie)
            inventes = [rng.choice(base.NOMS_INVENTES) for _ in range(moitie)]
            for i in range(N_PAR_CASSE):
                source = "referentiel" if i < moitie else "invente"
                nom = du_ref[i] if i < moitie else inventes[i - moitie]
                attendu = []
                if famille == "nom":
                    x, attendu = nom.lower(), [nom]
                elif famille == "temoin_mot_usage":
                    x, source = MOTS_USAGE[i % len(MOTS_USAGE)], "sans_objet"
                else:
                    x, source = SANS_NOM, "sans_objet"
                texte = GABARITS[i % len(GABARITS)].format(x=x)
                if casse == "capitales":
                    texte = texte.upper()
                else:
                    texte = texte[0].lower() + texte[1:]
                docs.append({"id": f"dns-{len(docs):04d}", "famille": famille,
                             "casse": casse, "source": source, "text": texte,
                             "attendu": attendu})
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
