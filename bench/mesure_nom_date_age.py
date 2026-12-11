#!/usr/bin/env python3
"""P2-525 (mesure ; rien n'est corrigé) : forme « Nom - D - N ans » en tête de
ligne, nom et date en clair après `Ecluse.redact`, option « date + âge »
désactivée et activée.

Pourquoi : la sonde de #874 a vu des noms laissés en clair sur cette forme
(« Quenelle Zorglub », « ZORGLUB », « Zorglub-Farfadet », « D'Arbois »,
« ZORGLUB, Quenelle »). Cette mesure dit, par famille d'écriture du nom, ce
qui reste en clair et si l'option y change quelque chose.

Deux étapes, données 100 % synthétiques, graine explicite (42 par défaut),
aucune horloge (l'âge est 2026 moins l'année, la date de référence du
runner `bench/mesure_date_age_option.dart` est le 31/12/2026) :

    python3 bench/mesure_nom_date_age.py generer --n 100 --seed 42 --out CORPUS
    dart run --packages=.dart_tool/package_config.json \\
        bench/mesure_date_age_option.dart CORPUS SORTIE
    python3 bench/mesure_nom_date_age.py scorer CORPUS SORTIE

Noms : deux classes, reportées séparément. « inventé » : une liste fixe de
mots qui ne sont pas des noms réels. « courant » : tirés, avec la graine, des
fichiers INSEE du dépôt (`patronymes_effectifs.tsv.gz`,
`first_names_effectifs.tsv.gz`, Licence Ouverte), parmi les plus fréquents ;
ce sont des statistiques nationales, aucune personne.

Lecture : une valeur est « en clair » si elle figure telle quelle dans le
texte que reçoit le LLM (mot entier, casse ignorée pour les noms). Les chemins
sont ceux de P2-494 : la démo (`RedactService.process`) et le sas
(`SasSession.redact`), qui appellent tous deux `Ecluse.redact`. Classement
d'une fuite : **ancienne** si le nom est en clair aussi sans l'option (la
sortie sans option est celle de `main` avant P2-509, décision 98) ; **nouvelle**
si le nom n'est en clair qu'avec l'option, ce que l'option ne peut pas faire
(elle n'ajoute que du masquage) et que le scoreur vérifie.
Aucune valeur de document n'est imprimée, seulement des comptes.
"""

import argparse
import gzip
import json
import random
import re
import sys
from collections import defaultdict
from pathlib import Path

from score_dates_sans_naissance import lire, wilson

RACINE = Path(__file__).resolve().parent.parent
ASSETS = RACINE / "packages" / "ecluse_reference" / "assets"
MOIS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet",
        "août", "septembre", "octobre", "novembre", "décembre"]

INVENTES_NOMS = ["Zorglub", "Quenelle", "Farfadet", "Brimborion", "Tartempion",
                 "Gribouille", "Fanfreluche", "Margouillat", "Bouzigue",
                 "Cabestan", "Pimprenelle", "Rutabaga", "Salsifis", "Tourniquet",
                 "Vermicelle", "Zinzolin"]
INVENTES_PRENOMS = ["Quenelle", "Pimprenelle", "Zébulon", "Cunégonde",
                    "Anselme", "Barnabé", "Eulalie", "Gaspard", "Mélusine",
                    "Onésime"]
PARTICULES = ["D'", "de ", "de la ", "Le ", "Van "]
SUFFIXES = ["tutelle en cours.", "vit seule.", "suivi en foyer.",
            "pas de famille proche."]
FAMILLES = ["prenom_nom", "nom_seul", "capitales", "compose", "particule",
            "inverse"]
CLASSES = ["invente", "courant"]
ID_FAMILLE = {"prenom_nom": 0, "nom_seul": 1, "capitales": 2, "compose": 3,
              "particule": 4, "inverse": 5}


def _lignes(nom_fichier):
    with gzip.open(ASSETS / nom_fichier, "rt", encoding="utf-8") as fh:
        for l in fh:
            if l.startswith("#") or "\t" not in l:
                continue
            mot, eff = l.rstrip("\n").split("\t")[:2]
            yield mot, int(eff)


def _courants(nom_fichier, seuil):
    """Mots INSEE à effectif d'au moins `seuil`, en ordre alphabétique."""
    return sorted(m for m, e in _lignes(nom_fichier)
                  if e >= seuil and re.fullmatch(r"[A-ZÉÈÀÂÊÎÔÛÇ]{4,}", m))


def titre(mot):
    return mot[:1].upper() + mot[1:].lower()


def ecrit_date(annee, mois, jour, i):
    if i % 3 == 0:
        return f"{jour:02d}/{mois:02d}/{annee}"
    if i % 3 == 1:
        return f"{'1er' if jour == 1 else jour} {MOIS[mois - 1]} {annee}"
    return f"{annee}-{mois:02d}-{jour:02d}"


