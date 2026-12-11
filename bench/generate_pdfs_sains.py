#!/usr/bin/env python3
"""PDF **sains** synthétiques pour mesurer le coût de lecture (P2-547).

But : comparer le temps et la mémoire de `ingestFile` sur `main` avant
P2-502 et sur `main` à jour (P2-502, P2-503, P2-535 et suivantes ajoutent des
mesures avant lecture). Le critère est celui de la décision 100 : chaque
document sans piège coûte au plus 2 × la référence, ou au plus 300 ms de
plus. Un refus motivé d'un document sain est un écart à lister.

« Sain » veut dire : structures qu'un logiciel ordinaire produit (texte
dense, plusieurs pages, formulaires réutilisés, polices Type3 bitmap ou
vectorielles, tableaux tracés, images, motifs, masques souples, flux de
contenu multiples, tables `/ToUnicode`), à des tailles réalistes et jusqu'à
des tailles fortes mais plausibles. Aucun piège : pas de cycle, pas de
bombe de décompression, pas de lexème inutile répété.

Bibliothèque standard uniquement. Sortie reproductible octet pour octet
pour une graine donnée (zlib de la bibliothèque standard, niveau fixé).
Aucune donnée réelle : noms, villes et numéros inventés.

Usage :
    python3 bench/generate_pdfs_sains.py --out DOSSIER [--seed 42]
"""

import argparse
import os
import random
import struct
import zlib

SEED = 42

NOMS = ["VALMONT", "QUENTREC", "BERTILLON", "ZORGLUB", "MARVANT", "TOLBIAC",
        "FERGALE", "DUVRAIN", "SALCOURT", "PERNOLET"]
PRENOMS = ["Hector", "Armelle", "Norbert", "Ysaline", "Gaspard", "Odile",
           "Clovis", "Maelle", "Firmin", "Léonie"]
MOTS = ("patient suivi consultation compte rendu traitement poursuivi "
        "evolution favorable rendez vous prevu semaine prochaine bilan "
        "sanguin normal tension arterielle stable sommeil correct appetit "
        "conserve autonomie partielle aide domicile famille presente").split()


def _esc(s: str) -> str:
    return s.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")


class Pdf:
    """Constructeur minimal : objets numérotés, flux Flate, xref."""

    def __init__(self):
        self.objets = [None]  # 1 : catalogue, posé par fin()
        self.flux = [None]
        self.pages = []
        self.helv = self.ajoute(
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica "
            "/Encoding /WinAnsiEncoding >>")

    def ajoute(self, dico, octets=None):
        self.objets.append(dico)
        self.flux.append(octets)
        return len(self.objets)

    def ajoute_flux(self, contenu, extra=""):
        if isinstance(contenu, str):
            contenu = contenu.encode("latin-1")
        z = zlib.compress(contenu, 6)
        return self.ajoute(
            "<< %s /Filter /FlateDecode /Length %d >>" % (extra, len(z)), z)

    def page(self, contenus, polices="", ressources=""):
        if isinstance(contenus, str):
            contenus = [contenus]
        refs = " ".join("%d 0 R" % self.ajoute_flux(c) for c in contenus)
        self.pages.append(self.ajoute(
            "<< /Type /Page /Parent PAGES /MediaBox [0 0 595 842] "
            "/Resources << /Font << /F1 %d 0 R %s >> %s >> "
            "/Contents [%s] >>" % (self.helv, polices, ressources, refs)))

    def fin(self) -> bytes:
        n = len(self.objets) + 1
        self.objets = [o.replace("PAGES", "%d 0 R" % n) if o else o
                       for o in self.objets]
        self.ajoute("<< /Type /Pages /Kids [%s] /Count %d >>" % (
            " ".join("%d 0 R" % p for p in self.pages), len(self.pages)))
        self.objets[0] = "<< /Type /Catalog /Pages %d 0 R >>" % n
        out = bytearray(b"%PDF-1.7\n%\xe2\xe3\xcf\xd3\n")
        offsets = []
        for i, (o, f) in enumerate(zip(self.objets, self.flux)):
            offsets.append(len(out))
            out += ("%d 0 obj\n%s\n" % (i + 1, o)).encode("latin-1")
            if f is not None:
                out += b"stream\n" + f + b"\nendstream\n"
            out += b"endobj\n"
        xref = len(out)
        out += ("xref\n0 %d\n0000000000 65535 f \n" % (len(offsets) + 1)
                ).encode()
        for o in offsets:
            out += ("%010d 00000 n \n" % o).encode()
        out += ("trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n"
                % (len(offsets) + 1, xref)).encode()
        return bytes(out)


