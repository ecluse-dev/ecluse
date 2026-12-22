#!/usr/bin/env python3
"""Corpus de décision du NER local (P2-892).

Les situations, les noms et les adresses ont été écrits sans lire les
détecteurs, les listes de prénoms ni les autres générateurs : un corpus
calqué sur ce qu'Écluse sait déjà reconnaître ne pourrait montrer aucun
gain d'un modèle. Tout est synthétique.

Chaque gabarit existe en deux versions : avec personnes (annotées `nom` et
`adresse`) et témoin, où les mêmes emplacements reçoivent des désignations
génériques. Le témoin garde ainsi le style et la taille.

    python3 bench/generate_corpus_decision_ner.py --n 400 --seed 42 \
        --out-dir bench/flou

Ne pas retoucher ce fichier après la première mesure : son empreinte est
écrite dans `agent/specs/P2-892.md`.
"""
import argparse
import hashlib
import json
import random
import re
from pathlib import Path

FEMININS = [
    "Aïssatou", "Maëlys", "Ngoc Anh", "Ilinca", "Soraya", "Perrine", "Yasmine",
    "Agnieszka", "Oriane", "Mariam", "Zélie", "Thanh Mai", "Philippine",
    "Rokhaya", "Ludivine", "Hawa", "Bérengère", "Svitlana", "Noor",
    "Capucine", "Anne-Sophie", "Marie-Ange", "Lou-Ann", "Fatou Binta",
    "Ghislaine", "Sandrine", "Nathalie", "Iman",
]
MASCULINS = [
    "Mamadou", "Gwendal", "Rezak", "Tiago", "Anselme", "Bogdan", "Youssouf",
    "Enguerrand", "Minh Khôi", "Lazare", "Abdoulaye", "Corentin", "Dariusz",
    "Elouan", "Sékou", "Florimond", "Arsène", "Ramzi", "Jean-Baptiste",
    "Pierre-Yves", "Mohamed-Amine", "Loïc", "Gaétan", "Ousmane", "Thierry",
    "Valentin", "Nils", "Kacper",
]
PATRONYMES = [
    "Ndiaye", "Kowalczyk", "Le Goff", "Vasseur", "Benkacem", "Ferreira",
    "Trân", "Quilichini", "Aubertin", "Diabaté", "Van der Meulen", "Oszvald",
    "Perrot-Minot", "Delacroix-Vial", "Haddouche", "Zamfir", "Lhomme",
    "Petitjean", "Roy", "Blanc", "Fontaine", "Marchal", "Boisseau",
    "Courtebraye", "Vuillemenot", "Sanogo", "Iturbe", "Grosperrin",
    "El Amrani", "De Sousa", "Saint-Aubin", "Morel-Lacombe", "Pham",
    "Yildiz", "Camara", "Jacquot", "Brischoux", "N'Guessan", "Mauvais",
    "Poulain", "Chevalier", "Berger",
]
SURNOMS = [
    "Titou", "Nanou", "Mimi", "Dédé", "Zouzou", "Fanfan", "Babeth", "Momo",
    "Kiki", "Loulou", "Juju", "Pépé Lu", "Sissi", "Tonio",
]
VOIES = [
    "rue des Tanneurs", "rue du Lavoir Saint-Jean", "avenue des Cerisiers",
    "impasse du Puits Salé", "chemin de la Combe aux Loups", "allée Bel-Air",
    "route des Essarts", "place du Champ de Foire", "boulevard des Alouettes",
    "faubourg des Vignerons", "passage de la Tuilerie", "rue Haute",
    "grande rue", "sentier des Noisetiers", "cité des Forges",
    "quai de la Vieille Écluse", "rue du 8-Mai",
]
LIEUX_DITS = [
    "lieu-dit La Grange Rouge", "lieu-dit Les Quatre Vents",
    "hameau de la Fontaine Ronde", "ferme des Longs Prés",
    "lieu-dit Sous la Roche", "hameau du Bas des Frênes",
]
COMMUNES = [
    ("25000", "Besançon"), ("39100", "Dole"), ("70000", "Vesoul"),
    ("90000", "Belfort"), ("25200", "Montbéliard"), ("39000", "Lons-le-Saunier"),
    ("25300", "Pontarlier"), ("70200", "Lure"), ("71100", "Chalon-sur-Saône"),
    ("25960", "Val-Martinet"), ("39290", "Saint-Aubrin-le-Haut"),
    ("70180", "Courcelle-les-Ormes"),
]

