#!/usr/bin/env python3
"""Simulation P2-1019 : ce que masquerait en plus une option « masquage étendu ».

Règles candidates en expressions régulières, appliquées aux corpus existants et
ajoutées à ce que le moteur masque déjà. Ce n'est pas une implémentation (ni
résolveur, ni dossier, ni restauration) et aucun détecteur n'est modifié.

    python3 bench/simule_masquage_etendu.py CORPUS PREDICTIONS [--cas FICHIER]

PREDICTIONS vient de `bench/run_spans_reglages.dart` (réglage « defaut »).
La sortie ne porte que des comptes ; `--cas` écrit les mots trouvés par chaque
règle (corpus synthétiques) pour les relire.
"""

import argparse
import csv
import gzip
import json
import re
import unicodedata
from pathlib import Path

COMMUNES_CSV = (Path(__file__).resolve().parents[1]
                / "packages/ecluse_reference/assets/geo_communes.csv.gz")

_MOIS = (r"(?:janvier|février|fevrier|mars|avril|mai|juin|juillet|août|aout|"
         r"septembre|octobre|novembre|décembre|decembre)")
_B, _F = r"(?<![\w/.\-:])", r"(?![\w/:]|[.\-]\d)"
_AN = r"(?:19|20)\d{2}"

# Pays et grandes aires, liste fermée : le référentiel n'en porte pas.
PAYS = (
    "France Allemagne Belgique Suisse Luxembourg Italie Espagne Portugal "
    "Angleterre Irlande Pologne Roumanie Russie Ukraine Turquie Grèce Maroc "
    "Algérie Tunisie Sénégal Mali Cameroun Congo Madagascar Comores Haïti "
    "Chine Vietnam Inde Japon Syrie Afghanistan Liban Brésil Canada"
).split()

_MAJ = r"[A-ZÀ-ÖØ-ÞŒ][\w'’\-]*"
_SUITE = rf"{_MAJ}(?:[ \u00A0](?:(?:de|du|des|la|le|les|et|d['’]|l['’])[ \u00A0]?)*{_MAJ}){{0,4}}"
_FORME = r"(?:SARL|SAS|SASU|SA|SCI|EURL|SNC|SELARL|SCM|SCP|GIE)"
_INTRO = (r"(?:[Ss]ociété|[Aa]ssociation|[Ff]ondation|[Ee]ntreprise|[Cc]abinet|"
          r"[Gg]roupe|[Ll]aboratoire|[Mm]utuelle|[Cc]oopérative|[Éé]tablissements)")

REGLES = {
    "date complète": [
        rf"{_B}\d{{1,2}}([/.\-])\d{{1,2}}\1(?:{_AN}|\d{{2}}){_F}",
        rf"{_B}{_AN}-\d{{2}}-\d{{2}}{_F}",
        rf"(?i)(?<!\w)(?:1er|\d{{1,2}})[ \u00A0]{_MOIS}(?:[ \u00A0]{_AN})?(?!\w)",
        rf"(?i)(?<!\w){_MOIS}[ \u00A0]{_AN}(?!\w)",
    ],
    "date courte (jj/mm)": [
        rf"{_B}(?:0?[1-9]|[12]\d|3[01])/(?:0[1-9]|1[0-2]|[1-9]){_F}",
    ],
    "heure": [
        r"(?<![\w/.])(?:[01]?\d|2[0-3])[ \u00A0]?[hH](?:[0-5]\d)?(?![\w/])",
        r"(?<![\w/.:])(?:[01]?\d|2[0-3]):[0-5]\d(?![\w:])",
    ],
    "organisation : forme juridique": [
        rf"(?<!\w){_FORME}[ \u00A0]{_SUITE}",
        rf"{_SUITE}[ \u00A0]{_FORME}(?!\w)",
    ],
    "organisation : introducteur": [
        rf"(?<!\w){_INTRO}[ \u00A0](?:(?:de|du|des|la|le|les|d['’]|l['’])[ \u00A0]?)*(?P<nom>{_SUITE})",
    ],
    "pays": [rf"(?<!\w)(?:{'|'.join(PAYS)})(?!\w)"],
}


