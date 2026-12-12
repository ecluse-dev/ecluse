#!/usr/bin/env python3
"""Mesure P2-576 : type d'établissement + mot en minuscules (« au centre
jeudi », « à l'hôpital ferme ») masqué à tort sur `main`, par type et par
famille de mots.

Pourquoi. #945 a noté (LIMITES.md, partie F) qu'un faux positif plus ancien
subsiste sur `main` : « au centre jeudi » et « à l'hôpital ferme » sont
masqués, sans qu'aucun nom d'établissement n'y figure. La sonde de #945 n'en
donnait que deux exemples. Ce script donne le taux de faux positif pour les
sept types de P2-542 (centre, hôpital, lycée, école, collège, institut,
crèche) et trois familles de mots en minuscules (jours, mois et moments ;
verbes conjugués ; adverbes), plus un témoin sans type d'établissement pour
dire si le masque tient au type.

Témoins : tous fabriqués, 20 mots par famille et par type, tirés d'une liste
plus longue avec la graine explicite, dans deux cadres (« au centre jeudi » ;
« Voir au centre jeudi. »). Aucun nom d'établissement, aucune personne : tout
masque est un faux positif. Aucune correction.

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »), ce que reçoit le LLM.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_type_mot_minuscule.sh [graine]
"""

import argparse
import json
import random
import sys
from collections import defaultdict

import mesure_surmasquage_temoins as m

# Type d'établissement (minuscules) -> préposition + article (« au centre »).
TYPES = {
    "centre": "au", "hôpital": "à l'", "lycée": "au", "école": "à l'",
    "collège": "au", "institut": "à l'", "crèche": "à la",
}
# Témoin : mêmes cadres, noms communs qui ne sont pas des établissements.
TEMOINS_SANS_TYPE = {"bureau": "au", "magasin": "au", "jardin": "au",
                     "garage": "au", "salon": "au", "atelier": "à l'",
                     "village": "au"}
N_PAR_FAMILLE = 20

JOURS_MOIS = ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi",
              "dimanche", "janvier", "février", "mars", "avril", "mai",
              "juin", "juillet", "août", "septembre", "octobre", "novembre",
              "décembre", "matin", "soir", "midi", "minuit"]
VERBES = ["ferme", "ouvre", "reste", "accueille", "propose", "fonctionne",
          "attend", "informe", "dépend", "organise", "demande", "convient",
          "commence", "termine", "recommande", "oriente", "contacte",
          "devient", "reçoit", "change", "appelle", "répond", "suit",
          "reprend", "manque"]
ADVERBES = ["hier", "demain", "aujourd'hui", "ensemble", "souvent",
            "parfois", "toujours", "jamais", "déjà", "bientôt", "ensuite",
            "aussi", "enfin", "seul", "tard", "tôt", "ici", "partout",
            "maintenant", "encore", "puis", "alors", "ailleurs", "dehors",
            "dedans"]
# Famille hors fiche, ajoutée pour savoir si le masque tient au genre du mot
# (jour, verbe, adverbe) ou à n'importe quel mot en minuscules.
NOMS = ["voisin", "chemin", "bruit", "dossier", "papier", "chien", "cheval",
        "pain", "livre", "arbre", "jardin", "mur", "toit", "plan", "cahier",
        "stylo", "tableau", "panneau", "trottoir", "fauteuil", "tiroir",
        "escalier", "couloir", "carnet", "pont"]
FAMILLES = {"jours": JOURS_MOIS, "verbes": VERBES, "adverbes": ADVERBES,
            "noms communs": NOMS}
CADRES = ["{X}", "Voir {X}."]


def phrase_type(prep, typ):
    return prep + typ if prep.endswith("'") else prep + " " + typ


def temoins(seed):
    rng = random.Random(seed)
    sortie = []
    for groupe, types in (("type", TYPES), ("sans_type", TEMOINS_SANS_TYPE)):
        for typ, prep in types.items():
            for famille, liste in FAMILLES.items():
                for mot in rng.sample(liste, N_PAR_FAMILLE):
                    for k, cadre in enumerate(CADRES):
                        x = phrase_type(prep, typ) + " " + mot
                        sortie.append({
                            "id": "t-%05d" % len(sortie), "groupe": groupe,
                            "type": typ, "famille": famille, "mot": mot,
                            "cadre": "seul" if k == 0 else "après Voir",
                            "text": cadre.format(X=x)})
    return sortie


def masque(spans):
    return bool(spans)


def agrege(corpus, spans, groupe):
    agg = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        if t["groupe"] != groupe:
            continue
        touche = masque(spans[t["id"]]["defaut"])
        for cle in ((t["type"], t["famille"]), (t["type"], "toutes"),
                    ("tous", t["famille"]), ("tous", "toutes")):
            a = agg[cle]
            a["n"] += 1
            a["touche"] += 1 if touche else 0
    return agg


