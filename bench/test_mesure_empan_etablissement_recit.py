import re
import unittest

import mesure_empan_etablissement_recit as e


class TestMesureEmpanEtablissementRecit(unittest.TestCase):
    def test_reproductible_et_graine(self):
        a = e.temoins(42)
        self.assertEqual(a, e.temoins(42))
        self.assertNotEqual(a, e.temoins(7))
        self.assertEqual(len(a), 8 * (len(e.TYPES) + len(e.SIGLES)))

    def test_au_moins_huit_phrases_par_type_et_sigle(self):
        n = {}
        for t in e.temoins(42):
            n[t["mot"]] = n.get(t["mot"], 0) + 1
        self.assertEqual(len(n), len(e.TYPES) + len(e.SIGLES))
        self.assertTrue(all(v >= 8 for v in n.values()))

    def test_textes_sans_donnee_personnelle(self):
        for t in e.temoins(42):
            x = t["text"]
            self.assertIn(t["mot"], x)
            self.assertNotIn("{", x)
            self.assertIsNone(re.search(r"\d{5,}", x))
            self.assertNotIn("@", x)

    def test_accords_du_genre(self):
        textes = {t["text"] for t in e.temoins(42)
                  if t["mot"] in ("clinique", "foyer")}
        self.assertFalse(any("Le clinique" in x or "la foyer" in x.lower()
                             for x in textes))

    def test_mots_absorbes_hors_type(self):
        texte = "Retour au foyer après la sortie."
        d, f = texte.index("foyer"), len(texte)
        spans = [["etablissement", d, f - 1]]
        jeton, n, mots = e.mots_absorbes(texte, "foyer", spans)
        self.assertTrue(jeton)
        self.assertEqual((n, mots), (3, ["après", "la", "sortie"]))

    def test_type_seul_ou_aucun_empan(self):
        texte = "Retour au foyer après la sortie."
        d = texte.index("foyer")
        self.assertEqual(
            e.mots_absorbes(texte, "foyer", [["etablissement", d, d + 5]])[:2],
            (True, 0))
        self.assertEqual(e.mots_absorbes(texte, "foyer", [])[:2], (False, 0))
        self.assertEqual(
            e.mots_absorbes(texte, "foyer", [["nom", d, d + 5]])[:2],
            (False, 0))


if __name__ == "__main__":
    unittest.main()