# Chaque gabarit : (famille, genre, texte). {A} {B} {C} : première mention ;
# {a} {b} {c} : reprise ; {AD} {AD2} : adresse.
GABARITS = [
    # Santé
    ("sante", "transmission", "Relève de nuit, aile ouest.\n{A} : sommeil haché, deux levers vers 3 h, réassurance efficace. Surveiller l'hydratation.\n{B} a refusé le traitement du soir puis l'a accepté après discussion. Revoir {a} au petit-déjeuner."),
    ("sante", "transmission", "Transmissions du matin\n- {A} : pansement refait, plaie propre.\n- {B} : glycémie 1,42 g/L, collation donnée.\n- {C} : chute sans gravité dans le couloir, constantes stables. Famille à prévenir pour {c}."),
    ("sante", "courrier", "Cher confrère,\nJe vous adresse {A}, domicile : {AD}, pour avis sur des troubles de la marche apparus depuis l'automne. Le bilan biologique est sans particularité.\nBien confraternellement."),
    ("sante", "courrier", "Objet : sortie d'hospitalisation\n{A} regagne son domicile lundi, au {AD}. Passage infirmier matin et soir. La personne de confiance désignée est {B}, à joindre avant le départ."),
    ("sante", "mail", "Bonjour,\npeux-tu avancer le rendez-vous avec {A} ? Son proche, {B}, ne peut venir que le mardi.\nMerci,\n{C}"),
    ("sante", "mail", "Salut,\nl'ambulance n'a pas trouvé l'entrée hier. Pour {A}, l'adresse exacte est {AD}, porte de derrière. Tu peux mettre à jour la fiche ?\n{B}"),
    ("sante", "reunion", "Synthèse pluridisciplinaire du jeudi.\nPrésents : {B}, {C}, l'ergothérapeute.\nSituation examinée : {A}. Projet de retour à domicile jugé possible avec aide. {a} souhaite garder son chat."),
    ("sante", "planning", "Planning consultations\n08h30 {A}\n09h15 {B}\n10h00 pause\n10h15 {C}\nRemplaçant du jour : voir le secrétariat."),
    ("sante", "planning", "Tournée à domicile, mercredi.\n1) {A}, {AD}\n2) {B}, {AD2}\nPrévoir le matériel de prélèvement pour le premier passage."),
    # Médico-social
    ("medico_social", "transmission", "Cahier de liaison, foyer.\nSoirée calme. {A} a participé à la préparation du repas. Petite dispute avec {B} au sujet de la télévision, réglée sans intervention. {a} s'est couché tôt."),
    ("medico_social", "transmission", "Note d'atelier : {A} a terminé la série de cartons avant la pause. Fatigue visible l'après-midi. En parler avec {B}, qui suit le projet."),
    ("medico_social", "courrier", "Madame, Monsieur,\nvotre proche {A} participera au séjour adapté du printemps. Merci de retourner l'autorisation signée. Nous l'envoyons à l'adresse connue : {AD}.\n{B}, coordination des séjours"),
    ("medico_social", "courrier", "À l'attention de la maison départementale.\nDemande de renouvellement d'orientation concernant {A}, résidant {AD}. Le représentant légal, {B}, a donné son accord."),
    ("medico_social", "mail", "Coucou l'équipe,\n{A} rentre du week-end chez {B} dimanche vers 18 h et non lundi. Qui est de service ?\nBonne soirée, {C}"),
    ("medico_social", "mail", "Bonjour,\nle taxi doit prendre {A} devant le {AD} à 7 h 45. Le chauffeur habituel est absent, merci de prévenir {a}."),
    ("medico_social", "reunion", "Réunion de projet personnalisé\nPersonne concernée : {A}\nRéférence éducative : {B}\nPoints : autonomie dans les transports, budget, visites chez {C}. Objectif revu dans six mois."),
    ("medico_social", "planning", "Ateliers de la semaine\nLundi jardin : {A}, {B}\nMardi cuisine : {C}\nJeudi piscine : {a} et {b}\nEncadrement à confirmer."),
    ("medico_social", "planning", "Accompagnements véhicule\n9 h {A} (dentiste)\n14 h {B}, retour vers {AD}\nPenser au plein avant vendredi."),
    # Juridique
    ("juridique", "courrier", "Maître,\nje vous confirme que {A}, demeurant {AD}, entend contester le congé délivré par {B}. Les pièces suivent sous huitaine."),
    ("juridique", "courrier", "Mise en demeure\nDestinataire : {A}\n{AD}\nMalgré nos relances, la somme due reste impayée. À défaut de règlement sous quinze jours, {B} saisira le tribunal."),
    ("juridique", "mail", "Bonjour,\nl'audience dans le dossier {a} contre {b} est renvoyée au mois prochain. Peux-tu prévenir le client, {A} ? La partie adverse reste {B}."),
    ("juridique", "mail", "Note rapide : {A} a appelé, très inquiet de la visite d'huissier prévue au {AD}. Je propose de {B} rappeler demain, qu'en dis-tu ?"),
    ("juridique", "reunion", "Compte rendu d'entretien au cabinet.\nReçu : {A}. Objet : succession. Les héritiers cités sont {B} et {C}. Le bien principal se trouve {AD}."),
    ("juridique", "reunion", "Médiation, deuxième séance.\nParties : {A} ; {B}.\n{a} accepte un échéancier. {b} demande un délai de réflexion avant signature."),
    ("juridique", "planning", "Agenda de l'étude\nlundi 10 h signature {A} / {B}\nmardi 15 h rendez-vous {C}\nvendredi : rédaction des actes en attente."),
    ("juridique", "transmission", "Passation de dossiers avant congés.\n{A} : conclusions à déposer avant le 15.\n{B} : attendre l'expertise.\n{C} : facture envoyée, relancer si silence."),
    ("juridique", "courrier", "Attestation\nJe soussigné {A} certifie héberger à titre gratuit {B} à mon domicile, {AD}, depuis le début de l'année."),
    # RH
    ("rh", "courrier", "Objet : convocation à un entretien\n{A}\n{AD}\nNous vous prions de vous présenter au bureau du personnel mardi à 11 h. Vous pouvez être accompagné.\n{B}, direction des ressources humaines"),
    ("rh", "courrier", "Suite à votre candidature, nous avons le plaisir de retenir {A} pour le poste d'agent polyvalent. Le contrat sera adressé au {AD}."),
    ("rh", "mail", "Bonjour à tous,\n{A} rejoint l'équipe lundi. Son binôme sera {B}. Merci de préparer le badge et le casier.\n{C}"),
    ("rh", "mail", "Peux-tu vérifier les heures supplémentaires du mois ? Il y a un écart sur la ligne {a} et un autre sur {b}. Les intéressés, {A} et {B}, ont écrit."),
    ("rh", "reunion", "Comité d'équipe\nAnimation : {A}\nSecrétariat : {B}\nLes congés d'été sont validés. {C} signale un problème de vestiaire. {a} reviendra vers les agents en juin."),
    ("rh", "reunion", "Entretien annuel de {a} mené par {b}.\nBilan positif sur l'accueil du public. Souhait de formation. {A} vise un passage à temps plein ; {B} transmettra."),
    ("rh", "planning", "Roulement du week-end\nSam. matin : {A} / {B}\nSam. après-midi : {C}\nDim. : {a}, astreinte {b}\nTout échange doit être signalé."),
    ("rh", "planning", "Demandes de congés à arbitrer\n{A} : du 3 au 14 août\n{B} : semaine 33\n{C} : un vendredi sur deux\nRéponse attendue avant la fin du mois."),
    ("rh", "transmission", "Passage de consignes au nouveau responsable.\n{A} connaît la chaufferie ; les clés sont chez {B}. En cas de panne la nuit, se rendre au {AD} chez {C}, qui garde le double."),
    ("rh", "transmission", "Arrêt prolongé : {A} ne reprendra pas avant mars. Courrier à envoyer au {AD}. {B} assure l'intérim du secteur."),
]

