#!/usr/bin/env python3
"""Corpus synthétique pour la mesure P2-543 : nom de famille isolé après
« avec » ou après un mot du récit, hors type d'établissement.

Question : un nom de famille seul (sans prénom ni civilité), écrit après
« avec » (« Elle est venue avec Ferrandou ») ou après un mot du récit
(« puis Ferrandou »), reste-t-il en clair dans la sortie de `Ecluse.redact`
(ce que reçoit le LLM) ? Et combien de mots d'usage capitalisés qui occupent la
même place (« avec Lundi », « puis Patience ») sont masqués à tort ?

Formes, chacune en casse normale et en minuscules :
- `avec` : « Elle est venue avec Nom. » ;
- `mot_recit` : « Le groupe est parti, puis Nom est rentré. » ;
- `fp_jours_mois` : même gabarit, un jour ou un mois à la place du nom
  (« avec Lundi ») : tout jeton de nom y est en trop ;
- `fp_mots_usage` : même gabarit, un mot d'usage capitalisé (« avec
  Patience », « puis Attention ») ;
- `temoin_sans_nom` : le gabarit sans mot à cette place.

Noms : moitié PRÉSENTS dans le référentiel de patronymes de l'INSEE (tirés au
sort, graine fixe, effectif entre 300 et 20 000), moitié INVENTÉS et absents du
référentiel (vérifié par le test). Aucun nom de personne rencontrée : ce sont
des patronymes statistiques ou inventés, jamais associés à autre chose qu'un
gabarit fabriqué. Le chiffre dit un pire cas de forme, pas une proportion de
dossiers.

Usage :
    python3 bench/generate_corpus_nom_apres_avec.py --seed 42 \\
        --out bench/qi/corpus_nom_apres_avec.jsonl
"""

import argparse
import gzip
import json
import os
import random

ICI = os.path.dirname(os.path.abspath(__file__))
ASSET = os.path.join(os.path.dirname(ICI), "packages", "ecluse_reference",
                     "assets", "patronymes_effectifs.tsv.gz")

NOMS_INVENTES = ["Ferrandou", "Duchaumont", "Larbalestier", "Rochebrune",
                 "Vignaudet", "Quenouillet", "Saint-Aubrelet", "Lombardel",
                 "Vaucelleux", "Tardivaux", "Brancillac", "Montgrevel",
                 "Pellerouet", "Ravenoux", "Sauvetrain", "Moulinaud"]
JOURS_MOIS = ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi",
              "Dimanche", "Janvier", "Février", "Mars", "Avril", "Mai", "Juin",
              "Juillet", "Août", "Septembre", "Octobre", "Novembre",
              "Décembre"]
MOTS_USAGE = ["Patience", "Attention", "Courage", "Prudence", "Douceur",
              "Calme", "Plaisir", "Tendresse", "Bienveillance", "Fermeté",
              "Humour", "Sérieux", "Confiance", "Lenteur", "Précaution",
              "Rigueur", "Délicatesse", "Vigilance", "Entrain", "Réserve"]
# `{x}` : la place du nom ; `{debut}` ne contient aucun type d'établissement.
GABARITS_AVEC = ["Elle est venue avec {x}.", "Il discute avec {x} ce matin.",
                 "Le repas s'est fait avec {x}.", "Départ avec {x}.",
                 "La sortie était prévue avec {x} jeudi."]
GABARITS_RECIT = ["Le groupe est parti, puis {x} est rentré.",
                  "Elle a mangé, ensuite {x} a téléphoné.",
                  "Ils ont attendu, aussi {x} a répondu.",
                  "Il a pleuré, enfin {x} est arrivé.",
                  "Elle a marché, puis {x} a ri."]
GABARITS_SANS_NOM = ["Elle est venue ce matin.", "Le groupe est parti, puis "
                     "tout s'est calmé.", "Il discute ce matin.",
                     "Elle a mangé, ensuite elle a téléphoné.",
                     "Départ ce matin."]
N_PAR_CASSE = 80


def charge_patronymes(chemin=ASSET):
    ref = {}
    with gzip.open(chemin, "rt", encoding="utf-8") as f:
        for ligne in f:
            if ligne.startswith("#") or not ligne.strip():
                continue
            nom, eff = ligne.rstrip("\n").split("\t")
            ref[nom] = int(eff)
    return ref


def noms_du_referentiel(ref, rng, n):
    """`n` patronymes du référentiel (capitalisés), tirés avec la graine."""
    candidats = sorted(k for k, v in ref.items()
                       if 300 <= v <= 20000 and 5 <= len(k) <= 11
                       and k.isalpha())
    return [c.capitalize() for c in rng.sample(candidats, n)]


def construire(seed):
    rng = random.Random(seed)
    ref = charge_patronymes()
    moitie = N_PAR_CASSE // 2
    docs = []

    def ajoute(famille, casse, source, texte, attendu):
        docs.append({"id": f"na-{len(docs):04d}", "famille": famille,
                     "casse": casse, "source": source, "text": texte,
                     "attendu": attendu})

    for casse in ("normale", "minuscules"):
        for famille in ("avec", "mot_recit", "fp_jours_mois", "fp_mots_usage",
                        "temoin_sans_nom"):
            du_ref = noms_du_referentiel(ref, rng, moitie)
            inventes = [rng.choice(NOMS_INVENTES) for _ in range(moitie)]
            for i in range(N_PAR_CASSE):
                source = "referentiel" if i < moitie else "invente"
                nom = (du_ref[i] if i < moitie else inventes[i - moitie])
                if famille == "avec":
                    gabarits = GABARITS_AVEC
                elif famille == "mot_recit":
                    gabarits = GABARITS_RECIT
                else:
                    # témoins : une moitié « avec », une moitié mot du récit
                    gabarits = GABARITS_AVEC if i % 2 == 0 else GABARITS_RECIT
                g = gabarits[i % len(gabarits)]
                if famille in ("avec", "mot_recit"):
                    x = nom if casse == "normale" else nom.lower()
                    attendu = [nom]
                elif famille == "fp_jours_mois":
                    mot = JOURS_MOIS[i % len(JOURS_MOIS)]
                    x = mot if casse == "normale" else mot.lower()
                    attendu, source = [], "sans_objet"
                elif famille == "fp_mots_usage":
                    mot = MOTS_USAGE[i % len(MOTS_USAGE)]
                    x = mot if casse == "normale" else mot.lower()
                    attendu, source = [], "sans_objet"
                else:
                    g = GABARITS_SANS_NOM[i % len(GABARITS_SANS_NOM)]
                    x, attendu, source = "", [], "sans_objet"
                texte = g.format(x=x)
                if casse == "minuscules":
                    texte = texte[0].lower() + texte[1:]
                ajoute(famille, casse, source, texte, attendu)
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
