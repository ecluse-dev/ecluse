"""Mesure P2-1648 : le nom en capitales et le prénom, dans leurs écritures.

Tout est inventé et écrit avant la première exécution. Rien n'est corrigé.

Usage (racine du dépôt, après `melos bootstrap`) :
    python3 bench/mesure_ecritures_capitales.py generer W/corpus.jsonl
    dart run --packages=.dart_tool/package_config.json \\
        bench/mesure_ecritures_capitales.dart W/corpus.jsonl W/sortie.jsonl
    python3 bench/mesure_ecritures_capitales.py noter W/corpus.jsonl W/sortie.jsonl
"""

import collections
import json
import random
import re
import sys

GRAINE = 1648
PAR_CASE = 200

ORDRES = ["NOM Prénom", "Prénom NOM", "NOM, Prénom", "NOM J", "NOM J."]
CONTEXTES = ["phrase", "libellé", "cellule sans en-tête", "cellule sous en-tête"]
TYPES = ["inventé", "mot", "composé", "particule", "apostrophe"]

PRENOMS = ["Julie", "Marc", "Sophie", "Karim", "Nathalie", "Pierre", "Camille",
           "Lucas", "Amina", "Gérard", "Hélène", "Thomas", "Céline", "Mathieu"]
DEBUTS = ["Zel", "Quor", "Vab", "Brax", "Trid", "Ploc", "Kerv", "Zor", "Perb",
          "Mouv", "Fral", "Drov"]
FINS = ["gof", "vaux", "lin", "mendec", "zel", "bavel", "rendou", "tignac",
        "quet", "nard"]
MOTS = ["Petit", "Roux", "Blanc", "Noir", "Fleur", "Boulanger", "Marchand",
        "Berger", "Mercier", "Roche", "Lamy", "Masson"]
PARTICULES = ["de", "le", "du", "van"]
A_APOSTROPHE = ["Alvorec", "Estravel", "Orvignan", "Ubrelin", "Amblezac",
                "Esquorve"]

PHRASES = [
    "Point fait avec {x} ce matin.",
    "{x} a été reçu en consultation.",
    "Merci de rappeler {x} demain.",
    "Le dossier de {x} est complet.",
    "Appel reçu : {x} demande un rendez-vous.",
]
LIBELLES = ["Patient", "Résident", "Nom", "Contact", "Référent", "Usager",
            "Demandeur", "Salarié"]

# Témoins : aucune personne. (tête en capitales, suite en casse de titre).
TETES = {
    "inventé": ["BILAN", "SOINS", "SUIVI", "PLANNING", "REPAS", "SERVICE",
                "SCANNER", "TRAITEMENT", "ENTRETIEN", "PROTOCOLE"],
    "mot": ["PORTE", "CHAMBRE", "TABLE", "COUR", "SALLE", "PLACE", "MARCHE",
            "GARDE", "CARTE", "FICHE"],
    "composé": ["AIDE-SOIGNANT", "SOUS-SOL", "RENDEZ-VOUS", "PORTE-SERUM",
                "LAVE-BASSIN", "MI-TEMPS"],
    "particule": ["DE NUIT", "DE GARDE", "LE MATIN", "DU SOIR", "DE SUITE",
                  "DE JOUR"],
    "apostrophe": ["D'URGENCE", "D'APPUI", "L'ÉQUIPE", "L'ENTRÉE",
                   "D'ACCUEIL", "L'UNITÉ"],
}
SUITES = ["Sanguin", "Complet", "Matin", "Cardiaque", "Annuel", "Central",
          "Ouverte", "Gauche", "Interne", "Prévu"]
LETTRES = "ABCDEFG"


def patronyme(rng, genre):
    """Renvoie (forme en capitales, morceaux à ne pas lire)."""
    invente = lambda: rng.choice(DEBUTS) + rng.choice(FINS)
    if genre == "inventé":
        n = invente()
        return n.upper(), [n]
    if genre == "mot":
        n = rng.choice(MOTS)
        return n.upper(), [n]
    if genre == "composé":
        a, b = invente(), invente()
        return f"{a}-{b}".upper(), [a, b]
    if genre == "particule":
        p, n = rng.choice(PARTICULES), invente()
        return f"{p} {n}".upper(), [n]
    n = rng.choice(A_APOSTROPHE)
    return f"{rng.choice('DL')}'{n}".upper(), [n]


