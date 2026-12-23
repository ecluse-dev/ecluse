"""Tests du corpus de textes de travail ordinaires et de son comptage (P2-981)."""

import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path

import generate_corpus_travail as g


class Corpus(unittest.TestCase):
    def setUp(self):
        self.docs = g.documents()

    def test_tailles_de_la_fiche(self):
        sans = [d for d in self.docs if not d["personnes"]]
        avec = [d for d in self.docs if d["personnes"]]
        self.assertGreaterEqual(len(sans), 400)
        self.assertGreaterEqual(len(avec), 200)
        for groupe in (sans, avec):
            self.assertEqual({d["genre"] for d in groupe}, set(g.GENRES))
            for forme in ("capitales", "liste"):
                part = sum(d["forme"] == forme for d in groupe) / len(groupe)
                self.assertGreaterEqual(part, 0.25, forme)

    def test_positions_des_personnes(self):
        for d in self.docs:
            self.assertNotIn("{", d["text"])
            self.assertNotIn("}", d["text"])
            for debut, fin in d["personnes"]:
                self.assertEqual(d["text"][debut:fin], d["text"][debut:fin].strip())
                self.assertLess(debut, fin)

    def test_pas_de_doublon_ni_de_caractere_hors_du_plan_de_base(self):
        textes = [d["text"] for d in self.docs]
        self.assertEqual(len(textes), len(set(textes)))
        # Les positions Dart sont en unités UTF-16 : elles doivent valoir ici.
        self.assertTrue(all(ord(c) < 0x10000 for t in textes for c in t))


class Comptage(unittest.TestCase):
    DOCS = [
        {"id": 0, "genre": "planning", "forme": "prose",
         "text": "Salle de bain", "personnes": []},
        {"id": 1, "genre": "courriel", "forme": "liste",
         "text": "Vu Anne Test ce jour", "personnes": [[3, 12]]},
    ]

    def test_mot_ordinaire_masque_et_nom_laisse(self):
        preds = {0: [["nom", 0, 5]], 1: [["nom", 3, 7]]}
        c = g.compte(self.DOCS, preds)
        self.assertEqual(c["ensemble"], {"phrases": 2, "phrases_masquees": 1,
                                         "mots": 6, "mots_masques": 1})
        self.assertEqual(c["type"]["nom"], {"phrases": 1, "mots": 1})
        self.assertEqual(c["genre"]["planning"]["mots_masques"], 1)
        self.assertEqual(c["noms"], {"mots": 2, "laisses": 1})
        self.assertEqual(c["civilites"], {"mots": 0, "masquees": 0})

    def test_civilite_comptee_a_part(self):
        docs = [{"id": 0, "genre": "courrier", "forme": "prose",
                 "text": "Mme Test sort", "personnes": [[4, 8]]}]
        c = g.compte(docs, {0: [["nom", 0, 8]]})
        self.assertEqual(c["civilites"], {"mots": 1, "masquees": 1})
        self.assertEqual(c["ensemble"], {"phrases": 1, "phrases_masquees": 0,
                                         "mots": 1, "mots_masques": 0})
        self.assertEqual(c["type"], {})

    def test_prediction_manquante_refusee(self):
        with self.assertRaises(ValueError):
            g.compte(self.DOCS, {0: []})

    def test_la_sortie_ne_cite_aucun_texte(self):
        with tempfile.TemporaryDirectory() as d:
            corpus = Path(d, "c.jsonl")
            preds = Path(d, "p.jsonl")
            corpus.write_text("".join(json.dumps(x) + "\n" for x in self.DOCS))
            preds.write_text('{"id":0,"defaut":[["nom",0,5]]}\n'
                             '{"id":1,"defaut":[]}\n')
            sortie = io.StringIO()
            with contextlib.redirect_stdout(sortie):
                g.main(["--compte", str(corpus), str(preds)])
            self.assertNotIn("Salle", sortie.getvalue())
            self.assertNotIn("Anne", sortie.getvalue())


if __name__ == "__main__":
    unittest.main()
