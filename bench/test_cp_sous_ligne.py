#!/usr/bin/env python3
"""Tests du corpus et du scoreur « code postal sous une ligne » (P2-382) :
`python3 -m unittest discover -s bench`. Données synthétiques."""

import re
import unittest

import generate_corpus_cp_sous_ligne as g
import score_cp_sous_ligne as sc


class CorpusTest(unittest.TestCase):
    def test_reproductible_a_graine_egale(self):
        self.assertEqual(g.construit(42, 3), g.construit(42, 3))
        self.assertNotEqual(g.construit(42, 3), g.construit(43, 3))

    def test_effectifs_par_groupe(self):
        docs = g.construit(42, 2)
        n_formes = len(g.formes())
        self.assertEqual(n_formes, 128)
        self.assertEqual(sum(d["groupe"] == "cp_sous_ligne" for d in docs),
                         n_formes * 2)
        self.assertEqual(sum(d["groupe"] == "temoin_nombre" for d in docs),
                         64 * 2)
        self.assertEqual([d["id"] for d in docs], list(range(len(docs))))

    def test_offsets_exacts(self):
        for d in g.construit(42, 3):
            t = d["text"]
            cp = t[d["cp"]["start"]:d["cp"]["end"]]
            self.assertRegex(cp, r"^\d{5}$", t)
            # Le code postal est seul sur sa ligne.
            ligne = t.split("\n")
            self.assertIn(cp, ligne, t)
            if "commune" in d:
                c = t[d["commune"]["start"]:d["commune"]["end"]]
                self.assertEqual(t[d["cp"]["end"]:d["commune"]["start"]],
                                 "\n", t)
                self.assertIn(c, ligne, t)
            if "avant" in d:
                a = t[d["avant"]["start"]:d["avant"]["end"]]
                self.assertTrue(a and a == a.strip(), t)
                self.assertNotIn("\n", a)

    def test_ligne_vide_conforme_a_son_axe(self):
        for d in g.construit(42, 3):
            avant_cp = d["text"][:d["cp"]["start"]]
            self.assertTrue(avant_cp.endswith("\n\n" if d["vide"] == "oui"
                                              else "\n"), d["text"])
            if d["vide"] == "non":
                self.assertFalse(avant_cp.endswith("\n\n"), d["text"])

    def test_forme_et_suite_conformes(self):
        for d in g.construit(42, 3):
            apres = d["text"][d["cp"]["end"]:]
            if d["groupe"] == "cp_sous_ligne" and d["forme"] == "cp_seul":
                self.assertNotIn("commune", d)
                if d["suite"] == "rien":
                    self.assertEqual(apres, "")
                else:
                    self.assertTrue(apres.startswith("\n"), d["text"])
            if d["suite"] == "ligne" and d["groupe"] == "cp_sous_ligne":
                self.assertGreater(len(apres.split("\n")), 1)

    def test_temoin_sans_adresse_annotee(self):
        for d in g.construit(42, 3):
            if d["groupe"] == "temoin_nombre":
                self.assertEqual(d["entities"], [])
                self.assertNotIn("commune", d)
            else:
                self.assertEqual(len(d["entities"]), 1)
                self.assertEqual(d["entities"][0]["type"], "adresse")

    def test_axes_equilibres(self):
        docs = [d for d in g.construit(42, 4) if d["groupe"] == "cp_sous_ligne"]
        for axe, valeurs in {"famille": g.FAMILLES, "vide": g.VIDES,
                             "forme": g.FORMES, "casse": g.CASSES,
                             "suite": g.SUITES}.items():
            for v in valeurs:
                self.assertEqual(sum(d[axe] == v for d in docs),
                                 len(docs) // len(valeurs), (axe, v))

    def test_capitales_pour_nom_et_commune(self):
        for d in g.construit(42, 3):
            if d["casse"] != "capitales":
                continue
            if "commune" in d:
                c = d["text"][d["commune"]["start"]:d["commune"]["end"]]
                self.assertEqual(c, c.upper())
            if "avant" in d:
                a = d["text"][d["avant"]["start"]:d["avant"]["end"]]
                self.assertEqual(a, a.upper())

    def test_aucune_donnee_reelle_connue(self):
        # Les noms viennent de generate_corpus.py ; aucun courriel, aucun
        # numéro de téléphone ni identifiant dans ce corpus.
        for d in g.construit(42, 3):
            self.assertNotRegex(d["text"], r"@|\d{10}")
            self.assertFalse(re.search(r"\d{13}", d["text"]))


class ScoreurTest(unittest.TestCase):
    def doc(self, **kw):
        base = {"id": 0, "groupe": "cp_sous_ligne", "famille": "nom",
                "vide": "non", "forme": "cp_commune", "casse": "mixte",
                "suite": "rien", "cp": {"start": 5, "end": 10},
                "commune": {"start": 11, "end": 14},
                "avant": {"type": "nom", "start": 0, "end": 4}}
        base.update(kw)
        return base

    def sortie(self, *plages, refuse=False):
        s = {"id": 0, "entities": [{"type": "nom", "start": a, "end": b}
                                   for a, b in plages]}
        if refuse:
            s["refuse"] = True
        return s

    def test_tout_en_clair(self):
        r = sc.mesure(self.doc(), self.sortie())
        self.assertEqual((r["cp_clair"], r["commune_clair"],
                          r["cp_et_commune_clair"], r["avant_clair"]),
                         (1, 1, 1, 1))

    def test_un_chiffre_non_couvert_suffit(self):
        r = sc.mesure(self.doc(), self.sortie((5, 9), (11, 14), (0, 4)))
        self.assertEqual((r["cp_clair"], r["commune_clair"],
                          r["cp_et_commune_clair"], r["avant_clair"]),
                         (1, 0, 0, 0))

    def test_tout_masque(self):
        r = sc.mesure(self.doc(), self.sortie((0, 14)))
        self.assertEqual((r["cp_clair"], r["commune_clair"],
                          r["avant_clair"]), (0, 0, 0))

    def test_cp_seul_sans_commune(self):
        d = self.doc(forme="cp_seul")
        del d["commune"]
        r = sc.mesure(d, self.sortie())
        self.assertEqual((r["cp_clair"], r["avec_commune"]), (1, 0))

    def test_temoin_nombre_masque_a_tort(self):
        d = self.doc(groupe="temoin_nombre")
        del d["commune"]
        self.assertEqual(sc.mesure(d, self.sortie((5, 10)))["nombre_masque"], 1)
        self.assertEqual(sc.mesure(d, self.sortie())["nombre_masque"], 0)

    def test_refus_compte_a_part(self):
        lignes = sc.synthese([self.doc()], [self.sortie(refuse=True)])
        total = lignes[("cp_sous_ligne", "TOTAL", "")]
        self.assertEqual((total["docs"], total["refus"], total["cp_clair"]),
                         (1, 1, 0))

    def test_sorties_incompletes_refusees(self):
        with self.assertRaises(ValueError):
            sc.synthese([self.doc()], [])


if __name__ == "__main__":
    unittest.main()
