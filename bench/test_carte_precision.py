#!/usr/bin/env python3
"""Tests de `carte_precision.py` (P2-341) : `python3 -m unittest discover -s
bench`. Textes et annotations synthétiques, écrits pour ces tests."""

import json
import os
import tempfile
import unittest

import carte_precision as c


def e(t, s, f):
    return {"type": t, "start": s, "end": f}


class Appariement(unittest.TestCase):
    def test_strict_et_souple(self):
        gold = [e("nom", 5, 20)]
        self.assertEqual(c.apparie(gold, [e("nom", 5, 20)], True), [0])
        self.assertEqual(c.apparie(gold, [e("nom", 5, 18)], True), [None])
        self.assertEqual(c.apparie(gold, [e("nom", 5, 18)], False), [0])
        self.assertEqual(c.apparie(gold, [e("adresse", 5, 20)], False), [None])

    def test_une_annotation_ne_sert_qu_une_fois(self):
        gold = [e("nom", 0, 10)]
        self.assertEqual(
            c.apparie(gold, [e("nom", 0, 10), e("nom", 0, 10)], True),
            [0, None])

    def test_nature_des_bornes(self):
        g = e("nom", 10, 20)
        self.assertEqual(c.nature_bornes(e("nom", 8, 22), g), "larges")
        self.assertEqual(c.nature_bornes(e("nom", 12, 20), g), "courts")
        self.assertEqual(c.nature_bornes(e("nom", 15, 25), g), "decalees")


class Comptes(unittest.TestCase):
    def doc(self, gold, pred, annotes=None):
        v = c.compteurs()
        erreurs = []
        c.score_document(gold, pred, v, erreurs, 7, annotes)
        return {t: dict(x) for t, x in v.items()}, erreurs

    def test_exact_court_large_a_tort(self):
        gold = [e("nom", 0, 10), e("nom", 20, 30), e("nom", 40, 50)]
        pred = [e("nom", 0, 10), e("nom", 22, 30), e("nom", 38, 52),
                e("nom", 70, 80)]
        v, erreurs = self.doc(gold, pred)
        n = v["nom"]
        self.assertEqual((n["gold"], n["pred"], n["tp_strict"], n["tp_souple"]),
                         (3, 4, 1, 3))
        self.assertEqual((n["courts"], n["larges"], n["a_tort"]), (1, 1, 1))
        self.assertEqual(sorted(x[4] for x in erreurs),
                         ["a_tort", "courts", "larges"])

    def test_type_non_annote_est_hors_annotation(self):
        v, erreurs = self.doc([e("nir", 0, 15)],
                              [e("nir", 0, 15), e("telephone", 30, 40)],
                              annotes={"nir"})
        self.assertEqual(v["telephone"]["hors_annotation"], 1)
        self.assertEqual(v["telephone"].get("pred", 0), 0)
        self.assertEqual(v["telephone"].get("a_tort", 0), 0)
        self.assertEqual(erreurs, [])

    def test_temoin_tout_masquage_est_a_tort(self):
        corpus = {0: {"id": 0, "text": "x" * 50, "entities": []}}
        pred = {0: {"id": 0, "entities": [e("telephone", 0, 10)]}}
        r = c.score_paire(corpus, pred)
        self.assertEqual(r["telephone"]["a_tort"], 1)
        self.assertEqual(r["telephone"]["pred"], 1)

    def test_prf(self):
        self.assertEqual(c.prf(3, 4, 6), (0.75, 0.5, 0.6))
        self.assertEqual(c.prf(0, 0, 0), (None, None, None))
        self.assertEqual(c.prf(0, 2, 2)[2], 0.0)

    def test_gold_dans_un_champ(self):
        corpus = {0: {"id": 0, "text": "x" * 40, "entities": [],
                      "siren": {"start": 5, "end": 14}}}
        pred = {0: {"id": 0, "entities": [e("siren", 5, 14)]}}
        r = c.score_paire(corpus, pred, gold_champ=("siren", "siren"),
                          nom_tout_a_tort=True)
        self.assertEqual(r["siren"]["tp_strict"], 1)
        pred = {0: {"id": 0, "entities": [e("finess", 5, 14)]}}
        r = c.score_paire(corpus, pred, gold_champ=("siren", "siren"),
                          nom_tout_a_tort=True)
        self.assertEqual(r["finess"]["a_tort"], 1)

    def test_f1_apres_correction(self):
        par_type = {"nom": {"gold": 10, "pred": 10, "tp_strict": 6,
                            "courts": 4}}
        avant = c.prf(6, 10, 10)[2]
        apres = c.f1_strict_apres(par_type, "nom", {"courts": 4})
        self.assertAlmostEqual(avant, 0.6)
        self.assertAlmostEqual(apres, 1.0)
        par_type = {"nom": {"gold": 5, "pred": 10, "tp_strict": 5}}
        self.assertAlmostEqual(
            c.f1_strict_apres(par_type, "nom", {"a_tort": 5}), 1.0)


