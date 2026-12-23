#!/usr/bin/env python3
"""Corpus synthétique « initiale + patronyme » (P2-1010).

Plannings, listes d'émargement et tableaux d'astreinte écrits par un agent neuf
qui n'avait ouvert aucun fichier du dépôt. Toutes les personnes sont fictives,
aucun établissement réel. Graine 42 par défaut. Régler un détecteur sur ce
corpus lui fait perdre sa valeur de mesure à l'aveugle : le dire si c'est fait.

    python3 bench/generate_corpus_initiales.py --out c.jsonl [--seed 42]
    dart --packages=.dart_tool/package_config.json \\
        bench/run_spans_initiales.dart c.jsonl p.jsonl
    python3 bench/generate_corpus_initiales.py --compte c.jsonl p.jsonl
"""
import argparse
import itertools
import json
import random
import sys
from collections import Counter

PLACEMENTS = ["devant", "derriere"]
POINTS = ["point", "sanspoint"]
CASSES = ["titre", "capitales"]
PAGES = ["tab", "pointvirgule", "colonnes", "puces", "lignes"]
FAMILLES = ["planning", "emargement", "astreinte"]
DOCS_PAR_COMBINAISON = 40

COURANTS = [
    "Martin", "Bernard", "Thomas", "Petit", "Robert", "Richard", "Durand",
    "Dubois", "Moreau", "Laurent", "Simon", "Michel", "Lefebvre", "Leroy",
    "Roux", "David", "Bertrand", "Morel", "Fournier", "Girard", "Blanc",
    "Garnier", "Faure", "Mercier", "Rousseau", "Masson", "Marchand", "Noir",
]
# (débuts, milieux, fins) par origine
SYLLABES = [
    (["Ber", "Char", "Del", "Four", "Gau", "Lam", "Mar", "Per", "Ro", "Ver",
      "Bou", "Cha", "Gri", "Mon", "Tis"],
     ["", "", "be", "di", "mi", "ne", "ve", "che"],
     ["nier", "let", "rand", "teau", "mont", "vin", "geot", "lard", "chet",
      "sset", "quet", "not"]),
    (["Ben", "Bou", "Ha", "Kha", "Zer", "Am", "Bel", "Che"],
     ["", "", "ra", "la", "di", "ma"],
     ["mani", "ddad", "cem", "fi", "toui", "djel", "rouk", "zid"]),
    (["Fer", "Gon", "Mar", "Ro", "San", "Car", "Al", "Pe"],
     ["", "", "nan", "dri", "va", "mi"],
     ["des", "gues", "lves", "reira", "tos", "lho", "nez"]),
    (["Kowal", "Nowa", "Wis", "Zie", "Lewan"],
     [""],
     ["ski", "czyk", "wicz", "lski", "dowski"]),
    (["Ros", "Bian", "Ric", "Mo", "Gal", "Col"],
     ["", "", "sa", "ti", "lo"],
     ["ni", "chi", "tti", "lli", "no"]),
    (["Dia", "Tra", "Kou", "Ndi", "Cis", "Ka"],
     ["", "", "ma", "a", "ba"],
     ["llo", "ore", "ssi", "aye", "né", "mara"]),
    (["Ngu", "Tra", "Pha", "Vu"],
     [""],
     ["yen", "n", "m", "ong"]),
]
PARTICULES = ["Le ", "Da "]
INITIALES = "ABCDEFGHIJKLMNOPRSTVY"

JOURS = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"]
CODES = ["M", "S", "N", "J", "RH", "RTT", "CA", "Matin", "Soir", "Nuit", "Repos"]
FONCTIONS = ["IDE", "AS", "ASH", "AES", "Cadre", "Psychologue", "Ergo",
             "Éducateur", "Veilleur"]
TITRES = {
    "planning": ["Planning semaine {n}", "PLANNING DU SERVICE - S{n}",
                 "Roulement équipe de jour, semaine {n}"],
    "emargement": ["Feuille d'émargement - réunion d'équipe", "ÉMARGEMENT FORMATION",
                   "Liste de présence, séance {n}"],
    "astreinte": ["Tableau d'astreinte - semaine {n}", "ASTREINTES DU MOIS",
                  "Astreinte administrative S{n}"],
    "temoin": ["Planning semaine {n}", "Affectations S{n}", "Organisation du service",
               "Tableau de suivi {n}"],
}
ENTETES = {
    "planning": [["Agent", "Lun", "Mar", "Mer"], ["Nom", "Jeudi", "Vendredi"],
                 ["Personnel", "Poste", "Horaire"]],
    "emargement": [["Nom", "Fonction", "Signature"], ["Participant", "Présence"],
                   ["Agent", "Service", "Émargement"]],
    "astreinte": [["Date", "Cadre d'astreinte", "Téléphone"],
                  ["Semaine", "Agent", "Poste"], ["Jour", "De garde"]],
    "temoin": [["Repère", "Lun", "Mar"], ["Code", "Libellé"],
               ["Poste", "Créneau", "Effectif"]],
}


