#!/usr/bin/env python3
"""Scoreur de P2-393 (mesure ; rien n'est corrigé) : variantes de « NOM, Prénom ».

Entrée : le corpus `generate_corpus_nom_prenom_variantes.py` et la sortie de
`mesure_patronyme_repete.dart` (qui appelle `Ecluse.redact`, chemin du produit,
pas le moteur seul ; elle écrit aussi une restauration que ce scoreur ignore).
Aucune valeur de document n'est imprimée : seulement des familles, des comptes
et des pourcentages.

Groupe `variante` : le patronyme (`nom`, particule et chiffre compris) est
- `masque` : tous ses caractères sont couverts par une entité ;
- `partie` : une partie seulement est couverte (le reste est en clair) ;
- `clair` : aucun caractère n'est couvert.
« En clair en tout » = `clair` ; « en partie en clair » = `partie`. Pour la
famille `particule` on compte en plus quelle partie reste en clair : la
particule seule (racine couverte) ou la racine seule (particule couverte,
typiquement par le prénom qui la précède).
Groupe `temoin` (faux positifs) : documents où au moins un caractère du mot
courant est couvert par une entité, avec le type de la première entité qui le
couvre. Un document refusé par le produit est compté à part, jamais ignoré.

Usage :
    python3 bench/score_nom_prenom_variantes.py CORPUS SORTIE
"""

import json
import sys
from collections import Counter, defaultdict

AXES = ["famille", "variante", "forme", "casse", "suite"]


def lire(chemin):
    with open(chemin, encoding="utf-8") as fh:
        return [json.loads(l) for l in fh if l.strip()]


def couverts(sortie, debut, fin):
    """Nombre de caractères de [debut, fin) couverts par une entité."""
    n = 0
    for k in range(debut, fin):
        if any(e["start"] <= k < e["end"] for e in sortie.get("entites", [])):
            n += 1
    return n


def types_sur(sortie, debut, fin):
    return sorted({e["type"] for e in sortie.get("entites", [])
                   if e["start"] < fin and e["end"] > debut})


def classe(doc, sortie):
    """Un des mots : refuse, masque, partie, clair (groupe variante) ou
    refuse, faux_positif, intact (groupe témoin)."""
    if sortie.get("refuse"):
        return "refuse"
    a, b = doc["nom"]["start"], doc["nom"]["end"]
    c = couverts(sortie, a, b)
    if doc["groupe"] == "temoin":
        return "faux_positif" if c else "intact"
    if c == b - a:
        return "masque"
    return "partie" if c else "clair"


def particule_seule_clair(doc, sortie):
    p = doc.get("particule")
    if not p or sortie.get("refuse"):
        return False
    a, b = doc["nom"]["start"], doc["nom"]["end"]
    racine = couverts(sortie, p["end"], b)
    return couverts(sortie, p["start"], p["end"]) == 0 and racine > 0


def racine_seule_clair(doc, sortie):
    """La particule est couverte (souvent par le prénom qui la précède) mais la
    racine du nom reste en clair."""
    p = doc.get("particule")
    if not p or sortie.get("refuse"):
        return False
    b = doc["nom"]["end"]
    return couverts(sortie, p["end"], b) == 0 and couverts(
        sortie, p["start"], p["end"]) > 0


def pct(a, b):
    return f"{100 * a / b:5.1f} %" if b else "  n/a"


