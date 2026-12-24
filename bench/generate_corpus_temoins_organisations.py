#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Corpus témoin aveugle (noms d'organisations), 100 % synthétique, écrit à la main.

Dans les blocs, « @nom » ouvre une forme ; chaque autre ligne est une phrase ;
les valeurs attendues sont entre accolades (retirées du texte produit).
Conventions : les accolades entourent le nom seul ; l'article, l'introducteur
(« la société », « association ») et la forme juridique restent hors valeur.
Tous les noms d'organisations et de personnes sont inventés.
"""

import argparse
import collections
import json
import re

ORGANISATIONS = """
@juridique_avant
La SARL {Belvarenne} assure l'entretien des locaux depuis janvier.
Merci de régler la facture de la SARL {Trois Sapinettes} avant la fin du mois.
Le devis de la SARL {Menuiserie Vautrelle} a été accepté.
Notre prestataire, la SARL {Ombrelune Services}, ne répond plus au téléphone.
Elle a travaillé six ans pour la SARL {Cordevaux}.
La SARL {Ambulances du Val Cerisier} passera à neuf heures.
Courrier adressé à la SARL {Pressing Lormélie} en recommandé.
La SAS {Quorvia} reprend le marché de la restauration.
Contrat de maintenance signé avec la SAS {Ferrolux Ascenseurs}.
La SAS {Numéris Valdoré} héberge notre logiciel de soins.
Son dernier employeur était la SAS {Kervalion}.
La SAS {Aubépine Domicile} intervient chez Monsieur deux fois par jour.
Nous avons reçu une relance de la SAS {Tisseval}.
La SASU {Plumeroy Conseil} animera la formation.
Le gérant de la SASU {Oravelle} demande un rendez-vous.
Facture n° 12 de la SASU {Clairmotte Transports} à vérifier.
La SA {Grandvaux Industries} recrute des personnes en insertion.
Le siège de la SA {Helvamine} a déménagé.
Elle est salariée de la SA {Morcenay} depuis 2019.
La SCI {Les Tilleuls d'Arvenne} est propriétaire du bâtiment.
Le bail est conclu avec la SCI {Pierrebrune}.
Quittance émise par la SCI {Roc Sauvelin}.
L'EURL {Jardins Pelloquet} taille les haies du parc.
Un bon de commande a été envoyé à l'EURL {Vitrerie Saunoise}.
La SNC {Duvernelle et Fils} tient le tabac du village.
Les patients sont suivis à la SELARL {Kinésis Orvanne}.
La SELARL {Pharmacie des Trois Combes} prépare les piluliers.
Ordonnance transmise à la SELARL {Biolys Montarel}.
La SCM {Les Praticiens de l'Aiguade} partage le secrétariat.
Une réunion est prévue à la SCM {Cap Sérénade}.
La SCP {Vernaz et Collombin} rédige l'acte de vente.
Le mandataire désigné est la SCP {Harmelin Associés}.
Le GIE {Blanchisserie Entre Deux Rives} traite le linge des résidents.
Nous adhérons au GIE {Mutualis Sorbier} depuis mars.
LA SARL {BELVOIR PROPRETÉ} INTERVIENDRA LUNDI.
CONTRAT SIGNÉ AVEC LA SAS {VALTÉRIA}.
FACTURE SCI {LES GLYCINES ROUSSES} EN ATTENTE.
APPELER LA SELARL {ORTHOVAL} AVANT MIDI.
- SARL {Fournil Bressandin} : pain du matin
- SAS {Médivance Jura} : location des lits
- EURL {Plomberie Castagnol} : fuite au deuxième étage
- GIE {Santé Lisonne} : mutualisation des achats
Peux-tu relancer la SARL {Électricité Fauvernier} pour le devis ?
La convention avec la SAS {Lumivia Formation} expire en juin.
Objet : résiliation du contrat avec la SARL {Netoyance}.
La SARL {Meunier-Castelle} remplace les fenêtres la semaine prochaine.
Un chèque a été remis à la SARL {Florabel}.
La SAS {Ergovia} prête un fauteuil à l'essai.
Avez-vous reçu le planning de la SAS {Intérim Belcourt} ?
La SASU {Toquenelle} livre le pain sans sel.
La SA {Lithéra} publie son index d'égalité.
La SCI {Aux Quatre Fontaines} augmente le loyer.
L'EURL {Serrurerie Brisard} a changé le barillet.
La SNC {Perrot-Vuillaume} fournit les journaux.
La SELARL {Dentalys Chaux} ne prend plus de nouveaux patients.
La SCM {Pôle Orvanne} mutualise le standard.
La SCP {Tabellion et Roussey} conserve le testament.
Le GIE {Achats Bellerive} négocie les tarifs.
IMPAYÉ SIGNALÉ PAR LA SARL {GARAGE MONNOT-SEREY}.
VOIR LE BON DE L'EURL {PEINTURES LAVIRON}.
- SASU {Domotia} : détecteurs
- SCP {Guyot-Ferrand} : conseil juridique
La SARL {Couverture Jeannerod} bâche le toit ce matin.
Nous avons un litige avec la SAS {Recouvrax}.
La SA {Papeterie Ormevel} livre les ramettes.
L'EURL {Optique Saurel-Vian} vient pour les lunettes.
@juridique_apres
{Belvarenne} SARL a transmis son attestation d'assurance.
Le devis de {Orchamel} SAS est joint à ce courriel.
{Vautrin Frères} SARL livrera les fauteuils mardi.
Nous avons rencontré les représentants de {Sylvacoop} SA.
Le marché a été attribué à {Restaubelle} SAS.
La facture de {Clavéria} SASU est en double.
{Montrichard Bâtiment} EURL refera la toiture.
Le propriétaire des murs est {Beaurepli} SCI.
Les analyses sont faites par {Hématia} SELARL.
Il est associé chez {Dorval et Pinsard} SCP.
La boulangerie {Mie Dorée de Sancey} SNC ferme en août.
Un avoir nous a été accordé par {Textivoire} SA.
Les lits médicalisés viennent de {Orthéa Confort} SAS.
{Proxadom Services} SARL recherche des auxiliaires de vie.
Merci d'envoyer le bon signé à {Ascenvia} SAS.
La secrétaire de {Kinévie} SCM a confirmé le créneau.
L'offre de {Quantiviel} SA expire vendredi.
{Gravelot} SARL a sous-traité la peinture.
Le stage se déroulera chez {Ébénisterie Mornay} EURL.
{NUTRIVAL} SAS : LIVRAISON MANQUANTE CE MATIN.
RELANCER {CHAUFFAGE PERRODIN} SARL POUR LA CHAUDIÈRE.
ATTESTATION REÇUE DE {VIGILARME} SA.
- {Lavandière du Doubs} SARL : linge plat
- {Siccalis} SAS : protections et changes
- {Armoires Tissot-Brevan} SA : mobilier
Le contrat entre {Novalhia} SAS et notre établissement est reconduit.
La société {Perlimont} SA a changé de gérant.
{Taxi Vallonnier} SARL facture le transport au forfait.
Sa candidature mentionne deux ans chez {Ferblantis} SAS.
Le courrier de {Juravia Assistance} SASU est arrivé hier.
{Ergovia} SAS demande le retour du matériel prêté.
Le contrat avec {Toquenelle} SASU est tacitement reconduit.
{Lithéra} SA cherche un magasinier.
Une remise est proposée par {Florabel} SARL.
Il a signé une promesse d'embauche chez {Domotia} SASU.
{Garage Monnot-Serey} SARL a gardé le minibus.
La part sociale de {Pierrebrune} SCI doit être évaluée.
La réponse de {Dentalys Chaux} SELARL est attendue.
DERNIER AVIS DE {BELCOURT INTÉRIM} SAS.
- {Florabel} SARL : fleurs du hall
{Recouvrax} SAS a envoyé une mise en demeure.
{Couverture Jeannerod} SARL reviendra après la pluie.
L'interlocuteur chez {Ormevel} SA a changé.
@introducteur
La société {Brisquelune} propose une solution de télésurveillance.
La société {Valmoriane} a envoyé son technicien.
Nous changeons de fournisseur pour la société {Ozanelle}.
Sa fille travaille dans la société {Kerbrume}.
L'association {Les Lucioles de Brévanne} anime les ateliers du jeudi.
Une bénévole de l'association {Passerelle Amarante} rend visite à Madame.
Il est suivi par l'association {Tremplin des Sorbes}.
L'association {Au Fil de l'Orvaine} organise le loto.
La subvention demandée à la fondation {Aldéric Vaumont} a été accordée.
La fondation {Sainte-Ysoline} gère deux foyers dans le secteur.
Un appel à projets de la fondation {Clairsemence} vient de sortir.
L'entreprise {Ramonet Vauclair} accueille trois travailleurs en détachement.
Visite de l'entreprise {Cartonnages Belissard} prévue jeudi.
L'entreprise {Soudexia} a rompu la période d'essai.
Le cabinet {Lherminet} assure notre comptabilité.
Nous attendons le rapport du cabinet {Orsane Audit}.
Le cabinet {Delarbre et Munsch} défend le salarié.
L'offre du cabinet {Praxéo} concerne les risques psychosociaux.
Le groupe {Séréniales} reprend trois établissements voisins.
La directrice du groupe {Altavie} viendra en visite.
Elle vient d'être embauchée par le groupe {Médoria}.
Les prélèvements partent au laboratoire {Cytolane} à dix heures.
Le laboratoire {Vaubiotique} a modifié ses flacons.
Résultats en attente du laboratoire {Analys'Orbe}.
La mutuelle {Solivie} refuse la prise en charge.
Envoyez la facture à la mutuelle {Harmonelle du Haut-Doubs}.
Son attestation de la mutuelle {Prévalys} est périmée.
La coopérative {Les Vergers de Malbrune} livre les pommes.
Nous achetons les légumes à la coopérative {Terrabelle}.
La coopérative {Coop'Aiguillon} emploie deux anciens stagiaires.
Les établissements {Grosperrin-Vialet} réparent le chariot.
Commande passée aux établissements {Mouchotte}.
Les Établissements {Fabresse} ferment pour inventaire.
La Société {Luzernat} nous a adressé ses vœux.
L'Association {Cœur de Combe} recherche un trésorier.
La Fondation {Merisaie} finance le minibus.
Le Cabinet {Aubry-Sellenet} a transmis le bilan.
Le Groupe {Ivernia} annonce un plan de recrutement.
Le Laboratoire {Dermalys} a rappelé un lot de crème.
La Mutuelle {Arpège Comtois} change ses tarifs.
L'ASSOCIATION {LES MAINS TENDUES DE VOUGEY} PASSERA SAMEDI.
LE LABORATOIRE {BIOSERRE} NE PASSE PAS CE DIMANCHE.
CONTACTER LA SOCIÉTÉ {TÉLÉVIGIE} POUR L'APPEL MALADE.
DEVIS DES ÉTABLISSEMENTS {CHARMOILLE} À SIGNER.
RÉUNION AVEC LE GROUPE {HORIZÉA} REPORTÉE.
- association {Rire en Cascade} : clowns à l'hôpital
- société {Hygiéval} : désinsectisation
- cabinet {Rochemaure} : bilan orthophonique
- laboratoire {Sérolab Vernois} : prises de sang
- mutuelle {Ambrelia} : devis dentaire
- fondation {Petit Saule} : mécénat
Pouvez-vous joindre la société {Quincaillux} au sujet des clés ?
Je sors d'un entretien avec l'association {Vivre Debout en Lisonne}.
Le protocole fourni par la société {Stérivane} est incomplet.
Notre convention avec la société {Mobiléa} prévoit un véhicule adapté.
Les jeunes de l'association {La Ruche Volante} viennent chanter.
Le salarié cite son passage à l'entreprise {Galvanor}.
Le représentant des établissements {Pourchet-Lamy} est à l'accueil.
L'audit sera conduit par le cabinet {Valoris Santé}.
La coopérative {La Fruitière des Hauts Prés} offre le fromage.
La société {Aquiline Traitement} analyse l'eau du réseau.
Le véhicule appartient à la société {Rolvenn}.
L'association {Trait d'Union des Combes} organise un vide-grenier.
Elle est trésorière de l'association {Pas à Pas en Lisonne}.
La fondation {Ombeline Sarrazin} attribue des bourses.
L'entreprise {Metalorne} propose un poste aménagé.
Le cabinet {Vosgelle Conseil} accompagne le changement.
Le groupe {Castellane Horizon} ouvre une résidence.
Le laboratoire {Nutrisane} envoie des échantillons.
La mutuelle {Concordia des Cimes} tient une permanence.
La coopérative {Lait de Combelle} recrute un chauffeur.
Les établissements {Vuillemot et Cie} livrent le fioul.
La société {Klaravox} installe l'interphonie.
L'association {Les Aiguilles Joyeuses} offre des plaids.
Le cabinet {Féliot-Barrand} réalise le diagnostic amiante.
L'entreprise {Peausserie Valdenaire} nous a contactés.
Le laboratoire {Phytorel} propose une démonstration.
@nu
{Brisquelune} n'a toujours pas livré les gants.
J'ai appelé {Ozanelle} pour la panne du lave-linge.
Le technicien de {Ferrolux} est attendu à quatorze heures.
Peux-tu envoyer le planning à {Aubépine Domicile} ?
Chez {Valmoriane}, le service après-vente est fermé le samedi.
La facture {Quorvia} du mois dernier est erronée.
Nous travaillons avec {Stérivane} depuis trois ans.
Les repas sont préparés par {Restaubelle}.
Le logiciel de {Numéris Valdoré} a planté ce matin.
Il a démissionné de {Kervalion} en mars.
Merci de prévenir {Proxadom} de l'hospitalisation.
{Orthéa Confort} reprend le matelas à air vendredi.
La livraison de {Siccalis} est incomplète.
{Cytolane} a rendu les résultats en retard.
On attend le retour de {Solivie} pour la chambre particulière.
La benne de {Netoyance} bloque l'accès des pompiers.
Elle a fait son alternance chez {Praxéo}.
Les clowns de {Rire en Cascade} reviennent en février.
Le minibus est prêté par {Tremplin des Sorbes}.
Virement reçu de {Clairsemence} ce matin.
{Médivance} facture désormais la location au trimestre.
Le contrat {Vigilarme} arrive à échéance.
Ton badge a été commandé chez {Signalvia}.
Objet : réclamation auprès de {Textivoire}.
Cordialement, l'équipe {Lumivia}.
Je transfère le message de {Passerelle Amarante} à la psychologue.
Selon {Altavie}, la fusion sera effective en septembre.
Nous n'avons aucune nouvelle de {Juravia Assistance}.
{Terrabelle} propose des paniers de saison.
La hotline de {Softellerie Mirage} ne décroche pas.
Commander les compresses chez {Pansélia}.
L'intervention de {Castagnol Dépannage} a duré dix minutes.
Les intérimaires envoyés par {Jobéliane} commencent lundi.
Madame reçoit toujours les courriers de {Prévalys}.
{VALMORIANE} NE REPRENDRA PAS LE MATÉRIEL AVANT LUNDI.
RAPPELER {FERROLUX} POUR L'ASCENSEUR.
PANNE SIGNALÉE À {HYGIÉVAL}.
COLIS {PANSÉLIA} ARRIVÉ À L'ACCUEIL.
- {Brisquelune} : capteurs de chute
- {Restaubelle} : repas du soir
- {Jobéliane} : remplacements de nuit
- {Signalvia} : badges et clés
- {Mobiléa} : transport adapté
- {Ambrelia} : complémentaire santé
Fournisseurs à relancer : {Siccalis}, {Orthéa} et {Netoyance}.
Deux devis reçus, l'un de {Chromalie}, l'autre de {Peintureval}.
{Aquiline} passera relever les prélèvements d'eau.
Peux-tu confirmer à {Rolvenn} l'heure du retour ?
{Metalorne} accepte un essai de deux semaines.
Le dossier est parti chez {Vosgelle} hier soir.
{Nutrisane} a changé la référence du complément.
J'attends un rappel de {Domotia}.
L'abonnement {Télévigie} est prélevé chaque mois.
Fabrice, tu as des nouvelles de {Galvanor} ?
La remorque de {Cartonnages Belissard} est garée devant.
Depuis que {Séréniales} a repris la résidence, tout change.
Le marché avec {Hygiéval} prend fin au printemps.
La navette {Rolvenn} est en retard.
{Toquenelle} ne livre pas le lundi de Pâques.
{PEINTUREVAL} COMMENCE LE COULOIR MERCREDI.
URGENT : RAPPELER {ERGOVIA}.
- {Aquiline} : analyses d'eau
- {Metalorne} : stage de découverte
- {Chromalie} : reprographie
À contacter : {Florabel}, {Toquenelle} et {Lithéra}.
{Klaravox} intervient demain matin.
Qui a signé le bon de {Recouvrax} ?
{Phytorel} a augmenté ses prix.
Les plaids des {Aiguilles Joyeuses} sont arrivés.
MERCI DE PAYER {ORMEVEL} AVANT VENDREDI.
- {Klaravox} : interphonie
- {Phytorel} : huiles de massage
"""

TEMOINS = """
@groupe
Le groupe de parole des aidants se réunit mardi.
Elle participe au groupe de Parole du mercredi.
Le Groupe de travail sur la bientraitance reprend en janvier.
Un groupe de Marche part à dix heures.
Je t'ai ajouté au groupe WhatsApp de l'équipe de nuit.
Le message est passé sur le groupe Teams du service.
Merci de ne rien publier sur le groupe Signal.
Le groupe Électrogène a été testé ce matin.
Son groupe sanguin n'est pas noté dans le dossier.
Le Groupe Iso-Ressources est à réévaluer.
Un groupe Mémoire est proposé aux résidents.
L'atelier se fait en petit groupe de quatre.
Le groupe Cuisine prépare une tarte aux pommes.
Groupe de Pilotage : ordre du jour joint.
Le groupe d'Analyse des pratiques est reporté.
GROUPE DE PAROLE ANNULÉ CE SOIR.
Le groupe des Grands est parti au jardin.
Créer un groupe de diffusion pour les remplaçants.
Le groupe qualité valide la procédure.
Le groupe Jardinage reprendra au printemps.
Un groupe électrogène de secours est loué.
Le groupe de Gym douce accueille un nouveau.
Elle change de groupe à la rentrée.
Le Groupe Projet se réunit en salle bleue.
- groupe de parole : jeudi soir
@association
Il fréquente une association de Loisirs le samedi.
L'association de quartier prête la salle.
Une Association d'aide à domicile doit être contactée.
Les statuts de l'association Loi 1901 sont à jour.
L'Association des familles n'est pas encore constituée.
L'association de médicaments est contre-indiquée.
Nous cherchons une association Sportive adaptée.
L'association Tutélaire n'a pas encore été désignée.
L'association d'idées l'aide à retrouver les mots.
Le bureau de l'Association se renouvelle cette année.
ASSOCIATION DE MALFAITEURS : TITRE DU FILM DE CE SOIR.
L'association des deux traitements a été arrêtée.
Une association bénévole pourrait assurer les visites.
L'association Gestionnaire sera informée par la direction.
Il souhaite rejoindre une association d'Anciens Combattants.
Aucune association n'a répondu à la demande.
ASSOCIATION DES USAGERS : ÉLECTION À PRÉVOIR.
L'association entre fatigue et chute est fréquente.
@societe
La société Civile doit être associée au débat.
Une société Savante a publié des recommandations.
La Société évolue, nos pratiques aussi.
Il se plaint que la société ne s'occupe plus des anciens.
Le cours porte sur la société de consommation.
La société d'intérim sera choisie plus tard.
La société de nettoyage passe après le service.
La Société Anonyme est un statut juridique parmi d'autres.
La société Prestataire devra fournir une attestation.
Il apprécie la société des autres résidents.
LA SOCIÉTÉ DE TRANSPORT N'EST PAS ENCORE CONFIRMÉE.
La société mère n'est pas concernée par cet avenant.
La société Protectrice des animaux recueillera le chat.
Cette société de portage de repas reste à choisir.
La Société de Gestion sera désignée plus tard.
Vivre en société demande des règles.
La société de chauffage sera consultée.
@fondation
La fondation du bâtiment présente une fissure.
La Fondation reconnue d'utilité publique obéit à des règles précises.
La fondation d'entreprise est un outil de mécénat.
Depuis la fondation du service, l'organisation a changé.
Le fond de teint et la fondation ne sont pas fournis.
La Fondation Hospitalière est un statut évoqué en cours.
La fondation de la terrasse doit être reprise.
La Fondation Abritée est une notion de droit.
@entreprise
Il travaille en entreprise Adaptée depuis deux ans.
Une Entreprise de travail temporaire a été sollicitée.
L'entreprise Utilisatrice signe le contrat de mise à disposition.
Le stage en entreprise est prévu en mars.
L'accord d'Entreprise a été renégocié.
La médecine du travail contacte l'entreprise directement.
Le comité d'Entreprise n'existe plus sous ce nom.
L'entreprise d'insertion recrute des agents d'entretien.
Quelle entreprise va refaire la toiture ?
L'Entreprise extérieure doit remettre un plan de prévention.
ENTREPRISE ADAPTÉE : DOSSIER À COMPLÉTER.
Le projet d'entreprise sera présenté aux salariés.
L'entreprise Familiale de son père a fermé.
Une entreprise de déménagement est à prévoir.
L'Entreprise Apprenante est le thème du séminaire.
Le livret d'épargne entreprise a changé.
La visite d'Entreprise est fixée au printemps.
L'entreprise de pompes funèbres a été prévenue.
@cabinet
Le cabinet Médical est fermé le jeudi.
Son Cabinet infirmier passe matin et soir.
Le cabinet Dentaire a déplacé le rendez-vous.
Le cabinet de toilette est à adapter.
Un cabinet d'Avocats sera consulté si besoin.
Le cabinet Comptable attend les bulletins.
Le cabinet du Dr Morvandel rappellera cet après-midi.
Passer au cabinet du docteur Ysambert avant midi.
Le cabinet de Maître Collinot a envoyé l'acte.
Le cabinet de radiologie demande l'ancien cliché.
Le Cabinet du Maire a répondu à la famille.
CABINET MÉDICAL FERMÉ JUSQU'À LUNDI.
Un cabinet de recrutement pourrait aider.
Le cabinet de Mme Perrault, psychologue, est à l'étage.
Le cabinet de kinésithérapie ferme en août.
Il travaille en cabinet Libéral depuis peu.
Le cabinet du Docteur Aubertel est saturé.
Le cabinet d'expertise enverra un rapport.
CABINET DU DR LANCHY : LIGNE OCCUPÉE.
Le cabinet du Dr Féraudin est au rez-de-chaussée.
@laboratoire
Le laboratoire d'Analyses ferme à midi.
Appeler le laboratoire de ville pour les résultats.
Le Laboratoire Hospitalier a changé ses horaires.
Un laboratoire d'idées est proposé aux cadres.
Le laboratoire Pharmaceutique doit être informé de l'effet indésirable.
Les tubes sont à déposer au laboratoire avant neuf heures.
LABORATOIRE D'ANATOMOPATHOLOGIE : RÉSULTAT ATTENDU.
Le laboratoire de langues est libre le vendredi.
Le Laboratoire de Biologie Médicale transmet par messagerie sécurisée.
Le laboratoire Central est en sous-sol.
Un technicien de laboratoire viendra en stage.
Le laboratoire d'Hygiène contrôle les surfaces.
@mutuelle
La mutuelle Obligatoire couvre une partie des frais.
Sa Mutuelle complémentaire ne rembourse pas la télévision.
Pensez à joindre la carte de mutuelle à l'admission.
La Mutuelle d'entreprise est financée à moitié par l'employeur.
Une aide mutuelle s'est installée entre les voisines.
La mutuelle Santé doit être mise à jour.
MUTUELLE EXPIRÉE : DEMANDER LE NOUVEAU JUSTIFICATIF.
La mutuelle de Monsieur n'est pas renseignée.
La Mutuelle Solidaire et Responsable est un type de contrat.
La mutuelle Familiale de Madame reste à vérifier.
Une mutuelle Communale est proposée aux habitants.
L'adhésion à la mutuelle Collective est obligatoire.
@cooperative
La coopérative Scolaire finance la sortie.
Une Coopérative d'achat pourrait réduire les coûts.
La coopérative Agricole du canton propose des visites.
Le modèle de la société Coopérative intéresse l'équipe.
La coopérative d'activité accompagne les créateurs.
LA COOPÉRATIVE DU VILLAGE EST FERMÉE LE LUNDI.
La coopérative Maraîchère la plus proche livre-t-elle ?
Une coopérative de soins est envisagée par les infirmiers.
@etablissements
Les établissements Médico-sociaux sont soumis à évaluation.
Les Établissements Recevant du Public doivent tenir un registre.
Tous les établissements du secteur sont concernés.
Les établissements Publics appliquent une autre grille.
La directrice passe dans les Établissements le vendredi.
Les établissements d'hébergement ont reçu la consigne.
Les établissements Scolaires sont en vacances.
ÉTABLISSEMENTS FERMÉS LE JOUR FÉRIÉ.
Les établissements sanitaires voisins manquent de personnel.
Les établissements Partenaires seront invités.
Les Établissements et Services d'Aide par le Travail recrutent.
CONCERNE TOUS LES ÉTABLISSEMENTS DU PÔLE.
@sa_pronom
SA FILLE PASSE DEMAIN.
SA TENSION EST STABLE CE MATIN.
SA FAMILLE A ÉTÉ PRÉVENUE.
SA CHAMBRE EST À REFAIRE.
SA DOULEUR AUGMENTE À LA MOBILISATION.
SA SŒUR APPORTE LE LINGE PROPRE.
SA PRISE DE SANG EST PRÉVUE MARDI.
SA CANNE A ÉTÉ RETROUVÉE AU SALON.
Sa fille a demandé à être rappelée.
Sa Mutuelle a été contactée.
Sa Société de chasse lui manque beaucoup.
Sa Carte Vitale est dans le tiroir.
Sa Demande de congés est en attente.
SA GLYCÉMIE : 1,10 G.
SA RETRAITE COMMENCE EN AVRIL.
SA VOITURE GÊNE L'ENTRÉE DES AMBULANCES.
À SA DEMANDE, LA PORTE RESTE OUVERTE.
SA et Aide-soignante de nuit, elle signe les transmissions.
SA MÈRE ÉTAIT COUTURIÈRE.
SA VALISE EST PRÊTE POUR LA SORTIE.
SA PROTHÈSE DENTAIRE EST PERDUE.
SA TUTRICE DOIT SIGNER.
SA VUE BAISSE BEAUCOUP.
SA MUTUELLE REFUSE LE DEVIS.
SA SOCIÉTÉ DE TAXI HABITUELLE EST FERMÉE.
SA DERNIÈRE SELLE DATE DE TROIS JOURS.
Sa Fiche de Paie est incomplète.
Sa Tante Germaine lui écrit souvent.
SA PERTE DE POIDS INQUIÈTE L'ÉQUIPE.
SA COUVERTURE EST TROP FINE.
SA VISITE EST ANNULÉE.
@sas_local
Les visiteurs patientent dans le SAS d'entrée.
Le SAS de décontamination doit rester fermé.
Nettoyer le SAS Logistique avant la livraison.
LE SAS DE LA BLANCHISSERIE EST ENCOMBRÉ.
Ne laissez pas les cartons dans le SAS.
La porte du SAS Ambulances ne ferme plus.
SAS PROPRE / SAS SALE : RESPECTER LE SENS DE CIRCULATION.
Un SAS Sécurisé sépare l'unité protégée du hall.
Le code du sas a changé.
SAS DE L'UNITÉ FERMÉ À CLÉ LA NUIT.
Le SAS Visiteurs est équipé de gel hydroalcoolique.
AÉRER LE SAS APRÈS CHAQUE PASSAGE.
Le SAS Déchets sera vidé ce soir.
Le chariot est resté dans le sas de livraison.
Un SAS d'habillage précède la chambre en isolement.
Le SAS du sous-sol a été inondé.
@sigles
Le SCI est noté dans le compte rendu de rééducation.
Le SSIAD reprend les soins à la sortie.
La commission du SSR se tient lundi.
Le CSE sera consulté sur les horaires.
La demande d'USLD est en cours.
Un SAMSAH pourrait l'accompagner.
Le SAVS confirme la visite à domicile.
Il reste un lit en UHR.
Le PASA accueille six personnes aujourd'hui.
Le DUERP doit être actualisé par le service RH.
La CME valide le protocole douleur.
L'EOH passe contrôler les chariots.
Le CVS se réunit trois fois par an.
La PUI livre les traitements le matin.
SCI 2 : surveillance rapprochée selon la grille interne.
Le SAS 90 n'est pas la norme demandée ici.
La SARL est une forme juridique étudiée en formation.
Choisir entre SAS et SARL demande l'avis d'un juriste.
La création d'une SCI familiale est envisagée par le fils.
Il a été gérant d'une SARL pendant vingt ans.
Le GIE est une structure de coopération.
Les SELARL concernent les professions libérales.
UNE EURL NE COMPTE QU'UN SEUL ASSOCIÉ.
Le FAM n'a pas de place avant l'été.
La MAS organise une journée portes ouvertes.
L'ESAT propose un stage de découverte.
Le SESSAD suit l'enfant depuis l'an dernier.
L'IME ferme pendant les congés.
La commission CSSCT s'est réunie.
Le DIPEC sera rédigé avec le référent.
L'IDEC prépare le planning des soins.
La GPEC figure au programme.
Le RUP est consultable au secrétariat.
SCM : sigle à préciser dans le compte rendu.
Le CDD devient un CDI en mars.
L'UVP compte douze places.
Le GIR est passé à deux.
Le SAAD assure le lever.
@documents
Le Projet d'Accompagnement Personnalisé est à signer.
Joindre le Livret d'Accueil au dossier.
Le Règlement de Fonctionnement est affiché dans le hall.
La Charte des Droits et Libertés est remise à l'entrée.
Le Contrat de Séjour sera relu avec la famille.
La Fiche de Liaison Urgences est incomplète.
Le Plan de Soins Infirmiers a été modifié.
Le Document Unique d'Évaluation des Risques est à revoir.
Le Rapport d'Activité annuel est en préparation.
Compléter la Déclaration d'Accident du Travail.
La Convention Collective applicable figure sur le bulletin.
NOTE DE SERVICE : NOUVEAUX HORAIRES DE LA LINGERIE.
PROCÈS-VERBAL DE LA RÉUNION DU PERSONNEL.
Objet : Demande de Temps Partiel Thérapeutique.
Le Registre Unique du Personnel est tenu au secrétariat.
L'Attestation Employeur est prête à être signée.
Le Projet d'Établissement couvre cinq ans.
La Grille d'Évaluation de la Douleur est à côté du poste.
COMPTE RENDU DE SYNTHÈSE À DIFFUSER.
La Lettre de Mission précise les objectifs.
La Feuille de Route du trimestre est prête.
Signer l'Avenant au Contrat de Travail avant vendredi.
La Demande d'Allocation Personnalisée d'Autonomie est partie.
Le Mandat de Protection Future est à expliquer à la famille.
L'Ordre du Jour sera envoyé lundi.
La Fiche Individuelle de Prévention est à remplir.
BULLETIN DE SALAIRE DISPONIBLE DANS LE COFFRE-FORT NUMÉRIQUE.
Le Guide des Bonnes Pratiques est rangé en salle de soins.
La Procédure de Signalement a été mise à jour.
Le Plan Bleu est activé.
La Note d'Information aux Familles est affichée.
@applications
Envoie-moi le tableau Excel avant ce soir.
Le courrier est enregistré au format Word.
La réunion aura lieu sur Zoom.
Partage le fichier sur Teams plutôt que par courriel.
Un message WhatsApp ne remplace pas une transmission écrite.
Son agenda Outlook est à jour.
La famille souhaite un appel Skype dimanche.
La présentation PowerPoint est sur la clé.
Le formulaire est disponible en PDF.
Il regarde des vidéos sur YouTube après le repas.
La tablette Android de l'accueil est déchargée.
L'iPad sert à l'atelier musique.
Ouvre le lien avec Chrome ou Firefox.
L'imprimante Wi-Fi ne répond plus.
Le planning est partagé sur Google Drive.
Envoie la photo du menu par Messenger.
La visioconférence Webex commence bientôt.
Le mot de passe Windows expire.
Elle consulte Doctolib pour son rendez-vous.
Range la note dans OneDrive.
La recherche sur Google n'a rien donné.
La liste est dans un classeur LibreOffice.
Utilise Adobe Reader pour signer.
@services_internes
La Direction des Ressources Humaines répondra sous huit jours.
Le Service Qualité organise un audit interne.
La Cellule d'Hygiène se réunit jeudi.
Le Pôle Gérontologie recrute un ergothérapeute.
L'Unité Les Mimosas accueille deux nouveaux résidents.
La salle Tournesol est réservée pour la synthèse.
Le Bureau des Entrées ferme à dix-sept heures.
L'Équipe Mobile de Soins Palliatifs passe mercredi.
LE SERVICE TECHNIQUE EST PRÉVENU.
La Lingerie Centrale attend le linge marqué.
Le Secrétariat Médical a déplacé la consultation.
L'Accueil de Jour sera fermé la semaine prochaine.
La Maison des Aînés du quartier est un projet à l'étude.
Le Conseil de la Vie Sociale a émis un avis.
La Commission des Menus propose un repas à thème.
Le Comité de Direction valide le budget.
La Résidence sera repeinte cet été.
L'Atelier Bois reprend mardi.
La Conciergerie garde les colis.
L'Infirmerie est fermée pendant la relève.
LA DIRECTION INFORME LES FAMILLES.
Le Foyer de Vie prépare sa fête annuelle.
L'Antenne Nord couvre trois cantons.
Le Service des Admissions rappellera.
@personnes_et_lieux
Le Dr Vellumaire passera en fin de matinée.
Mme Tissandier souhaite changer de chambre.
M. Orvoine a signé son contrat.
La famille Brancourt arrive de Besançon.
Elle habite rue de la Fontaine à Dole.
Le rendez-vous est prévu à Pontarlier.
Merci à Julie pour le remplacement.
Son fils Théo vit près de Belfort.
Me Faivrelle a reçu la famille.
Le Pr Audincourtois assure la consultation mémoire.
Mme Sarl habite au deuxième étage.
Il rentre chez sa sœur à Lons-le-Saunier.
La salle Jura est libre cet après-midi.
@phrases_courantes
Veuillez trouver ci-joint le devis demandé.
Je reviens vers vous dès réception de la facture.
Cordialement, le service des admissions.
Bien à vous, la cadre de santé.
Le fournisseur habituel est en rupture de stock.
Notre prestataire informatique passera vendredi.
L'employeur précédent n'a pas fourni le certificat.
La Banque demande un relevé d'identité.
L'Assurance responsabilité civile est à renouveler.
La Pharmacie de garde est indiquée sur la porte.
La Boulangerie livrera plus tôt pendant les fêtes.
Le Traiteur confirme le menu de Noël.
L'Ambulance arrive dans vingt minutes.
La Caisse de retraite a envoyé un formulaire.
Le Tribunal a rendu sa décision sur la mesure de protection.
- groupe électrogène : contrôle mensuel
- cabinet médical : prise de rendez-vous
- mutuelle : copie de la carte
- laboratoire : bons à préparer
- association : adhésion à renouveler
Merci de votre Compréhension.
L'Entretien Professionnel aura lieu en mars.
Le Prestataire doit rappeler avant midi.
La Mairie a confirmé le prêt de la salle.
L'Hôpital de Jour propose un bilan.
La Clinique n'a pas transmis le courrier de sortie.
Le Fournisseur annonce une hausse des prix.
La Société de chauffage dont il parle reste inconnue.
Le Livreur attend une signature.
"""

FAMILLES = (
    ("organisation", ORGANISATIONS),
    ("temoin_organisation", TEMOINS),
)

# Effectif minimal exigé par famille.
MINIMUM = {"organisation": 250, "temoin_organisation": 350}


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
        if "{" in p["text"] or "}" in p["text"]:
            raise SystemExit(f"accolade orpheline : {p['text']}")
        if p["text"] in textes:
            raise SystemExit(f"doublon : {p['text']}")
        textes.add(p["text"])
    with open(args.out, "w", encoding="utf-8", newline="\n") as f:
        for p in lignes:
            f.write(json.dumps(p, ensure_ascii=False) + "\n")
    formes = collections.Counter((p["famille"], p["forme"]) for p in lignes)
    for (famille, forme), n in formes.items():
        print(f"{famille} / {forme} : {n}")
    effectifs = collections.Counter(p["famille"] for p in lignes)
    print(dict(effectifs))
    if any(effectifs[fam] < n for fam, n in MINIMUM.items()):
        raise SystemExit("effectifs inférieurs au minimum")


if __name__ == "__main__":
    main()
