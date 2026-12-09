import unittest

import analyse_indices_medico_social as a
import generate_corpus_indices_medico_social as g


class TestIndicesMedicoSocial(unittest.TestCase):
    def test_corpus_200_textes_et_reproductible(self):
        c1, c2 = g.construire(42), g.construire(42)
        self.assertEqual(len(c1), 200)
        self.assertEqual(c1, c2)
        familles = {d["famille"] for d in c1}
        self.assertEqual(familles, {"liste_fonction", "liste_protection",
                                    "hors_liste", "faux_signal", "temoin"})

    def test_wilson(self):
        lo, hi = a.wilson(60, 60)
        self.assertAlmostEqual(hi, 100.0, places=3)
        self.assertGreater(lo, 93.0)
        self.assertEqual(a.wilson(0, 0), (0.0, 0.0))

    def test_concorde(self):
        self.assertTrue(a.concorde("curatelle renforcée", "curatelle"))
        self.assertFalse(a.concorde("psychologue", "tuteur"))

    def test_analyse_compte_trouve_et_faux(self):
        corpus = [
            {"id": "1", "famille": "liste_fonction", "text": "x",
             "attendu": ["tuteur"]},
            {"id": "2", "famille": "faux_signal", "text": "y", "attendu": []},
        ]
        sortie = [
            {"id": "1", "masque": "le tuteur", "indices":
             [{"type": "fonction", "extrait": "tuteur"}]},
            {"id": "2", "masque": "z", "indices":
             [{"type": "fonction", "extrait": "tuteur"}]},
        ]
        fam = a.analyse(corpus, sortie)
        self.assertEqual(fam["liste_fonction"]["trouve"], 1)
        self.assertEqual(fam["faux_signal"]["signale"], 1)


if __name__ == "__main__":
    unittest.main()
