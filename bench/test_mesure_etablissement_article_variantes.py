import re
import unittest

import mesure_etablissement_article as p556
import mesure_etablissement_article_variantes as v
import mesure_surmasquage_temoins as m

INSEE = m.charge_insee()


class TestVariantes(unittest.TestCase):
    def test_reproductible_et_graine_des_noms_change_le_second_jeu(self):
        self.assertEqual(v.temoins(42, 43, INSEE), v.temoins(42, 43, INSEE))
        self.assertNotEqual(v.second_jeu(43, INSEE), v.second_jeu(44, INSEE))

    def test_etalon_identique_a_p2_556(self):
        """La condition « jeu de P2-549, apostrophe droite » doit reproduire
        les textes de P2-556 (famille synthétique), dans le même ordre."""
        etalon = [t["text"] for t in p556.temoins(42)
                  if t["famille"] == "synthetiques"]
        ici = [t["text"] for t in v.temoins(42, 43, INSEE)
               if t["jeu"] == "p549" and t["apostrophe"] == "droite"]
        self.assertEqual(sorted(etalon), sorted(ici))
        self.assertEqual(etalon, ici)

    def test_au_moins_vingt_temoins_par_condition_type_cadre(self):
        n = {}
        for t in v.temoins(42, 43, INSEE):
            cle = (t["jeu"], t["apostrophe"], t["type"], t["cadre"])
            n[cle] = n.get(cle, 0) + 1
        self.assertEqual(len(n), 4 * len(p556.ARTICLES) * len(p556.CADRES))
        self.assertGreaterEqual(min(n.values()), 20)

    def test_apostrophe_typographique_remplace_toutes_les_droites(self):
        for t in v.temoins(42, 43, INSEE):
            if t["apostrophe"] == "typographique":
                self.assertNotIn("'", t["text"])
            else:
                self.assertNotIn("’", t["text"])

    def test_nom_annote_exact(self):
        for t in v.temoins(42, 43, INSEE):
            nom = t["text"][t["nom"][0]:t["nom"][1]]
            self.assertTrue(nom)
            mots = re.split(r"[ '\u2019]+", nom)
            self.assertLessEqual(len(mots), 6)
            self.assertTrue(all(mots))

    def test_second_jeu_hors_insee_hors_p2_549_vingt_noms_dont_trois_elides(self):
        jeu = v.second_jeu(43, INSEE)
        noms = [n for k in (1, 2, 3, 4) for n in jeu[k]]
        self.assertEqual(len(noms), 20)
        self.assertEqual([len(jeu[k]) for k in (1, 2, 3, 4)], [5, 5, 5, 5])
        self.assertEqual(sum("'" in n for n in noms), 3)
        for n in noms:
            if "'" in n:
                self.assertIn(n.split("'")[1][0], "AEIOU")
        pris = {x for ns in v.c.NOMS.values() for n in ns for x in n.split()}
        for n in noms:
            for w in re.split(r"[ ']", n):
                if w.lower() in ("les", "val", "clos", "mont", "le", "la", "de",
                                 "des", "d", "pré", "jardins", "hauts", "source",
                                 "maison", "terrasses", "domaine"):
                    continue
                self.assertNotIn(m.sans_accents(w), INSEE, w)
                self.assertNotIn(w, pris)

    def test_ecarts_et_tableaux(self):
        corpus = v.temoins(42, 43, INSEE)
        vide = {t["id"]: {"defaut": []} for t in corpus}
        res = v.ecarts(corpus, vide)
        self.assertEqual(res[("p549", "tous", "milieu")][:3], [160, 0, 0])
        plein = {t["id"]: {"defaut": [["nom", t["nom"][0], t["nom"][1]]]}
                 for t in corpus}
        self.assertIn("100.0 %", v.tableau(v.agrege(corpus, plein), "p549",
                                           "droite"))
        self.assertIn("0/20 = 0.0 %", v.tableau(v.agrege(corpus, vide),
                                                "p549", "droite"))
        self.assertIn("avec élision", v.tableau_elisions(corpus, vide))


if __name__ == "__main__":
    unittest.main()
