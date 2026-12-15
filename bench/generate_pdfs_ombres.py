#!/usr/bin/env python3
"""Génère les PDF **synthétiques** d'ombres (P2-624) : les 6 pages mixtes de la
sonde de #1014 et les 3 formes hostiles de la sonde de #1009, pour rejouer
leurs durées et leurs verdicts sans la sonde (qui n'était pas versionnée).

Reconstruction. Les paramètres viennent de `LIMITES.md` (section « Pages PDF
mixtes », P2-616) et des tests sans horloge de `ecluse_ingest`
(`pdf_ombres_melees_test.dart`, `pdf_budget_ombres_lourdes_test.dart`), pas des
fichiers d'origine, que personne n'a gardés : ces PDF ont la même FORME
(mêmes opérateurs, mêmes nombres d'ombres, de pages et de triangles), pas
nécessairement les mêmes octets. Leurs durées sont donc comparables en ordre
de grandeur aux chiffres de #1009 et #1014, pas à la milliseconde.

Sortie reproductible octet pour octet : graine explicite (`--seed`, 42 par
défaut), flux non compressés, `/ID` dérivé du nom, aucune horloge. Aucun
texte réel : seule la ligne « Patient ZORGLUB Norbert », inventée, est
écrite dans chaque page.

Forme 3 de #1009 (motif d'ombre peint 20 000 fois × 20 pages, sans `sh`) : la
fonction de l'ombre est courte (10 opérations) pour que le défaut ancien se
voie sur `d5d53e3` (base de #1014) : lue en 13,4 s, ordre de grandeur des
17,7 s de `LIMITES.md`. Avec une fonction de 3 000 opérations, la même page y
est refusée `plafond_duree` après 88 s.

`expected.json` donne, pour chaque fichier, le verdict attendu sur `main`
depuis P2-617 : `lu` (les 6 pages mixtes) ou `refus:plafond_operateurs` (les 3
formes hostiles, en moins de 2 s).

Usage :
    python3 bench/generate_pdfs_ombres.py --out /tmp/ombres [--seed 42]
    bash bench/rejoue_pdfs_ombres.sh [dossier]
"""

import argparse
import json
import os
import random

from generate_pdfs import Builder

ENTETE = "BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET\n"
DECODE = "/Decode [0 595 0 842 0 1 0 1 0 1]"
LU = "lu"
REFUS = "refus:plafond_operateurs"


class Ombres:
    def __init__(self, nom, graine):
        self.b = Builder(nom)
        self.rng = random.Random(graine)
        self.helv = self.b.add(
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica "
            "/Encoding /WinAnsiEncoding >>")

    def octets(self, n):
        return bytes(self.rng.randrange(256) for _ in range(n))

    def fonction_ps(self, paires):
        """Fonction PostScript (type 4) de 2 × `paires` opérations."""
        corps = " ".join(["0.5 mul 0.25 add"] * paires)
        return self.b.add(
            "/FunctionType 4 /Domain [0 1] /Range [0 1 0 1 0 1]",
            ("{ %s dup dup }" % corps).encode("latin-1"))

    def axiale(self, fonction):
        if fonction is None:
            fn = ("<< /FunctionType 2 /Domain [0 1] /C0 [1 0 0] /C1 [0 0 1] "
                  "/N 1 >>")
        else:
            fn = "%d 0 R" % fonction
        return self.b.add("<< /ShadingType 2 /ColorSpace /DeviceRGB "
                          "/Coords [0 0 595 0] /Function %s "
                          "/Extend [true true] >>" % fn)

    def maillage(self, triangles):
        """Maillage libre (type 4) : 8 octets par sommet, drapeau nul."""
        data = bytearray()
        for _ in range(triangles * 3):
            data.append(0)
            data += self.octets(7)
        return self.b.add(
            "/ShadingType 4 /ColorSpace /DeviceRGB /BitsPerCoordinate 16 "
            "/BitsPerComponent 8 /BitsPerFlag 8 " + DECODE, bytes(data))

    def coons(self, carreaux):
        """Carreaux de Coons (type 6) : 61 octets par carreau."""
        data = bytearray()
        for _ in range(carreaux):
            data.append(0)
            data += self.octets(60)
        return self.b.add(
            "/ShadingType 6 /ColorSpace /DeviceRGB /BitsPerCoordinate 16 "
            "/BitsPerComponent 8 /BitsPerFlag 8 " + DECODE, bytes(data))

    def motif(self, ombre):
        return self.b.add("<< /PatternType 2 /Shading %d 0 R >>" % ombre)

    def pages(self, n, contenu, ressources):
        c = self.b.add("", (ENTETE + contenu).encode("latin-1"))
        arbre = len(self.b.objs) + n + 1
        kids = []
        for _ in range(n):
            kids.append(self.b.add(
                "<< /Type /Page /Parent %d 0 R /MediaBox [0 0 595 842] "
                "/Resources << /Font << /F1 %d 0 R >> %s >> "
                "/Contents %d 0 R >>" % (arbre, self.helv, ressources, c)))
        self.b.add("<< /Type /Pages /Kids [%s] /Count %d >>" % (
            " ".join("%d 0 R" % k for k in kids), n))
        racine = self.b.add("<< /Type /Catalog /Pages %d 0 R >>" % arbre)
        return self.b.build(racine)


