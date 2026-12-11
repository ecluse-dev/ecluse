#!/usr/bin/env python3
"""Mesure P2-539 : taux de mots masqués sans donnée personnelle pour les trois
familles de sur-masquage accepté de LIMITES.md, B5 à B7, sur `main`.

Pourquoi. Le tableau de LIMITES.md B1 à B4 est rejoué par P2-533
(`mesure_surmasquage_temoins.py`). B5 (voie en minuscules devant un type
d'établissement), B6 (type d'établissement en toutes lettres, sans sigle) et
B7 (option « date + âge ») renvoyaient à des sondes de PR non versionnées. Ce
script produit un seul tableau, graine explicite, sur l'arbre où il est lancé.

Aucune correction : un taux n'est pas un défaut à corriger, c'est le coût
accepté au titre du principe 0.

Chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM), sans option puis avec
`dateDeReference` = 31/12/2026 (`bench/run_spans_date_ref.dart`). Ni le moteur
seul, ni `run_ecluse.dart`.

Données : textes entièrement fabriqués, aucun nom de personne, téléphone,
identifiant ni date de naissance. Les noms d'établissement des témoins B5
(« Pasteur », « Victor Hugo »…) sont des noms d'établissement : ils sont
exclus du compte des mots (champ `neutres`), le tableau ne mesure que le
sur-masquage des autres mots. Les dates de B7 sont des dates de document.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_surmasquage_b5_b7.sh [graine]
"""

import argparse
import json
import random
import sys
from collections import defaultdict

import mesure_surmasquage_temoins as m
from mesure_date_age_temoins_tete import TEMOINS as TEMOINS_TETE

PR = {
    "b5_voie_type": "#885 (P2-521)",
    "b5_chapitre_voie": "#885 (P2-521)",
    "b6_type_mot_usage": "antérieur à #862 (rejeu)",
    "b6_type_jour_mois": "#862 (P2-482)",
    "b6_type_fete": "#862 (P2-482)",
}
for _fam in TEMOINS_TETE:
    PR["b7_" + _fam] = "#846 (P2-475, P2-488)"

VOIES = ["place", "cours"]
TYPES_B5 = ["lycée", "clinique", "institut", "hôpital", "école", "foyer"]
NOMS_ETAB = ["Pasteur", "Victor Hugo", "Jean Moulin", "Les Tilleuls"]
SUITES_B5 = ["pour l'atelier", "pour la sortie", "au mois de mars"]
REPERES = ["Chapitre", "Page", "Figure", "Annexe"]
TYPES_B6 = ["foyer", "résidence", "clinique", "maison", "crèche"]
MOTS_USAGE_B6 = ["dentaire", "privée", "conjugal", "logement", "universitaire",
                 "étudiante", "mutualiste", "restaurant", "occupationnel",
                 "médicale", "familial", "saisonnier"]
JOURS_MOIS_B6 = ["Lundi", "Mardi", "Samedi", "Dimanche", "Mars", "Juin",
                 "Septembre", "Décembre"]
FETES_B6 = ["Noël", "Pâques", "Mail", "Nir", "Printemps", "Été", "Automne",
            "Hiver"]


def temoins(seed):
    rng = random.Random(seed)
    sortie = []

    def ajoute(fam, texte, cible, neutres=(), date=None):
        sortie.append({"id": f"{fam}-{len(sortie):04d}", "famille": fam,
                       "text": texte, "cible": cible,
                       "neutres": list(neutres), "date": date})

    # B5 : « Il reste 1 place du lycée [Nom] pour l'atelier ».
    for voie in VOIES:
        for typ in TYPES_B5:
            nom = rng.choice(NOMS_ETAB)
            n = rng.randint(1, 9)
            suite = rng.choice(SUITES_B5)
            ajoute("b5_voie_type",
                   f"Il reste {n} {voie} du {typ} {nom} {suite}.", voie,
                   nom.split())
            ajoute("b5_voie_type",
                   f"Il reste {n} {voie} du {typ} {suite}.", voie)
    # B5 : « Chapitre 3 rue de la clinique Pasteur ».
    for rep in REPERES:
        for typ in TYPES_B5:
            nom = rng.choice(NOMS_ETAB)
            ajoute("b5_chapitre_voie",
                   f"{rep} {rng.randint(1, 9)} rue de la {typ} {nom}.", "rue",
                   nom.split())
    # B6 : type en toutes lettres suivi d'un mot d'usage, d'un jour/mois, d'une fête.
    for mot in MOTS_USAGE_B6:
        for typ in rng.sample(TYPES_B6, 2):
            ajoute("b6_type_mot_usage", f"Le {typ} {mot} ouvre à 8 h.", mot)
    for mot in JOURS_MOIS_B6:
        for typ in rng.sample(TYPES_B6, 2):
            ajoute("b6_type_jour_mois", f"Réunion au {typ} {mot} Soir.", mot)
    for mot in FETES_B6:
        for typ in rng.sample(TYPES_B6, 2):
            ajoute("b6_type_fete", f"Fête au {typ} {mot} prochain.", mot)
    # B7 : « X - 12/03/2016 - 10 ans » (familles de la sonde de #846).
    for fam, mots in TEMOINS_TETE.items():
        for mot in mots:
            ajoute("b7_" + fam, f"{mot} - 12/03/2016 - 10 ans", mot,
                   date="12/03/2016")
    return sortie


