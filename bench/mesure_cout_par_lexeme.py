#!/usr/bin/env python3
"""Coût de lecture par lexème **exécuté** d'un PDF, par famille (P2-571).

Question : combien de microsecondes coûte un lexème exécuté, selon qu'il
vient du contenu de la page, d'un formulaire dessiné plusieurs fois, d'un
glyphe Type3 affiché sous plusieurs états ou de la cellule d'un motif ? La
spec P2-562 (§ « Compteur proposé ») n'avait qu'un point (0,54 µs par lexème
pour « 20 tailles ») et prenait un plafond commun ; ce banc donne le coût de
chaque famille sur 5 tailles, pour servir d'étalon à P2-574 (pondération par
famille d'opérateurs).

Chemin mesuré : `ingestFile` (package `ecluse_ingest`, lecture d'un PDF seul,
sans détection ni masquage), un PDF par processus, minimum de N passes
(`bench/mesure_cout_pdf.dart`). Ce n'est pas `Ecluse.redact`.

Lexèmes exécutés : calculés **à la construction** (modèle de la spec P2-562 :
contenu de la page + lexèmes de chaque exécution d'un formulaire + lexèmes de
chaque exécution d'un glyphe, une par état de rendu nouveau + 3 par
remplissage pour un motif, multiplicateur de #921). Les documents ne
contiennent ni chaîne ni image en ligne dans les parties comptées : le
nombre de lexèmes d'un contenu est le nombre de mots séparés par des blancs.
Aucune donnée réelle : nombres tirés d'une graine explicite.

Usage :
    python3 bench/mesure_cout_par_lexeme.py generer --out DOSSIER [--seed 42]
    python3 bench/mesure_cout_par_lexeme.py tableau DOSSIER MESURES.tsv
où MESURES.tsv a les colonnes de `mesure_cout_pdf.dart` :
nom, verdict, ms, Mo.
"""

import argparse
import os
import random
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generate_pdfs_sains import Pdf  # noqa: E402

SEED = 42
# Tailles : lexèmes exécutés visés par document (le plafond de la page est
# de 1 000 000 : le plus grand reste dessous).
TAILLES = [10_000, 30_000, 100_000, 300_000, 900_000]
# Nombre d'exécutions de la série « formulaire » à contenu fixe.
EXEC_FORM_FIXE = [10, 30, 100, 300, 900]
BASE = "base_page_vide"


# Une ligne de texte ordinaire en tête de chaque page : sans elle, un PDF de
# tracés seuls est refusé `sans_texte` et ne dit rien du coût d'une lecture
# réussie. 8 lexèmes, comptés dans les exécutés.
ENTETE = "BT /F1 9 Tf 50 800 Td (Patient suivi) Tj ET "


_LEXEME = re.compile(r"\([^()]*\)|<<|>>|\[|\]|[^\s\[\]()<>]+")


def mots(texte):
    """Nombre de lexèmes d'un contenu (règle de `contentTokenCount`) :
    opérateurs, nombres, noms, chaînes littérales sans parenthèse imbriquée,
    `[`, `]`, `<<` et `>>` comptés chacun pour un. Pas d'image en ligne."""
    return len(_LEXEME.findall(texte))


# --- Fragments ------------------------------------------------------------
# Chaque fragment est une suite de lexèmes d'une famille d'opérateurs ; son
# nombre de lexèmes par motif est fixe.

def _x(rng):
    return rng.randrange(1, 590)


def _y(rng):
    return rng.randrange(1, 840)


def frag_l(rng, n):
    return " ".join("%d %d l" % (_x(rng), _y(rng)) for _ in range(n))


def frag_c(rng, n):
    return " ".join("%d %d %d %d %d %d c" % tuple(
        _x(rng) for _ in range(6)) for _ in range(n))


def frag_qq(rng, n):
    return " ".join("q Q" for _ in range(n))


def frag_q(rng, n):
    """`q` sans `Q` : la forme des témoins de #943 (`'q\\n' * 900000`). La
    pile d'états graphiques monte d'un cran par lexème."""
    return " ".join("q" for _ in range(n))


def frag_ref(rng, n):
    return " ".join("%d %d 5 5 re f" % (_x(rng), _y(rng)) for _ in range(n))


