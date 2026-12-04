#!/usr/bin/env python3
"""Balayage « liaison finale suivie d'un nom » (P2-352, principe 0).

Un nom de commune peut **finir** sur une liaison (« 12000 LA CHAPELLE SUR »,
« 12000 SAINT ERME OUTRE ET ») ; le mot qui suit appartient alors souvent a
une autre entite, un nom de personne ou un etablissement. Le detecteur
d'adresses prenait ce mot comme dernier mot de commune : l'adresse, plus
longue, l'emportait au chevauchement et la fin du nom restait en clair
(« [ADRESSE_1] Verdier »). Aucun corpus ne couvrait ce cas : constat de P2-351
sur `main`, sans mesure.

Chaque document porte une adresse « code postal + commune finissant sur une
liaison » (annotee), suivie sur la meme ligne d'un **voisin** annote (champ
`voisin`, positions exactes) : nom complet, prenom seul, civilite + nom,
titre professionnel + nom, etablissement. Deux mesures par `Ecluse.redact`
(`score_liaison_finale.py`) : le **voisin en clair** (fuite : au moins un
caractere non blanc sous aucune detection) et l'**adresse en clair**
(garde-fou : une adresse moins couverte qu'avant).

`--temoin` ecrit les memes voisins **sans** la commune : le taux de
non-detection du voisin seul (par exemple un etablissement qu'aucune regle ne
reconnait), a retrancher pour isoler la fuite due a la liaison finale.

Axes : `famille` du voisin, `ecriture` (postale : capitales ; libelle : casse
de titre), `liaison` (le mot de liaison final), `cadre` (ligne seule, apres un
libelle, au milieu d'une phrase).

Noms de lieux publics, noms et prenoms fabriques (aucune donnee personnelle),
codes postaux fabriques. Graine fixe.

Usage :
    python3 generate_corpus_liaison_finale.py --n 480 --seed 42 \\
        --out flou/corpus_flou_liaison_finale.jsonl
"""

import argparse
import json
import random

# (forme postale, libelle, liaison finale)
COMMUNES = [
    ("LA CHAPELLE SUR", "La Chapelle-sur", "sur"),
    ("SAINT ERME OUTRE ET", "Saint-Erme-Outre-et", "et"),
    ("BOURG EN", "Bourg-en", "en"),
    ("VILLENEUVE LES", "Villeneuve-les", "les"),
    ("SAINT LOUP SUR", "Saint-Loup-sur", "sur"),
    ("PORT SUR", "Port-sur", "sur"),
    ("BAUME LES", "Baume-les", "les"),
    ("FONTAINE LES", "Fontaine-les", "les"),
    ("VILLERS SOUS", "Villers-sous", "sous"),
    ("MONTIGNY EN", "Montigny-en", "en"),
]
PRENOMS = ["Sophie", "Julien", "Camille", "Hélène", "Marc", "Nadia",
           "Thomas", "Élodie"]
NOMS = ["Verdier", "Marchand", "Delorme", "Garnier", "Lefèvre", "Aubry",
        "Chauvet", "Brunet"]
ETABLISSEMENTS = ["Clinique du Parc", "Résidence Les Tilleuls",
                  "EHPAD Les Lilas", "Foyer Saint Joseph",
                  "Centre Hospitalier de Plaine"]
FAMILLES = ("nom_complet", "prenom_seul", "civilite", "titre", "etablissement")
# P2-361 : voisins d'un autre type qu'un nom (option --etendu). Le defaut reste
# celui de P2-352, pour que ses chiffres se rejouent a l'identique.
FAMILLES_ETENDUES = FAMILLES + ("courriel", "courriel_prenom", "telephone",
                                "nir", "nom_virgule")
CADRES = [("ligne", "{}"), ("libelle", "Adresse :\n{}\nMerci."),
          ("phrase", "Dépôt : {} rappelle demain.")]


