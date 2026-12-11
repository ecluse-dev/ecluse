#!/usr/bin/env python3
"""Mesure P2-533 : sur-masquage accepté depuis le 10 décembre, par famille de
témoins **sans aucune donnée personnelle** (chemin `Ecluse.redact`).

Pourquoi. Plusieurs PR du 9 au 11 décembre (#824, #826, #862, #868, #885,
#894, #900, #902) ont accepté, au titre du principe 0 (en cas de doute, on
masque), que des mots sans rien de personnel soient masqués : un mot d'usage
derrière une particule en capitales, un jour ou un mois, une commune, un type
d'établissement seul, un sigle, une étiquette de formulaire, un objet daté.
Chaque PR a publié son taux dans sa description, sur ses propres grilles : ces
taux ne se comparent pas et personne ne dit ce que `main` fait aujourd'hui.
Ce script produit **un seul tableau**, sur `main` (ou tout arbre où il est
lancé), à graine explicite.

Aucune correction : cette mesure ne dit pas qu'un masquage est à retirer. Un
mot présent dans les fichiers INSEE (patronyme ou prénom) reste masqué par
principe 0 ; le tableau le sépare (`insee` / `hors_insee`) pour que le
pilote voie ce qui est un choix assumé et ce qui est un défaut ouvert.

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`), puis
avec `Dossier(regle: RegleNoms.inclusion)` pour le second tableau. Ce que
reçoit le LLM est le texte masqué de `Ecluse.redact` : ni le moteur seul
(`ecluse_core`), ni `run_ecluse.dart`.

Données : textes entièrement fabriqués, aucun nom de personne, téléphone,
identifiant ni date de naissance ; les dates des familles « objets » et
« tête de ligne » sont des dates de document ou de matériel. Les communes
sont des communes (lieux publics), jamais une adresse de personne.

Usage (racine du dépôt, après `melos bootstrap`) :
    python3 bench/mesure_surmasquage_temoins.py generer --seed 42 \\
        --out /tmp/temoins.jsonl
    dart --packages=.dart_tool/package_config.json bench/run_spans.dart \\
        /tmp/temoins.jsonl /tmp/spans.jsonl
    python3 bench/mesure_surmasquage_temoins.py score /tmp/temoins.jsonl \\
        /tmp/spans.jsonl
ou, en une commande : `bash bench/mesure_surmasquage_temoins.sh`.
"""

import argparse
import gzip
import json
import math
import random
import re
import sys
import unicodedata
from collections import defaultdict
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
ASSETS = RACINE / "packages" / "ecluse_reference" / "assets"

PARTICULES = ["DE", "DE LA", "DU", "DES", "LE", "LA", "LES"]

# Mots d'usage de formulaire et de soin, en capitales (famille « mots d'usage »).
# Tirés des grilles de la sonde de #894 ; les mots de la liste fermée de
# `_nomsCommunsDeLibelle` (absents de l'INSEE) et ceux qui y sont présents sont
# mélangés : le score les sépare ensuite avec les fichiers INSEE du dépôt.
MOTS_USAGE = [
    "DEMANDE", "PERSONNE", "MÉDECIN", "PIÈCE", "FICHIER", "RUBRIQUE",
    "DOCUMENT", "LISTE", "GROUPE", "PARENTS", "RÉFÉRENT", "BÉNÉFICIAIRE",
    "PRESTATION", "REPAS", "TUTEUR", "PRODUIT", "MOLÉCULE", "MÉDICAMENT",
    "PROTOCOLE", "ENFANTS", "PATIENT", "PÈRE", "MÈRE", "CONJOINT", "JOUR",
    "MÊME", "RIEN", "CODE", "MOIS",
]
JOURS_MOIS = [
    "LUNDI", "MARDI", "MERCREDI", "JEUDI", "VENDREDI", "SAMEDI", "DIMANCHE",
    "JANVIER", "FÉVRIER", "MARS", "AVRIL", "MAI", "JUIN", "JUILLET", "AOÛT",
    "SEPTEMBRE", "OCTOBRE", "NOVEMBRE", "DÉCEMBRE",
]
COMMUNES = [
    "ROCHELLE", "HAVRE", "MANS", "LYON", "NANTES", "VESOUL", "LURE", "BREST",
    "DIJON", "TOURS", "ROUEN", "METZ", "AMIENS", "LIMOGES", "POITIERS",
    "BESANÇON", "ANGERS", "LILLE", "RENNES", "NANCY",
]
TYPES_SEULS = [
    "FOYER", "CHU", "MAS", "FAM", "MAISON", "CRÈCHE", "POLYCLINIQUE",
    "CLINIQUE", "HÔPITAL", "RÉSIDENCE", "ESAT", "EHPAD", "SAMSAH",
]
SIGLES = [
    "ARS", "GIR", "HAS", "MSA", "SAMU", "CCAS", "CNIL", "CMU", "RSA", "DMP",
    "PCH", "AAH", "APA", "MDPH", "CPOM", "CASF", "SSIAD", "CNSA", "RGPD",
]
ETIQUETTES = [
    "PORTABLE", "DOMICILE", "CODE", "SECU", "FAX", "MOBILE", "PROFESSION",
    "ABSENCE", "SEANCE", "RELEVE", "AES", "NIR", "TÉLÉPHONE", "ADRESSE",
]

