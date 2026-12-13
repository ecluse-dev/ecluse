#!/usr/bin/env python3
"""Mesure P2-595 : un prénom absent des listes d'Écluse, suivi d'un nom, part-il
en clair ?

Pourquoi. La sonde de #975 a vu « Anouar Blanchard » rester en clair : le
prénom n'est pas dans la liste écrite à la main (`frenchFirstNames`), donc la
règle prénom + nom ne s'arme pas. Cette mesure dit (1) quelle part des prénoms
du fichier INSEE du dépôt cette liste ne connaît pas, (2) combien de
« Prénom inconnu + Nom » `Ecluse.redact` laisse en clair, par forme de phrase
et par tranche d'effectif du prénom. Elle ne corrige rien (type `mesure`).

Source des prénoms : `packages/ecluse_reference/assets/first_names_effectifs.tsv.gz`
(INSEE, naissances 1900-2025, prénoms normalisés sans accent, avec effectif
cumulé). La fiche parle d'une liste « dans bench/ » : il n'y en a pas, la liste
versionnée est dans `ecluse_reference`. Le fichier `first_names.txt.gz` (liste
sans effectifs, bien plus longue) est compté à part. Les prénoms sont des
statistiques publiques, pas des personnes ; les noms de famille associés sont
une liste fixe fabriquée. Aucun texte ne vise une personne réelle.

« Connu d'Écluse » = présent dans `frenchFirstNames` (liste de
`french_first_names.dart`, lue ici par expression régulière : le fichier de
`lib/` n'est jamais modifié). L'option `prenomsInsee` (active par défaut depuis P2-615 ; « sans
option » est ici `PrenomsInsee.desactive`) est mesurée à côté, sur les mêmes textes.

Formes (20 textes au moins par forme et par tranche) :
  - `meme_ligne` : le couple est au milieu d'une ligne, après un mot neutre ;
  - `debut_phrase` : le couple ouvre une phrase (après un point) ;
  - `apres_virgule` : le couple suit une virgule.
Aucune civilité, aucun libellé (« patient », « Mme »…) devant : c'est la
mesure du prénom seul. Un témoin « prénom connu » (mêmes phrases, prénom de
`frenchFirstNames`) dit si la fuite tient au prénom.

Résultat par texte : « masque » (tous les mots du couple couverts), « partiel »
(certains), « clair » (aucun). Le taux de fuite = partiel + clair, avec un
intervalle de Wilson à 95 %.

Chemin mesuré : `Ecluse.redact` (`bench/run_spans_prenoms.dart`), ce que reçoit
le LLM, pas le moteur seul.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_prenom_inconnu_devant_nom.sh [graine]
"""

import argparse
import gzip
import json
import random
import re
import sys
from collections import defaultdict
from pathlib import Path

import mesure_surmasquage_temoins as m

RACINE = Path(__file__).resolve().parent.parent
ASSETS = RACINE / "packages" / "ecluse_reference" / "assets"
FICHIER_LISTE = (RACINE / "packages" / "ecluse_redact" / "lib" / "src"
                 / "heuristics" / "french_first_names.dart")

NOMS = ["Benali", "Ferrandou", "Durand", "Lefèvre", "Bernard", "Mansouri",
        "Girard", "Petit", "Moreau", "Haddad", "Roux", "Blanchard", "Garnier",
        "Perrin", "Chauvin", "Boukhari", "Lambert", "Fontaine", "Rey",
        "Marchand", "Colin", "Vidal", "Masson", "Brunet", "Daval"]
FORMES = ("meme_ligne", "debut_phrase", "apres_virgule")
# Tranches d'effectif cumulé (naissances 1900-2025), bornes [bas, haut[.
TRANCHES = (("20-99", 20, 100), ("100-999", 100, 1000),
            ("1000-9999", 1000, 10000), ("10000+", 10000, 10 ** 9))
N_PAR_CELLULE = 20


