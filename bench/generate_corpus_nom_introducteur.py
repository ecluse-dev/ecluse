#!/usr/bin/env python3
"""Corpus synthétique pour la mesure P2-553 : nom de famille isolé derrière
différents introducteurs (« chez », « et », virgule, « de »), avec « avec » en
référence (P2-543).

Question : un nom de famille seul (sans prénom ni civilité, hors type
d'établissement), écrit derrière l'introducteur X, reste-t-il en clair dans la
sortie de `Ecluse.redact` (ce que reçoit le LLM) ? Et combien de jours, mois et
mots d'usage capitalisés qui occupent la même place sont masqués à tort ?

Pour chaque introducteur, quatre familles, chacune en casse normale et en
minuscules, `N_PAR_CASSE` textes par case :
- `nom` : un nom de famille à la place `{x}` ; moitié PRÉSENTS au fichier INSEE
  des patronymes (`source` = `referentiel`), moitié INVENTÉS et absents des
  fichiers de patronymes et de prénoms (`source` = `invente`, vérifié par le
  test) ;
- `fp_jours_mois` : un jour ou un mois (« chez Lundi ») : tout jeton de nom y
  est en trop ;
- `fp_mots_usage` : un mot d'usage capitalisé (« chez Patience ») ;
- `temoin_sans_nom` : « la voisine » à la place (aucun nom).

Les noms viennent de `generate_corpus_nom_apres_avec.py` (mêmes listes, mêmes
tirages) : aucun nom de personne rencontrée, jamais associés à autre chose
qu'un gabarit fabriqué. Le chiffre dit un pire cas de forme, pas une
proportion de dossiers.

Usage :
    python3 bench/generate_corpus_nom_introducteur.py --seed 42 \\
        --out bench/qi/corpus_nom_introducteur.jsonl
"""

import argparse
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_corpus_nom_apres_avec as base  # noqa: E402

INTRODUCTEURS = ("avec", "chez", "et", "virgule", "de")
GABARITS = {
    "avec": base.GABARITS_AVEC,
    "chez": ["Elle est restée chez {x}.", "Il a dormi chez {x} hier.",
             "Rendez-vous chez {x} jeudi.", "Le goûter se fait chez {x}.",
             "Passage chez {x} ce matin."],
    "et": ["La séance a eu lieu et {x} a signé.", "Le repas est prêt et {x} "
           "arrive.", "Il a parlé et {x} a écouté.", "Elle a ri et {x} a "
           "répondu.", "Ils ont mangé et {x} a débarrassé."],
    "virgule": ["Le groupe est parti, {x} est rentré.", "Elle a mangé, {x} a "
                "téléphoné.", "Il a pleuré, {x} est arrivé.", "Ils ont "
                "attendu, {x} a répondu.", "Elle a marché, {x} a ri."],
    "de": ["Le téléphone de {x} sonne.", "Retour de {x} ce matin.",
           "L'arrivée de {x} est prévue jeudi.", "Le courrier de {x} est "
           "arrivé.", "Le départ de {x} a lieu demain."],
}
SANS_NOM = "la voisine"
N_PAR_CASSE = 80
FAMILLES = ("nom", "fp_jours_mois", "fp_mots_usage", "temoin_sans_nom")


def construire(seed):
    rng = random.Random(seed)
    ref = base.charge_patronymes()
    moitie = N_PAR_CASSE // 2
    docs = []

    def ajoute(intro, famille, casse, source, texte, attendu):
        docs.append({"id": f"ni-{len(docs):04d}", "introducteur": intro,
                     "famille": famille, "casse": casse, "source": source,
                     "text": texte, "attendu": attendu})

    for intro in INTRODUCTEURS:
        gabarits = GABARITS[intro]
        for casse in ("normale", "minuscules"):
            for famille in FAMILLES:
                du_ref = base.noms_du_referentiel(ref, rng, moitie)
                inventes = [rng.choice(base.NOMS_INVENTES)
                            for _ in range(moitie)]
                for i in range(N_PAR_CASSE):
                    source = "referentiel" if i < moitie else "invente"
                    nom = du_ref[i] if i < moitie else inventes[i - moitie]
                    attendu = []
                    if famille == "nom":
                        x = nom if casse == "normale" else nom.lower()
                        attendu = [nom]
                    elif famille == "fp_jours_mois":
                        mot = base.JOURS_MOIS[i % len(base.JOURS_MOIS)]
                        x = mot if casse == "normale" else mot.lower()
                        source = "sans_objet"
                    elif famille == "fp_mots_usage":
                        mot = base.MOTS_USAGE[i % len(base.MOTS_USAGE)]
                        x = mot if casse == "normale" else mot.lower()
                        source = "sans_objet"
                    else:
                        x, source = SANS_NOM, "sans_objet"
                    texte = gabarits[i % len(gabarits)].format(x=x)
                    if casse == "minuscules":
                        texte = texte[0].lower() + texte[1:]
                    ajoute(intro, famille, casse, source, texte, attendu)
    return docs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construire(a.seed)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} textes -> {a.out}")


if __name__ == "__main__":
    main()
