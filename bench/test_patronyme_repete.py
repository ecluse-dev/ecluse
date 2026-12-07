"""Tests de generate_corpus_patronyme_repete.py et score_patronyme_repete.py (P2-394)."""

import contextlib
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest

import generate_corpus_patronyme_repete as gen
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


# ---------------------------------------------------------------------------
# Corpus étendu (P2-426)
# ---------------------------------------------------------------------------

# Cas de la sonde sur #758 (2e rapport) à reproduire : les six « liaisons
# dégradées » du 1er passage, les 14 du 2e, les 9 corrections perdues.
SONDE_DEGRADEES = {"D01", "D02", "D03", "D04", "B04", "B05",
                   "A30", "X03", "N04", "A05", "X07", "A31", "N20", "X06",
                   "N46", "N10", "N28", "X05", "B15", "X08"}
SONDE_PERDUES = {"A15", "A16", "A18", "N11", "N14", "N45", "X01", "X09", "X10"}


def ment(texte_total, sous, personne, role, nom=None, prenom=None):
    a = texte_total.index(sous)
    return {"personne": personne, "role": role, "nom": nom, "prenom": prenom,
            "start": a, "end": a + len(sous)}


def ent(debut, fin, jeton, type_="nom"):
    return {"type": type_, "start": debut, "end": fin, "jeton": jeton}


def doc_e(texte, mentions, indet=(), sonde=()):
    return {"id": "e", "text": texte, "groupe": "etendu", "famille": "f",
            "variante": "v", "casse": "capitales", "nom1_type": "ordinaire",
            "sonde": list(sonde), "mentions": mentions, "indet": list(indet)}


def sortie_e(d, jetons, restaure=None):
    """`jetons` : un jeton par mention (None : mention non masquée)."""
    ents = [ent(m["start"], m["end"], j) for m, j in zip(d["mentions"], jetons)
            if j]
    return {"id": d["id"], "masque": "", "restaure": restaure or d["text"],
            "entites": ents}


class EvaluationEtendue(unittest.TestCase):
    T = "AA est venue. AA, PP est suivi."

    def doc(self, indet=()):
        ms = [ment(self.T, "AA", 0, "patronyme", nom="AA"),
              ment(self.T, "AA, PP", 1, "complet", nom="AA", prenom="PP")]
        # le premier « AA » est à l'indice 0, le second est dans « AA, PP »
        return doc_e(self.T, ms, indet)

    def test_liaison_a_tort(self):
        d = self.doc()
        ev = sc.evalue_etendu(d, sortie_e(d, ["[NOM_1]", "[NOM_1.2]"]))
        self.assertEqual(ev["liaisons"], {(0, 1)})
        self.assertEqual(ev["separations"], set())

    def test_pas_de_liaison_si_numeros_distincts(self):
        d = self.doc()
        ev = sc.evalue_etendu(d, sortie_e(d, ["[NOM_1]", "[NOM_2]"]))
        self.assertEqual(ev["liaisons"], set())
        self.assertEqual(ev["liens"], set())

    def test_paire_indeterminee_non_notee_mais_comptee_comme_lien(self):
        d = self.doc(indet=[[0, 1]])
        ev = sc.evalue_etendu(d, sortie_e(d, ["[NOM_1]", "[NOM_1.2]"]))
        self.assertEqual(ev["liaisons"], set())
        self.assertEqual(ev["liens"], {(0, 1)})

    def test_separation_a_tort_et_roles_incompatibles(self):
        t = "AA, PP revient. PP part."
        ms = [ment(t, "AA", 0, "patronyme", nom="AA"),
              ment(t, "PP", 0, "prenom", prenom="PP")]
        d = doc_e(t, ms)
        # patronyme et prénom d'une même personne : deux jetons, c'est normal
        ev = sc.evalue_etendu(d, sortie_e(d, ["[NOM_1]", "[NOM_2]"]))
        self.assertEqual(ev["separations"], set())
        ms2 = [ment(t, "PP", 0, "prenom", prenom="PP"),
               {**ment(t, "PP part", 0, "prenom", prenom="PP"),
                "start": t.rindex("PP"), "end": t.rindex("PP") + 2}]
        d2 = doc_e(t, ms2)
        ev2 = sc.evalue_etendu(d2, sortie_e(d2, ["[NOM_1]", "[NOM_2]"]))
        self.assertEqual(ev2["separations"], {(0, 1)})

    def test_en_clair_restauration_et_initiale(self):
        t = "DUVAL est venue. DUVAL part."
        ms = [ment(t, "DUVAL", 0, "patronyme", nom="DUVAL"),
              {**ment(t, "DUVAL", 0, "patronyme", nom="DUVAL"),
               "start": t.rindex("DUVAL"), "end": t.rindex("DUVAL") + 5}]
        d = doc_e(t, ms)
        ev = sc.evalue_etendu(d, sortie_e(d, ["[NOM_1]", None],
                                          restaure="autre"))
        self.assertEqual(ev["nom_clair"], 1)
        self.assertTrue(ev["faux"])
        ms = [ment(self.T, "AA", 0, "patronyme", nom="A.")]
        d2 = doc_e(self.T, ms)
        ev2 = sc.evalue_etendu(d2, sortie_e(d2, [None]))
        self.assertEqual(ev2["nom_clair"], 0, "une initiale n'est pas contrôlée")

    def test_refus(self):
        d = self.doc()
        self.assertTrue(sc.evalue_etendu(d, {"id": "e", "refuse": True})["refuse"])

    def test_statut_degrade_corrige_mixte(self):
        d = self.doc()
        liees = sc.evalue_etendu(d, sortie_e(d, ["[NOM_1]", "[NOM_1.2]"]))
        sep = sc.evalue_etendu(d, sortie_e(d, ["[NOM_1]", "[NOM_2]"]))
        self.assertEqual(sc._statut(sep, liees), "degrade")
        self.assertEqual(sc._statut(liees, sep), "corrige")
        self.assertEqual(sc._statut(liees, liees), "identique")

    def test_sortie_sans_aucun_texte(self):
        d = self.doc()
        d["text"] = self.T
        a = sortie_e(d, ["[NOM_1]", "[NOM_1.2]"])
        b = sortie_e(d, ["[NOM_1]", "[NOM_2]"])
        tampon = io.StringIO()
        with contextlib.redirect_stdout(tampon):
            sc.synthese_etendue([d], {"e": a})
            sc.comparaison([d], {"e": a}, {"e": b})
        sortie = tampon.getvalue()
        for mot in ("est venue", "est suivi", "PP"):
            self.assertNotIn(mot, sortie)


