"""Tests de generate_corpus_dates_sans_naissance.py et
score_dates_sans_naissance.py (P2-470). Données synthétiques."""

import unittest

import generate_corpus_dates_sans_naissance as gen
import score_dates_sans_naissance as sc


class Generateur(unittest.TestCase):
    def test_deterministe_et_graine(self):
        self.assertEqual(gen.generer(20, 42), gen.generer(20, 42))
        self.assertNotEqual(gen.generer(20, 42), gen.generer(20, 43))

    def test_chaque_date_figure_dans_son_texte(self):
        docs = gen.generer(60, 42)
        self.assertEqual(len(docs), 60 * len(gen.GABARITS))
        for d in docs:
            self.assertIn(d["date"], d["text"])
        self.assertEqual(len({d["id"] for d in docs}), len(docs))

    def test_naissance_dans_ses_bornes_et_formes_couvertes(self):
        docs = gen.generer(60, 42)
        for d in docs:
            if d["contexte"].startswith("naissance"):
                self.assertTrue(any(str(a) in d["date"]
                                    for a in range(1930, 2009)))
        self.assertEqual({d["forme"] for d in docs}, set(gen.FORMES))


class Scoreur(unittest.TestCase):
    def test_wilson_bornes(self):
        lo, hi = sc.wilson(0, 100)
        self.assertEqual(lo, 0.0)
        self.assertGreater(hi, 0.0)
        lo, hi = sc.wilson(100, 100)
        self.assertAlmostEqual(hi, 1.0)
        lo, hi = sc.wilson(50, 100)
        self.assertLess(lo, 0.5)
        self.assertGreater(hi, 0.5)
        self.assertEqual(sc.wilson(0, 0), (0.0, 0.0))

    def test_compte_en_clair(self):
        docs = [
            {"id": "a", "contexte": "c", "forme": "numerique", "date": "01/02/2020",
             "gabarit": "g {d}"},
            {"id": "b", "contexte": "c", "forme": "numerique", "date": "03/04/2021",
             "gabarit": "g {d}"},
        ]
        sorties = [{"id": "a", "masque": "vu le 01/02/2020"},
                   {"id": "b", "masque": "vu le [DATE_NAISSANCE_1]"}]
        ctx, fin, gab = sc.compte(docs, sorties)
        self.assertEqual(ctx["c"], [2, 1])

    def test_sortie_manquante_est_un_echec(self):
        docs = [{"id": "a", "contexte": "c", "forme": "iso", "date": "x",
                 "gabarit": "g"}]
        with self.assertRaises(SystemExit):
            sc.compte(docs, [])


if __name__ == "__main__":
    unittest.main()
