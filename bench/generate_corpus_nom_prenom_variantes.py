#!/usr/bin/env python3
"""Corpus « variantes de NOM, Prénom » (P2-393, mesure ; rien n'est corrigé).

Fuites anciennes relevées par la sonde sur #684, identiques sur `main` (décision
56) : un homonyme suivi d'une espace insécable avant la virgule, un nom avec un
homoglyphe cyrillique, les particules « DE LA » et « DU » laissées devant le
jeton, un nom abîmé par un chiffre (« 0LIVIER », « DUPONT 2 », « LE B0N »), un
nom précédé de « Bâtiment », « Secteur » ou « Unité ». Ce corpus mesure, par
famille de variante, ce que `Ecluse.redact` fait du patronyme.

Chaque document porte le texte, les bornes du patronyme (`nom`, particule et
chiffre compris), et pour la famille `particule` les bornes de la particule
seule. `score_nom_prenom_variantes.py` en tire les taux.

Groupes :
- `variante` : une mention « NOM, Prénom » (`forme` = `virgule`) ou
  « Prénom NOM » (`prenom_nom`) portant la variante ;
- `temoin` : le **témoin de faux positifs** de la famille : même forme, même
  variante, mais un mot courant (« RÉSULTAT », « NORD », « DU BILAN »,
  « TOTAL 2 »…) à la place du patronyme et un mot courant minuscule à la
  place du prénom. Toute règle qui masquerait davantage la variante se mesure
  contre lui.

Familles (`famille`) et variantes (`variante`) :
- `separateur` : ce qui précède la virgule : `aucun` (référence), `espace`,
  `nbsp` (U+00A0), `nnbsp` (U+202F), `fine` (U+2009), `zwsp` (U+200B) ;
  forme `virgule` seulement ;
- `homoglyphe` : lettre latine remplacée par la cyrillique qui lui ressemble :
  `une` (la première lettre remplaçable) ou `toutes` ;
- `particule` : `de_la`, `du`, `de`, `des`, `le` devant la racine ;
- `chiffre` : `o_zero` (« O » devenu « 0 »), `i_un` (« I » devenu « 1 »),
  `suffixe` (« DUPONT 2 ») ;
- `mot_lieu` : `batiment`, `secteur`, `unite` devant le nom.

Axes : `casse` (`capitales` ou `mixte`), `suite` (`verbe` « arrive demain »,
`point` « . », `tel` « , 06 12 34 56 78. », faux numéro classique).

Noms et prénoms fabriqués, mots courants choisis pour le corpus : aucune
donnée personnelle. Graine fixe.

Usage :
    python3 bench/generate_corpus_nom_prenom_variantes.py --seed 42 \\
        --out bench/nom_prenom_variantes/corpus.jsonl [--repetitions 2]
"""

import argparse
import json
import os
import random

PRENOMS_F = ["Sophie", "Camille", "Hélène", "Nadia", "Élodie", "Claire",
             "Juliette", "Mathilde"]
PRENOMS_H = ["Julien", "Marc", "Thomas", "Hugo", "Antoine", "Nicolas",
             "Bastien", "Étienne", "Jean", "Pierre"]
PRENOMS = PRENOMS_F + PRENOMS_H
NOMS = ["Garde", "Mas", "Dupont", "Bonnet", "Marchand", "Delorme", "Garnier",
        "Aubry", "Chauvet", "Brunet", "Reynaud", "Fabre", "Costa", "Verdier",
        "Giraud", "Olivier", "Moreau", "Lambert"]
RACINES = ["Fontaine", "Bois", "Roche", "Pont", "Val", "Marre"]
# Mots courants du témoin : jamais un patronyme.
MOTS_TEMOIN = ["Résultat", "Bilan", "Objet", "Conclusion", "Total", "Résumé"]
MOTS_SECONDAIRES = ["stable", "normal", "complet", "validé"]
LIEUX_TEMOIN = ["Nord", "Sud", "Ouest", "Est"]
RACINES_TEMOIN = ["Bilan", "Total", "Résumé", "Rapport"]

FAMILLES = {
    "separateur": ["aucun", "espace", "nbsp", "nnbsp", "fine", "zwsp"],
    "homoglyphe": ["une", "toutes"],
    "particule": ["de_la", "du", "de", "des", "le"],
    "chiffre": ["o_zero", "i_un", "suffixe"],
    "mot_lieu": ["batiment", "secteur", "unite"],
}
SEPARATEURS = {"aucun": "", "espace": " ", "nbsp": " ", "nnbsp": " ",
               "fine": " ", "zwsp": "​"}
PARTICULES = {"de_la": "de la", "du": "du", "de": "de", "des": "des", "le": "le"}
LIEUX = {"batiment": "Bâtiment", "secteur": "Secteur", "unite": "Unité"}
FORMES = ["virgule", "prenom_nom"]
CASSES = ["capitales", "mixte"]
SUITES = ["verbe", "point", "tel"]
SUFFIXES = {"verbe": " arrive demain.", "point": ".",
            "tel": ", 06 12 34 56 78."}

