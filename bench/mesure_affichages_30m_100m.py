#!/usr/bin/env python3
"""Affichages répétés au-delà de 10 000 000 de codes : Tj littéral, Tj
hexadécimal et TJ (P2-591, mesure ; aucune modification de `lib/`).

Question : le témoin de 10 000 000 de codes de `mesure_affichages_repetes.py`
(P2-583) est le plus grand mesuré. Que fait `main` à 30 000 000 et à
100 000 000 de codes, pour les trois façons d'écrire la chaîne affichée : `Tj`
littéral `(AAA…)`, `Tj` hexadécimal `<4141…>` et `TJ` `[(AAA…) -1 (AAA…)]`
(1 000 codes par chaîne du tableau, un réglage de crénage entre deux) ? Quel
verdict, quel temps, quelle mémoire de pointe, quel motif de refus ?

Chemin mesuré : `ingestPdf` (package `ecluse_ingest`), lecture d'un PDF
seul, sans détection ni masquage, un PDF par processus
(`bench/mesure_memoire_pdf.dart`, via `bench/mesure_memoire_pdf.sh`). Ce
n'est pas `Ecluse.redact`. Deux passes par document : budget de `main`, puis
budget de lexèmes levé (les autres plafonds restent ceux de `main`).
Limites du harnais : `ulimit -v` 3 670 016 Ko (3,5 Go de mémoire virtuelle),
délai de 60 s par lecture.

Documents : police Type3 (glyphe constant de 12 lexèmes, tracé tiré de la
graine), une seule taille, une seule matrice, texte = la lettre « A »
répétée. Aucune donnée réelle. Graine explicite : 42 par défaut.

Usage :
    python3 bench/mesure_affichages_30m_100m.py generer --out DOSSIER [--seed 42]
    python3 bench/mesure_affichages_30m_100m.py tableau DOSSIER MESURES.tsv
En une commande : bash bench/mesure_memoire_pdf.sh bench/mesure_affichages_30m_100m.py 42 1
"""

import argparse
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generate_pdfs_sains import Pdf  # noqa: E402
from mesure_cout_par_lexeme import (  # noqa: E402
    ENTETE, _police_type3, _procede_glyphe, mots, page_vide)

SEED = 42
BASE = "base_page_vide"
CODES = [30_000_000, 100_000_000]
FORMES = ["tj_litteral", "tj_hexa", "tj_tableau"]
PAR_CHAINE_TJ = 1_000  # codes par chaîne dans le tableau de `TJ`.


def corps(forme, codes):
    if forme == "tj_litteral":
        return "(%s) Tj" % ("A" * codes)
    if forme == "tj_hexa":
        return "<%s> Tj" % ("41" * codes)
    chaine = "(%s)" % ("A" * PAR_CHAINE_TJ)
    return "[%s] TJ" % " -1 ".join([chaine] * (codes // PAR_CHAINE_TJ))


def document(rng, forme, codes):
    pdf = Pdf()
    proc, lg = _procede_glyphe(rng, 12, "l")
    t3 = _police_type3(pdf, proc)
    page = ENTETE + "BT /T3 10 Tf %s ET" % corps(forme, codes)
    pdf.page(page, polices="/T3 %d 0 R" % t3)
    return pdf.fin()


def generer(dossier, seed):
    os.makedirs(dossier, exist_ok=True)
    lignes = []
    octets, _ = page_vide(random.Random("%d:%s" % (seed, BASE)))
    with open(os.path.join(dossier, BASE + ".pdf"), "wb") as f:
        f.write(octets)
    lignes.append("%s\tbase\t0" % (BASE + ".pdf"))
    for forme in FORMES:
        for n in CODES:
            nom = "%s_n%d" % (forme, n)
            octets = document(random.Random("%d:%s" % (seed, nom)), forme, n)
            with open(os.path.join(dossier, nom + ".pdf"), "wb") as f:
                f.write(octets)
            lignes.append("%s\t%s\t%d" % (nom + ".pdf", forme, n))
    with open(os.path.join(dossier, "manifeste.tsv"), "w") as f:
        f.write("\n".join(lignes) + "\n")
    print("%d PDF écrits dans %s (graine %d)" % (len(lignes), dossier, seed))


def lire_mesures(chemin):
    out = {}
    with open(chemin) as f:
        for ligne in f:
            p = ligne.rstrip("\n").split("\t")
            if len(p) >= 5:
                out[(p[0], p[1])] = (p[2], float(p[3]), float(p[4]))
            elif len(p) >= 3:
                out[(p[0], p[1])] = (p[2], None, None)
    return out


def cellule(m):
    v, ms, mo = m
    if ms is None:
        return v, "", ""
    return v, "%.0f" % ms, "%.0f" % mo


def tableau(dossier, mesures_path):
    mes = lire_mesures(mesures_path)
    base = mes.get((BASE + ".pdf", "leve"), ("", None, None))[2]
    print("Base (page presque vide, processus vide compris) : %s Mo\n" %
          ("%.0f" % base if base is not None else "non mesurée"))
    print("| forme | codes | Ko du PDF | main : verdict (motif) | ms | pointe "
          "Mo | budget levé : verdict (motif) | ms | pointe Mo |")
    print("|---|---:|---:|---|---:|---:|---|---:|---:|")
    with open(os.path.join(dossier, "manifeste.tsv")) as f:
        for ligne in f:
            nom, forme, n = ligne.rstrip("\n").split("\t")
            if forme == "base":
                continue
            ko = os.path.getsize(os.path.join(dossier, nom)) / 1024
            d = cellule(mes.get((nom, "defaut"), ("absent", None, None)))
            lv = cellule(mes.get((nom, "leve"), ("absent", None, None)))
            print("| %s | %s | %.0f | %s | %s | %s | %s | %s | %s |" % (
                forme, n, ko, *d, *lv))


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--out", required=True)
    g.add_argument("--seed", type=int, default=SEED)
    t = sp.add_parser("tableau")
    t.add_argument("dossier")
    t.add_argument("mesures")
    a = ap.parse_args()
    if a.cmd == "generer":
        generer(a.out, a.seed)
    else:
        tableau(a.dossier, a.mesures)


if __name__ == "__main__":
    main()
