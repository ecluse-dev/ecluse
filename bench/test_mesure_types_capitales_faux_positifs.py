import re
import unittest

import mesure_types_capitales_faux_positifs as t


class TestMesureTypesCapitales(unittest.TestCase):
    def test_reproductible(self):
        a = t.temoins(42)
        self.assertEqual(a, t.temoins(42))
        self.assertNotEqual(a, t.temoins(7))

    def test_au_moins_vingt_temoins_par_type_et_famille(self):
        n = {}
        for x in t.temoins(42):
            k = (x["type"], x["famille"])
            n[k] = n.get(k, 0) + 1
        for typ in t.TYPES_BASE + t.TYPES_EXTENSION:
            for fam in ("sans_nom", "avec_nom"):
                self.assertGreaterEqual(n[(typ, fam)], 20, (typ, fam))

    def test_textes_en_capitales_sans_donnee_personnelle(self):
        for x in t.temoins(42):
            tx = x["text"]
            self.assertIn(x["type"] + " " + x["mot"], tx)
            self.assertIsNone(re.search(r"\d{3,}", tx))
            self.assertNotIn("@", tx)

    def test_evalue_entier_partiel_aucun(self):
        x = {"text": "LYCÉE VICTOR HUGO", "mot": "VICTOR HUGO"}
        self.assertEqual(t.evalue(x, [["etablissement", 0, 17]]),
                         (True, True, True))
        self.assertEqual(t.evalue(x, [["etablissement", 0, 12]]),
                         (True, False, True))
        self.assertEqual(t.evalue(x, []), (False, False, False))

    def test_tableau_a_une_ligne_par_type_et_le_total(self):
        corpus = t.temoins(42)
        vide = {x["id"]: {"defaut": []} for x in corpus}
        txt = t.tableau(corpus, vide, vide)
        for typ in t.TYPES_BASE + t.TYPES_EXTENSION:
            self.assertIn(f"| {typ} |", txt)
        self.assertIn("**tous**", txt)

    def test_le_patch_d_extension_n_est_pas_dans_lib(self):
        import os
        ici = os.path.dirname(os.path.abspath(__file__))
        patch = open(os.path.join(
            ici, "etablissement_types_capitales_extension.patch"),
            encoding="utf-8").read()
        for typ in t.TYPES_EXTENSION:
            self.assertIn(f"+    '{typ}',", patch)


if __name__ == "__main__":
    unittest.main()
