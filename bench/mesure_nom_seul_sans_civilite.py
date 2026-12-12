#!/usr/bin/env python3
"""Mesure P2-597 : un nom de famille seul, sans civilité, part-il en clair, et
que coûterait un masquage « mot capitalisé devant un verbe » ?

Pourquoi. La sonde de #975 a vu « Girard a demandé… » rester en clair
(environ 95 %). `LIMITES.md` (§ 5.2.2) range ce cas hors périmètre v0 et dit
que « tout mot capitalisé après un prénom » ferait exploser les faux positifs
sans le chiffrer pour cette forme. Cette mesure donne les deux chiffres dont le
mainteneur a besoin pour trancher. Elle ne corrige rien (type `mesure`,
`lib/` intact) ; la décision est au mainteneur (relire `DECISIONS.md` et
`LIMITES.md` § 5.2.2, § 5.4).

PARTIE A, taux en clair, par famille de nom (tous les noms viennent du
fichier INSEE des noms de famille du dépôt, 1891-2000, jamais d'une personne
visée ; les phrases sont fabriquées, sans civilité ni prénom) :
  - `rare` : 30 à 99 naissances, ni commune, ni prénom, ni mot de la liste
    « mot courant » ;
  - `mot_courant` : noms de famille qui sont aussi un nom commun ou un
    adjectif (liste écrite ici, vérifiée contre le fichier INSEE) ;
  - `commune` : plus de 1000 naissances, nom d'une commune d'un seul mot
    (fichier COG du dépôt), ni prénom, ni mot de la liste précédente ;
  - `frequent` (témoin) : plus de 50 000 naissances, ni commune, ni mot
    courant, ni prénom.
Trois formes : `a_demande` (« Un colis est arrivé. Nom a demandé… », la forme
de #975), `a_confirme` (« …Nom a confirmé… », la seule forme que `LIMITES.md`
dit rattrapée, P2-220) et `milieu_ligne` (« Le colis attendait Nom au
guichet. »). 20 textes au moins par cellule, graine explicite.

PARTIE B, coût en faux positifs d'une règle candidate (jamais appliquée) :
« un mot en casse de titre immédiatement suivi d'un verbe conjugué reconnu ».
Le mot compte au moins trois lettres. Le verbe est : un auxiliaire de la liste ci-dessous, ou une forme de
`verbesConjuguesCourants` (`lib/`, lue par expression régulière). Deux
variantes : `naive` (tout mot en casse de titre) et `sans_mots_outils`
(écarte les mots outils de `motsNeutres`, les pronoms sujets, les déterminants
et les jours et mois). Seuls comptent les mots que `Ecluse.redact` laisse
aujourd'hui en clair : la règle ne coûte que ce qu'elle ajouterait. Pour
chaque corpus, un mot ajouté est un « gain » s'il recouvre une entité
annotée `nom`, un « faux positif » sinon. Un corpus sans annotation de nom
(le corpus de référence) ne peut donc donner que des faux positifs ou des
noms non annotés ; le tableau le dit.

PARTIE C, borne haute sur de la prose : la densité de la même règle sur des
documents du dépôt (aucune personne à masquer, donc chaque occurrence serait
un faux positif), pour 1000 mots.

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »), ce que reçoit le LLM. Pas le moteur seul.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_nom_seul_sans_civilite.sh [graine]
"""

import argparse
import gzip
import json
import random
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

import mesure_surmasquage_temoins as m

RACINE = Path(__file__).resolve().parent.parent
ASSETS = RACINE / "packages" / "ecluse_reference" / "assets"
HEUR = RACINE / "packages" / "ecluse_redact" / "lib" / "src" / "heuristics"
N_PAR_CELLULE = 20
FAMILLES = ("rare", "mot_courant", "commune", "frequent")
FORMES = ("a_demande", "a_confirme", "milieu_ligne")

# Noms de famille qui sont aussi un nom commun ou un adjectif français. Liste
# fermée écrite à la main ; chaque entrée est vérifiée contre le fichier INSEE
# (effectif ≥ 1000) au chargement, celles qui y manquent sont écartées.
MOTS_COURANTS = [
    "Petit", "Blanc", "Roux", "Lenoir", "Lebrun", "Legrand", "Lefort",
    "Moulin", "Fontaine", "Boulanger", "Berger", "Meunier", "Fournier",
    "Charpentier", "Marchand", "Gaillard", "Renard", "Chevalier", "Mercier",
    "Masson", "Fabre", "Maillard", "Lemaire", "Clerc", "Aubert", "Joly",
    "Guerin", "Brun", "Gros", "Dupuis", "Vial", "Bon", "Barbier", "Vidal",
    "Forestier", "Pasquier", "Jacquet", "Lapierre", "Leroy", "Prince",
]

