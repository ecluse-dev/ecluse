import unittest

import analyse_faux_positifs_ocr as a


class TestAnalyse(unittest.TestCase):
    def test_lettres(self):
        self.assertEqual(a.lettres_de("O6 l2"), "O/o+l")
        self.assertEqual(a.lettres_de("12 34"), "aucune")

    def test_temoins_seuls(self):
        corpus = {1: {"text": "Lot O1l ici", "entities": [], "famille": "lot"},
                  2: {"text": "O1", "entities": [{"type": "nir"}]}}
        preds = {1: {"entities": [{"type": "finess", "start": 4, "end": 7}]}}
        r = a.analyse(corpus, preds)
        self.assertEqual((r["temoins"], r["touches"], r["ocr"]), (1, 1, 1))
        self.assertEqual(r["contexte"]["lot"], 1)

    def test_prediction_absente_refusee(self):
        with self.assertRaises(ValueError):
            a.analyse({1: {"text": "x", "entities": []}}, {})


if __name__ == "__main__":
    unittest.main()
