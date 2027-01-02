#!/usr/bin/env python3
"""Carte de la précision d'Écluse (P2-341, mesure ; rien n'est corrigé).

Pour chaque couple (corpus annoté, prédictions d'`Ecluse.redact`) du tableau
de bord (`bench/etat.sh`), donne par type d'entité : précision, rappel et F1 en
appariement **strict** (même type, mêmes bornes) et **souple** (même type,
chevauchement non vide), le nombre de **masquages à tort** (prédiction qui ne
chevauche aucune annotation du même type), et l'écart de bornes : prédictions
**trop larges** (elles contiennent l'annotation et la dépassent), **trop
courtes** (elles sont contenues dans l'annotation), **décalées** (les autres
chevauchements non stricts).

Chemin mesuré : `Ecluse.redact` (fichiers écrits par `run_redact_bench.dart` et
ses variantes du tableau de bord). Les fichiers du moteur seul (`ecluse_core`,
`run_ecluse.dart`) et ceux de `ecluse_reid` ne sont **pas** lus ici : ce n'est
pas ce que reçoit le LLM. Les corpus de pathologies et de dossiers, mesurés
par d'autres lanceurs (mentions, pas entités), sont hors de cette carte.

Types non annotés : dans un corpus qui annote certains types seulement (par
exemple les identifiants), un masquage d'un autre type (téléphone, e-mail, nom…)
n'est ni juste ni faux : il est compté à part (« hors annotation ») et sort de
la précision. Dans un corpus **sans aucune annotation** (témoin), tout masquage
est à tort.

Appariement : même règle que `score.py` (chaque prédiction prend la première
annotation libre du même type qui convient) ; strict et souple sont calculés
chacun de son côté. Aucun texte de document n'est lu pour le calcul ; seul
`--exemples` lit le texte (corpus synthétiques) pour en citer des extraits.

Usage (depuis la racine du dépôt, après `bash bench/etat.sh`) :
    python3 bench/carte_precision.py            # tableaux Markdown
    python3 bench/carte_precision.py --json     # mêmes comptes en JSON
"""

import argparse
import json
import os
from collections import defaultdict

ICI = os.path.dirname(os.path.abspath(__file__))

VARIANTES = ["", "_majuscules", "_minuscules", "_phrase", "_l60", "_l90"]
ETATS = ["adversarial", "realiste", "temoin", "fauxamis"]
TRANSCRIT = ["double_triple", "en_lettres", "regional", "sans_ponctuation",
             "sans_traits_union", "zero_o"]
