import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import analyse_nom_apres_avec as base  # noqa: E402
import analyse_nom_introducteur as a  # noqa: E402
import generate_corpus_nom_introducteur as g  # noqa: E402


class TestNomIntroducteur(unittest.TestCase):
    def test_graine_fixe_et_effectifs(self):
        d1 = g.construire(42)
        self.assertEqual(d1, g.construire(42))
        self.assertEqual(len(d1), len(g.INTRODUCTEURS) * 2 * 4 * g.N_PAR_CASSE)
        self.assertNotEqual(d1, g.construire(43))

    def test_inventes_absents_des_fichiers(self):
        pat = {base.norm(x) for x in base.charge_noms(
            "patronymes_effectifs.tsv.gz")}
        pre = {base.norm(x) for x in base.charge_noms(
            "first_names_effectifs.tsv.gz")}
        pre2 = {base.norm(x) for x in base.charge_noms("first_names.txt.gz")}
        for d in g.construire(42):
            if d["source"] == "invente":
                for f in (pat, pre, pre2):
                    self.assertFalse(base.present(d["attendu"][0], f))

    def test_noms_du_referentiel_presents(self):
        pat = {base.norm(x) for x in base.charge_noms(
            "patronymes_effectifs.tsv.gz")}
        for d in g.construire(42):
            if d["source"] == "referentiel":
                self.assertTrue(base.present(d["attendu"][0], pat))

    def test_temoins_sans_nom_attendu(self):
        for d in g.construire(42):
            if d["famille"] != "nom":
                self.assertEqual(d["attendu"], [])

    def test_chaque_introducteur_est_dans_ses_textes(self):
        marques = {"avec": " avec ", "chez": " chez ", "et": " et ",
                   "virgule": ", ", "de": " de "}
        for d in g.construire(42):
            t = " " + d["text"].lower()
            self.assertIn(marques[d["introducteur"]], t, d["text"])

    def test_aucun_type_d_etablissement(self):
        types = ("foyer", "résidence", "clinique", "centre", "hôpital",
                 "lycée", "ehpad", "maison")
        for d in g.construire(42):
            for t in types:
                self.assertNotIn(t, d["text"].lower())

    def test_fuite_par_introducteur(self):
        corpus = [{"id": "1", "introducteur": "chez", "famille": "nom",
                   "casse": "normale", "source": "invente",
                   "attendu": ["Ferrandou"]},
                  {"id": "2", "introducteur": "de", "famille": "nom",
                   "casse": "normale", "source": "invente",
                   "attendu": ["Ferrandou"]}]
        sortie = [{"id": "1", "masque": "Rendez-vous chez Ferrandou."},
                  {"id": "2", "masque": "Retour de [NOM_1] ce matin."}]
        c = a.analyse(corpus, sortie)
        self.assertEqual(c[("chez", "nom", "normale", "invente")]["fuite"], 1)
        self.assertEqual(c[("de", "nom", "normale", "invente")]["fuite"], 0)
        self.assertEqual(c[("de", "nom", "normale", "invente")]["car"], 0)

    def test_jeton_en_trop_sur_un_temoin(self):
        corpus = [{"id": "1", "introducteur": "et",
                   "famille": "fp_mots_usage", "casse": "normale",
                   "source": "sans_objet", "attendu": []}]
        sortie = [{"id": "1", "masque": "Il a parlé et [NOM_1] a écouté."}]
        c = a.analyse(corpus, sortie)
        self.assertEqual(
            c[("et", "fp_mots_usage", "normale", "sans_objet")]["nom"], 1)


if __name__ == "__main__":
    unittest.main()
