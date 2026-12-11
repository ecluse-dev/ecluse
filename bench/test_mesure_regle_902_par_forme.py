import re
import unittest

import mesure_regle_902_par_forme as r


class TestForme(unittest.TestCase):
    def test_forme_un_mot_capitales_iso_deuxieme_ligne(self):
        t = "Liste\nDUPONT : 1951-07-02 - 76 ans"
        d = t.index("DUPONT")
        self.assertEqual(r.forme(t, d, d + 6),
                         (1, "CAPITALES", ":", "aaaa-mm-jj", "ligne suivante"))

    def test_forme_trois_mots_initiales_date_longue(self):
        t = "Jean de Quenelle — 1er mars 1952"
        self.assertEqual(r.forme(t, 0, 16),
                         (3, "Initiales", "—", "jj mois aaaa",
                          "première ligne"))

    def test_casse(self):
        self.assertEqual(r.casse("zorglub"), "minuscules")
        self.assertEqual(r.casse("Van Der Berg"), "Initiales")
        self.assertEqual(r.casse("de la Fontaine"), "Initiales")
        self.assertEqual(r.casse("ZORGLUB QUENELLE"), "CAPITALES")
        self.assertEqual(r.casse("zorGlub"), "mixte")

    def test_corpus_de_noms_reproductible_et_complet(self):
        a = r.generer_noms(42)
        self.assertEqual(a, r.generer_noms(42))
        self.assertEqual(len(a), 3 * 3 * len(r.SEPARATEURS) * 3)
        for d in a:
            e = d["entities"][0]
            nom = d["text"][e["start"]:e["end"]]
            self.assertTrue(nom.strip())
            self.assertIsNone(re.search(r"\d", nom))

    def test_analyse_ajoutes_vrais_faux_et_retires(self):
        texte = "Liste\nDUPONT : 12/03/1950\nBILAN : 12/03/1950"
        corpus = [{"id": 0, "text": texte,
                   "entities": [{"type": "nom", "start": 6, "end": 12}]}]
        avant = [{"id": 0, "entities": [{"type": "nom", "start": 0, "end": 5}]}]
        apres = [{"id": 0, "entities": [
            {"type": "nom", "start": 6, "end": 12},
            {"type": "nom", "start": 27, "end": 32}]}]
        agg = r.nouvel_agg()
        aj, re_ = r.analyse(corpus, avant, apres, "c", agg)
        self.assertEqual((aj, re_), (2, 1))
        self.assertEqual(agg[("corpus", "c")], {"ajoutes": 2, "vrais": 1,
                                                 "faux": 1})
        self.assertIn("**total** | 2 | 1 | 1 | 50.0 %", r.tableau(agg, "mots"))

    def test_couvert(self):
        self.assertTrue(r.couvert((2, 5), [{"start": 0, "end": 6}]))
        self.assertFalse(r.couvert((2, 7), [{"start": 0, "end": 6}]))

    def test_tableau_forme_complete_regroupe_les_formes_sans_faux_positif(self):
        agg = r.nouvel_agg()
        agg[("forme complète", "a")] = {"ajoutes": 2, "vrais": 2, "faux": 0}
        agg[("forme complète", "b")] = {"ajoutes": 2, "vrais": 0, "faux": 2}
        t = r.tableau(agg, "forme complète")
        self.assertIn("| b |", t)
        self.assertNotIn("| a |", t)
        self.assertIn("toutes les formes sans faux positif | 2 | 2 | 0", t)


if __name__ == "__main__":
    unittest.main()