def _phrase(rng):
    return " ".join(rng.choice(MOTS) for _ in range(rng.randint(8, 14)))


def _personne(rng):
    return "%s %s" % (rng.choice(NOMS), rng.choice(PRENOMS))


def _entete(rng):
    return ("BT /F1 11 Tf 50 800 Td (Patient : %s) Tj 0 -14 Td "
            "(Medecin : Dr %s) Tj ET\n" % (_personne(rng), _personne(rng)))


def _texte(rng, lignes, taille=9):
    out = ["BT /F1 %d Tf %d TL 50 770 Td" % (taille, taille + 2)]
    for _ in range(lignes):
        out.append("(%s) '" % _esc(_phrase(rng)))
    out.append("ET")
    return "\n".join(out) + "\n"


def _type3_bitmap(pdf, rng, premier=32, n=95):
    """Police bitmap façon TeX : chaque glyphe est une image en ligne."""
    procs, noms = [], []
    for k in range(n):
        donnees = bytes(rng.randrange(256) for _ in range(40))
        g = pdf.ajoute_flux(
            b"600 0 0 0 500 700 d1 q 500 0 0 700 0 0 cm "
            b"BI /W 16 /H 20 /IM true /BPC 1 ID " + donnees + b" EI Q")
        procs.append("/g%d %d 0 R" % (k, g))
        noms.append("/g%d" % k)
    return pdf.ajoute(
        "<< /Type /Font /Subtype /Type3 /FontBBox [0 0 600 700] "
        "/FontMatrix [0.001 0 0 0.001 0 0] /CharProcs << %s >> "
        "/Encoding << /Type /Encoding /Differences [%d %s] >> "
        "/FirstChar %d /LastChar %d /Widths [%s] >>" % (
            " ".join(procs), premier, " ".join(noms), premier,
            premier + n - 1, " ".join(["600"] * n)))


def _type3_vectorielle(pdf, rng, courbes):
    """Police vectorielle : glyphes de [courbes] courbes de Bézier."""
    procs, noms = [], []
    for k in range(26):
        corps = " ".join(
            "%d %d %d %d %d %d c" % tuple(rng.randrange(700) for _ in range(6))
            for _ in range(courbes))
        g = pdf.ajoute_flux("600 0 0 0 600 700 d1 0 0 m %s h f" % corps)
        procs.append("/%s %d 0 R" % (chr(65 + k), g))
        noms.append("/%s" % chr(65 + k))
    return pdf.ajoute(
        "<< /Type /Font /Subtype /Type3 /FontBBox [0 0 600 700] "
        "/FontMatrix [0.001 0 0 0.001 0 0] /CharProcs << %s >> "
        "/Encoding << /Type /Encoding /Differences [65 %s] >> "
        "/FirstChar 65 /LastChar 90 /Widths [%s] >>" % (
            " ".join(procs), " ".join(noms), " ".join(["600"] * 26)))


# --- Polices incorporées synthétiques (P2-563) ---------------------------
#
# Programmes de police construits ici, octet par octet : glyphes faits de
# polygones aléatoires, noms inventés. Ils suivent les formats (TrueType :
# répertoire, sommes de contrôle, `loca` ; CFF : INDEX, Top DICT, Type 2) pour
# que la bibliothèque les lise comme ceux d'un logiciel ordinaire.


def _somme_ttf(octets):
    """Somme de contrôle TrueType (mots de 32 bits, complétés par des 0)."""
    octets = octets + b"\0" * (-len(octets) % 4)
    total = 0
    for k in range(0, len(octets), 4):
        total = (total + int.from_bytes(octets[k:k + 4], "big")) & 0xFFFFFFFF
    return total


def _glyphe_ttf(rng, points):
    """Glyphe simple : un contour de [points] points, sur ou hors courbe."""
    xs = [rng.randrange(50, 550) for _ in range(points)]
    ys = [rng.randrange(0, 700) for _ in range(points)]
    out = struct.pack(">hhhhh", 1, min(xs), min(ys), max(xs), max(ys))
    out += struct.pack(">HH", points - 1, 0)
    out += bytes(1 if k % 3 != 1 else 0 for k in range(points))
    px = py = 0
    dx, dy = [], []
    for x, y in zip(xs, ys):
        dx.append(x - px)
        dy.append(y - py)
        px, py = x, y
    out += struct.pack(">%dh" % points, *dx)
    out += struct.pack(">%dh" % points, *dy)
    return out + b"\0" * (-len(out) % 4)


