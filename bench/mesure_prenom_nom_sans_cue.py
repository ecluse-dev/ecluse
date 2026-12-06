#!/usr/bin/env python3
"""Mesure P2-424 : prénom + patronyme SANS civilité laissé en clair.

Ne corrige rien. Pour chaque mention de nom annotée « Prénom Nom » sans
civilité devant elle, classe sa forme (libellé, « par … à Ville CP », ligne
après un courriel, balises HTML), puis dit si `Ecluse.redact` la laisse en
clair, avec et sans `prenomsInsee` (deux fichiers de prédictions produits par
`run_redact_bench.dart`, donc par `Ecluse.redact` : le chemin que reçoit le
LLM).

Usage :
    python3 bench/mesure_prenom_nom_sans_cue.py \\
        NOM=corpus.jsonl:pred_sans.jsonl:pred_avec.jsonl [NOM=… …]

Sortie : uniquement des comptes et des identifiants de document. Jamais un
texte, jamais la valeur d'une mention.

Limite (à lire avant de décider) : les corpus sont synthétiques ; la
fréquence d'une forme mesure ce que leurs générateurs écrivent, pas ce
qu'écrivent de vrais documents. Une forme « rare » ici peut ne pas l'être
ailleurs : le chiffre dit où la mesure est faite, pas quelle est la réalité.
"""
import argparse
import json
import re
import sys
from collections import defaultdict

# Seuil de classement, écrit ici pour qu'il soit discuté et non implicite :
# une forme est « fréquente » si elle porte au moins 1 % des mentions de nom
# annotées (tous corpus mesurés), « rare » sinon.
SEUIL_FREQUENTE = 0.01

FORMES = ("libelle", "verbe_ville", "apres_courriel", "html",
          "autre_debut_ligne", "autre_apres_ponctuation", "autre_apres_mot")
# Les quatre premières sont celles de la fiche P2-424 ; les trois dernières
# découpent « tout le reste » par la position, sans jamais citer un mot.
LIBELLES_FORME = {
    "libelle": "libellé + Prénom Nom (« ref Prénom Nom »)",
    "verbe_ville": "préposition + Prénom Nom + code postal (« suivie par … à Ville 25000 »)",
    "apres_courriel": "ligne après un courriel, nom en capitales",
    "html": "nom collé à une balise HTML",
    "autre_debut_ligne": "autre : en début de ligne",
    "autre_apres_ponctuation": "autre : après une ponctuation (virgule, parenthèse, deux-points…)",
    "autre_apres_mot": "autre : après un mot",
}

CIVILITES = (
    r"M\.|MM\.|Mr|Mme|Mmes|Mlle|Monsieur|Madame|Mademoiselle|Dr|Dre|Docteur|"
    r"Pr|Pre|Professeur|Me|Maître|Maitre|née|né|nee|ne|épouse|epouse|veuve"
)
RE_CIVILITE_AVANT = re.compile(
    r"(?<![\wÀ-ÿ])(?:" + CIVILITES + r")\.?\s*$", re.IGNORECASE
)
MOTS_CIVILITE = {
    c.strip(".").lower()
    for c in "M. MM. Mr Mme Mmes Mlle Monsieur Madame Mademoiselle Dr Dre Docteur Pr Pre Professeur Me Maître".split()
}
LIBELLES = {
    "ref", "réf", "reference", "référence", "dossier", "contact", "patient",
    "patiente", "client", "cliente", "nom", "résident", "résidente",
    "usager", "usagère", "bénéficiaire", "salarié", "salariée", "agent",
    "identité", "interlocuteur", "interlocutrice",
}
RE_PREP = re.compile(
    r"(?<![\wÀ-ÿ])(?:par|avec|chez|pour|auprès de|de)\s+$", re.IGNORECASE
)
RE_CP = re.compile(r"(?<!\d)\d{5}(?!\d)")
RE_MAJ = re.compile(r"[A-ZÀ-ÖØ-Þ]{3,}")


def a_civilite(texte, debut, valeur):
    """Vrai si une civilité ou un cue d'état civil précède la mention (même ligne)."""
    ligne = texte[texte.rfind("\n", 0, debut) + 1 : debut]
    if RE_CIVILITE_AVANT.search(ligne[-25:]):
        return True
    premier = valeur.split()[0].strip(".").lower() if valeur.split() else ""
    return premier in MOTS_CIVILITE


def prenom_patronyme(valeur):
    """Au moins deux mots commençant par une lettre : « Prénom Nom » ou « NOM Prénom »."""
    mots = re.sub(r"<[^>]*>", " ", valeur).split()
    return len(mots) >= 2 and all(re.match(r"[A-Za-zÀ-ÿ]", m) for m in mots)


