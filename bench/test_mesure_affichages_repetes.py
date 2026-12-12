#!/usr/bin/env python3
"""Tests de `mesure_affichages_repetes.py` (P2-583) : `python3 -m unittest
discover -s bench`. Contenus synthétiques."""

import os
import random
import tempfile
import unittest

import mesure_affichages_repetes as m


class Plan(unittest.TestCase):
    def test_monte_jusqu_a_dix_millions_de_codes(self):
        self.assertEqual(max(m.CODES), 10_000_000)
        self.assertEqual(max(m.CODES_CHAINES), 10_000_000)

    def test_deux_longueurs_de_glyphe(self):
        for L in m.LONGUEURS:
            n = [1 for _, _, l, *_ in m.plan() if l == L]
            self.assertGreaterEqual(len(n), len(m.CODES))


class Construction(unittest.TestCase):
    def test_un_seul_etat_un_seul_glyphe(self):
        octets, ex = m.affichages(random.Random(1), 100, 5000)
        self.assertTrue(octets.startswith(b"%PDF"))
        self.assertLess(ex, 400)

    def test_executes_independants_du_nombre_de_codes(self):
        _, a = m.affichages(random.Random(1), 100, 1_000)
        _, b = m.affichages(random.Random(1), 100, 100_000)
        self.assertEqual(a, b)

    def test_plusieurs_chaines_comptent_chacune(self):
        _, a = m.affichages(random.Random(1), 100, 1_000, 1)
        _, b = m.affichages(random.Random(1), 100, 1_000, 10)
        self.assertEqual(b - a, 2 * 9)  # `(...) Tj` : 2 lexèmes de plus


class Generation(unittest.TestCase):
    def test_graine_explicite_reproductible(self):
        petit = [("t3_x", "une chaîne, L = 10", 10, 500, 1)]
        ancien = m.plan
        m.plan = lambda: petit
        try:
            with tempfile.TemporaryDirectory() as a, \
                    tempfile.TemporaryDirectory() as b:
                m.generer(a, 42)
                m.generer(b, 42)
                for f in sorted(os.listdir(a)):
                    with open(os.path.join(a, f), "rb") as x, \
                            open(os.path.join(b, f), "rb") as y:
                        self.assertEqual(x.read(), y.read(), f)
        finally:
            m.plan = ancien


if __name__ == "__main__":
    unittest.main()
