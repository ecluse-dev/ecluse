#!/usr/bin/env python3
"""Compte les phrases signalées « nombre dicté non reconnu » à tort (P2-291).

Entrée : les prédictions de `run_temoin_nombres_dictes.dart` (`Ecluse.redact`,
chemin du produit) sur un témoin sans aucune entité annotée : toute phrase
signalée, ou masquée, y est un signalement ou un masquage en trop, sauf les
dates de naissance vraies que le corpus note à part (P2-1904, `dates_vraies.py`).
Ne lit que les comptes ; aucun texte n'est imprimé.

Usage : python3 compte_signalements_a_tort.py ETIQUETTE PRED.jsonl [CORPUS.jsonl]
Sortie : `ETIQUETTE : S signalées à tort, M masquées à tort sur N phrases ;
A avertissements « mot voisin »` : depuis P2-299, une suite que la garde du mot
voisin dispense du signalement reçoit un avertissement distinct, compté à part
(pas dans S).
"""
import json
import sys

import dates_vraies


def compte(chemin, corpus=()):
    docs = {d["id"]: d for d in corpus}
    n = signalees = masquees = mot_voisin = 0
    for ligne in open(chemin, encoding="utf-8"):
        if not ligne.strip():
            continue
        d = json.loads(ligne)
        n += 1
        signalees += bool(d["signalements"])
        _, fausses = dates_vraies.separe(docs.get(d["id"], {}), d["entities"])
        masquees += bool(fausses)
        mot_voisin += bool(d.get("signalements_mot_voisin", 0))
    if n == 0:
        raise SystemExit("ÉCHEC : aucune prédiction lue")
    return n, signalees, masquees, mot_voisin


def main(argv):
    if len(argv) not in (3, 4):
        raise SystemExit("usage : compte_signalements_a_tort.py ETIQUETTE "
                         "PRED.jsonl [CORPUS.jsonl]")
    corpus = []
    if len(argv) == 4:
        with open(argv[3], encoding="utf-8") as f:
            corpus = [json.loads(l) for l in f if l.strip()]
    n, s, m, v = compte(argv[2], corpus)
    docs = {d["id"]: d for d in corpus}
    with open(argv[2], encoding="utf-8") as f:
        trouvees = sum(
            bool(dates_vraies.separe(docs.get(p["id"], {}), p["entities"])[0])
            for p in map(json.loads, filter(str.strip, f)))
    print(f"{argv[1]} : {s} signalées à tort, {m} masquées à tort sur {n} phrases ; "
          f"{v} avertissements « mot voisin »"
          f"{dates_vraies.mention(corpus, trouvees)}")


if __name__ == "__main__":
    main(sys.argv)