# Phrases de service sans particule en capitales : types d'établissement seuls
# (« au foyer après la sortie », P2-522), emplois génériques (« foyer fiscal »).
PHRASES_TYPE_SEUL = [
    "Retour au foyer après la sortie.",
    "Il est resté à la maison jusqu'au lundi.",
    "Le foyer fiscal est déclaré à l'adresse du bailleur.",
    "La résidence principale est vendue.",
    "La clinique vétérinaire ferme le samedi.",
    "Passage à l'hôpital le matin, retour à la clinique le soir.",
    "Le foyer d'accueil médicalisé ouvre à 8 h.",
    "Une résidence secondaire est louée en août.",
    "Sortie du foyer prévue après le repas.",
    "Le service a quitté la maison de retraite en juin.",
    "Réunion à l'hôpital puis passage au foyer.",
    "La crèche et l'école ferment le mercredi.",
    "Transfert vers la polyclinique jeudi matin.",
    "Le foyer est fermé pendant les travaux.",
    "L'établissement rouvre après les congés.",
    "La maison est chauffée au gaz.",
]
PHRASES_SIGLE = [
    "Réunion de l'ARS jeudi à 14 h.",
    "Le dossier part à la MDPH avant le 30 juin.",
    "Passage à l'EHPAD le matin, retour au CHU le soir.",
    "Le SAMSAH et le SSIAD se coordonnent chaque semaine.",
    "La HAS publie un nouveau référentiel.",
    "Le GIR est calculé à l'admission.",
    "Le CPOM est renouvelé en janvier.",
    "La CNIL a publié un guide sur le RGPD.",
    "Le SAMU a été appelé à 9 h.",
    "L'APA et la PCH sont versées par le département.",
    "Demande adressée au CCAS le mardi.",
    "Le CASF prévoit un délai de deux mois.",
    "La MSA ferme son guichet le vendredi.",
    "Le ESAT et le MAS partagent la cuisine centrale.",
    "Circulaire de la DGCS sur la CNSA.",
    "Le FAM passe à la tarification de l'ARS.",
]
PHRASES_OBJET = [
    "Bâtiment âgé de dix ans (12/03/2016)",
    "Chaudière âgée de trois ans (05/11/2023)",
    "Ascenseur âgé de quinze ans (01/06/2011)",
    "Véhicule âgé de quatre ans (20/09/2022)",
    "Photocopieur âgé de sept ans (14/02/2019)",
    "Lave-linge âgé de douze ans (30/04/2014)",
    "Toiture âgée de vingt ans (08/10/2006)",
    "Contrat âgé de deux ans (15/01/2024)",
    "Fenêtres âgées de six ans (11/07/2020)",
    "Plateforme élévatrice âgée de neuf ans (03/12/2017)",
    "Logiciel âgé de huit ans (27/05/2018)",
    "Armoire à pharmacie âgée de onze ans (09/09/2015)",
]
PHRASES_DUREE = [
    "Garantie dix ans sur la toiture.",
    "Contrat de trois ans renouvelable.",
    "Bail de six ans signé en 2020.",
    "Garantie de deux ans pièces et main-d'œuvre.",
    "Formation de quatre jours en mars.",
    "Marché public de cinq ans.",
    "Délai de quinze jours avant la décision.",
    "Autorisation valable sept ans.",
]
TETES_LIGNE = [
    "Compte rendu", "Réunion", "Synthèse", "Hospitalisation", "Facture",
    "Ordonnance", "Courrier", "Rapport", "Bilan", "Planning", "Commande",
    "Livraison", "Prescription", "Atelier", "Sortie",
]
VOIES_GENERIQUES = [
    "1 place du lycée", "3 cours de l'institut", "2 cours de la clinique",
    "5 place de l'hôpital", "4 rue de la clinique", "7 avenue de l'institut",
    "9 rue de l'hôpital", "6 place de l'école", "8 cours de la crèche",
    "2 rue du foyer",
]


