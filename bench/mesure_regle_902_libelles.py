#!/usr/bin/env python3
"""Mesure P2-559 : faux positifs de la règle de #902 (P2-531) par LIBELLÉ de
formulaire et par SÉPARATEUR, sur le chemin `Ecluse.redact`.

Pourquoi. #902 masque un à trois mots en tête de ligne suivis d'un séparateur
et d'une date (« Nom Prénom - 12/03/2026 »). P2-558 a classé les empans ajoutés
par forme (mots, casse, séparateur, date) mais sur des corpus où le mot de tête
est un titre ou un nom ; elle ne dit pas ce que la règle fait aux libellés de
formulaire (« DATE DE SORTIE : 12/03/2026 », « DDN - 12/03/2026 », « RDV | … »),
qui sont la forme la plus fréquente d'une ligne « mot + séparateur + date » dans
un dossier. Ce script mesure, par libellé et par séparateur, la part de
documents SANS aucun nom de personne où un empan `nom` recouvre le libellé.

Méthode. Pour chaque libellé : grille complète séparateur (8) × forme de date
(3) = 24 témoins (au moins 20), date de document tirée avec la graine, ligne de
tête sur deux (« Liste\\n » devant). Les libellés viennent des listes de P2-533
(étiquettes, mots d'usage, sigles, têtes de ligne, types) plus la famille « DATE
DE … » et ses sigles (DDN…). Aucune donnée personnelle : aucune personne, aucun
identifiant ; les dates sont des dates de document (y compris derrière « DDN »,
le libellé est mesuré, pas la date). Un faux positif = un empan `nom` qui
recouvre le libellé. Les empans d'un autre type sont comptés à part.
Attribution : mêmes textes sur le PARENT de la fusion de #902 et sur l'arbre
mesuré ; un faux positif « de la règle » est un empan `nom` présent sur l'arbre
mesuré et absent du parent. Deux jeux de contrôle : les vrais noms de P2-558 aux
mêmes séparateurs (ce que la règle rapporte) pour mettre les faux positifs en
face des vrais noms.

Chemin mesuré : `Ecluse.redact` (`bin/run_redact_bench.dart`), ce que reçoit le
LLM. Rien n'est corrigé ; aucun texte n'est imprimé, seulement des effectifs.

Usage : bash bench/mesure_regle_902_libelles.sh
"""

import argparse
import json
import math
import random
import sys
from collections import defaultdict

import mesure_regle_902_par_forme as p558
import mesure_surmasquage_temoins as p533

SEPARATEURS = p558.SEPARATEURS
DATES = p558.DATES

# Libellés « DATE DE … » (capitales, puis casse normale) et leurs sigles.
DATE_DE = [
    "DATE DE SORTIE", "DATE DE DÉBUT", "DATE DE FIN", "DATE D'ENTRÉE",
    "DATE DE COMMANDE", "DATE DE LIVRAISON", "DATE DE LA RÉUNION",
    "DATE DE NAISSANCE", "DATE DE VISITE", "DATE DU RAPPORT",
]
DATE_DE_NORMALE = ["Date de sortie", "Date d'entrée", "Date de naissance",
                   "Date de la réunion", "Date de début"]
SIGLES_DATE = ["DDN", "DDS", "DDE", "DDR", "DLC", "DLU", "RDV", "DDD"]

GROUPES = [
    ("date_de", DATE_DE),
    ("date_de_normale", DATE_DE_NORMALE),
    ("sigles_date", SIGLES_DATE),
    ("etiquettes", p533.ETIQUETTES),
    ("tetes_ligne", p533.TETES_LIGNE),
    ("mots_usage", p533.MOTS_USAGE),
    ("sigles", p533.SIGLES),
    ("types", p533.TYPES_SEULS),
]
MIN_PAR_LIBELLE = 20


def groupes_sans_doublon():
    """Un libellé présent dans deux listes (« CODE ») n'est compté qu'une fois,
    dans la première : sinon ses cellules fusionnent et dépassent la grille."""
    vus, sortie = set(), []
    for g, libelles in GROUPES:
        propres = [l for l in libelles if not (l in vus or vus.add(l))]
        sortie.append((g, propres))
    return sortie


def generer(seed):
    """Un document par (libellé, séparateur, forme de date), sans personne."""
    rng = random.Random(seed)
    docs = []
    for groupe, libelles in groupes_sans_doublon():
        for lib in libelles:
            for sep in SEPARATEURS:
                for fmt, dates in DATES.items():
                    date = rng.choice(dates)
                    tete = rng.choice(["", "Liste\n"])
                    texte = "%s%s %s %s" % (tete, lib, sep, date)
                    d = len(tete)
                    docs.append({"id": len(docs), "groupe": groupe,
                                 "libelle": lib, "sep": sep, "date": fmt,
                                 "text": texte, "entities": [],
                                 "libelle_span": [d, d + len(lib)]})
    return docs


