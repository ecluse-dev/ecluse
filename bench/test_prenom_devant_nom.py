#!/usr/bin/env python3
"""Tests du corpus « prénom devant un patronyme » et de son scoreur (P2-406) :
`python3 -m unittest discover -s bench`. Donnees synthetiques."""

import unittest

import generate_corpus_prenom_devant_nom as g
import score_prenom_devant_nom as s


class CorpusTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = g.construit(42)

    def test_reproductible_a_graine_egale(self):
        self.assertEqual(self.docs, g.construit(42))
        self.assertNotEqual(self.docs, g.construit(43))

    def test_chaque_forme_suite_et_type_de_prenom(self):
        combos = {(d["forme"], d["suite"], d["prenom"]) for d in self.docs
                  if d["groupe"] == "forme"}
        for f in g.FORMES:
            for su in g.SUITES:
                for p in g.PRENOMS:
                    self.assertIn((f, su, p), combos)

    def test_mentions_pointent_le_bon_texte(self):
        for d in self.docs:
            for m in d["mentions"]:
                mot = d["text"][m["start"]:m["end"]]
                pool = (g.RARES + g.COURANTS if m["type"] == "prenom"
                        else g.PATRONYMES)
                self.assertIn(mot.lower(), [x.lower() for x in pool])

    def test_nombre_de_mentions_par_forme(self):
        attendu = {"civ_n": (0, 1), "liste_prenoms": (3, 1),
                   "liste_personnes": (2, 2), "repetee": (1, 2)}
        for d in self.docs:
            if d["groupe"] != "forme":
                continue
            pr = sum(m["type"] == "prenom" for m in d["mentions"])
            pa = sum(m["type"] == "patro" for m in d["mentions"])
            self.assertEqual((pr, pa), attendu.get(d["forme"], (1, 1)))

    def test_nir_valide_et_temoins_sans_mention(self):
        for d in self.docs:
            if d["suite"] == "nir":
                brut = d["text"].split("NIR ", 1)[1]
                car = "".join(c for c in brut if c.isalnum())[:15]
                self.assertEqual(len(car), 15)
                self.assertEqual(int(car[13:]), g.gc.nir_key(car[:13]))
            if d["groupe"] == "temoin":
                self.assertEqual(d["mentions"], [])


class ScoreurTest(unittest.TestCase):
    def doc(self):
        t = "Albane Querlin est là."
        return {"id": 0, "text": t, "groupe": "forme", "forme": "pn_mixte",
                "suite": "verbe", "prenom": "rare",
                "mentions": [{"type": "prenom", "start": 0, "end": 6},
                             {"type": "patro", "start": 7, "end": 14}]}

    def test_prenom_seul_en_clair(self):
        pred = {"id": 0, "entities": [{"type": "nom", "start": 7, "end": 14}]}
        self.assertEqual(s.juge(self.doc(), pred)[4], "prenom_seul")

    def test_tout_masque_et_rien_masque(self):
        d = self.doc()
        tout = {"id": 0, "entities": [{"type": "nom", "start": 0, "end": 14}]}
        self.assertEqual(s.juge(d, tout)[4], "aucun")
        rien = {"id": 0, "entities": []}
        self.assertEqual(s.juge(d, rien)[4], "les_deux")

    def test_temoin_compte_les_masquages_a_tort(self):
        t = {"id": 1, "text": "Rose a fleuri.", "groupe": "temoin",
             "forme": "temoin", "suite": "-", "prenom": "mot_courant",
             "mentions": []}
        preds = {0: {"id": 0, "entities": []},
                 1: {"id": 1, "entities": [{"type": "nom", "start": 0,
                                            "end": 4}]}}
        _, temoins, refus, _ = s.compte([self.doc(), t], preds)
        self.assertEqual((temoins["documents"], temoins["masques_a_tort"],
                          refus), (1, 1, 0))


if __name__ == "__main__":
    unittest.main()
