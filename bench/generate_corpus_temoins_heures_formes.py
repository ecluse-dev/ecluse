#!/usr/bin/env python3
"""P2-1631 : témoins de l'option « heures » rangés par forme, et vraies heures (100 % synthétique).

Écrit avant toute mesure et avant d'ouvrir le détecteur d'heures. Aucun réglage
ne doit être fait sur ces phrases. Dans les vraies heures, chaque valeur est
entre accolades ; elles sont retirées à l'export.
"""
import argparse, json, re

TEMOINS = {}

# Durées.
TEMOINS["temoin_duree_heure"] = """
La formation a duré 7 h au total.
Comptez 2h pour le montage du meuble.
Il a dormi 5 heures cette nuit.
Le trajet prend environ 3 h en voiture.
Une sieste de 1h l'a bien reposé.
Perfusion passée en 4 heures sans incident.
La réunion s'est étirée sur 3h.
Nous avons attendu près de 6 h aux urgences.
Le contrat prévoit 35 h par semaine.
Prévoyez 1 h 30 pour l'entretien.
Le film dure 2h15.
Encore 12 h de garde et je pars en congé.
La batterie tient 9 heures en usage normal.
Surveillance rapprochée pendant 24 h après la chute.
Il reste à jeun depuis 8 heures.
Autorisation de sortie accordée pour 4 h.
La visite guidée occupe 2 heures.
Compter entre 3 et 5 heures de séchage.
Le bilan sera disponible sous 48 h.
La cuisson demande 1 h à feu doux.
Elle cumule 112 h de récupération.
Un délai de 72 h s'applique avant la réponse.
Le pansement peut rester en place 24 heures.
La panne a immobilisé le service durant 5 h.
Module e-learning de 14 h à valider avant juin.
La marche jusqu'au parc prend 1h.
Il travaille 10h d'affilée le samedi.
Temps de pause cumulé : 2 h 40 sur la semaine.
Le vol Paris-Montréal dure 7 h 50.
Restriction hydrique maintenue 36 h.
"""

# Doses et posologies.
TEMOINS["temoin_dose_heure"] = """
Paracétamol 1 g toutes les 6 h si douleur.
Antalgique à renouveler toutes les 8 heures.
Respecter 4 h entre deux prises.
Un comprimé toutes les 4 à 6 heures.
Débit de la pompe : 2 mL/h à surveiller.
Oxygène 2 L/min pendant 12 h.
Insuline lente : une injection par 24 h.
Ne pas dépasser 4 g par 24 h.
Antibiotique 2 fois par jour, à 12 h d'intervalle.
Patch à changer toutes les 72 h.
Prendre le sachet 1 h avant le repas.
À distance de 2 h des autres médicaments.
Nébulisation toutes les 4h en phase aiguë.
Hydratation : 80 mL/h sur 6 h.
Collyre : 1 goutte toutes les 2 heures le premier jour.
Glycémie à recontrôler 2 h après le repas.
Effet attendu en 1 à 2 heures.
La dose peut être répétée après 6 heures.
Morphine : interdose possible toutes les 1 h, maximum 6.
Alimentation entérale sur 16 h.
Retrait du patch après 12 heures de pose.
Contention levée et revue toutes les 2 h.
Changement de position toutes les 3 heures.
Demi-vie d'environ 15 h.
Transfusion à passer en moins de 2 h.
Anticoagulant : reprise 24 h après le geste.
Jeûne de 6 h avant l'anesthésie.
Sachet à diluer, à boire dans les 3 h.
Aérosol de 15 min toutes les 8h.
Surveillance des constantes toutes les 4 h.
"""

# Horaires de service (cycles, temps de travail), sans heure d'horloge.
TEMOINS["temoin_service_heure"] = """
Le service tourne en 12 h depuis janvier.
Les postes de 10 h ne conviennent pas à tous.
Cycle en 3 x 8 h maintenu à l'atelier.
Passage aux 4 jours de 8h45 envisagé.
Les 7 h de nuit supplémentaires sont payées.
Roulement en 7h30 pour les aides-soignants.
Base horaire : 151,67 h mensuelles.
Planning en 2 x 12 h le week-end.
Il manque 3 h sur son compteur.
Les agents en 10h finissent plus tard.
Forfait de 1 607 h annuelles.
Temps partiel à 28 h hebdomadaires.
La nuit compte 10 heures de travail effectif.
Amplitude maximale : 13 h par jour.
Repos quotidien minimal de 11 h.
Chaque agent doit 2 h de réunion par mois.
La coupure de 3 h reste mal acceptée.
Les 35h sont annualisées.
Grille en 7 h 36 par jour avec RTT.
Heures supplémentaires : 6 h à récupérer.
"""

