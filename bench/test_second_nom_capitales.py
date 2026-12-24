import unittest

import generate_corpus_second_nom_capitales as g


class TestSecondNom(unittest.TestCase):
    def test_volume(self):
        self.assertEqual(len(set(g.SIMPLES)), 100)
        self.assertEqual(len(set(g.A_PARTICULE)), 100)
        self.assertEqual(len(g.documents()), 2000)

    def test_positions(self):
        for d in g.documents():
            debut, fin = d["nom"]
            self.assertIn(d["text"][debut:fin], g.NOMS)

    def test_compte(self):
        docs = g.documents()[:2]
        preds = {0: [["nom", *docs[0]["nom"]]], 1: []}
        self.assertEqual(sum(c for c, _ in g.compte(docs, preds).values()), 1)


if __name__ == "__main__":
    unittest.main()
