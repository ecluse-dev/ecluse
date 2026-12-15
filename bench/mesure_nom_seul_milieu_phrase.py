#!/usr/bin/env python3
"""Mesure P2-623 : que coûterait une règle candidate pour PN5 (nom de famille
seul, sans civilité, placé APRÈS son verbe ou au milieu de la phrase :
« Le colis attendait Nom au guichet lundi. ») ? Aucune règle n'est livrée :
`lib/` n'est pas touché (type `mesure`) ; la décision revient au mainteneur.

Pourquoi. P2-597 (#997) a mesuré une règle « mot en casse de titre devant un
verbe » : elle couvre le nom AVANT le verbe, pas PN5. `LIMITES.md` (PN5) dit
que 80/80 de ces noms partent en clair. Ce script chiffre trois règles
candidates, de la plus large à la plus étroite, chacune sans lire autre chose
que la casse, le mot précédent et le mot suivant :

- `milieu_naive` : un mot en casse de titre (au moins 3 lettres), précédé d'un
  mot en minuscules de la même phrase (aucune ponctuation entre les deux),
  hors mots outils ;
- `apres_verbe` : comme `milieu_naive`, mais le mot précédent est un verbe
  conjugué reconnu (`verbesConjuguesCourants`) ou un auxiliaire ;
- `apres_verbe_avant_minuscule` : comme `apres_verbe`, et le mot suivant est
  un mot en minuscules (la forme « Nom au guichet »), pas une ponctuation ;
- `apres_terminaison` et `apres_terminaison_avant_minuscule` : comme les deux
  précédentes, mais « verbe » veut dire « le mot précédent finit par une
  terminaison verbale » (ait, aient, era, é, ée, it, ut, ons, ez, er…), sans
  lexique. Ajoutées parce que la liste `verbesConjuguesCourants` ne contient
  pas « attendait » ni « vérifié » : les règles à liste ne couvrent aucun des
  témoins de PN5.

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »), ce que reçoit le LLM. Pour chaque règle, l'étendue masquée finale
est l'union des détections de `Ecluse.redact` et du mot que la règle
ajouterait. Limite assumée : un vrai détecteur modifie aussi la façon dont ses
voisins se chevauchent, ce que l'union ne rejoue pas ; ce sont des ordres de
grandeur du gain et du coût, pas la mesure d'une implémentation.

PARTIE A (gain) : les textes `milieu_ligne` de P2-597, 4 familles de nom, qui
restent en clair aujourd'hui : combien la règle en couvrirait-elle ?

PARTIE B (coût sur les quatre corpus de #997) : corpus de référence, flou
réaliste, flou adversarial, tournures de personne. Mots ajoutés = gains (sur
un nom annoté) ou faux positifs (hors nom annoté), et documents touchés
(taux PAR DOCUMENT).

PARTIE C (coût par famille de témoins) : la sonde de #1016 n'est pas versionnée ;
ses familles (mots d'usage, établissements en nom commun, sigles, étiquettes
de formulaire, rôles) sont reconstruites ici à partir des listes de
`mesure_surmasquage_temoins.py`, dans deux phrases où le mot suit un verbe
(pire cas pour la règle). Un mot de ces témoins n'est jamais un nom de
personne : tout mot ajouté est un faux positif. Taux par famille. Ces taux ne
sont donc pas ceux de la sonde d'origine, seulement ceux de familles de même
nature.

Données : textes entièrement fabriqués ; les noms de famille viennent du
fichier INSEE du dépôt, jamais d'une personne visée.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_nom_seul_milieu_phrase.sh [graine]
"""

import argparse
import json
import random
import re
import sys
from collections import Counter, defaultdict

import mesure_nom_seul_sans_civilite as p
import mesure_surmasquage_temoins as m

REGLES = ("milieu_naive", "apres_verbe", "apres_verbe_avant_minuscule",
          "apres_terminaison", "apres_terminaison_avant_minuscule")
# Terminaisons verbales (imparfait, futur, participe, infinitif, présent
# nous/vous) : liste écrite ici pour l'ordre de grandeur, sans lexique.
TERMINAISONS = re.compile(
    r"(ait|aient|era|erait|eront|é|ée|és|ées|it|ut|ons|ez|er)$")
FAMILLES_TEMOINS = {
    "mots_usage": m.MOTS_USAGE,
    "etablissements_nom_commun": m.TYPES_SEULS,
    "sigles": m.SIGLES,
    "etiquettes_formulaire": m.ETIQUETTES,
    "roles": ["DIRECTEUR", "INFIRMIÈRE", "MÉDECIN", "PSYCHOLOGUE", "CADRE",
              "ÉDUCATEUR", "ASSISTANTE", "SECRÉTAIRE", "RESPONSABLE",
              "RÉFÉRENT", "TUTEUR", "AIDANT", "INFIRMIER", "ANIMATRICE"],
}
CADRES = ("Le colis attendait {} au guichet lundi.",
          "Le service a vérifié {} avec le référent.")
N_PAR_CELLULE = 30

