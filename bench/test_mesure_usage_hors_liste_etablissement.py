import os
import unittest

import mesure_usage_hors_liste_etablissement as m

DETECTEUR = os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "packages",
    "ecluse_redact", "lib", "src", "heuristics", "etablissement_detector.dart")


class TestMesureUsageHorsListe(unittest.TestCase):
    def test_reproductible_et_graine(self):
        self.assertEqual(m.corpus(42), m.corpus(42))
        self.assertNotEqual(m.corpus(42), m.corpus(7))

    def test_trente_mots_distincts_dans_deux_cadres(self):
        self.assertEqual(len(set(m.MOTS)), 30)
        n = {}
        for t in m.corpus(42):
            n[(t["groupe"], t["cadre"])] = n.get((t["groupe"], t["cadre"]), 0) + 1
        self.assertEqual(n[("usage", "un")], 30)
        self.assertEqual(n[("usage", "defini")], 30)
        self.assertGreaterEqual(min(n.values()), 10)

    def test_la_position_vise_le_mot_derriere_le_type(self):
        for t in m.corpus(42):
            d, f = t["vise"]
            self.assertEqual(t["text"][d:f], t["mot"])
            self.assertIn("tablissement " + t["mot"], t["text"])
            self.assertFalse(any(c.isdigit() for c in t["text"]))

    def test_mots_hors_liste(self):
        """Aucun mot n'est cité dans le détecteur ni ne finit comme un filtre
        de terminaison (copie des expressions de lib/ : à relire si elles changent)."""
        with open(DETECTEUR, encoding="utf-8") as f:
            src = m.sans_accents(f.read())
        for mot in m.MOTS:
            cle = m.sans_accents(mot)
            self.assertNotIn("'" + cle + "'", src, mot)
            self.assertFalse(cle.endswith(m.FIN_ADJECTIF), mot)
            if len(cle) > 4:
                self.assertFalse(cle.endswith(m.FIN_PARTICIPE), mot)

    def test_score_sur_cas_construits(self):
        textes = m.corpus(42)
        spans = {t["id"]: {"defaut": []} for t in textes}
        lignes, _ = m.score(textes, spans)
        self.assertTrue(all(k == 0 for _, _, k, _, _, _ in lignes))
        t = textes[0]
        spans[t["id"]] = {"defaut": [["etablissement", t["vise"][0], t["vise"][1]]]}
        lignes, mots = m.score(textes, spans)
        self.assertEqual(sum(k for _, _, k, _, _, _ in lignes), 1)
        self.assertEqual(mots["un"], [t["mot"]])


if __name__ == "__main__":
    unittest.main()
