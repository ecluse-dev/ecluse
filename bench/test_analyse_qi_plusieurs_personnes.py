import unittest

import analyse_qi_plusieurs_personnes as a
import generate_corpus_qi_plusieurs_personnes as g


def groupe(spans, f, statut="evalue"):
    return {"spans": spans, "f": f, "statut": statut}


class TestQiPlusieursPersonnes(unittest.TestCase):
    def test_corpus_reproductible_avec_gold(self):
        c = g.construire(200, 42)
        self.assertEqual(c, g.construire(200, 42))
        self.assertEqual({d["forme"] for d in c}, set(g.FORMES))
        for d in c:
            for grp in d["groupes"]:
                for e in grp:
                    self.assertIn(e["texte"], d["text"])

    def test_issue_exacte_surestime_sousestime_refus(self):
        o = {"spans": ["age:60 ans", "lieu:Dole"], "statut": "evalue",
             "f": 100.0}
        ok = groupe(["age:60 ans", "lieu:Dole"], 100.0)
        self.assertEqual(a.issue(o, ok), "exacte")
        self.assertIn("surestimé", a.issue(o, groupe(["lieu:Dole"], 500.0)))
        self.assertIn("sous-estimé", a.issue(o, groupe(["x"], 10.0)))
        self.assertIn("refus", a.issue(o, groupe(["x"], None, "nonEvaluable")))
        self.assertIn("non attribué", a.issue(o, None))
        self.assertIn("refus", a.issue(o, None, True,
                                       {"statut": "nonEvaluable", "f": None}))

    def test_groupe_de_prefere_le_recouvrement_exact(self):
        o = {"spans": ["age:79 ans", "lieu:Metz"]}
        v = {"groupes": [groupe(["age:79 ans", "lieu:Belfort"], 1.0),
                         groupe(["age:79 ans", "lieu:Metz"], 2.0)]}
        self.assertEqual(a.groupe_de(v, o)["f"], 2.0)


if __name__ == "__main__":
    unittest.main()