AUXILIAIRES = {"a", "ont", "est", "sont", "était", "étaient", "avait",
               "avaient", "sera", "seront", "va", "vont", "peut", "doit"}
# Écartés par la variante « sans_mots_outils » en plus de `motsNeutres`.
EXCLUS_EN_PLUS = {
    "il", "elle", "on", "ils", "elles", "nous", "vous", "je", "tu", "ça",
    "cela", "ceci", "celui", "celle", "ceux", "chaque", "tout", "tous",
    "toute", "toutes", "aucun", "aucune", "plusieurs", "certains", "mon",
    "ma", "mes", "notre", "nos", "votre", "vos", "quand", "lorsque", "si",
    "comme", "mais", "donc", "alors", "puis", "ainsi", "aussi", "ici", "là",
    "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche",
    "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août",
    "septembre", "octobre", "novembre", "décembre", "madame", "monsieur",
    "mme", "m", "dr", "pr", "docteur", "professeur", "me", "maître",
}


def charge_effectifs(nom):
    eff = {}
    with gzip.open(ASSETS / nom, "rt", encoding="utf-8") as f:
        for ligne in f:
            if ligne.startswith("#") or not ligne.strip():
                continue
            mot, n = ligne.rstrip("\n").split("\t")
            eff[mot] = int(n)
    return eff


def charge_communes():
    """Noms de commune d'un seul mot (normalisés)."""
    sortie = set()
    with gzip.open(ASSETS / "geo_communes.csv.gz", "rt",
                   encoding="utf-8") as f:
        next(f)
        for ligne in f:
            norm = ligne.split(";")[4].strip()
            if norm and " " not in norm and norm.isalpha():
                sortie.add(norm)
    return sortie


def chaines_du_set(fichier, nom_const):
    """Chaînes entre apostrophes de `const Set<String> nom_const = {...};`
    (lecture du texte source, sans l'exécuter)."""
    src = (HEUR / fichier).read_text(encoding="utf-8")
    debut = src.index(nom_const)
    fin = src.index("};", debut)
    return set(re.findall(r"'([^']+)'", src[debut:fin]))


def titre(p):
    return p[0] + p[1:].lower()


def familles():
    """Noms de chaque famille, triés (la graine ne choisit que dans une liste
    fixe, donc le tirage est reproductible)."""
    pat = charge_effectifs("patronymes_effectifs.tsv.gz")
    prenoms = {p for p, n in charge_effectifs(
        "first_names_effectifs.tsv.gz").items() if n >= 20}
    communes = charge_communes()
    courants = {m.sans_accents(x) for x in MOTS_COURANTS
                if pat.get(m.sans_accents(x), 0) >= 1000}

    def ok(p):
        return p.isalpha() and len(p) >= 4 and p not in prenoms

    rare = sorted(p for p, n in pat.items()
                  if 30 <= n < 100 and ok(p) and p not in communes
                  and p not in courants)
    mot_courant = sorted(p for p in courants
                         if p in pat and p not in prenoms)
    commune = sorted(p for p, n in pat.items()
                     if n >= 1000 and ok(p) and p in communes
                     and p not in courants)
    frequent = sorted(p for p, n in pat.items()
                      if n >= 50000 and ok(p) and p not in communes
                      and p not in courants)
    return {"rare": rare, "mot_courant": mot_courant, "commune": commune,
            "frequent": frequent}


def temoins(seed):
    rng = random.Random(seed)
    fam = familles()
    sortie = []

    def texte_de(forme, nom):
        if forme == "a_demande":
            debut, suite = "Un colis est arrivé. ", " a demandé un rendez-vous mardi."
        elif forme == "a_confirme":
            debut, suite = "Un colis est arrivé. ", " a confirmé le rendez-vous mardi."
        else:
            debut, suite = "Le colis attendait ", " au guichet lundi."
        return debut + nom + suite, len(debut), len(debut) + len(nom)

    for famille in FAMILLES:
        liste = fam[famille]
        for forme in FORMES:
            tirage = (rng.sample(liste, N_PAR_CELLULE)
                      if len(liste) >= N_PAR_CELLULE
                      else [rng.choice(liste) for _ in range(N_PAR_CELLULE)])
            for p in tirage:
                texte, d, f = texte_de(forme, titre(p))
                sortie.append({"id": "t-%05d" % len(sortie),
                               "famille": famille, "forme": forme,
                               "text": texte, "vise": [d, f]})
    return sortie


