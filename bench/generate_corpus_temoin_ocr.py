#!/usr/bin/env python3
"""Six conditions « texte abîmé comme par un OCR » du témoin sans donnée
personnelle (P2-326, mesure).

Pourquoi. Le critère GO/STOP de l'OCR demande « 100 % rattrapés, 0 faux
positif ». Le témoin propre de P2-246 (`generate_corpus_temoin_sans_pii.py`)
donne 0 masquage à tort ; on ne sait pas ce que donne le même texte une fois
abîmé. Ce générateur ne fait aucune reconnaissance d'image : il abîme du TEXTE
déjà extrait, de façon déterministe, pour mesurer ce que le moteur masque à
tort sur du texte dégradé. Image, scan et moteur d'OCR restent hors périmètre.

Conditions (480 documents chacune, une par document du témoin) :

- `ocr_zero` : « 0 » lu « O » et « O » lu « 0 » dans les mots qui contiennent
  un chiffre ou une capitale ;
- `ocr_un` : « 1 » lu « l » ou « I » (au sort), « l » et « I » lus « 1 », dans
  les mêmes mots ;
- `ligne_vide` : une ligne vide insérée à un endroit tiré au sort entre deux
  lignes du document (même paragraphe) ;
- `coupure_60` : chaque ligne plus longue que 60 colonnes recoupée à 60
  colonnes au plus, sans couper un mot ;
- `tableau_sans_barres` : le témoin ne contient AUCUN tableau ; les 80 plannings
  de salles sont donc d'abord mis en tableau (en-tête, une ligne par créneau,
  cellules séparées par « | »), puis les barres et la ligne de séparation sont
  remplacées par des espaces. Les 400 autres documents n'ont pas de barre :
  ils sont recopiés tels quels (`modifie: false`) ;
- `sans_accents` : accents et cédille retirés, « œ » → « oe ».

Chaque document garde `id`, `famille`, `entities: []` et reçoit `modifie`
(vrai si le texte diffère du témoin propre) : un chiffre sur une condition
n'est lisible qu'avec le nombre de documents réellement touchés. Graine fixe :
même sortie à chaque lancement. Aucune dépendance.

Cumul (P2-330) : un vrai texte relu par OCR cumule les défauts. L'option
`--cumul` écrit, en plus, les 15 paires de conditions et trois triplets
réalistes (`COMBINAISONS`), fichiers `a+b.jsonl`. Les transformations sont
appliquées dans un ordre fixe (`ORDRE_CUMUL`), quel que soit l'ordre demandé :
d'abord la structure (le tableau perd ses barres : sa reconnaissance veut les
accents), puis les caractères (« 0 »/« O », « 1 »/« l », accents perdus), puis
la mise en page (coupure à 60 colonnes, ligne vide). Un seul générateur
aléatoire par combinaison, dérivé de la graine : les conditions seules ne
changent pas.

Usage :
    python3 bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42 \\
        --out /tmp/temoin.jsonl
    python3 bench/generate_corpus_temoin_ocr.py --temoin /tmp/temoin.jsonl \\
        --seed 42 --out-dir /tmp/temoin_ocr
"""

import argparse
import itertools
import json
import random
import re
import textwrap
import unicodedata
from pathlib import Path

CONDITIONS = ("ocr_zero", "ocr_un", "ligne_vide", "coupure_60",
              "tableau_sans_barres", "sans_accents")

_MOT = re.compile(r"\S+")
_A_CHIFFRE_OU_CAPITALE = re.compile(r"[0-9]|[A-ZÀ-ÖØ-Þ]")
_CRENEAU = re.compile(
    r"^(?P<jour>[^:]+) : (?P<salle>.+?) réservée de "
    r"(?P<debut>\d+ h \d+) à (?P<fin>\d+ h \d+) pour (?P<objet>.+)$")


def _sur_mots_concernes(texte, transforme):
    """Applique `transforme(mot)` aux seuls mots qui contiennent un chiffre ou
    une capitale ; les espaces et les sauts de ligne restent intacts."""
    def f(m):
        mot = m.group(0)
        return transforme(mot) if _A_CHIFFRE_OU_CAPITALE.search(mot) else mot
    return _MOT.sub(f, texte)


def ocr_zero(texte, rng):
    table = {ord("0"): "O", ord("O"): "0"}
    return _sur_mots_concernes(texte, lambda m: m.translate(table))


def ocr_un(texte, rng):
    def f(mot):
        sortie = []
        for c in mot:
            if c == "1":
                sortie.append(rng.choice("lI"))
            elif c in "lI":
                sortie.append("1")
            else:
                sortie.append(c)
        return "".join(sortie)
    return _sur_mots_concernes(texte, f)


def ligne_vide(texte, rng):
    lignes = texte.split("\n")
    if len(lignes) < 2:
        return texte
    i = rng.randrange(1, len(lignes))  # avant la ligne i
    return "\n".join(lignes[:i] + [""] + lignes[i:])


def coupure_60(texte, rng):
    sortie = []
    for ligne in texte.split("\n"):
        if len(ligne) <= 60:
            sortie.append(ligne)
        else:
            sortie.extend(textwrap.wrap(
                ligne, width=60, break_long_words=False,
                break_on_hyphens=False))
    return "\n".join(sortie)