def cellule(a):
    lo, hi = m.wilson(a["touche"], a["n"])
    return "%d/%d = %.1f %% (%.1f à %.1f)" % (
        a["touche"], a["n"], 100 * a["touche"] / a["n"] if a["n"] else 0.0,
        lo, hi)


def tableau(corpus, spans, groupe, types):
    agg = agrege(corpus, spans, groupe)
    fams = list(FAMILLES)
    out = ["| Type | " + " | ".join(fams) + " | toutes familles |",
           "|---|" + "---|" * (len(fams) + 1)]
    for typ in list(types) + ["tous"]:
        cells = [cellule(agg[(typ, f)]) for f in fams + ["toutes"]]
        out.append("| %s | %s |" % (
            typ if typ != "tous" else "**tous**", " | ".join(cells)))
    return "\n".join(out)


def mots_epargnes(corpus, spans):
    """Mots (de nos listes) qui n'ont PAS été masqués derrière un type que
    `main` masque d'ordinaire (au moins un témoin masqué avec ce type) :
    {(type, famille): {mots}}. Dit si une exception tient à un mot précis."""
    touches = {t["type"] for t in corpus
               if t["groupe"] == "type" and masque(spans[t["id"]]["defaut"])}
    res = defaultdict(set)
    for t in corpus:
        if (t["groupe"] == "type" and t["type"] in touches
                and not masque(spans[t["id"]]["defaut"])):
            res[(t["type"], t["famille"])].add(t["mot"])
    return res


def types_poses(corpus, spans):
    res = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        if t["groupe"] != "type":
            continue
        for ty in {e[0] for e in spans[t["id"]]["defaut"]}:
            res[t["famille"]][ty] += 1
    return res


def couverture(corpus, spans):
    """Ce que le masque recouvre sur les témoins avec type touchés : le type
    et le mot, le mot seul, le type seul ou autre chose. Clé : (type,
    recouvrement)."""
    res = defaultdict(int)
    for t in corpus:
        sp = [(e[1], e[2]) for e in spans[t["id"]]["defaut"]]
        if t["groupe"] != "type" or not sp:
            continue
        mots = m.mots_du_texte(t["text"])
        i = t["text"].index(t["mot"])
        w_mot = [w for w in mots if w[0] >= i and w[1] <= i + len(t["mot"])]
        j = t["text"].index(t["type"])
        w_typ = [w for w in mots if w[0] >= j and w[1] <= j + len(t["type"])]
        mot_c = bool(w_mot) and all(m.recouvre(w, sp) for w in w_mot)
        typ_c = bool(w_typ) and all(m.recouvre(w, sp) for w in w_typ)
        res[(t["type"], "type et mot" if mot_c and typ_c else
             "mot seul" if mot_c else
             "type seul" if typ_c else "autre")] += 1
    return res


def par_cadre(corpus, spans):
    agg = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        if t["groupe"] != "type":
            continue
        a = agg[(t["type"], t["cadre"])]
        a["n"] += 1
        a["touche"] += 1 if masque(spans[t["id"]]["defaut"]) else 0
    return agg


def effectifs(corpus):
    n = defaultdict(int)
    for t in corpus:
        n[(t["groupe"], t["type"], t["famille"])] += 1
    return n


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
    print("Effectif minimal par (groupe, type, famille) : %d témoins\n"
          % min(n.values()))
    print("### Chemin `Ecluse.redact` sans option, `main` : faux positifs "
          "avec un type d'établissement\n")
    print(tableau(corpus, spans, "type", TYPES))
    print("\n### Témoin sans type d'établissement (mêmes mots, mêmes "
          "cadres)\n")
    print(tableau(corpus, spans, "sans_type", TEMOINS_SANS_TYPE))
    print("\n### Types d'entité posés sur les témoins avec type "
          "(témoins touchés)\n")
    d = types_poses(corpus, spans)
    for fam in FAMILLES:
        print("- %s : %s" % (fam, ", ".join(
            "%s %d" % kv for kv in sorted(d[fam].items())) or "—"))
    print("\n### Ce que le masque recouvre, témoins avec type touchés\n")
    for (typ, c), v in sorted(couverture(corpus, spans).items()):
        print("- %s, %s : %d" % (typ, c, v))
    print("\n### Par cadre, témoins avec type\n")
    ag = par_cadre(corpus, spans)
    for typ in TYPES:
        print("- %s : %s ; %s" % (typ, *(
            "%s %d/%d" % (c, ag[(typ, c)]["touche"], ag[(typ, c)]["n"])
            for c in ("seul", "après Voir"))))
    print("\n### Mots épargnés derrière un type que `main` masque "
          "d'ordinaire\n")
    ep = mots_epargnes(corpus, spans)
    for (typ, fam), mots in sorted(ep.items()):
        print("- %s, %s : %s" % (typ, fam, ", ".join(sorted(mots))))
    if not ep:
        print("- aucun")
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