def ecrire(ordre, tete, suite, initiale):
    return {
        "NOM Prénom": f"{tete} {suite}",
        "Prénom NOM": f"{suite} {tete}",
        "NOM, Prénom": f"{tete}, {suite}",
        "NOM J": f"{tete} {initiale}",
        "NOM J.": f"{tete} {initiale}.",
    }[ordre]


def poser(rng, contexte, x):
    if contexte == "phrase":
        return rng.choice(PHRASES).format(x=x)
    if contexte == "libellé":
        return f"{rng.choice(LIBELLES)} : {x}"
    chambre = rng.randint(1, 30)
    if contexte == "cellule sans en-tête":
        return f"{chambre}\t{x}\tRAS"
    return f"Chambre\tNom\tObservation\n{chambre}\t{x}\tRAS"


def generer(sortie):
    rng = random.Random(GRAINE)
    with open(sortie, "w", encoding="utf-8") as f:
        for ordre in ORDRES:
            for contexte in CONTEXTES:
                for genre in TYPES:
                    for i in range(PAR_CASE):
                        base = {"ordre": ordre, "contexte": contexte,
                                "genre": genre}
                        tete, morceaux = patronyme(rng, genre)
                        prenom = rng.choice(PRENOMS)
                        texte = poser(rng, contexte, ecrire(
                            ordre, tete, prenom, prenom[0]))
                        presente = " ".join(
                            m.lower() if m in ("DE", "DU", "VAN") else m.title()
                            for m in tete.split())
                        f.write(json.dumps({
                            **base, "id": f"c{ordre}|{contexte}|{genre}|{i}",
                            "cas": True, "text": texte, "morceaux": morceaux,
                            "prenom": prenom,
                            "avant": f"Mme {prenom} {presente} est reçue.",
                        }, ensure_ascii=False) + "\n")
                        texte = poser(rng, contexte, ecrire(
                            ordre, rng.choice(TETES[genre]),
                            rng.choice(SUITES), rng.choice(LETTRES)))
                        f.write(json.dumps({
                            **base, "id": f"t{ordre}|{contexte}|{genre}|{i}",
                            "cas": False, "text": texte,
                        }, ensure_ascii=False) + "\n")


def lisible(mot, texte):
    return re.search(rf"(?<!\w){re.escape(mot)}(?!\w)", texte,
                     re.IGNORECASE) is not None


def noter(corpus, sortie):
    docs = {d["id"]: d for d in map(json.loads, open(corpus, encoding="utf-8"))}
    compte = collections.Counter()
    exemples = collections.defaultdict(collections.Counter)
    for s in map(json.loads, open(sortie, encoding="utf-8")):
        d = docs[s["id"]]
        cle = (d["ordre"], d["contexte"], d["genre"])
        for chemin in ("seul", "dossier"):
            if chemin not in s:
                continue
            m = s[chemin]
            if not d["cas"]:
                compte[chemin, "témoin", cle] += m != d["text"]
                if m != d["text"]:
                    exemples[chemin, "témoin", cle][(d["text"], m)] += 1
                continue
            nom = any(lisible(x, m) for x in d["morceaux"])
            prenom = d["ordre"] in ORDRES[:3] and lisible(d["prenom"], m)
            compte[chemin, "nom", cle] += nom
            compte[chemin, "prénom", cle] += prenom
            if nom or prenom:
                exemples[chemin, "cas", cle][(d["text"], m)] += 1
    for chemin, quoi in (("seul", "nom"), ("seul", "prénom"),
                         ("seul", "témoin"), ("dossier", "nom"),
                         ("dossier", "prénom")):
        print(f"\n### {chemin} : {quoi} (sur {PAR_CASE} par case)\n")
        print("| Ordre | Contexte | " + " | ".join(TYPES) + " | total |")
        print("|---|---|" + "---|" * (len(TYPES) + 1))
        for o in ORDRES:
            for c in CONTEXTES:
                v = [compte[chemin, quoi, (o, c, g)] for g in TYPES]
                print(f"| {o} | {c} | " + " | ".join(map(str, v))
                      + f" | {sum(v)} |")
    with open(sortie + ".exemples", "w", encoding="utf-8") as f:
        for (chemin, quoi, cle), ex in sorted(exemples.items()):
            for (t, m), _ in list(ex.items())[:2]:
                f.write(f"{chemin}|{quoi}|{'|'.join(cle)}\t{t!r}\t{m!r}\n")


if __name__ == "__main__":
    if sys.argv[1] == "generer":
        generer(sys.argv[2])
    else:
        noter(sys.argv[2], sys.argv[3])
