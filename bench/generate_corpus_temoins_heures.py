#!/usr/bin/env python3
"""Corpus témoin à l'aveugle : heures du jour (100 % synthétique).
Dans HEURES, chaque valeur est entourée d'accolades ; elles sont retirées à l'export."""
import argparse, json, re

HEURES = {}
HEURES["h_compact"] = """
Le patient a été vu à {9h} par l'interne de garde.
Réunion d'équipe avancée à {14h}, merci de prévenir les absents.
Je passe te déposer les clés vers {18h}.
La visite des familles commence à {15h} le dimanche.
Prise de sang prévue demain à {7h}, rester à jeun.
L'entretien annuel est fixé au jeudi à {11h}.
Chute constatée à {3h} dans la chambre, sans plaie apparente.
Le standard ferme à {17h} le vendredi.
Transmissions ciblées faites à {21h} avec l'équipe de nuit.
Le car partira à {8h} précises devant l'accueil.
Merci d'envoyer vos relevés avant {12h} lundi.
Agitation importante à partir de {19h}, apaisée après la collation.
Rendez-vous chez le kiné à {10h}, transport commandé.
La formation débute à {9h} en salle polyvalente.
Appel du fils à {16h}, demande des nouvelles de sa mère.
Coucher accompagné à {22h} à sa demande.
Le comité social se réunit mardi à {13h}.
On se retrouve à {20h} pour le pot de départ ?
Glycémie contrôlée à {6h} : résultat dans la norme.
La livraison de linge arrive en général vers {11h}.
"""
HEURES["h_minutes"] = """
Injection réalisée à {8h15}, site abdominal gauche.
Le médecin coordonnateur sera présent à partir de {13h30}.
Je serai en retard, j'arrive à {9h45}.
Température prise à {17h50} : 38,4 °C.
La commission d'admission est reportée à {14h15}.
Départ en sortie au marché à {10h30}, retour pour le repas.
Merci de vous présenter à {8h45} muni de votre pièce d'identité.
Le sondage vésical a été changé à {11h20}.
Pointage d'entrée enregistré à {7h02}.
Réveil spontané à {4h40}, raccompagné au lit.
Le train de la stagiaire arrive à {18h12}.
Visio avec le financeur calée à {16h30}.
Le goûter est servi à {15h45} dans le petit salon.
Code d'alarme activé à {19h35} par l'agent d'accueil.
Fin de l'astreinte lundi à {7h30}.
La pharmacie passe à {12h15} chercher les ordonnances.
L'audience est appelée à {9h30}, prévoir large pour le stationnement.
Dernière prise d'antalgique à {23h10}.
Ouverture du self à {11h45} pour le personnel.
SMS : bus raté, là à {8h20} désolée.
Bilan d'entrée terminé à {16h05}.
Le véhicule a été restitué à {17h40} avec le plein.
"""
HEURES["h_espace"] = """
La séance d'ouverture est prévue à {9 h} dans l'amphithéâtre.
Les résidents sont invités à l'atelier mémoire à {14 h 30}.
Nous vous recevrons le 12 mars à {10 h 15} au bureau des ressources humaines.
Le service sera fermé au public à compter de {16 h}.
La prochaine réunion du conseil de la vie sociale aura lieu à {17 h 30}.
L'incident a été signalé à {2 h 50} par le veilleur.
Veuillez noter que la permanence débute désormais à {8 h 30}.
Le repas de Noël sera servi à partir de {12 h}.
Les candidatures déposées après {18 h} le jour de clôture ne seront pas examinées.
La collecte des déchets de soins intervient chaque mercredi vers {7 h 45}.
Le patient est descendu au bloc à {11 h 05}.
Nous confirmons votre créneau de consultation à {15 h 40}.
L'assemblée générale commencera à {18 h 30}, émargement dès {18 h}.
Merci d'être présent à {13 h 45} pour l'exercice incendie.
L'ascenseur sera immobilisé à partir de {9 h 30} pour maintenance.
Le dossier a été transmis le jour même à {19 h}.
"""
HEURES["deux_points"] = """
RDV confirmé : 14 mars, {10:30}, bâtiment B.
Log de connexion : ouverture de session à {07:58}.
La réunion Teams est programmée à {15:00}.
Appel manqué à {12:47}, pas de message laissé.
Heure d'arrivée aux urgences : {22:16}.
Créneau retenu pour le contrôle technique : {08:00}.
Ticket créé à {09:13}, pris en charge à {09:41}.
Le mail est parti hier à {23:52}.
Départ navette {06:45}, merci d'être ponctuels.
Dernière ronde notée à {05:30}.
Entrée : {13:05}. Motif : bilan programmé.
Passage infirmier du soir : {20:15}.
La sauvegarde du logiciel de soins se lance à {02:00}.
Convocation à {09:00}, salle 3.
Heure du prélèvement : {06:20}.
Relevé badge du samedi : entrée {13:58}, sortie {21:07}.
Visite de préadmission notée à {11:15} dans l'agenda partagé.
Alerte reçue à {18:33} sur le téléphone d'astreinte.
"""
HEURES["plage_de_a"] = """
L'accueil de jour est ouvert de {9h} à {17h}.
Je suis en entretien de {10h} à {11h30}, je rappelle après.
La sieste est généralement observée de {13h} à {15h}.
Les visites sont autorisées de {11h} à {20h}.
Permanence syndicale le mardi de {12h} à {14h}.
La coupure d'eau est annoncée de {8h30} à {12h}.
Elle travaillera de {6h45} à {14h15} toute la semaine.
L'atelier cuisine occupe la salle de {14h} à {16h30}.
Le médecin consulte de {8 h} à {12 h 30} sur rendez-vous.
Astreinte téléphonique assurée de {18h} à {8h} en semaine.
Le parking sera neutralisé de {7h} à {19h}.
Perfusion passée de {10h20} à {12h50} sans incident.
La hotline répond du lundi au vendredi de {8 h 30} à {18 h}.
Nuit calme, sommeil continu de {23h} à {5h30}.
Entretien individuel bloqué de {15:00} à {15:45}.
Formation gestes et postures de {9h00} à {17h00}, repas sur place.
L'équipe mobile intervient entre {9h} et {18h}.
Merci de livrer entre {14h} et {16h} uniquement.
Coupure électrique possible entre {22h} et {23h30}.
Le chauffagiste passera entre {8h} et {10h}.
"""
HEURES["plage_tiret"] = """
Planning lundi : matin {6h30}-{14h}, soir {13h30}-{21h}.
Horaires du secrétariat : {8h}-{12h} puis {13h}-{16h}.
Mardi Poste A {7h}-{15h}, poste B {10h}-{18h}.
Nuit {21h}-{7h} : deux aides-soignantes.
Atelier jardin ({10h}-{11h30}) maintenu malgré la météo.
Créneau salle de réunion réservé {14h00}-{15h30}.
Coupé du samedi : {7h}-{11h} / {16h}-{20h}.
Le {9h}-{12h} est déjà complet, reste l'après-midi.
Permanence sociale sans rendez-vous, {13h30} – {16h30}.
Consultations jeudi : {08:30}-{12:00}.
Tu peux prendre mon {14h}-{22h} de vendredi ?
Ouverture de la cafétéria {15h}–{17h30}.
Astreinte cadre week-end, relève {9h}-{9h30}.
Réception des marchandises {6 h} - {11 h}, quai arrière.
"""
HEURES["heures_lettres_unite"] = """
Nous nous verrons à {10 heures} devant la salle du conseil.
Il s'est levé à {5 heures} en demandant son petit déjeuner.
La cérémonie débutera à {11 heures}.
Passez me voir vers {16 heures} si vous êtes disponible.
Le courrier part à {15 heures}, pas après.
La séance est levée à {19 heures}.
Elle a appelé à {2 heures} du matin, très angoissée.
On commence à {9 heures} pile demain.
La visite de sécurité est prévue à {14 heures 30}.
Les portes sont verrouillées à partir de {20 heures}.
Ma journée se termine à {17 heures}, je regarde ça avant.
Le petit déjeuner est servi jusqu'à {10 heures}.
"""
HEURES["midi_minuit"] = """
Le comprimé du {midi} a été refusé.
On déjeune ensemble à {midi} ?
La relève de nuit a signalé une chute peu après {minuit}.
Le délai de réponse expire vendredi à {minuit}.
Fermeture du bureau à {midi} la veille des fêtes.
Il est resté éveillé jusqu'à {minuit} passé.
Je t'envoie le tableau avant {midi}.
Entre {midi} et {14h}, le standard bascule sur le répondeur.
La garde commence à {midi} et s'achève à {minuit}.
À {midi et demi}, tous les résidents étaient à table.
"""
HEURES["toutes_lettres"] = """
Rendez-vous à {neuf heures et quart} devant la porte principale.
Elle dit s'être réveillée à {trois heures} du matin.
Le monsieur réclame son épouse chaque soir vers {six heures}.
Nous dînons à {sept heures moins le quart}, comme d'habitude.
Il affirme être sorti du travail à {cinq heures et demie}.
La réunion a fini à {huit heures moins dix} du soir.
Venez plutôt à {deux heures et demie}.
On s'est quittés vers {onze heures}, rien à signaler.
Le témoin situe la scène à {quatre heures moins le quart}.
"""
HEURES["majuscule_variantes"] = """
REUNION SERVICE DEMAIN {14H} SALLE DU FOND
RAPPEL : PRISE DE POSTE {6H30}
Contrôle effectué à {08H00} par le responsable cuisine.
Arrivée de l'ambulance à {10H45}.
Sortie prévue à {11h00} avec son frère.
Médicaments distribués à {08h00}, {12h00} et {19h00}.
Lever à {07h15}, toilette faite au lavabo.
Appel du laboratoire à {17H20} concernant un résultat à recontrôler.
Heure de l'événement : {00h25}.
Dîner pris à {18h45}, portion complète.
"""
HEURES["plusieurs_libres"] = """
Soins à {8h} puis de nouveau à {20h}.
La navette dessert le site à {7h40}, {12h20} et {17h10}.
Initialement prévu à {10h}, l'entretien est déplacé à {11h15}.
Il a sonné à {1h}, puis à {2h30}, puis encore à {4h}.
Pansement refait à {9h}, à surveiller de nouveau vers {18h}.
Départ {7h50}, arrivée prévue {9h35}.
Au lieu de {13h}, on dit {13h30} ?
Tensions relevées à {6h}, {14h} et {22h}.
La réunion de {9h} est annulée, celle de {16h} est maintenue.
Pointé à {8h58}, reparti à {12h01}.
Gouttes à {21h}, à renouveler à {1h} si besoin.
Deux créneaux au choix : {14h20} ou {16h40}.
"""
HEURES["contexte_mixte"] = """
Après 3 jours de fièvre, le médecin repassera à {17h}.
Poste de 7 heures prévu, embauche à {6h}.
Paracétamol 1 g donné à {4h15} pour douleur cotée 6/10.
Chambre 12 : appel à {23h40}, demande à boire.
Dossier 2026-118, audition prévue à {10h30}.
La pause de 20 minutes se prend à partir de {12h30}.
Contrat à 28 heures par semaine, début chaque matin à {9h}.
Il a dormi 9 heures d'affilée et s'est levé à {8h10}.
Au 3e étage, l'alarme a retenti à {15h22}.
Toutes les 4 heures à compter de {8h}, surveiller la saturation.
SMS : je sors à {19h}, je prends le pain.
CR : arrivée des pompiers à {3h17}, départ à {4h05}.
Objet : changement d'horaire, la chorale passe à {16h15}.
Bonjour, seriez-vous libre mercredi à {17h45} pour un point rapide ?
Le 14 juillet, petit déjeuner décalé à {9h30}.
Vu ce jour à {14h50}, se dit moins anxieux.
"""

