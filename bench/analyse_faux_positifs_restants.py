#!/usr/bin/env python3
"""Analyse de P2-495 (mesure ; rien n'est corrigé) : faux positifs restants,
par famille, avec intervalle de Wilson à 95 %, puis liste ordonnée par
fréquence.

Entrées : le corpus de `generate_corpus_faux_positifs_restants.py` et des
prédictions au format de `run_redact_bench.dart` (donc **`Ecluse.redact`**,
ce que reçoit le LLM). Un mot est « masqué » dès qu'un de ses caractères est
sous une détection, quel qu'en soit le type. Dans la famille `etiquette`, la
donnée identifiante (annotée) doit rester masquée : on compte aussi les
données en clair et les étiquettes masquées avec leur donnée (cas que la
décision 88 interdit à une règle).

N'imprime que des comptes et des mots du corpus (synthétiques), jamais le
texte d'un document.

Usage : python3 bench/analyse_faux_positifs_restants.py CORPUS PREDICTIONS
"""

import collections
import json
import sys

from score_dates_sans_naissance import wilson
from score_mot_particule import couverts, mot_masque, utiles


def lit(chemin):
    with open(chemin, encoding="utf-8") as fh:
        return [json.loads(l) for l in fh if l.strip()]


def analyse(corpus, preds):
    """Rend (stats, mots, refus). stats[(contexte, famille)] : Counter ;
    mots[(contexte, famille, mot)] : [documents, masqués]."""
    stats = collections.defaultdict(collections.Counter)
    mots = collections.defaultdict(lambda: [0, 0])
    refus = 0
    for doc in corpus:
        pred = preds.get(doc["id"], {"entities": []})
        if pred.get("refuse"):
            refus += 1
            continue
        cv = couverts(pred)
        masque = mot_masque(doc, cv)
        mot = doc["text"][doc["mot"][0]:doc["mot"][1]]
        c = stats[(doc["contexte"], doc["famille"])]
        c["documents"] += 1
        c["mot_masque"] += masque
        for t in {e["type"] for e in pred.get("entities", [])
                  if e["start"] < doc["mot"][1] and e["end"] > doc["mot"][0]}:
            c["type " + t] += 1
        m = mots[(doc["contexte"], doc["famille"], mot)]
        m[0] += 1
        m[1] += masque
        if "donnee" in doc:
            typee = any(e["start"] == doc["donnee"][0]
                        for e in doc["entities"])
            clair = any(i not in cv for i in utiles(doc["text"],
                                                    *doc["donnee"]))
            c["donnee_identifiante"] += typee
            c["donnee_en_clair"] += typee and clair
            if typee and clair:
                c["clair: " + mot] += 1
            c["etiquette_et_donnee_masquees"] += masque and not clair
    return stats, mots, refus


def sortie(stats, mots, refus, haut=25):
    out = [f"# faux positifs restants : Ecluse.redact (chemin du produit) ; "
           f"{refus} refus"]
    for (ctx, fam), c in sorted(stats.items()):
        n, k = c["documents"], c["mot_masque"]
        lo, hi = wilson(k, n)
        ligne = (f"{ctx}/{fam:<13} {k:>4}/{n:<4} masqués {100 * k / n:5.1f} %"
                 f"  IC95 [{100 * lo:.1f} ; {100 * hi:.1f}]")
        if fam == "etiquette":
            ligne += (f" ; données identifiantes en clair "
                      f"{c['donnee_en_clair']}/{c['donnee_identifiante']} ; "
                      f"étiquette masquée avec sa donnée "
                      f"{c['etiquette_et_donnee_masquees']}")
        types = {k[5:]: v for k, v in c.items() if k.startswith("type ")}
        if types:
            ligne += " ; type de la détection : " + ", ".join(
                f"{t} {v}" for t, v in sorted(types.items()))
        clair = {k[7:]: v for k, v in c.items() if k.startswith("clair: ")}
        if clair:
            ligne += " ; données en clair par étiquette : " + ", ".join(
                f"{t} {v}" for t, v in sorted(clair.items()))
        out.append(ligne)
    out.append(f"# mots les plus masqués (jusqu'à {haut}, ordre décroissant ; "
               "égalités : plus fort taux, puis ordre alphabétique)")
    classes = sorted(((cle, v) for cle, v in mots.items() if v[1] > 0),
                     key=lambda x: (-x[1][1], -x[1][1] / x[1][0], x[0]))
    for (ctx, fam, mot), (n, k) in classes[:haut]:
        out.append(f"{k:>4}/{n:<4} {ctx}/{fam}: {mot}")
    if not classes:
        out.append("(aucun mot masqué)")
    return out


def main(argv):
    if len(argv) != 3:
        print(__doc__)
        return 64
    corpus = lit(argv[1])
    preds = {p["id"]: p for p in lit(argv[2])}
    manquants = [d["id"] for d in corpus if d["id"] not in preds]
    if manquants:
        raise SystemExit(f"ÉCHEC : {len(manquants)} document(s) sans prédiction")
    print("\n".join(sortie(*analyse(corpus, preds))))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