def charge_connus():
    """Prénoms de `frenchFirstNames`, normalisés comme le fichier INSEE
    (capitales, sans accent). Lecture du texte source, sans l'exécuter."""
    src = FICHIER_LISTE.read_text(encoding="utf-8")
    debut = src.index("const Set<String> frenchFirstNames")
    fin = src.index("};", debut)
    return {m.sans_accents(x) for x in re.findall(r"'([^']+)'", src[debut:fin])}


def charge_effectifs():
    eff = {}
    with gzip.open(ASSETS / "first_names_effectifs.tsv.gz", "rt",
                   encoding="utf-8") as f:
        for ligne in f:
            if ligne.startswith("#") or not ligne.strip():
                continue
            nom, n = ligne.rstrip("\n").split("\t")
            eff[nom] = int(n)
    return eff


def charge_liste_longue():
    with gzip.open(ASSETS / "first_names.txt.gz", "rt", encoding="utf-8") as f:
        return {l.strip() for l in f if l.strip() and not l.startswith("#")}


def simple(p):
    """Un seul mot, lettres seulement (pas d'espace, de tiret, d'apostrophe)."""
    return p.isalpha() and len(p) >= 3


def titre(p):
    return p[0] + p[1:].lower()


def inventaire():
    connus = charge_connus()
    eff = charge_effectifs()
    longue = charge_liste_longue()
    out = []
    out.append("### Prénoms du fichier INSEE du dépôt non connus de "
               "`frenchFirstNames`\n")
    out.append("Liste de `frenchFirstNames` : %d prénoms (normalisés). "
               "Fichier avec effectifs : %d prénoms, dont %d d'un seul mot "
               "(lettres seules, 3 lettres ou plus). Fichier sans effectifs : "
               "%d prénoms.\n" % (len(connus), len(eff),
                                  sum(1 for p in eff if simple(p)),
                                  len(longue)))
    out.append("| Tranche d'effectif | Prénoms (un mot) | Inconnus d'Écluse | "
               "Part inconnue | Naissances couvertes | Part inconnue des "
               "naissances |")
    out.append("|---|---|---|---|---|---|")
    simples = {p: n for p, n in eff.items() if simple(p)}
    tr = (("tous", 0, 10 ** 9), ("1-19", 1, 20)) + TRANCHES
    for nom, lo, hi in tr:
        ps = [p for p, n in simples.items() if lo <= n < hi]
        inc = [p for p in ps if p not in connus]
        nais = sum(simples[p] for p in ps)
        nais_inc = sum(simples[p] for p in inc)
        out.append("| %s | %d | %d | %.1f %% | %d | %.1f %% |" % (
            nom, len(ps), len(inc),
            100 * len(inc) / len(ps) if ps else 0.0, nais,
            100 * nais_inc / nais if nais else 0.0))
    inclus = sum(1 for p in connus if p in simples)
    out.append("\nPrénoms de `frenchFirstNames` présents dans le fichier avec "
               "effectifs : %d sur %d." % (inclus, len(connus)))
    liste_longue_simple = [p for p in longue if simple(p)]
    inc_l = [p for p in liste_longue_simple if p not in connus]
    out.append("Fichier sans effectifs (un mot) : %d prénoms, %d inconnus "
               "d'Écluse (%.1f %%) ; non pondéré, il contient des formes "
               "rarissimes." % (len(liste_longue_simple), len(inc_l),
                                100 * len(inc_l) / len(liste_longue_simple)))
    return "\n".join(out)