def compte(corpus, spans, cle, insee):
    agg = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        sp = [(e[1], e[2]) for e in spans[t["id"]][cle]]
        neutres = set(t["neutres"])
        mots = [w for w in m.mots_du_texte(t["text"])
                if t["text"][w[0]:w[1]] not in neutres]
        masques = [w for w in mots if m.recouvre(w, sp)]
        i = t["text"].index(t["cible"])
        cible_masquee = m.recouvre((i, i + len(t["cible"])), sp)
        j = t["text"].index(t["date"]) if t["date"] else -1
        date_masquee = j >= 0 and m.recouvre((j, j + len(t["date"])), sp)
        sous = ("insee" if m.sans_accents(t["cible"]) in insee
                else "hors_insee")
        for cle_a in ((t["famille"], ""), (t["famille"], sous)):
            a = agg[cle_a]
            a["phrases"] += 1
            a["touchees"] += 1 if masques else 0
            a["mots"] += len(mots)
            a["masques"] += len(masques)
            a["cible"] += 1
            a["cible_masquee"] += 1 if cible_masquee else 0
            a["avec_date"] += 1 if t["date"] else 0
            a["date_masquee"] += 1 if date_masquee else 0
    return agg


def dm(a):
    return (f"{a['date_masquee']}/{a['avec_date']}" if a["avec_date"]
            else "—")


def tableau(corpus, spans, cle, insee):
    agg = compte(corpus, spans, cle, insee)
    ordre = []
    for t in corpus:
        if t["famille"] not in ordre:
            ordre.append(t["famille"])
    out = ["| Famille | PR | sous-ensemble | phrases | phrases touchées | "
           "mots | mots masqués | taux de mots masqués (IC95) | "
           "mot visé masqué | date de document masquée |",
           "|---|---|---|---:|---:|---:|---:|---|---:|---:|"]
    tot = defaultdict(lambda: defaultdict(int))
    for fam in ordre:
        for s in ("", "insee", "hors_insee"):
            if (fam, s) not in agg:
                continue
            a = agg[(fam, s)]
            lo, hi = m.wilson(a["masques"], a["mots"])
            out.append(
                f"| {fam} | {PR[fam]} | {s or 'toutes'} | {a['phrases']} | "
                f"{a['touchees']} | {a['mots']} | {a['masques']} | "
                f"{100 * a['masques'] / a['mots']:.1f} % ({lo:.1f} à "
                f"{hi:.1f}) | {a['cible_masquee']}/{a['cible']} | "
                f"{dm(a)} |")
        g = fam.split("_")[0]
        for k, v in agg[(fam, "")].items():
            tot[g][k] += v
    for g in ("b5", "b6", "b7"):
        a = tot[g]
        lo, hi = m.wilson(a["masques"], a["mots"])
        out.append(
            f"| **{g.upper()} ensemble** | — | toutes | {a['phrases']} | "
            f"{a['touchees']} | {a['mots']} | {a['masques']} | "
            f"{100 * a['masques'] / a['mots']:.1f} % ({lo:.1f} à {hi:.1f}) "
            f"| {a['cible_masquee']}/{a['cible']} | {dm(a)} |")
    return "\n".join(out)


def types_poses(corpus, spans, cle):
    types = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        for e in spans[t["id"]][cle]:
            types[t["famille"]][e[0]] += 1
    return "\n".join(
        f"- {fam} : " + ", ".join(f"{k} {v}" for k, v in sorted(d.items()))
        for fam, d in types.items())


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print(f"{len(corpus)} témoins écrits dans {args.out} (graine {args.seed})")


def cmd_score(args):
    corpus = [json.loads(x) for x in open(args.corpus, encoding="utf-8")
              if x.strip()]
    spans = m.charge_spans(args.spans)
    manquants = [t["id"] for t in corpus if t["id"] not in spans]
    if manquants:
        print(f"ÉCHEC : {len(manquants)} témoins sans résultat",
              file=sys.stderr)
        return 1
    insee = m.charge_insee()
    for cle, titre in (("defaut", "sans option"),
                       ("option", "avec `dateDeReference` (31/12/2026)")):
        print(f"### Chemin `Ecluse.redact`, {titre}\n")
        print(tableau(corpus, spans, cle, insee))
        print("\nTypes d'entité posés :\n")
        print(types_poses(corpus, spans, cle))
        print()
    return 0


def cmd_matrice(args):
    """Famille × arbre (mots masqués / mots, sans option) : attribue un
    sur-masquage à la PR qui l'a introduit (parent contre fusion). Chaque
    argument est `etiquette=fichier_spans`."""
    corpus = [json.loads(x) for x in open(args.corpus, encoding="utf-8")
              if x.strip()]
    insee = m.charge_insee()
    ordre = []
    for t in corpus:
        if t["famille"] not in ordre:
            ordre.append(t["famille"])
    aggs, noms = [], []
    for arg in args.arbres:
        etiquette, chemin = arg.split("=", 1)
        aggs.append(compte(corpus, m.charge_spans(chemin), "defaut", insee))
        noms.append(etiquette)
    print("| Famille | " + " | ".join(noms) + " |")
    print("|---|" + "---:|" * len(noms))
    for fam in ordre:
        cases = []
        for agg in aggs:
            a = agg[(fam, "")]
            cases.append(f"{a['masques']}/{a['mots']} (mot visé "
                         f"{a['cible_masquee']}/{a['cible']})")
        print(f"| {fam} | " + " | ".join(cases) + " |")
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = p.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    mx = sp.add_parser("matrice")
    mx.add_argument("corpus")
    mx.add_argument("arbres", nargs="+")
    a = p.parse_args()
    return {"generer": cmd_generer, "score": cmd_score,
            "matrice": cmd_matrice}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