# (prédictions, corpus), relatifs à bench/. Seuls les fichiers d'`Ecluse.redact`.
AUTRES = [
    ("flou/pred_cinq_chiffres.jsonl", "flou/corpus_flou_cinq_chiffres.jsonl"),
    ("flou/pred_commune_neutre.jsonl", "flou/corpus_flou_commune_neutre.jsonl"),
    ("flou/pred_commune_suivie.jsonl", "flou/corpus_flou_commune_suivie.jsonl"),
    ("flou/pred_commune_suivie_majuscules.jsonl",
     "flou/corpus_flou_commune_suivie_majuscules.jsonl"),
    ("flou/pred_commune_voie.jsonl", "flou/corpus_commune_voie.jsonl"),
    ("flou/pred_courriers.jsonl", "flou/corpus_courriers.jsonl"),
    ("flou/pred_determinant.jsonl", "flou/corpus_flou_determinant.jsonl"),
    ("flou/pred_ecritures_hors_referentiel.jsonl",
     "flou/corpus_ecritures_hors_referentiel.jsonl"),
    ("flou/pred_finess_pendant.jsonl", "flou/corpus_finess_pendant.jsonl"),
    ("flou/pred_identifiant_suivi.jsonl", "flou/corpus_identifiant_suivi.jsonl"),
    ("flou/pred_libelle_fort.jsonl", "flou/corpus_libelle_fort.jsonl"),
    ("flou/pred_mots_neutres.jsonl", "flou/corpus_flou_mots_neutres.jsonl"),
    ("flou/pred_ocr.jsonl", "flou/corpus_ocr.jsonl"),
    ("flou/pred_ocr_cle_fausse.jsonl", "flou/corpus_ocr_cle_fausse.jsonl"),
    ("flou/pred_prenom_verbe.jsonl", "flou/corpus_prenom_verbe.jsonl"),
    ("flou/pred_siren.jsonl", "flou/corpus_siren.jsonl"),
    ("flou/pred_siren_v3.jsonl", "corpus.jsonl"),
    ("flou/pred_sonde_gardes.jsonl", "flou/corpus_sonde_gardes.jsonl"),
    ("flou/pred_tournures_communes_moyennes.jsonl",
     "flou/corpus_tournures_communes_moyennes.jsonl"),
    ("flou/pred_tournures_personne.jsonl",
     "flou/corpus_tournures_personne.jsonl"),
    ("flou/pred_tournures_sans_nom.jsonl",
     "flou/corpus_tournures_sans_nom.jsonl"),
    ("flou/redact_structurel_l60.jsonl", "flou/structurel_l60.jsonl"),
    ("flou/redact_structurel_l90.jsonl", "flou/structurel_l90.jsonl"),
    ("flou/pred_cedex_balayage.jsonl", "flou/corpus_cedex_balayage.jsonl"),
    ("flou/pred_cedex_balayage_majuscules.jsonl",
     "flou/corpus_cedex_balayage_majuscules.jsonl"),
    ("flou/pred_cedex_balayage_sans_majuscules.jsonl",
     "flou/corpus_cedex_balayage_sans_majuscules.jsonl"),
    ("transcrit/pred_temoin_mots_nombres.jsonl",
     "transcrit/corpus_temoin_mots_nombres.jsonl"),
    ("transcrit/pred_temoin_mots_nombres_dur.jsonl",
     "transcrit/corpus_temoin_mots_nombres_dur.jsonl"),
    ("transcrit/pred_dicte_non_valide_cle_fausse.jsonl",
     "transcrit/corpus_dicte_non_valide_cle_fausse.jsonl"),
    ("transcrit/pred_dicte_non_valide_mot_perdu.jsonl",
     "transcrit/corpus_dicte_non_valide_mot_perdu.jsonl"),
    # Témoins durcis sans position (format `e` : type, confiance, provenance) :
    # aucune annotation, tout masquage est à tort.
    ("flou/pred_faux_accords_ocr_dur.jsonl",
     "flou/corpus_faux_accords_ocr_dur.jsonl"),
    ("transcrit/pred_faux_accords_mn_dur.jsonl",
     "transcrit/corpus_faux_accords_mn_dur.jsonl"),
    ("qi/pred_redact_qi_adversarial.jsonl", "qi/corpus_qi_adversarial.jsonl"),
    ("qi/pred_redact_qi_realiste.jsonl", "qi/corpus_qi_realiste.jsonl"),
]


# Corpus dont `entities` n'est pas l'annotation complète. Le témoin SIREN note
# la position dans `siren` (`entities` est vide) : on en fait une annotation
# `siren`. Les dictées abîmées n'annotent que la première entité du document :
# leurs « à tort » sont des entités non annotées, pas des erreurs ; ils restent
# dans le tableau (étiquetés) mais sortent du classement des causes.
GOLD_DANS_CHAMP = {"flou/pred_siren": ("siren", "siren"),
                   # P2-1904 : les dates de naissance vraies du témoin durci.
                   "transcrit/pred_temoin_mots_nombres_dur":
                       ("date_vraie", "date_naissance")}
# Corpus où tout masquage d'un autre type que l'annotation est une erreur (un
# SIREN masqué comme FINESS, par exemple) : aucun type n'est « hors annotation ».
TOUT_A_TORT = {"flou/pred_siren", "transcrit/pred_temoin_mots_nombres_dur"}
PARTIELS = {
    "transcrit/pred_dicte_non_valide_cle_fausse":
        "annotation de la première entité seulement",
    "transcrit/pred_dicte_non_valide_mot_perdu":
        "annotation de la première entité seulement",
    "qi/pred_redact_qi_adversarial":
        "annotations de quasi-identifiants, pas de noms",
    "qi/pred_redact_qi_realiste":
        "annotations de quasi-identifiants, pas de noms",
}
# Re-rendus d'un même corpus (casse, largeur de colonne) : exclus de
# l'agrégat des gains pour ne pas compter six fois le même défaut.
SUFFIXES_VARIANTES = ("_majuscules", "_minuscules", "_phrase", "_l60", "_l90")


def est_variante(nom):
    return nom.endswith(SUFFIXES_VARIANTES)


