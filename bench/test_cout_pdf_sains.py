#!/usr/bin/env python3
"""Tests de generate_pdfs_sains.py et cout_pdf_sains.py (P2-547) :
`python3 -m unittest discover -s bench` depuis la racine. Données
synthétiques, aucun réseau, aucune horloge."""

import io
import os
import re
import tempfile
import unittest
import zlib
from contextlib import redirect_stdout

import cout_pdf_sains as cps
import generate_pdfs_sains as gps


class GenerationTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.files = gps.build_all(42)

    def test_au_moins_trente_documents(self):
        self.assertGreaterEqual(len(self.files), 30)

    def test_reproductible_pour_une_graine(self):
        self.assertEqual(self.files, gps.build_all(42))

    def test_graine_change_le_contenu(self):
        autre = gps.build_all(7)
        self.assertEqual(set(autre), set(self.files))
        self.assertNotEqual(autre["texte_1p.pdf"], self.files["texte_1p.pdf"])

    def test_structure_pdf(self):
        for nom, octets in self.files.items():
            self.assertTrue(octets.startswith(b"%PDF-1.7"), nom)
            self.assertTrue(octets.rstrip().endswith(b"%%EOF"), nom)
            m = re.search(rb"startxref\n(\d+)\n", octets)
            self.assertIsNotNone(m, nom)
            self.assertTrue(octets[int(m.group(1)):].startswith(b"xref"), nom)

    def test_flux_decompressibles(self):
        # Chaque flux Flate se décompresse : aucun document piégé.
        for nom, octets in self.files.items():
            for m in re.finditer(rb"/Length (\d+) >>\nstream\n", octets):
                n = int(m.group(1))
                debut = m.end()
                zlib.decompress(octets[debut:debut + n])

    def test_noms_inventes_seulement(self):
        # Les personnes viennent des listes inventées du générateur.
        texte = b"".join(
            zlib.decompress(o[m.end():m.end() + int(m.group(1))])
            for o in [self.files["texte_1p.pdf"]]
            for m in re.finditer(rb"/Length (\d+) >>\nstream\n", o))
        self.assertTrue(any(n.encode() in texte for n in gps.NOMS))


def _flux(octets):
    """(dictionnaire, contenu décompressé) de chaque flux d'un PDF généré."""
    for m in re.finditer(rb"(\d+) 0 obj\n<<((?:(?!endobj).)*?)>>\nstream\n",
                         octets, re.S):
        n = int(re.search(rb"/Length (\d+)", m.group(2)).group(1))
        yield (int(m.group(1)), m.group(2),
               zlib.decompress(octets[m.end():m.end() + n]))


def _tables_truetype(font):
    """Tables d'une police TrueType, après contrôle du répertoire."""
    import struct
    version, n = struct.unpack(">IH", font[:6])
    assert version == 0x00010000, version
    tables = {}
    for k in range(n):
        tag, somme, debut, long_ = struct.unpack(
            ">4sIII", font[12 + 16 * k:28 + 16 * k])
        corps = font[debut:debut + long_]
        assert len(corps) == long_, tag
        if tag != b"head":
            assert gps._somme_ttf(corps) == somme, tag
        tables[tag.decode()] = corps
    return tables


def _index_cff(data, pos):
    """Éléments d'un INDEX CFF commençant à [pos], et la position qui suit."""
    count = int.from_bytes(data[pos:pos + 2], "big")
    if count == 0:
        return [], pos + 2
    taille = data[pos + 2]
    offs = [int.from_bytes(data[pos + 3 + taille * k:pos + 3 + taille * (k + 1)],
                           "big") for k in range(count + 1)]
    base = pos + 3 + taille * (count + 1) - 1
    return ([data[base + offs[k]:base + offs[k + 1]] for k in range(count)],
            base + offs[-1])


