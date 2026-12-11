"""Tests de mesure_nom_tete_gain.py (P2-531). Données synthétiques."""

import unittest

import mesure_nom_tete_gain as m


class Gains(unittest.TestCase):
    def test_gain_et_filtre_de_seuil(self):
        docs = [{"id": "a", "famille": "f", "mots": "Martin"},
                {"id": "b", "famille": "f", "mots": "Bilan"},
                {"id": "c", "famille": "f", "mots": "Dole"}]
        avant = {i: {"sas_off": f"{w} - 12/03/2016"}
                 for i, w in (("a", "Martin"), ("b", "Bilan"), ("c", "Dole"))}
        apres = {"a": {"sas_off": "[NOM] - 12/03/2016"},
                 "b": {"sas_off": "[NOM] - 12/03/2016"},
                 "c": {"sas_off": "Dole - 12/03/2016"}}
        patros = {"MARTIN": 235000, "DOLE": 1942}
        t = m.gains(docs, avant, apres, patros, {})
        n, a, b, g, cons = t["f"]
        self.assertEqual((n, a, b, g), (3, 0, 2, 2))
        self.assertEqual(cons[1], 1)       # Bilan est inconnu de l'INSEE
        self.assertEqual(cons[20000], 1)   # Martin seul passe 20 000

    def test_mot_en_clair_mot_entier_sans_casse(self):
        self.assertTrue(m.mot_en_clair("Dole", "dole - 12/03/2016"))
        self.assertFalse(m.mot_en_clair("Dole", "Doleance - 12/03/2016"))


if __name__ == "__main__":
    unittest.main()