def temoins(seed):
    rng = random.Random(seed)
    connus = charge_connus()
    eff = charge_effectifs()
    simples = {p: n for p, n in eff.items() if simple(p)}
    inconnus = sorted(p for p in simples if p not in connus)
    pool_connus = sorted(p for p in connus if simple(p))
    sortie = []

    def texte_de(forme, couple):
        if forme == "meme_ligne":
            debut = "Le colis attendait "
            suite = " au guichet lundi."
        elif forme == "debut_phrase":
            debut = "Un colis est arrivé. "
            suite = " a demandé un rendez-vous mardi."
        else:
            debut = "Lundi, "
            suite = " est arrivé au guichet."
        return debut + couple + suite, len(debut), len(debut) + len(couple)

    def ajoute(groupe, tranche, forme, prenom):
        nom = rng.choice([n for n in NOMS if n.upper() != prenom.upper()])
        couple = "%s %s" % (titre(prenom), nom)
        texte, d, f = texte_de(forme, couple)
        sortie.append({"id": "t-%05d" % len(sortie), "groupe": groupe,
                       "tranche": tranche, "forme": forme, "text": texte,
                       "vise": [d, f]})

    for nom_tr, lo, hi in TRANCHES:
        candidats = [p for p in inconnus if lo <= simples[p] < hi]
        for forme in FORMES:
            tirage = (rng.sample(candidats, N_PAR_CELLULE)
                      if len(candidats) >= N_PAR_CELLULE
                      else [rng.choice(candidats) for _ in range(N_PAR_CELLULE)])
            for p in tirage:
                ajoute("inconnu", nom_tr, forme, p)
    for forme in FORMES:
        for p in rng.sample(pool_connus, N_PAR_CELLULE):
            ajoute("connu", "temoin", forme, p)
    return sortie


def etat(t, spans, chemin):
    sp = [(e[1], e[2]) for e in spans[t["id"]][chemin]]
    d, f = t["vise"]
    mots = [w for w in m.mots_du_texte(t["text"]) if w[0] >= d and w[1] <= f]
    couverts = [m.recouvre(w, sp) for w in mots]
    if mots and all(couverts):
        return "masque"
    return "partiel" if any(couverts) else "clair"


def agrege(corpus, spans, chemin):
    agg = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        e = etat(t, spans, chemin)
        for cle in ((t["groupe"], t["tranche"], t["forme"]),
                    (t["groupe"], t["tranche"], "toutes"),
                    (t["groupe"], "toutes", t["forme"]),
                    (t["groupe"], "toutes", "toutes")):
            a = agg[cle]
            a["n"] += 1
            a[e] += 1
    return agg


def cellule(a):
    fuite = a["clair"] + a["partiel"]
    lo, hi = m.wilson(fuite, a["n"])
    return "%d/%d = %.1f %% (%.1f à %.1f) ; dont tout en clair %d" % (
        fuite, a["n"], 100 * fuite / a["n"] if a["n"] else 0.0, lo, hi,
        a["clair"])


def tableau(corpus, spans, chemin):
    agg = agrege(corpus, spans, chemin)
    out = ["| Groupe | Tranche d'effectif | Forme | Fuite (au moins un mot en "
           "clair) (Wilson 95 %) |", "|---|---|---|---|"]
    for cle in sorted(agg):
        out.append("| %s | %s | %s | %s |" % (*cle, cellule(agg[cle])))
    return "\n".join(out)


def cmd_inventaire(args):
    print(inventaire())
    return 0


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print("%d témoins écrits dans %s (graine %d)" % (
        len(corpus), args.out, args.seed), file=sys.stderr)
    return 0


def cmd_score(args):
    corpus = [json.loads(x) for x in open(args.corpus, encoding="utf-8")
              if x.strip()]
    spans = m.charge_spans(args.spans)
    if [t for t in corpus if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    n = defaultdict(int)
    for t in corpus:
        n[(t["groupe"], t["tranche"], t["forme"])] += 1
    print("Effectif minimal par cellule : %d témoins (%d au total)\n"
          % (min(n.values()), len(corpus)))
    print("### Chemin `Ecluse.redact` option désactivée (avant P2-615) : fuite de « Prénom + "
          "Nom » sans civilité\n")
    print(tableau(corpus, spans, "defaut"))
    print("\n### Chemin `Ecluse.redact` avec l'option `prenomsInsee` "
          "(défaut depuis P2-615), mêmes textes\n")
    print(tableau(corpus, spans, "prenoms_insee"))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    sp.add_parser("inventaire")
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    a = ap.parse_args()
    return {"inventaire": cmd_inventaire, "generer": cmd_generer,
            "score": cmd_score}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
