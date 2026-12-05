#!/usr/bin/env python3
"""Scoreur de P2-394 (mesure ; rien n'est corrigé) : restauration d'un patronyme
qui revient sous plusieurs formes.

Entrée : le corpus `generate_corpus_patronyme_repete.py` et la sortie de
`mesure_patronyme_repete.dart`. Chemin mesuré : `Ecluse.redact` puis
`Ecluse.restore` appliqué au texte masqué tel quel (écho), c'est-à-dire le
chemin du produit, pas le moteur seul. Aucune valeur de document n'est
imprimée : seulement des formes, des comptes et des pourcentages.

Classe d'un document :
- `refuse` : refus explicite du produit (compté à part, jamais ignoré) ;
- `exact` : texte restauré identique à l'original ;
- `faux` : texte restauré différent.
Sur les `faux`, la **nature** de l'écart (mots comparés avec multiplicité) :
`jeton_laisse` (un jeton `[NOM_n]` reste dans le texte restauré), `mot_perdu`
(un mot de l'original manque, ex. la civilité), `mot_double` (un mot déjà
présent apparaît une fois de trop, ex. le prénom répété), `mot_nouveau` (un
mot absent de l'original apparaît), `autre_ecriture` (mêmes mots, autre
casse ou autre ordre). Plusieurs natures peuvent coexister.
L'**étape en cause** :
- `detection` : le patronyme d'une mention n'est couvert par aucune entité
  (fuite, autre défaut, compté à part) ;
- `fusion_ecritures` : deux écritures différentes d'une même personne
  partagent un jeton, et le `mapping` n'en garde qu'une (résolution des
  noms) ;
- `fusion_personnes` : deux personnes différentes de même patronyme
  partagent un jeton (résolution des noms) ;
- `autre` : aucun des trois (à examiner à la main).

Usage :
    python3 bench/score_patronyme_repete.py CORPUS SORTIE
"""

import json
import re
import sys
from collections import Counter, defaultdict

# P2-400 : `[NOM_1]` ou `[NOM_1.2]` (même numéro, écriture distincte).
JETON = re.compile(r"\[[A-ZÉ_]+_\d+(?:\.\d+)?\]")
BASE = re.compile(r"^\[([A-ZÉ_]+_\d+)(?:\.\d+)?\]$")


def lire(chemin):
    with open(chemin, encoding="utf-8") as fh:
        return [json.loads(l) for l in fh if l.strip()]


def mots(s):
    return Counter(re.findall(r"[\wÀ-ÿ]+", s))


def natures(original, restaure):
    """Ensemble des natures de l'écart (vide si les textes sont identiques)."""
    if original == restaure:
        return set()
    r = set()
    if JETON.search(restaure) and not JETON.search(original):
        r.add("jeton_laisse")
    mo, mr = mots(original), mots(restaure)
    perdu, ajoute = mo - mr, mr - mo
    if perdu:
        r.add("mot_perdu")
    for mot in ajoute:
        r.add("mot_double" if mo[mot] > 0 else "mot_nouveau")
    if not perdu and not ajoute:
        r.add("autre_ecriture")
    return r


def entites_sur(sortie, debut, fin):
    return [e for e in sortie.get("entites", [])
            if e["type"] == "nom" and e["start"] < fin and e["end"] > debut]


def nom_couvert(doc, sortie, mention):
    """Vrai si le patronyme de la mention est entièrement couvert par une
    entité (n'importe quel type) : sinon c'est une fuite."""
    t = doc["text"][mention["start"]:mention["end"]]
    bas = t.lower()
    for nom in doc["noms"]:
        i = bas.find(nom.lower())
        if i < 0:
            continue
        a, b = mention["start"] + i, mention["start"] + i + len(nom)
        if all(any(e["start"] <= k < e["end"] for e in sortie["entites"])
               for k in range(a, b)):
            return True
    # Aucun des patronymes annotés n'est dans la mention (ne devrait pas
    # arriver) : on ne conclut pas à une fuite.
    return not any(n.lower() in bas for n in doc["noms"])


def jetons_de(doc, sortie, mention):
    return {e["jeton"] for e in entites_sur(sortie, mention["start"], mention["end"])
            if e.get("jeton")}


def base_du_jeton(jeton):
    """`[NOM_1.2]` -> `NOM_1` ; `None` si ce n'est pas un jeton."""
    m = BASE.match(jeton)
    return m.group(1) if m else None


