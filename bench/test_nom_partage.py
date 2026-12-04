"""Tests de generate_corpus_nom_partage.py et score_nom_partage.py (P2-370)."""

import os
import subprocess
import sys
import tempfile
import unittest

import score_nom_partage as sc

ICI = os.path.dirname(os.path.abspath(__file__))


def doc(a, b, f1="civ_nom", f2="NOM_virgule_Prenom"):
    text = f"Vu {a}, puis {b}."
    s1 = len("Vu ")
    s2 = s1 + len(a) + len(", puis ")
    return {"id": "x", "text": text, "famille": "paire", "contexte": "prose",
            "noms": ["Duprat"],
            "mentions": [{"forme": f1, "start": s1, "end": s1 + len(a)},
                         {"forme": f2, "start": s2, "end": s2 + len(b)}]}


class Scoreur(unittest.TestCase):
    def test_partage_faux(self):
        d = doc("Madame Duprat", "DUPRAT, Jean")
        s = {"id": "x", "masque": "Vu [NOM_1], puis [NOM_1].",
             "restaure": "Vu DUPRAT, Jean, puis DUPRAT, Jean."}
        self.assertEqual(sc.classe(d, s), "partage_faux")
        n, surv, effets = sc.nature(d, s)
        self.assertEqual(surv, "NOM_virgule_Prenom")
        self.assertIn("ajoute_un_mot", effets)

    def test_partage_exact_et_deux_jetons(self):
        d = doc("Madame Duprat", "Madame Duprat")
        s = {"id": "x", "masque": "Vu [NOM_1], puis [NOM_1].", "restaure": d["text"]}
        self.assertEqual(sc.classe(d, s), "partage_exact")
        s2 = {"id": "x", "masque": "Vu [NOM_1], puis [NOM_2].", "restaure": d["text"]}
        self.assertEqual(sc.classe(d, s2), "deux_jetons_exact")

    def test_mention_en_clair(self):
        d = doc("Madame Duprat", "DUPRAT")
        s = {"id": "x", "masque": "Vu [NOM_1], puis DUPRAT.", "restaure": d["text"]}
        self.assertEqual(sc.classe(d, s), "non_masque")


class Generateur(unittest.TestCase):
    def test_reproductible_et_positions(self):
        with tempfile.TemporaryDirectory() as t:
            sorties = []
            for i in (1, 2):
                out = os.path.join(t, f"c{i}.jsonl")
                subprocess.run([sys.executable,
                                os.path.join(ICI, "generate_corpus_nom_partage.py"),
                                "--seed", "42", "--out", out],
                               check=True, capture_output=True)
                sorties.append(open(out, encoding="utf-8").read())
            self.assertEqual(sorties[0], sorties[1])
            docs = sc.lire(os.path.join(t, "c1.jsonl"))
        self.assertGreaterEqual(len(docs), 400)
        for d in docs:
            for m in d["mentions"]:
                self.assertTrue(d["text"][m["start"]:m["end"]])
            if d["famille"] == "paire":
                self.assertNotEqual(d["mentions"][0]["forme"], d["mentions"][1]["forme"])


if __name__ == "__main__":
    unittest.main()