def etat(t, spans, chemin="defaut"):
    sp = [(e[1], e[2]) for e in spans[t["id"]][chemin]]
    d, f = t["vise"]
    mots = [w for w in m.mots_du_texte(t["text"]) if w[0] >= d and w[1] <= f]
    return "masque" if mots and all(m.recouvre(w, sp) for w in mots) \
        else "clair"


def cellule(k, n):
    lo, hi = m.wilson(k, n)
    return "%d/%d = %.1f %% (%.1f à %.1f)" % (
        k, n, 100 * k / n if n else 0.0, lo, hi)


def tableau_a(corpus, spans):
    agg = defaultdict(lambda: [0, 0])
    for t in corpus:
        clair = etat(t, spans) == "clair"
        for cle in ((t["famille"], t["forme"]), (t["famille"], "toutes"),
                    ("toutes", t["forme"]), ("toutes", "toutes")):
            agg[cle][0] += clair
            agg[cle][1] += 1
    out = ["| Famille | Forme | En clair (Wilson 95 %) |", "|---|---|---|"]
    for cle in sorted(agg):
        out.append("| %s | %s | %s |" % (*cle, cellule(*agg[cle])))
    return "\n".join(out)


MOT_TITRE = re.compile(r"(?<![\wÀ-ÿ'’-])([A-ZÀ-Ý][a-zà-ÿ]{2,})(?![\wÀ-ÿ])")
MOT_SUIVANT = re.compile(r"[ \t]+([a-zà-ÿ]+)")


def verbes():
    return AUXILIAIRES | chaines_du_set("verbes_conjugues.dart",
                                        "const Set<String> verbesConjuguesCourants")


def candidats(texte, vs, mode, outils):
    """Positions (début, fin) des mots que la règle masquerait."""
    sortie = []
    for mt in MOT_TITRE.finditer(texte):
        mot = mt.group(1)
        if mode == "sans_mots_outils" and mot.lower() in outils:
            continue
        s = MOT_SUIVANT.match(texte, mt.end())
        if s and s.group(1) in vs:
            sortie.append((mt.start(1), mt.end(1)))
    return sortie


def analyse_corpus(docs, spans, mode, vs, outils, patronymes):
    """Compte, pour une variante, les mots ajoutés par la règle."""
    gain = fp = deja = 0
    docs_touches = set()
    mots = Counter()
    patro = 0
    for d in docs:
        sp = [(e[1], e[2]) for e in spans[d["id"]]["defaut"]]
        noms = [(e["start"], e["end"]) for e in d.get("entities", [])
                if e["type"] == "nom"]
        for deb, fin in candidats(d["text"], vs, mode, outils):
            if m.recouvre((deb, fin), sp):
                deja += 1
                continue
            docs_touches.add(d["id"])
            if m.recouvre((deb, fin), noms):
                gain += 1
            else:
                fp += 1
                mot = d["text"][deb:fin]
                mots[mot.lower()] += 1
                patro += m.sans_accents(mot) in patronymes
    return {"gain": gain, "fp": fp, "deja": deja, "docs": len(docs_touches),
            "mots": mots, "patro": patro,
            "annotes": sum(1 for d in docs for e in d.get("entities", [])
                           if e["type"] == "nom")}


def charge_jsonl(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(x) for x in f if x.strip()]


def tableau_b(specs):
    vs = verbes()
    outils = (chaines_du_set("mots_neutres.dart", "const Set<String> motsNeutres")
              | EXCLUS_EN_PLUS)
    patronymes = set(charge_effectifs("patronymes_effectifs.tsv.gz"))
    out = ["| Corpus | Variante | Documents | Entités `nom` annotées | "
           "Occurrences de la règle déjà masquées aujourd'hui | Mots "
           "ajoutés = gains (sur un nom annoté) | Mots ajoutés = faux positifs "
           "(hors nom annoté) | Documents touchés | Faux positifs qui sont "
           "aussi un patronyme INSEE |", "|---|---|---|---|---|---|---|---|---|"]
    detail = []
    for nom, corpus, spans in specs:
        docs = charge_jsonl(corpus)
        sp = m.charge_spans(spans)
        for mode in ("naive", "sans_mots_outils"):
            r = analyse_corpus(docs, sp, mode, vs, outils, patronymes)
            out.append("| %s | %s | %d | %d | %d | %d | %d | %d | %d |" % (
                nom, mode, len(docs), r["annotes"], r["deja"], r["gain"],
                r["fp"],
                r["docs"], r["patro"]))
            if r["mots"]:
                detail.append("- %s, %s : mots les plus fréquents "
                              "(minuscules, ajoutés hors nom annoté) : %s" % (
                                  nom, mode, ", ".join(
                                      "%s %d" % kv
                                      for kv in r["mots"].most_common(10))))
    return "\n".join(out) + "\n\n" + "\n".join(detail)


