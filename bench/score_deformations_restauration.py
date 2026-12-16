#!/usr/bin/env python3
"""Classement des restaurations du banc de déformations (P2-635, mesure).

Lit la sortie de `mesure_deformations_restauration.dart restaure` et classe
chaque cas :

- `exacte` : rapport vide et texte restauré égal à l'attendu ;
- `signalee` : rapport non vide (le jeton déformé est visible pour
  l'appelant), sous-compté `signalee_juste` quand le texte est néanmoins
  l'attendu (repli de variante, P2-400) ;
- `fausse` : rapport vide et texte différent de l'attendu, ou attendu
  inexistant (jeton inventé, jeton d'un autre dossier) sans signalement :
  **restauration fausse silencieuse**, défaut au sens de la règle 4. Sous-
  comptée `fausse_laissee` quand la forme déformée est restée dans le texte
  (jeton affiché, rien d'inventé) et `fausse_valeur` sinon (une valeur, peut-
  être celle d'une autre personne, a été posée sans signal).

Contrôle supplémentaire : `Ecluse.restore` et `restoreAvecRapport` doivent
rendre le même texte ; tout écart est compté dans `incoherent`.

La sortie (Markdown, console) ne porte que des familles, des identifiants de
cas et des formes de jetons : jamais une valeur de la table ni un texte.
"""

from __future__ import annotations

import argparse
import json
import re
from collections import Counter, OrderedDict


def classe(cas: dict) -> str:
    """`exacte`, `signalee_juste`, `signalee`, `fausse_laissee` ou
    `fausse_valeur`."""
    texte = cas["restore_avec_rapport"]
    attendu = cas["attendu"]
    if cas["rapport"]:
        return "signalee_juste" if texte == attendu else "signalee"
    if attendu is not None and texte == attendu:
        return "exacte"
    if cas["forme"] in texte:
        return "fausse_laissee"
    return "fausse_valeur"


def agrege(lignes):
    """(tableau par famille, liste des fausses silencieuses, incohérences)."""
    par_famille: "OrderedDict[str, Counter]" = OrderedDict()
    fausses, incoherents = [], []
    for cas in lignes:
        c = classe(cas)
        par_famille.setdefault(cas["famille"], Counter())[c] += 1
        if c.startswith("fausse"):
            fausses.append((cas["id"], cas["famille"], cas["forme"], c))
        if cas["restore"] != cas["restore_avec_rapport"]:
            incoherents.append(cas["id"])
    return par_famille, fausses, incoherents


def rendu(par_famille, fausses, incoherents, limite=20) -> str:
    cols = ["exacte", "signalee_juste", "signalee",
            "fausse_laissee", "fausse_valeur"]
    out = ["| famille | cas | " + " | ".join(cols) + " |",
           "|---|---:|" + "---:|" * len(cols)]
    total = Counter()
    for famille, c in par_famille.items():
        n = sum(c.values())
        total.update(c)
        out.append(f"| {famille} | {n} | "
                   + " | ".join(str(c[k]) for k in cols) + " |")
    out.append(f"| **total** | {sum(total.values())} | "
               + " | ".join(str(total[k]) for k in cols) + " |")
    out.append("")
    out.append(f"Incohérences restore / restoreAvecRapport : {len(incoherents)}")
    out.append(f"Restaurations fausses silencieuses : {len(fausses)}")
    formes = Counter((f, _gabarit(forme), c) for _, f, forme, c in fausses)
    for (famille, gabarit, c), n in sorted(formes.items()):
        out.append(f"- {famille} / {c} / forme {gabarit} : {n}")
    if fausses:
        out.append("")
        out.append(f"Premiers cas (au plus {limite}) :")
        for id_, famille, forme, c in fausses[:limite]:
            out.append(f"- {id_} ({c}) : `{forme}`")
    return "\n".join(out)


def _gabarit(forme: str) -> str:
    """Forme d'un jeton, libellé remplacé par `T` et chiffres par `n`
    (regroupement : `[NOM-1]` et `[IBAN-2]` donnent `[T-n]`)."""
    sans_type = re.sub(r"[A-Za-z]+(?:_[A-Za-z]+)*", "T", forme)
    return re.sub(r"[0-9]+", "n", sans_type)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("restaure")
    a = ap.parse_args(argv)
    with open(a.restaure, encoding="utf-8") as f:
        lignes = [json.loads(ligne) for ligne in f if ligne.strip()]
    print(rendu(*agrege(lignes)))


if __name__ == "__main__":
    main()
