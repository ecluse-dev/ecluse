#!/usr/bin/env python3
"""Prénoms tirés de Wikidata (CC0), pour la mesure P2-1374.

Aucune liste n'est livrée : la sortie sert à mesurer et reste hors du dépôt
(`agent/specs/P2-1374.md`). Le réseau n'est touché qu'avec `--telecharger`,
quand on construit la liste, jamais à l'exécution d'Écluse.

    python3 tools/build_prenoms_autres_langues.py --brut DOSSIER --telecharger
    python3 tools/build_prenoms_autres_langues.py --brut DOSSIER --out liste.json

La requête unique dépasse les 60 s du service : elle est posée une fois par
classe d'élément, avec le même corps.

Sortie : `{"wikidata": [prénoms]}`, le format que lit
`agent/specs/P2-1323-mesure.dart.txt`. Les fichiers bruts et la liste sont
écrits hors du dépôt ; le programme refuse le contraire.
"""

import argparse
import gzip
import hashlib
import json
import os
import re
import sys
import unicodedata
import urllib.parse
import urllib.request

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SERVICE = "https://query.wikidata.org/sparql"
AGENT = "ecluse-bench/0.1 (https://github.com/ecluse-dev/ecluse)"
# Prénom, prénom masculin, prénom féminin, prénom mixte.
CLASSES = ("Q202444", "Q12308941", "Q11879590", "Q3409032")
REQUETE = """SELECT ?i ?l ?sl ?lang WHERE {
  VALUES ?c { wd:CLASSE }
  ?i wdt:P31 ?c ; wikibase:sitelinks ?sl ; rdfs:label ?l .
  FILTER(lang(?l) IN ("mul", "en", "fr"))
  OPTIONAL { ?i wdt:P407 ?lang }
}
"""
# Mots outils du français, une fois pliés (« Lê » vaut « le »).
MOTS_OUTILS = frozenset(
    "a ai an as au aux avec ce ces cet ci dans de des du elle elles en es est "
    "et eu il ils je la le les leur leurs lui ma mais me mes moi mon ne ni nos "
    "notre nous on ont ou par pas plus pour qu que qui sa sans se ses si soi "
    "son sont sous sur ta te tes toi ton tu un une va vos votre vous y".split()
)
LIGNE = re.compile(r'^<[^>]*/(Q\d+)>\t"([^"\\]*)"@\w+\t(\d+)\t(?:<[^>]*>)?$')


def plie(mot):
    """Minuscules sans accent, comme `normName` en Dart, à la casse près."""
    sans = unicodedata.normalize("NFKD", mot)
    return "".join(c for c in sans if not unicodedata.combining(c)).lower()


def est_latin(mot):
    """Un seul mot, en lettres latines, trait d'union ou apostrophe admis."""
    if len(mot) < 2 or not mot[0].isupper():
        return False
    for c in mot:
        if c in "-'’":
            continue
        if not c.isalpha() or not unicodedata.name(c, "").startswith("LATIN"):
            return False
    return True


def vocabulaire_courant(chemin):
    with open(chemin, encoding="utf-8") as f:
        source = f.read()
    return frozenset(
        m for bloc in re.findall(r"'([^']*)'", source) for m in bloc.split()
    )


def est_mot_courant(mot, vocabulaire):
    return mot in vocabulaire or any(
        mot.endswith(fin) and mot[: -len(fin)] in vocabulaire for fin in ("s", "e")
    )


def noms_de_communes(chemin):
    """Noms de communes pliés : « Lyon », « Nantes » sont aussi des prénoms."""
    with gzip.open(chemin, "rt", encoding="utf-8") as f:
        next(f)
        return frozenset(plie(l.rstrip("\n").split(";")[5]) for l in f if l.strip())


def patronymes(chemin, effectif_min):
    """Patronymes de l'Insee pliés, d'effectif au moins égal au seuil donné."""
    retenus = set()
    with gzip.open(chemin, "rt", encoding="utf-8") as f:
        for ligne in f:
            if ligne.startswith("#") or not ligne.strip():
                continue
            nom, effectif = ligne.rstrip("\n").split("\t")
            if int(effectif) >= effectif_min:
                retenus.add(plie(nom))
    return frozenset(retenus)


