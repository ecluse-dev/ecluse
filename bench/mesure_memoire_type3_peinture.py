#!/usr/bin/env python3
"""Mémoire de pointe par remplissage ou trait exécuté dans un glyphe Type3
peint (P2-578).

Question : un glyphe Type3 dont la procédure peint (`f`, `S`, `B`) ou découpe
(`W n`) est ré-exécuté à chaque taille de police nouvelle. Combien d'octets de
mémoire de pointe coûte une peinture exécutée, par opérateur, et quel poids
(lexèmes comptés par peinture exécutée) borne la pointe sous un seuil ? Le
budget actuel de `main` compte des lexèmes ; P2-574 (#957) le pondère par
famille d'opérateurs et la sonde de #957 a vu environ 500 Mo juste sous le
budget pour des `re f`. Ce banc isole la mémoire, sans changer `lib/`.

Chemin mesuré : `ingestPdf` (package `ecluse_ingest`), lecture d'un PDF seul,
sans détection ni masquage, un PDF par processus (`bench/mesure_memoire_pdf.dart`).
Ce n'est pas `Ecluse.redact`. Mémoire = `ProcessInfo.maxRss` du processus
(pointe, tout compris : le processus vide pèse déjà une dizaine de Mo, donnés
par le document de base).

Deux passes de mesure par document : budget de `main` (verdict de `main`),
puis budget de lexèmes levé (la pointe que la lecture atteindrait si le
budget laissait passer ce document). Les peintures exécutées sont calculées
**à la construction** : glyphes G × tailles k × peintures par glyphe L, une
exécution par couple (code, taille) tant que la page tient sous 1 024
cellules de glyphe (`_maxType3Cells`, voir `pdf_executed_tokens.dart`).

Aucune donnée réelle : texte et coordonnées constants, graine explicite
(elle ne sert qu'à ordonner les codes de glyphe).

Usage :
    python3 bench/mesure_memoire_type3_peinture.py generer --out DOSSIER [--seed 42]
    python3 bench/mesure_memoire_type3_peinture.py tableau DOSSIER MESURES.tsv [--seuil-mo 300]
où MESURES.tsv a les colonnes : nom, mode (defaut|leve), verdict, ms, Mo.
"""

import argparse
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generate_pdfs_sains import Pdf  # noqa: E402
from mesure_cout_par_lexeme import ENTETE, mots  # noqa: E402

SEED = 42
BASE = "base_page_vide"
BUDGET = 1_000_000  # `maxTokensPerPage` de main.
GLYPHES = 26
TAILLES_K = 20  # tailles de police distinctes de la série principale.
# Peintures par glyphe de la série principale : 5 tailles de document.
LONGUEURS = [100, 300, 1000, 3000, 9000]
# Série « au-delà des cellules » : L fixe, k croissant ; 26 × k dépasse 1 024
# cellules à partir de k = 40.
K_SERIE = [8, 20, 40, 80]
L_SERIE = 1000

# Opérateur -> fragment de procédure (une peinture ou un découpage).
FRAGMENTS = {
    "re f": "0 0 10 10 re f",
    "m l l h f": "0 0 m 10 0 l 10 10 l h f",
    "m l S": "0 0 m 10 10 l S",
    "re B": "0 0 10 10 re B",
    "re W n": "0 0 10 10 re W n",
}
NOMS = {"re f": "ref", "m l l h f": "poly", "m l S": "mlS", "re B": "reB",
        "re W n": "reWn"}


def lexemes_par_peinture(op):
    return mots(FRAGMENTS[op])


def glyphes_type3(rng, op, peintures, k, g=GLYPHES):
    """Une police Type3 de [g] glyphes de [peintures] peintures de la famille
    [op], affichés chacun en [k] tailles de police distinctes. Renvoie
    (octets, peintures exécutées, lexèmes exécutés du modèle de #943 :
    contenu de page + procédure de chaque exécution)."""
    pdf = Pdf()
    frag = FRAGMENTS[op]
    codes = list(range(65, 65 + g))
    rng.shuffle(codes)  # la graine ne sert qu'à l'ordre des codes
    procedure = "600 0 0 0 600 700 d1 " + " ".join([frag] * peintures)
    procs = [pdf.ajoute_flux(procedure) for _ in codes]
    noms = " ".join("/G%d %d 0 R" % (c, p) for c, p in zip(codes, procs))
    diffs = " ".join("%d /G%d" % (c, c) for c in codes)
    lo, hi = min(codes), max(codes)
    larg = " ".join(["600"] * (hi - lo + 1))
    t3 = pdf.ajoute(
        "<< /Type /Font /Subtype /Type3 /FontBBox [0 0 600 700] "
        "/FontMatrix [0.001 0 0 0.001 0 0] /CharProcs << %s >> "
        "/Encoding << /Type /Encoding /Differences [%s] >> "
        "/FirstChar %d /LastChar %d /Widths [%s] >>" % (noms, diffs, lo, hi, larg))
    chaine = "".join(chr(c) for c in sorted(codes))
    page = ENTETE + "BT " + " ".join(
        "/T3 %d Tf (%s) Tj" % (10 + i, chaine) for i in range(k)) + " ET"
    pdf.page(page, polices="/T3 %d 0 R" % t3)
    exec_pe = g * k * peintures
    exec_lex = g * k * mots(procedure) + mots(page)
    return pdf.fin(), exec_pe, exec_lex


def base_vide():
    pdf = Pdf()
    c = "0 0 m 10 10 l S"
    pdf.page(ENTETE + c)
    return pdf.fin(), 0, mots(c) + mots(ENTETE)


