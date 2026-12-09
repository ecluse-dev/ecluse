#!/usr/bin/env python3
"""Tests du corpus « sigle du soin + mot » et de son scoreur (P2-485) :
`python3 -m unittest discover -s bench`. Donnees synthetiques."""

import os
import re
import unittest

import generate_corpus_sigle_soin as ss
import score_sigle_soin as sc

ICI = os.path.dirname(os.path.abspath(__file__))
SOURCE_SIGLES = os.path.join(
    ICI, "..", "packages", "ecluse_redact", "lib", "src", "heuristics",
    "etablissement_keywords.dart")


class CorpusTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = ss.construit(480, 42)

    def test_deterministe_a_graine_egale(self):
        self.assertEqual(self.docs, ss.construit(480, 42))
        self.assertNotEqual(self.docs, ss.construit(480, 43))

    def test_moitie_a_masquer_moitie_temoins(self):
        attendus = [d["attendu"] for d in self.docs]
        self.assertEqual(attendus.count("masque"), 240)
        self.assertEqual(attendus.count("temoin"), 240)
        for d in self.docs:
            self.assertEqual(d["attendu"] == "masque",
                             d["famille"] in ss.FAMILLES_MASQUE)
            self.assertEqual(bool(d["entities"]), d["attendu"] == "masque")

    def test_familles_et_positions_equilibrees(self):
        self.assertEqual({d["famille"] for d in self.docs}, set(ss.FAMILLES))
        for f in ss.FAMILLES:
            docs = [d for d in self.docs if d["famille"] == f]
            self.assertEqual(len(docs), 60, f)
            for p in ss.POSITIONS:
                self.assertEqual(
                    [d["position"] for d in docs].count(p), 20, (f, p))

    def test_offsets_exacts_et_sigle_de_la_liste(self):
        for d in self.docs:
            t = d["text"]
            sigle = t[slice(*d["sigle"])]
            self.assertIn(sigle, ss.SIGLES)
            self.assertEqual(t[d["sigle"][1]], " ")
            self.assertEqual(d["sigle"][1] + 1, d["mot"][0])
            mot = t[slice(*d["mot"])]
            self.assertRegex(mot, r"^[A-ZÀ-Ý][A-Za-zÀ-ÿ-]*$", t)
            if d["entities"]:
                e = d["entities"][0]
                self.assertEqual(e["start"], d["sigle"][0])
                self.assertGreaterEqual(e["end"], d["mot"][1])

    def test_mots_tires_de_leur_famille(self):
        listes = {"jour": ss.JOURS, "mois": ss.MOIS,
                  "qualificatif": ss.QUALIFICATIFS,
                  "hors_liste": ss.HORS_LISTE, "commune": ss.COMMUNES,
                  "qualificatif_commune": ss.QUALIFICATIFS,
                  "commune_homonyme": [m for m, _ in ss.HOMONYMES]}
        for d in self.docs:
            if d["famille"] in listes:
                self.assertIn(d["text"][slice(*d["mot"])],
                              listes[d["famille"]])

    def test_temoin_homonyme_suivi_de_son_code_postal(self):
        for d in self.docs:
            if d["famille"] == "commune_homonyme":
                mot = d["text"][slice(*d["mot"])]
                cp = dict(ss.HOMONYMES)[mot]
                self.assertTrue(
                    d["text"][d["mot"][1]:].startswith(f" ({cp})"), d["id"])

    def test_temoins_sans_commune_ordinaire(self):
        # Les mots que P2-463 retire ne sont pas des communes ordinaires. Les
        # mois « Mars » et « Avril » sont l'exception voulue : homonymes de
        # communes, c'est ce qui fait de « CMP Mars » le temoin de la sonde.
        for d in self.docs:
            if d["attendu"] == "temoin":
                self.assertNotIn(d["text"][slice(*d["mot"])], ss.COMMUNES)

    def test_sigles_identiques_a_la_liste_dart(self):
        with open(SOURCE_SIGLES, encoding="utf-8") as f:
            source = f.read()
        liste = source.split("etablissementTypesDuSoin = [")[1].split("];")[0]
        dart = re.findall(r"'([A-Z]+)'", liste)
        self.assertEqual(sorted(dart), sorted(ss.SIGLES))

    def test_temoins_de_la_sonde_presents(self):
        # « CMP Mars », « CMP Lundi » : les mots de la sonde de #828.
        mots = {d["text"][slice(*d["mot"])] for d in self.docs}
        self.assertTrue({"Mars", "Lundi", "Adultes", "Alzheimer"} <= mots)
        sigles = {d["text"][slice(*d["sigle"])] for d in self.docs}
        self.assertTrue({"CMP", "SAVS", "SSR"} <= sigles)


