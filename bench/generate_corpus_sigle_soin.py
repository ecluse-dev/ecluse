#!/usr/bin/env python3
"""Corpus de la garde : sigle du soin suivi d'un mot (P2-485).

Pourquoi : P2-454 masque un sigle du soin (« CMP », « SAVS »...) suivi d'un
mot capitalise comme un ETABLISSEMENT ; P2-463 retire ce masquage quand le mot
est un jour, un mois ou un qualificatif. Aucun corpus de la garde ne
contenait ce motif : `garde_couverture.sh` donnait 0 document moins masque
entre la base (82abbbd) et la tete de #828 (dce67ba) sur 492 598 documents,
alors que la sonde y trouvait « Il est suivi au CMP Mars (07320). » masque sur
la base et en clair sur la tete. Ce generateur fournit le motif, avec des
temoins : la garde cesse d'etre aveugle a cette zone.

Chaque document : un gabarit (axe `position`), un SIGLE de la liste de P2-454,
un MOT (positions exactes dans `mot`), une suite. Familles :

- `commune` (`attendu` = `masque`) : une commune ordinaire derriere le sigle ;
- `patronyme` (`masque`) : un patronyme INVENTE derriere le sigle ;
- `commune_homonyme` (`masque`) : un mois qui est aussi une commune, suivi de
  son code postal (« CMP Mars (07320) ») : le lieu doit rester masque ;
- `qualificatif_commune` (`masque`) : un qualificatif PUIS une commune
  (« CMP Adultes, Vesoul ») : la commune est un lieu, le sigle suit ;
- `jour`, `mois`, `qualificatif` (`temoin`) : mots que la liste fermee de
  P2-463 retire (« CMP Lundi prochain ») : en clair attendu ;
- `hors_liste` (`temoin`) : mots d'un service hors liste (« PASA Alzheimer »,
  « CHRS Insertion ») : en clair attendu, aujourd'hui masques (faux positifs
  restants de la sonde de #828).

Axe `position` : `apres_article` (« Il est suivi au CMP Lundi prochain. »),
`apres_virgule` (« Mme Claire Martin, CMP Lundi. ») et `debut_ligne`
(« Structure :\\nCMP Lundi »). Le scoreur est `score_sigle_soin.py`.

Les familles `attendu` = `temoin` sont celles que P2-463 retire a dessein : la
garde les signalera « moins masquees », a justifier par la liste d'identifiants
et non texte par texte.

Donnees synthetiques uniquement : sigles generiques, communes publiques,
patronymes inventes, codes postaux de communes publiques. Graine fixe,
generation deterministe.

Usage :
    python3 generate_corpus_sigle_soin.py --n 480 --seed 42 \\
        --out flou/corpus_flou_sigle_soin.jsonl
"""

import argparse
import json
import random

# Sigles en capitales de `etablissementTypesDuSoin`
# (packages/ecluse_redact/lib/src/heuristics/etablissement_keywords.dart) ;
# un test compare cette liste a la source Dart.
SIGLES = ["HAD", "SAVS", "SAMSAH", "CMP", "CMPP", "CAMSP", "USLD", "SMR",
          "SSR", "CATTP", "PASA", "UHR", "SPASAD", "SAAD", "CSAPA", "CHRS",
          "MECS", "IEM", "EEAP"]
JOURS = ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi",
         "Dimanche"]
MOIS = ["Janvier", "Février", "Mars", "Avril", "Mai", "Juin", "Juillet",
        "Août", "Septembre", "Octobre", "Novembre", "Décembre"]
QUALIFICATIFS = ["Mobile", "Adultes", "Enfants", "Adolescents", "Spécialisé",
                 "Renforcé", "Polyvalent", "Gériatrique", "Psychiatrique",
                 "Pédiatrique", "Thérapeutique", "Ambulatoire",
                 "Territorial", "Départemental"]
HORS_LISTE = ["Alzheimer", "Insertion", "Cardiologique", "Unité", "Nord",
              "Central", "Handicap", "Autisme"]
COMMUNES = ["Vesoul", "Dole", "Pontarlier", "Lure", "Gray", "Héricourt",
            "Luxeuil-les-Bains", "Champagnole", "Morteau", "Ornans",
            "Arbois", "Poligny", "Audincourt", "Valdahon"]
# Communes dont le nom est un mois, avec leur code postal public.
HOMONYMES = [("Mars", "07320"), ("Avril", "54150")]
PRENOMS = ["Claire", "Julien", "Marie", "Pierre", "Sophie", "Louis", "Hélène",
           "Marc", "Camille", "Nadia", "Paul", "Léa"]