def plan():
    """(nom, famille, opérateur, L, k) ; la base est à part."""
    out = []
    for op in FRAGMENTS:
        for L in LONGUEURS:
            out.append(("t3_%s_L_%d" % (NOMS[op], L), "L:" + op, op, L,
                        TAILLES_K))
    for k in K_SERIE:
        out.append(("t3_ref_k_%d" % k, "k:re f", "re f", L_SERIE, k))
    return out


def generer(dossier, seed):
    os.makedirs(dossier, exist_ok=True)
    lignes = []
    octets, pe, lex = base_vide()
    with open(os.path.join(dossier, BASE + ".pdf"), "wb") as f:
        f.write(octets)
    lignes.append("%s\tbase\t-\t0\t0\t%d" % (BASE + ".pdf", lex))
    for nom, fam, op, L, k in plan():
        rng = random.Random("%d:%s" % (seed, nom))
        octets, pe, lex = glyphes_type3(rng, op, L, k)
        with open(os.path.join(dossier, nom + ".pdf"), "wb") as f:
            f.write(octets)
        lignes.append("%s\t%s\t%s\t%d\t%d\t%d" % (nom + ".pdf", fam, op, pe,
                                                   lex, k))
    with open(os.path.join(dossier, "manifeste.tsv"), "w") as f:
        f.write("\n".join(lignes) + "\n")
    print("%d PDF écrits dans %s (graine %d)" % (len(lignes), dossier, seed))


# --- Tableau --------------------------------------------------------------

def regression(points):
    """Moindres carrés mo = a + b·x : (a, b, r²), x en peintures."""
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


def poids_propose(a, b, seuil_mo, budget=BUDGET):
    """Lexèmes à compter par peinture exécutée pour que le budget n'admette
    jamais plus de peintures que le seuil mémoire n'en tolère. Pointe =
    a + b·peintures ; peintures admises P = (seuil − a) / b ; poids =
    budget / P, arrondi au-dessus."""
    if b <= 0 or seuil_mo <= a:
        return None
    pmax = (seuil_mo - a) / b
    return int(-(-budget // pmax)), int(pmax)


def tableau(dossier, mesures_path, seuil):
    manifeste = []
    with open(os.path.join(dossier, "manifeste.tsv")) as f:
        for ligne in f:
            nom, fam, op, pe, lex, k = ligne.rstrip("\n").split("\t")
            manifeste.append((nom[:-4], fam, op, int(pe), int(lex), int(k)))
    mes = lire_mesures(mesures_path)
    base = mes.get((BASE + ".pdf", "leve"), ("", None, None))[2] or 0.0
    print("Base (page presque vide, processus vide compris) : %.0f Mo\n" % base)
    familles = []
    for _, fam, *_ in manifeste:
        if fam != "base" and fam not in familles:
            familles.append(fam)
    resume = []
    for fam in familles:
        print("### %s\n" % fam)
        print("| document | peintures exécutées | lexèmes exécutés (modèle de main) |"
              " verdict de main | ms (main) | budget levé : verdict | ms | pointe Mo |"
              " octets par peinture (net) |")
        print("|---|---:|---:|---|---:|---|---:|---:|---:|")
        pts = []
        op = None
        for nom, f, o, pe, lex, k in manifeste:
            if f != fam:
                continue
            op = o
            vd, msd, _ = mes.get((nom + ".pdf", "defaut"), ("absent", None, None))
            vl, msl, mo = mes.get((nom + ".pdf", "leve"), ("absent", None, None))
            if mo is None:
                print("| %s | %d | %d | %s | | %s | | | |" % (nom, pe, lex, vd, vl))
                continue
            net = max(mo - base, 0.0) * 1024 * 1024 / pe
            print("| %s | %d | %d | %s | %s | %s | %.0f | %.0f | %.0f |" % (
                nom, pe, lex, vd, "%.0f" % msd if msd is not None else "",
                vl, msl, mo, net))
            if vl == "lu" and fam.startswith("L:"):
                pts.append((pe, mo))
        reg = regression(pts)
        if reg and fam.startswith("L:"):
            a, b, r2 = reg
            pr = poids_propose(a, b, seuil)
            resume.append((op, a, b, r2, len(pts), pr))
            print("\nPointe = %.0f Mo + %.0f octets × peintures exécutées "
                  "(moindres carrés, r² %.3f, %d points).\n" % (
                      a, b * 1024 * 1024, r2, len(pts)))
        else:
            print()
    print("### Résumé et poids proposé (seuil %d Mo, budget de %d lexèmes)\n"
          % (seuil, BUDGET))
    print("| opérateur | octets par peinture | ordonnée Mo | r² | n | lexèmes déjà "
          "comptés par peinture | peintures admises sous le seuil | poids "
          "proposé (lexèmes par peinture) | peintures admises par ce poids | "
          "peintures admises par main | pointe estimée sur main (Mo) |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
    for op, a, b, r2, n, pr in resume:
        deja = lexemes_par_peinture(op)
        sur_main = BUDGET // deja
        est = a + b * sur_main
        if pr is None:
            print("| %s | %.0f | %.0f | %.3f | %d | %d | | aucun | | %d | %.0f |"
                  % (op, b * 1024 * 1024, a, r2, n, deja, sur_main, est))
            continue
        w, pmax = pr
        print("| %s | %.0f | %.0f | %.3f | %d | %d | %d | %d | %d | %d | %.0f |"
              % (op, b * 1024 * 1024, a, r2, n, deja, pmax, w, BUDGET // w,
                 sur_main, est))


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
