#!/usr/bin/env python3
"""Tests du corpus « variantes de CEDEX » et de son scoreur (P2-405) :
`python3 -m unittest discover -s bench`. Donnees synthetiques."""

import unittest

import generate_corpus_cedex_variantes as g
import score_cedex_variantes as s


class CorpusTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = g.construit(42)

    def test_reproductible_a_graine_egale(self):
        self.assertEqual(self.docs, g.construit(42))
        self.assertNotEqual(self.docs, g.construit(43))

    def test_chaque_variante_sous_chaque_avant_et_page(self):
        combos = {(d["variante"], d["avant"], d["page"]) for d in self.docs}
        for v in g.VARIANTES:
            for a in g.AVANTS:
                for p in g.PAGES:
                    self.assertIn((v, a, p), combos)

    def test_arrondissement_seulement_pour_les_villes_a_arrondissements(self):
        villes = {d["commune"] for d in self.docs
                  if d["variante"] == "arrondissement"}
        self.assertEqual(villes, {"Paris", "Lyon", "Marseille"})

    def test_parties_pointent_le_bon_texte(self):
        for d in self.docs:
            t, p = d["text"], d["parties"]
            self.assertRegex(t[slice(*p["cp"])], r"^\d{5}$")
            self.assertEqual(t[slice(*p["cedex"])].lower().replace("é", "e"),
                             "cedex")
            self.assertTrue(t[slice(*p["commune"])].strip())
            if "numero" in p:
                self.assertRegex(t[slice(*p["numero"])], r"^\d{2,3}$")
            if d["variante"] == "sans_numero":
                self.assertNotIn("numero", p)
            for a, b in p.values():
                self.assertLess(a, b)
                self.assertFalse(t[a:b].isspace())

    def test_ligne_vide_et_voisins(self):
        for d in self.docs:
            if d["variante"] == "ligne_vide":
                self.assertIn("\n\n", d["text"].split(":\n", 1)[1])
            if d["variante"] == "telephone_meme_ligne":
                v = d["text"][slice(*d["parties"]["voisin"])]
                self.assertRegex(v, r"^0\d( \d\d){4}$")
            if d["variante"] == "nom_meme_ligne":
                v = d["text"][slice(*d["parties"]["voisin"])]
                self.assertIn(v, g.NOMS)
            if d["variante"] == "nom_ligne_cp":
                v = d["text"][slice(*d["parties"]["voisin"])]
                self.assertRegex(v, r"^\w+ \w+$")


class ScoreurTest(unittest.TestCase):
    def doc(self):
        # « BP 4 75001⏎Paris Cedex 01 »
        t = "BP 4 75001\nParis Cedex 01"
        return {"id": 0, "text": t, "variante": "base", "avant": "bp",
                "page": "cp_fin", "commune": "Paris",
                "parties": {"avant": [0, 4], "cp": [5, 10],
                            "commune": [11, 16], "cedex": [17, 22],
                            "numero": [23, 25]}}

    def test_tout_masque_rien_en_clair(self):
        d = self.doc()
        pred = {"id": 0, "entities": [{"type": "adresse", "start": 0,
                                       "end": 25}]}
        self.assertFalse(any(s.juge(d, pred).values()))

    def test_une_partie_oubliee_est_comptee(self):
        d = self.doc()
        pred = {"id": 0, "entities": [{"type": "adresse", "start": 5,
                                       "end": 22}]}
        j = s.juge(d, pred)
        self.assertTrue(j["numero"])
        self.assertFalse(j["commune"])

    def test_ligne_bp_non_jugee_et_comptes(self):
        d = self.doc()
        pred = {"id": 0, "entities": []}
        stats, refus, _ = s.compte([d], {0: pred})
        c = stats[("variante", "base")]
        self.assertNotIn("avant_presente", c)
        self.assertEqual(c["adresse_en_clair"], 1)
        self.assertEqual(c["commune_clair"], 1)
        self.assertEqual(refus, 0)

    def test_refus_compte_a_part(self):
        d = self.doc()
        stats, refus, _ = s.compte([d], {0: {"id": 0, "entities": [],
                                              "refuse": True}})
        self.assertEqual(refus, 1)
        self.assertFalse(stats)


if __name__ == "__main__":
    unittest.main()
