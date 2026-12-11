#!/usr/bin/env python3
"""Mesure P2-514 (mesure ; rien n'est corrigé) : caractères de données
personnelles restant en clair après `Ecluse.redact` sur des textes
médico-sociaux synthétiques de plusieurs paragraphes, par catégorie.

Chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM), options par défaut,
via `packages/ecluse_redact/bin/run_redact_bench.dart`. Pas le moteur seul.

Deux sous-commandes :

  generate  --n 60 --seed 42 --out CORPUS.jsonl
      Écrit 60 textes de 3 à 5 paragraphes (`id`, `text`, `entities` à
      offsets). Données 100 % synthétiques : personnes, voies et
      établissements inventés, numéros générés (clés valides calculées),
      téléphones en plages fictives, courriels en example.fr. Graine explicite.

  Option `--difficile` (P2-527) : corpus plus dur. P2-514 donnait 0
      caractère en clair sur 10 119 : un corpus où chaque nom suit une
      civilité ou un contexte d'état civil (« née le », « demeurant »,
      « contact familial ») ne discrimine rien. Avec l'option, la plupart des
      noms sont nus (sans civilité, sans état civil), une partie en capitales,
      dans des phrases de suivi ordinaires. Sans l'option, la sortie du
      générateur a les **mêmes textes et les mêmes offsets** que P2-514 (le
      générateur de nombres aléatoires n'est consommé en plus qu'avec
      l'option). Chaque nom annoté porte `contexte` : `civilite`,
      `etat_civil` ou `libre` ; `score` en donne la part.

  score     CORPUS.jsonl PREDICTIONS.jsonl
      Par catégorie : caractères annotés, caractères en clair (aucune
      prédiction ne les couvre, même convention que `score.py leakage`),
      part en clair, et identifiants des documents concernés. Aucun texte
      de document n'est imprimé.

Usage complet (racine du dépôt, après `melos bootstrap`) :
    python3 bench/mesure_textes_longs.py generate --out /tmp/tl.jsonl
    (cd packages/ecluse_redact && dart run bin/run_redact_bench.dart \\
        /tmp/tl.jsonl /tmp/tl_pred.jsonl)
    python3 bench/mesure_textes_longs.py score /tmp/tl.jsonl /tmp/tl_pred.jsonl
"""

import argparse
import json
import random
import sys
from collections import defaultdict

from generate_corpus import make_iban, make_nir
from generate_corpus_flou import (CIVILITES_F, CIVILITES_M, NOMS, PRENOMS_F,
                                  PRENOMS_M, email, tel)

COMMUNES = [("25000", "Besançon"), ("39100", "Dole"), ("70000", "Vesoul"),
            ("90000", "Belfort"), ("39000", "Lons-le-Saunier"),
            ("25200", "Montbéliard"), ("70200", "Lure"), ("39200", "Saint-Claude")]
VOIES = ["rue des Lilas", "avenue de la Gare", "impasse des Tilleuls",
         "chemin du Moulin", "rue Pasteur", "place de l'Église",
         "boulevard des Alpes", "rue du Stade"]
ETABLISSEMENTS = ["foyer Les Tilleuls", "ESAT Les Sources", "IME Les Cèdres",
                  "foyer de vie Les Hirondelles", "résidence Les Mimosas",
                  "SAVS Horizon"]
# Patronymes inventés, absents des listes de prénoms et de noms usuels : un
# quart des personnes, pour mesurer aussi le cas d'un nom inconnu du moteur.
INVENTES = ["Zorglub", "Quenelle", "Brinquet", "Farandou", "Vlamynck",
            "Tchoumak", "Orsolani", "Kerbrat"]
MOIS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet",
        "août", "septembre", "octobre", "novembre", "décembre"]

NEUTRES = [
    "L'équipe pluridisciplinaire s'est réunie pour faire le point sur le "
    "projet d'accompagnement ; les objectifs de l'année précédente sont "
    "globalement atteints.",
    "Les ateliers du matin se déroulent sans difficulté particulière, avec "
    "une bonne participation aux activités de groupe.",
    "Un point sur le traitement a été fait avec le médecin coordonnateur, "
    "sans modification à ce stade.",
    "La famille a été informée de l'organisation des prochaines semaines et "
    "des temps de visite possibles.",
    "Aucun incident n'est à signaler sur la période, le sommeil et "
    "l'appétit restent stables.",
]


