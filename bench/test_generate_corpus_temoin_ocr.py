"""Tests de `generate_corpus_temoin_ocr.py` et `analyse_temoin_ocr.py` (P2-326)."""

import unittest

import generate_corpus_temoin_ocr as g
from analyse_temoin_ocr import resume_condition, type_avertissement

PLANNING = ("Planning Des Salles.\n"
            "Lundi : chambre 54 réservée de 12 h 15 à 12 h 30 pour la sécurité incendie.\n"
            "Jeudi : page 8/11 réservée de 9 h 45 à 15 h 15 pour le tri des déchets.")
COMPTE = ("Compte Rendu Du 21 Février.\nPrésents : la cadre de santé.\n"
          "Ordre du jour : le circuit du médicament avec CPOM.\nFin.")


def doc(texte, i=0):
    return {"id": i, "text": texte, "entities": [], "famille": "x"}


class ConditionsTest(unittest.TestCase):
    def test_ocr_zero_seulement_dans_mots_a_chiffre_ou_capitale(self):
        t = g.ocr_zero("Ordre 10 h cordon CPOM 20", None)
        self.assertEqual(t, "0rdre 1O h cordon CP0M 2O")  # « cordon » : ni chiffre ni capitale

    def test_ocr_un_est_reversible_en_sens_inverse_et_seede(self):
        a = g.ocr_un("Lundi 21 Il Palais", __import__("random").Random(1))
        b = g.ocr_un("Lundi 21 Il Palais", __import__("random").Random(1))
        self.assertEqual(a, b)
        self.assertTrue(a.startswith("Lundi 2"))   # le « 1 » est devenu l ou I
        self.assertIn(a.split()[1][1], "lI")
        self.assertEqual(a.split()[2], "11")       # « Il » : I et l lus 1
        self.assertEqual(a.split()[3], "Pa1ais")

    def test_ligne_vide_une_seule_et_entre_deux_lignes(self):
        import random
        t = g.ligne_vide(COMPTE, random.Random(3))
        lignes = t.split("\n")
        self.assertEqual(len(lignes), len(COMPTE.split("\n")) + 1)
        self.assertEqual(lignes.count(""), 1)
        i = lignes.index("")
        self.assertTrue(0 < i < len(lignes) - 1)
        self.assertEqual("\n".join(l for l in lignes if l != ""), COMPTE)

    def test_coupure_60_ne_depasse_pas_et_garde_les_mots(self):
        longue = "Présents : " + " ".join(["gestionnaire"] * 10)
        t = g.coupure_60(longue, None)
        self.assertTrue(all(len(l) <= 60 for l in t.split("\n")))
        self.assertEqual(" ".join(t.split()), longue)
        self.assertEqual(g.coupure_60("court", None), "court")

    def test_tableau_sans_barres_planning_seulement(self):
        t = g.tableau_sans_barres(PLANNING, None)
        self.assertNotIn("|", t)
        self.assertNotIn("---", t)
        self.assertIn("Jour   Lieu   Début   Fin   Objet", t)
        self.assertIn("Lundi   chambre 54   12 h 15   12 h 30   la sécurité incendie.", t)
        self.assertIn("Jeudi   page 8/11   9 h 45   15 h 15   le tri des déchets.", t)
        self.assertEqual(g.tableau_sans_barres(COMPTE, None), COMPTE)

    def test_sans_accents(self):
        self.assertEqual(g.sans_accents("Médicalisé, façade, cœur, À Noël", None),
                         "Medicalise, facade, coeur, A Noel")

    def test_abime_modifie_et_determinisme(self):
        docs = [doc(PLANNING, 0), doc(COMPTE, 1)]
        a = g.abime(docs, "tableau_sans_barres", 42)
        self.assertEqual([d["modifie"] for d in a], [True, False])
        self.assertEqual(a, g.abime(docs, "tableau_sans_barres", 42))
        self.assertEqual(g.abime(docs, "ocr_un", 42), g.abime(docs, "ocr_un", 42))
        self.assertTrue(all(d["entities"] == [] for d in a))

    def test_six_conditions(self):
        self.assertEqual(set(g.CONDITIONS), set(g.TRANSFORMATIONS))
        self.assertEqual(len(g.CONDITIONS), 6)


