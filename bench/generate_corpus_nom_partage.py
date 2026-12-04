#!/usr/bin/env python3
"""Corpus de noms a jeton partage (P2-370, mesure ; rien n'est corrige).

Defaut vise (limite 5.3 de LIMITES.md) : deux ecritures d'une meme personne
(« Madame Duprat », « DUPRAT, Jean ») recoivent le meme jeton `[NOM_1]` ; a la
restauration, une seule ecriture revient, l'autre est remplacee. Ce corpus ne
depend d'aucun moteur : il porte le texte d'origine, le ou les noms de famille
(pour reperer un nom laisse en clair) et, pour chaque mention, sa forme et
ses positions exactes. `score_nom_partage.py` en derive les
frequences ; `mesure_nom_partage.dart` fait passer le texte par
`Ecluse.redact` puis `Ecluse.restore` (chemin du produit).

Familles :
- `paire` : une personne, deux mentions d'ecritures DIFFERENTES (toutes les
  paires ordonnees de formes), dans deux contextes : `prose` et `adresse`
  (la forme de l'exemple de la sonde : mention, code postal, commune, mention) ;
- `meme` (temoin) : une personne, deux mentions ecrites PAREIL ;
- `deux` (temoin) : deux personnes de patronymes differents, une mention chacune.

Prenoms et noms fabriques, phrases ecrites pour le corpus : aucune donnee
personnelle. Graine fixe.

Usage :
    python3 bench/generate_corpus_nom_partage.py --seed 42 --out bench/nom_partage/corpus.jsonl
"""

import argparse
import json
import os
import random

PRENOMS_F = ["Sophie", "Camille", "Hélène", "Nadia", "Élodie", "Claire",
             "Juliette", "Mathilde"]
PRENOMS_H = ["Julien", "Marc", "Thomas", "Hugo", "Antoine", "Nicolas",
             "Bastien", "Étienne", "Jean"]
NOMS = ["Duprat", "Verdier", "Marchand", "Delorme", "Garnier", "Lefèvre",
        "Aubry", "Chauvet", "Brunet", "Reynaud", "Fabre", "Costa"]

# Les onze ecritures. `civ` : la forme porte une civilite de genre.
FORMES = ["civ_nom", "civ_prenom_nom", "NOM_virgule_Prenom", "Prenom_NOM",
          "Prenom_Nom", "Nom_Prenom", "NOM_Prenom", "initiale_Nom", "NOM",
          "Nom", "Prenom"]

CONTEXTES = {
    # Chaque mention est suivie d'un point : « NOM, Prénom » n'est lu que si
    # le prénom est suivi d'une ponctuation (P2-74, LIMITES.md) ; une phrase
    # qui continue en minuscules laisserait le patronyme en clair, ce qui est
    # un autre defaut, deja connu, et brouillerait la mesure de la restauration.
    "prose": "Dossier suivi par {a}. Le courrier du service est adressé à {b}.",
    "adresse": "{a}, 51000 Châlons-en-Champagne. Réponse envoyée à {b}.",
}


def ecrire(forme, prenom, nom, sexe, civ):
    """Texte d'une mention. `civ` : « Madame », « Mme » ou « M. »."""
    c = civ if sexe == "f" else "M."
    if forme == "civ_nom":
        return f"{c} {nom}"
    if forme == "civ_prenom_nom":
        return f"{c} {prenom} {nom}"
    if forme == "NOM_virgule_Prenom":
        return f"{nom.upper()}, {prenom}"
    if forme == "Prenom_NOM":
        return f"{prenom} {nom.upper()}"
    if forme == "Prenom_Nom":
        return f"{prenom} {nom}"
    if forme == "Nom_Prenom":
        return f"{nom} {prenom}"
    if forme == "NOM_Prenom":
        return f"{nom.upper()} {prenom}"
    if forme == "initiale_Nom":
        return f"{prenom[0]}. {nom}"
    if forme == "NOM":
        return nom.upper()
    if forme == "Nom":
        return nom
    if forme == "Prenom":
        return prenom
    raise ValueError(forme)


def document(contexte, a, b, id_, famille, meta, noms):
    modele = CONTEXTES[contexte]
    pre, reste = modele.split("{a}")
    mid, post = reste.split("{b}")
    text = pre + a + mid + b + post
    sa = len(pre)
    sb = sa + len(a) + len(mid)
    return {
        "id": id_, "text": text, "famille": famille, "contexte": contexte,
        "noms": noms,
        "mentions": [
            {"forme": meta[0], "start": sa, "end": sa + len(a)},
            {"forme": meta[1], "start": sb, "end": sb + len(b)},
        ],
    }


def personne(rng):
    sexe = rng.choice("fh")
    prenom = rng.choice(PRENOMS_F if sexe == "f" else PRENOMS_H)
    return sexe, prenom, rng.choice(NOMS)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", required=True)
    args = p.parse_args()
    rng = random.Random(args.seed)
    docs = []
    n = 0
    repetitions = {"prose": 4, "adresse": 2}
    for contexte, rep in repetitions.items():
        for f1 in FORMES:
            for f2 in FORMES:
                for _ in range(rep):
                    sexe, prenom, nom = personne(rng)
                    civ = rng.choice(["Madame", "Mme"])
                    a = ecrire(f1, prenom, nom, sexe, civ)
                    b = ecrire(f2, prenom, nom, sexe, civ)
                    famille = "meme" if f1 == f2 else "paire"
                    n += 1
                    docs.append(document(contexte, a, b, f"np-{n:04d}",
                                         famille, (f1, f2), [nom]))
    for _ in range(100):
        sexe1, prenom1, nom1 = personne(rng)
        sexe2, prenom2, nom2 = personne(rng)
        while nom2 == nom1:
            nom2 = rng.choice(NOMS)
        f1, f2 = rng.choice(FORMES), rng.choice(FORMES)
        a = ecrire(f1, prenom1, nom1, sexe1, "Mme")
        b = ecrire(f2, prenom2, nom2, sexe2, "Mme")
        n += 1
        docs.append(document("prose", a, b, f"np-{n:04d}", "deux", (f1, f2),
                             [nom1, nom2]))
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as fh:
        for d in docs:
            fh.write(json.dumps(d, ensure_ascii=False) + "\n")
    comptes = {}
    for d in docs:
        comptes[d["famille"]] = comptes.get(d["famille"], 0) + 1
    print(f"{len(docs)} documents : {comptes}")


if __name__ == "__main__":
    main()
