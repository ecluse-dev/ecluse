#!/usr/bin/env python3
"""Tests de `mesure_formulaires_traces.py` (P2-582) : `python3 -m unittest
discover -s bench`. Contenus synthétiques."""

import os
import random
import tempfile
import unittest

import mesure_formulaires_traces as m
from mesure_cout_par_lexeme import mots


class Plan(unittest.TestCase):
    def test_grille_principale_complete(self):
        l = [(L, d) for _, fam, _, L, d in m.plan() if fam == "l"]
        self.assertEqual(len(l), len(m.LONGUEURS) * len(m.DESSINS))
        self.assertEqual(min(L for L, _ in l), 100_000)
        self.assertEqual(max(L for L, _ in l), 2_000_000)
        self.assertEqual(min(d for _, d in l), 1)
        self.assertEqual(max(d for _, d in l), 30)

    def test_autres_familles_aux_quatre_coins(self):
        for op in ("c", "ref"):
            n = [1 for _, fam, *_ in m.plan() if fam == op]
            self.assertEqual(len(n), len(m.GRILLE_COINS), op)


class Accord(unittest.TestCase):
    def test_sous_le_budget_lu(self):
        self.assertEqual(m.accord("lu", m.BUDGET), "oui")

    def test_au_dessus_refus(self):
        self.assertEqual(m.accord("refus:pdf_trop_complexe", m.BUDGET + 1),
                         "oui")

    def test_ecarts_nommes(self):
        self.assertEqual(m.accord("lu", m.BUDGET + 1), "lu au-dessus")
        self.assertEqual(m.accord("refus:x", 10), "refusé en dessous")


class Generation(unittest.TestCase):
    def test_graine_explicite_reproductible(self):
        # Petite grille : on n'écrit pas les 25 documents (2 M lexèmes).
        petit = [("form_l_1000_x2", "l", "l", 1000, 2)]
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
                with open(os.path.join(a, "manifeste.tsv")) as f:
                    lignes = [l.split("\t") for l in f.read().splitlines()]
                self.assertEqual(len(lignes), 2)
                for l in lignes:
                    self.assertEqual(len(l), 6)
        finally:
            m.plan = ancien

    def test_executes_par_construction(self):
        from mesure_cout_par_lexeme import formulaire
        _, ex = formulaire(random.Random(1), 1000, 5, "l")
        # 5 dessins de (~1 000 + 2) lexèmes, plus l'en-tête.
        self.assertGreater(ex, 5 * 1000)
        self.assertLess(ex, 5 * 1100 + 50)


class Regression(unittest.TestCase):
    def test_droite_exacte(self):
        a, b, r2 = m.regression([(0, 5.0), (10, 15.0), (20, 25.0)])
        self.assertAlmostEqual(a, 5.0)
        self.assertAlmostEqual(b, 1.0)
        self.assertAlmostEqual(r2, 1.0)


if __name__ == "__main__":
    unittest.main()