SUPPLEMENTS = []  # (nom, corpus, prédictions) ajoutés par --ajoute


def liste_paires(bench=ICI):
    """[(nom, chemin corpus, chemin prédictions)] pour les fichiers présents,
    et la liste des couples attendus mais absents (jamais passée sous silence)."""
    voulus = []
    for c in ETATS:
        # `fauxamis` n'existe qu'en casse ordinaire dans le tableau de bord.
        for v in ([""] if c == "fauxamis" else VARIANTES):
            traite = ".traites" if v in ("_l60", "_l90") else ""
            voulus.append((f"flou/etat_{c}{v}.jsonl",
                           f"flou/corpus_flou_{c}{v}.jsonl{traite}"))
    for t in TRANSCRIT:
        voulus.append((f"transcrit/pred_redact_{t}.jsonl",
                       f"transcrit/corpus_transcrit_{t}.jsonl"))
    voulus += AUTRES
    presentes, absentes = [], []
    for pred, corpus in voulus:
        if os.path.exists(os.path.join(bench, pred)) and os.path.exists(
                os.path.join(bench, corpus)):
            nom = os.path.basename(pred).replace(".jsonl", "")
            presentes.append((f"{os.path.dirname(pred)}/{nom}",
                              os.path.join(bench, corpus),
                              os.path.join(bench, pred)))
        else:
            absentes.append(pred)
    presentes += [s for s in SUPPLEMENTS if os.path.exists(s[1])
                  and os.path.exists(s[2])]
    return presentes, absentes


def charge(chemin):
    docs = {}
    with open(chemin, encoding="utf-8") as f:
        for ligne in f:
            ligne = ligne.strip()
            if ligne:
                d = json.loads(ligne)
                if "entities" not in d and "e" in d:
                    # Format sans position : seul le type compte (témoins).
                    d["entities"] = [{"type": x[0], "start": 0, "end": 0}
                                     for x in d["e"]]
                docs[d["id"]] = d
    return docs


def apparie(gold, pred, strict):
    """Retourne, pour chaque prédiction, l'indice de l'annotation appariée ou
    None (même règle que `score.py` : première annotation libre du même type)."""
    pris = set()
    sortie = []
    for p in pred:
        trouve = None
        for i, g in enumerate(gold):
            if i in pris or g["type"] != p["type"]:
                continue
            if strict:
                bon = g["start"] == p["start"] and g["end"] == p["end"]
            else:
                bon = p["start"] < g["end"] and g["start"] < p["end"]
            if bon:
                trouve = i
                break
        if trouve is not None:
            pris.add(trouve)
        sortie.append(trouve)
    return sortie


def nature_bornes(p, g):
    """Un chevauchement qui n'est pas strict : large, court ou décalé."""
    if p["start"] <= g["start"] and p["end"] >= g["end"]:
        return "larges"
    if p["start"] >= g["start"] and p["end"] <= g["end"]:
        return "courts"
    return "decalees"


def compteurs():
    return defaultdict(lambda: defaultdict(int))


def score_document(gold, pred, c, erreurs=None, doc_id=None, annotes=None):
    """Ajoute à `c[type][compteur]` les comptes d'un document. `erreurs`
    reçoit (type, doc_id, start, end, sorte) pour les masquages à tort et les
    bornes fausses. `annotes` : types annotés dans le corpus entier (None : tous
    les types comptent)."""
    for g in gold:
        c[g["type"]]["gold"] += 1
    if annotes:
        for p in pred:
            if p["type"] not in annotes:
                c[p["type"]]["hors_annotation"] += 1
        pred = [p for p in pred if p["type"] in annotes]
    for p in pred:
        c[p["type"]]["pred"] += 1
    ms = apparie(gold, pred, True)
    mo = apparie(gold, pred, False)
    for p, s, o in zip(pred, ms, mo):
        t = p["type"]
        if s is not None:
            c[t]["tp_strict"] += 1
        if o is not None:
            c[t]["tp_souple"] += 1
        if o is None:
            c[t]["a_tort"] += 1
            if erreurs is not None:
                erreurs.append((t, doc_id, p["start"], p["end"], "a_tort", None))
        elif s is None:
            # Souple oui, strict non : on cherche l'annotation qui chevauche.
            for g in gold:
                if g["type"] == t and p["start"] < g["end"] and g["start"] < p["end"]:
                    nature = nature_bornes(p, g)
                    c[t][nature] += 1
                    if erreurs is not None:
                        erreurs.append((t, doc_id, p["start"], p["end"], nature,
                                        (g["start"], g["end"])))
                    break


