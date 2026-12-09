#!/usr/bin/env python3
"""Corpus de P2-479 (mesure ; rien n'est corrigé) : la colonne « Date » nue
d'un tableau, lue par le chemin tableau d'`ecluse_ingest`.

P2-470 a mesuré la colonne « Date » nue sur du **texte brut** : 300/300 en
clair. Ici, le même tableau est écrit en quatre formats de fichier et passe
par `ingestFile` puis `Ecluse.redact` : `.csv`, `.tsv`, `.html` (lus comme
texte brut par `ecluse_ingest`) et `.docx` (tableau Word : cellules séparées
par des tabulations, lignes par des retours à la ligne).

Groupes :
- `colonne_nue` : en-tête « Date » seul (3 dispositions) ; dates 2019-2026 ;
- `temoin_naissance` : en-tête « Date de naissance », dates 1930-2008, qui
  doivent être masquées : sans ce témoin, un 100 % en clair pourrait venir du
  chemin et non de la règle sur les colonnes « Date » nues.

Trois lignes par tableau, noms inventés, graine fixe, aucune horloge. Les
fichiers vont dans `--outdir` (non versionné) ; le manifeste dit, pour chaque
fichier, les dates écrites.

Usage :
    python3 bench/generate_corpus_tableaux_dates.py --n 50 --seed 42 \\
        --outdir bench/qi/tableaux_dates
"""

import argparse
import datetime
import html
import json
import os
import random
import zipfile

MOIS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet",
        "août", "septembre", "octobre", "novembre", "décembre"]
FORMES = ["numerique", "lettres", "iso"]
NOMS = ["Quenelle Zorglub", "Varenne Camille", "Duplessis Noé",
        "Marchetti Inès", "Lefranc Hugo"]
SERVICES = ["Accueil", "Atelier", "Hébergement", "Secrétariat"]
DISPOSITIONS = {  # nom -> (en-tête, index de la colonne date)
    "date_en_tete": (["Date", "Motif", "Service"], 0),
    "date_au_milieu": (["Dossier", "Date", "Service"], 1),
    "date_en_fin": (["Dossier", "Service", "Date"], 2),
}
FORMATS = ["csv", "tsv", "html", "docx"]


def ecrit(d, forme):
    if forme == "numerique":
        return f"{d.day:02d}/{d.month:02d}/{d.year}"
    if forme == "lettres":
        j = "1er" if d.day == 1 else str(d.day)
        return f"{j} {MOIS[d.month - 1]} {d.year}"
    return f"{d.year}-{d.month:02d}-{d.day:02d}"


def tableau(rng, groupe, disposition, i):
    if groupe == "temoin_naissance":
        entete, idx = ["Nom", "Date de naissance", "Service"], 1
        annees = (1930, 2008)
    else:
        entete, idx = DISPOSITIONS[disposition]
        annees = (2019, 2026)
    lignes, dates = [], []
    for k in range(3):
        d = datetime.date(rng.randint(*annees), rng.randint(1, 12),
                          rng.randint(1, 28))
        s = ecrit(d, FORMES[(i + k) % len(FORMES)])
        dates.append(s)
        autre = {"Date": s, "Motif": rng.choice(["Contrôle", "Visite", "Bilan"]),
                 "Service": rng.choice(SERVICES),
                 "Dossier": str(1000 + i * 3 + k),
                 "Nom": rng.choice(NOMS),
                 "Date de naissance": s}
        lignes.append([autre[c] for c in entete])
    return entete, lignes, dates


def en_csv(entete, lignes, sep):
    return "\n".join(sep.join(r) for r in [entete] + lignes) + "\n"


def en_html(entete, lignes):
    def tr(r, t):
        return "<tr>" + "".join(f"<{t}>{html.escape(c)}</{t}>" for c in r) + "</tr>"
    return ("<table>" + tr(entete, "th") + "".join(tr(r, "td") for r in lignes)
            + "</table>\n")


def en_docx(chemin, entete, lignes):
    def tc(c):
        return f"<w:tc><w:p><w:r><w:t>{html.escape(c)}</w:t></w:r></w:p></w:tc>"

    def tr(r):
        return "<w:tr>" + "".join(tc(c) for c in r) + "</w:tr>"
    corps = ("<w:tbl>" + tr(entete) + "".join(tr(r) for r in lignes)
             + "</w:tbl><w:p/>")
    doc = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
           '<w:document xmlns:w="http://schemas.openxmlformats.org/'
           'wordprocessingml/2006/main"><w:body>' + corps + "</w:body>"
           "</w:document>")
    ct = ('<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.'
          'openxmlformats.org/package/2006/content-types"><Default Extension='
          '"rels" ContentType="application/vnd.openxmlformats-package.'
          'relationships+xml"/><Default Extension="xml" ContentType="'
          'application/xml"/><Override PartName="/word/document.xml" '
          'ContentType="application/vnd.openxmlformats-officedocument.'
          'wordprocessingml.document.main+xml"/></Types>')
    rels = ('<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="'
            'http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/'
            'officeDocument/2006/relationships/officeDocument" '
            'Target="word/document.xml"/></Relationships>')
    with zipfile.ZipFile(chemin, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("[Content_Types].xml", ct)
        z.writestr("_rels/.rels", rels)
        z.writestr("word/document.xml", doc)


def construire(n, seed, outdir):
    """`n` tableaux par disposition (3 × n, groupe `colonne_nue`) et `n`
    tableaux du groupe `temoin_naissance`, chacun écrit en 4 formats."""
    rng = random.Random(seed)
    os.makedirs(outdir, exist_ok=True)
    manifeste = []
    plan = [("colonne_nue", d) for d in DISPOSITIONS for _ in range(n)]
    plan += [("temoin_naissance", "naissance")] * n
    for i, (groupe, disp) in enumerate(plan):
        entete, lignes, dates = tableau(rng, groupe, disp, i)
        for fmt in FORMATS:
            nom = f"t{i:04d}.{fmt}"
            p = os.path.join(outdir, nom)
            if fmt == "csv":
                open(p, "w", encoding="utf-8", newline="").write(
                    en_csv(entete, lignes, ";"))
            elif fmt == "tsv":
                open(p, "w", encoding="utf-8", newline="").write(
                    en_csv(entete, lignes, "\t"))
            elif fmt == "html":
                open(p, "w", encoding="utf-8").write(en_html(entete, lignes))
            else:
                en_docx(p, entete, lignes)
            manifeste.append({"id": f"t{i:04d}-{fmt}", "tableau": f"t{i:04d}",
                              "groupe": groupe, "disposition": disp,
                              "format": fmt, "fichier": p, "dates": dates})
    return manifeste


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=50)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--outdir", required=True)
    a = ap.parse_args()
    m = construire(a.n, a.seed, a.outdir)
    chemin = os.path.join(a.outdir, "manifeste.jsonl")
    with open(chemin, "w", encoding="utf-8") as f:
        for e in m:
            f.write(json.dumps(e, ensure_ascii=False) + "\n")
    print(f"{len(m)} fichiers -> {chemin}")


if __name__ == "__main__":
    main()
