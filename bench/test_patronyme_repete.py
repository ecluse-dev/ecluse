"""Tests de generate_corpus_patronyme_repete.py et score_patronyme_repete.py (P2-394)."""

import os
import subprocess
import sys
import tempfile
import unittest

import score_patronyme_repete as sc

ICI = os.path.dirname(os.path.abspath(__file__))


def doc(a, b, groupe="meme_personne", noms=("Verdier",)):
    texte = f"{a}. Puis {b}."
    s2 = len(a) + len(". Puis ")
    return {"id": "x", "text": texte, "groupe": groupe, "famille": "f",
            "casse": "capitales", "suite": "point", "noms": list(noms),
            "mentions": [{"forme": "a", "personne": 0, "start": 0, "end": len(a)},
                         {"forme": "b", "personne": 0, "start": s2,
                          "end": s2 + len(b)}]}


def sortie(d, masque, restaure, jetons):
    """`jetons` : un jeton par mention, posé sur toute la mention."""
    ents = [{"type": "nom", "start": m["start"], "end": m["end"], "jeton": j}
            for m, j in zip(d["mentions"], jetons)]
    return {"id": d["id"], "masque": masque, "restaure": restaure, "entites": ents}


class Natures(unittest.TestCase):
    def test_mot_perdu(self):
        self.assertEqual(sc.natures("VERDIER. Mme VERDIER.", "VERDIER. VERDIER."),
                         {"mot_perdu"})

    def test_mot_double(self):
        self.assertEqual(
            sc.natures("Claire MAS. MAS.", "Claire MAS. Claire MAS."),
            {"mot_double"})

    def test_jeton_laisse_et_identique(self):
        self.assertIn("jeton_laisse", sc.natures("a b", "a [NOM_1]"))
        self.assertEqual(sc.natures("a b", "a b"), set())

    def test_autre_ecriture(self):
        self.assertEqual(sc.natures("Dupont Jean", "Jean Dupont"),
                         {"autre_ecriture"})


class Etapes(unittest.TestCase):
    def test_fusion_ecritures(self):
        d = doc("VERDIER", "Mme VERDIER")
        s = sortie(d, "[NOM_1]. Puis [NOM_1].", "VERDIER. Puis VERDIER.",
                   ["[NOM_1]", "[NOM_1]"])
        self.assertEqual(sc.classe(d, s), "faux")
        self.assertEqual(sc.etape(d, s), "fusion_ecritures")

    def test_fusion_personnes(self):
        d = doc("Claire MAS", "MAS", groupe="homonymes", noms=("Mas",))
        s = sortie(d, "[NOM_1]. Puis [NOM_1].", "Claire MAS. Puis Claire MAS.",
                   ["[NOM_1]", "[NOM_1]"])
        self.assertEqual(sc.etape(d, s), "fusion_personnes")

    def test_detection_et_exact(self):
        d = doc("VERDIER", "VERDIER")
        s = {"id": "x", "masque": "[NOM_1]. Puis VERDIER.", "restaure": d["text"],
             "entites": [{"type": "nom", "start": 0, "end": 7, "jeton": "[NOM_1]"}]}
        self.assertEqual(sc.classe(d, s), "exact")
        self.assertEqual(sc.etape(d, s), "detection")

    def test_jeton_a_variante_reconnu(self):
        """P2-400 : `[NOM_1.2]` est un jeton ; sans cela l'étape et la lecture
        seraient comptées sur un texte sans jeton."""
        self.assertTrue(sc.JETON.search("a [NOM_1.2] b"))
        self.assertEqual(sc.base_du_jeton("[NOM_1.2]"), "NOM_1")
        self.assertEqual(sc.base_du_jeton("[NOM_1]"), "NOM_1")
        self.assertIsNone(sc.base_du_jeton("NOM_1.2"))
        d = doc("VERDIER", "Mme VERDIER")
        s = sortie(d, "[NOM_1]. Puis [NOM_1.2].", d["text"],
                   ["[NOM_1]", "[NOM_1.2]"])
        self.assertEqual(sc.classe(d, s), "exact")
        self.assertTrue(sc.lecture_fusionnee(d, s))
        self.assertEqual(sc.etape(d, s), "autre")

    def test_deux_numeros_pas_de_lecture_fusionnee(self):
        d = doc("Claire MAS", "Pierre MAS", groupe="homonymes", noms=("Mas",))
        s = sortie(d, "[NOM_1]. Puis [NOM_2].", d["text"],
                   ["[NOM_1]", "[NOM_2]"])
        self.assertFalse(sc.lecture_fusionnee(d, s))

    def test_refuse_compte_a_part(self):
        d = doc("VERDIER", "VERDIER")
        self.assertEqual(sc.classe(d, {"id": "x", "refuse": True}), "refuse")


class Generateur(unittest.TestCase):
    def test_reproductible_positions_et_effectifs(self):
        with tempfile.TemporaryDirectory() as t:
            textes = []
            for i in (1, 2):
                out = os.path.join(t, f"c{i}.jsonl")
                subprocess.run([sys.executable,
                                os.path.join(ICI, "generate_corpus_patronyme_repete.py"),
                                "--seed", "42", "--out", out],
                               check=True, capture_output=True)
                textes.append(open(out, encoding="utf-8").read())
            self.assertEqual(textes[0], textes[1])
            docs = sc.lire(os.path.join(t, "c1.jsonl"))
        self.assertEqual(len(docs), 648)
        for d in docs:
            self.assertEqual(len(d["mentions"]), 2)
            for m in d["mentions"]:
                mention = d["text"][m["start"]:m["end"]]
                self.assertTrue(
                    any(n.lower() in mention.lower() for n in d["noms"]), d["id"])
        groupes = {d["groupe"] for d in docs}
        self.assertEqual(groupes, {"meme_personne", "homonymes", "deux_noms"})
        ids = [d["id"] for d in docs]
        self.assertEqual(len(ids), len(set(ids)))


if __name__ == "__main__":
    unittest.main()