class CumulTest(unittest.TestCase):
    def test_ordre_canonique_independant_de_l_ordre_demande(self):
        # tableau d'abord (la regex de créneau veut les accents), puis les
        # caractères, puis la mise en page.
        self.assertEqual(g.ordonne(("coupure_60", "sans_accents", "ocr_un")),
                         ("ocr_un", "sans_accents", "coupure_60"))
        self.assertEqual(g.ordonne(("sans_accents", "tableau_sans_barres")),
                         ("tableau_sans_barres", "sans_accents"))

    def test_combinaisons_15_paires_et_3_triplets(self):
        paires = [c for c in g.COMBINAISONS if c.count("+") == 1]
        triplets = [c for c in g.COMBINAISONS if c.count("+") == 2]
        self.assertEqual((len(paires), len(triplets)), (15, 3))
        self.assertIn("ocr_un+sans_accents+coupure_60", triplets)
        self.assertEqual(len(set(g.COMBINAISONS)), 18)

    def test_cumul_applique_les_deux_conditions(self):
        docs = [doc(PLANNING, 0)]
        d = g.abime_cumul(docs, ("tableau_sans_barres", "sans_accents"), 42)[0]
        self.assertNotIn("|", d["text"])
        self.assertNotIn("é", d["text"])
        self.assertIn("Jour   Lieu   Debut   Fin   Objet", d["text"])
        self.assertTrue(d["modifie"])
        self.assertEqual(d["source"], "temoin_ocr_tableau_sans_barres+sans_accents")

    def test_cumul_determinisme_et_entites_vides(self):
        docs = [doc(PLANNING, 0), doc(COMPTE, 1)]
        c = ("ocr_un", "sans_accents", "coupure_60")
        a = g.abime_cumul(docs, c, 42)
        self.assertEqual(a, g.abime_cumul(docs, tuple(reversed(c)), 42))
        self.assertTrue(all(d["entities"] == [] for d in a))

    def test_cumul_refuse_condition_inconnue_ou_doublon(self):
        with self.assertRaises(ValueError):
            g.abime_cumul([doc(COMPTE)], ("ocr_un", "inconnue"), 42)
        with self.assertRaises(ValueError):
            g.abime_cumul([doc(COMPTE)], ("ocr_un", "ocr_un"), 42)

    def test_cumul_ne_change_pas_les_conditions_seules(self):
        docs = [doc(PLANNING, 0), doc(COMPTE, 1)]
        for c in g.CONDITIONS:
            self.assertEqual(g.abime(docs, c, 42), g.abime(docs, c, 42))
        self.assertEqual(g.abime_cumul(docs, ("sans_accents",), 42)[0]["text"],
                         g.abime(docs, "sans_accents", 42)[0]["text"])


class AnalyseTest(unittest.TestCase):
    def test_type_avertissement_regroupe_les_nombres(self):
        self.assertEqual(type_avertissement("ligne 3 : tableau"), type_avertissement("ligne 12 : tableau"))

    def test_resume(self):
        docs = [dict(doc("Foyer D'accueil Medicalise", 0), modifie=True),
                dict(doc("Rien", 1), modifie=False),
                dict(doc("Autre", 2), modifie=True)]
        sorties = [{"id": 0, "entities": [{"type": "etablissement", "start": 0, "end": 5}], "warnings": []},
                   {"id": 1, "entities": [], "warnings": ["texte sans majuscule"]},
                   {"id": 2, "refus": "TableauAmbiguException", "motif": "colonnes"}]
        r = resume_condition(docs, sorties)
        self.assertEqual((r["documents"], r["modifies"], r["docs_masques"]), (3, 2, 1))
        self.assertEqual(r["masques_par_type"], {"etablissement": 1})
        self.assertEqual(r["docs_avertis"], 1)
        self.assertEqual(r["refus"], {"TableauAmbiguException : colonnes": 1})
        self.assertEqual(r["exemples"][0][3], "Foyer")

    def test_sorties_incompletes_refusees(self):
        with self.assertRaises(ValueError):
            resume_condition([dict(doc("a", 0), modifie=False)], [])


if __name__ == "__main__":
    unittest.main()
