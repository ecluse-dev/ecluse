#!/usr/bin/env python3
"""Mesure P2-606 : un second nom de famille collé derrière un nom déjà masqué,
dans la même phrase, part-il en clair ?

Pourquoi. La table de voisins de #997 a montré « Le Dr Haddad a dit que
Moreau a refusé… » : le nom précédé d'une civilité est masqué, le second nom
reste en clair (1 phrase sur 5 de la table). `LIMITES.md` (§ 5.2.2) range le
nom sans civilité hors périmètre ; cette mesure chiffre la forme où il suit un
nom masqué, par construction de phrase, pour que le mainteneur tranche. Elle
ne corrige rien (type `mesure`, `lib/` intact).

Formes (phrases fabriquées ; les noms viennent du fichier INSEE des noms de
famille du dépôt, jamais d'une personne visée ; aucun chiffre) :
  - `que_nom`     : « Le Dr A a dit que B a refusé le rendez-vous mardi. »
  - `apres_et`    : « Mme A et B ont refusé le rendez-vous mardi. »
  - `apres_virgule` : « Le Dr A, B a refusé le rendez-vous mardi. »
  - `que_civilite` (témoin) : « Le Dr A a dit que Mme B a refusé… » : le
    second nom porte sa propre civilité.
Le second nom B est tiré dans les quatre familles de P2-597 (`rare`,
`mot_courant`, `commune`, `frequent`), 20 textes par famille et par forme
(donc 80 par forme au moins). Le premier nom A (avec civilité) est un
patronyme `frequent` ou `rare`, différent de B. Graine explicite.

Mesuré : (1) le taux en clair du second nom B ; (2) en témoin, le taux en
clair du premier nom A (s'il est en clair, la forme ne mesure pas ce qu'elle
croit).

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »), ce que reçoit le LLM. Pas le moteur seul.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_nom_colle_apres_nom.sh [graine]
"""

import argparse
import random
import sys
from collections import defaultdict

import mesure_nom_seul_sans_civilite as p
import mesure_surmasquage_temoins as m

FORMES = ("que_nom", "apres_et", "apres_virgule", "que_civilite")
FAMILLES = p.FAMILLES
N_PAR_CELLULE = 20


def gabarit(forme, a, b):
    """Texte et positions (début, fin) de A et de B."""
    if forme == "que_nom":
        parts = ["Le Dr ", a, " a dit que ", b, " a refusé le rendez-vous mardi."]
    elif forme == "apres_et":
        parts = ["Mme ", a, " et ", b, " ont refusé le rendez-vous mardi."]
    elif forme == "apres_virgule":
        parts = ["Le Dr ", a, ", ", b, " a refusé le rendez-vous mardi."]
    else:
        parts = ["Le Dr ", a, " a dit que Mme ", b,
                 " a refusé le rendez-vous mardi."]
    texte = "".join(parts)
    da = len(parts[0])
    db = da + len(a) + len(parts[2])
    return texte, [da, da + len(a)], [db, db + len(b)]


def temoins(seed):
    rng = random.Random(seed)
    fam = p.familles()
    premiers = sorted(set(fam["frequent"]) | set(fam["rare"]))
    sortie = []
    for forme in FORMES:
        for famille in FAMILLES:
            liste = fam[famille]
            tirage = (rng.sample(liste, N_PAR_CELLULE)
                      if len(liste) >= N_PAR_CELLULE
                      else [rng.choice(liste) for _ in range(N_PAR_CELLULE)])
            for b in tirage:
                a = rng.choice(premiers)
                while a == b:
                    a = rng.choice(premiers)
                texte, va, vb = gabarit(forme, p.titre(a), p.titre(b))
                sortie.append({"id": "c-%05d" % len(sortie),
                               "famille": famille, "forme": forme,
                               "text": texte, "premier": va, "second": vb})
    return sortie


def en_clair(t, spans, cle):
    sp = [(e[1], e[2]) for e in spans[t["id"]]["defaut"]]
    d, f = t[cle]
    mots = [w for w in m.mots_du_texte(t["text"]) if w[0] >= d and w[1] <= f]
    return not (mots and all(m.recouvre(w, sp) for w in mots))


def tableau(corpus, spans):
    agg = defaultdict(lambda: [0, 0, 0])  # clair B, clair A, n
    for t in corpus:
        cb = en_clair(t, spans, "second")
        ca = en_clair(t, spans, "premier")
        for cle in ((t["forme"], t["famille"]), (t["forme"], "toutes")):
            agg[cle][0] += cb
            agg[cle][1] += ca
            agg[cle][2] += 1
    out = ["| Forme | Famille du second nom | Second nom en clair "
           "(Wilson 95 %) | Premier nom en clair (témoin) |", "|---|---|---|---|"]
    for cle in sorted(agg, key=lambda c: (FORMES.index(c[0]),
                                          c[1] != "toutes", c[1])):
        kb, ka, n = agg[cle]
        out.append("| %s | %s | %s | %s |" % (
            cle[0], cle[1], p.cellule(kb, n), p.cellule(ka, n)))
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("generer")
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--out", required=True)
    s = sub.add_parser("score")
    s.add_argument("--seed", type=int, default=42)
    s.add_argument("corpus")
    s.add_argument("spans")
    a = ap.parse_args()
    if a.cmd == "generer":
        import json
        with open(a.out, "w", encoding="utf-8") as f:
            for t in temoins(a.seed):
                f.write(json.dumps(t, ensure_ascii=False) + "\n")
        return 0
    corpus = p.charge_jsonl(a.corpus)
    spans = m.charge_spans(a.spans)
    if not corpus or any(t["id"] not in spans for t in corpus):
        print("ÉCHEC : corpus vide ou spans manquants", file=sys.stderr)
        return 1
    print("Chemin mesuré : Ecluse.redact sans option, graine %d, %d textes."
          % (a.seed, len(corpus)))
    print(tableau(corpus, spans))
    return 0


if __name__ == "__main__":
    sys.exit(main())
