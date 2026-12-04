"""Tests du corpus « identifiant suivi d'un nombre ordinaire » et de son
scoreur (P2-366). Données synthétiques, clés calculées."""

import unittest

from generate_corpus import luhn_digit, nir_key
from generate_corpus_morceau_ecarte import FAMILLES, SEPARATEURS, construit
from score_morceau_ecarte import juge, mesure


class Generateur(unittest.TestCase):
    def setUp(self):
        self.docs = construit(5, 42)

    def test_reproductible_a_graine_egale(self):
        self.assertEqual(self.docs, construit(5, 42))
        self.assertNotEqual(self.docs, construit(5, 7))

    def test_effectif(self):
        self.assertEqual(len(self.docs), 5 * len(FAMILLES) * len(SEPARATEURS))

    def test_offsets_et_cles(self):
        for d in self.docs:
            e = d["entities"][0]
            chiffres = "".join(c for c in d["text"][e["start"]:e["end"]]
                               if c.isdigit())
            if d["famille"] == "nir_cle_fausse":
                self.assertEqual(len(chiffres), 15)
                self.assertNotEqual(f"{nir_key(chiffres[:13]):02d}",
                                    chiffres[13:])
            elif d["type_id"] in ("rpps", "finess", "siren"):
                self.assertEqual(luhn_digit(chiffres[:-1]), chiffres)

    def test_suite_est_un_nombre_non_annote(self):
        for d in self.docs:
            s = d["suite"]
            self.assertTrue(d["text"][s["start"]].isdigit())
            self.assertEqual(len(d["entities"]), 1)
            self.assertGreaterEqual(s["start"], d["entities"][0]["end"])


class Scoreur(unittest.TestCase):
    def doc(self):
        return {"id": 0, "text": "RPPS : 12345678903 829 euros",
                "entities": [{"type": "rpps", "start": 7, "end": 18}],
                "suite": {"start": 19, "end": 22}, "famille": "x"}

    def test_suite_masquee_et_identifiant_en_clair(self):
        d = self.doc()
        propre = {"id": 0, "entities": [{"type": "rpps", "start": 7, "end": 18}]}
        self.assertEqual(juge(d, propre),
                         {"suite_masquee": False, "id_en_clair": False})
        trop = {"id": 0, "entities": [{"type": "rpps", "start": 7, "end": 22}]}
        self.assertTrue(juge(d, trop)["suite_masquee"])
        fuite = {"id": 0, "entities": [{"type": "rpps", "start": 7, "end": 10}]}
        self.assertTrue(juge(d, fuite)["id_en_clair"])

    def test_mesure_compte_par_famille(self):
        d = self.doc()
        trop = {"id": 0, "entities": [{"type": "rpps", "start": 7, "end": 22}]}
        total, par = mesure([d], [trop])
        self.assertEqual(total["suite_masquee"], 1)
        self.assertEqual(par["x"]["suite_masquee"], 1)


if __name__ == "__main__":
    unittest.main()
