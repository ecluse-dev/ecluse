import re
import unittest

import mesure_types_capitales_faux_positifs as p
import mesure_types_casse_normale as c


class TestCasseNormale(unittest.TestCase):
    def test_reproductible(self):
        a = c.temoins(42)
        self.assertEqual(a, c.temoins(42))
        self.assertNotEqual(a, c.temoins(7))

    def test_un_nom_normal_par_nom_de_p2_542(self):
        self.assertEqual(set(c.NOMS_NORMAUX), set(p.NOMS))
        for cap, normal in c.NOMS_NORMAUX.items():
            self.assertEqual(cap, normal.upper())

    def test_au_moins_vingt_temoins_par_casse_type_et_famille(self):
        n = {}
        for t in c.temoins(42):
            k = (t["casse"], t["type"], t["famille"])
            n[k] = n.get(k, 0) + 1
        for casse in ("capitales", "normale"):
            for typ in c.TYPES:
                for fam in ("sans_nom", "avec_nom"):
                    self.assertGreaterEqual(n[(casse, typ, fam)], 20)

    def test_jumeaux_en_casse_normale_sans_mot_en_capitales(self):
        corpus = c.temoins(42)
        for t in corpus:
            self.assertIn(t["mot"], t["text"])
            self.assertIsNone(re.search(r"\d", t["text"]))
            if t["casse"] == "normale":
                self.assertIsNone(re.search(r"\b[A-ZÀ-Ý]{2,}\b", t["text"]),
                                  t["text"])
        ids = [t["id"] for t in corpus]
        self.assertEqual(len(ids), len(set(ids)))

    def test_jumeau_garde_type_famille_et_cadre(self):
        cap = [t for t in c.temoins(42) if t["casse"] == "capitales"]
        norm = [t for t in c.temoins(42) if t["casse"] == "normale"]
        self.assertEqual(len(cap), len(norm))
        for a, b in zip(cap, norm):
            self.assertEqual((a["type"], a["famille"]),
                             (b["type"], b["famille"]))
            self.assertEqual(a["text"].startswith("Voir "),
                             b["text"].startswith("Voir "))
            self.assertEqual(a["text"].lower().replace("'", ""),
                             b["text"].lower().replace("'", ""))

    def test_tableau_compte_les_faux_positifs_et_les_noms_entiers(self):
        corpus = c.temoins(42)
        spans = {}
        for t in corpus:
            i = t["text"].index(t["mot"])
            spans[t["id"]] = {"defaut": [["etablissement", i,
                                          i + len(t["mot"])]]}
        tab = c.tableau(corpus, spans)
        self.assertIn("100.0 %", tab)
        self.assertIn("**tous**", tab)

    def test_tableau_par_cadre_separe_tete_et_phrase(self):
        corpus = c.temoins(42)
        spans = {t["id"]: {"defaut": []} for t in corpus}
        tab = c.tableau_par_cadre(corpus, spans)
        self.assertIn("| LYCÉE | en tête |", tab)
        self.assertIn("| LYCÉE | dans une phrase |", tab)
        self.assertIn("0/10 = 0.0 %", tab)


if __name__ == "__main__":
    unittest.main()
