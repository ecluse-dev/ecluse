"""Tests du générateur de la mesure P2-768 : cas par famille, graine, spans."""

import os
import random
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import generate_corpus_dictee_p2768 as g  # noqa: E402


class FamillesDictees(unittest.TestCase):
    def test_au_moins_cent_cas_par_famille(self):
        for nom, fabrique in g.FAMILLES.items():
            with self.subTest(famille=nom):
                docs = fabrique(random.Random(f"42-{nom}"))
                self.assertGreaterEqual(len(docs), 100)

    def test_meme_graine_meme_corpus_graine_differente_autre_corpus(self):
        for nom, fabrique in g.FAMILLES.items():
            with self.subTest(famille=nom):
                a = fabrique(random.Random(f"42-{nom}"))
                b = fabrique(random.Random(f"42-{nom}"))
                c = fabrique(random.Random(f"7-{nom}"))
                self.assertEqual(a, b)
                self.assertNotEqual(a, c)

    def test_spans_exacts_et_sans_blanc_en_bordure(self):
        for nom, fabrique in g.FAMILLES.items():
            docs = fabrique(random.Random(f"42-{nom}"))
            for d in docs:
                self.assertTrue(d["entities"], (nom, d["id"]))
                for e in d["entities"]:
                    t = d["text"][e["start"]:e["end"]]
                    self.assertEqual(t, t.strip(), (nom, d["id"]))
                    self.assertTrue(t, (nom, d["id"]))

    def test_nom_deforme_differe_du_nom_correct(self):
        rng = random.Random(1)
        for nom in g.NOMS_BASE:
            self.assertNotEqual(g.deforme(nom, rng), nom.lower())

    def test_telephone_dicte_a_dix_chiffres(self):
        for d in g.famille_telephone(random.Random(3)):
            e = d["entities"][0]
            mots = d["text"][e["start"]:e["end"]].split()
            if d["mode"] == "chiffres":
                self.assertEqual(len(mots), 10)

    def test_mode_et_contexte_ne_sont_pas_confondus(self):
        for fabrique in (g.famille_telephone, g.famille_nir):
            vus = {}
            for d in fabrique(random.Random(5)):
                debut = d["text"][:d["entities"][0]["start"]]
                vus.setdefault(d["mode"], set()).add(debut)
            for mode, debuts in vus.items():
                self.assertGreaterEqual(len(debuts), 3, mode)

    def test_aucun_numero_reel_prefixes_de_fiction(self):
        for p in g.PREFIXES_TEL:
            self.assertEqual(len(p.replace(" ", "")), 6)


if __name__ == "__main__":
    unittest.main()