def forme(texte, debut, fin):
    """Classe le contexte d'une mention sans civilité. Ordre : le plus spécifique d'abord."""
    valeur = texte[debut:fin]
    avant = texte[:debut]
    ligne_avant = avant[avant.rfind("\n") + 1 :]
    # balises HTML collées à la mention
    if ("<" in valeur or (debut > 0 and texte[debut - 1] == ">")
            or (fin < len(texte) and texte[fin] == "<")):
        return "html"
    # ligne qui suit un courriel (ou courriel plus tôt sur la ligne), nom en capitales
    precedente = avant[: avant.rfind("\n")] if "\n" in avant else ""
    ligne_precedente = precedente[precedente.rfind("\n") + 1 :]
    if RE_MAJ.search(valeur) and ("@" in ligne_precedente or "@" in ligne_avant):
        return "apres_courriel"
    # préposition + nom, puis un code postal sur la même ligne
    fin_ligne = texte.find("\n", fin)
    suite = texte[fin : fin_ligne if fin_ligne != -1 else len(texte)][:60]
    if RE_PREP.search(ligne_avant[-14:]) and RE_CP.search(suite):
        return "verbe_ville"
    # libellé juste devant (« ref : », « dossier »)
    mot = re.findall(r"[\wÀ-ÿ.]+", ligne_avant[-30:])
    if mot and mot[-1].strip(".").lower() in LIBELLES:
        return "libelle"
    reste = ligne_avant.rstrip()
    if not reste:
        return "autre_debut_ligne"
    if not re.search(r"[\wÀ-ÿ]$", reste):
        return "autre_apres_ponctuation"
    return "autre_apres_mot"


def couverture(debut, fin, entites):
    """Part (0..1) des caractères de [debut, fin[ couverts par une entité prédite."""
    couverts = set()
    for e in entites:
        couverts.update(range(max(debut, e["start"]), min(fin, e["end"])))
    return len(couverts) / max(1, fin - debut)


