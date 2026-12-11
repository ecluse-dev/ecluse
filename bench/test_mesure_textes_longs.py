import json
import os
import tempfile
import unittest

import mesure_textes_longs as m


class TestMesureTextesLongs(unittest.TestCase):
    def corpus(self, seed=42, n=60):
        with tempfile.TemporaryDirectory() as d:
            chemin = os.path.join(d, "c.jsonl")
            m.generate(n, seed, chemin)
            return m.lire(chemin)

    def test_reproductible_et_taille(self):
        a, b = self.corpus(), self.corpus()
        self.assertEqual(a, b)
        self.assertGreaterEqual(len(a), 50)
        self.assertNotEqual(a, self.corpus(seed=7))

    def test_trois_paragraphes_et_offsets(self):
        for d in self.corpus():
            self.assertGreaterEqual(len(d["text"].split("\n\n")), 3)
            for e in d["entities"]:
                self.assertLess(e["start"], e["end"])
                self.assertNotIn("\n", d["text"][e["start"]:e["end"]])
                self.assertIn(e["type"], {"nom", "date_naissance", "adresse",
                                          "telephone", "email", "nir", "iban",
                                          "etablissement"})

    def test_score_vide_et_parfait(self):
        c = self.corpus(n=5)
        total, clair, _ = m.score(c, [{"id": d["id"], "entities": []} for d in c])
        self.assertEqual(total, clair)
        parfait = [{"id": d["id"], "entities": d["entities"]} for d in c]
        _, clair, ids = m.score(c, parfait)
        self.assertEqual(sum(clair.values()), 0)
        self.assertFalse(any(ids.values()))

    def test_fuite_partielle_comptee_au_caractere(self):
        doc = {"id": 1, "text": "x" * 20,
               "entities": [{"type": "nom", "start": 2, "end": 12}]}
        pred = [{"id": 1, "entities": [{"type": "nom", "start": 2, "end": 8}]}]
        total, clair, ids = m.score([doc], pred)
        self.assertEqual((total["nom"], clair["nom"]), (10, 4))
        self.assertEqual(ids["nom"], {1})


if __name__ == "__main__":
    unittest.main()
