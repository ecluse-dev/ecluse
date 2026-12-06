#!/usr/bin/env python3
"""Scoreur du corpus « variantes de CEDEX » (P2-405).

D'apres des predictions au format de `run_redact_bench.dart`, donc
**`Ecluse.redact`** (ce que recoit le LLM). Une partie est « en clair » si au
moins un de ses caracteres (hors blancs) n'est sous aucune detection, quel
qu'en soit le type. Taux par variante, par ligne d'avant et par mise en page :
documents dont au moins une partie de l'adresse (code postal, commune, cedex,
numero) est en clair, puis taux par partie, ligne d'avant et voisin (nom ou
telephone) a part. N'imprime que des comptes (`--exemples N` : texte masque des
N premiers documents en defaut par variante, synthetiques).

Usage :
    python3 score_cedex_variantes.py --corpus c.jsonl --pred p.jsonl
        [--exemples N]
"""

import argparse
import collections
import json

ADRESSE = ("cp", "commune", "cedex", "numero")
PARTIES = ADRESSE + ("avant", "voisin")
AXES = ("variante", "variante x page", "avant", "page", "commune", "tout")


def en_clair(texte, debut, fin, couverts):
    return any(not texte[i].isspace() and i not in couverts
               for i in range(debut, fin))


def juge(doc, pred):
    """Rend {partie: en clair ?} pour les parties presentes dans le document."""
    couverts = set()
    for p in pred.get("entities", []):
        couverts.update(range(p["start"], p["end"]))
    return {nom: en_clair(doc["text"], b[0], b[1], couverts)
            for nom, b in doc["parties"].items() if b}


def masque(doc, pred):
    texte = doc["text"]
    for p in sorted(pred.get("entities", []), key=lambda p: -p["start"]):
        texte = (texte[:p["start"]] + f"[{p['type'].upper()}]"
                 + texte[p["end"]:])
    return texte.replace("\n", "⏎")


def compte(corpus, preds):
    """Rend ({(axe, valeur): Counter}, refus, exemples par variante)."""
    stats = collections.defaultdict(collections.Counter)
    exemples = collections.defaultdict(list)
    refus = 0
    for doc in corpus:
        pred = preds.get(doc["id"])
        if pred is None:
            raise SystemExit(f"prediction absente pour le document {doc['id']}")
        if pred.get("refuse"):
            refus += 1
            continue
        j = juge(doc, pred)
        if doc["avant"] in ("bp", "cs", "tsa"):
            # Un numero de boite postale n'identifie pas une personne : la
            # ligne n'est pas jugee (elle sert de contexte au detecteur).
            j.pop("avant", None)
        adresse = any(j.get(p, False) for p in ADRESSE)
        tout = adresse or j.get("voisin", False) or j.get("avant", False)
        if tout:
            exemples[doc["variante"]].append((doc, pred))
        for axe in AXES:
            valeur = ("tout" if axe == "tout" else
                      f"{doc['variante']} / {doc['page']}"
                      if axe == "variante x page" else doc[axe])
            c = stats[(axe, valeur)]
            c["documents"] += 1
            c["adresse_en_clair"] += adresse
            for nom, clair in j.items():
                c[f"{nom}_presente"] += 1
                c[f"{nom}_clair"] += clair
    return stats, refus, exemples


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def taux(c, nom):
    n = c.get(f"{nom}_presente", 0)
    return "  -  " if not n else f"{c[f'{nom}_clair']}/{n}"


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--corpus", required=True)
    p.add_argument("--pred", required=True)
    p.add_argument("--exemples", type=int, default=0)
    a = p.parse_args()
    corpus = lit(a.corpus)
    preds = {d["id"]: d for d in lit(a.pred)}
    stats, refus, exemples = compte(corpus, preds)
    print(f"cedex variantes (Ecluse.redact) : {len(corpus)} documents, "
          f"{refus} refus. Cellule = parties en clair / parties presentes.")
    for axe in AXES:
        print(f"\n== par {axe} ==")
        print(f"{'':34} {'docs':>5} {'adresse':>9} " + " ".join(
            f"{n:>8}" for n in PARTIES))
        for (ax, val), c in sorted(stats.items()):
            if ax != axe:
                continue
            print(f"{val:34} {c['documents']:>5} "
                  f"{c['adresse_en_clair']:>9} "
                  + " ".join(f"{taux(c, n):>8}" for n in PARTIES))
    if a.exemples:
        print("\n== exemples (texte masque) ==")
        for variante, liste in sorted(exemples.items()):
            for doc, pred in liste[:a.exemples]:
                print(f"[{variante}/{doc['avant']}/{doc['page']}] "
                      f"{masque(doc, pred)}")


if __name__ == "__main__":
    main()
