#!/usr/bin/env python3
"""Synthèse de la mesure P2-359 : noms en capitales bornés par un mot
grammatical.

Chemin mesuré : les sorties de `packages/ecluse_redact/bin/run_redact_bench.dart`,
qui appelle `Ecluse.redact` (chemin du produit), pas le moteur seul.

Par groupe et par forme :
- groupe `nom` : caractères du nom restés en clair (fuite) ; noms entièrement
  en clair ; caractères de texte ordinaire masqués en trop (hors du nom) ;
- groupe `temoin` (aucun nom) : caractères masqués, tous en trop.
Un document refusé par le produit est compté à part, jamais ignoré.

Usage :
    python3 bench/score_capitales_grammaticales.py corpus.jsonl sortie.jsonl
"""

import collections
import json
import sys


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def mesure(doc, sortie):
    """(caractères du nom en clair, longueur du nom, ordinaire masqué en trop,
    ordinaire total)."""
    texte = doc["text"]
    masque = set()
    for e in sortie.get("entities", []):
        masque.update(range(e["start"], min(e["end"], len(texte))))
    nom = doc.get("nom")
    plage_nom = set(range(nom["start"], nom["end"])) if nom else set()
    sujet = doc["sujet"]
    plage_sujet = set(range(sujet["start"], sujet["end"]))
    en_clair = len(plage_nom - masque)
    # Ordinaire = tout caractère visible hors du sujet (le nom annoté, ou le
    # mot ambigu du témoin : un prénom homographe masqué seul est mesuré à part,
    # `sujet_masque`, car il se produit sans mot grammatical).
    ordinaire = [i for i, c in enumerate(texte)
                 if not c.isspace() and i not in plage_sujet]
    en_trop = sum(1 for i in ordinaire if i in masque)
    sujet_masque = len(plage_sujet & masque)
    return en_clair, len(plage_nom), en_trop, len(ordinaire), sujet_masque


def synthese(docs, sorties):
    par_id = {s["id"]: s for s in sorties}
    if set(par_id) != {d["id"] for d in docs} or len(sorties) != len(docs):
        raise ValueError("sorties et corpus ne couvrent pas les mêmes documents")
    lignes = collections.OrderedDict()
    for d in docs:
        s = par_id[d["id"]]
        L = lignes.setdefault((d["cadre"], d["groupe"], d["forme"]),
                              collections.Counter())
        L["docs"] += 1
        if s.get("refuse"):
            L["refus"] += 1
            continue
        clair, total, trop, ordi, sm = mesure(d, s)
        L['sujet_masque_docs'] += int(sm > 0)
        L["nom_clair_car"] += clair
        L["nom_car"] += total
        L["nom_entier_clair"] += int(total > 0 and clair == total)
        L["docs_avec_trop"] += int(trop > 0)
        L["trop"] += trop
        L["ordinaire"] += ordi
    return lignes


def pct(a, b):
    return f"{100 * a / b:.1f} %" if b else "—"


def imprime(lignes):
    for cadre, groupe in [(c, g) for c in ("caps", "mixte")
                          for g in ("nom", "temoin")]:
        print(f"# cadre {cadre}, groupe {groupe}")
        tot = collections.Counter()
        for (c, g, forme), L in lignes.items():
            if (c, g) != (cadre, groupe):
                continue
            tot.update(L)
            if groupe == "nom":
                print(f"capitales {cadre} {groupe} {forme:12s} docs {L['docs']:3d}  "
                      f"nom en clair {L['nom_clair_car']}/{L['nom_car']} car. "
                      f"({L['nom_entier_clair']} noms entiers)  "
                      f"ordinaire masqué en trop {L['trop']}/{L['ordinaire']} "
                      f"car. ({L['docs_avec_trop']} docs)  refus {L['refus']}")
            else:
                print(f"capitales {cadre} {groupe} {forme:12s} docs {L['docs']:3d}  "
                      f"mot ambigu masqué seul {L['sujet_masque_docs']}/{L['docs']} docs  "
                      f"autour du mot ambigu : {L['trop']}/{L['ordinaire']} car. "
                      f"masqués en trop ({L['docs_avec_trop']} docs)  "
                      f"refus {L['refus']}")
        if groupe == "nom":
            print(f"capitales {cadre} {groupe} TOTAL        docs {tot['docs']:3d}  "
                  f"nom en clair {tot['nom_clair_car']}/{tot['nom_car']} car. "
                  f"({pct(tot['nom_clair_car'], tot['nom_car'])})  "
                  f"ordinaire masqué en trop {tot['trop']}/{tot['ordinaire']} "
                  f"car. ({pct(tot['trop'], tot['ordinaire'])})")
        else:
            print(f"capitales {cadre} {groupe} TOTAL        docs {tot['docs']:3d}  "
                  f"mot ambigu masqué seul {tot['sujet_masque_docs']}/{tot['docs']} docs  "
                  f"autour du mot ambigu : {tot['trop']}/{tot['ordinaire']} car. "
                  f"masqués en trop ({pct(tot['trop'], tot['ordinaire'])}, "
                  f"{tot['docs_avec_trop']} docs)")


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    imprime(synthese(lit(sys.argv[1]), lit(sys.argv[2])))


if __name__ == "__main__":
    main()
