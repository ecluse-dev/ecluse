import unittest

import mesure_inclusion_trois_etablissements as m
from mesure_surmasquage_temoins import mots_du_texte


def _trois(corpus):
    return [t for t in corpus if t["serie"] == "trois"]


class TestMesureInclusionTroisEtablissements(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.corpus = m.corpus_complet(42)

    def test_reproductible_et_graine(self):
        self.assertEqual(m.corpus_complet(42), self.corpus)
        self.assertNotEqual(m.corpus_complet(7), self.corpus)

    def test_reprend_les_820_temoins_de_p2_566(self):
        anciens = [t for t in self.corpus if t["serie"] == "p2-566"]
        self.assertEqual(len(anciens), 820)

    def test_au_moins_20_triples_par_famille_et_casse(self):
        compte = {}
        for t in _trois(self.corpus):
            c = (t["famille"], t["casse"])
            compte[c] = compte.get(c, 0) + 1
        self.assertEqual(len({c[0] for c in compte}), len(m.FRAGMENTS))
        for c, n in compte.items():
            self.assertGreaterEqual(n, 20, c)

    def test_identifiants_uniques(self):
        ids = [t["id"] for t in self.corpus]
        self.assertEqual(len(set(ids)), len(ids))

    def test_trois_etablissements_de_types_distincts(self):
        for t in _trois(self.corpus):
            self.assertEqual(len(t["types"]), 3)
            mots = [t["text"][d:f].lower() for d, f in t["types"]]
            self.assertEqual(len(set(mots)), 3, t["id"])
            for mot in mots:
                self.assertIn(mot, m.TYPES)

    def test_fragment_seul_est_une_tranche_du_texte_entier(self):
        par_id = {t["id"]: t for t in self.corpus}
        for t in _trois(self.corpus):
            self.assertEqual(len(t["parts"]), 3)
            for p in t["parts"]:
                frag = par_id[p["id"]]
                self.assertEqual(frag["serie"], "fragment")
                self.assertEqual(frag["parent"], t["id"])
                self.assertEqual(
                    t["text"][p["base"]:p["base"] + p["len"]], frag["text"])

    def test_positions_alignees_sur_des_mots_entiers(self):
        for t in _trois(self.corpus):
            mots = mots_du_texte(t["text"])
            debuts = {d for d, _ in mots}
            fins = {f for _, f in mots}
            for d, f in t["vises"] + t["perso"] + t["types"]:
                self.assertIn(d, debuts, t["id"])
                self.assertIn(f, fins, t["id"])

    def test_pas_de_donnee_reelle_dans_les_textes(self):
        for t in self.corpus:
            self.assertFalse(any(ch.isdigit() for ch in t["text"]), t["id"])

    def test_calcul_perdus_et_gagnes_sur_un_cas_construit(self):
        t = next(x for x in _trois(self.corpus)
                 if x["famille"] == "trois_entre_hors_liste")
        par_id = {x["id"]: x for x in self.corpus}
        spans = {x["id"]: {"defaut": [], "inclusion": []} for x in self.corpus}
        # rien masqué nulle part : 0 gagné, 0 perdu
        agg, _ = m.calcule_trois(self.corpus, spans, "defaut")
        self.assertEqual(sum(a["gagnes"] + a["perdus"] for a in agg.values()),
                         0)
        # un mot masqué dans un fragment seul mais en clair dans le texte
        # entier : 1 perdu
        p = t["parts"][0]
        d, f = t["vises"][0]
        spans[p["id"]]["defaut"] = [["nom", d - p["base"], f - p["base"]]]
        agg, _ = m.calcule_trois(self.corpus, spans, "defaut")
        perdus = sum(a["perdus"] for a in agg.values())
        self.assertEqual(perdus, 1)
        # le même mot masqué dans le texte entier seulement : 1 gagné
        spans[p["id"]]["defaut"] = []
        spans[t["id"]]["defaut"] = [["nom", d, f]]
        agg, _ = m.calcule_trois(self.corpus, spans, "defaut")
        self.assertEqual(sum(a["gagnes"] for a in agg.values()), 1)
        self.assertIn(p["id"], par_id)

    def test_tableau_d_compte_les_mots_en_moins(self):
        t = next(x for x in _trois(self.corpus)
                 if x["famille"] == "trois_entre_hors_liste")
        d, f = t["vises"][0]
        spans = {t["id"]: {"inclusion": [["nom", d, f]]}}
        partage = {t["id"]: {"id": t["id"], "partage": []}}
        tab = m.tableau_d([t], spans, partage)
        self.assertIn("| 1 | 0 | 1 (1) |", tab)
        partage = {t["id"]: {"id": t["id"], "partage": [["nom", d, f]]}}
        self.assertIn("| 1 | 0 | 0 | 0 (0) |", m.tableau_d([t], spans, partage))


if __name__ == "__main__":
    unittest.main()
