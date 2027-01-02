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

    def lance(self, *options):
        return subprocess.run(
            ["bash", SCRIPT, *options, "--arbres", self.av, self.ap],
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

    def test_liste_donne_tous_les_identifiants_sans_texte(self):
        # 12 documents moins masques : la sortie par defaut en tronque a dix,
        # --liste les donne tous (P2-486), et le code de sortie reste 1.
        n = 12
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        av, ap = os.path.join(t.name, "av"), os.path.join(t.name, "ap")
        docs = [doc(i) for i in range(1, n + 1)]
        for racine, preds in (
                (av, [pred(i, 0, 6) for i in range(1, n + 1)]),
                (ap, [pred(i) for i in range(1, n + 1)])):
            ecrit(f"{racine}/bench/flou/corpus_jeu.jsonl", docs)
            ecrit(f"{racine}/bench/flou/pred_jeu.jsonl", preds)
        def lance(*options):
            return subprocess.run(["bash", SCRIPT, *options, "--arbres", av, ap],
                                  capture_output=True, text=True)
        defaut, liste = lance(), lance("--liste")
        self.assertEqual(defaut.returncode, 1)
        self.assertEqual(liste.returncode, 1, liste.stdout + liste.stderr)
        self.assertNotIn("11", defaut.stdout.replace("12 documents", ""))
        self.assertIn(" ".join(str(i) for i in range(1, n + 1)), liste.stdout)
        # la sortie par defaut est une sous-partie inchangee de la sortie --liste
        sans_liste = [l for l in liste.stdout.splitlines()
                      if "liste moins masqués" not in l]
        self.assertEqual(sans_liste, defaut.stdout.splitlines())
        self.verifie_sans_texte(liste)

    def test_liste_sans_ecart_n_ajoute_rien(self):
        p = [pred(1, 0, 6), pred(2)]
        a = Arbres(self, p, p)
        self.assertEqual(a.lance().stdout, a.lance("--liste").stdout)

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

    def test_compilation_qui_echoue_rend_2(self):
        # P2-952 : un faux `dart` en tête du PATH réussit `pub get` et échoue
        # à compiler ; la garde s'arrête avant toute génération, sans rien
        # laisser derrière elle dans le dépôt.
        with tempfile.TemporaryDirectory() as faux:
            chemin = os.path.join(faux, "dart")
            with open(chemin, "w", encoding="utf-8") as f:
                f.write('#!/bin/sh\n[ "$1" = compile ] && '
                        f'{{ echo {MARQUE}; exit 1; }}\nexit 0\n')
            os.chmod(chemin, 0o755)
            env = dict(os.environ,
                       PATH=faux + os.pathsep + os.environ["PATH"])
            r = subprocess.run(["bash", SCRIPT, "HEAD", "HEAD"],
                               capture_output=True, text=True, env=env)
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)
        self.assertIn("ÉCHEC : compilation avant", r.stdout)
        self.assertIn("ÉCHEC : compilation apres", r.stdout)
        self.assertNotIn("corpus générés", r.stdout)
        self.verifie_sans_texte(r)

    def test_processus_invalide_rend_2(self):
        # P2-1882 : « 0 » ou un mot arrêtent la garde avant tout travail.
        for valeur in ("0", "deux"):
            r = subprocess.run(
                ["bash", SCRIPT, "HEAD", "HEAD"], capture_output=True,
                text=True, env=dict(os.environ, GARDE_PROCESSUS=valeur))
            self.assertEqual(r.returncode, 2, r.stdout + r.stderr)
            self.assertIn("ÉCHEC", r.stdout)

    def test_revision_inconnue_rend_2(self):
        r = subprocess.run(
            ["bash", SCRIPT, "revision-qui-n-existe-pas", "HEAD"],
            capture_output=True, text=True)
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)
        self.verifie_sans_texte(r)


if __name__ == "__main__":
    unittest.main()
