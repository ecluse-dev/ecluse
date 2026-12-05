#!/usr/bin/env python3
"""Corpus « patronyme répété » (P2-394, mesure ; rien n'est corrigé).

Défaut visé (décision 56, relevé par la sonde sur `main`) : quand un même
patronyme revient sous deux formes dans un texte, `Ecluse.restore(r.maskedText,
r.mapping)` ne rend pas le texte d'origine. Exemples : « VERDIER, Sophie est
suivie. Mme VERDIER sortira. » (la civilité disparaît) et « Fille : Claire MAS,
06 12 34 56 78.⏎MAS, Pierre est suivi. » (deux personnes distinctes de même
patronyme reçoivent le même jeton, « Claire » est répété).

Ce corpus ne dépend d'aucun moteur : il porte le texte d'origine, les
mentions (forme, personne, positions exactes) et les patronymes. 
`score_patronyme_repete.py` en tire les taux ; `mesure_patronyme_repete.dart`
fait passer le texte par `Ecluse.redact` puis `Ecluse.restore` (chemin du
produit).

Groupes :
- `meme_personne` : une personne, deux mentions, toutes les paires ordonnées de
  formes (`famille` vaut `meme_ecriture`, témoin, quand les deux formes sont
  identiques, `ecritures_differentes` sinon) ;
- `homonymes` : deux personnes différentes de même patronyme et de prénoms
  différents (la civilité, quand il y en a une, est de sexe opposé : un
  couple) ;
- `deux_noms` (témoin) : deux personnes de patronymes différents.

Formes : `virgule` (« NOM, Prénom »), `civ_nom` (« Mme NOM »), `civ_prenom_nom`,
`prenom_nom` (« Prénom NOM »), `nom` (« NOM » seul), `liste` (« Prénom NOM »
dans une énumération « A, B et C », avec deux autres personnes de noms
différents).

Axes : `casse` (`capitales` : NOM en capitales ; `mixte` : « Nom »), `suite`
(ce qui suit chaque mention : `verbe` « arrive demain », `point` « . »,
`tel` « , 06 12 34 56 78. »). Le téléphone est le faux numéro classique.

Prénoms et noms fabriqués : aucune donnée personnelle. Graine fixe.

Usage :
    python3 bench/generate_corpus_patronyme_repete.py --seed 42 \\
        --out bench/patronyme_repete/corpus.jsonl [--repetitions 2]
"""

import argparse
import json
import os
import random

PRENOMS_F = ["Sophie", "Camille", "Hélène", "Nadia", "Élodie", "Claire",
             "Juliette", "Mathilde"]
PRENOMS_H = ["Julien", "Marc", "Thomas", "Hugo", "Antoine", "Nicolas",
             "Bastien", "Étienne", "Jean", "Pierre"]
NOMS = ["Duprat", "Verdier", "Marchand", "Delorme", "Garnier", "Lefèvre",
        "Aubry", "Chauvet", "Brunet", "Reynaud", "Fabre", "Costa", "Mas"]

FORMES = ["virgule", "civ_nom", "civ_prenom_nom", "prenom_nom", "nom", "liste"]
FORMES_HOMONYMES = ["virgule", "prenom_nom", "civ_nom"]
CASSES = ["capitales", "mixte"]
SUITES = ["verbe", "point", "tel"]

SUFFIXES = {
    "verbe": (" arrive demain.", " sortira lundi."),
    "point": (".", "."),
    "tel": (", 06 12 34 56 78.", "."),
}
ENUMERATION = {  # deux figurants de noms différents, jamais le patronyme
    "avant": ("Léa Moreau", "Paul Giraud"),
}


def nom_ecrit(nom, casse):
    return nom.upper() if casse == "capitales" else nom


def ecrire(forme, prenom, nom, sexe, civ, casse):
    n = nom_ecrit(nom, casse)
    c = civ if sexe == "f" else "M."
    if forme == "virgule":
        return f"{n}, {prenom}"
    if forme == "civ_nom":
        return f"{c} {n}"
    if forme == "civ_prenom_nom":
        return f"{c} {prenom} {n}"
    if forme in ("prenom_nom", "liste"):
        return f"{prenom} {n}"
    if forme == "nom":
        return n
    raise ValueError(forme)