# Compléments en chiffres (le gros de l'usage réel)
HEURES["h_compact_2"] = """
La psychologue reçoit les familles à partir de {14h}.
Refus de la douche à {8h}, accepté une fois le café pris.
Je te rappelle à {13h}, là je suis en soins.
Le jury délibère à {18h}.
Merci d'avoir libéré la salle pour {16h}.
Retour d'hospitalisation attendu vers {15h}.
La banderole doit être installée avant {10h}.
Point hebdo maintenu vendredi {9h}.
"""
HEURES["h_minutes_2"] = """
Malaise à {10h55} pendant la gymnastique douce.
Sa fille viendra la chercher à {11h30}.
Mail reçu à {18h04}, traité le lendemain.
Le cuisinier prend son service à {5h45}.
Nouvelle tentative d'appel à {17h15}, toujours sans réponse.
Entrée en séance à {14h05} avec un peu de retard.
La visioconférence d'information démarre à {12h30}.
Fugue signalée à {19h50}, retrouvé dans le parc.
Le taxi est commandé pour {7h15}.
Clôture des inscriptions le 30 à {23h59}.
"""
HEURES["plage_2"] = """
Le vaccin sera proposé de {13h30} à {17h}.
Horaires d'été : {7h30}-{15h30}.
Fermeture exceptionnelle de la lingerie de {11h} à {13h}.
Elle demande à passer son jeudi en {8h}-{16h}.
Le créneau de balnéo va de {10h15} à {11h}.
Inventaire au magasin, {14:00}-{17:30}.
"""