def voisin(famille, rng):
    prenom, nom = rng.choice(PRENOMS), rng.choice(NOMS)
    if famille == "nom_complet":
        return f"{prenom} {nom}"
    if famille == "prenom_seul":
        return prenom
    if famille == "civilite":
        return f"{rng.choice(['Mme', 'M.', 'Madame', 'Monsieur'])} {nom}"
    if famille == "titre":
        # Le titre professionnel reste en clair (decision du 30 novembre) :
        # il n'est pas dans le champ `voisin`.
        return f"{rng.choice(['Dr', 'Pr', 'Me'])} {prenom} {nom}"
    if famille == "courriel":
        return f"{rng.choice(COMMUNES_COURRIEL)}.{nom}@exemple.fr"
    if famille == "courriel_prenom":
        return f"{prenom}@exemple.fr"
    if famille == "telephone":
        return "0%d %02d %02d %02d %02d" % (
            rng.choice([1, 2, 3, 4, 5, 6, 7, 9]), rng.randrange(100),
            rng.randrange(100), rng.randrange(100), rng.randrange(100))
    if famille == "nir":
        return nir_fabrique(rng)
    if famille == "nom_virgule":
        return f"{nom.upper()}, {prenom}"
    return rng.choice(ETABLISSEMENTS)


COMMUNES_COURRIEL = ["Brie", "Marie", "Jean", "Anne", "Paul"]


def nir_fabrique(rng):
    """NIR fabrique a cle valide (aucun numero reel)."""
    corps = "%d%02d%02d%02d%03d%03d" % (
        rng.choice([1, 2]), rng.randrange(50, 99), rng.randrange(1, 13),
        rng.randrange(1, 96), rng.randrange(1, 999), rng.randrange(1, 999))
    cle = 97 - int(corps) % 97
    return f"{corps[0]} {corps[1:3]} {corps[3:5]} {corps[5:7]} " \
           f"{corps[7:10]} {corps[10:13]} {cle:02d}"


def code_postal(rng):
    return "".join(rng.choice("0123456789") for _ in range(5)).replace(
        "00000", "70000")


def construit(n, seed, temoin=False, etendu=False):
    """Documents du balayage. `temoin` : memes voisins, sans la commune (le
    taux de non-detection du voisin seul, hors de la cause mesuree)."""
    rng = random.Random(f"{seed}-liaison-finale")
    docs = []
    familles = FAMILLES_ETENDUES if etendu else FAMILLES
    for i in range(n):
        famille = familles[i % len(familles)]
        ecriture = "postale" if (i // len(familles)) % 2 == 0 else "libelle"
        cadre, modele = CADRES[(i // (2 * len(familles))) % len(CADRES)]
        postale, libelle, liaison = rng.choice(COMMUNES)
        commune = postale if ecriture == "postale" else libelle
        nom = voisin(famille, rng)
        if ecriture == "postale" and famille in ("nom_complet", "civilite"):
            # Voisin lui aussi en capitales, comme dans un en-tete postal.
            nom = nom.upper()
        adresse = f"{code_postal(rng)} {commune.replace('-', ' ') if ecriture == 'postale' else commune}"
        brut = nom if temoin else f"{adresse} {nom}"
        texte = modele.replace("{}", brut)
        base = texte.index(brut)
        saut = 0 if temoin else len(adresse) + 1
        debut_voisin = base + saut
        if famille == "titre":
            debut_voisin += len(nom.split(" ", 1)[0]) + 1
        docs.append({
            "id": i, "text": texte,
            "entities": [] if temoin else [
                {"type": "adresse", "start": base,
                 "end": base + len(adresse)}],
            "voisin": [debut_voisin, base + len(brut)],
            "famille": famille, "ecriture": ecriture, "liaison": liaison,
            "cadre": cadre})
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--n", type=int, default=480)
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", default="corpus_flou_liaison_finale.jsonl")
    p.add_argument("--etendu", action="store_true",
                   help="ajoute les voisins courriel, telephone, NIR, "
                        "NOM, Prenom (P2-361)")
    p.add_argument("--temoin", action="store_true",
                   help="memes voisins, sans la commune")
    a = p.parse_args()
    docs = construit(a.n, a.seed, a.temoin, a.etendu)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    n_adresses = 0 if a.temoin else len(docs)
    print(f"{a.out} : {len(docs)} documents, {n_adresses} adresses annotees")


if __name__ == "__main__":
    main()
