#!/usr/bin/env python3
"""Tests du témoin « séries de nombres du soin » (P2-811) :
`python3 -m unittest discover -s bench`. Données synthétiques."""

import unittest

import generate_corpus_series_soin as ss


class CorpusTest(unittest.TestCase):
    def test_taille_familles_et_aucune_entite(self):
        docs = ss.construit(60, 42)
        self.assertEqual(len(docs), 420)
        self.assertEqual([d["id"] for d in docs], list(range(420)))
        self.assertEqual({d["famille"] for d in docs}, set(ss.GENERATEUR))
        self.assertTrue(all(d["entities"] == [] for d in docs))

    def test_graine_reproductible_et_aucun_chiffre(self):
        self.assertEqual(ss.construit(5, 42), ss.construit(5, 42))
        self.assertNotEqual(ss.construit(5, 42), ss.construit(5, 43))
        # tout est dicté en lettres
        for d in ss.construit(60, 42):
            self.assertFalse(any(c.isdigit() for c in d["text"]))


if __name__ == "__main__":
    unittest.main()
