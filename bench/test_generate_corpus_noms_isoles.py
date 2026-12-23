"""Tests du corpus de noms isolés et de son comptage (P2-988)."""

import unittest

import generate_corpus_noms_isoles as g


class Corpus(unittest.TestCase):
    def setUp(self):
        self.docs = g.documents()

    def test_noms_par_forme(self):
        comptes = {}
        for d in self.docs:
            comptes[d["forme"]] = comptes.get(d["forme"], 0) + len(d["personnes"])
        self.assertEqual(set(comptes), set(g.FORMES))
        self.assertGreaterEqual(min(comptes.values()), 75)
        self.assertGreaterEqual(sum(comptes.values()), 300)

    def test_positions_et_plan_de_base(self):
        textes = [d["text"] for d in self.docs]
        self.assertEqual(len(textes), len(set(textes)))
        for d in self.docs:
            self.assertNotIn("{", d["text"])
            self.assertTrue(all(ord(c) < 0x10000 for c in d["text"]))
            for debut, fin in d["personnes"]:
                nom = d["text"][debut:fin]
                self.assertEqual(nom, nom.strip())
                self.assertTrue(nom)


class Comptage(unittest.TestCase):
    DOCS = [{"id": 0, "forme": "prenom_seul", "text": "Vu Aaa et Bbb",
             "personnes": [[3, 6], [10, 13]]}]

    def test_nom_en_clair_des_qu_une_lettre_reste(self):
        preds = {0: {"r": [["nom", 3, 6], ["nom", 10, 12]],
                     "listes": [[True, False], [False, False]]}}
        self.assertEqual(
            g.compte(self.DOCS, preds, "r"),
            {"prenom_seul": {"noms": 2, "en_clair": 1,
                             "en_clair_par_liste": {"aucune": 1}}})

    def test_prediction_manquante_refusee(self):
        with self.assertRaises(ValueError):
            g.compte(self.DOCS, {}, "r")

    def test_cout_d_une_regle(self):
        noms = [{"id": 0, "text": "Vu Aaa", "personnes": [[3, 6]]}]
        travail = [{"id": 0, "genre": "planning", "forme": "prose",
                    "text": "Salle vide", "personnes": []}]
        res = g.cout_des_regles(
            noms, {0: {"id": 0, "R": [["nom", 3, 6]]}},
            travail, {0: {"id": 0, "R": [["nom", 0, 5]]}})
        self.assertEqual(res["R"], {"noms": 0, "mots_noms_travail": 0,
                                    "phrases": 1, "mots": 1})


if __name__ == "__main__":
    unittest.main()
