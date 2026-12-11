import json
import re
import unittest

import mesure_surmasquage_b5_b7 as b


class TestMesureSurmasquageB5B7(unittest.TestCase):
    def test_reproductible_et_graine(self):
        a = b.temoins(42)
        self.assertEqual(a, b.temoins(42))
        self.assertNotEqual(a, b.temoins(7))
        self.assertGreaterEqual(len(a), 150)

    def test_trois_familles_presentes_et_pr(self):
        fams = {t["famille"] for t in b.temoins(42)}
        for pref in ("b5_", "b6_", "b7_"):
            self.assertTrue(any(f.startswith(pref) for f in fams), pref)
        for f in fams:
            self.assertIn(f, b.PR)

    def test_ids_uniques_cible_et_neutres_dans_le_texte(self):
        a = b.temoins(42)
        self.assertEqual(len({t["id"] for t in a}), len(a))
        for t in a:
            self.assertIn(t["cible"], t["text"])
            for n in t["neutres"]:
                self.assertIn(n, t["text"])
            if t["date"]:
                self.assertIn(t["date"], t["text"])

    def test_aucune_donnee_personnelle_structuree(self):
        for t in b.temoins(42):
            x = t["text"]
            self.assertIsNone(re.search(r"\d{9,}", x.replace(" ", "")), x)
            self.assertNotIn("@", x)
            for an in re.findall(r"/(\d{4})\b", x):
                self.assertGreaterEqual(int(an), 2006, x)

    def test_score_compte_les_mots_hors_neutres(self):
        corpus = [{"id": "x", "famille": "b5_voie_type",
                   "text": "Il reste 2 place du lycée Pasteur.",
                   "cible": "place", "neutres": ["Pasteur"], "date": None}]
        i = corpus[0]["text"].index("2 place")
        spans = {"x": {"defaut": [["adresse", i, i + 7]], "option": []}}
        agg = b.compte(corpus, spans, "defaut", set())
        a = agg[("b5_voie_type", "")]
        self.assertEqual(a["mots"], 6)  # « Pasteur » exclu
        self.assertEqual(a["masques"], 2)
        self.assertEqual(a["cible_masquee"], 1)
        self.assertEqual(agg[("b5_voie_type", "hors_insee")]["phrases"], 1)

    def test_date_masquee_comptee_seulement_avec_date(self):
        corpus = [{"id": "y", "famille": "b7_mots_usage",
                   "text": "Bilan - 12/03/2016 - 10 ans", "cible": "Bilan",
                   "neutres": [], "date": "12/03/2016"}]
        spans = {"y": {"defaut": [], "option": [["dateNaissance", 8, 18]]}}
        self.assertEqual(
            b.compte(corpus, spans, "defaut", set())[("b7_mots_usage", "")]
            ["date_masquee"], 0)
        self.assertEqual(
            b.compte(corpus, spans, "option", set())[("b7_mots_usage", "")]
            ["date_masquee"], 1)

    def test_tableau_imprime_les_trois_ensembles(self):
        corpus = b.temoins(42)
        spans = {t["id"]: {"defaut": [], "option": []} for t in corpus}
        txt = b.tableau(corpus, spans, "defaut", set())
        for g in ("B5", "B6", "B7"):
            self.assertIn(f"**{g} ensemble**", txt)
        json.dumps(txt)


if __name__ == "__main__":
    unittest.main()