HEURES["h_compact_3"] = """
Le coiffeur passe au salon jeudi dès {9h}.
On coupe le serveur ce soir à {22h}, sauvegardez vos fichiers.
Résidente retrouvée debout à {2h}, désorientée.
Le représentant des usagers arrivera pour {14h}.
Je termine à {16h} aujourd'hui, on se voit après ?
La minute de silence aura lieu demain à {11h}.
Sirène d'essai le premier mercredi du mois à {12h}.
Protection changée à {5h}, peau intacte.
"""
HEURES["h_minutes_3"] = """
Le curateur a téléphoné à {10h20} au sujet du budget.
Scanner programmé à {15h10}, brancardier prévenu.
La cloche du repas sonne à {11h55}.
Vomissements à {1h45}, médecin de garde joint.
Signature du contrat prévue à {16h45} au siège.
Merci de libérer la place de livraison avant {6h50}.
L'interprète se connectera à {13h15}.
Fin de la transfusion à {17h25}, constantes stables.
"""
HEURES["h_espace_2"] = """
L'inscription sur place est possible dès {8 h}.
La distribution des colis se tiendra à {14 h} au foyer.
Madame s'est présentée à {11 h 40} sans convocation.
Le prochain car quitte la gare à {17 h 05}.
Nous clôturerons les débats à {18 h 15}.
"""
HEURES["plage_3"] = """
Le point d'accueil reçoit de {9h} à {11h45} sans rendez-vous.
Prière de ne pas déranger entre {12h30} et {13h30}.
Samedi travaillé : {10h}-{17h}.
Balayage prévu {6h}-{7h30} dans la cour.
La salle snoezelen est libre de {16h} à {18h}.
"""
HEURES["deux_points_2"] = """
Horodatage de la signature : {14:37}.
Début de l'épisode : {03:25}.
Visio RH reportée à {17:00}.
"""
HEURES["sms_heure"] = """
slt je passe vers {17h30} ok ?
rdv {19h} devant le ciné
Train annulé, le suivant arrive à {21h04}.
Coucou, maman a son dentiste à {15h15}, tu l'emmènes ?
"""