def sans_accents(s):
    return "".join(
        c for c in unicodedata.normalize("NFD", s)
        if unicodedata.category(c) != "Mn"
    ).upper()


def charge_insee():
    """Patronymes et prénoms INSEE du dépôt, formes normalisées (sans accents,
    capitales, espaces simples). Même source que le test d'invariant de
    `name_detector.dart` (`_nomsCommunsDeLibelle`)."""
    mots = set()
    for nom in ("patronymes_effectifs.tsv.gz", "first_names_effectifs.tsv.gz"):
        with gzip.open(ASSETS / nom, "rt", encoding="utf-8") as f:
            for ligne in f:
                if ligne.startswith("#") or not ligne.strip():
                    continue
                mots.add(ligne.split("\t")[0].strip())
    return mots


def tire(rng, liste, n):
    """n éléments distincts de `liste`, ordre fixé par la graine (tout si la
    liste est plus courte)."""
    copie = list(liste)
    rng.shuffle(copie)
    return copie[:n]


def temoins(seed):
    rng = random.Random(seed)
    sortie = []

    def ajoute(famille, pr, texte, cible, seul_cible=False):
        sortie.append({
            "seul_cible": seul_cible,
            "id": f"{famille}-{len(sortie):04d}",
            "famille": famille,
            "pr": pr,
            "text": texte,
            "cible": cible,
        })

    # 1. mots d'usage derrière une particule, champ « Nom : ».
    for mot in MOTS_USAGE:
        for part in tire(rng, PARTICULES, 2):
            ajoute("mots_usage", "#894 (rejeu)", f"Nom : {part} {mot}", mot)
    # 2. jours et mois.
    for mot in JOURS_MOIS:
        for part in tire(rng, PARTICULES[:3], 2):
            ajoute("jours_mois", "#894 (rejeu)", f"Nom : {part} {mot}", mot)
    # 3. communes.
    for mot in COMMUNES:
        for part in tire(rng, ["DE", "DE LA", "DU", "LE", "LA"], 2):
            ajoute("communes", "#894 (rejeu)", f"Nom : {part} {mot}", mot)
    # 4. types d'établissement seuls (champ) puis phrases.
    for mot in TYPES_SEULS:
        for part in tire(rng, PARTICULES[:4], 2):
            ajoute("types_seuls_champ", "#894 (rejeu)",
                   f"Nom : {part} {mot}", mot)
    for p in PHRASES_TYPE_SEUL:
        ajoute("types_seuls_phrase", "antérieur à #824 (rejeu)", p, None)
    # 5. sigles : champ puis phrases.
    for mot in SIGLES:
        for part in tire(rng, PARTICULES[:4], 2):
            ajoute("sigles_champ", "#894 (rejeu)", f"Nom : {part} {mot}", mot)
    for p in PHRASES_SIGLE:
        ajoute("sigles_phrase", "antérieur à #824 (rejeu)", p, None)
    # 6. étiquettes de formulaire derrière une particule.
    for mot in ETIQUETTES:
        for part in tire(rng, PARTICULES[:4], 2):
            ajoute("etiquettes", "#894 (rejeu)", f"Nom : {part} {mot}", mot)
    # 7. objets datés et durées en lettres.
    for p in PHRASES_OBJET:
        ajoute("objets_ages", "#900 (rejeu)", p, None)
    for p in PHRASES_DUREE:
        ajoute("durees_lettres", "#900 (rejeu)", p, None)
    # 8. mot d'usage en tête de ligne devant une date de document : la forme
    # de #902 est « <mot> - <date> » en début de ligne, avec ou sans suite.
    jours = tire(rng, [f"{j:02d}" for j in range(1, 29)], 8)
    mois = [f"{m:02d}" for m in range(1, 13)]
    for tete in TETES_LIGNE:
        for j in tire(rng, jours, 2):
            date = f"{j}/{rng.choice(mois)}/2026"
            suite = rng.choice(["", f" - {rng.randint(2, 30)} jours"])
            ajoute("tete_ligne_date", "#902 (ouverte : +28/84 sur sa branche)",
                   f"{tete} - {date}{suite}", tete)
    # 10. mots d'usage derrière un nom fictif avec civilité (#826, #868, #901) :
    # le nom est masqué à bon droit ; seul le mot visé compte (`seul_cible`).
    civs = [("Mme", "Anne"), ("M.", "Paul"), ("Dr", "Louise"), ("Mme", "Léa")]
    groupes = [
        ("apres_nom_etiquettes", ETIQUETTES, "#868 (rejeu ; 3/14 avant)"),
        ("apres_nom_mots_usage", MOTS_USAGE, "#868 (rejeu ; 8/29 avant)"),
        ("apres_nom_sigles", SIGLES, "#868 (rejeu ; 3/19 avant)"),
        ("apres_nom_types", TYPES_SEULS, "#868 (rejeu ; 1/13 avant)"),
        ("apres_nom_jours_mois", JOURS_MOIS, "antérieur à #824 (rejeu)"),
    ]
    for fam, mots, prs in groupes:
        for mot in mots:
            civ, pre = rng.choice(civs)
            for part in tire(rng, ["DE LA", "VAN DER", "DU"], 1):
                ajoute(fam, prs, f"{civ} {pre} {part} {mot} prévu.", mot,
                       seul_cible=True)
    # 9. voies génériques vers un type d'établissement.
    for v in VOIES_GENERIQUES:
        ajoute("voies_generiques", "#885 (0 : rien à attribuer)", f"{v}.", None)
    return sortie


