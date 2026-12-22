"""Tests de `ner_ouverts/ner_ouverts.py` (P2-889) : faux modèle, faux Hub,
sans réseau, sans `dart` et sans dépendance installée."""

import contextlib
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from types import SimpleNamespace
from unittest import mock

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "ner_ouverts"))

import ner_ouverts as no  # noqa: E402

REVISION = "a" * 40


def empreinte(contenu):
    return hashlib.sha256(contenu).hexdigest()


def manifeste(fichiers, revision=REVISION):
    return {"faux": {"depot": "org/faux", "famille": "gliner2",
                     "revision": revision, "fichiers": fichiers}}


class FauxHub:
    """Un fichier LFS (empreinte publiée) et un fichier ordinaire."""

    contenus = {"model.safetensors": b"poids", "config.json": b"{}",
                "README.md": b"doc", "onnx/model.onnx": b"x"}

    def __init__(self):
        self.appels = []

    def HfApi(self):
        def model_info(depot, revision=None, files_metadata=False):
            return SimpleNamespace(sha=REVISION, siblings=[
                SimpleNamespace(rfilename=n, lfs=(
                    SimpleNamespace(sha256=empreinte(c))
                    if n.endswith(".safetensors") else None))
                for n, c in self.contenus.items()])
        return SimpleNamespace(model_info=model_info)

    def hf_hub_download(self, depot, nom, revision=None, local_dir=None):
        self.appels.append(nom)
        chemin = os.path.join(local_dir, nom)
        with open(chemin, "wb") as f:
            f.write(self.contenus[nom])
        return chemin


class Manifeste(unittest.TestCase):
    def test_le_manifeste_versionne_refuse_tant_qu_il_est_incomplet(self):
        m = no.lire_manifeste()
        self.assertEqual(sorted(m), ["e3jsi", "gliner2", "openai"])
        for nom, e in m.items():
            vides = not e["fichiers"] or "" in e["fichiers"].values()
            if vides:
                with self.assertRaises(no.Refus):
                    no.verifier_epinglage(e)

    def test_valeur_vide_refusee_avant_tout_appel(self):
        hub = FauxHub()
        with tempfile.TemporaryDirectory() as tmp:
            for m in (manifeste({"config.json": ""}),
                      manifeste({"config.json": "0" * 64}, revision=""),
                      manifeste({}),
                      manifeste({"../x": "0" * 64})):
                with self.assertRaises(no.Refus):
                    no.telecharger(m, "faux", tmp, hub=hub)
        self.assertEqual(hub.appels, [])

    def test_modeles_dans_le_depot_refuses(self):
        with self.assertRaises(no.Refus):
            no.dossier_modele(os.path.join(no.RACINE, "bench"), "faux")

    def test_empreinte_differente_supprime_le_fichier(self):
        m = manifeste({"config.json": "0" * 64})
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(no.Refus):
                no.telecharger(m, "faux", tmp, hub=FauxHub())
            self.assertFalse(os.path.exists(
                os.path.join(tmp, "faux", "config.json")))

    def test_relever_puis_telecharger(self):
        m, hub = manifeste({}, revision=""), FauxHub()
        with tempfile.TemporaryDirectory() as tmp:
            chemin = os.path.join(tmp, "modeles.json")
            no.relever(m, "faux", chemin=chemin, hub=hub)
            ecrit = no.lire_manifeste(chemin)["faux"]
            self.assertEqual(ecrit["revision"], REVISION)
            self.assertEqual(ecrit["fichiers"], {
                "config.json": empreinte(b"{}"),
                "model.safetensors": empreinte(b"poids")})
            self.assertEqual(hub.appels, ["config.json"])  # pas les poids
            dossier = no.telecharger(m, "faux", tmp, hub=hub)
            no.verifier_fichiers(m["faux"], dossier)
            with open(os.path.join(dossier, "config.json"), "wb") as f:
                f.write(b"autre")
            with self.assertRaises(no.Refus):
                no.verifier_fichiers(m["faux"], dossier)


