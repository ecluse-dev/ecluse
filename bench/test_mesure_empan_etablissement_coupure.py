import re
import unittest

import mesure_empan_etablissement_coupure as c


class TestCoupure(unittest.TestCase):
    def test_reproductible(self):
        a = c.temoins(42)
        self.assertEqual(a, c.temoins(42))
        self.assertNotEqual(a, c.temoins(7))

    def test_positions_et_nombre_de_mots_du_nom(self):
        for t in c.temoins(42):
            tx = t["text"]
            self.assertEqual(tx[t["type"][0]:t["type"][1]], t["mot"])
            nom = tx[t["nom"][0]:t["nom"][1]]
            self.assertEqual(len(nom.split()), t["k"])
            self.assertIsNone(re.search(r"\d{3,}", tx))

    def test_noms_synthetiques_par_longueur(self):
        for k, noms in c.NOMS.items():
            for n in noms:
                self.assertEqual(len(n.split()), k, n)

    def test_coupe_garde_n_mots_apres_le_type(self):
        texte = "Le foyer Les Tilleuls est fermé."
        tp = [3, 8]
        spans = [("etablissement", 3, 31)]
        self.assertEqual(c.coupe(texte, spans, tp, 0)[0][2], 8)
        self.assertEqual(c.coupe(texte, spans, tp, 2)[0][2], 21)
        self.assertEqual(c.coupe(texte, spans, tp, None), spans)

    def test_coupe_plus_longue_que_la_phrase_ne_coupe_pas(self):
        texte = "Le foyer Les Tilleuls"
        spans = [("etablissement", 3, 21)]
        self.assertEqual(c.coupe(texte, spans, [3, 8], 4)[0][2], 21)

    def test_coupe_ne_touche_pas_les_autres_types(self):
        spans = [("nom", 9, 21), ("etablissement", 3, 8)]
        r = c.coupe("Le foyer Clos Margaux ouvre", spans, [3, 8], 0)
        self.assertIn(("nom", 9, 21), r)

    def test_caracteres_en_clair(self):
        self.assertEqual(c.caracteres_en_clair("ab cd", [3, 5], []), (2, 2))
        self.assertEqual(
            c.caracteres_en_clair("ab cd", [3, 5], [("nom", 3, 4)]), (2, 1))

    def test_evalue_epargne_les_mots_du_recit_absorbes(self):
        t = {"text": "Retour au foyer après la sortie.", "type": [10, 15],
             "nom": [15, 15]}
        res, absorbes = c.evalue(t, [["etablissement", 10, 24]])
        self.assertEqual(absorbes, 2)  # « après », « la »
        self.assertEqual(res[0][3], 2)
        self.assertEqual(res[1][3], 1)
        self.assertEqual(res[None][3], 0)


if __name__ == "__main__":
    unittest.main()