def wilson(k, n, z=1.96):
    if n == 0:
        return (0.0, 0.0)
    p = k / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    m = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return (max(0.0, c - m) * 100, min(1.0, c + m) * 100)


MOT = re.compile(r"[^\s]+")


def mots_du_texte(texte):
    """Mots = suites de non-blancs, ponctuation de bord retirée (positions
    conservées). Un nombre ou une date compte comme un mot."""
    sortie = []
    for m in MOT.finditer(texte):
        d, f = m.start(), m.end()
        while d < f and not texte[d].isalnum():
            d += 1
        while f > d and not texte[f - 1].isalnum():
            f -= 1
        if f > d:
            sortie.append((d, f))
    return sortie


def recouvre(mot, spans):
    return any(d < mot[1] and mot[0] < f for d, f in spans)


def charge_spans(chemin):
    spans = {}
    with open(chemin, encoding="utf-8") as f:
        for ligne in f:
            if ligne.strip():
                d = json.loads(ligne)
                spans[d["id"]] = d
    return spans


def calcule(corpus, spans, cle, insee):
    """Agrège par (famille, sous-famille INSEE) pour le chemin `cle`
    (`defaut` ou `inclusion`)."""
    agg = defaultdict(lambda: defaultdict(int))
    pr = {}
    for t in corpus:
        s = spans[t["id"]][cle]
        sp = [(e[1], e[2]) for e in s]
        mots = mots_du_texte(t["text"])
        if t.get("seul_cible"):
            # nom fictif voisin : seul le mot visé est compté, jamais le nom.
            i = t["text"].rindex(t["cible"])
            mots = [(i, i + len(t["cible"]))]
        masques = [m for m in mots if recouvre(m, sp)]
        sous = ""
        if t["cible"] is not None:
            sous = ("insee" if sans_accents(t["cible"]) in insee
                    else "hors_insee")
        cles = [(t["famille"], "")] + ([(t["famille"], sous)] if sous else [])
        for c in cles:
            a = agg[c]
            a["phrases"] += 1
            a["phrases_touchees"] += 1 if masques else 0
            a["mots"] += len(mots)
            a["mots_masques"] += len(masques)
            if t["cible"] is not None:
                i = t["text"].rindex(t["cible"])
                cm = (i, i + len(t["cible"]))
                a["cible"] += 1
                a["cible_masquee"] += 1 if recouvre(cm, sp) else 0
        pr[t["famille"]] = t["pr"]
    return agg, pr


