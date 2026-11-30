#!/usr/bin/env python3
"""Tests du corpus « pronom me » (P2-345) : `python3 -m unittest discover -s
bench`. Données synthétiques."""

import unittest

import generate_corpus_pronom_me as g


class Generateur(unittest.TestCase):
    def test_reproductible(self):
        self.assertEqual(g.construit(42), g.construit(42))
        self.assertNotEqual(g.construit(42), g.construit(43))

    def test_effectif_et_groupes(self):
        docs = g.construit(42)
        self.assertGreaterEqual(len(docs), 300)
        self.assertEqual({d["groupe"] for d in docs},
                         {"pronom", "homographe", "prof"})

    def test_aucune_annotation(self):
        self.assertTrue(all(d["entities"] == [] for d in g.construit(42)))

    def test_le_mot_etudie_est_present(self):
        for d in g.construit(42):
            mot = " prof " if d["groupe"] == "prof" else " me "
            self.assertIn(mot, " " + d["text"].lower() + " ", d["text"])


if __name__ == "__main__":
    unittest.main()
