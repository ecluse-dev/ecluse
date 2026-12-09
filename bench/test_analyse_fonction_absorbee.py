import unittest

import analyse_fonction_absorbee as a
import generate_corpus_fonction_absorbee as g


class TestFonctionAbsorbee(unittest.TestCase):
    def test_corpus_reproductible_et_groupes(self):
        c = g.construire(42)
        self.assertEqual(c, g.construire(42))
        self.assertEqual(len(c), 231)
        self.assertEqual(sum(d["groupe"] == "sigle_cible" for d in c), 60)
        for d in c:
            self.assertIn(d["attendu"][0], d["text"])

    def test_absorbee_et_aveugle(self):
        corpus = [{"id": "1", "groupe": "croise", "forme": "x",
                   "attendu": ["AMP"]}]
        sortie = [{"id": "1", "masque": "l'[NOM_1] a appelé", "indices": []}]
        total, forme, _ = a.analyse(corpus, sortie)
        self.assertEqual((total["absorbee"], total["aveugle"]), (1, 1))
        self.assertEqual(forme["x"]["n"], 1)


if __name__ == "__main__":
    unittest.main()