class Synthese(unittest.TestCase):
    def test_variantes_et_partiels_sont_exclus(self):
        v = {"gold": 2, "pred": 2, "tp_strict": 2, "tp_souple": 2}
        res = {"flou/etat_realiste": {"nom": dict(v)},
               "flou/etat_realiste_majuscules": {"nom": dict(v)},
               "qi/pred_redact_qi_realiste": {"nom": dict(v)}}
        self.assertEqual(c.synthese_par_type(res)["nom"]["gold"], 2)


class TitresProfessionnels(unittest.TestCase):
    """P2-347 : « Dr », « Pr », « Me », « Mgr », « Prof. » restent en clair
    (décision du 30 novembre 2026, point 24). Une annotation qui les inclut est
    lue sans eux : le nom seul masqué est exact, ni défaut ni civilité."""

    def corpus(self, texte, debut, fin):
        return {1: {"id": 1, "text": texte,
                    "entities": [e("nom", debut, fin)]}}

    def compte(self, texte, gold, pred):
        d, f = gold
        corpus = self.corpus(texte, d, f)
        erreurs = []
        res = c.score_paire(corpus, {1: {"entities": [e("nom", *pred)]}},
                            erreurs)
        return res["nom"], erreurs

    def test_titre_en_clair_est_exact(self):
        texte = "Rdv avec Dr Lefèvre demain."
        v, erreurs = self.compte(texte, (9, 19), (12, 19))
        self.assertEqual((v["tp_strict"], v.get("courts", 0)), (1, 0))
        self.assertEqual(erreurs, [])

    def test_chaque_titre(self):
        for titre in ("Dr", "Dr.", "Pr", "Pr.", "Me", "Mgr", "Prof.",
                      "Docteur", "Professeur", "Maître"):
            texte = f"Avec {titre} Lefèvre."
            debut = len("Avec ")
            fin = len(texte) - 1
            v, erreurs = self.compte(texte, (debut, fin),
                                     (debut + len(titre) + 1, fin))
            self.assertEqual(v["tp_strict"], 1, titre)
            self.assertEqual(erreurs, [], titre)

    def test_titre_masque_est_un_masquage_trop_large(self):
        # Le titre est en clair par décision : le masquer en même temps que le
        # nom est un excès, pas une réussite.
        texte = "Rdv avec Dr Lefèvre demain."
        v, erreurs = self.compte(texte, (9, 19), (9, 19))
        self.assertEqual((v.get("tp_strict", 0), v["larges"]), (0, 1))

    def test_vraie_civilite_reste_un_defaut(self):
        texte = "Rdv avec M. Julien Chevrier demain."
        v, erreurs = self.compte(texte, (9, 27), (12, 27))
        self.assertEqual((v.get("tp_strict", 0), v["courts"]), (0, 1))
        self.assertEqual(c.cause("nom", "courts", "Julien Chevrier",
                                 "M. Julien Chevrier"),
                         "civilite_hors_mention")

    def test_titre_pris_dans_un_nom_n_est_pas_retire(self):
        # « Mei-Ling », « Meunier », « Prune » ne sont pas des titres.
        for nom in ("Mei-Ling Aubry", "Meunier Jean", "Prune Dupont",
                    "Medhi Karim", "Drouet Paul"):
            texte = f"Rdv avec {nom} demain."
            v, erreurs = self.compte(texte, (9, 9 + len(nom)),
                                     (9, 9 + len(nom)))
            self.assertEqual(v["tp_strict"], 1, nom)

    def test_titre_pro_n_est_pas_une_civilite(self):
        self.assertNotEqual(c.cause("nom", "courts", "Lefèvre", "Dr Lefèvre"),
                            "civilite_hors_mention")


