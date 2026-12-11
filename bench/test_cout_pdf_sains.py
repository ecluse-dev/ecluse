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
