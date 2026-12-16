#!/usr/bin/env python3
"""Rejeu du témoin sans donnée personnelle commit par commit (P2-646).

Mesure seule : trouve les commits de `main` qui changent l'ensemble des
documents du témoin masqués à tort par Écluse. Aucun fichier de `packages/`
n'est modifié : chaque commit est extrait dans un worktree jetable.

Chemin mesuré : `Ecluse.redact`, un appel par document (ce que reçoit le LLM),
via `packages/ecluse_redact/bin/run_dossiers_bench.dart` **du commit rejoué**.
Le corpus est le même pour tous les commits (graine 42, générateur du commit
courant), pour que seule la détection varie.

Méthode : bissection sur l'historique linéaire. Deux bornes qui donnent le
même ensemble de documents masqués sont supposées sans changement entre elles ;
un aller-retour (documents masqués puis démasqués entre les deux) échapperait
donc à la bissection. `--pas` borne ce risque en échantillonnant l'intervalle.

Usage : python3 bench/rejeu_temoin_par_commit.py --debut b23a06f --fin main
"""
import argparse
import json
import os
import subprocess
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.dirname(ICI)


def sh(cmd, cwd=RACINE, **kw):
    return subprocess.run(cmd, cwd=cwd, check=True, stdin=subprocess.DEVNULL,
                          capture_output=True, text=True, **kw).stdout


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--debut", required=True)
    ap.add_argument("--fin", default="main")
    ap.add_argument("--pas", type=int, default=0,
                    help="échantillonne aussi un commit sur N (0 = bissection seule)")
    ap.add_argument("--travail", default="/tmp/rejeu_temoin")
    a = ap.parse_args()

    os.makedirs(a.travail, exist_ok=True)
    corpus = os.path.join(a.travail, "temoin.jsonl")
    sh([sys.executable, os.path.join(ICI, "generate_corpus_temoin_sans_pii.py"),
        "--n", "480", "--seed", "42", "--out", corpus])
    commits = sh(["git", "rev-list", "--reverse", "--first-parent",
                  f"{a.debut}^..{a.fin}"]).split()
    wt = os.path.join(a.travail, "wt")
    if not os.path.isdir(wt):
        sh(["git", "worktree", "add", "--detach", wt, commits[0]])
    memo = {}

    def mesure(i):
        if i in memo:
            return memo[i]
        c = commits[i]
        sh(["git", "checkout", "-q", "--detach", c], cwd=wt)
        sh(["dart", "pub", "get"], cwd=wt)
        sortie = os.path.join(a.travail, f"pred_{c[:8]}.jsonl")
        r = subprocess.run(
            ["dart", "run", "bin/run_dossiers_bench.dart", corpus, sortie],
            cwd=os.path.join(wt, "packages", "ecluse_redact"),
            stdin=subprocess.DEVNULL, capture_output=True, text=True)
        if r.returncode != 0:
            memo[i] = None  # commit non rejouable : signalé, jamais compté 0
            return None
        ids = set()
        car = 0
        with open(sortie, encoding="utf-8") as f:
            for ligne in f:
                p = json.loads(ligne)
                if p["mentions"]:
                    ids.add(p["id"])
                    car += sum(m["end"] - m["start"] for m in p["mentions"])
        memo[i] = (frozenset(ids), car)
        print(f"{i:4d} {c[:8]} docs={len(ids)} car={car}", file=sys.stderr)
        return memo[i]

    transitions = []

    def explore(lo, hi):
        flo, fhi = mesure(lo), mesure(hi)
        if flo is not None and fhi is not None and flo == fhi:
            return
        if hi - lo <= 1:
            transitions.append((lo, hi))
            return
        mid = (lo + hi) // 2
        explore(lo, mid)
        explore(mid, hi)

    n = len(commits) - 1
    points = list(range(0, n + 1, a.pas)) if a.pas else [0, n]
    if points[-1] != n:
        points.append(n)
    for lo, hi in zip(points, points[1:]):
        explore(lo, hi)

    print("\n== Transitions (commit avant -> commit après) ==")
    for lo, hi in transitions:
        fl, fh = memo[lo], memo[hi]
        titre = sh(["git", "log", "-1", "--format=%s", commits[hi]]).strip()
        if fl is None or fh is None:
            print(f"{commits[lo][:8]} -> {commits[hi][:8]} : NON REJOUABLE ; {titre}")
            continue
        plus = sorted(fh[0] - fl[0])
        moins = sorted(fl[0] - fh[0])
        print(f"{commits[lo][:8]} -> {commits[hi][:8]} : docs {len(fl[0])} -> "
              f"{len(fh[0])}, car {fl[1]} -> {fh[1]}, +{len(plus)} -{len(moins)} ; {titre}")
        print(f"   ajoutés : {plus}")
        print(f"   retirés : {moins}")
    print(f"\nDébut {commits[0][:8]} : {len(memo[0][0]) if memo[0] else '?'} docs ; "
          f"fin {commits[n][:8]} : {len(memo[n][0]) if memo[n] else '?'} docs ; "
          f"{len(memo)} commits rejoués sur {len(commits)}.")


if __name__ == "__main__":
    main()
