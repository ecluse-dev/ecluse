import json
import re
import unittest

import mesure_surmasquage_929 as m
from mesure_surmasquage_temoins import mots_du_texte


class TestMesureSurmasquage929(unittest.TestCase):
    def test_reproductible_et_graine(self):
        self.assertEqual(m.temoins(42), m.temoins(42))
        self.assertNotEqual(m.temoins(42), m.temoins(7))

    def test_au_moins_20_temoins_par_famille_et_casse(self):
        compte = {}
        for t in m.temoins(42):
            c = (t["famille"], t["casse"])
            compte[c] = compte.get(c, 0) + 1
        familles = {c[0] for c in compte}
        self.assertEqual(len(familles), 10)
        for c, n in compte.items():
            self.assertGreaterEqual(n, 20, c)
        for f in familles:
            self.assertEqual(compte[(f, "minuscules")], compte[(f, "capitales")])

    def test_identifiants_uniques(self):
        corpus = m.temoins(42)
        self.assertEqual(len({t["id"] for t in corpus}), len(corpus))

    def test_positions_alignees_sur_des_mots_entiers(self):
        """Chaque mot visé (ou groupe de mots, « la clinique »), chaque type et
        chaque donnée inventée commence et finit sur des bornes de mots."""
        for t in m.temoins(42):
            mots = mots_du_texte(t["text"])
            debuts = {d for d, _ in mots}
            fins = {f for _, f in mots}
            for d, f in t["vises"] + t["perso"] + ([t["type"]] if t["type"] else []):
                self.assertIn(d, debuts, t["id"])
                self.assertIn(f, fins, t["id"])
            attendu = (t["text"].lower() if t["casse"] == "minuscules"
                       else t["text"].upper())
            self.assertEqual(t["text"], attendu)

    def test_aucune_donnee_personnelle_structuree(self):
        for t in m.temoins(42):
            x = t["text"]
            self.assertIsNone(re.search(r"\d", x), x)
            self.assertNotIn("@", x)

    def test_mots_hors_liste_absents_des_listes_du_detecteur(self):
        """Les familles « hors liste » ne contiennent aucun mot des listes
        fermées de etablissement_detector.dart (sinon la famille mentirait)."""
        from pathlib import Path
        src = (Path(m.__file__).resolve().parent.parent / "packages" /
               "ecluse_redact" / "lib" / "src" / "heuristics" /
               "etablissement_detector.dart").read_text(encoding="utf-8").lower()
        for fam in ("mots_usage_hors_liste", "sigles_hors_liste_voyelle"):
            for x, y in m.PAIRES[fam]:
                for mot in (x, y):
                    self.assertNotIn(f"'{mot}'", src, (fam, mot))
        for fam in ("mots_usage_liste", "sigles_liste"):
            for x, y in m.PAIRES[fam]:
                # dans une liste fermée, ou sans voyelle (règle structurelle)
                self.assertTrue(
                    any(f"'{w}'" in src or not re.search("[aeiouy]", w)
                        for w in (x, y)), (fam, x, y))

    def test_calcul_sur_empans_fabriques(self):
        corpus = [
            {"id": "a", "famille": "f", "casse": "minuscules", "pr": "x",
             "text": "le foyer entre ville et campagne.", "type": [3, 8],
             "vises": [[15, 20], [24, 32]], "perso": []},
            {"id": "b", "famille": "f", "casse": "minuscules", "pr": "x",
             "text": "le foyer entre mer et vin.", "type": [3, 8],
             "vises": [[15, 18], [22, 25]], "perso": []},
        ]
        spans = {
            "a": {"defaut": [["etablissement", 3, 32]]},
            "b": {"defaut": []},
        }
        avant = {
            "a": {"defaut": [["etablissement", 3, 20]]},
            "b": {"defaut": []},
        }
        agg, _, _ = m.calcule(corpus, spans, avant)
        a = agg[("f", "minuscules")]
        self.assertEqual(a["textes"], 2)
        self.assertEqual(a["textes_touches"], 1)
        # hors type : le, entre, ville, et, campagne | le, entre, mer, et, vin
        self.assertEqual(a["mots"], 10)
        self.assertEqual(a["mots_masques"], 4)  # entre, ville, et, campagne
        self.assertEqual(a["avant_masques"], 2)  # entre, ville
        self.assertEqual(a["nouveaux"], 2)  # et, campagne
        self.assertEqual(a["retires"], 0)
        self.assertEqual(a["vises"], 4)
        self.assertEqual(a["vises_masques"], 2)
        self.assertEqual(a["types_masques"], 1)
        self.assertEqual(a["types"], 2)


if __name__ == "__main__":
    unittest.main()
