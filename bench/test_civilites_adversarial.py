"""Annotation de la civilité dans le corpus adversarial (P2-350, 3/12/2026).

Décision du 30 novembre (point 24) : la civilité de genre (« M. », « Mme »,
« Mlle », « Monsieur », « Madame », « Mademoiselle ») est masquée avec le nom ;
les titres professionnels (« Dr », « Pr », « Me ») restent en clair. Le corpus
adversarial annotait « Madame Prénom Nom » en excluant la civilité dans les
documents de la variante 1 (65 sur 400) et en l'incluant partout ailleurs
(118) : la même mention comptait donc juste ou fausse selon le gabarit.

Le texte des documents ne change pas (même tirage, même empreinte) : seule la
borne de début de l'annotation recule de la civilité. Corpus de la racine du
dépôt, graine 42. Données synthétiques.
"""

import hashlib
import json
import random
import re
import unittest

import generate_corpus_flou as g

CIVILITE_DEVANT = re.compile(r"(?:Madame|Mademoiselle|Mme|Monsieur|M\.)\s$")
CIVILITE_AU_DEBUT = re.compile(r"^(?:Madame|Mademoiselle|Mme|Monsieur|M\.)\s")
TITRE_PRO = re.compile(r"^(?:Dr|Pr|Me)\.?\s")

# Empreinte du texte des 400 documents adversariaux, graine 42, mesurée avant
# la correction : la correction n'y touche pas.
EMPREINTE_TEXTES = "8fceacf1083e2545999dcb09e491b824b578665f80a2a90ceb9f8723243f5249"
NOMS_ANNOTES = 594


def corpus_adversarial(n=400, graine=42):
    rng = random.Random(f"{graine}:adversarial")
    return [g.doc_adversarial(rng).build(i) for i in range(n)]


class CivilitesAdversarial(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = corpus_adversarial()

    def noms(self):
        for d in self.docs:
            for e in d["entities"]:
                if e["type"] == "nom":
                    yield d["text"], e

    def test_aucune_civilite_de_genre_laissee_hors_de_l_annotation(self):
        hors = [1 for t, e in self.noms()
                if CIVILITE_DEVANT.search(t[:e["start"]])]
        self.assertEqual(len(hors), 0,
                         f"{len(hors)} annotations « nom » excluent la civilité")

    def test_183_annotations_incluent_la_civilite(self):
        # 118 déjà conformes + 65 corrigées.
        incluses = [1 for t, e in self.noms()
                    if CIVILITE_AU_DEBUT.match(t[e["start"]:e["end"]])]
        self.assertEqual(len(incluses), 118 + 65)

    def test_le_texte_et_le_nombre_d_annotations_ne_changent_pas(self):
        texte = "\n".join(d["text"] for d in self.docs)
        self.assertEqual(hashlib.sha256(texte.encode()).hexdigest(),
                         EMPREINTE_TEXTES)
        self.assertEqual(sum(1 for _ in self.noms()), NOMS_ANNOTES)

    def test_aucun_titre_professionnel_dans_une_annotation(self):
        titres = [1 for t, e in self.noms()
                  if TITRE_PRO.match(t[e["start"]:e["end"]])]
        self.assertEqual(titres, [])

    def test_les_bornes_restent_dans_le_texte_et_les_types_inchanges(self):
        for d in self.docs:
            for e in d["entities"]:
                self.assertTrue(0 <= e["start"] < e["end"] <= len(d["text"]))
                self.assertIn(e["type"], {
                    "nom", "adresse", "telephone", "email",
                    "date_naissance", "etablissement"})

    def test_les_autres_corpus_du_generateur_ne_changent_pas(self):
        # realiste et temoin : mêmes empreintes qu'avant la correction.
        # realiste : 46c9... depuis P2-355 (titres professionnels sortis de
        # l'annotation, texte inchange : `test_titres_realiste.py`).
        attendu = {"realiste": "46c9dbd63244a0ff", "temoin": "9666acd3e4ed1f33"}
        for nom, usine in (("realiste", g.doc_realiste),
                           ("temoin", g.doc_temoin)):
            rng = random.Random(f"42:{nom}")
            docs = [usine(rng).build(i) for i in range(400)]
            h = hashlib.sha256(
                json.dumps(docs, sort_keys=True).encode()).hexdigest()[:16]
            self.assertEqual(h, attendu[nom], nom)


if __name__ == "__main__":
    unittest.main()
