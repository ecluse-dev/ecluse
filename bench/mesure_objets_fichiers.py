"""Mesure P2-1646 : objets de courriel, noms de fichiers et en-têtes.

Tout est inventé et écrit avant la première exécution. Rien n'est corrigé.

Usage (racine du dépôt, après `melos bootstrap`) :
    python3 bench/mesure_objets_fichiers.py generer W/corpus.jsonl
    dart run --packages=.dart_tool/package_config.json \\
        bench/mesure_objets_fichiers.dart W/corpus.jsonl W/sortie.jsonl
    python3 bench/mesure_objets_fichiers.py noter W/corpus.jsonl W/sortie.jsonl
"""

import collections
import json
import random
import re
import sys
import unicodedata

GRAINE = 1646
PAR_FORME = 200

PRENOMS = ["Julie", "Marc", "Sophie", "Karim", "Nathalie", "Pierre", "Camille",
           "Lucas", "Amina", "Gérard", "Hélène", "Thomas", "Céline", "Mathieu"]
DEBUTS = ["Zel", "Quor", "Vab", "Brax", "Trid", "Ploc", "Kerv", "Zor", "Perb",
          "Mouv", "Fral", "Drov"]
FINS = ["gof", "vaux", "lin", "mendec", "zel", "bavel", "rendou", "tignac",
        "quet", "nard"]
MOTS = ["Petit", "Roux", "Blanc", "Noir", "Fleur", "Boulanger", "Marchand",
        "Berger", "Mercier", "Roche", "Lamy", "Masson"]

# Témoins : aucune personne.
SUJETS = ["Archivage", "Facturation", "Transport", "Hygiène", "Formation",
          "Inventaire", "Planning", "Restauration", "Qualité", "Astreinte"]
SUITES = ["Annuelle", "Interne", "Mensuel", "Nuit", "Été", "Central", "Urgent",
          "Médical", "Provisoire", "Commun"]

FORMES = {
    "objet, nom seul": "Objet : dossier {N}",
    "objet, prénom et nom": "Objet : dossier {P} {N}",
    "objet, nom puis suite": "Objet : {N} {P} - compte rendu",
    "RE: Nom Prénom": "RE: {N} {P}",
    "TR : NOM J.": "TR : {M} {I}.",
    "fichier CR_Nom_Prénom.docx": "Pièce jointe : CR_{nf}_{pf}.docx",
    "fichier CR_Prénom_Nom.pdf": "Pièce jointe : CR_{pf}_{nf}.pdf",
    "fichier nom-prénom-bilan.pdf": "Voir {nm}-{pm}-bilan.pdf",
    "fichier NOM_J_CR.docx": "Voir {Mf}_{I}_CR.docx",
    "fichier bilan_nom.pdf": "Voir bilan_{nm}.pdf",
    "De : Nom, Prénom <prénom.nom@>": "De : {N}, {P} <{pm}.{nm}@exemple.fr>",
    "À : Nom, Prénom <neutre@>": "À : {N}, {P} <contact{k}@exemple.fr>",
    "Cc : NOM, Prénom <neutre@>": "Cc : {M}, {P} <contact{k}@exemple.fr>",
}


def plat(mot):
    return "".join(c for c in unicodedata.normalize("NFD", mot)
                   if not unicodedata.combining(c))


def champs(nom, prenom, k):
    return {"N": nom, "M": nom.upper(), "P": prenom, "I": prenom[0],
            "nf": plat(nom), "pf": plat(prenom), "Mf": plat(nom).upper(),
            "nm": plat(nom).lower(), "pm": plat(prenom).lower(), "k": k}


def generer(sortie):
    rng = random.Random(GRAINE)
    with open(sortie, "w", encoding="utf-8") as f:
        for forme, gabarit in FORMES.items():
            for i in range(PAR_FORME):
                genre = "inventé" if i < PAR_FORME // 2 else "mot"
                nom = (rng.choice(DEBUTS) + rng.choice(FINS)
                       if genre == "inventé" else rng.choice(MOTS))
                prenom = rng.choice(PRENOMS)
                k = rng.randint(1, 99)
                f.write(json.dumps({
                    "id": f"c{forme}|{i}", "cas": True, "forme": forme,
                    "genre": genre, "nom": nom, "prenom": prenom,
                    "avecprenom": "{P}" in gabarit or "{pf}" in gabarit
                    or "{pm}" in gabarit,
                    "text": gabarit.format(**champs(nom, prenom, k)),
                    "avant": f"Mme {prenom} {nom} est reçue.",
                }, ensure_ascii=False) + "\n")
                f.write(json.dumps({
                    "id": f"t{forme}|{i}", "cas": False, "forme": forme,
                    "genre": genre,
                    "text": gabarit.format(**champs(
                        rng.choice(SUJETS), rng.choice(SUITES), k)),
                }, ensure_ascii=False) + "\n")


def lisible(mot, texte):
    # `_` sépare les mots d'un nom de fichier : il ne les soude pas.
    return re.search(rf"(?<![^\W_]){re.escape(plat(mot))}(?![^\W_])",
                     plat(texte), re.IGNORECASE) is not None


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
            if not d["cas"]:
                c[chemin, d["forme"], "témoin"] += m != d["text"]
                if m != d["text"]:
                    ex[chemin, "témoin", d["forme"]][d["text"]] = m
                continue
            nom = lisible(d["nom"], m)
            prenom = d["avecprenom"] and lisible(d["prenom"], m)
            c[chemin, d["forme"], "nom", d["genre"]] += nom
            c[chemin, d["forme"], "prénom"] += prenom
            if nom or prenom:
                ex[chemin, "cas", d["forme"]][d["text"]] = m
    print("| Forme | Nom inventé, seul (/100) | Nom-mot, seul (/100) | "
          "Prénom, seul (/200) | Nom inventé, dossier (/100) | "
          "Nom-mot, dossier (/100) | Prénom, dossier (/200) | "
          "Témoins masqués (/200) |")
    print("|---|---|---|---|---|---|---|---|")
    for f in FORMES:
        print(f"| {f} | {c['seul', f, 'nom', 'inventé']} | "
              f"{c['seul', f, 'nom', 'mot']} | {c['seul', f, 'prénom']} | "
              f"{c['dossier', f, 'nom', 'inventé']} | "
              f"{c['dossier', f, 'nom', 'mot']} | {c['dossier', f, 'prénom']}"
              f" | {c['seul', f, 'témoin']} |")
    with open(sortie + ".exemples", "w", encoding="utf-8") as out:
        for cle, v in sorted(ex.items()):
            for t, m in list(v.items())[:3]:
                out.write("|".join(cle) + f"\t{t}\t{m}\n")


if __name__ == "__main__":
    if sys.argv[1] == "generer":
        generer(sys.argv[2])
    else:
        noter(sys.argv[2], sys.argv[3])
