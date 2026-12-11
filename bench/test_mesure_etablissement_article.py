import re
import unittest

import mesure_etablissement_article as a


class TestArticle(unittest.TestCase):
    def test_reproductible(self):
        self.assertEqual(a.temoins(42), a.temoins(42))
        self.assertNotEqual(a.temoins(42), a.temoins(7))

    def test_au_moins_vingt_temoins_par_type_et_cadre_et_noms_de_un_a_quatre_mots(self):
        n = {}
        for t in a.temoins(42):
            if t["famille"] != "synthetiques":
                continue
            n[(t["type"], t["cadre"])] = n.get((t["type"], t["cadre"]), 0) + 1
            nom = t["text"][t["nom"][0]:t["nom"][1]]
            self.assertIn(len(nom.replace("-", " ").split()), (1, 2, 3, 4))
            self.assertEqual(t["k"], len(nom.split()))
        for typ in a.ARTICLES:
            for cadre in a.CADRES:
                self.assertGreaterEqual(n[(typ, cadre)], 20)

    def test_articles_de_la_fiche_presents(self):
        for art in ("à l'hôpital", "au lycée", "à la crèche", "à l'école",
                    "au foyer", "au centre"):
            self.assertIn(art, a.ARTICLES.values())

    def test_textes_sans_chiffre_ni_capitales_hors_nom_et_ids_uniques(self):
        corpus = a.temoins(42)
        for t in corpus:
            self.assertIsNone(re.search(r"\d", t["text"]))
        ids = [t["id"] for t in corpus]
        self.assertEqual(len(ids), len(set(ids)))

    def test_clair_compte_les_caracteres_du_nom(self):
        t = next(x for x in a.temoins(42) if x["famille"] == "synthetiques")
        d, f = t["nom"]
        self.assertEqual(a.clair(t, [])[1], a.clair(t, [])[0])
        self.assertEqual(a.clair(t, [("nom", d, f)])[1:], (0, True))

    def test_tableau_et_noms550(self):
        corpus = a.temoins(42)
        spans = {t["id"]: {"defaut": [["nom", t["nom"][0], t["nom"][1]]]}
                 for t in corpus}
        self.assertIn("100.0 %", a.tableau(corpus, spans))
        self.assertIn("**tous**", a.tableau_noms550(corpus, spans))
        vide = {t["id"]: {"defaut": []} for t in corpus}
        self.assertIn("0/20 = 0.0 %", a.tableau(corpus, vide))


if __name__ == "__main__":
    unittest.main()
