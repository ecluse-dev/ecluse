"""Tests de `generate_corpus_decision_types.py` (P2-910)."""

import re
import unittest
from pathlib import Path

import generate_corpus_decision_types as g

DOSSIER = Path(__file__).parent


class CorpusTypesTest(unittest.TestCase):
    def test_reproductible_et_graines_distinctes(self):
        for v in ("ordinaire", "rare", "temoin"):
            self.assertEqual(g.generer(400, 42, v), g.generer(400, 42, v))
        self.assertNotEqual(g.generer(400, 42), g.generer(400, 7))

    def test_offsets_et_types(self):
        for v in ("ordinaire", "rare"):
            types = set()
            for d in g.generer(400, 42, v):
                fin = 0
                for e in d["entities"]:
                    self.assertGreaterEqual(e["start"], fin)
                    valeur = d["text"][e["start"]:e["end"]]
                    self.assertTrue(valeur and valeur == valeur.strip())
                    types.add(e["type"])
                    fin = e["end"]
                self.assertNotIn("{", d["text"])
            self.assertEqual(types, set(g.TYPES))

    def test_temoin_sans_entite_meme_gabarits(self):
        docs, temoin = g.generer(400, 42), g.generer(400, 42, "temoin")
        self.assertEqual([d["gabarit"] for d in docs],
                         [d["gabarit"] for d in temoin])
        for d in temoin:
            self.assertEqual(d["entities"], [])
            self.assertNotIn("{", d["text"])

    def test_cles_nir_et_iban_valides(self):
        for v in ("ordinaire", "rare"):
            for d in g.generer(400, 42, v):
                for e in d["entities"]:
                    brut = re.sub(r"[^0-9A-Za-z]", "",
                                  d["text"][e["start"]:e["end"]]).upper()
                    if e["type"] == "iban":
                        chiffres = "".join(str(int(c, 36)) for c in brut[4:] + brut[:4])
                        self.assertEqual(int(chiffres) % 97, 1)
                    elif e["type"] == "nir" and len(brut) == 15:
                        corps = brut[:13].replace("2A", "19").replace("2B", "18")
                        self.assertEqual(int(brut[13:]), 97 - int(corps) % 97)

    def test_telephones_dans_les_plages_de_fiction(self):
        for v in ("ordinaire", "rare"):
            for d in g.generer(400, 42, v):
                for e in d["entities"]:
                    if e["type"] != "telephone":
                        continue
                    n = re.sub(r"\D", "", d["text"][e["start"]:e["end"]].replace("(0)", ""))
                    if n.startswith("0033"):
                        n = "0" + n[4:]
                    elif n.startswith("33"):
                        n = "0" + n[2:]
                    self.assertIn(n[:6], g.RACINES_TEL)

    def test_gabarits_absents_des_autres_generateurs(self):
        autres = "".join(
            p.read_text(encoding="utf-8")
            for p in DOSSIER.glob("generate_*.py")
            if p.name != "generate_corpus_decision_types.py")
        for _, _, gabarit in g.GABARITS:
            for morceau in re.split(r"\{\w+\}|\n|(?<=[.?!]) ", gabarit):
                if len(morceau.strip()) >= 25:
                    self.assertNotIn(morceau.strip(), autres)


if __name__ == "__main__":
    unittest.main()
