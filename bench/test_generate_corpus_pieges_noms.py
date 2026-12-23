"""Tests du corpus de pièges sans personne et de son comptage (P2-993)."""

import collections
import unittest

import generate_corpus_pieges_noms as g


class Corpus(unittest.TestCase):
    def test_au_moins_600_phrases_sans_personne(self):
        docs = g.documents()
        self.assertGreaterEqual(len(docs), 600)
        familles = collections.Counter(d["genre"] for d in docs)
        self.assertEqual(set(familles), set(g.FAMILLES))
        self.assertGreaterEqual(min(familles.values()), 75)
        textes = [d["text"] for d in docs]
        self.assertEqual(len(textes), len(set(textes)))
        for d in docs:
            self.assertEqual(d["personnes"], [])
            self.assertNotIn("{", d["text"])
            self.assertTrue(all(ord(c) < 0x10000 for c in d["text"]))


class Comptage(unittest.TestCase):
    DOCS = [{"id": 0, "genre": "salle", "forme": "prose",
             "text": "Vu en Salle Aaa", "personnes": []},
            {"id": 1, "genre": "salle", "forme": "prose",
             "text": "Rien ici", "personnes": []}]
    PREDS = {
        0: {"defaut": [["nom", 6, 11]], "P2": [["nom", 6, 11]],
            "P5": [["nom", 6, 11], ["nom", 12, 15]]},
        1: {"defaut": [], "P2": [], "P5": []},
    }

    def test_seul_l_ajout_de_la_regle_compte(self):
        res = g.compte(self.DOCS, self.PREDS)
        self.assertEqual(res["defaut"]["salle"]["en_plus"], 1)
        self.assertEqual(res["P2"]["ensemble"]["en_plus"], 0)
        self.assertEqual(res["P5"]["salle"]["en_plus"], 1)
        self.assertEqual(res["P5"]["salle"]["cas"][0]["mots"], ["Aaa"])
        self.assertEqual(res["P2+P5"]["ensemble"]["mots"], 1)

    def test_seuil_de_dix_pour_cent(self):
        self.assertEqual(g.recommandation({"phrases": 10, "en_plus": 1}), "code")
        self.assertEqual(g.recommandation({"phrases": 10, "en_plus": 2}), "non")

    def test_prediction_manquante_refusee(self):
        with self.assertRaises(ValueError):
            g.compte(self.DOCS, {})


if __name__ == "__main__":
    unittest.main()
