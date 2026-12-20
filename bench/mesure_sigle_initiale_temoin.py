#!/usr/bin/env python3
"""Témoin de coût de P2-803 : sigle à initiale capitale suivi d'un mot qui n'est
pas un nom d'établissement (« Une place en Ehpad Temporaire »).

Question : combien de phrases sont masquées en plus quand le sigle à initiale
capitale est lu comme en capitales ? C'est le coût du principe 0 (sur-masquer
plutôt que laisser un nom en clair), pas une fuite.

Chemin mesuré : `Ecluse.redact` via `bench/run_masque.dart` (texte masqué). Pire
cas de forme : 33 sigles, trois mots qui suivent (jour, qualificatif, verbe
nominalisé), noms fictifs ; pas une fréquence. La sortie ne contient que des
nombres.

Usage (depuis la racine du dépôt) :
    python3 bench/mesure_sigle_initiale_temoin.py genere --seed 42 --out c.jsonl
    dart --packages=.dart_tool/package_config.json bench/run_masque.dart c.jsonl avant.jsonl
    dart --packages=.dart_tool/package_config.json bench/run_masque.dart c.jsonl apres.jsonl
    python3 bench/mesure_sigle_initiale_temoin.py compare c.jsonl avant.jsonl apres.jsonl
"""
import argparse
import json
import random

SIGLES = ("Esat Ehpad Itep Ssiad Sessad Savs Samsah Cmpp Camsp Usld Cattp "
          "Spasad Csapa Chrs Mecs Eeap Ime Mas Fam Ch Chu Chr Chru Chs Imp "
          "Had Cmp Smr Ssr Pasa Uhr Saad Iem").split()
SUITES = ["Temporaire", "Lundi", "Complémentaire", "Disponible", "Demain",
          "Prioritaire", "Janvier", "Autonome"]
GABARITS = ["Une place en {s} {m} est demandée.",
            "Le dossier mentionne {s} {m} sans autre précision.",
            "Rendez-vous {s} {m} à confirmer."]


def genere(seed):
    rng = random.Random(seed)
    docs = []
    for sigle in SIGLES:
        for i in range(3):
            m = SUITES[(rng.randrange(len(SUITES)) + i) % len(SUITES)]
            docs.append({"id": f"sit-{len(docs):04d}",
                         "text": GABARITS[i].format(s=sigle, m=m)})
    return docs


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def compare(corpus, avant, apres):
    a = {d["id"]: d["masque"] for d in avant}
    b = {d["id"]: d["masque"] for d in apres}
    plus = moins = 0
    for d in corpus:
        ma, mb = a[d["id"]].count("["), b[d["id"]].count("[")
        plus += mb > ma
        moins += mb < ma
    print(f"{len(corpus)} phrases : plus masquées {plus}, moins masquées {moins}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["genere", "compare"])
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out")
    ap.add_argument("fichiers", nargs="*")
    a = ap.parse_args()
    if a.mode == "genere":
        with open(a.out, "w", encoding="utf-8") as f:
            for d in genere(a.seed):
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
    else:
        c, av, ap_ = a.fichiers
        compare(charge(c), charge(av), charge(ap_))


if __name__ == "__main__":
    main()
