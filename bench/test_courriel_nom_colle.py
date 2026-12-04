"""Tests du corpus « nom collé à un courriel » et de son scoreur (P2-367)."""

import unittest

from generate_corpus_courriel_nom_colle import AVANT, construit
from score_courriel_nom_colle import juge, mesure


class Generateur(unittest.TestCase):
    def setUp(self):
        self.docs = construit(5, 42)

    def test_reproductible_a_graine_egale(self):
        self.assertEqual(self.docs, construit(5, 42))
        self.assertNotEqual(self.docs, construit(5, 7))

    def test_effectif_et_offsets(self):
        self.assertEqual(len(self.docs), 5 * len(AVANT))
        for d in self.docs:
            e = d["entities"][0]
            valeur = d["text"][e["start"]:e["end"]]
            self.assertIn("@", valeur)
            self.assertEqual(d["entities"][0]["type"], "email")


class Scoreur(unittest.TestCase):
    doc = {"id": 0, "text": "Chapelle-sur Marie.Garnier@exemple.fr",
           "entities": [{"type": "email", "start": 13, "end": 37}],
           "famille": "x"}

    def test_courriel_en_clair_et_fragmente(self):
        propre = {"id": 0, "entities": [
            {"type": "nom", "start": 0, "end": 12},
            {"type": "email", "start": 13, "end": 37}]}
        self.assertEqual(juge(self.doc, propre),
                         {"courriel_en_clair": False, "fragmente": False})
        fuite = {"id": 0, "entities": [{"type": "nom", "start": 0, "end": 26}]}
        r = juge(self.doc, fuite)
        self.assertTrue(r["courriel_en_clair"])
        self.assertTrue(r["fragmente"])

    def test_mesure_compte_par_famille(self):
        fuite = {"id": 0, "entities": [{"type": "nom", "start": 0, "end": 26}]}
        total, par = mesure([self.doc], [fuite])
        self.assertEqual(total["courriel_en_clair"], 1)
        self.assertEqual(par["x"]["documents"], 1)


if __name__ == "__main__":
    unittest.main()
