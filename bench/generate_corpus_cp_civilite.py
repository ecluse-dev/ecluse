#!/usr/bin/env python3
"""Corpus « code postal seul devant une civilité ou un nom » (P2-360).

Constat du pilote sur `main` (`1630dd9`), chemin `Ecluse.redact` :
« 75001 M. JEAN DUPONT » devient « 75001 [NOM_1] » (le code postal reste en
clair) et « 75001 Madame Durand » devient « [ADRESSE_1] » (le nom est masqué
comme une adresse : pas de fuite, mais le jeton est faux et la restauration
ne rend pas le nom). Ce corpus mesure, forme par forme, les trois effets :
code postal en clair, nom en clair, nom masqué comme adresse.

Groupes :
- `cp_nom` : un code postal **seul** (aucune commune) suivi d'un nom. Axes :
  `titre` (civilité abrégée « M. », « Mme », « Mlle » ; civilité longue
  « Monsieur », « Madame », « Mademoiselle » ; titre professionnel « Dr »,
  « Pr », « Me », « Prof. » ; `aucun`), `casse` (`capitales` ou `mixte`),
  `disposition` (`meme_ligne` ou `ligne_suivante`), `nomforme`
  (`prenom_nom` ou `nom_seul`) ;
- `temoin_sans_cp` : le même nom, la même civilité, **sans** code postal : ce
  que le produit fait du nom quand rien ne le précède ;
- `temoin_adresse` : « code postal + commune » **sans nom**, la vraie forme
  d'une adresse (annotée `adresse`), pour vérifier que le jeton d'adresse n'est
  pas perdu.

Annotations : `nom` = le nom avec sa civilité (décision 24 : la civilité est
masquée avec le nom), sans le titre professionnel (précision du 30 novembre :
« Dr », « Pr », « Me », « Prof. » restent en clair) ; `cp` = le code postal.
Valeurs synthétiques (noms de `generate_corpus.py`, codes postaux de grandes
villes) ; aucune personne réelle. Graine fixe.

Usage :
    python3 bench/generate_corpus_cp_civilite.py --seed 42 \\
        --out bench/flou/corpus_cp_civilite.jsonl [--par-forme 20]
"""

import argparse
import json
import random

from generate_corpus import NOMS, PRENOMS

TITRES = {
    "civ_abregee": ["M.", "Mme", "Mlle"],
    "civ_longue": ["Monsieur", "Madame", "Mademoiselle"],
    "titre_pro": ["Dr", "Pr", "Me", "Prof."],
    "aucun": [""],
}
# Codes postaux de grandes villes ; communes pour le témoin d'adresse.
CODES = [("75001", "Paris"), ("69001", "Lyon"), ("13001", "Marseille"),
         ("31000", "Toulouse"), ("44000", "Nantes"), ("59000", "Lille"),
         ("67000", "Strasbourg"), ("33000", "Bordeaux"), ("35000", "Rennes"),
         ("21000", "Dijon")]
LIGNES_AVANT = ["", "Adresse de réception :\n", "Courrier à envoyer à :\n"]
SUITES = ["", ".", "\nMerci de confirmer."]
FEMININ = {"Mme", "Mlle", "Madame", "Mademoiselle"}
FEMININS = {"Fatou", "Inès", "Léa", "Chloé", "Nadia", "Sofia", "Margaux"}


def titre_pour(rng, famille, prenom):
    """Titre accordé au prénom (« Camille » est mixte : tirage libre)."""
    choix = TITRES[famille]
    if famille in ("civ_abregee", "civ_longue"):
        feminin = prenom in FEMININS or (prenom == "Camille"
                                         and rng.random() < 0.5)
        accordes = [t for t in choix if (t in FEMININ) == feminin]
        return rng.choice(accordes)
    return rng.choice(choix)


def un_doc(rng, groupe, forme):
    titre_f, casse, dispo, nomforme = forme
    prenom, nom = rng.choice(PRENOMS), rng.choice(NOMS)
    titre = titre_pour(rng, titre_f, prenom)
    cp, commune = rng.choice(CODES)
    avant, suite = rng.choice(LIGNES_AVANT), rng.choice(SUITES)
    if groupe == "temoin_adresse":
        sujet_nom = ""
    else:
        sujet_nom = f"{prenom} {nom}" if nomforme == "prenom_nom" else nom
    capitales = casse == "capitales"
    if capitales:
        sujet_nom, titre_t = sujet_nom.upper(), titre.upper()
        commune = commune.upper()
    else:
        titre_t = titre
    separateur = " " if dispo == "meme_ligne" else "\n"
    doc = {"groupe": groupe, "forme": "/".join(forme), "titre": titre_f,
           "casse": casse, "disposition": dispo, "nomforme": nomforme,
           "entities": []}
    if groupe == "temoin_adresse":
        texte = f"{avant}{cp}{separateur}{commune}{suite}"
        d = texte.index(cp)
        doc["entities"] = [{"type": "adresse", "start": d,
                            "end": d + len(cp) + 1 + len(commune)}]
        doc["cp"] = {"start": d, "end": d + len(cp)}
        doc["text"] = texte
        return doc
    avec_cp = groupe == "cp_nom"
    morceau = f"{titre_t} {sujet_nom}".strip()
    texte = (f"{avant}{cp}{separateur}{morceau}{suite}" if avec_cp
             else f"{avant}{morceau}{suite}")
    # Annotation du nom : avec la civilité (décision 24), sans le titre pro.
    garde_titre = titre_f in ("civ_abregee", "civ_longue")
    base = texte.index(morceau)
    debut = base if (garde_titre or not titre_t) else base + len(titre_t) + 1
    doc["nom"] = {"start": debut, "end": base + len(morceau)}
    if titre_f == "titre_pro":  # doit rester en clair (décision 24, 30 novembre)
        doc["titre_span"] = {"start": base, "end": base + len(titre_t)}
    doc["entities"] = [{"type": "nom", **doc["nom"]}]
    if avec_cp:
        d = texte.index(cp)
        doc["cp"] = {"start": d, "end": d + len(cp)}
    doc["text"] = texte
    return doc


def formes():
    return [(t, c, d, n) for t in TITRES for c in ("capitales", "mixte")
            for d in ("meme_ligne", "ligne_suivante")
            for n in ("prenom_nom", "nom_seul")]


def construit(seed, par_forme=20):
    rng = random.Random(f"{seed}:cp_civilite")
    docs = []
    for f in formes():
        for _ in range(par_forme):
            docs.append(un_doc(rng, "cp_nom", f))
    for f in formes():
        if f[2] == "meme_ligne":  # la disposition n'existe pas sans code postal
            for _ in range(par_forme):
                docs.append(un_doc(rng, "temoin_sans_cp", f))
    for casse in ("capitales", "mixte"):
        for dispo in ("meme_ligne", "ligne_suivante"):
            for _ in range(2 * par_forme):
                docs.append(un_doc(rng, "temoin_adresse",
                                   ("aucun", casse, dispo, "—")))
    for i, d in enumerate(docs):
        d["id"] = i
    return docs


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--par-forme", type=int, default=20)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construit(a.seed, a.par_forme)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} documents écrits dans {a.out}")


if __name__ == "__main__":
    main()
