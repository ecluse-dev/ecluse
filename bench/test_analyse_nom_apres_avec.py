import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import analyse_nom_apres_avec as a  # noqa: E402
import generate_corpus_nom_apres_avec as g  # noqa: E402


class TestNomApresAvec(unittest.TestCase):
    def test_graine_fixe_et_effectifs(self):
        d1 = g.construire(42)
        self.assertEqual(d1, g.construire(42))
        self.assertEqual(len(d1), 10 * g.N_PAR_CASSE)
        self.assertNotEqual(d1, g.construire(43))

    def test_inventes_absents_des_referentiels(self):
        pat = {a.norm(x) for x in a.charge_noms("patronymes_effectifs.tsv.gz")}
        pre = {a.norm(x) for x in a.charge_noms("first_names_effectifs.tsv.gz")}
        for nom in g.NOMS_INVENTES:
            self.assertFalse(a.present(nom, pat), nom)
            self.assertFalse(a.present(nom, pre), nom)

    def test_noms_du_referentiel_presents(self):
        pat = {a.norm(x) for x in a.charge_noms("patronymes_effectifs.tsv.gz")}
        for d in g.construire(42):
            if d["source"] == "referentiel":
                self.assertTrue(a.present(d["attendu"][0], pat))

    def test_temoins_sans_nom_attendu(self):
        for d in g.construire(42):
            if d["famille"] in ("fp_jours_mois", "fp_mots_usage",
                                "temoin_sans_nom"):
                self.assertEqual(d["attendu"], [])

    def test_aucun_type_d_etablissement(self):
        types = ("foyer", "résidence", "clinique", "centre", "hôpital",
                 "lycée", "ehpad", "maison")
        for d in g.construire(42):
            for t in types:
                self.assertNotIn(t, d["text"].lower())

    def test_caracteres_en_clair(self):
        corpus = [{"id": "1", "famille": "avec", "casse": "normale",
                   "source": "invente", "attendu": ["Girardot"]},
                  {"id": "2", "famille": "avec", "casse": "normale",
                   "source": "invente", "attendu": ["Mazenod"]}]
        sortie = [{"id": "1", "masque": "Départ avec Girardot."},
                  {"id": "2", "masque": "Départ avec [NOM_1]."}]
        v = a.analyse(corpus, sortie)[("avec", "normale", "invente")]
        self.assertEqual((v["n"], v["fuite"], v["car"], v["car_tot"]),
                         (2, 1, 8, 15))

    def test_jeton_en_trop_et_autre_masque(self):
        corpus = [{"id": "1", "famille": "fp_jours_mois", "casse": "normale",
                   "source": "sans_objet", "attendu": []},
                  {"id": "2", "famille": "fp_jours_mois", "casse": "normale",
                   "source": "sans_objet", "attendu": []}]
        sortie = [{"id": "1", "masque": "Départ avec [NOM_1]"},
                  {"id": "2", "masque": "Départ avec [LIEU_1]"}]
        v = a.analyse(corpus, sortie)[("fp_jours_mois", "normale",
                                       "sans_objet")]
        self.assertEqual((v["nom"], v["autre"]), (1, 1))

    def test_mot_visible_en_entier_seulement(self):
        self.assertTrue(a.mot_visible("Val", "au val ce soir"))
        self.assertFalse(a.mot_visible("Val", "Valence"))

    def test_rapport_complet(self):
        corpus = g.construire(42)
        sortie = [{"id": d["id"], "masque": d["text"]} for d in corpus]
        lignes = a.rapport(a.analyse(corpus, sortie))
        self.assertTrue(any(l.startswith("TOTAL avec") for l in lignes))


if __name__ == "__main__":
    unittest.main()
