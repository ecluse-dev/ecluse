"""Titres professionnels hors annotation, corpus realiste (P2-355, 3/12/2026).

Décision du 30 novembre : les titres professionnels (« Dr », « Pr », « Me »)
restent en clair, seule la civilité de genre est masquée avec le nom. Le
gabarit « note de transmission » du corpus realiste annotait « Dr Nom » en
incluant le titre (78 cas sur 400 documents : 32 « Pr », 25 « Dr », 21 « Me »),
ce qui faisait compter faux un nom correctement masqué. Comme P2-350 pour les
civilités : le texte ne change pas (même empreinte), seule la borne de début
recule. Corpus de la racine du dépôt, graine 42. Données synthétiques.
"""

import hashlib
import random
import re
import unittest

import generate_corpus_flou as g

TITRE_PRO = re.compile(r"^(?:Dr|Pr|Me)\.?\s")
TITRE_DEVANT = re.compile(r"(?:Dr|Pr|Me)\.?\s$")
EMPREINTE_TEXTES = "9bd04ef7dcdaebdaab371bd272d4e26a371c7835c64f771436791e38505654e7"
NOMS_ANNOTES = 479


def corpus_realiste(n=400, graine=42):
    rng = random.Random(f"{graine}:realiste")
    return [g.doc_realiste(rng).build(i) for i in range(n)]


class TitresRealiste(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = corpus_realiste()

    def noms(self):
        for d in self.docs:
            for e in d["entities"]:
                if e["type"] == "nom":
                    yield d["text"], e

    def test_aucun_titre_professionnel_dans_une_annotation(self):
        titres = [1 for t, e in self.noms()
                  if TITRE_PRO.match(t[e["start"]:e["end"]])]
        self.assertEqual(len(titres), 0,
                         f"{len(titres)} annotations incluent un titre")

    def test_les_78_titres_sont_devant_l_annotation(self):
        devant = [1 for t, e in self.noms()
                  if TITRE_DEVANT.search(t[:e["start"]])]
        self.assertEqual(len(devant), 78)

    def test_le_texte_et_le_nombre_d_annotations_ne_changent_pas(self):
        texte = "\n".join(d["text"] for d in self.docs)
        self.assertEqual(hashlib.sha256(texte.encode()).hexdigest(),
                         EMPREINTE_TEXTES)
        self.assertEqual(sum(1 for _ in self.noms()), NOMS_ANNOTES)

    def test_bornes_dans_le_texte(self):
        for d in self.docs:
            for e in d["entities"]:
                self.assertTrue(0 <= e["start"] < e["end"] <= len(d["text"]))


if __name__ == "__main__":
    unittest.main()
