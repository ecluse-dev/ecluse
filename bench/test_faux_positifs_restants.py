"""Tests de generate_corpus_faux_positifs_restants.py et
analyse_faux_positifs_restants.py (P2-495). Données synthétiques."""

import unittest

import analyse_faux_positifs_restants as an
import generate_corpus_faux_positifs_restants as gen


class Generateur(unittest.TestCase):
    def setUp(self):
        self.docs = gen.generer(8, 42)

    def test_deterministe_et_graine(self):
        self.assertEqual(self.docs, gen.generer(8, 42))
        self.assertNotEqual(self.docs, gen.generer(8, 43))

    def test_effectifs_par_famille_et_contexte(self):
        for ctx in ("derriere_patronyme", "sans_personne"):
            for fam in gen.FAMILLES:
                self.assertEqual(sum(d["contexte"] == ctx
                                     and d["famille"] == fam
                                     for d in self.docs), 8)

    def test_positions_valides_et_pas_de_personne_sans_personne(self):
        for d in self.docs:
            t = d["text"]
            self.assertTrue(t[d["mot"][0]:d["mot"][1]].strip())
            for e in d["entities"]:
                self.assertTrue(0 <= e["start"] < e["end"] <= len(t))
            if d["contexte"] == "sans_personne":
                self.assertEqual(d["mot"][0], 0)
                self.assertTrue(all(e["type"] != "nom"
                                    for e in d["entities"]))

    def test_base_non_modifiee_apres_appel(self):
        import generate_corpus_mot_particule as base
        avant = base.TEMOINS
        gen.generer(2, 1)
        self.assertIs(base.TEMOINS, avant)


class Analyse(unittest.TestCase):
    def test_compte_et_classement(self):
        corpus = [
            {"id": "a", "contexte": "x", "famille": "usage", "text": "Bilan.",
             "mot": [0, 5], "entities": []},
            {"id": "b", "contexte": "x", "famille": "usage", "text": "Bilan.",
             "mot": [0, 5], "entities": []},
        ]
        preds = {"a": {"entities": [{"type": "nom", "start": 0, "end": 5}]},
                 "b": {"entities": []}}
        stats, mots, refus = an.analyse(corpus, preds)
        self.assertEqual(stats[("x", "usage")]["mot_masque"], 1)
        self.assertEqual(stats[("x", "usage")]["type nom"], 1)
        self.assertEqual(mots[("x", "usage", "Bilan")], [2, 1])
        self.assertEqual(refus, 0)
        self.assertIn("1/2", "\n".join(an.sortie(stats, mots, refus)))


if __name__ == "__main__":
    unittest.main()
