import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import analyse_type_seul_voisin as a  # noqa: E402
import generate_corpus_type_seul_voisin as g  # noqa: E402


class TestAnalyseTypeSeulVoisin(unittest.TestCase):
    def test_graine_fixe_et_effectifs(self):
        d1 = g.construire(42)
        self.assertEqual(d1, g.construire(42))
        self.assertEqual(len(d1), 8 * g.N_PAR_CASSE)

    def test_aucun_nom_dans_le_temoin(self):
        for d in g.construire(42):
            if d["famille"] == "temoin_sans_nom":
                self.assertEqual(d["attendu"], [])

    def test_temoin_sans_type_n_a_aucun_type(self):
        for d in g.construire(42):
            if d["famille"] == "temoin_sans_type":
                for t in g.TYPES:
                    self.assertNotIn(t, d["text"].lower())

    def test_caracteres_en_clair(self):
        corpus = [{"id": "1", "famille": "avec", "casse": "normale",
                   "attendu": ["Girardot"]},
                  {"id": "2", "famille": "avec", "casse": "normale",
                   "attendu": ["Mazenod"]}]
        sortie = [{"id": "1", "masque": "Retour au Foyer avec Girardot."},
                  {"id": "2", "masque": "Retour au Foyer avec [NOM_1]."}]
        v = a.analyse(corpus, sortie)[("avec", "normale")]
        self.assertEqual((v["n"], v["fuite"], v["car"], v["car_tot"]),
                         (2, 1, 8, 15))

    def test_jeton_en_trop_sur_le_temoin(self):
        corpus = [{"id": "1", "famille": "temoin_sans_nom",
                   "casse": "normale", "attendu": []}]
        sortie = [{"id": "1", "masque": "Retour au [NOM_1]"}]
        v = a.analyse(corpus, sortie)[("temoin_sans_nom", "normale")]
        self.assertEqual(v["jeton"], 1)

    def test_mot_visible_en_entier_seulement(self):
        self.assertTrue(a.mot_visible("Val", "au val ce soir"))
        self.assertFalse(a.mot_visible("Val", "Valence"))


if __name__ == "__main__":
    unittest.main()
