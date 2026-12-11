#!/usr/bin/env python3
"""P2-548 : valeur des lignes du flou par PR fusionnée, parent contre fusion.

Question : entre deux régénérations de `bench/ETAT.md`, quelle PR a fait bouger
le tableau « flou » (entités prédites, ligne `nom`, rappel global) ? Le script
rejoue, pour chaque PR fusionnée qui touche un fichier de `packages/` hors
tests, le chemin `Ecluse.redact` (`bin/run_redact_bench.dart`) sur les 13
corpus flous de `etat.sh`, graine 42, avec l'arbre du PARENT puis celui de la
FUSION. Les corpus et le score sont ceux de l'arbre courant, pas ceux de
chaque commit : seule une différence de `packages/` peut donc expliquer un
écart (un changement de générateur ou de score est signalé à part, voir
`generateurs_modifies`).

Pur local, aucune valeur tirée d'un texte n'est imprimée : seuls des effectifs
et des taux sortent. Usage (depuis la racine, après `melos bootstrap`) :
    bash bench/mesure_flou_par_pr.sh [base]
"""
import argparse
import json
import os
import re
import subprocess
import sys

CORPUS = [
    "realiste", "adversarial", "temoin",
    "realiste_minuscules", "adversarial_minuscules", "temoin_minuscules",
    "realiste_majuscules", "adversarial_majuscules", "temoin_majuscules",
    "realiste_phrase", "adversarial_phrase", "temoin_phrase",
    "fauxamis",
]
# Fichiers dont un changement fausserait l'attribution (corpus, score, banc).
GENERATEURS = [
    "bench/generate_corpus_flou.py", "bench/variantes_casse.py",
    "bench/generate_corpus_faux_amis_prenoms.py", "bench/score_flou.py",
]
LIGNE_SCORE = re.compile(
    r"^(nom|GLOBAL)\s+(\d+)\s+(\d+)\s+([\d.]+)%\s+([\d.]+)%\s+([\d.]+)%"
    r"\s+([\d.]+)%\s+([\d.]+)%\s*$")


def sh(*args, cwd=None, check=True):
    r = subprocess.run(args, cwd=cwd, capture_output=True, text=True)
    if check and r.returncode != 0:
        raise SystemExit("échec : %s (code %d)" % (" ".join(args[:4]),
                                                    r.returncode))
    return r.stdout


def analyse_score(texte):
    """Extrait des lignes `nom` et `GLOBAL` de score_flou.py : effectifs, rappel
    structurel et fuite. Une ligne absente donne None (témoins sans annotation).
    """
    out = {}
    for ligne in texte.splitlines():
        m = LIGNE_SCORE.match(ligne.strip())
        if m:
            out[m.group(1)] = {
                "gold": int(m.group(2)), "pred": int(m.group(3)),
                "precision": float(m.group(4)), "rappel": float(m.group(5)),
                "fuite": float(m.group(8)),
            }
    return out


def entites_predites(chemin):
    with open(chemin, encoding="utf-8") as f:
        return sum(len(json.loads(l)["entities"]) for l in f)


def cle_etat(arbre, sha):
    """Empreinte des fichiers de packages (hors tests) à `sha` : deux états de
    même clé donnent les mêmes prédictions, on ne les rejoue pas deux fois."""
    out = sh("git", "ls-tree", "-r", sha, "--", "packages", cwd=arbre)
    gardees = [l for l in out.splitlines()
               if "/test/" not in l.split("\t", 1)[1]]
    return "\n".join(gardees)


def pr_fusionnees(depot, base, fin):
    """PR fusionnées (commits de première parenté) qui touchent packages/ hors
    tests, de la plus ancienne à la plus récente : (sha, parent, titre)."""
    liste = sh("git", "log", "--first-parent", "--reverse",
               "--format=%H %P|%s", "%s..%s" % (base, fin), "--",
               ":(glob)packages/**", ":(exclude,glob)packages/*/test/**",
               cwd=depot)
    res = []
    for l in liste.splitlines():
        tete, titre = l.split("|", 1)
        sha, parent = tete.split()[:2]
        res.append((sha, parent, titre))
    return res


def lignes(chemin):
    with open(chemin, encoding="utf-8") as f:
        return sum(1 for l in f if l.strip())


def rejoue(arbre, depot, sha, corpus_dir, sortie):
    """Un état : checkout, 13 rejeux, 13 scores. Rend {corpus: mesures}.
    Une prédiction déjà écrite par un rejeu interrompu est reprise seulement
    si elle a autant de lignes que son corpus (jamais un fichier tronqué)."""
    sh("git", "checkout", "-q", "--detach", sha, cwd=arbre)
    mesures = {}
    for c in CORPUS:
        corpus = os.path.join(corpus_dir, "corpus_flou_%s.jsonl" % c)
        pred = os.path.join(sortie, "%s_%s.jsonl" % (sha[:8], c))
        if not (os.path.exists(pred) and lignes(pred) == lignes(corpus)):
            if os.path.exists(pred):
                os.remove(pred)
            r = subprocess.run(
                ["dart", "run", "bin/run_redact_bench.dart", corpus, pred],
                cwd=os.path.join(arbre, "packages", "ecluse_redact"),
                stdin=subprocess.DEVNULL, capture_output=True, text=True)
            if r.returncode != 0 or not os.path.exists(pred):
                mesures[c] = {"echec": "code %d" % r.returncode}
                continue
        # Le score est celui de l'arbre courant (depot), jamais celui du commit.
        txt = sh("python3", os.path.join(depot, "bench", "score_flou.py"),
                 "--corpus", corpus, "--pred", "Ecluse=" + pred, cwd=depot)
        m = analyse_score(txt)
        m["predites"] = entites_predites(pred)
        mesures[c] = m
    return mesures