def normalise(nom):
    s = unicodedata.normalize("NFD", nom)
    s = "".join(c for c in s if not unicodedata.combining(c)).upper()
    return re.sub(r"[\-'’ \u00A0]+", " ", s).strip()


def communes():
    with gzip.open(COMMUNES_CSV, "rt", encoding="utf-8") as f:
        return {ligne["NORM"] for ligne in csv.DictReader(f, delimiter=";")}


_CANDIDAT = re.compile(
    rf"(?<![\w'’\-]){_MAJ}(?:(?:[ \u00A0\-](?:(?:de|du|des|la|le|les|sur|sous|en|aux)"
    rf"[ \u00A0\-])*|['’]){_MAJ}){{0,4}}")
_PREPOSITION = re.compile(
    r"(?:(?<!\w)(?:à|À|de|vers|sur|depuis|près de|commune de|mairie de)[ \u00A0]+|"
    r"(?<!\w)\d{5}[ \u00A0]+)$")


def lieux(texte, liste, apres_preposition):
    """Communes du référentiel écrites avec une majuscule (la suite entière,
    puis ses débuts : « Besançon Nord » donne « Besançon »)."""
    for m in _CANDIDAT.finditer(texte):
        if apres_preposition and not _PREPOSITION.search(texte[:m.start()]):
            continue
        fins = [x.end() for x in re.finditer(r"[\w'’]+", m.group())]
        for fin in reversed(fins):
            if normalise(m.group()[:fin]) in liste:
                yield m.start(), m.start() + fin
                break


def trouve(texte, liste):
    """{famille: [(début, fin)]}."""
    r = {}
    for famille, motifs in REGLES.items():
        r[famille] = []
        for motif in motifs:
            for m in re.finditer(motif, texte):
                g = "nom" if "nom" in m.re.groupindex else 0
                r[famille].append((m.start(g), m.end(g)))
    r["commune : tout mot à majuscule"] = list(lieux(texte, liste, False))
    r["commune : après préposition ou code postal"] = list(
        lieux(texte, liste, True))
    return r


def _lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(ligne) for ligne in f if ligne.strip()]


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("corpus")
    p.add_argument("predictions")
    p.add_argument("--cas")
    a = p.parse_args(argv)
    docs, liste = _lit(a.corpus), communes()
    preds = {d["id"]: d for d in _lit(a.predictions)}
    total_mots = sum(len(d["text"].split()) for d in docs)
    comptes, cas = {}, []
    for d in docs:
        t = d["text"]
        deja = {i for _, x, y in preds[d["id"]]["defaut"] for i in range(x, y)}
        for famille, empans in trouve(t, liste).items():
            c = comptes.setdefault(famille, [0, 0, 0, 0])
            pris, en_plus = set(), False
            for x, y in sorted(empans, key=lambda e: (e[0], -e[1])):
                if set(range(x, y)) & pris:
                    continue
                pris |= set(range(x, y))
                c[0] += 1
                if set(range(x, y)) <= deja:
                    continue
                en_plus = True
                c[1] += 1
                c[2] += len(t[x:y].split())
                cas.append({"famille": famille, "trouve": t[x:y],
                            "autour": t[max(0, x - 30):y + 20]})
            c[3] += en_plus
    print(f"documents : {len(docs)} ; mots : {total_mots}")
    for famille, (n, plus, mots, touches) in comptes.items():
        print(f"{famille} : trouvées {n} ; en plus du moteur {plus} ; "
              f"mots en plus {mots} ({100 * mots / total_mots:.2f} %) ; "
              f"documents touchés {touches}")
    if a.cas:
        with open(a.cas, "w", encoding="utf-8") as f:
            for un in cas:
                f.write(json.dumps(un, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
