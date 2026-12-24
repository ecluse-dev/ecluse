import unittest

import generate_corpus_travail_neuf as neuf
import generate_corpus_travail_neuf_2 as neuf_2


class TestCorpusNeuf2(unittest.TestCase):
    def test_volume_et_un_tiers_avec_personne(self):
        docs = neuf_2.documents()
        self.assertGreaterEqual(len(docs), 600)
        avec = sum(bool(d["personnes"]) for d in docs)
        self.assertTrue(0.3 <= avec / len(docs) <= 0.45)

    def test_textes_distincts_et_neufs(self):
        textes = [t for _, _, t in neuf_2.TEXTES]
        self.assertEqual(len(textes), len(set(textes)))
        self.assertFalse(set(textes) & {t for _, _, t in neuf.TEXTES})

    def test_positions(self):
        for d in neuf_2.documents():
            self.assertNotIn("{", d["text"])
            for debut, fin in d["personnes"]:
                self.assertTrue(d["text"][debut:fin].strip())


if __name__ == "__main__":
    unittest.main()
