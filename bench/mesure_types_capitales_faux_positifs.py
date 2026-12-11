#!/usr/bin/env python3
"""Mesure P2-542 : types d'établissement en CAPITALES suivis d'un mot
(« CENTRE VILLE », « HÔPITAL GÉNÉRAL », « LYCÉE PROFESSIONNEL »), faux
positifs par type, avec et sans une extension de la règle de P2-537.

Pourquoi. P2-537 (#908) masque « RÉSIDENCE CHEZ NOUS » et, derrière quatre
types en capitales (maison de retraite, résidence, foyer, clinique), tout
nom qui n'est pas un mot générique. La question posée par la réserve de la
décision 108 : étendre la liste à d'autres types (centre, hôpital, lycée,
école, collège, institut, crèche) masquerait des noms aujourd'hui lisibles,
mais combien de phrases sans aucun nom d'établissement seraient masquées à
tort (« CENTRE VILLE », « ÉCOLE PRIMAIRE ») ? Ce script chiffre les deux,
par type, pour que le mainteneur tranche sur des taux.

Deux familles de témoins par type, au moins 20 chacune, tous fabriqués :
- **sans nom** : le type suivi d'un mot ou groupe d'usage (« CENTRE VILLE »,
  « ÉCOLE PRIMAIRE ») : rien à masquer, tout masque est un faux positif ;
- **avec nom** : le type suivi d'un nom d'établissement ordinaire (« LYCÉE
  VICTOR HUGO », « HÔPITAL SAINT JOSEPH ») : le nom doit être masqué en
  entier. Ce sont des noms d'établissement, pas de personnes.

« Sans l'extension » = `main`. « Avec l'extension » = `main` + le correctif
jetable `bench/etablissement_types_capitales_extension.patch`, appliqué dans
un arbre de travail séparé : aucun fichier de `lib/` du dépôt n'est modifié.

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »), ce que reçoit le LLM.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_types_capitales_faux_positifs.sh [graine]
"""

import argparse
import json
import random
import sys
from collections import defaultdict

import mesure_surmasquage_temoins as m

# Types déjà couverts par P2-537 (sans extension) puis types de l'extension.
TYPES_BASE = ["MAISON DE RETRAITE", "RÉSIDENCE", "FOYER", "CLINIQUE"]
TYPES_EXTENSION = ["CENTRE", "HÔPITAL", "LYCÉE", "ÉCOLE", "COLLÈGE",
                   "INSTITUT", "CRÈCHE"]