def wilson(k, n, z=1.96):
    if n == 0:
        return (0.0, 0.0)
    p = k / n
    c = (p + z * z / (2 * n)) / (1 + z * z / n)
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / (1 + z * z / n)
    return (max(0.0, c - h), min(1.0, c + h))


def recouvre(sp, ents, types=None):
    return [e for e in ents if (types is None or e["type"] in types)
            and e["start"] < sp[1] and sp[0] < e["end"]]


def noms(ents):
    return {(e["start"], e["end"]) for e in ents if e["type"] == "nom"}


def classe(doc, avant, apres):
    """('fp' si empan nom sur le libellé sur l'arbre mesuré, 'regle' si en plus
    absent du parent, 'autre' si un empan d'un autre type le recouvre)."""
    sp = doc["libelle_span"]
    a = recouvre(sp, apres, {"nom"})
    ancien = noms(avant)
    return {
        "fp": bool(a),
        "regle": any((e["start"], e["end"]) not in ancien for e in a),
        "fp_avant": bool(recouvre(sp, avant, {"nom"})),
        "autre": bool(recouvre(sp, apres)) and not a,
    }


def agrege(corpus, avant, apres):
    """Effectifs par libellé, par (libellé, séparateur) et par séparateur."""
    pa = {d["id"]: d["entities"] for d in avant}
    pb = {d["id"]: d["entities"] for d in apres}
    par_lib = defaultdict(lambda: defaultdict(int))
    par_cell = defaultdict(lambda: defaultdict(int))
    par_sep = defaultdict(lambda: defaultdict(int))
    for doc in corpus:
        c = classe(doc, pa[doc["id"]], pb[doc["id"]])
        for table, cle in ((par_lib, (doc["groupe"], doc["libelle"])),
                           (par_cell, (doc["libelle"], doc["sep"])),
                           (par_sep, (doc["sep"],))):
            t = table[cle]
            t["n"] += 1
            for k, v in c.items():
                t[k] += v
    return par_lib, par_cell, par_sep


def pct(k, n):
    return "%.1f %%" % (100 * k / n) if n else "-"


def tableau_libelles(par_lib):
    out = ["| groupe | libellé | témoins | faux positifs `nom` (arbre mesuré) "
           "| dont ajoutés par la règle | déjà masqués avant #902 "
           "| autre type seulement | IC 95 % du taux |",
           "|---|---|---:|---:|---:|---:|---:|---|"]
    for (g, lib), t in par_lib.items():
        lo, hi = wilson(t["fp"], t["n"])
        out.append("| %s | %s | %d | %d (%s) | %d | %d | %d | %.0f–%.0f %% |" % (
            g, lib, t["n"], t["fp"], pct(t["fp"], t["n"]), t["regle"],
            t["fp_avant"], t["autre"], 100 * lo, 100 * hi))
    return "\n".join(out)


def tableau_groupes(par_lib):
    agr = defaultdict(lambda: defaultdict(int))
    for (g, _), t in par_lib.items():
        for k, v in t.items():
            agr[g][k] += v
        agr[g]["libelles"] += 1
    out = ["| groupe | libellés | témoins | faux positifs | part | dont ajoutés "
           "par la règle | libellés avec au moins un faux positif |",
           "|---|---:|---:|---:|---:|---:|---:|"]
    for g, _ in groupes_sans_doublon():
        t = agr[g]
        avec = sum(1 for (gg, _), v in par_lib.items()
                   if gg == g and v["fp"])
        out.append("| %s | %d | %d | %d | %s | %d | %d |" % (
            g, t["libelles"], t["n"], t["fp"], pct(t["fp"], t["n"]),
            t["regle"], avec))
    n = sum(t["n"] for t in par_lib.values())
    fp = sum(t["fp"] for t in par_lib.values())
    rg = sum(t["regle"] for t in par_lib.values())
    out.append("| **total** | %d | %d | %d | %s | %d | %d |" % (
        len(par_lib), n, fp, pct(fp, n), rg,
        sum(1 for v in par_lib.values() if v["fp"])))
    return "\n".join(out)


def tableau_separateurs(par_sep):
    out = ["| séparateur | témoins | faux positifs | part | dont ajoutés par la "
           "règle |", "|---|---:|---:|---:|---:|"]
    for sep in SEPARATEURS:
        t = par_sep[(sep,)]
        out.append("| « %s » | %d | %d | %s | %d |" % (
            sep.replace("|", "\\|"), t["n"], t["fp"], pct(t["fp"], t["n"]), t["regle"]))
    return "\n".join(out)


