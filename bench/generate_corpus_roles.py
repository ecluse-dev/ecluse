#!/usr/bin/env python3
"""Blocs de lignes de rôle sans preuve de formulaire (P2-1222).

200 blocs de deux ou trois lignes « Rôle : Nom » (noms inventés) et 200 blocs
témoins « Rôle : valeur ordinaire », sans téléphone, courriel, code postal ni
date de naissance. Chaque bloc existe aussi avec une ligne de téléphone
ajoutée : c'est ce que lit Écluse quand la preuve de formulaire est là, donc
ce qu'on obtiendrait en tenant les lignes de rôle pour une preuve. Tout est
synthétique.

    python3 bench/generate_corpus_roles.py --seed 42 --out roles.jsonl
    dart --packages=.dart_tool/package_config.json \\
        bench/run_spans.dart roles.jsonl predictions.jsonl
    python3 bench/generate_corpus_roles.py --compte roles.jsonl predictions.jsonl

`--compte` n'imprime que des comptes.
"""

import argparse
import json
import random
import sys

ROLES = ("Tuteur", "Curateur", "Médecin traitant", "Référent", "Médecin",
         "Personne de confiance", "Conjoint", "Père", "Mère")

# Valeurs qui ne nomment personne, écrites sans regarder les listes des
# détecteurs.
VALEURS = (
    "qualité", "désigné", "à préciser", "en attente", "aucun", "à désigner",
    "secteur nord", "équipe de nuit", "non renseigné", "à contacter",
    "hygiène", "sécurité incendie", "vacant", "à revoir", "service social",
    "unité protégée", "même adresse", "décédé", "injoignable", "absent",
    "changement prévu", "voir dossier", "pas de réponse", "en cours",
    "à confirmer", "bientraitance", "douleur", "nutrition", "chutes",
    "animation", "à domicile", "en établissement", "mandataire extérieur",
    "association tutélaire", "cabinet du village", "maison de santé",
    "remplaçant", "stagiaire", "coordinateur", "libéral",
)

SYLLABES = ("quor", "vau", "zel", "mar", "tig", "ouan", "bre", "dak", "lim",
            "gof", "nar", "vel", "mon", "dri", "pel", "sto", "bris", "lan")

TELEPHONE = "\nTéléphone : 03 81 00 00 00"


def _nom(rng):
    return "".join(rng.choice(SYLLABES) for _ in range(3)).capitalize()


def _bloc(rng, valeur):
    lignes, positions, debut = [], [], 0
    for role in rng.sample(ROLES, rng.choice((2, 3))):
        v = valeur(rng)
        ligne = f"{role} : {v}"
        positions.append([debut + len(ligne) - len(v), debut + len(ligne)])
        lignes.append(ligne)
        debut += len(ligne) + 1
    return "\n".join(lignes), positions


def _majuscule(rng):
    v = rng.choice(VALEURS)
    return v[0].upper() + v[1:]


def genere(seed=42, n=200):
    rng = random.Random(seed)
    familles = (
        ("noms", _nom),
        ("temoins_majuscule", _majuscule),
        ("temoins_minuscule", lambda r: r.choice(VALEURS)),
    )
    docs = []
    for famille, valeur in familles:
        for _ in range(n):
            texte, positions = _bloc(rng, valeur)
            for preuve, ajout in ((False, ""), (True, TELEPHONE)):
                docs.append({"id": len(docs), "famille": famille,
                             "preuve": preuve, "text": texte + ajout,
                             "valeurs": positions})
    return docs


def compte(docs, predictions):
    """Par (famille, preuve) : blocs, blocs touchés, valeurs, valeurs touchées.

    Une valeur est « masquée » quand tous ses caractères le sont pour un nom,
    « touchée » (témoins) dès qu'un seul l'est.
    """
    res = {}
    for d in docs:
        if d["id"] not in predictions:
            raise ValueError(f"prédiction absente pour le document {d['id']}")
        masques = set()
        for _type, a, b in predictions[d["id"]]:
            masques.update(range(a, b))
        c = res.setdefault((d["famille"], d["preuve"]),
                           {"blocs": 0, "blocs_touches": 0, "valeurs": 0,
                            "entieres": 0, "touchees": 0})
        c["blocs"] += 1
        touche = False
        for a, b in d["valeurs"]:
            c["valeurs"] += 1
            c["entieres"] += all(i in masques for i in range(a, b))
            if any(i in masques for i in range(a, b)):
                c["touchees"] += 1
                touche = True
        c["blocs_touches"] += touche
    return res


def _jsonl(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(ligne) for ligne in f if ligne.strip()]


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out")
    p.add_argument("--compte", nargs=2, metavar=("CORPUS", "PREDICTIONS"))
    a = p.parse_args(argv)
    if a.compte:
        preds = {d["id"]: d["defaut"] for d in _jsonl(a.compte[1])}
        try:
            res = compte(_jsonl(a.compte[0]), preds)
        except ValueError as e:
            sys.exit(str(e))
        for (famille, preuve), c in res.items():
            avec = "avec téléphone" if preuve else "sans preuve"
            print(f"{famille}, {avec} : valeurs masquées en entier "
                  f"{c['entieres']} / {c['valeurs']}, touchées "
                  f"{c['touchees']} ; blocs touchés "
                  f"{c['blocs_touches']} / {c['blocs']}")
    elif a.out:
        with open(a.out, "w", encoding="utf-8") as f:
            for d in genere(a.seed):
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
    else:
        p.error("--out ou --compte")


if __name__ == "__main__":
    main()
