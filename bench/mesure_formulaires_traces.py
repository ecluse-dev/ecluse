#!/usr/bin/env python3
"""Formulaires sains riches en tracés : verdict de `main` et coût avec budget
levé (P2-582).

Question : un formulaire PDF sain (cadres, traits, courbes : un `Form XObject`
de 100 000 à 2 millions de lexèmes de tracé) dessiné de 1 à 30 fois (`/X Do`)
est-il lu ou refusé sur `main`, pour quel motif, et combien de temps et de
mémoire coûterait sa lecture si le budget de lexèmes par page (1 000 000,
`maxTokensPerPage`) était levé ? Le modèle de #943 compte, à chaque `Do`, tous
les lexèmes du formulaire : un formulaire d'un million de lexèmes dessiné deux
fois dépasse le budget, même s'il est sain. Ce banc donne, par document, le
verdict réel de `main`, le verdict que prédit le modèle, et le coût mesuré
sans budget, pour décider si le budget doit être pondéré (P2-574) ou levé pour
cette famille.

Chemin mesuré : `ingestPdf` (package `ecluse_ingest`), lecture d'un PDF seul,
sans détection ni masquage, un PDF par processus (`bench/mesure_memoire_pdf.dart`,
via `bench/mesure_memoire_pdf.sh`). Ce n'est pas `Ecluse.redact`. Deux passes
par document : budget de `main`, puis budget levé (les autres plafonds de
`PdfGraphicsTextSource` restent ceux de `main`).

Lexèmes exécutés : calculés **à la construction**, comme dans
`mesure_cout_par_lexeme.py` (`formulaire()`) : dessins × (lexèmes du formulaire
+ 2 pour `/X Do`) + lexèmes de l'en-tête de texte. Aucune donnée réelle :
coordonnées tirées d'une graine explicite (42 par défaut), chaque document a sa
propre graine dérivée de son nom.

Usage :
    python3 bench/mesure_formulaires_traces.py generer --out DOSSIER [--seed 42]
    python3 bench/mesure_formulaires_traces.py tableau DOSSIER MESURES.tsv
où MESURES.tsv a les colonnes : nom, mode (defaut|leve), verdict, ms, Mo.
En une commande : bash bench/mesure_memoire_pdf.sh bench/mesure_formulaires_traces.py 42 1
"""

import argparse
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mesure_cout_par_lexeme import ENTETE, formulaire, mots, page_vide  # noqa: E402

SEED = 42
BASE = "base_page_vide"
BUDGET = 1_000_000  # `maxTokensPerPage` de main.
LONGUEURS = [100_000, 300_000, 1_000_000, 2_000_000]
DESSINS = [1, 3, 10, 30]
# Familles d'opérateurs de tracé. La série principale (`l`) a la grille
# complète ; `c` (courbes) et `ref` (rectangles pleins) en ont les quatre
# coins, faute de temps de mesure pour 16 documents chacune.
GRILLE_COINS = [(100_000, 1), (100_000, 30), (2_000_000, 1), (2_000_000, 30)]


def plan():
    """(nom, famille, opérateur, longueur du formulaire, dessins)."""
    out = []
    for L in LONGUEURS:
        for d in DESSINS:
            out.append(("form_l_%d_x%d" % (L, d), "l", "l", L, d))
    for op in ("c", "ref"):
        for L, d in GRILLE_COINS:
            out.append(("form_%s_%d_x%d" % (op, L, d), op, op, L, d))
    return out


