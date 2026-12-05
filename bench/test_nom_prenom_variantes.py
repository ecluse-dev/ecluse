"""Tests de generate_corpus_nom_prenom_variantes.py et score_nom_prenom_variantes.py (P2-393)."""

import os
import subprocess
import sys
import tempfile
import unittest

import generate_corpus_nom_prenom_variantes as gen
import score_nom_prenom_variantes as sc

ICI = os.path.dirname(os.path.abspath(__file__))


def doc(groupe="variante", nom=(0, 7), particule=None, famille="particule"):
    d = {"id": "x", "groupe": groupe, "famille": famille, "variante": "du",
         "forme": "virgule", "casse": "capitales", "suite": "point",
         "text": "DU BOIS, Claire.", "nom": {"start": nom[0], "end": nom[1]}}
    if particule:
        d["particule"] = {"start": particule[0], "end": particule[1]}
    return d


def sortie(*bornes):
    return {"id": "x", "entites": [{"type": "nom", "start": a, "end": b}
                                    for a, b in bornes]}


class Scoreur(unittest.TestCase):
    def test_masque_partie_clair(self):
        self.assertEqual(sc.classe(doc(), sortie((0, 7))), "masque")
        self.assertEqual(sc.classe(doc(), sortie((3, 7))), "partie")
        self.assertEqual(sc.classe(doc(), sortie((10, 15))), "clair")

    def test_temoin(self):
        self.assertEqual(sc.classe(doc("temoin"), sortie()), "intact")
        self.assertEqual(sc.classe(doc("temoin"), sortie((2, 4))), "faux_positif")

    def test_refus_compte_a_part(self):
        self.assertEqual(sc.classe(doc(), {"id": "x", "refuse": True}), "refuse")

    def test_particule_ou_racine_seule(self):
        d = doc(particule=(0, 2))
        self.assertTrue(sc.particule_seule_clair(d, sortie((3, 7))))
        self.assertFalse(sc.racine_seule_clair(d, sortie((3, 7))))
        self.assertTrue(sc.racine_seule_clair(d, sortie((0, 2))))
        self.assertFalse(sc.particule_seule_clair(d, sortie((0, 2))))


class Generateur(unittest.TestCase):
    def test_homoglyphe_remplace_une_lettre_de_meme_longueur(self):
        h = gen.homoglyphe("MAS", "capitales", "une")
        self.assertEqual(len(h), 3)
        self.assertNotEqual(h, "MAS")
        self.assertEqual(sum(1 for a, b in zip(h, "MAS") if a != b), 1)
        self.assertEqual(sum(1 for a, b in zip(gen.homoglyphe("MAS", "capitales", "toutes"), "MAS") if a != b), 2)

    def test_chiffre(self):
        self.assertEqual(gen.chiffre("OLIVIER", "capitales", "o_zero"), "0LIVIER")
        self.assertEqual(gen.chiffre("DUPONT", "capitales", "suffixe"), "DUPONT 2")
        self.assertIsNone(gen.chiffre("MAS", "capitales", "o_zero"))

    def test_reproductible_et_bornes(self):
        with tempfile.TemporaryDirectory() as t:
            textes = []
            for i in (1, 2):
                out = os.path.join(t, f"c{i}.jsonl")
                subprocess.run([sys.executable,
                                os.path.join(ICI, "generate_corpus_nom_prenom_variantes.py"),
                                "--seed", "42", "--out", out],
                               check=True, capture_output=True)
                textes.append(open(out, encoding="utf-8").read())
            self.assertEqual(textes[0], textes[1])
            docs = sc.lire(os.path.join(t, "c1.jsonl"))
        self.assertEqual(len(docs), 768)
        self.assertEqual(len({d["id"] for d in docs}), 768)
        self.assertEqual({d["groupe"] for d in docs}, {"variante", "temoin"})
        for d in docs:
            n = d["nom"]
            self.assertTrue(0 <= n["start"] < n["end"] <= len(d["text"]))
            if "particule" in d:
                p = d["particule"]
                self.assertEqual(p["start"], n["start"])
                self.assertLess(p["end"], n["end"])
        # Le témoin de chaque famille existe, à effectif égal.
        for famille in gen.FAMILLES:
            a = sum(1 for d in docs if d["famille"] == famille and d["groupe"] == "variante")
            b = sum(1 for d in docs if d["famille"] == famille and d["groupe"] == "temoin")
            self.assertEqual(a, b, famille)


if __name__ == "__main__":
    unittest.main()