class Texte:
    """Construit un texte et ses annotations à offsets."""

    def __init__(self):
        self.morceaux = []
        self.longueur = 0
        self.entites = []

    def brut(self, s):
        self.morceaux.append(s)
        self.longueur += len(s)

    def ent(self, s, etype, contexte=None):
        e = {"type": etype, "start": self.longueur,
             "end": self.longueur + len(s)}
        if contexte:
            e["contexte"] = contexte
        self.entites.append(e)
        self.brut(s)

    def texte(self):
        return "".join(self.morceaux)


def personne(rng):
    f = rng.random() < 0.5
    prenom = rng.choice(PRENOMS_F if f else PRENOMS_M)
    civ = rng.choice(CIVILITES_F if f else CIVILITES_M)
    nom = rng.choice(INVENTES if rng.random() < 0.25 else NOMS)
    return civ, prenom, nom, f


def date_texte(rng):
    j, m, a = rng.randint(1, 28), rng.randint(1, 12), rng.randint(1935, 2005)
    if rng.random() < 0.5:
        return f"{j:02d}/{m:02d}/{a}"
    return f"{j} {MOIS[m - 1]} {a}"


def adresse(rng):
    cp, commune = rng.choice(COMMUNES)
    return f"{rng.randint(1, 98)} {rng.choice(VOIES)}, {cp} {commune}"


def par_identite(t, rng, difficile=False):
    civ, prenom, nom, f = personne(rng)
    if difficile:
        t.brut("Bilan de la semaine : ")
        t.ent(nom_nu(rng, prenom, nom), "nom", "libre")
        t.brut(" a repris les ateliers du matin au ")
        t.ent(rng.choice(ETABLISSEMENTS), "etablissement")
        t.brut(". Date de naissance : ")
        t.ent(date_texte(rng), "date_naissance")
        t.brut(". " + rng.choice(NEUTRES))
        return prenom, nom
    t.brut("Note de synthèse concernant " + civ + " ")
    t.ent(f"{prenom} {nom}", "nom", "civilite")
    t.brut(", née le " if f else ", né le ")
    t.ent(date_texte(rng), "date_naissance")
    t.brut(", accueillie au " if f else ", accueilli au ")
    t.ent(rng.choice(ETABLISSEMENTS), "etablissement")
    t.brut(" depuis plusieurs années. " + rng.choice(NEUTRES))
    return prenom, nom


def nom_nu(rng, prenom, nom):
    """Nom sans civilité (mode difficile) : forme et casse variées."""
    forme = rng.choice(["prenom_nom", "nom", "prenom", "nom_prenom"])
    ecrit = {"prenom_nom": f"{prenom} {nom}", "nom": nom, "prenom": prenom,
             "nom_prenom": f"{nom.upper()}, {prenom}"}[forme]
    if forme != "nom_prenom" and rng.random() < 0.3:
        ecrit = ecrit.upper()
    return ecrit


def par_contact(t, rng, difficile=False):
    civ, prenom, nom, _ = personne(rng)
    if difficile:
        t.brut("Appel reçu hier de ")
        t.ent(nom_nu(rng, prenom, nom), "nom", "libre")
        t.brut(", joignable au ")
        t.ent(tel(rng), "telephone")
        t.brut(" ou par courriel à ")
        t.ent(email(rng, prenom, nom), "email")
        t.brut(", vit au ")
        t.ent(adresse(rng), "adresse")
        t.brut(". " + rng.choice(NEUTRES))
        return
    t.brut("Le contact familial est " + civ + " ")
    t.ent(f"{prenom} {nom}", "nom", "civilite")
    t.brut(", demeurant ")
    t.ent(adresse(rng), "adresse")
    t.brut(", joignable au ")
    t.ent(tel(rng), "telephone")
    t.brut(" ou par courriel à ")
    t.ent(email(rng, prenom, nom), "email")
    t.brut(". " + rng.choice(NEUTRES))


def par_admin(t, rng, difficile=False):
    t.brut("Côté administratif, le numéro de sécurité sociale est le ")
    t.ent(make_nir(rng), "nir")
    t.brut(" et le remboursement de la mutuelle est versé sur le compte ")
    t.ent(make_iban(rng), "iban")
    t.brut(". " + rng.choice(NEUTRES))


def par_suivi(t, rng, difficile=False):
    civ, prenom, nom, _ = personne(rng)
    t.brut(rng.choice(NEUTRES) + " Le référent de parcours rencontrera ")
    if difficile:
        t.ent(nom_nu(rng, prenom, nom), "nom", "libre")
    else:
        forme = rng.choice(["civ_nom", "prenom_nom", "prenom", "nom_seul"])
        if forme == "civ_nom":
            t.brut(civ + " ")
            t.ent(nom, "nom", "civilite")
        elif forme == "prenom_nom":
            t.ent(f"{prenom} {nom}", "nom", "libre")
        elif forme == "prenom":
            t.ent(prenom, "nom", "libre")
        else:
            t.brut("la famille ")
            t.ent(nom, "nom", "libre")
    t.brut(" le mois prochain au ")
    t.ent(rng.choice(ETABLISSEMENTS), "etablissement")
    t.brut(".")


