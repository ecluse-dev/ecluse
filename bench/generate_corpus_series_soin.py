#!/usr/bin/env python3
"""Témoin « séries de nombres du soin » dictées en lettres (P2-811, mesure).

Masquer les suites dictées non reconnues (NIR ou IBAN abîmé, spec
`agent/specs/P2-801.md`) masque aussi des séries de mesures : mot à mot, une
série de glycémies a la forme d'un identifiant abîmé. Les témoins
« mots-nombres » ne le montrent pas. Celui-ci est un **pire cas** écrit pour
attaquer la règle : sept familles, **sans aucun identifiant** (`entities`
vide). Ce n'est pas une fréquence : la part de telles séries dans de vraies
dictées est inconnue.

Familles (champ `famille`) : glycemies, tensions, poids, comptage (suite
comptée à voix haute), sept_en_sept (soustractions d'un test de mémoire),
empan (chiffres à répéter), commandes (référence de commande de matériel).

Données entièrement synthétiques, graine fixe, aucune valeur réelle.

Usage :
    python3 generate_corpus_series_soin.py --n 60 --seed 42 \\
        --out transcrit/corpus_temoin_series_soin.jsonl
"""

import argparse
import json
import random

from generate_corpus_mots_nombres_dur import chiffres_dits
from generate_corpus_transcrit import nombre


def serie(rng, n, bas, haut):
    return " ".join(nombre(rng.randrange(bas, haut)) for _ in range(n))


def glycemies(rng):
    s = serie(rng, rng.randrange(4, 8), 70, 300)
    return rng.choice([f"Glycémies de la journée : {s}, à surveiller.",
                       f"Les glycémies capillaires sont {s} depuis hier."])


def tensions(rng):
    s = " ".join(f"{nombre(rng.randrange(10, 19))} {nombre(rng.randrange(5, 11))}"
                 for _ in range(rng.randrange(3, 7)))
    return rng.choice([f"Tensions relevées : {s}.",
                       f"La tension a été prise plusieurs fois, {s}, stable."])


def poids(rng):
    s = serie(rng, rng.randrange(3, 7), 45, 99)
    return f"Poids des dernières semaines : {s}, perte à signaler."


def comptage(rng):
    d = rng.randrange(1, 12)
    s = " ".join(nombre(k) for k in range(d, d + rng.randrange(8, 14)))
    return f"La patiente compte à voix haute {s} sans erreur."


def sept_en_sept(rng):
    s = " ".join(nombre(100 - 7 * k) for k in range(1, rng.randrange(6, 9)))
    return f"Soustractions de sept en sept : {s}, réussies."


def empan(rng):
    s = chiffres_dits(rng, rng.randrange(5, 11))
    return f"Empan de chiffres : le résident répète {s} dans l'ordre."


def commandes(rng):
    s = chiffres_dits(rng, rng.randrange(8, 13))
    return f"La commande de protections {s} est arrivée ce matin."


GENERATEUR = {f.__name__: f for f in (glycemies, tensions, poids, comptage,
                                      sept_en_sept, empan, commandes)}


def construit(n, seed):
    rng = random.Random(f"{seed}-series-soin")
    docs = [{"text": g(rng), "entities": [], "famille": f}
            for f, g in GENERATEUR.items() for _ in range(n)]
    for i, d in enumerate(docs):
        d["id"] = i
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--n", type=int, default=60, help="phrases par famille")
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", default="corpus_temoin_series_soin.jsonl")
    a = p.parse_args()
    docs = construit(a.n, a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{a.out} : {len(docs)} phrases, 0 entité annotée")


if __name__ == "__main__":
    main()
