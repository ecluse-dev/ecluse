import unittest

import generate_pdfs_ombres as g


class TestGeneratePdfsOmbres(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.c = g.construit(42)

    def test_neuf_fichiers_six_mixtes_trois_hostiles(self):
        self.assertEqual(len(self.c), 9)
        self.assertEqual(sum(v[1] == g.LU for v in self.c.values()), 6)
        self.assertEqual(sum(v[1] == g.REFUS for v in self.c.values()), 3)
        self.assertEqual({v[2] for v in self.c.values() if v[1] == g.LU},
                         {"#1014"})
        self.assertEqual({v[2] for v in self.c.values() if v[1] == g.REFUS},
                         {"#1009"})

    def test_reproductible_octet_pour_octet_et_graine(self):
        autre = g.construit(42)
        for nom, (data, _, _) in self.c.items():
            self.assertEqual(autre[nom][0], data, nom)
        sept = g.construit(7)
        self.assertNotEqual(sept["mixte_4_sh_coons100_200sh.pdf"][0],
                            self.c["mixte_4_sh_coons100_200sh.pdf"][0])

    def test_structure_pdf_et_texte_invente_seul(self):
        for nom, (data, _, _) in self.c.items():
            self.assertTrue(data.startswith(b"%PDF-1.4"), nom)
            self.assertTrue(data.rstrip().endswith(b"%%EOF"), nom)
            self.assertIn(b"Patient ZORGLUB Norbert", data, nom)

    def test_nombre_de_pages(self):
        pages = {nom: d.count(b"/Type /Page ") for nom, (d, _, _) in
                 self.c.items()}
        self.assertEqual(pages["mixte_3_motif_maille5000_2000rectangles_10pages.pdf"], 10)
        self.assertEqual(pages["mixte_6_sh_maille500_500sh_5pages.pdf"], 5)
        self.assertEqual(pages["hostile_2_maille5000_200sh_20pages.pdf"], 20)
        self.assertEqual(pages["hostile_1_1000sh_fonction_ps_3000_operations.pdf"], 1)


if __name__ == "__main__":
    unittest.main()