# Mots d'usage qui suivent le type quand il n'y a aucun nom (≥ 10 par type).
SANS_NOM = {
    "MAISON DE RETRAITE": ["PUBLIQUE", "PRIVÉE", "MÉDICALISÉE", "MUNICIPALE",
                           "ASSOCIATIVE", "RURALE", "AGRÉÉE", "ANCIENNE",
                           "CONVENTIONNÉE", "SPÉCIALISÉE"],
    "RÉSIDENCE": ["PRINCIPALE", "SECONDAIRE", "ÉTUDIANTE", "SENIORS",
                  "SERVICES", "TOURISTIQUE", "HÔTELIÈRE", "UNIVERSITAIRE",
                  "COLLECTIVE", "FERMÉE"],
    "FOYER": ["FISCAL", "FAMILIAL", "PRINCIPAL", "MÉDICALISÉ", "D'ACCUEIL",
              "RURAL", "COLLECTIF", "ÉTUDIANT", "COMMUN", "OUVRIER"],
    "CLINIQUE": ["VÉTÉRINAIRE", "PRIVÉE", "DENTAIRE", "MÉDICALE", "MOBILE",
                 "SPÉCIALISÉE", "LÉGALE", "OPHTALMOLOGIQUE", "ESTHÉTIQUE",
                 "AMBULATOIRE"],
    "CENTRE": ["VILLE", "COMMERCIAL", "DE LOISIRS", "ÉQUESTRE", "DE TRI",
               "HISTORIQUE", "SPORTIF", "DE FORMATION", "TECHNIQUE",
               "D'APPELS", "NORD", "AÉRÉ"],
    "HÔPITAL": ["GÉNÉRAL", "DE JOUR", "MILITAIRE", "PUBLIC", "PRIVÉ",
                "UNIVERSITAIRE", "DE CAMPAGNE", "PSYCHIATRIQUE",
                "DE PROXIMITÉ", "FERMÉ"],
    "LYCÉE": ["PROFESSIONNEL", "TECHNIQUE", "AGRICOLE", "PRIVÉ", "PUBLIC",
              "HÔTELIER", "MILITAIRE", "GÉNÉRAL", "MARITIME", "FERMÉ"],
    "ÉCOLE": ["PRIMAIRE", "MATERNELLE", "PRIVÉE", "PUBLIQUE", "ÉLÉMENTAIRE",
              "DE MUSIQUE", "DE DANSE", "DE CONDUITE", "NORMALE", "FERMÉE"],
    "COLLÈGE": ["PUBLIC", "PRIVÉ", "ÉLECTORAL", "PROFESSIONNEL", "RURAL",
                "URBAIN", "UNIQUE", "DES INGÉNIEURS", "TECHNIQUE", "FERMÉ"],
    "INSTITUT": ["FRANÇAIS", "NATIONAL", "DE BEAUTÉ", "DE FORMATION",
                 "DE SONDAGE", "PRIVÉ", "TECHNIQUE", "CULTUREL", "MÉDICAL",
                 "FERMÉ"],
    "CRÈCHE": ["FAMILIALE", "MUNICIPALE", "D'ENTREPRISE", "PRIVÉE",
               "PARENTALE", "COLLECTIVE", "ASSOCIATIVE", "FERMÉE",
               "PUBLIQUE", "ANCIENNE"],
}
# Noms d'établissement ordinaires (aucune personne vivante visée).
NOMS = ["SAINT JOSEPH", "LES TILLEULS", "VICTOR HUGO", "JEAN MOULIN",
        "LES MIMOSAS", "DU PARC", "BEAU SOLEIL", "LA SOURCE", "DES LILAS",
        "ARC EN CIEL", "LES ORMES", "PAUL BERT"]
CADRES = ["{X}", "Voir {X} jeudi."]


def temoins(seed):
    rng = random.Random(seed)
    sortie = []
    for typ in TYPES_BASE + TYPES_EXTENSION:
        for famille, mots in (("sans_nom", SANS_NOM[typ]),
                              ("avec_nom", rng.sample(NOMS, 10))):
            for mot in mots:
                for cadre in CADRES:
                    x = f"{typ} {mot}"
                    sortie.append({
                        "id": f"{famille}-{len(sortie):04d}",
                        "type": typ, "famille": famille, "mot": mot,
                        "extension": typ in TYPES_EXTENSION,
                        "text": cadre.format(X=x)})
    return sortie


def evalue(t, spans):
    """(masque_quelque_chose, mot_masque_en_entier) pour un témoin. Le « mot »
    est la partie qui suit le type (mot d'usage ou nom)."""
    sp = [(e[1], e[2]) for e in spans]
    i = t["text"].index(t["mot"])
    mots = [w for w in m.mots_du_texte(t["text"])
            if i <= w[0] and w[1] <= i + len(t["mot"])]
    couverts = [m.recouvre(w, sp) for w in mots]
    return bool(sp), all(couverts) if couverts else False, any(couverts)


def agrege(corpus, spans):
    agg = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        masque, entier, partiel = evalue(t, spans[t["id"]]["defaut"])
        for cle in ((t["type"], t["famille"]), ("tous", t["famille"])):
            a = agg[cle]
            a["n"] += 1
            a["touche"] += 1 if masque else 0
            a["mot_entier"] += 1 if entier else 0
            a["mot_partiel"] += 1 if partiel and not entier else 0
    return agg