# Numéros, codes, références.
TEMOINS["temoin_numero_heure"] = """
Chambre 12H au deuxième étage.
Salle 3 h de l'aile ouest.
Référence dossier 14H-2231.
Casier 7h attribué au stagiaire.
Vaccin contre la grippe H1N1 noté au carnet.
Bâtiment 2H, porte vitrée.
Article 8 h) du règlement intérieur.
Le code porte est 1945.
Poste téléphonique 1830 pour la lingerie.
Lot 22H411 retiré de la pharmacie.
Place de parking 10 H réservée.
Formulaire 15h à remettre au secrétariat : voir intitulé « 15h bis ».
Immatriculation interne 4H12 du fauteuil.
Norme ISO 13485 affichée.
Matricule 08H55A sur le badge.
"""

# Ratios, scores, versions, renvois.
TEMOINS["temoin_ratio_heure"] = """
Score de Glasgow noté 14:15 sur la grille d'essai.
Ratio 1:10 entre soignants et résidents.
Dilution au 1:25 pour la solution.
Le match s'est terminé 18:12.
Logiciel passé en version 10:30 hier soir, selon le fichier.
Voir Jean 3:16 sur l'affiche de la chapelle.
Échelle du plan 1:50.
Résultat 21:19 au tournoi de tennis de table.
Rapport 16:9 pour l'écran de la salle.
Chapitre 4:12 du manuel qualité.
Indice affiché 15:40 sur l'appareil.
Proportion 2:1 de compressions.
Titre au 1:80, résultat négatif.
Format 4:3 sur l'ancien projecteur.
Le vote a donné 12:08 au premier tour.
"""

HEURES = {}
HEURES["vraies_heure"] = """
Lever à {7h} ce matin.
La visite du médecin est prévue à {10 h 30}.
Chute retrouvée vers {3h15} par la veilleuse.
Rendez-vous le lundi à {14 heures}.
Transmissions à {13h45} en salle de soins.
Prise en charge à partir de {8 h} jeudi.
Elle a appelé à {22:40} hier.
Départ prévu à {9h05} précises.
Glycémie de {6h} : 1,12 g/L.
Repas servi à {12h00} en salle.
Le transport arrive vers {16 h}.
Réunion de {14h} à {16h} mardi.
Coucher à {21 h 15} sans difficulté.
Appel du SAMU à {02:10}.
Pansement refait ce matin à {11h}.
Il sera là dès {7 h 45}.
La pharmacie ferme à {19 h}.
Douleur signalée à {4 heures} du matin.
Poste du soir : {13h30} - {21h00}.
Heure de sortie : {17:05}.
Traitement donné à {8h}, pris sans opposition.
L'ambulance est partie à {15h20}.
Agitation entre {18h} et {20h}.
Consultation confirmée à {9:30}.
Il faut être à jeun à partir de {minuit}.
Entretien fixé au 4 mars à {10h}.
Admission enregistrée à {11 h 50}.
Réveil à {5h30}, raccompagnée au lit.
La kiné passe avant {12 h}.
Surveillance reprise à {23h}.
Famille attendue vers {15 h 30}.
Atelier de {10 h} à {11 h 30} au salon.
Injection du soir faite à {19h30}.
Fièvre à 38,9 relevée à {1h}.
Le bus repart à {17h45}.
Coiffeur prévu jeudi à {14h15}.
Selles notées à {6 h 20}.
Sonnette actionnée à {0h35}.
Fin de perfusion à {18 heures}.
La directrice reçoit à {16h}.
"""

def lignes():
    for famille, bloc in TEMOINS.items():
        for l in bloc.strip().splitlines():
            yield {"text": l, "famille": famille}
    for famille, bloc in HEURES.items():
        for l in bloc.strip().splitlines():
            valeurs = [v for v in re.findall(r"\{([^}]*)\}", l) if v != "minuit"]
            yield {"text": re.sub(r"[{}]", "", l), "famille": famille, "valeurs": valeurs}

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", required=True)
    a = p.parse_args()
    with open(a.out, "w", encoding="utf-8") as f:
        docs = list(lignes())
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    print(f"{len(docs)} lignes écrites")
