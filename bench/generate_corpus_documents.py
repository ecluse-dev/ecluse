#!/usr/bin/env python3
"""Documents de travail entiers : ce qu'Écluse masque à tort (P2-995).

75 documents d'une demi-page, quinze par genre, écrits par un agent neuf qui
n'avait ouvert aucun fichier du dépôt. Tout est inventé ; chaque nom de personne
est entre doubles accolades, la civilité dehors. Aucun tirage, donc aucune
graine. Les huit émojis d'origine sont remplacés par « □ » : les positions du
moteur (UTF-16) et de Python coïncident ainsi.

Régler un détecteur sur ces documents leur fait perdre leur valeur de mesure à
l'aveugle : le dire si c'est fait.

Depuis la racine du dépôt, après `melos bootstrap` :

    python3 bench/generate_corpus_documents.py --mesure
    python3 bench/generate_corpus_documents.py --mesure --cas /tmp/cas.jsonl

`--mesure` n'imprime que des comptes. `--cas` écrit en plus les mots ordinaires
masqués et les mots de noms laissés en clair (textes synthétiques).
"""

import argparse
import json
import os
import subprocess
import sys
import tempfile

import generate_corpus_travail as travail

GENRES = ("transmission", "reunion", "courriel", "planning", "courrier")
# Clés de `bench/run_spans_reglages.dart` : texte seul, réglages de la démo.
REGLAGES = (("defaut", "texte seul"), ("demo", "réglages de la démo"))
# Types que le moteur masque exprès : ces documents, à la différence des
# phrases de P2-981, contiennent des coordonnées et des établissements inventés.
IDENTIFIANTS = frozenset(("telephone", "email", "adresse", "etablissement"))