def _truetype(rng, glyphes, points):
    """Police TrueType de [glyphes] glyphes (0 : .notdef, 1 : espace, puis un
    glyphe par caractère de 33 à 126 en tête), chacun de [points] points.
    `cmap` (3, 1) format 4 pour 32 à 126."""
    corps = [b"", b""] + [_glyphe_ttf(rng, points) for _ in range(glyphes - 2)]
    glyf = b"".join(corps)
    loca, pos = [], 0
    for c in corps:
        loca.append(pos)
        pos += len(c)
    loca.append(pos)
    head = struct.pack(">IIIIHHqqhhhhHHhhh", 0x00010000, 0x00010000, 0,
                       0x5F0F3CF5, 0x000B, 1000, 0, 0, 0, 0, 600, 700, 0, 8,
                       2, 1, 0)
    hhea = struct.pack(">IhhhHhhhhhhhhhhhH", 0x00010000, 800, -200, 0, 600,
                       0, 0, 550, 1, 0, 0, 0, 0, 0, 0, 0, glyphes)
    maxp = struct.pack(">IHHHHHHHHHHHHHH", 0x00010000, glyphes, points, 1,
                       0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0)
    hmtx = struct.pack(">%dH" % (2 * glyphes), *([600, 0] * glyphes))
    # Format 4 : un segment 32..126 → glyphes 1..95, puis 0xFFFF.
    fin_seg = min(126, 32 + glyphes - 2)
    # En-tête : format, longueur (posée plus bas), langue, 2 × segments,
    # searchRange, entrySelector, rangeShift.
    sous = struct.pack(">HHHHHHH", 4, 0, 0, 4, 4, 1, 0)
    sous += struct.pack(">HH", fin_seg, 0xFFFF) + b"\0\0"
    sous += struct.pack(">HH", 32, 0xFFFF)
    sous += struct.pack(">hh", 1 - 32, 1)
    sous += struct.pack(">HH", 0, 0)
    sous = sous[:2] + struct.pack(">H", len(sous)) + sous[4:]
    cmap = struct.pack(">HHHHI", 0, 1, 3, 1, 12) + sous
    post = struct.pack(">IIhhIIIII", 0x00030000, 0, -100, 50, 0, 0, 0, 0, 0)
    name = struct.pack(">HHH", 0, 0, 6)
    tables = {b"cmap": cmap, b"glyf": glyf, b"head": head, b"hhea": hhea,
              b"hmtx": hmtx, b"loca": struct.pack(">%dI" % len(loca), *loca),
              b"maxp": maxp, b"name": name, b"post": post}
    n = len(tables)
    puissance = 1 << (n.bit_length() - 1)
    entete = struct.pack(">IHHHH", 0x00010000, n, puissance * 16,
                         puissance.bit_length() - 1, n * 16 - puissance * 16)
    pos = 12 + 16 * n
    repertoire, donnees = b"", b""
    for tag in sorted(tables):
        t = tables[tag]
        repertoire += struct.pack(">4sIII", tag, _somme_ttf(t), pos, len(t))
        bloc = t + b"\0" * (-len(t) % 4)
        donnees += bloc
        pos += len(bloc)
    police = bytearray(entete + repertoire + donnees)
    # checkSumAdjustment de `head` (somme de la police entière à 0).
    debut_head = 12 + 16 * n + sum(
        len(tables[t]) + (-len(tables[t]) % 4)
        for t in sorted(tables) if t < b"head")
    ajust = (0xB1B0AFBA - _somme_ttf(bytes(police))) & 0xFFFFFFFF
    police[debut_head + 8:debut_head + 12] = struct.pack(">I", ajust)
    return bytes(police)


def _nombre_t2(v):
    """Entier en codage Type 2 (charstring)."""
    if -107 <= v <= 107:
        return bytes([v + 139])
    if 108 <= v <= 1131:
        v -= 108
        return bytes([(v >> 8) + 247, v & 0xFF])
    if -1131 <= v <= -108:
        v = -v - 108
        return bytes([(v >> 8) + 251, v & 0xFF])
    return b"\x1c" + struct.pack(">h", v)


