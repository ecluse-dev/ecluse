#!/usr/bin/env python3
"""Noms isolés : ceux qu'Écluse laisse en clair sans civilité (P2-988).

Phrases écrites à la main par un agent qui n'avait ouvert aucun fichier du
dépôt ; toutes les personnes, entre doubles accolades, sont inventées. Aucun
tirage, donc aucune graine. Régler un détecteur sur ces phrases leur fait
perdre leur valeur de mesure à l'aveugle : le dire si c'est fait.

    python3 bench/generate_corpus_noms_isoles.py --out corpus.jsonl
    dart --packages=.dart_tool/package_config.json \\
        bench/run_spans_reglages.dart corpus.jsonl predictions.jsonl
    python3 bench/generate_corpus_noms_isoles.py --compte corpus.jsonl predictions.jsonl

`--compte` accepte aussi le corpus de `generate_corpus_travail.py`. Il
n'imprime que des comptes.
"""

import argparse
import json
import re
import sys

import generate_corpus_travail

FORMES = ("prenom_seul", "nom_seul", "complet_capitales", "liste_prenoms")
REGLAGES = ("defaut", "sans_insee", "demo")

# (forme, texte)
PHRASES = [
    ('prenom_seul', '{{Lucienne}} a refusé sa toilette ce matin mais a accepté un passage au lavabo vers onze heures.'),
    ('prenom_seul', 'Nuit agitée pour {{Robert}}, levé trois fois et retrouvé dans le couloir.'),
    ('prenom_seul', 'Pensez à peser {{Ginette}} avant le petit-déjeuner.'),
    ('prenom_seul', 'La fille de {{Marcel}} passera en fin de semaine pour récupérer le linge.'),
    ('prenom_seul', "J'ai raccompagné {{Odette}} dans sa chambre après l'animation."),
    ('prenom_seul', "Ce soir, {{Fernand}} n'a presque rien mangé."),
    ('prenom_seul', "Merci de surveiller l'hydratation de {{Simone}} pendant les fortes chaleurs."),
    ('prenom_seul', 'Le kiné confirme que {{André}} peut remarcher avec le déambulateur.'),
    ('prenom_seul', "Grosse angoisse en fin d'après-midi chez {{Paulette}}, apaisée par une promenade dans le jardin."),
    ('prenom_seul', "Il faudrait rappeler le frère de {{Yvette}} au sujet de l'appareil auditif."),
    ('prenom_seul', 'Attention, {{Raymond}} garde ses comprimés dans la joue.'),
    ('prenom_seul', 'Coucou, est-ce que {{Camille}} peut me remplacer jeudi après-midi ?'),
    ('prenom_seul', 'La prise de sang de {{Germaine}} est reportée à demain.'),
    ('prenom_seul', 'Chute sans gravité de {{Henri}} près de la salle à manger.'),
    ('prenom_seul', 'On a retrouvé les lunettes de {{Colette}} dans le bac à linge sale.'),
    ('prenom_seul', "Depuis le retour d'hospitalisation, {{Maurice}} dort beaucoup dans la journée."),
    ('prenom_seul', 'Peux-tu demander à {{Léa}} de vider le chariot avant de partir ?'),
    ('prenom_seul', "Bravo à {{Thomas}} pour l'organisation du loto."),
    ('prenom_seul', "La rougeur au talon de {{Denise}} s'est étendue depuis hier."),
    ('prenom_seul', 'Hier soir {{Gaston}} réclamait sa femme avec insistance.'),
    ('prenom_seul', 'Selon {{Manon}}, le pansement a été refait vers seize heures.'),
    ('prenom_seul', "Je transmets à {{Julien}} la demande de matériel pour l'atelier."),
    ('prenom_seul', 'Prévoir un fauteuil confort pour {{Huguette}} dès lundi.'),
    ('prenom_seul', 'Encore une fois, {{Roger}} a débranché son matelas à air.'),
    ('prenom_seul', "Le repas mixé de {{Jeannine}} n'a pas été livré par la cuisine."),
    ('prenom_seul', "Très bonne humeur aujourd'hui, {{Suzanne}} a chanté tout l'après-midi."),
    ('prenom_seul', "Si {{Kevin}} a un moment, qu'il passe au bureau signer sa fiche."),
    ('prenom_seul', 'La tutrice de {{Sébastien}} demande un point sur ses dépenses.'),
    ('prenom_seul', "À l'atelier blanchisserie, {{Mélanie}} s'est plainte de douleurs au poignet."),
    ('prenom_seul', "Nous avons convenu avec {{Nicolas}} d'une pause supplémentaire le matin."),
    ('prenom_seul', 'Quand {{Aurélie}} rentrera de formation, on refera le point sur les protocoles.'),
    ('prenom_seul', 'Le bus est parti sans {{Dylan}}, sa mère est prévenue.'),
    ('prenom_seul', 'Crise de larmes au moment du départ pour {{Océane}}.'),
    ('prenom_seul', "C'est {{Sandrine}} qui détient la clé de la pharmacie cette nuit."),
    ('prenom_seul', "Penser à souhaiter l'anniversaire de {{Bernadette}} au goûter."),
    ('prenom_seul', "D'après les veilleurs, {{Lucien}} a fumé dans sa chambre."),
    ('prenom_seul', 'Le dentiste verra {{Thérèse}} en priorité.'),
    ('prenom_seul', 'Tension un peu basse chez {{Albert}} au lever.'),
    ('prenom_seul', 'Impossible de joindre {{Élodie}} pour confirmer la garde de dimanche.'),
    ('prenom_seul', "L'éducateur référent de {{Mathéo}} change à partir de janvier."),
    ('prenom_seul', 'Sans {{Fatima}}, le service du midi aurait été très compliqué.'),
    ('prenom_seul', 'Surveillance des selles à poursuivre pour {{Irène}}.'),
    ('prenom_seul', 'Encore des propos décousus ce soir, {{Georges}} pense être à la ferme.'),
    ('prenom_seul', 'La sortie au marché a beaucoup plu à {{Mireille}}.'),
    ('prenom_seul', 'Après discussion, {{Hugo}} accepte de reprendre son traitement.'),
    ('prenom_seul', "Merci {{Chloé}} pour ton aide pendant l'inventaire."),
    ('prenom_seul', 'Le médecin passera voir {{Josiane}} après sa tournée.'),
    ('prenom_seul', 'Peux-tu vérifier que {{Enzo}} a bien ses chaussures de sécurité ?'),
    ('prenom_seul', 'Altercation verbale entre un visiteur et {{Ghislaine}} dans le hall.'),
    ('prenom_seul', "Les enfants de {{Marius}} souhaitent l'emmener pour le réveillon."),
    ('prenom_seul', 'Pour le change de nuit, {{Solange}} préfère être réveillée doucement.'),
    ('prenom_seul', 'Arrivé en avance, {{Yanis}} a attendu dans le réfectoire.'),
    ('prenom_seul', 'Nouvelle plainte de douleur à la hanche chez {{Raymonde}}.'),
    ('prenom_seul', "Je t'envoie le planning dès que {{Laetitia}} l'aura validé."),
    ('prenom_seul', 'Ne pas laisser {{Émile}} seul pendant le repas, risque de fausse route.'),
    ('prenom_seul', 'Voici le compte rendu de la réunion avec la famille de {{Andrée}}.'),
    ('prenom_seul', 'La coiffeuse attend {{Monique}} au rez-de-chaussée.'),
    ('prenom_seul', 'En revenant de sa permission, {{Jordan}} semblait fatigué et peu bavard.'),
    ('prenom_seul', "Peut-être qu'un appel à sa sœur ferait du bien à {{Claudine}}."),
    ('prenom_seul', 'Selle liquide deux fois dans la nuit, {{Alphonse}} reste sous surveillance.'),
    ('prenom_seul', 'Le certificat médical de {{Pauline}} est arrivé par courrier.'),
    ('prenom_seul', 'Kinésithérapie annulée pour {{Berthe}} faute de transport.'),
    ('prenom_seul', 'Stagiaire très impliquée, {{Inès}} peut désormais distribuer les collations.'),
    ('prenom_seul', "Vers minuit, {{Léontine}} a sonné pour avoir de l'eau."),
    ('prenom_seul', 'Au sujet de {{Florian}}, la mission locale attend notre retour.'),
    ('prenom_seul', 'Il semblerait que {{Nadège}} ait échangé son week-end sans prévenir.'),
    ('prenom_seul', "Pas de visite pour {{Augustine}} depuis un mois, à signaler à l'assistante sociale."),
    ('prenom_seul', 'La glycémie de {{Eugène}} était élevée avant le dîner.'),
    ('prenom_seul', "On propose à {{Wassim}} un essai à l'atelier espaces verts."),
    ('prenom_seul', 'Toujours pas de nouvelles des papiers de {{Aminata}}.'),
    ('prenom_seul', "Ce matin, {{Gwenaëlle}} a pris le relais à l'infirmerie."),
    ('prenom_seul', 'Refus de soins répétés, il faudra parler de {{Léonie}} en équipe.'),
    ('prenom_seul', 'Le fauteuil roulant de {{Ignacio}} a une roue voilée.'),
    ('prenom_seul', 'Une gentille carte de remerciement est arrivée pour {{Maëlys}}.'),
    ('prenom_seul', "Avant de commencer la douche, demande à {{Zohra}} si elle souhaite de l'aide."),
    ('prenom_seul', 'Aux dires de sa voisine de table, {{Célestine}} cache du pain dans son sac.'),
    ('prenom_seul', 'La réunion de projet de {{Tiago}} est fixée au mois prochain.'),
    ('prenom_seul', 'Grâce à {{Soizic}}, le dossier de transport est enfin complet.'),
    ('prenom_seul', 'Penser à recharger le téléphone de {{Mamadou}} avant son rendez-vous.'),
    ('prenom_seul', 'Légère toux et température normale pour {{Philomène}}.'),
    ('prenom_seul', 'Franchement, {{Bartosz}} a fait un travail remarquable sur la haie.'),
    ('prenom_seul', 'La psychologue souhaite revoir {{Ludivine}} seule.'),
    ('prenom_seul', "Rien à signaler cette nuit, sauf que {{Anatole}} s'est couché tout habillé."),
    ('prenom_seul', 'Désormais {{Svetlana}} assure les nuits du mardi.'),
    ('prenom_seul', 'Hématome au bras gauche découvert à la toilette de {{Honorine}}.'),
    ('prenom_seul', 'Le colis destiné à {{Loïc}} est au secrétariat.'),
    ('prenom_seul', 'Excusez {{Priscillia}}, son train a du retard.'),
    ('prenom_seul', 'Selon le compte rendu, {{Abdelkader}} rentre mercredi en ambulance.'),
    ('prenom_seul', 'Mettre de côté un dessert sans sucre pour {{Marie-Thérèse}}.'),
    ('prenom_seul', "Très opposant au coucher, {{Jean-Claude}} a fini par s'endormir vers une heure."),
    ('nom_seul', 'La famille {{Martin}} souhaite être prévenue en cas de chute.'),
    ('nom_seul', 'Le traitement de {{Bernard}} a été modifié à la visite de ce matin.'),
    ('nom_seul', 'Peux-tu rappeler le fils {{Dubois}} avant midi ?'),
    ('nom_seul', 'Nuit calme pour {{Petit}}, aucune déambulation.'),
    ('nom_seul', 'Il faut refaire le pansement de {{Durand}} un jour sur deux.'),
    ('nom_seul', 'Courrier de la mutuelle à classer dans le dossier {{Leroy}}.'),
    ('nom_seul', '{{Moreau}} a de nouveau refusé de prendre ses gouttes.'),
    ('nom_seul', 'On installe {{Simon}} près de la fenêtre au déjeuner.'),
    ('nom_seul', 'Le bilan sanguin de {{Laurent}} est revenu correct.'),
    ('nom_seul', "Merci de prévenir l'équipe de nuit que {{Lefebvre}} est à jeun."),
    ('nom_seul', 'Demain matin, {{Michel}} part en consultation à huit heures.'),
    ('nom_seul', "La curatrice de {{Garcia}} n'a pas encore signé l'autorisation."),
    ('nom_seul', "J'ai croisé l'épouse de {{Roux}}, très inquiète de son amaigrissement."),
    ('nom_seul', 'Prévoir un transport sanitaire pour {{Fournier}}.'),
    ('nom_seul', 'Depuis lundi, {{Girard}} mange seul dans sa chambre.'),
    ('nom_seul', "Le linge marqué {{Bonnet}} a été retrouvé à l'étage."),
    ('nom_seul', 'Qui a pris la tension de {{Dupont}} ce soir ?'),
    ('nom_seul', 'Réclamation écrite reçue de la part des parents {{Lambert}}.'),
    ('nom_seul', "Surveiller l'escarre de {{Fontaine}} à chaque change."),
    ('nom_seul', "L'entrée de {{Rousseau}} est confirmée pour la semaine prochaine."),
    ('nom_seul', 'Pour {{Vincent}}, le régime sans sel est levé.'),
    ('nom_seul', 'Vers seize heures, {{Muller}} a voulu sortir seul du bâtiment.'),
    ('nom_seul', 'La chambre de {{Lefèvre}} doit être désinfectée après sa sortie.'),
    ('nom_seul', "Nous n'avons pas reçu l'ordonnance de {{Faure}}."),
    ('nom_seul', "Bonne participation de {{Mercier}} à l'atelier mémoire."),
    ('nom_seul', "Le dossier de {{Blanc}} est incomplet, il manque l'attestation."),
    ('nom_seul', "À la demande du médecin, {{Guerin}} reste alité aujourd'hui."),
    ('nom_seul', 'Penser à commander des protections pour {{Boyer}}.'),
    ('nom_seul', "La nièce de {{Garnier}} apportera des vêtements d'hiver."),
    ('nom_seul', 'Aucune douleur exprimée par {{Chevalier}} à la mobilisation.'),
    ('nom_seul', 'Entretien avec {{Francois}} reporté à vendredi.'),
    ('nom_seul', "Toujours très anxieux, {{Legrand}} demande l'heure sans arrêt."),
    ('nom_seul', "Le véhicule viendra chercher {{Gauthier}} devant l'accueil."),
    ('nom_seul', 'Signalement fait au cadre concernant {{Perrin}} et ses sorties nocturnes.'),
    ('nom_seul', 'Le repas de {{Robin}} doit être servi haché.'),
    ('nom_seul', 'Après le départ de {{Clement}}, la place reste vacante.'),
    ('nom_seul', 'Peux-tu vérifier la carte vitale de {{Morin}} ?'),
    ('nom_seul', "Le pilulier de {{Nicolas}} n'a pas été préparé."),
    ('nom_seul', 'Voici la synthèse annuelle concernant {{Henry}}.'),
    ('nom_seul', 'La sœur de {{Roussel}} téléphone tous les soirs.'),
    ('nom_seul', 'Hydratation insuffisante chez {{Mathieu}} depuis deux jours.'),
    ('nom_seul', 'Mettre à jour la fiche de {{Gautier}} avec le nouveau contact.'),
    ('nom_seul', "Hier, {{Masson}} a oublié ses chaussons à la salle d'activité."),
    ('nom_seul', 'La facture du coiffeur est à joindre au compte de {{Marchand}}.'),
    ('nom_seul', 'Sortie autorisée pour {{Duval}} avec son gendre.'),
    ('nom_seul', "Très belle évolution à la marche, {{Denis}} n'utilise plus sa canne."),
    ('nom_seul', 'Le voisin de table de {{Dumont}} se plaint du bruit.'),
    ('nom_seul', "Attention à l'allergie de {{Marie}} signalée à l'admission."),
    ('nom_seul', "En attendant le renouvellement, {{Lemaire}} garde l'ancienne ordonnance."),
    ('nom_seul', "Le contrat de {{Noël}} à l'atelier conditionnement se termine bientôt."),
    ('nom_seul', 'Nous accueillons {{Meyer}} en hébergement temporaire.'),
    ('nom_seul', 'La dernière pesée de {{Dufour}} montre une perte de deux kilos.'),
    ('nom_seul', 'Un appel au tuteur de {{Meunier}} est nécessaire.'),
    ('nom_seul', 'Installation du lit médicalisé faite chez {{Brun}} cet après-midi.'),
    ('nom_seul', 'Les affaires de {{Blanchard}} sont rangées dans la réserve.'),
    ('nom_seul', "Malgré nos relances, {{Giraud}} n'a pas rendu son badge."),
    ('nom_seul', 'Transmission orale : {{Joly}} a vomi après le goûter.'),
    ('nom_seul', 'La demande de congés de {{Rivière}} est acceptée.'),
    ('nom_seul', "C'est au tour de {{Lucas}} d'assurer l'astreinte."),
    ('nom_seul', 'Depuis son retour, {{Brunet}} refuse la contention au fauteuil.'),
    ('nom_seul', 'Le rendez-vous cardiologie de {{Gaillard}} est à confirmer.'),
    ('nom_seul', 'Sous oxygène depuis cette nuit, {{Barbier}} reste stable.'),
    ('nom_seul', 'Je joins le certificat de présence demandé par {{Arnaud}}.'),
    ('nom_seul', 'La prothèse dentaire de {{Renard}} a disparu.'),
    ('nom_seul', 'Échange de garde entre nous et {{Schmitt}} validé par la direction.'),
    ('nom_seul', 'Le petit-fils {{Roy}} vient déjeuner dimanche.'),
    ('nom_seul', 'Kiné respiratoire prescrite pour {{Leclercq}}.'),
    ('nom_seul', "Pas d'amélioration notable pour {{Jacquot}} malgré les antalgiques."),
    ('nom_seul', 'Au courrier ce matin, une lettre pour {{Vuillemin}}.'),
    ('nom_seul', "Le médecin traitant de {{Pourchet}} est absent jusqu'à lundi."),
    ('nom_seul', "Il serait bon de revoir l'installation de {{Cuenot}} au lit."),
    ('nom_seul', 'Avec {{Faivre}}, privilégier les consignes courtes et répétées.'),
    ('nom_seul', 'La fille de {{Grosjean}} conteste le montant de la facture.'),
    ('nom_seul', 'Aide totale au repas désormais pour {{Bourgeois-Maillot}}.'),
    ('nom_seul', "Le protocole anti-chute s'applique aussi à {{Mougin}}."),
    ('nom_seul', "Qu'on installe {{Le Goff}} en salle calme pendant la fête."),
    ('nom_seul', 'Arrêt de travail de {{Kerbrat}} prolongé de quinze jours.'),
    ('nom_seul', 'Bilan orthophonique demandé pour {{Etcheverry}}.'),
    ('nom_seul', 'La cousine de {{Santoni}} a laissé un message sur le répondeur.'),
    ('nom_seul', "Nouvelle arrivée à l'étage, {{Benali}} a besoin d'être accompagnée aux repas."),
    ('nom_seul', "Planifier un interprète pour l'entretien avec {{Nguyen}}."),
    ('nom_seul', 'Le frigo personnel de {{Da Silva}} contient des aliments périmés.'),
    ('nom_seul', 'Bonne tolérance du nouveau traitement par {{Kowalczyk}}.'),
    ('nom_seul', 'Réunion de synthèse autour de {{Diallo}} mardi après-midi.'),
    ('nom_seul', "Pensez à prévenir {{Haddad}} du changement d'horaire."),
    ('nom_seul', 'Les chaussures orthopédiques de {{Zimmermann}} sont prêtes.'),
    ('nom_seul', 'Depuis ce matin, {{Ouedraogo}} se plaint de maux de tête.'),
    ('nom_seul', 'La référente de {{Pereira}} part en congé maternité.'),
    ('nom_seul', 'Inscription à la sortie piscine confirmée pour {{Yildiz}}.'),
    ('nom_seul', 'Remettre ce document en main propre à {{Rakotomalala}}.'),
    ('nom_seul', 'Grande fatigue après la dialyse chez {{Trabelsi}}.'),
    ('nom_seul', 'On note une agressivité inhabituelle de {{Hoarau}} envers les soignants.'),
    ('nom_seul', "Selon l'ambulancier, {{Vandenberghe}} a fait un malaise pendant le trajet."),
    ('complet_capitales', 'COMPTE RENDU DE CHUTE CONCERNANT {{LUCIENNE MARTIN}} DANS LA SALLE DE BAIN.'),
    ('complet_capitales', '{{ROBERT DUBOIS}} EST À JEUN POUR LA PRISE DE SANG.'),
    ('complet_capitales', 'MERCI DE RAPPELER LA FILLE DE {{GINETTE MOREL}} AVANT CE SOIR.'),
    ('complet_capitales', 'RENDEZ-VOUS OPHTALMOLOGIE DE {{MARCEL PETIT}} CONFIRMÉ.'),
    ('complet_capitales', 'ADMISSION PRÉVUE LUNDI POUR {{ODETTE LAMBERT}}.'),
    ('complet_capitales', "LE TRAITEMENT DE {{FERNAND ROUX}} EST SUSPENDU JUSQU'À NOUVEL ORDRE."),
    ('complet_capitales', 'NE PAS DONNER DE PAMPLEMOUSSE À {{SIMONE GIRARD}}.'),
    ('complet_capitales', 'SORTIE DÉFINITIVE DE {{ANDRÉ FONTAINE}} VALIDÉE PAR LE MÉDECIN.'),
    ('complet_capitales', 'DOSSIER DE {{PAULETTE MERCIER}} À TRANSMETTRE AU SECRÉTARIAT.'),
    ('complet_capitales', 'URGENT : {{RAYMOND BLANC}} PRÉSENTE UNE FIÈVRE ÉLEVÉE.'),
    ('complet_capitales', 'PENSEZ AU BAS DE CONTENTION DE {{GERMAINE FAURE}} CHAQUE MATIN.'),
    ('complet_capitales', 'APPEL DU TUTEUR AU SUJET DE {{HENRI BONNET}}.'),
    ('complet_capitales', 'CHAMBRE À PRÉPARER POUR LE RETOUR DE {{COLETTE ANDRÉ}}.'),
    ('complet_capitales', '{{MAURICE GARNIER}} REFUSE LA DOUCHE DEPUIS TROIS JOURS.'),
    ('complet_capitales', 'BON DE TRANSPORT ÉTABLI AU NOM DE {{DENISE CHEVALIER}}.'),
    ('complet_capitales', 'ATELIER CUISINE ANNULÉ POUR {{THOMAS LEGRAND}} CETTE SEMAINE.'),
    ('complet_capitales', 'ARRÊT MALADIE REÇU DE LA PART DE {{LÉA ROUSSEAU}}.'),
    ('complet_capitales', 'LA VACCINATION DE {{HUGUETTE VINCENT}} AURA LIEU MERCREDI.'),
    ('complet_capitales', 'CONTACTER EN PRIORITÉ LE FILS DE {{ROGER MULLER}}.'),
    ('complet_capitales', 'RÉGIME MIXÉ POUR {{JEANNINE LEROY}} À COMPTER DE CE JOUR.'),
    ('complet_capitales', 'ENTRETIEN DISCIPLINAIRE AVEC {{KEVIN DURAND}} REPORTÉ.'),
    ('complet_capitales', '{{SUZANNE MOREAU}} PARTICIPE À LA SORTIE DE VENDREDI.'),
    ('complet_capitales', "LA CARTE D'IDENTITÉ DE {{SÉBASTIEN SIMON}} EST PÉRIMÉE."),
    ('complet_capitales', 'PLANNING MODIFIÉ À LA DEMANDE DE {{AURÉLIE LAURENT}}.'),
    ('complet_capitales', "SIGNALEMENT D'UNE ABSENCE NON JUSTIFIÉE DE {{DYLAN LEFEBVRE}}."),
    ('complet_capitales', 'PROJET PERSONNALISÉ DE {{OCÉANE MICHEL}} EN COURS DE RÉDACTION.'),
    ('complet_capitales', 'VEUILLEZ TROUVER CI-JOINT LE BILAN DE {{BERNADETTE GARCIA}}.'),
    ('complet_capitales', "PERTE D'AUTONOMIE CONSTATÉE CHEZ {{LUCIEN DAVID}}."),
    ('complet_capitales', '{{THÉRÈSE BERTRAND}} DOIT ÊTRE ACCOMPAGNÉE AUX TOILETTES.'),
    ('complet_capitales', 'COURRIER DE RELANCE ADRESSÉ À LA FAMILLE DE {{ALBERT FOURNIER}}.'),
    ('complet_capitales', 'REMPLACEMENT ASSURÉ PAR {{ÉLODIE DUPONT}} CE WEEK-END.'),
    ('complet_capitales', "AUTORISATION DE DROIT À L'IMAGE SIGNÉE POUR {{MATHÉO LEFÈVRE}}."),
    ('complet_capitales', 'HOSPITALISATION EN URGENCE DE {{IRÈNE GUERIN}} CETTE NUIT.'),
    ('complet_capitales', "L'INVENTAIRE DES EFFETS DE {{GEORGES BOYER}} RESTE À FAIRE."),
    ('complet_capitales', 'VISITE DE PRÉADMISSION DE {{MIREILLE GAUTHIER}} JEUDI.'),
    ('complet_capitales', '{{HUGO PERRIN}} A OUBLIÉ SON TRAITEMENT DU MIDI.'),
    ('complet_capitales', "RECHERCHE D'UNE PLACE EN ACCUEIL DE JOUR POUR {{JOSIANE ROBIN}}."),
    ('complet_capitales', 'FORMATION GESTES ET POSTURES : {{CHLOÉ CLÉMENT}} EST INSCRITE.'),
    ('complet_capitales', 'DIMINUER LES APPORTS SUCRÉS DE {{MARIUS MORIN}}.'),
    ('complet_capitales', 'DEMANDE DE MATELAS SPÉCIFIQUE POUR {{SOLANGE HENRY}}.'),
    ('complet_capitales', 'LE STAGE DE {{YANIS ROUSSEL}} DÉBUTE AU RETOUR DES VACANCES.'),
    ('complet_capitales', 'PLAIE AU MOLLET À SURVEILLER CHEZ {{RAYMONDE MATHIEU}}.'),
    ('complet_capitales', "PAR LA PRÉSENTE NOUS ATTESTONS QUE {{LAETITIA MASSON}} FAIT PARTIE DE L'ÉQUIPE."),
    ('complet_capitales', 'NOTE DE SERVICE REMISE À {{ÉMILE DUVAL}} EN MAIN PROPRE.'),
    ('complet_capitales', 'ANNIVERSAIRE DE {{ANDRÉE DUMONT}} À CÉLÉBRER AU GOÛTER.'),
    ('complet_capitales', '{{MONIQUE LEMAIRE}} SOUHAITE CHANGER DE TABLE.'),
    ('complet_capitales', 'RETOUR DE PERMISSION DE {{JORDAN MEYER}} PRÉVU AVANT LE DÎNER.'),
    ('complet_capitales', 'PRESCRIPTION DE KINÉSITHÉRAPIE RENOUVELÉE POUR {{CLAUDINE DUFOUR}}.'),
    ('complet_capitales', 'ATTENTION AU RISQUE DE FUGUE DE {{ALPHONSE MEUNIER}}.'),
    ('complet_capitales', 'SYNTHÈSE ÉDUCATIVE CONCERNANT {{PAULINE BLANCHARD}} LE MOIS PROCHAIN.'),
    ('complet_capitales', 'LINGE PERSONNEL DE {{BERTHE GIRAUD}} NON ÉTIQUETÉ.'),
    ('complet_capitales', "TUTORAT DE LA NOUVELLE SALARIÉE {{INÈS JOLY}} CONFIÉ À L'ÉQUIPE DU MATIN."),
    ('complet_capitales', "LE DÉCÈS DE {{LÉONTINE BRUNET}} A ÉTÉ CONSTATÉ À L'AUBE."),
    ('complet_capitales', 'MISE À JOUR DU CONTRAT DE SÉJOUR DE {{FLORIAN GAILLARD}}.'),
    ('complet_capitales', 'ÉCHANGE DE GARDE DEMANDÉ PAR {{NADÈGE BARBIER}}.'),
    ('complet_capitales', 'PROTHÈSE AUDITIVE DE {{AUGUSTINE ARNAUD}} EN RÉPARATION.'),
    ('complet_capitales', 'CONTRÔLE DE LA GLYCÉMIE DE {{EUGÈNE RENARD}} AVANT CHAQUE REPAS.'),
    ('complet_capitales', "ORIENTATION VERS LE SERVICE D'AIDE PAR LE TRAVAIL POUR {{WASSIM BOUZID}}."),
    ('complet_capitales', 'TITRE DE SÉJOUR DE {{AMINATA CISSÉ}} À RENOUVELER.'),
    ('complet_capitales', '{{GWENAËLLE LE BIHAN}} ASSURE LA COORDINATION DES SOINS.'),
    ('complet_capitales', "REFUS D'ALIMENTATION SIGNALÉ POUR {{LÉONIE VUILLEMIN}}."),
    ('complet_capitales', 'DEVIS DE FAUTEUIL ROULANT AU BÉNÉFICE DE {{IGNACIO FERNANDEZ}}.'),
    ('complet_capitales', 'INSCRIPTION AU CENTRE DE LOISIRS DE {{MAËLYS PAGNOT}} ENREGISTRÉE.'),
    ('complet_capitales', 'AIDE À LA TOILETTE COMPLÈTE POUR {{ZOHRA BELKACEM}}.'),
    ('complet_capitales', 'COMMANDE DE PROTECTIONS POUR {{CÉLESTINE MOUGEOT}}.'),
    ('complet_capitales', "ABSENCE DE {{TIAGO GONÇALVES}} À L'ATELIER MENUISERIE."),
    ('complet_capitales', 'SOIZIC ET SON BINÔME REPRENNENT LE SECTEUR DE {{PHILOMÈNE JACQUOT}}.'),
    ('complet_capitales', "L'ACCOMPAGNEMENT DE {{MAMADOU TRAORÉ}} AU CABINET DENTAIRE EST ORGANISÉ."),
    ('complet_capitales', 'LETTRE DE LIAISON DE {{ANATOLE PERNOT}} NON REÇUE.'),
    ('complet_capitales', 'HEURES SUPPLÉMENTAIRES DE {{SVETLANA PETROVA}} À RÉGULARISER.'),
    ('complet_capitales', 'NOUVEL HÉMATOME OBSERVÉ SUR {{HONORINE CUENOT}}.'),
    ('complet_capitales', 'ENTRETIEN ANNUEL DE {{LOÏC KERVELLA}} FIXÉ À MARDI.'),
    ('complet_capitales', "EN RAISON D'UNE GRIPPE, {{ABDELKADER MEZIANE}} RESTE EN CHAMBRE."),
    ('complet_capitales', 'ALLERGIE À LA PÉNICILLINE CHEZ {{MARIE-THÉRÈSE FAIVRE}}.'),
    ('complet_capitales', '{{JEAN-CLAUDE GROSJEAN}} A ÉTÉ TRANSFÉRÉ AUX URGENCES.'),
    ('complet_capitales', 'PRIÈRE DE RECEVOIR LES PARENTS DE {{BARTOSZ WIŚNIEWSKI}}.'),
    ('complet_capitales', 'CURATELLE RENFORCÉE DEMANDÉE POUR {{LUDIVINE TOURNIER}}.'),
    ('complet_capitales', 'APPAREILLAGE DE NUIT À VÉRIFIER CHEZ {{FÉLICIE ROBBE}}.'),
    ('complet_capitales', 'DÉMISSION REÇUE CE MATIN DE {{PRISCILLIA NARAYANIN}}.'),
    ('complet_capitales', 'RÉFÉRENT DÉSIGNÉ POUR {{OKSANA SHEVCHENKO}} DÈS SON ARRIVÉE.'),
    ('complet_capitales', "PASSAGE DE L'INFIRMIÈRE LIBÉRALE CHEZ {{ANGE PAOLETTI}} DEUX FOIS PAR JOUR."),
    ('complet_capitales', "LA DEMANDE D'ALLOCATION DE {{MAITE IRIGOYEN}} EST ACCORDÉE."),
    ('complet_capitales', 'BILAN PSYCHOMOTEUR RÉALISÉ AVEC {{NOLWENN QUÉMÉNEUR}}.'),
    ('complet_capitales', 'SURVEILLANCE RAPPROCHÉE APRÈS LA CHUTE DE {{HIPPOLYTE VERNEREY}}.'),
    ('complet_capitales', "VIREMENT DE L'ARGENT DE POCHE DE {{CINDY HOARAU}} EFFECTUÉ."),
    ('complet_capitales', 'LES LUNETTES DE {{VICTORINE OUDOT}} ONT ÉTÉ CASSÉES.'),
    ('complet_capitales', 'CONVOCATION À LA MÉDECINE DU TRAVAIL POUR {{MEHDI AÏT AHMED}}.'),
    ('liste_prenoms', 'Douches du matin : {{Lucienne}}, {{Robert}}, {{Ginette}}, {{Marcel}} et {{Odette}}.'),
    ('liste_prenoms', 'Matin : {{Camille}}, {{Léa}}\nAprès-midi : {{Thomas}}, {{Manon}}\nNuit : {{Sandrine}}'),
    ('liste_prenoms', 'Lundi\t{{Julien}}\nMardi\t{{Aurélie}}\nMercredi\t{{Nicolas}}\nJeudi\t{{Élodie}}\nVendredi\t{{Mélanie}}'),
    ('liste_prenoms', '| Table 1 | {{Fernand}} | {{Simone}} | {{André}} |\n| Table 2 | {{Paulette}} | {{Yvette}} | {{Raymond}} |'),
    ('liste_prenoms', 'Sont inscrits à la sortie cinéma : {{Dylan}}, {{Océane}}, {{Mathéo}}, {{Jordan}}, {{Pauline}} et {{Florian}}.'),
    ('liste_prenoms', 'Pesée à faire cette semaine\n- {{Germaine}}\n- {{Henri}}\n- {{Colette}}\n- {{Maurice}}'),
    ('liste_prenoms', 'Binômes de la toilette : {{Fatima}} et {{Kevin}}, puis {{Chloé}} et {{Enzo}}.'),
    ('liste_prenoms', 'Coiffeur jeudi : {{Denise}} | {{Gaston}} | {{Huguette}} | {{Roger}} | {{Jeannine}}'),
    ('liste_prenoms', 'Week-end de garde\nSamedi : {{Laetitia}} / {{Yanis}}\nDimanche : {{Nadège}} / {{Loïc}}'),
    ('liste_prenoms', "Atelier mémoire avec {{Suzanne}}, {{Bernadette}}, {{Lucien}}, {{Thérèse}} puis, s'ils sont réveillés, {{Albert}} et {{Irène}}."),
    ('liste_prenoms', 'Prénom\tActivité\n{{Sébastien}}\tespaces verts\n{{Hugo}}\tblanchisserie\n{{Inès}}\trestauration\n{{Wassim}}\tmenuiserie'),
    ('liste_prenoms', 'Régime sans sel : {{Georges}}, {{Mireille}}, {{Josiane}}.'),
    ('liste_prenoms', 'Repas en chambre ce soir : {{Marius}} et {{Solange}} et {{Raymonde}}.'),
    ('liste_prenoms', 'Vaccins restant à faire :\n{{Émile}}\n{{Andrée}}\n{{Monique}}\n{{Claudine}}\n{{Alphonse}}'),
    ('liste_prenoms', 'Équipe du matin : {{Aminata}}, {{Gwenaëlle}}, {{Soizic}} ; équipe du soir : {{Mamadou}}, {{Svetlana}}, {{Ludivine}}.'),
    ('liste_prenoms', 'Congés de février posés par {{Priscillia}}, {{Tiago}} et {{Bartosz}}, à arbitrer.'),
    ('liste_prenoms', 'Kiné | {{Berthe}} | 9h\nOrtho | {{Léontine}} | 10h\nPsy | {{Augustine}} | 11h'),
    ('liste_prenoms', 'Changes à surveiller la nuit : {{Eugène}}, {{Léonie}}, {{Célestine}}, {{Philomène}}, {{Anatole}}.'),
    ('liste_prenoms', 'Transport du mardi\tALLER : {{Zohra}}, {{Ignacio}}\tRETOUR : {{Maëlys}}, {{Abdelkader}}'),
    ('liste_prenoms', 'Bonjour {{Honorine}}, {{Marie-Thérèse}} et {{Jean-Claude}} seront absents au goûter.'),
    ('liste_prenoms', 'Ménage des chambres : aile nord {{Oksana}}, {{Ange}} ; aile sud {{Maite}}, {{Nolwenn}}.'),
    ('liste_prenoms', 'Argent de poche distribué à {{Cindy}}, {{Mehdi}}, {{Steven}}, {{Jessica}} et {{Alexis}}.'),
    ('liste_prenoms', 'Astreinte\n\tsemaine 1 : {{Stéphanie}}\n\tsemaine 2 : {{Frédéric}}\n\tsemaine 3 : {{Karim}}\n\tsemaine 4 : {{Valérie}}'),
    ('liste_prenoms', "Ont signé la feuille d'émargement : {{Christophe}} | {{Nathalie}} | {{Ousmane}} | {{Morgane}} | {{Yohann}}"),
    ('liste_prenoms', 'Groupe jardinage : {{Killian}}, {{Lorenzo}}, {{Assia}}.\nGroupe poterie : {{Clémence}}, {{Gaëtan}}, {{Ylona}}.'),
]

