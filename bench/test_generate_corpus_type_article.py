"""Tests de `generate_corpus_type_article.py` (P2-951)."""

import re
import unittest

import generate_corpus_type_article as g


class CorpusTypeArticleTest(unittest.TestCase):
    def test_reproductible_et_graine_qui_ne_change_que_l_ordre(self):
        self.assertEqual(g.generer(42), g.generer(42))
        a, b = g.generer(42), g.generer(7)
        self.assertNotEqual(a, b)
        self.assertEqual(sorted(d["text"] for d in a),
                         sorted(d["text"] for d in b))

    def test_volume_et_phrases_distinctes(self):
        self.assertEqual(len(g.PHRASES), 12)
        toutes = [p for ps in g.PHRASES.values() for p in ps]
        self.assertGreaterEqual(len(toutes), 200)
        self.assertEqual(len(set(toutes)), len(toutes))
        for ps in g.PHRASES.values():
            self.assertEqual(len(ps), 20)

    def test_zone_est_type_article_nom(self):
        for d in g.generer(42):
            a, b = d["zone"]
            zone = d["text"][a:b]
            motif = (re.escape(d["type"])
                     + r" (?:(?:le|la|les|un|une|des) |l')([\w-]+)")
            trouve = re.fullmatch(motif, zone)
            self.assertIsNotNone(trouve, zone)
            nom = trouve.group(1)
            self.assertEqual(nom[0].isupper(), d["casse"] == "majuscule", zone)
            self.assertNotRegex(d["text"], r"[\[\]*]")

    def test_les_deux_casses_ne_different_que_d_une_lettre(self):
        paires = {}
        for d in g.generer(42):
            paires.setdefault((d["type"], d["phrase"]), []).append(d["text"])
        for a, b in paires.values():
            self.assertEqual(len(a), len(b))
            self.assertEqual(sum(x != y for x, y in zip(a, b)), 1)

    def test_mesure_separe_la_zone_du_reste(self):
        docs = g.generer(42)
        spans = [{"id": d["id"], "defaut": []} for d in docs]
        d = docs[0]
        a, b = d["zone"]
        spans[0]["defaut"] = [["x", a, b], ["x", b, b + 1]]
        c = g.mesurer(docs, spans)[(d["type"], d["casse"])]
        self.assertEqual((c["n"], c["zone"], c["ailleurs"]), (20, 1, 1))
        self.assertIn("**Total**", g.tableau(g.mesurer(docs, spans)))
        with self.assertRaises(ValueError):
            g.mesurer(docs, spans[1:])

    def test_detail_nom_type_seul_et_debordement(self):
        docs = g.generer(42)
        spans = [{"id": d["id"], "defaut": []} for d in docs]
        a, b = docs[0]["zone"]
        spans[0]["defaut"] = [["x", a, a + len(docs[0]["type"])]]
        r = g.detailler(docs, spans)[docs[0]["casse"]]
        self.assertEqual((r["nom"], r["type_seul"], r["deborde"]), (0, 1, 0))
        spans[0]["defaut"] = [["x", a, b + 3]]
        r = g.detailler(docs, spans)[docs[0]["casse"]]
        self.assertEqual((r["nom"], r["type_seul"], r["car"]), (1, 0, 3))

    def test_corpus_positif_quarante_noms_par_type_et_par_casse(self):
        docs = g.positifs(42)
        self.assertEqual(len(set(g.NOMS_POSITIFS)), 40)
        self.assertEqual(len(docs), 3 * 40 * 3)
        for d in docs:
            a, b = d["zone"]
            article, nom = d["text"][a:b].split(" ", 1)
            self.assertIn(f"{article} {nom}".lower(), g.NOMS_POSITIFS)
            self.assertEqual(nom[0].isupper(), d["casse"] != "minuscule")
            self.assertEqual(d["text"].isupper(), d["casse"] == "capitales")

    def test_mesure_positive_entier_partie_clair(self):
        docs = g.positifs(42)
        spans = [{"id": d["id"], "defaut": []} for d in docs]
        (a, b), cle = docs[0]["zone"], (docs[0]["type"], docs[0]["casse"])
        spans[0]["defaut"] = [["x", a, b]]
        spans_partie = [["x", a, a + 1]]
        self.assertEqual(g.mesurer_positifs(docs, spans)[cle]["entier"], 1)
        spans[0]["defaut"] = spans_partie
        r = g.mesurer_positifs(docs, spans)[cle]
        self.assertEqual((r["entier"], r["partie"], r["clair"]), (0, 1, 39))


if __name__ == "__main__":
    unittest.main()
