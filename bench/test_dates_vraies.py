#!/usr/bin/env python3
"""P2-1904 : les dates de naissance vraies d'un témoin sans identifiant sont
comptées à part des masquages à tort. Phrases synthétiques seulement."""
import json
import os
import subprocess
import sys
import tempfile
import unittest

import dates_vraies
import generate_corpus_mots_nombres_dur as g

ICI = os.path.dirname(os.path.abspath(__file__))


def lance(script, fichiers, *options):
    with tempfile.TemporaryDirectory() as d:
        chemins = {}
        for nom, docs in fichiers.items():
            chemins[nom] = os.path.join(d, nom + ".jsonl")
            with open(chemins[nom], "w", encoding="utf-8") as f:
                for x in docs:
                    f.write(json.dumps(x) + "\n")
        args = [a.format(**chemins) for a in options]
        r = subprocess.run([sys.executable, os.path.join(ICI, script), *args],
                           capture_output=True, text=True)
    if r.returncode:
        raise AssertionError(r.stderr)
    return r.stdout


TEXTE = "Né le quatre mars deux mille, il est parti."
VRAIE = {"id": 0, "text": TEXTE, "entities": [], "famille": "dates",
         "date_vraie": {"start": 6, "end": 29}}
SANS = {"id": 1, "text": "Le loyer est de mille euros.", "entities": [],
        "famille": "montants"}


class SeparationTest(unittest.TestCase):
    def test_la_date_annotee_est_mise_a_part(self):
        e = {"type": "dateNaissance", "start": 6, "end": 29}
        self.assertEqual(dates_vraies.separe(VRAIE, [e]), ([e], []))

    def test_restent_a_tort(self):
        for e in ({"type": "nom", "start": 6, "end": 29},
                  # Masquage qui déborde la date : à tort.
                  {"type": "date_naissance", "start": 0, "end": 29},
                  {"type": "date_naissance", "start": 6, "end": 35}):
            self.assertEqual(dates_vraies.separe(VRAIE, [e]), ([], [e]))
        e = {"type": "date_naissance", "start": 0, "end": 4}
        self.assertEqual(dates_vraies.separe(SANS, [e]), ([], [e]))

    def test_sans_position_le_type_seul_compte(self):
        e = ["dateNaissance", 0.9, ""]
        self.assertEqual(dates_vraies.separe(VRAIE, [e]), ([e], []))
        self.assertEqual(dates_vraies.separe(SANS, [e]), ([], [e]))


class GenerateurTest(unittest.TestCase):
    def test_chaque_ne_le_porte_les_bornes_de_sa_date(self):
        docs = g.construit(90, 42)
        nes = [d for d in docs if d["text"].startswith("Né le ")]
        self.assertEqual(len(nes), 36)
        self.assertEqual([d for d in docs if "date_vraie" in d], nes)
        for d in nes:
            b = d["date_vraie"]
            self.assertEqual(d["text"][:b["start"]], "Né le ")
            self.assertTrue(d["text"][b["end"]:].startswith(", il a rejoint"))
        # Le corpus reste un témoin sans entité.
        self.assertTrue(all(d["entities"] == [] for d in docs))


class ScoreursTest(unittest.TestCase):
    PRED = [{"id": 0, "signalements": 0,
             "entities": [{"type": "date_naissance", "start": 6, "end": 29}]},
            {"id": 1, "signalements": 0,
             "entities": [{"type": "nom", "start": 0, "end": 2}]}]

    def test_score_temoin_dur(self):
        s = lance("score_temoin_dur.py", {"c": [VRAIE, SANS], "p": self.PRED},
                  "--corpus", "{c}", "--pred", "{p}", "--resume", "x")
        self.assertEqual(s, "x : 1 prédictions sur 2 phrases ; à part, dates de "
                            "naissance vraies masquées : 1 / 1\n")

    def test_compte_signalements(self):
        s = lance("compte_signalements_a_tort.py",
                  {"c": [VRAIE, SANS], "p": self.PRED}, "x", "{p}", "{c}")
        self.assertIn("1 masquées à tort sur 2 phrases", s)
        self.assertIn("dates de naissance vraies masquées : 1 / 1", s)

    def test_faux_accords(self):
        pred = [{"id": 0, "e": [["dateNaissance", 0.9, ""]]}, {"id": 1, "e": []}]
        s = lance("score_faux_accords.py", {"c": [VRAIE, SANS], "p": pred},
                  "--corpus", "{c}", "--pred", "{p}", "--tout-en-dictees")
        self.assertIn("2 documents, 0 avec au moins une entité ; à part, dates "
                      "de naissance vraies masquées : 1 / 1", s)


if __name__ == "__main__":
    unittest.main()
