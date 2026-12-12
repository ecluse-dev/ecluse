#!/usr/bin/env python3
"""Tests de `mesure_memoire_type3_peinture.py` (P2-578) : `python3 -m unittest
discover -s bench`. Contenus synthétiques."""

import os
import random
import tempfile
import unittest

import mesure_memoire_type3_peinture as m


class Comptes(unittest.TestCase):
    def test_lexemes_par_peinture(self):
        self.assertEqual(m.lexemes_par_peinture("re f"), 6)
        self.assertEqual(m.lexemes_par_peinture("m l l h f"), 11)
        self.assertEqual(m.lexemes_par_peinture("m l S"), 7)
        self.assertEqual(m.lexemes_par_peinture("re B"), 6)
        self.assertEqual(m.lexemes_par_peinture("re W n"), 7)

    def test_peintures_executees_par_construction(self):
        _, pe, lex = m.glyphes_type3(random.Random(1), "re f", 100, 4)
        self.assertEqual(pe, m.GLYPHES * 4 * 100)
        # Au moins 6 lexèmes de procédure par peinture, plus l'en-tête.
        self.assertGreater(lex, pe * 6)

    def test_au_plus_1024_cellules_dans_la_serie_principale(self):
        self.assertLessEqual(m.GLYPHES * m.TAILLES_K, 1024)
        self.assertGreater(m.GLYPHES * max(m.K_SERIE), 1024)

    def test_plan_cinq_tailles_par_operateur(self):
        for op in m.FRAGMENTS:
            n = [1 for _, fam, o, *_ in m.plan() if fam == "L:" + op]
            self.assertGreaterEqual(len(n), 5, op)


class Regression(unittest.TestCase):
    def test_droite_exacte(self):
        a, b, r2 = m.regression([(0, 10.0), (100, 20.0), (200, 30.0)])
        self.assertAlmostEqual(a, 10.0)
        self.assertAlmostEqual(b, 0.1)
        self.assertAlmostEqual(r2, 1.0)

    def test_poids_propose_borne_la_pointe(self):
        # 24 Mo + 256 octets par peinture, seuil 300 Mo.
        a, b = 24.0, 256 / (1024 * 1024)
        w, pmax = m.poids_propose(a, b, 300)
        self.assertLessEqual(a + b * (m.BUDGET // w), 300)
        # Avec des peintures plus coûteuses, le poids monte et borne encore.
        w2, _ = m.poids_propose(a, 4 * b, 300)
        self.assertGreater(w2, w)
        self.assertLessEqual(a + 4 * b * (m.BUDGET // w2), 300)

    def test_poids_propose_impossible(self):
        self.assertIsNone(m.poids_propose(400.0, 0.001, 300))
        self.assertIsNone(m.poids_propose(10.0, 0.0, 300))


class Generation(unittest.TestCase):
    def test_graine_explicite_reproductible(self):
        with tempfile.TemporaryDirectory() as a, \
                tempfile.TemporaryDirectory() as b:
            m.generer(a, 42)
            m.generer(b, 42)
            for f in sorted(os.listdir(a)):
                with open(os.path.join(a, f), "rb") as x, \
                        open(os.path.join(b, f), "rb") as y:
                    self.assertEqual(x.read(), y.read(), f)

    def test_manifeste_lisible(self):
        with tempfile.TemporaryDirectory() as a:
            m.generer(a, 42)
            with open(os.path.join(a, "manifeste.tsv")) as f:
                lignes = [l.split("\t") for l in f.read().splitlines()]
            self.assertEqual(len(lignes), len(m.plan()) + 1)
            for l in lignes:
                self.assertEqual(len(l), 6)


if __name__ == "__main__":
    unittest.main()
