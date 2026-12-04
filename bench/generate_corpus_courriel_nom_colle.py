#!/usr/bin/env python3
"""Témoins « nom collé à un courriel » (P2-367).

Le détecteur de noms lit parfois un mot, ou deux, qui précèdent un courriel
(« Chapelle-sur Marie.Garnier@exemple.fr » : « Chapelle-sur Marie.Garnier »)
comme un nom qui chevauche le courriel. À la résolution des chevauchements, le
nom (plus long) l'emportait et le courriel perdait sa fin : « [NOM_1]@exemple.fr ».
Un courriel est un format sûr : aucun de ses caractères ne doit rester en clair.

Chaque document porte un courriel annoté (`entities`) précédé d'un mot ou d'un
groupe de mots (`avant`) : lieu à liaison, prénom, civilité, mot ordinaire, ou
rien (témoin). Données entièrement synthétiques, graine fixe.

Usage :
    python3 generate_corpus_courriel_nom_colle.py --n 60 --seed 42 \\
        --out flou/corpus_courriel_nom_colle.jsonl
"""

import argparse
import json
import random

PRENOMS = ["Marie", "Paul", "Claire", "Louis", "Anne", "Hugo", "Sophie",
           "Lucas"]
NOMS = ["Garnier", "Martin", "Leroy", "Bernard", "Durand", "Petit", "Moreau"]
DOMAINES = ["exemple.fr", "exemple.org", "mail.exemple.com", "ch-exemple.fr"]
LIEUX = ["Chapelle-sur", "Villeneuve-la", "Bourg-en", "Châlons-en",
         "Saint-Pierre-de", "Port-sur", "Château-lès", "Neuville-sous"]
AVANT = {
    "lieu_liaison": lambda rng: rng.choice(LIEUX) + " ",
    "prenom": lambda rng: rng.choice(PRENOMS) + " ",
    "civilite": lambda rng: rng.choice(["Mme ", "M. ", "Dr "]),
    "mot": lambda rng: rng.choice(["Écrire à ", "contact : ", "Courriel "]),
    "rien": lambda rng: "",
}
SUITES = [" pour confirmer.", ", merci.", ".", ""]


def construit(n, seed):
    """`n` documents par famille d'avant, dans un ordre stable."""
    rng = random.Random(seed)
    docs = []
    for famille, fabrique in AVANT.items():
        for _ in range(n):
            avant = fabrique(rng)
            courriel = (f"{rng.choice(PRENOMS)}.{rng.choice(NOMS)}"
                        f"@{rng.choice(DOMAINES)}")
            suite = rng.choice(SUITES)
            texte = f"{avant}{courriel}{suite}"
            docs.append({
                "id": len(docs),
                "text": texte,
                "entities": [{"type": "email", "start": len(avant),
                              "end": len(avant) + len(courriel)}],
                "famille": famille,
            })
    return docs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=60, help="documents par famille")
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
