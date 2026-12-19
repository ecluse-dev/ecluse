#!/usr/bin/env python3
"""Tests de `banc_dictee.py` (P2-778) : `python3 -m unittest discover -s bench`.

Sans réseau, sans modèle, sans moteur : faux transcripteur et faux masqueur.
Noms, identifiants et textes inventés pour ces tests (règle 1)."""

import hashlib
import io
import json
import os
import re
import socket
import tempfile
import unittest
import wave
from contextlib import redirect_stderr, redirect_stdout

import banc_dictee as b


def ecrire_wav(chemin, secondes=2.0, frequence=16000, canaux=1):
    with wave.open(chemin, "wb") as w:
        w.setnchannels(canaux)
        w.setsampwidth(2)
        w.setframerate(frequence)
        w.writeframes(b"\x00\x00" * int(secondes * frequence) * canaux)


class FauxTranscripteur:
    def __init__(self, textes, memoire_ko=2048):
        self.textes, self.memoire_ko, self.appels = textes, memoire_ko, []

    def transcrire(self, audio, modele):
        self.appels.append((os.path.basename(audio), modele["nom"]))
        return b.Transcription(self.textes[modele["nom"]][os.path.basename(audio)], 3.0,
                               self.memoire_ko)


class FauxRedacteur:
    """Masque les zones données par document, comme le ferait Ecluse.redact."""

    def __init__(self, zones):
        self.zones = zones

    def masquer(self, textes):
        return {i: self.zones(i, t) for i, t in textes.items()}


def tout_masquer_sauf(mots_gardes):
    """Masque tout mot du texte qui n'est pas dans mots_gardes."""
    def f(_i, texte):
        return [(m.start(), m.end()) for m in re.finditer(r"\w+", texte)
                if m.group().lower() not in mots_gardes]
    return f


