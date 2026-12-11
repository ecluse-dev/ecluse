import hashlib
import json
import re
import unittest

import mesure_surmasquage_temoins as m


class TestMesureSurmasquageTemoins(unittest.TestCase):
    def test_reproductible_et_graine(self):
        a, b = m.temoins(42), m.temoins(42)
        self.assertEqual(a, b)
        self.assertNotEqual(a, m.temoins(7))
        self.assertGreaterEqual(len(a), 400)
        # Empreinte du corpus de référence (graine 42) : un changement de
        # liste ou de gabarit doit être voulu, donc visible dans le diff.
        h = hashlib.sha256(
            json.dumps(a, ensure_ascii=False, sort_keys=True).encode()
        ).hexdigest()
        self.assertEqual(h, "b06b86289434734c5b9fdc4a543caa3133ae8f7c8561261d5fe0cb370591a001")

    def test_identifiants_uniques_et_familles(self):
        a = m.temoins(42)
        self.assertEqual(len({t["id"] for t in a}), len(a))
        familles = {t["famille"] for t in a}
        for f in ("mots_usage", "jours_mois", "communes", "types_seuls_champ",
                  "sigles_champ", "etiquettes", "objets_ages",
                  "tete_ligne_date", "apres_nom_etiquettes"):
            self.assertIn(f, familles)

    def test_aucune_donnee_personnelle_structuree(self):
        """Aucun témoin ne contient un numéro de téléphone, un NIR, un IBAN,
        une adresse électronique ni une date de naissance plausible."""
        for t in m.temoins(42):
            x = t["text"]
            self.assertIsNone(re.search(r"\d{9,}", x.replace(" ", "")), x)
            self.assertNotIn("@", x)
            self.assertNotIn("FR76", x)
            for an in re.findall(r"/(\d{4})\b", x):
                self.assertGreaterEqual(int(an), 2006, x)

    def test_cible_dans_le_texte(self):
        for t in m.temoins(42):
            if t["cible"] is not None:
                self.assertIn(t["cible"], t["text"])

    def test_mots_du_texte_ponctuation_de_bord(self):
        mots = m.mots_du_texte("Nom : DE LA ROCHELLE.")
        self.assertEqual(
            ["Nom", "DE", "LA", "ROCHELLE"],
            ["Nom : DE LA ROCHELLE."[d:f] for d, f in mots],
        )

    def test_wilson(self):
        lo, hi = m.wilson(0, 100)
        self.assertEqual(lo, 0.0)
        self.assertLess(hi, 5.0)
        lo, hi = m.wilson(50, 100)
        self.assertLess(lo, 50.0)
        self.assertGreater(hi, 50.0)
        self.assertEqual(m.wilson(0, 0), (0.0, 0.0))

    def test_calcule_compte_mots_et_cible(self):
        corpus = [
            {"id": "a", "famille": "f", "pr": "#1", "cible": "ROCHELLE",
             "text": "Nom : DE LA ROCHELLE"},
            {"id": "b", "famille": "f", "pr": "#1", "cible": "LUNDI",
             "text": "Nom : DU LUNDI"},
        ]
        # a : masque tout après « Nom : » ; b : rien.
        spans = {
            "a": {"defaut": [["nom", 6, 20]]},
            "b": {"defaut": []},
        }
        agg, pr = m.calcule(corpus, spans, "defaut", set())
        a = agg[("f", "")]
        self.assertEqual(a["phrases"], 2)
        self.assertEqual(a["phrases_touchees"], 1)
        self.assertEqual(a["mots"], 4 + 3)
        self.assertEqual(a["mots_masques"], 3)
        self.assertEqual((a["cible"], a["cible_masquee"]), (2, 1))

    def test_seul_cible_ne_compte_pas_le_nom(self):
        corpus = [{"id": "a", "famille": "f", "pr": "#1", "cible": "CODE",
                   "seul_cible": True, "text": "Mme Anne DE LA CODE prévu."}]
        spans = {"a": {"defaut": [["nom", 0, 20]]}}  # nom + CODE masqués
        agg, _ = m.calcule(corpus, spans, "defaut", set())
        a = agg[("f", "")]
        self.assertEqual((a["mots"], a["mots_masques"]), (1, 1))
        spans = {"a": {"defaut": [["nom", 0, 11]]}}  # nom seul masqué
        agg, _ = m.calcule(corpus, spans, "defaut", set())
        self.assertEqual(agg[("f", "")]["mots_masques"], 0)

    def test_sous_famille_insee(self):
        corpus = [
            {"id": "a", "famille": "f", "pr": "#1", "cible": "LUNDI",
             "text": "Nom : DU LUNDI"},
            {"id": "b", "famille": "f", "pr": "#1", "cible": "REPAS",
             "text": "Nom : DU REPAS"},
        ]
        spans = {"a": {"defaut": [["nom", 6, 14]]},
                 "b": {"defaut": []}}
        agg, _ = m.calcule(corpus, spans, "defaut", {"LUNDI"})
        self.assertEqual(agg[("f", "insee")]["cible_masquee"], 1)
        self.assertEqual(agg[("f", "hors_insee")]["cible_masquee"], 0)

    def test_fichiers_insee_lisibles(self):
        insee = m.charge_insee()
        self.assertGreater(len(insee), 100000)
        self.assertIn("DUPONT", insee)


class TestLignesEtat(unittest.TestCase):
    """P2-541 : une ligne par famille dans `bench/etat.sh`."""

    def corpus_et_spans(self):
        corpus = m.temoins(42)
        spans = {t["id"]: {"defaut": [], "inclusion": []} for t in corpus}
        return corpus, spans

    def test_une_ligne_par_famille_plus_l_ensemble(self):
        corpus, spans = self.corpus_et_spans()
        familles = []
        for t in corpus:
            if t["famille"] not in familles:
                familles.append(t["famille"])
        lignes = m.lignes_etat(corpus, spans)
        self.assertEqual(len(lignes), len(familles) + 1)
        self.assertEqual([l.split(" : ")[0] for l in lignes],
                         familles + ["ensemble"])

    def test_etat_attendu_compte_les_familles(self):
        import etat_attendu
        corpus, spans = self.corpus_et_spans()
        lignes = m.lignes_etat(corpus, spans)
        section = [s for s in etat_attendu.ATTENDU
                   if s[0].startswith("## sur-masquage accepté")]
        self.assertEqual(len(section), 1)
        motif, minimum, _ = section[0][1][0]
        self.assertEqual(minimum, len(lignes))
        for l in lignes:
            self.assertRegex(l, motif)

    def test_comptes_et_aucun_texte(self):
        corpus, spans = self.corpus_et_spans()
        t0 = corpus[0]
        spans[t0["id"]]["defaut"] = [["nom", 0, 3]]
        lignes = m.lignes_etat(corpus, spans)
        self.assertRegex(lignes[0], r"^mots_usage : mots masqués 1 / \d+ ")
        for l, t in zip(lignes, corpus):
            self.assertNotIn(t["text"], l)


if __name__ == "__main__":
    unittest.main()
