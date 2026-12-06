#!/usr/bin/env python3
"""Corpus « prénom en clair devant un patronyme masqué » (P2-406, mesure).

Fuites anciennes relevées par la sonde sur #725, identiques sur `main`
(décision 62) : « Albane Querlin, NIR …, puis Mme Querlin » devient
« Albane [NOM_1] » ; « QUERLIN, Albane est arrivée. Albane Querlin a dormi. »
reste en clair ; les membres d'une même famille ; la casse minuscule. Ce corpus
chiffre, par forme d'écriture, ce que `Ecluse.redact` fait du prénom et du
patronyme.

Chaque document porte ses `mentions` : liste de {type: `prenom` ou `patro`,
start, end}. Le scoreur dit pour chaque type s'il reste en clair.

Axes :

- `forme` : `pn_mixte` (« Albane Querlin »), `pn_capitales` (« Albane
  QUERLIN »), `tout_capitales`, `tout_minuscules`, `np_mixte` (« Querlin
  Albane »), `np_capitales` (« QUERLIN Albane »), `virgule_capitales`
  (« QUERLIN, Albane »), `virgule_mixte`, `civ_pn` (« Mme Albane Querlin »),
  `civ_n` (« Mme Querlin » : pas de prénom, témoin du patronyme),
  `liste_prenoms` (« Albane, Joris et Maëlle Querlin »), `liste_personnes`
  (« Albane Querlin et Joris Querlin »), `repetee` (« Albane Querlin, …, puis
  Mme Querlin ») ;
- `suite` : ce qui suit la mention : `verbe` (« est arrivée hier. »), `point`,
  `nir` (« , NIR <clé valide> »), `tel` (« , tél. 06 … ») ;
- `prenom` : `rare` (Albane, Joris, Maëlle, Tanguy, Odile, Basile…) ou
  `mot_courant` (Rose, Pierre, Olive, Marie, Louis, Claire, qui sont aussi des
  mots).

Groupe `temoin` : phrases sans personne où un prénom est un mot (« Rose a
fleuri dans le jardin. », « L'huile d'olive… ») : toute règle qui masquerait
davantage se mesure contre lui ; `mentions` y est vide.

Prénoms, patronymes, NIR (clé calculée), téléphones : fabriqués. Graine fixe.

Usage :
    python3 generate_corpus_prenom_devant_nom.py --seed 42 --out c.jsonl
"""

import argparse
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_corpus as gc  # noqa: E402

RARES = ["Albane", "Joris", "Maëlle", "Tanguy", "Odile", "Basile", "Ysaline",
         "Gaëtan"]
COURANTS = ["Rose", "Pierre", "Olive", "Marie", "Louis", "Claire", "Jean",
            "Lucie"]
PATRONYMES = ["Querlin", "Vauthier", "Marchetti", "Castanier", "Roubaud",
              "Lebrun", "Tessier", "Mornay"]
FORMES = ("pn_mixte", "pn_capitales", "tout_capitales", "tout_minuscules",
          "np_mixte", "np_capitales", "virgule_capitales", "virgule_mixte",
          "civ_pn", "civ_n", "liste_prenoms", "liste_personnes", "repetee")
SUITES = ("verbe", "point", "nir", "tel")
PRENOMS = ("rare", "mot_courant")
TEMOINS = [
    "Rose a fleuri dans le jardin.",
    "L'huile d'olive est servie au repas de midi.",
    "Le parking Pierre est complet ce matin.",
    "La marie de la commune a fermé ses portes à midi.",
    "Une rose rouge a été posée sur la table.",
    "Le groupe Louis-Claire n'est pas encore arrivé en salle.",
    "Jean-Pierre et Marie-Claire font partie du comité.",
    "Le menu propose des olives et du pain.",
]


class Texte:
    def __init__(self):
        self.t = ""
        self.mentions = []

    def ajoute(self, s, type_=None):
        if type_:
            self.mentions.append({"type": type_, "start": len(self.t),
                                  "end": len(self.t) + len(s)})
        self.t += s


def casse(s, mode):
    return {"mixte": s, "capitales": s.upper(), "minuscules": s.lower()}[mode]


