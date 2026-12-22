#!/usr/bin/env python3
"""Coût du masquage des suites de nombres dictés sur des phrases de soin (P2-857).

Depuis P2-811, une suite d'au moins 9 mots-nombres qu'aucune lecture ne valide
est masquée en « identifiant ». Des mesures de soin dictées peuvent avoir cette
forme. Ce script écrit un témoin synthétique **sans aucune donnée identifiante**
(cinq familles, plusieurs formes de phrase chacune), le passe par
`Ecluse.redact` (`run_temoin_nombres_dictes.dart`) et compte, par famille et par
forme, les phrases où quelque chose est masqué : tout masquage y est à tort.

Les taux dépendent entièrement des formes choisies ici et de leur dosage (parts
égales) : ce ne sont **pas** des fréquences observées dans de vraies dictées.

Usage, depuis la racine du dépôt (graine fixe, rien n'est tiré d'un document) :
    python3 bench/analyse_nombres_soin.py --seed 42
"""

import argparse
import json
import random
import subprocess
from collections import Counter
from pathlib import Path

from generate_corpus_mots_nombres import plus_longue_suite
from generate_corpus_transcrit import nombre

BENCH = Path(__file__).resolve().parent
REDACT = BENCH.parent / "packages" / "ecluse_redact"

#: Phrases par forme : cinq formes par famille, soit 300 phrases par famille.
PAR_FORME = 60


def _n(rng, bas, haut):
    return nombre(rng.randrange(bas, haut))


def _serie(rng, gabarit, liaison):
    """2 à 8 mesures tirées par `gabarit`, jointes par `liaison`."""
    return liaison.join(gabarit(rng) for _ in range(rng.randrange(2, 9)))


def _glycemie(rng):
    return _n(rng, 70, 300)


def _tension_nue(rng):
    return f"{_n(rng, 10, 19)} {_n(rng, 5, 11)}"


def _tension_sur(rng):
    return f"{_n(rng, 10, 19)} sur {_n(rng, 5, 11)}"


def _poids(rng):
    return _n(rng, 45, 99)


def _poids_virgule(rng):
    return f"{_n(rng, 45, 99)} virgule {_n(rng, 1, 10)}"


def _dose(rng):
    return nombre(rng.choice([2, 5, 10, 25, 50, 75, 100, 125, 250, 500]))


def _chambre(rng):
    return _n(rng, 1, 400)


def _forme(debut, gabarit, liaison, fin):
    return lambda rng: debut + _serie(rng, gabarit, liaison) + fin


#: famille -> forme -> fabrique de phrase.
FORMES = {
    "glycemie": {
        "à la suite": _forme("Glycémies du jour : ", _glycemie, " ", ", à surveiller."),
        "virgules": _forme("Glycémies du jour : ", _glycemie, ", ", ", à surveiller."),
        "puis": _forme("Les glycémies sont ", _glycemie, " puis ", " depuis hier."),
        "avec unité": _forme("Glycémies relevées : ", lambda r: _glycemie(r) + " milligrammes", ", ", "."),
        "avec moment": _forme("Glycémies : ", lambda r: _glycemie(r) + " au " + r.choice(["lever", "déjeuner", "dîner", "coucher"]), ", ", "."),
    },
    "tension": {
        "à la suite": _forme("Tensions relevées : ", _tension_nue, " ", ", stable."),
        "virgules": _forme("Tensions relevées : ", _tension_nue, ", ", ", stable."),
        "sur, à la suite": _forme("Tensions relevées : ", _tension_sur, " ", ", stable."),
        "sur, virgules": _forme("Tensions relevées : ", _tension_sur, ", ", ", stable."),
        "avec moment": _forme("Tension : ", lambda r: _tension_sur(r) + " " + r.choice(["ce matin", "à midi", "ce soir", "cette nuit"]), ", ", "."),
    },
    "poids": {
        "à la suite": _forme("Poids des dernières semaines : ", _poids, " ", ", perte à signaler."),
        "virgules": _forme("Poids des dernières semaines : ", _poids, ", ", ", perte à signaler."),
        "virgule dite": _forme("Pesées : ", _poids_virgule, " ", ", à revoir."),
        "avec unité": _forme("Pesées : ", lambda r: _poids(r) + " kilos", ", ", "."),
        "avec semaine": _forme("Courbe de poids : ", lambda r: _poids(r) + " la semaine suivante", ", ", "."),
    },
    "dosage": {
        "à la suite": _forme("Doses données dans la journée : ", _dose, " ", ", bien tolérées."),
        "virgules": _forme("Doses données dans la journée : ", _dose, ", ", ", bien tolérées."),
        "puis": _forme("Paliers de traitement : ", _dose, " puis ", " selon le protocole."),
        "avec unité": _forme("Doses : ", lambda r: _dose(r) + " milligrammes", ", ", "."),
        "par prise": _forme("Traitement : ", lambda r: _dose(r) + " " + r.choice(["matin", "midi", "soir"]), ", ", "."),
    },
    "chambre": {
        "à la suite": _forme("Chambres à voir ce matin : ", _chambre, " ", ", avant la relève."),
        "virgules": _forme("Chambres à voir ce matin : ", _chambre, ", ", ", avant la relève."),
        "et": _forme("Passer dans les chambres ", _chambre, " et ", " avant midi."),
        "mot répété": _forme("Tour de soins : ", lambda r: "chambre " + _chambre(r), ", ", "."),
        "seule": lambda r: f"Le résident de la chambre {_chambre(r)} a bien dormi.",
    },
}


