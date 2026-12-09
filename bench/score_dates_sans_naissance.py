#!/usr/bin/env python3
"""Scoreur de P2-470 (mesure ; rien n'est corrigé) : part des dates
plausibles restées en clair, par type de contexte.

Entrée : le corpus de `generate_corpus_dates_sans_naissance.py` et la sortie
de `mesure_dates_sans_naissance.dart`. Chemin mesuré : `Ecluse.redact`
(le texte masqué est ce que reçoit le LLM). Une date est « en clair » si sa
valeur écrite figure telle quelle dans le texte masqué. Intervalle de Wilson
à 95 %. Aucune valeur de document n'est imprimée : types, comptes, pourcentages.

Usage : python3 bench/score_dates_sans_naissance.py CORPUS SORTIE
"""

import json
import math
import sys
from collections import defaultdict


def lire(chemin):
    with open(chemin, encoding="utf-8") as fh:
        return [json.loads(l) for l in fh if l.strip()]


def wilson(k, n, z=1.96):
    """Intervalle de Wilson à 95 % pour k succès sur n (n > 0)."""
    if n == 0:
        return (0.0, 0.0)
    p = k / n
    d = 1 + z * z / n
    c = p + z * z / (2 * n)
    m = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n))
    return ((c - m) / d, (c + m) / d)


def en_clair(doc, sortie):
    return doc["date"] in sortie["masque"]


def compte(docs, sorties):
    """{contexte: [n, en_clair]}, {(contexte, forme): [n, en_clair]}."""
    par_id = {s["id"]: s for s in sorties}
    manquants = [d["id"] for d in docs if d["id"] not in par_id]
    if manquants:
        raise SystemExit(f"ÉCHEC : {len(manquants)} document(s) sans sortie")
    ctx = defaultdict(lambda: [0, 0])
    fin = defaultdict(lambda: [0, 0])
    gab = defaultdict(lambda: [0, 0])
    for d in docs:
        c = en_clair(d, par_id[d["id"]])
        for cle, table in ((d["contexte"], ctx),
                           ((d["contexte"], d["forme"]), fin),
                           ((d["contexte"], d["gabarit"].replace("\n", "|")), gab)):
            table[cle][0] += 1
            table[cle][1] += int(c)
    return ctx, fin, gab


def ligne(nom, n, k):
    lo, hi = wilson(k, n)
    return f"{nom:<24} {k:>4}/{n:<4} en clair {100 * k / n:5.1f} %  IC95 [{100 * lo:.1f} ; {100 * hi:.1f}]"


def main(argv):
    if len(argv) != 3:
        print(__doc__)
        return 64
    docs, sorties = lire(argv[1]), lire(argv[2])
    ctx, fin, gab = compte(docs, sorties)
    print("# dates plausibles en clair : Ecluse.redact (chemin du produit)")
    for nom, (n, k) in ctx.items():
        print(ligne(nom, n, k))
    print("# par forme d'écriture")
    for (nom, forme), (n, k) in fin.items():
        print(ligne(f"{nom}/{forme}", n, k))
    print("# par gabarit de phrase (gabarits synthétiques, D = la date)")
    for (nom, g), (n, k) in gab.items():
        print(ligne(f"{nom}: {g.replace('{d}', 'D').replace('{iso}', 'D')}", n, k))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