MOT_TITRE = re.compile(r"(?<![\wÀ-ÿ'’-])([A-ZÀ-Ý][a-zà-ÿ]{2,})(?![\wÀ-ÿ])")
PRECEDENT = re.compile(r"([a-zà-ÿ]+)[ \t]+$")
SUIVANT_MIN = re.compile(r"[ \t]+[a-zà-ÿ]+")


def titre(mot):
    return mot[0] + mot[1:].lower()


def outils():
    return (p.chaines_du_set("mots_neutres.dart", "const Set<String> motsNeutres")
            | p.EXCLUS_EN_PLUS)


def candidats(texte, regle, vs, mots_outils):
    """Positions (début, fin) des mots que la règle ajouterait."""
    sortie = []
    for mt in MOT_TITRE.finditer(texte):
        mot = mt.group(1)
        if mot.lower() in mots_outils:
            continue
        pre = PRECEDENT.search(texte[max(0, mt.start(1) - 40):mt.start(1)])
        if not pre:
            continue
        if regle.startswith("apres_verbe") and pre.group(1) not in vs:
            continue
        if regle.startswith("apres_terminaison") \
                and not TERMINAISONS.search(pre.group(1)):
            continue
        if regle.endswith("avant_minuscule") \
                and not SUIVANT_MIN.match(texte, mt.end(1)):
            continue
        sortie.append((mt.start(1), mt.end(1)))
    return sortie


def temoins(seed):
    """Partie A (noms de famille, forme `milieu_ligne` de P2-597) et partie C
    (familles de mots sans personne). Le tirage ne choisit que dans des
    listes fixes : reproductible."""
    rng = random.Random(seed)
    fam = p.familles()
    sortie = []

    def ajoute(partie, famille, cadre, mot):
        debut = cadre.index("{}")
        texte = cadre.format(mot)
        sortie.append({"id": "t-%05d" % len(sortie), "partie": partie,
                       "famille": famille, "text": texte,
                       "vise": [debut, debut + len(mot)]})

    for famille in p.FAMILLES:
        liste = fam[famille]
        tirage = (rng.sample(liste, N_PAR_CELLULE)
                  if len(liste) >= N_PAR_CELLULE
                  else [rng.choice(liste) for _ in range(N_PAR_CELLULE)])
        for nom in tirage:
            ajoute("A", famille, CADRES[0], titre(nom))
    for famille, mots in FAMILLES_TEMOINS.items():
        for mot in mots:
            for cadre in CADRES:
                ajoute("C", famille, cadre, titre(mot))
    return sortie


def cellule(k, n):
    lo, hi = m.wilson(k, n)
    return "%d/%d = %.1f %% (%.1f à %.1f)" % (k, n, 100 * k / n if n else 0.0,
                                               lo, hi)


def etat_mot(t, spans):
    sp = [(e[1], e[2]) for e in spans[t["id"]]["defaut"]]
    d, f = t["vise"]
    mots = [w for w in m.mots_du_texte(t["text"]) if w[0] >= d and w[1] <= f]
    return mots and all(m.recouvre(w, sp) for w in mots)


def score_temoins(corpus, spans):
    vs = p.verbes()
    mo = outils()
    sorties = ["### Partie A, chemin `Ecluse.redact` sans option : noms de "
               "famille seuls en `milieu_ligne`, en clair aujourd'hui, que la "
               "règle couvrirait\n",
               "| Famille de nom | En clair aujourd'hui | " + " | ".join(
                   "Couvert par `%s`" % r for r in REGLES) + " |",
               "|---|---|" + "---|" * len(REGLES)]
    a = defaultdict(lambda: [0, 0] + [0] * len(REGLES))
    c = defaultdict(lambda: [0, 0] + [0] * len(REGLES))
    for t in corpus:
        masque = etat_mot(t, spans)
        cible = a if t["partie"] == "A" else c
        for cle in (t["famille"], "toutes"):
            ligne = cible[cle]
            ligne[1] += 1
            if t["partie"] == "A":
                if masque:
                    continue
                ligne[0] += 1
            else:
                ligne[0] += 1 if masque else 0
            for i, r in enumerate(REGLES):
                pris = any(m.recouvre((d, f), [tuple(t["vise"])])
                           for d, f in candidats(t["text"], r, vs, mo))
                ligne[2 + i] += pris and not masque
    for cle in sorted(a):
        k, n, *rest = a[cle]
        sorties.append("| %s | %s | %s |" % (
            cle, cellule(k, n), " | ".join(cellule(x, k) for x in rest)))
    sorties += ["", "### Partie C, chemin `Ecluse.redact` sans option : mots "
                "SANS personne, suivant un verbe (pire cas) : masqués "
                "aujourd'hui, puis ajoutés par la règle (faux positifs)\n",
                "| Famille | Masqués aujourd'hui | " + " | ".join(
                    "Ajoutés par `%s` (sur les mots encore en clair)" % r
                    for r in REGLES) + " |", "|---|---|" + "---|" * len(REGLES)]
    for cle in sorted(c):
        deja, n, *rest = c[cle]
        clairs = n - deja
        sorties.append("| %s | %s | %s |" % (
            cle, cellule(deja, n),
            " | ".join(cellule(x, clairs) for x in rest)))
    return "\n".join(sorties)


