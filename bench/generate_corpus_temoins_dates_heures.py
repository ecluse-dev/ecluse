#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Corpus témoin aveugle (dates / heures), 100 % synthétique, écrit à la main.

Dans les blocs, « @nom » ouvre une forme ; chaque autre ligne est une phrase ;
les valeurs attendues sont entre accolades (retirées du texte produit).
Conventions : le jour de la semaine et l'article restent hors de la valeur ;
une plage elliptique (« 3 au 7 mars », « 14 et 16 h ») forme une seule valeur.
"""

import argparse
import collections
import json
import re

DATES = """
@jj/mm/aaaa
La réunion de synthèse est fixée au {14/03/2025} en salle du deuxième étage.
Le contrat prend effet le {01/09/2024} pour une période d'essai de deux mois.
Merci de retourner la convention signée avant le {30/06/2025}.
Chute sans conséquence constatée le {07/11/2024} dans le couloir.
Votre demande de congés du {22/04/2025} a bien été enregistrée.
Le dernier bilan sanguin date du {18/01/2025}.
Facture émise le {05/02/2025}, à régler sous trente jours.
Sortie d'hospitalisation prévue le {12/08/2025} si l'état reste stable.
La visite de la commission de sécurité a eu lieu le {19/10/2023}.
Absence injustifiée relevée les {03/03/2025} et {04/03/2025}.
Le projet personnalisé sera réévalué au plus tard le {15/12/2025}.
Pansement refait le {28/05/2025}, plaie propre et non inflammatoire.
L'avenant signé le {9/7/2024} remplace le précédent.
Je vous confirme notre entretien du {6/10/2025}.
Formation incendie obligatoire : session du {24/09/2025}.
Vaccination antigrippale réalisée le {21/10/2024}.
Compte rendu rédigé à la suite du comité du {11/06/2025}.
La période couverte va du {01/01/2024} au {31/12/2024}.
La fiche de poste a été actualisée le {16/04/2025}.
Déclaration d'accident du travail transmise le {21/05/2025}.
Le mandat de l'élu expire le {14/12/2027}.
Nous avons changé de mutuelle le {01/01/2025}.
L'évaluation des risques a été signée le {26/03/2024}.
@jj/mm/aa
RDV kiné confirmé le {12/05/25}.
Entrée dans le service : {03/02/24}.
Relevé arrêté au {31/03/25}, voir pièce jointe.
Bon de commande validé le {17/06/25} par la direction.
Dernière mise à jour du protocole : {08/01/25}.
Transmission du {25/11/24} : refus du traitement du soir.
Devis reçu le {2/4/25}, en attente de signature.
Stagiaire présent du {06/01/25} au {14/02/25}.
Arrêt prolongé jusqu'au {19/09/25}.
Contrôle des extincteurs fait le {10/10/24}.
Courrier posté le {29/08/25} en recommandé.
Fin de CDD au {30/04/26}.
@jj/mm
On se voit le {12/06} pour préparer le planning d'été.
Peux-tu me remplacer le {23/12} ?
Je pose un RTT le {02/05}.
Réunion d'équipe reportée au {17/09}.
La famille passera le {08/07} dans la journée.
Prise de sang à jeun programmée le {26/02}.
Merci de noter : inventaire de la pharmacie le {30/11}.
Le {4/3}, nous accueillons deux nouveaux résidents.
Sortie à la ferme pédagogique prévue le {19/6}, pensez aux casquettes.
Pas de kiné entre le {10/08} et le {25/08}.
Coucou, tu travailles le {31/12} finalement ?
Entretien annuel déplacé au {14/01}.
Le repas de fin d'année aura lieu le {18/12} au réfectoire.
Livraison des protections attendue le {07/04}.
Remise des fiches de souhaits avant le {15/03}, sans faute.
Il a présenté de la fièvre dans la nuit du {21/01} au {22/01}.
Je serai absente à partir du {09/10}.
Nouvelle tournée appliquée dès le {03/11}.
Tu me confirmes pour la réunion du {05/09} ?
Le traiteur vient le {20/12}, prévoir la salle.
J'ai noté une nouvelle chute le {13/04}.
On reprend les ateliers à partir du {05/01}.
Pensez à pointer correctement le {29/05}.
@jj.mm.aaaa
Procès-verbal approuvé le {13.02.2025}.
Attestation délivrée le {27.05.2024} à la demande de l'intéressé.
La présente note annule celle du {04.09.2023}.
Échéance du bail : {31.10.2026}.
Dossier complet reçu le {16.06.2025}.
Consultation mémoire réalisée le {22.01.2025}.
Audit interne conduit le {08.04.2025} dans les trois unités.
Ordonnance renouvelée le {11.11.2024}.
Réponse attendue pour le {20.03.25} au plus tard.
Visite médicale passée le {5.6.25}.
Point trésorerie au {30.09.25}.
Le {14.07}, l'accueil de jour sera fermé.
Commande à passer avant le {25.08}.
Contrat de maintenance reconduit le {02.01.2025}.
Relevé de compteur effectué le {29.09.2024}.
Décision notifiée à l'agent le {17.04.25}.
@jj-mm-aaaa
Export généré le {15-04-2025} depuis le logiciel de soins.
Date d'effet de la mutation : {01-03-2025}.
Signature électronique apposée le {23-07-2024}.
Ticket ouvert le {09-12-2024}, toujours sans réponse.
Inspection annoncée pour le {17-02-2026}.
Archivage des dossiers clos au {31-12-23}.
Intervention du plombier le {06-05-25}.
Rappel envoyé le {28-02-2025} à l'ensemble des salariés.
Extraction du registre du personnel au {01-07-2025}.
Mise en service du nouveau standard : {12-11-2024}.
@jj mm aaaa
Fait à Besançon, le {12 05 2025}.
Date de la demande : {03 11 2024}.
Reçu au secrétariat le {21 08 2025}.
Validité de la carte professionnelle jusqu'au {14 02 2027}.
@ISO
La sauvegarde du {2025-03-18} a échoué sur le serveur de fichiers.
Version du planning publiée le {2024-12-02}.
Journal : admission enregistrée le {2025-07-09}.
Nommez le fichier cr_reunion suivi de la date, par exemple {2025-01-27}.
Licence logicielle expirant le {2026-06-30}.
Tableau actualisé le {2025-10-05} par le service qualité.
Entre le {2025-02-01} et le {2025-02-28}, douze signalements ont été saisis.
Échéancier : premier versement le {2025-04-15}.
Données extraites le {2023-09-12}.
Point de situation au {2025/05/31}.
Lot réceptionné le {2024/11/08}.
Clôture des inscriptions fixée au {2025/09/01}.
Paramétrage modifié le {2025-08-21} par l'administrateur.
Prochaine revue prévue le {2026-03-02}.
@jour mois année
La charte de bientraitance a été signée le {18 juin 2024}.
La convention a été renouvelée le {3 mars 2025}.
Nous avons reçu votre courrier du {17 janvier 2025}.
Le conseil de la vie sociale se réunira le {12 juin 2025}.
Depuis le {8 avril 2024}, les transmissions sont informatisées.
L'audience est renvoyée au {22 septembre 2025}.
Votre contrat à durée indéterminée débute le {6 octobre 2025}.
La déclaration d'événement indésirable du {29 novembre 2024} reste ouverte.
Le certificat médical établi le {14 février 2025} est joint au dossier.
Le service rouvrira le {25 août 2025} après travaux.
Par délibération du {9 décembre 2024}, le budget a été adopté.
La grille indiciaire applicable au {1 janvier 2026} figure en annexe.
La période d'observation s'est achevée le {31 juillet 2025}.
Suite à notre échange du {5 mai 2025}, je vous transmets le devis.
La cellule de crise a été activée le {19 mars 2020}.
L'arrêté du {28 mai 2023} précise les modalités de contrôle.
Lundi {16 juin 2025}, la direction recevra les délégués.
Il a intégré le foyer le {2 septembre 2024} en accueil temporaire.
Les élections professionnelles auront lieu le {10 décembre 2026}.
La formation des nouveaux arrivants a commencé le {7 janvier 2025}.
Le jugement rendu le {14 novembre 2024} confirme la mesure.
Nous fêterons les dix ans de l'unité le {19 septembre 2026}.
La déclaration annuelle a été déposée le {27 février 2025}.
Un avertissement lui a été notifié le {16 juillet 2024}.
L'accord d'entreprise a été conclu le {4 mars 2022}.
Les locaux ont été réceptionnés le {30 août 2024}.
La note de service du {11 avril 2025} reste en vigueur.
@jour mois sans année
Rendez-vous chez le dentiste le {4 février}, prévoir un accompagnant.
La fête des familles est prévue le {21 juin}.
Pense à ramener les clés avant le {15 mars}.
Fermeture du self le {14 juillet} et le {15 août}.
Jeudi {11 septembre}, réunion avec les mandataires.
On a calé la synthèse au {27 mai}.
Depuis le {3 janvier}, son sommeil s'est nettement amélioré.
Je vous propose le {18 novembre} ou le {20 novembre}.
Les plannings du {8 avril} à la fin du mois sont à revoir.
Merci pour votre accueil du {12 mars}.
Le ramonage est programmé le {7 octobre}.
La prochaine paie sera virée le {28 février}.
Son anniversaire d'embauche tombe le {30 juin}.
Dernier délai pour les inscriptions : {5 décembre}.
La coiffeuse repassera le {9 janvier}.
Le {26 décembre}, seule la permanence téléphonique est assurée.
Les travaux de toiture démarrent le {2 avril}.
Peux-tu bloquer le {23 mai} dans ton agenda ?
Mardi {19 août}, sortie au lac pour le groupe B.
La commission menus se tient le {6 novembre}.
Le pédicure sera là le {18 mars}.
Apportez un gâteau le {29 juin} si vous pouvez.
Elle a appelé sa sœur le {7 mai}.
Le changement d'équipe prend effet le {15 juin}.
Nous serons en sous-effectif le {10 mai}.
Vendredi {22 août}, pot de départ en salle de pause.
Le devis reste valable jusqu'au {28 mars}.
@1er
Les nouveaux tarifs s'appliquent à compter du {1er janvier 2026}.
Elle prendra son poste le {1er septembre}.
Le {1er mai}, les effectifs de dimanche s'appliquent.
Changement de prestataire blanchisserie au {1er avril 2025}.
Loyer prélevé le {1er juillet}.
Depuis le {1er octobre 2024}, le badge est obligatoire.
Merci d'envoyer vos vœux de mobilité avant le {1er mars}.
Le {1er novembre} tombe un samedi cette année.
Reprise à mi-temps thérapeutique le {1er février 2025}.
Le protocole canicule est activé du {1er juin} au {15 septembre}.
Entrée en vigueur : {1er août 2025}.
Prochain point d'étape le {1er décembre}.
Rdv le {1er juin}, ok pour toi ?
La nouvelle mutuelle démarre au {1er janvier}.
Transfert effectif le {1er juillet 2025}.
Les congés d'été s'ouvrent le {1er juin}.
@abréviations de mois
Dispo le {12 janv.} ou le {14 janv.} ?
Planning du {3 févr. 2025} validé.
CR de la réunion du {21 sept.} en pièce jointe.
Prochaine CME le {9 oct. 2025}.
Congés posés le {24 déc.}, accord du cadre.
Livraison reportée au {5 nov.} par le fournisseur.
Formation gestes d'urgence le {18 avr.}.
Arrivée du nouvel interne le {3 nov. 2025}.
Bilan envoyé le {27 juil.} au médecin traitant.
Audit reprogrammé au {11 juill. 2025}.
Visite du bâtiment le {16 déc. 2024}.
Signature prévue le {7 févr.} chez le notaire.
Inscription close le {30 sept. 2025}.
Fin de mission le {15 janv. 2026}.
RDV tel le {4 fév} avec la tutrice.
Dépôt du dossier avant le {20 jan}.
Permanence syndicale le {8 déc} en salle polyvalente.
Rdv orthophoniste le {6 janv.} avec accompagnement.
Réunion des délégués le {12 nov.} en visio.
Retour du prêt de matériel le {25 févr.}.
Cérémonie des médailles le {19 déc.}.
Clôture de paie le {26 sept.}.
Départ en retraite le {31 oct. 2025}.
@mois année
L'établissement a changé de logiciel de paie en {mars 2024}.
Les premiers troubles de la marche sont apparus en {septembre 2023}.
Nous visons une ouverture de l'unité en {janvier 2027}.
Le rapport d'activité de {décembre 2024} est disponible.
Elle exerce comme référente qualité depuis {juin 2022}.
La certification a été obtenue en {novembre 2023}.
Budget prévisionnel révisé en {octobre 2025}.
Son dernier séjour en soins de suite remonte à {février 2024}.
La prime sera versée avec le salaire d'{avril 2025}.
Les effectifs d'{août 2024} étaient très tendus.
Mise à jour du livret d'accueil prévue pour {mai 2026}.
Le marché public arrive à terme en {juillet 2026}.
Relevé des heures supplémentaires de {janv. 2025}.
Maintenance de l'ascenseur planifiée en {sept. 2025}.
La dernière grosse fuite remonte à {novembre 2024}.
Nous avons repris la gestion du service en {avril 2023}.
Un renfort est espéré pour {juin 2026}.
L'enquête de satisfaction d'{octobre 2024} reste la référence.
@mm/aaaa
Diplôme d'aide-soignant obtenu en {07/2019}.
Poste occupé de {09/2020} à {03/2023}.
Péremption du lot : {11/2026}.
Carte bancaire de service valable jusqu'en {05/2027}.
Évaluation externe réalisée en {10/2024}.
Bulletin de paie {02/2025} à corriger.
Antécédent de fracture du poignet en {04/2021}.
Contrat d'apprentissage {09/2024} à {08/2026}.
Le bail du local annexe court jusqu'en {08/2028}.
Habilitation électrique obtenue en {03/2024}.
@mois seul avec jour sous-entendu
Je rentre le {15 août}, on en reparle à mon retour.
Absente la semaine du {10 mars}.
La quinzaine du {4 au 18 juillet} sera assurée par l'équipe de renfort.
Il sera hospitalisé du {3 au 7 février}.
Les vendanges solidaires ont lieu les {13 et 14 septembre}.
Stage d'observation du {5 au 9 mai 2025}.
Fermeture annuelle du {22 décembre} au {2 janvier}.
Je suis en formation les {2, 3 et 4 juin}.
Grève annoncée les {18 et 19 novembre 2025}.
Entre le {28 avril} et le {9 mai}, pas de transport adapté.
Les travaux dureront du {12 au 30 janvier 2026}.
Astreinte pour toi les {24 et 25/12}.
Congé paternité du {07/04} au {02/05}.
Vacances du {14 au 28/07} validées.
@plages à tiret
Remplacement assuré sur la période {12/05/2025}-{23/05/2025}.
Colonie adaptée : {07/07}-{18/07}.
Semaine {3-7 mars} : effectif réduit en cuisine.
Fermeture {24/12}-{01/01}, bonnes fêtes à tous.
Session de recyclage {9-10 oct. 2025}.
Exercice budgétaire {01.01.2025} – {31.12.2025}.
@jour de semaine + quantième
Tu peux échanger ta garde de samedi {14/06} avec moi ?
Le docteur passera {vendredi 13}.
On se retrouve {mardi 8} pour le point hebdo.
Je ne serai pas là {jeudi 22}, merci de noter.
La livraison est calée {lundi 3}.
Sortie cinéma confirmée pour {mercredi 17}.
Tu es d'astreinte {samedi 27}, ne l'oublie pas.
La paie tombera {mardi 29}.
@dates multiples
Entretien initial le {06/01/2025}, bilan intermédiaire le {07/04/2025}, clôture le {30/06/2025}.
Les injections ont été faites le {2 mars}, le {30 mars} et le {27 avril}.
Trois chutes notées : {04/02}, {11/02} et {19/02}.
Réunions du trimestre : {15 janv.}, {12 févr.} et {19 mars}.
La demande du {03/09/2024} a été relancée le {14/10/2024} puis le {2 décembre 2024}.
Arrivée le {2025-06-02}, départ le {2025-06-13}.
Deux absences signalées : le {12/05} et le {19/05}.
Sessions proposées les {8 octobre} et {22 octobre}.
Le courrier daté du {3 avril} a été reçu le {7 avril}.
@SMS et style relâché
slt, tu bosses le {17/8} ?
ok pr le {5 mars} alors, je préviens la cheffe
dsl je peux pas le {21/04}, gamin malade
rdv banque {12/9} oublie pas la fiche de paie
le doc a dit retour le {8/11} si tt va bien
formation décalée au {26 JUIN}, fais passer
jsuis en repos le {30/1} et le {31/1}
on fait le pot de départ le {19 sept} ?
pas là le {14/2}, tu prends ma suite ?
c bon pour le {10 oct}, j'ai vu avec la chef
@en-têtes et champs administratifs
Date de l'incident : {13/07/2025} ; lieu : salle à manger.
Objet : réunion du {4 septembre 2025}.
Lons-le-Saunier, le {22 octobre 2025}
Date d'embauche : {16/11/2015} ; ancienneté reprise.
Réf. courrier du {07.03.2025}, restée sans suite.
MAJ {18/02/2025} : allergie aux pansements adhésifs signalée.
Admission : {29/09/2025} — sortie envisagée : {10/10/2025}.
Signé à Dole le {3 juin 2025} en deux exemplaires.
Date de sortie : {08/12/2025} ; destination : retour au domicile.
Besançon, le {9 septembre 2025}
@phrases courantes formes mêlées
La mesure de protection a été prononcée le {12 avril 2022}.
Nous n'avons plus de nouvelles depuis le {6 mars}.
Le plan bleu a été révisé le {23 mai 2025}.
Merci d'avoir répondu à mon message du {09/05}.
La période de préavis court jusqu'au {14 novembre 2025}.
Aucune crise observée depuis le {17 août}.
Le véhicule passe au contrôle technique le {05/11/2025}.
L'ergothérapeute viendra évaluer le logement le {24 mars}.
Son traitement a été modifié le {02/12/2024} par le psychiatre.
La médaille du travail sera remise le {13 décembre}.
J'ai transmis le signalement à l'agence le {8 janvier 2025}.
Prochain versement de la subvention : {15/07/2026}.
Elle a repris la marche avec déambulateur le {20 février}.
Le marché de Noël de l'atelier ouvre le {6 décembre}.
Les dossiers de bourse sont à rendre pour le {31 mai 2026}.
Retour de permission attendu dimanche {18/05}.
Nous clôturons les comptes au {31 décembre 2025}.
La nouvelle charte informatique date du {10 juin 2024}.
Panne de la chaudière signalée le {27/01/2025}.
Passage de l'assistante sociale convenu le {3 octobre}.
"""

HEURES = """
@14h30
La réunion de service commence à {14h30}.
Lever effectué à {7h15}, toilette au lavabo.
Merci d'arriver pour {8h45} devant l'accueil.
Traitement du soir distribué à {19h30}.
Appel de la famille reçu à {16h10}.
Le transport adapté passera à {9h20}.
Chute découverte à {3h40} par la veilleuse.
Entretien prévu à {10h30} dans mon bureau.
La navette repart à {17h45}, soyez à l'heure.
Glycémie contrôlée à {11h50} avant le repas.
Ouverture du portail à {6h30}.
Il s'est rendormi vers {4h15}.
Point rapide à {13h45} avec les stagiaires ?
La pharmacie ferme à {18h30} le samedi.
Début de la conférence : {9h30} précises.
Retour de sortie noté à {22h05}.
Prise de poste à {05h45} pour la cuisine.
Visio avec la tutrice à {15h15}.
Le bus scolaire dépose le groupe des petits à {16h50}.
La séance de balnéo est programmée à {10h45}.
Le médecin du travail reçoit à partir de {8h20}.
L'agent d'astreinte est arrivé à {1h35}.
Le repas du soir est avancé à {18h45}.
Fin de l'intervention notée à {11h25}.
@14 h 30
L'audience est fixée à {14 h 30}.
Le comité se réunira à {9 h 00} en salle du conseil.
Les visites sont possibles jusqu'à {19 h 30}.
Notre entretien débutera à {11 h 15}.
La coupure d'eau prendra fin vers {16 h 45}.
Le patient a été vu à {08 h 10} par l'interne.
Merci de libérer la salle pour {12 h 30}.
La formation reprendra à {13 h 45}.
Le standard répond à partir de {7 h 45}.
L'exercice d'évacuation aura lieu à {10 h 20}.
La garde se termine à {21 h 15}.
Nous avons quitté l'établissement à {17 h 50}.
Le prélèvement doit partir avant {10 h 45}.
Il a sonné à {2 h 25} pour une douleur à la hanche.
La commission d'admission siégera à {9 h 30}.
L'accueil fermera exceptionnellement à {15 h 45}.
Le prochain point sécurité est à {11 h 40}.
La relève commence à {20 h 45} sans faute.
@14h
RDV demain à {14h}.
On mange à {12h} aujourd'hui.
Il faut être prêt pour {8h}.
Je passe te prendre à {18h} ?
Ronde de nuit effectuée à {2h}, rien à signaler.
La collation est servie à {16h}.
Fermeture des volets à {21h}.
Je finis à {15h}, on s'appelle après.
Le médecin coordonnateur sera là dès {9h}.
Son insuline est à faire à {7h} pile.
La salle est réservée à partir de {17h}.
Coucher accompagné vers {20h}.
Réveil difficile à {10h}, somnolent.
Le self ouvre à {11h}.
On démarre à {9h}, café avant.
La banque ferme à {17h}, dépêche-toi.
L'éducatrice le récupère à {16h}.
Le minibus part à {7h} pour l'atelier.
@14 h
La séance débutera à {14 h} précises.
Le courrier est relevé à {16 h}.
La permanence commence à {8 h} et le samedi à {9 h}.
Les résidents se retrouvent au salon vers {15 h}.
Une relève est organisée à {21 h}.
La cérémonie est prévue à {11 h} au jardin.
Il est sorti fumer à {23 h} sans prévenir.
L'atelier mémoire a lieu à {10 h} chaque semaine.
La distribution des repas démarre à {12 h} en unité protégée.
Merci de me rappeler après {18 h}.
Le véhicule doit être rendu avant {19 h}.
Le gardien verrouille le bâtiment à {22 h}.
Le bilan collectif se tiendra à {14 h}.
La distribution du linge a lieu vers {17 h}.
Une alarme a retenti à {4 h}.
Merci d'être présents à {10 h}.
@14:30
Créneau confirmé : {14:30}, bureau des admissions.
Départ du minibus {08:15}, retour {17:30}.
Log : connexion au dossier à {03:12}.
Votre rendez-vous du jour est à {10:40}.
La webconférence ouvre à {09:00}.
Heure de la constatation : {23:55}.
Dernière synchronisation à {18:02}.
Repas thérapeutique à {12:15} en salle d'activité.
Appel manqué à {16:47}, rappeler la sœur.
La nuit de garde débute à {20:45}.
Message reçu à {07:58}.
Créneau libre à {15:20} si besoin.
Prochain rendez-vous : {11:00}, cabinet 2.
Trace d'appel à {21:37}.
Ouverture des portes {13:30}.
Clôture du scrutin à {16:00}.
@hh:mm:ss
Alarme incendie déclenchée à {14:32:05}.
Badge lu à l'entrée nord à {07:59:48}.
Transmission enregistrée à {22:10:31} sur la tablette.
Le serveur a redémarré à {02:00:14}.
Appel malade acquitté à {05:17:53}.
@14H30
REUNION CSE À {14H30} EN SALLE B.
Accueil des familles à partir de {15H}.
Ne pas déranger avant {9H30}.
Sortie piscine : départ {13H45}.
Fermeture exceptionnelle à {16H} ce vendredi.
Le code change à {00H00}.
@14 heures
Nous vous attendons à {14 heures} au secrétariat.
La réunion a été levée à {17 heures}.
Le jardin est fermé à partir de {20 heures}.
Elle s'est plainte de vertiges vers {10 heures}.
L'inventaire commencera à {8 heures} du matin.
Le tribunal nous a convoqués pour {9 heures}.
Les soins de nursing se terminent généralement à {11 heures}.
Il a demandé son café à {6 heures}.
La visite ministérielle est annoncée à {15 heures}.
Présentez-vous à {13 heures} muni de votre convocation.
L'assemblée générale débutera à {18 heures}.
Il est rentré vers {22 heures}.
La coupure est programmée à {6 heures}.
@14 heures 30
Le conseil ouvrira à {14 heures 30}.
La séance fut suspendue à {16 heures 45}.
Nous avons constaté l'absence à {7 heures 10}.
Le car est prévu à {8 heures 20} sur le parking.
La distribution commence à {18 heures 15}.
Il a été transféré aux urgences à {1 heure 30}.
Le rendez-vous est confirmé pour {10 heures 45}.
La permanence s'achève à {19 heures 30}.
@en lettres
On se retrouve à {huit heures} devant la mairie.
Elle prend son petit-déjeuner vers {neuf heures et quart}.
Le spectacle démarre à {quinze heures trente}.
Il s'est levé à {cinq heures moins le quart}, très agité.
Réunion à {dix heures et demie}, ne l'oublie pas.
La famille arrivera vers {onze heures}.
Je passerai à {quatre heures moins dix}.
La relève de nuit se fait à {vingt et une heures}.
Goûter servi à {quatre heures}.
Sois là à {sept heures et demie} si tu peux.
On dîne à {sept heures} ici.
Il s'est présenté à {deux heures et demie} du matin.
Le cours commence à {six heures moins vingt}.
@h et quart / demie en chiffres
RDV à {9h et quart}.
Je serai là vers {8 h et demie}.
On démarre à {2h et demie}, après la sieste.
Passe à {5h moins le quart} au bureau.
Le repas est servi à {midi et quart}.
La visite se termine à {midi et demi}.
@midi et minuit
Le courrier doit être signé avant {midi}.
Il n'a rien mangé à {midi}.
L'astreinte bascule à {minuit}.
On l'a retrouvée debout peu après {minuit}.
Je t'appelle vers {midi} si ça te va.
Le portail automatique se verrouille à {minuit}.
La livraison est attendue pour {midi}.
La pompe a été changée à {minuit} précise.
Elle doit prendre ce comprimé à {midi}.
La garde change à {minuit} ce soir.
On ferme le secrétariat à {midi}.
@plage 8h-12h
Le bureau est ouvert de {8h} à {12h}.
Permanence RH de {13h30} à {16h30}.
Atelier cuisine entre {10h} et {11h30}.
Poste du matin : {6h45}-{14h15}.
Poste d'après-midi {13h30}-{21h00} pour toi.
Nuit de {21h} à {7h}, merci pour le remplacement.
Visites autorisées de {14h} à {18h}.
Kiné dispo {9h}-{11h} jeudi.
La ligne est joignable de {9 h} à {17 h 30}.
Coupure électrique prévue de {5h} à {5h45}.
Accueil de jour : {9:00}-{16:30}.
Horaires d'été : {07:30}–{15:00}.
Consultations de {08h30} à {12h00} puis de {14h00} à {17h00}.
Le service social reçoit de {9h30} à {11h45}.
Créneau jardinage {15h}-{16h30}.
Fermeture pour inventaire de {12h} à {14h}.
La salle snoezelen est libre de {10 h 30} à {11 h 30}.
@plage elliptique
Le technicien passera entre {14 et 16 h}.
Réunion prévue de {10 à 12h}.
Appelle-moi entre {17 et 18h}.
Créneau de douche de {8 à 9 h} réservé à l'aile nord.
La sieste s'étend généralement de {13 à 15 heures}.
Passage du coiffeur de {9 à 11h30}.
Le livreur annonce un passage entre {8 et 10h}.
La coupure aura lieu de {1 à 3 h} du matin.
@planning
Lundi M : {07:00}-{14:30} ; mardi S : {13:45}-{21:15}.
Coupé : {7h}-{11h} / {17h}-{20h30}.
Renfort week-end {10h}/{18h} en unité Alzheimer.
AS matin {6h30}/{13h50}, IDE {7h}/{19h}.
Cadre présent {8h30} - {17h}, absent le temps du déjeuner.
Lingerie : début {05:30}, fin {12:45}.
@SMS
jarrive à {18h20}
t là à {9h} ou pas ?
on se capte à {17h30} devant le portail
g fini a {21h}, je t'appelle
bus raté, je serai là vers {8h50}
rdv {14h15} chez le doc pr papa
dors pas avant {23h}, envoie qd tu veux
relève avancée à {20h30} ce soir
tkt je passe vers {12h45}
reunion {16h} annulée
je sors à {19h15} promis
tu peux me prendre à {7h45} demain ?
le chef veut nous voir à {11h}
@précision et approximation
Il est arrivé aux alentours de {19h}.
La crise a débuté à {4h05} environ.
Merci d'être là à {13h} pétantes.
Elle a réclamé sa fille dès {17h}.
Le calme est revenu après {1h} du matin.
Traitement pris avec retard, à {10h25} au lieu de {8h}.
La réunion, prévue à {15h}, a commencé à {15h20}.
À {6h} tapantes, il était déjà habillé.
Vers {3 h} du matin, déambulation dans le couloir.
Passé {22h}, l'entrée se fait par l'arrière.
Il a quitté la table à {12h35} précises.
Aux environs de {2h}, des cris ont été entendus.
Pas avant {10h}, s'il vous plaît.
@dictée et comptes rendus
Constantes prises à {8h05} : apyrétique.
À {11h40}, le résident refuse de se rendre au réfectoire.
Appel au médecin de garde à {0h20}, consigne de surveillance.
Arrivée du SMUR à {2h48}, départ à {3h30}.
Surveillance neurologique débutée à {18h05}.
Alimentation reprise à {12h10} après avis médical.
Perfusion posée à {9h55} au bras gauche.
Contention retirée à {7h30} selon prescription.
Famille informée par téléphone à {13h05}.
Retour du scanner à {16h35}, résultats en attente.
Bolus administré à {20h10}.
Dernière miction notée à {5h25}.
Extubation réalisée à {10h12}.
Nouvelle prise de tension à {14h25}.
Résident retrouvé au jardin à {17h05}.
Prothèses auditives remises à {8h35}.
@courriels
Je vous propose un échange jeudi à {11h30}.
Pouvez-vous décaler notre point à {16h15} ?
La salle Comtoise est réservée pour nous à {9h}.
Je serai injoignable à partir de {15h30}.
Merci de déposer vos fiches avant {17h}.
Le serveur sera redémarré ce soir à {22h30}.
Le lien de connexion vous sera envoyé à {8h}.
Notre train arrive à {10h52}, inutile de venir avant.
La signature aura lieu à {14h45} chez l'employeur.
Je vous rappellerai demain à {9h15}.
Seriez-vous libre à {17h30} mercredi ?
L'entretien téléphonique est calé à {12h45}.
Je publierai le planning à {18h}.
@affichage
Messe au salon à {10h30} dimanche.
Loto à {14h30}, venez nombreux !
Diffusion du film à {20h15} en salle commune.
Gymnastique douce : rendez-vous à {10 h 15}.
Marché sur le parvis dès {8h}.
Chorale à {15:45} avec les bénévoles.
@heures multiples
Médicaments à {8h}, {12h}, {18h} et {21h}.
Aérosols prévus à {9h} puis à {17h}.
Trois appels : {1h10}, {2h35} et {4h50}.
Les navettes partent à {7h40}, {12h20} et {18h40}.
Tension prise à {7h} et revue à {19h}.
Changements de position à {22h}, {1h} et {4h}.
Le standard ferme à {12h} et rouvre à {13h30}.
Il a mangé à {12h15} et goûté à {16h05}.
Biberons d'eau gélifiée proposés à {10h}, {15h} et {17h}.
Les appels ont eu lieu à {9h05} et à {9h50}.
@h avec minutes notées m ou min
Appel enregistré à {14h07min}.
Début de la séance à {09h30min}.
Heure de fin relevée : {17h45m}.
Départ constaté à {18 h 12 min}.
@autres tournures
La benne sera enlevée à {7h55}.
Son appel de {4h40} concernait une fuite d'eau.
Le dentiste nous attend à {15h40}.
Nous avons levé la séance à {19h10}.
La pointeuse affiche {13h02} pour son arrivée.
Ne venez pas avant {14h15}, la salle est prise.
Le rendez-vous de {13h15} est maintenu.
La pause de {10h} est supprimée ce jour.
Le créneau de {18h45} reste disponible.
Le transport de {07h50} a été annulé par la société.
L'injection de {20h} n'a pas été tracée.
Le soin de {11h} a été repoussé.
La tournée de {6h15} est à couvrir d'urgence.
Sa sortie de {16h} a été refusée.
À partir de {19h}, seule la porte principale reste ouverte.
Jusqu'à {11h15}, je suis en entretien.
Heure de coucher habituelle : {21h30}.
Heure de lever souhaitée : {9h}.
Dernier repas pris la veille à {19h15}.
À jeun depuis {minuit}, bloc prévu à {8h30}.
La piscine nous accueille à {14h10}.
Mon service commence à {13h}, pas avant.
On ferme la boutique de l'atelier à {17h15}.
La blanchisserie livre chaque matin vers {6h50}.
Le psychologue reçoit sans rendez-vous à {13h30}.
Extinction des feux du salon à {23h30}.
L'ambulance est commandée pour {7h20}.
Le veilleur a signé la feuille à {21h05}.
Couché à {19h45}, il s'est relevé à {20h05}.
Surveillance renforcée à partir de {17h30}.
Le prochain car pour Vesoul est à {18h12}.
La réception des marchandises s'arrête à {11h45}.
J'ai noté l'incident à {15h50} dans le cahier.
Elle prend son somnifère à {22h15}.
La cuisine centrale appelle à {10h05} pour les effectifs.
Fin de la permission fixée à {18h} dimanche.
Le cours de {18h} est complet.
La visite de {15h30} est reportée.
Depuis {6h}, la chaudière est à l'arrêt.
Après {20h45}, merci d'utiliser l'interphone.
"""

TEMOINS_DATE = """
@douleur x/10
Douleur évaluée à 3/10 au repos.
EVA à 7/10 lors de la mobilisation.
Il cote sa douleur 5/10 après le pansement.
Céphalées à 4/10, paracétamol donné.
Douleur passée de 8/10 à 2/10 après antalgique.
EN 6/10 à l'appui sur le talon.
Elle dit avoir 1/10, quasiment rien.
Lombalgie cotée 9/10 ce matin.
Douleur 2/10 au repos et 5/10 à la marche.
Échelle numérique : 0/10, patient détendu.
Gêne abdominale estimée à 3/10 par la résidente.
Anxiété auto-évaluée à 6/10 en début d'entretien.
Qualité du sommeil notée 4/10 cette semaine.
Satisfaction des familles : 8,5/10 en moyenne.
Motivation à la reprise qu'il situe à 7/10.
Au lever, la raideur est cotée 4/10.
Il annonce 10/10 et demande un antalgique.
Nausées évaluées à 2/10.
Essoufflement ressenti à 5/10 après l'escalier.
@tension artérielle
TA 12/8, pouls régulier.
Tension à 14/9 au bras droit.
Constantes : 13/7, saturation 97 %.
TA mesurée à 11/6, surveillance poursuivie.
Elle est à 16/10, médecin prévenu.
Pression artérielle 120/80 au repos.
Hypotension à 9/5 au lever.
TA couché 13/8, debout 10/6.
Tension 15/8 puis 12/7 après repos.
On relève 180/100, contrôle à refaire.
Ses chiffres habituels tournent autour de 12/7.
TA 10/6, asymptomatique.
Tension limite à 14/10, à surveiller.
Bras gauche 135/85, bras droit 130/80.
TA 17/9, à recontrôler au calme.
Après le malaise, 8/5 puis 10/6.
Tension parfaite à 12/7 lors du contrôle.
@fractions et parts
Prendre 1/2 comprimé au coucher.
Il a mangé les 3/4 de son assiette.
La subvention couvre 2/3 du coût total.
Seul 1/4 des salariés a répondu au questionnaire.
Donner 1/2 sachet dilué dans un verre d'eau.
La prise en charge est répartie à 60/40 entre les deux financeurs.
Environ 1/3 des lits sont occupés par des personnes de plus de quatre-vingt-dix ans.
Appliquer 1/2 dosette sur la lésion.
Les parts se divisent en 5/12 et 7/12.
Un comprimé et 1/2 le soir.
Elle a bu 3/4 de litre depuis le lever.
Le quorum est fixé aux 2/3 des membres.
Quotité de travail : 4/5.
Portion servie : 1/2 ration.
Héritage partagé en 3/8 et 5/8.
Il reste 1/5 de la bouteille d'oxygène.
Les 5/6 des familles ont répondu favorablement.
Couper le patch en 1/4 est interdit.
Il a terminé 1/3 de son potage.
Une garde partagée à 1/2 entre deux unités.
@numéros reliés par tirets
Chambres 12-14-16 à faire en premier.
Les lits 3-4 sont à désinfecter.
Résidents des chambres 101-103-107 à peser.
Distribution dans les chambres 21-22-23-24.
Voir les articles 4-5-6 du règlement intérieur.
Pages 12-18 du classeur à relire.
Casiers 7-9-11 attribués aux stagiaires.
Les jours 1-3-5 du protocole correspondent aux injections.
Au J8-J15-J22, prise de sang de contrôle.
Cures aux jours 1-8-15 du cycle.
Salles 2-3-5 réservées aux ateliers.
Tables 4-6-8 pour le service en deux temps.
Postes 1-2-4 du standard en panne.
Box 3-4-7 libres aux urgences.
Groupes 2-5-6 attendus dans le hall.
Quais 10-11-12 fermés pour travaux.
Les annexes 1-2-3 sont jointes au rapport.
Dents 14-15-16 à surveiller selon le dentiste.
Vertèbres L4-L5 atteintes.
Étages 1-2 sans eau chaude.
Les chambres 8-10-12 sont repeintes.
@versions
Mise à jour vers la version 3.2.1 du logiciel de soins.
Le module de paie passe en v12.4.
Bug corrigé dans la 2.10.3.
Installez la version 10.11.12 avant de redémarrer.
Le protocole hygiène est à la version 4.1.
Version 1.12 du document unique en relecture.
L'application mobile affiche 5.6.2 en bas de l'écran.
Ne pas rester en 7.0.4, elle plante à l'impression.
Norme révisée, édition 3.12 du référentiel interne.
Pilote d'imprimante 8.1.22 requis.
La trame v2.3 remplace la v2.2.
Build 6.04.18 déployé sur les tablettes.
Passage à la release 9.3.12 confirmé par le support.
L'ancienne 2.0.1 reste sur un seul poste.
Firmware 1.4.10 sur les bracelets d'appel.
@scores et grilles
MMSE à 22/30, stable.
Test des cinq mots : 8/10.
Score de Norton à 11/20, risque d'escarre.
GIR 2 après réévaluation de la grille.
Glasgow 14/15 à l'arrivée.
MNA à 19/30, risque de dénutrition.
Indice de Katz à 3/6.
Score de Braden 16/23.
Tinetti à 18/28, risque de chute élevé.
Horloge réussie 4/7.
IADL 2/8, aide nécessaire pour la gestion.
Apgar 9/10 noté dans le carnet.
La candidate obtient 15/20 à l'épreuve écrite.
Note de l'audit qualité : 87/100.
GDS à 9/15, à reprendre avec le psychologue.
Score Algoplus 1/5 pendant la toilette.
Évaluation de la formation : 17/20.
BREF à 12/18 au dernier passage.
MMSE passé de 24/30 à 21/30.
Score de dépendance 3/6.
Barthel à 65/100.
@ratios et proportions
Le ratio d'encadrement est de 1/8 la nuit.
Dilution à 1/100 pour la désinfection des surfaces.
Mélange eau et sirop à 1/7.
Une aide-soignante pour douze résidents, soit 1/12.
Compression et ventilation au rythme 30/2.
Répartition femmes-hommes : 78/22.
Plan à l'échelle 1/50 joint au courriel.
Sur 240 dossiers, 12/240 sont incomplets.
Taux de présence de 45/48 à la formation.
Rapport tuteur/apprenti de 1/2.
Alimentation entérale 50/50 eau et nutriment.
Vote : 14/3, une abstention.
Sur la ligne 3/4 du tableau, le total est faux.
Objectif atteint pour 9/11 des indicateurs.
Pente de la rampe d'accès : 5/100.
Le résultat est de 2/1000 en concentration.
Sirop antiseptique dilué à 1/10.
Participation au scrutin de 34/52.
Taux de réponse de 18/25 sur le questionnaire.
@références et identifiants fictifs
Dossier réf. 2451/78-B à compléter.
Commande n° 45-118-902 en cours.
Ticket INC-30-12-77 transféré au prestataire.
Référence interne AB/12/345 sur l'étiquette.
Lot 07-4482-19 à retirer du chariot.
Bon de livraison 330/15 manquant.
Contrat cadre n° 8/2/41 annexé.
Article R. 4121-1 du code du travail.
La circulaire DGOS/R4/118 reste applicable.
Matricule fictif 00-457-32 sur la fiche test.
Code porte 14-07-B communiqué à l'équipe.
Poste téléphonique 45.12 à la lingerie.
Numéro de série 11.04.77.QX sur le lève-malade.
Facture F-118/03 à rapprocher.
Marché 45/122/9 attribué au second candidat.
Clé 3-12-8 pour le local technique.
Adresse IP 192.168.10.12 pour l'imprimante du bureau.
Sous-compte 6063.12 à créditer.
Badge 27-31 désactivé.
Place de parking 12/B réservée au médecin.
Avoir n° 22/07-A joint à la facture.
Code analytique 12.05.3 pour l'animation.
@résultats sportifs
L'équipe du foyer a gagné 3-1 contre celle de l'atelier.
Au baby-foot, victoire 10-8 pour les résidents.
Match nul 2-2 lors du tournoi inter-services.
Il a suivi la finale, perdue 21-23.
Score au ping-pong : 11-9, 11-7, 12-10.
Pétanque : 13-4 en faveur de l'unité Lilas.
Les Bleus menaient 14-12 à la mi-temps selon lui.
Set remporté 6/4 par la stagiaire.
Elle a marqué 7 paniers sur 10.
Belote gagnée 1010-870.
Le tournoi de fléchettes s'est fini 5-3.
Victoire 25-19 au volley assis.
Perdu 0-4 au foot en salle.
@posologies et mesures
Paracétamol 1 g 3 fois par jour.
Schéma insulinique 8-6-10 unités.
Posologie 1-0-1 pour ce traitement.
Prise 1-1-1-0 selon l'ordonnance.
Amoxicilline 500 mg/62,5 mg à vérifier.
Débit d'oxygène réglé à 2 L/min.
Glycémie à 1,12 g/L.
Température 37,8 °C en axillaire.
Poids 64,5 kg contre 66,2 kg le mois précédent.
IMC à 21,4.
Perfusion de 1,5 L sur la journée.
Sonde urinaire CH 16/18 en réserve.
Aiguilles 8/10 de millimètre commandées.
Gants taille 7/8 en rupture.
Compresses 10-10 en stock suffisant.
Fil 3/0 retiré sans difficulté.
Saturation 94 % sous 1,5 L.
Lecture visuelle 5/10 à l'œil droit.
Acuité 8/10 à gauche avec correction.
Bas de contention classe 2, taille 3/4.
Schéma 6-8-4 unités avant les repas.
Morphine 10 mg/24 heures en continu.
@24h/24 et permanences
La veille est assurée 24h/24 et 7j/7.
Ligne d'écoute disponible 24/24.
Surveillance continue 7/7 en unité sécurisée.
Astreinte technique 24 h/24, numéro affiché à l'accueil.
Le dispositif fonctionne 365 jours par an.
Service ouvert 5 jours sur 7.
Travail en 3x8 dans la blanchisserie.
Rythme de 12h sur 2 jours puis 3 jours de repos.
Une présence 7j/7 est garantie.
Accueil téléphonique 24h/24 assuré par le répondant.
@effectifs et comptages
Nous comptons 45 lits dont 12 en secteur protégé.
L'équipe réunit 3 infirmiers et 9 aides-soignants.
Il manque 2,5 ETP sur le pôle.
Les 118 résidents seront consultés.
Trois des 7 candidats ont été retenus.
Inventaire : 14 draps, 22 alèses, 9 couvertures.
La capacité passe de 60 à 72 places.
Environ 35 % des repas sont mixés.
On a servi 212 plateaux au self.
Il reste 4 fauteuils roulants sur 11.
Sur les 30 couverts, 6 sont sans sel.
Trois lits libres sur 28.
On compte 4,8 ETP d'infirmiers.
@budget et montants
Devis de 12 450,80 € pour la toiture.
Prime de 1,5 point d'indice accordée.
Hausse de 3,2 % des charges de personnel.
Remboursement de 45/55 entre mutuelle et employeur.
Le tarif journalier passe à 68,12 €.
Déficit de 4,08 millions sur l'ensemble du groupement fictif.
Frais kilométriques à 0,41 € sur 126 km.
Enveloppe de 8 000 € pour le matériel.
Ticket repas à 9,50 €.
Participation de 11,12 € par sortie.
La ligne 60/61 du budget est dépassée.
Avance de 250,50 € remboursée.
Le coût passe de 11,20 à 12,10 € le repas.
@coordonnées et mesures diverses
La pièce mesure 3,20 sur 4,10 mètres.
Porte de 90/204 à remplacer.
Matelas 90x190 à commander.
Ampoules 12 V / 35 W pour la veilleuse.
Pneus 205/55 R16 sur le minibus.
Format photo 10/15 pour le trombinoscope.
Papier 80 g, format A4, 5 ramettes.
Réfrigérateur maintenu entre 2 et 8 °C.
Vis de 6-40 à retrouver pour la rampe.
La salle contient 19 personnes au maximum.
Table de 120/80 cm pour le réfectoire.
Coordonnées fictives du point de rassemblement : repère 47.2.
@listes et numérotation
Voir les points 3.2 et 4.5 de l'ordre du jour.
Chapitre 12.4 du manuel qualité à actualiser.
Paragraphe 2.1.3 à reformuler.
Figure 10.2 illisible à l'impression.
Objectif 1/4 du plan d'action : réduire les chutes.
Étape 2/5 de la procédure d'admission terminée.
Courriel 1/3, la suite arrive.
SMS 2/2 : et pense aux clés.
Page 3/12 manquante dans le fax.
Module 5/6 validé en e-learning.
Question 11/12 sans réponse dans le formulaire.
Séance 8/10 de rééducation effectuée.
Injection 2/3 du schéma vaccinal faite.
Tome 2/2 du dossier rangé aux archives.
Annexe 3/3 manquante.
Point 6.2 reporté à la prochaine séance.
Lot 1/2 du marché nettoyage déclaré infructueux.
@SMS et familier sans date
tension 13/8 c bon
prends les chambres 5-6-7 stp
on a perdu 4-2 lol
j'ai eu 12/20 à l'éval, ça passe
il reste 1/2 boite de gants taille M
code wifi change pas, c toujours le 45-18-27
dsl g mal au dos genre 7/10
tu peux faire les lits 12-13 ?
la maj 4.2.1 est installée
on est 3/5 ce soir, galère
chui à 2/10 de motivation mdr
garde moi 1/2 baguette stp
les chambres 30-31 sont faites
@soins sans date
Pansement à renouveler un jour sur 2.
Selles notées type 3 à 4 sur l'échelle de Bristol.
Stade 2 de l'escarre sacrée, 3 cm sur 4.
Plaie de 12 mm x 8 mm au tibia.
Hydratation : 6 verres sur 8 objectif.
Régime à 1800 kcal avec 2 collations.
Diurèse de 1,1 L pour des apports de 1,4 L.
Marche de 2 x 15 mètres avec 1 aide.
Ceinture abdominale taille 2/3 adaptée.
Capillaire à 0,86 g/L avant le repas.
Sonde gastrique n° 14/16 à commander.
Œdème des chevilles coté 2/4.
Réflexes à 3/4 des deux côtés.
Force musculaire 4/5 au membre supérieur.
@autres nombres à séparateurs
Ligne de bus 12/14 déviée près du foyer.
Autoroute A36, sortie 3-4 en travaux.
Salle 2.14 au bâtiment C.
Local 0.03 inondé hier soir.
Extension 4-21 pour joindre la pharmacie.
Palier 1-2 de l'ascenseur bloqué.
Niveau de bruit mesuré entre 45-60 décibels.
Groupe sanguin noté sur la ligne 1/1 du formulaire.
Ascenseur B, capacité 8 personnes ou 630 kg.
Tranche d'âge 75-84 ans majoritaire dans l'unité.
Classes de salaire 3-4-5 revalorisées.
La fourchette de 10-12 participants convient.
Pointures 38-39-40 pour les chaussures de sécurité.
Coefficients 376-396 au nouvel accord.
Tableau 7/9 à vérifier avant diffusion.
Lignes 3-5 du tramway perturbées.
Porte 1.12 à refermer.
La température varie de 19-21 degrés.
Rangs 5-6 réservés aux familles.
"""

TEMOINS_HEURE = """
@durée de trajet
Il y a 3 h de route jusqu'au centre de vacances.
Comptez 2h30 de car aller-retour.
La formation est à 1 h 15 en train.
J'ai mis 45 min à cause des bouchons.
Le trajet en ambulance a duré 1h10.
Nous sommes à 2 heures de Lyon par l'autoroute.
La marche jusqu'au village prend 25 minutes.
Prévoir 4 h de conduite pour le chauffeur.
Le détour ajoute une demi-heure.
Le domicile de la famille est à 20 min.
Le minibus a une autonomie d'environ 5 heures.
Avec la neige, il faut 1 h de plus.
Deux heures de route, c'est trop pour elle.
Le taxi a facturé 3 heures d'attente.
Le bus met 35 minutes pour faire le tour.
Il y a 6 heures de vol pour la famille.
Aller à la pharmacie prend 10 min à pied.
La déviation rallonge de 1 h 20.
Nous avons roulé 5h sous la pluie.
@durée d'activité
La réunion a duré 2 h.
La sieste a duré pendant 2 h sans interruption.
L'entretien dure en général 45 minutes.
Il a marché pendant 1 h dans le parc.
La séance de kiné est de 30 min.
Elle est restée 3h au fauteuil.
L'atelier peinture dure 1h30.
La toilette complète prend 40 minutes.
On a attendu 4h aux urgences.
La perfusion passe en 8 h.
Le bain thérapeutique ne doit pas excéder 20 minutes.
Elle a dormi 11 heures d'affilée.
La formation comporte 14 heures réparties sur deux sessions.
Il passe près de 6h par jour devant la télévision.
Le conseil a siégé trois heures.
La coupure a duré 1 h 45.
Il a tenu 10 secondes en appui sur un pied.
La crise s'est résorbée en 5 minutes.
Le film fait 1h52, c'est un peu long.
Garder le patient en observation pendant 24 h.
@fréquences
Changer de position toutes les 4 h.
Antalgique toutes les 6 heures si besoin.
Une ronde est faite toutes les 2h la nuit.
Hydrater toutes les 30 minutes par forte chaleur.
La pompe sonne toutes les 15 min.
Sauvegarde automatique toutes les 12 h.
Aérosol 3 fois par 24 h.
Pas plus de 4 prises par 24 heures.
Respecter 8 h entre deux comprimés.
Contrôler la glycémie 2 h après le repas.
La minuterie se coupe au bout de 3 min.
Réévaluer la contention toutes les 3 heures.
Pause de 20 minutes toutes les 6 h de travail.
Espacer les doses d'au moins 12h.
Un appel toutes les heures en moyenne.
Retourner le matelas tous les 3 mois.
Surveiller le pouls toutes les 10 minutes.
Gouttes à instiller toutes les 8h.
Deux passages par 12 h sont prévus.
Vider la poche toutes les 5 h.
@temps de travail
Son contrat est de 35 h hebdomadaires.
Elle passe à 28h par semaine.
Il cumule 112 heures supplémentaires.
Compteur RTT : 17 h 30 à récupérer.
La durée maximale est de 48 h sur une semaine.
Repos quotidien minimal de 11 heures.
Les postes de 12 h fatiguent l'équipe.
La modulation porte sur 1 607 heures annuelles.
Elle doit encore 7h à la collectivité.
Crédit d'heures syndicales : 10 h mensuelles.
Temps partiel à 80 %, soit 121 h par mois.
Une amplitude de 13h n'est pas acceptable.
Le temps d'habillage est compté 10 minutes.
Il me reste 3 h 45 de récup.
Le forfait ménage est de 2h par logement.
Il demande à passer à 32 h.
Le solde affiche moins 6 h.
La formation compte pour 21 heures de travail effectif.
Un poste de 7h30 avec pause incluse.
Elle a effectué 3h de plus que prévu.
@délais
Réponse attendue sous 48 h.
Le médecin peut se déplacer dans les 2 heures.
Préavis de 72 h pour annuler un transport.
Le certificat doit être envoyé sous 48 heures.
Déclaration à faire dans les 24 h suivant l'accident.
Le résultat sort en 90 minutes.
Relancer si aucune nouvelle au bout de 6h.
Le dépannage intervient en moins de 4 h.
À jeun depuis au moins 8 heures.
Ouvert, le flacon se conserve 24h.
Décongélation au frais pendant 12 h.
Effet attendu en 30 à 60 minutes.
Temps de pose du patch : 72 h.
Contact du désinfectant : 15 minutes.
Intervention garantie sous 2h.
Rappel promis dans les 15 minutes.
Les analyses prennent 24 à 48 h.
Le pansement doit tenir 48h.
Délai de rétractation de 14 jours.
@permanence et service continu
La veille est assurée 24h/24.
Présence soignante 24 h sur 24.
Ligne d'urgence 24/24 et 7/7.
La vidéosurveillance tourne 24h sur 24h.
Alarme reliée en permanence, 24 heures sur 24.
Le portail est surveillé 24h/24.
Un soignant reste disponible 24 heures sur 24.
@quantités en litres et grammes
Boire 1,5 l par jour.
Ajouter 2 c. à soupe d'épaississant.
Il a pris 300 g de compote.
Perfusion de 500 ml de sérum.
Le colis de 3,4 kg attend à l'accueil.
Commander 12 kg de lessive.
Il a bu 750 ml depuis son réveil.
La cuve contient 40 hl de fioul.
Dose de 2,5 mg le soir.
Glycémie mesurée à 1,4 g.
Seringue de 2 ml manquante.
Sachet de 14 g à diluer dans 200 ml.
Flacon de 100 UI/ml à conserver au frais.
Stock : 36 briques de lait de 1 L.
Servir 150 g de purée.
Prévoir 1,5 L d'eau par personne.
Ajouter 10 ml de savon.
Commander 25 kg de sel de déneigement.
Perfuser 1 g de paracétamol.
@unités proches de h
La parcelle du jardin thérapeutique fait 2 ha.
Le véhicule est limité à 80 km/h.
Débit réglé à 40 ml/h.
La pompe délivre 2 ml/h en continu.
Puissance de 3 kWh relevée au compteur.
Vent annoncé à 70 km/h.
Consommation de 12 kWh pour le four.
Pousse-seringue à 1,2 mg/h.
Perfusion à 63 ml/h.
Fréquence de 50 Hz sur l'appareil.
Baromètre du hall à 1013 hPa.
Le ventilateur brasse 300 m3/h.
La marche thérapeutique se fait à 3 km/h.
Batterie de 5000 mAh pour le téléphone de garde.
Terrain de 1,5 ha mis à disposition.
Ne pas dépasser 30 km/h dans le parc.
Le concentrateur débite 3 l/h selon la notice fictive.
Compteur à 4 500 kWh.
Vitesse de perfusion 84 ml/h.
@numéros et références
Chambre 14, 3e étage.
Lit 30, côté fenêtre.
Dossier H-2045 à transmettre au secrétariat.
Poste interne 1430 pour la lingerie.
Code d'entrée 0800, à ne pas diffuser.
Référence produit 12H-45 sur le catalogue.
Salle H14 au rez-de-chaussée.
Bâtiment H, porte 2.
Article 8 h) du règlement, alinéa sur les tenues.
Numéro vert 0 800 00 00 00 pour le support fictif.
Casier 18, clé au bureau des infirmières.
Ticket n° 1745 toujours ouvert.
Badge 2130 à réactiver.
Ordonnance n° 9 rangée dans la pochette.
Vitamine H prescrite en complément.
Grippe H1N1 mentionnée dans les antécédents.
Test HbA1c à 7,2 %.
Plaque H7 du laboratoire à nettoyer.
Code CIM F32.1 reporté sur le document.
Armoire 2H réservée aux produits d'entretien.
@scores et rapports
Douleur à 8/10 ce matin.
Tension 12/8 au bras gauche.
Ratio d'un soignant pour 10 résidents.
MMSE 18/30, en légère baisse.
Victoire 3-1 au tournoi de pétanque.
Dilution à 1:100 pour le bionettoyage.
Mélange 1:4 à préparer dans le seau bleu.
Rapport élève/formateur de 12:1.
Plan à l'échelle 1:50 disponible.
Vote acquis par 15 voix contre 4.
Note de satisfaction 16/20.
Score 12-7 à la belote.
Proportion eau/produit de 10:1.
@âges et anciennetés
Il a 14 ans d'ancienneté.
La résidente a 92 ans.
Enfant de 30 mois accueilli en halte-garderie.
Suivi depuis 18 mois par le même psychologue.
Matériel amorti sur 8 ans.
Arrêt de travail de 15 jours.
Cure de 6 semaines à prévoir.
Convention conclue pour 3 ans.
Contrat de 9 mois renouvelable.
Il habite la résidence depuis 7 ans.
La garantie court pendant 24 mois.
@effectifs
Il y aura 14 personnes au repas.
Nous servons 120 couverts.
12 inscrits pour la sortie, 15 places au maximum.
L'unité compte 20 lits.
Prévoir 18 chaises et 6 tables.
Trois agents en renfort, 2 en repos.
16 résidents ont été vaccinés.
Commander 45 plateaux supplémentaires.
La salle accueille jusqu'à 50 personnes.
Il manque 4 signatures sur 23.
Nous serons 22 à table.
Six bénévoles pour 40 participants.
Il y a 3 admissions en attente.
@sport et mouvements
Faire 3 séries de 10 flexions.
Lever la jambe 15 fois de chaque côté.
Pédalier : 2 x 10 minutes avec pause.
Objectif de 500 mètres sans canne.
Monter 2 volées de 12 marches.
Il a parcouru 1,2 km avec l'éducateur.
Test de marche de 6 minutes : 310 mètres.
Lever de chaise 5 fois en 14 secondes.
Tenir la position 20 secondes, 5 fois.
Vélo adapté : 15 minutes à allure lente.
Marcher 30 minutes par jour.
@argent et pourcentages
Le coût horaire est de 24,50 € de l'heure.
Facturation de 3,5 heures d'intervention.
Majoration de 25 % au-delà de la 36e heure.
L'aide à domicile est financée à hauteur de 30 h par mois.
Forfait de 2 heures de ménage à 46 €.
Supplément de 12 € par heure de nuit.
Tarif de 18 € l'heure de garde.
Une heure supplémentaire est majorée de 25 %.
Le parking coûte 1,50 € les 30 minutes.
@SMS et familier sans heure
g 2h de trou, je fais les courses
on en a pour 20 min max
j'ai dormi 4h cette nuit, chui mort
prévois 3h pour le déménagement du bureau
ça fait 1h que j'attends le doc
je te rends tes 2h la semaine prochaine
10 min de retard, sorry
encore 48h à tenir et c'est les vacances
le lave-linge met 2h15 maintenant
tu peux me garder une chaise, on sera 8
g bossé 12h d'affilée
encore 5 min et j'arrive
tu me dois 3h lol
on a attendu 1h30 au labo
@comptes rendus sans heure
Sommeil fractionné, environ 3 heures cumulées.
Gémissements pendant près de 20 minutes après la toilette.
Perte de connaissance estimée à 30 secondes.
Surveillance rapprochée durant les 6 premières heures.
Déambulation prolongée, plus de 2h sans s'asseoir.
Temps de recoloration cutanée inférieur à 3 secondes.
Position latérale maintenue 2 h à chaque fois.
Elle a refusé de manger pendant 36 heures.
Aspiration réalisée 3 fois en 1 h.
Apnées de 10 à 15 secondes observées.
Fièvre persistante depuis 72 heures.
Il est resté 5h sans uriner.
Entretien familial de 1h20, climat apaisé.
Temps d'endormissement supérieur à 45 minutes.
Deux épisodes de 5 min chacun.
Somnolence pendant 2 h après la prise.
Agitation durant une quarantaine de minutes.
Une heure de marche sans essoufflement.
Il a pleuré un long moment, environ 15 min.
La crise convulsive a duré 90 secondes.
@consignes et procédures
Laisser poser 10 minutes avant de rincer.
Cuisson à 63 °C pendant 30 minutes.
Refroidir de 63 à 10 °C en moins de 2 heures.
Aérer la chambre 10 minutes matin et soir.
Se frotter les mains pendant 30 secondes.
Le cycle du lave-bassin dure 8 minutes.
Charger les tablettes au moins 3 h.
Temps de séchage de la peinture : 6h.
La batterie du lève-personne tient 2 jours ou 40 transferts.
Ne pas laisser un plat plus de 2h hors du froid.
Autoclave : palier de 18 minutes à 134 degrés.
Repos de la pâte 1 h au réfrigérateur.
Tremper les prothèses 15 minutes.
Attendre 2 h avant de s'allonger.
Le désinfectant agit en 5 min.
Décongeler 24 h à l'avance.
@moments vagues sans heure
Il se lève tôt et se couche avec les poules.
La distribution se fait après le petit-déjeuner.
Nous verrons cela en début de matinée.
Elle reste agitée en soirée.
La relève a été plus longue que d'habitude.
Passe me voir après la pause.
Le courrier arrive en général avant le repas.
Les nuits sont calmes depuis le changement de chambre.
Je vous rappelle dès que possible.
La visite est prévue en fin de journée.
Il somnole souvent en milieu de journée.
On fera le point entre deux portes.
Les familles viennent surtout le week-end.
@divers chiffrés
La piscine est chauffée à 31 degrés.
Le minibus affiche 124 000 km.
Code postal fictif 25999 sur le formulaire de test.
Le niveau 3 du plan blanc n'est pas atteint.
Priorité P1 attribuée au ticket.
Version 14.2 de l'application installée.
Page 17 du protocole à relire.
Taille 42 pour la tenue de travail.
Il reste 12 % de batterie.
Le thermomètre du frigo indique 4,5 °C.
Armoire de 1,80 m à fixer au mur.
Rideaux de 140 sur 260 à recoudre.
L'ascenseur supporte 8 personnes.
Le stock couvre environ 3 semaines.
Une heure de formation vaut 1 point au catalogue interne.
Chauffage réglé sur 20 degrés.
Le lit médicalisé monte à 80 cm.
"""

FAMILLES = (
    ("date", DATES),
    ("heure", HEURES),
    ("temoin_date", TEMOINS_DATE),
    ("temoin_heure", TEMOINS_HEURE),
)

# Effectif exigé par famille.
CIBLE = 300


def phrases():
    for famille, bloc in FAMILLES:
        forme, n = None, 0
        for ligne in bloc.strip().splitlines():
            if ligne.startswith("@"):
                forme = ligne[1:]
                continue
            valeurs = re.findall(r"\{([^{}]+)\}", ligne)
            texte = ligne.replace("{", "").replace("}", "")
            n += 1
            yield {"id": f"{famille}-{n:03d}", "text": texte, "famille": famille,
                   "forme": forme, "valeurs": valeurs}


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    lignes = list(phrases())
    textes = set()
    for p in lignes:
        positif = not p["famille"].startswith("temoin")
        if bool(p["valeurs"]) != positif:
            raise SystemExit(f"valeurs incohérentes : {p['id']} {p['text']}")
        if any(v not in p["text"] for v in p["valeurs"]):
            raise SystemExit(f"valeur absente du texte : {p['id']}")
        if p["text"] in textes:
            raise SystemExit(f"doublon : {p['text']}")
        textes.add(p["text"])
    effectifs = collections.Counter(p["famille"] for p in lignes)
    with open(args.out, "w", encoding="utf-8", newline="\n") as f:
        for p in lignes:
            f.write(json.dumps(p, ensure_ascii=False) + "\n")
    print(dict(effectifs))
    if any(effectifs[fam] != CIBLE for fam, _ in FAMILLES):
        raise SystemExit("effectifs différents de la cible")


if __name__ == "__main__":
    main()
