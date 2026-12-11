#!/usr/bin/env python3
"""P2-526 (mesure ; rien n'est corrigé) : « Le résident (D) a N ans » et
gabarits voisins, quand la règle « date + âge » (option) ne s'applique pas :
âge qui ne concorde pas avec la date, année à deux chiffres, âge en toutes
lettres. La date est-elle en clair après `Ecluse.redact`, avec l'option ?

Données 100 % synthétiques, graine explicite (42), aucune horloge : l'âge
concordant est 2026 moins l'année, la date de référence du runner
`bench/mesure_date_age_option.dart` est le 31/12/2026.

    python3 bench/mesure_date_age_variantes.py generer --n 100 --seed 42 --out CORPUS
    dart run --packages=.dart_tool/package_config.json \\
        bench/mesure_date_age_option.dart CORPUS SORTIE
    python3 bench/mesure_date_age_variantes.py scorer CORPUS SORTIE

Variantes (un seul écart à la fois, le reste est celui du témoin) :
 - `concordant` : témoin, âge cohérent, année à quatre chiffres, âge en chiffres ;
 - `age_plus2`, `age_moins3` : âge écrit trop grand / trop petit (écart > 1 an) ;
 - `age_ecart_un` : écart d'un an, accepté par la règle (témoin de seuil) ;
 - `annee_2_chiffres` : date `12/03/50`, âge cohérent ;
 - `age_en_lettres` : « soixante-treize ans », âge cohérent.
Chemins : démo (`RedactService.process`) et sas (`SasSession.redact`), tous
deux par `Ecluse.redact`. Une date est « en clair » si sa valeur écrite figure
dans le texte reçu par le LLM. Intervalle de Wilson à 95 %. Aucune valeur de
document n'est imprimée.
"""

import argparse
import datetime
import json
import random
import sys

from score_dates_sans_naissance import lire, wilson

VARIANTES = ["concordant", "age_ecart_un", "age_plus2", "age_moins3",
             "annee_2_chiffres", "age_en_lettres"]
GABARITS = [
    "Mme Quenelle, {d}, {a}, vit seule.",
    "Le résident ({d}) a {a}.",
    "Quenelle Zorglub - {d} - {a} - tutelle en cours.",
    "Âgée de {a} ({d}), elle ne se déplace plus seule.",
]
UNITES = ["zéro", "un", "deux", "trois", "quatre", "cinq", "six", "sept",
          "huit", "neuf", "dix", "onze", "douze", "treize", "quatorze",
          "quinze", "seize", "dix-sept", "dix-huit", "dix-neuf"]
DIZAINES = {2: "vingt", 3: "trente", 4: "quarante", 5: "cinquante",
            6: "soixante"}


def en_lettres(n):
    """Nombre de 0 à 99 en toutes lettres, orthographe ordinaire."""
    if n < 20:
        return UNITES[n]
    if n < 70:
        d, u = divmod(n, 10)
        base = DIZAINES[d]
        if u == 0:
            return base
        return f"{base} et un" if u == 1 else f"{base}-{UNITES[u]}"
    if n < 80:
        r = n - 60
        return "soixante et " + UNITES[r] if r in (11,) else \
            "soixante-" + UNITES[r]
    if n == 80:
        return "quatre-vingts"
    return "quatre-vingt-" + UNITES[n - 80]


def generer(n, graine):
    rng = random.Random(graine)
    docs = []
    for variante in VARIANTES:
        for i in range(n):
            annee = rng.randint(1930, 2008)
            date = datetime.date(annee, rng.randint(1, 12), rng.randint(1, 28))
            age = 2026 - annee
            if variante == "age_ecart_un":
                age += rng.choice([-1, 1])
            elif variante == "age_plus2":
                age += 2
            elif variante == "age_moins3":
                age -= 3
            if variante == "annee_2_chiffres":
                d = f"{date.day:02d}/{date.month:02d}/{annee % 100:02d}"
            else:
                d = f"{date.day:02d}/{date.month:02d}/{annee}"
            a = f"{en_lettres(age)} ans" if variante == "age_en_lettres" \
                else f"{age} ans"
            texte = rng.choice(GABARITS).format(d=d, a=a)
            assert d in texte
            docs.append({"id": f"{variante}-{i:04d}", "variante": variante,
                         "date": d, "text": texte})
    return docs


def compte(docs, sorties):
    par_id = {s["id"]: s for s in sorties}
    manquants = [d["id"] for d in docs if d["id"] not in par_id]
    if manquants:
        raise SystemExit(f"ÉCHEC : {len(manquants)} document(s) sans sortie")
    t = {}
    nouvelles = 0
    for d in docs:
        s = par_id[d["id"]]
        for chemin in ("demo", "sas"):
            off = d["date"] in s[f"{chemin}_off"]
            on = d["date"] in s[f"{chemin}_on"]
            nouvelles += on and not off
            for opt, clair in (("off", off), ("on", on)):
                n_k = t.setdefault((chemin, opt, d["variante"]), [0, 0])
                n_k[0] += 1
                n_k[1] += clair
    return t, nouvelles


def scorer(chemin_corpus, chemin_sortie):
    docs, sorties = lire(chemin_corpus), lire(chemin_sortie)
    t, nouvelles = compte(docs, sorties)
    print("# date en clair dans le texte reçu par le LLM (plus bas = mieux)")
    for chemin in ("demo", "sas"):
        for opt in ("off", "on"):
            print(f"## chemin {chemin}, option {opt}")
            for v in VARIANTES:
                n, k = t[(chemin, opt, v)]
                lo, hi = wilson(k, n)
                print(f"{v:<17} {k:>3}/{n:<3} {100 * k / n:5.1f} %"
                      f"  IC95 [{100 * lo:.1f} ; {100 * hi:.1f}]")
    print(f"## dates en clair avec l'option seulement : {nouvelles} (attendu 0)")
    return 0 if nouvelles == 0 else 1


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--n", type=int, default=100)
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--out", required=True)
    s = sp.add_parser("scorer")
    s.add_argument("corpus")
    s.add_argument("sortie")
    a = ap.parse_args(argv[1:])
    if a.cmd == "generer":
        docs = generer(a.n, a.seed)
        with open(a.out, "w", encoding="utf-8") as fh:
            for d in docs:
                fh.write(json.dumps(d, ensure_ascii=False) + "\n")
        print(f"{a.out} : {len(docs)} documents")
        return 0
    return scorer(a.corpus, a.sortie)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
