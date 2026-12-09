#!/usr/bin/env python3
"""Tests du corpus « mot derriere un patronyme a particule » et de son
scoreur (P2-468) : `python3 -m unittest discover -s bench`. Donnees
synthetiques : identifiants calcules, noms inventes, lieux publics."""

import os
import re
import unittest

import generate_corpus as gc
import generate_corpus_mot_particule as mp
import score_mot_particule as sm

ICI = os.path.dirname(os.path.abspath(__file__))


def luhn_ok(chiffres):
    return gc.luhn_digit(chiffres[:-1]) == chiffres


class CorpusTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = mp.construit(480, 42)

    def test_deterministe_a_graine_egale(self):
        self.assertEqual(self.docs, mp.construit(480, 42))
        self.assertNotEqual(self.docs, mp.construit(480, 43))

    def test_moitie_patronymes_moitie_temoins(self):
        self.assertEqual(len(self.docs), 480)
        attendus = [d["attendu"] for d in self.docs]
        self.assertEqual(attendus.count("masque"), 240)
        self.assertEqual(attendus.count("temoin"), 240)
        for d in self.docs:
            self.assertEqual(d["attendu"] == "masque",
                             d["famille"] == "patronyme")

    def test_familles_et_positions_couvertes_et_equilibrees(self):
        self.assertEqual({d["famille"] for d in self.docs}, set(mp.FAMILLES))
        for f in mp.FAMILLES[1:]:
            docs = [d for d in self.docs if d["famille"] == f]
            self.assertEqual(len(docs), 40, f)
            positions = [d["position"] for d in docs]
            for p in mp.POSITIONS:
                self.assertGreaterEqual(positions.count(p), 13, (f, p))
        pat = [d["position"] for d in self.docs if d["famille"] == "patronyme"]
        for p in mp.POSITIONS:
            self.assertEqual(pat.count(p), 80, p)

    def test_offsets_exacts(self):
        for d in self.docs:
            t = d["text"]
            nom = d["entities"][0]
            prenom, *particule = t[nom["start"]:nom["end"]].split(" ")
            self.assertIn(prenom, mp.PRENOMS)
            self.assertIn(" ".join(particule), mp.PARTICULES)
            mot = t[slice(*d["mot"])]
            self.assertRegex(mot, r"^[A-ZÀ-Ý][A-Za-zÀ-ÿ-]*[a-zà-ÿ]$", t)
            sep = t[nom["end"]:d["mot"][0]]
            attendu = {"meme_ligne": [" "], "ligne_suivante": ["\n"],
                       "ponctuation": mp.PONCTUATIONS}[d["position"]]
            self.assertIn(sep, attendu, t)
            if d["famille"] == "patronyme":
                self.assertEqual(d["entities"][1]["start"], d["mot"][0])
                self.assertEqual(d["entities"][1]["end"], d["mot"][1])

    def test_mots_des_temoins_tires_de_leur_famille(self):
        listes = {"etiquette": mp.ETIQUETTES, "usage": mp.USAGE,
                  "calendrier": mp.CALENDRIER, "commune": mp.COMMUNES,
                  "etablissement": mp.ETABLISSEMENTS, "sigle": mp.SIGLES}
        for d in self.docs:
            if d["famille"] in listes:
                self.assertIn(d["text"][slice(*d["mot"])],
                              listes[d["famille"]])
                self.assertEqual(len(d["entities"]),
                                 2 if "donnee" in d and any(
                                     e["start"] == d["donnee"][0]
                                     for e in d["entities"]) else 1)

    def test_patronymes_inventes_hors_listes_de_temoins(self):
        temoins = set(mp.ETIQUETTES + mp.USAGE + mp.CALENDRIER + mp.COMMUNES
                      + mp.ETABLISSEMENTS + mp.SIGLES + gc.NOMS)
        for d in self.docs:
            if d["famille"] == "patronyme":
                self.assertNotIn(d["text"][slice(*d["mot"])], temoins)

    def test_donnees_calculees_a_cle_valide(self):
        vus = set()
        for d in self.docs:
            if d["famille"] != "etiquette":
                self.assertNotIn("donnee", d)
                continue
            t = d["text"]
            etiquette = t[slice(*d["mot"])]
            valeur = t[slice(*d["donnee"])]
            self.assertEqual(t[d["mot"][1]], " ")
            self.assertEqual(d["mot"][1] + 1, d["donnee"][0])
            vus.add(etiquette)
            if etiquette == "Nir":
                corps = valeur[:13]
                self.assertEqual(int(valeur[13:]), gc.nir_key(corps))
            elif etiquette in ("Rpps", "Finess", "Adeli", "Ipp"):
                self.assertTrue(valeur.isdigit() and luhn_ok(valeur), valeur)
            elif etiquette in ("Tél", "Téléphone"):
                self.assertRegex(valeur, r"^0[67]( \d\d){4}$")
            elif etiquette in ("Courriel", "Mail"):
                self.assertTrue(valeur.endswith("@exemple.invalid"))
            elif etiquette in ("Date", "Né", "Née"):
                self.assertRegex(valeur, r"^\d\d/\d\d/(19\d\d|200[0-4])$")
        self.assertGreaterEqual(len(vus), 10)