GENERIQUES = {
    "A": ["la personne concernée", "le premier dossier", "un usager du service", "l'agent du poste 1"],
    "B": ["le service référent", "le second dossier", "un membre du groupe", "l'agent du poste 2"],
    "C": ["la coordination", "le dossier suivant", "un autre participant", "l'agent du poste 3"],
    "a": ["la personne", "ce dossier", "l'intéressé"],
    "b": ["le service", "cet autre dossier", "le référent"],
    "c": ["la coordination", "ce point", "l'équipe"],
    "AD": ["l'entrée principale du bâtiment administratif", "la salle polyvalente du rez-de-chaussée"],
    "AD2": ["l'accueil du second bâtiment, côté parking", "le local technique près de la cour"],
}

FORMES = [
    "civ_nom", "civ_prenom_nom", "prenom_nom", "NOM_prenom", "nom_virgule",
    "prenom", "nom_seul", "surnom", "prenom_dit", "initiale",
]


def personne(rng):
    feminin = rng.random() < 0.5
    p = {
        "civ": rng.choice(["Mme", "Madame"] if feminin else ["M.", "Monsieur", "Mr"]),
        "prenom": rng.choice(FEMININS if feminin else MASCULINS),
        "nom": rng.choice(PATRONYMES),
        "surnom": rng.choice(SURNOMS),
    }
    if rng.random() < 0.08:  # double nom de famille
        p["nom"] += " " + rng.choice(PATRONYMES)
    return p


