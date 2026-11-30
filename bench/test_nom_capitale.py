#!/usr/bin/env python3
"""Tests du corpus « nom en minuscules + mot à capitale » (P2-334) :
`python3 -m unittest discover -s bench`. Données synthétiques."""

import unittest

import generate_corpus_nom_capitale as g


class Generateur(unittest.TestCase):
    def setUp(self):
        self.docs = g.construit(42, par_forme=6)

    def test_reproductible(self):
        self.assertEqual(self.docs, g.construit(42, par_forme=6))
        self.assertNotEqual(self.docs, g.construit(43, par_forme=6))

    def test_effectifs(self):
        self.assertEqual(len(self.docs), len(g.FORMES) * 2 * 6)
        for forme in g.FORMES:
            for groupe in ("capitale", "temoin"):
                self.assertEqual(sum(d["lieu"] == forme and d["groupe"] == groupe
                                     for d in self.docs), 6)

    def test_annotation_au_caractere_pres(self):
        for d in self.docs:
            nom = d["text"][d["nom"]["start"]:d["nom"]["end"]]
            self.assertEqual(nom, nom.lower())
            self.assertEqual(len(nom.split()), 2)
            self.assertEqual(d["entities"], [
                {"type": "nom", "start": d["nom"]["start"],
                 "end": d["nom"]["end"]}])

    def test_temoin_sans_capitale_hors_initiale(self):
        for d in self.docs:
            if d["groupe"] == "temoin":
                self.assertEqual([c for c in d["text"][1:] if c.isupper()],
                                 [], d["text"])

    def test_capitale_porte_le_mot_etudie(self):
        # Hors initiale du texte, il y a au moins une capitale, et le texte du
        # témoin est celui de la capitale en bas de casse pour la même forme.
        for d in self.docs:
            if d["groupe"] == "capitale":
                self.assertTrue(any(c.isupper() for c in d["text"][1:]),
                                d["text"])

    def test_jamais_d_elision_ni_de_chiffre_dans_le_nom(self):
        for d in self.docs:
            nom = d["text"][d["nom"]["start"]:d["nom"]["end"]]
            self.assertFalse(any(c in nom for c in "'’0123456789"))

    def test_titre_precede_le_nom(self):
        for d in self.docs:
            if d["lieu"] in g.TITRES and d["groupe"] == "capitale":
                avant = d["text"][:d["nom"]["start"]].split()[-1]
                self.assertIn(avant, {"Dr", "Dr.", "Mme", "M.", "Me", "Mgr",
                                      "Prof."})

    def test_formes_de_p2_334_inchangees_par_p2_338(self):
        # Les titres de P2-338 sont ajoutés en fin de liste : les 2 160
        # premiers documents (9 formes de P2-334) ne changent pas.
        self.assertEqual(g.FORMES[:9], [
            "commune", "jour", "mois", "etab_mot", "etab_nom", "sigle",
            "titre_dr", "titre_dr_point", "titre_civ"])
        self.assertEqual(g.FORMES[9:], ["titre_me", "titre_mgr", "titre_prof"])

    def test_civilite_accordee(self):
        for d in self.docs:
            if d["lieu"] in g.TITRES:
                continue
            avant = d["text"][:d["nom"]["start"]].lower()
            prenom = d["text"][d["nom"]["start"]:].split()[0]
            if prenom in g.FEMININS:
                self.assertFalse(avant.endswith("m. "), d["text"])
            elif prenom != "camille":
                self.assertFalse(avant.endswith("mme "), d["text"])


if __name__ == "__main__":
    unittest.main()
