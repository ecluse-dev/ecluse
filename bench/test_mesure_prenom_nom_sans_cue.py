"""Tests de la mesure P2-424 : classement des formes et couverture.

Textes et noms inventés ; aucune donnée réelle.
"""
import io
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesure_prenom_nom_sans_cue as m


def doc(i, texte, valeur):
    s = texte.index(valeur)
    return {"id": i, "text": texte,
            "entities": [{"type": "nom", "start": s, "end": s + len(valeur)}]}


def pred(i, *spans):
    return {"id": i, "entities": [{"type": "nom", "start": s, "end": e} for s, e in spans]}


class Formes(unittest.TestCase):
    def forme(self, texte, valeur):
        s = texte.index(valeur)
        return m.forme(texte, s, s + len(valeur))

    def test_libelle(self):
        self.assertEqual(self.forme("ref Basile Delmotte reçu.", "Basile Delmotte"), "libelle")
        self.assertEqual(self.forme("Dossier : Basile Delmotte", "Basile Delmotte"), "libelle")

    def test_verbe_ville(self):
        t = "suivie par Basile Delmotte à Besançon 25000 ce matin"
        self.assertEqual(self.forme(t, "Basile Delmotte"), "verbe_ville")

    def test_preposition_sans_code_postal_est_autre(self):
        self.assertEqual(self.forme("suivie par Basile Delmotte ce matin", "Basile Delmotte"), "autre_apres_mot")

    def test_apres_courriel_en_capitales(self):
        t = "armelle.lamballe@example.org\nArmelle LAMBALLE, née le 03/04/1961"
        self.assertEqual(self.forme(t, "Armelle LAMBALLE"), "apres_courriel")

    def test_courriel_sans_capitales_n_est_pas_cette_forme(self):
        t = "a.b@example.org\nBasile Delmotte est venu"
        self.assertEqual(self.forme(t, "Basile Delmotte"), "autre_debut_ligne")

    def test_apres_ponctuation(self):
        self.assertEqual(self.forme("Visite (Basile Delmotte) demain", "Basile Delmotte"),
                         "autre_apres_ponctuation")

    def test_html(self):
        self.assertEqual(self.forme("Basile <b>Delmotte</b> & Cie", "Delmotte"), "html")


class Civilite(unittest.TestCase):
    def test_civilite_devant(self):
        t = "Mme Basile Delmotte"
        self.assertTrue(m.a_civilite(t, t.index("Basile"), "Basile Delmotte"))

    def test_docteur_et_nee(self):
        t = "le Dr Basile Delmotte"
        self.assertTrue(m.a_civilite(t, t.index("Basile"), "Basile Delmotte"))
        t = "Armelle Lamballe née Basile"
        self.assertTrue(m.a_civilite(t, t.index("Basile"), "Basile"))

    def test_sans_civilite(self):
        t = "ref Basile Delmotte"
        self.assertFalse(m.a_civilite(t, t.index("Basile"), "Basile Delmotte"))

    def test_une_ligne_plus_haut_ne_compte_pas(self):
        t = "Mme\nBasile Delmotte"
        self.assertFalse(m.a_civilite(t, t.index("Basile"), "Basile Delmotte"))


class Analyse(unittest.TestCase):
    def test_en_clair_partiel_et_masque(self):
        t1 = "ref Basile Delmotte"
        t2 = "ref Basile Delmotte"
        t3 = "ref Basile Delmotte"
        corpus = [doc(1, t1, "Basile Delmotte"), doc(2, t2, "Basile Delmotte"), doc(3, t3, "Basile Delmotte")]
        sans = [pred(1), pred(2, (4, 10)), pred(3, (4, 19))]
        avec = [pred(1, (4, 10)), pred(2, (4, 10)), pred(3, (4, 19))]
        c = m.analyse(corpus, sans, avec)
        f = c["formes"]["libelle"]
        self.assertEqual(f["n"], 3)
        self.assertEqual((f["clair_sans"], f["partiel_sans"]), (1, 1))
        self.assertEqual((f["clair_avec"], f["partiel_avec"]), (0, 2))
        self.assertEqual(f["ids"], [1, 2])

    def test_document_sans_prediction_compte_en_refus(self):
        c = m.analyse([doc(1, "ref Basile Delmotte", "Basile Delmotte")], [], [])
        self.assertEqual(c["refus"], 1)
        self.assertEqual(c["noms_prenom_patronyme"], 0)

    def test_nom_seul_et_civilite_ne_sont_pas_comptes_en_forme(self):
        corpus = [doc(1, "Mme Basile Delmotte", "Basile Delmotte"), doc(2, "ref Delmotte", "Delmotte")]
        c = m.analyse(corpus, [pred(1), pred(2)], [pred(1), pred(2)])
        self.assertEqual(c["noms_annotes"], 2)
        self.assertEqual(c["avec_civilite"], 1)
        self.assertEqual(c["sans_civilite"], 0)

    def test_temoin_hors_total(self):
        import tempfile, json
        d = tempfile.mkdtemp()
        def ecrit(nom, lignes):
            with open(os.path.join(d, nom), "w") as f:
                for l in lignes:
                    f.write(json.dumps(l) + "\n")
            return os.path.join(d, nom)
        corpus = ecrit("c.jsonl", [doc(1, "ref Basile Delmotte", "Basile Delmotte")])
        p = ecrit("p.jsonl", [pred(1)])
        buf = io.StringIO()
        sys.stdout, ancien = buf, sys.stdout
        try:
            m.main([f"témoin_x={corpus}:{p}:{p}", f"vrai={corpus}:{p}:{p}"])
        finally:
            sys.stdout = ancien
        total = buf.getvalue().split("## TOTAL")[1]
        self.assertIn("mentions de nom annotées : 1", total)

    def test_classe_seuil_un_pour_cent(self):
        self.assertEqual(m.classe(1, 100), "fréquente")
        self.assertEqual(m.classe(1, 101), "rare")
        self.assertEqual(m.classe(0, 0), "sans objet")

    def test_affichage_sans_texte_ni_valeur(self):
        c = m.analyse([doc(1, "ref Basile Delmotte", "Basile Delmotte")], [pred(1)], [pred(1)])
        buf = io.StringIO()
        m.affiche("t", c, out=buf)
        self.assertNotIn("Basile", buf.getvalue())
        self.assertNotIn("Delmotte", buf.getvalue())


if __name__ == "__main__":
    unittest.main()