def generer(n, graine):
    rng = random.Random(graine)
    patros = _courants("patronymes_effectifs.tsv.gz", 20000)
    prenoms = _courants("first_names_effectifs.tsv.gz", 100000)
    assert len(patros) >= 20 and len(prenoms) >= 20, (len(patros), len(prenoms))
    docs = []
    for famille in FAMILLES:
        for classe in CLASSES:
            for i in range(n):
                if classe == "invente":
                    noms = [rng.choice(INVENTES_NOMS), rng.choice(INVENTES_NOMS)]
                    prenom = rng.choice(INVENTES_PRENOMS)
                else:
                    noms = [titre(rng.choice(patros)), titre(rng.choice(patros))]
                    prenom = titre(rng.choice(prenoms))
                n1, n2 = noms
                if famille == "prenom_nom":
                    ecrit, parts = f"{prenom} {n1}", [n1]
                elif famille == "nom_seul":
                    ecrit, parts = n1, [n1]
                elif famille == "capitales":
                    ecrit, parts = n1.upper(), [n1]
                elif famille == "compose":
                    ecrit, parts = f"{n1}-{n2}", [n1, n2]
                elif famille == "particule":
                    p = rng.choice(PARTICULES)
                    ecrit, parts = f"{p}{n1}", [n1]
                else:
                    ecrit, parts = f"{n1.upper()}, {prenom}", [n1]
                annee = rng.randint(1930, 2008)
                mois, jour = rng.randint(1, 12), rng.randint(1, 28)
                d = ecrit_date(annee, mois, jour, i)
                age = 2026 - annee
                texte = f"{ecrit} - {d} - {age} ans - {rng.choice(SUFFIXES)}"
                docs.append({
                    "id": f"{famille}-{classe}-{i:04d}", "famille": famille,
                    "classe": classe, "date": d, "noms": parts,
                    "prenom": prenom if famille in ("prenom_nom", "inverse")
                    else None,
                    "text": texte,
                })
    return docs


def _mot_present(valeur, texte):
    """`valeur` est-elle un mot entier du texte (casse ignorée) ?"""
    motif = r"(?<![\w])" + re.escape(valeur) + r"(?![\w])"
    return re.search(motif, texte, flags=re.IGNORECASE) is not None


def compte(docs, sorties):
    """Table {(chemin, option, famille, classe): [n, nom, prenom, date]} et
    nombre de fuites « nouvelles » (nom en clair avec l'option seulement)."""
    par_id = {s["id"]: s for s in sorties}
    manquants = [d["id"] for d in docs if d["id"] not in par_id]
    if manquants:
        raise SystemExit(f"ÉCHEC : {len(manquants)} document(s) sans sortie")
    t = defaultdict(lambda: [0, 0, 0, 0])
    nouvelles = 0
    for d in docs:
        s = par_id[d["id"]]
        for chemin in ("demo", "sas"):
            clair = {}
            for opt in ("off", "on"):
                texte = s[f"{chemin}_{opt}"]
                nom = any(_mot_present(p, texte) for p in d["noms"])
                pre = bool(d["prenom"]) and _mot_present(d["prenom"], texte)
                dat = d["date"] in texte
                clair[opt] = nom
                ligne = t[(chemin, opt, d["famille"], d["classe"])]
                ligne[0] += 1
                ligne[1] += nom
                ligne[2] += pre
                ligne[3] += dat
            if clair["on"] and not clair["off"]:
                nouvelles += 1
    return t, nouvelles


def fmt(k, n):
    lo, hi = wilson(k, n)
    return f"{k:>3}/{n:<3} {100 * k / n:5.1f} % [{100 * lo:4.1f};{100 * hi:5.1f}]"


def scorer(chemin_corpus, chemin_sortie):
    docs, sorties = lire(chemin_corpus), lire(chemin_sortie)
    t, nouvelles = compte(docs, sorties)
    print("# nom de famille en clair / prénom en clair (famille avec prénom) /"
          " date en clair ; IC95 de Wilson entre crochets")
    for chemin in ("demo", "sas"):
        for opt in ("off", "on"):
            print(f"## chemin {chemin}, option {opt}")
            for famille in FAMILLES:
                for classe in CLASSES:
                    n, nom, pre, dat = t[(chemin, opt, famille, classe)]
                    p = fmt(pre, n) if famille in ("prenom_nom", "inverse") \
                        else "-"
                    print(f"{famille:<11} {classe:<8} nom {fmt(nom, n)} | "
                          f"prénom {p} | date {fmt(dat, n)}")
    print(f"## fuites nouvelles (nom en clair avec l'option seulement) : "
          f"{nouvelles} (attendu 0)")
    return 0 if nouvelles == 0 else 1


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--n", type=int, default=100)
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--out", required=True)
    s = sp.add_parser("scorer")
    s.add_argument("corpus")
    s.add_argument("sortie")
    a = ap.parse_args(argv[1:])
    if a.cmd == "generer":
        docs = generer(a.n, a.seed)
        with open(a.out, "w", encoding="utf-8") as fh:
            for d in docs:
                fh.write(json.dumps(d, ensure_ascii=False) + "\n")
        print(f"{a.out} : {len(docs)} documents")
        return 0
    return scorer(a.corpus, a.sortie)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