NOMS = ["Martin", "Lambert", "Dupont", "Moreau", "Girard", "Colin"]
DEBUTS = ["Var", "Bel", "Cor", "Dal", "Fer", "Gal", "Lor", "Mar", "Ner",
          "Pel", "Ros", "Tal", "Ver", "Bru", "Cal"]
MILIEUX = ["ne", "va", "mi", "lo", "ri", "de", "sa", "tu"]
FINS = ["lot", "ard", "ier", "et", "ot", "ane", "ieux", "aud", "on", "elle"]

POSITIONS = ("apres_article", "apres_virgule", "debut_ligne")
ARTICLES = ["au", "du", "en", "chez le", "via le"]
FAMILLES_MASQUE = ("commune", "patronyme", "commune_homonyme",
                   "qualificatif_commune")
FAMILLES_TEMOIN = ("jour", "mois", "qualificatif", "hors_liste")
FAMILLES = FAMILLES_MASQUE + FAMILLES_TEMOIN

SUITES = {
    "commune": [" depuis mai.", " pour la consultation.", "."],
    "patronyme": [" depuis mai.", " pour la consultation.", "."],
    "jour": [" prochain.", " matin.", "."],
    "mois": [" prochain.", " dernier.", "."],
    "qualificatif": [".", " depuis mai.", " de secteur."],
    "hors_liste": [".", " depuis mai.", " de secteur."],
}


def patronyme(rng):
    corps = rng.choice(DEBUTS)
    if rng.random() < 0.5:
        corps += rng.choice(MILIEUX)
    return corps + rng.choice(FINS)


def construit(n, seed):
    rng = random.Random(f"{seed}-sigle-soin")
    docs = []
    for i in range(n):
        famille = FAMILLES[i % len(FAMILLES)]
        k = i // len(FAMILLES)
        position = POSITIONS[k % len(POSITIONS)]
        sigle = SIGLES[(k // len(POSITIONS) + i) % len(SIGLES)]
        if position == "apres_article":
            prefixe = f"Il est suivi {rng.choice(ARTICLES)} "
        elif position == "apres_virgule":
            prefixe = f"Mme {rng.choice(PRENOMS)} {rng.choice(NOMS)}, "
        else:
            prefixe = "Structure :\n"
        # Le mot et la suite selon la famille.
        extra = ""  # texte apres le mot, dans la zone attendue masquee
        if famille == "commune":
            mot = rng.choice(COMMUNES)
        elif famille == "patronyme":
            mot = patronyme(rng)
        elif famille == "commune_homonyme":
            mot, cp = rng.choice(HOMONYMES)
            suite = f" ({cp})."
        elif famille == "qualificatif_commune":
            mot = rng.choice(QUALIFICATIFS)
            extra = f", {rng.choice(COMMUNES)}"
        elif famille == "jour":
            mot = rng.choice(JOURS)
        elif famille == "mois":
            mot = rng.choice(MOIS)
        elif famille == "qualificatif":
            mot = rng.choice(QUALIFICATIFS)
        else:
            mot = rng.choice(HORS_LISTE)
        if famille != "commune_homonyme":
            suite = rng.choice(SUITES.get(famille, ["."]))
            if famille == "qualificatif_commune":
                suite = "."
        texte = prefixe
        debut_sigle = len(texte)
        texte += sigle + " "
        debut_mot = len(texte)
        texte += mot
        fin_mot = len(texte)
        texte += extra
        fin_zone = len(texte)
        texte += suite + "\nMerci de votre retour."
        attendu = "masque" if famille in FAMILLES_MASQUE else "temoin"
        entites = ([{"type": "etablissement", "start": debut_sigle,
                     "end": fin_zone}] if attendu == "masque" else [])
        docs.append({"id": i, "text": texte, "entities": entites,
                     "sigle": [debut_sigle, debut_sigle + len(sigle)],
                     "mot": [debut_mot, fin_mot], "famille": famille,
                     "attendu": attendu, "position": position})
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--n", type=int, default=480)
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", default="corpus_flou_sigle_soin.jsonl")
    a = p.parse_args()
    docs = construit(a.n, a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    temoins = sum(d["attendu"] == "temoin" for d in docs)
    print(f"{a.out} : {len(docs)} documents, {len(docs) - temoins} à "
          f"masquer, {temoins} témoins")


if __name__ == "__main__":
    main()
