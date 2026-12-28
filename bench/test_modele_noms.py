"""Tests de la mesure du modèle local (P2-1604) : faux modèle, sans réseau.

Ni onnxruntime, ni tokenizers, ni numpy : la CI ne les installe pas.
"""
import contextlib
import hashlib
import importlib.util
import io
import json
import re
import socket
import tempfile
import unittest
from pathlib import Path
from unittest import mock

DOSSIER = Path(__file__).resolve().parent / "modele_noms"
spec = importlib.util.spec_from_file_location("mesure", DOSSIER / "mesure.py")
mesure = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mesure)
CONFIG = json.loads((DOSSIER / "modeles.json").read_text(encoding="utf-8"))


class FauxModele:
    """Un jeton par suite de 3 caractères non blancs ; « nom » si capitale."""

    avant, apres = [-1], [-2]

    def __init__(self):
        self.textes = []
        self.longueurs = []

    def decoupe(self, texte):
        positions = [m.span() for m in re.finditer(r"\S{1,3}", texte)]
        self.textes = [texte[a:b] for a, b in positions]
        return list(range(len(positions))), positions

    def note(self, ids):
        self.longueurs.append(len(ids))
        return [0.9 if i >= 0 and self.textes[i][:1].isupper() else 0.0
                for i in ids]


class Fichiers(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.tmp = Path(self._tmp.name)

    def faux_modele_sur_disque(self):
        config = json.loads(json.dumps(CONFIG))
        for fichier in config["modele"]["fichiers"].values():
            chemin = self.tmp / fichier["chemin"]
            chemin.parent.mkdir(parents=True, exist_ok=True)
            chemin.write_bytes(b"faux")
            fichier["sha256"] = hashlib.sha256(b"faux").hexdigest()
        (self.tmp / "config.json").write_text("{}", encoding="utf-8")
        return config

    def test_empreinte_fausse_refusee(self):
        config = self.faux_modele_sur_disque()
        self.assertIn("configuration",
                      mesure.verifie_fichiers(config, self.tmp))
        for fichier in config["modele"]["fichiers"].values():
            chemin = self.tmp / fichier["chemin"]
            chemin.write_bytes(b"autre")
            with self.assertRaisesRegex(mesure.Refus, "empreinte"):
                mesure.verifie_fichiers(config, self.tmp)
            chemin.write_bytes(b"faux")

    def test_empreinte_fausse_arrete_avant_chargement(self):
        self.faux_modele_sur_disque()  # empreintes réelles : celles-ci sont fausses
        with mock.patch.object(mesure, "ModeleOnnx") as modele, \
                mock.patch.object(mesure, "telecharge") as telecharge, \
                mock.patch.object(socket, "socket", side_effect=AssertionError), \
                contextlib.redirect_stderr(io.StringIO()):
            code = mesure.main(["choisir", "--dossier", str(self.tmp),
                                "--sorties", str(self.tmp)])
        self.assertEqual(code, 1)
        modele.assert_not_called()
        telecharge.assert_not_called()

    def test_choisir_puis_mesurer_une_seule_fois(self):
        config = self.faux_modele_sur_disque()
        config["documents"] = 40
        config["seuils"] = [0.5, 0.9]
        # La graine de mesure écrite ne sert qu'une fois, chez le mainteneur.
        self.assertEqual(config["graine_mesure"], 3001)
        config["graine_mesure"] = 5
        fichiers = mesure.verifie_fichiers(config, self.tmp)

        def sans_masque(corpus, sortie):
            return [[] for _ in Path(corpus).read_text(
                encoding="utf-8").split("\n") if _]

        with self.assertRaisesRegex(mesure.Refus, "choisir"):
            mesure.mesurer(config, fichiers, FauxModele(), self.tmp, sans_masque)
        # Toute phrase a une capitale : le faux modèle touche chaque témoin.
        with self.assertRaisesRegex(mesure.Refus, "aucun seuil"):
            mesure.choisir(config, fichiers, FauxModele(), self.tmp, sans_masque)
        config["temoin_touche_max"] = 1.0
        seuil = mesure.choisir(
            config, fichiers, FauxModele(), self.tmp, sans_masque)
        self.assertEqual(seuil, 0.9)
        choix = json.loads((self.tmp / "seuil.json").read_text(encoding="utf-8"))
        self.assertEqual(choix["graine"], 7)
        self.assertEqual(choix["protocole"]["fenetre"],
                         {"jetons": 512, "recouvrement": 64})
        autre = dict(config, fenetre={"jetons": 256, "recouvrement": 64})
        with self.assertRaisesRegex(mesure.Refus, "changés"):
            mesure.mesurer(autre, fichiers, FauxModele(), self.tmp, sans_masque)
        r = mesure.mesurer(config, fichiers, FauxModele(), self.tmp, sans_masque)
        self.assertEqual(r["graine"], 5)
        self.assertLess(r["noms_en_clair"]["union"],
                        r["noms_en_clair"]["ecluse_seule"])
        with self.assertRaisesRegex(mesure.Refus, "déjà faite"):
            mesure.mesurer(config, fichiers, FauxModele(), self.tmp, sans_masque)


class Calcul(unittest.TestCase):
    def test_fenetres_de_512_avec_64_de_recouvrement(self):
        self.assertEqual(list(mesure.fenetres(0, 510, 64)), [])
        self.assertEqual(list(mesure.fenetres(510, 510, 64)), [(0, 510)])
        self.assertEqual(list(mesure.fenetres(1000, 510, 64)),
                         [(0, 510), (446, 956), (892, 1000)])

    def test_texte_long_sans_jeton_perdu(self):
        modele = FauxModele()
        texte = "abc " * 1200 + "Zed"
        scores = mesure.scores_caracteres(texte, modele, 512, 64)
        self.assertEqual(max(modele.longueurs), 512)
        self.assertEqual(scores[-3:], [0.9] * 3)

    def test_un_mot_prend_son_plus_grand_score(self):
        texte = "Dupont 12 rue"
        scores = [0.0] * len(texte)
        scores[2] = 0.7
        scores[8] = 0.9
        self.assertEqual(mesure.mots(texte, scores),
                         [(0, 6, 0.7), (10, 13, 0.0)])

    def test_positions_utf16_ramenees(self):
        self.assertEqual(
            mesure.en_points_de_code("😀 Zed", [["x", 3, 6]]), [(2, 5)])
        with self.assertRaises(mesure.Refus):
            mesure.en_points_de_code("😀", [["x", 1, 2]])

    def test_union_ne_decouvre_rien_et_compte_les_temoins(self):
        docs = [{"text": "Ana Bo ici",
                 "entities": [{"type": "nom", "start": 0, "end": 6}]}]
        seule = mesure.compte(docs, [[(0, 3)]], [[(4, 6, 0.5)]], None)
        union = mesure.compte(docs, [[(0, 3)]], [[(4, 6, 0.5)]], 0.5)
        self.assertEqual(seule["clair"]["nom"], 2)
        self.assertEqual(union["clair"]["nom"], 0)
        self.assertEqual(union["touches"], 1)

    def test_etiquettes_de_nom(self):
        labels = {"0": "O", "1": "B-PERSON_NAME", "2": "I-PERSON_ALIAS",
                  "3": "B-CITY"}
        noms = CONFIG["modele"]["etiquettes_nom"]
        self.assertEqual(mesure.colonnes_nom(labels, noms), [1, 2])
        with self.assertRaisesRegex(mesure.Refus, "PERSON_ALIAS"):
            mesure.colonnes_nom({"1": "B-PERSON_NAME"}, noms)


if __name__ == "__main__":
    unittest.main()
