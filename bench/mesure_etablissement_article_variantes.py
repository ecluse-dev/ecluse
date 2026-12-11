#!/usr/bin/env python3
"""Mesure P2-560 : P2-556 rejouée avec l'apostrophe TYPOGRAPHIQUE et un SECOND
jeu de noms synthétiques (autre graine).

Pourquoi. P2-556 a chiffré les caractères de nom d'établissement laissés en
clair derrière « à l'hôpital », « au lycée »… avec l'apostrophe droite (U+0027)
et vingt noms écrits à la main (ceux de P2-549). Deux réserves : les textes
copiés depuis un traitement de texte ou un PDF portent l'apostrophe
typographique (U+2019), et vingt noms fixes peuvent avoir été « appris » par la
règle sans que la mesure le dise. Ce script rejoue la même grille dans quatre
conditions : jeu de P2-549 ou second jeu (noms inventés à partir d'une graine,
absents des fichiers INSEE du dépôt) × apostrophe droite ou typographique.

Grille (identique à P2-556) : 8 types, leur article naturel, trois cadres (sans
article, article au milieu, article en fin), 20 noms de 1 à 4 mots (5 par
longueur), soit 20 témoins par (type, cadre, condition). L'apostrophe change :
(1) l'article des trois types élidés (« à l'hôpital », « à l'école », « à
l'institut ») ; (2) les apostrophes DANS les noms (le second jeu contient trois
noms élidés, « Clos d'Orvane »), pour les deux jeux de la même façon. La condition
« jeu P2-549, apostrophe droite » reproduit P2-556 à l'identique (testé : mêmes
textes) ; elle sert d'étalon.

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »), ce que reçoit le LLM. Aucune correction ; aucun texte imprimé,
seulement des effectifs.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_etablissement_article_variantes.sh [graine] [graine_noms]
"""

import argparse
import json
import random
import sys
from collections import defaultdict

import mesure_empan_etablissement_coupure as c
import mesure_etablissement_article as p556
import mesure_surmasquage_temoins as m

DROITE, TYPO = "'", "’"
CONDITIONS = [
    ("p549", "droite"), ("p549", "typographique"),
    ("second", "droite"), ("second", "typographique"),
]
# Syllabes inventées : aucune ne forme un mot du français ni un patronyme
# courant ; le tirage est de toute façon filtré contre les fichiers INSEE.
SYLLABES = ["or", "van", "mel", "zir", "quo", "thal", "bru", "sel", "dra",
            "vin", "lor", "pé", "nau", "ci", "fal", "ro", "mus", "tel", "gal",
            "ven", "dor", "ul", "ar", "ise", "ane", "ome", "ure"]


def mot_invente(rng, insee):
    while True:
        w = "".join(rng.choice(SYLLABES) for _ in range(rng.choice((2, 3))))
        w = w.capitalize()
        if m.sans_accents(w) not in insee:
            return w


def second_jeu(seed, insee):
    """Cinq noms par longueur (1 à 4 mots), inventés, hors INSEE et hors du
    jeu de P2-549. Trois contiennent une élision devant une voyelle, comme en
    français (« Clos d'Orvane » ; une par longueur 2, 3, 4)."""
    rng = random.Random(seed)
    pris = {x for noms in c.NOMS.values() for n in noms for x in n.split()}
    jeu = {1: [], 2: [], 3: [], 4: []}

    def neuf(voyelle=False):
        while True:
            w = mot_invente(rng, insee)
            if voyelle and w[0] not in "AEIOU":
                continue
            if w not in pris:
                pris.add(w)
                return w

    for _ in range(5):
        jeu[1].append(neuf())
    jeu[2] += ["Les %ss" % neuf(), "Val %s" % neuf(), "Clos %s" % neuf(),
               "Mont %s" % neuf(), "Clos d'%s" % neuf(True)]
    jeu[3] += ["Val des %s" % neuf(), "Les Jardins %s" % neuf(),
               "Le Pré %s" % neuf(), "La Source %s" % neuf(),
               "Les Hauts d'%s" % neuf(True)]
    jeu[4] += ["Les Jardins de %s" % neuf(), "Le Clos des %ss" % neuf(),
               "La Maison de %s" % neuf(), "Les Terrasses de %s" % neuf(),
               "Le Domaine d'%s" % neuf(True)]
    return jeu


