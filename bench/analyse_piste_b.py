#!/usr/bin/env python3
"""Écart de précision entre deux jeux de prédictions d'`Ecluse.redact` (P2-340).

Compare, sur un même corpus annoté, les prédictions d'un type d'entité (par
défaut `nom`) **avant** et **après** un changement du moteur (ici P2-337,
piste B de P2-334), et décompose l'écart de précision stricte :

    précision = TP strict / prédictions ;  Δ = (TP₂/P₂) − (TP₁/P₁)

Chaque prédiction **apparue** (présente après, absente avant) est rangée par
sa nature (exacte, courte, large, décalée, à tort) et, pour les erreurs, par la
cause de `carte_precision.cause` (même vocabulaire que la carte de P2-341). Les
prédictions **disparues** sont comptées de la même façon : un changement qui ne
fait que déplacer des bornes les montre des deux côtés. La somme des causes
des apparues non exactes est le nombre exact de prédictions qui font baisser la
précision ; ce script ne devine rien.

Il donne aussi la fuite au caractère de l'annotation (caractères annotés sans
aucun masquage du même type), avant et après : une précision qui baisse parce
que des noms jusque-là en clair sont maintenant masqués est un gain de rappel,
pas une perte.

Chemin mesuré : fichiers de prédictions écrits par `Ecluse.redact`
(`run_redact_bench.dart` et variantes du tableau de bord), jamais le moteur
seul. Aucun texte de document n'est lu pour les comptes ; `--exemples` en lit
des extraits (prédiction et annotation seulement), sur des corpus synthétiques.

Usage :
    python3 bench/analyse_piste_b.py CORPUS AVANT APRES [--type nom] [--exemples]
"""

import argparse
import json
import os
import sys
from collections import Counter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import carte_precision as cp  # noqa: E402


def entites(doc, type_):
    return [x for x in doc.get("entities", []) if x["type"] == type_]


def fuite_caracteres(gold, pred):
    """(caractères annotés, caractères annotés sans masquage du même type)."""
    total = en_clair = 0
    for g in gold:
        total += g["end"] - g["start"]
        couverts = set()
        for p in pred:
            couverts.update(range(max(g["start"], p["start"]),
                                  min(g["end"], p["end"])))
        en_clair += (g["end"] - g["start"]) - len(couverts)
    return total, en_clair


def nature(p, gold):
    """('exacte' | 'larges' | 'courts' | 'decalees' | 'a_tort', annotation)."""
    for g in gold:
        if p["start"] == g["start"] and p["end"] == g["end"]:
            return "exacte", g
    for g in gold:
        if p["start"] < g["end"] and g["start"] < p["end"]:
            return cp.nature_bornes(p, g), g
    return "a_tort", None


def compte(corpus, avant, apres, type_="nom", max_exemples=3):
    """Décompose l'écart. Retourne un dictionnaire de comptes (entiers) et la
    liste des exemples (extraits prédiction / annotation)."""
    r = Counter()
    exemples = []
    for doc_id, doc in corpus.items():
        gold = entites(doc, type_)
        pa = entites(avant.get(doc_id, {}), type_)
        pb = entites(apres.get(doc_id, {}), type_)
        for cle, preds in (("avant", pa), ("apres", pb)):
            r[f"{cle}_gold"] += len(gold)
            r[f"{cle}_pred"] += len(preds)
            r[f"{cle}_tp_strict"] += sum(
                1 for x in cp.apparie(gold, preds, True) if x is not None)
            r[f"{cle}_tp_souple"] += sum(
                1 for x in cp.apparie(gold, preds, False) if x is not None)
            t, c = fuite_caracteres(gold, preds)
            r[f"{cle}_car"] += t
            r[f"{cle}_car_clair"] += c
        ka = {(x["start"], x["end"]) for x in pa}
        kb = {(x["start"], x["end"]) for x in pb}
        for sens, ensemble, autre in (("apparues", pb, ka), ("disparues", pa, kb)):
            for p in ensemble:
                if (p["start"], p["end"]) in autre:
                    continue
                nat, g = nature(p, gold)
                texte = doc.get("text", "")
                tp = texte[p["start"]:p["end"]]
                tg = texte[g["start"]:g["end"]] if g else None
                k = "exacte" if nat == "exacte" else cp.cause(
                    type_, nat, tp, tg)
                r[f"{sens}:{nat}:{k}"] += 1
                r[f"{sens}:{nat}"] += 1
                r[sens] += 1
                if (nat != "exacte" and sens == "apparues"
                        and len(exemples) < max_exemples):
                    exemples.append((doc_id, nat, k, tp, tg))
    return r, exemples


def pct(a, b):
    return "—" if not b else f"{100 * a / b:.1f} %"


def rapport(r, type_):
    L = []
    for cle in ("avant", "apres"):
        L.append(
            f"{cle:6} {type_}: annotations {r[cle + '_gold']}, prédictions "
            f"{r[cle + '_pred']}, strict {r[cle + '_tp_strict']} "
            f"(précision {pct(r[cle + '_tp_strict'], r[cle + '_pred'])}, "
            f"rappel {pct(r[cle + '_tp_strict'], r[cle + '_gold'])}), souple "
            f"{r[cle + '_tp_souple']}, fuite au caractère "
            f"{r[cle + '_car_clair']}/{r[cle + '_car']} "
            f"({pct(r[cle + '_car_clair'], r[cle + '_car'])})")
    for sens in ("apparues", "disparues"):
        L.append(f"{sens}: {r[sens]}")
        for k in sorted(k for k in r if k.startswith(sens + ":")
                        and k.count(":") == 2):
            L.append(f"  {k.split(':', 1)[1]} : {r[k]}")
    return "\n".join(L)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("corpus")
    ap.add_argument("avant")
    ap.add_argument("apres")
    ap.add_argument("--type", default="nom")
    ap.add_argument("--exemples", action="store_true")
    a = ap.parse_args(argv)
    for chemin in (a.corpus, a.avant, a.apres):
        if not os.path.exists(chemin):
            print(f"REFUS : fichier absent : {chemin}", file=sys.stderr)
            return 2
    corpus, avant, apres = (cp.charge(x) for x in (a.corpus, a.avant, a.apres))
    if set(avant) != set(corpus) or set(apres) != set(corpus):
        print("REFUS : les trois fichiers n'ont pas les mêmes identifiants "
              "de document", file=sys.stderr)
        return 2
    r, ex = compte(corpus, avant, apres, a.type)
    print(rapport(r, a.type))
    if a.exemples:
        for doc_id, nat, k, tp, tg in ex:
            print(f"exemple doc {doc_id} [{nat}/{k}] prédit={tp!r} "
                  f"annoté={tg!r}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
