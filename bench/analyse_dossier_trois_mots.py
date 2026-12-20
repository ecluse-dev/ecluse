#!/usr/bin/env python3
"""Analyse de la mesure P2-800 : nom de trois mots, majuscule initiale.

Chemin mesuré : `Ecluse.redact` (le texte masqué est ce que reçoit le LLM), via
`bench/run_masque.dart`. Fuite : un mot du nom visible dans le texte masqué, en
documents. Faux positif : un mot voisin (`visible`) qui n'est plus lisible. La
sortie ne contient que des comptes et des étiquettes.

Usage :
    python3 bench/analyse_dossier_trois_mots.py corpus.jsonl sortie.jsonl
"""

import os
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import analyse_nom_apres_avec as base  # noqa: E402


def analyse(corpus, sortie):
    par_id = {s["id"]: s for s in sortie}
    c = defaultdict(lambda: {"n": 0, "mesure": 0})
    for d in corpus:
        m = par_id[d["id"]]["masque"]
        for cle in ((d["famille"], d["contexte"]), (d["famille"], "TOUS")):
            v = c[cle]
            v["n"] += 1
            if d["famille"] == "temoin_voisin":
                if any(not base.mot_visible(w, m) for w in d["visible"]):
                    v["mesure"] += 1
            elif any(base.mot_visible(w, m) for w in d["attendu"]):
                v["mesure"] += 1
    return c


def main():
    c = analyse(base.charge(sys.argv[1]), base.charge(sys.argv[2]))
    for (fam, ctx), v in sorted(c.items()):
        lib = "mot voisin avalé" if fam == "temoin_voisin" else "en clair"
        print(f"{fam:15} {ctx:16} {v['mesure']:3} / {v['n']:3} {lib}")


if __name__ == "__main__":
    main()