def patronyme(rng):
    """Patronyme d'un seul mot, ou avec particule (rare)."""
    if rng.random() < 0.2:
        return rng.choice(COURANTS)
    debuts, milieux, fins = rng.choice(SYLLABES)
    nom = rng.choice(debuts) + rng.choice(milieux) + rng.choice(fins)
    r = rng.random()
    if r < 0.05:
        nom += "-" + rng.choice(COURANTS)
    elif r < 0.08:
        nom = rng.choice(PARTICULES) + nom
    return nom


class Constructeur:
    """Assemble le texte et relève les indices au fil de l'écriture."""

    def __init__(self):
        self.parts = []
        self.n = 0

    def add(self, s):
        debut = self.n
        self.parts.append(s)
        self.n += len(s)
        return debut

    def texte(self):
        return "".join(self.parts)


def mettre_en_page(rng, page, titre, entete, lignes):
    """lignes : liste de lignes, chaque cellule = (texte, étiquette ou None).

    Retourne (texte, [(étiquette, debut_cellule)]).
    """
    c = Constructeur()
    marques = []
    if titre:
        c.add(titre + "\n")
    toutes = ([[(x, None) for x in entete]] if entete else []) + lignes
    largeurs = [0] * max(len(l) for l in toutes)
    for l in toutes:
        for i, (t, _) in enumerate(l):
            largeurs[i] = max(largeurs[i], len(t))
    puce = rng.choice(["- ", "• ", "* "])
    espace = rng.randint(2, 4)
    sep_lignes = rng.choice([" - ", " : ", " "])
    for j, l in enumerate(toutes):
        if j:
            c.add("\n")
        est_entete = bool(entete) and j == 0
        if page == "puces" and not est_entete:
            c.add(puce)
        for i, (t, etiquette) in enumerate(l):
            if i:
                if page == "tab":
                    c.add("\t")
                elif page == "pointvirgule":
                    c.add(";")
                elif page == "colonnes":
                    c.add(" " * (largeurs[i - 1] - len(l[i - 1][0]) + espace))
                else:
                    c.add(sep_lignes)
            debut = c.add(t)
            if etiquette is not None:
                marques.append((etiquette, debut))
    return c.texte(), marques


def autres_cellules(rng, famille, nb_colonnes):
    out = []
    for _ in range(nb_colonnes):
        if famille == "planning":
            out.append(rng.choice(CODES))
        elif famille == "emargement":
            out.append(rng.choice(FONCTIONS + ["présent", "excusé", ""] ))
        else:
            out.append(rng.choice([
                "poste %d%02d" % (rng.randint(1, 8), rng.randint(0, 99)),
                "%s %d" % (rng.choice(JOURS), rng.randint(1, 28)),
                "18h-8h", "week-end"]))
    return [x or "-" for x in out]


def nom_affiche(rng, placement, point, casse):
    """(cellule, début du nom, fin du nom) ; la cellule entière est la personne."""
    nom = patronyme(rng)
    if casse == "capitales":
        nom = nom.upper()
    ini = rng.choice(INITIALES) + ("." if point == "point" else "")
    if placement == "devant":
        cell = ini + " " + nom
        return cell, len(ini) + 1, len(cell)
    return nom + " " + ini, 0, len(nom)


def doc_positif(rng, placement, point, casse, page, famille):
    n = rng.randint(4, 8)
    titre = None
    if rng.random() < 0.6:
        titre = rng.choice(TITRES[famille]).format(n=rng.randint(1, 52))
    entete = rng.choice(ENTETES[famille]) if rng.random() < 0.5 else None
    nb_col = len(entete) if entete else rng.randint(2, 4)
    # Les listes (puces, une par ligne) peuvent n'avoir que le nom.
    if page in ("puces", "lignes") and not entete and rng.random() < 0.5:
        nb_col = 1
    # Le nom n'est pas toujours en première colonne (ex. tableau d'astreinte).
    col_nom = 0
    if entete and famille == "astreinte":
        col_nom = 1
    elif not entete and nb_col > 1 and famille == "astreinte" and rng.random() < 0.5:
        col_nom = 1
    lignes, infos = [], []
    for k in range(n):
        cell, a, b = nom_affiche(rng, placement, point, casse)
        ligne = [(x, None) for x in autres_cellules(rng, famille, nb_col - 1)]
        ligne.insert(col_nom, (cell, k))
        lignes.append(ligne)
        infos.append((len(cell), a, b))
    texte, marques = mettre_en_page(rng, page, titre, entete, lignes)
    personnes, noms = [], []
    for k, d in marques:
        lg, a, b = infos[k]
        personnes.append([d, d + lg])
        noms.append([d + a, d + b])
    return {"famille": famille, "forme": "|".join([placement, point, casse, page]),
            "text": texte, "personnes": personnes, "noms": noms}


