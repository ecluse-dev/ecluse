#!/usr/bin/env python3
"""Tests de `mesure_type_mot_minuscule.py` (P2-576) : `python3 -m unittest
discover -s bench`. Témoins fabriqués ; aucun appel à `Ecluse.redact`."""

import unittest

import mesure_type_mot_minuscule as t


class Temoins(unittest.TestCase):
    def test_effectif_et_graine(self):
        a, b, c = t.temoins(42), t.temoins(42), t.temoins(43)
        self.assertEqual(a, b)
        self.assertNotEqual(a, c)
        n = {}
        for x in a:
            k = (x["groupe"], x["type"], x["famille"])
            n[k] = n.get(k, 0) + 1
        # 20 mots × 2 cadres au moins par type et par famille.
        self.assertGreaterEqual(min(n.values()), 40)
        self.assertEqual(len({k[1] for k in n if k[0] == "type"}), 7)

    def test_cadres_et_prepositions(self):
        textes = {x["text"] for x in t.temoins(42)}
        self.assertTrue(any(s.startswith("au centre ") for s in textes))
        self.assertTrue(any(s.startswith("à l'hôpital ") for s in textes))
        self.assertTrue(any(s.startswith("à la crèche ") for s in textes))
        self.assertTrue(any(s.startswith("Voir au lycée ") for s in textes))

    def test_aucun_nom_propre_ni_majuscule_interne(self):
        for x in t.temoins(42):
            reste = x["text"].replace("Voir ", "", 1)
            self.assertEqual(reste, reste.lower(), x["text"])

    def test_identifiants_uniques(self):
        ids = [x["id"] for x in t.temoins(42)]
        self.assertEqual(len(ids), len(set(ids)))

    def test_mot_present_dans_le_texte(self):
        for x in t.temoins(42):
            self.assertIn(x["mot"], x["text"])


class Agregation(unittest.TestCase):
    def test_taux_et_couverture(self):
        corpus = [
            {"id": "a", "groupe": "type", "type": "centre",
             "famille": "jours", "mot": "jeudi", "cadre": "seul",
             "text": "au centre jeudi"},
            {"id": "b", "groupe": "type", "type": "centre",
             "famille": "jours", "mot": "mardi", "cadre": "seul",
             "text": "au centre mardi"},
        ]
        spans = {"a": {"id": "a", "defaut": [["etablissement", 3, 15]]},
                 "b": {"id": "b", "defaut": []}}
        agg = t.agrege(corpus, spans, "type")
        self.assertEqual(agg[("centre", "jours")]["n"], 2)
        self.assertEqual(agg[("centre", "jours")]["touche"], 1)
        self.assertEqual(agg[("tous", "toutes")]["touche"], 1)
        self.assertEqual(t.couverture(corpus, spans),
                         {("centre", "type et mot"): 1})


if __name__ == "__main__":
    unittest.main()
