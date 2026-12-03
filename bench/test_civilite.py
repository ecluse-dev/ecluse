#!/usr/bin/env python3
"""Tests du corpus de civilite et du banc du suffixe (P2-353) :
`python3 -m unittest discover -s bench`. Donnees synthetiques."""

import contextlib
import io
import json
import os
import sys
import tempfile
import unittest

import banc_civilite as bc
import generate_corpus_civilite as gc


class CorpusTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = gc.construit(42)

    def test_reproductible_a_graine_egale(self):
        self.assertEqual(self.docs, gc.construit(42))
        self.assertNotEqual(self.docs, gc.construit(43))

    def test_effectifs_de_la_spec(self):
        kinds = [d["kind"] for d in self.docs]
        self.assertEqual((kinds.count("variantes"), kinds.count("couple"),
                          kinds.count("temoin")), (400, 100, 100))

    def test_offsets_et_formes_exacts(self):
        for d in self.docs:
            for m in d["mentions"]:
                self.assertEqual(d["text"][m["start"]:m["end"]], m["forme"])
                self.assertNotRegex(m["forme"], r"^Dr ")

    def test_variantes_ont_au_moins_deux_ecritures_et_temoin_une(self):
        for d in self.docs:
            formes = {m["forme"] for m in d["mentions"]}
            n = len(d["mentions"])
            if d["kind"] == "variantes":
                self.assertTrue(2 <= n <= 4)
                self.assertGreaterEqual(len(formes), 2, d["text"])
            if d["kind"] == "temoin":
                self.assertEqual(len(formes), 1, d["text"])

    def test_couple_deux_personnes_meme_patronyme(self):
        for d in self.docs:
            if d["kind"] == "couple":
                noms = {m["forme"].split()[-1] for m in d["mentions"]}
                self.assertEqual(len(noms), 1)
                self.assertEqual({m["personne"] for m in d["mentions"]}, {0, 1})

    def test_titre_professionnel_hors_mention(self):
        avec = [d for d in self.docs if "Dr " in d["text"]]
        self.assertTrue(avec)
        for d in avec:
            for m in d["mentions"]:
                self.assertNotIn("Dr", m["forme"].split())


class PrototypeTest(unittest.TestCase):
    DOC = {"id": 0, "kind": "variantes",
           "text": "Mme Sophie Verdier a appelé. Sophie Verdier rappellera.",
           "mentions": [
               {"personne": 0, "start": 0, "end": 18,
                "forme": "Mme Sophie Verdier"},
               {"personne": 0, "start": 30, "end": 44,
                "forme": "Sophie Verdier"}]}

    def test_masque_suffixe_selon_l_ecriture(self):
        self.assertEqual(bc.masque(self.DOC, "A")[2], ["[NOM_1]", "[NOM_1b]"])
        self.assertEqual(bc.masque(self.DOC, "B")[2], ["[NOM_1]", "[NOM_1_b]"])
        self.assertEqual(bc.masque(self.DOC, "C")[2], ["[NOM_1]", "[NOM_1~b]"])

    def test_la_reference_est_la_forme_la_plus_complete(self):
        _, carte, _ = bc.masque(self.DOC, "A")
        self.assertEqual(carte[1][0], "Mme Sophie Verdier")
        self.assertEqual(carte[1][1], "Sophie Verdier")

    def test_copie_restaure_a_l_identique(self):
        for e in bc.ECRITURES:
            issues = bc.juge_doc(self.DOC, e, bc.t_copie)
            self.assertEqual(dict(issues), {"exacte": 2})

    def test_suffixe_perdu_replie_sur_la_base(self):
        issues = bc.juge_doc(self.DOC, "A", bc.t_sans_suffixe)
        self.assertEqual(dict(issues), {"exacte": 1, "repli": 1})

    def test_suffixe_inconnu_jamais_restaure_en_silence(self):
        texte, carte, _ = bc.masque(self.DOC, "A")
        res = bc.restaure(texte.replace("[NOM_1b]", "[NOM_1z]"), carte, "A")
        self.assertEqual(res[1], (1, None, None, False))

    def test_permutation_est_une_fausse_silencieuse(self):
        # La reference reçoit le suffixe : fausse silencieuse. L'autre mention
        # reçoit la base : indiscernable d'un suffixe perdu, comptée en repli.
        issues = bc.juge_doc(self.DOC, "A", bc.t_permutation)
        self.assertEqual(dict(issues), {"fausse_silencieuse": 1, "repli": 1})

    def test_deux_personnes_ne_fusionnent_pas(self):
        couple = next(d for d in gc.construit(42) if d["kind"] == "couple")
        for e in bc.ECRITURES:
            for _, t in bc.TRANSFORMATIONS[:7]:
                self.assertEqual(
                    bc.juge_doc(couple, e, t)["fausse_silencieuse"], 0)

    def test_aujourdhui_compte_les_mentions_non_identiques(self):
        self.assertEqual(bc.aujourdhui(self.DOC), 1)

    def test_suffixe_colle_ne_mange_pas_le_mot_suivant(self):
        # Crochets supprimes : « NOM_1 a appelé » ne lit pas « a » comme suffixe.
        texte, carte, _ = bc.masque(self.DOC, "A")
        res = bc.restaure("NOM_1 a appelé", carte, "A")
        self.assertEqual(res, [(1, 0, "Mme Sophie Verdier", True)])

    def test_aucune_valeur_dans_la_sortie(self):
        with tempfile.TemporaryDirectory() as t:
            c = os.path.join(t, "c.jsonl")
            with open(c, "w", encoding="utf-8") as f:
                f.write(json.dumps(self.DOC) + "\n")
            sortie, vieux = io.StringIO(), sys.argv
            sys.argv = ["x", "--corpus", c]
            try:
                with contextlib.redirect_stdout(sortie):
                    bc.main()
            finally:
                sys.argv = vieux
        self.assertNotRegex(sortie.getvalue(), r"Verdier|Sophie|rappellera")
        self.assertRegex(sortie.getvalue(), r"^civilité : 1 dossiers")


if __name__ == "__main__":
    unittest.main()