# Opérateur -> (fabrique de fragment, lexèmes par motif).
OPS = {
    "l": (frag_l, 3),
    "c": (frag_c, 7),
    "qQ": (frag_qq, 2),
    "q": (frag_q, 1),
    "ref": (frag_ref, 6),
}


def corps_trace(rng, cible, op="l"):
    """Contenu d'environ [cible] lexèmes de la famille [op] (tracé)."""
    fab, par = OPS[op]
    n = max(1, cible // par)
    if op in ("l", "c"):
        t = "0 0 m " + fab(rng, n) + " S"
    elif op == "ref":
        t = fab(rng, n)
    else:
        t = fab(rng, n)
    return t, mots(t)


def corps_texte(rng, cible, op):
    """Texte en police ordinaire : `(mot) Tj` (2 lexèmes) ou
    `[(a) -10 (b)] TJ` (7 lexèmes). Chaînes courtes : une par lexème."""
    lex = "(ab) Tj" if op == "Tj" else "[(a) -10 (b)] TJ"
    par = mots(lex)
    n = max(1, cible // par)
    t = "BT /F1 9 Tf 50 700 Td " + " ".join([lex] * n) + " ET"
    # Les chaînes comptent chacune pour un lexème : `(ab)` est un mot.
    return t, mots(t)


# --- Familles -------------------------------------------------------------

def page_simple(rng, cible, op):
    pdf = Pdf()
    if op in ("Tj", "TJ"):
        c, exec_ = corps_texte(rng, cible, op)
    else:
        c, exec_ = corps_trace(rng, cible, op)
    pdf.page(ENTETE + c)
    return pdf.fin(), exec_ + mots(ENTETE)


def page_vide(rng):
    pdf = Pdf()
    c = "0 0 m 10 10 l S"
    pdf.page(ENTETE + c)
    return pdf.fin(), mots(c) + mots(ENTETE)


def formulaire(rng, longueur, dessins, op="l"):
    """Un formulaire de ~[longueur] lexèmes de la famille [op] dessiné
    [dessins] fois sous le même état (`/X Do`, 2 lexèmes). Le formulaire est
    ré-exécuté à chaque `Do` (`_doXObject`, sans cache de rendu)."""
    pdf = Pdf()
    if op in ("Tj", "TJ"):
        c, lf = corps_texte(rng, longueur, op)
    else:
        c, lf = corps_trace(rng, longueur, op)
    x = pdf.ajoute_flux(
        c, "/Type /XObject /Subtype /Form /BBox [0 0 595 842] "
        "/Resources << /Font << /F1 %d 0 R >> >>" % pdf.helv)
    page = ENTETE + " ".join(["/X Do"] * dessins)
    pdf.page(page, ressources="/XObject << /X %d 0 R >>" % x)
    return pdf.fin(), dessins * (lf + 2) + mots(ENTETE)


def _procede_glyphe(rng, cible, genre):
    """Procédure d'un glyphe de ~[cible] lexèmes. `d1` et ses 6 opérandes
    ouvrent la procédure (7 lexèmes)."""
    corps, _ = corps_trace(rng, cible - 9, genre)
    t = "600 0 0 0 600 700 d1 " + corps.replace(" S", " h f")
    return t, mots(t)


def _police_type3(pdf, procedure):
    g = pdf.ajoute_flux(procedure)
    return pdf.ajoute(
        "<< /Type /Font /Subtype /Type3 /FontBBox [0 0 600 700] "
        "/FontMatrix [0.001 0 0 0.001 0 0] /CharProcs << /A %d 0 R >> "
        "/Encoding << /Type /Encoding /Differences [65 /A] >> "
        "/FirstChar 65 /LastChar 65 /Widths [600] >>" % g)


def type3_tailles(rng, longueur, tailles, genre="l"):
    """Un glyphe de ~[longueur] lexèmes affiché en [tailles] tailles
    distinctes (`Tf`) : une clé de cellule, donc une exécution, par taille
    (spec P2-562, cas « 20 tailles »)."""
    pdf = Pdf()
    proc, lg = _procede_glyphe(rng, longueur, genre)
    t3 = _police_type3(pdf, proc)
    aff = [ENTETE + "BT"]
    for k in range(tailles):
        aff.append("/T3 %d Tf (A) Tj" % (10 + k))
    aff.append("ET")
    page = " ".join(aff)
    pdf.page(page, polices="/T3 %d 0 R" % t3)
    return pdf.fin(), tailles * lg + mots(page)


def type3_meme_etat(rng, longueur, affichages):
    """Témoin : le même glyphe affiché [affichages] fois sous un seul état
    (une chaîne de [affichages] codes). Compté une fois par le modèle (une
    seule clé) ; le coût mesuré dit si la bibliothèque le ré-exécute."""
    pdf = Pdf()
    proc, lg = _procede_glyphe(rng, longueur, "l")
    t3 = _police_type3(pdf, proc)
    page = ENTETE + "BT /T3 10 Tf (%s) Tj ET" % ("A" * affichages)
    pdf.page(page, polices="/T3 %d 0 R" % t3)
    return pdf.fin(), lg + mots(page)


def motif(rng, longueur, remplissages, carreaux, op="l"):
    """Cellule de motif de ~[longueur] lexèmes, remplie [remplissages] fois.
    Le modèle de #921 compte 3 exécutions de la cellule par remplissage.
    [carreaux] : « fin » (pavage de la page entière, la bibliothèque
    enregistre la cellule une fois) ou « un » (un seul carreau, rejoué)."""
    pdf = Pdf()
    if op in ("Tj", "TJ"):
        c, lm = corps_texte(rng, longueur, op)
    else:
        c, lm = corps_trace(rng, longueur, op)
    if carreaux == "fin":
        pas, zone = 10, "0 0 595 842"
    else:
        pas, zone = 300, "0 0 250 350"
    m = pdf.ajoute_flux(
        c, "/PatternType 1 /PaintType 1 /TilingType 1 /BBox [0 0 %d %d] "
        "/XStep %d /YStep %d /Resources << /Font << /F1 %d 0 R >> >>"
        % (pas, pas, pas, pas, pdf.helv))
    page = ENTETE + " ".join(
        ["/Pattern cs /P0 scn %s re f" % zone] * remplissages)
    pdf.page(page, ressources="/Pattern << /P0 %d 0 R >>" % m)
    return pdf.fin(), remplissages * 3 * lm + mots(page)


# --- Plan de mesure -------------------------------------------------------

def plan():
    """Liste (nom, famille, taille visée, fabrique(rng)->(octets, exécutés))."""
    out = [(BASE, "base", 0, lambda rng: page_vide(rng))]
    for op in ("l", "c", "qQ", "q", "ref", "Tj", "TJ"):
        for t in TAILLES:
            out.append(("page_%s_%d" % (op, t), "page:" + op, t,
                        lambda rng, t=t, op=op: page_simple(rng, t, op)))
    # Formulaire : longueur croissante, 10 dessins, par famille d'opérateurs.
    for op in ("l", "qQ", "q", "Tj"):
        for t in TAILLES:
            out.append(("form_%s_L_%d" % (op, t),
                        "formulaire:%s, L variable (10 Do)" % op, t,
                        lambda rng, t=t, op=op: formulaire(
                            rng, t // 10, 10, op)))
    # Formulaire : 1 000 lexèmes, dessins croissants.
    for op in ("l", "q"):
        for d in EXEC_FORM_FIXE:
            out.append(("form_%s_n_%d" % (op, d),
                        "formulaire:%s, n variable (L = 1 000)" % op,
                        d * 1002,
                        lambda rng, d=d, op=op: formulaire(
                            rng, 1000, d, op)))
    # Type3 : glyphe de 1 000 lexèmes, tailles croissantes (la série de la
    # spec), puis glyphe de longueur croissante en 10 tailles.
    for op in ("l", "q"):
        for k in (10, 30, 100, 300, 900):
            out.append(("t3_%s_k_%d" % (op, k),
                        "type3:%s, k tailles (L = 1 000)" % op, k * 1000,
                        lambda rng, k=k, op=op: type3_tailles(
                            rng, 1000, k, op)))
    for op in ("l", "c", "qQ", "q", "ref"):
        for t in TAILLES:
            out.append(("t3_%s_L_%d" % (op, t),
                        "type3:%s, L variable (10 tailles)" % op, t,
                        lambda rng, t=t, op=op: type3_tailles(
                            rng, t // 10, 10, op)))
    for a in (10, 100, 1000, 10000, 100000):
        out.append(("t3_meme_%d" % a, "type3:témoin même état (L = 10 000)",
                    10_000,
                    lambda rng, a=a: type3_meme_etat(rng, 10_000, a)))
    # Motif : 10 remplissages, cellule croissante, deux géométries.
    for op in ("l", "q", "Tj"):
        for geo in ("fin", "un"):
            for t in TAILLES:
                out.append(("motif_%s_%s_%d" % (op, geo, t),
                            "motif:%s, %s" % (op, geo), t,
                            lambda rng, t=t, geo=geo, op=op:
                            motif(rng, t // 30, 10, geo, op)))
    return out


def generer(dossier, seed):
    os.makedirs(dossier, exist_ok=True)
    lignes = []
    for nom, famille, cible, fab in plan():
        rng = random.Random("%d:%s" % (seed, nom))
        octets, exec_ = fab(rng)
        with open(os.path.join(dossier, nom + ".pdf"), "wb") as f:
            f.write(octets)
        lignes.append("%s\t%s\t%d\t%d" % (nom + ".pdf", famille, cible, exec_))
    with open(os.path.join(dossier, "manifeste.tsv"), "w") as f:
        f.write("\n".join(lignes) + "\n")
    print("%d PDF écrits dans %s (graine %d)" % (len(lignes), dossier, seed))


# --- Tableau --------------------------------------------------------------

def regression(points):
    """Moindres carrés ms = a + b·exécutés : (a en ms, b en µs/lexème, r²)."""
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
    r2 = 1 - sres / syy if syy else 1.0
    return a, b * 1000, r2


def lire_mesures(chemin):
    out = {}
    with open(chemin) as f:
        for ligne in f:
            p = ligne.rstrip("\n").split("\t")
            if len(p) >= 4:
                out[p[0]] = (p[1], float(p[2]), float(p[3]))
            elif len(p) >= 2:
                out[p[0]] = (p[1], None, None)
    return out


def tableau(dossier, mesures_path):
    manifeste = []
    with open(os.path.join(dossier, "manifeste.tsv")) as f:
        for ligne in f:
            nom, fam, cible, ex = ligne.rstrip("\n").split("\t")
            manifeste.append((nom, fam, int(cible), int(ex)))
    mes = lire_mesures(mesures_path)
    base = mes.get(BASE + ".pdf", ("", None, None))[1] or 0.0
    familles = []
    for _, fam, _, _ in manifeste:
        if fam != "base" and fam not in familles:
            familles.append(fam)
    print("Base (page presque vide, minimum des passes) : %.1f ms\n" % base)
    resume = []
    for fam in familles:
        print("### %s\n" % fam)
        print("| document | lexèmes exécutés | verdict | ms | ms nets | "
              "µs par lexème (net) | Mo |")
        print("|---|---:|---|---:|---:|---:|---:|")
        pts = []
        for nom, f, _, ex in manifeste:
            if f != fam:
                continue
            v, ms, mo = mes.get(nom, ("absent", None, None))
            if ms is None:
                print("| %s | %d | %s | | | | |" % (nom, ex, v))
                continue
            net = ms - base
            us = net * 1000 / ex
            print("| %s | %d | %s | %.1f | %.1f | %.2f | %.0f |" % (
                nom[:-4], ex, v, ms, net, us, mo))
            if v == "lu":
                pts.append((ex, ms))
        reg = regression(pts)
        if reg:
            a, b, r2 = reg
            print("\nPente (moindres carrés, documents lus) : %.2f µs par "
                  "lexème, ordonnée %.1f ms, r² %.3f.\n" % (b, a, r2))
            resume.append((fam, b, a, r2, len(pts)))
        else:
            print("\nPas assez de documents lus pour une pente.\n")
    print("### Résumé\n")
    print("| famille | pente (µs/lexème) | ordonnée (ms) | r² | n lus |")
    print("|---|---:|---:|---:|---:|")
    for fam, b, a, r2, n in resume:
        print("| %s | %.2f | %.1f | %.3f | %d |" % (fam, b, a, r2, n))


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
