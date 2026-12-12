import unittest

import mesure_nom_colle_apres_nom as m


class TestMesureNomColleApresNom(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.corpus = m.temoins(42)

    def test_reproductible_et_graine(self):
        self.assertEqual(m.temoins(42), self.corpus)
        self.assertNotEqual(m.temoins(7), self.corpus)

    def test_au_moins_20_textes_par_forme_et_famille(self):
        n = {}
        for t in self.corpus:
            k = (t["forme"], t["famille"])
            n[k] = n.get(k, 0) + 1
        self.assertEqual(len(n), len(m.FORMES) * len(m.FAMILLES))
        self.assertGreaterEqual(min(n.values()), 20)

    def test_positions_visent_les_noms_sans_chiffre(self):
        for t in self.corpus:
            for cle in ("premier", "second"):
                d, f = t[cle]
                self.assertEqual(len(t["text"][d:f].split()), 1, t["id"])
                self.assertTrue(t["text"][d].isupper(), t["id"])
            self.assertFalse(any(c.isdigit() for c in t["text"]), t["id"])
            self.assertNotEqual(t["premier"], t["second"])


if __name__ == "__main__":
    unittest.main()