def prf(tp, n_pred, n_gold):
    p = tp / n_pred if n_pred else None
    r = tp / n_gold if n_gold else None
    f = (2 * p * r / (p + r)) if p and r else (0.0 if n_pred and n_gold else None)
    return p, r, f


def score_paire(corpus, pred, erreurs=None, gold_champ=None,
                nom_tout_a_tort=False):
    if gold_champ:
        type_, champ = gold_champ
        corpus = {i: {**d, "entities": d.get("entities", []) + (
            [{"type": type_, **d[champ]}] if champ in d else [])}
            for i, d in corpus.items()}
    corpus = titres_hors_masque(corpus)
    c = compteurs()
    annotes = None if nom_tout_a_tort else {
        g["type"] for d in corpus.values() for g in d.get("entities", [])}
    for doc_id, doc in corpus.items():
        entites = pred.get(doc_id, {}).get("entities", [])
        score_document(doc.get("entities", []), entites, c, erreurs, doc_id,
                       annotes)
    return {t: dict(v) for t, v in c.items()}


def total(par_type):
    c = defaultdict(int)
    for v in par_type.values():
        for k, n in v.items():
            c[k] += n
    return dict(c)


def pct(x):
    return "—" if x is None else f"{100 * x:.1f}".replace(".", ",") + " %"


def ligne(nom, t, v):
    ps, rs, fs = prf(v.get("tp_strict", 0), v.get("pred", 0), v.get("gold", 0))
    po, ro, fo = prf(v.get("tp_souple", 0), v.get("pred", 0), v.get("gold", 0))
    return (f"| {nom} | {t} | {v.get('gold', 0)} | {v.get('pred', 0)} | "
            f"{pct(ps)} | {pct(rs)} | {pct(fs)} | {pct(po)} | {pct(ro)} | "
            f"{pct(fo)} | {v.get('a_tort', 0)} | {v.get('larges', 0)} | "
            f"{v.get('courts', 0)} | {v.get('decalees', 0)} | "
            f"{v.get('hors_annotation', 0)} |")


ENTETE = ("| corpus | type | annotés | masqués | P strict | R strict | F1 strict "
          "| P souple | R souple | F1 souple | à tort | trop larges | trop "
          "courtes | décalées | hors annotation |\n"
          "|---|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|")


def calcule(bench=ICI, erreurs=None):
    presentes, absentes = liste_paires(bench)
    res = {}
    for nom, corpus, pred in presentes:
        e = [] if erreurs is not None else None
        res[nom] = score_paire(charge(corpus), charge(pred), e,
                               GOLD_DANS_CHAMP.get(nom), nom in TOUT_A_TORT)
        if erreurs is not None:
            erreurs[nom] = e
    return res, absentes


import re

# Civilités de genre : masquées avec le nom (décision du 30 novembre, point 24).
CIVILITE = re.compile(
    r"^(m\.|mme|mlle|mademoiselle|monsieur|madame)\s+", re.IGNORECASE)
# Titres professionnels : laissés **en clair**, hors du masque (même décision,
# précision de 12 h 33 ; `NameDetector`, P2-343). Une annotation qui les inclut
# est lue sans eux (P2-347) : le nom seul masqué est exact, ni défaut ni
# civilité. Un mot qui commence par ces lettres (« Mei-Ling », « Meunier ») n'en
# est pas un : le titre est suivi d'un blanc.
TITRE_PRO = re.compile(
    r"^(dr\.?|dre\.?|docteure?|pr\.?|professeure?|prof\.?|me|ma[iî]tre|mgr)"
    r"[ \t\u00a0]+", re.IGNORECASE)


def titres_hors_masque(corpus):
    """Copie de [corpus] où chaque annotation `nom` qui commence par un titre
    professionnel commence après lui (P2-347). Sans `text` ni annotation `nom`,
    le document est rendu tel quel."""
    sortie = {}
    for i, d in corpus.items():
        texte = d.get("text")
        if texte is None or not any(
                g["type"] == "nom" for g in d.get("entities", [])):
            sortie[i] = d
            continue
        ents = []
        for g in d["entities"]:
            if g["type"] == "nom":
                m = TITRE_PRO.match(texte[g["start"]:g["end"]])
                if m and g["start"] + m.end() < g["end"]:
                    g = {**g, "start": g["start"] + m.end()}
            ents.append(g)
        sortie[i] = {**d, "entities": ents}
    return sortie