def par_neutre(t, rng, difficile=False):
    t.brut(" ".join(rng.sample(NEUTRES, 3)))


def document(doc_id, rng, difficile=False):
    t = Texte()
    n = rng.randint(3, 5)
    blocs = [par_identite] + rng.sample(
        [par_contact, par_admin, par_suivi, par_neutre], n - 1)
    for i, bloc in enumerate(blocs):
        if i:
            t.brut("\n\n")
        bloc(t, rng, difficile)
    return {"id": doc_id, "text": t.texte(), "entities": t.entites}


def generate(n, seed, out, difficile=False):
    rng = random.Random(seed)
    with open(out, "w", encoding="utf-8") as f:
        for i in range(n):
            f.write(json.dumps(document(i, rng, difficile),
                               ensure_ascii=False) + "\n")


def lire(path):
    with open(path, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def score(corpus, preds):
    """({type: caractères}, {type: en clair}, {type: [ids]})."""
    par_id = {d["id"]: d.get("entities", []) for d in preds}
    total, clair, ids = defaultdict(int), defaultdict(int), defaultdict(set)
    for d in corpus:
        couvert = set()
        for p in par_id.get(d["id"], []):
            couvert.update(range(p["start"], p["end"]))
        for g in d["entities"]:
            for i in range(g["start"], g["end"]):
                total[g["type"]] += 1
                if i not in couvert:
                    clair[g["type"]] += 1
                    ids[g["type"]].add(d["id"])
    return total, clair, ids


def score_lettres(corpus, preds):
    """({type: lettres annotées}, {type: lettres en clair}).

    Même convention que `score`, mais seules les lettres comptent : un
    séparateur laissé hors masque (« NOM, Prénom » masqué en deux morceaux
    laisse « , ») n'est pas une donnée personnelle en clair (P2-527).
    """
    par_id = {d["id"]: d.get("entities", []) for d in preds}
    total, clair = defaultdict(int), defaultdict(int)
    for d in corpus:
        couvert = set()
        for p in par_id.get(d["id"], []):
            couvert.update(range(p["start"], p["end"]))
        for g in d["entities"]:
            for i in range(g["start"], g["end"]):
                if d["text"][i].isalpha():
                    total[g["type"]] += 1
                    clair[g["type"]] += i not in couvert
    return total, clair


def main(argv):
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawTextHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("generate")
    g.add_argument("--n", type=int, default=60)
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--out", required=True)
    g.add_argument("--difficile", action="store_true",
                   help="noms nus, sans civilité ni état civil (P2-527)")
    s = sub.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("predictions")
    a = p.parse_args(argv)
    if a.cmd == "generate":
        generate(a.n, a.seed, a.out, a.difficile)
        return 0
    corpus, preds = lire(a.corpus), lire(a.predictions)
    manquants = {d["id"] for d in corpus} - {d["id"] for d in preds}
    if manquants:
        print(f"ÉCHEC : {len(manquants)} document(s) sans prédiction")
        return 1
    total, clair, ids = score(corpus, preds)
    print(f"{len(corpus)} textes ; chemin : Ecluse.redact (options par défaut)")
    for t in sorted(total):
        liste = sorted(ids[t])
        print(f"{t:<16} {clair[t]:>5} / {total[t]:<5} caractères en clair "
              f"({100 * clair[t] / total[t]:5.1f} %) ; documents : "
              f"{liste if liste else 'aucun'}")
    lt, lc = score_lettres(corpus, preds)
    print("dont lettres seulement (sans séparateurs) :")
    for t in sorted(lt):
        print(f"  {t:<16} {lc[t]:>5} / {lt[t]:<5} lettres en clair "
              f"({100 * lc[t] / lt[t]:5.1f} %)")
    noms = [g for d in corpus for g in d["entities"] if g["type"] == "nom"]
    libres = sum(g.get("contexte") == "libre" for g in noms)
    print(f"noms sans civilité ni état civil : {libres} / {len(noms)}"
          f" ({100 * libres / max(len(noms), 1):.1f} %)")
    print(f"TOTAL            {sum(clair.values()):>5} / {sum(total.values())}"
          f" caractères en clair")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
