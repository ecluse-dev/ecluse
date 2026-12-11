"""Tests de mesure_date_age_variantes.py (P2-526). Données synthétiques."""

import re
import unittest

import mesure_date_age_variantes as m


class Generateur(unittest.TestCase):
    def test_deterministe_et_graine(self):
        self.assertEqual(m.generer(10, 42), m.generer(10, 42))
        self.assertNotEqual(m.generer(10, 42), m.generer(10, 43))

    def test_un_seul_ecart_par_variante(self):
        for d in m.generer(30, 42):
            annee = int(re.search(r"(\d{2,4})$", d["date"]).group(1))
            if d["variante"] == "annee_2_chiffres":
                self.assertLess(annee, 100)
                continue
            self.assertGreater(annee, 1900)
            if d["variante"] == "age_en_lettres":
                self.assertNotRegex(d["text"], r"\d+ ans")
                continue
            age = int(re.search(r"(\d+) ans", d["text"]).group(1))
            ecart = {"concordant": 0, "age_plus2": 2, "age_moins3": -3}
            ecart_lu = age - (2026 - annee)
            if d["variante"] in ecart:
                self.assertEqual(ecart_lu, ecart[d["variante"]])
            else:
                self.assertEqual(abs(ecart_lu), 1)

    def test_en_lettres(self):
        self.assertEqual(m.en_lettres(73), "soixante-treize")
        self.assertEqual(m.en_lettres(21), "vingt et un")
        self.assertEqual(m.en_lettres(80), "quatre-vingts")
        self.assertEqual(m.en_lettres(91), "quatre-vingt-onze")


class Scoreur(unittest.TestCase):
    def sortie(self, d, off, on):
        return {"id": d["id"], "demo_off": off, "demo_on": on,
                "sas_off": off, "sas_on": on}

    def test_compte_et_fuite_nouvelle(self):
        d = m.generer(1, 42)[0]
        masque = d["text"].replace(d["date"], "[DATE_1]")
        t, nouvelles = m.compte([d], [self.sortie(d, d["text"], masque)])
        self.assertEqual(t[("sas", "off", d["variante"])], [1, 1])
        self.assertEqual(t[("sas", "on", d["variante"])], [1, 0])
        self.assertEqual(nouvelles, 0)
        _, nouvelles = m.compte([d], [self.sortie(d, masque, d["text"])])
        self.assertEqual(nouvelles, 2)

    def test_sortie_manquante(self):
        with self.assertRaises(SystemExit):
            m.compte(m.generer(1, 42), [])


if __name__ == "__main__":
    unittest.main()
