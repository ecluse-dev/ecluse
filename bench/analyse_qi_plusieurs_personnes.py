#!/usr/bin/env python3
"""Analyse de la mesure P2-480 (T6 de `agent/specs/P2-443.md`) : documents à
plusieurs personnes et statut « non évaluable » du rapport de risque.

Chemin mesuré : `Ecluse.redact(riskReference: …)` ; le rapport porte sur le
texte masqué (ce que reçoit le LLM). Les pistes (attribution par proximité d'un
jeton de nom) sont des simulations faites dans `run_qi_plusieurs_personnes.dart`
sur les QI du texte masqué ; rien n'est ajouté à `lib/`.

Partie A : sur les corpus existants (QI, dossiers), part des documents rendus
« non évaluable » parce que plusieurs QI du même type sont détectés.
Partie B : sur le corpus de P2-480 (attribution connue), effet de chaque piste
sur chaque personne : exacte, F surestimé (risque sous-estimé : le cas
dangereux), F sous-estimé (risque surestimé), refus, QI non attribué.

Usage :
    python3 bench/analyse_qi_plusieurs_personnes.py partie_a NOM:sortie.jsonl...
    python3 bench/analyse_qi_plusieurs_personnes.py partie_b corpus.jsonl sortie.jsonl
"""

import json
import sys
from collections import Counter, defaultdict


def wilson(k, n, z=1.959964):
    if n == 0:
        return (0.0, 0.0)
    p = k / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * ((p * (1 - p) / n + z * z / (4 * n * n)) ** 0.5) / d
    return (100 * max(0.0, c - h), 100 * min(1.0, c + h))


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def fmt(k, n):
    lo, hi = wilson(k, n)
    p = 100 * k / n if n else float("nan")
    return f"{k}/{n} ({p:.1f} %, IC95 % {lo:.1f} à {hi:.1f})"


def partie_a_multi(nom, sortie, corpus):
    """Même décompte restreint aux documents de deux personnes ou plus (champ
    `personnes` des corpus de QI)."""
    multi = {d["id"] for d in corpus if d.get("personnes", 1) >= 2}
    sous = [s for s in sortie if s["id"] in multi]
    if not sous:
        return f"{nom} (≥ 2 personnes) : aucun document"
    non = sum(s["actuel"]["statut"] == "nonEvaluable" for s in sous)
    plu = sum(s["actuel"]["motifs_pluriel"] > 0 for s in sous)
    return (f"{nom} (≥ 2 personnes) : {len(sous)} documents ; non évaluable "
            f"{fmt(non, len(sous))} ; dont « plusieurs QI du même type » "
            f"{fmt(plu, len(sous))}")


def partie_a(nom, sortie):
    c = Counter(s["actuel"]["statut"] for s in sortie)
    pluriel = sum(1 for s in sortie if s["actuel"]["motifs_pluriel"] > 0)
    n = len(sortie)
    return (f"{nom} : {n} documents ; évalué {c['evalue']}, aucun QI "
            f"{c['aucunQi']}, non évaluable {c['nonEvaluable']} dont "
            f"« plusieurs QI du même type » {fmt(pluriel, n)}")


def issue(oracle, groupe, actuel=False, doc=None):
    """Sort d'une personne pour une piste. `oracle` : dict d'une personne ;
    `groupe` : le groupe de la piste qui contient ses QI (ou None)."""
    if not oracle.get("spans"):
        return "oracle sans QI"
    if oracle["statut"] != "evalue":
        return "oracle non évaluable"
    if actuel:
        if doc["statut"] != "evalue":
            return "refus (non évaluable)"
        f = doc["f"]
        exact = False
    else:
        if groupe is None:
            return "QI non attribué (perdu sans avertissement)"
        if groupe["statut"] != "evalue":
            return "refus (non évaluable)"
        f = groupe["f"]
        exact = sorted(groupe["spans"]) == sorted(oracle["spans"])
    if exact or abs(f - oracle["f"]) <= 1e-9 * max(1.0, oracle["f"]):
        return "exacte"
    return ("F surestimé (risque sous-estimé)" if f > oracle["f"]
            else "F sous-estimé (risque surestimé)")


def groupe_de(variante, oracle):
    """Le groupe de la piste qui recouvre le plus les QI de la personne (deux
    personnes de même âge partagent un QI : le plus grand recouvrement tranche,
    un groupe identique l'emporte)."""
    cible = sorted(oracle.get("spans", []))
    meilleur, score = None, 0
    for g in variante["groupes"]:
        if sorted(g["spans"]) == cible:
            return g
        commun = len(set(cible) & set(g["spans"]))
        if commun > score:
            meilleur, score = g, commun
    return meilleur


def partie_b(corpus, sortie):
    res = defaultdict(lambda: defaultdict(Counter))  # forme -> piste -> issue
    doc_non = defaultdict(lambda: [0, 0])
    for s in sortie:
        forme = s["forme"]
        doc_non[forme][1] += 1
        doc_non[forme][0] += s["actuel"]["statut"] == "nonEvaluable"
        for o in s["oracle"]:
            res[forme]["actuel"][issue(o, None, True, s["actuel"])] += 1
            for v in ("phrase", "proche"):
                res[forme][v][issue(o, groupe_de(s[v], o))] += 1
    return res, doc_non


def affiche_b(res, doc_non):
    out = []
    for forme in sorted(res):
        k, n = doc_non[forme]
        out.append(f"== {forme} : documents non évaluables aujourd'hui "
                   f"{fmt(k, n)}")
        for piste in ("actuel", "phrase", "proche"):
            c = res[forme][piste]
            tot = sum(c.values())
            out.append(f"  {piste:6s} ({tot} personnes) : " + " ; ".join(
                f"{a} {b}" for a, b in sorted(c.items())))
    tot = defaultdict(Counter)
    for forme in res:
        for piste, c in res[forme].items():
            tot[piste].update(c)
    out.append("== TOUTES FORMES (personnes)")
    for piste in ("actuel", "phrase", "proche"):
        n = sum(tot[piste].values())
        out.append(f"  {piste:6s} : " + " ; ".join(
            f"{a} {fmt(b, n)}" for a, b in sorted(tot[piste].items())))
    return "\n".join(out)


if __name__ == "__main__":
    if sys.argv[1] == "partie_a":
        for arg in sys.argv[2:]:
            nom, chemin = arg.split(":", 1)
            corpus = None
            if chemin.count(":"):
                chemin, corpus = chemin.split(":", 1)
            sortie = charge(chemin)
            print(partie_a(nom, sortie))
            if corpus:
                print(partie_a_multi(nom, sortie, charge(corpus)))
    else:
        print(affiche_b(*partie_b(charge(sys.argv[2]), charge(sys.argv[3]))))