CAUSES = [
    "adresse_a_tort", "nom_prolonge", "nom_a_tort", "civilite_hors_mention",
    "adresse_prolongee", "adresse_tronquee", "identifiant_erreur",
    "siren_confondu", "autres",
]


def cause(t, genre, texte_pred, texte_gold, nom=""):
    """Cause d'une erreur de précision stricte, à partir de son type, de sa
    nature (a_tort, larges, courts, decalees) et des deux extraits (jamais le
    document entier). Règles fermées : toute erreur tombe dans une cause."""
    if genre == "a_tort" and (nom in TOUT_A_TORT
                              or (t == "finess"
                                  and nom == "flou/pred_finess_pendant")):
        # Un SIREN masqué sous un autre type, ou un FINESS posé sur un nombre
        # qui n'en est pas un (corpus « pendant FINESS »).
        return "siren_confondu"
    if t == "nom":
        if genre == "a_tort":
            return "nom_a_tort"
        if genre == "courts":
            if texte_gold and CIVILITE.match(texte_gold) and texte_gold.endswith(
                    texte_pred):
                return "civilite_hors_mention"
            return "autres"
        return "nom_prolonge"
    if t == "adresse":
        return {"a_tort": "adresse_a_tort", "larges": "adresse_prolongee",
                "courts": "adresse_tronquee"}.get(genre, "autres")
    if t in ("nir", "rpps", "iban", "siren", "siret", "identifiant", "finess"):
        return "identifiant_erreur"
    return "autres"


def classe_erreurs(bench=ICI, max_exemples=3):
    """Compte les erreurs de précision stricte par cause, sur les corpus de base
    (ni variantes de casse ou de colonne, ni annotations partielles) ; garde
    jusqu'à `max_exemples` extraits par cause (prédiction et annotation
    seulement). Retourne (comptes, par_corpus, exemples)."""
    erreurs = {}
    res, _ = calcule(bench, erreurs)
    pairs = {n: (co, pr) for n, co, pr in liste_paires(bench)[0]}
    comptes = defaultdict(int)
    par_corpus = defaultdict(lambda: defaultdict(int))
    exemples = defaultdict(list)
    for nom, lst in erreurs.items():
        if est_variante(nom) or nom in PARTIELS:
            continue
        corpus = charge(pairs[nom][0])
        for t, doc_id, s, e, genre, g in lst:
            texte = corpus[doc_id]["text"]
            tp = texte[s:e]
            tg = texte[g[0]:g[1]] if g else None
            k = cause(t, genre, tp, tg, nom)
            comptes[k] += 1
            par_corpus[k][(nom, t, genre)] += 1
            if len(exemples[k]) < max_exemples and all(
                    x[0] != nom for x in exemples[k]):
                exemples[k].append((nom, t, genre, tp, tg))
    return dict(comptes), {k: dict(v) for k, v in par_corpus.items()}, dict(exemples)


def f1_strict_apres(par_type, t, retire):
    """F1 strict du type `t` d'un corpus si `retire` erreurs de la cause sont
    corrigées : une borne fausse devient exacte (vrai positif de plus), un
    masquage à tort disparaît. `retire` = {genre: nombre}."""
    v = par_type[t]
    tp = v.get("tp_strict", 0) + sum(n for g, n in retire.items() if g != "a_tort")
    pred = v.get("pred", 0) - retire.get("a_tort", 0)
    return prf(tp, pred, v.get("gold", 0))[2]


def tableau_causes(bench=ICI):
    """Lignes (cause, erreurs, principaux corpus, F1 strict avant, après) pour
    la cause et son corpus principal ; trié par nombre d'erreurs décroissant."""
    comptes, par_corpus, exemples = classe_erreurs(bench)
    res, _ = calcule(bench)
    lignes = []
    for k, n in sorted(comptes.items(), key=lambda x: -x[1]):
        groupes = sorted(par_corpus[k].items(), key=lambda x: -x[1])
        (nom, t, genre), nb = groupes[0]
        avant = prf(res[nom][t].get("tp_strict", 0), res[nom][t].get("pred", 0),
                    res[nom][t].get("gold", 0))[2]
        apres = f1_strict_apres(res[nom], t, {genre: nb})
        lignes.append({
            "cause": k, "erreurs": n,
            "corpus": [(f"{a} / {b} / {g}", m) for (a, b, g), m in groupes[:3]],
            "principal": (nom, t), "f1_avant": avant, "f1_apres": apres,
            "exemples": exemples[k]})
    return lignes