def assemble(mentions, suite):
    """Texte à deux mentions et leurs positions.

    `mentions` : liste de (forme, texte). La forme `liste` est placée dans une
    énumération « Présents : X, Y et Z » (la mention en est le premier ou le
    dernier terme) ; les autres formes ouvrent une phrase suivie du suffixe.
    """
    s1, s2 = SUFFIXES[suite]
    morceaux = []
    pos = []
    texte = ""
    for i, (forme, t) in enumerate(mentions):
        if i == 1:
            texte += " " if morceaux else ""
            texte += "Puis " if forme != "liste" else "Ensuite : "
        elif forme == "liste":
            texte += "Présents : "
        if forme == "liste":
            fig = ENUMERATION["avant"]
            texte += f"{fig[0]}, "
            d = len(texte)
            texte += t
            pos.append((d, d + len(t)))
            texte += f" et {fig[1]}."
        else:
            d = len(texte)
            texte += t
            pos.append((d, d + len(t)))
            texte += (s1, s2)[i]
        morceaux.append(t)
    return texte, pos


def une_personne(rng, interdits=()):
    sexe = rng.choice("fh")
    prenom = rng.choice(PRENOMS_F if sexe == "f" else PRENOMS_H)
    nom = rng.choice([n for n in NOMS if n not in interdits])
    return sexe, prenom, nom


def construit(seed, repetitions=2):
    rng = random.Random(f"{seed}:patronyme_repete")
    docs = []

    def ajoute(groupe, famille, casse, suite, mentions, noms):
        texte, pos = assemble([(m["forme"], m["texte"]) for m in mentions],
                              suite)
        docs.append({
            "id": f"pr-{len(docs) + 1:04d}", "text": texte, "groupe": groupe,
            "famille": famille, "casse": casse, "suite": suite, "noms": noms,
            "mentions": [{"forme": m["forme"], "personne": m["personne"],
                          "start": a, "end": b}
                         for m, (a, b) in zip(mentions, pos)],
        })

    for f1 in FORMES:
        for f2 in FORMES:
            for casse in CASSES:
                for suite in SUITES:
                    for _ in range(repetitions):
                        sexe, prenom, nom = une_personne(rng)
                        civ = rng.choice(["Madame", "Mme"])
                        ms = [{"forme": f, "personne": 0,
                               "texte": ecrire(f, prenom, nom, sexe, civ, casse)}
                              for f in (f1, f2)]
                        fam = "meme_ecriture" if f1 == f2 else "ecritures_differentes"
                        ajoute("meme_personne", fam, casse, suite, ms, [nom])
    for f1 in FORMES_HOMONYMES:
        for f2 in FORMES_HOMONYMES:
            for casse in CASSES:
                for suite in SUITES:
                    for _ in range(repetitions):
                        sexe1, prenom1, nom = une_personne(rng)
                        sexe2 = "h" if sexe1 == "f" else "f"
                        prenom2 = rng.choice(
                            PRENOMS_F if sexe2 == "f" else PRENOMS_H)
                        while prenom2 == prenom1:
                            prenom2 = rng.choice(
                                PRENOMS_F if sexe2 == "f" else PRENOMS_H)
                        ms = [
                            {"forme": f1, "personne": 0, "texte": ecrire(
                                f1, prenom1, nom, sexe1, "Mme", casse)},
                            {"forme": f2, "personne": 1, "texte": ecrire(
                                f2, prenom2, nom, sexe2, "Mme", casse)},
                        ]
                        ajoute("homonymes", "deux_personnes_meme_nom", casse,
                               suite, ms, [nom])
    for f1 in FORMES_HOMONYMES:
        for f2 in FORMES_HOMONYMES:
            for casse in CASSES:
                for suite in SUITES:
                    for _ in range(repetitions):
                        sexe1, prenom1, nom1 = une_personne(rng)
                        sexe2, prenom2, nom2 = une_personne(rng, (nom1,))
                        ms = [
                            {"forme": f1, "personne": 0, "texte": ecrire(
                                f1, prenom1, nom1, sexe1, "Mme", casse)},
                            {"forme": f2, "personne": 1, "texte": ecrire(
                                f2, prenom2, nom2, sexe2, "Mme", casse)},
                        ]
                        ajoute("deux_noms", "deux_noms_differents", casse,
                               suite, ms, [nom1, nom2])
    return docs


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--repetitions", type=int, default=2)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construit(a.seed, a.repetitions)
    dossier = os.path.dirname(os.path.abspath(a.out))
    os.makedirs(dossier, exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    comptes = {}
    for d in docs:
        comptes[d["groupe"]] = comptes.get(d["groupe"], 0) + 1
    print(f"{len(docs)} documents : {comptes}")


if __name__ == "__main__":
    main()
