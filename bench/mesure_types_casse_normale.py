#!/usr/bin/env python3
"""Mesure P2-550 : les types d'établissement de P2-542 en CASSE NORMALE
(« École primaire », « Lycée Victor Hugo ») : faux positifs sans nom et noms
masqués en entier, sur `main`, comparés aux mêmes témoins en capitales.

Pourquoi. P2-542 a chiffré les types en CAPITALES (« LYCÉE VICTOR HUGO »). Le
texte réel est le plus souvent en casse normale : la règle de P2-537 ne
s'applique qu'aux capitales, les chiffres de P2-542 ne disent donc rien de ce
qui se passe quand l'établissement est écrit « Lycée Victor Hugo ». Ce script
rejoue les MÊMES témoins (mêmes types, mêmes mots d'usage, mêmes noms, mêmes
cadres, graine explicite) en casse normale et les met côte à côte avec leurs
jumeaux en capitales, sur le même binaire (`main`).

Témoins (tous fabriqués, au moins 20 par famille et par type) :
- sans nom : « École primaire », « Voir centre ville jeudi. » : rien à
  masquer, tout masque est un faux positif ;
- avec nom : « Lycée Victor Hugo », « Voir hôpital Saint Joseph jeudi. » :
  le nom doit être masqué en entier. Noms d'établissement ordinaires, aucune
  personne visée.

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »), ce que reçoit le LLM. Aucune correction.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_types_casse_normale.sh [graine]
"""

import argparse
import json
import sys
from collections import defaultdict

import mesure_surmasquage_temoins as m
import mesure_types_capitales_faux_positifs as p

TYPES = p.TYPES_EXTENSION  # ÉCOLE, COLLÈGE, INSTITUT, CRÈCHE, CENTRE, HÔPITAL, LYCÉE

# Les noms de P2-542 en casse normale (particules en minuscules, comme on les
# écrit). Une entrée par nom de `p.NOMS` : le test le vérifie.
NOMS_NORMAUX = {
    "SAINT JOSEPH": "Saint Joseph", "LES TILLEULS": "Les Tilleuls",
    "VICTOR HUGO": "Victor Hugo", "JEAN MOULIN": "Jean Moulin",
    "LES MIMOSAS": "Les Mimosas", "DU PARC": "du Parc",
    "BEAU SOLEIL": "Beau Soleil", "LA SOURCE": "La Source",
    "DES LILAS": "des Lilas", "ARC EN CIEL": "Arc en Ciel",
    "LES ORMES": "Les Ormes", "PAUL BERT": "Paul Bert",
}


def en_casse_normale(t):
    """Jumeau en casse normale d'un témoin de P2-542 : type en minuscules
    (initiale majuscule en tête de phrase), mot d'usage en minuscules, nom en
    casse de nom propre. Le cadre est refait avec le même gabarit."""
    typ = t["type"].lower()
    mot = (NOMS_NORMAUX[t["mot"]] if t["famille"] == "avec_nom"
           else t["mot"].lower())
    en_tete = not t["text"].startswith("Voir ")
    ecrit = (typ.capitalize() if en_tete else typ) + " " + mot
    texte = ecrit if en_tete else "Voir " + ecrit + " jeudi."
    return {**t, "id": "n" + t["id"], "casse": "normale", "mot": mot,
            "text": texte}


def temoins(seed):
    """Les témoins de P2-542 pour les sept types, en capitales puis leurs
    jumeaux en casse normale."""
    cap = [{**t, "casse": "capitales"} for t in p.temoins(seed)
           if t["type"] in TYPES]
    return cap + [en_casse_normale(t) for t in cap]


def agrege(corpus, spans):
    agg = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        masque, entier, partiel = p.evalue(t, spans[t["id"]]["defaut"])
        for cle in ((t["casse"], t["type"], t["famille"]),
                    (t["casse"], "tous", t["famille"])):
            a = agg[cle]
            a["n"] += 1
            a["touche"] += 1 if masque else 0
            a["entier"] += 1 if entier else 0
            a["partiel"] += 1 if partiel and not entier else 0
    return agg


def frac(k, n):
    return "%d/%d = %.1f %%" % (k, n, 100 * k / n if n else 0.0)


