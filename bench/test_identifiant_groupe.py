"""Tests du corpus « identifiant groupé précédé d'un nombre » et de son
scoreur (P2-381). Données synthétiques, clés calculées."""

import unittest

from generate_corpus import luhn_digit, nir_key
from generate_corpus_identifiant_groupe import (AVANTS, FORMATS, SEPARATEURS,
                                                construit)
from score_identifiant_groupe import juge, mesure


class Generateur(unittest.TestCase):
    def setUp(self):
        self.docs = construit(3, 42)

    def test_reproductible_a_graine_egale(self):
        self.assertEqual(self.docs, construit(3, 42))
        self.assertNotEqual(self.docs, construit(3, 7))

    def test_effectif(self):
        formats = sum(len(f) for f in FORMATS.values())
        # `aucun` (témoin) n'a pas de séparateur : une seule cellule.
        cellules = formats * ((len(AVANTS) - 1) * len(SEPARATEURS) + 1) * 2
        self.assertEqual(len(self.docs), 3 * cellules)

    def test_offsets_et_cles(self):
        for d in self.docs:
            e = d["entities"][0]
            valeur = d["text"][e["start"]:e["end"]]
            chiffres = "".join(c for c in valeur if c.isalnum())
            self.assertEqual(valeur[0].isalnum(), True)
            self.assertEqual(valeur[-1].isalnum(), True)
            if d["type_id"] in ("finess", "rpps"):
                self.assertEqual(len(chiffres), 9 if d["type_id"] == "finess" else 11)
                self.assertEqual(luhn_digit(chiffres[:-1]), chiffres)
            else:
                self.assertEqual(len(chiffres), 15)
                self.assertEqual(f"{nir_key(chiffres[:13]):02d}", chiffres[13:])

    def test_avant_et_separateur(self):
        for d in self.docs:
            a, e = d["avant_pos"], d["entities"][0]
            self.assertLessEqual(a["end"], e["start"])
            if d["avant"] == "aucun":
                self.assertEqual(a["start"], e["start"])
                continue
            sep = SEPARATEURS[d["separateur"]]
            self.assertEqual(d["text"][a["end"]:e["start"]], sep)
            self.assertTrue(d["text"][a["end"] - 1].isalnum())

    def test_aucune_entite_sur_le_nombre_qui_precede(self):
        for d in self.docs:
            self.assertEqual(len(d["entities"]), 1)


class Scoreur(unittest.TestCase):
    def setUp(self):
        t = "FINESS 1234 123456782 noté."
        self.doc = {"id": 0, "text": t,
                    "entities": [{"type": "finess", "start": 12, "end": 21}],
                    "avant_pos": {"start": 7, "end": 11}, "type_id": "finess",
                    "format": "brut", "avant": "nombre",
                    "separateur": "espace", "contexte": "mot_cle"}

    def pred(self, *entites, **extra):
        return {"id": 0, "entities": [
            {"type": t, "start": s, "end": e} for t, s, e in entites], **extra}

    def test_couvert_et_juste(self):
        r = juge(self.doc, self.pred(("finess", 12, 21)))
        self.assertTrue(r["couvert"] and r["type_juste"])
        self.assertFalse(r["en_clair_tout"] or r["en_clair_partie"])

    def test_entierement_en_clair(self):
        r = juge(self.doc, self.pred())
        self.assertTrue(r["en_clair_tout"])
        self.assertFalse(r["en_clair_partie"])
        self.assertEqual(r["chiffres_clair"], 9)

    def test_en_partie(self):
        r = juge(self.doc, self.pred(("rpps", 7, 18)))
        self.assertTrue(r["en_clair_partie"])
        self.assertFalse(r["en_clair_tout"])
        self.assertEqual(r["chiffres_clair"], 3)
        self.assertTrue(r["avant_masque"])

    def test_type_faux_mais_couvert(self):
        r = juge(self.doc, self.pred(("rpps", 7, 21)))
        self.assertTrue(r["couvert"])
        self.assertFalse(r["type_juste"])

    def test_refus_n_est_pas_une_fuite(self):
        r = juge(self.doc, self.pred(refuse=True))
        self.assertTrue(r["refuse"])
        self.assertFalse(r["en_clair_tout"] or r["en_clair_partie"])

    def test_mesure_compte_par_famille(self):
        total, par_axe, par_famille = mesure([self.doc], [self.pred()])
        self.assertEqual(total["en_clair_tout"], 1)
        self.assertEqual(par_axe["format"]["brut"]["en_clair_tout"], 1)
        self.assertEqual(
            par_famille[("finess", "brut", "nombre")]["en_clair_tout"], 1)


if __name__ == "__main__":
    unittest.main()
