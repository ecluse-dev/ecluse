#!/usr/bin/env python3
"""P2-395 (mesure) : FINESS groupé laissé en partie en clair après une date.

Lit le corpus de P2-381 (`generate_corpus_identifiant_groupe.py`) et les
prédictions de `Ecluse.redact` (chemin du produit : ce que reçoit le LLM), et
explique, document par document, les FINESS dont une partie des chiffres reste
en clair : quelle entité couvre le début de l'identifiant, de combien de
caractères elle dépasse, combien de chiffres du FINESS restent visibles et à
quelle place. Rien n'est corrigé.

Aucun texte n'est imprimé : seulement des identifiants de document, des
positions relatives à l'identifiant et des comptes (CLAUDE.md, règle 1).

Usage :
    python3 analyse_finess_apres_date.py --corpus c.jsonl --pred p.jsonl
"""

import argparse
import json
from collections import Counter

# Confiances posées par les détecteurs (lues dans le code, vérifiées par une
# sonde jetable sur un exemple de chaque famille) : RPPS 0,9 ; téléphone 0,8 ;
# FINESS 0,9 avec un libellé « FINESS » et 0,5 sans (contexte `nu`).
CONFIANCE = {"rpps": 0.9, "telephone": 0.8}
CONFIANCE_FINESS = {"mot_cle": 0.9, "nu": 0.5}


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(ligne) for ligne in f if ligne.strip()]


def en_clair(doc, entites):
    """Positions (absolues) des chiffres du FINESS qu'aucune entité ne couvre."""
    e = doc["entities"][0]
    return [i for i in range(e["start"], e["end"])
            if doc["text"][i].isdigit()
            and not any(x["start"] <= i < x["end"] for x in entites)]


def explique(doc, pred):
    """Fiche d'un document dont le FINESS est en partie en clair, sinon None.

    Seuls des comptes et des positions relatives à l'identifiant sortent.
    """
    if doc["type_id"] != "finess":
        return None
    e = doc["entities"][0]
    entites = pred["entities"]
    clair = en_clair(doc, entites)
    chiffres = [i for i in range(e["start"], e["end"]) if doc["text"][i].isdigit()]
    if not clair or len(clair) == len(chiffres):
        return None
    # Entités qui touchent le FINESS, avec leurs bornes relatives.
    touchent = [(x["type"], x["start"] - e["start"], x["end"] - e["start"])
                for x in entites if x["start"] < e["end"] and x["end"] > e["start"]]
    gagnant = touchent[0] if touchent else ("aucune", 0, 0)
    long_finess = e["end"] - e["start"]
    long_gagnant = gagnant[2] - gagnant[1]
    conf_gagnant = CONFIANCE.get(gagnant[0])
    conf_finess = CONFIANCE_FINESS[doc["contexte"]]
    return {
        "id": doc["id"], "format": doc["format"], "separateur": doc["separateur"],
        "contexte": doc["contexte"],
        "gagnant": gagnant[0], "debut_gagnant": gagnant[1], "fin_gagnant": gagnant[2],
        "chiffres_masques": len(chiffres) - len(clair),
        "chiffres_en_clair": len(clair),
        "rangs_en_clair": [chiffres.index(i) + 1 for i in clair],
        "gagnant_plus_long": long_gagnant > long_finess,
        "gagnant_plus_sur": conf_gagnant is not None and conf_gagnant > conf_finess,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", required=True)
    ap.add_argument("--pred", required=True)
    args = ap.parse_args()
    docs = charge(args.corpus)
    preds = {p["id"]: p for p in charge(args.pred)}
    fiches = [f for f in (explique(d, preds[d["id"]]) for d in docs) if f]
    print(f"FINESS en partie en clair : {len(fiches)} documents "
          f"sur {sum(1 for d in docs if d['type_id'] == 'finess')} FINESS")
    familles = Counter((f["format"], f["gagnant"], f["debut_gagnant"],
                        f["fin_gagnant"], f["chiffres_en_clair"],
                        f["contexte"], f["gagnant_plus_long"],
                        f["gagnant_plus_sur"]) for f in fiches)
    print("famille (format, gagnant, début, fin, chiffres en clair, "
          "contexte, plus long, plus sûr) : documents")
    for k, v in sorted(familles.items(), key=str):
        print(f"  {k} : {v}")
    print("détail (id, format, séparateur, gagnant, rangs en clair) :")
    for f in sorted(fiches, key=lambda f: f["id"]):
        print(f"  {f['id']} {f['format']} {f['separateur']} {f['gagnant']} "
              f"{f['rangs_en_clair']}")


if __name__ == "__main__":
    main()