def tableau(corpus, sans, avec):
    a0, a1 = agrege(corpus, sans), agrege(corpus, avec)
    out = ["| Type | extension | faux positifs sans nom, main (IC95) | "
           "faux positifs sans nom, avec extension (IC95) | "
           "nom masqué en entier, main | nom masqué en entier, avec "
           "extension | nom partiel, main → avec |",
           "|---|---|---|---|---|---|---|"]
    ordre = []
    for t in corpus:
        if t["type"] not in ordre:
            ordre.append(t["type"])
    for typ in ordre + ["tous"]:
        cells = []
        for a in (a0, a1):
            s = a[(typ, "sans_nom")]
            lo, hi = m.wilson(s["touche"], s["n"])
            cells.append(f"{s['touche']}/{s['n']} = "
                         f"{100 * s['touche'] / s['n']:.1f} % "
                         f"({lo:.1f} à {hi:.1f})")
        noms = []
        for a in (a0, a1):
            s = a[(typ, "avec_nom")]
            noms.append(f"{s['mot_entier']}/{s['n']} = "
                        f"{100 * s['mot_entier'] / s['n']:.1f} %")
        p0, p1 = a0[(typ, "avec_nom")], a1[(typ, "avec_nom")]
        ext = "oui" if typ in TYPES_EXTENSION else ("—" if typ == "tous" else "non (déjà P2-537)")
        out.append(f"| {typ if typ != 'tous' else '**tous**'} | {ext} | "
                   f"{cells[0]} | {cells[1]} | {noms[0]} | {noms[1]} | "
                   f"{p0['mot_partiel']} → {p1['mot_partiel']} |")
    return "\n".join(out)


def faux_positifs_listes(corpus, spans):
    """Mots d'usage masqués à tort, par type (mots des listes ci-dessus)."""
    res = defaultdict(set)
    for t in corpus:
        if t["famille"] == "sans_nom" and spans[t["id"]]["defaut"]:
            res[t["type"]].add(t["mot"])
    return res


def types_poses(corpus, spans, famille):
    """Types d'entité posés sur les témoins d'une famille, par type
    d'établissement (comptes de témoins, jamais de texte)."""
    res = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        if t["famille"] != famille:
            continue
        for ty in {e[0] for e in spans[t["id"]]["defaut"]}:
            res[t["type"]][ty] += 1
    return res


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print(f"{len(corpus)} témoins écrits dans {args.out} (graine {args.seed})")


def cmd_score(args):
    corpus = [json.loads(x) for x in open(args.corpus, encoding="utf-8")
              if x.strip()]
    sans, avec = m.charge_spans(args.sans), m.charge_spans(args.avec)
    if [t for t in corpus if t["id"] not in sans or t["id"] not in avec]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    print("### Chemin `Ecluse.redact` sans option\n")
    print(tableau(corpus, sans, avec))
    print("\n### Types d'entité posés sur les témoins sans nom "
          "(témoins touchés par type d'entité, main → avec extension)\n")
    d0, d1 = (types_poses(corpus, sans, "sans_nom"),
              types_poses(corpus, avec, "sans_nom"))
    for typ in TYPES_BASE + TYPES_EXTENSION:
        f = lambda d: ", ".join(f"{k} {v}" for k, v in sorted(d[typ].items())) or "—"
        print(f"- {typ} : {f(d0)} → {f(d1)}")
    print("\n### Mots d'usage masqués à tort, avec l'extension "
          "(types de l'extension)\n")
    fp = faux_positifs_listes(corpus, avec)
    for typ in TYPES_EXTENSION:
        mots = sorted(fp.get(typ, []))
        print(f"- {typ} : {', '.join(mots) if mots else '—'}")
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = p.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("sans")
    s.add_argument("avec")
    a = p.parse_args()
    return {"generer": cmd_generer, "score": cmd_score}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
