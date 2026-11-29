#!/usr/bin/env python3
"""Tests du corpus « élision devant une capitale » (P2-332) :
`python3 -m unittest discover -s bench`. Données synthétiques."""

import unittest

import analyse_elision_capitale as a
import generate_corpus_elision_capitale as g


class Generateur(unittest.TestCase):
    def setUp(self):
        self.docs = g.construit(42, par_cellule=4)

    def test_reproductible(self):
        self.assertEqual(self.docs, g.construit(42, par_cellule=4))
        self.assertNotEqual(self.docs, g.construit(43, par_cellule=4))

    def test_effectifs(self):
        # sigle : 5 formes x 2 espaces x (2 apostrophes + 1 témoin) x 4 ;
        # mot : la moitié par cellule.
        self.assertEqual(len(self.docs), 5 * 2 * 3 * 4 + 5 * 2 * 3 * 2)
        for groupe, n in (("elision", 5 * 2 * 2 * 4 + 5 * 2 * 2 * 2),
                          ("temoin", 5 * 2 * 4 + 5 * 2 * 2)):
            self.assertEqual(sum(d["groupe"] == groupe for d in self.docs), n)

    def test_annotation_au_caractere_pres(self):
        for d in self.docs:
            nom = d["text"][d["nom"]["start"]:d["nom"]["end"]]
            self.assertEqual(nom, nom.lower())
            self.assertEqual(len(nom.split()), 2)
            self.assertEqual(d["entities"], [
                {"type": "nom", "start": d["nom"]["start"],
                 "end": d["nom"]["end"]}])

    def test_casse_de_phrase(self):
        # Une seule majuscule hors lieu : l'initiale du texte.
        for d in self.docs:
            reste = d["text"][1:]
            hautes = [c for c in reste if c.isupper()]
            lieu = [m for m in g.SIGLES + g.MOTS if m in reste]
            self.assertEqual(len(lieu), 1, d["text"])
            self.assertEqual("".join(hautes),
                             "".join(c for c in lieu[0] if c.isupper()),
                             d["text"])

    def test_formes_apostrophes_espaces(self):
        el = [d for d in self.docs if d["groupe"] == "elision"]
        self.assertEqual({d["forme"] for d in el}, set(g.FORMES))
        self.assertEqual({d["apostrophe"] for d in el}, {"droite", "typo"})
        self.assertEqual({d["espace"] for d in el}, {"normal", "insecable"})
        for d in el:
            apos = g.APOSTROPHES[d["apostrophe"]]
            self.assertIn(g.FORMES[d["forme"]][1] + apos, d["text"])
            sep = g.SEPARATEURS[d["espace"]]
            self.assertIn(sep + g.FORMES[d["forme"]][1] + apos, d["text"])

    def test_temoin_sans_elision(self):
        for d in self.docs:
            if d["groupe"] == "temoin":
                self.assertNotIn("'", d["text"])
                self.assertNotIn("’", d["text"])
                self.assertIn(" " if d["espace"] == "insecable" else " ",
                              d["text"])

    def test_civilite_accordee(self):
        for d in self.docs:
            avant = d["text"][:d["nom"]["start"]]
            prenom = d["text"][d["nom"]["start"]:].split()[0]
            if prenom in g.FEMININS:
                self.assertFalse(avant.endswith("m. "), d["text"])
            elif prenom != "camille":
                self.assertFalse(avant.endswith("mme "), d["text"])


class Analyse(unittest.TestCase):
    def doc(self, i, d, f):
        return {"id": i, "groupe": "elision", "lieu": "sigle", "forme": "l",
                "nom": {"start": d, "end": f}}

    def test_fuite(self):
        doc = self.doc(0, 10, 20)
        self.assertEqual(a.fuite(doc, {"entities": []}), (True, 10, 10))
        self.assertEqual(a.fuite(doc, {"entities": [
            {"type": "nom", "start": 10, "end": 20}]}), (False, 0, 10))
        # un recouvrement partiel n'est pas « entièrement en clair »
        self.assertEqual(a.fuite(doc, {"entities": [
            {"type": "nom", "start": 5, "end": 14}]}), (False, 6, 10))

    def test_synthese(self):
        docs = [self.doc(0, 0, 10), self.doc(1, 0, 10)]
        sorties = [
            {"id": 0, "casse": "ordinaire", "entities": [], "warnings": []},
            {"id": 1, "casse": "minuscules", "warnings": ["x"],
             "entities": [{"type": "nom", "start": 0, "end": 10}]}]
        L = a.synthese(docs, sorties, lambda d: "k")["k"]
        self.assertEqual((L["docs"], L["clair"], L["chars"], L["avert"]),
                         (2, 1, 10, 1))
        self.assertEqual(L["casse"], {"ordinaire": 1, "minuscules": 1})

    def test_sorties_incompletes_refusees(self):
        with self.assertRaises(ValueError):
            a.synthese([self.doc(0, 0, 1)], [], lambda d: "k")


if __name__ == "__main__":
    unittest.main()
