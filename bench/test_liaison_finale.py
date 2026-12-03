#!/usr/bin/env python3
"""Tests du balayage « liaison finale suivie d'un nom » et de son scoreur
(P2-352) : `python3 -m unittest discover -s bench`. Donnees synthetiques."""

import unittest

import generate_corpus_liaison_finale as lf
import score_liaison_finale as sc


class CorpusTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = lf.construit(480, 42)

    def test_reproductible_a_graine_egale(self):
        self.assertEqual(self.docs, lf.construit(480, 42))
        self.assertNotEqual(self.docs, lf.construit(480, 43))

    def test_axes_couverts(self):
        self.assertEqual(len(self.docs), 480)
        self.assertEqual({d["famille"] for d in self.docs}, set(lf.FAMILLES))
        self.assertEqual({d["ecriture"] for d in self.docs},
                         {"postale", "libelle"})
        self.assertEqual({d["cadre"] for d in self.docs},
                         {"ligne", "libelle", "phrase"})

    def test_temoin_meme_voisins_sans_commune(self):
        temoins = lf.construit(480, 42, temoin=True)
        self.assertEqual(len(temoins), 480)
        for d, t in zip(self.docs, temoins):
            self.assertEqual(t["entities"], [])
            a, b = d["voisin"], t["voisin"]
            self.assertEqual(d["text"][a[0]:a[1]], t["text"][b[0]:b[1]])

    def test_titre_professionnel_hors_voisin(self):
        for d in self.docs:
            if d["famille"] == "titre":
                v = d["text"][d["voisin"][0]:d["voisin"][1]]
                self.assertNotRegex(v, r"^(Dr|Pr|Me) ")
                self.assertRegex(d["text"], r"(Dr|Pr|Me) " + v.split(" ")[0])

    def test_offsets_exacts(self):
        for d in self.docs:
            t = d["text"]
            e = d["entities"][0]
            adresse = t[e["start"]:e["end"]]
            self.assertRegex(adresse, r"^\d{5} \S", t)
            self.assertRegex(adresse.lower(), r"\b(sur|et|en|les|sous)$")
            debut, fin = d["voisin"]
            self.assertEqual(t[e["end"]], " ")
            if d["famille"] == "titre":
                # Le titre professionnel (un mot) est entre l'adresse et le
                # voisin annote.
                self.assertRegex(t[e["end"] + 1:debut], r"^(Dr|Pr|Me) $")
            else:
                self.assertEqual(e["end"] + 1, debut)
            self.assertTrue(t[debut:fin].strip() == t[debut:fin])
            self.assertGreater(fin, debut)
            self.assertNotIn("\n", t[e["start"]:fin])


class ScoreurTest(unittest.TestCase):
    def doc(self):
        return {"id": 0, "text": "12000 LA CHAPELLE SUR Sophie Verdier",
                "entities": [{"type": "adresse", "start": 0, "end": 21}],
                "voisin": [22, 36], "famille": "nom_complet",
                "ecriture": "postale", "liaison": "sur", "cadre": "ligne"}

    def test_voisin_masque_en_entier(self):
        pred = {"entities": [{"start": 0, "end": 21}, {"start": 22, "end": 36}]}
        self.assertEqual(sc.juge(self.doc(), pred), (0, False))

    def test_fuite_comptee_en_caracteres(self):
        pred = {"entities": [{"start": 0, "end": 28}]}
        self.assertEqual(sc.juge(self.doc(), pred), (7, False))

    def test_adresse_en_clair(self):
        pred = {"entities": [{"start": 22, "end": 36}]}
        self.assertEqual(sc.juge(self.doc(), pred), (0, True))

    def test_aucune_valeur_dans_la_sortie(self):
        import contextlib
        import io
        import json
        import os
        import tempfile
        d = self.doc()
        with tempfile.TemporaryDirectory() as t:
            c, p = os.path.join(t, "c"), os.path.join(t, "p")
            with open(c, "w", encoding="utf-8") as f:
                f.write(json.dumps(d) + "\n")
            with open(p, "w", encoding="utf-8") as f:
                f.write(json.dumps({"id": 0, "entities": []}) + "\n")
            import sys
            sortie = io.StringIO()
            vieux = sys.argv
            sys.argv = ["x", "--corpus", c, "--pred", p]
            try:
                with contextlib.redirect_stdout(sortie):
                    sc.main()
            finally:
                sys.argv = vieux
        self.assertNotRegex(sortie.getvalue(), r"Verdier|Sophie|CHAPELLE")
        self.assertRegex(sortie.getvalue(), r"^liaison finale : 1 documents")


if __name__ == "__main__":
    unittest.main()
