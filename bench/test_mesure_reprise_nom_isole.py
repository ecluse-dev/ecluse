import unittest

import mesure_reprise_nom_isole as m


class TestMesureRepriseNomIsole(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.corpus = m.temoins(42)

    def test_reproductible_et_graine(self):
        self.assertEqual(m.temoins(42), self.corpus)
        self.assertNotEqual(m.temoins(7), self.corpus)

    def test_au_moins_20_textes_par_cellule(self):
        n = m.effectifs(self.corpus)
        self.assertEqual(len(n), 3 * 2 * 2 + 2)
        self.assertGreaterEqual(min(n.values()), 20)

    def test_identifiants_uniques_et_pas_de_chiffre(self):
        ids = [t["id"] for t in self.corpus]
        self.assertEqual(len(set(ids)), len(ids))
        for t in self.corpus:
            self.assertFalse(any(c.isdigit() for c in t["text"]), t["id"])

    def test_la_position_vise_le_nom_repris(self):
        for t in self.corpus:
            d, f = t["vise"]
            nom = t["text"][d:f]
            if t["reprise"] == "prenom_nom":
                self.assertEqual(len(nom.split()), 2, t["id"])
            else:
                self.assertEqual(len(nom.split()), 1, t["id"])
            self.assertTrue(t["text"][d:].startswith(nom), t["id"])

    def test_variante_meme_reprend_un_nom_de_la_tete(self):
        for t in self.corpus:
            if t["variante"] == "meme":
                d, f = t["vise"]
                nom = t["text"][d:f].split()[-1]
                self.assertIn(nom, t["text"][:d], t["id"])
            elif t["groupe"] == "avec_tete":
                d, f = t["vise"]
                nom = t["text"][d:f].split()[-1]
                self.assertNotIn(nom, t["text"][:d], t["id"])

    def test_etat_sur_cas_construits(self):
        t = self.corpus[0]
        d, f = t["vise"]
        for spans, attendu in (([], "clair"), ([["nom", d, f]], "masque")):
            self.assertEqual(
                m.etat(t, {t["id"]: {"defaut": spans}}), attendu)
        if f - d > 3 and len(t["text"][d:f].split()) == 2:
            mi = d + len(t["text"][d:f].split()[0])
            self.assertEqual(
                m.etat(t, {t["id"]: {"defaut": [["nom", d, mi]]}}), "partiel")

    def test_wilson_dans_la_cellule(self):
        a = {"n": 20, "clair": 0, "partiel": 0, "masque": 20}
        self.assertIn("0/20 = 0.0 %", m.cellule(a))


if __name__ == "__main__":
    unittest.main()