def mise_en_tableau(texte):
    """Forme tabulaire d'un planning de salles ; `None` si le texte n'en est
    pas un (une ligne de créneau non reconnue empêche la conversion)."""
    lignes = texte.split("\n")
    creneaux = [_CRENEAU.match(l) for l in lignes]
    if not any(creneaux):
        return None
    sortie = []
    en_tete_mis = False
    for ligne, m in zip(lignes, creneaux):
        if m is None:
            sortie.append(ligne)
            continue
        if not en_tete_mis:
            sortie.append("Jour | Lieu | Début | Fin | Objet")
            sortie.append("--- | --- | --- | --- | ---")
            en_tete_mis = True
        sortie.append(" | ".join(m.group(k) for k in
                                 ("jour", "salle", "debut", "fin", "objet")))
    return "\n".join(sortie)


def retire_barres(tableau):
    """Barres remplacées par trois espaces, ligne de séparation supprimée : les
    cellules restent séparées par trois espaces, comme dans un tableau dont la
    grille a été perdue."""
    sortie = []
    for ligne in tableau.split("\n"):
        if re.fullmatch(r"[-| ]+", ligne):
            continue
        sortie.append(re.sub(r" ?\| ?", "   ", ligne))
    return "\n".join(sortie)


def tableau_sans_barres(texte, rng):
    t = mise_en_tableau(texte)
    return texte if t is None else retire_barres(t)


def sans_accents(texte, rng):
    texte = texte.replace("œ", "oe").replace("Œ", "OE")
    nfd = unicodedata.normalize("NFD", texte)
    return "".join(c for c in nfd if not unicodedata.combining(c))


TRANSFORMATIONS = {
    "ocr_zero": ocr_zero,
    "ocr_un": ocr_un,
    "ligne_vide": ligne_vide,
    "coupure_60": coupure_60,
    "tableau_sans_barres": tableau_sans_barres,
    "sans_accents": sans_accents,
}


def abime(documents, condition, seed):
    """Documents abîmés pour une condition. Un générateur aléatoire par
    condition, dérivé de la graine : l'ajout d'une condition ne change pas les
    autres."""
    rng = random.Random(f"{seed}-{condition}")
    f = TRANSFORMATIONS[condition]
    sortie = []
    for d in documents:
        texte = f(d["text"], rng)
        sortie.append({
            "id": d["id"], "text": texte, "entities": [],
            "famille": d.get("famille"), "source": f"temoin_ocr_{condition}",
            "modifie": texte != d["text"],
        })
    return sortie


ORDRE_CUMUL = ("tableau_sans_barres", "ocr_zero", "ocr_un", "sans_accents",
               "coupure_60", "ligne_vide")

# Trois triplets choisis pour leur réalisme : (1) le cas décrit par la fiche
# P2-330, un texte sans accents, avec « l » lus « 1 » et recoupé à 60 colonnes ;
# (2) tous les défauts de caractères ensemble ; (3) un planning dont la grille
# est perdue, sans accents et recoupé.
TRIPLETS = (("ocr_un", "sans_accents", "coupure_60"),
            ("ocr_zero", "ocr_un", "sans_accents"),
            ("tableau_sans_barres", "sans_accents", "coupure_60"))


def ordonne(conditions):
    """Conditions rangées dans l'ordre fixe d'application ; refuse une
    condition inconnue ou répétée."""
    if len(set(conditions)) != len(conditions):
        raise ValueError("condition répétée dans le cumul")
    inconnues = [c for c in conditions if c not in ORDRE_CUMUL]
    if inconnues:
        raise ValueError("condition inconnue : " + ", ".join(inconnues))
    return tuple(c for c in ORDRE_CUMUL if c in conditions)


COMBINAISONS = tuple(
    ["+".join(ordonne(p)) for p in itertools.combinations(CONDITIONS, 2)]
    + ["+".join(ordonne(t)) for t in TRIPLETS])


def abime_cumul(documents, conditions, seed):
    """Documents abîmés par plusieurs conditions appliquées l'une après
    l'autre, dans l'ordre fixe `ORDRE_CUMUL`."""
    ordre = ordonne(tuple(conditions))
    nom = "+".join(ordre)
    rng = random.Random(f"{seed}-{nom}")
    sortie = []
    for d in documents:
        texte = d["text"]
        for c in ordre:
            texte = TRANSFORMATIONS[c](texte, rng)
        sortie.append({
            "id": d["id"], "text": texte, "entities": [],
            "famille": d.get("famille"), "source": f"temoin_ocr_{nom}",
            "modifie": texte != d["text"],
        })
    return sortie


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--temoin", required=True,
                    help="JSONL du témoin propre (P2-246)")
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--cumul", action="store_true",
                    help="écrit aussi les 15 paires et 3 triplets (P2-330)")
    a = ap.parse_args()
    documents = [json.loads(l) for l in
                 Path(a.temoin).read_text(encoding="utf-8").splitlines()
                 if l.strip()]
    if any(d.get("entities") for d in documents):
        raise SystemExit("ÉCHEC : le témoin annote des entités ; ce n'est pas "
                         "un témoin sans donnée personnelle.")
    out = Path(a.out_dir)
    out.mkdir(parents=True, exist_ok=True)
    for c in CONDITIONS:
        docs = abime(documents, c, a.seed)
        with open(out / f"{c}.jsonl", "w", encoding="utf-8") as f:
            for d in docs:
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
        print(f"{c} : {len(docs)} documents, "
              f"{sum(d['modifie'] for d in docs)} modifiés")
    if a.cumul:
        for nom in COMBINAISONS:
            docs = abime_cumul(documents, nom.split("+"), a.seed)
            with open(out / f"{nom}.jsonl", "w", encoding="utf-8") as f:
                for d in docs:
                    f.write(json.dumps(d, ensure_ascii=False) + "\n")
            print(f"{nom} : {len(docs)} documents, "
                  f"{sum(d['modifie'] for d in docs)} modifiés")


if __name__ == "__main__":
    main()
