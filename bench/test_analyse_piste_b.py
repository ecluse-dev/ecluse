#!/usr/bin/env python3
"""Tests de `analyse_piste_b.py` (P2-340) : `python3 -m unittest discover -s
bench`. Textes et annotations synthétiques, écrits pour ces tests."""

import json
import os
import tempfile
import unittest

import analyse_piste_b as a


def e(t, s, f):
    return {"type": t, "start": s, "end": f}


# « M. jean dupont est là » : l'annotation couvre « M. jean dupont ».
TEXTE = "M. jean dupont est là"
DOC = {"text": TEXTE, "entities": [e("nom", 0, 14)]}


def corpus(avant, apres):
    c = {0: DOC}
    return a.compte(c, {0: {"entities": avant}}, {0: {"entities": apres}})[0]


class Decomposition(unittest.TestCase):
    def test_rien_ne_change(self):
        r = corpus([e("nom", 3, 14)], [e("nom", 3, 14)])
        self.assertEqual(r["apparues"], 0)
        self.assertEqual(r["disparues"], 0)

    def test_nom_nouveau_exact_est_un_gain(self):
        r = corpus([], [e("nom", 0, 14)])
        self.assertEqual(r["apparues:exacte:exacte"], 1)
        self.assertEqual(r["avant_tp_strict"], 0)
        self.assertEqual(r["apres_tp_strict"], 1)
        self.assertEqual(r["avant_car_clair"], 14)
        self.assertEqual(r["apres_car_clair"], 0)

    def test_nom_nouveau_sans_civilite_baisse_la_precision(self):
        # Le nom est masqué sans « M. » : non strict, cause civilité.
        r = corpus([], [e("nom", 3, 14)])
        self.assertEqual(r["apparues:courts:civilite_hors_mention"], 1)
        self.assertEqual(r["apres_tp_strict"], 0)
        self.assertEqual(r["apres_tp_souple"], 1)
        # Le rappel de caractères monte : 3 caractères de civilité restent.
        self.assertEqual(r["apres_car_clair"], 3)

    def test_masquage_a_tort(self):
        r = corpus([], [e("nom", 15, 18)])
        self.assertEqual(r["apparues:a_tort:nom_a_tort"], 1)

    def test_borne_deplacee_se_voit_des_deux_cotes(self):
        r = corpus([e("nom", 3, 14)], [e("nom", 0, 18)])
        self.assertEqual(r["apparues:larges:nom_prolonge"], 1)
        self.assertEqual(r["disparues:courts:civilite_hors_mention"], 1)

    def test_autre_type_ignore(self):
        r = corpus([], [e("adresse", 0, 14)])
        self.assertEqual(r["apparues"], 0)


class Fichiers(unittest.TestCase):
    def ecrit(self, d, nom, docs):
        chemin = os.path.join(d, nom)
        with open(chemin, "w", encoding="utf-8") as f:
            for x in docs:
                f.write(json.dumps(x) + "\n")
        return chemin

    def test_refus_ids_differents(self):
        with tempfile.TemporaryDirectory() as d:
            c = self.ecrit(d, "c", [dict(DOC, id=0)])
            p = self.ecrit(d, "p", [{"id": 1, "entities": []}])
            self.assertEqual(a.main([c, p, p]), 2)

    def test_refus_fichier_absent(self):
        self.assertEqual(a.main(["/absent/c", "/absent/a", "/absent/b"]), 2)

    def test_ligne_de_sortie_sans_texte_de_document(self):
        with tempfile.TemporaryDirectory() as d:
            c = self.ecrit(d, "c", [dict(DOC, id=0)])
            p = self.ecrit(d, "p", [{"id": 0, "entities": []}])
            q = self.ecrit(d, "q", [{"id": 0, "entities": [e("nom", 3, 14)]}])
            import io
            import contextlib
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                self.assertEqual(a.main([c, p, q]), 0)
            self.assertNotIn("dupont", buf.getvalue())
            self.assertIn("civilite_hors_mention : 1", buf.getvalue())


if __name__ == "__main__":
    unittest.main()
