import json
import os
import tempfile
import unittest

import compare_cp_seul_voisins as cmp
import generate_corpus_cp_seul_voisins as gen


class TestCpSeulVoisins(unittest.TestCase):
    def test_graine_deterministe_et_valeurs_calculees(self):
        import random
        a = gen.construire(random.Random(1), 0)
        b = gen.construire(random.Random(1), 0)
        self.assertEqual(a, b)
        n = gen.nir_valide()
        self.assertEqual(len(n), 15)
        self.assertEqual(97 - int(n[:13]) % 97, int(n[13:]))
        i = gen.iban_fr_valide()
        self.assertEqual(int(i[4:] + "1527" + i[2:4]) % 97, 1)

    def test_comparaison_regression_et_gain(self):
        d = {"id": "x", "text": "t", "mots": ["Merci"],
             "sensibles": [{"famille": "cp", "valeur": "25290"},
                           {"famille": "nom", "valeur": "Durand"}]}
        base = {"id": "x", "masked": "[A] Durand Merci", "restore_ok": True}
        tete = {"id": "x", "masked": "25290 [N] Merci", "restore_ok": True}
        reg, gain, ids, md, mc, rk = cmp.compare([d], [base], [tete])
        self.assertEqual(dict(reg), {"cp": 1})
        self.assertEqual(dict(gain), {"nom": 1})
        self.assertEqual(ids, ["x"])
        self.assertEqual((md, mc, rk), (1, 0, 0))


if __name__ == "__main__":
    unittest.main()


class TestRestaurationNoms(unittest.TestCase):
    def test_generateur_deterministe(self):
        import subprocess, sys, os
        with tempfile.TemporaryDirectory() as d:
            sorties = []
            for k in (0, 1):
                p = os.path.join(d, f"r{k}.jsonl")
                subprocess.run([sys.executable, os.path.join(os.path.dirname(__file__),
                                "generate_corpus_restauration_noms.py"),
                                "--n", "50", "--seed", "7", "--out", p], check=True)
                sorties.append(open(p, encoding="utf-8").read())
            self.assertEqual(sorties[0], sorties[1])
            self.assertEqual(len(sorties[0].splitlines()), 50)