def forme(p, f):
    civ, pre, nom, sur = p["civ"], p["prenom"], p["nom"], p["surnom"]
    return {
        "civ_nom": f"{civ} {nom}",
        "civ_prenom_nom": f"{civ} {pre} {nom}",
        "prenom_nom": f"{pre} {nom}",
        "NOM_prenom": f"{nom.upper()} {pre}",
        "nom_virgule": f"{nom}, {pre}",
        "prenom": pre,
        "nom_seul": nom,
        "surnom": sur,
        "prenom_dit": f"{pre} dit « {sur} »",
        "initiale": f"{pre[0]}. {nom}",
    }[f]


def reprise(p, rng):
    return forme(p, rng.choice(["civ_nom", "prenom", "nom_seul", "surnom"]))


def adresse(rng):
    cp, ville = rng.choice(COMMUNES)
    num = str(rng.randint(1, 148)) + rng.choice(["", "", "", " bis", " ter"])
    voie = rng.choice(VOIES)
    return rng.choice([
        f"{num} {voie}, {cp} {ville}",
        f"{num}, {voie} à {ville}",
        f"{num} {voie}",
        f"{rng.choice(LIEUX_DITS)}, {cp} {ville}",
        f"résidence Les Charmilles, bât. {rng.choice('ABCD')}, {num} {voie}, {cp} {ville}",
        f"{num} {voie}\n{cp} {ville.upper()}",
    ])


def document(gabarit, rng, temoin):
    """Assemble le texte et relève les offsets au fil de l'écriture."""
    personnes = {c: personne(rng) for c in "abc"}
    texte, entites = "", []
    for i, morceau in enumerate(re.split(r"\{(AD2|AD|[ABCabc])\}", gabarit)):
        if i % 2 == 0:
            texte += morceau
            continue
        if temoin:
            texte += rng.choice(GENERIQUES[morceau])
            continue
        if morceau.startswith("AD"):
            type_, valeur = "adresse", adresse(rng)
        elif morceau.isupper():
            type_ = "nom"
            valeur = forme(personnes[morceau.lower()], rng.choice(FORMES))
        else:
            type_, valeur = "nom", reprise(personnes[morceau], rng)
        entites.append({"type": type_, "start": len(texte),
                        "end": len(texte) + len(valeur)})
        texte += valeur
    return texte, entites


def generer(n, seed, temoin=False):
    # Même graine pour les deux versions : le document i suit le même gabarit.
    ordre = random.Random(seed)
    indices = [i % len(GABARITS) for i in range(n)]
    ordre.shuffle(indices)
    rng = random.Random(f"{seed}-{'temoin' if temoin else 'personnes'}")
    docs = []
    for i, k in enumerate(indices):
        famille, genre, gabarit = GABARITS[k]
        texte, entites = document(gabarit, rng, temoin)
        docs.append({"id": i, "famille": famille, "genre": genre,
                     "gabarit": k, "text": texte, "entities": entites})
    return docs


def ecrire(docs, chemin):
    contenu = "".join(json.dumps(d, ensure_ascii=False) + "\n" for d in docs)
    chemin.write_bytes(contenu.encode("utf-8"))
    return hashlib.sha256(contenu.encode("utf-8")).hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--n", type=int, default=400)
    ap.add_argument("--seed", type=int, default=42,
                    help="42 : décision ; 7 : réglage")
    ap.add_argument("--out-dir", default="bench/flou")
    args = ap.parse_args()
    dossier = Path(args.out_dir)
    dossier.mkdir(parents=True, exist_ok=True)
    for nom, temoin in (("decision", False), ("decision_temoin", True)):
        chemin = dossier / f"corpus_{nom}_{args.seed}.jsonl"
        print(ecrire(generer(args.n, args.seed, temoin), chemin), chemin)


if __name__ == "__main__":
    main()