def valeur(m, cle):
    if "echec" in m:
        return None
    if cle == "predites":
        return m["predites"]
    if cle == "nom_rappel":
        return m["nom"]["rappel"] if "nom" in m else None
    if cle == "global_rappel":
        return m["GLOBAL"]["rappel"] if "GLOBAL" in m else None
    if cle == "nom_pred":
        return m["nom"]["pred"] if "nom" in m else None
    if cle == "nom_precision":
        return m["nom"]["precision"] if "nom" in m else None
    if cle == "global_precision":
        return m["GLOBAL"]["precision"] if "GLOBAL" in m else None
    raise KeyError(cle)


def fmt(v, cle):
    if v is None:
        return "—"
    return str(v) if cle in ("predites", "nom_pred") else "%.1f %%" % v


CLES = [("predites", "entités prédites"), ("nom_pred", "`nom` prédits"),
        ("nom_precision", "`nom` précision"), ("nom_rappel", "`nom` rappel"),
        ("global_precision", "global précision"),
        ("global_rappel", "global rappel")]


def ecarts(avant, apres):
    """Liste (corpus, clé, avant, après) des valeurs qui diffèrent."""
    res = []
    for c in CORPUS:
        for cle, _ in CLES:
            a, b = valeur(avant[c], cle), valeur(apres[c], cle)
            if a != b:
                res.append((c, cle, a, b))
    return res


def tableau(prs, etats, base_etat, fin_etat):
    """Markdown : une section par PR avec ses écarts, puis le cumul base → fin."""
    nom_cle = dict(CLES)
    out = ["| PR (parent → fusion) | corpus | mesure | parent | fusion |",
           "|---|---|---|---:|---:|"]
    sans_effet = []
    for sha, parent, titre in prs:
        e = ecarts(etats[parent], etats[sha])
        court = titre[:70]
        if not e:
            sans_effet.append("%s %s" % (sha[:7], court))
            continue
        for c, cle, a, b in e:
            out.append("| %s %s | %s | %s | %s | %s |" % (
                sha[:7], court, c, nom_cle[cle], fmt(a, cle), fmt(b, cle)))
    out.append("")
    out.append("Sans aucun écart sur les 13 corpus (%d PR) : %s." % (
        len(sans_effet), "; ".join(sans_effet) if sans_effet else "aucune"))
    out.append("")
    out.append("Cumul, premier parent → dernière fusion :")
    out.append("")
    out.append("| corpus | " + " | ".join(n for _, n in CLES) + " |")
    out.append("|---|" + "---:|" * len(CLES))
    for c in CORPUS:
        cells = []
        for cle, _ in CLES:
            a, b = valeur(base_etat[c], cle), valeur(fin_etat[c], cle)
            cells.append(fmt(a, cle) if a == b else "%s → %s" % (
                fmt(a, cle), fmt(b, cle)))
        out.append("| %s | %s |" % (c, " | ".join(cells)))
    return "\n".join(out)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--base", required=True,
                   help="commit de la dernière régénération d'ETAT.md")
    p.add_argument("--fin", default="HEAD")
    p.add_argument("--arbre", required=True,
                   help="arbre de travail jetable, bootstrappé")
    p.add_argument("--corpus-dir", required=True)
    p.add_argument("--sortie", required=True)
    a = p.parse_args()
    depot = os.getcwd()
    os.makedirs(a.sortie, exist_ok=True)
    fin = sh("git", "rev-parse", a.fin, cwd=depot).strip()
    prs = pr_fusionnees(depot, a.base, fin)
    modifies = sh("git", "diff", "--name-only", a.base, fin, "--",
                  *GENERATEURS, cwd=depot).split()
    cache, etats = {}, {}
    # Un état déjà vu (même contenu de packages/ hors tests) n'est pas rejoué.
    for sha, parent, _ in prs:
        for s in (parent, sha):
            if s in etats:
                continue
            k = cle_etat(depot, s)
            if k not in cache:
                print("rejeu de %s" % s[:8], file=sys.stderr)
                cache[k] = rejoue(a.arbre, depot, s, a.corpus_dir, a.sortie)
            etats[s] = cache[k]
    print("Générateurs, score ou banc modifiés entre base et fin : %s" % (
        ", ".join(modifies) if modifies else "aucun"))
    print("États distincts rejoués : %d (pour %d PR)" % (len(cache), len(prs)))
    print()
    print(tableau(prs, etats, etats[prs[0][1]], etats[prs[-1][0]]))


if __name__ == "__main__":
    main()
