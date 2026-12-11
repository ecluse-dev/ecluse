#!/usr/bin/env python3
"""P2-531 (mesure préalable ; rien n'est corrigé) : sur les témoins de la forme
« X - D - N ans » de `bench/mesure_date_age_temoins_tete.py`, combien de mots X
sont masqués par une révision que par une autre, et combien le seraient avec
un filtre d'effectif INSEE.

Pourquoi : une règle qui masque un mot capitalisé en tête de ligne suivi d'une
date règle les quatre familles de P2-525 (nom courant 70/81/56/88 sur 100 en
clair), mais elle masque aussi les mots d'usage, les objets et les communes
des témoins de #892 : rien, dans la forme, ne les distingue d'un nom. Seul un
lexique de patronymes le fait, et `name_detector.dart` n'en a pas. Ce script
chiffre le gain de masquage par famille (révision AVANT contre révision APRÈS,
chemin `Ecluse.redact`, sortie « sas », option désactivée) et, par seuil
d'effectif INSEE, la part des gains qu'un filtre lexical conserverait.

    python3 bench/mesure_date_age_temoins_tete.py generer --out CORPUS
    dart run --packages=.dart_tool/package_config.json \\
        bench/mesure_date_age_option.dart CORPUS SORTIE_AVANT   # sur main
    dart run ... CORPUS SORTIE_APRES                            # sur la branche
    python3 bench/mesure_nom_tete_gain.py CORPUS SORTIE_AVANT SORTIE_APRES

Données synthétiques ; seuls des comptes et les mots de témoin publiés par la
sonde de #874 sont imprimés, jamais un texte de document.
"""

import re
import sys
from collections import defaultdict

from mesure_date_age_temoins_tete import (REELS, TEMOINS, _effectifs, norm)
from score_dates_sans_naissance import lire

SEUILS = [1, 100, 1000, 5000, 20000]


def mot_en_clair(mot, texte):
    return re.search(r"(?<!\w)" + re.escape(mot) + r"(?!\w)", texte,
                     flags=re.IGNORECASE) is not None


def gains(docs, avant, apres, patros, prenoms):
    """{famille: (n, masques_avant, masques_apres, gagnes, {seuil: conserves})}"""
    t = defaultdict(lambda: [0, 0, 0, 0, {s: 0 for s in SEUILS}])
    for d in docs:
        ligne = t[d["famille"]]
        ligne[0] += 1
        a = not mot_en_clair(d["mots"], avant[d["id"]]["sas_off"])
        b = not mot_en_clair(d["mots"], apres[d["id"]]["sas_off"])
        ligne[1] += a
        ligne[2] += b
        if b and not a:
            ligne[3] += 1
            eff = max(max(patros.get(norm(w), 0), prenoms.get(norm(w), 0))
                      for w in d["mots"].split())
            for s in SEUILS:
                ligne[4][s] += eff >= s
    return t


def main(argv):
    if len(argv) != 4:
        print(__doc__.split("\n")[0])
        return 2
    docs = lire(argv[1])
    avant = {s["id"]: s for s in lire(argv[2])}
    apres = {s["id"]: s for s in lire(argv[3])}
    manquants = [d["id"] for d in docs
                 if d["id"] not in avant or d["id"] not in apres]
    if manquants:
        raise SystemExit(f"ÉCHEC : {len(manquants)} document(s) sans sortie")
    patros = _effectifs("patronymes_effectifs.tsv.gz")
    prenoms = _effectifs("first_names_effectifs.tsv.gz")
    t = gains(docs, avant, apres, patros, prenoms)
    print("# chemin Ecluse.redact (sas), option désactivée ; mot du témoin "
          "masqué avant / après ; gagnés = masqués après seulement ;")
    print("# 'conservés' = gains dont l'effectif INSEE (prénom ou patronyme) "
          "atteint le seuil")
    for fam in list(TEMOINS) + REELS:
        n, a, b, g, cons = t[fam]
        seuils = " ".join(f">={s}:{cons[s]}" for s in SEUILS)
        print(f"{fam:<17} n={n:<3} avant {a:>2} après {b:>2} gagnés {g:>2}"
              f" | conservés {seuils}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
