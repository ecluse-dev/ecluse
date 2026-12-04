#!/usr/bin/env python3
"""Synthèse de la mesure P2-360 : code postal seul devant une civilité ou un
nom.

Chemin mesuré : les sorties de `packages/ecluse_redact/bin/run_redact_bench.dart`,
qui appelle `Ecluse.redact` (chemin du produit), pas le moteur seul.

Par groupe et par axe (titre, casse, disposition, forme du nom) :
- code postal en clair (documents dont au moins un chiffre du code postal n'est
  couvert par aucune entité) ;
- nom en clair (caractères du nom annoté, civilité comprise, que rien ne couvre) ;
- nom masqué comme adresse (documents où des caractères du nom sont couverts
  par une entité `adresse` et par aucune entité `nom`) ;
- `temoin_adresse` : caractères de l'adresse annotée non couverts, et caractères
  masqués par un type autre que `adresse`.
Un document refusé par le produit est compté à part, jamais ignoré.

Usage :
    python3 bench/score_cp_civilite.py corpus.jsonl sortie.jsonl 
"""

import collections
import json
import sys

AXES = ["titre", "casse", "disposition", "nomforme"]


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def couverture(sortie, type_):
    s = set()
    for e in sortie.get("entities", []):
        if type_ is None or e["type"] == type_:
            s.update(range(e["start"], e["end"]))
    return s


def mesure(doc, sortie):
    tout = couverture(sortie, None)
    nom = couverture(sortie, "nom")
    adr = couverture(sortie, "adresse")
    r = collections.Counter()
    r["docs"] = 1
    cp = doc.get("cp")
    if cp and doc["groupe"] != "temoin_adresse":
        r["cp_clair"] = int(any(i not in tout
                                for i in range(cp["start"], cp["end"])))
    if doc["groupe"] == "temoin_adresse":
        ann = doc["entities"][0]
        plage = set(range(ann["start"], ann["end"]))
        r["adr_non_couverte_docs"] = int(bool(plage - tout))
        r["adr_autre_type_docs"] = int(bool(plage & (tout - adr)))
        return r
    n = doc["nom"]
    plage = set(range(n["start"], n["end"]))
    r["nom_car"] = len(plage)
    r["nom_clair_car"] = len(plage - tout)
    r["nom_clair_docs"] = int(bool(plage - tout))
    r["nom_adresse_car"] = len((plage & adr) - nom)
    r["nom_adresse_docs"] = int(bool((plage & adr) - nom))
    r["nom_entier_masque"] = int(plage <= nom)
    t = doc.get("titre_span")
    if t:
        r["titre_pro_docs"] = 1
        r["titre_pro_masque"] = int(any(i in tout
                                        for i in range(t["start"], t["end"])))
    return r


def synthese(docs, sorties):
    par_id = {s["id"]: s for s in sorties}
    if set(par_id) != {d["id"] for d in docs} or len(sorties) != len(docs):
        raise ValueError("sorties et corpus ne couvrent pas les mêmes documents")
    lignes = collections.OrderedDict()
    for d in docs:
        s = par_id[d["id"]]
        cles = [(d["groupe"], "TOTAL", "")]
        if d["groupe"] != "temoin_adresse":
            cles += [(d["groupe"], a, d[a]) for a in AXES
                     if d["groupe"] == "cp_nom" or a != "disposition"]
            if d["groupe"] == "cp_nom":
                cles.append((d["groupe"], "forme", d["forme"]))
        else:
            cles += [(d["groupe"], a, d[a]) for a in ("casse", "disposition")]
        for cle in cles:
            L = lignes.setdefault(cle, collections.Counter())
            if s.get("refuse"):
                L["docs"] += 1
                L["refus"] += 1
            else:
                L.update(mesure(d, s))
    return lignes


def imprime(lignes):
    for (groupe, axe, val), L in lignes.items():
        if groupe == "temoin_adresse":
            print(f"cp+civilité {groupe} {axe}={val or 'tous'}  docs {L['docs']}  "
                  f"adresse non couverte {L['adr_non_couverte_docs']}  "
                  f"masquée par un autre type {L['adr_autre_type_docs']}  "
                  f"refus {L['refus']}")
            continue
        cp = (f"code postal en clair {L['cp_clair']}/{L['docs']}  "
              if groupe == "cp_nom" else "")
        print(f"cp+civilité {groupe} {axe}={val or 'tous'}  docs {L['docs']}  "
              f"{cp}nom en clair {L['nom_clair_car']}/{L['nom_car']} car. "
              f"({L['nom_clair_docs']} docs)  nom masqué comme adresse "
              f"{L['nom_adresse_docs']} docs ({L['nom_adresse_car']} car.)  "
              f"nom entièrement masqué {L['nom_entier_masque']}  "
              + (f"titre pro masqué {L['titre_pro_masque']}/{L['titre_pro_docs']}  "
                 if L['titre_pro_docs'] else "")
              + f"refus {L['refus']}")


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    imprime(synthese(lit(sys.argv[1]), lit(sys.argv[2])))


if __name__ == "__main__":
    main()
