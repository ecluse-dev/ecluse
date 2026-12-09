import os
import tempfile
import unittest
import zipfile

import analyse_tableaux_dates as a
import generate_corpus_tableaux_dates as g


class TestTableauxDates(unittest.TestCase):
    def test_construire_reproductible_et_docx_valide(self):
        with tempfile.TemporaryDirectory() as t1, \
                tempfile.TemporaryDirectory() as t2:
            m1 = g.construire(2, 42, t1)
            m2 = g.construire(2, 42, t2)
            self.assertEqual(len(m1), (3 * 2 + 2) * 4)
            self.assertEqual([e["dates"] for e in m1],
                             [e["dates"] for e in m2])
            d = next(e for e in m1 if e["format"] == "docx")
            with zipfile.ZipFile(d["fichier"]) as z:
                xml = z.read("word/document.xml").decode()
            for date in d["dates"]:
                self.assertIn(date, xml)
            self.assertEqual(os.path.basename(d["fichier"])[-5:], ".docx")

    def test_clair_partiel_refus(self):
        man = [{"id": "1", "groupe": "colonne_nue", "format": "csv",
                "dates": ["17/05/2024", "2024-01-02"]},
               {"id": "2", "groupe": "colonne_nue", "format": "docx",
                "dates": ["2024-01-02"]}]
        sor = [{"id": "1", "ingest": "17/[TELEPHONE_1] 2024-01-02",
                "brut": "[DATE] [DATE]"},
               {"id": "2", "refus": "x"}]
        c = a.analyse(man, sor)
        k = c[("colonne_nue", "csv", "ingest")]
        self.assertEqual((k["clair"], k["partiel"], k["dates"]), (1, 1, 2))
        self.assertEqual(c[("colonne_nue", "docx", "ingest")]["refus"], 1)
        self.assertEqual(c[("colonne_nue", "csv", "brut")]["clair"], 0)


if __name__ == "__main__":
    unittest.main()
