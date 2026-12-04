#!/usr/bin/env python3
"""Tests de `garde_couverture.sh` (P2-356) : codes de sortie et absence de texte.

Le mode `--arbres AVANT APRES` compare deux arbres de predictions deja
rejoues ; les arbres sont fabriques ici (textes synthetiques, aucun rejeu
Dart). Contrat : 0 si aucun document moins masque, 1 sinon, 2 si quoi que ce
soit manque ou echoue (regle 4 : jamais 0 sur un echec), et jamais un texte
en sortie.
"""

import json
import os
import subprocess
import tempfile
import unittest

ICI = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(ICI, "garde_couverture.sh")
MARQUE = "SECRETSYNTHETIQUE"  # absente de toute sortie attendue
TEXTE = f"Madame {MARQUE} habite ici"


def ecrit(chemin, lignes):
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    with open(chemin, "w", encoding="utf-8") as f:
        for ligne in lignes:
            f.write(json.dumps(ligne, ensure_ascii=False) + "\n")


def doc(i):
    return {"id": i, "text": TEXTE, "entities": []}


def pred(i, debut=None, fin=None, refuse=False):
    ents = [] if debut is None else [
        {"start": debut, "end": fin, "type": "nom"}]
    p = {"id": i, "entities": ents}
    if refuse:
        p["refuse"] = True
    return p


class Arbres:
    """Deux arbres temporaires avec un corpus de deux documents."""

    def __init__(self, test, avant, apres, avec_corpus=True):
        self.t = tempfile.TemporaryDirectory()
        test.addCleanup(self.t.cleanup)
        self.av = os.path.join(self.t.name, "av")
        self.ap = os.path.join(self.t.name, "ap")
        for racine, preds in ((self.av, avant), (self.ap, apres)):
            if avec_corpus:
                ecrit(f"{racine}/bench/flou/corpus_jeu.jsonl",
                      [doc(1), doc(2)])
            if preds is not None:
                ecrit(f"{racine}/bench/flou/pred_jeu.jsonl", preds)

    def lance(self):
        return subprocess.run(
            ["bash", SCRIPT, "--arbres", self.av, self.ap],
            capture_output=True, text=True)


class TestGardeCouverture(unittest.TestCase):
    def verifie_sans_texte(self, r):
        self.assertNotIn(MARQUE, r.stdout)
        self.assertNotIn(MARQUE, r.stderr)

    def test_identiques_rend_0(self):
        p = [pred(1, 0, 6), pred(2)]
        r = Arbres(self, p, p).lance()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("0 documents moins masqués", r.stdout)
        self.verifie_sans_texte(r)

    def test_plus_masque_rend_0(self):
        r = Arbres(self, [pred(1), pred(2)], [pred(1, 0, 6), pred(2)]).lance()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("1 plus masqués", r.stdout)

    def test_moins_masque_rend_1_avec_identifiant(self):
        r = Arbres(self, [pred(1, 0, 6), pred(2)], [pred(1), pred(2)]).lance()
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertIn("1 documents moins masqués", r.stdout)
        self.assertIn("[1]", r.stdout)
        self.verifie_sans_texte(r)

    def test_prediction_absente_apres_rend_2(self):
        r = Arbres(self, [pred(1), pred(2)], None).lance()
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)

    def test_prediction_vide_apres_rend_2(self):
        a = Arbres(self, [pred(1), pred(2)], [])
        self.assertEqual(a.lance().returncode, 2)

    def test_prediction_incomplete_apres_rend_2(self):
        # Un rejeu coupe en route : un document sans prediction n'est pas
        # « identique », c'est un echec.
        r = Arbres(self, [pred(1), pred(2)], [pred(1)]).lance()
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)

    def test_aucune_prediction_rend_2(self):
        r = Arbres(self, None, None).lance()
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)

    def test_corpus_absent_rend_2(self):
        r = Arbres(self, [pred(1), pred(2)], [pred(1), pred(2)],
                   avec_corpus=False).lance()
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)

    def test_usage_incorrect_rend_2(self):
        r = subprocess.run(["bash", SCRIPT], capture_output=True, text=True)
        self.assertEqual(r.returncode, 2)

    def test_revision_inconnue_rend_2(self):
        r = subprocess.run(
            ["bash", SCRIPT, "revision-qui-n-existe-pas", "HEAD"],
            capture_output=True, text=True)
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)
        self.verifie_sans_texte(r)


if __name__ == "__main__":
    unittest.main()