HEURES["h_compact_4"] = """
Le vétérinaire du chien visiteur confirme sa venue à {15h}.
Bonjour à tous, pot de bienvenue ce soir à {18h} en salle de pause.
L'éducateur accompagne le groupe à la piscine à {10h}.
Coupure du chauffage constatée à {6h} par l'équipe du matin.
"""
HEURES["h_minutes_4"] = """
Le tuteur sera reçu à {9h15} avec la cheffe de service.
Extraction du logiciel de paie lancée à {12h40}.
Retour de permission enregistré à {20h45}.
La séance de sophrologie commence à {17h15}.
"""
HEURES["plage_4"] = """
Le guichet des usagers prend les dossiers de {8h15} à {11h45}.
Télétravail : joignable {9h}-{12h30} et {13h30}-{17h}.
"""
HEURES["h_espace_3"] = """
Nous vous attendons le lundi à {8 h 45} à l'accueil.
L'extinction des lumières du couloir intervient à {22 h}.
"""
HEURES["deux_points_3"] = """
Fin de garde pointée : {07:04}.
Rappel automatique envoyé à {10:00}.
"""

TEMOINS = {}
TEMOINS["duree"] = """
La séance d'ergothérapie a duré 45 minutes.
Il a dormi 6 heures cette nuit.
Prévoir une réunion de 2 h pour le projet d'établissement.
L'intervention a pris 1h30, sans complication.
Comptez environ trois heures de route aller.
La formation représente 14 heures réparties sur deux jours.
Temps d'attente aux urgences : près de 5 h.
Elle a pleuré pendant une vingtaine de minutes.
Le film proposé dure 1 h 52.
Après 48 heures d'observation, la surveillance a été levée.
La coupure a duré 3h, le groupe électrogène a tenu.
Perfusion à passer sur 8 heures.
Une heure de marche lui fait le plus grand bien.
J'ai passé deux heures sur ce tableau.
La toilette complète demande 35 min avec deux soignants.
Il est resté 12 h sur le brancard.
Le trajet en ambulance a pris un quart d'heure.
Une pause d'une demi-heure est prévue au milieu.
L'audit s'est étalé sur 4 jours.
La batterie du lève-personne tient 10 h.
Durée de l'entretien : 00:45:00.
Le morceau dure 3:42, parfait pour la relaxation.
Chronomètre au test de marche : 2 min 10 s.
Autonomie annoncée de 18 heures pour la tablette.
Il faut laisser agir le désinfectant 15 minutes.
"""
TEMOINS["frequence"] = """
Changement de position toutes les 3 heures.
Surveillance des constantes toutes les 4h pendant deux jours.
Un comprimé toutes les 6 heures si douleur, sans dépasser 4 par jour.
Hydratation proposée toutes les 2 h en période de chaleur.
Trois passages par nuit sont programmés.
Le pansement se refait un jour sur deux.
La pompe délivre un bolus au maximum 1 fois par heure.
Réunion de synthèse 1 fois par mois.
Vitesse de perfusion réglée à 42 ml/h.
Débit d'oxygène à 2 l/min en continu.
La ronde a lieu 2 fois par 24h.
Lever au fauteuil 2 x 1 h par jour.
Aération des chambres 10 minutes matin et soir.
Kinésithérapie 3 séances par semaine.
La nutrition entérale coule à 80 mL/h.
Relance automatique toutes les 72 h.
"""
TEMOINS["temps_travail"] = """
Contrat de 35h hebdomadaires en CDI.
Elle passe à 28 heures à compter de septembre.
Il reste 7h30 de récupération à solder.
Le compteur affiche +12h45 en fin de mois.
Poste à temps partiel, 17,5 h par semaine.
Les heures supplémentaires atteignent 22 h ce trimestre.
La durée quotidienne ne doit pas dépasser 10 heures.
Un repos de 11 heures consécutives est obligatoire.
Le cycle prévoit des journées de 12h.
Base annuelle de 1607 heures.
Vacation de 3 h 30 facturée pour le psychiatre.
Solde débiteur : -4h15.
Quotité de 0,8 ETP sur le poste d'infirmière.
Crédit d'heures de délégation : 18h par mois.
Il me doit 2h depuis le remplacement de samedi.
Total semaine : 36h45, dont 3h de nuit.
La modulation autorise des semaines à 44 heures.
Poser 7h de RTT suffit pour la journée.
Formation comptée 6h dans le temps de travail.
Majoration appliquée sur les 8 premières heures.
"""
TEMOINS["delais"] = """
Réponse attendue sous 48h.
Vous disposez de 15 jours pour contester.
La déclaration d'accident doit être faite dans les 24 heures.
Le certificat est à transmettre sous 48 heures.
Nous reviendrons vers vous d'ici 72 h.
Préavis d'un mois, réduit à huit jours pendant l'essai.
Résultats disponibles en 2h après réception au laboratoire.
Intervention garantie en moins de 4 h.
Annulation gratuite jusqu'à 24h avant.
Le devis reste valable 90 jours.
Rappel prévu dans 3 semaines.
Le délai de prévenance est de 7 jours.
À consommer dans les 2 heures après ouverture.
Patientez 30 minutes avant de reprendre le volant.
Le mot de passe expire dans 10 jours.
"""
TEMOINS["dates"] = """
La commission siègera le 14/03/2027.
Entrée dans le service le 2 janvier.
Congés du 3 au 21 août.
Semaine 32 : deux remplacements à trouver.
Le bail court depuis 2019.
Version du 05.11.2026 du protocole.
Échéance au 1er trimestre 2027.
Il est né en 1938, dit-il souvent.
Audit prévu fin juin.
Planning 12/2026 disponible sur le portail.
La convention collective de 1966 s'applique.
"""
TEMOINS["quantites_unites"] = """
Poids ce matin : 64 kg.
Taille 1m72, IMC à 21.
Boire au moins 1,5 L par jour.
Administrer 500 mg de paracétamol.
Glycémie à 1,10 g/L.
Tension artérielle 13/8.
Fréquence cardiaque à 72 bpm.
Saturation à 96 % en air ambiant.
Température 37,2 °C.
Diurèse de 1200 ml sur la journée.
La chambre fait 18 m².
Le véhicule a parcouru 14 km.
Vitesse limitée à 30 km/h sur le parking.
Consommation de 3 500 kWh au dernier relevé.
Ampoule 60 W à remplacer dans le couloir.
Commander 24 protections taille M.
Apport calculé à 1800 kcal.
Dosage : 2 UI d'insuline rapide.
Le réfrigérateur médical affiche 5 °C.
La plaie mesure 3 cm sur 2.
Sérum physiologique, flacon de 250 ml.
Pression du matelas réglée sur 4.
Fibre à 500 Mb/s dans le bâtiment administratif.
La bouteille d'oxygène contient 5 L à 200 bars.
"""
TEMOINS["references"] = """
Dossier n° 2026-04417 transmis au service juridique.
Voir la procédure HYG-12, version 3.
Article L3121-18 du code du travail.
Facture FA-1830 en attente de validation.
Le protocole ref. 14H-B est archivé.
Ticket #8812 toujours ouvert.
Salle H12, au fond à droite.
Commande CMD-2045-17 expédiée.
Le matricule provisoire est 004512.
Bâtiment H, porte 8.
Référence du lit médicalisé : LM-900H.
Numéro de lot 22H4581, à retirer du stock.
Code de la porte : 1430B.
Chapitre 3, paragraphe 15.
Annexe 7 bis du règlement intérieur.
Formulaire cerfa à joindre en page 2.
Route D437 fermée pour travaux.
Le vaccin contre la souche H1N1 est inclus.
Ligne de bus 18, arrêt mairie.
Imprimante HP du 2e étage en panne.
Fiche FEI 2318 clôturée.
"""
TEMOINS["scores_ratios"] = """
Score MMSE à 18/30.
Douleur évaluée à 7/10.
GIR 2 retenu après évaluation.
Norton à 11, risque d'escarre élevé.
Glasgow 15, patient orienté.
L'équipe a gagné le tournoi de pétanque 13 à 8.
Taux d'occupation de 97 %.
Ratio de 1 soignant pour 10 résidents.
ADL à 4,5 sur 6.
Satisfaction des familles : 8,4/10.
Le quorum est atteint avec 9 membres sur 14.
Vote : 11 pour, 2 contre, 1 abstention.
Échelle de Braden cotée 14.
Il a obtenu 15 sur 20 à son évaluation.
Proportion du mélange : 1 pour 4.
"""
TEMOINS["telephone_numeros"] = """
En cas d'urgence, composez le 15.
Le poste interne de l'infirmerie est le 4012.
Joignable au 00 00 00 00 00 (numéro fictif).
Le 3919 reste affiché dans le hall.
Appelez le 112 depuis un mobile.
Extension 1845 pour le service paie.
Code postal 25000 pour l'envoi.
Badge n° 0830 désactivé.
Le bip du cadre de garde est le 2215.
Casier 17 attribué à la nouvelle recrue.
"""
TEMOINS["moments_vagues"] = """
La patiente a bien dormi cette nuit.
On en reparle demain matin.
Visite prévue en début d'après-midi.
Il s'agite surtout en soirée.
Je passerai après le repas.
La distribution se fait au petit déjeuner.
Nuit calme, aucun appel.
À l'heure du goûter, elle était souriante.
Merci de me rappeler dès que possible.
Le matin, il préfère rester en pyjama.
Réunion reportée à une date ultérieure.
L'équipe de jour a pris le relais.
C'est l'heure de faire le point sur nos pratiques.
Arrivée en fin de journée, très fatigué.
"""
TEMOINS["expressions_heure"] = """
Les heures de nuit sont majorées.
Il a passé de longues heures devant la fenêtre.
Le taux horaire brut passe à 13,20 euros.
Horaires à confirmer ultérieurement.
L'heure supplémentaire est payée 18 €.
À la bonne heure, le matériel est enfin livré !
Pour l'heure, aucune décision n'est prise.
La 25e heure n'existe malheureusement pas.
Les horaires de visite ont été assouplis.
Une heure d'information syndicale est accordée chaque mois.
Le forfait comprend 10 heures d'accompagnement.
Nous facturons à l'heure entamée.
"""
TEMOINS["montants_divers"] = """
Participation de 12 € pour la sortie.
Budget animation : 4 200 euros.
Augmentation de 2,5 % au 1er janvier.
Le loyer s'élève à 730 € charges comprises.
Prime de 150 euros versée en décembre.
Remboursement kilométrique à 0,52 €/km.
Le reste à charge est de 38,50 €.
Devis de 1 430 € pour la peinture.
Indemnité repas fixée à 8 h de présence minimum, soit 5 €.
Cotisation annuelle : 20 €.
"""
TEMOINS["age_effectifs"] = """
Monsieur, 84 ans, vit seul à domicile.
Enfant de 18 mois accueilli à la halte-garderie.
Le service compte 32 lits.
Douze résidents participent à la chorale.
Ancienneté de 14 ans dans la structure.
Trois agents absents cette semaine.
Capacité de la salle : 49 personnes.
Il a arrêté de fumer depuis 20 ans.
"""
TEMOINS["courriel_admin"] = """
Veuillez trouver ci-joint le compte rendu en 4 pages.
Merci de compléter les 3 rubriques manquantes.
La pièce jointe pèse 2,4 Mo.
J'ai bien reçu vos 2 messages.
Merci de signer les deux exemplaires.
Le registre comporte 120 feuillets numérotés.
Envoyez 1 copie au siège et 1 à la mairie.
Cordialement, le service des ressources humaines, bureau 204.
"""
TEMOINS["sms"] = """
J'arrive dans 10 min.
Encore 5 minutes et je suis là.
Tu peux garder les petits 2h samedi ?
Bouchon, j'ai 20 min de retard.
Je finis dans une heure env.
Prends 2 baguettes stp.
T'as fait tes 35h là non ?
Rappelle-moi quand t'as 5 min.
"""
TEMOINS["abreviations_h"] = """
Hôpital de jour : 2 H et 3 F inscrits ce mois.
Unité composée de 14 H et 16 F.
Le lot H24 désigne la surveillance continue.
Une présence 24h/24 est assurée.
Service disponible 7j/7 et 24 h/24.
Le bilan des 24 h montre une diurèse correcte.
Antigène HLA-B27 recherché.
Protocole J1-J7 après retour à domicile.
ECBU des 24h à refaire.
"""
TEMOINS["complements"] = """
Le jeûne de 12 heures doit être respecté.
La garde de 24 h est suivie d'un repos.
Un bain de 10 à 15 minutes suffit.
Compter 2 à 3 h de récupération après l'examen.
La demi-journée vaut 3h50 au compteur.
Il marche 200 mètres sans canne.
La liste d'attente compte 57 noms.
Le cycle de lavage prend 1h10.
La mise à jour a nécessité 25 min d'arrêt du logiciel.
Délai moyen de décroché : 40 secondes.
Entre 6 et 8 heures de sommeil sont recommandées.
La marge de tolérance est de 5 minutes au pointage.
L'équipe a cumulé 310 heures de formation cette année.
Une sieste de 20 à 30 min est conseillée.
Réserver 1 h par semaine aux écrits.
La cure dure 21 jours.
Il faut 4 h pour que l'effet se dissipe.
Stage de 140 heures à valider.
La réunion a débordé de 20 minutes.
Autotest glycémique 3 fois par jour.
Le salarié a travaillé 9h sans pause suffisante.
Demande à traiter sous huitaine.
Il reste 2 places pour la sortie de vendredi.
La consigne est d'attendre 1 h entre les deux collyres.
Matelas à retourner tous les 3 mois.
La visite guidée dure environ 1h15.
"""