_PERSONNE = re.compile(r"\{\{(.*?)\}\}", re.S)


def documents():
    """Le corpus : textes sans accolades et positions des personnes."""
    docs = []
    for forme, brut in PHRASES:
        morceaux, personnes, longueur, fin = [], [], 0, 0
        for m in _PERSONNE.finditer(brut):
            avant = brut[fin:m.start()]
            morceaux += [avant, m.group(1)]
            debut = longueur + len(avant)
            longueur = debut + len(m.group(1))
            personnes.append([debut, longueur])
            fin = m.end()
        morceaux.append(brut[fin:])
        docs.append({"id": len(docs), "forme": forme,
                     "text": "".join(morceaux), "personnes": personnes})
    return docs


def compte(docs, predictions, reglage):
    """Noms en clair par forme. Un nom l'est dès qu'une de ses lettres reste."""
    res = {}
    for d in docs:
        if d["id"] not in predictions:
            raise ValueError("phrase sans prédiction")
        p = predictions[d["id"]]
        couverts = {i for _, a, b in p[reglage] for i in range(a, b)}
        for (debut, fin), (insee, main_) in zip(d["personnes"], p["listes"]):
            forme = d["forme"]
            c = res.setdefault(
                forme, {"noms": 0, "en_clair": 0, "en_clair_par_liste": {}})
            c["noms"] += 1
            if any(d["text"][i].isalnum() and i not in couverts
                   for i in range(debut, fin)):
                c["en_clair"] += 1
                liste = ("écrite à la main" if main_
                         else "INSEE seule" if insee else "aucune")
                par = c["en_clair_par_liste"]
                par[liste] = par.get(liste, 0) + 1
    return res


