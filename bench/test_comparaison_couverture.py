#!/usr/bin/env python3
"""Tests de `comparaison_couverture.py` (P2-352) : donnees synthetiques."""

import unittest

import comparaison_couverture as cc

DOC = {"id": 1, "text": "ab cd ef"}


def pred(*spans):
    return {"id": 1, "entities": [{"start": s, "end": e} for s, e in spans]}


class CompareTest(unittest.TestCase):
    def test_identique(self):
        self.assertEqual(
            cc.compare([DOC], [pred((0, 2))], [pred((0, 2))]), ([], [], 1, 0))

    def test_moins_masque(self):
        self.assertEqual(
            cc.compare([DOC], [pred((0, 5))], [pred((0, 2))]), ([1], [], 0, 0))

    def test_plus_masque(self):
        self.assertEqual(
            cc.compare([DOC], [pred((0, 2))], [pred((0, 5))]), ([], [1], 0, 0))

    def test_le_blanc_ne_compte_pas(self):
        self.assertEqual(
            cc.compare([DOC], [pred((0, 3))], [pred((0, 2))]), ([], [], 1, 0))

    def test_decale_est_moins_masque(self):
        # Un caractere perdu et un autre gagne : le perdu suffit.
        self.assertEqual(
            cc.compare([DOC], [pred((0, 2))], [pred((3, 5))]), ([1], [], 0, 0))

    def test_refus_compte_a_part(self):
        r = {"id": 1, "refuse": True, "entities": []}
        self.assertEqual(cc.compare([DOC], [r], [pred((0, 2))]), ([], [], 0, 1))


if __name__ == "__main__":
    unittest.main()
