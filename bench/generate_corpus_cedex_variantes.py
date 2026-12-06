#!/usr/bin/env python3
"""Corpus « variantes de CEDEX » (P2-405, mesure).

Apres P2-396, « BP 42 75001⏎Paris Cedex » est masque. La sonde sur #722 a releve
d'autres ecritures du meme bloc postal qui restent en clair, avant comme apres
P2-396. Ce corpus les chiffre : une adresse de boite postale ou de grand
destinataire, ecrite sous 12 variantes, apres 5 lignes d'avant, sous 2 mises en
page, pour 12 grandes communes.

Axes de chaque document :

- `variante` : `base` (temoin : « Paris Cedex 01 »), `accent` (« Cédex »),
  `minuscules` (commune et cedex en minuscules), `trait_union`
  (« Paris-Cedex »), `capitales_trait_union` (« PARIS-CEDEX 08 »),
  `cedex_3_chiffres` (« Cedex 123 »), `arrondissement` (« Paris 1er Cedex »,
  seulement pour Paris, Lyon et Marseille), `ligne_vide` (une ligne vide entre
  le code postal et la commune), `telephone_meme_ligne`, `nom_meme_ligne`
  (« Mme Querlin » apres le numero de cedex), `nom_ligne_cp` (le nom precede le
  code postal sur sa ligne), `sans_numero` (« Paris Cedex » sans numero) ;
- `avant` : ligne d'avant : `bp`, `cs`, `tsa`, `nom`, `etablissement` ;
- `page` : `cp_fin` (« BP 42 75001⏎Paris Cedex », forme de P2-396) ou
  `cp_ligne` (« BP 42⏎75001 Paris Cedex 01 »).

Chaque document porte ses `parties` : bornes [debut, fin) de la ligne d'avant,
du code postal, de la commune, du mot cedex, du numero, et du voisin (nom ou
telephone, selon la variante). Noms, etablissements, numeros : synthetiques.
Les communes sont des noms de lieux publics ; les codes postaux sont fabriques
(prefixe du departement + chiffres tires). Graine fixe.

Usage :
    python3 generate_corpus_cedex_variantes.py --seed 42 --out c.jsonl
"""

import argparse
import json
import random

# (nom, prefixe du code postal, nombre d'arrondissements ou 0)
COMMUNES = [
    ("Paris", "75", 20), ("Lyon", "69", 9), ("Marseille", "13", 16),
    ("Toulouse", "31", 0), ("Nantes", "44", 0), ("Lille", "59", 0),
    ("Bordeaux", "33", 0), ("Strasbourg", "67", 0), ("Rennes", "35", 0),
    ("Besançon", "25", 0), ("Dijon", "21", 0), ("Montpellier", "34", 0),
]
PRENOMS = ["Albane", "Joris", "Maëlle", "Tanguy", "Odile", "Basile"]
NOMS = ["Querlin", "Vauthier", "Marchetti", "Lebrun", "Castanier", "Roubaud"]
ETABLISSEMENTS = ["Clinique Les Acacias", "Résidence Les Tilleuls",
                  "EHPAD Les Glycines", "Foyer Saint-Exupéry"]
VARIANTES = ("base", "accent", "minuscules", "trait_union",
             "capitales_trait_union", "cedex_3_chiffres", "arrondissement",
             "ligne_vide", "telephone_meme_ligne", "nom_meme_ligne",
             "nom_ligne_cp", "sans_numero")
AVANTS = ("bp", "cs", "tsa", "nom", "etablissement")
PAGES = ("cp_fin", "cp_ligne")
ORDINAUX = {1: "1er"}


def ordinal(n):
    return ORDINAUX.get(n, f"{n}e")


class Texte:
    """Assemble un texte et note les bornes des parties."""

    def __init__(self):
        self.t = ""
        self.parties = {}

    def ajoute(self, s, partie=None):
        if partie:
            deb = len(self.t)
            self.t += s
            self.parties[partie] = [deb, len(self.t)]
        else:
            self.t += s