def sh_meles(nom, graine, lourde, legers, pages):
    """Une ombre lourde peinte une fois par `sh` (sous un découpage), puis
    `legers` `sh` d'un dégradé simple."""
    o = Ombres(nom, graine)
    lo = lourde(o)
    s = o.axiale(None)
    return o.pages(pages, "q 0 0 10 10 re W n /S1 sh Q " + "/S0 sh " * legers,
                   "/Shading << /S0 %d 0 R /S1 %d 0 R >>" % (s, lo))


def motifs_meles(nom, graine, lourde, legers, pages, cote=10):
    """Un motif d'ombre lourd peint une fois, puis `legers` remplissages sous
    un motif d'ombre simple."""
    o = Ombres(nom, graine)
    lo = o.motif(lourde(o))
    s = o.motif(o.axiale(None))
    return o.pages(
        pages, "/Pattern cs /P1 scn 0 0 %d %d re f /P0 scn %s" % (
            cote, cote, "0 0 10 10 re f " * legers),
        "/Pattern << /P0 %d 0 R /P1 %d 0 R >>" % (s, lo))


def construit(graine):
    """{nom: (octets, verdict attendu, origine)}."""
    c = {}

    def ajoute(nom, data, verdict, origine):
        c[nom] = (data, verdict, origine)

    # Les 6 pages mixtes de #1014 (lues depuis #1017, refusées de #1014 à là).
    ajoute("mixte_1_motif_coons100_200rectangles.pdf", motifs_meles(
        "m1", graine, lambda o: o.coons(100), 200, 1), LU, "#1014")
    ajoute("mixte_2_motif_maille500_2000rectangles.pdf", motifs_meles(
        "m2", graine, lambda o: o.maillage(500), 2000, 1), LU, "#1014")
    ajoute("mixte_3_motif_maille5000_2000rectangles_10pages.pdf", motifs_meles(
        "m3", graine, lambda o: o.maillage(5000), 2000, 10, cote=1), LU,
        "#1014")
    ajoute("mixte_4_sh_coons100_200sh.pdf", sh_meles(
        "m4", graine, lambda o: o.coons(100), 200, 1), LU, "#1014")
    ajoute("mixte_5_sh_coons100_50sh_10pages.pdf", sh_meles(
        "m5", graine, lambda o: o.coons(100), 50, 10), LU, "#1014")
    ajoute("mixte_6_sh_maille500_500sh_5pages.pdf", sh_meles(
        "m6", graine, lambda o: o.maillage(500), 500, 5), LU, "#1014")

    # Les 3 formes hostiles de #1009 (refusées depuis #1014).
    o = Ombres("h1", graine)
    lo = o.axiale(o.fonction_ps(1500))
    ajoute("hostile_1_1000sh_fonction_ps_3000_operations.pdf", o.pages(
        1, "/S1 sh " * 1000, "/Shading << /S1 %d 0 R >>" % lo), REFUS, "#1009")
    o = Ombres("h2", graine)
    mail = o.maillage(5000)
    ajoute("hostile_2_maille5000_200sh_20pages.pdf", o.pages(
        20, "/S1 sh " * 200, "/Shading << /S1 %d 0 R >>" % mail), REFUS,
        "#1009")
    o = Ombres("h3", graine)
    mo = o.motif(o.axiale(o.fonction_ps(5)))
    ajoute("hostile_3_motif_ombre_20000_remplissages_20pages.pdf", o.pages(
        20, "/Pattern cs /P0 scn " + "0 0 10 10 re f " * 20000,
        "/Pattern << /P0 %d 0 R >>" % mo), REFUS, "#1009")
    return c


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--seed", type=int, default=42)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    fichiers = {}
    for nom, (data, verdict, origine) in sorted(construit(a.seed).items()):
        with open(os.path.join(a.out, nom), "wb") as f:
            f.write(data)
        fichiers[nom] = {"verdict_attendu": verdict, "origine": origine}
    with open(os.path.join(a.out, "expected.json"), "w",
              encoding="utf-8") as f:
        json.dump({"graine": a.seed, "fichiers": fichiers}, f,
                  ensure_ascii=False, indent=2)
        f.write("\n")
    print("%d PDF écrits dans %s (graine %d)" % (len(fichiers), a.out, a.seed))


if __name__ == "__main__":
    main()