# Valeurs attendues en nombre exact de phrases
def lignes(groupes):
    for forme, bloc in groupes.items():
        for l in bloc.strip().split("\n"):
            yield re.sub(r"_\d+$", "", forme), l.strip()

def construire():
    out = []
    for famille, groupes in (("heure", HEURES), ("temoin_heure", TEMOINS)):
        ls = list(lignes(groupes))
        assert len(ls) >= 250, (famille, len(ls))
        # Excédent retiré à intervalles réguliers (déterministe, toutes formes conservées)
        n, exces = len(ls), len(ls) - 250
        retirer = {int((i + 0.5) * n / exces) for i in range(exces)} if exces else set()
        ls = [x for i, x in enumerate(ls) if i not in retirer]
        for i, (forme, brut) in enumerate(ls, 1):
            valeurs = re.findall(r"\{([^{}]*)\}", brut)
            texte = brut.replace("{", "").replace("}", "")
            assert bool(valeurs) == (famille == "heure"), brut
            assert all(v in texte for v in valeurs), brut
            out.append({"id": f"{famille}-{i:03d}", "text": texte, "famille": famille,
                        "forme": forme, "valeurs": valeurs})
    assert len({o["text"] for o in out}) == len(out) == 500
    return out

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    with open(a.out, "w", encoding="utf-8") as f:
        for o in construire():
            f.write(json.dumps(o, ensure_ascii=False) + "\n")