def construit(seed, par_forme=PAR_FORME):
    docs = []
    for famille, formes in FORMES.items():
        for forme, fabrique in formes.items():
            rng = random.Random(f"{seed}-{famille}-{forme}")
            for _ in range(par_forme):
                docs.append({"id": len(docs), "text": fabrique(rng), "entities": [],
                             "famille": famille, "forme": forme})
    return docs


def lance(corpus, sortie):
    subprocess.run(["dart", "run", "bin/run_temoin_nombres_dictes.dart",
                    str(corpus.resolve()), str(sortie.resolve())],
                   cwd=REDACT, check=True, stdin=subprocess.DEVNULL)


def compte(docs, preds):
    """Par clé (famille, forme) : phrases, masquées, types, suites d'au moins 9."""
    res = {}
    for d in docs:
        entites = preds[d["id"]]["entities"]
        c = res.setdefault((d["famille"], d["forme"]), Counter())
        longue = plus_longue_suite(d["text"]) >= 9
        c["phrases"] += 1
        c["masquees"] += bool(entites)
        c["longues"] += longue
        c["masquees_longues"] += bool(entites) and longue
        for t in {e["type"] for e in entites}:
            c["type " + t] += 1
    return res


def imprime(res):
    def ligne(nom, c):
        types = ", ".join(f"{k[5:]} {v}" for k, v in sorted(c.items()) if k.startswith("type "))
        print(f"{nom:32} {c['masquees']:4} / {c['phrases']:4} ({100 * c['masquees'] / c['phrases']:5.1f} %)"
              f"  suites >= 9 : {c['masquees_longues']:4} / {c['longues']:4}  {types}")

    total = Counter()
    for famille in FORMES:
        somme = sum((c for (f, _), c in res.items() if f == famille), Counter())
        total += somme
        ligne(famille, somme)
        for (f, forme), c in res.items():
            if f == famille:
                ligne("  " + forme, c)
    ligne("TOTAL", total)


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--seed", type=int, default=42)
    a = p.parse_args()
    dossier = BENCH / "transcrit"
    dossier.mkdir(exist_ok=True)
    corpus = dossier / f"corpus_nombres_soin_{a.seed}.jsonl"
    sortie = dossier / f"pred_nombres_soin_{a.seed}.jsonl"
    docs = construit(a.seed)
    corpus.write_text("".join(json.dumps(d, ensure_ascii=False) + "\n" for d in docs),
                      encoding="utf-8")
    lance(corpus, sortie)
    preds = {d["id"]: d for d in map(json.loads, sortie.read_text(encoding="utf-8").splitlines())}
    imprime(compte(docs, preds))


if __name__ == "__main__":
    main()