def tableau(corpus, spans, cle, insee):
    agg, pr = calcule(corpus, spans, cle, insee)
    lignes = []
    lignes.append(
        "| Famille | PR | sous-ensemble | phrases | phrases touchées | "
        "mots | mots masqués | taux de mots masqués (IC95) | mot visé masqué |"
    )
    lignes.append("|---|---|---|---:|---:|---:|---:|---|---:|")
    ordre = []
    for t in corpus:
        if t["famille"] not in ordre:
            ordre.append(t["famille"])
    tot = defaultdict(int)
    for fam in ordre:
        subs = [""] + [s for s in ("insee", "hors_insee")
                       if (fam, s) in agg and s]
        for s in subs:
            a = agg[(fam, s)]
            lo, hi = wilson(a["mots_masques"], a["mots"])
            taux = (100 * a["mots_masques"] / a["mots"]) if a["mots"] else 0
            cible = (f"{a['cible_masquee']}/{a['cible']}"
                     if a["cible"] else "—")
            lignes.append(
                f"| {fam} | {pr[fam]} | {s or 'toutes'} | {a['phrases']} | "
                f"{a['phrases_touchees']} | {a['mots']} | {a['mots_masques']} "
                f"| {taux:.1f} % ({lo:.1f} à {hi:.1f}) | {cible} |"
            )
        a = agg[(fam, "")]
        for k in ("phrases", "phrases_touchees", "mots", "mots_masques"):
            tot[k] += a[k]
    lo, hi = wilson(tot["mots_masques"], tot["mots"])
    lignes.append(
        f"| **ensemble** | — | toutes | {tot['phrases']} | "
        f"{tot['phrases_touchees']} | {tot['mots']} | {tot['mots_masques']} | "
        f"{100 * tot['mots_masques'] / tot['mots']:.1f} % "
        f"({lo:.1f} à {hi:.1f}) | — |"
    )
    return "\n".join(lignes)


def detail(corpus, spans, cle, insee):
    """Mots visés masqués, par famille, séparés INSEE / hors INSEE, et types
    d'entité posés par famille (positions seulement : les mots viennent des
    listes fabriquées de ce script)."""
    vises = defaultdict(lambda: defaultdict(list))
    types = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        s = spans[t["id"]][cle]
        sp = [(e[1], e[2]) for e in s]
        for e in s:
            types[t["famille"]][e[0]] += 1
        if t["cible"] is None:
            continue
        i = t["text"].rindex(t["cible"])
        masque = recouvre((i, i + len(t["cible"])), sp)
        sous = ("insee" if sans_accents(t["cible"]) in insee else "hors_insee")
        vises[t["famille"]][(sous, masque)].append(t["cible"])
    lignes = ["| Famille | hors INSEE masqués | hors INSEE lisibles | "
              "types d'entité posés |", "|---|---|---|---|"]
    for fam in sorted(types.keys() | vises.keys()):
        mm = sorted(set(vises[fam][("hors_insee", True)]))
        ml = sorted(set(vises[fam][("hors_insee", False)]))
        ty = ", ".join(f"{k} {v}" for k, v in sorted(types[fam].items()))
        lignes.append(f"| {fam} | {', '.join(mm) or '—'} | "
                      f"{', '.join(ml) or '—'} | {ty or '—'} |")
    return "\n".join(lignes)