def _index_cff(elements):
    if not elements:
        return b"\0\0"
    offs, pos = [1], 1
    for e in elements:
        pos += len(e)
        offs.append(pos)
    taille = 1 if pos < 0x100 else 2 if pos < 0x10000 else 3 if pos < 0x1000000 else 4
    return (struct.pack(">HB", len(elements), taille) +
            b"".join(o.to_bytes(taille, "big") for o in offs) +
            b"".join(elements))


def _cff(rng, nom, courbes):
    """Police CFF nue (`/FontFile3 /Subtype /Type1C`) : .notdef, espace, puis
    94 glyphes (jeu ISOAdobe, SID 1 à 95 : codes 32 à 126 du codage
    standard), chacun de [courbes] courbes `rrcurveto`."""
    glyphes = [b"\x0e", b"\x0e"]
    for _ in range(94):
        g = _nombre_t2(rng.randrange(50, 300)) + _nombre_t2(rng.randrange(300)) + b"\x15"
        for _ in range(courbes):
            g += b"".join(_nombre_t2(rng.randrange(-120, 121)) for _ in range(6))
            g += b"\x08"
        glyphes.append(g + b"\x0e")
    charstrings = _index_cff(glyphes)
    prive = b""  # Private DICT vide : valeurs par défaut.

    def top(cs, prive_pos):
        # Entiers sur 5 octets (29) : taille fixe, positions calculables.
        def i5(v):
            return b"\x1d" + struct.pack(">i", v)
        # charset 0 (ISOAdobe) et Encoding 0 (standard), explicites.
        return (b"\x8b\x0f\x8b\x10" + i5(cs) + b"\x11" + i5(len(prive)) +
                i5(prive_pos) + b"\x12")

    entete = b"\x01\x00\x04\x04"
    noms = _index_cff([nom.encode()])
    vides = b"\0\0" + b"\0\0"  # String INDEX, Global Subr INDEX
    taille_top = len(_index_cff([top(0, 0)]))
    cs_pos = len(entete) + len(noms) + taille_top + len(vides)
    prive_pos = cs_pos + len(charstrings)
    return (entete + noms + _index_cff([top(cs_pos, prive_pos)]) + vides +
            charstrings + prive)


def _descripteur(pdf, nom, cle, ref):
    return pdf.ajoute(
        "<< /Type /FontDescriptor /FontName /%s /Flags 32 "
        "/FontBBox [0 -200 600 800] /ItalicAngle 0 /Ascent 800 "
        "/Descent -200 /CapHeight 700 /StemV 80 /%s %d 0 R >>" % (
            nom, cle, ref))


def _police_truetype(pdf, rng, nom, points):
    prog = _truetype(rng, 96, points)
    ref = pdf.ajoute_flux(prog, "/Length1 %d" % len(prog))
    d = _descripteur(pdf, nom, "FontFile2", ref)
    return pdf.ajoute(
        "<< /Type /Font /Subtype /TrueType /BaseFont /%s /FirstChar 32 "
        "/LastChar 126 /Widths [%s] /Encoding /WinAnsiEncoding "
        "/FontDescriptor %d 0 R >>" % (nom, " ".join(["600"] * 95), d))


def _police_cff(pdf, rng, nom, courbes):
    ref = pdf.ajoute_flux(_cff(rng, nom, courbes), "/Subtype /Type1C")
    d = _descripteur(pdf, nom, "FontFile3", ref)
    return pdf.ajoute(
        "<< /Type /Font /Subtype /Type1 /BaseFont /%s /FirstChar 32 "
        "/LastChar 126 /Widths [%s] /FontDescriptor %d 0 R >>" % (
            nom, " ".join(["600"] * 95), d))


# Décalage des CID de texte : le caractère c est affiché par le CID c + 256.
_CID_TEXTE = 256


