#!/usr/bin/env python3
"""Tests de generate_documents_latence.py (P2-758) :
`python3 -m unittest discover -s bench`. Données synthétiques."""

import io
import re
import unittest
import zipfile

import generate_documents_latence as g


class GenerateDocumentsLatenceTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = g.build_all(42)

    def test_douze_documents_nommes_par_taille_et_format(self):
        attendus = {"%dp.%s" % (p, f) for p in (1, 5, 20, 50)
                    for f in ("txt", "docx", "pdf")}
        self.assertEqual(set(self.docs), attendus)

    def test_reproductible_octet_pour_octet(self):
        self.assertEqual(self.docs, g.build_all(42))

    def test_autre_graine_autre_contenu(self):
        self.assertNotEqual(self.docs["1p.txt"], g.build_all(7)["1p.txt"])

    def test_nombre_de_lignes_proportionnel_aux_pages(self):
        for p in (1, 5, 20, 50):
            n = len(self.docs["%dp.txt" % p].decode("utf-8").splitlines())
            self.assertEqual(n, p * g.LIGNES_PAR_PAGE)

    def test_trois_formats_memes_lignes(self):
        ls = g.lignes(5, 42)
        z = zipfile.ZipFile(io.BytesIO(self.docs["5p.docx"]))
        xml = z.read("word/document.xml").decode("utf-8")
        textes = re.findall(r"<w:t[^>]*>([^<]*)</w:t>", xml)
        self.assertEqual([t.replace("&amp;", "&") for t in textes], ls)
        pdf = self.docs["5p.pdf"]
        self.assertTrue(pdf.startswith(b"%PDF-"))
        self.assertEqual(pdf.count(b"/Type /Page "), 5)

    def test_cle_du_nir_calculee(self):
        trouves = 0
        for l in g.lignes(20, 42):
            m = re.search(r"securite sociale : (\d) (\d\d) (\d\d) (\d\d) "
                          r"(\d{3}) (\d{3}) (\d\d)\.", l)
            if m:
                trouves += 1
                corps = int("".join(m.groups()[:6]))
                self.assertEqual(97 - corps % 97, int(m.group(7)))
        self.assertGreater(trouves, 0)


if __name__ == "__main__":
    unittest.main()
