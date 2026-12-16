"""Tests de l'outil P2-656 (protocole P2-399 § 5). Aucun réseau : les
fournisseurs réels sont exercés avec une fonction d'envoi simulée, et le
protocole complet est rejoué contre le LLM simulé local."""

import json
import os
import shutil
import subprocess
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))

import protocole_variantes_llm as p  # noqa: E402

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLE = "sk-test-CANARI-0000"


def _docs():
    docs = []
    for i in range(100):
        docs.append({"id": f"e{i:03}", "famille": "ecritures_differentes",
                     "text": "x"})
    for i in range(50):
        docs.append({"id": f"d{i:03}", "famille": "deux_personnes_meme_nom",
                     "text": "x"})
    docs.append({"id": "z", "famille": "meme_ecriture", "text": "x"})
    return docs


def _cas(reponse, restaure, rapport=(), variantes=("[NOM_1.2]",)):
    return {"reponse": reponse, "restaure": restaure, "rapport": list(rapport),
            "variantes": list(variantes), "types": ["NOM"], "condition": "a"}


class SelectionTest(unittest.TestCase):
    def test_72_et_36_tries_et_deterministes(self):
        s = p.selection(_docs(), 42)
        self.assertEqual(len(s), 108)
        familles = [d["famille"] for d in s]
        self.assertEqual(familles.count("ecritures_differentes"), 72)
        self.assertEqual(familles.count("deux_personnes_meme_nom"), 36)
        self.assertEqual([d["id"] for d in s], sorted(d["id"] for d in s))
        self.assertEqual(s, p.selection(_docs(), 42))
        self.assertNotEqual(s, p.selection(_docs(), 7))

    def test_corpus_trop_petit_refuse(self):
        with self.assertRaises(p.ErreurBanc):
            p.selection(_docs()[:10], 42)


class PromptTest(unittest.TestCase):
    def test_phrase_variante_seulement_en_b(self):
        for c in "ac":
            self.assertNotIn("[NOM_1.2] désigne", p.prompt(c, "T"))
        self.assertIn(p.PHRASE_VARIANTE, p.prompt("b", "T"))
        self.assertTrue(p.prompt("a", "M. [NOM_1]").endswith("\n\nM. [NOM_1]"))

    def test_simule_point(self):
        conf = p.configuration({"ECLUSE_BANC_LLM": "simule-point"})
        r = p.appelle(conf, p.prompt("a", "[NOM_1] et [NOM_1.2]"))
        self.assertEqual(r, "[NOM_1] et [NOM_12]")
        conf = p.configuration({"ECLUSE_BANC_LLM": "simule"})
        self.assertEqual(p.appelle(conf, p.prompt("b", "[NOM_1.2]")),
                         "[NOM_1.2]")


class ConfigurationTest(unittest.TestCase):
    def _refus(self, env):
        with self.assertRaises(p.ErreurBanc) as e:
            p.configuration(env)
        self.assertNotIn(CLE, str(e.exception))

    def test_refus_explicites(self):
        self._refus({})
        self._refus({"ECLUSE_BANC_LLM": "inconnu"})
        self._refus({"ECLUSE_BANC_LLM": "anthropic", "ANTHROPIC_API_KEY": CLE})
        self._refus({"ECLUSE_BANC_LLM": "openai", "ECLUSE_BANC_MODELE": "m"})
        self._refus({"ECLUSE_BANC_LLM": "simule",
                     "ECLUSE_BANC_TEMPERATURE": "chaud"})

    def test_cle_jamais_en_clair_hors_machine(self):
        self._refus({"ECLUSE_BANC_LLM": "openai", "ECLUSE_BANC_MODELE": "m",
                     "OPENAI_API_KEY": CLE,
                     "ECLUSE_BANC_URL": "http://exemple.invalid/v1"})
        self._refus({"ECLUSE_BANC_LLM": "openai", "ECLUSE_BANC_MODELE": "m",
                     "OPENAI_API_KEY": CLE,
                     "ECLUSE_BANC_URL": f"https://u:{CLE}@exemple.invalid"})

    def test_ollama_local_sans_cle(self):
        conf = p.configuration({"ECLUSE_BANC_LLM": "ollama",
                                "ECLUSE_BANC_MODELE": "m"})
        url, entetes, _ = p.requete(conf, "t")
        self.assertEqual(url, "http://localhost:11434/v1/chat/completions")
        self.assertEqual(entetes, {})


