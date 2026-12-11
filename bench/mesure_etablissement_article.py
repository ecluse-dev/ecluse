#!/usr/bin/env python3
"""Mesure P2-556 : nom d'établissement derrière un type en casse normale
PRÉCÉDÉ D'UN ARTICLE (« à l'hôpital Saint Joseph », « au lycée Brindille »).

Pourquoi. P2-550 a mesuré « Voir lycée Victor Hugo jeudi. » : 7 noms sur 10
restent en clair dans une phrase. Le texte réel dit plutôt « Il est allé au
lycée X ». Ce script chiffre, par type et par article, les caractères de nom
laissés en clair, sans rien corriger, et les met à côté des mêmes noms sans
article et de la ligne correspondante de P2-550.

Témoins (tous fabriqués ; noms d'établissement synthétiques de 1 à 4 mots,
ceux de P2-549, importés) : pour chacun des 8 types (les 7 de P2-550 plus
« foyer », qui figure dans la liste d'articles de la fiche), l'article naturel
du type (« à l'hôpital », « au lycée », « à la crèche », « à l'école », « au
foyer », « au centre », « au collège », « à l'institut ») et 20 noms (5 par
longueur), dans trois cadres : sans article (« Voir lycée X jeudi. », cadre
de P2-550), article au milieu d'une phrase, article en fin de phrase. Soit
au moins 20 témoins par (type, cadre).

Lecture de la fiche : « chaque type et chaque article » est lu comme chaque
type avec SON article ; croiser les articles et les types donnerait des
phrases qui ne se disent pas (« à la crèche » devant « lycée »).

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »), ce que reçoit le LLM. Aucune correction.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_etablissement_article.sh [graine]
"""

import argparse
import json
import random
import sys
from collections import defaultdict

import mesure_empan_etablissement_coupure as c
import mesure_surmasquage_temoins as m
import mesure_types_casse_normale as n550

# type en minuscules -> article naturel (contracté ou élidé).
ARTICLES = {
    "hôpital": "à l'hôpital", "lycée": "au lycée", "crèche": "à la crèche",
    "école": "à l'école", "foyer": "au foyer", "centre": "au centre",
    "collège": "au collège", "institut": "à l'institut",
}
CADRES = {
    "sans_article": "Voir {type} {nom} jeudi.",
    "milieu": "Il est passé {art} {nom} jeudi.",
    "fin": "Rendez-vous {art} {nom}.",
}


def temoins(seed):
    """Un témoin par (type, cadre, nom) : 8 × 3 × 20 = 480. Le tirage fixe
    l'ordre des noms d'un type ; les trois cadres reprennent les MÊMES noms."""
    rng = random.Random(seed)
    sortie = []
    for typ, art in ARTICLES.items():
        noms = [(k, nom) for k in (1, 2, 3, 4) for nom in c.NOMS[k]]
        rng.shuffle(noms)
        for cadre, gabarit in CADRES.items():
            for k, nom in noms:
                texte = gabarit.format(type=typ, art=art, nom=nom)
                i = texte.index(nom)
                sortie.append({
                    "id": "art-%04d" % len(sortie), "type": typ,
                    "cadre": cadre, "k": k, "famille": "synthetiques",
                    "nom": [i, i + len(nom)], "text": texte})
    # Mêmes types, mêmes cadres, mais avec les 12 noms de P2-550 (« Victor
    # Hugo », « Saint Joseph »…) : sépare l'effet de l'article de l'effet du
    # choix des noms. Famille « noms550 ».
    for typ, art in ARTICLES.items():
        for cadre, gabarit in CADRES.items():
            for nom in sorted(n550.NOMS_NORMAUX.values()):
                texte = gabarit.format(type=typ, art=art, nom=nom)
                i = texte.index(nom)
                sortie.append({
                    "id": "n550-%04d" % len(sortie), "type": typ,
                    "cadre": cadre, "k": len(nom.split()),
                    "famille": "noms550", "nom": [i, i + len(nom)],
                    "text": texte})
    return sortie


def clair(t, spans):
    """(caractères alphanumériques du nom, dont en clair, nom entier masqué)."""
    tot, cl = c.caracteres_en_clair(t["text"], t["nom"], spans)
    return tot, cl, cl == 0


def frac(k, n):
    return "%d/%d = %.1f %%" % (k, n, 100 * k / n if n else 0.0)


def agrege(corpus, spans, famille="synthetiques"):
    agg = defaultdict(lambda: [0, 0, 0, 0])  # n, car, clair, entiers
    for t in corpus:
        if t["famille"] != famille:
            continue
        tot, cl, entier = clair(t, [tuple(s) for s in spans[t["id"]]["defaut"]])
        for cle in ((t["type"], t["cadre"]), ("tous", t["cadre"]),
                    (t["type"], "k%d" % t["k"], t["cadre"]),
                    ("tous", "k%d" % t["k"], t["cadre"])):
            a = agg[cle]
            a[0] += 1
            a[1] += tot
            a[2] += cl
            a[3] += entier
    return agg


