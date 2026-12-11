import unittest

import mesure_regle_902_libelles as m


class TestCorpus(unittest.TestCase):
    def test_reproductible_et_au_moins_vingt_temoins_par_libelle(self):
        a = m.generer(42)
        self.assertEqual(a, m.generer(42))
        self.assertNotEqual(a, m.generer(43))
        par = {}
        for d in a:
            par[d["libelle"]] = par.get(d["libelle"], 0) + 1
        self.assertGreaterEqual(min(par.values()), m.MIN_PAR_LIBELLE)

    def test_libelle_dans_deux_listes_compte_une_fois(self):
        libelles = [d["libelle"] for d in m.generer(42)]
        n = len(set(libelles))
        self.assertEqual(len(libelles),
                         n * len(m.SEPARATEURS) * len(m.DATES))

    def test_aucune_annotation_et_libelle_span_exact(self):
        for d in m.generer(42):
            self.assertEqual(d["entities"], [])
            a, b = d["libelle_span"]
            self.assertEqual(d["text"][a:b], d["libelle"])
            self.assertIn(d["sep"], d["text"][b:])


class TestScore(unittest.TestCase):
    def doc(self):
        return {"id": 0, "groupe": "g", "libelle": "DDN", "sep": "-",
                "date": "jj/mm/aaaa", "text": "DDN - 12/03/1950",
                "libelle_span": [0, 3], "entities": []}

    def ent(self, t, d, f):
        return {"type": t, "start": d, "end": f}

    def test_faux_positif_attribue_a_la_regle(self):
        c = m.classe(self.doc(), [], [self.ent("nom", 0, 3)])
        self.assertTrue(c["fp"])
        self.assertTrue(c["regle"])
        self.assertFalse(c["fp_avant"])

    def test_faux_positif_deja_present_avant_n_est_pas_de_la_regle(self):
        e = [self.ent("nom", 0, 3)]
        c = m.classe(self.doc(), e, e)
        self.assertTrue(c["fp"])
        self.assertFalse(c["regle"])
        self.assertTrue(c["fp_avant"])

    def test_autre_type_compte_a_part(self):
        c = m.classe(self.doc(), [], [self.ent("etablissement", 0, 3)])
        self.assertFalse(c["fp"])
        self.assertTrue(c["autre"])

    def test_date_seule_masquee_n_est_pas_un_faux_positif(self):
        c = m.classe(self.doc(), [], [self.ent("date_naissance", 6, 16)])
        self.assertFalse(c["fp"] or c["autre"])

    def test_agregation_et_tableau(self):
        corpus = [self.doc(), dict(self.doc(), id=1, sep=":")]
        avant = [{"id": 0, "entities": []}, {"id": 1, "entities": []}]
        apres = [{"id": 0, "entities": [self.ent("nom", 0, 3)]},
                 {"id": 1, "entities": []}]
        par_lib, par_cell, par_sep = m.agrege(corpus, avant, apres)
        self.assertEqual(par_lib[("g", "DDN")]["fp"], 1)
        self.assertEqual(par_lib[("g", "DDN")]["n"], 2)
        self.assertEqual(par_sep[("-",)]["fp"], 1)
        self.assertEqual(par_sep[(":",)]["fp"], 0)
        self.assertIn("| g | DDN | 2 | 1 (50.0 %) | 1 |",
                      m.tableau_libelles(par_lib))

    def test_wilson_borne_les_taux(self):
        lo, hi = m.wilson(24, 24)
        self.assertGreater(lo, 0.8)
        self.assertEqual(hi, 1.0)
        self.assertEqual(m.wilson(0, 0), (0.0, 0.0))


if __name__ == "__main__":
    unittest.main()