def mention(t, forme, prenoms, patro, rng):
    p = prenoms[0]
    if forme == "pn_mixte":
        t.ajoute(p, "prenom"); t.ajoute(" "); t.ajoute(patro, "patro")
    elif forme == "pn_capitales":
        t.ajoute(p, "prenom"); t.ajoute(" "); t.ajoute(patro.upper(), "patro")
    elif forme == "tout_capitales":
        t.ajoute(p.upper(), "prenom"); t.ajoute(" ")
        t.ajoute(patro.upper(), "patro")
    elif forme == "tout_minuscules":
        t.ajoute(p.lower(), "prenom"); t.ajoute(" ")
        t.ajoute(patro.lower(), "patro")
    elif forme == "np_mixte":
        t.ajoute(patro, "patro"); t.ajoute(" "); t.ajoute(p, "prenom")
    elif forme == "np_capitales":
        t.ajoute(patro.upper(), "patro"); t.ajoute(" "); t.ajoute(p, "prenom")
    elif forme == "virgule_capitales":
        t.ajoute(patro.upper(), "patro"); t.ajoute(", "); t.ajoute(p, "prenom")
    elif forme == "virgule_mixte":
        t.ajoute(patro, "patro"); t.ajoute(", "); t.ajoute(p, "prenom")
    elif forme == "civ_pn":
        t.ajoute("Mme "); t.ajoute(p, "prenom"); t.ajoute(" ")
        t.ajoute(patro, "patro")
    elif forme == "civ_n":
        t.ajoute("Mme "); t.ajoute(patro, "patro")
    elif forme == "liste_prenoms":
        t.ajoute(prenoms[0], "prenom"); t.ajoute(", ")
        t.ajoute(prenoms[1], "prenom"); t.ajoute(" et ")
        t.ajoute(prenoms[2], "prenom"); t.ajoute(" "); t.ajoute(patro, "patro")
    elif forme == "liste_personnes":
        t.ajoute(prenoms[0], "prenom"); t.ajoute(" "); t.ajoute(patro, "patro")
        t.ajoute(" et "); t.ajoute(prenoms[1], "prenom"); t.ajoute(" ")
        t.ajoute(patro, "patro")
    elif forme == "repetee":
        t.ajoute(p, "prenom"); t.ajoute(" "); t.ajoute(patro, "patro")
    else:
        raise ValueError(forme)


def construit_doc(rng, forme, suite, type_prenom):
    pool = RARES if type_prenom == "rare" else COURANTS
    prenoms = rng.sample(pool, 3)
    patro = rng.choice(PATRONYMES)
    t = Texte()
    t.ajoute("Dossier suivi : ")
    mention(t, forme, prenoms, patro, rng)
    if suite == "verbe":
        t.ajoute(" sont arrivés hier." if forme.startswith("liste")
                 else " est arrivée hier.")
    elif suite == "point":
        t.ajoute(".")
    elif suite == "nir":
        t.ajoute(", NIR " + gc.fmt_nir(gc.make_nir(rng), rng) + ".")
    else:
        tel = "06" + "".join(f" {rng.randrange(0, 100):02d}" for _ in range(4))
        t.ajoute(f", tél. {tel}.")
    if forme == "repetee":
        t.ajoute(" Puis Mme ")
        t.ajoute(patro, "patro")
        t.ajoute(" a signé.")
    return t.t, t.mentions


def construit(seed, repetitions=6):
    rng = random.Random(f"{seed}-prenom-devant-nom")
    docs = []
    for forme in FORMES:
        for suite in SUITES:
            for type_prenom in PRENOMS:
                for _ in range(repetitions):
                    texte, mentions = construit_doc(rng, forme, suite,
                                                    type_prenom)
                    docs.append({"id": len(docs), "text": texte,
                                 "entities": [], "mentions": mentions,
                                 "groupe": "forme", "forme": forme,
                                 "suite": suite, "prenom": type_prenom})
    for texte in TEMOINS:
        docs.append({"id": len(docs), "text": texte, "entities": [],
                     "mentions": [], "groupe": "temoin", "forme": "temoin",
                     "suite": "-", "prenom": "mot_courant"})
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--repetitions", type=int, default=6)
    p.add_argument("--out", default="corpus_prenom_devant_nom.jsonl")
    a = p.parse_args()
    docs = construit(a.seed, a.repetitions)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{a.out} : {len(docs)} documents")


if __name__ == "__main__":
    main()