def lis(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def analyse(corpus, pred_sans, pred_avec):
    """Compteurs d'un corpus. `pred_*` : documents `{id, entities}` (ou refus)."""
    ps = {d["id"]: d for d in pred_sans}
    pa = {d["id"]: d for d in pred_avec}
    c = {
        "documents": 0,
        "noms_annotes": 0,
        "noms_prenom_patronyme": 0,
        "avec_civilite": 0,
        "sans_civilite": 0,
        "formes": {
            f: {"n": 0, "clair_sans": 0, "partiel_sans": 0,
                "clair_avec": 0, "partiel_avec": 0, "ids": []}
            for f in FORMES
        },
        "refus": 0,
    }
    for doc in corpus:
        c["documents"] += 1
        i = doc["id"]
        if i not in ps or i not in pa:
            c["refus"] += 1  # règle 4 : un document sans prédiction se voit
            continue
        if ps[i].get("refuse") or pa[i].get("refuse"):
            c["refus"] += 1
            continue
        if "entities" not in doc:
            # règle 4 : un corpus qui n'est pas au format attendu s'arrête
            raise ValueError(f"document {i} sans champ « entities »")
        for e in doc["entities"]:
            if e["type"] != "nom":
                continue
            c["noms_annotes"] += 1
            t, s, f = doc["text"], e["start"], e["end"]
            v = t[s:f]
            if not prenom_patronyme(v):
                continue
            c["noms_prenom_patronyme"] += 1
            if a_civilite(t, s, v):
                c["avec_civilite"] += 1
                continue
            c["sans_civilite"] += 1
            fm = c["formes"][forme(t, s, f)]
            fm["n"] += 1
            cs = couverture(s, f, ps[i]["entities"])
            ca = couverture(s, f, pa[i]["entities"])
            if cs == 0:
                fm["clair_sans"] += 1
            elif cs < 1:
                fm["partiel_sans"] += 1
            if ca == 0:
                fm["clair_avec"] += 1
            elif ca < 1:
                fm["partiel_avec"] += 1
            if cs < 1 and len(fm["ids"]) < 5:
                fm["ids"].append(i)
    return c


def somme(compteurs):
    tot = analyse([], [], [])
    for c in compteurs:
        for k in ("documents", "noms_annotes", "noms_prenom_patronyme",
                  "avec_civilite", "sans_civilite", "refus"):
            tot[k] += c[k]
        for f in FORMES:
            for k in ("n", "clair_sans", "partiel_sans", "clair_avec", "partiel_avec"):
                tot["formes"][f][k] += c["formes"][f][k]
    return tot


def classe(n, noms_annotes):
    if noms_annotes == 0:
        return "sans objet"
    return "fréquente" if n / noms_annotes >= SEUIL_FREQUENTE else "rare"


def affiche(nom, c, out=None):
    out = out or sys.stdout
    p = lambda s: print(s, file=out)
    p(f"## {nom}")
    p(f"documents : {c['documents']} (refus ou sans prédiction : {c['refus']})")
    p(f"mentions de nom annotées : {c['noms_annotes']}")
    p(f"  dont « Prénom Nom » (2 mots ou plus) : {c['noms_prenom_patronyme']}")
    p(f"    avec civilité devant : {c['avec_civilite']}")
    p(f"    sans civilité : {c['sans_civilite']}")
    for f in FORMES:
        fm = c["formes"][f]
        part = f"{100 * fm['n'] / c['noms_annotes']:.2f} %" if c["noms_annotes"] else "n/a"
        p(f"  forme « {LIBELLES_FORME[f]} » : {fm['n']} ({part} des noms annotés), "
          f"{'témoin, pas une fréquence' if nom.startswith('témoin') else classe(fm['n'], c['noms_annotes'])}")
        p(f"    sans prenomsInsee : {fm['clair_sans']} en clair, {fm['partiel_sans']} partiels")
        p(f"    avec prenomsInsee : {fm['clair_avec']} en clair, {fm['partiel_avec']} partiels")
        if fm["ids"]:
            p(f"    documents (5 premiers) : {', '.join(str(i) for i in fm['ids'])}")


# Témoin : les quatre formes de la fiche, avec des noms inventés. Ce n'est PAS
# une fréquence (chaque forme y est écrite à la main, le même nombre de fois) :
# il dit seulement si la forme est laissée en clair, avec et sans prenomsInsee.
SONDE_NOMS = [("Basile", "Delmotte"), ("Armelle", "Lamballe"),
              ("Corentin", "Quercy"), ("Odile", "Vautrin"),
              ("Nadège", "Fargeaud"), ("Hélène", "Reynaud")]
SONDE_MODELES = [
    ("libelle", "Compte rendu envoyé hier.\nref {p} {n}\nÀ classer."),
    ("libelle", "Dossier : {p} {n}, à relire."),
    ("verbe_ville", "Elle est suivie par {p} {n} à Besançon 25000 depuis mars."),
    ("verbe_ville", "Rendez-vous avec {p} {n} à Vesoul 70000 lundi."),
    ("apres_courriel", "{pl}.{nl}@example.org\n{p} {NU}, vue ce matin."),
    ("html", "<p>{p} <b>{n}</b> est arrivé.</p>"),
    ("html", "<td>{p}</td><td><i>{n}</i></td>"),
]


def genere_sonde(chemin):
    """Écrit le corpus témoin (jsonl au format des corpus du banc)."""
    ident = 0
    with open(chemin, "w", encoding="utf-8") as f:
        for forme_attendue, modele in SONDE_MODELES:
            for p, n in SONDE_NOMS:
                texte = modele.format(
                    p=p, n=n, NU=n.upper(), pl=p.lower(), nl=n.lower())
                if "{NU}" in modele:
                    valeur = f"{p} {n.upper()}"
                elif forme_attendue == "html":
                    # du début du prénom à la fin du nom, balises comprises
                    valeur = texte[texte.index(p) : texte.index(n) + len(n)]
                else:
                    valeur = f"{p} {n}"
                s = texte.index(valeur)
                f.write(json.dumps({
                    "id": ident, "text": texte,
                    "entities": [{"type": "nom", "start": s, "end": s + len(valeur)}],
                }, ensure_ascii=False) + "\n")
                ident += 1


def main(argv=None):
    if argv is None:
        argv = sys.argv[1:]
    if len(argv) == 2 and argv[0] == "--genere-sonde":
        genere_sonde(argv[1])
        return 0
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("corpus", nargs="+",
                    help="NOM=corpus.jsonl:pred_sans_prenomsInsee.jsonl:pred_avec_prenomsInsee.jsonl")
    a = ap.parse_args(argv)
    compteurs = []
    for spec in a.corpus:
        nom, _, chemins = spec.partition("=")
        corpus, sans, avec = chemins.split(":")
        c = analyse(lis(corpus), lis(sans), lis(avec))
        # Un nom qui commence par « témoin » n'entre pas dans le total : ses
        # formes sont écrites à la main, pas mesurées (voir SONDE_MODELES).
        if not nom.startswith("témoin"):
            compteurs.append(c)
        affiche(nom, c)
        print()
    affiche("TOTAL (corpus mesurés, hors témoin)", somme(compteurs))
    return 0


if __name__ == "__main__":
    sys.exit(main())
