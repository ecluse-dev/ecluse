import unittest

import mesure_flou_par_pr as m

SCORE = """type              gold  pred   P-str   R-str  F1-str  F1-soup    FUITE
nom                479   470  98.0%  97.5%  97.7%  98.1%   2.1%
GLOBAL            1677  1670 100.0%  99.3% 100.0% 100.0%   0.5%
"""


def etat(pred, rappel):
    return {c: {"predites": pred,
                "nom": {"pred": 10, "rappel": rappel, "precision": 99.0},
                "GLOBAL": {"rappel": 99.0, "precision": 99.0}}
            for c in m.CORPUS}


class TestFlouParPr(unittest.TestCase):
    def test_analyse_score_lit_nom_et_global(self):
        r = m.analyse_score(SCORE)
        self.assertEqual(r["nom"]["pred"], 470)
        self.assertEqual(r["nom"]["rappel"], 97.5)
        self.assertEqual(r["GLOBAL"]["rappel"], 99.3)
        self.assertEqual(r["GLOBAL"]["fuite"], 0.5)

    def test_analyse_score_sans_annotation_ne_rend_rien(self):
        self.assertEqual(m.analyse_score("Corpus : x\n"), {})

    def test_ecarts_liste_seulement_les_differences(self):
        e = m.ecarts(etat(100, 99.0), etat(100, 97.0))
        self.assertEqual({(c, k) for c, k, _, _ in e},
                         {(c, "nom_rappel") for c in m.CORPUS})
        self.assertEqual(m.ecarts(etat(5, 1.0), etat(5, 1.0)), [])

    def test_precision_du_nom_est_une_mesure(self):
        self.assertEqual(m.valeur(etat(1, 97.5)["realiste"], "nom_precision"), 99.0)
        self.assertEqual(m.valeur(m.analyse_score(SCORE)
                                  | {"predites": 1}, "nom_precision"), 98.0)

    def test_echec_de_rejeu_n_est_pas_un_zero(self):
        self.assertIsNone(m.valeur({"echec": "code 1"}, "predites"))
        self.assertEqual(m.fmt(None, "predites"), "—")

    def test_tableau_dit_les_pr_sans_effet_et_le_cumul(self):
        etats = {"p": etat(100, 99.0), "a": etat(100, 99.0),
                 "b": etat(90, 97.5)}
        prs = [("a", "p", "titre sans effet"), ("b", "a", "titre qui bouge")]
        t = m.tableau(prs, etats, etats["p"], etats["b"])
        self.assertIn("Sans aucun écart sur les 13 corpus (1 PR)", t)
        self.assertIn("100 → 90", t)
        self.assertIn("99.0 % → 97.5 %", t)


if __name__ == "__main__":
    unittest.main()