CORPUS = r"""
=== transmission
TRANSMISSION NUIT → MATIN
Unité Les Glycines — nuit du 14 au 15/03, IDE : {{Sandrine}}

Chambre 12 — Mme {{Odette Vuillemin}} : levée à 2h15, déambule dans le couloir, cherche son mari. Réassurance, tisane, recouchée vers 3h. Pas de chute. Protection changée 2 fois.
Chambre 14 — M. {{BENALI}} : toux grasse depuis 23h, T° 38,1 à 4h. Paracétamol 1 g donné à 4h10. À recontrôler à 8h, prévenir le Dr {{Fontaine}} si > 38,5. Sat 93 % en AA.
Chambre 15 — {{Germaine}} : nuit calme, a dormi d'un trait.
Chambre 18 — M. {{Kowalczyk}} : refus des bas de contention au coucher, agacement verbal. {{Fatou}} a réessayé à 21h30, accepté côté gauche seulement.
Chambre 21 — Mme {{Nguyen Thi Lan}} : douleur hanche cotée 5/10, repositionnement + patch vérifié (posé le 13). Sa fille {{Mai}} a appelé à 20h45, souhaite être rappelée aujourd'hui.

Divers :
- stock de compresses bas, commande à faire
- la sonnette de la 17 reste bloquée, ticket GMAO ouvert
- {{Jérôme}} (ASH) absent ce matin, remplacé par {{Aïcha}}

Bonne journée,
{{Sandrine}}
=== transmission
Relève 13h30 – SSR 2e étage

{{LEFEBVRE}} {{Raymond}} (ch. 204) : J+9 PTH droite. Marche 30 m avec déambulateur ce matin avec {{Thibault}} (kiné). Pansement propre, ablation agrafes prévue vendredi. Lovenox fait à 8h.
{{DIALLO}} {{Mariama}} (ch. 206) : glycémie 2,45 g/L à 11h45, protocole appliqué (6 UI rapide). Recontrôle 14h SVP !! Elle avoue avoir mangé les biscuits apportés par son neveu {{Ousmane}}.
{{PERRIN}} (ch. 207) : sortie prévue lundi, HAD à confirmer. L'assistante sociale, Mme {{Courtot}}, passe à 15h.
{{Da Silva}} {{Joaquim}} (ch. 210) : pas de selles depuis J4, Macrogol 2 sachets. Abdomen souple.
{{HAMMOUDI}} (ch. 211) : angoisses ++, pleure. Entretien avec la psychologue {{Léa Marchand}} demandé.

Admissions : une entrée à 16h, Mme {{Schmitt}}, venant des urgences de Vesoul. Chambre 209 prête, matelas à air à installer.

Pense-bête : chariot d'urgence à vérifier (c'est mon tour, pas fait), signer le cahier des stupéfiants.

{{Céline R.}}
=== transmission
Transmissions éducatives — Foyer « La Passerelle » — mardi soir

{{Kévin}} : rentré de l'ESAT à 17h05, très content, il a été félicité par son moniteur M. {{Girardot}}. A préparé la salade avec {{Inès}}.
{{Sofiane}} : contrarié après l'appel de sa mère (visite du week-end annulée). S'est isolé 40 min, puis a accepté de venir discuter. À surveiller, proposer un autre créneau. J'ai noté le numéro de la maman dans le classeur (06 00 00 00 12).
{{Marie-Pierre}} : rdv dentiste jeudi 9h15 à Lure, prévoir accompagnement. Carte vitale dans sa pochette.
{{Dylan}} : n'a pas voulu prendre sa douche. Négocié pour demain matin.
{{Yasmine}} : a fini son puzzle 1000 pièces, grande fierté ! Photo envoyée à sa tutrice, Mme {{Roussel}}.

Véhicule : le Trafic a un voyant moteur, ne pas l'utiliser avant passage au garage (vu avec {{Patrick}}).
Argent de poche : {{Kévin}} 10 €, {{Sofiane}} 10 €, noté sur la feuille.

Nuit assurée par {{Bruno}}.
Signé : {{Amandine}} (ME)
=== transmission
TRANS AS — matin du 02/11

Mme {{Jeanne PETITJEAN}} : toilette complète au lit, rougeur sacrum (stade 1), effleurage + changement de position /3h. Prévenir {{Nadège}} IDE -> fait.
M. {{Roger}} : a mangé seul son petit déj □ verre d'eau x2.
Mme {{Zohra Belkacem}} : refus toilette, repasser après 10h30. Sa fille préfère que ce soit une femme.
M. {{Tissot}} : appareil auditif gauche introuvable !! Cherché dans linge, table de nuit... voir lingerie (demander à {{Brigitte}}).
Mme {{Huguette}} : dit avoir mal aux dents, joue un peu gonflée. À signaler au médecin co.
M. {{Fernandez}} : chute sans gravité à 6h50 en allant aux WC, retrouvé assis. Constantes OK (13/7, pouls 78). Fiche événement indésirable remplie sur NetSoins. Famille à prévenir → {{Nadège}}.

Animation loto 15h salle Pergaud, penser à descendre {{Huguette}} et {{Roger}} (fauteuils).

PS : le Dr {{Lacombe}} passe en visite à 11h, sortir les dossiers des trois résidents à revoir. La douche du couloir B coule toujours froid, redire à {{Serge}} du technique.

{{Mélissa}} AS, avec {{Kouadio}} en doublure
=== transmission
Passage de consignes – astreinte cadre
Du vendredi 17h au lundi 8h

De : {{Hélène Vauthier}}, cadre de santé
À : {{Franck Amiot}}

Points à surveiller :
1. Effectif nuit samedi : {{Coralie}} en arrêt, j'ai sollicité {{D. Mbarga}} qui confirme. Si désistement, appeler l'intérim (numéro dans le classeur rouge).
2. Unité B : patient M. {{Grosjean}} en chambre d'apaisement depuis jeudi, réévaluation médicale par le Dr {{Haddad}} samedi matin (traçabilité Cariatides à vérifier toutes les heures).
3. Mme {{Lambert}} (unité A) : permission de sortie accordée dimanche 10h-18h, son frère {{Yann Lambert}} vient la chercher. Traitement préparé par la pharmacie.
4. Fuite au plafond du bureau infirmier, service technique prévenu ({{Michel}}), seau en place.
5. Plainte orale de la famille {{Rossi}} concernant la perte d'un gilet : rappel lundi, ne rien promettre.

Si urgence absolue je reste joignable, mais uniquement si nécessaire.

6. Admission possible dimanche soir depuis les urgences : chambre 6 disponible, dossier à monter avec {{Coralie}} ou, à défaut, l'IDE présente.

Bon week-end,
{{HV}}
=== transmission
CAHIER DE LIAISON — Accueil de jour « Les Saisons »

Jeudi 7 mai

Présents : 11 / 12 ({{Paulette}} absente, grippe d'après son fils).

M. {{Armand Cuenot}} : très participatif à l'atelier mémoire, a récité une fable entière. Fatigue après le repas, sieste 45 min.
Mme {{Sow}} : n'a presque rien bu. Insister au goûter, noter les quantités. Son aidant (mari) dit qu'elle dort mal depuis une semaine.
{{Lucien}} : agitation vers 15h, voulait « rentrer à la ferme ». Balade au jardin avec {{Océane}}, efficace.
Mme {{Marguerite}} : a apporté des photos de son mariage, à exploiter en atelier récit de vie (idée de {{Stéphane}}).
M. {{Özdemir}} : premier jour d'essai. Parle surtout turc quand il est fatigué ; sa petite-fille {{Elif}} nous a laissé une liste de mots utiles, affichée près de la porte. Bon contact.

Transport retour : le minibus part à 16h30, ordre : {{Lucien}}, {{Armand}}, Mme {{Sow}}.

Rappel : commander les serviettes en papier.

{{Océane}} & {{Stéphane}}
=== transmission
Objet : relève IDEL — tournée secteur Ornans (semaine 23)

Coucou {{Virginie}},

Voici la tournée avant mes congés.

07h00 Premier arrêt : M. {{Faivre}}, insuline + dextro, clé sous le pot de géranium.
07h25 Mme {{Jacquot}} : ulcère jambe G, méchage hydrofibre 1 jour sur 2, photo à envoyer au Dr {{Simon}} vendredi. Attention au chien.
08h00 M. et Mme {{Barbier}} : piluliers semaine, Monsieur triche sur ses diurétiques, compter.
08h45 {{Ahmed Ziani}} : injection anticoagulant jusqu'au 12 inclus, ensuite bilan.
09h15 Mme {{PARRENIN}} : toilette + bas. Sa voisine {{Josiane}} a les clés.
10h00 pause, ou pas...
17h30 retour chez {{Faivre}}.

Le carnet de chèques vacances n'a rien à faire là-dedans mais {{Sylvain}} te le rendra lundi.

Ordonnance {{Jacquot}} à renouveler avant le 18.

Dernière chose : la famille de Mme {{Parrenin}} souhaite qu'on passe plus tard le dimanche, à voir avec {{Josiane}} avant de promettre quoi que ce soit. Le logiciel de tournée a doublé le passage de 8h45, ne tiens pas compte de la seconde ligne. Mon téléphone pro reste chez {{Virginie}}... enfin chez toi, donc charge-le.

Bises et courage,
{{Amélie}}
=== transmission
UHCD – transmission médicale 18h

Box 1 : {{T. Morel}}, 24 ans, entorse cheville, radio OK, sortie avec attelle, ordonnance faite.
Box 2 : Mme {{Guyot}}, 87 ans, chute à domicile, bilan en cours. TDM cérébral demandé (sous AOD). Fils {{Christophe}} en salle d'attente, lui donner des nouvelles dès résultats.
Box 3 : M. {{Traoré}}, douleur thoracique, 1re tropo négative, contrôle à 19h30. ECG relu par le Dr {{Weber}} : pas de sus-décalage.
Box 4 : patiente arrivée sans papiers d'identité, dit s'appeler {{Sabrina}}. Alcoolisée. Surveillance neuro /h.
Box 6 : {{Vasseur}} {{Gérard}}, BPCO exacerbée, sous O2 2 L, aérosols, gazo à refaire dans 1h. Attend un lit en pneumo (le Dr {{Lemoine}} est d'accord sur le principe).

Lits : 0 en médecine, 2 en chir.
Informatique : DxCare a planté entre 15h et 15h40, vérifier les prescriptions saisies sur papier.

Interne de garde : {{Pierre-Louis}}. Senior : Dr {{Weber}}.
=== transmission
Note pour l'équipe de jour — MAS L'Orée

Nuit de samedi à dimanche

• {{Quentin}} : une crise tonico-clonique à 03h12, durée 1 min 50. Pas de morsure, pas de blessure. PLS, surveillance, pas de Buccolam nécessaire (< 5 min). Rendormi à 3h30. Inscrit au tableau des crises.
• {{Lison}} : sonde de gastrostomie, régurgitation à 1h, poche arrêtée 30 min puis reprise débit 60 ml/h.
• {{Abdel}} : réveillé 5h, a mis ses chaussures, resté au salon avec moi, tranquille.
• {{Solène}} : érythème sous l'attelle droite, laissée à l'air. Voir avec l'ergo, Mme {{Chevalier}}.

Le lève-personne n°2 n'a plus de batterie, je l'ai mis en charge dans le local près de la salle Kiné.

Les parents de {{Quentin}} (M. et Mme {{Delacroix}}) viennent à 14h : {{Rémi}}, c'est toi qui les reçois, parle de la crise avec tact, Mme {{Delacroix}} s'inquiète beaucoup.

Merci et à ce soir,
{{Nathalie}} (veilleuse)
=== transmission
Feuille de transmission ciblée — Médecine polyvalente

Cible : DOULEUR
Patient : Mme {{Colette Arnoux}}
D : EVA 7/10 au mouvement, grimaces à la mobilisation.
A : Oxynorm 5 mg à 10h05, installation coussins.
R : EVA 3/10 à 11h, accepte le fauteuil.

Cible : ALIMENTATION
Patient : M. {{Lucas Bertin}}
D : mange 1/4 des plateaux depuis 3 j, pèse 58 kg (-3).
A : fiche diététicienne (Mme {{Zerbib}}), CNO x2, surveillance ingesta.
R : en cours.

Cible : SORTIE
Patient : Mme {{Arnoux}}
D : inquiète, vit seule au 2e sans ascenseur.
A : contact avec sa sœur {{Monique}} et demande APA via l'assistante sociale.
R : réunion prévue mercredi 11h, salle de staff.

Cible : COMPORTEMENT
Patient : {{Ibrahim K.}}
D : retire sa perfusion à 2 reprises.
A : explications avec l'aide de son épouse, pansement renforcé, Dr {{Aubry}} informé, passage en per os.

IDE : {{Gwenaëlle Le Goff}} 14h-21h
=== transmission
Transmission crèche « Les Petits Galets » — section des moyens

{{Noé}} : biberon 180 ml à 9h, sieste 12h15-14h. Nez qui coule, pas de fièvre.
{{Jade}} : a mordu {{Malo}} pendant le jeu libre (petite marque sur l'avant-bras). Glace, câlin aux deux. À dire aux parents avec précaution, sans nommer l'autre enfant.
{{Aaron}} : allergie arachide — RAPPEL, le gâteau d'anniversaire de vendredi doit être vérifié.
{{Lina-Rose}} : adaptation jour 3, pleurs au départ de papa (M. {{Vidal}}), calmée en 10 min avec son doudou lapin.
{{Malo}} : érythème fessier, crème appliquée 2 fois (ordonnance au dossier).
{{Sacha}} : sera récupéré par sa grand-mère, Mme {{Perrot}}, pièce d'identité à demander.

Matériel : plus de sérum physiologique, {{Karine}} en rapporte demain. La barrière du dortoir grince toujours.

Rappel pour toute l'équipe : la réunion de section est avancée à 18h15 mardi, salle des grands. {{Fanny}} apporte le projet « jardinage ».

Fermeture assurée par {{Julie}} et {{Fanny}}.
=== transmission
Passation de poste — Sécurité / accueil de nuit, centre d'hébergement de la gare

22h → 6h, agent : {{Moussa}}

23h10 : arrivée de M. {{Petrov}} orienté par le 115, lit 7, kit hygiène remis.
00h30 : altercation verbale entre {{Jimmy}} et un autre hébergé au sujet du chargeur de téléphone. Séparés, calme revenu. {{Jimmy}} veut voir la référente Mme {{Ollivier}} demain.
01h45 : Mme {{Haïdara}} et ses deux enfants, réveil du petit {{Issa}} (fièvre ?). Thermomètre : 37,8. Elle préfère attendre le matin ; PMI à contacter à l'ouverture.
03h00 : ronde RAS.
05h20 : M. {{Petrov}} est parti sans prévenir, sac laissé sur place — le garder 48h, étiqueté.

Chaudière : bruit anormal, prévenir {{Daniel}} (maintenance).
Stock lait infantile : 1 boîte.

Consigne : la porte côté parking ne ferme plus à clé, la bloquer avec la barre et le signaler à {{Daniel}}. Deux couvertures parties à la laverie, retour prévu mercredi. Registre signé. Rien d'autre à signaler, café disponible, filtres presque finis.

{{Moussa C.}}
=== transmission
RELÈVE PSY — unité d'admission — après-midi

M. {{JEANNEROT}} : entrée hier en SDRE. Calme, méfiant. A pris son traitement devant l'infirmier. Entretien avec le Dr {{Benhamou}} à 14h. Certificat des 72h à prévoir.
Mme {{Claire Monnin}} : demande à sortir, explications sur le cadre SDT données. Son compagnon {{Fabrice}} a appelé 3 fois ; elle ne souhaite pas qu'on lui donne d'informations — RESPECTER.
{{Théo}} (M. {{Roy}}) : fumoir ++, a partagé son briquet, à récupérer. Humeur en amélioration, participe à l'atelier terre avec {{Sylvie}} (ergo).
M. {{Ait Ahmed}} : injection retard faite à 11h (deltoïde D), surveillance.
Mme {{Vernier}} : sortie mardi, CMP de Pontarlier prévenu, RDV avec M. {{Lacroix}}, infirmier, jeudi 10h.

Inventaire du coffre : fait avec {{Romain}}.
PTI : 2 appareils HS, signalés.

Pour l'équipe de nuit : surveiller le sommeil de M. {{Jeannerot}}, proposer le traitement si besoin selon prescription. La porte du patio reste fermée après 20h. Le linge personnel de Mme {{Monnin}}, apporté dans un sac, est à inventorier avec elle demain.

{{Laure}}
=== transmission
SESSAD — message de fin de journée sur le cahier d'équipe

Pour {{Camille}} (orthophoniste) : la maman d'{{Ethan}} décale la séance de lundi à mercredi 16h15, salle Arc-en-ciel.
Pour {{Jonathan}} : l'école de {{Maëlys}} demande une équipe de suivi avant les vacances, la directrice Mme {{Pourchet}} propose le 14 ou le 16. Réponds-lui directement.
Pour tous :
- {{Nolan}} a fait une grosse colère dans la voiture, ceinture détachée. Désormais : siège arrière + deux pro si possible.
- Dossier MDPH de {{Aya}} : il manque le certificat médical < 1 an, le père (M. {{Cherif}}) doit l'apporter.
- Le Dr {{Masson}} sera absent le 20, réunion clinique maintenue avec {{Pauline}}.

Clés du Kangoo dans le tiroir du secrétariat. Plein à faire.

Bonne soirée

Rappel : les notes de frais du mois sont à rendre à {{Sophie}} avant vendredi midi, avec les tickets agrafés. La salle Arc-en-ciel sera occupée jeudi matin par le bilan de {{Lilian}}, prévoir la petite salle pour les autres séances. Merci de rapporter la mallette de tests WISC.
{{Sébastien}}
=== transmission
Transmissions kiné → équipe soignante, semaine du 9 juin

M. {{Henri Poulain}} : reprise d'appui complet autorisée depuis lundi (avis Dr {{Nicolet}}). Transferts avec une personne, plus besoin du verticalisateur. Chaussures fermées obligatoires.
Mme {{Rahmani}} : épaule hémiplégique douloureuse — NE PAS tirer sur le bras G lors des transferts, écharpe au fauteuil.
M. {{André}} : marche accompagnée 2x/jour jusqu'à la salle à manger, rollator à sa hauteur (étiqueté).
Mme {{Bouveret}} : encombrement, séance de désencombrement chaque matin ; aspiration si besoin. Position 30°.
M. {{Wang}} : attelle releveur, mise en place expliquée à {{Priscillia}} et {{Damien}}. Photo collée dans l'armoire.
Mme {{Odile Jeunet}} : refus de séance, dit « à quoi bon ». À évoquer en synthèse, peut-être passage de la psychologue.

Je suis en formation jeudi et vendredi, {{Florian}} me remplace le jeudi.

Matériel : un fauteuil confort est arrivé pour Mme {{Jeunet}}, merci de ne pas l'emprunter. Le guidon de transfert du 2e est chez le réparateur jusqu'au 20.

{{Margaux Tournier}}, MKDE
=== reunion
COMPTE RENDU — Réunion d'équipe EHPAD Les Mirabelles
Date : 12 janvier, 14h-15h30, salle Courbet
Présents : {{Isabelle Garnier}} (IDEC), Dr {{Paul Ménétrier}}, {{Laetitia}}, {{Samia}}, {{Josselin}}, Mme {{Brun}} (psychologue)
Excusés : M. {{Roland Faure}} (directeur)

1. Chutes du trimestre
17 chutes contre 11 au trimestre précédent. Trois résidents concentrent la moitié : Mme {{Voisin}}, M. {{Adamczyk}}, Mme {{Ledoux}}.
→ Bilan podologique pour M. {{Adamczyk}}.
→ Capteur de lever à tester chez Mme {{Voisin}} (accord de sa nièce à recueillir par {{Samia}}).

2. Circuit du linge
Plaintes répétées de la famille de Mme {{Ledoux}}. Proposition de {{Josselin}} : étiquetage systématique à l'entrée.

3. Canicule
Plan bleu à relire avant mai. {{Laetitia}} référente.

4. Questions diverses
- planning des congés d'été à rendre avant le 28/02
- la machine à café du personnel : {{Isabelle}} voit avec la direction

Actions : {{IG}} envoie ce CR à M. {{Faure}} ; {{PM}} révise les prescriptions de psychotropes des trois résidents d'ici 15 jours.

Prochaine réunion : 9 février.
Secrétaire de séance : {{Laetitia Morin}}
=== reunion
Réunion bureau — Association Vivre Ensemble au Pays Vert
Mercredi soir, chez {{Françoise}}

Là : {{Françoise}} (présidente), {{Jean-Claude}} (trésorier), {{Amina}}, {{Loïc}}. {{Bernard}} en visio (son internet coupait).

Vide-grenier du 8 juin
- 42 exposants inscrits, on vise 60
- {{Loïc}} s'occupe de l'arrêté auprès de la mairie, contact : M. {{Besançon}}
- buvette : {{Amina}} + les jeunes du club ado. Pas d'alcool fort.
- sonorisation prêtée par le comité des fêtes (voir {{Gégé}})

Finances
Solde 3 214 €. Subvention départementale pas encore versée, {{Jean-Claude}} relance.

Adhérent difficile
M. {{Humbert}} a encore envoyé un long mail sur la gestion de la salle. {{Françoise}} répondra, courte réponse, sans polémique. {{Bernard}} propose de le rencontrer plutôt.

AG
Date fixée au 22 mars, 18h30, salle polyvalente de Saône. Renouvellement de 3 sièges, {{Amina}} se représente, {{Loïc}} hésite.

Fin 21h50 après la galette de {{Françoise}} (excellente).

Questions diverses : la photocopieuse de la mairie peut servir pour les affiches, demander à {{Nicole}} à l'accueil. {{Loïc}} propose une page sur les réseaux, personne ne veut la tenir.
=== reunion
CR SYNTHÈSE PLURIDISCIPLINAIRE
Personne accompagnée : {{Mathis ROBERT}}, 19 ans — IME Les Coteaux
Date : 03/04 — Animation : {{Delphine Caron}}, cheffe de service

Participants : {{Mathis}} (en 2e partie), sa mère Mme {{Robert}}, son éducateur référent {{Yohan}}, l'enseignante Mme {{Briot}}, la psychomotricienne {{Elsa}}, Dr {{Kamara}}.

Points de situation
Autonomie : {{Mathis}} prend le bus seul sur la ligne 3 depuis février. Grande avancée selon {{Yohan}}.
Santé : épilepsie stabilisée. Le Dr {{Kamara}} maintient le traitement.
Scolaire : lecture fonctionnelle en progrès ; difficulté sur la monnaie.
Famille : Mme {{Robert}} exprime son inquiétude pour l'après-IME. Le père, M. {{Serge Robert}}, n'est pas présent et communique peu.

Projet
1. Stage en ESAT (espaces verts) — 2 semaines en juin — {{Yohan}}
2. Dossier MDPH orientation adulte — {{Delphine}} avec la famille
3. Atelier budget hebdomadaire — Mme {{Briot}}

Mot de {{Mathis}} : « je veux un appartement avec un chat ».

Prochaine synthèse dans 1 an, point intermédiaire en octobre.
=== reunion
Point projet — migration du logiciel de planification
Visio Teams, 10h00-10h45

Participants : {{Nicolas Perret}} (DSI), {{Aurélie}}, {{Karim Bouazza}}, Mme {{Lhomme}} (RH), prestataire : {{Steve}}

Avancement
- Reprise des données Octime : 80 %. Les compteurs d'heures de nuit ne concordent pas pour 14 agents. {{Steve}} livre un script correctif vendredi.
- Comptes utilisateurs : créés sauf pour les vacataires.
- Formation : 2 sessions, {{Aurélie}} anime la première (cadres), {{Karim}} la seconde.

Risques
La paie de février ne doit PAS dépendre du nouvel outil. Mme {{Lhomme}} insiste. Décision : double saisie jusqu'au 31/03.

Décisions
✔ bascule reportée du 1er au 15 mars
✔ pas d'application mobile en phase 1

À faire
{{Nicolas}} : avenant au contrat
{{Karim}} : liste des 14 agents à {{Steve}} (transfert sécurisé, pas par mail !)
{{Aurélie}} : support de formation

CR rédigé par {{AD}} — corrections sous 48h.

Point ouvert : l'interface avec le logiciel de paie n'a pas été testée. {{Aurélie}} propose un jeu d'essai entièrement fictif avant toute reprise réelle. Prochain point dans quinze jours, même lien.
=== reunion
Conseil de la Vie Sociale — séance du 17 septembre
Résidence autonomie Le Val Fleuri

Collège résidents : Mme {{Simone Lacaille}} (présidente), M. {{Gaston}}
Collège familles : M. {{Philippe Ortega}}
Personnel : {{Vanessa}}
Direction : Mme {{Chantal Duquet}}
Mairie : M. {{Bulle}}, adjoint

Mme {{Lacaille}} ouvre la séance à 15h.

Restauration : les résidents trouvent le potage du soir trop salé et les portions de légumes petites. Mme {{Duquet}} annonce une rencontre avec le prestataire. M. {{Gaston}} demande « une vraie cancoillotte de temps en temps ».

Travaux : l'ascenseur sera immobilisé 3 jours en novembre. M. {{Ortega}} s'inquiète pour sa mère, au 3e étage. Solution : portage des repas en chambre et présence renforcée.

Animations : sortie au marché de Noël de Montbéliard, {{Vanessa}} organise, 14 places.

Tarifs : hausse de 2,8 % au 1er janvier, contestée par M. {{Ortega}}, expliquée par la directrice.

Séance levée à 16h40.

Question diverse : le courrier des résidents arrive parfois avec deux jours de retard. {{Vanessa}} vérifiera le circuit avec l'accueil.
La présidente, {{S. Lacaille}}
=== reunion
STAFF MÉDICAL — Addictologie — lundi

Dr {{Rousseau}}, Dr {{Amrani}}, {{Justine}} (IDE), {{Marc}} (éduc), {{Solenn}} (interne)

Dossiers :

→ M. {{Verdot}} : 3e semaine de sevrage, craving important le soir. Proposition baclofène, à discuter avec lui. Permission ce week-end refusée pour l'instant.

→ Mme {{Estelle Grandjean}} : demande de sortie anticipée. {{Solenn}} a fait l'entretien ; ambivalence. Le Dr {{Amrani}} la revoit demain avec son mari.

→ {{Jordan}}, 22 ans : cannabis + jeux en ligne. Famille très présente (la mère appelle chaque jour). Limiter à un interlocuteur : {{Marc}}.

→ M. {{Pires}} : bilan hépatique amélioré, GGT divisées par deux, il est très motivé. Orientation CSAPA de Belfort, contact Mme {{Ruiz}}.

Organisation : le groupe de parole du jeudi passe en salle 3. {{Justine}} en congés à partir du 20, relais par {{Aline}}.

Fin 12h15. Prochain staff : lundi 8h45.

Rappel traçabilité : les scores de sevrage doivent être saisis à chaque prise de poste, plusieurs trous constatés ce week-end. {{Aline}} fera un rappel aux remplaçants.
=== reunion
Réunion de chantier n°7 — rénovation de la salle de bains adaptée, FAM Les Charmilles

Maîtrise d'ouvrage : M. {{Yves Cordier}}
Architecte : Mme {{Fabienne Stoltz}}
Plomberie : M. {{Gauthier}}
Cheffe de service : {{Rachida}}

Constats :
1) Receveur de douche posé avec une pente insuffisante : eau stagnante côté mur. M. {{Gauthier}} reprend avant le 21.
2) La barre d'appui est à 90 cm au lieu de 75. À refaire. {{Rachida}} a fait l'essai avec M. {{Lopez}}, résident en fauteuil : impossible.
3) Carrelage antidérapant livré, teinte conforme.
4) Lève-personne plafonnier : renfort validé par le bureau d'études.

Planning : réception reportée au 6 mai. Pénalités non appliquées à ce stade ({{Y. Cordier}}).

Nuisances : les travaux bruyants sont interdits entre 12h et 14h, rappel fait après la plainte d'{{Albert}}, chambre voisine.

Diffusion : présents + Mme {{Nadia Ferreira}}, directrice adjointe.

Prochaine réunion de chantier le mardi à 9h, sur place. Merci de prévoir des surchaussures.
=== reunion
Compte-rendu CSE extraordinaire — 5 février
(extrait, version soumise à approbation)

Ouverture par M. {{Delaunay}}, président. Quorum atteint : {{Sonia Mercier}}, {{Ludovic Henry}}, {{Fatima Zahra El Idrissi}}, {{Gilles Pons}}.

Ordre du jour unique : réorganisation des horaires de nuit.

La direction présente un passage de 10h à 12h. M. {{Delaunay}} avance une meilleure continuité des soins et moins de transmissions.

Mme {{Mercier}} fait part des résultats du questionnaire : 61 % d'opposition, 25 % favorables. Elle cite le témoignage anonyme d'une agente sur la fatigue au volant.

M. {{Henry}} demande l'avis du médecin du travail, le Dr {{Sauvage}}. La direction indique qu'il sera transmis.

{{Gilles Pons}} propose une expérimentation de 6 mois sur une seule unité, avec volontaires et droit de retour.

Vote sur le report de l'avis : pour 4, contre 0.

L'avis sera rendu le 12 mars après réception des documents.

Questions de procédure : la direction communiquera le bilan de l'absentéisme de nuit sur deux ans ainsi que les plannings types envisagés. M. {{Pons}} demande que les vacataires soient aussi consultés.

La secrétaire, {{Fatima Zahra EL IDRISSI}}
=== reunion
Réunion parents-pros — halte-garderie La Marelle
(notes prises à la volée, désolée pour le style)

20 parents environ. {{Sophie}} (directrice), {{Mélanie}}, {{Hugo}} (stagiaire EJE)

- écrans : débat animé. Papa de {{Léonie}} (M. {{Cassard}}) dit qu'à la maison c'est impossible de tenir. Mme {{Ndiaye}} propose un défi « semaine sans ».
- repas bio : surcoût ~0,40 € par repas. Majorité favorable. La maman de {{Gabin}} demande des menus végétariens 1x/semaine.
- sorties à la ferme : il faut 1 adulte pour 2 enfants → appel aux volontaires. Inscrits : Mme {{Ndiaye}}, {{Julien}} (papa de {{Zoé}}), la grand-mère de {{Tiago}}.
- morsures : {{Sophie}} explique que c'est fréquent à cet âge, on ne donne pas les noms.

{{Hugo}} finit son stage fin mars, pot prévu.

Prochaine rencontre en juin, peut-être en extérieur.

Question en suspens : le stationnement des poussettes dans l'entrée. Le papa de {{Léonie}} suggère un abri dehors, {{Sophie}} se renseigne auprès de la commune, sans garantie de budget avant l'an prochain.

{{Mélanie}}
=== reunion
RETOUR D'EXPÉRIENCE (REX) — erreur médicamenteuse sans conséquence
Méthode ALARM, réunion non punitive
Animatrice : {{Corinne Bailly}}, qualiticienne
Participants : Dr {{Huguenin}}, {{Priya}} (IDE concernée), {{Sandra}} (cadre), {{Olivier}} (pharmacien)

Faits
Le 22 à 8h, le traitement de M. {{Joly Michel}} a été préparé pour M. {{Joly Marcel}}. Erreur détectée avant administration par {{Priya}} au moment de vérifier le bracelet.

Facteurs identifiés
- homonymie non signalée sur les piluliers
- interruption pendant la préparation (2 appels téléphoniques)
- effectif réduit ce matin-là

Actions
1. Étiquette « HOMONYME » orange : {{Sandra}}, immédiat
2. Gilet « ne pas déranger » pendant la préparation : essai 1 mois
3. Identification à 2 critères (nom + date de naissance) : rappel en réunion de service, {{Olivier}}
4. Déclaration dans l'outil qualité : faite par {{Priya}}, merci à elle.

Le Dr {{Huguenin}} informera les deux patients avec transparence.

Point positif relevé : la vérification au lit a fonctionné, c'est la dernière barrière et elle a tenu. Suivi des actions à la réunion qualité du mois prochain.
=== reunion
Atelier équipe commerciale — bilan T3
Salle Vauban, café à 9h

Présents : {{Mathilde Renard}}, {{Arnaud}}, {{Chloé}}, {{Mehdi Saïdi}}, {{Kurt Zimmermann}}

CHIFFRES
CA : +6 % vs T3 N-1, sous l'objectif (+10 %). La gamme cuisine collective tire, le mobilier de chambre recule.

COMPTES CLÉS
- Groupement d'achat du Doubs : appel d'offres à rendre le 30/10. {{Mehdi}} pilote.
- Client hospitalier de Dole : litige sur 12 chariots, {{Kurt}} négocie un avoir, interlocutrice Mme {{Pagnot}}.
- Prospect maison de santé : {{Chloé}} a vu le Dr {{Lefranc}}, rappel prévu.

CRM
{{Mathilde}} rappelle : un rendez-vous non saisi dans Salesforce = un rendez-vous qui n'existe pas. Grognements d'{{Arnaud}}.

SALON de Lyon
Stand 3x3, {{Arnaud}} et {{Chloé}}, hôtel à réserver avant vendredi.

Next step : revue individuelle avec {{Mathilde}}, semaine 43.

DIVERS
La remise de fin d'année aux clients fidèles reste plafonnée à 5 %. {{Chloé}} demande un second véhicule pour le secteur sud, {{Mathilde}} chiffre la location. Congés de Noël à poser avant le 15 novembre.
=== reunion
Commission menus — foyer de vie Le Hameau — 6 juin

{{Gérald}} (cuisinier), {{Anne-Sophie}} (diététicienne, Mme {{Weiss}}), {{Lucie}} (AMP), et trois résidents : {{Fred}}, {{Nadine}}, {{Toufik}}.

Ce que les résidents ont dit :
{{Fred}} → « les épinards, encore ? » Veut des frites plus souvent.
{{Nadine}} → aimerait préparer le dessert le dimanche, avec {{Lucie}}.
{{Toufik}} → pendant le ramadan l'an passé, il a apprécié le plateau gardé pour le soir. À prévoir à nouveau.

Points diététiques ({{Anne-Sophie}}) :
- textures mixées pour Mme {{Perrier}} et {{Christian}} : revoir la présentation (moules en silicone)
- 2 résidents diabétiques : desserts sans sucre ajouté mais identiques en apparence
- fruits frais proposés au goûter

{{Gérald}} : four mixte en panne depuis 10 jours, devis envoyé à M. {{Lanoix}} (économe), toujours pas de réponse.

Menu de la fête d'été choisi à main levée : grillades, taboulé, glaces.

Prochaine commission en septembre. {{Fred}} a demandé à être celui qui affiche les menus de la semaine : accordé, avec {{Lucie}} le lundi matin.
=== reunion
Revue de direction qualité — 1er semestre

Participants : {{Véronique Salomon}} (DG), {{Thierry}}, Mme {{Okafor}}, Dr {{Blondeau}}, {{Cédric Vuillet}} (responsable qualité)

1. Évaluation externe
Prévue en octobre. {{Cédric}} présente le référentiel : 3 chapitres, critères impératifs sur les droits de la personne. Auto-évaluation à 68 %.

2. Événements indésirables
112 fiches, +20 % : interprété comme une meilleure culture de déclaration (Mme {{Okafor}}) ; le Dr {{Blondeau}} nuance, les chutes augmentent réellement.

3. RGPD
Registre des traitements incomplet. Usage d'outils d'IA grand public constaté dans deux services. {{Véronique Salomon}} demande une charte pour septembre et désigne {{Thierry}} comme pilote avec la DPO externe, Mme {{Hervé}}.

4. Budget
Gel des recrutements non soignants.

Décisions
- COPIL évaluation tous les 15 jours
- charte IA : projet à {{V. Salomon}} le 01/09
- formation bientraitance : 40 agents

5. Questions diverses : le DUERP doit être actualisé avant décembre, {{Thierry}} relance les chefs de service.

{{C. Vuillet}}
=== reunion
Débriefing après incident — vendredi 19h
Centre social des Trois Rivières, accueil jeunes

Présents : {{Samuel}}, {{Nora}}, {{Kévin B.}}, la coordinatrice Mme {{Gaudin}}

Ce qui s'est passé : vers 17h, {{Enzo}} (15 ans) et {{Rayan}} se sont battus près du baby-foot. {{Nora}} s'est interposée et a reçu un coup à l'épaule. {{Samuel}} a éloigné {{Rayan}}. Pas de blessure chez les jeunes hormis une lèvre fendue pour {{Enzo}}.

Ressenti : {{Nora}} dit que ça va mais qu'elle a eu peur. La coordinatrice propose la cellule d'écoute et rappelle la déclaration d'accident du travail sous 48h.

Familles : Mme {{Gaudin}} appelle la mère d'{{Enzo}} ce soir et le père de {{Rayan}}, M. {{Bensalem}}, demain.

Suite : exclusion temporaire d'une semaine pour les deux, avec entretien avant retour. Revoir l'aménagement de la salle (angle mort).

{{Kévin B.}} rédige la note pour la mairie.

À revoir en équipe lundi : la présence d'un seul adulte dans la salle entre 17h et 17h30, au moment de la relève. {{Samuel}} propose de décaler sa pause.
=== reunion
ASSEMBLÉE DES COPROPRIÉTAIRES — résidence 4 rue des Exemples
PV résumé

Président de séance : M. {{Raoul Magnin}}
Scrutatrice : Mme {{Yvette Cornu}}
Syndic : représenté par {{Maxime Delorme}}
Tantièmes présents ou représentés : 782/1000. Pouvoir de Mme {{Sanchez}} donné à M. {{Magnin}}.

Résolution 1 — comptes : adoptés.
Résolution 2 — ravalement : devis 48 300 €. M. {{Kowalski}} conteste le choix de l'entreprise et réclame un 3e devis. Rejeté. Adopté à la majorité.
Résolution 3 — interphone vidéo : rejeté.
Résolution 4 — local vélos : adopté, Mme {{Cornu}} propose de s'occuper des clés.

Divers : M. {{Magnin}} signale des encombrants dans la cave n°6. Nuisances sonores au 2e : le syndic enverra un rappel du règlement, sans viser nommément M. {{Perez}}, dixit M. {{Delorme}}.

Levée de séance : 20h55.
Signatures : {{R. Magnin}}, {{Y. Cornu}}, {{Maxime Delorme}}

Le syndic rappelle que les charges du trimestre sont à régler avant le 10 et que le contrat d'entretien de la toiture arrive à échéance en septembre.
=== courriel
De : {{Julien Mairot}}
À : {{Sylvie Baron}}
Cc : secrétariat
Objet : Entrée de Mme {{Thérèse Grillet}} — pièces manquantes

Bonjour {{Sylvie}},

L'admission est toujours prévue lundi 10h, mais il nous manque encore :
- la copie de la carte mutuelle
- le GIR actualisé
- l'ordonnance en cours
- la désignation de la personne de confiance

J'ai eu sa fille, Mme {{Aubert}}, au téléphone : elle apporte tout vendredi après-midi. Elle demande aussi si sa mère peut venir avec son fauteuil et son chat. Pour le fauteuil, oui. Pour le chat... je te laisse annoncer la mauvaise nouvelle, ou alors on en parle à Mme {{Vautrin}} (directrice), qui a dit « au cas par cas » l'an dernier pour M. {{Bardet}}.

Chambre 8 repeinte, {{Toni}} remet le mobilier demain.

Merci,
{{Julien}}
--
{{Julien MAIROT}} — Infirmier coordinateur
Poste 214

PS : la référente du CCAS, Mme {{Lemaire}}, souhaite être prévenue dès que l'entrée est effective, pour suspendre le portage des repas à domicile.
=== courriel
Objet : Re: Re: échange de garde du 24

Salut {{Manu}},

Ok pour moi pour prendre ta nuit du 24 si tu prends mon 31 (journée 7h-19h). Mais il faut l'accord de {{Valérie}} avant, tu la connais, pas de papier = pas d'échange.

J'ai rempli le formulaire, il est dans sa bannette. Signe-le stp.

Autre chose : {{Peggy}} organise le repas de service le 17 janvier au restaurant à Baume. 28 € le menu. Tu viens ? Réponds-lui avant mercredi. {{Hervé}} apporte le crémant, évidemment.

Et pour la petite histoire, M. {{Saunier}} de la 112 t'a réclamé toute la soirée, « le grand avec la barbe qui sait faire le café ». Tu as un fan.

Et n'oublie pas : la formation incendie est le 14 à 14h, {{Valérie}} a dit que cette fois les absents seraient reconvoqués sur leur repos.

Bises
{{Ludivine}}

> Le 12/12, {{Emmanuel Rigaud}} a écrit :
> Quelqu'un pour le 24 ? Je peux rendre un jour férié. {{Manu}}
=== courriel
Objet : Demande de devis — 6 lits médicalisés Alzheimer

Madame {{Chopard}},

Suite à notre échange au salon, je vous confirme notre besoin : six lits à hauteur très basse (modèle Alzheimer), avec barrières amovibles et potence, pour notre unité protégée.

Merci d'indiquer :
1. prix unitaire HT et remise pour le lot
2. délai de livraison à Morteau
3. conditions de garantie et SAV (intervention sous 48h ?)
4. possibilité d'un lit en prêt pendant 2 semaines

Notre ergothérapeute, Mme {{Clémence Arbey}}, souhaite tester avant toute décision. La commande serait signée par notre directeur, M. {{Jean-Baptiste Morel}}, après passage en commission du 15.

Nous disposons actuellement de matelas à air de marque Winncare, qui devront rester compatibles avec les nouveaux cadres. Merci de le préciser dans votre offre.

Dans l'attente, je vous prie d'agréer, Madame, l'expression de mes salutations distinguées.

{{Sabine Courvoisier}}
Responsable des achats
Tél. 03 00 00 00 00
=== courriel
De : {{Hakim}}
Objet : panne NetSoins sur les tablettes (bâtiment B)

Bonjour à tous,

Depuis ce matin 6h les tablettes du bât. B ne se synchronisent plus. La borne Wi-Fi du 1er est en cause, le technicien passe entre 14h et 16h.

En attendant :
• saisie sur les postes fixes uniquement
• feuilles papier de secours dans la pochette verte de l'infirmerie
• ressaisir dans l'après-midi, avec l'heure RÉELLE du soin

Ne redémarrez pas la borne vous-mêmes (oui {{Gaëtan}}, c'est pour toi □).

Mme {{Pelletier}}, pouvez-vous prévenir l'équipe de nuit si ce n'est pas réparé à 20h ?

Ticket n°4471 ouvert, je vous tiens au courant.

Pour mémoire, le même incident avait eu lieu en juin : si cela recommence, je demanderai le remplacement de la borne au budget. Les traitements de midi se vérifient sur le classeur papier imprimé hier soir par {{Gaëtan}}.

{{Hakim Ouali}}
Référent informatique
=== courriel
Objet : inquiétude au sujet de mon père

Bonjour Madame,

Je me permets de vous écrire car je sors de la visite d'hier un peu secouée. Mon père, {{Marcel Pourcelot}}, avait la même chemise que dimanche, tachée, et il n'était pas rasé. Lui qui a toujours été coquet !

Je sais que l'équipe fait ce qu'elle peut. {{Cindy}}, l'aide-soignante, a été très gentille et m'a expliqué qu'il refuse souvent l'aide le matin. Mais pourrait-on essayer l'après-midi ? Ou que mon frère {{Didier}} l'aide le mercredi ?

J'aimerais aussi savoir ce que le Dr {{Ferry}} pense de sa perte de poids. Il flotte dans son pantalon.

Je suis disponible jeudi après 17h, ou par téléphone à la pause de midi.

Une dernière chose : ses lunettes ne sont plus dans sa table de nuit depuis deux visites. Ce sont des montures marron, dans un étui bleu à son nom. Sans elles, il ne lit plus son journal et s'ennuie beaucoup.

Merci de votre compréhension,
{{Christelle Pourcelot-Vacelet}}
=== courriel
De : Direction
À : tous les salariés
Objet : Vœux et informations pratiques

Chères toutes, chers tous,

L'année se termine. Elle a été exigeante : travaux, évaluation externe, deux épisodes de COVID, et pourtant vous avez tenu.

Quelques infos :
- la prime sera versée avec la paie de décembre
- le parking sud ferme du 6 au 10 janvier
- bienvenue à {{Océane Grosperrin}} (ergothérapeute) et à M. {{Abdoulaye Sarr}} (agent technique)
- bonne retraite à {{Martine}}, 31 ans de maison ! Pot le 19 à 16h en salle de réunion.

Merci en particulier à {{Josette}} et {{Alain}} qui ont assuré la décoration du hall avec les résidents.

Le self sera fermé le 24 au soir. Les demandes de congés du premier trimestre sont à déposer sur le portail avant le 8 janvier ; {{Amandine Roy}}, aux ressources humaines, répondra aux questions le mardi.

Je vous souhaite de belles fêtes, et du repos à ceux qui pourront en prendre.

Bien cordialement,
{{Frédérique LAMBOLEY}}
Directrice
=== courriel
Objet : convention de stage — {{Lilou Bressand}}

Bonjour M. {{Tournoux}},

Je suis la formatrice référente de {{Lilou}}, élève aide-soignante de 1re année à l'institut de Besançon. Son stage chez vous est prévu du 3 mars au 4 avril.

Vous trouverez ci-joint la convention en 3 exemplaires (à signer par vous, la stagiaire et notre directrice Mme {{Verpillot}}) ainsi que la grille d'évaluation.

Pourriez-vous m'indiquer le nom du tuteur ou de la tutrice ? L'an dernier, c'était Mme {{Sandoz}} qui avait encadré notre élève {{Bastien}}, à la satisfaction de tous.

Je propose une visite de mi-stage le 19 mars vers 14h.

{{Lilou}} est une élève sérieuse, un peu réservée au début. Elle doit valider pendant ce stage les compétences liées à la toilette et à l'aide aux repas. Elle viendra en bus depuis Saône, des horaires à partir de 7h30 seraient préférables.

Bien à vous,
{{Rosalie Ngo Bama}}
Formatrice IFAS
=== courriel
Objet : URGENT fuite chambre froide

{{Pascal}},

La chambre froide positive est à 11°C depuis 5h30. J'ai appelé le frigoriste (pas de réponse), puis le numéro d'astreinte. J'ai tout transféré ce que je pouvais dans celle du self. Les produits laitiers livrés hier : je jette ou pas ? Il me faut une décision avant 10h.

{{Jocelyne}} dit que ça a déjà fait le coup en août et que M. {{Dornier}} avait un contrat de maintenance avec une clause d'intervention en 4h. Tu peux le retrouver ?

Repas de midi maintenu, on passe en menu de secours (raviolis, compote). Prévenir les infirmeries pour les régimes : Mme {{Tanguy}} a la liste.

Je reste dans le bureau jusqu'à l'arrivée du technicien. Le relevé de températures de la nuit est imprimé et posé sur ton clavier, au cas où les services vétérinaires demandent des comptes. {{Aziz}} fait l'inventaire de ce qu'on a jeté, avec photos pour l'assurance.

{{Seb}}
(envoyé depuis mon téléphone)
=== courriel
De : {{Elodie Faivre-Pierret}}
À : Dr {{Belin}}
Objet : point sur {{Timéo}} avant votre consultation

Docteur,

Vous recevez {{Timéo Garcia}} mardi 14h. Quelques observations de la part de l'équipe :

Depuis le changement de dosage (début du mois) :
- somnolence en classe le matin, signalée par l'enseignant M. {{Roche}}
- appétit en hausse (+2 kg)
- nettement moins de crises clastiques : 1 en trois semaines contre 4 à 5 avant

Sommeil : endormissement vers 22h30, réveils rares d'après la veilleuse {{Mado}}.

La mère, Mme {{Garcia}}, demandera probablement l'arrêt du traitement ; elle a lu des choses sur internet et en a parlé avec {{Ophélie}}, l'infirmière.

Je ne pourrai pas être présente, {{Ophélie}} accompagnera avec le cahier de suivi.

Merci pour votre retour.

Enfin, l'équipe aimerait savoir si une prise plus tôt le soir est envisageable. {{Mado}} signale aussi deux maux de ventre la semaine dernière, sans fièvre.
{{E. Faivre-Pierret}}, cheffe de service
=== courriel
Objet : bénévoles pour la collecte des 25 et 26 novembre

Bonjour à toutes et tous,

La collecte approche ! Il reste des créneaux :
vendredi 16h-19h à l'hypermarché d'Audincourt (2 personnes)
samedi 9h-12h (3 personnes)
samedi 14h-18h : complet, merci {{Danielle}}, {{Robert}}, {{Kenza}} et les scouts

Camionnette : {{Gérard Mougin}} conduit, mais il a besoin d'un costaud pour décharger au local. {{Anthony}} ?

Rappel : on ne commente jamais ce que les gens donnent, on remercie. Et pas de dons d'argent en liquide sur place.

Si vous avez un empêchement, prévenez {{Monique Racine}} (pas moi, je serai à un enterrement vendredi).

Pour ceux qui viennent la première fois : gilet et badge à retirer au local, {{Kenza}} vous montrera. On se retrouve ensuite dimanche à 10h pour trier et peser, avec croissants. Les produits périmés sont mis de côté, jamais distribués. Merci d'avance, sans vous rien ne se fait.

Chaleureusement,
{{Bernadette}}
Antenne locale
=== courriel
Objet : Réclamation facture n° F-2024-0932

Madame, Monsieur,

J'ai reçu la facture d'hébergement de ma tante, Mme {{Lucienne Amiot}}, pour le mois d'octobre. Elle mentionne 31 jours en tarif plein alors que ma tante a été hospitalisée du 9 au 17.

D'après le contrat de séjour (article 7), le forfait hébergement est minoré au-delà de 72h d'absence. Merci de rectifier et de m'envoyer un avoir.

Je signale aussi que le courrier continue d'arriver à l'adresse de mon défunt oncle, {{André Amiot}} ; pourriez-vous mettre à jour le dossier ? Le représentant légal est désormais l'UDAF, suivi par M. {{Koffi}}.

Enfin, pourriez-vous me communiquer le relevé des prestations de coiffure et de pédicure facturées depuis juillet ? Le montant me paraît élevé au regard de ce que ma tante me raconte, même si sa mémoire est fragile. Je passerai à l'accueil le 15 et pourrai rencontrer la comptable, Mme {{Simonin}}, si elle est disponible.

Cordialement,
{{Sylvain Amiot}}
=== courriel
De : {{Nadia}}
Objet : compte Teams + badge pour le nouveau

Coucou,

{{Florentin}} commence lundi au service compta. Il lui faut :
- badge (accès bât. A + local archives)
- session Windows, boîte mail, Teams
- accès Sage en lecture pour commencer

{{Rémy}}, tu peux faire ça avant vendredi ? Le matériel de Mme {{Outhier}}, partie fin octobre, peut être réattribué, après effacement du disque svp.

{{Florentin}} {{Vieille}} (oui c'est son nom de famille, pas de blagues) sera tutoré par {{Agnès}} les deux premières semaines.

Côté matériel, prévoir un second écran et un casque pour les réunions. Le badge provisoire peut servir lundi matin si le définitif n'est pas prêt : demander à {{Sonia}} à l'accueil. N'oublie pas de l'ajouter au groupe « compta » et à l'imprimante du couloir, sinon il viendra imprimer chez moi. Je t'apporte des chouquettes en échange.

Merci merci,
{{Nadia B.}}
=== courriel
Objet : retour de formation gestes et postures

Bonsoir Mme {{Lacroix}},

Vous m'avez demandé un retour écrit sur la formation des 4 et 5.

Très concrète. La formatrice, {{Ingrid}}, a travaillé à partir de nos vraies situations : transfert lit-fauteuil avec une personne qui se raidit, relevé après chute, repas au lit. Les collègues de nuit auraient dû venir, c'est dommage, {{Yacine}} était le seul.

Trois choses à mettre en place selon moi :
1. racheter 4 draps de glisse (les nôtres sont introuvables)
2. réparer le guidon de transfert de l'unité Iris
3. désigner un référent : {{Angélique}} serait partante

J'ajoute que les fiches pratiques distribuées sont rangées dans le classeur de l'office. {{Yacine}} propose de montrer les gestes à l'équipe de nuit un soir de janvier, si vous pouvez lui accorder une heure.

Mon dos vous remercie.

{{Stéphanie Vivot}}
AS, unité Iris
=== courriel
Objet : TR: candidature spontanée

{{Olivier}}, je te transfère, profil intéressant pour le poste de veilleur.

--- Message transféré ---
De : {{Mamadou Barry}}
Bonjour,
Titulaire du diplôme d'accompagnant éducatif et social, je recherche un poste de nuit dans votre secteur. J'ai travaillé 4 ans dans un foyer près de Dijon, où la cheffe de service, Mme {{Perraud}}, accepte d'être contactée comme référence.
J'habite Valdahon, permis B et véhicule. Disponible à partir du 1er février.
Vous trouverez mon CV en pièce jointe.
Respectueusement,
{{Mamadou BARRY}}
--- fin ---

Tu le reçois avec {{Christiane}} la semaine prochaine ? Moi je suis en congés jusqu'au 8. Demande-lui l'extrait de casier avant toute promesse.

Il mentionne aussi une expérience d'été en SAMSAH. Si l'entretien est concluant, on pourrait proposer un remplacement court avant le poste fixe, pendant l'arrêt de {{Gilles}}. Dis-moi vite, il a d'autres pistes.

{{DS}}
=== courriel
Objet : Atelier cuisine — allergies à confirmer

Bonjour Mme {{Jacquin}},

Pour l'atelier de mercredi avec les CE2 et les résidents, pourriez-vous me confirmer les allergies des élèves ? On m'a parlé d'un {{Soan}} allergique aux œufs et d'une {{Apolline}} au gluten.

Côté résidents, participeront {{Yvonne}}, {{Émile}}, {{Rose}} et M. {{Ciccone}}, qui a été boulanger pendant quarante ans et attend ça avec une impatience incroyable. Il a déjà préparé sa recette de brioche, qu'on adaptera.

Autorisations de photo : merci de m'envoyer la liste des enfants pour lesquels c'est non.

Rendez-vous 14h, entrée par le jardin. Prévoir des tabliers.

À mercredi !
{{Tiphaine}}, animatrice
PS : {{Rose}} a 101 ans la semaine suivante, si les enfants veulent faire un dessin...

Pour l'organisation, je propose trois tables de six avec un adulte par table. {{Émile}} tient à peser la farine lui-même, laissons-le faire même si c'est long. Les gâteaux seront goûtés sur place à 16h et le reste partagé avec l'unité voisine.
=== planning
PLANNING SEMAINE 14 — IDE unité Les Tilleuls

Agent	Lun 31	Mar 1	Mer 2	Jeu 3	Ven 4	Sam 5	Dim 6
{{MARTIN}} {{Claire}}	M	M	RH	S	S	RH	RH
{{OUEDRAOGO}} {{Salif}}	S	S	S	RH	RH	M	M
{{ROUX}} {{Emilie}}	N	N	RH	RH	N	N	N
{{LEROY}} {{Bastien}}	RH	RH	M	M	M	S	S
{{HADJ}} {{Samira}}	CA	CA	CA	CA	CA	RH	RH
Intérim	M	-	-	N	-	-	-

Légende : M = 6h45-14h15 / S = 13h45-21h15 / N = 21h-7h / RH = repos / CA = congés

Notes :
- {{Samira}} revient le 7, penser aux codes d'accès (changés pendant son absence).
- {{Bastien}} en formation AFGSU le 3 au matin ? À confirmer avec Mme {{Dubois}}, cadre.
- Toute demande d'échange : papier signé des DEUX agents, à déposer avant jeudi midi.

Version 2 du 24/03 — annule la précédente.

Rappel : les heures supplémentaires de la semaine 13 sont à valider dans le logiciel avant le 5.
{{C. Dubois}}
=== planning
Animations du mois de décembre □
Résidence Les Sorbiers

lun 2 — 15h — gym douce avec {{Kevin}} (salle Lumière)
mer 4 — 10h30 — chorale « Les voix du Lomont », chef de chœur M. {{Prost}}
ven 6 — 14h — décoration du sapin, tous niveaux
mar 10 — 15h — lecture à voix haute par {{Geneviève}}, bénévole
jeu 12 — 14h30 — anniversaires du mois : {{Suzanne}} (94 ans), {{Robert}} (88), Mme {{Zanetti}} (90), {{Jacqueline}} (99 !)
sam 14 — visite du Père Noël (chut : c'est {{Didier}})
mer 18 — 9h — marché de Noël à Luxeuil, 8 places, inscriptions auprès de {{Sonia}}
ven 20 — repas de fête, familles invitées sur réservation avant le 10
lun 23 — 16h — vin chaud (sans alcool pour certains, voir liste infirmerie)
mar 31 — après-midi dansant, accordéon : {{René Bichet}}

Coiffeuse : Mme {{Laurence}} les jeudis matin.
Pédicure : le 9, liste chez {{Sonia}}.

Programme susceptible de changer selon la forme de chacun et la météo !
=== planning
Planning astreintes techniques T1

Semaine	Titulaire	Suppléant	Tél
S1	{{D. Girard}}	{{F. Lopes}}	06 00 00 00 01
S2	{{F. Lopes}}	{{A. Meyer}}	06 00 00 00 02
S3	{{A. Meyer}}	{{D. Girard}}	06 00 00 00 03
S4	{{J. Petit}}	{{F. Lopes}}	06 00 00 00 04
S5	{{D. Girard}}	{{J. Petit}}	06 00 00 00 01
S6	{{F. Lopes}}	{{A. Meyer}}	06 00 00 00 02

Périmètre : chauffage, ascenseurs, SSI, groupe électrogène, portes automatiques.
NON couvert : informatique (voir Mme {{Carrez}}), ampoules, télés des chambres.

Essai du groupe électrogène : 1er mardi de chaque mois à 10h, prévenir l'infirmerie (oxygène, matelas).

Changement d'astreinte uniquement avec accord du responsable, {{Laurent Vuez}}.

Procédure d'appel : téléphoner au titulaire, laisser un message, attendre 15 minutes, puis appeler le suppléant. En dernier recours, le directeur de permanence. Noter chaque intervention dans la main courante à l'accueil avec l'heure d'appel, l'heure d'arrivée et la nature de la panne. Les factures des prestataires appelés en urgence sont à transmettre à Mme {{Carrez}}.

MAJ {{LV}} le 28/12
=== planning
Organisation des transports — semaine du 16 au 20 (foyer + ESAT)

LUNDI
7h45 navette ESAT : {{Julien}}, {{Sarah}}, {{Momo}}, {{Gaël}} — conducteur {{Thierry}}
14h00 RDV cardio Vesoul : {{Jacky}} + accompagnant {{Lise}} (Clio)

MARDI
7h45 navette idem SAUF {{Sarah}} (CP)
17h30 piscine : {{Gaël}}, {{Momo}}, {{Nina}} — {{Arthur}}

MERCREDI
10h tribunal (audience tutelle) : M. {{Vuillier}} avec sa mandataire Mme {{Colin}}, qui vient le chercher

JEUDI
9h courses : {{Nina}} et {{Jacky}}, liste sur le frigo
16h gare de Lure : récupérer {{Sarah}}

VENDREDI
15h départs en famille : {{Julien}} (père), {{Momo}} (taxi, confirmé), {{Gaël}} reste au foyer

⚠ le Kangoo passe au contrôle technique jeudi matin — {{Thierry}}
Carburant : badge dans le bureau des éducs.

Rappels : chaque conducteur remplit le carnet de bord (kilométrage départ et retour) et vérifie la trousse de secours. Pas de téléphone au volant. En cas de retard à l'ESAT, prévenir le moniteur d'atelier, M. {{Bourgeois}}, avant 8h15. {{Gaël}} voyage à l'avant à cause du mal des transports.
=== planning
RÉPARTITION DU MÉNAGE — bureaux 2e étage (cabinet)

Qui	Quoi	Quand
{{Rosa}}	sols, sanitaires	lun-mer-ven 6h30
{{Ilan}}	vitres, cuisine	mardi
Prestataire	moquettes	1x/trimestre
{{Maud}}	plantes (volontaire)	vendredi
Me {{Girod}}	ses propres tasses	enfin, on espère

Salle d'attente : désinfecter les accoudoirs chaque soir.
Archives : NE PAS ENTRER sans {{Maud}} (dossiers clients).
Le bureau de Me {{Delmas}} : ne rien déplacer, même les piles qui ont l'air d'être à jeter.

Fournitures à recommander : sacs 50 L, éponges, détartrant.

Si absence de {{Rosa}}, appeler l'agence, demander Mme {{Pinto}}.

Produits : uniquement ceux de l'armoire sous l'escalier, ne pas mélanger javel et détartrant (c'est arrivé, on a évacué dix minutes). Les poubelles de tri sortent le mercredi soir, la jaune une semaine sur deux. La machine à café se détartre le premier vendredi du mois, c'est {{Ilan}} qui s'en charge, ou celui qui boit la dernière tasse. Merci à tous de vider vos bureaux le jeudi soir pour que les surfaces soient accessibles.
=== planning
Planning bénévoles — épicerie solidaire — MARS

Mardi 14h-17h
4/03 : {{Josiane}}, {{Paul-Henri}}, {{Leïla}}
11/03 : {{Josiane}}, {{Marius}}
18/03 : {{Leïla}}, {{Paul-Henri}}, {{Dominique}}
25/03 : ??? (qui ?), {{Marius}}

Samedi 9h-12h
1/03 : {{Florence}} (caisse), {{Abel}}, {{Coline}}
8/03 : {{Florence}}, {{Dominique}}
15/03 : {{Abel}}, {{Coline}}, Mme {{Tran}}
22/03 : {{Florence}}, {{Leïla}}
29/03 : inventaire, TOUT LE MONDE svp

Ramasse boulangerie (tous les soirs 19h15) : semaine impaire {{Marius}}, semaine paire {{Abel}}.

Clés : {{Florence}} et {{Josiane}} uniquement.
Frigo : relever la température à chaque ouverture et fermeture (cahier bleu).

Merci de prévenir {{Dominique Sire}} en cas d'absence, 48h avant si possible.

Nouveaux bénévoles : {{Ysée}} vient observer le 8 et le 15, merci de lui montrer la caisse et le rangement des conserves. On rappelle que les bénéficiaires ne sont jamais appelés par leur nom à voix haute dans la file : numéro de ticket uniquement. Réunion d'équipe le 27 à 18h.
=== planning
Emploi du temps individuel — {{Lenny}} (8 ans) — à coller dans le cartable

LUNDI □
8h30 école (classe de Mme {{Aymonin}})
11h00 orthophonie avec {{Claire}}
12h00 cantine

MARDI □
9h00 IME – groupe des Castors avec {{Romuald}} et {{Sabrina}}
14h00 piscine (maillot !)

MERCREDI □
10h psychomot, Mme {{Feuvrier}}
après-midi chez mamie {{Jocelyne}}

JEUDI □
école + 15h30 SESSAD, atelier émotions

VENDREDI □
IME toute la journée
16h30 taxi (chauffeur : {{Nasser}}) → maison de papa une semaine sur deux, sinon maman

Si le taxi change de chauffeur, prévenir {{Lenny}} la veille avec la photo.
Contact en cas de souci : {{Romuald}}, puis Mme {{Grandvoinnet}} (cheffe de service).

À mettre dans le sac : casque anti-bruit, gobelet à bec, change complet, le classeur de pictogrammes. Le mardi, ne pas oublier le bonnet de bain. Si la journée a été difficile, noter un mot dans le carnet orange pour les parents, sans détails devant {{Lenny}}. Les images du planning sont à détacher au fur et à mesure.
=== planning
TABLEAU DE SERVICE — nuit — février

AS/AES unité protégée
{{Fatima}} : 1-2-3 / 8-9 / 14-15-16 / 22-23
{{Jean-Marie}} : 4-5 / 10-11-12 / 17-18 / 24-25-26
{{Koumba}} : 6-7 / 13 / 19-20-21 / 27-28

IDE de nuit (mutualisée)
semaines 5 et 7 : {{Aurore PICHOT}}
semaines 6 et 8 : {{Benoît LAMY}}

Remarques :
• {{Koumba}} demande à permuter le 20 avec le 24 : en attente de {{Jean-Marie}}.
• nuit du 14 : exercice incendie surprise (ne le dites pas, c'est raté maintenant)
• heures supp. : déclarées sur le logiciel sous 72h.

Validé par {{N. Ferreux}}, cadre de santé, le 18/01.
Affichage : salle de pause + Octime.

Rappel des consignes : deux soignants pour les transferts avec lève-personne, ronde à 23h, 2h et 5h, traçabilité sur tablette. La porte de l'unité reste fermée ; le code a changé le 1er.
=== planning
Rétroplanning — kermesse de l'école / accueil périscolaire

J-60 (15 avril) : réserver la salle → {{Carine}} ✔
J-45 : demander barnums à la mairie → M. {{Étienne}}
J-30 : affiches (imprimeur de Valentigney) → {{Yohann}}
J-21 : appel aux parents pour gâteaux → {{Carine}} + Mme {{Lopez}}
J-15 : lots de la tombola — relancer les commerçants → {{Sandrine}}, {{Hicham}}
J-7 : planning des stands (voir ci-dessous)
J-1 : montage 17h, qui a une remorque ? {{Fred Marmier}} peut-être

STANDS
chamboule-tout	14h-16h	{{Hicham}}
maquillage	14h-18h	{{Maïwenn}}
pêche aux canards	14h-16h	Mme {{Lopez}}
buvette	14h-19h	{{Yohann}}, {{Carine}}
caisse	toute la journée	{{Sandrine}}

Météo : repli dans le gymnase.
Trousse de secours : {{Maïwenn}}, titulaire du PSC1.

BUDGET : avance de 150 € pour les lots et la farine, justificatifs à rendre à {{Sandrine}}. Affiches à déposer à la boulangerie, à la pharmacie et au cabinet médical. Prévoir de la monnaie pour la caisse (rouleaux à retirer à la banque le jeudi). Penser à l'autorisation de diffusion d'images avant toute photo. Rangement le soir même à partir de 19h, tout le monde reste un peu.
=== planning
Planning bloc consultations — semaine 47
Maison de santé du Plateau

	Matin	Après-midi
Lun	Dr {{Vacheret}} (box 1) / Mme {{Roux}} sage-femme	Dr {{Vacheret}}
Mar	Dr {{El Khoury}} / podologue {{T. Munier}}	Dr {{El Khoury}}
Mer	{{Sylvie}} IPA diabète	fermé
Jeu	Dr {{Vacheret}} + interne {{Aude}}	Dr {{Pelletier}}
Ven	Dr {{Pelletier}}	diététicienne {{N. Sarrazin}}
Sam	garde : Dr {{El Khoury}}	-

Secrétariat : {{Murielle}} (lun, mar, jeu), {{Ghislaine}} (mer, ven).

ATTENTION Doctolib : bloquer le créneau du jeudi 12h-13h30, réunion de coordination (dossiers complexes, dont M. et Mme {{Droz}}).

Frigo à vaccins : relevé quotidien, {{Murielle}}.

Remplacements : le Dr {{Vacheret}} est absent les 21 et 22, les patients chroniques sont reportés, les urgences orientées vers le Dr {{Pelletier}}. La salle de soins est réservée le mercredi après-midi pour l'entretien de l'autoclave. Merci d'éteindre l'ECG et de le remettre en charge après usage. Commande de gants et de champs stériles à passer avant vendredi.
=== planning
Congés d'été — souhaits à arbitrer (service administratif)

Nom	Juillet	Août	Priorité demandée
{{Bertrand}}	7→25	-	enfants garde alternée
{{Delphine}}	-	4→22	mariage de sa sœur le 16
{{Kamel}}	21→31	1→8	voyage déjà réservé
Mme {{Voirin}}	14→31	-	-
{{Jérémy}}	1→11	18→29	aucune
{{Patricia}}	-	1→29 ?	à discuter, 4 semaines + 1

Contrainte : au moins 2 personnes présentes, dont une habilitée paie ({{Delphine}} ou Mme {{Voirin}}). La semaine du 4 août pose problème.

Proposition de {{Gwen}} (RH) : {{Jérémy}} décale sa 2e période, {{Patricia}} limite à 3 semaines.

Réponse définitive avant le 31 mars. Merci de ne rien réserver d'ici là (trop tard pour {{Kamel}}, on sait).

Rappel des règles : deux semaines consécutives minimum entre juin et septembre, pas plus de trois sauf accord particulier. Les demandes de septembre seront traitées à part, au retour. La clôture comptable intermédiaire du 31 juillet ne doit pas être oubliée : prévoir une passation écrite avec les codes déposés dans le coffre, pas sur un post-it. En cas de désaccord, on tirera l'ordre de priorité d'après l'an dernier.
=== planning
Journée type — stage découverte de {{Océane Billot}}, 3e, 5 jours

Lundi
9h accueil par Mme {{Cattin}}, visite, règlement, secret professionnel
10h30 animation mémoire avec {{Jonas}}
14h observation restauration

Mardi
matin : service technique, {{Gilbert}}
après-midi : lingerie avec {{Brigitte}} et {{Nour}}

Mercredi
matin seulement : animation intergénérationnelle

Jeudi
9h accueil/secrétariat : {{Valérie Joly}}
14h sortie au parc avec {{Jonas}} et les résidents

Vendredi
10h entretien avec la directrice Mme {{Baudry}}
11h bilan avec sa tutrice {{Cattin}}
après-midi : rédaction du rapport

Pas de soins, pas de chambres sans accord de la personne. Téléphone rangé. Tenue correcte, baskets propres.
Repas pris sur place (pique-nique le mercredi inutile).

Contacts utiles : en cas d'absence ou de retard, appeler l'accueil avant 9h. La convention, signée par les parents (M. et Mme {{Billot}}) et le collège, doit être rendue le premier jour avec l'attestation d'assurance. Une petite gêne ou une question ? En parler tout de suite à un adulte, aucune question n'est bête.
=== planning
ROULEMENT CUISINE — restauration scolaire et portage

Lundi	Chef {{Arnould}}, {{Mireille}}, {{Sékou}}
Mardi	Chef {{Arnould}}, {{Sékou}}, {{Laura}}
Mercredi	{{Mireille}}, {{Laura}}
Jeudi	Chef {{Arnould}}, {{Mireille}}, {{Sékou}}
Vendredi	{{Laura}}, {{Sékou}} + remplaçant

Portage à domicile (départ 10h30)
tournée nord : {{Franck}} — 14 bénéficiaires dont Mme {{Ruffion}} (sonner fort), M. {{Cuche}} (mixé)
tournée sud : {{Delphine M.}} — 11 bénéficiaires, Mme {{Barthod}} absente jusqu'au 12 (hospitalisée)

Si une personne ne répond pas : appeler, puis le CCAS (Mme {{Henriet}}), ne JAMAIS laisser le repas sur le palier.

Contrôle sanitaire possible ce mois-ci : traçabilité des températures à jour.

Menus de la semaine affichés le vendredi. Les régimes (sans porc, sans sel, sans gluten) sont étiquetés par couleur sur chaque barquette. Retour des glacières avant 13h, nettoyage et désinfection par l'équipe du jour. Toute absence signalée par une famille est à reporter sur la feuille de tournée et à communiquer au secrétariat pour la facturation.
=== planning
Agenda direction — semaine du 9

lun 9h CODIR (salle 2) — ODJ : budget, recrutement médecin co
lun 14h entretien annuel {{Sophie Racle}}
mar 10h visite ARS : Mme {{Delorme}} et M. {{Naït}} — dossiers prêts : {{Cyril}}
mar 17h famille {{Guinchard}} (réclamation)
mer journée à Besançon, fédération — covoiturage avec M. {{Pasteur}}, directeur voisin
jeu 11h devis toiture, entreprise, {{Cyril}} présent
jeu 18h30 CA de l'association, président M. {{Henri Vuillaume}}
ven matin : BLOQUÉ rédaction rapport d'activité
ven 15h pot de départ {{Lionel}}

Rappels à passer : Dr {{Saintot}}, la maire Mme {{Grosperrin}}, {{Nadine}} du syndicat.

À préparer : tableau des effectifs pour l'ARS, attestations de formation incendie, dernier rapport de la commission de sécurité. {{Aurélia}} réserve la salle 2 et commande le café. Aucun rendez-vous le vendredi après 16h. En mon absence mercredi, la permanence est assurée par {{Lionel}} le matin et par la cadre de santé l'après-midi.

Secrétariat : {{Aurélia}}
=== planning
TOUR DE DOUCHES ET BAINS — unité Capucines (affichage en salle de soins uniquement)

Lundi : Mme {{Irène}}, M. {{Bole}}
Mardi : {{Lucette}} (bain thérapeutique, {{Carole}}), M. {{Sing}}
Mercredi : Mme {{Parent}}, {{Fernand}}
Jeudi : Mme {{Irène}}, M. {{Castella}}
Vendredi : {{Lucette}}, M. {{Bole}}, Mme {{Haddouche}}
Samedi : rattrapage si refus en semaine

Consignes individuelles :
- {{Fernand}} : préfère le matin tôt, musique de fanfare, ça marche
- Mme {{Parent}} : peur de l'eau sur le visage, gant seulement
- M. {{Castella}} : 2 soignants (opposition)

On ne force JAMAIS. Noter le refus et proposer plus tard.

Référente : {{Carole Mairey}} — mise à jour 03/10

Matériel : draps de bain dans le chariot bleu, produits personnels étiquetés (ne pas partager les savons). Vérifier la température de l'eau au thermomètre, 37°. Signaler à l'infirmière toute rougeur ou plaie observée. Le siège de douche n°2 a une roulette abîmée : ne pas l'utiliser en attendant la réparation.
=== courrier
Mme {{Véronique Sauvageot}}
12 rue de l'Exemple
00000 Villefictive

À l'attention de la Direction de l'EHPAD Les Aubépines

Objet : demande de communication du dossier médical

Madame la Directrice,

En ma qualité de fille et personne de confiance désignée de M. {{Raymond Sauvageot}}, décédé le 4 août dernier dans votre établissement, je sollicite la communication des éléments de son dossier médical nécessaires à la connaissance des causes de son décès, conformément à l'article L1110-4 du Code de la santé publique.

Je souhaite en particulier les transmissions des 2, 3 et 4 août ainsi que le compte rendu du médecin intervenu, le Dr {{Lanternier}} si ma mémoire est bonne.

Vous trouverez ci-joint la copie de ma pièce d'identité et du livret de famille. Mon frère {{Thierry}} est informé de ma démarche.

Je vous remercie également de transmettre ma gratitude à {{Aurélie}}, qui lui a tenu la main.

Veuillez agréer, Madame la Directrice, l'expression de mes salutations distinguées.

{{V. SAUVAGEOT}}
=== courrier
Lycée professionnel – service stages

Monsieur,

Objet : attestation de fin de stage

Je soussignée, {{Martine Ducret}}, directrice de la structure, atteste que M. {{Yanis Meziane}}, élève de terminale bac pro ASSP, a effectué un stage dans notre établissement du 13 janvier au 7 février, sous la responsabilité de Mme {{Lydie Kopp}}, aide-soignante.

Au cours de cette période, {{Yanis}} a participé à l'accompagnement des repas, aux animations et, sous supervision, aux soins d'hygiène. L'équipe a relevé sa ponctualité, sa discrétion et une réelle qualité d'écoute auprès des résidents. Il devra encore gagner en assurance à l'oral.

Il a également pris part à la préparation d'un après-midi crêpes et à la tenue du cahier de liaison, avec sérieux. Ses absences (une demi-journée, justifiée par un rendez-vous) ont été signalées à son professeur référent, M. {{Delarue}}.

Nous serions heureux de le recevoir à nouveau.

Fait à Héricourt, le 10 février.

Pour valoir ce que de droit.

{{Martine DUCRET}}
Directrice
=== courrier
Le 6 mars

Dr {{Anne-Laure Perrot-Gauthier}}
Médecin généraliste

À mon confrère le Dr {{Mbarga}}, cardiologue

Cher confrère,

Je vous adresse Mme {{Geneviève Pourny}}, 78 ans, qui présente depuis trois semaines une dyspnée d'effort croissante avec œdèmes des membres inférieurs et prise de 4 kg.

Antécédents : HTA, diabète de type 2, fibrillation atriale connue.
Traitement : voir ordonnance jointe.
ECG ce jour : AC/FA à 105/min. BNP élevé.

J'ai majoré le furosémide et demandé un contrôle ionogramme lundi, fait par son IDEL, {{Nathalie Cretin}}.

La patiente vit avec son époux, {{Claude}}, lui-même fragile ; merci d'en tenir compte si une hospitalisation se discute. Leur fils {{Pascal}} habite à côté et reste joignable.

Je vous remercie de la recevoir rapidement.

Elle n'a pas d'allergie médicamenteuse connue. Sa fonction rénale était limite au dernier bilan de septembre, que je joins également. Elle reste très attachée à son domicile et redoute l'hôpital ; une prise en charge ambulatoire serait préférable si vous la jugez sûre.

Bien confraternellement,
Dr {{A.-L. Perrot-Gauthier}}
=== courrier
Objet : préavis de départ – logement n°14

M. et Mme {{Lhote}}

Madame, Monsieur le bailleur,

Nous vous informons par la présente de notre intention de quitter le logement que nous occupons depuis 2017. Conformément à la zone tendue... non, pardon : conformément à notre bail, et au certificat médical joint justifiant un préavis réduit à un mois pour {{Odile}}, nous libérerons les lieux le 30 avril.

Nous souhaitons fixer l'état des lieux de sortie un samedi matin. Notre nouvelle adresse vous sera communiquée à cette occasion pour la restitution du dépôt de garantie.

Nous signalons que la chaudière a été entretenue en octobre par l'entreprise de M. {{Bouhélier}} (facture disponible) et que la fissure de la chambre était déjà mentionnée à l'entrée, signée par votre père, M. {{Gustave Renaud}}.

Nous restons à votre disposition pour organiser des visites avec d'éventuels successeurs, de préférence en fin de journée. Les clés de la cave et le badge du portail seront rendus le jour de la sortie.

Cordialement,
{{Daniel Lhote}} et {{Odile Lhote}}
=== courrier
Mairie de Saint-Exemple
Le Maire

Madame {{Zineb AMRAOUI}}

Madame,

Vous avez sollicité, par courrier du 3 septembre, une place au multi-accueil communal pour votre fils {{Adam}}, né en mars.

La commission d'attribution, réunie le 2 octobre sous la présidence de Mme {{Colette Mougey}}, adjointe aux affaires sociales, a le plaisir de vous informer qu'une place lui est réservée à raison de trois jours par semaine (lundi, mardi, jeudi) à compter du 6 janvier.

Vous voudrez bien confirmer votre acceptation avant le 31 octobre auprès de la directrice de la structure, Mme {{Ingrid Salvi}}, et fournir :
- un justificatif de domicile
- le dernier avis d'imposition
- le carnet de vaccination

Passé ce délai, la place sera proposée à une autre famille.

Je vous prie d'agréer, Madame, l'assurance de ma considération distinguée.

La directrice vous proposera une période d'adaptation progressive d'une semaine avant l'accueil définitif. Le tarif horaire sera calculé selon le barème national, en fonction de vos ressources et de la composition du foyer.

Le Maire,
{{Hubert Vaillant}}
=== courrier
{{Lucien Parrot}}
Chambre 23

Monsieur le Directeur,

Je vous écris moi-même, avec l'aide de {{Mélanie}} pour l'orthographe.

Voilà huit mois que je suis chez vous. Je ne me plains pas des soins, les filles sont braves, surtout {{Sandra}} et la petite {{Wassila}}. Mais le souper à 18h15, c'est trop tôt. Chez moi on mangeait après les bêtes, à 20h.

Je voudrais aussi ravoir ma clé de chambre. On me l'a retirée après l'histoire de M. {{Gris}} qui s'était enfermé. Moi je ne suis pas M. {{Gris}}.

Enfin, mon voisin {{Armand}} met sa télé très fort la nuit. Je ne veux pas d'ennuis avec lui, c'est un brave homme, mais sourd.

Je vous serais obligé de venir me voir. Je suis là tout le temps, sauf le mardi où ma belle-fille {{Sylvie}} m'emmène au marché.

Recevez mes salutations respectueuses.

Pour le jardin, je peux encore m'occuper des tomates si on me donne un bac à hauteur.

{{L. PARROT}}
=== courrier
Cabinet d'avocats — Besançon

Par lettre recommandée avec AR

Monsieur {{Fabien Oudot}}

Objet : mise en demeure — impayés

Monsieur,

Je suis le conseil de la société de Mme {{Hélène Jeannin}}, qui m'a chargé du recouvrement des sommes que vous restez lui devoir au titre des factures de janvier et février, pour un montant total de 2 340 € TTC.

Malgré les relances téléphoniques de son assistante, Mme {{Prisca}}, et le courriel du 2 avril, aucun règlement n'est intervenu.

Je vous mets en demeure de régler cette somme sous quinzaine à compter de la réception de la présente. À défaut, ma cliente saisira la juridiction compétente, sans autre avis.

Si vous êtes assisté d'un conseil, je vous invite à lui transmettre ce courrier.

Veuillez agréer, Monsieur, mes salutations distinguées.

La présente vaut point de départ des intérêts de retard au taux contractuel, ainsi que de l'indemnité forfaitaire de recouvrement. Un échéancier en trois fois peut être envisagé si vous en faites la demande écrite dans le même délai.

Maître {{Corentin Ballay}}
=== courrier
Association Les Chemins Partagés

Chère Madame {{Wagner}},

Au nom de toute l'équipe et des familles, je tiens à vous remercier chaleureusement pour le don effectué à la mémoire de votre mari, {{Joseph}}.

Grâce à la somme réunie lors de ses obsèques, nous avons pu acheter deux vélos adaptés. Le premier essai a eu lieu samedi : {{Killian}} et {{Margot}} n'ont plus voulu en descendre, et {{Bertille}}, notre éducatrice sportive, a dû pédaler trois heures.

{{Joseph}} venait chaque printemps tailler nos fruitiers. {{Raphaël}} se souvient qu'il lui a appris à greffer. Nous aimerions apposer une petite plaque sur l'abri à vélos, avec votre accord et celui de vos enfants, {{Aline}} et {{Franz}}.

Vous serez toujours la bienvenue à nos portes ouvertes du 21 juin.

Vous trouverez avec ce courrier le reçu fiscal et quelques photographies, que {{Margot}} a tenu à choisir.

Avec toute notre affection,
{{Patrice Bolard}}, président
=== courrier
Caisse de retraite — service action sociale

Objet : demande d'aide au maintien à domicile pour M. {{Kofi MENSAH}}

Madame, Monsieur,

Assistante sociale au CCAS, je vous transmets la demande de M. {{Mensah}}, 74 ans, sorti d'hospitalisation le 18 après une fracture du poignet. Il vit seul, sa fille {{Akosua}} réside à Lyon et ne peut venir qu'un week-end par mois.

Besoins identifiés :
- aide à la toilette et aux courses, 6h par semaine pendant 3 mois
- portage de repas
- téléassistance

Ses revenus le placent dans la tranche ouvrant droit à une participation. Une voisine, Mme {{Picaud}}, passe le soir de façon bénévole, mais cela ne saurait durer.

Vous trouverez joints le bulletin de situation, l'avis d'imposition et l'évaluation réalisée à domicile par ma collègue {{Perrine}}.

Une réponse rapide permettrait d'éviter une nouvelle hospitalisation : M. {{Mensah}} a déjà chuté une fois depuis son retour, sans gravité.

Je reste à votre disposition.

{{Laetitia Grandperrin}}
Assistante de service social
=== courrier
Monsieur le Juge des contentieux de la protection
Tribunal de proximité

Objet : requête en aménagement de la mesure — Mme {{Suzanne Cattet}}

Monsieur le Juge,

Mandataire judiciaire à la protection des majeurs, j'exerce la curatelle renforcée de Mme {{Cattet}}, née en 1951, résidant au foyer logement.

L'état de santé de la personne protégée s'est dégradé. Le certificat circonstancié du Dr {{Rabier}} conclut à la nécessité d'une tutelle.

Le neveu de la majeure, M. {{Gaël Cattet}}, sollicite de devenir tuteur familial. J'attire votre attention sur les réserves exprimées par la sœur de Mme {{Cattet}}, Mme {{Ginette Arbez}}, concernant des retraits effectués en 2023.

Mme {{Cattet}} a indiqué vouloir être entendue ; son audition est possible sur place.

Je vous prie de croire, Monsieur le Juge, à l'expression de ma haute considération.

{{Rodolphe Nicod}}
MJPM

Je joins le certificat médical sous pli, l'inventaire du patrimoine actualisé et le dernier compte de gestion. Le budget mensuel reste équilibré malgré la hausse du loyer.
=== courrier
Objet : candidature au poste d'ergothérapeute

{{Maëva Tisserand}}
maeva.exemple@courriel.invalid

Madame {{Bonnefoy}},

Votre annonce a retenu toute mon attention. Diplômée de l'institut de Nancy en juillet, j'ai réalisé mon dernier stage en SSR neurologique auprès de Mme {{Delphine Hacquard}}, qui m'a confié l'évaluation de l'habitat pour plusieurs retours à domicile.

J'aimerais mettre ces compétences au service de vos résidents : positionnement au fauteuil, aides techniques aux repas, prévention des escarres, en lien avec l'équipe soignante.

M. {{Sofian Benkirane}}, kinésithérapeute rencontré lors d'un remplacement d'été, m'a parlé de la dynamique de votre établissement.

Je suis mobile, disponible dès septembre, et prête à travailler à temps partiel sur deux sites.

Dans l'espoir d'un entretien, je vous adresse mes salutations les meilleures.

J'ai également suivi une formation courte aux aides à la communication et je maîtrise la saisie des bilans dans les logiciels courants. Vous trouverez ci-joints mon curriculum vitae, mon diplôme et deux lettres de recommandation.

{{Maëva TISSERAND}}
=== courrier
À l'attention des familles des résidents

Objet : campagne de vaccination automnale

Madame, Monsieur,

La campagne de vaccination contre la grippe et le Covid-19 débutera dans notre établissement le 15 octobre.

Le consentement de chaque résident sera recueilli par notre médecin coordonnateur, le Dr {{Joëlle Arvisenet}}. Lorsque la personne n'est pas en mesure de l'exprimer, nous solliciterons l'avis de son représentant légal ou de sa personne de confiance.

Un temps d'échange est proposé le mercredi 8 octobre à 17h, animé par le Dr {{Arvisenet}} et {{Guillaume}}, notre infirmier référent hygiène.

Merci de retourner le coupon ci-dessous à l'accueil, auprès de {{Sandrine}}.

---
Résident : ____________
Je soussigné(e) : ____________
☐ favorable ☐ défavorable ☐ souhaite être contacté(e)

Les résidents qui le souhaitent pourront être vaccinés dans leur chambre. Les visiteurs présentant de la fièvre ou une toux sont invités à reporter leur visite ou, à défaut, à porter un masque fourni à l'entrée.

La Direction,
{{Arnaud de Villers}}
=== courrier
Cher Papi {{Jo}},

Comme tu ne veux pas de téléphone, je t'écris. Ici à Grenoble tout va bien. {{Nino}} a perdu sa première dent et il l'a perdue pour de vrai, dans le bac à sable, on a tamisé pendant une heure.

{{Clara}} passe le bac en juin, elle stresse mais elle gère. {{Sam}} a enfin trouvé un travail à la menuiserie, il dit que c'est grâce à tes leçons de rabot.

Maman m'a dit que tu avais fait une chute. Est-ce que la dame du matin, {{Yvette}} c'est ça ?, vient toujours ? Et ton copain {{Maurice}}, il continue de tricher à la belote ?

On descend pour Pâques. Prépare la nappe et dis à la voisine, Mme {{Courgey}}, qu'on lui apporte des noix.

Je t'embrasse très fort, les enfants aussi.

Ta {{Lolo}}

PS : je joins un dessin de {{Nino}}, c'est toi avec un tracteur. Enfin je crois.
=== courrier
Inspection du travail

Objet : déclaration d'accident grave

Madame l'Inspectrice,

Conformément à nos obligations, nous portons à votre connaissance l'accident survenu le 12 novembre à 7h20 à M. {{Ludovic Charpiot}}, agent de maintenance, embauché en 2019.

M. {{Charpiot}} a chuté d'un escabeau en remplaçant un néon dans le couloir de la blanchisserie. Il a été pris en charge par l'infirmière de service, {{Florine Mettetal}}, puis transporté par les pompiers. Une fracture du calcanéum a été diagnostiquée.

Témoin direct : Mme {{Brigitte Sarron}}, lingère.

Une analyse des causes est programmée avec le CSE et notre préventeur, M. {{Ousmane Faye}}. L'escabeau a été retiré du service.

Nous vous transmettrons les conclusions sous un mois.

Les consignes relatives au travail en hauteur seront rappelées à l'ensemble des agents techniques dès cette semaine.

Veuillez agréer, Madame l'Inspectrice, nos salutations distinguées.

{{Christine Villemin}}
Directrice des ressources humaines
=== courrier
OBJET : RÉSILIATION DU CONTRAT DE RESTAURATION

Lettre recommandée n° fictif

À l'attention de M. {{Ferdinand Oster}}, directeur régional

Monsieur,

Par la présente, notre association vous notifie la résiliation du contrat de prestation de restauration à son échéance du 31 août, dans le respect du préavis de six mois.

Cette décision, votée par le conseil d'administration sur proposition de sa trésorière Mme {{Annick Boillot}}, fait suite à plusieurs manquements signalés par écrit : retards de livraison, erreurs répétées sur les textures modifiées, dont celle du 14 janvier concernant un résident à risque de fausse route, signalée par notre infirmière {{Morgane}}.

Nous attendons la continuité du service jusqu'au terme, ainsi qu'un état du matériel mis à disposition.

Votre chef de secteur, M. {{Lopez-Garnier}}, peut prendre contact avec notre directeur, {{Vincent Maire}}, pour organiser la transition.

Salutations distinguées,

Un inventaire contradictoire des armoires froides et du four sera organisé la dernière semaine d'août, en présence des deux parties.

La Présidente,
{{Odile RENAUD-BLANC}}
"""