# ----- témoins -----

def _num(prefixes, maxi):
    def f(rng):
        p = rng.choice(prefixes)
        sep = rng.choice([". ", " ", ". "])
        return p + sep + str(rng.randint(1, maxi))
    return f


def _liste(valeurs):
    def f(rng):
        v = rng.choice(valeurs)
        r = rng.random()
        if r < 0.2:
            v = v.upper()
        if r > 0.75:
            v = v.replace(".", "", 1)
        return v
    return f


def _derriere(valeurs):
    def f(rng):
        v = rng.choice(valeurs)
        if rng.random() < 0.2:
            v = v.upper()
        return v
    return f


CATEGORIES = {
    "codes_tour": _num(["T", "J", "N", "M", "S", "P"], 14),
    "repos_conges": _liste(["R. Repos", "C. Annuel", "C. Maladie", "R. Hebdo",
                            "C. Parental", "R. Compensateur", "F. Férié",
                            "C. Exceptionnel", "R. Récup"]),
    "abreviations_horaires": _liste(["A. Midi", "F. Continue", "J. Longue",
                                     "M. Courte", "S. Tardive", "N. Profonde",
                                     "H. Sup", "D. Matinée", "F. Coupée"]),
    "salles": _liste(["B. Salle", "A. Réunion", "S. Polyvalente", "C. Soins",
                      "R. Pause", "P. Kiné", "L. Linge", "O. Office"]),
    "batiments_etages": _liste(["B. Nord", "A. Sud", "R. Chaussée", "E. Premier",
                                "N. Deux", "C. Jardin", "P. Est", "H. Ouest",
                                "R. Bas", "S. Sol"]),
    "unites": _liste(["U. Protégée", "U. Ouverte", "H. Jour", "S. Fermé",
                      "G. Aiguë", "P. Adultes", "A. Longue", "F. Accueil",
                      "M. Spécialisée"]),
    "activites": _liste(["A. Peinture", "M. Thérapie", "G. Douce", "R. Clinique",
                         "S. Équipe", "T. Ciblées", "V. Médicale", "D. Repas",
                         "P. Médicaments", "C. Parole"]),
    "materiel": _liste(["C. Urgence", "D. Semi", "P. Secours", "L. Malade",
                        "V. Service", "F. Roulant", "T. Douche"]),
    "lettre_derriere": _derriere(["Salle B", "Bâtiment C", "Groupe A", "Équipe D",
                                  "Secteur E", "Unité F", "Aile N", "Zone R",
                                  "Lot T", "Tour J", "Niveau R", "Hall A"]),
}


def doc_temoin(rng, categorie, page):
    n = rng.randint(4, 8)
    titre = None
    if rng.random() < 0.6:
        titre = rng.choice(TITRES["temoin"]).format(n=rng.randint(1, 52))
    entete = rng.choice(ENTETES["temoin"]) if rng.random() < 0.5 else None
    nb_col = len(entete) if entete else rng.randint(2, 4)
    if page in ("puces", "lignes") and not entete and rng.random() < 0.5:
        nb_col = 1
    gen = CATEGORIES[categorie]
    lignes, longueurs = [], []
    for _ in range(n):
        ligne = []
        for i in range(nb_col):
            # Première colonne toujours ambiguë, les autres parfois.
            if i == 0 or rng.random() < 0.35:
                cell = gen(rng)
                ligne.append((cell, len(longueurs)))
                longueurs.append(len(cell))
            else:
                ligne.append((rng.choice(CODES + ["2", "3", "-", "8h-16h"]), None))
        lignes.append(ligne)
    texte, marques = mettre_en_page(rng, page, titre, entete, lignes)
    return {"famille": "temoin", "forme": "temoin|%s|%s" % (categorie, page),
            "text": texte, "personnes": [], "noms": [],
            "cellules": [[d, d + longueurs[k]] for k, d in marques]}