class HorsLigne(unittest.TestCase):
    def test_le_reseau_est_refuse(self):
        # Dans un autre processus : le blocage ne se défait pas.
        code = ("import socket, ner_ouverts as n\n"
                "n.forcer_hors_ligne()\n"
                "for f in (lambda: socket.create_connection(('x', 1)),\n"
                "          lambda: socket.socket().connect(('127.0.0.1', 1)),\n"
                "          lambda: socket.getaddrinfo('x', 1)):\n"
                "    try:\n"
                "        f()\n"
                "    except n.Refus:\n"
                "        continue\n"
                "    raise SystemExit(1)\n")
        subprocess.run([sys.executable, "-c", code], check=True,
                       cwd=os.path.join(ICI, "ner_ouverts"))


class Correspondance(unittest.TestCase):
    def test_jetons_bioes(self):
        texte = "Odile Marchetti Paul"
        jetons = [
            {"entity": "B-private_person", "start": 0, "end": 5, "score": .9},
            {"entity": "E-private_person", "start": 5, "end": 15,
             "score": .6},
            {"entity": "S-private_person", "start": 16, "end": 20,
             "score": .8},
        ]
        self.assertEqual(no.entites_openai(jetons, texte), [
            {"type": "nom", "start": 0, "end": 15, "score": .6},
            {"type": "nom", "start": 16, "end": 20, "score": .8}])

    def test_gliner2_sans_positions_refuse(self):
        with self.assertRaises(no.Refus):
            no.entites_gliner2({"entities": {"person": ["Odile"]}})

    def test_seuil(self):
        e = [{"type": "nom", "start": 0, "end": 5, "score": .3}]
        self.assertEqual(no.au_seuil(e, .5, "Odile"), [])
        self.assertEqual(len(no.au_seuil(e, .3, "Odile")), 1)

    def test_noms_rattrapes_sans_compter_la_civilite(self):
        corpus = {1: {"text": "Mme Odile Marchetti et Paul Roux",
                      "entities": [{"type": "nom", "start": 0, "end": 19},
                                   {"type": "nom", "start": 23, "end": 32}]}}
        ecluse = {1: {"entities": [{"start": 23, "end": 32}]}}
        union = {1: {"entities": [{"start": 4, "end": 19},
                                  {"start": 23, "end": 32}]}}
        self.assertEqual(no.noms_rattrapes(corpus, ecluse, union), (1, 1, 0))


class TroisiemeModele(unittest.TestCase):
    def test_tous_les_modeles_du_manifeste_ont_un_chargeur(self):
        for e in no.lire_manifeste().values():
            self.assertIn(e["famille"], no.CHARGEURS)

    def test_le_modele_de_base_est_releve_verifie_et_exige(self):
        m, hub = manifeste({}, revision=""), FauxHub()
        m["faux"]["base"] = {"depot": "org/base", "revision": "",
                             "fichiers": {"config.json": ""}}
        with tempfile.TemporaryDirectory() as tmp:
            no.relever(m, "faux", chemin=os.path.join(tmp, "m.json"), hub=hub)
            self.assertEqual(m["faux"]["base"]["revision"], REVISION)
            dossier = no.telecharger(m, "faux", tmp, hub=hub)
            no.verifier_fichiers(m["faux"], dossier)
            os.remove(os.path.join(dossier, "base", "config.json"))
            with self.assertRaises(no.Refus):
                no.verifier_fichiers(m["faux"], dossier)

    def test_base_non_epinglee_refusee_avant_tout_appel(self):
        hub = FauxHub()
        m = manifeste({"config.json": empreinte(b"{}")})
        m["faux"]["base"] = {"depot": "org/base", "revision": "",
                             "fichiers": {"config.json": ""}}
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(no.Refus):
                no.telecharger(m, "faux", tmp, hub=hub)
        self.assertEqual(hub.appels, [])

    def test_sorties_gliner_decoupees_et_dedoublonnees(self):
        texte = "mot " * 500 + "Odile"

        def faux(morceau):
            i = morceau.find("Odile")
            return [] if i < 0 else [
                {"start": i, "end": i + 5, "label": "person", "score": .8}]

        self.assertGreater(len(no.morceaux(texte)), 1)
        self.assertEqual(no.entites_gliner(faux, texte), [
            {"type": "nom", "start": 2000, "end": 2005, "score": .8}])
        with self.assertRaises(no.Refus):
            no.entites_gliner(lambda _: [{"label": "person"}], "Odile")


