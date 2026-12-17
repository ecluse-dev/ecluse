#!/usr/bin/env python3
"""Tests de l'inventaire des fuites par famille (P2-660) :
`python3 -m unittest discover -s bench`. Cas construits à la main, données
synthétiques."""

import unittest

import inventaire_fuites as inv

TEXTE = "Mme Sophie Verdier voit le Dr Martin chez M. Durand"


def doc(entites):
    return {"id": 1, "text": TEXTE, "entities": entites}


def nom(texte_nom):
    d = TEXTE.index(texte_nom)
    return {"type": "nom", "start": d, "end": d + len(texte_nom)}


def pred(*spans):
    return {"id": 1, "entities": [{"type": "nom", "start": d, "end": f}
                                   for d, f in spans]}


class InventaireFuitesTest(unittest.TestCase):
    def test_mention_couverte_ne_fuit_pas(self):
        m = nom("Mme Sophie Verdier")
        self.assertEqual(
            inv.familles_du_document(doc([m]), pred((m["start"], m["end"]))),
            set())

    def test_civilite_seule_en_clair_n_est_pas_une_fuite(self):
        m = nom("Mme Sophie Verdier")
        self.assertEqual(
            inv.familles_du_document(doc([m]), pred((4, m["end"]))), set())

    def test_nom_entier_en_clair_apres_titre(self):
        m = nom("Martin")
        self.assertEqual(
            inv.familles_du_document(doc([m]), None),
            {"nom/entier/1mot_capitalise/apres_titre"})

    def test_nom_partiel(self):
        m = nom("Sophie Verdier")
        res = inv.familles_du_document(doc([m]), pred((m["start"], m["start"] + 6)))
        self.assertEqual(
            res, {"nom/partiel/2mots_capitalise/apres_civilite"})

    def test_un_document_compte_une_fois_par_famille(self):
        a, b = nom("Martin"), nom("Durand")
        n, comptes, touches, refuses = inv.inventaire(
            {1: doc([a, b])}, {})
        self.assertEqual((n, touches, refuses), (1, 1, 0))
        self.assertEqual(sum(comptes.values()), 2)

    def test_document_refuse_hors_comptes(self):
        n, comptes, touches, refuses = inv.inventaire(
            {1: doc([nom("Martin")])}, {1: {"id": 1, "refuse": True}})
        self.assertEqual((n, comptes, touches, refuses), (0, {}, 0, 1))

    def test_sortie_sans_texte(self):
        self.assertNotIn("Martin", " ".join(
            inv.familles_du_document(doc([nom("Martin")]), None)))


if __name__ == "__main__":
    unittest.main()