def generer(seed):
    rng = random.Random(seed)
    docs = []
    for pl, pt, ca, pg in itertools.product(PLACEMENTS, POINTS, CASSES, PAGES):
        for i in range(DOCS_PAR_COMBINAISON):
            docs.append(doc_positif(rng, pl, pt, ca, pg, FAMILLES[i % 3]))
    par_cellule = -(-400 // (len(CATEGORIES) * len(PAGES))) + 1
    for cat, pg in itertools.product(CATEGORIES, PAGES):
        for _ in range(par_cellule):
            docs.append(doc_temoin(rng, cat, pg))
    for i, d in enumerate(docs):
        docs[i] = {"id": i, **d}
    return docs


# ----- comptage -----

def lire_jsonl(chemin):
    with open(chemin, encoding="utf-8") as f:
        for ligne in f:
            if ligne.strip():
                yield json.loads(ligne)


def masques(spans):
    s = set()
    for span in spans:
        s.update(range(span[1], span[2]))
    return s


def lettres(texte, a, b):
    return [i for i in range(a, b) if texte[i].isalpha()]


def compter(corpus, predictions):
    docs = list(lire_jsonl(corpus))
    preds = {p["id"]: p for p in lire_jsonl(predictions)}
    manquants = sum(1 for d in docs if d["id"] not in preds)
    print("documents : %d ; sans prédiction (comptés comme non masqués) : %d"
          % (len(docs), manquants))
    for reglage in ("defaut", "demo"):
        groupes, temoins = {}, {}
        refus = Counter()
        for d in docs:
            if preds.get(d["id"], {}).get("refus_" + reglage):
                # Rien n'est envoyé : ni fuite ni masquage, compté à part.
                refus[d["famille"], d["forme"].split("|")[-1]] += 1
                continue
            m = masques(preds.get(d["id"], {}).get(reglage, []))
            t = d["text"]
            if d["famille"] == "temoin":
                _, cat, page = d["forme"].split("|")
                touchees = sum(
                    1 for a, b in d["cellules"]
                    if any(i in m for i in lettres(t, a, b)))
                for cle in (("categorie", cat), ("page", page), ("total", "tous")):
                    c = temoins.setdefault(cle, Counter())
                    c["docs"] += 1
                    c["cellules"] += len(d["cellules"])
                    c["masquees"] += touchees
                continue
            pl, pt, ca, pg = d["forme"].split("|")
            cles = [("famille", d["famille"]), ("placement", pl), ("point", pt),
                    ("casse", ca), ("page", pg), ("forme", pl + "-" + pg),
                    ("total", "tous")]
            for (a, b), (na, nb) in zip(d["personnes"], d["noms"]):
                nom = lettres(t, na, nb)
                ini = [i for i in lettres(t, a, b) if not na <= i < nb]
                fuite = any(i not in m for i in nom)
                entiere = all(i not in m for i in nom + ini)
                ini_claire = any(i not in m for i in ini)
                for cle in cles:
                    c = groupes.setdefault(cle, Counter())
                    c["personnes"] += 1
                    c["fuite"] += fuite
                    c["entiere"] += entiere
                    c["initiale"] += ini_claire
        print("\n=== réglage %s ===" % reglage)
        print("documents refusés (tableau ambigu) : %d %s"
              % (sum(refus.values()), dict(sorted(
                  ("%s|%s" % k, v) for k, v in refus.items()))))
        print("%-10s %-12s %9s %14s %14s %15s" % (
            "axe", "valeur", "personnes", "nom en clair", "entière claire",
            "initiale claire"))
        for (axe, val), c in sorted(groupes.items()):
            n = c["personnes"]
            print("%-10s %-12s %9d %7d %5.1f%% %7d %5.1f%% %8d %5.1f%%" % (
                axe, val, n, c["fuite"], 100 * c["fuite"] / n,
                c["entiere"], 100 * c["entiere"] / n,
                c["initiale"], 100 * c["initiale"] / n))
        print("\ntémoins (%s)" % reglage)
        print("%-10s %-22s %6s %9s %9s" % (
            "axe", "valeur", "docs", "cellules", "masquées"))
        for (axe, val), c in sorted(temoins.items()):
            print("%-10s %-22s %6d %9d %9d %5.1f%%" % (
                axe, val, c["docs"], c["cellules"], c["masquees"],
                100 * c["masquees"] / c["cellules"]))


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--out")
    g.add_argument("--compte", nargs=2, metavar=("CORPUS", "PREDICTIONS"))
    ap.add_argument("--seed", type=int, default=42)
    args = ap.parse_args()
    if args.compte:
        compter(*args.compte)
        return 0
    with open(args.out, "w", encoding="utf-8", newline="\n") as f:
        for d in generer(args.seed):
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
