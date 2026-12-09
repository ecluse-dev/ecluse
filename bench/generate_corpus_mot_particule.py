#!/usr/bin/env python3
"""Corpus de la garde : mot derriere un patronyme a particule (P2-468).

Pourquoi : P2-456 masque un mot capitalise colle derriere « Prenom + NOM A
PARTICULE » (« Claire LE FORT Dupont »). Aucun corpus de la garde ne
contenait ce motif : `garde_couverture.sh` comparait 63 jeux sans aucun ecart
entre la base et la tete de P2-456, si bien que ses gains et ses faux
positifs n'etaient mesures que par les tests unitaires et la sonde. Ce
generateur fournit le motif, avec des temoins.

Chaque document : un prefixe, « Prenom NOM A PARTICULE », un separateur, un
MOT (positions exactes dans le champ `mot`), puis une suite. Moitie des
documents (`attendu` = `masque`) : le mot est un patronyme INVENTE (syllabes
tirees, aucun nom reel). L'autre moitie (`attendu` = `temoin`) : le mot n'est
pas un nom, par famille :

- `etiquette` : etiquette de formulaire suivie d'une donnee CALCULEE
  (NIR a cle mod 97, RPPS, FINESS et ADELI a cle de Luhn, telephone, courriel
  en `.invalid`, date, adresse fabriquee) ; positions de la donnee dans
  `donnee`. La donnee doit rester masquee ; l'etiquette doit rester lisible ;
- `usage` : mots d'usage du soin et du courrier (Transfert, Bilan...) ;
- `calendrier` : jours et mois ;
- `commune` : noms de communes moyennes (lieux publics) ;
- `etablissement` : mots d'etablissement suivis d'un complement en minuscules ;
- `sigle` : sigles du medico-social en casse de titre (Savs, Ifsi...).

Axe `position` : `meme_ligne` (separateur espace : le motif de P2-456),
`ligne_suivante` (saut de ligne) et `ponctuation` (virgule, deux-points,
point-virgule, tiret). Le scoreur est `score_mot_particule.py`.

Donnees synthetiques uniquement : prenoms et particules generiques, noms de
lieux publics, identifiants calcules. Graine fixe, generation deterministe.

Usage :
    python3 generate_corpus_mot_particule.py --n 480 --seed 42 \\
        --out flou/corpus_flou_mot_particule.jsonl
"""

import argparse
import json
import random

from generate_corpus import (luhn_digit, make_adeli, make_finess, make_nir,
                             make_rpps)

PRENOMS = ["Claire", "Julien", "Marie", "Pierre", "Sophie", "Louis",
           "Hélène", "Marc", "Camille", "Nadia", "Paul", "Léa"]
# Patronymes a particule en capitales : formes generiques (celles des tests de
# P2-456 et quelques autres), aucune personne visee.
PARTICULES = ["LE FORT", "DE FABRE", "DE LA ROCHE", "VAN DER BERG", "DU BOIS",
              "LE GALL", "DES ORMEAUX", "DE LA SALLE", "LE ROUX", "DU PONT"]
PREFIXES = ["", "", "Mme ", "M. ", "Patient : ", "Admise le 3 mars, "]
POSITIONS = ("meme_ligne", "ligne_suivante", "ponctuation")
PONCTUATIONS = [", ", " : ", " ; ", " – "]

# Syllabes des patronymes inventes : tirees, puis assemblees (2 ou 3).
DEBUTS = ["Var", "Bel", "Cor", "Dal", "Fer", "Gal", "Lor", "Mar", "Ner",
          "Pel", "Ros", "Tal", "Ver", "Bru", "Cal"]
MILIEUX = ["ne", "va", "mi", "lo", "ri", "de", "sa", "tu"]
FINS = ["lot", "ard", "ier", "et", "ot", "ane", "ieux", "aud", "on", "elle"]
SUITES_PATRONYME = [" a été admise hier.", " est venue ce matin.",
                    " a appelé le service.", " sort demain.", ""]

USAGE = ["Transfert", "Rapport", "Signé", "Traitement", "Ordonnance", "Bilan",
         "Pavillon", "Pédiatrie", "Alzheimer", "Doliprane", "Consultation",
         "Sortie", "Hospitalisation", "Urgences", "Objet", "Motif", "Suivi",
         "Prescription", "Courrier", "Synthèse"]
SUITES_USAGE = [" prévu demain.", " à revoir.", " du jour.", " en cours.", ""]
CALENDRIER = ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi",
              "Dimanche", "Janvier", "Février", "Mars", "Avril", "Juin",
              "Juillet", "Septembre", "Octobre", "Novembre", "Décembre"]
SUITES_CALENDRIER = [" prochain.", " matin, retour prévu.", " dernier.", ""]
COMMUNES = ["Vesoul", "Dole", "Pontarlier", "Saint-Claude", "Lure", "Gray",
            "Héricourt", "Luxeuil-les-Bains", "Champagnole", "Morteau",
            "Ornans", "Arbois", "Poligny", "Audincourt", "Valdahon"]
SUITES_COMMUNE = [" est sa ville natale.", " pour la consultation.",
                  " le 4 mai.", ""]
ETABLISSEMENTS = ["Atelier", "Institut", "Préfecture", "Tribunal",
                  "Gendarmerie", "Foyer", "Résidence", "Clinique", "Mairie",
                  "Pharmacie"]
SUITES_ETABLISSEMENT = [" de proximité.", " du secteur.", " informé.",
                        " à contacter."]
