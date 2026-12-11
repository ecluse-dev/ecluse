"""Tests de mesure_nom_date_age.py (P2-525). Données synthétiques."""

import re
import unittest

import mesure_nom_date_age as m


class Generateur(unittest.TestCase):
    def test_deterministe_et_graine(self):
        self.assertEqual(m.generer(10, 42), m.generer(10, 42))
        self.assertNotEqual(m.generer(10, 42), m.generer(10, 43))

    def test_forme_nom_date_age_et_age_coherent(self):
        for d in m.generer(12, 42):
            self.assertIn(d["date"], d["text"])
            self.assertTrue(d["text"].index(d["date"]) > 0)
            annee = int(re.search(r"(?:19|20)\d\d", d["date"]).group(0))
            age = int(re.search(r"(\d+) ans", d["text"]).group(1))
            self.assertEqual(age, 2026 - annee)
            for p in d["noms"]:
                self.assertTrue(m._mot_present(p, d["text"]), d["id"])

    def test_toutes_les_familles_et_classes(self):
        docs = m.generer(3, 42)
        self.assertEqual({(d["famille"], d["classe"]) for d in docs},
                         {(f, c) for f in m.FAMILLES for c in m.CLASSES})


class Scoreur(unittest.TestCase):
    def sortie(self, d, texte_off, texte_on):
        return {"id": d["id"], "demo_off": texte_off, "demo_on": texte_on,
                "sas_off": texte_off, "sas_on": texte_on}

    def test_nom_clair_ancien_et_date_masquee_par_l_option(self):
        d = m.generer(1, 42)[0]
        t, nouvelles = m.compte(
            [d], [self.sortie(d, d["text"],
                              d["text"].replace(d["date"], "[DATE_1]"))])
        cle_off = ("demo", "off", d["famille"], d["classe"])
        cle_on = ("demo", "on", d["famille"], d["classe"])
        self.assertEqual(t[cle_off][1], 1)  # nom clair sans option
        self.assertEqual(t[cle_on][1], 1)  # et avec : fuite ancienne
        self.assertEqual((t[cle_off][3], t[cle_on][3]), (1, 0))
        self.assertEqual(nouvelles, 0)

    def test_fuite_nouvelle_detectee(self):
        d = m.generer(1, 42)[0]
        _, nouvelles = m.compte([d], [self.sortie(d, "[NOM_1]", d["text"])])
        self.assertEqual(nouvelles, 2)  # démo et sas

    def test_sortie_manquante_est_un_echec(self):
        with self.assertRaises(SystemExit):
            m.compte(m.generer(1, 42), [])

    def test_mot_entier_et_casse(self):
        self.assertTrue(m._mot_present("Zorglub", "ZORGLUB, Quenelle"))
        self.assertFalse(m._mot_present("Zorg", "Zorglub"))


if __name__ == "__main__":
    unittest.main()