class FournisseursTest(unittest.TestCase):
    """Requête construite et réponse lue, avec un envoi simulé."""

    REPONSES = {
        "anthropic": {"content": [{"type": "text", "text": "R [NOM_1.2]"}]},
        "openai": {"choices": [{"message": {"content": "R [NOM_1.2]"}}]},
        "gemini": {"candidates": [{"content": {"parts": [
            {"text": "R [NOM_1.2]"}]}}]},
    }

    def _conf(self, nom):
        var = p.FOURNISSEURS[nom][0]
        return p.configuration({"ECLUSE_BANC_LLM": nom,
                                "ECLUSE_BANC_MODELE": "modele-x",
                                "ECLUSE_BANC_TEMPERATURE": "0", var: CLE})

    def test_aller_retour_par_fournisseur(self):
        for nom, reponse in self.REPONSES.items():
            envois = []

            def post(url, entetes, corps, reponse=reponse, envois=envois):
                envois.append((url, entetes, corps))
                return reponse

            texte = p.prompt("a", "M. [NOM_1.2]")
            self.assertEqual(p.appelle(self._conf(nom), texte, post),
                             "R [NOM_1.2]", nom)
            url, entetes, corps = envois[0]
            self.assertTrue(url.startswith("https://"), nom)
            self.assertIn(CLE, " ".join(entetes.values()), nom)
            self.assertIn(json.dumps(texte), json.dumps(corps), nom)
            self.assertNotIn(CLE, str(corps), nom)
            self.assertIn("0.0", str(corps), nom)  # température transmise

    def test_forme_inattendue_refusee_sans_echo(self):
        for nom in self.REPONSES:
            for objet in ({}, {"content": [{"type": "text", "text": 3}]},
                          {"choices": []}, {"candidates": "x"}, []):
                with self.assertRaises(p.ErreurBanc) as e:
                    p.appelle(self._conf(nom), "t",
                              lambda *_, o=objet: o)
                self.assertNotIn(CLE, str(e.exception))
                self.assertNotIn("text", str(e.exception))


class ClasseTest(unittest.TestCase):
    def test_exacte(self):
        self.assertEqual(p.classe(_cas("[NOM_1] [NOM_1.2]", "Valmont VALMONT")),
                         "exacte")

    def test_signalee(self):
        self.assertEqual(
            p.classe(_cas("[NOM_12]", "[NOM_12]",
                          rapport=[{"type": "NOM", "numero": "12"}])),
            "signalee")

    def test_fausse_si_forme_non_signalee(self):
        for reste in ("[NOM 1. 2]", "nom_1.2", "[nom_12]", "[NOM_1,2]"):
            self.assertEqual(p.classe(_cas(reste, reste)), "fausse", reste)

    def test_texte_ordinaire_pas_compte(self):
        self.assertEqual(
            p.classe(_cas("[NOM_1.2] nom 12", "VALMONT nom 12")), "exacte")

    def test_variante_absente(self):
        self.assertEqual(p.classe(_cas("[NOM_1]", "Valmont")),
                         "variante_absente")

    def test_tableau(self):
        t = p.tableau([_cas("[NOM_1.2]", "V"), _cas("[NOM_1]", "V")],
                      {"llm": "simule", "modele": "simule",
                       "temperature": None, "repetitions": 1})
        self.assertIn("| a | 2 | 1 | 0 | 0 | 1 | 1/2 |", t)
        self.assertIn("| b | 0 | 0 | 0 | 0 | 0 | — |", t)


DART = shutil.which("dart") or (
    "/opt/dart-sdk/bin/dart" if os.path.exists("/opt/dart-sdk/bin/dart")
    else None)
CONFIG = os.path.join(RACINE, ".dart_tool", "package_config.json")


@unittest.skipUnless(DART and os.path.exists(CONFIG),
                     "Dart ou melos bootstrap absent")
class ProtocoleCompletTest(unittest.TestCase):
    """Protocole rejoué de bout en bout contre le LLM simulé, sans réseau."""

    def _lance(self, llm):
        env = {k: v for k, v in os.environ.items()
               if not k.endswith("_API_KEY")}
        env["ECLUSE_BANC_LLM"] = llm
        r = subprocess.run(["bash", "bench/protocole_variantes_llm.sh", "1"],
                           cwd=RACINE, env=env, capture_output=True,
                           text=True, timeout=600, check=False)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return r.stdout

    def test_recopie_fidele_toute_exacte(self):
        out = self._lance("simule")
        for c in "abc":
            self.assertRegex(out, rf"\| {c} \| 108 \| 108 \| 0 \| 0 \| 0 \|")

    def test_point_perdu_signale_jamais_faux(self):
        out = self._lance("simule-point")
        for c in "ab":
            ligne = next(l for l in out.splitlines() if l.startswith(f"| {c} "))
            cellules = [x.strip() for x in ligne.strip("|").split("|")]
            self.assertEqual(cellules[4], "0", ligne)  # aucune fausse
            self.assertGreater(int(cellules[3]), 0, ligne)  # signalées
            self.assertTrue(cellules[6].startswith("0/"), ligne)
        self.assertRegex(out, r"\| c \| 108 \| 108 \| 0 \| 0 \| 0 \|")


if __name__ == "__main__":
    unittest.main()
