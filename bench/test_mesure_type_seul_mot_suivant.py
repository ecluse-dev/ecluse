import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import mesure_type_seul_mot_suivant as m  # noqa: E402

TYPES = ["le foyer", "l'IME", "la clinique"]


def doc(i, texte):
    return {"id": f"d{i}", "famille": "temoin_sans_nom", "text": texte,
            "attendu": []}


def sortie(i, mapping):
    return {"id": f"d{i}", "masque": "", "mapping": mapping}


class TestMesureTypeSeulMotSuivant(unittest.TestCase):
    def test_mots_avales(self):
        self.assertEqual(m.mots_avales("IME jeudi", "IME"), "jeudi")
        self.assertEqual(m.mots_avales("le foyer", "foyer"), "")
        self.assertIsNone(m.mots_avales("Tilleuls", "foyer"))

    def test_compte_par_contexte(self):
        corpus = [doc(0, "Réunion dans l'IME jeudi."),
                  doc(1, "Réunion dans la clinique jeudi."),
                  doc(2, "Réunion dans le foyer jeudi.")]
        out = [sortie(0, {"[ETABLISSEMENT_1]": "IME jeudi"}),
               sortie(1, {"[ETABLISSEMENT_1]": "clinique"}),
               sortie(2, {})]
        s = m.analyse(corpus, out, TYPES)["Réunion dans {e} jeudi."]
        self.assertEqual((s["n"], s["jeton"], s["avale"]), (3, 2, 1))
        self.assertEqual(dict(s["mots"]), {"jeudi": 1})

    def test_autres_familles_ignorees(self):
        corpus = [{"id": "x", "famille": "temoin_sigle", "text": "l'IME",
                   "attendu": []}]
        self.assertEqual(len(m.analyse(corpus, [], TYPES)), 0)


if __name__ == "__main__":
    unittest.main()
