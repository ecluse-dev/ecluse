"""Tests de `generate_corpus_nombres_ordinaires.py` et `score_nombres_ordinaires.py` (P2-837)."""

import random
import re
import unittest

import generate_corpus_nombres_ordinaires as g
import score_nombres_ordinaires as s


class GenerateurTest(unittest.TestCase):
    def test_au_moins_une_lettre_d_ocr_et_aucune_autre(self):
        rng = random.Random(1)
        for longueur in (9, 11):
            for _ in range(200):
                d = g.document(longueur, "lot", rng)
                valeur = re.search(r"[0-9OolI ]{9,}", d["text"]).group(0)
                compact = valeur.replace(" ", "")
                self.assertEqual(len(compact), longueur)
                self.assertRegex(compact, "[OolI]")

    def test_graine_deterministe_et_aucune_entite(self):
        a = g.document(9, "piece", random.Random(5))
        b = g.document(9, "piece", random.Random(5))
        self.assertEqual(a, b)
        self.assertEqual(a["entities"], [])

    def test_ecritures_usuelles_et_autres(self):
        rng = random.Random(2)
        vues = {(9, "usuelle"): set(), (11, "usuelle"): set()}
        for _ in range(400):
            for longueur in (9, 11):
                d = g.document(longueur, "lot", rng)
                if d["ecriture"] == "usuelle":
                    valeur = re.search(r"[0-9OolI ]{9,}", d["text"]).group(0).strip()
                    vues[(longueur, "usuelle")].add(
                        tuple(len(x) for x in valeur.split(" ")))
        self.assertEqual(vues[(9, "usuelle")], {(9,), (3, 3, 3), (2, 3, 3, 1)})
        self.assertEqual(vues[(11, "usuelle")], {(11,), (5, 5, 1)})


class ScoreTest(unittest.TestCase):
    def test_compte_en_plus_et_en_moins(self):
        corpus = [{"id": i, "longueur": 9, "ecriture": "usuelle"} for i in range(4)]
        avant = {0: {"entities": [1]}, 1: {"entities": []},
                 2: {"entities": []}, 3: {"entities": [1]}}
        apres = {0: {"entities": [1]}, 1: {"entities": [1]},
                 2: {"entities": []}, 3: {"entities": []}}
        r = s.score(corpus, apres, avant)[(9, "usuelle")]
        self.assertEqual(r, [4, 2, 1, 1])


if __name__ == "__main__":
    unittest.main()
