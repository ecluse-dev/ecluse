"""Tests du comparateur de `compare_aleatoire.sh` (P2-924), sans Dart."""

import json
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("compare_aleatoire.sh")
TEXTE = "Mme Brisemotte\u2028chez Ferrandou."


def pred(i, *empans, **plus):
    return {"id": i, "entities": [{"start": a, "end": b} for a, b in empans],
            **plus}


class Comparateur(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.dossier = Path(self.tmp.name)

    def ecrit(self, nom, docs):
        chemin = self.dossier / nom
        chemin.write_text(
            "".join(json.dumps(d, ensure_ascii=False) + "\n" for d in docs),
            encoding="utf-8")
        return str(chemin)

    def compare(self, avant, apres, options=()):
        corpus = self.ecrit("corpus.jsonl", [
            {"id": i, "text": TEXTE, "composition": "nom <espace> nom"}
            for i in range(len(avant))])
        return subprocess.run(
            ["bash", str(SCRIPT), *options, "--predictions", corpus,
             self.ecrit("avant.jsonl", avant),
             self.ecrit("apres.jsonl", apres)],
            capture_output=True, text=True)

    def test_identiques(self):
        r = self.compare([pred(0, (0, 14))], [pred(0, (0, 14))])
        self.assertEqual(r.returncode, 0, r.stdout)
        self.assertIn("avec un caractère démasqué : 0", r.stdout)
        self.assertIn("avec plus de masquage : 0", r.stdout)

    def test_demasque_meme_avec_plus_ailleurs(self):
        r = self.compare([pred(0, (0, 14))], [pred(0, (4, 14), (20, 29))])
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("avec un caractère démasqué : 1", r.stdout)
        self.assertIn("démasqué n° 0", r.stdout)
        self.assertIn("positions 0,1,2", r.stdout)

    def test_plus_masque_seul_ne_bloque_pas(self):
        r = self.compare([pred(0)], [pred(0, (20, 29))])
        self.assertEqual(r.returncode, 0, r.stdout)
        self.assertIn("avec plus de masquage : 1", r.stdout)

    def test_espace_non_compte(self):
        r = self.compare([pred(0, (0, 14))], [pred(0, (0, 3), (4, 14))])
        self.assertEqual(r.returncode, 0, r.stdout)

    def test_restauration_fausse(self):
        r = self.compare([pred(0)], [pred(0, restauration_fausse=True)])
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("restaurations fausses : 1 (avant : 0)", r.stdout)

    def test_erreur_nouvelle(self):
        r = self.compare([pred(0, (0, 14))], [pred(0, erreur="StateError")])
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("erreurs nouvelles : 1", r.stdout)
        self.assertIn("avec un caractère démasqué : 0", r.stdout)

    def test_prediction_manquante(self):
        r = self.compare([pred(0), pred(1)], [pred(0)])
        self.assertEqual(r.returncode, 2, r.stdout)
        self.assertIn("incomplètes", r.stdout)

    def test_aucun_texte_sur_la_console_les_phrases_dans_le_fichier(self):
        cas = self.dossier / "cas.jsonl"
        r = self.compare([pred(0, (0, 14))], [pred(0)], ["--cas", str(cas)])
        self.assertEqual(r.returncode, 1, r.stdout)
        for mot in ("Brisemotte", "Ferrandou"):
            self.assertNotIn(mot, r.stdout + r.stderr)
        self.assertIn("Brisemotte", cas.read_text(encoding="utf-8"))

    def test_vingt_cas_au_plus(self):
        r = self.compare([pred(i, (0, 14)) for i in range(30)],
                         [pred(i) for i in range(30)])
        self.assertIn("avec un caractère démasqué : 30", r.stdout)
        self.assertEqual(r.stdout.count("démasqué n°"), 20)

    def test_dossiers_la_seconde_piece_demasquee(self):
        cas = self.dossier / "cas.jsonl"
        corpus = self.ecrit("corpus.jsonl", [
            {"id": 0, "dossier": 0, "text": "Mme Brisemotte.",
             "composition": "nom"},
            {"id": 1, "dossier": 0, "text": "Vu Brisemotte lundi.",
             "composition": "nom | reprise"}])
        r = subprocess.run(
            ["bash", str(SCRIPT), "--cas", str(cas), "--predictions", corpus,
             self.ecrit("avant.jsonl", [pred(0, (4, 14)), pred(1, (3, 13))]),
             self.ecrit("apres.jsonl", [pred(0, (4, 14)), pred(1)])],
            capture_output=True, text=True)
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("dossiers : 1", r.stdout)
        self.assertIn("pièces : 2", r.stdout)
        self.assertIn("démasqué n° 1 (dossier 0, pièce 2)", r.stdout)
        self.assertNotIn("Brisemotte", r.stdout + r.stderr)
        ligne = json.loads(cas.read_text(encoding="utf-8").splitlines()[0])
        self.assertEqual(ligne["avant_dans_le_dossier"], ["Mme Brisemotte."])

    def test_dossiers_piece_precedente_refusee_d_un_cote(self):
        corpus = self.ecrit("corpus.jsonl", [
            {"id": i, "dossier": 0, "text": TEXTE, "composition": "nom"}
            for i in range(2)])
        r = subprocess.run(
            ["bash", str(SCRIPT), "--predictions", corpus,
             self.ecrit("avant.jsonl", [pred(0, (4, 14)), pred(1, (4, 14))]),
             self.ecrit("apres.jsonl",
                        [pred(0, erreur="StateError"), pred(1)])],
            capture_output=True, text=True)
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("pièce précédente en erreur d'un côté", r.stdout)

    def test_usage(self):
        r = subprocess.run(["bash", str(SCRIPT), "--inconnue"],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 2)


if __name__ == "__main__":
    unittest.main()
