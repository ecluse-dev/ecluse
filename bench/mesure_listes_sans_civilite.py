"""Mesure P2-1647 : listes de noms sans civilité derrière un en-tête.

Tout est inventé et écrit avant la première exécution. Rien n'est corrigé.

Usage (racine du dépôt, après `melos bootstrap`) :
    python3 bench/mesure_listes_sans_civilite.py generer W/corpus.jsonl
    dart run --packages=.dart_tool/package_config.json \\
        bench/mesure_listes_sans_civilite.dart W/corpus.jsonl W/sortie.jsonl
    python3 bench/mesure_listes_sans_civilite.py noter W/corpus.jsonl W/sortie.jsonl
"""

import collections
import json
import random
import re
import sys

GRAINE = 1647
LISTES = 40  # par case, de 5 entrées : 200 noms

ENTETES = ["Absents", "Excusés", "Équipe de nuit", "Garde", "Astreinte",
           "Chambres 1 à 5", "Sortants", "Entrants", "À voir"]
MISES = ["virgules", "points-virgules", "puces", "un par ligne"]
ECRITURES = ["Prénom Nom", "Nom", "NOM", "J. Nom", "Prénom"]

PRENOMS = ["Julie", "Marc", "Sophie", "Karim", "Nathalie", "Pierre", "Camille",
           "Lucas", "Amina", "Gérard", "Hélène", "Thomas", "Céline", "Mathieu"]
DEBUTS = ["Zel", "Quor", "Vab", "Brax", "Trid", "Ploc", "Kerv", "Zor", "Perb",
          "Mouv", "Fral", "Drov"]
FINS = ["gof", "vaux", "lin", "mendec", "zel", "bavel", "rendou", "tignac",
        "quet", "nard"]
MOTS = ["Petit", "Roux", "Blanc", "Noir", "Fleur", "Boulanger", "Marchand",
        "Berger", "Mercier", "Roche", "Lamy", "Masson"]

# Témoins : aucune personne.
CHOSES = ["Gants", "Masques", "Charlottes", "Compresses", "Seringues",
          "Draps", "Protections", "Perfusions", "Couverts", "Plateaux",
          "Fauteuils", "Déambulateurs", "Ordonnances", "Transmissions"]
QUALITES = ["Rouge", "Propre", "Neuf", "Stérile", "Manquant", "Rangé",
            "Cassé", "Commandé"]
ETATS = ["Aucun", "Personne", "Néant", "Complet", "Variable", "Possible",
         "Prévue", "Confirmée", "Lundi", "Demain"]
LETTRES = "ABCDEFGH"


def disposer(entete, mise, entrees):
    if mise == "virgules":
        return f"{entete} : " + ", ".join(entrees)
    if mise == "points-virgules":
        return f"{entete} : " + " ; ".join(entrees)
    if mise == "puces":
        return f"{entete} :\n" + "\n".join(f"- {e}" for e in entrees)
    return f"{entete} :\n" + "\n".join(entrees)


def personne(rng, ecriture, genre):
    """Renvoie (entrée de liste, mot à ne pas lire, présentation)."""
    nom = (rng.choice(DEBUTS) + rng.choice(FINS)
           if genre == "inventé" else rng.choice(MOTS))
    prenom = rng.choice(PRENOMS)
    entree = {"Prénom Nom": f"{prenom} {nom}", "Nom": nom,
              "NOM": nom.upper(), "J. Nom": f"{prenom[0]}. {nom}",
              "Prénom": prenom}[ecriture]
    cible = prenom if ecriture == "Prénom" else nom
    return entree, cible, f"Mme {prenom} {nom}"


def chose(rng, ecriture, i):
    c = rng.choice(CHOSES)
    return {"Prénom Nom": f"{c} {rng.choice(QUALITES)}", "Nom": c,
            "NOM": c.upper(), "J. Nom": f"{LETTRES[i]}. {c}",
            "Prénom": rng.choice(ETATS)}[ecriture]