class PolicesIncorporeesTest(unittest.TestCase):
    """P2-563 : PDF sains à polices incorporées synthétiques, valides."""

    @classmethod
    def setUpClass(cls):
        cls.files = gps.build_all(42)

    def _polices(self, cle):
        return [(nom, d, s) for nom, o in sorted(self.files.items())
                for _, d, s in _flux(o)
                if re.search(rb"/" + cle + rb"\b", d)]

    def test_au_moins_dix_documents_a_polices_incorporees(self):
        noms = {nom for nom, o in self.files.items()
                if re.search(rb"/FontFile[23] ", o)}
        self.assertGreaterEqual(len(noms), 10)
        for cle in (b"FontFile2", b"FontFile3", b"CIDToGIDMap"):
            self.assertTrue(any(cle in o for o in self.files.values()), cle)

    def test_truetype_valide(self):
        polices = [(nom, s) for nom, o in sorted(self.files.items())
                   for n, d, s in _flux(o)
                   if re.search(rb"/FontFile2 %d 0 R" % n, o)]
        self.assertGreater(len(polices), 0)
        import struct
        for nom, font in polices:
            t = _tables_truetype(font)
            for tag in ("head", "hhea", "maxp", "loca", "glyf", "hmtx",
                        "cmap", "post", "name"):
                self.assertIn(tag, t, nom)
            self.assertEqual(struct.unpack(">I", t["head"][12:16])[0],
                             0x5F0F3CF5, nom)
            self.assertEqual(gps._somme_ttf(font), 0xB1B0AFBA, nom)
            n = struct.unpack(">H", t["maxp"][4:6])[0]
            loca = struct.unpack(">%dI" % (n + 1), t["loca"])
            self.assertEqual(list(loca), sorted(loca), nom)
            self.assertEqual(loca[-1], len(t["glyf"]), nom)
            self.assertEqual(len(t["hmtx"]), 4 * n, nom)

    def test_cff_valide(self):
        polices = [(nom, s) for nom, o in sorted(self.files.items())
                   for n, d, s in _flux(o)
                   if b"/Subtype /Type1C" in d]
        self.assertGreater(len(polices), 0)
        for nom, cff in polices:
            self.assertEqual(cff[0], 1, nom)
            pos = cff[2]
            noms, pos = _index_cff(cff, pos)
            top, pos = _index_cff(cff, pos)
            self.assertEqual(len(noms), 1, nom)
            self.assertEqual(len(top), 1, nom)
            # CharStrings (opérateur 17), entier sur 5 octets (29).
            m = re.search(rb"\x1d(....)\x11", top[0], re.S)
            glyphes, _ = _index_cff(cff, int.from_bytes(m.group(1), "big"))
            self.assertGreater(len(glyphes), 1, nom)
            for g in glyphes:
                self.assertEqual(g[-1:], b"\x0e", nom)  # endchar

    def test_cidtogidmap_dans_la_police(self):
        vus = 0
        import struct
        for nom, o in sorted(self.files.items()):
            flux = {n: (d, s) for n, d, s in _flux(o)}
            objets = {int(n): corps for n, corps in re.findall(
                rb"(\d+) 0 obj\n(.*?)\nendobj", o, re.S)}
            for m in re.finditer(
                    rb"/FontDescriptor (\d+) 0 R [^>]*/CIDToGIDMap (\d+) 0 R",
                    o):
                desc = objets[int(m.group(1))]
                ff = int(re.search(rb"/FontFile2 (\d+) 0 R", desc).group(1))
                table = flux[int(m.group(2))][1]
                font = flux[ff][1]
                n = struct.unpack(
                    ">H", _tables_truetype(font)["maxp"][4:6])[0]
                self.assertEqual(len(table) % 2, 0, nom)
                gids = struct.unpack(">%dH" % (len(table) // 2), table)
                self.assertTrue(all(g < n for g in gids), nom)
                vus += 1
        self.assertGreater(vus, 0)

    def test_texte_affiche_par_les_polices_cid(self):
        # Le texte d'une police CID est en codes de 2 octets, couverts par
        # sa table /ToUnicode : il est lisible par l'extraction.
        for nom, o in sorted(self.files.items()):
            if b"/Identity-H" not in o:
                continue
            self.assertIn(b"/ToUnicode", o, nom)
            contenu = b"".join(s for _, d, s in _flux(o) if b"/Length1" not in d)
            self.assertRegex(contenu, rb"<[0-9A-F]{8,}> Tj", nom)


class JugementTest(unittest.TestCase):
    def test_tenu_par_le_rapport(self):
        self.assertEqual(cps.juger(("lu", 1000, 10), ("lu", 2000, 10)), "tenu")

    def test_tenu_par_la_marge(self):
        self.assertEqual(cps.juger(("lu", 10, 10), ("lu", 300, 10)), "tenu")

    def test_depassement_si_les_deux_bornes_sont_manquees(self):
        self.assertEqual(cps.juger(("lu", 100, 10), ("lu", 401, 10)),
                         "depassement")
        self.assertEqual(cps.juger(("lu", 1000, 10), ("lu", 2001, 10)),
                         "depassement")

    def test_refus_motive(self):
        self.assertEqual(
            cps.juger(("lu", 10, 10), ("refus:plafond_operateurs", 5, 10)),
            "refus_motive")

    def test_meme_refus_des_deux_cotes(self):
        self.assertEqual(cps.juger(("refus:malforme", 1, 1),
                                   ("refus:malforme", 1, 1)), "tenu")

    def test_verdict_change(self):
        self.assertEqual(cps.juger(("refus:malforme", 1, 1), ("lu", 1, 1)),
                         "verdict_change")

    def test_manquant_jamais_tenu(self):
        self.assertEqual(cps.juger(None, ("lu", 1, 1)), "manquant")
        self.assertEqual(cps.juger(("lu", 1, 1), ("delai_60s", None, None)),
                         "manquant")


class SortieTest(unittest.TestCase):
    def _ecrire(self, d, nom, lignes):
        chemin = os.path.join(d, nom)
        with open(chemin, "w", encoding="utf-8") as f:
            f.write("".join(l + "\n" for l in lignes))
        return chemin

    def test_tableau_et_code_de_sortie(self):
        with tempfile.TemporaryDirectory() as d:
            ref = self._ecrire(d, "ref.tsv", ["a.pdf\tlu\t10.0\t9",
                                              "b.pdf\tlu\t20.0\t9"])
            rev = self._ecrire(d, "rev.tsv", [
                "a.pdf\tlu\t11.0\t9", "b.pdf\trefus:plafond_operateurs\t1.0\t9"])
            sortie = io.StringIO()
            with redirect_stdout(sortie):
                code = cps.main(["x", ref, rev])
            self.assertEqual(code, 1)
            texte = sortie.getvalue()
            self.assertIn("| a.pdf | lu | 10.0 | 9 | lu | 11.0 | 9 | 1.10 | tenu |",
                          texte)
            self.assertIn("- b.pdf : refus_motive", texte)

    def test_aucun_ecart(self):
        with tempfile.TemporaryDirectory() as d:
            ref = self._ecrire(d, "ref.tsv", ["a.pdf\tlu\t10.0\t9"])
            rev = self._ecrire(d, "rev.tsv", ["a.pdf\tlu\t12.0\t9"])
            with redirect_stdout(io.StringIO()):
                self.assertEqual(cps.main(["x", ref, rev]), 0)

    def test_ligne_illisible_et_fichier_vide(self):
        with tempfile.TemporaryDirectory() as d:
            ref = self._ecrire(d, "ref.tsv", ["a.pdf\tlu\t10.0\t9"])
            rev = self._ecrire(d, "rev.tsv", ["a.pdf\tplantage"])
            vide = self._ecrire(d, "vide.tsv", [])
            with redirect_stdout(io.StringIO()):
                self.assertEqual(cps.main(["x", ref, rev]), 1)
                self.assertEqual(cps.main(["x", ref, vide]), 2)


if __name__ == "__main__":
    unittest.main()
