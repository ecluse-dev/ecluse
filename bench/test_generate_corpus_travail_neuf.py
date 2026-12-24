"""Contrôles du second corpus de textes de travail (P2-1038)."""

import unittest

import generate_corpus_travail_neuf as neuf


class CorpusNeufTest(unittest.TestCase):
    def test_comptes_annonces(self):
        docs = neuf.documents()
        self.assertEqual(630, len(docs))
        self.assertEqual(210, sum(bool(d["personnes"]) for d in docs))

    def test_aucune_accolade_et_positions_dans_le_texte(self):
        for d in neuf.documents():
            self.assertNotIn("{", d["text"], d["id"])
            self.assertNotIn("}", d["text"], d["id"])
            for debut, fin in d["personnes"]:
                self.assertTrue(0 <= debut < fin <= len(d["text"]), d["id"])


if __name__ == "__main__":
    unittest.main()