def lecture_fusionnee(doc, sortie):
    """Vrai si les deux mentions ont le même numéro de base mais des jetons
    différents : le texte restauré est exact, mais le LLM lit une seule
    personne (limite de lecture, spec P2-399 § 1.3)."""
    m1, m2 = doc["mentions"]
    j1, j2 = jetons_de(doc, sortie, m1), jetons_de(doc, sortie, m2)
    b1 = {base_du_jeton(j) for j in j1} - {None}
    b2 = {base_du_jeton(j) for j in j2} - {None}
    return bool(b1 & b2) and not (j1 & j2)


def etape(doc, sortie):
    m1, m2 = doc["mentions"]
    if not (nom_couvert(doc, sortie, m1) and nom_couvert(doc, sortie, m2)):
        return "detection"
    partage = jetons_de(doc, sortie, m1) & jetons_de(doc, sortie, m2)
    if partage:
        return "fusion_personnes" if doc["groupe"] == "homonymes" else "fusion_ecritures"
    return "autre"


def classe(doc, sortie):
    if sortie.get("refuse"):
        return "refuse"
    return "exact" if sortie["restaure"] == doc["text"] else "faux"


def pct(a, b):
    return f"{100 * a / b:5.1f} %" if b else "  n/a"


def synthese(docs, sorties):
    t = defaultdict(Counter)           # (groupe, famille) -> classes
    par_axe = defaultdict(Counter)     # (groupe, axe, valeur) -> classes
    par_paire = defaultdict(Counter)   # (groupe, f1, f2) -> classes
    nat = defaultdict(Counter)         # groupe -> natures (sur faux)
    ret = defaultdict(Counter)         # groupe -> étapes (sur faux)
    fuites = Counter()                 # groupe -> documents avec patronyme en clair
    for d in docs:
        s = sorties[d["id"]]
        c = classe(d, s)
        g = d["groupe"]
        t[(g, d["famille"])][c] += 1
        for axe in ("casse", "suite"):
            par_axe[(g, axe, d[axe])][c] += 1
        f1, f2 = (m["forme"] for m in d["mentions"])
        par_paire[(g, f1, f2)][c] += 1
        if c == "refuse":
            continue
        if not (nom_couvert(d, s, d["mentions"][0]) and nom_couvert(d, s, d["mentions"][1])):
            fuites[g] += 1
        if c == "faux":
            ret[g][etape(d, s)] += 1
            for n in natures(d["text"], s["restaure"]):
                nat[g][n] += 1
    print("## Familles (écho : Ecluse.redact puis Ecluse.restore)")
    for (g, f), cl in sorted(t.items()):
        n = sum(cl.values())
        print(f"- {g} / {f} : {n} documents ; restauration fausse {cl['faux']} = "
              f"{pct(cl['faux'], n)} ; exacte {cl['exact']} ; refusés {cl['refuse']}")
    print("\n## Limite de lecture : même numéro de base, jetons distincts "
          "(restauration exacte, le LLM lit une seule personne)")
    for g in sorted({d["groupe"] for d in docs}):
        n = sum(1 for d in docs if d["groupe"] == g
                and not sorties[d["id"]].get("refuse"))
        k = sum(1 for d in docs if d["groupe"] == g
                and not sorties[d["id"]].get("refuse")
                and lecture_fusionnee(d, sorties[d["id"]]))
        print(f"- {g} : {k} / {n} = {pct(k, n)}")
    print("\n## Par groupe : étape en cause (documents à restauration fausse)")
    for g in sorted(ret):
        print(f"- {g} : " + ", ".join(f"{k} {v}" for k, v in ret[g].most_common()))
    print("\n## Par groupe : forme de l'écart (plusieurs natures possibles par document)")
    for g in sorted(nat):
        print(f"- {g} : " + ", ".join(f"{k} {v}" for k, v in nat[g].most_common()))
    print("\n## Patronyme laissé en clair dans le texte masqué (autre défaut : fuite)")
    for g in sorted({d["groupe"] for d in docs}):
        n = sum(1 for d in docs if d["groupe"] == g)
        print(f"- {g} : {fuites[g]} / {n}")
    for axe in ("casse", "suite"):
        print(f"\n## Par {axe} (restauration fausse / documents)")
        for (g, a, v), cl in sorted(par_axe.items()):
            if a == axe:
                n = sum(cl.values())
                print(f"- {g} / {v} : {cl['faux']} / {n} = {pct(cl['faux'], n)}")
    print("\n## Par paire de formes ordonnée (restauration fausse / documents)")
    for (g, f1, f2), cl in sorted(par_paire.items()):
        n = sum(cl.values())
        print(f"- {g} : {f1} puis {f2} : {cl['faux']} / {n} = {pct(cl['faux'], n)}")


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