PROSE = ("README.md", "ROADMAP.md", "RECHERCHE.md", "CONCEPTION_BOUCLE.md",
         "LIMITES.md")


def tableau_prose():
    """Borne haute du coût sur de la prose française sans personne : les
    documents du dépôt (aucun nom de personne à masquer). Chaque occurrence de
    la règle est ici un faux positif, avant même de retirer ce que
    `Ecluse.redact` masque déjà (donc une borne haute, pas une mesure)."""
    vs = verbes()
    outils = (chaines_du_set("mots_neutres.dart", "const Set<String> motsNeutres")
              | EXCLUS_EN_PLUS)
    out = ["| Document | Mots | Occurrences `naive` | pour 1000 mots | "
           "Occurrences `sans_mots_outils` | pour 1000 mots |",
           "|---|---|---|---|---|---|"]
    mots_tous = Counter()
    for nom in PROSE:
        texte = (RACINE / nom).read_text(encoding="utf-8")
        n = len(texte.split())
        a = candidats(texte, vs, "naive", outils)
        b = candidats(texte, vs, "sans_mots_outils", outils)
        for d, f in b:
            mots_tous[texte[d:f].lower()] += 1
        out.append("| %s | %d | %d | %.1f | %d | %.1f |" % (
            nom, n, len(a), 1000 * len(a) / n, len(b), 1000 * len(b) / n))
    out.append("\nMots les plus fréquents (variante `sans_mots_outils`, tous "
               "documents) : " + ", ".join(
                   "%s %d" % kv for kv in mots_tous.most_common(10)))
    return "\n".join(out)


def cmd_prose(args):
    print("### Partie C : densité de la règle sur de la prose du dépôt "
          "(borne haute des faux positifs)\n")
    print(tableau_prose())
    return 0


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    fam = familles()
    print("%d témoins écrits dans %s (graine %d) ; noms disponibles par "
          "famille : %s" % (len(corpus), args.out, args.seed,
                            ", ".join("%s %d" % (k, len(v))
                                      for k, v in fam.items())),
          file=sys.stderr)
    return 0


def gain_regle_temoins(corpus, spans):
    """Sur les témoins de la partie A : combien de noms en clair la règle
    candidate (variante `sans_mots_outils`) couvrirait-elle ?"""
    vs = verbes()
    outils = (chaines_du_set("mots_neutres.dart", "const Set<String> motsNeutres")
              | EXCLUS_EN_PLUS)
    agg = defaultdict(lambda: [0, 0])
    for t in corpus:
        if etat(t, spans) != "clair":
            continue
        pris = any(m.recouvre((d, f), [tuple(t["vise"])])
                   for d, f in candidats(t["text"], vs, "sans_mots_outils",
                                         outils))
        for cle in ((t["famille"], t["forme"]), ("toutes", t["forme"]),
                    ("toutes", "toutes")):
            agg[cle][0] += pris
            agg[cle][1] += 1
    out = ["| Famille | Forme | Noms en clair aujourd'hui que la règle "
           "couvrirait |", "|---|---|---|"]
    for cle in sorted(agg):
        out.append("| %s | %s | %d/%d |" % (*cle, *agg[cle]))
    return "\n".join(out)


def cmd_score_a(args):
    corpus = charge_jsonl(args.corpus)
    spans = m.charge_spans(args.spans)
    if [t for t in corpus if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    print("### Partie A, chemin `Ecluse.redact` sans option : nom de famille "
          "seul, sans civilité, en clair\n")
    print(tableau_a(corpus, spans))
    print("\n### Partie A bis : ce que couvrirait la règle candidate sur les "
          "noms restés en clair\n")
    print(gain_regle_temoins(corpus, spans))
    return 0


def cmd_score_b(args):
    specs = []
    for s in args.specs:
        nom, reste = s.split("=", 1)
        corpus, spans = reste.split(":", 1)
        specs.append((nom, corpus, spans))
    print("### Partie B : mots que la règle « mot en casse de titre devant un "
          "verbe » ajouterait au masquage de `Ecluse.redact` (sans option)\n")
    print(tableau_b(specs))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    a = sp.add_parser("score-a")
    a.add_argument("corpus")
    a.add_argument("spans")
    sp.add_parser("prose")
    b = sp.add_parser("score-b")
    b.add_argument("specs", nargs="+", help="NOM=corpus.jsonl:spans.jsonl")
    ar = ap.parse_args()
    return {"generer": cmd_generer, "score-a": cmd_score_a,
            "score-b": cmd_score_b, "prose": cmd_prose}[ar.cmd](ar) or 0


if __name__ == "__main__":
    sys.exit(main())
