import json
import os
import tempfile
import unittest

import mesure_textes_longs as m

# SHA-256 des textes et offsets du corpus par défaut (n = 60, graine 42) tel
# que produit par P2-514, avant `--difficile`.
EMPREINTE_P2_514 = (
    "c1334d9b1a486cf62e2b9ee37cc5ae87f5dd9c85376f3ddf48a5abc93623dcf5")


class TestMesureTextesLongs(unittest.TestCase):
    def corpus(self, seed=42, n=60):
        with tempfile.TemporaryDirectory() as d:
            chemin = os.path.join(d, "c.jsonl")
            m.generate(n, seed, chemin)
            return m.lire(chemin)

    def test_reproductible_et_taille(self):
        a, b = self.corpus(), self.corpus()
        self.assertEqual(a, b)
        self.assertGreaterEqual(len(a), 50)
        self.assertNotEqual(a, self.corpus(seed=7))

    def test_trois_paragraphes_et_offsets(self):
        for d in self.corpus():
            self.assertGreaterEqual(len(d["text"].split("\n\n")), 3)
            for e in d["entities"]:
                self.assertLess(e["start"], e["end"])
                self.assertNotIn("\n", d["text"][e["start"]:e["end"]])
                self.assertIn(e["type"], {"nom", "date_naissance", "adresse",
                                          "telephone", "email", "nir", "iban",
                                          "etablissement"})

    def test_score_vide_et_parfait(self):
        c = self.corpus(n=5)
        total, clair, _ = m.score(c, [{"id": d["id"], "entities": []} for d in c])
        self.assertEqual(total, clair)
        parfait = [{"id": d["id"], "entities": d["entities"]} for d in c]
        _, clair, ids = m.score(c, parfait)
        self.assertEqual(sum(clair.values()), 0)
        self.assertFalse(any(ids.values()))

    def test_fuite_partielle_comptee_au_caractere(self):
        doc = {"id": 1, "text": "x" * 20,
               "entities": [{"type": "nom", "start": 2, "end": 12}]}
        pred = [{"id": 1, "entities": [{"type": "nom", "start": 2, "end": 8}]}]
        total, clair, ids = m.score([doc], pred)
        self.assertEqual((total["nom"], clair["nom"]), (10, 4))
        self.assertEqual(ids["nom"], {1})

    def corpus_difficile(self, seed=42, n=60):
        with tempfile.TemporaryDirectory() as d:
            chemin = os.path.join(d, "c.jsonl")
            m.generate(n, seed, chemin, difficile=True)
            return m.lire(chemin)

    def test_mode_par_defaut_inchange_hors_contexte(self):
        # Mêmes textes et mêmes offsets qu'avant `--difficile` (P2-527) :
        # empreinte calculée sur la version de P2-514.
        import hashlib
        h = hashlib.sha256()
        for d in self.corpus(n=60):
            h.update(d["text"].encode())
            for e in d["entities"]:
                h.update(f"{e['type']}{e['start']}{e['end']}".encode())
        self.assertEqual(h.hexdigest(), EMPREINTE_P2_514)

    def test_difficile_au_moins_25_pour_cent_de_noms_libres(self):
        for seed in (42, 7, 1234):
            noms = [g for d in self.corpus_difficile(seed)
                    for g in d["entities"] if g["type"] == "nom"]
            libres = [g for g in noms if g["contexte"] == "libre"]
            self.assertGreaterEqual(len(libres) / len(noms), 0.25)

    def test_difficile_reproductible_et_distinct(self):
        self.assertEqual(self.corpus_difficile(), self.corpus_difficile())
        self.assertNotEqual(self.corpus_difficile(), self.corpus())

    def test_difficile_sans_civilite_ni_etat_civil(self):
        for d in self.corpus_difficile():
            for mot in ("Mme", "Madame", "Monsieur", "née le", "né le",
                        "demeurant", "contact familial"):
                self.assertNotIn(mot, d["text"])

    def test_lettres_sans_separateur(self):
        doc = {"id": 1, "text": "ZORGLUB, Quenelle",
               "entities": [{"type": "nom", "start": 0, "end": 17}]}
        pred = [{"id": 1, "entities": [{"type": "nom", "start": 0, "end": 7},
                                       {"type": "nom", "start": 9,
                                        "end": 17}]}]
        total, clair, _ = m.score([doc], pred)
        self.assertEqual((total["nom"], clair["nom"]), (17, 2))
        lt, lc = m.score_lettres([doc], pred)
        self.assertEqual((lt["nom"], lc["nom"]), (15, 0))


if __name__ == "__main__":
    unittest.main()
