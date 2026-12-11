import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import analyse_nom_apres_avec as ref  # noqa: E402
import analyse_type_seul_voisin as a  # noqa: E402
import generate_corpus_type_seul_voisin as g  # noqa: E402


class TestAnalyseTypeSeulVoisin(unittest.TestCase):
    def test_graine_fixe_et_effectifs(self):
        d1 = g.construire(42)
        self.assertEqual(d1, g.construire(42))
        self.assertEqual(len(d1), 8 * g.N_PAR_CASSE)

    def test_noms_absents_des_fichiers_de_patronymes_et_de_prenoms(self):
        # P2-552 : chaque nom présenté comme absent l'est des trois fichiers.
        pat = {ref.norm(x) for x in ref.charge_noms(
            "patronymes_effectifs.tsv.gz")}
        pre = {ref.norm(x) for x in ref.charge_noms(
            "first_names_effectifs.tsv.gz")}
        pre2 = {ref.norm(x) for x in ref.charge_noms("first_names.txt.gz")}
        for nom in g.NOMS_ABSENTS:
            for fichier in (pat, pre, pre2):
                self.assertFalse(ref.present(nom, fichier), nom)
                for partie in nom.split("-"):
                    self.assertNotIn(ref.norm(partie), pat, nom)

    def test_noms_presents_au_fichier_de_patronymes(self):
        pat = {ref.norm(x) for x in ref.charge_noms(
            "patronymes_effectifs.tsv.gz")}
        for nom in g.NOMS_PRESENTS:
            self.assertTrue(ref.present(nom, pat), nom)

    def test_source_de_chaque_texte_et_moitie_moitie(self):
        docs = g.construire(42)
        for d in docs:
            if d["famille"] == "temoin_sans_nom":
                self.assertEqual(d["source"], "sans_objet")
            else:
                liste = (g.NOMS_PRESENTS if d["source"] == "present"
                         else g.NOMS_ABSENTS)
                self.assertIn(d["attendu"][0], liste)
        for casse in ("normale", "minuscules"):
            for fam in ("mot_recit", "avec", "temoin_sans_type"):
                n = [d["source"] for d in docs
                     if d["famille"] == fam and d["casse"] == casse]
                self.assertEqual(n.count("present"), g.N_PAR_CASSE // 2)
                self.assertEqual(n.count("absent"), g.N_PAR_CASSE // 2)

    def test_ventilation_present_absent(self):
        corpus = [{"id": "1", "famille": "avec", "casse": "normale",
                   "source": "present", "attendu": ["Girardot"]},
                  {"id": "2", "famille": "avec", "casse": "normale",
                   "source": "absent", "attendu": ["Mazenod"]}]
        sortie = [{"id": "1", "masque": "Retour au Foyer avec Girardot."},
                  {"id": "2", "masque": "Retour au Foyer avec [NOM_1]."}]
        c = a.analyse(corpus, sortie, ventile=True)
        self.assertEqual(c[("avec", "normale/present")]["fuite"], 1)
        self.assertEqual(c[("avec", "normale/absent")]["fuite"], 0)
        self.assertEqual(c[("avec", "normale")]["fuite"], 1)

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