def _police_cid(pdf, rng, nom, glyphes, points):
    """Police Type0 (`/Identity-H`) sur une CIDFontType2 dont la
    `/CIDToGIDMap` est un flux : les CID sont permutés vers les glyphes,
    comme après un sous-ensemble. `/ToUnicode` couvre les CID du texte."""
    prog = _truetype(rng, glyphes, points)
    ref = pdf.ajoute_flux(prog, "/Length1 %d" % len(prog))
    d = _descripteur(pdf, nom, "FontFile2", ref)
    gids = list(range(1, glyphes))
    rng.shuffle(gids)
    table = [0] + gids
    carte = pdf.ajoute_flux(struct.pack(">%dH" % len(table), *table))
    tu = pdf.ajoute_flux(
        "/CIDInit /ProcSet findresource begin 12 dict begin begincmap "
        "/CMapName /Synthetique-UCS def 1 begincodespacerange <0000> <FFFF> "
        "endcodespacerange 1 beginbfrange <%04X> <%04X> <0020> endbfrange "
        "endcmap CMapName currentdict /CMap defineresource pop end end" % (
            32 + _CID_TEXTE, 126 + _CID_TEXTE))
    cid = pdf.ajoute(
        "<< /Type /Font /Subtype /CIDFontType2 /BaseFont /%s "
        "/CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) "
        "/Supplement 0 >> /FontDescriptor %d 0 R /DW 600 "
        "/CIDToGIDMap %d 0 R >>" % (nom, d, carte))
    return pdf.ajoute(
        "<< /Type /Font /Subtype /Type0 /BaseFont /%s /Encoding /Identity-H "
        "/DescendantFonts [%d 0 R] /ToUnicode %d 0 R >>" % (nom, cid, tu))


def _hex_cid(texte):
    return "<%s>" % "".join("%04X" % (ord(c) + _CID_TEXTE) for c in texte)


def _texte_police(rng, police, lignes, cid=False):
    out = ["BT /%s 9 Tf 11 TL 50 770 Td" % police]
    for _ in range(lignes):
        p = _phrase(rng)
        out.append("%s Tj T*" % (_hex_cid(p) if cid else "(%s)" % _esc(p)))
    out.append("ET")
    return "\n".join(out) + "\n"


def polices_truetype(rng, pages, lignes, points, polices=1):
    """Texte en police(s) TrueType incorporée(s) (`/FontFile2`)."""
    pdf = Pdf()
    refs = [_police_truetype(pdf, rng, "SYNTT%d+Synthetique-Regular" % k,
                             points) for k in range(polices)]
    noms = " ".join("/T%d %d 0 R" % (k, r) for k, r in enumerate(refs))
    for p in range(pages):
        pdf.page(_entete(rng) + _texte_police(rng, "T%d" % (p % polices),
                                              lignes), polices=noms)
    return pdf.fin()


def polices_cff(rng, pages, lignes, courbes):
    """Texte en police CFF incorporée (`/FontFile3 /Subtype /Type1C`)."""
    pdf = Pdf()
    ref = _police_cff(pdf, rng, "SYNCF+Synthetique-Book", courbes)
    for _ in range(pages):
        pdf.page(_entete(rng) + _texte_police(rng, "C0", lignes),
                 polices="/C0 %d 0 R" % ref)
    return pdf.fin()


def polices_cid(rng, pages, lignes, glyphes, points):
    """Texte en police CID TrueType à `/CIDToGIDMap` en flux, comme une
    police à grand jeu de caractères sous-ensemblée."""
    pdf = Pdf()
    ref = _police_cid(pdf, rng, "SYNCI+Synthetique-CID", glyphes, points)
    for _ in range(pages):
        pdf.page(_entete(rng) + _texte_police(rng, "K0", lignes, cid=True),
                 polices="/K0 %d 0 R" % ref)
    return pdf.fin()


def polices_mixtes(rng, pages, lignes):
    """Quatre polices sur chaque page : Helvetica, TrueType, CFF, CID."""
    pdf = Pdf()
    tt = _police_truetype(pdf, rng, "SYNMT+Synthetique-Sans", 24)
    cf = _police_cff(pdf, rng, "SYNMC+Synthetique-Serif", 6)
    ci = _police_cid(pdf, rng, "SYNMK+Synthetique-Mono", 600, 16)
    for _ in range(pages):
        pdf.page(_entete(rng) + _texte_police(rng, "T0", lignes) +
                 _texte_police(rng, "C0", lignes) +
                 _texte_police(rng, "K0", lignes, cid=True),
                 polices="/T0 %d 0 R /C0 %d 0 R /K0 %d 0 R" % (tt, cf, ci))
    return pdf.fin()


def _lignes_majuscules(rng, n, longueur):
    return ["".join(chr(65 + rng.randrange(26)) for _ in range(longueur))
            for _ in range(n)]


# --- Familles -----------------------------------------------------------

