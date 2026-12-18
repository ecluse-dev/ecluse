#!/usr/bin/env python3
"""Tests des neuf jeux témoins de noms (P2-736, T1 de P2-735) :
`python3 -m unittest discover -s bench`. Données synthétiques : noms assemblés
de syllabes, identifiants à clé calculée."""

import collections
import os
import random
import re
import unittest

import generate_corpus as gc
import generate_corpus_noms_temoins as nt

ICI = os.path.dirname(os.path.abspath(__file__))


class JeuxTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.jeux = {nom: nt.construit(nom, 42) for nom in nt.JEUX}

    def test_neuf_jeux(self):
        self.assertEqual(len(self.jeux), 9)

    def test_deterministe_a_graine_egale(self):
        for nom in nt.JEUX:
            self.assertEqual(self.jeux[nom], nt.construit(nom, 42), nom)
            self.assertNotEqual(self.jeux[nom], nt.construit(nom, 43), nom)

    def test_au_moins_cent_documents_par_forme_et_trois_casses(self):
        for nom, docs in self.jeux.items():
            formes = collections.defaultdict(collections.Counter)
            for d in docs:
                formes[d["forme"]][d["casse"]] += 1
            for forme, casses in formes.items():
                self.assertGreaterEqual(sum(casses.values()), 100,
                                        f"{nom}/{forme}")
                attendues = (("ordinaire",) if nom == "noms_casse_ordinaire"
                             else ("minuscules", "phrase", "capitales"))
                self.assertEqual(set(casses), set(attendues), f"{nom}/{forme}")

    def test_identifiants_uniques_et_positions_valides(self):
        for nom, docs in self.jeux.items():
            self.assertEqual([d["id"] for d in docs], list(range(len(docs))))
            for d in docs:
                n = len(d["text"])
                for e in d["entities"]:
                    self.assertTrue(0 <= e["start"] < e["end"] <= n, nom)
                if d["mot"] is not None:
                    self.assertTrue(0 <= d["mot"][0] < d["mot"][1] <= n, nom)
                self.assertTrue(d["forme_visee"])

    def test_casses_respectees(self):
        for nom, docs in self.jeux.items():
            for d in docs:
                if d["casse"] == "minuscules":
                    texte = d["text"].replace("[NOM_1]", "")
                    self.assertEqual(texte, texte.lower(), nom)
                elif d["casse"] == "capitales":
                    self.assertEqual(d["text"], d["text"].upper(), nom)

    def test_les_formes_visees_sont_presentes(self):
        # Les trois formes que la garde ne voyait pas (cause C6).
        docs = self.jeux["noms_conjoint"]
        self.assertTrue(any(re.search(r"\bep\b|\bep\.|épouse|epouse", d["text"],
                                      re.I) for d in docs))
        docs = self.jeux["noms_coordonnes"]
        self.assertTrue(any(re.search(r"\w ?/ ?\w", d["text"]) for d in docs))
        docs = self.jeux["noms_trois_mots"]
        self.assertTrue(any(re.search(r"dossier de \w+ \w+ \w+", d["text"])
                            for d in docs))

    def test_jeton_litteral_conserve_dans_toutes_les_casses(self):
        for d in self.jeux["noms_restauration"]:
            if "jeton_litteral" in d["forme"]:
                self.assertIn("[NOM_1]", d["text"])

    def test_restauration_dossiers_de_trois_pieces(self):
        docs = self.jeux["noms_restauration"]
        pieces = collections.Counter(d["dossier"] for d in docs)
        self.assertEqual(set(pieces.values()), {3})

    def test_identifiants_voisins_a_cle_valide(self):
        rng = random.Random(7)
        for _ in range(50):
            iban = nt.voisin("iban_colle", rng)[0].upper()
            rearrange = iban[4:] + iban[:4]
            numerique = "".join(str(int(c, 36)) for c in rearrange)
            self.assertEqual(int(numerique) % 97, 1)
            siret = nt.siret(rng)
            self.assertEqual(len(siret), 14)
            self.assertEqual(gc.luhn_digit(siret[:-1]), siret)
            finess = nt.voisin("finess", rng)[0]
            self.assertEqual(len(finess), 9)

    def test_garde_liste_les_neuf_jeux(self):
        script = open(os.path.join(ICI, "garde_couverture.sh"),
                      encoding="utf-8").read()
        self.assertIn("generate_corpus_noms_temoins.py", script)
        for nom in nt.JEUX:
            self.assertIn(nom, script)


if __name__ == "__main__":
    unittest.main()