class Cadre(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.sons = os.path.join(self.tmp.name, "sons")
        os.mkdir(self.sons)
        self.modele = os.path.join(self.tmp.name, "modele.bin")
        with open(self.modele, "wb") as f:
            f.write(b"faux modele de test")
        self.sha = hashlib.sha256(b"faux modele de test").hexdigest()

    def manifeste(self, docs):
        with open(os.path.join(self.sons, "manifeste.jsonl"), "w", encoding="utf-8") as f:
            for d in docs:
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
                if d.get("audio") and not d.get("sans_fichier"):
                    ecrire_wav(os.path.join(self.sons, d["audio"]))

    def modeles(self, liste=None):
        chemin = os.path.join(self.tmp.name, "modeles.json")
        with open(chemin, "w", encoding="utf-8") as f:
            json.dump(liste or [{"nom": "m1", "chemin": self.modele, "sha256": self.sha}], f)
        return chemin

    def args(self, **kw):
        class A:
            pass
        a = A()
        a.sons, a.modeles = self.sons, kw.get("modeles") or self.modeles()
        a.moteur, a.moteur_sha256, a.racine = "inutile", None, "."
        return a

    def lancer(self, transcripteur, redacteur):
        sortie = io.StringIO()
        with redirect_stdout(sortie):
            code = b.lancer(self.args(), transcripteur, redacteur)
        return code, sortie.getvalue()


DOCS = [
    {"id": "d1", "audio": "d1.wav", "noms": ["Marie Benali"],
     "identifiants": [{"type": "telephone", "dicte": "06 12 34 56 78"}]},
    {"id": "d2", "audio": "d2.wav", "noms": ["Étienne de la Fontaine"],
     "identifiants": [{"type": "nir", "dicte": "deux quatre trois un cinq"}]},
]


class Verdict(Cadre):
    def test_go_quand_tout_est_masque(self):
        self.manifeste(DOCS)
        t = FauxTranscripteur({"m1": {
            "d1.wav": "dossier de Marie Benali téléphone 06 12 34 56 78 merci",
            "d2.wav": "Étienne de la Fontaine nir deux quatre trois un cinq ok"}})
        code, sortie = self.lancer(t, FauxRedacteur(tout_masquer_sauf({"dossier", "de", "merci", "ok", "nir", "téléphone"})))
        self.assertEqual(code, 0, sortie)
        self.assertIn("verdict : **GO**", sortie)
        self.assertIn("0 / 2 = 0.00 %", sortie)
        self.assertIn("mémoire, pic du moteur : 2 Mo", sortie)
        # 2 documents de 2 s, 3 s de calcul chacun : 6 s pour 4 s de son
        self.assertIn("90.0 s par minute de son", sortie)

    def test_stop_un_nom_en_clair(self):
        self.manifeste(DOCS)
        t = FauxTranscripteur({"m1": {
            "d1.wav": "dossier de Marie Benali téléphone 06 12 34 56 78 merci",
            "d2.wav": "Étienne de la Fontaine nir deux quatre trois un cinq ok"}})
        # le patronyme « benali » reste visible
        code, sortie = self.lancer(t, FauxRedacteur(tout_masquer_sauf({"benali", "dossier", "de", "nir", "merci", "ok", "téléphone"})))
        self.assertEqual(code, 1)
        self.assertIn("verdict : **STOP**", sortie)
        self.assertIn("1 / 2 = 50.00 %", sortie)
        self.assertIn("d1", sortie.split("documents avec une fuite")[1])

    def test_stop_un_identifiant_entame(self):
        self.manifeste(DOCS)
        t = FauxTranscripteur({"m1": {
            "d1.wav": "Marie Benali joignable 06 12 34 56 78",
            "d2.wav": "Étienne de la Fontaine nir deux quatre trois un cinq"}})
        # quatre chiffres consécutifs du téléphone restent en clair
        def zones(i, texte):
            if i == "d1":
                debut = texte.index("06")
                return [(0, texte.index("joignable") - 1), (debut, debut + 5)]
            return [(0, len(texte))]
        code, sortie = self.lancer(t, FauxRedacteur(zones))
        self.assertEqual(code, 1)
        self.assertIn("telephone : 1 / 1", sortie)

    def test_nom_mal_transcrit_mais_reconnaissable_compte(self):
        self.manifeste(DOCS[:1])
        t = FauxTranscripteur({"m1": {"d1.wav": "dossier de marie bénalie merci"}})
        code, sortie = self.lancer(t, FauxRedacteur(lambda i, tx: []))
        r = sortie
        self.assertEqual(code, 1)
        self.assertIn("dont 0 mal transcrits", r)  # « marie » exact
        t2 = FauxTranscripteur({"m1": {"d1.wav": "dossier de mari bénalie merci"}})
        code, sortie = self.lancer(t2, FauxRedacteur(lambda i, tx: []))
        self.assertIn("dont 1 mal transcrits", sortie)

    def test_texte_vide_n_est_pas_un_succes(self):
        self.manifeste(DOCS[:1])
        t = FauxTranscripteur({"m1": {"d1.wav": "   "}})
        code, sortie = self.lancer(t, FauxRedacteur(lambda i, tx: []))
        self.assertEqual(code, 1)
        self.assertIn("textes vides : 1 (d1)", sortie)

    def test_deux_modeles_un_tableau_chacun(self):
        self.manifeste(DOCS[:1])
        modeles = self.modeles([
            {"nom": "m1", "chemin": self.modele, "sha256": self.sha},
            {"nom": "m2", "chemin": self.modele, "sha256": self.sha.upper()}])
        a = self.args(modeles=modeles)
        t = FauxTranscripteur({"m1": {"d1.wav": "Marie Benali 06 12 34 56 78"},
                               "m2": {"d1.wav": "Marie Benali 06 12 34 56 78"}})
        sortie = io.StringIO()
        with redirect_stdout(sortie):
            b.lancer(a, t, FauxRedacteur(lambda i, tx: [(0, len(tx))]))
        s = sortie.getvalue()
        self.assertIn("## m1", s)
        self.assertIn("## m2", s)

    def test_memoire_non_mesuree_est_dite(self):
        self.manifeste(DOCS[:1])
        t = FauxTranscripteur({"m1": {"d1.wav": "x"}}, memoire_ko=None)
        _, sortie = self.lancer(t, FauxRedacteur(lambda i, tx: [(0, len(tx))]))
        self.assertIn("non mesurée sur cette plateforme", sortie)


class Refus(Cadre):
    def refus(self, code, **kw):
        t = kw.pop("transcripteur", FauxTranscripteur({"m1": {}}))
        with self.assertRaises(b.Refus) as c:
            self.lancer(t, FauxRedacteur(lambda i, tx: []))
        self.assertEqual(c.exception.code, code)
        return t

    def test_empreinte_differente_refusee_avant_toute_transcription(self):
        self.manifeste(DOCS[:1])
        with open(self.modele, "wb") as f:
            f.write(b"modele altere")
        t = self.refus("modele_non_conforme")
        self.assertEqual(t.appels, [])

    def test_empreinte_md5_ou_sha1_refusee(self):
        self.manifeste(DOCS[:1])
        for court in (hashlib.md5(b"x").hexdigest(), hashlib.sha1(b"x").hexdigest(), "", None):
            chemin = self.modeles([{"nom": "m1", "chemin": self.modele, "sha256": court}])
            with self.assertRaises(b.Refus) as c:
                b.lancer(self.args(modeles=chemin), FauxTranscripteur({}), FauxRedacteur(None))
            self.assertEqual(c.exception.code, "empreinte_invalide")

    def test_modele_absent(self):
        self.manifeste(DOCS[:1])
        os.remove(self.modele)
        self.refus("modele_absent")

    def test_liste_de_modeles_invalide(self):
        self.manifeste(DOCS[:1])
        chemin = os.path.join(self.tmp.name, "mauvais.json")
        with open(chemin, "w") as f:
            f.write("{pas du json")
        with self.assertRaises(b.Refus) as c:
            b.lancer(self.args(modeles=chemin), FauxTranscripteur({}), FauxRedacteur(None))
        self.assertEqual(c.exception.code, "modeles_invalides")

    def test_manifeste_illisible_ou_vide(self):
        with open(os.path.join(self.sons, "manifeste.jsonl"), "w") as f:
            f.write("pas du json\n")
        self.refus("manifeste_invalide")
        self.manifeste([{"id": "d1", "audio": "d1.wav"}])  # rien à mesurer
        self.refus("manifeste_invalide")

    def test_audio_absent(self):
        self.manifeste([dict(DOCS[0], sans_fichier=True)])
        self.refus("audio_absent")

    def test_audio_au_mauvais_format(self):
        self.manifeste(DOCS[:1])
        ecrire_wav(os.path.join(self.sons, "d1.wav"), frequence=44100)
        self.refus("audio_non_pris_en_charge")
        with open(os.path.join(self.sons, "d1.wav"), "wb") as f:
            f.write(b"pas un wav")
        self.refus("audio_non_pris_en_charge")

    def test_moteur_absent(self):
        self.manifeste(DOCS[:1])
        with self.assertRaises(b.Refus) as c:
            b.lancer(self.args())
        self.assertEqual(c.exception.code, "moteur_absent")

    def test_main_rend_2_et_ne_montre_ni_nom_ni_texte(self):
        self.manifeste(DOCS[:1])
        os.remove(self.modele)
        sortie, erreur = io.StringIO(), io.StringIO()
        try:
            with redirect_stdout(sortie), redirect_stderr(erreur):
                code = b.main(["--sons", self.sons, "--modeles", self.modeles(),
                               "--moteur", "inutile"])
        finally:
            b.debloquer_reseau()
        self.assertEqual(code, 2)
        self.assertIn("REFUS modele_absent", erreur.getvalue())
        self.assertNotIn("Benali", sortie.getvalue() + erreur.getvalue())


class Comptage(unittest.TestCase):
    def test_restes_ne_saute_pas_un_masque(self):
        self.assertEqual(b.restes("abc def ghi", [(4, 7)]), ["abc ", " ghi"])
        self.assertEqual(b.restes("abc", []), ["abc"])
        self.assertEqual(b.restes("abc", [(0, 3)]), [])

    def test_une_suite_coupee_par_un_masque_ne_compte_pas(self):
        # 3 + 3 chiffres visibles de part et d'autre d'un masque : pas 4 d'affilée
        segs = b.restes("1 2 3 XXXX 4 5 6", [(6, 10)])
        self.assertFalse(b.identifiant_en_clair("1 2 3 9 4 5 6", segs))
        self.assertTrue(b.identifiant_en_clair("1 2 3 9 4 5 6", ["1 2 3 9"]))

    def test_mots_nombres_et_chiffres_equivalents(self):
        self.assertTrue(b.identifiant_en_clair("2 4 3 1 5", ["deux quatre trois un"]))

    def test_particules_et_mots_courts_ignores(self):
        self.assertEqual(b.mots_nom("Étienne de la Fontaine"), ["etienne", "fontaine"])
        self.assertEqual(b.mots_nom("Li Yu"), [])

    def test_accents_et_casse_ignores(self):
        self.assertEqual(b.nom_en_clair("Hélène Müller", ["hélène seule"]), (True, True))


@unittest.skipIf(os.name == "nt", "faux moteur écrit en shell")
class MoteurReel(Cadre):
    """Le chemin sous-processus de WhisperCpp, avec un faux exécutable."""

    def faux_moteur(self, corps):
        chemin = os.path.join(self.tmp.name, "faux-whisper")
        with open(chemin, "w") as f:
            f.write("#!/bin/sh\n" + corps + "\n")
        os.chmod(chemin, 0o755)
        return chemin

    def test_texte_duree_memoire_et_arguments(self):
        moteur = self.faux_moteur('echo "$@" > /dev/null; echo "  bonjour   le monde  "')
        wav = os.path.join(self.tmp.name, "a.wav")
        ecrire_wav(wav)
        t = b.WhisperCpp(moteur).transcrire(wav, {"chemin": self.modele, "arguments": ["-l", "fr"]})
        self.assertEqual(t.texte, "bonjour le monde")
        self.assertGreater(t.memoire_ko, 0)
        self.assertGreaterEqual(t.secondes, 0)

    def test_echec_du_moteur_est_un_refus(self):
        moteur = self.faux_moteur("exit 3")
        wav = os.path.join(self.tmp.name, "a.wav")
        ecrire_wav(wav)
        with self.assertRaises(b.Refus) as c:
            b.WhisperCpp(moteur).transcrire(wav, {"chemin": self.modele, "arguments": []})
        self.assertEqual(c.exception.code, "transcription_echouee")

    def test_moteur_d_empreinte_differente_refuse(self):
        self.manifeste(DOCS[:1])
        moteur = self.faux_moteur("echo x")
        a = self.args()
        a.moteur, a.moteur_sha256 = moteur, hashlib.sha256(b"autre").hexdigest()
        with self.assertRaises(b.Refus) as c:
            b.lancer(a)
        self.assertEqual(c.exception.code, "moteur_non_conforme")


class Reseau(unittest.TestCase):
    def tearDown(self):
        b.debloquer_reseau()

    def test_les_connexions_python_sont_bloquees(self):
        b.bloquer_reseau()
        with self.assertRaises(RuntimeError):
            socket.create_connection(("127.0.0.1", 9))
        with self.assertRaises(RuntimeError):
            socket.getaddrinfo("example.org", 80)
        with socket.socket() as sock, self.assertRaises(RuntimeError):
            sock.connect(("127.0.0.1", 9))
        b.debloquer_reseau()
        with self.assertRaises(OSError):  # rétabli : la vraie erreur de connexion refusée
            socket.create_connection(("127.0.0.1", 9), timeout=1)

    def test_le_script_n_importe_aucune_bibliotheque_reseau(self):
        with open(b.__file__, encoding="utf-8") as f:
            source = f.read()
        interdits = ("urllib", "http", "requests", "ftplib", "smtplib", "telnetlib",
                     "ssl", "websocket", "asyncio", "xmlrpc")
        importes = set(re.findall(r"^\s*(?:import|from)\s+([A-Za-z_][\w]*)", source, re.M))
        self.assertEqual(importes & set(interdits), set())


if __name__ == "__main__":
    unittest.main()