def texte_dense(rng, pages, lignes):
    pdf = Pdf()
    for _ in range(pages):
        pdf.page(_entete(rng) + _texte(rng, lignes))
    return pdf.fin()


def crenage(rng, pages, lignes):
    """Texte en `TJ` lettre à lettre (crénage), comme certains
    traitements de texte."""
    pdf = Pdf()
    for _ in range(pages):
        out = [_entete(rng), "BT /F1 9 Tf 11 TL 50 770 Td"]
        for _ in range(lignes):
            out.append("[%s] TJ T*" % " ".join(
                "(%s) %d" % (_esc(c), rng.randint(-30, 30))
                for c in _phrase(rng)))
        out.append("ET")
        pdf.page("\n".join(out))
    return pdf.fin()


def tableau(rng, pages, rangees):
    """Tableau tracé trait par trait, texte dans chaque cellule."""
    pdf = Pdf()
    for _ in range(pages):
        out = [_entete(rng), "0.5 w"]
        for r in range(rangees):
            y = 760 - r * 3
            out.append("50 %d m 545 %d l S" % (y, y))
            for x in (50, 150, 300, 450, 545):
                out.append("%d %d m %d %d l S" % (x, y, x, y - 3))
            out.append("BT /F1 2 Tf 52 %d Td (%s) Tj ET" % (
                y - 2, _esc(_personne(rng))))
        pdf.page("\n".join(out))
    return pdf.fin()


def formulaire_reutilise(rng, pages, dessins):
    """Un en-tête en formulaire, dessiné plusieurs fois par page."""
    pdf = Pdf()
    x = pdf.ajoute_flux(
        "BT /F1 9 Tf 0 0 Td (Centre synthetique - service de suivi) Tj ET "
        "0 -4 m 300 -4 l S",
        "/Type /XObject /Subtype /Form /BBox [0 -10 300 20] "
        "/Resources << /Font << /F1 %d 0 R >> >>" % pdf.helv)
    for _ in range(pages):
        out = [_entete(rng)]
        for k in range(dessins):
            out.append("q 1 0 0 1 50 %d cm /X Do Q" % (760 - 12 * (k % 60)))
        out.append(_texte(rng, 20))
        pdf.page("\n".join(out), ressources="/XObject << /X %d 0 R >>" % x)
    return pdf.fin()


def formulaires_imbriques(rng, pages):
    """Trois niveaux de formulaires (logo, bloc, cadre)."""
    pdf = Pdf()
    logo = pdf.ajoute_flux(
        "0 0 20 20 re f",
        "/Type /XObject /Subtype /Form /BBox [0 0 20 20]")
    bloc = pdf.ajoute_flux(
        "/L Do BT /F1 8 Tf 25 5 Td (Service de suivi) Tj ET",
        "/Type /XObject /Subtype /Form /BBox [0 0 200 20] /Resources << "
        "/XObject << /L %d 0 R >> /Font << /F1 %d 0 R >> >>" % (logo, pdf.helv))
    cadre = pdf.ajoute_flux(
        "0 0 500 40 re S q 1 0 0 1 5 10 cm /B Do Q",
        "/Type /XObject /Subtype /Form /BBox [0 0 500 40] /Resources << "
        "/XObject << /B %d 0 R >> >>" % bloc)
    for _ in range(pages):
        pdf.page(_entete(rng) + "q 1 0 0 1 50 700 cm /C Do Q\n" +
                 _texte(rng, 40),
                 ressources="/XObject << /C %d 0 R >>" % cadre)
    return pdf.fin()


def type3_bitmap(rng, pages, lignes):
    pdf = Pdf()
    t3 = _type3_bitmap(pdf, rng)
    for _ in range(pages):
        out = [_entete(rng), "BT /T3 10 Tf 12 TL 50 760 Td"]
        for _ in range(lignes):
            out.append("(%s) '" % _esc(_phrase(rng)))
        out.append("ET")
        pdf.page("\n".join(out), polices="/T3 %d 0 R" % t3)
    return pdf.fin()


def type3_vectorielle(rng, pages, lignes, courbes):
    pdf = Pdf()
    t3 = _type3_vectorielle(pdf, rng, courbes)
    for _ in range(pages):
        out = [_entete(rng), "BT /T3 10 Tf 12 TL 50 760 Td"]
        for ligne in _lignes_majuscules(rng, lignes, 70):
            out.append("(%s) '" % ligne)
        out.append("ET")
        pdf.page("\n".join(out), polices="/T3 %d 0 R" % t3)
    return pdf.fin()