class Causes(unittest.TestCase):
    def test_civilite_hors_mention(self):
        self.assertEqual(c.cause("nom", "courts", "Julien Chevrier",
                                 "M. Julien Chevrier"), "civilite_hors_mention")
        self.assertEqual(c.cause("nom", "courts", "Chevrier",
                                 "Julien Chevrier"), "autres")

    def test_chaque_erreur_a_une_cause_connue(self):
        for t in ("nom", "adresse", "finess", "nir", "telephone", "email"):
            for g in ("a_tort", "larges", "courts", "decalees"):
                self.assertIn(c.cause(t, g, "ab", "abc", "flou/x"), c.CAUSES)

    def test_siren_confondu(self):
        self.assertEqual(c.cause("finess", "a_tort", "x", None,
                                 "flou/pred_siren"), "siren_confondu")
        self.assertEqual(c.cause("vehicule", "a_tort", "x", None,
                                 "flou/pred_siren"), "siren_confondu")

    def test_au_plus_dix_causes(self):
        self.assertLessEqual(len(c.CAUSES), 10)


class DeBoutEnBout(unittest.TestCase):
    def test_dossier_factice(self):
        with tempfile.TemporaryDirectory() as d:
            os.makedirs(os.path.join(d, "flou"))
            corpus = [{"id": 0, "text": "Rdv avec M. Julien Chevrier demain.",
                       "entities": [e("nom", 9, 28)]},
                      {"id": 1, "text": "Rien à signaler ici.", "entities": []}]
            pred = [{"id": 0, "entities": [e("nom", 14, 28)]},
                    {"id": 1, "entities": []}]
            for nom, lignes in (("corpus_flou_realiste", corpus),
                                ("etat_realiste", pred)):
                with open(os.path.join(d, "flou", nom + ".jsonl"), "w") as f:
                    f.write("\n".join(json.dumps(x) for x in lignes) + "\n")
            erreurs = {}
            res, absentes = c.calcule(d, erreurs)
            self.assertEqual(list(res), ["flou/etat_realiste"])
            self.assertEqual(res["flou/etat_realiste"]["nom"]["courts"], 1)
            self.assertIn("flou/etat_adversarial.jsonl", absentes)
            self.assertEqual(c.liste_paires(d)[0][0][0], "flou/etat_realiste")

    def test_format_sans_position(self):
        with tempfile.TemporaryDirectory() as d:
            chemin = os.path.join(d, "p.jsonl")
            with open(chemin, "w") as f:
                f.write(json.dumps({"id": 0, "e": [["nir", 0.3, ""]]}) + "\n")
            self.assertEqual(c.charge(chemin)[0]["entities"][0]["type"], "nir")

    def test_aucune_valeur_du_texte_dans_la_sortie_des_comptes(self):
        corpus = {0: {"id": 0, "text": "Rdv avec M. zzqxw yvvtk demain.",
                      "entities": [e("nom", 9, 25)]}}
        pred = {0: {"id": 0, "entities": [e("nom", 14, 25)]}}
        sortie = json.dumps(c.score_paire(corpus, pred), ensure_ascii=False)
        self.assertNotIn("zzqxw", sortie)
        self.assertNotIn("yvvtk", sortie)


if __name__ == "__main__":
    unittest.main()