def generer(dossier, seed):
    os.makedirs(dossier, exist_ok=True)
    lignes = []
    octets, exec_ = page_vide(random.Random("%d:%s" % (seed, BASE)))
    with open(os.path.join(dossier, BASE + ".pdf"), "wb") as f:
        f.write(octets)
    lignes.append("%s\tbase\t-\t0\t0\t%d" % (BASE + ".pdf", exec_))
    for nom, fam, op, L, d in plan():
        rng = random.Random("%d:%s" % (seed, nom))
        octets, exec_ = formulaire(rng, L, d, op)
        with open(os.path.join(dossier, nom + ".pdf"), "wb") as f:
            f.write(octets)
        lignes.append("%s\t%s\t%s\t%d\t%d\t%d" % (nom + ".pdf", fam, op, L, d,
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


def accord(verdict, exec_):
    """Le modèle dit « lu » si les lexèmes exécutés tiennent dans le budget.
    Retourne « oui » si le verdict de main concorde, sinon le sens de
    l'écart : « lu au-dessus » (lu alors que le modèle refuse) ou « refusé
    en dessous » (refus alors que le modèle lit : faux refus du modèle)."""
    lu = verdict == "lu"
    attendu = exec_ <= BUDGET
    if lu == attendu:
        return "oui"
    return "lu au-dessus" if lu else "refusé en dessous"


def marginal(manifeste, mes, fam):
    """Pour chaque longueur de la famille : temps du premier dessin (budget
    levé), coût de chaque dessin supplémentaire, et pointe. Le modèle de #943
    compte chaque dessin au prix du premier ; si le coût marginal est très
    inférieur, le budget surestime ce que coûte la lecture."""
    par_L = {}
    for nom, f, L, d, ex in manifeste:
        if f != fam:
            continue
        vl, msl, mo = mes.get((nom + ".pdf", "leve"), ("absent", None, None))
        if vl == "lu" and msl is not None:
            par_L.setdefault(L, []).append((d, msl, mo))
    lignes = []
    for L in sorted(par_L):
        pts = sorted(par_L[L])
        if len(pts) < 2:
            continue
        d1, ms1, _ = pts[0]
        dn, msn, _ = pts[-1]
        marg = (msn - ms1) / (dn - d1)
        lignes.append((L, d1, ms1, dn, msn, marg, max(m for *_, m in pts)))
    if not lignes:
        return
    print("\nCoût marginal d'un dessin supplémentaire (budget levé) :\n")
    print("| lexèmes du formulaire | ms au 1er dessin | ms au plus grand "
          "nombre de dessins | ms par dessin supplémentaire | rapport au "
          "1er dessin | pointe max Mo |")
    print("|---:|---:|---:|---:|---:|---:|")
    for L, d1, ms1, dn, msn, marg, mo in lignes:
        print("| %d | %.0f (%d dessin) | %.0f (%d dessins) | %.1f | %.2f | %.0f |"
              % (L, ms1, d1, msn, dn, marg, marg / ms1 if ms1 else 0, mo))


def tableau(dossier, mesures_path):
    manifeste = []
    with open(os.path.join(dossier, "manifeste.tsv")) as f:
        for ligne in f:
            nom, fam, op, L, d, ex = ligne.rstrip("\n").split("\t")
            if fam == "base":
                continue
            manifeste.append((nom[:-4], fam, int(L), int(d), int(ex)))
    mes = lire_mesures(mesures_path)
    base = mes.get((BASE + ".pdf", "leve"), ("", None, None))[2] or 0.0
    print("Base (page presque vide, processus vide compris) : %.0f Mo\n" % base)
    print("Budget de main : %d lexèmes exécutés par page.\n" % BUDGET)
    ecarts = []
    familles = []
    for _, fam, *_ in manifeste:
        if fam not in familles:
            familles.append(fam)
    for fam in familles:
        print("### Famille `%s`\n" % fam)
        print("| document | lexèmes du formulaire | dessins | exécutés (modèle) | "
              "verdict de main | ms (main) | accord avec le modèle | "
              "budget levé : verdict | ms | pointe Mo | µs par lexème exécuté |")
        print("|---|---:|---:|---:|---|---:|---|---|---:|---:|---:|")
        pts_ms, pts_mo = [], []
        for nom, f, L, d, ex in manifeste:
            if f != fam:
                continue
            vd, msd, _ = mes.get((nom + ".pdf", "defaut"), ("absent", None, None))
            vl, msl, mo = mes.get((nom + ".pdf", "leve"), ("absent", None, None))
            ac = accord(vd, ex) if vd != "absent" and not vd.startswith(
                ("delai", "plantage")) else "n/a"
            if ac not in ("oui", "n/a"):
                ecarts.append((nom, vd, ex, ac))
            if msl is None:
                print("| %s | %d | %d | %d | %s | %s | %s | %s | | | |" % (
                    nom, L, d, ex, vd, "%.0f" % msd if msd is not None else "",
                    ac, vl))
                continue
            us = msl * 1000.0 / ex
            print("| %s | %d | %d | %d | %s | %s | %s | %s | %.0f | %.0f | %.2f |"
                  % (nom, L, d, ex, vd,
                     "%.0f" % msd if msd is not None else "", ac, vl, msl, mo,
                     us))
            if vl == "lu":
                pts_ms.append((ex, msl))
                pts_mo.append((ex, mo))
        r = regression(pts_ms)
        rm = regression(pts_mo)
        if r:
            print("\nTemps, budget levé : %.0f ms + %.3f µs par lexème exécuté "
                  "(moindres carrés, r² %.3f, %d points)." % (
                      r[0], r[1] * 1000, r[2], len(pts_ms)))
        if rm:
            print("Pointe, budget levé : %.0f Mo + %.0f octets par lexème "
                  "exécuté (r² %.3f)." % (rm[0], rm[1] * 1024 * 1024, rm[2]))
        marginal(manifeste, mes, fam)
        print()
    print("### Écarts entre le verdict de main et le modèle de #943\n")
    if not ecarts:
        print("Aucun : main lit exactement les documents dont les lexèmes "
              "exécutés tiennent dans le budget.")
    else:
        print("| document | verdict de main | exécutés (modèle) | écart |")
        print("|---|---|---:|---|")
        for nom, vd, ex, ac in ecarts:
            print("| %s | %s | %d | %s |" % (nom, vd, ex, ac))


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