def cout_des_regles(noms, pred_noms, travail, pred_travail):
    """Par règle simulée : noms encore en clair et mots ordinaires masqués."""
    res = {}
    for regle in sorted(k for k in next(iter(pred_noms.values())) if k != "id"):
        en_clair = 0
        for d in noms:
            couverts = {i for _, a, b in pred_noms[d["id"]][regle]
                        for i in range(a, b)}
            en_clair += sum(
                any(d["text"][i].isalnum() and i not in couverts
                    for i in range(a, b)) for a, b in d["personnes"])
        c = generate_corpus_travail.compte(
            travail, {i: p[regle] for i, p in pred_travail.items()})
        res[regle] = {"noms": en_clair,
                      "mots_noms_travail": c["noms"]["laisses"],
                      "phrases": c["ensemble"]["phrases_masquees"],
                      "mots": c["ensemble"]["mots_masques"]}
    return res


def _jsonl(chemin):
    with open(chemin, encoding="utf-8", newline="") as f:
        return [json.loads(x) for x in f.read().split("\n") if x.strip()]


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--out")
    p.add_argument("--compte", nargs=2, metavar=("CORPUS", "PREDICTIONS"))
    p.add_argument("--regles", nargs=4, metavar=(
        "NOMS", "PRED_NOMS", "TRAVAIL", "PRED_TRAVAIL"),
        help="sorties de bench/simule_regles_noms.dart")
    a = p.parse_args(argv)
    if a.regles:
        noms, pred_noms, travail, pred_travail = map(_jsonl, a.regles)
        res = cout_des_regles(noms, {d["id"]: d for d in pred_noms},
                              travail, {d["id"]: d for d in pred_travail})
        for regle, c in res.items():
            print(f"{regle} : noms en clair {c['noms']} ; corpus de travail : "
                  f"mots de noms en clair {c['mots_noms_travail']}, mots "
                  f"ordinaires masqués {c['mots']} dans {c['phrases']} phrases")
    elif a.compte:
        docs = [d for d in _jsonl(a.compte[0]) if d["personnes"]]
        preds = {d["id"]: d for d in _jsonl(a.compte[1])}
        for reglage in REGLAGES:
            res = compte(docs, preds, reglage)
            for forme, c in sorted(res.items()):
                print(f"{reglage} {forme} : {c['en_clair']} / {c['noms']} ; "
                      f"liste {dict(sorted(c['en_clair_par_liste'].items()))}")
            print(f"{reglage} ensemble : "
                  f"{sum(c['en_clair'] for c in res.values())} / "
                  f"{sum(c['noms'] for c in res.values())}")
    elif a.out:
        with open(a.out, "w", encoding="utf-8") as f:
            for d in documents():
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
        print(f"{len(documents())} textes écrits")
    else:
        p.error("--out, --compte ou --regles")
    return 0


if __name__ == "__main__":
    sys.exit(main())
