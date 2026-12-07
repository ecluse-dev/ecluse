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

CORPUS ÉTENDU (P2-426, `generate_corpus_patronyme_repete.py --etendu`). Les
documents ont plusieurs mentions, chacune rattachée à une personne et à un
rôle. Le tableau est donné par famille et par variante :
- liaison à tort : deux mentions de personnes différentes dont les jetons ont
  une base commune (`[NOM_2]` et `[NOM_2.2]` sont lus comme une seule
  personne) ;
- séparation à tort : deux mentions de la même personne, de rôles compatibles
  (même rôle, ou l'une est `complet`), sans base commune ;
- restauration fausse : le texte restauré diffère de l'original ;
- patronyme (ou prénom) en clair : un mot à masquer n'est couvert par aucune
  entité ; une initiale n'est pas contrôlée ;
- refus : refus explicite du produit.
Les paires déclarées `indet` dans le document ne sont pas notées. Un document
sans entité sur une mention n'a pas de base : ni liaison ni séparation pour
cette mention (c'est une fuite, comptée à part).

Avec `--comparer SORTIE_TETE`, le même corpus est lu sur deux révisions
(SORTIE = référence, SORTIE_TETE = révision à juger) : par famille et par cas
de la sonde, documents « dégradés » (une erreur de plus sur la tête), «
corrigés » (une erreur de moins), « mixtes » et « identiques », plus les
liaisons modifiées sans jugement de vérité. Rien de ce qui est imprimé ne
contient de texte de document : des identifiants, des numéros de mention et
des comptes.

Usage :
    python3 bench/score_patronyme_repete.py CORPUS SORTIE
    python3 bench/score_patronyme_repete.py CORPUS SORTIE --comparer SORTIE_TETE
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


# --------------------------------------------------------------------------
# Corpus étendu (P2-426)
# --------------------------------------------------------------------------

def _entites_nom(sortie, debut, fin):
    return entites_sur(sortie, debut, fin)


def bases_mention(sortie, m):
    """Ensemble des numéros de base des jetons posés sur la mention."""
    return {base_du_jeton(e["jeton"]) for e in
            _entites_nom(sortie, m["start"], m["end"]) if e.get("jeton")} - {None}


def mot_couvert(doc, sortie, m, mot):
    """Vrai si `mot`, cherché dans la mention, est entièrement couvert par une
    entité (n'importe quel type). Un mot absent ou une initiale : non contrôlé."""
    if not mot or len(mot) <= 2:
        return True
    i = doc["text"][m["start"]:m["end"]].lower().find(mot.lower())
    if i < 0:
        return True
    a = m["start"] + i
    return all(any(e["start"] <= k < e["end"] for e in sortie["entites"])
               for k in range(a, a + len(mot)))


def compatibles(a, b):
    return a["role"] == b["role"] or "complet" in (a["role"], b["role"])


def evalue_etendu(doc, sortie):
    """Erreurs d'un document : `liaisons` et `separations` (couples
    d'indices de mentions), `liens` (toutes les paires reliées, sans jugement),
    patronymes et prénoms en clair (nombre de mentions), masque (ensemble de
    positions masquées), restauration fausse."""
    if sortie.get("refuse"):
        return {"refuse": True}
    ms = doc["mentions"]
    indet = {frozenset(p) for p in doc.get("indet", [])}
    bases = [bases_mention(sortie, m) for m in ms]
    liaisons, separations, liens = set(), set(), set()
    for i in range(len(ms)):
        for j in range(i + 1, len(ms)):
            a, b = ms[i], ms[j]
            ba, bb = bases[i], bases[j]
            if not ba or not bb:
                continue
            commun = bool(ba & bb)
            if commun:
                liens.add((i, j))
            pa, pb = a["personne"], b["personne"]
            if pa != pb:
                if frozenset((pa, pb)) in indet:
                    continue
                if commun:
                    liaisons.add((i, j))
            elif compatibles(a, b) and not commun:
                separations.add((i, j))
    nom_clair = sum(1 for m in ms if not mot_couvert(doc, sortie, m, m.get("nom")))
    prenom_clair = sum(1 for m in ms
                       if not mot_couvert(doc, sortie, m, m.get("prenom")))
    masque = frozenset(k for e in sortie["entites"] for k in range(e["start"], e["end"]))
    return {"refuse": False, "liaisons": liaisons, "separations": separations,
            "liens": liens, "nom_clair": nom_clair, "prenom_clair": prenom_clair,
            "faux": sortie["restaure"] != doc["text"], "masque": masque}


def erreurs(ev):
    return ({("liaison",) + p for p in ev["liaisons"]}
            | {("separation",) + p for p in ev["separations"]})


def _tableau(titre, cles, docs, evs):
    print(f"\n## {titre}")
    print("| " + " | ".join(["", "documents", "liaisons à tort (docs)",
                              "séparations à tort (docs)", "restauration fausse",
                              "patronyme en clair (docs)", "prénom en clair (docs)",
                              "refus"]) + " |")
    print("|---|---|---|---|---|---|---|---|")
    for cle in sorted({cles(d) for d in docs}):
        sel = [(d, evs[d["id"]]) for d in docs if cles(d) == cle]
        ok = [e for _, e in sel if not e["refuse"]]
        print(f"| {cle} | {len(sel)} | {sum(1 for e in ok if e['liaisons'])} | "
              f"{sum(1 for e in ok if e['separations'])} | "
              f"{sum(1 for e in ok if e['faux'])} | "
              f"{sum(1 for e in ok if e['nom_clair'])} | "
              f"{sum(1 for e in ok if e['prenom_clair'])} | "
              f"{len(sel) - len(ok)} |")


def synthese_etendue(docs, sorties):
    evs = {d["id"]: evalue_etendu(d, sorties[d["id"]]) for d in docs}
    print("## Corpus étendu (P2-426) : Ecluse.redact puis Ecluse.restore (écho)")
    print(f"documents : {len(docs)}")
    _tableau("Par famille", lambda d: d["famille"], docs, evs)
    _tableau("Par famille / variante",
             lambda d: f"{d['famille']} / {d['variante']}", docs, evs)
    _tableau("Par sigle ou nom ordinaire (famille mention_coupee)",
             lambda d: f"{d['nom1_type']}",
             [d for d in docs if d["famille"] == "mention_coupee"], evs)


def _statut(ea, eb):
    ra, rb = erreurs(ea), erreurs(eb)
    nouveau, perdu = rb - ra, ra - rb
    if nouveau and perdu:
        return "mixte"
    if nouveau:
        return "degrade"
    if perdu:
        return "corrige"
    return "identique"


def comparaison(docs, sa, sb):
    """Compare deux révisions du produit sur le même corpus étendu."""
    ev_a = {d["id"]: evalue_etendu(d, sa[d["id"]]) for d in docs}
    ev_b = {d["id"]: evalue_etendu(d, sb[d["id"]]) for d in docs}
    statuts = {}
    for d in docs:
        a, b = ev_a[d["id"]], ev_b[d["id"]]
        statuts[d["id"]] = None if a["refuse"] or b["refuse"] else _statut(a, b)
    print("## Comparaison de deux révisions sur le corpus étendu (P2-426)")
    print("Erreur = liaison à tort ou séparation à tort sur une paire de mentions "
          "dont la vérité est tranchée. « dégradé » : au moins une erreur de plus "
          "sur la tête et aucune de moins ; « corrigé » : l'inverse ; « mixte » : "
          "les deux ; « identique » : mêmes paires en erreur.")
    entete = ("| | documents | dégradés | corrigés | mixtes | identiques | refus | "
              "à liens modifiés |")
    sep = "|---|---|---|---|---|---|---|---|"

    def modifie(d):
        return (statuts[d["id"]] is not None
                and ev_a[d["id"]]["liens"] != ev_b[d["id"]]["liens"])

    def table(titre, groupes, total=True):
        print(f"\n## {titre}\n{entete}\n{sep}")
        for cle, sel in groupes:
            c = Counter(statuts[d["id"]] for d in sel)
            print(f"| {cle} | {len(sel)} | {c['degrade']} | {c['corrige']} | "
                  f"{c['mixte']} | {c['identique']} | {c[None]} | "
                  f"{sum(1 for d in sel if modifie(d))} |")
        tous = [d for _, sel in groupes for d in sel]
        if total and len(groupes) > 1:
            c = Counter(statuts[d["id"]] for d in tous)
            print(f"| total | {len(tous)} | {c['degrade']} | {c['corrige']} | "
                  f"{c['mixte']} | {c['identique']} | {c[None]} | "
                  f"{sum(1 for d in tous if modifie(d))} |")

    fams = sorted({d["famille"] for d in docs})
    table("Par famille", [(f, [d for d in docs if d["famille"] == f]) for f in fams])
    fv = sorted({(d["famille"], d["variante"]) for d in docs})
    table("Par famille / variante",
          [(f"{f} / {v}", [d for d in docs if (d["famille"], d["variante"]) == (f, v)])
           for f, v in fv])
    ids = sorted({i for d in docs for i in d["sonde"]})
    table("Par cas de la sonde (un document peut porter plusieurs numéros)",
          [(i, [d for d in docs if i in d["sonde"]]) for i in ids], total=False)

    print("\n## Liaisons modifiées, sans jugement de vérité "
          "(paires de mentions reliées par une base commune)")
    print("| | documents | documents à liens modifiés | liens nouveaux (paires) | "
          "liens perdus (paires) | masque différent (docs) | restauration fausse réf. | "
          "restauration fausse tête | patronyme en clair réf. (docs) | "
          "patronyme en clair tête (docs) |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for f in fams + ["total"]:
        sel = [d for d in docs if f == "total" or d["famille"] == f]
        ok = [d for d in sel if statuts[d["id"]] is not None]
        mod = sum(1 for d in ok if ev_a[d["id"]]["liens"] != ev_b[d["id"]]["liens"])
        nouv = sum(len(ev_b[d["id"]]["liens"] - ev_a[d["id"]]["liens"]) for d in ok)
        perd = sum(len(ev_a[d["id"]]["liens"] - ev_b[d["id"]]["liens"]) for d in ok)
        msq = sum(1 for d in ok if ev_a[d["id"]]["masque"] != ev_b[d["id"]]["masque"])
        fa = sum(1 for d in ok if ev_a[d["id"]]["faux"])
        fb = sum(1 for d in ok if ev_b[d["id"]]["faux"])
        ca = sum(1 for d in ok if ev_a[d["id"]]["nom_clair"])
        cb = sum(1 for d in ok if ev_b[d["id"]]["nom_clair"])
        print(f"| {f} | {len(sel)} | {mod} | {nouv} | {perd} | {msq} | {fa} | {fb} "
              f"| {ca} | {cb} |")

    print("\n## Identifiants des documents dégradés ou mixtes (par famille / variante)")
    for f, v in fv:
        cible = [d["id"] for d in docs if (d["famille"], d["variante"]) == (f, v)
                 and statuts[d["id"]] in ("degrade", "mixte")]
        if cible:
            print(f"- {f} / {v} : " + ", ".join(cible))
    print("\n## Identifiants des documents corrigés (par famille / variante)")
    for f, v in fv:
        cible = [d["id"] for d in docs if (d["famille"], d["variante"]) == (f, v)
                 and statuts[d["id"]] == "corrige"]
        if cible:
            print(f"- {f} / {v} : " + ", ".join(cible))


def main(argv):
    args = [a for a in argv[1:] if not a.startswith("--")]
    comparer = "--comparer" in argv
    if len(args) != (3 if comparer else 2):
        print(__doc__)
        return 64
    docs = lire(args[0])
    sorties = {s["id"]: s for s in lire(args[1])}
    manquants = [d["id"] for d in docs if d["id"] not in sorties]
    if manquants:
        print(f"ERREUR : {len(manquants)} documents sans sortie")
        return 1
    etendu = bool(docs) and all(d["groupe"] == "etendu" for d in docs)
    if comparer:
        if not etendu:
            print("ERREUR : --comparer ne vaut que pour le corpus étendu")
            return 64
        tete = {s["id"]: s for s in lire(args[2])}
        if any(d["id"] not in tete for d in docs):
            print("ERREUR : documents sans sortie sur la tête")
            return 1
        comparaison(docs, sorties, tete)
    elif etendu:
        synthese_etendue(docs, sorties)
    else:
        synthese(docs, sorties)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
