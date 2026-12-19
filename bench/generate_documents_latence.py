#!/usr/bin/env python3
"""Documents synthétiques de 1, 5, 20 et 50 pages en .txt, .docx et .pdf (P2-758).

But : mesurer la latence de bout en bout de la démo selon la taille et le
format (`bench/mesure_latence_demo.sh`). Les trois formats d'une même taille
portent **exactement les mêmes lignes** : seule la lecture du format change.

Une « page » = 48 lignes d'environ 90 caractères (9 pt en PDF, un paragraphe
par ligne en .docx, une ligne en .txt). Une ligne sur trois porte une donnée
inventée (civilité + nom, NIR à clé calculée, téléphone, courriel, adresse,
date de naissance) ; les autres sont des phrases neutres.

Bibliothèque standard seulement. Sortie reproductible octet pour octet pour
une graine donnée. Aucune donnée réelle : noms, villes, numéros inventés
(les clés de NIR sont calculées, jamais copiées).

Usage :
    python3 bench/generate_documents_latence.py --out DOSSIER [--seed 42]
"""

import argparse
import os
import random
import sys
import zipfile
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generate_pdfs_sains import Pdf, _esc  # noqa: E402

SEED = 42
TAILLES = (1, 5, 20, 50)
LIGNES_PAR_PAGE = 48

NOMS = ["Valmont", "Quentrec", "Bertillon", "Zorglub", "Marvant", "Tolbiac",
        "Fergale", "Duvrain", "Salcourt", "Pernolet", "Aubrevil", "Kerhoal"]
PRENOMS = ["Hector", "Armelle", "Norbert", "Ysaline", "Gaspard", "Odile",
           "Clovis", "Maelle", "Firmin", "Leonie", "Aurelien", "Solene"]
VILLES = [("25000", "Besancon"), ("39100", "Dole"), ("70000", "Vesoul"),
          ("90000", "Belfort"), ("25200", "Montbeliard")]
VOIES = ["rue des Lilas", "avenue de la Gare", "impasse du Moulin",
         "chemin des Pres", "place de la Mairie"]
MOTS = ("patient suivi consultation compte rendu traitement poursuivi "
        "evolution favorable rendez vous prevu semaine prochaine bilan "
        "sanguin normal tension arterielle stable sommeil correct appetit "
        "conserve autonomie partielle aide domicile famille presente "
        "equipe reunion projet accompagnement atelier journee").split()


def _nir(rng):
    """NIR à clé calculée (97 - n mod 97), département 25 à 90."""
    sexe = rng.choice("12")
    corps = "%s%02d%02d%s%03d%03d" % (
        sexe, rng.randint(40, 99), rng.randint(1, 12),
        rng.choice(["25", "39", "70", "90"]), rng.randint(1, 600),
        rng.randint(1, 900))
    cle = 97 - int(corps) % 97
    return "%s %s %s %s %s %s %02d" % (
        corps[0], corps[1:3], corps[3:5], corps[5:7], corps[7:10],
        corps[10:13], cle)


def _tel(rng):
    return "0%d %02d %02d %02d %02d" % (
        rng.choice([3, 6, 7]), rng.randint(0, 99), rng.randint(0, 99),
        rng.randint(0, 99), rng.randint(0, 99))


def _ligne_donnee(rng):
    nom, prenom = rng.choice(NOMS), rng.choice(PRENOMS)
    civ = rng.choice(["Mme", "M."])
    cp, ville = rng.choice(VILLES)
    forme = rng.randint(0, 5)
    if forme == 0:
        return "%s %s %s est suivi(e) depuis le debut de l'annee." % (
            civ, prenom, nom.upper())
    if forme == 1:
        return "Numero de securite sociale : %s." % _nir(rng)
    if forme == 2:
        return "Telephone du contact : %s." % _tel(rng)
    if forme == 3:
        return "Courriel : %s.%s@exemple.invalid." % (
            prenom.lower(), nom.lower())
    if forme == 4:
        return "Adresse : %d %s, %s %s." % (
            rng.randint(1, 80), rng.choice(VOIES), cp, ville)
    return "%s %s, nee le %02d/%02d/%d." % (
        prenom, nom.upper(), rng.randint(1, 28), rng.randint(1, 12),
        rng.randint(1935, 1990))


def _ligne_neutre(rng):
    mots = [rng.choice(MOTS) for _ in range(rng.randint(10, 16))]
    return (" ".join(mots)).capitalize() + "."


def lignes(pages, seed):
    """Lignes du document de [pages] pages : sous-graine fixe par taille."""
    rng = random.Random("%d:%d" % (seed, pages))
    out = []
    for i in range(pages * LIGNES_PAR_PAGE):
        out.append(_ligne_donnee(rng) if i % 3 == 0 else _ligne_neutre(rng))
    return out


def en_txt(ls):
    return ("\n".join(ls) + "\n").encode("utf-8")


def _xml(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def en_docx(ls):
    corps = []
    for i, l in enumerate(ls):
        saut = ('<w:r><w:br w:type="page"/></w:r>'
                if i and i % LIGNES_PAR_PAGE == 0 else "")
        corps.append("<w:p>%s<w:r><w:t xml:space=\"preserve\">%s</w:t></w:r>"
                     "</w:p>" % (saut, _xml(l)))
    doc = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
           '<w:document xmlns:w="http://schemas.openxmlformats.org/'
           'wordprocessingml/2006/main"><w:body>%s</w:body></w:document>'
           % "".join(corps))
    ct = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/'
          'content-types"><Default Extension="rels" ContentType="application/'
          'vnd.openxmlformats-package.relationships+xml"/><Default '
          'Extension="xml" ContentType="application/xml"/><Override '
          'PartName="/word/document.xml" ContentType="application/vnd.'
          'openxmlformats-officedocument.wordprocessingml.document.main+xml"'
          '/></Types>')
    rels = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/'
            '2006/relationships"><Relationship Id="rId1" Type="http://'
            'schemas.openxmlformats.org/officeDocument/2006/relationships/'
            'officeDocument" Target="word/document.xml"/></Relationships>')
    import io
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        for nom, contenu in (("[Content_Types].xml", ct), ("_rels/.rels", rels),
                             ("word/document.xml", doc)):
            info = zipfile.ZipInfo(nom, date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, contenu)
    return buf.getvalue()


def en_pdf(ls):
    pdf = Pdf()
    for debut in range(0, len(ls), LIGNES_PAR_PAGE):
        out = ["BT /F1 9 Tf 11 TL 50 800 Td"]
        for l in ls[debut:debut + LIGNES_PAR_PAGE]:
            out.append("(%s) '" % _esc(l))
        out.append("ET")
        pdf.page("\n".join(out) + "\n")
    return pdf.fin()


def build_all(seed=SEED):
    """{nom de fichier: octets}, nommés `<pages>p.<format>`."""
    res = {}
    for p in TAILLES:
        ls = lignes(p, seed)
        res["%dp.txt" % p] = en_txt(ls)
        res["%dp.docx" % p] = en_docx(ls)
        res["%dp.pdf" % p] = en_pdf(ls)
    return res


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--out", required=True)
    ap.add_argument("--seed", type=int, default=SEED)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    for nom, octets in sorted(build_all(a.seed).items()):
        with open(os.path.join(a.out, nom), "wb") as f:
            f.write(octets)
    print("%d documents écrits dans %s (graine %d)" % (
        len(TAILLES) * 3, a.out, a.seed))


if __name__ == "__main__":
    main()
