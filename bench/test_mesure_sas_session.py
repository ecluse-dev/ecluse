"""Tests de `mesure_sas_session.dart` : positions des mentions et choix des
documents « faux amis ». Demande Dart et `melos bootstrap` ; sauté sinon."""

import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
CONFIG = RACINE / ".dart_tool" / "package_config.json"
DART = shutil.which("dart")
# Secret synthétique, assemblé ici : aucune clé réelle.
SECRET = "ghp_" + "a1B2c3D4e5F6" * 3


@unittest.skipUnless(DART and CONFIG.exists(), "dart ou bootstrap absent")
class MesureSasSession(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.dossier = Path(self.tmp.name)

    def lance(self, mode, textes, *sortie):
        corpus = self.dossier / "corpus.jsonl"
        corpus.write_text(
            "".join(json.dumps({"id": i, "dossier": i, "text": t},
                               ensure_ascii=False) + "\n"
                    for i, t in enumerate(textes)),
            encoding="utf-8")
        r = subprocess.run(
            [DART, f"--packages={CONFIG}",
             str(RACINE / "bench" / "mesure_sas_session.dart"), mode,
             str(corpus), *sortie],
            capture_output=True, text=True, encoding="utf-8")
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout

    def test_positions_apres_un_jeton_non_restaurable(self):
        # Un secret n'est jamais restauré : sa longueur ne peut pas venir de la
        # session. Les mentions qui le suivent gardent leur vraie position.
        texte = f"Clé {SECRET} à garder. M. Quenelec arrive. Mme Garnier part."
        sortie = self.dossier / "pred.jsonl"
        self.lance("corpus", [texte], str(sortie))
        pred = json.loads(sortie.read_text(encoding="utf-8"))
        vus = [(m["type"], texte[m["start"]:m["end"]])
               for m in pred["mentions"]]
        self.assertEqual(vus, [("secret", SECRET), ("nom", "M. Quenelec"),
                               ("nom", "Mme Garnier")])

    def test_faux_ami_mot_entier_seulement(self):
        # « clairement », « rosée » : pas les prénoms Claire et Rose.
        sortie = self.lance("prenoms", [
            "elle parle clairement.", "la rosée du matin.",
            "une eau claire coule.",
        ])
        self.assertIn(": 1 documents avec un faux ami", sortie)


if __name__ == "__main__":
    unittest.main()
