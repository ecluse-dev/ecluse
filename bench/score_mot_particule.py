#!/usr/bin/env python3
"""Scoreur du corpus « mot derriere un patronyme a particule » (P2-468).

D'apres des predictions au format de `run_redact_bench.dart` (donc
**`Ecluse.redact`**, ce que recoit le LLM). Les blancs ne comptent pas. Un mot
est « masque » des qu'un de ses caracteres est sous une detection, quel qu'en
soit le type.

Par famille (et par position) :

- `patronyme` (`attendu` = `masque`) : mots masques (gain) et mots en clair
  (fuite) ;
- familles temoins : mots masques, c'est-a-dire des **faux positifs** (texte
  ordinaire que le LLM ne recoit plus) ;
- `etiquette` : en plus, donnees identifiantes (annotees) restees en partie en
  clair, et etiquettes masquees alors que leur donnee l'est (le cas que la
  decision 88 interdit a une regle : le LLM perd l'etiquette).

Avec `--pred-avant` (rejeu de la base sur le meme corpus), compte aussi les
faux positifs **nouveaux** (mot masque apres, pas avant) et leur part par
famille de temoins, comparee au budget de la decision 88 (< 10 %). Le code de
sortie reste 0 : c'est une mesure, pas une garde.

N'imprime que des comptes, jamais un texte.

Usage :
    python3 score_mot_particule.py --corpus c.jsonl --pred apres.jsonl \\
        [--pred-avant avant.jsonl]
"""

import argparse
import collections
import json

BUDGET = 0.10  # decision 88 : part de faux positifs nouveaux par famille


def couverts(pred):
    c = set()
    for p in pred.get("entities", []):
        c.update(range(p["start"], p["end"]))
    return c


def utiles(texte, debut, fin):
    return [i for i in range(debut, fin) if not texte[i].isspace()]


def mot_masque(doc, cv):
    return any(i in cv for i in utiles(doc["text"], *doc["mot"]))


def juge(doc, pred):
    """Rend un dict de booleens pour un document non refuse."""
    cv = couverts(pred)
    texte = doc["text"]
    r = {"mot_masque": mot_masque(doc, cv)}
    nom = doc["entities"][0]
    r["nom_en_clair"] = any(i not in cv for i in
                            utiles(texte, nom["start"], nom["end"]))
    if "donnee" in doc:
        typee = any(e["start"] == doc["donnee"][0] for e in doc["entities"])
        donnee_clair = any(i not in cv for i in utiles(texte, *doc["donnee"]))
        r["donnee_identifiante"] = typee
        r["donnee_en_clair"] = typee and donnee_clair
        r["etiquette_et_donnee_masquees"] = (r["mot_masque"]
                                             and not donnee_clair)
    return r


def compte(corpus, preds, preds_avant=None):
    stats = collections.defaultdict(collections.Counter)
    refus = 0
    for doc in corpus:
        pred = preds.get(doc["id"], {"entities": []})
        avant = (preds_avant or {}).get(doc["id"], {"entities": []})
        if pred.get("refuse") or avant.get("refuse"):
            refus += 1
            continue
        r = juge(doc, pred)
        nouveau = (preds_avant is not None and r["mot_masque"]
                   and not mot_masque(doc, couverts(avant)))
        for cle in (doc["famille"], f"{doc['famille']}/{doc['position']}"):
            c = stats[cle]
            c["documents"] += 1
            c["mot_masque"] += r["mot_masque"]
            c["mot_masque_nouveau"] += nouveau
            c["nom_en_clair"] += r["nom_en_clair"]
            for k in ("donnee_identifiante", "donnee_en_clair",
                      "etiquette_et_donnee_masquees"):
                c[k] += r.get(k, False)
    return stats, refus


def lignes(stats, refus, avec_avant):
    familles = sorted({k.split("/")[0] for k in stats},
                      key=lambda f: (f != "patronyme", f))
    out = []
    for f in familles:
        c = stats[f]
        n = c["documents"]
        if f == "patronyme":
            out.append(f"{f} : {n} documents, {c['mot_masque']} mots masqués, "
                       f"{n - c['mot_masque']} en clair")
        else:
            ligne = f"{f} (témoin) : {n} documents, {c['mot_masque']} faux " \
                    "positifs"
            if avec_avant:
                part = c["mot_masque_nouveau"] / n if n else 0
                ligne += (f", dont {c['mot_masque_nouveau']} nouveaux "
                          f"({100 * part:.1f} % ; budget < "
                          f"{100 * BUDGET:.0f} % : "
                          f"{'tenu' if part < BUDGET else 'DÉPASSÉ'})")
            if f == "etiquette":
                ligne += (f" ; données identifiantes en clair : "
                          f"{c['donnee_en_clair']} / "
                          f"{c['donnee_identifiante']} ; étiquette masquée "
                          f"avec sa donnée : "
                          f"{c['etiquette_et_donnee_masquees']}")
            out.append(ligne)
        for k in sorted(k for k in stats if k.startswith(f + "/")):
            s = stats[k]
            out.append(f"  {k.split('/')[1]} : {s['documents']} documents, "
                       f"{s['mot_masque']} mots masqués"
                       + (f" ({s['mot_masque_nouveau']} nouveaux)"
                          if avec_avant else ""))
    total = sum(stats[f]["documents"] for f in familles)
    out.append(f"total : {total} documents jugés, {refus} refus, "
               f"{sum(stats[f]['nom_en_clair'] for f in familles)} noms à "
               "particule en partie en clair (Ecluse.redact)")
    return out


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(ligne) for ligne in f if ligne.strip()]


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--corpus", required=True)
    p.add_argument("--pred", required=True)
    p.add_argument("--pred-avant")
    a = p.parse_args()
    avant = ({d["id"]: d for d in lit(a.pred_avant)}
             if a.pred_avant else None)
    stats, refus = compte(lit(a.corpus), {d["id"]: d for d in lit(a.pred)},
                          avant)
    print("\n".join(lignes(stats, refus, avant is not None)))


if __name__ == "__main__":
    main()