class CorpusEtendu(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = gen.construit_etendu(42)

    def test_reproductible_et_ids_uniques(self):
        self.assertEqual(self.docs, gen.construit_etendu(42))
        ids = [d["id"] for d in self.docs]
        self.assertEqual(len(ids), len(set(ids)))
        self.assertEqual(len(self.docs), 259)

    def test_cas_de_la_sonde_tous_couverts(self):
        couverts = {i for d in self.docs for i in d["sonde"]}
        self.assertFalse((SONDE_DEGRADEES | SONDE_PERDUES) - couverts,
                         sorted((SONDE_DEGRADEES | SONDE_PERDUES) - couverts))

    def test_positions_et_champs(self):
        for d in self.docs:
            self.assertEqual(d["groupe"], "etendu")
            personnes = {m["personne"] for m in d["mentions"]}
            for a, b in d.get("indet", []):
                self.assertIn(a, personnes, d["id"])
                self.assertIn(b, personnes, d["id"])
            for m in d["mentions"]:
                t = d["text"][m["start"]:m["end"]]
                self.assertIn(m["role"], ("patronyme", "prenom", "complet"))
                for mot in (m["nom"], m["prenom"]):
                    if mot:
                        self.assertIn(mot.lower(), t.lower(), d["id"])
            # les mentions ne se chevauchent pas
            ordonnees = sorted(d["mentions"], key=lambda m: m["start"])
            for x, y in zip(ordonnees, ordonnees[1:]):
                self.assertLessEqual(x["end"], y["start"], d["id"])

    def test_le_sigle_figure_dans_chaque_casse_des_mentions_coupees(self):
        for casse in ("capitales", "mixte"):
            self.assertTrue(any(
                d["famille"] == "mention_coupee" and d["casse"] == casse
                and d["nom1_type"] == "sigle" for d in self.docs), casse)

    def test_le_corpus_d_origine_est_inchange(self):
        self.assertEqual(len(gen.construit(42, 2)), 648)

    def test_noms_inventes_seulement(self):
        interdits = {"Dupont", "Martin Dupont"}
        for d in self.docs:
            self.assertFalse(any(x in d["text"] for x in interdits))


if __name__ == "__main__":
    unittest.main()
