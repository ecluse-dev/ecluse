"""Tests du corpus de documents entiers et de son comptage (P2-995)."""

import collections
import unittest

import generate_corpus_documents as g


class Corpus(unittest.TestCase):
    def test_au_moins_60_documents_marques(self):
        docs = g.documents()
        self.assertGreaterEqual(len(docs), 60)
        genres = collections.Counter(d["genre"] for d in docs)
        self.assertEqual(set(genres), set(g.GENRES))
        self.assertGreaterEqual(min(genres.values()), 12)
        for d in docs:
            self.assertGreaterEqual(len(d["text"].split()), 100)
            self.assertNotIn("{", d["text"])
            self.assertNotIn("}", d["text"])
            self.assertTrue(all(ord(c) < 0x10000 for c in d["text"]))
            self.assertTrue(d["personnes"])
            for debut, fin in d["personnes"]:
                nom = d["text"][debut:fin]
                self.assertTrue(nom)
                self.assertEqual(nom, nom.strip())


class Comptage(unittest.TestCase):
    DOCS = [{"id": 0, "genre": "planning", "forme": "document",
             "text": "Salle Aaa", "personnes": [[6, 9]]},
            {"id": 1, "genre": "courrier", "forme": "document",
             "text": "Bbb vide", "personnes": [[0, 3]]}]
    PREDS = {0: {"r": [["nom", 0, 5]]}, 1: {"r": [["nom", 0, 3]]}}

    def test_les_deux_nombres_par_genre(self):
        res = g.mesure(self.DOCS, self.PREDS, "r")
        self.assertEqual(res["planning"]["ensemble"]["mots_masques"], 1)
        self.assertEqual(res["planning"]["noms"], {"mots": 1, "laisses": 1})
        self.assertEqual(res["courrier"]["ensemble"]["mots_masques"], 0)
        self.assertEqual(res["ensemble"]["noms"], {"mots": 2, "laisses": 1})

    def test_identifiants_comptes_a_part(self):
        preds = {0: {"r": [["telephone", 0, 5]]}, 1: {"r": [["nom", 4, 8]]}}
        res = g.mesure(self.DOCS, preds, "r")["ensemble"]
        self.assertEqual(res["ensemble"]["mots_masques"], 2)
        self.assertEqual(g.hors_identifiants(res), 1)

    def test_cas_nommes(self):
        cas = list(g._cas(self.DOCS, self.PREDS, "r"))
        self.assertEqual([(c["sorte"], c["mot"]) for c in cas],
                         [("masqué à tort", "Salle"), ("nom en clair", "Aaa")])


if __name__ == "__main__":
    unittest.main()
