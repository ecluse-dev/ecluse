import unittest

import mesure_nom_seul_milieu_phrase as m


class TestMesureNomSeulMilieuPhrase(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.corpus = m.temoins(42)
        cls.vs = m.p.verbes()
        cls.mo = m.outils()

    def cand(self, texte, regle):
        return [texte[d:f] for d, f in
                m.candidats(texte, regle, self.vs, self.mo)]

    def test_reproductible_et_graine(self):
        self.assertEqual(m.temoins(42), self.corpus)
        self.assertNotEqual(m.temoins(7), self.corpus)

    def test_cellules_et_visee(self):
        n = {}
        for t in self.corpus:
            n[(t["partie"], t["famille"])] = n.get(
                (t["partie"], t["famille"]), 0) + 1
            d, f = t["vise"]
            self.assertEqual(len(t["text"][d:f].split()), 1, t["id"])
        for fam in m.p.FAMILLES:
            self.assertEqual(n[("A", fam)], m.N_PAR_CELLULE)
        for fam in m.FAMILLES_TEMOINS:
            self.assertGreaterEqual(n[("C", fam)], 2 * 13)

    def test_milieu_naive_exige_un_mot_minuscule_avant(self):
        self.assertEqual(self.cand("Le colis attendait Brisemotte au guichet.",
                                   "milieu_naive"), ["Brisemotte"])
        # début de phrase, ou ponctuation entre les deux : rien.
        self.assertEqual(self.cand("Brisemotte attendait.", "milieu_naive"), [])
        self.assertEqual(self.cand("Il attend. Brisemotte arrive.",
                                   "milieu_naive"), [])
        self.assertEqual(self.cand("Il attend, Brisemotte arrive.",
                                   "milieu_naive"), [])

    def test_apres_verbe_utilise_la_liste_pas_la_terminaison(self):
        t = "Le colis attendait Brisemotte au guichet."
        self.assertEqual(self.cand(t, "apres_verbe"), [])
        self.assertEqual(self.cand(t, "apres_terminaison"), ["Brisemotte"])
        self.assertEqual(self.cand("Elle a appelé Brisemotte hier.",
                                   "apres_terminaison"), ["Brisemotte"])

    def test_avant_minuscule_exclut_la_ponctuation_derriere(self):
        t = "Le colis attendait Brisemotte."
        self.assertEqual(self.cand(t, "apres_terminaison"), ["Brisemotte"])
        self.assertEqual(self.cand(t, "apres_terminaison_avant_minuscule"), [])

    def test_mot_outil_jamais_candidat(self):
        self.assertEqual(self.cand("Il a dit Lundi au guichet.",
                                   "milieu_naive"), [])


if __name__ == "__main__":
    unittest.main()
