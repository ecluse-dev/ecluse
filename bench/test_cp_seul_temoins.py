#!/usr/bin/env python3
"""Tests du corpus temoin « nombre a cinq chiffres seul sur sa ligne » (P2-368) :
`python3 -m unittest discover -s bench`. Donnees synthetiques."""

import unittest

import generate_corpus_cp_seul_temoins as g


class CorpusTest(unittest.TestCase):
    def test_reproductible_a_graine_egale(self):
        self.assertEqual(g.construit(480, 42), g.construit(480, 42))
        self.assertNotEqual(g.construit(480, 42), g.construit(480, 43))

    def test_au_moins_400_documents_sans_entite(self):
        docs = g.construit(480, 42)
        self.assertGreaterEqual(len(docs), 400)
        self.assertTrue(all(d["entities"] == [] for d in docs))

    def test_les_14_cas_de_la_sonde_sont_en_tete(self):
        docs = g.construit(480, 42)
        fixes = [d for d in docs if d["fixe"]]
        self.assertEqual(len(fixes), 14)
        self.assertEqual([d["text"] for d in fixes], g.SONDE)

    def test_nombre_seul_sur_sa_ligne_puis_mot_a_majuscule(self):
        for d in g.construit(480, 42):
            lignes = d["text"].split("\n")
            i = next(k for k, l in enumerate(lignes)
                     if len(l) == 5 and l.isdigit())
            self.assertTrue(lignes[i + 1][0].isupper(), d["text"])

    def test_axes_couverts(self):
        docs = [d for d in g.construit(480, 42) if not d["fixe"]]
        self.assertEqual({d["contexte"] for d in docs}, set(g.CONTEXTES))
        self.assertEqual({d["suite"] for d in docs}, set(g.SUITES))


if __name__ == "__main__":
    unittest.main()