def synthese(docs, sorties):
    par = {g: defaultdict(Counter) for g in ("variante", "temoin")}
    axes = {g: defaultdict(Counter) for g in ("variante", "temoin")}
    types = defaultdict(Counter)
    pc = Counter()
    rc = Counter()
    cellules = defaultdict(Counter)
    hors_base = defaultdict(Counter)
    for d in docs:
        s = sorties[d["id"]]
        c = classe(d, s)
        g = d["groupe"]
        par[g][(d["famille"], d["variante"])][c] += 1
        par[g][(d["famille"], "TOTAL")][c] += 1
        par[g][("TOUT", "TOTAL")][c] += 1
        for axe in AXES[2:]:
            axes[g][(d["famille"], axe, d[axe])][c] += 1
        if g == "temoin" and c == "faux_positif":
            for t in types_sur(s, d["nom"]["start"], d["nom"]["end"])[:1]:
                types[d["famille"]][t] += 1
        if g == "variante" and not (d["forme"], d["casse"], d["suite"]) == (
                "virgule", "mixte", "verbe"):
            hors_base[(d["famille"], d["variante"])][c] += 1
            hors_base[(d["famille"], "TOTAL")][c] += 1
        if g == "variante":
            cellules[(d["famille"], d["variante"], d["forme"], d["casse"],
                      d["suite"])][c] += 1
        if g == "variante" and particule_seule_clair(d, s):
            pc[(d["famille"], d["variante"], d["forme"])] += 1
        if g == "variante" and racine_seule_clair(d, s):
            rc[(d["famille"], d["variante"], d["forme"])] += 1
    print("## Patronyme en clair : en tout (clair), en partie (partie), masqué en entier")
    for (fam, var), cl in sorted(par["variante"].items(),
                                 key=lambda kv: (kv[0][0] == "TOUT", kv[0])):
        n = sum(cl.values())
        print(f"- {fam} / {var} : {n} documents ; clair {cl['clair']} = {pct(cl['clair'], n)} ; "
              f"partie {cl['partie']} = {pct(cl['partie'], n)} ; masqué {cl['masque']} ; "
              f"refusés {cl['refuse']}")
    print("\n## Hors cellule de base (forme virgule, casse mixte, suite verbe)")
    print("La référence `separateur / aucun` laisse déjà le patronyme en clair dans "
          "cette cellule : elle est retirée pour isoler l'effet de la variante.")
    for (fam, var), cl in sorted(hors_base.items()):
        n = sum(cl.values())
        print(f"- {fam} / {var} : {cl['clair'] + cl['partie']} / {n} = "
              f"{pct(cl['clair'] + cl['partie'], n)} (clair {cl['clair']}, partie {cl['partie']})")
    print("\n## Famille particule : quelle partie reste en clair, par variante et forme")
    for titre, table in (("particule seule en clair, racine couverte", pc),
                         ("racine en clair, particule couverte", rc)):
        print(f"- {titre} :")
        for k, v in sorted(table.items()):
            print(f"  - {k[0]} / {k[1]} / {k[2]} : {v}")
        if not table:
            print("  - aucun")
    for axe in AXES[2:]:
        print(f"\n## Par {axe} : patronyme en clair (clair + partie) / documents")
        for (fam, a, v), cl in sorted(axes["variante"].items()):
            if a == axe:
                n = sum(cl.values())
                print(f"- {fam} / {v} : {cl['clair'] + cl['partie']} / {n} = "
                      f"{pct(cl['clair'] + cl['partie'], n)}")
    print("\n## Cellules famille / variante / forme / casse / suite où le patronyme "
          "n'est pas toujours masqué en entier (clair + partie / documents)")
    for k, cl in sorted(cellules.items()):
        n = sum(cl.values())
        if cl["clair"] + cl["partie"]:
            print(f"- {' / '.join(k)} : {cl['clair'] + cl['partie']} / {n} "
                  f"(clair {cl['clair']}, partie {cl['partie']})")
    print("\n## Témoins de faux positifs (mot courant couvert par une entité)")
    for (fam, var), cl in sorted(par["temoin"].items(),
                                 key=lambda kv: (kv[0][0] == "TOUT", kv[0])):
        n = sum(cl.values())
        print(f"- {fam} / {var} : {n} documents ; masqués à tort {cl['faux_positif']} = "
              f"{pct(cl['faux_positif'], n)} ; refusés {cl['refuse']}")
    for fam, t in sorted(types.items()):
        print(f"  type de la première entité sur le témoin {fam} : "
              + ", ".join(f"{k} {v}" for k, v in t.most_common()))


def main(argv):
    if len(argv) != 3:
        print(__doc__)
        return 64
    docs = lire(argv[1])
    sorties = {s["id"]: s for s in lire(argv[2])}
    manquants = [d["id"] for d in docs if d["id"] not in sorties]
    if manquants:
        print(f"ERREUR : {len(manquants)} documents sans sortie")
        return 1
    synthese(docs, sorties)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
