"""Tests de l'analyse P2-395 (FINESS groupé en partie en clair après une date).
Données synthétiques ; aucun texte réel."""

import unittest

from analyse_finess_apres_date import explique


def doc(texte, debut, fin, contexte="nu", fmt="g333"):
    return {"id": 1, "text": texte, "type_id": "finess", "format": fmt,
            "separateur": "espace", "contexte": contexte,
            "entities": [{"type": "finess", "start": debut, "end": fin}]}


class Explication(unittest.TestCase):
    TEXTE = "Etab 01/02/2024 123 456 789 fin"  # FINESS = [16, 27)

    def test_rpps_plus_long_couvre_le_debut(self):
        d = doc(self.TEXTE, 16, 27)
        p = {"id": 1, "entities": [{"type": "rpps", "start": 5, "end": 19}]}
        f = explique(d, p)
        self.assertEqual(f["chiffres_masques"], 3)
        self.assertEqual(f["rangs_en_clair"], [4, 5, 6, 7, 8, 9])
        self.assertTrue(f["gagnant_plus_long"])
        self.assertTrue(f["gagnant_plus_sur"])  # 0,9 contre 0,5

    def test_libelle_fort_pas_plus_sur(self):
        d = doc(self.TEXTE, 16, 27, contexte="mot_cle")
        p = {"id": 1, "entities": [{"type": "rpps", "start": 5, "end": 19}]}
        self.assertFalse(explique(d, p)["gagnant_plus_sur"])  # 0,9 contre 0,9

    def test_entierement_masque_ou_en_clair_ignore(self):
        d = doc(self.TEXTE, 16, 27)
        masque = {"id": 1, "entities": [{"type": "finess", "start": 16, "end": 27}]}
        clair = {"id": 1, "entities": []}
        self.assertIsNone(explique(d, masque))
        self.assertIsNone(explique(d, clair))

    def test_aucune_valeur_dans_la_fiche(self):
        d = doc(self.TEXTE, 16, 27)
        p = {"id": 1, "entities": [{"type": "rpps", "start": 5, "end": 19}]}
        f = explique(d, p)
        for v in f.values():
            self.assertNotIn("123", str(v))


if __name__ == "__main__":
    unittest.main()