def lis_brut(dossier):
    """Rend `{élément: (sitelinks, {libellés})}` ; une ligne inconnue est refusée."""
    elements = {}
    for classe in CLASSES:
        with open(os.path.join(dossier, f"brut_{classe}.tsv"), encoding="utf-8") as f:
            entete = f.readline().rstrip("\n")
            if entete != "?i\t?l\t?sl\t?lang":
                raise SystemExit(f"brut_{classe}.tsv : en-tête inattendu")
            for numero, ligne in enumerate(f, start=2):
                ligne = ligne.rstrip("\n")
                trouve = LIGNE.match(ligne)
                if trouve is None:
                    # Un libellé avec un guillemet échappé n'est pas un prénom.
                    if '\\"' in ligne:
                        continue
                    raise SystemExit(f"brut_{classe}.tsv : ligne {numero} illisible")
                element, libelle, liens = trouve.groups()
                fiche = elements.setdefault(element, (int(liens), set()))
                fiche[1].add(unicodedata.normalize("NFC", libelle))
    return elements


def construis(elements, liens_min, filtre, vocabulaire, ecartes=frozenset()):
    """Liste triée des prénoms latins, et comptes des homonymes écartables."""
    noms = {}
    # Trié : le service ne garantit aucun ordre, et la graphie retenue d'un nom
    # plié (« Lea », « Léa ») ne doit pas en dépendre.
    retenus = {
        libelle
        for liens, libelles in elements.values()
        if liens >= liens_min
        for libelle in libelles
        if est_latin(libelle)
    }
    for libelle in sorted(retenus):
        noms.setdefault(plie(libelle), libelle)
    outils = sorted(n for n in noms if n in MOTS_OUTILS)
    courants = sorted(
        n for n in noms if n not in MOTS_OUTILS and est_mot_courant(n, vocabulaire)
    )
    if filtre:
        for n in outils + courants:
            del noms[n]
    for n in [n for n in noms if n in ecartes]:
        del noms[n]
    return sorted(noms.values()), len(outils), len(courants)


def telecharge(dossier):
    for classe in CLASSES:
        corps = urllib.parse.urlencode(
            {"query": REQUETE.replace("CLASSE", classe)}
        ).encode()
        demande = urllib.request.Request(
            SERVICE,
            data=corps,
            headers={"User-Agent": AGENT, "Accept": "text/tab-separated-values"},
        )
        with urllib.request.urlopen(demande, timeout=120) as reponse:
            contenu = reponse.read()
        with open(os.path.join(dossier, f"brut_{classe}.tsv"), "wb") as f:
            f.write(contenu)


def hors_du_depot(chemin):
    reel = os.path.realpath(chemin)
    if reel == RACINE or reel.startswith(RACINE + os.sep):
        raise SystemExit("refusé : brut et liste restent hors du dépôt (P2-1374)")
    return reel


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--brut", required=True, help="dossier des réponses brutes")
    p.add_argument("--telecharger", action="store_true")
    p.add_argument("--out", help="liste JSON à écrire")
    p.add_argument("--liens-min", type=int, default=0)
    p.add_argument("--sans-homonymes", action="store_true")
    p.add_argument("--sans-communes", action="store_true")
    p.add_argument(
        "--sans-patronymes",
        type=int,
        metavar="EFFECTIF",
        help="écarter les patronymes Insee d'effectif au moins égal",
    )
    a = p.parse_args(argv)
    dossier = hors_du_depot(a.brut)
    sortie = hors_du_depot(a.out) if a.out else None
    if a.telecharger:
        os.makedirs(dossier, exist_ok=True)
        telecharge(dossier)
    for classe in CLASSES:
        chemin = os.path.join(dossier, f"brut_{classe}.tsv")
        with open(chemin, "rb") as f:
            contenu = f.read()
        print(
            f"{classe} : {contenu.count(b'\n') - 1} lignes, {len(contenu)} octets, "
            f"SHA-256 {hashlib.sha256(contenu).hexdigest()}"
        )
    elements = lis_brut(dossier)
    vocabulaire = vocabulaire_courant(
        os.path.join(
            RACINE, "packages/ecluse_redact/lib/src/heuristics/vocabulaire_courant.dart"
        )
    )
    actifs = os.path.join(RACINE, "packages/ecluse_reference/assets")
    ecartes = set()
    if a.sans_communes:
        ecartes |= noms_de_communes(os.path.join(actifs, "geo_communes.csv.gz"))
    if a.sans_patronymes is not None:
        ecartes |= patronymes(
            os.path.join(actifs, "patronymes_effectifs.tsv.gz"), a.sans_patronymes
        )
    liste, outils, courants = construis(
        elements, a.liens_min, a.sans_homonymes, vocabulaire, ecartes
    )
    poids = len(gzip.compress("\n".join(liste).encode(), 9, mtime=0))
    print(
        f"éléments {len(elements)} ; prénoms latins {len(liste)} ; homonymes : "
        f"{outils} mots outils, {courants} mots courants"
        f"{' (écartés)' if a.sans_homonymes else ''} ; {poids} octets compressés"
    )
    if sortie:
        with open(sortie, "w", encoding="utf-8") as f:
            json.dump({"wikidata": liste}, f, ensure_ascii=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