def jeu_de(nom_jeu, seed_noms, insee):
    return c.NOMS if nom_jeu == "p549" else second_jeu(seed_noms, insee)


def avec_apostrophe(texte, apostrophe):
    return texte.replace(DROITE, apostrophe)


def temoins(seed, seed_noms, insee):
    """Un témoin par (condition, type, cadre, nom). L'ordre des noms d'un type
    est tiré comme dans P2-556 (`rng.shuffle` sur la liste (k, nom) construite
    de la même façon) ; les ids sont identiques d'une condition à l'autre pour
    un même jeu de noms, ce qui permet d'apparier droite et typographique."""
    sortie = []
    for nom_jeu, apos in CONDITIONS:
        jeu = jeu_de(nom_jeu, seed_noms, insee)
        rng = random.Random(seed)
        car = DROITE if apos == "droite" else TYPO
        for typ, art in p556.ARTICLES.items():
            noms = [(k, nom) for k in (1, 2, 3, 4) for nom in jeu[k]]
            rng.shuffle(noms)
            for cadre, gabarit in p556.CADRES.items():
                for rang, (k, nom) in enumerate(noms):
                    texte = avec_apostrophe(
                        gabarit.format(type=typ, art=art, nom=nom), car)
                    nom_a = avec_apostrophe(nom, car)
                    i = texte.index(nom_a)
                    sortie.append({
                        "id": "%s-%s-%s-%s-%02d" % (
                            nom_jeu, apos[:4], typ, cadre, rang),
                        "jeu": nom_jeu, "apostrophe": apos, "type": typ,
                        "cadre": cadre, "k": k, "rang": rang,
                        "nom": [i, i + len(nom_a)], "text": texte})
    return sortie


def evalue(t, spans):
    tot, cl = c.caracteres_en_clair(t["text"], t["nom"],
                                    [tuple(s) for s in spans])
    return tot, cl, cl == 0


def agrege(corpus, spans):
    """{(jeu, apostrophe, type|tous, cadre): [n, caractères, en clair,
    noms entiers]}."""
    agg = defaultdict(lambda: [0, 0, 0, 0])
    for t in corpus:
        tot, cl, entier = evalue(t, spans[t["id"]]["defaut"])
        for typ in (t["type"], "tous"):
            a = agg[(t["jeu"], t["apostrophe"], typ, t["cadre"])]
            a[0] += 1
            a[1] += tot
            a[2] += cl
            a[3] += entier
    return agg


def cellule(a):
    return "%s ; car. %s" % (p556.frac(a[3], a[0]), p556.frac(a[2], a[1]))


def tableau(agg, jeu, apos):
    out = ["| Type | article | sans article : noms entiers ; caractères en "
           "clair | article au milieu | article en fin |",
           "|---|---|---|---|---|"]
    for typ in list(p556.ARTICLES) + ["tous"]:
        art = p556.ARTICLES.get(typ, "—")
        if apos == "typographique":
            art = art.replace(DROITE, TYPO)
        out.append("| %s | %s | %s |" % (
            typ if typ != "tous" else "**tous**", art, " | ".join(
                cellule(agg[(jeu, apos, typ, cd)]) for cd in p556.CADRES)))
    return "\n".join(out)


def ecarts(corpus, spans):
    """Appariement par (jeu, type, cadre, rang) entre droite et typographique :
    témoins où le nom est entier dans une condition seulement, et écart de
    caractères en clair. Rend {(jeu, type|tous, cadre): (n, droite_seule,
    typo_seule, delta_caracteres_clair)} ; « droite_seule » = nom entier avec
    l'apostrophe droite et pas avec la typographique."""
    par_id = {t["id"]: t for t in corpus}
    res = defaultdict(lambda: [0, 0, 0, 0])
    for t in corpus:
        if t["apostrophe"] != "droite":
            continue
        autre = par_id[t["id"].replace("-droi-", "-typo-")]
        _, cd, ed = evalue(t, spans[t["id"]]["defaut"])
        _, ct, et = evalue(autre, spans[autre["id"]]["defaut"])
        for typ in (t["type"], "tous"):
            r = res[(t["jeu"], typ, t["cadre"])]
            r[0] += 1
            r[1] += ed and not et
            r[2] += et and not ed
            r[3] += ct - cd
    return res


