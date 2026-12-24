#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Corpus témoin aveugle (communes / pays), 100 % synthétique, écrit à la main.

Dans les blocs, « @nom » ouvre une forme ; chaque autre ligne est une phrase ;
les valeurs attendues sont entre accolades (retirées du texte produit).
Conventions : la préposition et le code postal restent hors de la valeur ;
l'article fait partie du nom de commune s'il est écrit tel quel (« à {La
Rochelle} ») et reste dehors s'il est contracté (« au {Russey} »). Pour les
pays, l'article reste toujours hors de la valeur.
"""

import argparse
import collections
import json
import re

COMMUNES = """
@preposition
Le résident a longtemps vécu à {Besançon} avant son entrée dans le service.
Sa fille habite à {Pontarlier} et passe le dimanche.
La visite à domicile à {Morteau} est reportée à jeudi.
Il faudra organiser le transport jusqu'à {Vesoul} pour la consultation.
Madame a été institutrice à {Maîche} pendant trente ans.
Le stagiaire fait le trajet depuis {Belfort} chaque matin.
Son frère arrive de {Dole} en fin d'après-midi.
La tournée de l'après-midi part vers {Ornans} dès quatorze heures.
Le colis a été expédié depuis {Montbéliard} lundi dernier.
Nous cherchons un remplaçant près de {Baume-les-Dames}.
Le véhicule de service est tombé en panne sur {Valdahon}.
La commune de {Saint-Vit} met une salle à notre disposition.
Le dossier d'aide sociale doit être déposé à la mairie de {Poligny}.
Le patient est originaire de {Champagnole}.
Une place en accueil de jour se libère à {Lons-le-Saunier}.
La famille a déménagé à {Arbois} au printemps.
L'ergothérapeute interviendra à {Salins-les-Bains} mercredi.
Elle souhaite retourner vivre près d'{Audincourt}.
Il est né à {Gray} et y a fait toute sa scolarité.
La candidate réside à {Héricourt} et dispose d'un véhicule.
Le portage des repas s'arrête à la sortie de {Lure}.
Merci de prévoir le taxi au départ de {Luxeuil-les-Bains}.
Les obsèques auront lieu à {Saint-Claude} vendredi matin.
Mon collègue est en formation à {Dijon} toute la semaine.
Le siège de la mutuelle se trouve à {Lyon}.
Son neveu travaille à {Nancy} depuis deux ans.
Elle a été transférée de {Mulhouse} par ambulance.
Le colloque sur la bientraitance se tient à {Colmar} cette année.
Il rentre d'un séjour chez sa sœur à {Annecy}.
Ses enfants vivent entre {Mâcon} et {Beaune}.
La navette relie {Sochaux} à {Valentigney} deux fois par jour.
Il a quitté {Delle} pour s'installer à {Giromagny}.
Le secteur d'intervention s'étend de {Seloncourt} à {Mandeure}.
La demande de logement concerne la commune d'{Exincourt}.
Nous avons reçu un appel de la mairie de {Bethoncourt}.
L'aide à domicile refuse les trajets vers {Danjoutin} le soir.
Je serai à {Offemont} en début de matinée.
Le kinésithérapeute de {Valdoie} ne prend plus de nouveaux patients.
La pharmacie de garde est à {Bavilliers} ce week-end.
Sa carte grise porte encore l'adresse de {Beaucourt}.
Le jardin thérapeutique a reçu des plants venus de {Fougerolles-Saint-Valbert}.
La salariée demande une mutation vers {Champlitte}.
La famille d'accueil est installée à {Tavaux}.
Le bénévole vient en bus depuis {Moirans-en-Montagne}.
Une réunion de coordination est prévue à {Orgelet} le mois prochain.
Il évoque souvent son enfance à {Saint-Amour}.
Le fauteuil roulant sera livré à {Sellières}.
Madame possède toujours une maison à {La Rochelle}.
Son fils navigue depuis {Le Havre}.
La conseillère en insertion se rend à {La Roche-sur-Yon}.
Le résident parle beaucoup de son apprentissage à {Le Mans}.
Ils ont passé leurs vacances près des {Sables-d'Olonne}.
Le séjour adapté se déroulera à {La Baule-Escoublac}.
La famille vient du {Russey} une fois par mois.
L'infirmière passe au {Valdahon} avant midi.
Son ancien employeur était installé aux {Fins}.
Le chalet du séjour de répit est situé aux {Rousses}.
Il a tenu une boulangerie à {L'Isle-sur-le-Doubs}.
Sa mère est hébergée à {Pont-de-Roide-Vermondans}.
Le remplacement à {Port-sur-Saône} démarre lundi.
La cadre de nuit habite à {Saint-Loup-sur-Semouse}.
Le traiteur vient de {Chalon-sur-Saône}.
La prochaine session aura lieu à {Villefranche-sur-Saône}.
Il a navigué comme cuisinier avant de revenir à {Boulogne-sur-Mer}.
Sa correspondante écrit depuis {Saint-Malo}.
La retraitée a longtemps tenu un commerce à {Saint-Étienne}.
Le pèlerinage partait du {Puy-en-Velay}.
L'entretien de recrutement se fera en visio depuis {Aix-en-Provence}.
Nous orientons le jeune vers un atelier à {Saint-Dié-des-Vosges}.
Le courrier est revenu de {Bourg-en-Bresse} avec la mention absent.
Il se rend à {Épinal} pour voir son avocat.
La sortie au marché de {Mouchard} a beaucoup plu.
Le dépôt de linge se fait désormais à {Rioz}.
Une aide-soignante de {Marnay} rejoint l'équipe.
Le portail famille est ouvert aux habitants de {Jussey}.
La consultation mémoire la plus proche est à {Clerval}.
Elle a fait ses courses à {Saône} ce matin.
Le médecin traitant exerce à {Thise}.
Son logement d'{École-Valentin} a été adapté.
Le rendez-vous chez l'opticien à {Morez} est confirmé.
Les travaux à {Rougemont} bloquent la tournée.
@code_postal
Adresse de facturation : 12 rue des Lilas, 25000 {Besançon}.
Courrier à envoyer au 3 impasse du Verger, 25300 {Pontarlier}.
Domicile déclaré : 8 chemin des Prés, 25500 {Morteau}.
Elle demeure 41 grande rue, 70000 {Vesoul}.
Nouvelle adresse du salarié : 5 rue du Stade, 90000 {Belfort}.
Merci de livrer au 17 avenue des Tilleuls, 39100 {Dole}.
Son adresse reste 2 place de l'Église, 25290 {Ornans}.
25200 {Montbéliard} est bien le code indiqué sur sa fiche.
Personne à prévenir domiciliée 25110 {Baume-les-Dames}.
Bulletin de paie retourné : 6 rue Haute, 39000 {Lons-le-Saunier}.
Le tuteur reçoit son courrier au 9 rue Basse, 39800 {Poligny}.
Envoyer l'attestation à 14 route de la Gare, 39300 {Champagnole}.
La convocation part au 27 rue des Sapins, 39200 {Saint-Claude}.
Résidence principale : 4 rue du Lavoir, 70300 {Luxeuil-les-Bains}.
Code postal et ville : 70200 {Lure}.
Son fils habite 11 rue des Écoles, 70100 {Gray}.
L'ambulance doit se présenter au 33 rue Neuve, 70400 {Héricourt}.
Facture adressée à 1 allée des Charmes, 25400 {Audincourt}.
Le dossier mentionne 7 rue de la Fontaine, 25120 {Maîche}.
Avis d'imposition reçu au 19 rue du Moulin, 25800 {Valdahon}.
Retour du pli : 10 rue des Vignes, 39600 {Arbois}.
Pour la livraison du lit : 22 rue du Château, 39110 {Salins-les-Bains}.
Le bénévole loge au 15 rue de la Forêt, 25410 {Saint-Vit}.
Référent familial : 3 rue des Acacias, 90100 {Delle}.
Adresse temporaire chez sa nièce, 90200 {Giromagny}.
Contrat à renvoyer au 28 rue du Canal, 25700 {Valentigney}.
La demande vient du 44 rue Pasteur, 25230 {Seloncourt}.
Ancienne adresse : 6 rue des Roses, 25150 {Pont-de-Roide-Vermondans}.
Notre fournisseur est au 2 zone artisanale, 70190 {Rioz}.
Accusé de réception signé à 70170 {Port-sur-Saône}.
Elle a indiqué 25250 {L'Isle-sur-le-Doubs} sur le formulaire.
Boîte aux lettres au nom du couple, 25210 {Le Russey}.
Taxi à commander pour le 8 rue du Coteau, 25130 {Villers-le-Lac}.
Retraité installé au 5 chemin Vert, 39220 {Les Rousses}.
Le relevé part au 13 rue des Frères, 25500 {Les Fins}.
Organisme de formation domicilié 21000 {Dijon}.
Avocat de la famille : 50 rue de la Liberté, 54000 {Nancy}.
Envoi recommandé vers 68100 {Mulhouse} ce matin.
Cabinet comptable au 16 quai des Arts, 69001 {Lyon}.
Sa sœur est joignable par courrier, 74000 {Annecy}.
Le colis repart vers 17000 {La Rochelle}.
Ayant droit résidant au 4 rue du Port, 76600 {Le Havre}.
Pièce manquante à réclamer à 72000 {Le Mans}.
Nouvelle domiciliation : 85100 {Les Sables-d'Olonne}.
Courrier de la caisse reçu de 71100 {Chalon-sur-Saône}.
La fiche indique 62200 {Boulogne-sur-Mer} comme lieu de résidence.
Le devis du transporteur vient de 01000 {Bourg-en-Bresse}.
Attestation demandée à 88100 {Saint-Dié-des-Vosges}.
Sa marraine réside 7 rue des Glycines, 42000 {Saint-Étienne}.
Joindre le justificatif de domicile à 70800 {Saint-Loup-sur-Semouse}.
@sans_preposition
{Besançon} : deux visites à programmer cette semaine.
{Pontarlier}, {Morteau} : tournée assurée par la même aide à domicile.
Secteur {Vesoul} : un poste d'infirmière reste vacant.
Antenne {Belfort} fermée le vendredi après-midi.
La résidente habite {Audincourt} depuis son veuvage.
Il habite {Dole} et n'a pas le permis.
Équipe mobile {Montbéliard} en sous-effectif.
Le salarié a quitté {Ornans} l'an dernier.
Points de ramassage : {Saint-Vit}, {École-Valentin}.
{Lons-le-Saunier} sera le prochain site à basculer sur le logiciel.
Planning du secteur {Gray} à revoir.
La famille a choisi {Arbois} pour se rapprocher des grands-parents.
Zone couverte : {Champagnole} et alentours.
Antenne {Saint-Claude} - compte rendu de la réunion d'équipe.
Astreinte {Héricourt} : voir le classeur bleu.
Permanence {Lure} assurée par téléphone.
{Maîche} reste difficile d'accès en hiver.
L'usager regrette {Poligny}, son village de toujours.
Ville de naissance : {Saint-Amour}.
Lieu de résidence : {Luxeuil-les-Bains}.
Domicile : {Baume-les-Dames}, maison de plain-pied.
Nos deux véhicules couvrent {Sochaux}, {Exincourt} et le reste du pays.
Tournée 3, {Grand-Charmont}, départ à sept heures.
Secteur {Delle} rattaché provisoirement à notre service.
La nouvelle recrue connaît bien {Giromagny}.
{Le Russey} et les hameaux voisins sont couverts le mardi.
{La Rochelle} lui manque beaucoup, dit-elle.
{Les Rousses} : séjour confirmé pour huit personnes.
Antenne {La Roche-sur-Yon} en copie de ce message.
Objet : ouverture d'une antenne, {Valdahon}.
{L'Isle-sur-le-Doubs} : la mairie confirme le prêt de la salle.
Destination retenue par le conseil de la vie sociale : {Salins-les-Bains}.
Secteur {Port-sur-Saône} à répartir entre les deux équipes.
La patiente a habité {Saint-Étienne} puis {Le Puy-en-Velay}.
Communes desservies : {Thise}, {Saône}.
Astreinte {Pont-de-Roide-Vermondans} reprise par le collègue de jour.
Équipe {Fougerolles-Saint-Valbert} au complet.
{Villers-le-Lac}, visite annulée pour cause de neige.
Il a visité {Saint-Malo} avec le groupe.
{Mandeure} : prévoir une heure de plus pour le trajet.
Secteur {Morez}, deux demandes en attente.
{Tavaux} : entretien du véhicule à prévoir avant l'hiver.
Résidence du tuteur, {Bavilliers}.
Elle quitte {Danjoutin} à regret.
Liste des sites : {Valdoie}, {Offemont}.
Petit matériel à récupérer, site {Beaucourt}.
Antenne {Moirans-en-Montagne} : un seul agent présent.
{Chalon-sur-Saône} accueillera la prochaine journée inter-services.
Ma collègue habite {Seloncourt}, je peux la déposer.
Nouvelle permanence {Orgelet} le premier mardi du mois.
Le circuit traverse {Mouchard} puis {Arbois}.
{Clerval}, {Rougemont} : mêmes horaires de passage.
Le couple habite {Jussey} depuis quarante ans.
Commune : {Rioz}. Étage : rez-de-chaussée.
Secteur {Saint-Loup-sur-Semouse} : recherche d'un bénévole.
Antenne {Villefranche-sur-Saône} à contacter pour le matériel.
{Aix-en-Provence} ou {Annecy}, il hésite encore pour sa retraite.
{Boulogne-sur-Mer} figure comme dernière adresse connue.
Le résident cite {Les Fins} et {Morteau} dans ses souvenirs.
Secteur {Marnay} momentanément non desservi.
Antenne {Saint-Dié-des-Vosges} invitée au séminaire.
@preposition
L'éducatrice accompagne le groupe à {Dampierre-sur-Salon} mardi.
Nous avons rendez-vous à {Frasne} avec le tuteur.
Son dossier a été ouvert à la mairie de {Levier}.
La patiente arrive de {Mamirolle} en taxi conventionné.
Il faut prévoir quarante minutes pour aller jusqu'à {Mouthe}.
Le remplacement près de {Pierrefontaine-les-Varans} est pourvu.
La commune de {Saint-Hippolyte} finance une partie du transport.
Le mari de la salariée travaille à {Voujeaucourt}.
La réunion publique se tiendra à {Quingey}.
Son père tenait la scierie de {Nozeroy}.
L'assistante sociale se déplace à {Pesmes} le lundi.
Le bénéficiaire ne veut pas quitter sa ferme de {Vercel-Villedieu-le-Camp}.
@code_postal
La facture d'eau indique 25360 {Nancray}.
Le domicile à aménager est au 6 rue du Puits, 25620 {Mamirolle}.
Le justificatif porte la mention 70250 {Ronchamp}.
La prochaine visite est au 3 rue des Jardins, 39380 {Mont-sous-Vaudrey}.
Adresse du représentant légal : 21130 {Auxonne}.
La caisse a écrit depuis 25000 {Besançon} à l'ancienne adresse.
@sans_preposition
Secteur {Ronchamp} : demande de portage de repas.
{Quingey}, {Frasne} : deux évaluations à planifier.
Antenne {Mouthe} : chaînes obligatoires.
La nouvelle résidente habitait {Nozeroy}.
Tournée {Voujeaucourt} inversée ce vendredi.
{Dampierre-sur-Salon} rejoint le périmètre en janvier.
Secteur {Saint-Hippolyte}, {Maîche} : un seul véhicule.
"""

TEMOINS_COMMUNE = """
@prenom_personne
J'ai transmis la consigne à Julien avant la relève.
Le dossier a été confié à Camille ce matin.
Merci de rappeler à Nadia la réunion de demain.
On attend le retour de Monsieur Perrin.
La demande de Sophie est en cours d'examen.
Il faut remettre le classeur à Madame Faivre.
Le courrier de Karim est resté sur le bureau.
Je passe le relais à Élodie pour la nuit.
Un message vers Thomas suffit, il fera suivre.
La fiche de Marion est incomplète.
J'ai un doute sur Léa pour le planning de garde.
Depuis Antoine, personne n'a repris l'inventaire.
L'avis de Docteur Morel est attendu.
Le chèque est à l'ordre de Madame Jeanne.
La tournée de Fabrice reprend lundi.
Parles-en à Claire, elle connaît la procédure.
Le prêt de matériel à Lucas n'est pas noté.
La mère de Yanis a appelé deux fois.
Envoyez le devis à Monsieur Girard.
Rien de neuf depuis Noémie.
Le remplacement de Aurélie est assuré.
C'est à Mathieu de clôturer la caisse.
La grille d'évaluation de Inès est signée.
Voir avec Sandrine pour les clés.
Les effets personnels de Monsieur Roland sont rangés.
Je compte sur Bastien pour le transport.
La demande de Monsieur Saunier reste sans réponse.
Le retour de Gaëlle est prévu après les congés.
Transmettre à Madame Pourchet les nouvelles consignes.
L'appel vers Hugo a échoué.
La lettre de Océane m'a touché.
Nous remettons à Paul le badge visiteur.
@service_sigle
Le certificat est à envoyer à la DRH.
Une copie part vers la DAF en fin de mois.
La question relève de la CAF et non de notre équipe.
Merci de poser vos congés sur le SIRH.
L'alerte a été remontée à la Direction des Soins.
Le patient sera adressé à la PASS.
Dossier transmis à l'ARS avant la clôture.
La saisie sur SERAFIN avance lentement.
Nous avons sollicité l'avis de la MDPH.
La notification de la CPAM est arrivée.
Prière de vous adresser à l'Accueil.
La facture est repartie vers le service Comptabilité.
Le bon de commande est à viser à l'Économat.
Le compte rendu de la CME est disponible.
L'ordre du jour du CSE est joint.
Le protocole validé par le CLIN s'applique dès demain.
Transmission faite à l'équipe de Nuit.
La réponse de la Lingerie se fait attendre.
Il faudra le signaler à la Qualité.
Le ticket est parti vers l'Informatique.
Le médecin coordonnateur sera présent à la Commission.
Les consignes de l'EOH sont affichées en salle de soins.
Appel reçu de la Régulation à midi.
Le planning est géré depuis le Secrétariat.
L'entretien avec le CMP a été déplacé.
Une orientation vers le SSIAD est envisagée.
La demande auprès de la CDAPH est en attente.
Le contrat relève de la convention CCN 66.
Inscription ouverte à l'IFSI pour les tuteurs.
La réunion à la Pharmacie est annulée.
L'astreinte de la Maintenance est joignable au poste habituel.
Le résident est inscrit à l'Animation du jeudi.
@application_outil
Le document a été déposé sur Teams.
Merci de saisir les transmissions sur Titan.
L'export depuis Excel a perdu les accents.
J'ai envoyé le fichier à Outlook par erreur.
La mise à jour de Windows bloque le poste de garde.
Le formulaire en ligne passe par Forms.
Les photos sont stockées sur Drive.
Connectez-vous à Chorus pour valider la facture.
La visio de Zoom a coupé deux fois.
Le badge est relié à Kelio.
On bascule vers NetSoins au printemps.
La carte est lue depuis Vitale sans difficulté.
Le code de Doctolib a changé.
La messagerie de Mailiz est saturée.
Un tableau sur Sheets fera l'affaire.
Le guide de Pronote ne nous concerne pas.
Les horaires sont publiés sur Intranet.
Le scan part vers SharePoint automatiquement.
Le mot de passe de Ameli est à réinitialiser.
La formation à Word aura lieu en salle informatique.
L'ancien export de Ciril n'est plus compatible.
Le rappel est programmé sur Agenda.
La procédure de Sage est affichée près du poste.
La conversion depuis Acrobat a échoué.
Le partage via WeTransfer est interdit.
@calendrier_fete
La réunion est reportée à Mardi.
Les horaires changent à partir de Septembre.
La fermeture de Noël sera confirmée plus tard.
Le repas de Pâques a réuni les familles.
Nous n'avons pas eu de nouvelles depuis Janvier.
La campagne de Toussaint commence bientôt.
Le bilan de Décembre est en retard.
Les congés de Février sont validés.
La kermesse sera maintenue à la Pentecôte.
Le planning de Juillet circule.
La galette de l'Épiphanie est commandée.
Inscriptions au goûter de Mardi Gras ouvertes.
La semaine de l'Ascension sera calme.
La tombola de Printemps a rapporté de quoi financer la sortie.
Le loto d'Automne est prévu en salle commune.
Aucune absence relevée depuis Lundi.
La visite est repoussée à Vendredi soir.
Les vœux de Nouvel An partent cette semaine.
La chorale répète en vue de la Saint-Nicolas.
Le spectacle de Carnaval a été filmé.
Les effectifs d'Août restent fragiles.
La collecte de Halloween est annulée.
Le marché de l'Avent ouvre ses portes aux proches.
La fête de la Musique aura lieu dans le jardin.
@intitule_titre
La formation Accompagnement à Change est ouverte aux volontaires.
Le module sur la Conduite à Tenir est à relire.
Le livret de Bien-être a été distribué.
La plaquette de Grand âge est en cours d'impression.
L'atelier Aide à Domicile commence à neuf heures.
Le guide de Bientraitance est disponible à la bibliothèque.
La charte de Laïcité est affichée dans le hall.
Le registre de Sécurité doit être signé.
La fiche de Poste a été actualisée.
Le classeur de Liaison reste dans la chambre.
Le protocole de Prévention des Chutes est révisé.
Le dispositif Retour à Domicile est saturé.
La note de Service du jour concerne le stationnement.
Le bilan de Compétences est pris en charge.
La démarche d'Amélioration Continue se poursuit.
Le plan de Développement sera présenté aux élus.
Le carnet de Santé n'a pas été retrouvé.
L'attestation de Présence est jointe.
Le projet de Vie est à coconstruire.
La fiche de Transmission Ciblée est vierge.
La journée d'Étude sur la Douleur affiche complet.
Le recueil de Consentement est obligatoire.
Le bulletin de Salaire est consultable en ligne.
La demande de Mutation a été refusée.
Objet : Demande de Rendez-vous.
Objet : Retour sur Expérience.
Le référentiel de Qualité de Vie au Travail évolue.
La formation Gestes et Postures est reconduite.
L'atelier Passerelle vers l'Emploi recrute.
La brochure De la Crèche à l'École a été relue.
Le groupe de parole À Voix Haute reprend.
La commission des Menus se réunit mercredi.
Le séminaire Cap sur Demain est confirmé.
La grille de Lecture est jointe au courriel.
Le document Vers une Culture Commune est en relecture.
La liste de Courses est sur le réfrigérateur.
Le Contrat de Séjour est à renouveler.
La Lettre de Mission précise les objectifs.
Le Livret d'Accueil mérite une mise à jour.
La Carte de Mutuelle est périmée.
@nom_commun_capitalise
Repas : Texture hachée pour le déjeuner.
Mobilité : Marche avec déambulateur.
Sommeil : Nuit calme, pas d'appel.
Hydratation : Verre proposé toutes les heures.
Humeur : Souriante au petit déjeuner.
Peau : Rougeur au talon gauche à surveiller.
Traitement : Prise complète, sans refus.
Toilette : Aide partielle au lavabo.
Famille : Visite du fils dans l'après-midi.
Transport : Ambulance réservée pour la consultation.
Matériel : Lève-personne à recharger.
Formation : Présence requise de toute l'équipe.
Congés : Demandes à déposer avant la fin du mois.
Recrutement : Deux candidatures reçues.
Budget : Enveloppe reconduite à l'identique.
Urgence : Aucune à signaler.
Rappel : Fermer les fenêtres avant de partir.
Attention : Sol glissant près de la douche.
Information : Coupure d'eau prévue ce matin.
Merci de Bien vouloir confirmer votre présence.
Prière de Ne pas déranger pendant la sieste.
Suite à Votre message, je reviens vers vous.
Veuillez trouver ci-joint le Planning corrigé.
Cordialement à Toutes et Tous.
Bon courage à Chacune pour ce week-end.
Un grand merci à Celles qui ont prolongé leur poste.
Je reste à Votre disposition.
Bienvenue à Notre nouvelle collègue.
Bonne continuation à Vous.
Le repas de Midi sera servi en salle.
La ronde de Minuit n'a rien relevé.
Le passage à Domicile est maintenu.
Priorité à Sécurité des personnes.
Le courrier est arrivé sur Papier libre.
Un suivi de Proximité reste nécessaire.
Le retour à Meilleure santé se confirme.
La mise sur Liste d'attente est effective.
La sortie vers Midi convient à tous.
Depuis Lors, plus aucun incident.
@lieu_interne
Le résident attend à l'Infirmerie.
La réunion se tient à la salle Mimosas.
Le fauteuil est resté dans le couloir des Tilleuls.
Il est descendu au Réfectoire.
Le colis attend à la Réception.
La patiente est remontée vers l'unité Les Glycines.
L'atelier a lieu à la Cafétéria.
Les dossiers sont rangés dans le Bureau des cadres.
L'exercice incendie part du Hall principal.
Prise en charge à l'unité Alzheimer dès lundi.
Le matériel est entreposé à la Réserve.
Rendez-vous au Salon des familles à quinze heures.
La balnéothérapie est fermée à l'Aile Nord.
Il se promène souvent vers le Potager.
Le chariot est resté près de la Tisanerie.
@nom_de_famille_ambigu
Monsieur Petit a demandé une seconde couverture.
Madame Blanc souhaite changer de chambre.
La nièce de Monsieur Roux viendra samedi.
Le traitement de Madame Lefranc est renouvelé.
Un courrier de Maître Dubois est arrivé.
Le Docteur Fontaine consultera jeudi.
Madame Laroche refuse la douche ce matin.
La candidature de Monsieur Dupont est retenue.
On a transmis à Madame Grandjean les résultats.
Le badge de Monsieur Maillard ne fonctionne plus.
La tutrice de Madame Besson a signé.
Monsieur Chevalier participe à la gymnastique douce.
L'entretien avec Madame Rivière est reporté.
La chambre de Monsieur Dumont est repeinte.
@produit_soin
Passage à Doliprane en cas de douleur.
La prescription de Lovenox est arrêtée.
Relais de Kardégic à discuter avec le médecin.
Le stock de Bétadine est au plus bas.
La mise sous Oxygène a été levée.
Le pansement à base d'Alginate tient bien.
La commande de Fortimel est partie.
Le score de Braden est en baisse.
L'échelle de Norton a été refaite.
Le test de Tinetti sera répété dans un mois.
La grille AGGIR classe la personne en GIR 2.
La méthode Montessori intéresse l'équipe.
La démarche Humanitude est au programme.
Le matelas à Air est installé.
@prenom_personne
La remarque de Yvette a été notée.
J'ai prêté mon parapluie à Denis.
Nous sommes sans nouvelles de Margaux.
Le message vers Quentin est resté non lu.
La clé est chez Monsieur Vuillemin.
Demande à Coralie de vérifier le frigo.
L'attestation de Madame Pernot est signée.
Il s'est confié à Lucie pendant la toilette.
@service_sigle
Le signalement est remonté à la Coordination.
La demande de matériel part vers la Logistique.
Un double a été transmis à la MSA.
La réponse de l'URSSAF est arrivée.
L'inscription auprès de l'ANFH est ouverte.
Le patient relève de la HAD depuis hier.
Le bilan sera présenté au CHSCT.
La fiche est partie à la Gouvernance.
Merci de relancer le service Paie.
@application_outil
Le rapport est rangé dans Notion.
La vidéo a été envoyée sur WhatsApp.
Les réservations passent par Planity.
Le tableau de Power BI est à rafraîchir.
La signature s'effectue via Yousign.
Le fichier reste bloqué sur Dropbox.
La liste est partagée dans Trello.
L'alarme est reliée à Ascom.
@calendrier_fete
Le prochain point est fixé à Jeudi.
L'activité jardinage reprend en Mars.
Les effectifs de Novembre sont bouclés.
Le repas de Chandeleur a été apprécié.
La messe de Rameaux sera retransmise.
Nous attendons la livraison depuis Mercredi.
La veillée de Réveillon demande deux volontaires.
Le bouquet de Fête des Mères est commandé.
@intitule_titre
La journée Portes Ouvertes est confirmée.
Le manuel de Gestion des Risques est à jour.
La sensibilisation à Hygiène des Mains reprend.
Le flyer Retour vers l'Autonomie est imprimé.
L'enquête de Satisfaction sera dépouillée.
La fiche de Signalement doit être remplie le jour même.
Le programme de Réhabilitation Psychosociale démarre.
La conférence Vivre avec la Maladie attire du monde.
L'accès à Mon Espace Santé pose question.
Le cycle Sensibilisation à la Juste Distance est complet.
Le rapport d'Activité est en cours de relecture.
La réunion de Synthèse est avancée.
Le point sur Transmissions sera bref.
@nom_commun_capitalise
Appétit : Portion terminée ce midi.
Vigilance : Fausse route possible avec les liquides.
Soins : Pansement refait sans difficulté.
Comportement : Déambulation en fin de journée.
Élimination : Selles normales.
Visite : Aucune aujourd'hui.
Penser à Noter la pesée.
Merci de Faire le nécessaire.
La priorité va à Confort et soulagement.
Le passage de Relais s'est bien déroulé.
Le travail sur Écran fatigue les yeux.
La prise en charge vers Autonomie progresse.
Il est passé à Table sans aide.
@lieu_interne
Le déambulateur est resté à la Lingerie.
La séance a lieu dans l'espace Snoezelen.
Il attend devant la Chapelle.
@nom_de_famille_ambigu
La demande de Madame Courtois est transmise.
Le pilulier de Monsieur Meunier est prêt.
Madame Boulanger préfère dîner en chambre.
"""

PAYS = """
@en
Le résident a travaillé dix ans en {Algérie}.
Sa fille vit aujourd'hui en {Allemagne}.
Il est parti en vacances en {Espagne} avec son frère.
La candidate a obtenu son diplôme en {Belgique}.
Madame est née en {Italie} et arrivée enfant.
L'aide-soignant a de la famille en {Tunisie}.
Son fils est expatrié en {Suisse}.
Il raconte souvent ses années de service en {Algérie}, puis en {Allemagne}.
La collègue rentre d'un congé passé en {Grèce}.
Son mari a été muté en {Chine} pour deux ans.
La stagiaire a fait un séjour humanitaire en {Haïti}.
Le médecin a exercé en {Roumanie} avant de nous rejoindre.
Ses parents sont restés en {Turquie}.
Il dit avoir été soigné en {Russie}.
La famille passe l'été en {Croatie}.
Elle envisage de prendre sa retraite en {Thaïlande}.
Son petit-fils étudie en {Irlande}.
Le salarié a été détaché six mois en {Pologne}.
Sa sœur s'est mariée en {Norvège}.
La patiente a été opérée en {Inde} lorsqu'elle était jeune.
@au
Son père travaillait au {Portugal}.
La famille est originaire du {Maroc}.
Il a vécu au {Sénégal} comme coopérant.
L'infirmière revient d'un stage au {Canada}.
Sa nièce s'est installée au {Japon}.
Monsieur dit avoir combattu au {Liban}.
La bénévole prépare un départ au {Bénin}.
Il envoie chaque mois de l'argent au {Cameroun}.
Elle a grandi au {Vietnam}.
Son contrat précédent était au {Luxembourg}.
Le frère de l'agent habite au {Danemark}.
La résidente garde des photos prises au {Pérou}.
Il est né à l'étranger, au {Mali}.
Le voyage au {Brésil} l'a beaucoup marqué.
La salariée demande un congé pour se rendre au {Togo}.
Son épouse est retournée au {Cambodge} en visite.
Le jeune accompagné est arrivé du {Soudan}.
Sa fille enseigne au {Mexique}.
La mission au {Niger} a duré un an.
Il a fait escale au {Pakistan}.
Ses cousins vivent au {Chili}.
Nous accueillons une collègue venue du {Gabon}.
@aux
Sa fille travaille aux {États-Unis} depuis trois ans.
Il a fait toute sa carrière aux {Pays-Bas}.
La famille réside aux {Comores}.
Son petit-neveu est parti aux {Philippines}.
Elle a suivi son mari aux {Émirats arabes unis}.
Le courrier vient des {États-Unis} et attend une traduction.
Une bénévole arrive tout droit des {Seychelles}.
Il a travaillé comme marin aux {Maldives}.
@a_ou_de
Sa belle-famille vit à {Madagascar}.
Le couple a passé sa lune de miel à {Cuba}.
L'agent est rentré de {Djibouti} l'an dernier.
Il a servi à {Chypre} sous casque bleu.
La patiente a gardé des liens forts avec {Israël}.
Son gendre est originaire d'{Arménie}.
La mère du résident venait d'{Espagne}.
Il est rapatrié d'{Égypte} après une fracture.
Les papiers d'{Ukraine} ne sont pas encore traduits.
La famille arrive d'{Afghanistan} et parle peu le français.
La jeune femme vient de {Côte d'Ivoire}.
La demande concerne un retour définitif vers {Madagascar}.
Son oncle vit à {Malte} depuis la retraite.
Un proche appelle depuis {Singapour} la nuit.
@sans_preposition
Pays de naissance : {Algérie}.
Pays de naissance : {Portugal}, arrivée en France enfant.
Nationalité non précisée, lieu de naissance : {Kosovo}.
{Maroc} : destination du séjour adapté envisagé.
Il a quitté le {Liban} pendant la guerre.
Elle connaît bien le {Sénégal}.
Sa fille habite la {Suisse} voisine et vient le samedi.
Le résident cite souvent la {Pologne} de son enfance.
Passeport délivré par la {Roumanie}.
Destinations évoquées : {Italie}, {Grèce}.
Le frère a choisi le {Canada} pour s'installer.
La famille a fui la {Syrie}.
Il regrette beaucoup l'{Argentine}.
Séjours antérieurs signalés : {Kenya}, {Tanzanie}.
La {Colombie} lui manque, dit-elle.
Consulat à contacter : {Tunisie}.
Retour de voyage, pays visité : {Sri Lanka}.
L'intervenante a traversé la {Mongolie} à vélo.
Deux salariés connaissent l'{Albanie} et peuvent traduire.
Le dossier mentionne la {République démocratique du Congo}.
@origine_binationalite
Monsieur est venu de {Yougoslavie} dans les années soixante.
Sa grand-mère était arrivée de {Hongrie}.
Le père est né en {Guinée}, la mère en {Mauritanie}.
Il possède la double nationalité et vote aussi en {Autriche}.
La résidente est arrivée de {Bulgarie} après son veuvage.
Son dossier de retraite comporte des trimestres cotisés en {Allemagne} et en {Suisse}.
Le patient rentre d'un voyage en {Indonésie} avec de la fièvre.
Vaccins à vérifier avant le départ en {Éthiopie}.
Elle a été adoptée en {Corée du Sud}.
Il est suivi depuis son retour d'{Irak}.
La cousine arrive de {Moldavie} la semaine prochaine.
Son ancien employeur avait son siège en {Finlande}.
Le résident a appris la cuisine au {Népal}.
Un parent éloigné vit en {Australie}.
La famille d'origine est restée en {Nouvelle-Zélande}.
Il a fait ses études de médecine en {Géorgie}.
La collègue prend trois semaines en {Islande}.
Le transfert sanitaire depuis le {Burkina Faso} est confirmé.
Son frère jumeau est resté au {Rwanda}.
L'ancienne gouvernante venait du {Cap-Vert}.
Elle a vécu en {Afrique du Sud} avant son mariage.
La demande de visa pour l'{Iran} a été refusée.
Un retour définitif en {Serbie} est envisagé par la famille.
Il correspond avec une amie en {Suède}.
@en
Le résident a été instituteur en {Côte d'Ivoire}.
Son ex-conjointe vit en {Slovénie}.
La stagiaire a étudié en {Lituanie}.
Une cousine infirmière travaille en {Jordanie}.
@au
Il dit avoir construit des ponts au {Venezuela}.
La nièce du patient revient du {Guatemala}.
Le père de l'agent est reparti au {Congo}.
La famille a des terres au {Paraguay}.
@aux
Le fils du résident est marin aux {Bahamas}.
Elle a gardé une amie aux {Fidji}.
@sans_preposition
Pays de naissance : {Arménie}.
Le couple a quitté la {Bosnie-Herzégovine} en guerre.
Il évoque souvent l'{Uruguay}.
Pays à préciser pour l'assurance rapatriement : {Maroc}, {Algérie}.
La salariée connaît bien la {Belgique} et ses démarches.
"""

TEMOINS_PAYS = """
@adjectif_nationalite
La résidente apprécie la cuisine italienne.
Un interprète parlant portugais serait utile.
La salariée est de nationalité belge.
Le menu algérien a rencontré un franc succès.
Il porte un béret basque et un foulard écossais.
La musique irlandaise l'apaise en fin de journée.
Elle feuillette une revue allemande.
La famille marocaine a apporté des pâtisseries.
Une intervenante tunisienne anime l'atelier cuisine.
Il demande du fromage suisse au petit déjeuner.
La clé anglaise est restée dans le local technique.
Une douche écossaise, ce nouveau planning.
La salade grecque sera servie froide.
Le résident écoute une radio espagnole.
Un thé anglais est proposé à seize heures.
La patiente aime les films russes.
La broderie roumaine orne sa table de nuit.
Le kinésithérapeute utilise un massage suédois.
Le gâteau breton et la quiche lorraine sont au menu.
La nationalité française lui a été reconnue l'an passé.
Le salarié présente un passeport européen.
La soirée brésilienne est annoncée dans le hall.
Sa voisine vietnamienne lui rend visite.
Le jeu d'échecs chinois est rangé à l'animation.
Des danses polonaises ouvriront la fête.
Le collègue sénégalais a partagé une recette.
La pharmacopée japonaise ne fait pas partie du protocole.
La crêpe mexicaine a été jugée trop épicée.
@langue
Le livret existe aussi en arabe.
Madame ne comprend que l'italien.
Il répond en allemand quand il est fatigué.
La notice est rédigée en anglais seulement.
Elle chante en créole pendant la toilette.
La demande a été traduite du turc.
Le bénévole lit le russe couramment.
Monsieur mêle le français et le portugais.
Un pictogramme remplace la consigne en espagnol.
La consultation s'est faite en kabyle avec la nièce.
Le stagiaire suit un cours de néerlandais.
La formation en langue des signes française reprend.
Le jeune parle dari et un peu de pachto.
Le formulaire en polonais n'est pas à jour.
Une application traduit le wolof approximativement.
@prenom_patronyme
France passera déposer le linge de sa mère.
Madame France occupe la chambre du fond.
Le dossier de Monsieur Chypre est complet.
Israël a commencé son contrat ce lundi.
Madame Israël attend le médecin.
Kenya, notre alternante, assure l'accueil.
India viendra chercher sa grand-mère.
Dominique prendra le poste de nuit.
La demande de Maurice est acceptée.
Monsieur Allemand souhaite sortir au jardin.
Madame Langlois a rendu son badge.
Docteur Lallemand consultera vendredi.
Monsieur Lebreton refuse le potage.
La fille de Madame Picard a téléphoné.
Monsieur Lenormand reste au lit ce matin.
Géorgie fait un stage au service animation.
Asia a signé son avenant.
Chad remplace un collègue absent.
Madame Danois a oublié ses lunettes.
Le frère de Monsieur Suisse appellera ce soir.
Malika et Jordan co-animent l'atelier.
Monsieur Portugais est le nom inscrit sur la porte.
Madame Chine a été admise hier.
Monsieur Pérou demande le journal.
Florence assure la transmission du soir.
@nom_commun
La dinde de Noël sera servie avec des marrons.
Une tranche de dinde remplace le porc au dîner.
Elle chine des meubles le week-end.
Je chine souvent pour décorer la salle d'animation.
La vaisselle en chine est réservée aux grandes occasions.
Un fond de porto est proposé à l'apéritif avec accord médical.
Il refuse le melon au porto.
Le monaco est servi sans alcool à la fête.
Sa grand-mère portait un panama en été.
Le gilet en jersey est plus facile à enfiler.
Le pull en angora gratte la peau.
La grenade est un fruit riche en antioxydants.
Il danse la java avec l'animatrice.
Le cochon d'Inde de l'atelier a été nourri.
La tasse de malt remplace le café.
Les tongs sont déconseillées à cause du risque de chute.
Le bleu turquoise a été choisi pour le couloir.
Des chaussons en daim ont été offerts.
Un dessin à l'encre de chine est exposé.
La brique de lait est périmée.
Le savon de toilette à l'amande plaît beaucoup.
Une liqueur de cassis accompagne le dessert.
La pintade est prévue au menu dominical.
Le cachemire demande un lavage à la main.
La mousseline de carottes passe bien.
Le moka est apporté par la famille.
Une partie de dames chinoises occupe l'après-midi.
La clémentine est proposée en collation.
Le champagne est remplacé par du cidre.
Le nylon irrite la cicatrice.
Le madras noué sur sa tête lui tient à cœur.
La cannelle parfume la compote.
Du tulle gras a été appliqué sur la plaie.
Un havane traîne dans la poche de sa veste.
La flanelle du pyjama est trop chaude.
La mayonnaise est faite maison.
La béchamel est sans gluten.
La capeline de paille protège du soleil.
Le boston se danse encore au thé dansant.
@ville_region
Sa sœur habite à Bruges.
Il a gardé une carte postale de Venise.
Le voyage à Barcelone a été annulé.
La famille arrive d'Oran par avion.
Elle a travaillé à Genève comme lingère.
Un cousin vit à Montréal.
Il a fait son service près de Berlin.
La patiente évoque Naples avec émotion.
Le séjour à Londres est confirmé.
Son fils s'est installé à Porto.
Ses parents venaient de Kabylie.
La Bretagne reste sa destination préférée.
Il a passé l'été en Provence.
La résidente vient d'Alsace.
Il skiait en Savoie dans sa jeunesse.
Le colis part vers la Corse.
La collègue rentre de La Réunion.
Sa nièce travaille en Guadeloupe.
L'agent a été muté en Martinique.
Nous irons en Normandie au printemps.
@rue_salle_sigle
La salle Europe est réservée pour la réunion.
Rendez-vous rue de Belgique à côté de la boulangerie.
La chambre donne sur le square d'Italie.
L'atelier se tient à l'espace Afrique du rez-de-chaussée.
Le courrier part de l'allée du Canada.
La crèche occupe l'avenue de Verdun.
Le code CH désigne le centre hospitalier.
Le service BE gère les bons d'entrée.
La ligne IT dépanne les postes.
La fiche DE concerne le diplôme d'État.
Le DU de gériatrie ouvre en octobre.
Le CA se réunit la semaine prochaine.
L'ES du foyer a rédigé le projet.
La PA du couloir est à changer.
Le SI est en maintenance ce soir.
@continent_etranger_general
Il a beaucoup voyagé à l'étranger.
La famille vit outre-mer.
Sa fille travaille hors d'Europe.
Le résident a sillonné l'Asie comme marin.
Elle a des attaches en Afrique.
Un diplôme étranger doit être reconnu.
Le rapatriement depuis l'étranger est pris en charge.
Des correspondants européens participeront au colloque.
Son pays d'origine n'est pas renseigné.
Le pays de naissance reste à compléter.
La nationalité n'a pas à figurer dans les transmissions.
La carte de séjour arrive à échéance.
L'interprétariat international est facturé à l'heure.
Il collectionne les timbres du monde entier.
La semaine des cultures du monde commence lundi.
La monnaie étrangère trouvée a été consignée.
@courriel_courant
Bonjour, je vous transmets le compte rendu en pièce jointe.
Merci de confirmer votre présence avant vendredi.
Le planning d'avril est affiché près de la pointeuse.
La machine à laver du deuxième étage est en panne.
Pensez à recharger les téléphones de garde.
L'inventaire de la pharmacie sera fait jeudi.
La visite de contrôle n'a relevé aucune anomalie.
Les familles sont invitées au repas partagé.
Un nouvel extincteur a été posé près de l'ascenseur.
La réunion d'équipe commencera avec un peu de retard.
Votre demande de formation a été enregistrée.
Les clés du véhicule sont au secrétariat.
Le menu de la semaine a été modifié.
La température du réfrigérateur est conforme.
Le registre des entrées est à jour.
Aucune chute à signaler cette nuit.
Le lit médicalisé sera livré en début d'après-midi.
La note de frais doit être accompagnée des justificatifs.
Merci pour votre réactivité.
L'entretien annuel est à planifier.
La blanchisserie a rendu le linge marqué.
Le coiffeur passera un mardi sur deux.
Les lunettes retrouvées attendent à l'accueil.
La fenêtre de la chambre ferme mal.
Le chariot de soins a été réapprovisionné.
@tournure_figee
Ce salaire, ce n'est pas le Pérou.
Il file à l'anglaise après le repas.
La réunion a tourné au casse-tête chinois.
Ne nous perdons pas dans des querelles byzantines.
Le service fonctionne comme une horloge suisse.
On marche à la queue leu leu jusqu'au réfectoire.
Les montagnes russes du planning épuisent l'équipe.
Une promesse de Gascon, ce budget.
Il a bu son café en suisse, sans prévenir personne.
La salade russe n'a pas eu de succès.
Le pain perdu a régalé tout le monde.
Une nuit blanche attend l'agent d'astreinte.
L'été indien se prolonge dans le jardin.
La grippe espagnole était au programme du quiz mémoire.
Le mobilier de style anglais encombre le salon.
Une fièvre de cheval n'est pas une grippe asiatique.
La sieste à l'italienne n'est pas inscrite au projet.
@langue
La fiche d'accueil en roumain est prête.
Il fredonne un refrain en yiddish.
@prenom_patronyme
Monsieur Langlais a demandé ses journaux.
Malte, le fils de la nouvelle résidente, a appelé.
Madame Grèce est attendue en consultation.
@nom_commun
La dinde farcie attendra le réveillon.
Un verre de porto accompagne le foie gras.
Les enfants jouent avec un petit suisse renversé.
Le chèvre et la feta sont au menu.
La suédine du fauteuil se tache facilement.
"""

FAMILLES = (
    ("commune", COMMUNES),
    ("temoin_commune", TEMOINS_COMMUNE),
    ("pays", PAYS),
    ("temoin_pays", TEMOINS_PAYS),
)

# Effectif minimal exigé par famille.
MINIMUM = {"commune": 200, "temoin_commune": 300, "pays": 120, "temoin_pays": 200}


def phrases():
    for famille, bloc in FAMILLES:
        forme = None
        for ligne in bloc.strip().splitlines():
            if ligne.startswith("@"):
                forme = ligne[1:]
                continue
            valeurs = re.findall(r"\{([^{}]+)\}", ligne)
            texte = ligne.replace("{", "").replace("}", "")
            yield {"famille": famille, "forme": forme, "text": texte,
                   "valeurs": valeurs}


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    lignes = list(phrases())
    textes = set()
    for p in lignes:
        positif = not p["famille"].startswith("temoin")
        if bool(p["valeurs"]) != positif:
            raise SystemExit(f"valeurs incohérentes : {p['text']}")
        if p["famille"] == "commune" and len(p["valeurs"]) > 2:
            raise SystemExit(f"trop de communes : {p['text']}")
        if p["text"] in textes:
            raise SystemExit(f"doublon : {p['text']}")
        textes.add(p["text"])
    effectifs = collections.Counter(p["famille"] for p in lignes)
    formes = collections.Counter((p["famille"], p["forme"]) for p in lignes)
    with open(args.out, "w", encoding="utf-8", newline="\n") as f:
        for p in lignes:
            f.write(json.dumps(p, ensure_ascii=False) + "\n")
    print(dict(effectifs))
    for (famille, forme), n in formes.items():
        print(f"{famille}/{forme} : {n}")
    for famille, minimum in MINIMUM.items():
        if effectifs[famille] < minimum:
            raise SystemExit(f"effectif insuffisant : {famille}")


if __name__ == "__main__":
    main()