SIGLES = ["Savs", "Ifsi", "Usld", "Smr", "Esat", "Sessad", "Ssiad", "Cmp",
          "Cattp", "Samsah", "Ehpad", "Itep"]
SUITES_SIGLE = [" de secteur.", " informé.", " à relancer.", ""]

# Etiquettes de formulaire (liste fermee de la fiche P2-467) et leur donnee.
ETIQUETTES = ["Adresse", "Tél", "Téléphone", "Courriel", "Mail", "Date",
              "Né", "Née", "Nir", "Rpps", "Finess", "Adeli", "Ipp", "Service",
              "Lit", "Chambre"]
SERVICES = ["cardiologie", "gériatrie", "psychiatrie adulte", "pneumologie"]
VOIES = ["rue des Lilas", "avenue de la Gare", "chemin du Moulin",
         "place de l'Église"]

TEMOINS = (("etiquette", None, None), ("usage", USAGE, SUITES_USAGE),
           ("calendrier", CALENDRIER, SUITES_CALENDRIER),
           ("commune", COMMUNES, SUITES_COMMUNE),
           ("etablissement", ETABLISSEMENTS, SUITES_ETABLISSEMENT),
           ("sigle", SIGLES, SUITES_SIGLE))
FAMILLES = ("patronyme",) + tuple(f for f, _, _ in TEMOINS)


def patronyme(rng):
    corps = rng.choice(DEBUTS)
    if rng.random() < 0.5:
        corps += rng.choice(MILIEUX)
    return corps + rng.choice(FINS)


def chiffres(rng, n):
    return "".join(rng.choice("0123456789") for _ in range(n))


def date(rng):
    return f"{rng.randrange(1, 29):02d}/{rng.randrange(1, 13):02d}/" \
           f"{rng.randrange(1930, 2005)}"


def donnee(etiquette, prenom, rng):
    """Rend (donnee, type annote ou None). Tout est calcule ou fabrique."""
    if etiquette == "Adresse":
        return (f"{rng.randrange(1, 80)} {rng.choice(VOIES)} "
                f"70{chiffres(rng, 3)} Vesoul", "adresse")
    if etiquette in ("Tél", "Téléphone"):
        num = "0" + rng.choice("67") + chiffres(rng, 8)
        return " ".join(num[i:i + 2] for i in range(0, 10, 2)), "telephone"
    if etiquette in ("Courriel", "Mail"):
        return (f"{prenom.lower().replace('é', 'e').replace('è', 'e')}."
                f"{chiffres(rng, 3)}@exemple.invalid", "email")
    if etiquette in ("Date", "Né", "Née"):
        return date(rng), "date"
    if etiquette == "Nir":
        return make_nir(rng), "nir"
    if etiquette == "Rpps":
        return make_rpps(rng), "rpps"
    if etiquette == "Finess":
        return make_finess(rng), "finess"
    if etiquette == "Adeli":
        return make_adeli(rng), "adeli"
    if etiquette == "Ipp":
        return luhn_digit("00" + chiffres(rng, 7)), None
    if etiquette == "Service":
        return rng.choice(SERVICES), None
    return str(rng.randrange(1, 400)), None  # Lit, Chambre


def construit(n, seed):
    rng = random.Random(f"{seed}-mot-particule")
    docs = []
    for i in range(n):
        attendu = "masque" if i % 2 == 0 else "temoin"
        k = i // 2
        if attendu == "masque":
            famille = "patronyme"
            position = POSITIONS[k % len(POSITIONS)]
        else:
            famille, mots, suites = TEMOINS[k % len(TEMOINS)]
            position = POSITIONS[(k // len(TEMOINS)) % len(POSITIONS)]
        prenom = rng.choice(PRENOMS)
        nom = rng.choice(PARTICULES)
        prefixe = rng.choice(PREFIXES)
        if position == "meme_ligne":
            sep = " "
        elif position == "ligne_suivante":
            sep = "\n"
        else:
            sep = rng.choice(PONCTUATIONS)
        texte = prefixe
        debut_nom = len(texte)
        texte += f"{prenom} {nom}"
        fin_nom = len(texte)
        texte += sep
        entites = [{"type": "nom", "start": debut_nom, "end": fin_nom}]
        doc = {"id": i}
        debut_mot = len(texte)
        if famille == "patronyme":
            mot = patronyme(rng)
            suite = rng.choice(SUITES_PATRONYME)
            texte += mot
            entites.append({"type": "nom", "start": debut_mot,
                            "end": len(texte)})
        elif famille == "etiquette":
            mot = rng.choice(ETIQUETTES)
            valeur, type_valeur = donnee(mot, prenom, rng)
            texte += mot + " "
            debut_donnee = len(texte)
            texte += valeur
            doc["donnee"] = [debut_donnee, len(texte)]
            if type_valeur:
                entites.append({"type": type_valeur, "start": debut_donnee,
                                "end": len(texte)})
            suite = "."
        else:
            mot = rng.choice(mots)
            suite = rng.choice(suites)
            texte += mot
        doc["mot"] = [debut_mot, debut_mot + len(mot)]
        texte += suite + "\nMerci de votre retour."
        doc.update({"text": texte, "entities": entites, "famille": famille,
                    "attendu": attendu, "position": position})
        docs.append(doc)
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--n", type=int, default=480)
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", default="corpus_flou_mot_particule.jsonl")
    a = p.parse_args()
    docs = construit(a.n, a.seed)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    temoins = sum(d["attendu"] == "temoin" for d in docs)
    print(f"{a.out} : {len(docs)} documents, {len(docs) - temoins} "
          f"patronymes à masquer, {temoins} témoins")


if __name__ == "__main__":
    main()
