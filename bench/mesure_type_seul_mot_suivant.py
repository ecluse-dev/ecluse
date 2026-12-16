#!/usr/bin/env python3
"""Mesure P2-631 : jeton d'établissement posé sur un type seul (« dans l'IME
jeudi »), et mots voisins qu'il avale.

Question : sur le corpus de P2-478 (famille `temoin_sans_nom`, le type seul,
qui n'identifie personne), combien de textes reçoivent un jeton
`[ETABLISSEMENT_n]`, et quand il est posé, que couvre-t-il au-delà du type
(le ou les mots suivants) ? Un mot avalé est un mot perdu pour le LLM ; ce
n'est pas une fuite (le masquage va dans le sens du principe 0), c'est une
perte de contexte.

Chemin mesuré : `Ecluse.redact` (le texte masqué est ce que reçoit le LLM),
via `bench/run_masque_mapping.dart` avec `Dossier(regle: RegleNoms.inclusion)`,
comme P2-478. Le texte couvert par le jeton vient de la table de
correspondance (`mapping`), pas d'une reconstruction à partir de positions.

Aucune correction. Données : corpus synthétique de
`generate_corpus_etablissement_sans_sigle.py` (graine 42), jamais de texte réel.

Usage :
    python3 bench/generate_corpus_etablissement_sans_sigle.py --seed 42 \\
        --out corpus.jsonl
    dart --packages=.dart_tool/package_config.json \\
        bench/run_masque_mapping.dart corpus.jsonl sortie.jsonl
    python3 bench/mesure_type_seul_mot_suivant.py corpus.jsonl sortie.jsonl
"""

import json
import re
import sys
from collections import defaultdict

import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from analyse_etablissement_sans_sigle import wilson  # noqa: E402

ARTICLE = re.compile(r"^(?:le |la |les |l')", re.IGNORECASE)


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def contexte(texte, type_seul):
    """Le gabarit du texte, avec le type seul remplacé par `{e}`."""
    return texte.replace(type_seul, "{e}", 1)


def mots_avales(valeur, type_nu):
    """Ce que le jeton couvre après le type seul (chaîne vide si rien)."""
    v = ARTICLE.sub("", valeur).strip()
    if v.lower().startswith(type_nu.lower()):
        return v[len(type_nu):].strip()
    return None  # le jeton ne commence pas par le type : cas à lire à part


def analyse(corpus, sortie, types_seuls):
    """Par gabarit de contexte : textes, jetons posés, jetons qui avalent un
    mot, et la liste (gabarit, mots avalés) pour le rapport."""
    par_id = {s["id"]: s for s in sortie}
    stats = defaultdict(lambda: {"n": 0, "jeton": 0, "avale": 0,
                                 "autre": 0, "mots": defaultdict(int)})
    for d in corpus:
        if d["famille"] != "temoin_sans_nom":
            continue
        type_seul = next(t for t in types_seuls if t in d["text"])
        type_nu = ARTICLE.sub("", type_seul)
        cle = contexte(d["text"], type_seul)
        s = stats[cle]
        s["n"] += 1
        m = par_id[d["id"]]
        for jeton, valeur in m["mapping"].items():
            if not jeton.startswith("[ETABLISSEMENT"):
                continue
            s["jeton"] += 1
            reste = mots_avales(valeur, type_nu)
            if reste is None:
                s["autre"] += 1
            elif reste:
                s["avale"] += 1
                s["mots"][reste] += 1
            break
    return stats


def ligne(nom, k, n):
    lo, hi = wilson(k, n)
    return f"{nom} : {k}/{n} ({100 * k / n:.1f} %, IC95 % {lo:.1f} à {hi:.1f})"


def main(argv):
    from generate_corpus_etablissement_sans_sigle import SANS_NOM
    stats = analyse(charge(argv[1]), charge(argv[2]), SANS_NOM)
    tot = {"n": 0, "jeton": 0, "avale": 0, "autre": 0}
    for cle, s in sorted(stats.items()):
        print(f"{cle!r}")
        print("  " + ligne("jeton posé", s["jeton"], s["n"]))
        if s["jeton"]:
            print("  " + ligne("  dont avale un mot", s["avale"], s["jeton"]))
            for mots, k in sorted(s["mots"].items()):
                print(f"    mots avalés {mots!r} : {k}")
        for k in tot:
            tot[k] += s[k]
    print(ligne("TOTAL jeton posé sur le type seul", tot["jeton"], tot["n"]))
    if tot["jeton"]:
        print(ligne("TOTAL dont avale un mot voisin", tot["avale"],
                    tot["jeton"]))
    if tot["autre"]:
        print(f"jetons ne commençant pas par le type : {tot['autre']}")


if __name__ == "__main__":
    main(sys.argv)
