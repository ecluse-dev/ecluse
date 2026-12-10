"""Tests de generate_corpus_date_age_faux_positifs.py et
score_date_age_option.py (P2-494). Données synthétiques."""

import re
import unittest

import generate_corpus_date_age_faux_positifs as gen
import score_date_age_option as sc


class Generateur(unittest.TestCase):
    def test_deterministe_et_graine(self):
        self.assertEqual(gen.generer(20, 42), gen.generer(20, 42))
        self.assertNotEqual(gen.generer(20, 42), gen.generer(20, 43))

    def test_date_dans_le_texte_et_age_coherent_ou_non(self):
        for d in gen.generer(60, 42):
            self.assertIn(d["date"], d["text"])
            if d["contexte"] in ("duree_marquee", "age_d_une_chose"):
                annee = int(re.search(r"(?:19|20)\d\d", d["date"]).group(0))
                age = int(re.search(r"(\d+) ans", d["text"]).group(1))
                self.assertEqual(age, 2026 - annee)

    def test_aucun_contexte_n_est_une_naissance(self):
        for d in gen.generer(10, 42):
            self.assertNotIn(d["contexte"], sc.NAISSANCES)


class Scoreur(unittest.TestCase):
    def test_compte_clair_et_masque(self):
        docs = [{"id": "a", "contexte": "x", "date": "01/01/2000", "gabarit": "g"},
                {"id": "b", "contexte": "x", "date": "02/02/2000", "gabarit": "g"}]
        base = {c: "" for c in sc.CONDITIONS}
        sorties = [{"id": "a", **base, "demo_on": "01/01/2000"},
                   {"id": "b", **base}]
        ctx, _ = sc.compte(docs, sorties)
        self.assertEqual(ctx[("demo_on", "x")], [2, 1])
        self.assertEqual(ctx[("demo_off", "x")], [2, 0])

    def test_sortie_manquante_est_une_erreur(self):
        with self.assertRaises(SystemExit):
            sc.compte([{"id": "a", "contexte": "x", "date": "d",
                        "gabarit": "g"}], [])


if __name__ == "__main__":
    unittest.main()
