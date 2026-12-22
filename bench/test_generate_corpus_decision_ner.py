"""Tests de `generate_corpus_decision_ner.py` (P2-892)."""

import re
import unittest
from pathlib import Path

import generate_corpus_decision_ner as g

DOSSIER = Path(__file__).parent


class CorpusDecisionTest(unittest.TestCase):
    def test_reproductible_et_graines_distinctes(self):
        self.assertEqual(g.generer(400, 42), g.generer(400, 42))
        self.assertNotEqual(g.generer(400, 42), g.generer(400, 7))

    def test_offsets_et_types(self):
        for d in g.generer(400, 42):
            fin = 0
            for e in d["entities"]:
                self.assertIn(e["type"], ("nom", "adresse"))
                self.assertGreaterEqual(e["start"], fin)
                valeur = d["text"][e["start"]:e["end"]]
                self.assertTrue(valeur.strip() == valeur and valeur)
                fin = e["end"]
            self.assertNotIn("{", d["text"])

    def test_temoin_sans_entite_meme_gabarits(self):
        docs, temoin = g.generer(400, 42), g.generer(400, 42, temoin=True)
        self.assertEqual([d["gabarit"] for d in docs],
                         [d["gabarit"] for d in temoin])
        for d in temoin:
            self.assertEqual(d["entities"], [])
            self.assertNotIn("{", d["text"])

    def test_gabarits_tous_utilises(self):
        self.assertGreaterEqual(len(g.GABARITS), 30)
        self.assertEqual({d["gabarit"] for d in g.generer(400, 42)},
                         set(range(len(g.GABARITS))))

    def test_gabarits_absents_des_autres_generateurs(self):
        autres = "".join(
            p.read_text(encoding="utf-8")
            for p in DOSSIER.glob("generate_*.py")
            if p.name != "generate_corpus_decision_ner.py")
        for _, _, gabarit in g.GABARITS:
            for morceau in re.split(r"\{\w+\}|\n|(?<=[.?!]) ", gabarit):
                # En deçà de 25 caractères : formules d'usage.
                if len(morceau.strip()) >= 25:
                    self.assertNotIn(morceau.strip(), autres)


if __name__ == "__main__":
    unittest.main()
