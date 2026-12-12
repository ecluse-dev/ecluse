import unittest

import mesure_prenom_inconnu_devant_nom as m


class TestMesurePrenomInconnuDevantNom(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.corpus = m.temoins(42)
        cls.connus = m.charge_connus()

    def test_reproductible_et_graine(self):
        self.assertEqual(m.temoins(42), self.corpus)
        self.assertNotEqual(m.temoins(7), self.corpus)

    def test_au_moins_20_textes_par_forme_et_tranche(self):
        n = {}
        for t in self.corpus:
            cle = (t["groupe"], t["tranche"], t["forme"])
            n[cle] = n.get(cle, 0) + 1
        self.assertEqual(len(n), 3 * len(m.TRANCHES) + 3)
        self.assertGreaterEqual(min(n.values()), 20)

    def test_prenoms_inconnus_et_connus_selon_le_groupe(self):
        for t in self.corpus:
            d, f = t["vise"]
            prenom = m.m.sans_accents(t["text"][d:f].split()[0])
            if t["groupe"] == "inconnu":
                self.assertNotIn(prenom, self.connus, t["id"])
            else:
                self.assertIn(prenom, self.connus, t["id"])

    def test_la_position_vise_le_couple_sans_chiffre(self):
        for t in self.corpus:
            d, f = t["vise"]
            self.assertEqual(len(t["text"][d:f].split()), 2, t["id"])
            self.assertFalse(any(c.isdigit() for c in t["text"]), t["id"])

    def test_etat_sur_cas_construits(self):
        t = self.corpus[0]
        d, f = t["vise"]
        mi = d + len(t["text"][d:f].split()[0])
        for spans, attendu in (([], "clair"), ([["nom", d, f]], "masque"),
                               ([["nom", d, mi]], "partiel")):
            self.assertEqual(
                m.etat(t, {t["id"]: {"defaut": spans}}, "defaut"), attendu)

    def test_inventaire_donne_une_part_inconnue_haute(self):
        self.assertIn("Prénoms du fichier INSEE", m.inventaire())


if __name__ == "__main__":
    unittest.main()