# Latin -> cyrillique d'aspect identique (majuscules puis minuscules).
HOMO_MAJ = {"A": "А", "B": "В", "C": "С", "E": "Е",
            "H": "Н", "K": "К", "M": "М", "O": "О",
            "P": "Р", "T": "Т", "X": "Х", "I": "І"}
HOMO_MIN = {"a": "а", "c": "с", "e": "е", "o": "о",
            "p": "р", "x": "х"}


def met_casse(mot, casse):
    return mot.upper() if casse == "capitales" else mot[:1].upper() + mot[1:].lower()


def homoglyphe(mot, casse, variante):
    table = HOMO_MAJ if casse == "capitales" else {**HOMO_MIN, "A": "А"}
    positions = [i for i, c in enumerate(mot) if c in table]
    if not positions:
        return None
    if variante == "une":
        positions = positions[:1]
    return "".join(table[c] if i in positions else c for i, c in enumerate(mot))


def chiffre(mot, casse, variante):
    if variante == "suffixe":
        return mot + " 2"
    lettre, repl = ("O", "0") if variante == "o_zero" else ("I", "1")
    for i, c in enumerate(mot):
        if c.upper() == lettre:
            return mot[:i] + repl + mot[i + 1:]
    return None


def nom_variante(famille, variante, base, casse):
    """(texte du patronyme, bornes de la particule ou None) ou None si la
    variante ne s'applique pas à `base`."""
    m = met_casse(base, casse)
    if famille == "separateur" or famille == "mot_lieu":
        return m, None
    if famille == "homoglyphe":
        h = homoglyphe(m, casse, variante)
        return (h, None) if h else None
    if famille == "particule":
        p = PARTICULES[variante]
        p = p.upper() if casse == "capitales" else p
        return f"{p} {m}", (0, len(p))
    if famille == "chiffre":
        c = chiffre(m, casse, variante)
        return (c, None) if c else None
    raise ValueError(famille)


def un_doc(rng, groupe, famille, variante, forme, casse, suite):
    sexe = rng.choice("fh")
    prenom = rng.choice(PRENOMS_F if sexe == "f" else PRENOMS_H)
    if groupe == "temoin":
        if famille == "particule":
            base = rng.choice(RACINES_TEMOIN)
        elif famille == "mot_lieu":
            base = rng.choice(LIEUX_TEMOIN)
        else:
            base = rng.choice(MOTS_TEMOIN)
        prenom = rng.choice(MOTS_SECONDAIRES)
        prenom = prenom[:1].upper() + prenom[1:] if forme == "prenom_nom" else prenom
    else:
        pool = RACINES if famille == "particule" else NOMS
        base = rng.choice(pool)
    tentative = 0
    while True:
        r = nom_variante(famille, variante, base, casse)
        if r is not None:
            break
        tentative += 1
        base = rng.choice(MOTS_TEMOIN if groupe == "temoin" else NOMS)
        if tentative > 100:
            return None
    nom, part = r
    avant = ""
    if famille == "mot_lieu":
        avant = LIEUX[variante] + " "
    sep = SEPARATEURS[variante] if famille == "separateur" else ""
    if forme == "virgule":
        texte = f"{avant}{nom}{sep}, {prenom}"
        d_nom = len(avant)
    else:
        texte = f"{avant}{prenom} {nom}"
        d_nom = len(avant) + len(prenom) + 1
    texte += SUFFIXES[suite]
    doc = {"groupe": groupe, "famille": famille, "variante": variante,
           "forme": forme, "casse": casse, "suite": suite, "text": texte,
           "nom": {"start": d_nom, "end": d_nom + len(nom)}}
    if part:
        doc["particule"] = {"start": d_nom + part[0], "end": d_nom + part[1]}
    return doc


def construit(seed, repetitions=2):
    rng = random.Random(f"{seed}:nom_prenom_variantes")
    docs = []
    for groupe in ("variante", "temoin"):
        for famille, variantes in FAMILLES.items():
            formes = ["virgule"] if famille == "separateur" else FORMES
            for variante in variantes:
                for forme in formes:
                    for casse in CASSES:
                        for suite in SUITES:
                            for _ in range(repetitions):
                                d = un_doc(rng, groupe, famille, variante,
                                           forme, casse, suite)
                                if d is not None:
                                    docs.append(d)
    for i, d in enumerate(docs):
        d["id"] = f"nv-{i + 1:04d}"
    return docs


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--repetitions", type=int, default=2)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    docs = construit(a.seed, a.repetitions)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    comptes = {}
    for d in docs:
        cle = f"{d['groupe']}/{d['famille']}"
        comptes[cle] = comptes.get(cle, 0) + 1
    print(f"{len(docs)} documents : {comptes}")


if __name__ == "__main__":
    main()
