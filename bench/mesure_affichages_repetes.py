#!/usr/bin/env python3
"""Coût d'affichages répétés d'un glyphe Type3 sous un même état (P2-583).

Question : un texte en police Type3 qui répète le même code (jusqu'à
10 millions de codes dans une chaîne) sous une taille de police et une matrice
inchangées est compté une seule fois par le modèle de #943 (une clé de cellule
par code et par état : une exécution de la procédure du glyphe). Que coûte
pourtant sa lecture, en temps et en mémoire, quand le nombre de codes monte,
et sur quel motif `main` refuse-t-il (ou lit-il) ? Le banc `type3_meme_etat`
de P2-571 s'arrêtait à 100 000 codes ; celui-ci monte à 10 millions, pour une
procédure courte (10 lexèmes) et une procédure de 1 000 lexèmes, en une chaîne
ou en 1 000 chaînes.

Chemin mesuré : `ingestPdf` (package `ecluse_ingest`), lecture d'un PDF seul,
sans détection ni masquage, un PDF par processus (`bench/mesure_memoire_pdf.dart`,
via `bench/mesure_memoire_pdf.sh`). Ce n'est pas `Ecluse.redact`. Deux passes
par document : budget de `main`, puis budget de lexèmes levé (les autres
plafonds de `PdfGraphicsTextSource` restent ceux de `main`).

Lexèmes exécutés (modèle de #943) : calculés à la construction : lexèmes de la
procédure du glyphe (une exécution) + lexèmes du contenu de page ; la chaîne de
codes compte pour un lexème. Aucune donnée réelle : le glyphe est un tracé
constant, le texte est une lettre répétée ; la graine ne sert qu'à tirer les
coordonnées du tracé (42 par défaut).

Usage :
    python3 bench/mesure_affichages_repetes.py generer --out DOSSIER [--seed 42]
    python3 bench/mesure_affichages_repetes.py tableau DOSSIER MESURES.tsv
où MESURES.tsv a les colonnes : nom, mode (defaut|leve), verdict, ms, Mo.
En une commande : bash bench/mesure_memoire_pdf.sh bench/mesure_affichages_repetes.py 42 1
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
BUDGET = 1_000_000  # `maxTokensPerPage` de main.
CODES = [1_000, 10_000, 100_000, 1_000_000, 3_000_000, 10_000_000]
LONGUEURS = [10, 1_000]
# Série « plusieurs chaînes » : même nombre de codes en 1 000 chaînes.
CHAINES = 1_000
CODES_CHAINES = [1_000_000, 10_000_000]


def affichages(rng, longueur, codes, chaines=1):
    """Un glyphe de ~[longueur] lexèmes affiché [codes] fois sous un seul
    état, en [chaines] chaînes `Tj` (une seule matrice, une seule taille).
    Renvoie (octets, lexèmes exécutés du modèle)."""
    pdf = Pdf()
    proc, lg = _procede_glyphe(rng, max(longueur, 12), "l")
    t3 = _police_type3(pdf, proc)
    par = codes // chaines
    corps = " ".join("(%s) Tj" % ("A" * par) for _ in range(chaines))
    page = ENTETE + "BT /T3 10 Tf %s ET" % corps
    pdf.page(page, polices="/T3 %d 0 R" % t3)
    return pdf.fin(), lg + mots(page)


def plan():
    """(nom, famille, longueur du glyphe, codes, chaînes)."""
    out = []
    for L in LONGUEURS:
        for n in CODES:
            out.append(("t3_une_chaine_L%d_n%d" % (L, n),
                        "une chaîne, L = %d" % L, L, n, 1))
    for n in CODES_CHAINES:
        out.append(("t3_%d_chaines_L1000_n%d" % (CHAINES, n),
                    "%d chaînes, L = 1000" % CHAINES, 1000, n, CHAINES))
    return out


def generer(dossier, seed):
    os.makedirs(dossier, exist_ok=True)
    lignes = []
    octets, exec_ = page_vide(random.Random("%d:%s" % (seed, BASE)))
    with open(os.path.join(dossier, BASE + ".pdf"), "wb") as f:
        f.write(octets)
    lignes.append("%s\tbase\t0\t0\t1\t%d" % (BASE + ".pdf", exec_))
    for nom, fam, L, n, ch in plan():
        rng = random.Random("%d:%s" % (seed, nom))
        octets, exec_ = affichages(rng, L, n, ch)
        with open(os.path.join(dossier, nom + ".pdf"), "wb") as f:
            f.write(octets)
        lignes.append("%s\t%s\t%d\t%d\t%d\t%d" % (nom + ".pdf", fam, L, n, ch,
                                                    exec_))
    with open(os.path.join(dossier, "manifeste.tsv"), "w") as f:
        f.write("\n".join(lignes) + "\n")
    print("%d PDF écrits dans %s (graine %d)" % (len(lignes), dossier, seed))


# --- Tableau --------------------------------------------------------------

def regression(points):
    """Moindres carrés y = a + b·x : (a, b, r²)."""
    n = len(points)
    if n < 2:
        return None
    mx = sum(x for x, _ in points) / n
    my = sum(y for _, y in points) / n
    sxx = sum((x - mx) ** 2 for x, _ in points)
    if sxx == 0:
        return None
    b = sum((x - mx) * (y - my) for x, y in points) / sxx
    a = my - b * mx
    syy = sum((y - my) ** 2 for _, y in points)
    sres = sum((y - (a + b * x)) ** 2 for x, y in points)
    return a, b, (1 - sres / syy if syy else 1.0)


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


def tableau(dossier, mesures_path, seuil_mo=300):
    manifeste = []
    with open(os.path.join(dossier, "manifeste.tsv")) as f:
        for ligne in f:
            nom, fam, L, n, ch, ex = ligne.rstrip("\n").split("\t")
            if fam == "base":
                continue
            manifeste.append((nom[:-4], fam, int(L), int(n), int(ch), int(ex)))
    mes = lire_mesures(mesures_path)
    base = mes.get((BASE + ".pdf", "leve"), ("", None, None))[2] or 0.0
    print("Base (page presque vide, processus vide compris) : %.0f Mo\n" % base)
    print("Budget de main : %d lexèmes exécutés par page ; le modèle de #943 "
          "compte une exécution du glyphe par état, quel que soit le nombre "
          "de codes.\n" % BUDGET)
    familles = []
    for _, fam, *_ in manifeste:
        if fam not in familles:
            familles.append(fam)
    for fam in familles:
        print("### %s\n" % fam)
        print("| document | Ko du PDF | codes | exécutés (modèle) | verdict de "
              "main | ms (main) | pointe Mo (main) | budget levé : verdict | ms "
              "| pointe Mo | ns par code | octets par code (net) |")
        print("|---|---:|---:|---:|---|---:|---:|---|---:|---:|---:|---:|")
        pts_ms, pts_mo = [], []
        for nom, f, L, n, ch, ex in manifeste:
            if f != fam:
                continue
            vd, msd, mod = mes.get((nom + ".pdf", "defaut"),
                                   ("absent", None, None))
            vl, msl, mo = mes.get((nom + ".pdf", "leve"), ("absent", None, None))
            sd = "%.0f" % msd if msd is not None else ""
            sm = "%.0f" % mod if mod is not None else ""
            ko = os.path.getsize(os.path.join(dossier, nom + ".pdf")) / 1024
            if msl is None:
                print("| %s | %.0f | %d | %d | %s | %s | %s | %s | | | | |" % (
                    nom, ko, n, ex, vd, sd, sm, vl))
                continue
            net = max(mo - base, 0.0) * 1024 * 1024 / n
            print("| %s | %.0f | %d | %d | %s | %s | %s | %s | %.0f | %.0f | "
                  "%.0f | %.1f |" % (nom, ko, n, ex, vd, sd, sm, vl, msl, mo,
                                     msl * 1e6 / n, net))
            if vl == "lu":
                pts_ms.append((n, msl))
                pts_mo.append((n, mo))
        r = regression(pts_ms)
        rm = regression(pts_mo)
        if r:
            print("\nTemps, budget levé : %.0f ms + %.1f ns par code "
                  "(moindres carrés, r² %.3f, %d points)." % (
                      r[0], r[1] * 1e6, r[2], len(pts_ms)))
        if rm:
            print("Pointe, budget levé : %.0f Mo + %.1f octets par code "
                  "(r² %.3f)." % (rm[0], rm[1] * 1024 * 1024, rm[2]))
            if rm[1] > 0 and seuil_mo > rm[0]:
                print("Codes admis sous %d Mo de pointe : %d (extrapolation "
                      "de la droite, non mesurée au-delà de 10 000 000)." % (
                          seuil_mo, int((seuil_mo - rm[0]) / rm[1])))
        print()
    refus = {}
    for nom, *_ in manifeste:
        v = mes.get((nom + ".pdf", "defaut"), ("absent",))[0]
        refus.setdefault(v, []).append(nom)
    print("### Verdicts de main\n")
    print("| verdict | documents |")
    print("|---|---:|")
    for v, noms in sorted(refus.items()):
        print("| %s | %d |" % (v, len(noms)))


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--out", required=True)
    g.add_argument("--seed", type=int, default=SEED)
    t = sp.add_parser("tableau")
    t.add_argument("dossier")
    t.add_argument("mesures")
    t.add_argument("--seuil-mo", type=int, default=300)
    a = ap.parse_args()
    if a.cmd == "generer":
        generer(a.out, a.seed)
    else:
        tableau(a.dossier, a.mesures, a.seuil_mo)


if __name__ == "__main__":
    main()
