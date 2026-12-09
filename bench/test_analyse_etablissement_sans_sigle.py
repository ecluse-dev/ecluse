import unittest

import analyse_etablissement_sans_sigle as a
import generate_corpus_etablissement_sans_sigle as g


class TestEtablissementSansSigle(unittest.TestCase):
    def test_corpus_reproductible(self):
        c = g.construire(42)
        self.assertEqual(c, g.construire(42))
        self.assertEqual(len(c), 510)
        for d in c:
            if d["attendu"]:
                self.assertIn(d["attendu"][0], d["text"])

    def test_mot_entier(self):
        self.assertTrue(a.mot_visible("Val", "dans le foyer du Val."))
        self.assertFalse(a.mot_visible("Val", "dans l'interval."))

    def test_fuite_et_jeton(self):
        corpus = [{"id": "1", "famille": "sans_sigle_minuscule", "type": "foyer",
                   "attendu": ["Tilleuls"]},
                  {"id": "2", "famille": "temoin_sans_nom", "type": "sans_nom",
                   "attendu": []}]
        sortie = [{"id": "1", "masque": "le foyer Les Tilleuls"},
                  {"id": "2", "masque": "le [ETABLISSEMENT_1]"}]
        c = a.analyse(corpus, sortie)
        self.assertEqual(c[("sans_sigle_minuscule", "foyer")]["fuite"], 1)
        self.assertEqual(c[("temoin_sans_nom", "sans_nom")]["jeton"], 1)


if __name__ == "__main__":
    unittest.main()
