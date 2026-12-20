#!/usr/bin/env python3
"""Mesure P2-802 : établissement nommé derrière un sigle du soin, selon
l'écriture du sigle (« ESAT du Val », « Esat du Val », « esat du val »).

Question : le mot distinctif du nom reste-t-il en clair dans la sortie de
`Ecluse.redact` ? Chaque phrase est écrite trois fois, seul le sigle (et, pour
« tout_minuscules », tout le texte) change : l'écart ne vient que de la casse.

Pire cas de forme, pas une fréquence : noms fictifs, cinq modèles de phrase,
33 sigles à poids égal. Aucun texte n'est imprimé, seulement des nombres.

Usage (depuis la racine du dépôt) :
    python3 bench/mesure_sigle_initiale.py genere --seed 42 --out c.jsonl
    (cd packages/ecluse_redact && dart run bin/run_redact_bench.dart c.jsonl p.jsonl)
    python3 bench/mesure_sigle_initiale.py score --corpus c.jsonl --pred p.jsonl
"""
import argparse
import json
import random
from collections import Counter

from generate_corpus_etablissement_sans_sigle import NOMS
from generate_corpus_flou import NOMS as PATRONYMES
from generate_corpus_flou import PRENOMS_F, PRENOMS_M

# Les sigles d'`etablissement_keywords.dart`, lus en capitales par le produit.
SIGLES = ("ESAT EHPAD ITEP SSIAD SESSAD SAVS SAMSAH CMPP CAMSP USLD CATTP SPASAD "
          "CSAPA CHRS MECS EEAP IME MAS FAM CH CHU CHR CHRU CHS IMP HAD CMP SMR "
          "SSR PASA UHR SAAD IEM").split()
VILLES = [("25000", "Besançon"), ("70000", "Vesoul"),
          ("39000", "Lons-le-Saunier"), ("90000", "Belfort")]
CONTEXTES = {
    "apres_dossier_de": "Dossier de {p} {q}, {e}, {cp} {v}.",
    "apres_civilite": "Mme {q}, {e}, est suivie depuis mars.",
    "phrase": "Elle est accompagnée à l'{e} depuis mars.",
    "etiquette": "Établissement : {e}",
    "debut": "{e}, {cp} {v}.",
}


def genere(seed, n):
    rng, docs = random.Random(seed), []
    for sigle in SIGLES:
        for contexte, modele in CONTEXTES.items():
            for _ in range(n):
                nom, mot = rng.choice(NOMS)
                champs = {"p": rng.choice(PRENOMS_F + PRENOMS_M),
                          "q": rng.choice(PATRONYMES)}
                champs["cp"], champs["v"] = rng.choice(VILLES)
                debut = modele.split("{e}")[0].format(**champs)
                for ecriture, s in (("capitales", sigle),
                                    ("initiale", sigle.capitalize()),
                                    ("minuscules", sigle.lower()),
                                    ("tout_minuscules", sigle.lower())):
                    etab = f"{s} {nom}"
                    texte = modele.format(e=etab, **champs)
                    if ecriture == "tout_minuscules":
                        texte = texte.lower()
                    d = len(debut)
                    m = d + len(s) + 1 + nom.index(mot)
                    docs.append({
                        "id": len(docs), "text": texte, "sigle": sigle,
                        "contexte": contexte, "ecriture": ecriture,
                        "mot": [m, m + len(mot)],
                        "entities": [{"type": "etablissement", "start": d,
                                      "end": d + len(etab)}]})
    return docs


def score(corpus, pred):
    total, clair = Counter(), Counter()
    for d in corpus:
        couvert = set()
        for e in pred[d["id"]]["entities"]:
            couvert.update(range(e["start"], e["end"]))
        fuit = any(i not in couvert and d["text"][i].isalnum()
                   for i in range(*d["mot"]))
        for cle in ((d["ecriture"], "TOTAL"), (d["ecriture"], d["contexte"])):
            total[cle] += 1
            clair[cle] += fuit
    return [f"{e:16} {c:17} mot distinctif en clair : {clair[e, c]:4} / {total[e, c]}"
            for e, c in total]


def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="action", required=True)
    g = sp.add_parser("genere")
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--n", type=int, default=4, help="phrases par sigle et contexte")
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("--corpus", required=True)
    s.add_argument("--pred", required=True)
    a = ap.parse_args()
    if a.action == "genere":
        with open(a.out, "w", encoding="utf-8") as f:
            for d in genere(a.seed, a.n):
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
        return
    with open(a.corpus, encoding="utf-8") as f:
        corpus = [json.loads(l) for l in f]
    with open(a.pred, encoding="utf-8") as f:
        pred = {p["id"]: p for p in map(json.loads, f)}
    print("\n".join(score(corpus, pred)))


if __name__ == "__main__":
    main()