class ScoreTest(unittest.TestCase):
    def doc(self, famille, attendu):
        # « au CMP Lundi. » : sigle 3-6, mot 7-12.
        return {"id": 0, "text": "au CMP Lundi.", "entities": [],
                "sigle": [3, 6], "mot": [7, 12], "famille": famille,
                "attendu": attendu, "position": "apres_article"}

    def test_moins_masque_compte_pour_la_garde(self):
        corpus = [self.doc("jour", "temoin")]
        avant = {0: {"id": 0, "entities": [{"start": 3, "end": 12}]}}
        apres = {0: {"id": 0, "entities": []}}
        stats, refus = sc.compte(corpus, apres, avant)
        self.assertEqual(stats["jour"]["moins_masque"], 1)
        self.assertEqual(stats["jour"]["plus_masque"], 0)
        self.assertEqual(stats["jour"]["mot_masque"], 0)
        self.assertEqual(refus, 0)

    def test_plus_masque_et_budget(self):
        corpus = [self.doc("mois", "temoin")]
        avant = {0: {"id": 0, "entities": []}}
        apres = {0: {"id": 0, "entities": [{"start": 7, "end": 8}]}}
        stats, _ = sc.compte(corpus, apres, avant)
        self.assertEqual(stats["mois"]["plus_masque"], 1)
        sortie = "\n".join(sc.lignes(stats, 0, True, {"mois": "temoin"}))
        self.assertIn("DÉPASSÉ", sortie)

    def test_sigle_seul_masque_ne_compte_pas_pour_le_mot(self):
        corpus = [self.doc("commune", "masque")]
        apres = {0: {"id": 0, "entities": [{"start": 3, "end": 6}]}}
        stats, _ = sc.compte(corpus, apres)
        self.assertEqual(stats["commune"]["mot_masque"], 0)

    def test_refus_comptes_a_part(self):
        corpus = [self.doc("jour", "temoin")]
        stats, refus = sc.compte(corpus, {0: {"id": 0, "refuse": True}})
        self.assertEqual(refus, 1)
        self.assertEqual(len(stats), 0)

    def test_sortie_sans_texte(self):
        corpus = [self.doc("jour", "temoin")]
        stats, refus = sc.compte(corpus, {0: {"id": 0, "entities": []}})
        sortie = "\n".join(sc.lignes(stats, refus, False, {"jour": "temoin"}))
        self.assertNotIn("Lundi", sortie)
        self.assertNotIn("CMP", sortie)


class GardeTest(unittest.TestCase):
    def lit_garde(self):
        with open(os.path.join(ICI, "garde_couverture.sh"),
                  encoding="utf-8") as f:
            return f.read()

    def test_jeu_declare_dans_la_garde(self):
        self.assertRegex(self.lit_garde(), re.compile(
            r"generate_corpus_sigle_soin\.py --n 480 --seed 42.*\n.*"
            r"jeu flou sigle_soin"))

    def test_etiquettes_de_generation_separees_de_la_commande(self):
        self.assertEqual(re.findall(r'\bgen "[^"]*"\S', self.lit_garde()), [])


if __name__ == "__main__":
    unittest.main()