def documents():
    """Le corpus, au format attendu par `generate_corpus_travail.compte`."""
    docs = []
    for bloc in ("\n" + CORPUS.strip("\n")).split("\n=== ")[1:]:
        genre, brut = bloc.split("\n", 1)
        morceaux, personnes, longueur, fin = [], [], 0, 0
        for m in travail._PERSONNE.finditer(brut):
            avant = brut[fin:m.start()]
            morceaux += [avant, m.group(1)]
            debut = longueur + len(avant)
            longueur = debut + len(m.group(1))
            personnes.append([debut, longueur])
            fin = m.end()
        morceaux.append(brut[fin:])
        docs.append({"id": len(docs), "genre": genre, "forme": "document",
                     "text": "".join(morceaux), "personnes": personnes})
    return docs


def mesure(docs, predictions, reglage):
    """Le compte de P2-981, rejoué par genre puis sur l'ensemble."""
    preds = {i: p[reglage] for i, p in predictions.items()}
    return {genre: travail.compte(
        [d for d in docs if genre in (d["genre"], "ensemble")], preds)
        for genre in GENRES + ("ensemble",)}


def hors_identifiants(resultat):
    """Mots masqués à tort qu'aucun détecteur d'identifiant n'explique."""
    return sum(not IDENTIFIANTS.intersection(types)
               for cas in resultat["cas"] for _, types in cas["mots"])


