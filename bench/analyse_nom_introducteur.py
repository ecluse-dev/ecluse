#!/usr/bin/env python3
"""Analyse de la mesure P2-553 : nom de famille isolé derrière un introducteur.

Chemin mesuré : `Ecluse.redact` (le texte masqué est ce que reçoit le LLM), via
`bench/run_masque.dart` avec `Dossier(regle: RegleNoms.inclusion)`, comme
P2-543. Fuite : le nom ENTIER visible dans le texte masqué (casse ignorée), en
documents et en caractères de nom en clair, IC de Wilson à 95 %. Faux positifs :
documents d'une famille témoin où un jeton `[NOM` apparaît.

Limite écrite : un nom coupé par un masque partiel n'est pas compté.

Usage :
    python3 bench/analyse_nom_introducteur.py corpus.jsonl sortie.jsonl
"""

import os
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import analyse_nom_apres_avec as base  # noqa: E402
import generate_corpus_nom_introducteur as g  # noqa: E402


def analyse(corpus, sortie, patronymes=None, prenoms=None):
    par_id = {s["id"]: s for s in sortie}
    c = defaultdict(lambda: {"n": 0, "fuite": 0, "car": 0, "car_tot": 0,
                             "nom": 0, "pat": 0, "pre": 0})
    for d in corpus:
        m = par_id[d["id"]]["masque"]
        v = c[(d["introducteur"], d["famille"], d["casse"], d["source"])]
        v["n"] += 1
        for nom in d["attendu"]:
            v["car_tot"] += len(nom)
            if patronymes is not None and base.present(nom, patronymes):
                v["pat"] += 1
            if prenoms is not None and base.present(nom, prenoms):
                v["pre"] += 1
            if base.mot_visible(nom, m):
                v["fuite"] += 1
                v["car"] += len(nom)
        if "[NOM" in m:
            v["nom"] += 1
    return c


def somme(c, filtre, cle):
    return sum(v[cle] for k, v in c.items() if filtre(k))


def rapport(c):
    lignes = []
    for intro in g.INTRODUCTEURS:
        for casse in ("normale", "minuscules"):
            for src in ("referentiel", "invente", None):
                f = lambda k: (k[0] == intro and k[1] == "nom" and
                               k[2] == casse and (src is None or k[3] == src))
                n = somme(c, f, "n")
                lignes.append(
                    f"{intro}/{casse}/{src or 'toutes sources'} : fuite "
                    f"{base.taux(somme(c, f, 'fuite'), n)} ; "
                    f"{somme(c, f, 'car')}/{somme(c, f, 'car_tot')} caractères "
                    f"de nom en clair")
        f = lambda k: k[0] == intro and k[1] == "nom" and k[3] == "referentiel"
        n = somme(c, f, "n")
        lignes.append(f"{intro} : part des noms au référentiel de patronymes "
                      f"{somme(c, f, 'pat')}/{n} ; de prénoms "
                      f"{somme(c, f, 'pre')}/{n}")
        f = lambda k: k[0] == intro and k[1] == "nom" and k[3] == "invente"
        n = somme(c, f, "n")
        lignes.append(f"{intro} : noms inventés au référentiel de patronymes "
                      f"{somme(c, f, 'pat')}/{n} ; de prénoms "
                      f"{somme(c, f, 'pre')}/{n}")
        for fam in ("fp_jours_mois", "fp_mots_usage", "temoin_sans_nom"):
            for casse in ("normale", "minuscules"):
                f = lambda k: k[0] == intro and k[1] == fam and k[2] == casse
                n = somme(c, f, "n")
                lignes.append(f"{intro}/{fam}/{casse} : jeton [NOM en trop "
                              f"{base.taux(somme(c, f, 'nom'), n)}")
    return lignes


if __name__ == "__main__":
    pat = {base.norm(x) for x in base.charge_noms("patronymes_effectifs.tsv.gz")}
    pre = {base.norm(x) for x in base.charge_noms("first_names_effectifs.tsv.gz")}
    c = analyse(base.charge(sys.argv[1]), base.charge(sys.argv[2]), pat, pre)
    print("\n".join(rapport(c)))
