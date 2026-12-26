import unittest

import generate_corpus_travail_neuf as neuf
import generate_corpus_travail_neuf_2 as neuf_2
import generate_corpus_travail_neuf_3 as neuf_3


class TestCorpusNeuf3(unittest.TestCase):
    def test_volume_cinq_metiers(self):
        docs = neuf_3.documents()
        self.assertEqual(len(docs), 300)
        metiers = [d["genre"] for d in docs]
        self.assertEqual(sorted(metiers.count(m) for m in set(metiers)), [60] * 5)

    def test_textes_distincts_et_neufs(self):
        textes = [t for _, _, t in neuf_3.TEXTES]
        self.assertEqual(len(textes), len(set(textes)))
        anciens = {t for _, _, t in neuf.TEXTES + neuf_2.TEXTES}
        self.assertFalse(set(textes) & anciens)

    def test_positions(self):
        for d in neuf_3.documents():
            self.assertNotIn("{", d["text"])
            for debut, fin in d["personnes"]:
                self.assertTrue(d["text"][debut:fin].strip())


if __name__ == "__main__":
    unittest.main()
