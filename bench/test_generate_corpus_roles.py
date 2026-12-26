import unittest

import generate_corpus_roles as g


class TestCorpusRoles(unittest.TestCase):
    def test_tailles_et_reproductibilite(self):
        docs = g.genere(42)
        self.assertEqual(docs, g.genere(42))
        self.assertNotEqual(docs, g.genere(7))
        for famille in ("noms", "temoins_majuscule", "temoins_minuscule"):
            for preuve in (False, True):
                self.assertEqual(
                    200,
                    sum(d["famille"] == famille and d["preuve"] == preuve
                        for d in docs))

    def test_blocs_sans_preuve_et_positions(self):
        for d in g.genere(42):
            lignes = d["text"].split("\n")
            roles = [li for li in lignes if not li.startswith("Téléphone")]
            self.assertGreaterEqual(len(roles), 2)
            self.assertEqual(d["preuve"], len(roles) < len(lignes))
            self.assertNotIn("@", d["text"])
            for (a, b), ligne in zip(d["valeurs"], roles):
                self.assertEqual(ligne.split(" : ")[1], d["text"][a:b])

    def test_compte(self):
        doc = {"id": 0, "famille": "noms", "preuve": False,
               "text": "Tuteur : Abc\nPère : Def", "valeurs": [[9, 12], [20, 23]]}
        res = g.compte([doc], {0: [["nom", 9, 12], ["nom", 20, 21]]})
        self.assertEqual(
            {"blocs": 1, "blocs_touches": 1, "valeurs": 2, "entieres": 1,
             "touchees": 2}, res[("noms", False)])

    def test_prediction_absente_refusee(self):
        with self.assertRaises(ValueError):
            g.compte(g.genere(42)[:1], {})


if __name__ == "__main__":
    unittest.main()