REFERENCE = ("flou/etat_realiste", "flou/etat_adversarial")


def gain_reference(bench=ICI):
    """Pour chaque cause présente dans les corpus de référence (texte de
    comptes rendus et de courriers, casse ordinaire), F1 strict de tous les
    types avant et après correction de **cette** cause seule."""
    erreurs = {}
    res, _ = calcule(bench, erreurs)
    pairs = {n: (co, pr) for n, co, pr in liste_paires(bench)[0]}
    sortie = {}
    for nom in REFERENCE:
        if nom not in res:
            continue
        corpus = charge(pairs[nom][0])
        base = total(res[nom])
        par_cause = defaultdict(lambda: defaultdict(int))
        for t, doc_id, s, e, genre, g in erreurs[nom]:
            texte = corpus[doc_id]["text"]
            k = cause(t, genre, texte[s:e],
                      texte[g[0]:g[1]] if g else None, nom)
            par_cause[k][genre] += 1
        avant = prf(base["tp_strict"], base["pred"], base["gold"])[2]
        for k, retire in par_cause.items():
            tp = base["tp_strict"] + sum(n for g, n in retire.items()
                                         if g != "a_tort")
            pred = base["pred"] - retire.get("a_tort", 0)
            sortie[(nom, k)] = (sum(retire.values()), avant,
                                prf(tp, pred, base["gold"])[2])
    return sortie


def synthese_par_type(res):
    """Somme par type sur les corpus de base (ni variantes de casse ou de
    colonne, ni annotations partielles). Les corpus balayés par centaines de
    milliers de documents (cedex) pèsent beaucoup : lire avec la carte."""
    cumul = defaultdict(lambda: defaultdict(int))
    for nom, par_type in res.items():
        if est_variante(nom) or nom in PARTIELS:
            continue
        for t, v in par_type.items():
            for k, n in v.items():
                cumul[t][k] += n
    return {t: dict(v) for t, v in cumul.items()}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--synthese", action="store_true",
                    help="somme par type sur les corpus de base")
    ap.add_argument("--causes", action="store_true",
                    help="classe les erreurs de précision stricte par cause")
    ap.add_argument("--bench", default=ICI)
    ap.add_argument("--ajoute", nargs=3, action="append",
                    metavar=("NOM", "CORPUS", "PRED"),
                    help="couple supplémentaire (ex. témoin de 480 documents)")
    args = ap.parse_args()
    for nom, corpus, pred in args.ajoute or []:
        SUPPLEMENTS.append((nom, corpus, pred))
    if args.synthese:
        res, _ = calcule(args.bench)
        print(ENTETE)
        for t, v in sorted(synthese_par_type(res).items()):
            print(ligne("corpus de base", t, v))
        return
    if args.causes:
        for l in tableau_causes(args.bench):
            print(f"| {l['cause']} | {l['erreurs']} | "
                  + "; ".join(f"{c} : {m}" for c, m in l["corpus"]) + " | "
                  f"{l['principal'][0]} ({l['principal'][1]}) | "
                  f"{pct(l['f1_avant'])} → {pct(l['f1_apres'])} |")
        print("\n| corpus de référence | cause | erreurs | F1 strict avant → après |"
              "\n|---|---|--:|---|")
        for (nom, k), (n, a, b) in sorted(gain_reference(args.bench).items()):
            print(f"| {nom} | {k} | {n} | {pct(a)} → {pct(b)} |")
        return
    res, absentes = calcule(args.bench)
    if args.json:
        print(json.dumps({"corpus": res, "absents": absentes}, ensure_ascii=False,
                         sort_keys=True, indent=1))
        return
    print(ENTETE)
    for nom in sorted(res):
        par_type = res[nom]
        for t in sorted(par_type):
            print(ligne(nom, t, par_type[t]))
        print(ligne(nom, "**TOUS**", total(par_type)))
    if absentes:
        print("\nCouples attendus mais absents (non mesurés) :", ", ".join(absentes))


if __name__ == "__main__":
    main()
