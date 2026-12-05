"""Tests de `build_communes_par_departement.py` (P2-386).

Lignes synthetiques au format du referentiel, plus un controle de reproduction
du fichier Dart versionne.

    python3 -m unittest tools/test_build_communes_par_departement.py
"""

import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import build_communes_par_departement as b  # noqa: E402

LIGNES = [
    "1;70;27;10;VESOUL;Vesoul\n",
    "2;25;27;10;BESANCON;Besançon\n",
    "3;25;27;10;LA BOISSE;La Boisse\n",
    "4;25;27;10;ST VIT;St-Vit\n",
    "5;25;27;10;SAINT VIT;Saint-Vit\n",
    "6;2A;94;10;AJACCIO;Ajaccio\n",
    "7;58;27;10;CHATEAU CHINON (VILLE);Château-Chinon (Ville)\n",
    "8;01;84;10;L ABERGEMENT DE VAREY;L'Abergement-de-Varey\n",
    "9;01;84;10;LES;Les\n",
    "trop;court\n",
]


class Table(unittest.TestCase):
    def test_cle(self):
        self.assertEqual(b.cle("L ABERGEMENT DE VAREY"), "ABERGEMENT DE VAREY")
        self.assertEqual(b.cle("ST VIT"), "SAINT VIT")
        self.assertEqual(b.cle("CHATEAU CHINON (VILLE)"), "CHATEAU CHINON VILLE")
        self.assertEqual(b.cle("LES"), "LES")  # nom d'un seul mot : gardé

    def test_par_departement(self):
        t = b.par_departement(LIGNES)
        self.assertEqual(list(t), ["01", "25", "2A", "58", "70"])
        self.assertEqual(t["25"], ["BESANCON", "BOISSE", "SAINT VIT"])
        self.assertEqual(t["01"], ["ABERGEMENT DE VAREY", "LES"])

    def test_sortie_deterministe(self):
        t = b.par_departement(LIGNES)
        self.assertEqual(b.rend_dart(t), b.rend_dart(b.par_departement(
            list(reversed(LIGNES)))))

    def test_fichier_dart_reproduit(self):
        with open(b.SORTIE, encoding="utf-8") as f:
            self.assertEqual(f.read(), b.construit())


if __name__ == "__main__":
    unittest.main()
