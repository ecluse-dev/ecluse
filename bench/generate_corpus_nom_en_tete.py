#!/usr/bin/env python3
"""Corpus « nom masqué sous un en-tête, mention seule plus loin » (P2-830).

Question (constat § 5 de `agent/specs/P2-828.md`) : un nom masqué sous un en-tête
« Nom » d'un tableau rattrape-t-il le même nom écrit seul plus loin
(« Vu Allard hier. ») ? Le rattrapage de `LIMITES.md` § 5.4 ne part que d'une
mention « certaine » (civilité, ou prénom et nom ensemble).

Mesure seulement : rien n'est corrigé. Fichiers synthétiques (noms de famille
inventés, absents du référentiel de noms de `generate_corpus.py`, graine
fixe). Chaque document porte UNE mention d'origine et UNE phrase qui cite le nom
seul, sur sa propre ligne, séparée par une ligne vide.

Conditions (axe `origine`) :
- `tableau`  : en-tête « Nom » / « Prénom » puis une ligne « Allard Lucienne »,
  en trois formats (`txt` à tabulations, `csv` à virgules, `xlsx`) ;
- `tableau_prenom_nom` : même tableau, colonne unique « Nom Prénom » dans une
  cellule (prénom puis nom) : mention « certaine » dans un tableau ;
- `civilite` : « Mme Allard est venue. » (comparaison demandée) ;
- `prenom_nom` : « Lucienne Allard est venue. » ;
- `aucune`   : pas de mention d'origine (borne basse : ce que la détection seule
  fait de « Vu Allard hier. »).
Axe `phrase` : `sans_civilite` (« Vu Allard hier. ») ou `avec_civilite`
(« Vu Mme Allard hier. », qui se masque sans rattrapage : témoin).

Usage :
    python3 bench/generate_corpus_nom_en_tete.py --n 200 --seed 42 \\
        --out bench/flou/nom_en_tete
Écrit `<out>/fichiers/*` et `<out>/manifeste.jsonl`.
"""

import argparse
import json
import os
import random
import zipfile

NOMS = ["Allard", "Bellanger", "Cordier", "Dufresne", "Estève", "Fauvel",
        "Gaillard", "Hamelin", "Jacquot", "Lemaire", "Maillard", "Noblet",
        "Ollivier", "Pelletier", "Quentin", "Rivière", "Sauvage", "Tessier",
        "Vasseur", "Yvon", "Aubert", "Barbier", "Chevalier", "Delorme",
        "Evrard", "Ferrand", "Granger", "Humbert", "Lacombe", "Mercier"]
PRENOMS = ["Lucienne", "Armand", "Odette", "Gaspard", "Mireille", "Rémi",
           "Solène", "Thibault", "Colette", "Gilbert", "Hélène", "Noël",
           "Josiane", "Ludovic", "Monique", "Sylvain"]
CIVILITES = ["M.", "Mme"]
SUITES = ["hier", "ce matin", "lundi", "cet après-midi"]

ORIGINES = ["tableau", "tableau_prenom_nom", "civilite", "prenom_nom", "aucune"]
FORMATS_TABLEAU = ["txt", "csv", "xlsx"]
PHRASES = ["sans_civilite", "avec_civilite"]


def _xlsx(lignes):
    """Classeur minimal, non compressé, une feuille « F1 », chaînes en ligne."""
    ns = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    rel = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
    pk = "http://schemas.openxmlformats.org/package/2006/relationships"

    def esc(s):
        return (s.replace("&", "&amp;").replace("<", "&lt;")
                .replace(">", "&gt;"))

    rows = []
    for i, cellules in enumerate(lignes, 1):
        cs = "".join(
            f'<c r="{chr(65 + j)}{i}" t="inlineStr"><is><t>{esc(v)}</t></is></c>'
            for j, v in enumerate(cellules) if v != "")
        rows.append(f'<row r="{i}">{cs}</row>')
    parties = {
        "[Content_Types].xml": "<Types/>",
        "_rels/.rels": f'<Relationships xmlns="{pk}"><Relationship Id="rId1" '
                       f'Type="{rel}/officeDocument" Target="xl/workbook.xml"/>'
                       "</Relationships>",
        "xl/workbook.xml": f'<workbook xmlns="{ns}" xmlns:r="{rel}"><sheets>'
                           '<sheet name="F1" sheetId="1" r:id="rId0"/></sheets>'
                           "</workbook>",
        "xl/_rels/workbook.xml.rels":
            f'<Relationships xmlns="{pk}"><Relationship Id="rId0" '
            f'Type="{rel}/worksheet" Target="worksheets/sheet1.xml"/>'
            "</Relationships>",
        "xl/worksheets/sheet1.xml":
            f'<worksheet xmlns="{ns}"><sheetData>{"".join(rows)}</sheetData>'
            "</worksheet>",
    }
    return parties


def ecrit_xlsx(chemin, lignes):
    with zipfile.ZipFile(chemin, "w", zipfile.ZIP_STORED) as z:
        for nom, contenu in _xlsx(lignes).items():
            z.writestr(nom, contenu)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=200)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    rng = random.Random(a.seed)
    os.makedirs(os.path.join(a.out, "fichiers"), exist_ok=True)
    manifeste = []

    def cellules():
        for origine in ORIGINES:
            formats = (FORMATS_TABLEAU if origine.startswith("tableau")
                       else ["txt"])
            for fmt in formats:
                for phrase in PHRASES:
                    yield origine, fmt, phrase

    for origine, fmt, phrase in cellules():
        for k in range(a.n):
            nom = rng.choice(NOMS)
            prenom = rng.choice(PRENOMS)
            civ = rng.choice(CIVILITES)
            suite = rng.choice(SUITES)
            vu = (f"Vu {civ} {nom} {suite}." if phrase == "avec_civilite"
                  else f"Vu {nom} {suite}.")
            doc_id = f"{origine}_{fmt}_{phrase}_{k:03d}"
            if origine == "tableau":
                lignes = [["Nom", "Prénom"], [nom, prenom], [""], [vu]]
            elif origine == "tableau_prenom_nom":
                lignes = [["Nom Prénom"], [f"{nom} {prenom}"], [""], [vu]]
            elif origine == "civilite":
                lignes = [[f"{civ} {nom} est venue."], [""], [vu]]
            elif origine == "prenom_nom":
                lignes = [[f"{prenom} {nom} est venue."], [""], [vu]]
            else:
                lignes = [["Compte rendu du jour."], [""], [vu]]
            chemin = os.path.join(a.out, "fichiers", f"{doc_id}.{fmt}")
            if fmt == "xlsx":
                ecrit_xlsx(chemin, lignes)
            else:
                sep = "\t" if fmt == "txt" else ","
                with open(chemin, "w", encoding="utf-8", newline="\n") as f:
                    f.write("\n".join(sep.join(c) for c in lignes) + "\n")
            manifeste.append({
                "id": doc_id, "fichier": os.path.abspath(chemin),
                "origine": origine, "format": fmt, "phrase": phrase,
                "nom": nom, "vu": vu,
                "nom_origine": None if origine == "aucune" else nom,
            })
    with open(os.path.join(a.out, "manifeste.jsonl"), "w",
              encoding="utf-8") as f:
        for m in manifeste:
            f.write(json.dumps(m, ensure_ascii=False) + "\n")
    print(f"{len(manifeste)} documents dans {a.out}")


if __name__ == "__main__":
    main()