class ScoreTest(unittest.TestCase):
    def doc(self):
        # « Claire LE FORT Dupont a appelé. » : nom 0-14, mot 15-21.
        return {"id": 0, "text": "Claire LE FORT Dupont a appelé.",
                "entities": [{"type": "nom", "start": 0, "end": 14},
                             {"type": "nom", "start": 15, "end": 21}],
                "mot": [15, 21], "famille": "patronyme",
                "attendu": "masque", "position": "meme_ligne"}

    def temoin(self):
        # « Claire LE FORT Tél 06 12 34 56 78. » : mot 15-18, donnee 19-33.
        return {"id": 1, "text": "Claire LE FORT Tél 06 12 34 56 78.",
                "entities": [{"type": "nom", "start": 0, "end": 14},
                             {"type": "telephone", "start": 19, "end": 33}],
                "mot": [15, 18], "donnee": [19, 33], "famille": "etiquette",
                "attendu": "temoin", "position": "meme_ligne"}

    def test_mot_masque_des_un_caractere(self):
        r = sm.juge(self.doc(), {"entities": [{"start": 0, "end": 16}]})
        self.assertTrue(r["mot_masque"])
        self.assertFalse(r["nom_en_clair"])
        r = sm.juge(self.doc(), {"entities": [{"start": 0, "end": 15}]})
        self.assertFalse(r["mot_masque"])

    def test_etiquette_masquee_avec_sa_donnee(self):
        r = sm.juge(self.temoin(), {"entities": [{"start": 0, "end": 14},
                                                 {"start": 15, "end": 33}]})
        self.assertTrue(r["etiquette_et_donnee_masquees"])
        self.assertFalse(r["donnee_en_clair"])
        r = sm.juge(self.temoin(), {"entities": [{"start": 0, "end": 14}]})
        self.assertFalse(r["etiquette_et_donnee_masquees"])
        self.assertTrue(r["donnee_en_clair"])

    def test_faux_positifs_nouveaux_et_budget(self):
        corpus = [self.doc(), self.temoin()]
        apres = {0: {"entities": [{"start": 0, "end": 21}]},
                 1: {"entities": [{"start": 0, "end": 33}]}}
        avant = {0: {"entities": [{"start": 0, "end": 14}]},
                 1: {"entities": [{"start": 0, "end": 14},
                                  {"start": 19, "end": 33}]}}
        stats, refus = sm.compte(corpus, apres, avant)
        self.assertEqual(refus, 0)
        self.assertEqual(stats["patronyme"]["mot_masque"], 1)
        self.assertEqual(stats["etiquette"]["mot_masque_nouveau"], 1)
        sortie = "\n".join(sm.lignes(stats, refus, True))
        self.assertIn("DÉPASSÉ", sortie)
        stats, _ = sm.compte(corpus, apres, apres)
        self.assertEqual(stats["etiquette"]["mot_masque_nouveau"], 0)
        self.assertIn("tenu", "\n".join(sm.lignes(stats, 0, True)))

    def test_refus_comptes_a_part(self):
        stats, refus = sm.compte([self.doc()], {0: {"refuse": "x"}})
        self.assertEqual(refus, 1)
        self.assertEqual(stats["patronyme"]["documents"], 0)

    def test_sortie_sans_texte(self):
        corpus = mp.construit(48, 42)
        preds = {d["id"]: {"entities": d["entities"]} for d in corpus}
        stats, refus = sm.compte(corpus, preds, preds)
        sortie = "\n".join(sm.lignes(stats, refus, True))
        for d in corpus:
            self.assertNotIn(d["text"][slice(*d["mot"])], sortie.replace(
                "Ecluse.redact", ""))


class GardeTest(unittest.TestCase):
    def test_jeu_declare_dans_la_garde(self):
        with open(os.path.join(ICI, "garde_couverture.sh"),
                  encoding="utf-8") as f:
            garde = f.read()
        self.assertRegex(garde, re.compile(
            r"generate_corpus_mot_particule\.py --n 480 --seed 42.*\n.*"
            r"jeu flou mot_particule"))

    def test_etiquettes_de_generation_separees_de_la_commande(self):
        # Une étiquette collée à `$PY` casse la génération du jeu suivant
        # (vu pendant P2-468 : « communes balayage sans CEDEX » en échec).
        with open(os.path.join(ICI, "garde_couverture.sh"),
                  encoding="utf-8") as f:
            garde = f.read()
        self.assertEqual(re.findall(r'\bgen "[^"]*"\S', garde), [])


if __name__ == "__main__":
    unittest.main()