def matrice(par_cell, par_lib):
    """Libellé × séparateur : nombre de documents (sur 3 dates) où le
    libellé est masqué comme `nom`. Seuls les libellés avec un faux positif."""
    entete = ["« %s »" % s.replace("|", "\\|") for s in SEPARATEURS]
    out = ["| libellé | " + " | ".join(entete) +
           " | total /%d |" % (len(SEPARATEURS) * len(DATES)),
           "|---|" + "---:|" * (len(SEPARATEURS) + 1)]
    uniformes = 0
    for (g, lib), t in par_lib.items():
        if not t["fp"]:
            continue
        cells = [par_cell[(lib, s)]["fp"] for s in SEPARATEURS]
        if len(set(cells)) == 1:
            uniformes += 1
            continue
        out.append("| %s | %s | %d |" % (lib, " | ".join(map(str, cells)),
                                         sum(cells)))
    if len(out) == 2:
        out.append("| (aucun libellé non uniforme) |" +
                   " |" * (len(SEPARATEURS) + 1))
    out.append("")
    out.append("Libellés avec au moins un faux positif et le MÊME nombre de "
               "faux positifs à chacun des %d séparateurs (non listés) : %d."
               % (len(SEPARATEURS), uniformes))
    return "\n".join(out)


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def cmd_generer(a):
    docs = generer(a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print("%d documents écrits dans %s (graine %d)" % (len(docs), a.out,
                                                       a.seed))
    return 0


def cmd_generer_noms(a):
    docs = p558.generer_noms(a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print("%d documents de vrais noms écrits dans %s" % (len(docs), a.out))
    return 0


def cmd_score(a):
    corpus = charge(a.corpus)
    avant, apres = charge(a.avant), charge(a.apres)
    if not (len(corpus) == len(avant) == len(apres)):
        print("ÉCHEC : effectifs différents", file=sys.stderr)
        return 1
    par_lib, par_cell, par_sep = agrege(corpus, avant, apres)
    petits = [lib for (_, lib), t in par_lib.items()
              if t["n"] < MIN_PAR_LIBELLE]
    if petits:
        print("ÉCHEC : libellés sous %d témoins : %s" % (
            MIN_PAR_LIBELLE, ", ".join(petits)), file=sys.stderr)
        return 1
    retires = 0
    pa = {d["id"]: d["entities"] for d in avant}
    pb = {d["id"]: d["entities"] for d in apres}
    for d in corpus:
        retires += len(noms(pa[d["id"]]) - noms(pb[d["id"]]))
    print("Documents : %d ; libellés : %d ; au moins %d témoins par libellé"
          % (len(corpus), len(par_lib), MIN_PAR_LIBELLE))
    print("Empans `nom` du parent absents de l'arbre mesuré (attendu 0) : %d"
          % retires)
    print("\n### Par groupe de libellés\n")
    print(tableau_groupes(par_lib))
    print("\n### Par libellé\n")
    print(tableau_libelles(par_lib))
    print("\n### Par séparateur (tous libellés)\n")
    print(tableau_separateurs(par_sep))
    print("\n### Libellé × séparateur : documents masqués comme `nom` "
          "(libellés avec au moins un faux positif)\n")
    print(matrice(par_cell, par_lib))
    return 0


def cmd_noms(a):
    """Contrôle : vrais noms de P2-558 aux mêmes séparateurs, masqués en
    entier sur l'arbre mesuré."""
    corpus, apres = charge(a.corpus), charge(a.apres)
    pb = {d["id"]: d["entities"] for d in apres}
    par_sep = defaultdict(lambda: [0, 0])
    for d in corpus:
        g = d["entities"][0]
        sp = (g["start"], g["end"])
        f = p558.forme(d["text"], *sp)
        t = par_sep[f[2]]
        t[0] += 1
        t[1] += p558.couvert(sp, pb[d["id"]])
    print("| séparateur | vrais noms | masqués en entier |")
    print("|---|---:|---:|")
    for sep in SEPARATEURS:
        n, k = par_sep[sep]
        print("| « %s » | %d | %d (%s) |" % (sep.replace("|", "\\|"), n, k,
                                            pct(k, n)))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    g.set_defaults(f=cmd_generer)
    gn = sub.add_parser("generer-noms")
    gn.add_argument("--seed", type=int, required=True)
    gn.add_argument("--out", required=True)
    gn.set_defaults(f=cmd_generer_noms)
    s = sub.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("avant")
    s.add_argument("apres")
    s.set_defaults(f=cmd_score)
    n = sub.add_parser("noms")
    n.add_argument("corpus")
    n.add_argument("apres")
    n.set_defaults(f=cmd_noms)
    a = ap.parse_args()
    return a.f(a)


if __name__ == "__main__":
    sys.exit(main())