def tableau(corpus, spans):
    a = agrege(corpus, spans)
    out = ["| Type | faux positifs sans nom, capitales (IC95) "
           "| faux positifs sans nom, casse normale (IC95) "
           "| nom masqué en entier, capitales | nom masqué en entier, "
           "casse normale | nom partiel, capitales → normale |",
           "|---|---|---|---|---|---|"]
    for typ in TYPES + ["tous"]:
        cells = []
        for casse in ("capitales", "normale"):
            s = a[(casse, typ, "sans_nom")]
            lo, hi = m.wilson(s["touche"], s["n"])
            cells.append("%s (%.1f à %.1f)" % (
                frac(s["touche"], s["n"]), lo, hi))
        noms = []
        for casse in ("capitales", "normale"):
            s = a[(casse, typ, "avec_nom")]
            noms.append(frac(s["entier"], s["n"]))
        pc, pn = a[("capitales", typ, "avec_nom")], a[
            ("normale", typ, "avec_nom")]
        out.append("| %s | %s | %s | %s | %s | %d → %d |" % (
            typ if typ != "tous" else "**tous**", cells[0], cells[1],
            noms[0], noms[1], pc["partiel"], pn["partiel"]))
    return "\n".join(out)


def cadre(t):
    return "dans une phrase" if t["text"].startswith("Voir ") else "en tête"


def tableau_par_cadre(corpus, spans):
    """Casse normale seulement : le même type en tête de texte (« Lycée Victor
    Hugo ») et au milieu d'une phrase en minuscules (« Voir lycée Victor Hugo
    jeudi. ») ne se comporte pas pareil ; le tableau principal les additionne."""
    agg = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        if t["casse"] != "normale":
            continue
        masque, entier, _ = p.evalue(t, spans[t["id"]]["defaut"])
        for typ in (t["type"], "tous"):
            a = agg[(typ, cadre(t), t["famille"])]
            a["n"] += 1
            a["touche"] += 1 if masque else 0
            a["entier"] += 1 if entier else 0
    out = ["| Type | cadre | faux positifs sans nom | nom masqué en entier |",
           "|---|---|---|---|"]
    for typ in TYPES + ["tous"]:
        for c in ("en tête", "dans une phrase"):
            f, g = agg[(typ, c, "sans_nom")], agg[(typ, c, "avec_nom")]
            out.append("| %s | %s | %s | %s |" % (
                typ if typ != "tous" else "**tous**", c,
                frac(f["touche"], f["n"]), frac(g["entier"], g["n"])))
    return "\n".join(out)


def effectifs(corpus):
    n = defaultdict(int)
    for t in corpus:
        n[(t["casse"], t["type"], t["famille"])] += 1
    return n


def types_poses(corpus, spans):
    """Types d'entité posés sur les témoins sans nom en casse normale, par type
    d'établissement (comptes de témoins, jamais de texte)."""
    res = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        if t["famille"] != "sans_nom" or t["casse"] != "normale":
            continue
        for ty in {e[0] for e in spans[t["id"]]["defaut"]}:
            res[t["type"]][ty] += 1
    return res


def mots_masques_a_tort(corpus, spans):
    res = defaultdict(set)
    for t in corpus:
        if (t["famille"] == "sans_nom" and t["casse"] == "normale"
                and spans[t["id"]]["defaut"]):
            res[t["type"]].add(t["mot"])
    return res


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print("%d témoins écrits dans %s (graine %d)" % (
        len(corpus), args.out, args.seed))


def cmd_score(args):
    corpus = [json.loads(x) for x in open(args.corpus, encoding="utf-8")
              if x.strip()]
    spans = m.charge_spans(args.spans)
    if [t for t in corpus if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    n = effectifs(corpus)
    mini = min(n.values())
    print("Effectif minimal par (casse, type, famille) : %d témoins\n" % mini)
    print("### Chemin `Ecluse.redact` sans option, `main`\n")
    print(tableau(corpus, spans))
    print("\n### Casse normale seulement, par cadre\n")
    print(tableau_par_cadre(corpus, spans))
    print("\n### Types d'entité posés sur les témoins sans nom en casse "
          "normale (témoins touchés)\n")
    d = types_poses(corpus, spans)
    for typ in TYPES:
        print("- %s : %s" % (typ, ", ".join(
            "%s %d" % kv for kv in sorted(d[typ].items())) or "—"))
    print("\n### Mots d'usage masqués à tort en casse normale\n")
    fp = mots_masques_a_tort(corpus, spans)
    for typ in TYPES:
        print("- %s : %s" % (typ, ", ".join(sorted(fp.get(typ, []))) or "—"))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    a = ap.parse_args()
    return {"generer": cmd_generer, "score": cmd_score}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
