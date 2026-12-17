#!/usr/bin/env python3
"""Inventaire des fuites de détection résiduelles par famille (P2-660).

Pour chaque couple (corpus annoté, prédictions de `Ecluse.redact`), relève les
mentions annotées dont une partie reste en clair, les range par famille et
imprime, par corpus, la part de DOCUMENTS touchés par chaque famille. Une
famille à 1 % de documents ou plus (seuil de la décision 139) devient une
proposition de fiche ; rien n'est corrigé ici (décision 147).

Définitions, pour que le chiffre soit lisible :
- une mention fuit si au moins un de ses caractères non blancs n'est couvert
  par aucun span prédit, quel que soit le type du span (même règle que
  `score_flou.py` et `leak_hors_civilite.py`) ;
- pour un nom, la civilité qui ouvre la mention est conservée volontairement
  (LIMITES) : elle n'est pas comptée comme une fuite ;
- famille = type de la mention, étendue (« entier » : plus rien de couvert hors
  civilité ; « partiel » : une partie masquée), et pour un nom la forme
  (nombre de mots, casse) et la classe du mot qui précède dans le texte ;
- un document compte une fois par famille, et une fois dans « tous types ».

La sortie ne contient que des comptes et des étiquettes de famille : jamais un
extrait de texte, ni un nom, ni un identifiant de document.

Usage :
    python3 inventaire_fuites.py --seuil 1.0 CORPUS:PREDICTIONS [CORPUS:PREDICTIONS …]
"""

import argparse
import json
import re
import sys
from collections import defaultdict

CIVILITES = {"m.", "m", "monsieur", "mme", "madame", "mademoiselle", "mlle",
             "mmes", "messieurs"}
TITRES = {"dr", "dr.", "docteur", "pr", "pr.", "professeur", "maître", "maitre",
          "me", "me."}
PREPOSITIONS = {"de", "du", "des", "d'", "à", "au", "aux", "avec", "par",
                "pour", "chez", "sur", "selon", "et", "ou", "par", "a"}


def charge(chemin):
    docs = {}
    with open(chemin, encoding="utf-8") as f:
        for ligne in f:
            if ligne.strip():
                d = json.loads(ligne)
                docs[d["id"]] = d
    return docs


def spans_predits(doc):
    """Les spans d'une prédiction : clé `entities` (flou) ou `mentions` (dossier)."""
    return doc.get("entities", doc.get("mentions", []))


def couverts(spans):
    s = set()
    for e in spans:
        s.update(range(e["start"], e["end"]))
    return s


def classe_precedent(texte, debut):
    """Classe du mot qui précède la mention, sans jamais le restituer."""
    avant = texte[:debut].rstrip(" \t")
    if not avant or avant.endswith("\n"):
        return "debut_de_ligne"
    m = re.search(r"(\S+)$", avant)
    mot = m.group(1) if m else ""
    bas = mot.lower().rstrip(",;:")
    if bas in CIVILITES:
        return "civilite"
    if bas in TITRES:
        return "titre"
    if bas in PREPOSITIONS or bas.endswith("'"):
        return "preposition"
    if mot[-1:] in ",;:()-–":
        return "ponctuation"
    if mot[:1].isupper():
        return "mot_capitalise"
    return "autre_mot"


def forme_nom(extrait):
    mots = extrait.split()
    if not mots:
        return "vide"
    lettres = [c for c in extrait if c.isalpha()]
    if lettres and all(c.isupper() for c in lettres):
        casse = "capitales"
    elif lettres and all(c.islower() for c in lettres):
        casse = "minuscules"
    else:
        casse = "capitalise"
    return f"{min(len(mots), 3)}mot{'s' if len(mots) > 1 else ''}_{casse}"


def residu(texte, e, couvert):
    """Positions non blanches non couvertes d'une mention, civilité exclue."""
    positions = [p for p in range(e["start"], e["end"])
                 if not texte[p].isspace() and p not in couvert]
    if e["type"] == "nom" and positions:
        premier = texte[e["start"]:e["end"]].split()
        if premier and premier[0].lower() in CIVILITES:
            fin = e["start"] + len(premier[0])
            positions = [p for p in positions if p >= fin]
    return positions


def familles_du_document(doc, pred):
    """{famille} des mentions qui fuient dans un document."""
    texte = doc["text"]
    couvert = couverts(spans_predits(pred)) if pred else set()
    res = set()
    for e in doc.get("entities", []):
        rest = residu(texte, e, couvert)
        if not rest:
            continue
        total = len([p for p in range(e["start"], e["end"])
                     if not texte[p].isspace()])
        # « entier » : tout ce qui n'est pas civilité est resté en clair.
        sans_civ = total
        if e["type"] == "nom":
            mots = texte[e["start"]:e["end"]].split()
            if mots and mots[0].lower() in CIVILITES:
                sans_civ = total - len(mots[0])
        etendue = "entier" if len(rest) >= sans_civ else "partiel"
        famille = f"{e['type']}/{etendue}"
        if e["type"] == "nom":
            extrait = texte[e["start"]:e["end"]]
            famille += (f"/{forme_nom(extrait)}"
                        f"/apres_{classe_precedent(texte, e['start'])}")
        res.add(famille)
    return res


def inventaire(corpus, preds):
    """(n documents traités, {famille: n documents}, n avec une fuite, n refusés).

    Un document refusé (`refuse` dans la prédiction) n'envoie rien au LLM : il
    n'est ni compté comme traité ni comme fuite, il est compté à part (règle 4
    de CLAUDE.md : un refus n'est pas un « rien à masquer »)."""
    comptes = defaultdict(int)
    touches = 0
    refuses = 0
    for ident, doc in corpus.items():
        pred = preds.get(ident)
        if pred and pred.get("refuse"):
            refuses += 1
            continue
        fam = familles_du_document(doc, pred)
        if fam:
            touches += 1
        for f in fam:
            comptes[f] += 1
    return len(corpus) - refuses, dict(comptes), touches, refuses


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--seuil", type=float, default=1.0,
                    help="seuil en %% de documents (décision 139)")
    ap.add_argument("couples", nargs="+", help="CORPUS:PREDICTIONS")
    args = ap.parse_args(argv)
    for couple in args.couples:
        chemin_c, chemin_p = couple.split(":", 1)
        corpus = charge(chemin_c)
        n, comptes, touches, refuses = inventaire(corpus, charge(chemin_p))
        nom = chemin_c.rsplit("/", 1)[-1]
        print(f"## {nom} : {n} documents traités ({refuses} refusés), "
              f"tous types {touches} ({100.0 * touches / max(n, 1):.1f} %)")
        for fam, c in sorted(comptes.items(), key=lambda kv: -kv[1]):
            taux = 100.0 * c / max(n, 1)
            marque = " >= seuil" if taux >= args.seuil else ""
            print(f"  {fam} : {c} / {n} ({taux:.1f} %){marque}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