def tableau_ecarts(res, jeu):
    out = ["| Type | cadre | témoins | entier en droite seulement | entier en "
           "typographique seulement | écart de caractères en clair "
           "(typographique − droite) |", "|---|---|---:|---:|---:|---:|"]
    for typ in list(p556.ARTICLES) + ["tous"]:
        for cadre in p556.CADRES:
            n, d, tp, dc = res[(jeu, typ, cadre)]
            if typ != "tous" and not (d or tp or dc):
                continue
            out.append("| %s | %s | %d | %d | %d | %+d |" % (
                typ if typ != "tous" else "**tous**", cadre, n, d, tp, dc))
    return "\n".join(out)


def tableau_elisions(corpus, spans):
    """Noms avec et sans élision (apostrophe DANS le nom), par condition, tous
    types et cadres confondus, puis le type « foyer » seul : les trois noms
    élidés du second jeu sont la seule différence de contenu entre les jeux."""
    agg = defaultdict(lambda: [0, 0, 0, 0])
    for t in corpus:
        nom = t["text"][t["nom"][0]:t["nom"][1]]
        elide = DROITE in nom or TYPO in nom
        tot, cl, entier = evalue(t, spans[t["id"]]["defaut"])
        for portee in ("tous types", "foyer seul"):
            if portee == "foyer seul" and t["type"] != "foyer":
                continue
            a = agg[(t["jeu"], t["apostrophe"], portee, elide)]
            a[0] += 1
            a[1] += tot
            a[2] += cl
            a[3] += entier
    out = ["| Condition | portée | nom | témoins | noms entiers ; caractères "
           "en clair |", "|---|---|---|---:|---|"]
    for jeu, apos in CONDITIONS:
        for portee in ("tous types", "foyer seul"):
            for elide in (False, True):
                a = agg.get((jeu, apos, portee, elide))
                if a:
                    out.append("| %s, %s | %s | %s | %d | %s |" % (
                        jeu, apos, portee, "avec élision" if elide
                        else "sans élision", a[0], cellule(a)))
    return "\n".join(out)


def cmd_generer(a):
    corpus = temoins(a.seed, a.seed_noms, m.charge_insee())
    with open(a.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print("%d témoins écrits dans %s (graine %d, graine des noms %d)" % (
        len(corpus), a.out, a.seed, a.seed_noms))


def cmd_score(a):
    corpus = [json.loads(x) for x in open(a.corpus, encoding="utf-8")
              if x.strip()]
    spans = m.charge_spans(a.spans)
    if [t for t in corpus if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    n = defaultdict(int)
    for t in corpus:
        n[(t["jeu"], t["apostrophe"], t["type"], t["cadre"])] += 1
    print("Effectif minimal par (condition, type, cadre) : %d témoins\n"
          % min(n.values()))
    agg = agrege(corpus, spans)
    for jeu, apos in CONDITIONS:
        print("### Jeu %s, apostrophe %s\n" % (
            "de P2-549" if jeu == "p549" else "second (graine %d)" %
            a.seed_noms, apos))
        print(tableau(agg, jeu, apos))
        print()
    res = ecarts(corpus, spans)
    for jeu in ("p549", "second"):
        print("### Écarts droite → typographique, jeu %s (lignes à écart "
              "seulement, plus « tous »)\n" % jeu)
        print(tableau_ecarts(res, jeu))
        print()
    print("### Noms avec et sans élision (apostrophe dans le nom)\n")
    print(tableau_elisions(corpus, spans))
    print()
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--seed-noms", type=int, required=True)
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    s.add_argument("--seed-noms", type=int, default=43)
    a = ap.parse_args()
    return {"generer": cmd_generer, "score": cmd_score}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