def construit_doc(rng, commune, variante, avant, page):
    nom, pref, arr = commune
    cp = pref + "".join(rng.choice("0123456789") for _ in range(5 - len(pref)))
    num = f"{rng.randrange(1, 10):02d}"
    prenom, patro = rng.choice(PRENOMS), rng.choice(NOMS)
    mot, mot_cedex, numero = nom, "Cedex", num
    sep = " "
    if variante == "accent":
        mot_cedex = "Cédex"
    elif variante == "minuscules":
        mot, mot_cedex = nom.lower(), "cedex"
    elif variante == "trait_union":
        sep = "-"
    elif variante == "capitales_trait_union":
        mot, mot_cedex, sep = nom.upper(), "CEDEX", "-"
        numero = f"{rng.randrange(1, 10):02d}"
    elif variante == "cedex_3_chiffres":
        numero = str(rng.randrange(100, 1000))
    elif variante == "arrondissement":
        k = rng.randrange(1, arr + 1)
        mot = f"{nom} {ordinal(k)}"
        numero = None
    elif variante == "sans_numero":
        numero = None
    t = Texte()
    t.ajoute("Courrier à adresser à :\n")
    if avant == "bp":
        ligne_avant = f"BP {rng.randrange(10, 99)}"
    elif avant == "cs":
        ligne_avant = f"CS {rng.randrange(10000, 99999)}"
    elif avant == "tsa":
        ligne_avant = f"TSA {rng.randrange(10000, 99999)}"
    elif avant == "nom":
        ligne_avant = f"{prenom} {patro}"
    else:
        ligne_avant = rng.choice(ETABLISSEMENTS)
    # Le nom du voisin est celui de la ligne d'avant quand elle en est un :
    # une partie `avant` suffit, `voisin` n'est pas ajoute.
    t.ajoute(ligne_avant, "avant")
    prefixe_cp = ""
    if variante == "nom_ligne_cp":
        prefixe_cp = f"Mme {prenom} {patro} "
    if page == "cp_fin":
        t.ajoute("\n" + prefixe_cp if prefixe_cp else " ")
        if prefixe_cp:
            t.parties["voisin"] = [len(t.t) - len(prefixe_cp) + 4,
                                   len(t.t) - 1]
        t.ajoute(cp, "cp")
        t.ajoute("\n\n" if variante == "ligne_vide" else "\n")
    else:
        t.ajoute("\n" + prefixe_cp if prefixe_cp else "\n")
        if prefixe_cp:
            t.parties["voisin"] = [len(t.t) - len(prefixe_cp) + 4,
                                   len(t.t) - 1]
        t.ajoute(cp, "cp")
        t.ajoute("\n\n" if variante == "ligne_vide" else " ")
    t.ajoute(mot, "commune")
    t.ajoute(sep)
    t.ajoute(mot_cedex, "cedex")
    if numero:
        t.ajoute(" ")
        t.ajoute(numero, "numero")
    if variante == "telephone_meme_ligne":
        tel = "0" + str(rng.randrange(1, 6)) + "".join(
            f" {rng.randrange(0, 100):02d}" for _ in range(4))
        t.ajoute(" Tél. ")
        t.ajoute(tel, "voisin")
    elif variante == "nom_meme_ligne":
        t.ajoute(" Mme ")
        t.ajoute(patro, "voisin")
    t.ajoute("\nMerci de votre retour.")
    return t.t, t.parties


def construit(seed):
    rng = random.Random(f"{seed}-cedex-variantes")
    docs = []
    for variante in VARIANTES:
        for avant in AVANTS:
            for page in PAGES:
                for commune in COMMUNES:
                    if variante == "arrondissement" and not commune[2]:
                        continue
                    texte, parties = construit_doc(
                        rng, commune, variante, avant, page)
                    docs.append({
                        "id": len(docs), "text": texte, "entities": [],
                        "parties": parties, "commune": commune[0],
                        "variante": variante, "avant": avant, "page": page})
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", default="corpus_cedex_variantes.jsonl")
    a = p.parse_args()
    docs = construit(a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{a.out} : {len(docs)} documents")


if __name__ == "__main__":
    main()
