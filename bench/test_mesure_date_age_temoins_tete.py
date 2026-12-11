"""Tests de mesure_date_age_temoins_tete.py (P2-523). Données synthétiques."""

import unittest

import mesure_date_age_temoins_tete as m


class Generateur(unittest.TestCase):
    def test_deterministe_et_graine(self):
        self.assertEqual(m.generer(42), m.generer(42))
        self.assertNotEqual(m.generer(42), m.generer(43))

    def test_familles_et_effectifs_de_la_sonde(self):
        docs = m.generer(42)
        for fam, mots in m.TEMOINS.items():
            self.assertEqual(
                sum(d["famille"] == fam for d in docs), len(mots), fam)
        self.assertEqual(
            sum(len(v) for v in m.TEMOINS.values()), 72)  # 15+12+11+12+10+12

    def test_date_et_age_dans_le_texte(self):
        for d in m.generer(42):
            self.assertIn(d["date"], d["text"])
            self.assertTrue(d["text"].startswith(d["mots"] + " - "))
            self.assertTrue(d["text"].endswith(" ans"))

    def test_noms_reels_sont_des_patronymes_insee(self):
        patros = m._effectifs("patronymes_effectifs.tsv.gz")
        for d in m.generer(42):
            if d["famille"] in m.REELS:
                self.assertGreater(patros.get(m.norm(d["mots"]), 0), 0,
                                   d["id"])


class Plancher(unittest.TestCase):
    def test_mot_insee_non_epargne_et_mot_inconnu_epargne(self):
        patros = {"DOLE": 1942}
        prenoms = {}
        docs = [{"id": "a", "mots": "Dole"}, {"id": "b", "mots": "Lure"}]
        masquees = {"a", "b"}
        # seuil 0 : « Dole » (présent) reste, « Lure » (absent) est épargné.
        self.assertEqual(m.plancher(docs, 0, patros, prenoms, masquees), 1)
        # seuil 5 000 : « Dole » (1 942) devient épargnable.
        self.assertEqual(m.plancher(docs, 5000, patros, prenoms, masquees), 0)

    def test_deux_mots_un_seul_epargne_suffit(self):
        docs = [{"id": "a", "mots": "MAS Horizon"}]
        self.assertEqual(
            m.plancher(docs, 0, {"MAS": 11325}, {}, {"a"}), 0)

    def test_document_non_masque_ignore(self):
        docs = [{"id": "a", "mots": "Dole"}]
        self.assertEqual(m.plancher(docs, 0, {"DOLE": 5}, {}, set()), 0)


class Scoreur(unittest.TestCase):
    def test_sortie_manquante_est_un_echec(self):
        import json
        import os
        import tempfile
        with tempfile.TemporaryDirectory() as t:
            c, s = os.path.join(t, "c"), os.path.join(t, "s")
            with open(c, "w", encoding="utf-8") as f:
                f.write(json.dumps(m.generer(42)[0]) + "\n")
            open(s, "w").close()
            with self.assertRaises(SystemExit):
                m.scorer(c, s)


if __name__ == "__main__":
    unittest.main()
