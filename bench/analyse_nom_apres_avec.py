#!/usr/bin/env python3
"""Analyse de la mesure P2-543 : nom de famille isolé après « avec » ou un mot
du récit, en clair ou masqué, et budget de faux positifs des mots d'usage.

Chemin mesuré : `Ecluse.redact` (le texte masqué est ce que reçoit le LLM),
via `bench/run_masque.dart` avec `Dossier(regle: RegleNoms.inclusion)`, comme
P2-478 et P2-538.

- Fuite : le nom en entier visible dans le texte masqué (casse ignorée) ; on
  compte les caractères du nom restés en clair. Ventilée par forme, casse et
  source du nom (présent au référentiel de patronymes ou inventé).
- Part des noms présents dans les référentiels : patronymes de l'INSEE
  (`patronymes_effectifs.tsv.gz`) et prénoms (`first_names_effectifs.tsv.gz`),
  comptée sur les noms du corpus.
- Faux positifs : sur les familles sans nom, tout jeton `[NOM` est un masquage
  en trop ; tout autre masque est compté à part.

Limite écrite : un nom coupé par un masque partiel n'est pas compté comme
fuite (la mesure cherche le nom entier).

Usage :
    python3 bench/analyse_nom_apres_avec.py corpus.jsonl sortie.jsonl
"""

import gzip
import json
import os
import re
import sys
import unicodedata
from collections import defaultdict

ICI = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(os.path.dirname(ICI), "packages", "ecluse_reference",
                      "assets")
FAMILLES_NOM = ("avec", "mot_recit")


def norm(mot):
    s = unicodedata.normalize("NFD", mot.upper())
    return "".join(c for c in s if unicodedata.category(c) != "Mn")


def wilson(k, n, z=1.959964):
    if n == 0:
        return (0.0, 0.0)
    p = k / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * ((p * (1 - p) / n + z * z / (4 * n * n)) ** 0.5) / d
    return (100 * max(0.0, c - h), 100 * min(1.0, c + h))


def charge(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def charge_noms(fichier):
    noms = set()
    with gzip.open(os.path.join(ASSETS, fichier), "rt", encoding="utf-8") as f:
        for ligne in f:
            if ligne.startswith("#") or not ligne.strip():
                continue
            noms.add(ligne.split("\t")[0].strip())
    return noms


def present(nom, referentiel):
    """Toutes les parties du nom (séparées par un tiret) sont au référentiel."""
    return all(norm(p) in referentiel for p in re.split(r"[-\s]", nom) if p)


def mot_visible(mot, texte):
    """Le mot en entier (pas un fragment d'un autre mot), casse ignorée."""
    return re.search(r"(?<![\w])" + re.escape(mot) + r"(?![\w])", texte,
                     re.IGNORECASE) is not None


def analyse(corpus, sortie, patronymes=None, prenoms=None):
    par_id = {s["id"]: s for s in sortie}
    c = defaultdict(lambda: {"n": 0, "fuite": 0, "car": 0, "car_tot": 0,
                             "nom": 0, "autre": 0, "pat": 0, "pre": 0})
    for d in corpus:
        m = par_id[d["id"]]["masque"]
        v = c[(d["famille"], d["casse"], d["source"])]
        v["n"] += 1
        for nom in d["attendu"]:
            v["car_tot"] += len(nom)
            if patronymes is not None and present(nom, patronymes):
                v["pat"] += 1
            if prenoms is not None and present(nom, prenoms):
                v["pre"] += 1
            if mot_visible(nom, m):
                v["fuite"] += 1
                v["car"] += len(nom)
        if "[NOM" in m:
            v["nom"] += 1
        if re.search(r"\[(?!NOM)", m):
            v["autre"] += 1
    return c


def somme(c, filtre, cle):
    return sum(v[cle] for k, v in c.items() if filtre(k))


def taux(k, n):
    lo, hi = wilson(k, n)
    return f"{k}/{n} ({100 * k / n if n else 0:.1f} %, IC95 % {lo:.1f} à {hi:.1f})"


def rapport(c):
    lignes = []
    for fam in FAMILLES_NOM:
        for casse in ("normale", "minuscules"):
            for src in ("referentiel", "invente", None):
                f = lambda k: (k[0] == fam and k[1] == casse
                               and (src is None or k[2] == src))
                n = somme(c, f, "n")
                lignes.append(
                    f"{fam}/{casse}/{src or 'toutes sources'} : fuite "
                    f"{taux(somme(c, f, 'fuite'), n)} ; "
                    f"{somme(c, f, 'car')}/{somme(c, f, 'car_tot')} caractères "
                    f"de nom en clair")
    for src in ("referentiel", "invente"):
        f = lambda k: k[0] in FAMILLES_NOM and k[2] == src
        n = somme(c, f, "n")
        lignes.append(f"part au référentiel de patronymes ({src}) : "
                      f"{somme(c, f, 'pat')}/{n} ; de prénoms : "
                      f"{somme(c, f, 'pre')}/{n}")
    for fam in ("fp_jours_mois", "fp_mots_usage", "temoin_sans_nom"):
        for casse in ("normale", "minuscules"):
            f = lambda k: k[0] == fam and k[1] == casse
            n = somme(c, f, "n")
            lignes.append(f"{fam}/{casse} : jeton [NOM en trop "
                          f"{taux(somme(c, f, 'nom'), n)} ; autre masque "
                          f"{somme(c, f, 'autre')}/{n}")
    for fam in FAMILLES_NOM:
        f = lambda k: k[0] == fam and k[1] == "normale"
        lignes.append(f"TOTAL {fam}/normale : "
                      f"{somme(c, f, 'car')}/{somme(c, f, 'car_tot')} "
                      f"caractères de nom en clair")
    return lignes


if __name__ == "__main__":
    pat = {norm(x) for x in charge_noms("patronymes_effectifs.tsv.gz")}
    pre = {norm(x) for x in charge_noms("first_names_effectifs.tsv.gz")}
    c = analyse(charge(sys.argv[1]), charge(sys.argv[2]), pat, pre)
    print("\n".join(rapport(c)))
