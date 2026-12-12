#!/usr/bin/env python3
"""Tests de `mesure_cout_par_lexeme.py` (P2-571) : `python3 -m unittest
discover -s bench`. Contenus synthétiques ; les comptes de lexèmes attendus
ont été vérifiés une fois contre `contentTokenCount` (lib/), voir la PR."""

import os
import random
import tempfile
import unittest

import mesure_cout_par_lexeme as m


class Comptes(unittest.TestCase):
    def test_lexemes_comme_le_garde(self):
        self.assertEqual(m.mots("0 0 m 1 1 l S"), 7)
        self.assertEqual(m.mots("[(a) -10 (b)] TJ"), 6)
        self.assertEqual(m.mots("BT /F1 9 Tf (ab) Tj ET"), 7)
        self.assertEqual(m.mots("q Q q Q"), 4)

    def test_corps_proches_de_la_cible(self):
        for op in m.OPS:
            _, n = m.corps_trace(random.Random(1), 3000, op)
            self.assertLessEqual(abs(n - 3000), 8, op)
        for op in ("Tj", "TJ"):
            _, n = m.corps_texte(random.Random(1), 3000, op)
            self.assertLessEqual(abs(n - 3000), 8, op)

    def test_formulaire_compte_chaque_execution(self):
        _, ex = m.formulaire(random.Random(1), 1000, 10)
        # 10 exécutions de (~1 000 + 2 lexèmes du `Do`) et l'en-tête.
        self.assertLessEqual(abs(ex - 10 * 1002 - m.mots(m.ENTETE)), 10 * 8)

    def test_type3_compte_une_execution_par_taille(self):
        _, ex = m.type3_tailles(random.Random(1), 1000, 20)
        self.assertGreaterEqual(ex, 20 * 990)
        self.assertLessEqual(ex, 20 * 1000 + 20 * 5 + 100)

    def test_type3_meme_etat_compte_une_fois(self):
        _, ex = m.type3_meme_etat(random.Random(1), 1000, 500)
        self.assertLess(ex, 1100)

    def test_motif_compte_trois_par_remplissage(self):
        _, ex = m.motif(random.Random(1), 1000, 10, "fin")
        self.assertGreaterEqual(ex, 3 * 10 * 990)


class Generation(unittest.TestCase):
    def test_graine_explicite_reproductible(self):
        with tempfile.TemporaryDirectory() as a, \
                tempfile.TemporaryDirectory() as b, \
                tempfile.TemporaryDirectory() as c:
            m.generer(a, 7)
            m.generer(b, 7)
            m.generer(c, 8)
            noms = sorted(os.listdir(a))
            self.assertEqual(noms, sorted(os.listdir(b)))
            for nom in noms:
                with open(os.path.join(a, nom), "rb") as f1, \
                        open(os.path.join(b, nom), "rb") as f2:
                    self.assertEqual(f1.read(), f2.read(), nom)
            with open(os.path.join(a, "page_l_10000.pdf"), "rb") as f1, \
                    open(os.path.join(c, "page_l_10000.pdf"), "rb") as f2:
                self.assertNotEqual(f1.read(), f2.read())

    def test_cinq_tailles_par_famille(self):
        par_famille = {}
        for _, fam, _, _ in m.plan():
            par_famille[fam] = par_famille.get(fam, 0) + 1
        for fam, n in par_famille.items():
            if fam != "base":
                self.assertGreaterEqual(n, 5, fam)


class Regression(unittest.TestCase):
    def test_droite_exacte(self):
        a, b, r2 = m.regression([(1000, 2.0), (2000, 3.0), (3000, 4.0)])
        self.assertAlmostEqual(a, 1.0)
        self.assertAlmostEqual(b, 1.0)  # 1 ms pour 1 000 lexèmes = 1 µs
        self.assertAlmostEqual(r2, 1.0)


if __name__ == "__main__":
    unittest.main()