def score_corpus(specs):
    vs = p.verbes()
    mo = outils()
    patronymes = set(p.charge_effectifs("patronymes_effectifs.tsv.gz"))
    out = ["### Partie B, chemin `Ecluse.redact` sans option : mots ajoutés "
           "sur les quatre corpus de #997\n",
           "| Corpus | Règle | Documents | Entités `nom` annotées | Déjà "
           "masqués aujourd'hui | Gains (nom annoté) | Faux positifs | "
           "Documents touchés par un faux positif | Taux de documents | "
           "Faux positifs qui sont un patronyme INSEE |",
           "|---|---|---|---|---|---|---|---|---|---|"]
    detail = []
    for nom, corpus, spans in specs:
        docs = p.charge_jsonl(corpus)
        sp = m.charge_spans(spans)
        annotes = sum(1 for d in docs for e in d.get("entities", [])
                      if e["type"] == "nom")
        for regle in REGLES:
            gain = fp = deja = patro = 0
            touches = set()
            mots = Counter()
            for d in docs:
                spans_d = [(e[1], e[2]) for e in sp[d["id"]]["defaut"]]
                noms = [(e["start"], e["end"]) for e in d.get("entities", [])
                        if e["type"] == "nom"]
                for deb, fin in candidats(d["text"], regle, vs, mo):
                    if m.recouvre((deb, fin), spans_d):
                        deja += 1
                    elif m.recouvre((deb, fin), noms):
                        gain += 1
                    else:
                        fp += 1
                        touches.add(d["id"])
                        mot = d["text"][deb:fin]
                        mots[mot.lower()] += 1
                        patro += m.sans_accents(mot) in patronymes
            out.append("| %s | %s | %d | %d | %d | %d | %d | %d | %.1f %% | "
                       "%d |" % (nom, regle, len(docs), annotes, deja, gain,
                                 fp, len(touches),
                                 100 * len(touches) / len(docs), patro))
            if mots:
                detail.append("- %s, %s : mots les plus fréquents (minuscules, "
                              "ajoutés hors nom annoté) : %s" % (
                                  nom, regle, ", ".join(
                                      "%s %d" % kv
                                      for kv in mots.most_common(8))))
    return "\n".join(out) + "\n\n" + "\n".join(detail)


def score_prose():
    """Borne haute : densité de chaque règle sur de la prose française du
    dépôt (aucune personne à masquer : chaque occurrence serait un faux
    positif, avant même de retirer ce que `Ecluse.redact` masque déjà)."""
    vs = p.verbes()
    mo = outils()
    out = ["### Partie D : densité des règles sur de la prose du dépôt "
           "(borne haute des faux positifs, pour 1000 mots)\n",
           "| Document | Mots | " + " | ".join(REGLES) + " |",
           "|---|---|" + "---|" * len(REGLES)]
    mots_tous = defaultdict(Counter)
    for nom in p.PROSE:
        texte = (p.RACINE / nom).read_text(encoding="utf-8")
        n = len(texte.split())
        cases = []
        for r in REGLES:
            cs = candidats(texte, r, vs, mo)
            for d, f in cs:
                mots_tous[r][texte[d:f].lower()] += 1
            cases.append("%d (%.1f)" % (len(cs), 1000 * len(cs) / n))
        out.append("| %s | %d | %s |" % (nom, n, " | ".join(cases)))
    out.append("")
    for r in REGLES:
        out.append("- %s : mots les plus fréquents : %s" % (r, ", ".join(
            "%s %d" % kv for kv in mots_tous[r].most_common(8))))
    return "\n".join(out)


def cmd_prose(args):
    print(score_prose())
    return 0


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print("%d témoins écrits dans %s (graine %d)" % (
        len(corpus), args.out, args.seed), file=sys.stderr)
    return 0


def cmd_score_temoins(args):
    corpus = p.charge_jsonl(args.corpus)
    spans = m.charge_spans(args.spans)
    if [t for t in corpus if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    print(score_temoins(corpus, spans))
    return 0


def cmd_score_corpus(args):
    specs = []
    for s in args.specs:
        nom, reste = s.split("=", 1)
        corpus, spans = reste.split(":", 1)
        specs.append((nom, corpus, spans))
    print(score_corpus(specs))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    a = sp.add_parser("score-temoins")
    a.add_argument("corpus")
    a.add_argument("spans")
    b = sp.add_parser("score-corpus")
    b.add_argument("specs", nargs="+", help="NOM=corpus.jsonl:spans.jsonl")
    sp.add_parser("prose")
    ar = ap.parse_args()
    return {"prose": cmd_prose, "generer": cmd_generer, "score-temoins": cmd_score_temoins,
            "score-corpus": cmd_score_corpus}[ar.cmd](ar)


if __name__ == "__main__":
    sys.exit(main())
