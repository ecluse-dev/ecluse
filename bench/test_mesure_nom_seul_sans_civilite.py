import unittest

import mesure_nom_seul_sans_civilite as m


class TestMesureNomSeulSansCivilite(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.corpus = m.temoins(42)
        cls.fam = m.familles()

    def test_reproductible_et_graine(self):
        self.assertEqual(m.temoins(42), self.corpus)
        self.assertNotEqual(m.temoins(7), self.corpus)

    def test_au_moins_20_textes_par_cellule(self):
        n = {}
        for t in self.corpus:
            n[(t["famille"], t["forme"])] = n.get(
                (t["famille"], t["forme"]), 0) + 1
        self.assertEqual(len(n), len(m.FAMILLES) * len(m.FORMES))
        self.assertGreaterEqual(min(n.values()), 20)

    def test_familles_disjointes_et_non_vides(self):
        for k, v in self.fam.items():
            self.assertTrue(v, k)
        for a in m.FAMILLES:
            for b in m.FAMILLES:
                if a < b:
                    self.assertFalse(set(self.fam[a]) & set(self.fam[b]),
                                     (a, b))

    def test_la_position_vise_le_nom_seul_sans_chiffre(self):
        for t in self.corpus:
            d, f = t["vise"]
            self.assertEqual(len(t["text"][d:f].split()), 1, t["id"])
            self.assertFalse(any(c.isdigit() for c in t["text"]), t["id"])

    def test_candidats_et_mots_outils(self):
        vs = m.verbes()
        outils = {"elle"}
        texte = "Elle a demandé. Girard a confirmé. Le colis arrive."
        pris = [texte[d:f] for d, f in m.candidats(texte, vs, "naive", outils)]
        self.assertEqual(pris, ["Elle", "Girard"])
        pris = [texte[d:f] for d, f in
                m.candidats(texte, vs, "sans_mots_outils", outils)]
        self.assertEqual(pris, ["Girard"])

    def test_etat(self):
        t = self.corpus[0]
        d, f = t["vise"]
        self.assertEqual(m.etat(t, {t["id"]: {"defaut": []}}), "clair")
        self.assertEqual(m.etat(t, {t["id"]: {"defaut": [["nom", d, f]]}}),
                         "masque")


if __name__ == "__main__":
    unittest.main()
