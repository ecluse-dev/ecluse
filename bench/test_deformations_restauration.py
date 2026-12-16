"""Tests du banc de déformations de jetons (P2-635). Sans Dart, sans réseau :
le générateur et le classement sont testés sur des documents masqués
fabriqués à la main (valeurs synthétiques)."""

import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))

import generate_deformations_restauration as g  # noqa: E402
import score_deformations_restauration as s  # noqa: E402


def _doc(id_, table, *segments):
    return {"id": id_, "segments": list(segments), "table": table}


DOC_A = _doc(
    "a", {"[NOM_1]": "Valmont", "[NOM_1.2]": "VALMONT",
          "[TELEPHONE_1]": "06 00 00 00 00"},
    {"texte": "M. "}, {"jeton": "[NOM_1]"}, {"texte": " appelle le "},
    {"jeton": "[TELEPHONE_1]"}, {"texte": ". "}, {"jeton": "[NOM_1.2]"},
    {"texte": " sort."})
DOC_B = _doc("b", {"[NOM_1]": "Herbelin"},
             {"texte": "Mme "}, {"jeton": "[NOM_1]"}, {"texte": " arrive."})
SANS_JETON = _doc("c", {}, {"texte": "Rien à masquer."})


class GenerateurTest(unittest.TestCase):
    def test_au_moins_dix_familles(self):
        self.assertGreaterEqual(len(g.FAMILLES), 10)

    def test_deterministe_pour_une_graine(self):
        self.assertEqual(g.genere_cas([DOC_A, DOC_B], 42),
                         g.genere_cas([DOC_A, DOC_B], 42))

    def test_document_sans_jeton_ignore(self):
        cas = g.genere_cas([SANS_JETON, DOC_B], 42)
        self.assertTrue(all(c["id"].startswith("b:") for c in cas))

    def test_recopie_attendu_est_le_texte_restaure(self):
        cas = {c["famille"]: c for c in g.genere_cas([DOC_A, DOC_B], 42)
               if c["id"].startswith("a:")}
        r = cas["recopie"]
        self.assertEqual(r["attendu"],
                         "M. Valmont appelle le 06 00 00 00 00. VALMONT sort.")
        self.assertIn(r["forme"], r["reponse"])

    def test_un_seul_jeton_deforme(self):
        for c in g.genere_cas([DOC_A, DOC_B], 42):
            if c["famille"] in ("recopie", "deplace", "duplique", "colle",
                                "autre_dossier"):
                continue
            restes = [j for j in DOC_A["table"] if j in c["reponse"]]
            if c["id"].startswith("a:"):
                self.assertGreaterEqual(len(restes), 2, c["id"])

    def test_sans_attendu_pour_invente_et_autre_dossier(self):
        cas = {c["id"]: c for c in g.genere_cas([DOC_A, DOC_B], 42)}
        self.assertIsNone(cas["a:invente"]["attendu"])
        self.assertIsNone(cas["b:autre_dossier"]["attendu"])
        self.assertNotIn(cas["a:invente"]["forme"], DOC_A["table"])

    def test_variante_point_perdu_vise_une_variante(self):
        cas = {c["id"]: c for c in g.genere_cas([DOC_A, DOC_B], 42)}
        self.assertIn(cas["a:variante_point_perdu"]["forme"],
                      ("[NOM_12]", "[NOM_1,2]"))
        self.assertNotIn("b:variante_point_perdu", cas)

    def test_colle_retire_les_blancs_voisins(self):
        d = g.f_colle("[NOM_1]", "Herbelin", {}, None)
        rep, att = g.construit(DOC_B["segments"], DOC_B["table"], 1, d)
        self.assertEqual((rep, att), ("Mme[NOM_1]arrive.", "MmeHerbelinarrive."))

    def test_entree_ne_contient_pas_de_valeur_dans_la_forme(self):
        for c in g.genere_cas([DOC_A, DOC_B], 42):
            for valeur in list(DOC_A["table"].values()) + ["Herbelin"]:
                self.assertNotIn(valeur, c["forme"])


def _res(famille, attendu, texte, rapport=(), forme="[NOM_1]"):
    return {"id": "x:" + famille, "famille": famille, "forme": forme,
            "attendu": attendu, "restore": texte,
            "restore_avec_rapport": texte, "rapport": list(rapport)}


class ClassementTest(unittest.TestCase):
    def test_exacte(self):
        self.assertEqual(s.classe(_res("recopie", "A", "A")), "exacte")

    def test_signalee_juste_et_signalee(self):
        rap = [{"type": "NOM", "numero": "1.3", "par_repli": True}]
        self.assertEqual(s.classe(_res("v", "A", "A", rap)), "signalee_juste")
        self.assertEqual(s.classe(_res("v", "A", "B", rap)), "signalee")
        self.assertEqual(s.classe(_res("v", None, "B", rap)), "signalee")

    def test_fausse_laissee(self):
        c = _res("separateur", "A", "x [NOM-1]", forme="[NOM-1]")
        self.assertEqual(s.classe(c), "fausse_laissee")

    def test_sans_attendu_ni_signal_est_fausse(self):
        self.assertEqual(s.classe(_res("autre_dossier", None, "Valmont")),
                         "fausse_valeur")
        self.assertEqual(s.classe(_res("invente", None, "x [NOM_8]",
                                       forme="[NOM_8]")), "fausse_laissee")

    def test_rendu_sans_valeur_et_incoherence_comptee(self):
        c = _res("autre_dossier", None, "Valmont")
        c2 = dict(_res("recopie", "A", "A"), restore="B")
        rendu = s.rendu(*s.agrege([c, c2]))
        self.assertNotIn("Valmont", rendu)
        self.assertIn("Incohérences restore / restoreAvecRapport : 1", rendu)
        self.assertIn("Restaurations fausses silencieuses : 1", rendu)
        self.assertIn("forme [T_n] : 1", rendu)


if __name__ == "__main__":
    unittest.main()