def generer(sortie):
    rng = random.Random(GRAINE)
    with open(sortie, "w", encoding="utf-8") as f:
        for entete in ENTETES:
            for mise in MISES:
                for ecriture in ECRITURES:
                    for i in range(LISTES):
                        genre = "inventé" if i < LISTES // 2 else "mot"
                        gens = [personne(rng, ecriture, genre)
                                for _ in range(5)]
                        base = {"entete": entete, "mise": mise,
                                "ecriture": ecriture, "genre": genre}
                        cle = f"{entete}|{mise}|{ecriture}|{i}"
                        f.write(json.dumps({
                            **base, "id": "c" + cle, "cas": True,
                            "cibles": [g[1] for g in gens],
                            "text": disposer(entete, mise,
                                             [g[0] for g in gens]),
                            "avant": "Sont reçus " + ", ".join(
                                g[2] for g in gens) + ".",
                        }, ensure_ascii=False) + "\n")
                        f.write(json.dumps({
                            **base, "id": "t" + cle, "cas": False,
                            "text": disposer(entete, mise, [
                                chose(rng, ecriture, j) for j in range(5)]),
                        }, ensure_ascii=False) + "\n")


def lisible(mot, texte):
    return re.search(rf"(?<!\w){re.escape(mot)}(?!\w)", texte,
                     re.IGNORECASE) is not None


def table(titre, lignes, colonnes, valeur):
    print(f"\n### {titre}\n")
    print("| | " + " | ".join(colonnes) + " |")
    print("|---|" + "---|" * len(colonnes))
    for x in lignes:
        print(f"| {x} | " + " | ".join(valeur(x, y) for y in colonnes) + " |")


def noter(corpus, sortie):
    docs = {d["id"]: d for d in map(json.loads, open(corpus, encoding="utf-8"))}
    c = collections.Counter()
    ex = collections.defaultdict(dict)
    for s in map(json.loads, open(sortie, encoding="utf-8")):
        d = docs[s["id"]]
        for chemin in ("seul", "dossier"):
            if chemin not in s:
                continue
            m = s[chemin]
            if d["cas"]:
                n = sum(lisible(x, m) for x in d["cibles"])
                quoi, total = "nom", 5
            else:
                n, quoi, total = int(m != d["text"]), "témoin", 1
            for axe in ("entete", "mise", "genre"):
                c[chemin, quoi, axe, d[axe], d["ecriture"]] += n
                c[chemin, quoi, axe, d[axe], d["ecriture"], "t"] += total
            if n:
                ex[chemin, quoi, d["ecriture"]].setdefault(
                    (d["entete"], d["mise"]), (d["text"], m))

    def cellule(chemin, quoi, axe):
        return lambda x, y: (f"{c[chemin, quoi, axe, x, y]} / "
                             f"{c[chemin, quoi, axe, x, y, 't']}")

    for chemin, quoi, mot in (("seul", "nom", "noms en clair"),
                              ("dossier", "nom", "noms en clair"),
                              ("seul", "témoin", "listes témoins masquées")):
        for axe, valeurs in (("entete", ENTETES), ("mise", MISES),
                             ("genre", ["inventé", "mot"])):
            if axe == "genre" and quoi == "témoin":
                continue
            table(f"{chemin} : {mot}, par {axe}", valeurs, ECRITURES,
                  cellule(chemin, quoi, axe))
    with open(sortie + ".exemples", "w", encoding="utf-8") as out:
        for cle, v in sorted(ex.items()):
            for k, (t, m) in list(v.items())[:6]:
                out.write("|".join(cle + k) + f"\t{t!r}\t{m!r}\n")


if __name__ == "__main__":
    if sys.argv[1] == "generer":
        generer(sys.argv[2])
    else:
        noter(sys.argv[2], sys.argv[3])