def images(rng, pages, nombre):
    """Petites images en niveaux de gris (XObject), texte autour."""
    pdf = Pdf()
    refs = []
    for k in range(nombre):
        donnees = bytes(rng.randrange(256) for _ in range(32 * 32))
        z = zlib.compress(donnees, 6)
        refs.append(pdf.ajoute(
            "<< /Type /XObject /Subtype /Image /Width 32 /Height 32 "
            "/ColorSpace /DeviceGray /BitsPerComponent 8 "
            "/Filter /FlateDecode /Length %d >>" % len(z), z))
    xobjets = " ".join("/I%d %d 0 R" % (k, r) for k, r in enumerate(refs))
    for _ in range(pages):
        out = [_entete(rng)]
        for k in range(nombre):
            out.append("q 40 0 0 40 %d %d cm /I%d Do Q" % (
                50 + 45 * (k % 10), 600 - 45 * (k // 10), k))
        out.append(_texte(rng, 15))
        pdf.page("\n".join(out), ressources="/XObject << %s >>" % xobjets)
    return pdf.fin()


def motif(rng, pages):
    """Fond rempli avec un motif de pavage."""
    pdf = Pdf()
    m = pdf.ajoute_flux(
        "0.9 g 0 0 10 10 re f",
        "/PatternType 1 /PaintType 1 /TilingType 1 /BBox [0 0 10 10] "
        "/XStep 10 /YStep 10 /Resources << >>")
    for _ in range(pages):
        pdf.page("/Pattern cs /P0 scn 0 0 595 842 re f\n" + _entete(rng) +
                 _texte(rng, 50),
                 ressources="/Pattern << /P0 %d 0 R >>" % m)
    return pdf.fin()


def masque_souple(rng, pages):
    """Logo dessiné sous un masque souple (dégradé de gris tracé)."""
    pdf = Pdf()
    groupe = pdf.ajoute_flux(
        " ".join("%.2f g 0 %d 100 10 re f" % (k / 10, k * 10)
                 for k in range(10)),
        "/Type /XObject /Subtype /Form /BBox [0 0 100 100] "
        "/Group << /S /Transparency /CS /DeviceGray >>")
    gs = pdf.ajoute("<< /Type /ExtGState /SMask << /Type /Mask /S /Luminosity "
                    "/G %d 0 R >> >>" % groupe)
    for _ in range(pages):
        pdf.page("q /G0 gs 0 0 1 rg 450 720 100 100 re f Q\n" + _entete(rng) +
                 _texte(rng, 50),
                 ressources="/ExtGState << /G0 %d 0 R >>" % gs)
    return pdf.fin()


def flux_multiples(rng, pages, flux):
    """Contenu de page réparti sur plusieurs flux, comme après une
    édition incrémentale."""
    pdf = Pdf()
    for _ in range(pages):
        parts = [_entete(rng)] + [_texte(rng, 10) for _ in range(flux - 1)]
        pdf.page(parts)
    return pdf.fin()


def to_unicode(rng, pages):
    """Police avec table `/ToUnicode`."""
    pdf = Pdf()
    cmap = pdf.ajoute_flux(
        "/CIDInit /ProcSet findresource begin 12 dict begin begincmap "
        "/CMapName /Synthetique def 1 begincodespacerange <00> <FF> "
        "endcodespacerange 1 beginbfrange <20> <7E> <0020> endbfrange "
        "endcmap CMapName currentdict /CMap defineresource pop end end")
    f2 = pdf.ajoute("<< /Type /Font /Subtype /Type1 /BaseFont /Times-Roman "
                    "/Encoding /WinAnsiEncoding /ToUnicode %d 0 R >>" % cmap)
    for _ in range(pages):
        pdf.page(_entete(rng) + _texte(rng, 60).replace("/F1", "/F2"),
                 polices="/F2 %d 0 R" % f2)
    return pdf.fin()


def traces(rng, pages, segments):
    """Schéma vectoriel dense (courbe de suivi), texte autour."""
    pdf = Pdf()
    for _ in range(pages):
        pts = " ".join("%d %d l" % (50 + k * 495 // segments,
                                    300 + rng.randrange(200))
                       for k in range(segments))
        pdf.page(_entete(rng) + "50 300 m %s S\n" % pts + _texte(rng, 20))
    return pdf.fin()


# Liste ordonnée : (nom, fonction, arguments). Au moins 30 documents.
FAMILLES = [
    ("texte_1p", texte_dense, (1, 40)),
    ("texte_5p", texte_dense, (5, 60)),
    ("texte_30p", texte_dense, (30, 60)),
    ("texte_100p", texte_dense, (100, 50)),
    ("texte_dense_1p", texte_dense, (1, 300)),
    ("crenage_1p", crenage, (1, 60)),
    ("crenage_10p", crenage, (10, 60)),
    ("crenage_dense_1p", crenage, (1, 400)),
    ("tableau_200_1p", tableau, (1, 200)),
    ("tableau_250_5p", tableau, (5, 250)),
    ("formulaire_3x_1p", formulaire_reutilise, (1, 3)),
    ("formulaire_60x_5p", formulaire_reutilise, (5, 60)),
    ("formulaire_200x_1p", formulaire_reutilise, (1, 200)),
    ("formulaires_imbriques_10p", formulaires_imbriques, (10,)),
    ("type3_bitmap_1p", type3_bitmap, (1, 60)),
    ("type3_bitmap_10p", type3_bitmap, (10, 60)),
    ("type3_bitmap_dense_1p", type3_bitmap, (1, 250)),
    ("type3_vect_1p", type3_vectorielle, (1, 50, 20)),
    ("type3_vect_lourde_1p", type3_vectorielle, (1, 50, 60)),
    ("type3_vect_5p", type3_vectorielle, (5, 50, 20)),
    ("images_10_1p", images, (1, 10)),
    ("images_80_3p", images, (3, 80)),
    ("motif_1p", motif, (1,)),
    ("motif_10p", motif, (10,)),
    ("masque_souple_1p", masque_souple, (1,)),
    ("masque_souple_10p", masque_souple, (10,)),
    ("flux_4_1p", flux_multiples, (1, 4)),
    ("flux_20_10p", flux_multiples, (10, 20)),
    ("tounicode_1p", to_unicode, (1,)),
    ("tounicode_20p", to_unicode, (20,)),
    ("traces_2000_1p", traces, (1, 2000)),
    ("traces_20000_1p", traces, (1, 20000)),
    # Schéma très dense : 600 000 puis 1 200 000 lexèmes sur une page. Le
    # second dépasse le budget de P2-503 (écart listé par la sonde de #910).
    ("traces_200000_1p", traces, (1, 200000)),
    ("traces_400000_1p", traces, (1, 400000)),
    # Polices incorporées synthétiques (P2-563) : TrueType, CFF, CID
    # TrueType à `/CIDToGIDMap` en flux. Programmes de quelques Ko (sous-
    # ensemble ordinaire) à quelques Mo (grand jeu de caractères).
    ("tt_1p", polices_truetype, (1, 40, 16)),
    ("tt_10p", polices_truetype, (10, 50, 16)),
    ("tt_lourde_1p", polices_truetype, (1, 40, 400)),
    ("tt_3polices_6p", polices_truetype, (6, 40, 24, 3)),
    ("cff_1p", polices_cff, (1, 40, 6)),
    ("cff_10p", polices_cff, (10, 50, 6)),
    ("cff_lourde_1p", polices_cff, (1, 40, 150)),
    ("cid_1p", polices_cid, (1, 40, 600, 16)),
    ("cid_10p", polices_cid, (10, 50, 600, 16)),
    ("cid_grand_1p", polices_cid, (1, 40, 20000, 24)),
    ("cid_grand_5p", polices_cid, (5, 50, 20000, 24)),
    ("mixte_5p", polices_mixtes, (5, 20)),
]


def build_all(seed=SEED):
    """Renvoie {nom de fichier: octets}. Une graine par document, dérivée
    de [seed] et du nom : ajouter une famille ne change pas les autres."""
    out = {}
    for nom, fonction, args in FAMILLES:
        rng = random.Random("%d:%s" % (seed, nom))
        out[nom + ".pdf"] = fonction(rng, *args)
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--out", required=True)
    ap.add_argument("--seed", type=int, default=SEED)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    fichiers = build_all(a.seed)
    for nom, octets in sorted(fichiers.items()):
        with open(os.path.join(a.out, nom), "wb") as f:
            f.write(octets)
    print("%d PDF sains écrits dans %s (graine %d)" % (
        len(fichiers), a.out, a.seed))


if __name__ == "__main__":
    main()