def _cas(docs, predictions, reglage):
    preds = {i: p[reglage] for i, p in predictions.items()}
    for d in docs:
        couverts = {i for _, a, b in preds[d["id"]] for i in range(a, b)}
        for m in travail._MOT.finditer(d["text"]):
            nom = any(a < m.end() and m.start() < b for a, b in d["personnes"])
            plein = set(range(m.start(), m.end())) <= couverts
            touche = any(i in couverts for i in range(m.start(), m.end()))
            faux = (not nom and touche
                    and m.group().lower() not in travail.CIVILITES)
            if (nom and not plein) or faux:
                yield {"reglage": reglage, "id": d["id"], "genre": d["genre"],
                       "sorte": "nom en clair" if nom else "masqué à tort",
                       "mot": m.group(),
                       "autour": d["text"][max(0, m.start() - 30):m.end() + 30]}


def _predire(docs):
    with tempfile.TemporaryDirectory() as dossier:
        corpus = os.path.join(dossier, "corpus.jsonl")
        sortie = os.path.join(dossier, "predictions.jsonl")
        _ecrire(docs, corpus)
        subprocess.run(
            ["dart", "--packages=.dart_tool/package_config.json",
             "bench/run_spans_reglages.dart", corpus, sortie], check=True)
        return {d["id"]: d for d in travail._jsonl(sortie)}


def _ecrire(lignes, chemin):
    with open(chemin, "w", encoding="utf-8") as f:
        for d in lignes:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--out")
    p.add_argument("--mesure", action="store_true")
    p.add_argument("--cas")
    a = p.parse_args(argv)
    docs = documents()
    if a.out:
        _ecrire(docs, a.out)
        print(f"{len(docs)} textes écrits")
    elif a.mesure:
        predictions = _predire(docs)
        for reglage, libelle in REGLAGES:
            for genre, r in mesure(docs, predictions, reglage).items():
                c = r["ensemble"]
                print(f"{libelle} ; {genre} : documents "
                      f"{c['phrases_masquees']} / {c['phrases']} ; mots masqués "
                      f"à tort {travail._part(c['mots_masques'], c['mots'])}, dont "
                      f"hors coordonnées et établissements "
                      f"{hors_identifiants(r)} ; "
                      f"mots de noms en clair "
                      f"{travail._part(r['noms']['laisses'], r['noms']['mots'])}")
        if a.cas:
            _ecrire((c for reglage, _ in REGLAGES
                     for c in _cas(docs, predictions, reglage)), a.cas)
    else:
        p.error("--out ou --mesure")
    return 0


if __name__ == "__main__":
    sys.exit(main())