def cellule(a):
    return "%s ; car. %s" % (frac(a[3], a[0]), frac(a[2], a[1]))


def tableau(corpus, spans, p550=None):
    """p550 : {type: (entiers, n, car, clair)} de P2-550, cadre « dans une
    phrase » (mesuré avec le même script de caractères)."""
    a = agrege(corpus, spans)
    out = ["| Type | article | sans article (cadre P2-550) : noms entiers ; "
           "caractères en clair | article au milieu | article en fin de phrase "
           "| P2-550 (ses noms, sans article) : noms entiers ; caractères "
           "en clair |", "|---|---|---|---|---|---|"]
    for typ in list(ARTICLES) + ["tous"]:
        ref = "—"
        if p550 and typ in p550:
            e, n, car, cl = p550[typ]
            ref = "%s ; car. %s" % (frac(e, n), frac(cl, car))
        out.append("| %s | %s | %s | %s | %s | %s |" % (
            typ if typ != "tous" else "**tous**",
            ARTICLES.get(typ, "—"), cellule(a[(typ, "sans_article")]),
            cellule(a[(typ, "milieu")]), cellule(a[(typ, "fin")]), ref))
    return "\n".join(out)


def tableau_noms550(corpus, spans):
    """Les noms de P2-550 avec et sans article : isole l'effet de l'article.
    « avec article » additionne les cadres milieu et fin."""
    a = agrege(corpus, spans, "noms550")
    out = ["| Type | article | sans article : noms entiers ; caractères en "
           "clair | avec article (milieu + fin) : noms entiers ; caractères "
           "en clair |", "|---|---|---|---|"]
    for typ in list(ARTICLES) + ["tous"]:
        av = [x + y for x, y in zip(a[(typ, "milieu")], a[(typ, "fin")])]
        out.append("| %s | %s | %s | %s |" % (
            typ if typ != "tous" else "**tous**", ARTICLES.get(typ, "—"),
            cellule(a[(typ, "sans_article")]), cellule(av)))
    return "\n".join(out)


def tableau_par_longueur(corpus, spans):
    a = agrege(corpus, spans)
    out = ["| Longueur du nom | sans article | article au milieu "
           "| article en fin |", "|---|---|---|---|"]
    for k in (1, 2, 3, 4):
        out.append("| %d mot%s | %s |" % (
            k, "s" if k > 1 else "", " | ".join(
                cellule(a[("tous", "k%d" % k, cd)])
                for cd in ("sans_article", "milieu", "fin"))))
    return "\n".join(out)


def p550_par_type(seed, spans550):
    """Noms entiers et caractères en clair de P2-550 (casse normale, avec
    nom, dans une phrase), par type en minuscules, plus « tous »."""
    res = defaultdict(lambda: [0, 0, 0, 0])
    for t in n550.temoins(seed):
        if (t["casse"] != "normale" or t["famille"] != "avec_nom"
                or not t["text"].startswith("Voir ")):
            continue
        i = t["text"].index(t["mot"])
        sp = [tuple(s) for s in spans550[t["id"]]["defaut"]]
        tot, cl = c.caracteres_en_clair(t["text"], [i, i + len(t["mot"])], sp)
        for cle in (t["type"].lower(), "tous"):
            r = res[cle]
            r[0] += cl == 0
            r[1] += 1
            r[2] += tot
            r[3] += cl
    return res


def cmd_generer(args):
    corpus = temoins(args.seed)
    # Les témoins de P2-550 voyagent dans le même fichier (préfixe « p550- »)
    # pour un seul passage du binaire.
    ref = [{**t, "id": "p550-" + t["id"]} for t in n550.temoins(args.seed)]
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus + ref:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print("%d témoins écrits dans %s (graine %d)" % (
        len(corpus) + len(ref), args.out, args.seed))


def cmd_score(args):
    brut = [json.loads(x) for x in open(args.corpus, encoding="utf-8")
            if x.strip()]
    spans = m.charge_spans(args.spans)
    if [t for t in brut if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    corpus = [t for t in brut if t["id"].startswith(("art-", "n550-"))]
    spans550 = {k[5:]: v for k, v in spans.items() if k.startswith("p550-")}
    n = defaultdict(int)
    for t in corpus:
        if t["famille"] == "synthetiques":
            n[(t["type"], t["cadre"])] += 1
    print("Effectif minimal par (type, cadre) : %d témoins\n" % min(n.values()))
    print("### Chemin `Ecluse.redact` sans option, `main`\n")
    p = p550_par_type(args.seed, spans550)
    print(tableau(corpus, spans, p))
    print("\n### Les 12 noms de P2-550, avec et sans article\n")
    print(tableau_noms550(corpus, spans))
    print("\n### Par longueur du nom (noms synthétiques, tous types)\n")
    print(tableau_par_longueur(corpus, spans))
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
    s.add_argument("--seed", type=int, default=42)
    a = ap.parse_args()
    return {"generer": cmd_generer, "score": cmd_score}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