def cmd_matrice(args):
    """Matrice famille × arbre : mots masqués / mots, pour attribuer un
    sur-masquage à la PR qui l'a introduit (parent contre fusion). Chaque
    argument est `etiquette=fichier_spans`."""
    corpus = [json.loads(ligne) for ligne in
              open(args.corpus, encoding="utf-8") if ligne.strip()]
    insee = charge_insee()
    colonnes, aggs = [], []
    for arg in args.arbres:
        etiquette, chemin = arg.split("=", 1)
        spans = charge_spans(chemin)
        agg, _ = calcule(corpus, spans, "defaut", insee)
        colonnes.append(etiquette)
        aggs.append(agg)
    ordre = []
    for t in corpus:
        if t["famille"] not in ordre:
            ordre.append(t["famille"])
    print("| Famille | " + " | ".join(colonnes) + " |")
    print("|---|" + "---:|" * len(colonnes))
    for fam in ordre:
        cases = []
        for agg in aggs:
            a = agg[(fam, "")]
            cases.append(f"{a['mots_masques']}/{a['mots']}")
        print(f"| {fam} | " + " | ".join(cases) + " |")


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print(f"{len(corpus)} témoins écrits dans {args.out} (graine {args.seed})")


def cmd_score(args):
    corpus = [json.loads(ligne) for ligne in
              open(args.corpus, encoding="utf-8") if ligne.strip()]
    spans = charge_spans(args.spans)
    manquants = [t["id"] for t in corpus if t["id"] not in spans]
    if manquants:
        print(f"ÉCHEC : {len(manquants)} témoins sans résultat", file=sys.stderr)
        return 1
    insee = charge_insee()
    print("### Chemin `Ecluse.redact` sans option\n")
    print(tableau(corpus, spans, "defaut", insee))
    print("\n### Détail (sans option)\n")
    print(detail(corpus, spans, "defaut", insee))
    if all(spans[t["id"]]["defaut"] == spans[t["id"]]["inclusion"]
           for t in corpus):
        print("\nLe chemin avec `Dossier(regle: inclusion)` donne exactement "
              "les mêmes empans sur tous les témoins : second tableau omis.")
        return 0
    print("\n### Chemin `Ecluse.redact` avec `Dossier(regle: inclusion)`\n")
    print(tableau(corpus, spans, "inclusion", insee))
    return 0


def lignes_etat(corpus, spans, cle="defaut"):
    """Une ligne par famille, pour `bench/etat.sh` (P2-541) : mots masqués /
    mots et phrases touchées / phrases, sans option (`Ecluse.redact`). Des
    comptes seulement : aucune phrase n'est imprimée."""
    agg, _ = calcule(corpus, spans, cle, set())
    ordre = []
    for t in corpus:
        if t["famille"] not in ordre:
            ordre.append(t["famille"])
    sortie = []
    tot = defaultdict(int)
    for fam in ordre:
        a = agg[(fam, "")]
        taux = 100 * a["mots_masques"] / a["mots"] if a["mots"] else 0.0
        sortie.append(
            f"{fam} : mots masqués {a['mots_masques']} / {a['mots']} "
            f"({taux:.1f} %), phrases touchées {a['phrases_touchees']} / "
            f"{a['phrases']}")
        for k in ("phrases", "phrases_touchees", "mots", "mots_masques"):
            tot[k] += a[k]
    taux = 100 * tot["mots_masques"] / tot["mots"]
    sortie.append(
        f"ensemble : mots masqués {tot['mots_masques']} / {tot['mots']} "
        f"({taux:.1f} %), phrases touchées {tot['phrases_touchees']} / "
        f"{tot['phrases']}")
    return sortie


def cmd_etat(args):
    corpus = [json.loads(ligne) for ligne in
              open(args.corpus, encoding="utf-8") if ligne.strip()]
    spans = charge_spans(args.spans)
    if [t for t in corpus if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    print("\n".join(lignes_etat(corpus, spans)))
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
    e = sp.add_parser("etat")
    e.add_argument("corpus")
    e.add_argument("spans")
    m = sp.add_parser("matrice")
    m.add_argument("corpus")
    m.add_argument("arbres", nargs="+")
    a = p.parse_args()
    return {"generer": cmd_generer, "score": cmd_score,
            "matrice": cmd_matrice, "etat": cmd_etat}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
