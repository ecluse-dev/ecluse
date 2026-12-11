#!/usr/bin/env python3
"""Tests du corpus « espaces insécables » de la garde (P2-519) :
`python3 -m unittest discover -s bench`. Données synthétiques."""

import os
import re
import unittest

import generate_corpus_insecable as gi

ICI = os.path.dirname(os.path.abspath(__file__))


class CorpusTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = gi.construit(400, 42)

    def test_deterministe_a_graine_egale(self):
        self.assertEqual(self.docs, gi.construit(400, 42))
        self.assertNotEqual(self.docs, gi.construit(400, 43))

    def test_chaque_document_porte_une_insecable(self):
        for d in self.docs:
            self.assertTrue(
                " " in d["text"] or " " in d["text"], d["id"])

    def test_les_deux_blancs_sont_presents(self):
        texte = "".join(d["text"] for d in self.docs)
        self.assertIn(" ", texte)
        self.assertIn(" ", texte)

    def test_familles_et_lieux_couverts_et_equilibres(self):
        vus = {(d["famille"], d["lieu"]) for d in self.docs}
        attendus = {(f, lieu) for f in gi.FAMILLES for lieu in gi.LIEUX[f]}
        self.assertEqual(vus, attendus)
        compte = {}
        for d in self.docs:
            compte[(d["famille"], d["lieu"])] = compte.get(
                (d["famille"], d["lieu"]), 0) + 1
        self.assertLessEqual(max(compte.values()) - min(compte.values()), 1)

    def test_positions_de_l_entite_exactes(self):
        for d in self.docs:
            e = d["entities"][0]
            valeur = d["text"][e["start"]:e["end"]]
            self.assertTrue(
                " " in valeur or " " in valeur, d["id"])
            self.assertFalse(valeur[0].isspace() or valeur[-1].isspace())

    def test_identifiants_calcules_valides(self):
        for d in self.docs:
            if d["lieu"] not in ("nir", "iban"):
                continue
            e = d["entities"][0]
            brut = re.sub("[  ]", "", d["text"][e["start"]:e["end"]])
            if d["lieu"] == "nir":
                corps, cle = (brut[:13].replace("2A", "19")
                              .replace("2B", "18"), int(brut[13:]))
                self.assertEqual(97 - int(corps) % 97, cle, d["id"])
            else:
                rearr = brut[4:] + brut[:4]
                num = "".join(str(int(c, 36)) for c in rearr)
                self.assertEqual(int(num) % 97, 1, d["id"])


class GardeTest(unittest.TestCase):
    def test_jeu_declare_dans_la_garde(self):
        with open(os.path.join(ICI, "garde_couverture.sh"),
                  encoding="utf-8") as f:
            garde = f.read()
        self.assertRegex(garde, re.compile(
            r"generate_corpus_insecable\.py --n 400 --seed 42.*\n.*"
            r"jeu flou insecable"))
        self.assertEqual(re.findall(r'\bgen "[^"]*"\S', garde), [])


if __name__ == "__main__":
    unittest.main()