class CorpusDeDecision(unittest.TestCase):
    def generer(self, dossier, graine):
        subprocess.run(
            [sys.executable,
             os.path.join(ICI, "generate_corpus_decision_ner.py"),
             "--n", "400", "--seed", str(graine), "--out-dir", dossier],
            check=True, stdout=subprocess.DEVNULL)

    def test_le_generateur_rend_les_empreintes_publiees(self):
        for graine in (7, 42):
            with tempfile.TemporaryDirectory() as tmp:
                self.generer(tmp, graine)
                no.verifier_decision(tmp, graine)
                self.assertTrue(os.path.isfile(
                    os.path.join(tmp, "corpus_flou_decision.jsonl")))

    def test_corpus_retouche_refuse(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.generer(tmp, 42)
            with open(os.path.join(tmp, "corpus_decision_42.jsonl"),
                      "a", encoding="utf-8") as f:
                f.write("\n")
            with self.assertRaises(no.Refus):
                no.verifier_decision(tmp, 42)

    def test_mesure_complete_sur_les_cinq_corpus(self):
        def ecluse(corpus, pred):
            with open(pred, "w", encoding="utf-8") as f:
                for d in no.lire_jsonl(corpus):
                    f.write(json.dumps({"id": d["id"], "entities": []}) + "\n")

        with tempfile.TemporaryDirectory() as tmp, \
                mock.patch.object(no, "lancer_ecluse", ecluse), \
                mock.patch.object(no, "SEUILS", (0.1,)), \
                contextlib.redirect_stdout(io.StringIO()):
            chemin = no.mesurer(manifeste({}), "faux", tmp, sorties_dir=tmp,
                                predire=lambda _: [])
            with open(chemin, encoding="utf-8") as f:
                rapport = f.read()
        for attendu in ("| decision | union |", "| decision_temoin | NER seul |",
                        "score_flou.py : decision"):
            self.assertIn(attendu, rapport)


class MesureAvecFauxModele(unittest.TestCase):
    def test_de_bout_en_bout_sans_fuite_de_texte(self):
        def predire(texte):
            return [{"type": "nom", "start": m.start(), "end": m.end(),
                     "score": .7}
                    for m in re.finditer(r"[A-ZÉ]\w+ [A-ZÉ]\w+", texte)]

        def ecluse(corpus, pred):
            with open(pred, "w", encoding="utf-8") as f:
                for d in no.lire_jsonl(corpus):
                    f.write(json.dumps({"id": d["id"], "entities": []}) + "\n")

        with tempfile.TemporaryDirectory() as tmp, \
                mock.patch.object(no, "lancer_ecluse", ecluse), \
                contextlib.redirect_stdout(io.StringIO()):
            chemin = no.mesurer(manifeste({}), "faux", tmp, sorties_dir=tmp,
                                predire=predire, n=20)
            with open(chemin, encoding="utf-8") as f:
                rapport = f.read()
            docs = no.lire_jsonl(os.path.join(
                tmp, "graine_42", "corpus_flou_realiste.jsonl"))
        for attendu in ("| realiste | union |", "| temoin | NER seul |",
                        "Fuites de noms rattrapées",
                        "score_flou.py : adversarial", "Seuil 0.10"):
            self.assertIn(attendu, rapport)
        for d in docs:
            for e in d["entities"]:
                self.assertNotIn(d["text"][e["start"]:e["end"]], rapport)


if __name__ == "__main__":
    unittest.main()
