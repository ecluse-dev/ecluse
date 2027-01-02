# Limites connues d'Écluse (v0)

**Écluse réduit le risque, il ne l'annule pas.**

Ce document complète le `README.md` : il ne décrit pas ce qu'Écluse protège,
mais **ce qu'il ne protège pas encore**. Afficher une limite est une mesure
de sécurité à part entière — un faux sentiment de protection est pire qu'une
absence de protection connue.

---

## Résumé : ce qu'Écluse ne fait pas

Pour un DPO, un client ou un agent. Chaque ligne renvoie au
paragraphe détaillé plus bas. Le détail fait foi ; ce résumé ne le remplace pas.
En une phrase : **Écluse réduit le risque, il ne l'annule pas.**

### Ce qu'Écluse ne lit pas (formats)

- **Images, scans, PDF-image, manuscrit** : refusés avec un motif. Une page de texte d'un PDF
  qui porte aussi une image est acceptée : le texte de l'image n'est pas lu, avec un
  avertissement, sauf pour une image atteinte seulement par un XObject de formulaire. Les
  métadonnées, annotations et champs de formulaire d'un PDF ne sont pas lus non plus. Voir
  [§ 4](#4-fichiers-pris-en-charge-ecluse_ingest).
- **PDF sain refusé avec motif** : une page qui porte une ombre lourde
  (maillage, fonction PostScript longue) est refusée `plafond_operateurs` ; depuis
  P2-617, chaque dégradé simple de la même page ne pèse plus que sa propre ombre, donc
  une page mixte lue en quelques millisecondes avant est de nouveau lue. Voir [Pages PDF mixtes](#pages-pdf-mixtes--ombres-lourdes-et-dégradés-simples-refusées-p2-616-décision-134).
- **PDF abîmé** : une page perdue peut passer sans avertissement (6 cas sur
  1 500 copies abîmées, mesure P2-28) ; un octet altéré dans le texte d'une
  page n'est pas détecté. Voir [PDF abîmés](#pdf-abîmés--pages-perdues-p2-28) et
  [archives](#intégrité-des-archives-docx-et-odt-p2-27).
- **Word, Excel, PowerPoint et LibreOffice** (`.docx`, `.odt`, `.xlsx`, `.ods`, `.pptx`,
  `.odp`) : refusés avec un motif tant que l'application ne les active pas. Par défaut, seuls le texte et le PDF à texte
  natif sont lus. Voir [§ 4](#4-fichiers-pris-en-charge-ecluse_ingest).
- **Dans un tableur activé** : feuilles, lignes et colonnes masquées et commentaires ne sont
  pas lus, mais signalés. D'une formule, seul le dernier résultat enregistré est lu, avec un
  signalement ; sans résultat enregistré, le fichier est refusé. Voir
  [Tableurs en option](#tableurs-en-option-xlsx-et-ods-p2-810-p2-816-p2-817).
- **En-têtes, pieds de page et commentaires** de `.docx` et `.odt` activés, et **notes** d'un
  `.docx` : non lus, signalés par `ignored_parts`. Les notes d'un `.odt` sont lues avec le
  corps. Le texte supprimé ou déplacé en suivi des modifications d'un `.docx` est écarté,
  et signalé par `ignored_parts`. Voir [§ 1](#1-deux-familles-de-détecteurs-deux-niveaux-de-confiance) et
  [§ 4](#4-fichiers-pris-en-charge-ecluse_ingest).
- **Dictée vocale** : absente. Voir [§ 6](#6-hors-périmètre-v0) et les chiffres de la mesure sur texte dicté synthétique : [Texte dicté, P2-768](#texte-dicté--ce-que-la-mesure-p2-768-chiffre-p2-770-décision-194). Une adresse dictée en toutes lettres est laissée en clair, sans avertissement (0 / 60 couvertes sur la mesure synthétique) : dicter les numéros en chiffres ou relire avant envoi. Une date de naissance dictée en toutes lettres l'était aussi (0 / 60 à la mesure ; depuis P2-1756 un jour en lettres est lu derrière un libellé de naissance, mesure dictée non rejouée) : voir « Date de naissance dictée en toutes lettres » dans [Texte dicté](#texte-dicté--ce-que-la-mesure-p2-768-chiffre-p2-770-décision-194).

### Ce qu'Écluse ne détecte pas (limites de détection)

- **Noms et adresses** : des heuristiques, pas des preuves. Aucun modèle local n'est
  intégré : les candidats mesurés n'ont pas atteint les critères (STOP de P2-90 ; puis STOP
  confirmé sur les noms par la mesure P2-625, décision 259 de `DECISIONS.md`). Voir [§ 1](#1-deux-familles-de-détecteurs-deux-niveaux-de-confiance).
- **Nom de famille seul, sans civilité** : peut rester en clair à sa première
  mention, sauf derrière « le dossier de » (un nom de trois mots y est masqué en entier,
  en minuscules, en capitales et à majuscule initiale (P2-800), sauf quand un bloc de
  chiffres le suit ; voir la
  [section dédiée](#nom-de-trois-mots-derrière--dossier-de---corrigé-en-minuscules-en-capitales-et-à-majuscule-initiale-p2-727-p2-800-décisions-175-199-et-209)),
  « à la demande de », « l'entretien
  avec », devant « a confirmé » ou, depuis P2-613, devant « a » + participe
  (« Brisemotte a demandé… » : 100 % → 0 % en clair sur 80 phrases ; « …attendait
  Brisemotte au guichet » : toujours 80/80 en clair, voir la
  [section dédiée](#noms-en-clair-avant-et-après-p2-613-et-p2-615-p2-595-p2-597-p2-606-p2-607-p2-614-décisions-129-132-133-et-134))
  ; « a **de nouveau** refusé » reste en clair, voir
  [les trois formes de P2-988](#prénom-rare-en-capitales-adverbe-prénom-seul-p2-988-p2-994)
  (P2-220, au prix de noms communs capitalisés
  et, sauf après « à la demande de », de noms de grandes villes masqués à tort,
  P2-228 ; après « à la demande de », seules les communes de 100 000 habitants et
  plus sont écartées, donc une ville plus petite y est masquée, P2-239). Voir [5.2.2](#522-noms-sans-civilité-et-titres) et [§ 5.4](#54-portée-du-rattrapage-des-mentions-partielles).
- **« Prénom I. Nom »** (P2-1040) : masqué quand le premier mot est un prénom connu (liste écrite ou INSEE) ou porte une
  lettre étrangère sans être un mot d'usage, ou quand le second porte une lettre ou une particule étrangère. Sinon le nom
  reste en clair, même derrière « vu » ou « appeler » (« Contacter Chidi S. Adebisi ») : ce mot seul faisait masquer des
  choses (« Vu Compte B. Rendu »). À l'inverse, un mot étranger à lettre étrangère est pris pour une personne
  (« Forró B. Danse ») : aucune liste ne dit que ce n'en est pas une. Derrière un prénom de la liste écrite et sans signe
  étranger, le patronyme n'est pas repris dans la pièce suivante du dossier. Quand une partie du nom était déjà masquée,
  il peut sortir en plusieurs jetons accolés (« [NOM_1][NOM_2] »).
  Quand seul le second mot fait signe et que le premier est un mot courant (« Bilan J. von Hartzen », « PRENDRE B. TER
  BESANÇON »), ce premier mot reste lisible ; l'initiale et ce qui la suit restent masqués, même quand ils ne nomment
  personne (« B. TER BESANÇON »). La liste des mots courants est fermée : hors d'elle, le premier mot est masqué comme
  avant. À l’inverse, un nom de famille qui est aussi un de ces mots (« Menu », « Marche », « Car ») écrit devant l’initiale n’est
  plus masqué (P2-1108). Derrière « ter », une commune n'est pas reprise par le dossier, même si elle est aussi un
  patronyme.
- **Nom derrière un rôle** (P2-1041) : masqué après « Rôle : » en tête de ligne, entre virgules après « Nous » ou « notre
  client », et après un horodatage entre crochets, s'il compte au moins deux mots à majuscule. Un mot seul reste en clair ;
  un organisme de deux mots à majuscule derrière un rôle (« Vendeur : Garage de la Gare ») est masqué à tort.
  En tête de ligne « Rôle : valeur », dans un formulaire (pas dans un tableau), un mot du vocabulaire courant derrière un rôle reste lisible (P2-1255,
  « Référent : Douleur »). Un mot ordinaire absent de ce vocabulaire est encore masqué (« Nutrition »,
  « Bientraitance »). Un nom absent des fichiers de l'Insee mais présent dans le vocabulaire courant resterait en clair.
- **« pr » en minuscules, pour « pour » (P2-1335, décision 332)** : derrière « pr », « toi », « moi », « eux », « ça »,
  « prendre », « info », « repas », « famille » et « rdv » restent lisibles. Une personne appelée « Toi » ou « Moi »,
  écrite « pr toi » tout en minuscules, reste donc en clair. Tout autre mot est masqué comme avant (« pr lundi »).

- **« veux », « peux » derrière un prénom (P2-1477)** : en minuscules, après un prénom qui est le **premier mot de sa
  ligne**, et suivis d'un infinitif connu, d'une négation (« pas », « plus », « rien », « jamais ») ou d'une ponctuation
  de fin de phrase, ils restent lisibles et un `Dossier` ne les apprend pas. Une personne nommée « Veux » ou « Peux »,
  écrite ainsi (« paul veux. » en début de ligne), reste donc en clair, y compris ses reprises avec capitale. Précédé
  d'un autre mot ou d'une puce, ou sous une civilité, le mot reste pris avec le prénom. « sest » n'est pas concerné.

- **Fonction derrière une tabulation (P2-1322)** : « M. X⇥Infirmière » laisse la fonction lisible pour une liste fermée de
  fonctions absentes des fichiers de l'Insee. « Trésorier », « Président », « Cadre », « Médecin », « Moniteur », « Chef »,
  « Cuisinier », « Veilleur » et « Jardinier » sont aussi des noms et restent masqués avec le nom.

- **Liste derrière un libellé précédé d'autres mots (P2-1429)** : « Élus
  présents : F. Zelgof, S. Quorvaux ». Masqué : trois mots au plus devant
  « présents », « excusés », « absents », « participants » ou « destinataires »,
  en tête de ligne, deux-points, puis des « initiale, nom » séparés par une
  virgule, un point-virgule ou « et », parenthèses admises entre deux. **Restent
  en clair** : ce libellé au milieu d'une ligne, sans deux-points, la liste
  renvoyée à la ligne, les noms après un autre séparateur, une liste qui
  commence par autre chose qu'une initiale (« L’EHPAD, J. Zelgof »), et un texte écrit
  en majuscules ou en minuscules (lu par d'autres règles). **Masqué à tort** :
  une initiale suivie d'un mot à majuscule dans une telle liste (« Symptômes
  absents : T. Fièvre ») ; « Germes », « Bactéries », « Souches », « Levures », « Parasites », « Vaccins » et « Vitamines » en tête de ligne sont écartés.
- **« Patient : J. Nom » (P2-1608, P2-1624)** : masqué en tête de ligne ou de puce, deux-points exigé, derrière un rôle de la
  personne d'une liste fermée (patient, résident, usager, salarié, assuré, allocataire, bénéficiaire, demandeur,
  défendeur, intimé, requérant, appelant, prévenu, plaignant, victime, témoin, bailleur, locataire, héritier,
  créancier, débiteur, tuteur, curateur, mandataire) et, depuis P2-1624, derrière trente autres : personne de confiance,
  personne à prévenir, médecin traitant ou coordonnateur, représentant légal, (proche) aidant, conjoint(e), enfant,
  père, mère, candidat(e), agent, stagiaire, intérimaire, employeur, élève, bénévole, adhérent, client, avocat,
  notaire, infirmière référente, aide-soignante, assistante sociale, chef de service, accompagnant, défunt. Seules les
  formes écrites ici sont lues (« Aidante », « Cliente », « Aide-soignant » ne le sont pas). **Restent comme avant** : un
  autre rôle, le champ au milieu d'une phrase, sans deux-points, derrière une tabulation, un point-virgule ou en cellule
  de tableau, et un texte écrit en majuscules ou en minuscules (lu par d'autres règles). Quand le mot derrière
  l'initiale est le prénom d'un nom complet (« Patient : J. France QUORVAUX »), la règle s'abstient : le nom est lu par
  les détecteurs de noms et l'initiale reste lisible. Derrière ces champs, un germe ou un virus d'une liste fermée
  reste lisible (« E. Coli », « A. Grippe ») : une personne qui porterait ce nom n'est pas masquée par cette règle ;
  derrière les trente rôles de P2-1624, de même « Néant », « Connu », « Actif », « Domicile », « Objet », « Définir »,
  « Cours », « Voir », « Idem », « Préciser ». **Masqué à tort** : un autre mot à majuscule derrière l'initiale
  (« Patient : A. Diabétique », « Agent : B. Retraité »).
- **« Libellé : NOM J » (P2-1697)** : derrière « Patient : », « Résident : », « Usager : », « Nom : », « Salarié : »,
  « Référent : », « Contact : », « Demandeur : » en tête de ligne ou de puce, le patronyme en capitales et son initiale sont
  masqués quand ils finissent le champ. **Restent en clair** : la même écriture en pleine phrase, sous un autre libellé, ou
  suivie d'un autre mot. **Masqué à tort** : un classement absent des listes (« Nom : CARTE B », « Contact : SOUS-SOL A »).
- **« J. Nom » dans un compte rendu (P2-1321)** : dans un texte qui porte un titre de compte rendu, « J. Nom » est
  masqué en puce, en ligne ou en cellule sous « Présents », « Excusés » ou « Relevé de décisions », derrière un rôle
  d'une liste fermée (« Trésorier : »), « Responsable : » ou « → ». Restent comme avant : la discussion (« Selon
  J. Nom », initiale lisible), une liste sans titre, un autre rôle, et sous un relevé une liste qui commence par
  « A. » puis « B. », lue comme une liste lettrée.
- **Nom derrière une initiale ou « les »** : derrière « les », en clair ; derrière une initiale, masqué après un mot
  introducteur ou devant certains verbes seulement (P2-900, P2-957). Depuis P2-1810, « envers » est un de ces mots
  (« Colère envers J. Zelgof ») ; derrière lui, « Personnel », « Soignants », « Aidants », « Collègues », « Voisins »,
  « Résidents » restent lisibles (une personne qui porterait un de ces noms n'est pas masquée par cette tournure), et un
  autre mot à majuscule est **masqué à tort** (« envers A. Peau »). « J. Nom » en tête de ligne reste en clair : aucune
  règle essayée ne le sépare d'une rubrique (`agent/specs/P2-1780.md`). L'étiquette « Nom : » seule
  (P2-899) et le métier devant le nom (P2-901) sont corrigés sur ces mêmes phrases. Depuis P2-1028, « À. » n'est pas lu comme une
  initiale devant quelques mots courants (« SEMAINE », « BILAN », liste fermée) : une personne qui porterait un de ces
  mots pour nom, écrite « à À. Bilan », reste en clair. Voir les [formes encore en clair](#formes-encore-en-clair-mesurées-le-22-décembre-2026-p2-905).
- **Prénom absent de la liste écrite d'Écluse** (« Solène », « Josiane ») : dans « Allard
  Solène », « Allard » reste en clair (`Allard [NOM_1]`) ; « Solène Allard est venue. Vu Allard hier. » est masqué
  deux fois (`[NOM_1] est venue. Vu [NOM_1.2] hier.`) ; « SOLÈNE DUPRÉ » reste en clair ; dans « solène dupré est
  venue. », « dupré » reste en clair (`[NOM_1] dupré est venue.`) ; « Solène Dupré est venue. » est masqué
  (rejoué le 26 décembre 2026). Voir
  [§ 5.4](#54-portée-du-rattrapage-des-mentions-partielles).
- **Nom interpellé** (P2-1797) : « Durand, tu peux venir ? », « Vorlinet c'est bon » sont masqués. Restent en clair :
  le nom en minuscules, un nom qui est aussi un mot courant (« Petit, tu peux »), une autre tournure (« Durand vous
  pouvez », « Durand, merci »), et les autres mentions du même nom, dans le texte comme dans un `Dossier`. **Masqué à
  tort** : un mot d'ouverture à majuscule absent des listes fermées et du vocabulaire courant, devant ces mêmes
  tournures (« Extra, tu peux venir ? »), une commune (« Vesoul, tu peux venir ? » : c'est aussi un nom de famille)
  et de même un service, un matériel, un médicament, un logiciel ou un sigle. Les approbations de la liste
  (P2-1818), toutes absentes des noms et des prénoms de l'Insee, accents ôtés, restent lisibles. « Validé », « Excellent »,
  « Magnifique », « Splendide » et « Idem » sont attestés : ils restent masqués.
- **Prénom seul en tête de phrase, ou prénom et patronyme en capitales** : un prénom absent de la liste écrite est
  masqué seul au milieu d'une phrase (P2-1009), mais pas en tête de phrase ou de ligne (« Josiane est à peser »),
  ni en minuscules, ni en capitales, ni derrière « le, la, les, des, du ». « Vu SOIZIC LEFLOCH » reste en clair.
  En contrepartie, un nom de salle, de logiciel ou de commune qui est aussi un prénom est masqué à tort. Voir
  [les trois formes de P2-988](#prénom-rare-en-capitales-adverbe-prénom-seul-p2-988-p2-994).
- **Prénom en tête de ligne devant un horaire ou un poste** (P2-1683) : « Ylan de nuit », « Ylan 14h : », « Ylan à
  7h30 », « Ylan jusqu'à 21h » sont masqués quand le prénom est dans la table de l'Insee (`Ecluse.redact`, mesure
  P2-1662 : 68 prénoms en clair sur 200 avant, 8 après, tous hors de la table). Restent en clair : les autres suites
  (« a mal dormi »), un prénom qui est aussi un mot, un jour abrégé (« Sam », « Ven ») ou un mot d'écrit de travail
  (« Sondes », « Remise », « Gala », « Line »), et un horaire à la ligne suivante. Coût : un mot à majuscule qui est aussi
  un prénom, hors de ces listes, est masqué devant une heure (commune, salle, logiciel).
- **Prénom seul sur la dernière ligne** (P2-1448) : masqué quand il est dans la table intégrée des prénoms de l'Insee
  (20 naissances au moins). Un diminutif ou un prénom plus rare reste en clair. À l'inverse, un mot qui est aussi un
  prénom est masqué à tort à cette place : « Noël », « Santé », « Parfait », « Paris », « Victoire » (14 sur 200
  dernières lignes ordinaires essayées, avant d'écarter les mois, qui restent lisibles : « Planning⏎Avril »).
  Sous une ligne faite d'un seul mot en capitales (« ALLARD⏎Timéo ») ou en sigle connu (« IDE »), rien ne change.
- **Identifiants hors liste** : IBAN hors espace SEPA (les IBAN de 38 pays
  le sont depuis P2-62), secrets sans préfixe connu ni libellé, autres identifiants professionnels, numéro INS lui-même. Voir
  [§ 2](#2-identifiants-non-couverts).
- **Numéro ou date lus avec une lettre à la place d'un chiffre** (« O » pour 0, « l »
  ou « I » pour 1, fréquent après un OCR) : masqués dans les formes les plus
  courantes seulement. Restent en clair, par exemple, un téléphone sans mot qui
  l'annonce, derrière « Port. » ou « Personne de confiance », à la ligne sous
  « Téléphone » ou dans une colonne de tableau, et un SIRET. Relire à la main tout
  texte issu d'un OCR avant de l'envoyer. Voir
  [§ 2](#numéro-écrit-avec-une-lettre-à-la-place-dun-chiffre--téléphone-date-de-naissance-finess-rpps-siren-p2-824-p2-827).
- **Nom lu dans un tableau** : repris seul plus loin dans le même document (« Vu Allard hier. »),
  il est masqué (P2-845). Il peut rester en clair avec une seule case « Nom Prénom » (6,5 à 13,5 %
  des documents mesurés), dans le document suivant du même dossier quand il y est écrit tout en
  minuscules ou se lit aussi comme un mot (P2-1242), ou pour une partie d'un nom composé. À l'inverse, une colonne « Nom » qui ne contient pas des personnes (médicaments,
  inventaire) fait masquer ces mots partout dans le document. Voir
  [§ 5.4](#54-portée-du-rattrapage-des-mentions-partielles).
- **En-têtes de colonne soudés** (P2-1045, P2-1065) : « nom » ou « prénom » joint à un mot de
  personne d'une liste fermée (abonné, client, salarié, patient, résident, usager, titulaire,
  contact, adhérent, élève, employé, bénéficiaire, aidant, locataire ; « Nom_Abonné », « Nom du
  client ») désigne des personnes. Un mot hors de la liste n'est pas reconnu
  (« Nom_Fournisseur », « Nom du fournisseur ») : la colonne reste en clair, 50 cellules sur
  50 (25 décembre 2026). Une colonne « Nom client » qui liste des entreprises
  les fait masquer aussi.
- **Mots ou nombres masqués en trop** : « Il » ou « l' » après certains numéros
  étrangers ou après « né le » sans année ; des séries de mesures de soin ou des
  numéros de chambres pris pour un numéro FINESS ; des listes de mesures de soin
  dictées en lettres, sans mot entre les nombres, masquées en « identifiant » ou
  en « NIR » ([détail](#identifiants-dictés-en-toutes-lettres-p2-267)). Le texte reçu par l'IA perd alors
  de l'information. Voir
  [§ 5.4](#coûts-acceptés-des-numéros-relus-comme-après-un-ocr-p2-826-p2-837).
- **Dates d'événement** (admission, rendez-vous, échéance, colonne « Date » nue
  d'un tableau) : en clair par défaut, par choix (un masquage étendu, éteint par défaut et
  incomplet, existe : [§ 6](#masquage-étendu-en-option--dates-et-heures-p2-1023)) ; dans une petite structure, elles peuvent
  aider à ré-identifier une personne. Voir
  [5.2.12](#5212-relecture-indépendante--sur-masquages-coûts-et-fuites) (colonne « Date » nue, P2-473).
- **Sigle d'établissement suivi d'un jour ou d'un qualificatif** (« CMP Lundi »), **commune
  homonyme d'un mot courant** : en clair ou masqués à tort, mesurés. Un établissement écrit
  sans sigle (« le foyer Les Tilleuls », « la clinique des Cerisiers ») est masqué depuis P2-487
  (mesuré : 0 mot distinctif en clair sur 210 textes, P2-626). Voir
  [fusions des 9 et 10 décembre](#fusions-des-9-et-10-décembre-2026--ce-qui-reste-en-clair-p2-491-décision-95).
- **Lieux isolés, professions, pathologies fréquentes** : en clair par défaut (communes et
  pays se masquent en option, avec des manques et des masquages à tort :
  [§ 6](#masquage-étendu-en-option--communes-et-pays-p2-1024)) ; pour les pathologies, seules
  les maladies rares d'un catalogue fourni sont masquées. Voir
  [§ 3](#3-lieux-et-quasi-identifiants).
- **Textes en minuscules ou en capitales** : fiabilité moindre. Voir
  [5.2.4](#524-casse--minuscules-capitales-casse-de-phrase).
- **Numéros étrangers, adresses sans code postal, courriels obfusqués** :
  couverture partielle. Voir [5.2.7](#527-téléphones-noms-de-naissance-titres-et-particules), [5.2.9](#529-adresses-sans-code-postal-identifiants-étiquetés-iban-téléphones-étrangers) et
  [§ 1](#1-deux-familles-de-détecteurs-deux-niveaux-de-confiance).
- **Valeur coupée par la mise en forme** (fin de ligne, tableau) : couverte
  seulement dans les cas listés. Une adresse coupée au milieu d'un nom de voie de
  plusieurs mots, ou suivie d'une ligne vide avant la ville, reste en partie en clair. Un nom coupé entre prénom et patronyme et
  « clinique⏎Saint-X » partent aussi en clair. Voir [5.2.1](#521-coupures-de-ligne--adresses-et-établissements),
  [5.2.6](#526-identifiants-coupés-dates-et-étiquettes-de-champ) et les
  [formes encore en clair](#formes-encore-en-clair-mesurées-le-22-décembre-2026-p2-905).
- **Sur-masquage** : en cas de doute, Écluse masque. C'est un choix. Voir
  [§ 5.1](#51-faux-positifs-assumés).

### Fuites résiduelles

- **Pas de garantie d'anonymat.** L'estimation de ré-identification est un
  rapport ; son rappel est limité ; « aucun quasi-identifiant détecté » n'est
  pas « risque faible ». Voir [§ 7](#7-estimation-de-ré-identification-ecluse_reid-ecluse_reference).
- **Refuser une détection dans l'aperçu envoie la valeur en clair.** Voir
  [§ 6](#6-hors-périmètre-v0).
- **Un secret déjà envoyé ailleurs** n'est pas rendu inoffensif : il faut le
  révoquer. Voir [§ 2](#2-identifiants-non-couverts).
- **Ce qui sort à côté du texte** (`toString`, erreurs, trace d'audit) :
  neutralisé pour les objets listés. Voir [§ 7](#ce-qui-sort-à-côté-du-texte--tostring-messages-derreur-et-trace-daudit-p2-169-p2-170-p2-172).
- **Généralisation** : jamais automatique, irréversible quand l'application
  l'applique. Voir [§ 7](#généralisation-appliquée-p2-91-p2-92).
- **Journal d'audit** : pas une signature ; une troncature en fin de journal
  n'est pas détectée. Voir [§ 8](#8-journal-daudit-ecluse_audit-v0).

### Restauration

- **Une graphie par jeton** : chaque écriture distincte d'un nom reçoit son
  propre jeton (`[NOM_1]`, `[NOM_1.2]`), donc la restauration est exacte
  (P2-400). Limite restante : une variante que le LLM invente est restaurée par
  l'écriture principale et signalée. Voir [§ 5.3](#53-cohérence-des-pseudonymes-et-fidélité-de-la-restauration).
- **Deux personnes de même patronyme**, de même sexe ou sans civilité : peuvent partager un
  numéro (`[NOM_1]`, `[NOM_1.2]`), et l'IA croit à une seule personne. Au sas,
  c'est aussi le cas de deux personnes de mêmes prénom et nom écrites
  différemment d'un message à l'autre, dont au moins une sans civilité (« Mme
  Julie Zorbel », puis une autre « Julie Zorbel ») : aucune valeur ne fuit et
  chaque jeton se restaure sur sa propre écriture. Voir
  [§ 5.3](#53-cohérence-des-pseudonymes-et-fidélité-de-la-restauration).
- **Jeton déformé par le LLM** : seules certaines déformations sont restaurées.
  Voir [§ 5.3](#53-cohérence-des-pseudonymes-et-fidélité-de-la-restauration).
  Sont aussi **signalés sans être restaurés** (P2-1459) : `[NOM.1]`, `[NOM n°1]`,
  `[NOM–1]`, `[NOM/1]`, `[NOM, 1]`, `[NOM_]`, `[NOM…]` et un jeton coupé net
  (`[NOM_`, `[NOM`), libellés en capitales seulement. De même pour un jeton
  mis au pluriel ou groupé (P2-1694) : `[NOM_1s]` et `[NOMS_1 et 2]`, où seul
  le premier numéro est rapporté. **Pas signalés** : un groupe de trois ou plus
  (`[NOMS_1, 2 et 3]`), `[NOMS_1 ou 2]`, `[NOM_1S]`, un jeton coupé après le libellé puis suivi d'un mot, d'un chiffre ou d'une
  ponctuation (« [NOM a dit ») ; un crochet refermé plus loin sur la même ligne.
- **Jeton recopié d'un autre dossier** (mesure P2-635 : 658 cas sur 680
  restaurés avec la valeur d'une autre personne, sans signal). Option
  `Dossier(numerotationDecalee: Random)` (P2-652) : les jetons d'un dossier
  partent d'un décalage tiré dans [1000, 9000] (`[NOM_4817]`), donc un jeton
  étranger est absent de la table et signalé. **Désactivée par défaut** ; la
  démo l'active. Protection **probabiliste** (collision de l'ordre de n / 8 000
  pour n jetons du type), non une garantie ; mesurée sur le banc P2-635 : 658 →
  0 « fausse_valeur » (corpus de référence, graine 42, `Ecluse.restore` et
  `restoreAvecRapport`), pas mesurée avec un vrai LLM (un numéro à quatre
  chiffres peut être réécrit : la forme altérée est alors signalée, pas
  restaurée). Un décalage stable permet au fournisseur du LLM de relier les
  requêtes d'un même dossier. Au plus 999 identités distinctes par type et par
  dossier (`NumerotationEpuiseeException` au-delà). Ne protège pas d'un mélange
  à l'intérieur d'un même dossier.
- **Sas Claude Code (`bin/sas.dart`) : jetons d'avant une expiration ou un
  redémarrage.** Après expiration (60 min), fermeture ou éviction d'une
  session, sa table est effacée mais ses derniers numéros sont gardés : la
  session rouverte continue sa numérotation, un numéro déjà donné à Claude
  n'est jamais réattribué dans le même processus (garantie). Après un
  **redémarrage** du sas, tout est perdu, numéros compris : chaque session part
  alors d'un décalage tiré au hasard dans [1000, 9000] (`Random.secure()`,
  principe de P2-652). Protection **probabiliste** : si la session d'avant a
  reçu n jetons d'un type et celle d'après m, leurs plages de numéros se
  recouvrent avec une probabilité d'au plus (n + m − 1) / 8 001 pour ce type
  (deux décalages indépendants et uniformes sur 8 001 valeurs), à additionner
  sur les types : 0,24 % pour n = m = 10, 1,2 % pour n = m = 50. Un
  recouvrement ne fait de mal que si Claude cite un ancien jeton tombé dans la
  plage nouvelle : il est alors restauré avec la valeur d'une autre personne,
  sans signal. Le mod refuse en revanche toute écriture de fichier dont un
  jeton n'est plus restaurable, ou est déformé au point que le moteur ne le
  restaure pas (`[NOM-1]`, `[nom-1]`, `NOM_1` sans crochets, `[NOM 99]` sans
  valeur) ; `\[NOM_1\]`, `[nom_1]` ou `[ NOM_1 ]` sont restaurés. Limites :
  `nom_1` ou `[nom_1` en minuscules et sans crochet fermant n'est pas signalé
  (c'est un nom de variable ordinaire) ; à l'inverse, un fichier qui contient
  vraiment `NOM_1`, `EMAIL_1` ou `[nom-1]` ne peut pas être réécrit par Claude
  (refus à tort, jamais un jeton écrit), et un indice de code `t[nom_1]` écrit
  par Claude est lu comme le jeton `[NOM_1]` s'il existe dans la session. Les numéros gardés le sont par identifiant de
  session, sans plafond, pour la durée du processus.
- **Table de correspondance** : en mémoire, non chiffrée, non conservée. Voir
  [§ 5.3](#53-cohérence-des-pseudonymes-et-fidélité-de-la-restauration).
- **Sas Claude Code : mémoire de détection par session** (P2-1313). Chaque
  session garde un `Dossier`, qui apprend aussi un nom lu seul par son contexte
  (« que Zebesque a chuté », « Nom : Kowalski ») ; les numéros restent ceux de la
  session. Depuis P2-1564, une écriture nouvelle du même nom complet (« Julie
  Zorbel » après « Mme Julie Zorbel ») garde le numéro de la personne ; une
  mention partielle (« Mme Zorbel ») en reçoit toujours un autre. Mesure (`SasStore.redact`, 100 échanges inventés de dix messages,
  P2-1306) : noms en clair de 332 à 84 (patronymes inventés), de 316 à 86
  (Insee), de 313 à 141 (les 400 plus fréquents). Restent en clair : un prénom
  absent des listes et un nom jamais masqué ; un nom appris par le seul dossier
  puis récrit **tout en minuscules**, ou refusé comme patronyme (sigle) : le
  dossier masquerait « un petit pain » après « Mme Petit », ces ajouts sont donc
  abandonnés. Un mot pris à tort pour un nom est appris comme un nom (P2-1291).
  Le texte est alors lu deux fois.
- **`Dossier` : prénom repris en minuscules** (P2-1382). Le prénom d'un nom déjà
  masqué dans le dossier est repris dans les pièces suivantes écrit **tout en
  minuscules** (« julie a mal dormi »), s'il figure au gazetteer des prénoms
  d'Écluse. Restent en clair : un prénom hors de cette liste (« max ») ; un
  prénom qui est aussi un mot (« claire », « marc ») hors civilité ou verbe de
  personne ; vingt-neuf prénoms qui sont des fleurs, des pierres ou des
  adjectifs (« iris », « jade », « victoire »), jamais repris. Mesure
  (`Ecluse.redact` avec `Dossier`, 200 reprises inventées, graine 1382) : 160 en
  clair avant, 14 après (« marc » et « claire » seuls). Coût : un prénom hors de
  cette liste d'exclusion mais employé comme mot (« un tom de fromage » après
  « Tom ») est masqué à tort dans la suite du dossier.
- **Sas Claude Code : patronyme déjà masqué qui revient seul.** Les mots des
  noms masqués dans une session (patronymes **et prénoms**, en tout ordre, nom
  composé en entier et par parties, tiret insécable compris ; particule élidée
  détachée, apostrophe droite ou typographique : « d'Artigues » retient
  « Artigues » ; ni civilité ni titre en aucune casse (« Mgr » et « Abbé »
  compris), ni particule (« Dos », « El »…), ni initiale ; ponctuation collée
  retirée : « Kowalski, Paul », « (née Kowalski) » ; nom de fichier découpé :
  « Bilan_Paul_Kowalski.pdf ») sont retenus comme patronymes connus (P2-243) jusqu'à
  l'effacement de la table : « Kowalski » seul est masqué après
  « M. Kowalski », « KOWALSKI Paul », « Mr Kowalski », « DR KOWALSKI » ou
  « Mme Martin née Kowalski ». Limites : il reçoit un jeton **distinct** du nom complet ;
  un **patronyme** retenu écrit **tout en minuscules** est repris aussi, même s'il se
  lit comme un mot (P2-1605, choix du mainteneur) : « un [NOM_2] pain » après
  « M. Petit ». Coût mesuré : 201 mots ordinaires masqués sur 200 phrases écrites
  pour le cas (chacune contient le mot homonyme, celles de P2-1553), contre 46 mots
  sur 45 phrases avant ; 0 nom en clair sur 200 mentions en minuscules (P2-1566), 152 avant.
  Chemin `SasStore.redact`, aucun tirage ; ce n'est pas un taux sur du texte réel,
  et le mot masqué se restaure. Un sigle clinique tapé en minuscules (« eva »,
  « ide », « gir ») reste lisible, même homonyme d'un patronyme : ce patronyme
  écrit en minuscules part alors en clair, sauf devant ou derrière les formes que
  la bibliothèque reprend. Une étiquette de formulaire homonyme (« chambre »,
  « service », « lit ») est masquée après « M. Paul Chambre », sa donnée reste.
  Un nom à particule ne
  masque que son dernier mot (« de La [NOM_3] ») ; un prénom ou un patronyme
  qui est aussi un mot courant est masqué partout où il s'écrit avec une
  majuscule pendant la session : « Petit déjeuner » après « M. Petit ». **Coût
  mesuré et accepté** (décision du mainteneur, 22 décembre 2026) : 265 sur 265
  documents de leurre masqués à tort (corpus `patronymes_leurres`, graine 42 ;
  0 sur 265 avant), le même coût que le rattrapage d'un `Dossier` (§ 5.4).
  Sur les corpus de dossiers dont toutes les personnes sont annotées, aucune
  détection hors annotation en plus (11 sur environ 600 au corpus réaliste,
  avant comme après) ; sur les 390 documents (des 400 du corpus) qui
  contiennent un prénom « faux ami » en mot entier, écrit avec une majuscule
  après une personne de ce prénom, les 390 ont une entité `nom`, avant comme
  après (le prénom capitalisé était déjà masqué seul).
  Seule une mention **complète** est retenue : civilité ou titre dans le nom
  masqué, deux mots de nom au moins, ou, juste avant le nom sur la même ligne,
  une civilité ou un titre à majuscule (« DR ») ou « né », « née »,
  « épouse », « ép. », « veuve ». Hors de ces formes, le nom est masqué là où il
  est détecté mais n'est pas retenu : titre en minuscules (« le docteur
  Kowalski »), saut de ligne après le titre, « née : », « divorcée », « nom de
  jeune fille », « la famille Kowalski », « Mmes Martin et Kowalski ». Dans un
  nom de fichier, un mot de document en tête que la liste du détecteur ne
  connaît pas (« Entretien_Paul_Kowalski.pdf ») est retenu et masqué ensuite.
  Un patronyme identique à une particule (« Mme Lan Do », « M. Paul Ben ») n'est
  pas retenu : il passe en clair s'il revient seul (« contact: Do »).
  Un mot détecté seul sans ce contexte,
  parfois un faux positif (« Contact » en tête de ligne), n'est pas propagé. Derrière une
  étiquette, deux cas (rejoué le 26 décembre 2026) : « Nom : Kowalski » en début de ligne, sans rien après,
  est masqué, et « contact: Kowalski » l'est aussi, dans le même texte sous le même jeton, dans la pièce
  suivante d'un `Dossier` sous un autre numéro ; « Le Nom : Kowalski est là. », « Nom : Kowalski est là. » et
  « Salarié : Kowalski » donnés seuls ne sont pas détectés : le nom reste en clair (étiquette ambiguë, P2-36,
  § 5.2.5), et « contact: Kowalski » dans la pièce suivante d'un `Dossier` aussi. « Patient : » et
  « Résident : » suivis d'une valeur qui remplit le champ sont lus depuis
  P2-1252 (ci-dessous). Mesure :
  `bench/mesure_sas_session.dart`.
- **Dossier** : sans lui, les jetons changent d'un document à l'autre ; avec
  lui, une mention partielle peut recevoir un nouveau numéro, et un nom écrit
  seul ou avec sa seule civilité en reçoit toujours un nouveau, même écrit à
  l'identique (règle par défaut). Voir
  [§ 5.3](#53-cohérence-des-pseudonymes-et-fidélité-de-la-restauration) et [§ 5.5](#55-coût-dun-dossier-volumineux).

### Carte du § 5.2 (entités coupées ou mal formées)

Chaque sous-section du détail est citée ici ; les paragraphes qu'elle
contient sont couverts par ce renvoi.

- [5.2.1](#521-coupures-de-ligne--adresses-et-établissements) coupures de ligne ; [5.2.2](#522-noms-sans-civilité-et-titres) noms sans civilité ;
  [5.2.3](#523-caractères-invisibles-et-accents-décomposés) caractères invisibles ; [5.2.4](#524-casse--minuscules-capitales-casse-de-phrase) casse.
- [5.2.5](#525-variantes-décriture--noms-dates-civilités-voies-cedex) variantes d'écriture ; [5.2.6](#526-identifiants-coupés-dates-et-étiquettes-de-champ) identifiants coupés ;
  [5.2.7](#527-téléphones-noms-de-naissance-titres-et-particules) téléphones et titres ; [5.2.8](#528-types-de-voie-balisage-courriels-signatures-rôles) voies, signatures.
- [5.2.9](#529-adresses-sans-code-postal-identifiants-étiquetés-iban-téléphones-étrangers) adresses sans code postal, IBAN ;
  [5.2.10](#5210-tableaux-formats-structurés-et-coût-de-calcul) tableaux et coût ; [5.2.11](#5211-prénoms-civilités-au-pluriel-chemins-noms-coupés) prénoms et chemins ;
  [5.2.12](#5212-relecture-indépendante--sur-masquages-coûts-et-fuites) relecture indépendante.
- Les sections [5.1](#51-faux-positifs-assumés) à [5.5](#55-coût-dun-dossier-volumineux), [§ 6](#6-hors-périmètre-v0) à
  [§ 8](#8-journal-daudit-ecluse_audit-v0) sont citées plus haut.
- Les dix lignes qui suivent (« L'essentiel ») restent telles quelles : elles
  font partie du détail.

---

## L'essentiel en dix lignes

1. **Deux niveaux de confiance.** Un `[NIR_1]` masqué est une quasi-certitude
   (clé de contrôle vérifiée) ; un `[NOM_1]` masqué est une estimation
   (heuristique v0).
2. **Non détectés** : les IBAN hors espace SEPA (les IBAN de 38 pays
   sont détectés depuis P2-62, § 2), les secrets sans préfixe
   reconnaissable ni libellé (un mot de passe écrit seul, voir § 2), les identifiants ADELI
   **sans le mot « ADELI » accolé** (à clé valide ils sont masqués mais sous
   l'étiquette FINESS ; à clé invalide ou corses, ils ne sont pas détectés),
   les lieux isolés sans structure d'adresse (« reçu à Nantes »).
3. **Fichiers** : `.txt`, `.md`, `.csv`, `.tsv`, `.json`, `.html`/`.htm` et
   `.xml` (lus comme du texte brut, UTF-8 strict, P2-67) et `.pdf` **à texte
   natif** sont lus par défaut ; `.docx` et `.odt` seulement si l'application
   les **active** (P2-780, voir § 4). Les images, les scans, les PDF-image et le manuscrit
   sont **refusés explicitement** — jamais lus à moitié. Les en-têtes, pieds de page, notes et commentaires de
   `.docx`/`.odt` ne sont pas lus (avertissement `ignored_parts`).
4. **Sur-masquage possible** : en cas de doute, Écluse masque. Un mot
   capitalisé adjacent à un prénom connu, ou un SIREN pris pour un FINESS,
   peuvent être masqués à tort. C'est un choix, pas un défaut. À l'inverse,
   depuis P2-343 (décision du 30 novembre 2026, point 24), la civilité de
   genre (Monsieur, Mme) est masquée avec le nom, donc le genre ne part plus
   au LLM ; le titre professionnel (Dr, Pr, Me, Mgr, Prof.) reste **en clair**,
   hors du masque : la profession reste visible (voir § 5.2.2).
5. **Plus d'entorse à la fidélité pour les noms** (P2-400) : quand une même
   personne est nommée de deux façons, chaque écriture reçoit son jeton
   (`[NOM_1]`, `[NOM_1.2]`) et la restauration rend le texte d'origine.
   Avant P2-400, la re-mention était harmonisée sur la forme la plus
   complète (mesure P2-394 : 301 documents sur 360 restaurés faux).
6. **Hors périmètre v0** : dictée vocale. Mesure sur texte dicté synthétique : [Texte dicté](#texte-dicté--ce-que-la-mesure-p2-768-chiffre-p2-770-décision-194). Le journal d'audit (`ecluse_audit`,
   § 8) se branche **en option** sur `Ecluse.redact` (`journal:`, P2-96) ;
   sans journal, rien n'est tracé. L'estimation de ré-identification produit
   un rapport **en option** (`riskReference:`, P2-04) avec des suggestions de
   généralisation (P2-91) ; la généralisation n'est appliquée que si
   l'application appelle `appliquerGeneralisations` (P2-92). Limites au § 7.
7. **Pathologies : seules les maladies rares sont masquées, aucune n'est
   comptée.** Avec le catalogue Orphanet passé en `maladiesRares:` (P2-143),
   une maladie rare rattachée à une personne (« atteinte de la maladie de
   Huntington ») devient `[MALADIE_RARE_1]`, restaurable. Sans ce catalogue,
   rien n'est masqué. Les pathologies fréquentes **restent en clair** :
   le rapport de risque les liste, elles n'entrent pas dans l'estimation
   (§ 3), et une généralisation est proposée, appliquée seulement sur
   demande. Une maladie rare citée sous un nom très long ou absent du
   catalogue part en clair, comme une maladie rare non rattachée dans un
   texte où aucun nom de personne n'est détecté. La table des pathologies fréquentes a été
   validée cliniquement par le mainteneur (P2-110).
8. **Textes tout en minuscules, tout en capitales ou en casse de phrase**
   (majuscule en début de phrase seulement) : des détecteurs
   dédiés rattrapent noms, adresses et établissements, avec une fiabilité
   moindre qu'en casse ordinaire ; un texte sans majuscule produit un
   avertissement (§ 5).

Le détail de chaque point suit.

---

## 1. Deux familles de détecteurs, deux niveaux de confiance

**Validation structurelle** (NIR, RPPS, IBAN, FINESS) : chaque candidat est
vérifié par sa clé de contrôle (mod 97, Luhn, ISO 7064). Un candidat
syntaxiquement plausible mais à clé invalide est rejeté. Le taux de faux
positifs est proche de zéro, et un identifiant détecté est presque toujours
réel.

> **Exception FINESS.** Contrairement au NIR, au RPPS et à l'IBAN dont la
> structure est unique, le FINESS partage la sienne avec le SIREN
> (identifiant d'entreprise : 9 chiffres, même clé Luhn). La validation
> structurelle **ne peut pas** les distinguer. En l'absence du mot-clé
> « FINESS » à proximité, un SIREN peut donc être masqué par précaution —
> sur-masquage d'un identifiant d'organisation, jamais une fuite.
> **SIREN nommé (P2-248).** Quand le texte appelle le nombre « SIREN » ou
> « SIRET » (fenêtre de 40 caractères avant ou après), l'entité est de type
> `siren` (jeton `[SIREN_n]`), toujours masquée : le SIREN d'un entrepreneur
> individuel désigne une personne. Si le mot « FINESS » est aussi dans la
> fenêtre, c'est le mot le plus **proche** du nombre qui décide (à égalité, le
> FINESS ; P2-346, avant : le FINESS l'emportait toujours). Les mots « RCS »,
> « Kbis », « registre du commerce », « société » et « entreprise » nomment aussi
> un SIREN (P2-346). Un SIREN écrit sans aucun de ces mots (« numéro
> d'identification 732 829 320 ») reste lu comme FINESS à confiance 0,5, et un
> vrai FINESS voisin d'un de ces mots sans le mot « FINESS » est typé `siren` :
> dans tous les cas le nombre est masqué, seule l'étiquette change.

**Heuristiques v0** (nom, adresse, date de naissance, téléphone, email,
établissement) : aucune structure vérifiable n'existe pour ces types. La
détection repose sur des motifs et du contexte (civilité, prénom connu,
mot-clé de voie ou d'établissement), pas sur une clé de contrôle. Ce sont
des approximations volontairement prudentes (« en cas de doute, on masque »),
pas des preuves. Un modèle NER local (un seul candidat mesuré) a été **écarté**
par le STOP de P2-90 (`DECISIONS.md` : gain de 3,3 points contre 5 exigés sur
l'adversarial, **46,5 % des documents témoins avec une détection** contre un seuil
de 1 %, taille de 445 Mo contre 300) ; le chantier est **gelé**, rouvrable sur demande
d'un client ou avec un candidat nouveau. Ces heuristiques restent, tant qu'il n'est
pas rouvert, la seule détection des noms et adresses. Les mentions « NER de la
phase 2 » plus bas désignent des angles morts sans solution prévue à ce jour.

**Email.** Détectés : adresse standard, sous-adressage (`+tag`),
sous-domaines, TLD longs, majuscules, et les obfuscations entre crochets ou
parenthèses `[at]`, `(at)`, `[arobase]`, `(arobase)` suivies d'un domaine.
**Non détectés** : `jean at example.fr` et `jean arobase example.fr` en
clair (trop proche du texte courant), `[dot]`/`(point)` à la place du point,
adresses avec caractères accentués dans la partie locale : le courriel commence
après la dernière lettre accentuée, et ce qui précède reste en clair
(`léa.morel@exemple.fr` → `lé[EMAIL_1]`, P2-369 → P2-376 abandonnée le 5 décembre
2026 après trois reprises : élargir la partie locale faisait perdre l'adresse,
l'établissement, l'IBAN ou le secret voisin, décision 45),
domaines internationalisés (IDN), et toute adresse coupée par un saut de
ligne ou un trait d'union de césure.

**Fichiers : contenus non lus.** Quand l'application les active (§ 4), `.docx`
et `.odt` ne sont lus que dans leur corps (`word/document.xml`, `content.xml`).
Les **en-têtes, pieds de page,
notes de bas de page et de fin, commentaires, SmartArt, graphiques, équations,
contenu importé** (docx) et les **en-têtes et
pieds de page** (odt) ne sont ni extraits ni masqués ; quand ils contiennent
du texte, l'ingestion le signale par l'avertissement `ignored_parts`. Un
document dont l'espace de noms XML utilise un autre préfixe que `w:` /
`text:`, une section CDATA, une entité XML illisible ou un fichier texte avec
des caractères NUL (UTF-16 sans BOM) sont **refusés avec un motif**. Un
document sans aucun texte reçoit l'avertissement `empty`.
**Identifiant collé à un nombre.** Un NIR, un RPPS, un IBAN ou un FINESS
suivi ou précédé d'un nombre séparé par un simple blanc est détecté
(`NIR 1 85 05 78 006 084 91 12 ans`).

**Identifiant suivi d'une date, d'un âge ou d'un nombre (P2-174).** Témoin
`bench/generate_corpus_identifiant_suivi.py` : 4 800 documents synthétiques
(NIR, RPPS, IBAN, FINESS × date en chiffres, date en lettres, âge, quantité ×
espace, virgule, retour à la ligne), chemin **`Ecluse.redact`**. Avant P2-174,
**804 identifiants sur 4 800 n'étaient pas couverts** (17 %, une fuite) : un
identifiant à espacement irrégulier (espaces multiples, tabulation, espace
insécable) collé à un nombre voisin (NIR 202, IBAN 290), et un FINESS écrit
« 12 345 678 9 » suivi d'un nombre (312) ; c'était le reste laissé par
P1-19. S'y ajoutaient 55 FINESS masqués **comme RPPS** en avalant le jour de
la date ou l'âge (neuf chiffres et deux font onze, la clé de Luhn passe une
fois sur dix) : rien en clair, mais un type faux et une date abîmée. Après :
**1 identifiant non couvert, 2 documents en défaut** sur 4 800. Trois
changements, dans `ecluse_core` :

- un troisième passage de `DigitCompaction.candidates` sur un texte
  **régularisé** (chaque suite de blancs entre deux chiffres devient une
  espace au lieu de disparaître) : il lit un identifiant à blancs irréguliers
  comme s'il était écrit avec des espaces simples, sans souder le voisin ;
- un motif groupé « 12 345 678 9 » pour le FINESS (groupement strict 2-3-3-1,
  espace seule) ;
- un candidat qui finit au milieu d'une date en chiffres (« … 12/03/2024 »)
  est écarté ; un RPPS formé de neuf chiffres à clé de Luhn valide puis de
  deux chiffres l'était aussi **si la suite le prouvait** (nom de mois, « ans »),
  mais cette seconde garde est **retirée par P2-306** (voir ci-dessous).

**P2-306 (27 novembre 2026) : neuf chiffres de Luhn juste + deux chiffres + un
mois ou « ans » sont masqués en entier, sous le type RPPS.** La garde
`rpps_finess_date` écartait ce passage (il se lit comme un FINESS suivi du jour
d'une date) : mais la même forme est un RPPS écrit en deux groupes, et ses deux
derniers chiffres partaient en clair (mesure P2-303, sonde de 39 cas :
117 caractères sur 468 en clair ; **0 après**, 39 / 39 couverts, chemin
`Ecluse.redact`). Décision du mainteneur, « dans le doute, masquer ». **Coût**
(témoin « identifiant suivi », 4 800 documents, `Ecluse.redact`) : 40 FINESS de
plus sont masqués **comme RPPS** en avalant le jour de la date ou l'âge (2 → 42
types faux sur 4 800 ; 27 suivis d'un âge, 13 d'un nom de mois) ; rien en clair
de plus, la date est abîmée. Les autres témoins ne changent pas : prédictions
identiques octet pour octet sur 76 fichiers de prédictions du tableau de bord sur
77, 58 / 5 000 documents masqués à tort sur le témoin durci élargi avant comme
après, 0 / 5 600 (mots-nombres), 0 / 200 000 phrases sans personne. **Ce qui était
silencieux est signalé par P2-309** (ci-dessous) : un candidat dont les deux
derniers chiffres ouvrent une date complète en chiffres (« … 12/03/2024 ») est
écarté par `DigitCompaction` pour tous les détecteurs.

**Ce qui reste :**

- **Sans preuve, le RPPS garde tout.** Quand les onze chiffres d'un neuf
  chiffres suivi de deux chiffres passent la clé de Luhn (« 123456789 03
  séances » donne `[RPPS_1] séances`, sonde du 18 décembre 2026), rien ne dit
  que « 03 » n'est pas la fin d'un RPPS écrit en deux groupes : les onze
  chiffres sont masqués sous le type RPPS (sur-masquage et type faux,
  jamais une fuite). Si la clé est fausse (« 123456789 12 séances »), rien n'est
  masqué : ce n'est pas un RPPS. Aucun des 400 FINESS suivis d'une quantité du témoin n'y
  tombe ; le cas est tenu par un test unitaire.
- **Deux candidats qui se chevauchent en partie.** « 12 785 847 0 1250
  jours » : un bloc de onze chiffres à cheval sur la fin du FINESS et le
  nombre voisin passe Luhn, le résolveur de chevauchements garde le RPPS et
  les deux premiers chiffres du FINESS restent en clair (1 cas sur 4 800 ;
  c'était déjà le cas avant, quand le FINESS n'était pas détecté du tout).
  Masquer l'union de deux candidats qui se chevauchent serait la réponse ;
  ce n'est pas fait.
- **Un RPPS suivi d'un nombre peut passer pour un NIR** (onze chiffres et
  quatre font quinze ; clé valide par hasard) : 1 cas sur 4 800, tout masqué.
- **FINESS groupé suivi d'un nombre.** Un FINESS à clé de Luhn juste écrit
  « 13 753 556 3 » ou « 137 535 563 », suivi d'un code postal ou d'un
  nombre (« 312 jours »), est masqué en entier (P2-403, décision 61 ;
  `finess_333_suite_groupe_test.dart` pour le groupement 3-3-3, sonde du
  18 décembre 2026 pour les deux). D'autres groupements ne sont pas mesurés :
  le corpus ne les écrit pas.
- **Moteur seul** (`ecluse_core` sans `ecluse_redact`) : la fin d'un IBAN à
  blancs irréguliers coupé par un retour à la ligne peut être lue comme un
  RPPS (1 faux positif de plus sur le corpus structurel à 90 colonnes : 2 →
  3). Par `Ecluse.redact`, qui recolle la ligne, l'IBAN est lu en entier
  (778 / 778 ; 826 / 826 depuis l'annotation des IBAN à clé fausse le
  22 novembre).

**NIR et IBAN : variantes de forme.** Le NIR est reconnu avec un mois de
naissance fictif (`00`, `20` à `42`, `50` à `99`, d'après la nomenclature
DGFiP citée par le mainteneur ; l'instruction INSEE n'a pas été lue) dès que
la clé de contrôle est valide, et avec les séparateurs espace, point, tiret,
barre oblique, tabulation, espace insécable et espaces typographiques (dont
l'espace fine U+2009). Les mois 13 à 19 et 43 à 49 restent rejetés. L'IBAN
accepte espace, tiret, point et barre oblique.
**Coupure de ligne** : un identifiant (NIR, IBAN, téléphone, date de naissance numérique) coupé par
un saut de ligne **entre deux groupes de chiffres** est détecté (P2-38), y compris après la lettre d'un
groupe (« 461K⏎4056 », « 2A⏎073 ») et quand la fin de ligne est bordée d'espaces insécables (P2-152) ;
une coupure au milieu d'un groupe ne l'est pas.
Ce recollage collait aussi deux lignes sans rapport : « Secteur 2⏎08h00
Quorvaux J. : … » laissait le nom en clair. Devant une heure ou un numéro de
ligne (« 08h00 », « 3. », « 212 : »), le texte est désormais lu **deux fois**,
lignes recollées puis séparées, et les deux masquages sont réunis (P2-1223) :
l'identifiant coupé reste masqué. **Coût** : un tel texte prend une lecture de
plus. **Reste en clair** : les formes que la ligne seule laisse déjà passer
(« 08h00 Quorvaux : … », « 08 h 00 Quorvaux J. »).
Même double lecture pour une ligne d'au plus 20 caractères, sans séparateur, sous une rangée de tableau (P2-1641 :
un pied de page « 1/2 » faisait partir en clair la date de la dernière case). **Restent en clair** : un pied de page de plus
de 20 caractères, ou qui porte lui-même un « ; », « | », « , » ou une tabulation.

## 2. Identifiants non couverts

- **Identifiants de client, de salarié, d'utilisateur ou de personne
  accompagnée** (P2-1013, P2-1050, P2-1058). Masqués derrière leur libellé
  (« ID de l’employé », « employee_id », « ID patient », « resident_id »,
  « ID du bénéficiaire », « ID du séjour », « matricule », « login »…).
  **Restent en clair** : une valeur sans aucun chiffre (sauf derrière « login »
  ou « nom d’utilisateur »), et un libellé d'une autre qualité (« ID du
  locataire », « ID élève »). Derrière un libellé de soin, une date, une heure
  ou un rang (« 1er », « 3ème ») n'est pas pris pour un identifiant : un
  identifiant de la forme « 12-03 » y reste donc en clair. **Masqué à tort** :
  un autre nombre d'au moins trois caractères écrit juste derrière le libellé
  (« ID séjour 2026 »).
- **Numéro fiscal, INE, étudiant, MSA et pension** (P2-1297). Masqués : cinq à
  quinze chiffres, groupés ou non, lettres de fin comprises, derrière « numéro »
  ou « n° » suivi de « fiscal », « INE », « étudiant », « MSA » ou « pension »,
  et derrière « INE », « identifiant fiscal » ou « identifiant national
  étudiant ». **Restent en clair** : la valeur sans libellé ou derrière « MSA : »
  ou « pension : » seuls, et une tournure où un autre mot sépare le libellé du
  numéro. **Masqué à tort** : un autre nombre d'au moins cinq chiffres écrit
  juste derrière (« Numéro étudiant 75001 »). Les longueurs réelles n'ont pas
  été vérifiées auprès des émetteurs.

- **NDA, ordonnance, accident du travail et carte Vitale** (P2-1298). Masqués :
  cinq chiffres au moins, derrière « NDA », ou derrière « numéro » ou « n° »
  joint à « ordonnance », « accident du travail », « AT » ou « carte Vitale »
  (« Carte Vitale n° »). **Restent en clair** : la valeur sans libellé, derrière
  « ordonnance : » ou « AT : » seuls, et une tournure où un autre mot sépare le
  libellé du numéro. **Masqué à tort** : un autre nombre d'au moins cinq
  chiffres écrit juste derrière (« NDA 75001 »). Les formats réels n'ont pas été
  vérifiés.

- **Contrat, bail, locataire, abonné, licence, casier et lecteur** (P2-1299).
  Masqués : cinq chiffres au moins (trois pour un casier), derrière « numéro »
  ou « n° » joint à l'un de ces mots. **Restent en clair** : la valeur sans
  libellé ou derrière « licence : », « casier : » seuls, et un numéro de moins
  de cinq chiffres (casier : de moins de trois). **Masqué à tort** : un autre
  nombre assez long écrit juste derrière (« Contrat n° 75001 salariés »).
- **Passeport écrit par groupes** (P2-1408). Masqué : deux chiffres, deux
  lettres, cinq chiffres, collés, ou séparés par deux blancs ou deux traits
  d'union (un seul séparateur, ou deux différents : forme générale, comme avant),
  derrière « passeport », « passport » ou un autre libellé de pièce. **La forme
  est supposée.** **Restent en clair** : la même forme sans étiquette, écrite
  avec des points entre les trois parties, ou groupée autrement. **Masqué à
  tort** : derrière ces libellés, « nombre à deux chiffres, mot de deux lettres,
  nombre à cinq chiffres » (« 12 ou 13000 », « 25 BP 10000 ») ; derrière
  « carte » ou « CB », des nombres pointés en groupes de quatre
  (« carte 2023.2024.2025.2026 »).
- **Titre et carte de séjour** (P2-1409). Masqués (`[PIECE_IDENTITE_n]`) : un
  numéro de six signes au moins derrière « titre de séjour » ou « carte de
  séjour ». **Le format est supposé** (dix chiffres, ou deux lettres et sept
  chiffres) : il n'a été vérifié contre aucune source officielle. **Restent en
  clair** : le numéro sans libellé, derrière « récépissé », « visa » ou « carte
  de résident », ou séparé du libellé par une phrase sans « : » ni « est ».
  **Masqué à tort** : un autre nombre assez long écrit juste derrière le libellé.
  **Numéro étranger** (P2-1576) : « numéro étranger », « n° d’étranger » sont lus
  comme ces libellés ; un numéro de téléphone ou de commande écrit juste derrière
  est masqué lui aussi (`[PIECE_IDENTITE_n]` s'il n'a pas d'autre type).
- **Cartes bancaires** (P2-1007). Masqué : un numéro de 13 à 19 chiffres,
  collé ou en groupes (espaces, tirets), à préfixe d'un réseau connu et clé de
  Luhn juste ; à clé fausse, derrière « carte », « carte bancaire » ou « CB »
  (avertissement « à vérifier ») ; la date d'expiration et le cryptogramme qui
  suivent une carte masquée, à 90 caractères au plus. **Restent en clair** : un
  numéro coupé par une fin de ligne, écrit avec des barres, avec des points
  ailleurs que collé à son étiquette (P2-1408 : « carte », « CB », « Visa »… puis
  au besoin « n° », « : », « est le »), ou
  dicté ; un réseau non listé ; un numéro à clé fausse sans libellé ; un
  numéro sans libellé précédé d'un autre nombre et d'un blanc (pris pour la
  fin d'une suite) ; quatorze chiffres collés commençant par 3 qui ont la
  forme d'un SIRET (environ une carte Diners sur mille) ; une date
  d'expiration placée avant le numéro. **Masqués à tort** : un long numéro qui
  réunit par hasard préfixe et clé (34 sur 2 000 numéros de commande, de colis
  ou de compteur tirés au hasard) ; un SIRET dont le numéro d'établissement ne
  commence pas par « 00 » et qui a le préfixe d'une carte Diners.
- **BIC** (P2-1008) : masqué (`[IDENTIFIANT_n]`) derrière « BIC », « SWIFT » ou
  « code banque international », ou à côté d'un IBAN du même pays. Un BIC n'a pas
  de clé de contrôle et a la forme d'un mot en capitales : seul dans une phrase,
  ou dans une colonne de tableau sans libellé sur sa ligne, il reste en clair.
  **En minuscules** (P2-1637), il est lu derrière son libellé, d'un bloc
  seulement. **Restent en clair** : écrit par groupes (« zzza fr pp »), en casse
  mêlée, à côté d'un IBAN sans libellé, ou d'un pays autre que la France au fil
  d'une phrase sans deux-points, « est » ni « n° ». **Masqués à tort** : un mot
  de huit ou onze lettres sans accent qui porte un code pays en cinquième et
  sixième position, derrière « BIC » ou « SWIFT », hors d'une courte liste
  (« manquant », « bancaire », « transmis », « virement »…).
- **IBAN hors espace SEPA** (Maroc, Algérie, Tunisie, Royaume-Uni hors SEPA…) :
  non détecté. Les IBAN de 38 pays (DE, BE, ES, CH, GB…) le sont depuis P2-62, avec
  la longueur propre au pays et la clé mod 97 (`IbanDetector`, § 5.2.9 ;
  `iban_etranger_test.dart`) : « IBAN DE89 3704 0044 0532 0130 00 » donne
  `IBAN [IBAN_1]` (sonde du 18 décembre 2026).
- **FINESS de Corse** (préfixes 2A/2B) : le détecteur n'accepte que des
  chiffres.
- **Secrets.** `SecretDetector` reconnaît des formats à préfixe (jetons
  GitHub et GitLab `glpat-`, identifiants d'accès AWS, clés Google `AIza`,
  Stripe *live*, Slack, SendGrid `SG.`, Anthropic, OpenAI), les jetons à trois
  parties (JWT), les blocs PEM de clé privée, le
  `utilisateur:motdepasse` des chaînes de connexion, et les mots de passe et
  codes écrits derrière leur libellé (ci-dessous). **Non détectés** : un
  mot de passe écrit sans libellé ; sans préfixe **ni libellé** (ci-dessous),
  la clé secrète AWS, les clés Stripe de test, tout jeton propriétaire ;
  et tout ce que seule l'entropie révélerait (pas de détection
  par entropie : hachages, UUID et identifiants de commit auraient le même
  aspect). Les préfixes viennent de sources secondaires et évoluent
  (OpenAI, GitHub) : la liste exige un entretien. Un PEM dont les sauts de
  ligne sont remplacés par `\n` littéraux est reconnu ; un PEM sans ligne
  `END` est masqué jusqu'à la fin de son corps (confiance 0,8). Masquer ne
  rend pas inoffensif un secret déjà envoyé ailleurs : l'avertissement
  (`RedactResult.warnings`) demande de le révoquer. Les secrets ne sont
  **pas restaurés** par défaut (`restoreSecrets: false`) ; le mode strict
  (`refuseSecrets: true`) refuse le texte au lieu de le masquer.
  **GitLab, SendGrid, jeton à trois parties** (P2-1460). `glpat-` suivi de 20
  caractères au moins : le préfixe est documenté par GitLab, la longueur,
  l'alphabet et le suffixe à points ne sont **pas confirmés**. `SG.` suivi de
  22 puis 43 caractères : SendGrid documente une longueur de 69 caractères,
  le préfixe et le découpage ne sont **pas confirmés** ; une clé coupée ou
  d'une autre longueur reste en clair. Jeton à trois parties : les deux
  premières doivent se décoder en objets JSON. **Restent en clair** : un jeton
  coupé, ou à deux parties ; un jeton collé à un mot par `_` ou `-` ; les
  autres préfixes GitLab (`gldt-`, `glrt-`, `glptt-`…). Un jeton chiffré
  (JWE, cinq parties) n'est pas reconnu à sa structure.
  **Clé Anthropic** (`sk-ant-api03-…`, P2-425) : reconnue dès 20 caractères
  après le préfixe (les clés émises en font environ 95), pour couvrir une
  clé abrégée ou tronquée. Une clé coupée à moins de 20 caractères reste
  lue en clair, de même qu'un préfixe cité seul : ce n'est pas une clé
  utilisable. Le préfixe `sk-ant-` ne commence pas au milieu d'un mot
  (`mask-ant-…` n'est pas une clé). Un nom collé à la clé (`<clé> Marie
  Leroy`) est masqué : le nom que le détecteur lit à cheval sur la clé est
  rogné à la partie hors de la clé (reprise de P2-425). **Non traité** :
  une clé `sk-proj-…` sans le marqueur `T3BlbkFJ`, `sk-ant-sid01-…` et
  `sk-ant-oat01-…` ne sont pas reconnues (un téléphone détecté à l'intérieur
  peut alors les couper) ; un gabarit de documentation de 20 caractères ou
  plus (`sk-ant-api03-REMPLACEZ_PAR_VOTRE_CLE`) est masqué, ce qui est
  voulu ; le tiret et le souligné font partie de l'alphabet d'une clé : un mot
  collé à la clé par l'un d'eux est absorbé par elle (masqué avec elle).
  Mesure : 0 détection sur 5 000 documents synthétiques sans secret
  (corpus v3, étendu et trois corpus flous, seed 42).
  **Mot de passe et codes derrière un libellé** (P2-1006). Libellés, liste
  fermée : « mot de passe », « mdp », « password », « pwd », « passphrase »,
  « code PIN », « PIN » (en capitales seulement), « code wifi », « clé wifi »,
  « digicode », « code d'accès », « CVV ». Derrière « : » ou « = », tout est
  lu comme la valeur sauf les mots outils et les états courants (« à »,
  « oublié », « voir »…) ; derrière « est » ou un blanc, la valeur doit porter
  un chiffre ou un signe. **Restent en clair** : un mot de passe sans libellé ;
  un autre libellé (« code », « sésame », « mots de passe »
  au pluriel, un libellé en anglais autre que ceux de la liste) ; une valeur
  faite de lettres seules sans « : » ni « = » (« le mot de passe est Tulipe »),
  un « ! » ou un « ? » final ne comptant pas comme signe ; une valeur placée à
  la ligne suivante ou dans la cellule d'un tableau sous son libellé ; le point,
  la virgule, le point-virgule ou le deux-points qui terminerait un mot de
  passe (lu comme ponctuation) ; la suite d'un mot de passe à espaces hors
  « passphrase » et guillemets ; un mot de passe égal à un mot écarté. Une
  phrase secrète est masquée jusqu'à la première ponctuation suivie d'un blanc,
  200 caractères au plus. **Ce qui a la forme d'un nom n'est pas lu comme un
  secret** (deux mots à majuscule, une civilité, ou deux mots en minuscules qui
  ferment la phrase), pour que le nom reste établi dans un
  dossier : « Mot de passe : Girafe Bleue » n'est masqué que si le détecteur de
  noms le lit, sans avertissement de secret. **Masqués à tort** : une phrase derrière « : » qui ne
  commence pas par un mot écarté (« Clé wifi : réservée au personnel » masque
  « réservée ») : 8 phrases sur 200 écrites à l'aveugle, sans aucune valeur.
  **`*_PASS` et `Authorization: Basic`** (P2-1461). Un nom de variable qui
  finit par `_PASS`, suivi de `=` ou `:` (avec `:`, la valeur porte un chiffre
  ou un signe) ; et la valeur derrière `Authorization: Basic` ou
  `Proxy-Authorization: Basic`, si elle se décode en « utilisateur:motdepasse ».
  **Restent en clair** : « PASS= » ou « DBPASS= » sans soulignement ; « Basic X »
  sans le nom de l'en-tête ; une valeur coupée, repliée à la ligne ou encodée
  en latin-1. **Masqués à tort** : la valeur d'une variable `_pass=` qui n'est
  pas un secret (« blur_pass=gauss »).
  **Tournures de conversation** (P2-1263). Derrière un libellé de la liste,
  « c'est », « temporaire » et « provisoire » sont passés (« Le mot de passe
  c'est X », « MDP temporaire X ») ; et « identifiant(s) … : compte / X » est
  lu, six mots au plus avant « : ». X doit porter un chiffre ou un signe.
  **Restent en clair** : X fait de lettres seules ; « identifiants » sans
  « / » (« Identifiants : accueil X »), sans « : » ni « = », un compte à
  blancs ou fait de chiffres seuls, « login : u / X » ; « Passe : X ».
  **Clés de réseau et configuration** (P2-1264). « clé de sécurité » (avec
  « réseau » ou « wifi » au besoin), « clé réseau », « clé du wifi », `psk=`,
  et `value=` placé après un `key` ou un `name` qui finit par `mdp`,
  `password` ou `pwd`. X compte huit caractères au moins ; derrière les
  libellés de clé, il porte un chiffre ou un signe, même après « : ».
  **Restent en clair** : une clé faite de lettres seules (le tiret ne compte
  pas comme signe) hors `value=` ; une clé écrite en groupes de lettres et de
  chiffres séparés par des blancs (« 2A4F 9C1B 77DE ») ; « Wi-Fi : réseau /
  X » ; `psk:` ou « PSK X » sans « = » ; `value` écrit avant `key`, ou séparé
  de lui par un autre attribut ; `mysql -pX`, `net use … X /user:`.
  **Masqués à tort** : un modèle d'au moins huit caractères avec un chiffre
  derrière « clé de sécurité » (« Clé de sécurité : YubiKey5 »).
  **Masqués à tort** : derrière « Identifiants : u / », un code ou un nom à
  chiffre ou signe (« Identifiants : IDE / AS-2 », « GIR1/GIR2 »).
  **Codes d'accès d'un lieu** (P2-1262). « code » (ou « codes ») suivi de
  « porte », « portail », « entrée », « alarme », « coffre », « coffre-fort »,
  « interphone » ou « boîte à clés », et la boîte à clés elle-même (« La boîte
  à clés s'ouvre avec le 4512 »). Valeur : trois à huit chiffres, au plus une
  lettre. **Restent en clair** : moins de trois chiffres ; « code » sans le
  lieu (« Le code est 4512 ») ; un autre lieu (garage, cave, local, vestiaire,
  pharmacie seule) ; le code avant le libellé (« 4512 pour la porte ») ; une
  valeur à la ligne ou dans la cellule d'un tableau ; des chiffres écrits en
  lettres. **Masqués à tort** : un nombre de trois à huit chiffres qui suit le
  libellé sans être un code (« code entrée 2026 » d'un bordereau).
  **Codes de carte et codes PIN** (P2-1049, P2-1071). Libellés, liste fermée :
  « CVV », « CVV2 », « CVC », « CVC2 », « cryptogramme » (et « cryptogramme
  visuel »), « code de sécurité de la (ma, sa, votre, cette) carte », « code
  PIN », « PIN » (en capitales seulement), « PIN code », « security code »,
  « account_pin », « accountPin », « credit_card_security_code ». Valeur :
  trois ou quatre chiffres collés, huit au plus derrière un PIN ou un
  « security code ». Entre le libellé et « : » ou « = », « de », « du » ou
  « pour » suivi d'un nom de quatre mots au plus (civilité en plus) est admis
  (« Code PIN de Mme X : 1234 »). **Restent en clair** : « code de sécurité »
  sans le mot « carte » (porte, protocole) ; les autres libellés anglais ; la
  même précision sans « : » ni « = » (« Code PIN de Mme X est 1234 ») ; le nom
  sans « de » (« Code PIN Mme X : 1234 ») ; plus de quatre mots, une virgule ou
  une parenthèse dans la précision ; chiffres écrits en lettres derrière
  « CVC » ou « cryptogramme » ; une valeur à la ligne ou dans la cellule d'un
  tableau. **Masqués à tort** : un nombre de trois ou quatre chiffres qui suit
  le libellé sans être un code (« cryptogramme 2026 », « code PIN de la
  réunion : 2026 »).
  **Clés et jetons derrière un libellé** (P2-1014). Libellés, liste fermée :
  « api_key » (et « api-key », « apiKey », « API key »), « clé API »,
  « token », « jeton », « secret », « bearer », y compris dans un nom de
  variable ou de champ (`access_token`, `clientSecret`,
  `AWS_SECRET_ACCESS_KEY`), en JSON, en XML et en paramètre d'adresse. La
  valeur compte au moins 16 caractères, avec une lettre **et** un chiffre.
  **Restent en clair** : une valeur plus courte, faite seulement de lettres ou
  seulement de chiffres ; un autre libellé (« key », « clé », « credential »,
  « tokens » au pluriel, un nom de champ non listé) ; une valeur à la ligne
  suivante ou sous son libellé dans un tableau ; la suite d'une valeur coupée
  par un blanc, une fin de ligne, « " », « < » ou « » », et au-delà de
  4 096 caractères. **Type de la valeur** (P2-1032) : un courriel, un IBAN ou
  un NIR qui est la valeur **en entier** garde son type et revient à la
  restauration. Tout le reste devient `[SECRET]`, masqué mais **non restauré**
  par défaut : un nom (« token : DURAND-Marie-1955-03-12 »), un courriel à
  caractère inhabituel avant « @ », une valeur dont une partie seulement est
  personnelle (« 10123456781-Durand », « 06.12.34.56.78/a »). Sur les 62
  formes d'une sonde, 41 restent `[SECRET]`. **Masqués
  à tort** : ce qui suit le libellé et a cette forme sans être une clé, par
  exemple une expression de code (`config.oauth2.getToken()`), un chemin de
  fichier ou une référence à tirets (« clé API documentation-2026-finale »). En mode strict
  (`refuseSecrets`), ces textes sont refusés.
- **ADELI.** `AdeliDetector` n'émet qu'avec le mot « ADELI » à moins de
  30 caractères avant le nombre, sans point ni chiffre entre les deux. Avec
  ce mot : clé Luhn valide → confiance 0,95 ; clé invalide ou numéro corse
  (`2A`/`2B`, aucune clé vérifiée) → 0,6, masqué quand même. L'algorithme de
  clé (Luhn) est une hypothèse : la fiche officielle n'a pas été lue. Sans le
  mot « ADELI », le nombre reste traité comme un FINESS/SIREN (étiquette
  `finess`, ou rien si la clé est invalide) ; un autre nombre de 9 chiffres
  placé dans les 30 caractères après « ADELI » (un SIREN voisin) est
  étiqueté ADELI : sur-masquage assumé. Un mot ADELI placé *après* le nombre
  n'est pas reconnu.
  Mesure (P2-255, `Ecluse.redact`, corpus étendu, graine 42) : 32 ADELI
  valides sans mot-clé sur 32 masqués en entier **sous le type `finess`**,
  aucun caractère en clair. Le corpus garde l'annotation `adeli`, qui dit ce
  qu'est le numéro ; c'est le type prédit qui est faux (décision du
  23 novembre, Q7). Un scoreur strict au type compte donc un faux négatif
  `adeli` et un faux positif `finess` par document de ce gabarit.
- **RPPS à clé de Luhn fausse, sans libellé : en clair (décision du
  23 novembre, Q2).** Hors libellé (« RPPS », « n° RPPS »…), un nombre de
  onze chiffres dont la clé de Luhn est fausse n'est pas masqué : 39 sur 39 en
  clair au corpus v3, 24 sur 24 au corpus étendu (P2-255). C'est un choix :
  onze chiffres, c'est aussi la longueur de beaucoup de numéros ordinaires
  (références, téléphones avec indicatif), le risque de masquer à tort serait
  élevé, et un RPPS désigne un professionnel inscrit dans un annuaire public.
  Derrière son libellé, un RPPS à clé fausse est masqué (P2-188).
- **Type faux, sans fuite (décision du 23 novembre, Q6).** Deux gabarits
  synthétiques sont masqués en entier mais sous un type trompeur : un SIREN
  après « immatriculation » est pris pour une plaque (`vehicule`, 17 sur 27 au
  corpus étendu), et « réf. » suivi de dix chiffres pour un téléphone (3 sur 34
  en v3). Rien ne part en clair ; le LLM reçoit seulement une étiquette fausse.
  Toléré pour l'instant.
- **NIR à clé fausse, sans libellé : masqué en entier (P2-258).** Un NIR mal
  recopié reste celui d'un patient (décision du 23 novembre). `NirCleInvalideDetector`,
  appelé par `Ecluse.redact` sur le texte d'origine, masque quinze caractères de
  la forme d'un NIR (sexe 1 ou 2, mois et département plausibles, ordre non nul,
  « 2A »/« 2B » admis, lettre « O » ou « o » admise à la place d'un zéro) dont la
  clé est fausse : type `nir`, **confiance 0,3**, avertissement « identifiant à clé
  invalide masqué : à vérifier » (sans valeur). Mesure (`Ecluse.redact`, graine 42) :
  NIR pièges 45 / 45 en clair → 0 (v3), 29 / 29 → 0 (extended), « libellé fort »
  `sans libellé` 0 / 200 en clair ; rappel des vrais NIR inchangé ; aucun témoin
  négatif du tableau de bord ne gagne un masquage. **Limites** : (1) les coupures
  du numéro doivent tomber entre les groupes d'un NIR (1-2-2-2-3-3-2), former
  cinq groupes de trois (3-3-3-3-3, P2-263) ou n'exister nulle part, faute de quoi
  un RPPS suivi d'un nombre de quatre chiffres serait avalé ; un NIR à clé fausse
  écrit en groupes d'une autre taille n'est pas masqué, mais il est **signalé** « à
  vérifier » depuis P2-305 (voir plus bas) ; (2) un NIR à clé **juste**
  avec des lettres « O » et sans libellé reste en clair (P2-191, inchangé) ; (3)
  **P2-263** : le NIR à clé fausse coupé par une fin de ligne (n'importe où dans le
  numéro) ou écrit en chiffres pleine chasse est lu sur la vue de détection (P2-29),
  masqué en entier à 0,3 comme les autres ; une coupure de ligne juste après neuf
  ou onze chiffres de Luhn juste (RPPS ou FINESS suivi d'un nombre sur la ligne
  suivante) n'est pas lue comme un NIR, et un NIR coupé exactement là par hasard
  reste en clair ; les formes mêlant d'autres altérations de la vue (blancs
  invisibles, tirets typographiques) ne sont pas reprises ; (4) la clé nommée à part fausse (« 2550814168025 clé 39 »,
  P2-42) reste intacte ; (5) une suite de quinze chiffres de cette forme qui n'est
  pas un NIR (référence, numéro de lot) est masquée à tort, jamais une fuite.
- **SIRET nommé : masqué en entier (P2-259).** Quatorze chiffres (collés, ou
  groupés 3-3-3-5 avec une espace) à moins de 40 caractères du mot « SIRET »
  (casse indifférente, avant ou après) : type `siren`, jeton `[SIREN_n]`.
  Clé de Luhn sur les quatorze chiffres juste : confiance 0,9 ; fausse :
  confiance 0,3 avec l'avertissement « identifiant à clé invalide masqué : à
  vérifier ». Mesure (`Ecluse.redact`, graine 42) : SIRET pièges 30 / 30 en
  clair → 0 (v3), 19 / 19 → 0 (extended). **Limites** : sans le mot « SIRET »,
  quatorze chiffres de clé juste écrits collés ou en 3-3-3-5 sont masqués à
  confiance 0,5 depuis P2-323 (27 novembre ; voir plus bas), les autres non ; le motif groupé n'accepte que 3-3-3-5
  (un autre groupement est lu seulement s'il se compacte en quatorze chiffres) ;
  le SIRET est annoté `siren` au banc depuis le 23 novembre (P2-261, décision
  du 23 novembre, point 8) : les 30 SIRET du corpus v3 ne comptent plus comme
  faux positifs (moteur seul, v3 : 72 faux positifs `siren` → 0, précision
  92,4 % → 100 % sur 943 entités ; sur les types communs seuls, 100 % / 100 %).
  La ligne « SIRET … TVA … » du témoin flou, qui produisait 108 masquages
  `siren` par corpus témoin, a été retirée du témoin (remplacée par une ligne
  sans donnée personnelle) : le témoin « rien à masquer » redonne 0.
- **Numéro de TVA intracommunautaire : masqué en entier (P2-260).** « FR » + clé
  de deux caractères + SIREN de neuf chiffres, avec au plus un blanc simple entre
  « FR », la clé et chaque groupe de trois chiffres : type `siren`, jeton
  `[SIREN_n]`. Clé vérifiée par `(12 + 3 × (SIREN mod 97)) mod 97` : clé juste
  (deux chiffres) → confiance 0,9, sans libellé exigé ; clé fausse ou à lettre →
  seulement si « TVA » (mot entier) ou « intracommunautaire » est à moins de 40
  caractères, confiance 0,3 et avertissement « à vérifier ». Mesure
  (`Ecluse.redact`, corpus étendu, graine 42) : 29 / 35 en clair et 6 / 35 masqués
  en partie comme RPPS → **35 / 35 en entier**, type `siren` ; RPPS du corpus : 117 / 117
  inchangés, les 6 faux positifs RPPS du moteur seul disparaissent (95,1 % → 100 %).
  **Limites** : une TVA à clé fausse sans libellé est masquée aussi depuis P2-323 (confiance 0,3, avertissement « à vérifier ») ; « FR » + onze
  chiffres de clé juste qui n'est pas une TVA (1 chance sur 97) est masqué à tort ;
  les autres pays de l'Union (« DE », « BE »…) ne sont pas traités ; la TVA est
  annotée `siren` au banc depuis le 23 novembre (P2-261), en entier (« FR », la
  clé et le SIREN) : ses 35 masquages du corpus étendu ne comptent plus comme
  faux positifs. Le témoin flou ne porte plus la ligne « TVA … » (216 masquages
  par corpus témoin avec celle du SIRET, 0 depuis P2-261).
- **INS** (Identité Nationale de Santé) : `InsDetector` masque les marqueurs
  textuels et OID (« Matricule INS »), pas le numéro qui suit ; celui-ci n'est
  masqué que si c'est un NIR à clé valide.
- Les identifiants professionnels autres que RPPS et FINESS, et les
  identifiants d'établissement autres que FINESS.
- **ADELI à clé fausse derrière son libellé : avertissement (P2-204).** Un
  ADELI de neuf chiffres à clé Luhn fausse, masqué à confiance 0,6 (inchangée,
  voir ADELI plus haut), porte désormais l'avertissement « identifiant à clé
  invalide masqué : à vérifier », comme NIR, IBAN et RPPS. Le message ne
  contient jamais la valeur. Un numéro corse (« 2A… ») n'a pas de règle de clé
  établie : il n'est pas jugé faux et n'avertit pas. Chemin `Ecluse.redact` :
  ADELI × clé fausse 0 → 50 / 300 avec avertissement, négatifs 0 / 1 200.
- **IBAN de forme française à clé fausse, sans libellé : masqué en entier (P2-252).**
  Un IBAN mal recopié reste celui de quelqu'un (décision du 22 novembre).
  `IbanCleInvalideDetector` (et l'option `cleInvalideFr` d'`IbanDetector`, activée
  dans `Ecluse.defaultDetectors`) masque en entier toute suite `FR` + 2 chiffres +
  23 caractères alphanumériques (mêmes séparateurs et blancs que le détecteur
  strict) dont la clé ISO 7064 est fausse : type `iban`, **confiance 0,3**,
  avertissement « identifiant à clé invalide masqué : à vérifier » (sans valeur).
  Avant, une fenêtre de neuf chiffres Luhn-valide à l'intérieur était masquée
  comme FINESS et le reste du numéro partait en clair. Corpus d'identifiants,
  graine 42, 200 000 documents, 8 362 IBAN « pièges » à clé invalide : **moteur
  seul** (`run_ecluse.dart`) 10 masqués en partie → **0**, tous masqués en entier ;
  **`Ecluse.redact`** 43 masqués en partie (FINESS ou téléphone) et 2 762 laissés
  en clair (blancs insécables ou multiples, hors du champ de P2-188) → **0** et
  **0**. Rappel NIR, RPPS, IBAN et FINESS inchangé (100 %), fuite au caractère
  0 %. Ces IBAN étaient des témoins négatifs du banc, donc comptés comme faux
  positifs (précision IBAN du moteur seul 100 % → 83,3 %) ; depuis le
  22 novembre, le corpus les annote comme données personnelles (`iban`) et la
  précision IBAN est revenue à 100 % (corpus v3 : 826 entités, précision
  totale 95,2 %, les 42 faux positifs restants sont les SIREN). C'est un
  masquage voulu ; il ne vaut que pour une suite de la forme exacte
  d'un IBAN français. Les IBAN d'autres pays à clé fausse ne sont pas traités.
  **Lettre « o » dans la clé (P2-254).** La clé peut porter la lettre « o » ou
  « O » à la place d'un chiffre (confusion zéro / lettre d'OCR ou de frappe :
  « FR8o52… », « FRo6… ») : l'IBAN est masqué en entier à la même confiance 0,3.
  Avant, 4 des 50 IBAN à clé fausse sans libellé du corpus « libellé fort »
  partaient en clair par `Ecluse.redact` (tous avec cette lettre) ; après, 0 / 50
  (même chemin, graine 42). Coût : une suite `FR` + `o` + 24 caractères
  alphanumériques qui n'est pas un IBAN (référence, code article) est masquée à
  tort ; aucun des témoins négatifs du tableau de bord n'en gagne (voir la PR).
  Seule la clé est élargie : les lettres autres que « o » (« FRa4… ») et un « o »
  hors de la clé restent traités comme avant.
- **NIR, IBAN FR ou RPPS à clé fausse, annoncé par un libellé fort (P2-188).**
  `Ecluse.redact` masque quand même, à confiance 0,3, avec l'avertissement
  « identifiant à clé invalide masqué : à vérifier », un NIR précédé de
  « NIR », « N° de sécurité sociale », « numéro de sécurité sociale » ou
  « numéro SS », un IBAN précédé de « IBAN » ou un RPPS précédé de « RPPS »,
  même si la clé de contrôle est fausse (chiffre changé, typo de recopie) —
  déroge à « clé validée ou rien » (`DECISIONS.md`) comme ADELI ci-dessus, et
  pour la même raison : un champ explicitement étiqueté qui fuit est pire
  qu'un sur-masquage. Fonctionne sur le texte d'origine, jamais sur la vue
  de détection : un NIR à clé nommée à part (P2-42, « 2550814168025 clé 38 »)
  et **fausse** reste intact, conformément à P2-42 (« une clé fausse n'est
  jamais acceptée », pour ne pas masquer « Chambre 12 clé 38 »). Un libellé
  sans forme d'identifiant à sa suite (« NIR : non communiqué », « IBAN :
  voir pièce jointe », un montant, une date) n'est jamais masqué.
  **NIR sans sa clé (P2-1539).** Treize caractères à la forme d'un NIR sont
  masqués (confiance 0,3, même avertissement) derrière « NIR », « N° SS »,
  « sécurité sociale » ou « n° d'assuré » — sur la même ligne, collés, entre
  parenthèses ou à la ligne suivante — et sous une colonne portant l'un de ces
  libellés. Corse comprise. **Restent en clair** : sans libellé ni colonne ;
  sous un autre libellé (« N° INSEE », « sécu ») ; quatorze chiffres (une clé à
  moitié recopiée) derrière les mêmes libellés, comme avant ; treize chiffres
  suivis d'une « clé » nommée à part et fausse (P2-42). **Coût** : tout
  autre numéro de treize chiffres commençant par 1 à 8 et annoncé ainsi est
  masqué.
  **Colonne « RPPS » (P2-1380).** Sous un en-tête « RPPS », « N° RPPS » ou
  « Numéro RPPS » d'un tableau à barres, tabulations, points-virgules ou
  virgules, une cellule qui n'est qu'un nombre à la forme d'un RPPS est masquée,
  clé fausse comprise. **Restent en clair** : sous un autre en-tête (« Identifiant
  national », « ADELI/RPPS »), dans un tableau d'une seule colonne, ou quand la
  cellule porte autre chose que le numéro.
  **Blancs (P2-1379).** Pour le NIR, le RPPS et l'ADELI, les groupes de
  chiffres peuvent être séparés par des blancs en nombre quelconque
  (insécables, fines, tabulations, espaces doublées), un point ou un trait
  d'union, même insécable (U+2011). Mesure (`Ecluse.redact`, 200 numéros à clé
  fausse par forme, fabriqués) : RPPS derrière « RPPS », « RPPS : », « N° RPPS :
  », « ADELI/RPPS : », avec U+00A0, U+202F ou espaces doublées, 189 en clair et
  11 en partie → 0 ; avec U+2011, 195 en clair et 5 en partie → 0 ; ADELI et
  NIR à U+2011 : 200 en clair → 0. **Pas couvert** : l'IBAN garde le séparateur
  simple entre ses groupes (son corps admet des lettres) ; un tiret entouré
  d'espaces, un demi-cadratin, une barre oblique entre les groupes.
  **FINESS à clé fausse (P2-1799)** : derrière « FINESS » (avec ou sans
  « géographique », « juridique », « ET », « EJ »), ou sous une colonne
  « FINESS », il est masqué avec l'avertissement « à vérifier ». **Restent en
  clair** : le même numéro sans libellé, sur la ligne sous son libellé, après
  une autre tournure (« FINESS de l'établissement : … »), ou séparé du libellé
  par « ; » ou « | » sur la même ligne. **Masqué à tort possible** : un autre
  nombre de neuf chiffres écrit juste après « FINESS ».
  **Autres écritures du RPPS (P2-1518).** Derrière son libellé, un RPPS à clé
  fausse est aussi masqué quand le libellé est à la ligne précédente, quand le
  numéro est collé (« RPPS10… »), entre parenthèses, ou coupé par un retour à la
  ligne (trois chiffres au moins de chaque côté) : de 200 en clair sur 200 à 0
  (`Ecluse.redact`, graine 1509). **Restent en clair** : un libellé deux lignes
  plus haut, ou dans une ligne d'en-tête de tableau à plusieurs colonnes ; sous
  une colonne « RPPS », un numéro coupé ou entre parenthèses ; une coupure qui
  laisse moins de trois chiffres ou plus de huit d'un côté (3 + 8 et 8 + 3 sont
  masqués depuis P2-1636) ; une coupure ou un espace qui laisse un dernier groupe
  de cinq chiffres suivi d'un mot autre que « à », « est », « a » ou « et » en
  minuscules (lu comme « code postal + nom » : le début du numéro reste lisible,
  et le mot n'est masqué que si l'adresse ou le nom le reconnaît ; « 00008 le
  Zelgof » reste lisible en entier) ; reste aussi lisible en entier un numéro
  coupé suivi, sur sa ligne, d'un mot qui commence par « o » ou « l » (« ou »,
  « le »), lu comme un chiffre d'OCR. **Sur-masquage possible** :
  onze chiffres d'un autre objet placés juste sous une ligne qui finit par
  « RPPS ».

  **Barres (P2-1519).** Un RPPS écrit « 100/012/345/67 » est masqué derrière
  « RPPS » (même ligne, ligne précédente, collé, parenthèse ouvrante) et sous une
  colonne « RPPS », clé juste ou fausse. **Reste en clair** : sans libellé ; avec
  des barres mêlées à d'autres séparateurs ; coupé à la ligne ; un dernier groupe
  de cinq chiffres suivi d'un mot (lu « code postal + nom »). **Sur-masquage
  possible** : une référence à barres de onze chiffres placée derrière « RPPS ».
  **Lecture par OCR (P2-191).** Derrière le même libellé fort, et là
  seulement, sont aussi acceptés : la lettre O ou o pour 0 et l ou I pour 1
  (corps d'un NIR ou d'un RPPS, clé d'un IBAN : « FRO2… » ; le corps d'un IBAN
  admet déjà des lettres, il n'est pas « corrigé »), et **une ligne vide**
  insérée entre deux groupes. Un tel identifiant est masqué **même si sa clé
  est juste après correction** (le détecteur strict ne le voit pas), avec le
  même avertissement « à vérifier ». Les détecteurs stricts de `ecluse_core`
  ne changent pas ; sans libellé fort, « 1 85 05 78 OO6 084 91 » restait en
  clair avant P2-268 (voir « Identifiants lus avec des lettres d'OCR »). De même, un IBAN français à clé fausse **sans libellé** dont la clé
  porte une lettre d'OCR (« FR8o52… ») part en clair : mesuré au corpus
  « libellé fort », 4 sur 50 IBAN à clé fausse sans libellé (les 46 autres
  sont masqués, P2-252) ; correction inscrite (P2-254). **ADELI (P2-199)** : le libellé « ADELI » reçoit les mêmes
  tolérances (neuf chiffres, O/o/l/I, ligne vide) ; un numéro ADELI lu par OCR
  derrière son libellé est masqué à confiance 0,3 avec le même avertissement
  (le numéro corse `2A`/`2B` reste l'affaire d'`AdeliDetector`). Sans le mot
  « ADELI », un nombre de neuf chiffres lu par OCR reste en clair.
  **Pas couvert** : une confusion autre que O/o/l/I (« S » pour 5, « B »
  pour 8, « | » pour 1), plusieurs lignes vides ou une seule fin de ligne
  (sans ligne vide) au milieu, un libellé lui-même mal lu (« lBAN »), un O dans
  le premier chiffre d'un NIR (qui ne peut être que 1 à 8). Un libellé fort
  suivi d'un début d'IBAN tronqué puis d'une ligne vide peut faire avaler les
  lettres de la ligne suivante : sur-masquage, jamais une fuite. Non mesuré sur
  de vrais textes OCR : seul le témoin synthétique de
  `identifiant_cle_invalide_ocr_test.dart` (13 cas positifs, 12 négatifs)
  est chiffré.

**Guillemet échappé dans une valeur citée (P2-1503).** `Mot de passe : "Ab\"<1;x"` est masqué en entier, avec les
guillemets droits et simples, et derrière un libellé de clé. Depuis P2-1517, le même mot de
passe entre accents inverses, blancs compris, est masqué en entier à travers `Ecluse.redact`. **Restent** : un bloc
``` sur plusieurs lignes ; un code qui porte un blanc et que suit « : » ou « = » (lu comme un libellé) ; une valeur
citée de plus de 512 caractères s'arrête au premier guillemet. **Masqué plus largement** : derrière un libellé, tout le
code est pris, y compris une phrase (« Mot de passe : `dans le coffre` »). Une valeur qui finit vraiment par `\`, suivie d'une autre valeur citée,
est masquée jusqu'à celle-ci.

### Identifiants lus avec des lettres d'OCR (P2-268)

`Ecluse.redact` relit les lettres d'OCR (« O » ou « o » pour 0, « l » ou « I »
pour 1) d'une suite candidate et la masque en entier, **sans réécrire le texte**,
si elle devient un identifiant valide une fois relue (`IdentifiantOcrDetector`,
confiance 0,3, avertissement « identifiant lu avec des lettres d'OCR masqué : à
vérifier », aperçu « à vérifier »). Ce n'est pas le moteur seul (`ecluse_core`),
dont les détecteurs restent stricts.

- **Clé forte, avec ou sans libellé** : NIR (mod 97) et IBAN français (mod 97).
  Sans libellé, la suite entière doit avoir la longueur de l'identifiant (15
  caractères, ou « FR » + 25) ; le sexe du NIR est 1 ou 2 (1 à 8 derrière un
  libellé). Avec 1 à 8 sans libellé, le témoin durci donnait 1 faux accord sur 450.
- **Clé faible (Luhn seul), derrière un libellé seulement** : RPPS, FINESS, SIREN,
  ADELI. Sans libellé ils restent en clair, par décision : 7 faux accords sur
  450 documents sans identifiant au prototype (5 de neuf chiffres, 2 de onze).
  Les mots-clés sont les seuls libellés explicites ; le mot « code » des nombres
  dictés (P2-267) n'en fait pas partie.
- Séparateurs : un à quatre blancs (espace, tabulation, espaces insécables) ou un
  point, tiret ou barre entre deux groupes. Pas de fin de ligne.

**Mesuré** (graine 42, synthétique, par `Ecluse.redact`, 120 documents par
type et par présentation) : fuite au caractère de 0,0 % pour les cinq types avec
libellé ; sans libellé, NIR 0,0 % depuis P2-275 (3,3 % avant : les 4 documents
non couverts étaient des NIR corses, « 2A »/« 2B » désormais relus, clé calculée
comme `NirDetector`), IBAN 0,0 %, RPPS 98,8 %, FINESS 100 %, SIREN 99,1 %
(inchangés, voulu). **Clé fausse derrière un libellé (P2-275)** : un NIR, un RPPS
ou un IBAN lu avec des lettres d'OCR, dont la clé reste fausse une fois relu, écrit
avec des séparateurs multiples (360 documents synthétiques, graine 42, par
`Ecluse.redact`) : couverts NIR 20 → 120 / 120, RPPS 0 → 120 / 120, IBAN 63 →
120 / 120, avec l'avertissement « identifiant à clé invalide masqué : à vérifier »
(confiance 0,3). SIREN garde « clé juste ou rien » ; FINESS aussi à cette date (P2-1799
l'a changé derrière son libellé) ; ADELI suit la règle
du NIR et du RPPS. Aucun masquage à tort nouveau : témoin d'origine 0 / 400, témoin
durci 14 / 450 (les mêmes 14) **à l'époque de P2-268** ; rejeu sur main le 18 décembre 2026
(`bench/etat.sh`, `Ecluse.redact`) : **3 / 450** documents avec une prédiction (finess 1, iban 1, téléphone 1).

**Pas couvert** : un NIR corse relu derrière un libellé avec une clé fausse n'est
pas mesuré à part (un cas du banc, couvert) ; un libellé derrière lequel l'identifiant
est de longueur fausse après relecture ; toute autre confusion que O/o/l/I ; un identifiant faible
sans libellé ; un IBAN dont une lettre légitime du corps est elle-même un « O »
ou un « I » et dont une autre lettre est mal lue. **Faux accords** : le témoin
durci (450 documents de suites ordinaires denses en O/l/I, dont 24 % de longueur
9, 11 ou 15 et 6 % « FR » + 25 caractères) n'en donne **aucun pour la règle
nouvelle** ; il gardait **14 masquages à tort déjà présents sur `main`** à l'époque, dus à
d'autres détecteurs (IBAN de forme française à clé fausse, P2-252 : 10 ; NIR à
clé fausse avec « o », P2-258 : 1 ; adresse « cinq chiffres + mot » : 2 ; FINESS
à neuf chiffres Luhn-valides : 1) ; il n'en reste que 3 sur 450 sur main (décomposition d'origine
non rejouée détecteur par détecteur). Une suite de 15 caractères ou « FR » + 25 qui
se trouve valide par hasard (≈ 0,5 % et 1 % par suite de cette longueur) sera
masquée à tort ; non mesuré sur de vrais textes OCR ni sur des références réelles.

### Numéro écrit avec une lettre à la place d'un chiffre : téléphone, date de naissance, FINESS, RPPS, SIREN (P2-824, P2-827)

> **Depuis cette mesure**, une partie de ces numéros est masquée (P2-826 et
> P2-837) : les deux premiers points ci-dessous et « en attente du mainteneur »
> décrivent l'état d'avant. L'état actuel est résumé en tête de ce document ; le
> coût en masquages en trop est au [§ 5.4](#coûts-acceptés-des-numéros-relus-comme-après-un-ocr-p2-826-p2-837).

Mesuré sur `Ecluse.redact` sans option, c'est-à-dire ce que reçoit le LLM, sur
des textes synthétiques (graines 42 et 43), à `501abaf` (`agent/specs/P2-824.md`,
§ 1, § 2 et § 5). Aucun vrai texte d'OCR : les lettres sont tirées au sort, et
leur fréquence réelle est inconnue.

- **Téléphone et date de naissance : en clair même derrière leur libellé.**
  Avec au moins une lettre à la place d'un chiffre, 500 phrases sur 500 laissent au
  moins un caractère en clair pour chacune des quatre formes mesurées (« Téléphone : O6 39 98 … »,
  « Joindre la famille au O6 39 98 … », « Date de naissance : l2/O3/1950 »,
  « Patient né le l2/O3/1950 »), soit 2 000 sur 2 000. Le numéro ou la date est
  entièrement en clair dans 475, 467, 498 et 496 phrases. Les mêmes phrases écrites en
  chiffres donnent 0 en clair. Un numéro de téléphone français commençant par 0, il est
  plus exposé que les autres à la confusion avec « O ».
- **FINESS, RPPS, SIREN sans libellé : en clair.** Avec une lettre à la place d'un
  chiffre et une clé juste, 240 sur 240 par type (720 sur 720) sont en clair. Écrits en chiffres,
  sans libellé, 0 sur 2 400 : la fuite ne touche que l'écriture avec des lettres. Derrière
  « RPPS », « FINESS » ou « SIREN », 0 sur 240 par type.
- **L'OCR abîme aussi le libellé.** Dans un corpus de référence où les 0, O, 1, l et I
  de tous les mots à chiffre ou à capitale sont remplacés (pire cas, pas une
  fréquence), « F1NESS » n'est plus reconnu : 117 FINESS sur 129, 65 SIREN, SIRET ou TVA
  sur 72 et 32 RPPS sur 166 sont en clair.
- **Pas couvert** : toute autre confusion (« S » pour 5, « B » pour 8) ; une clé fausse
  après relecture ; le SIRET lu avec des lettres.
- **Conseil** : relire à la main un texte issu d'un OCR avant de l'envoyer, et ne pas
  compter sur Écluse pour ces numéros. Cette limite réduit le risque de fuite, elle ne
  l'annule pas.
- **Ce qui est décidé et ce qui ne l'est pas** : la spec recommande de masquer ces
  numéros (choix D1 à D3 de `agent/specs/P2-824.md`), **en attente du mainteneur** ; le
  téléphone et la date de naissance sont traités à part (P2-826, PR ouverte au moment de
  l'écriture). Cette section se corrige quand l'une ou l'autre est fusionnée.

### Identifiants dictés en toutes lettres (P2-267)

Un identifiant dicté puis transcrit en toutes lettres (« un neuf trois zéro
huit… ») est lu par `Ecluse.redact` seulement (pas par le moteur seul
`ecluse_core`), dans une seconde vue qui ne remplace jamais la première : sur un
texte sans suite de mots-nombres, le résultat est celui d'avant, octet pour
octet. **Couvert** : NIR, RPPS, IBAN FR, FINESS, SIREN et SIRET nommés, dictés
chiffre par chiffre, par paires ou par groupes, avec « double » et « triple »,
« septante », « huitante », « nonante », le zéro dit « o », les traits d'union
perdus, « fr » collé aux chiffres, les lettres d'un compte d'IBAN et la lettre
d'un NIR corse. Mesuré sur le banc synthétique (graine 42, 943 identifiants, six
variantes) : fuite au caractère de 97,4 à 98,0 % avant, **0,0 % après, pour chaque
type** (FINESS compris, 129 / 129), par `Ecluse.redact` (chemin du produit ; valeur
courante de `bench/ETAT.md`, rejouée par P2-319 ; le « au pire 1,1 % (FINESS) »
d'avant P2-271 n'est plus d'actualité). Voir `bench/ETAT.md`.

**Ce qui reste hors périmètre**, à ne pas promettre :

- **Lettres épelées hors de ces cas** (« F R » dit lettre à lettre, « effe erre »),
  corrections du locuteur (« non, pardon, … »), erreur de transcription d'un
  chiffre, nombres dits dans une autre langue que le français, vrai audio (la
  qualité du transcripteur n'est pas mesurée : le banc part d'un texte déjà
  transcrit).
- **Pas de mot-nombre isolé** : une suite d'au moins 6 mots-nombres consécutifs (3
  derrière un mot-clé d'identifiant) est nécessaire. Un identifiant dicté en moins
  de mots, ou coupé par un mot ordinaire (« un deux trois euh quatre cinq… »), n'est
  pas lu.
- **Validation par la clé** : une lecture n'est retenue que si un détecteur la
  valide (clé mod 97 du NIR et de l'IBAN, Luhn, longueur). Un chiffre mal dicté
  donne une clé fausse : le NIR et l'IBAN à clé fausse restent masqués par leurs
  règles propres (P2-188, P2-252, P2-258) ; depuis P2-811, une suite d'au moins 9
  mots-nombres qui ressemble à un NIR ou à un IBAN abîmé est aussi masquée en
  « identifiant » (voir « Suite dictée abîmée » plus bas). Un RPPS, un FINESS ou un
  SIREN mal dicté, plus court que cette suite, n'est pas masqué.
- **Mot-clé obligatoire pour RPPS, FINESS, SIREN, ADELI et téléphone** (Luhn seul :
  un faux accord sur dix) : « rpps », « praticien », « finess », « siren »,
  « siret », « adeli », « téléphone », « structure », « établissement »… dans
  les 60 caractères qui précèdent (« code » n'en fait plus partie depuis P2-273 : 3 masquages
  à tort sur 630 phrases ordinaires du témoin durci → 0, mesuré par `Ecluse.redact` ; un code
  d'accès dit de neuf chiffres ou plus reste signalé « non reconnu », 46 → 49 signalements).
  Sans mot-clé, un RPPS dicté n'est pas masqué.
- **Au plus 64 lectures** sont essayées par suite (la plus composée d'abord) ; une
  suite très ambiguë peut dépasser la borne.
- **Signalement** : une suite d'au moins 9 mots-nombres qu'aucune lecture ne valide
  est signalée (positions et compte, jamais de valeur). Avant P2-811 ce n'était pas un
  masquage ; **depuis P2-811 elle est masquée aussi**, en « identifiant », et le
  message devient « nombre dicté non reconnu, masqué : à vérifier ». Une phrase
  ordinaire dense en nombres (dates, montants) peut déclencher ce signalement, et
  donc ce masquage : voir le témoin et le point suivant.
- **Suite dictée abîmée masquée en « identifiant » (P2-811, décision 214, spec
  `agent/specs/P2-801.md`)** : une suite d'au moins 9 mots-nombres qu'aucune lecture
  ne valide (mot perdu, clé fausse) est masquée en `[IDENTIFIANT_n]`, confiance 0,3, avec
  « FR » juste devant si présent. Le type n'est pas deviné : ce peut être un NIR, un
  IBAN, ou autre chose. L'avertissement est gardé, pour que l'utilisateur sache
  pourquoi la réponse ignore ce passage. Mesuré par `Ecluse.redact` (graine 42, 2 420
  documents dictés abîmés) : en clair 987 → 7 (mot perdu) et 386 → 0 (clé fausse) ;
  graine 43 : 1 002 → 6 et 382 → 0 ; 0 document moins masqué, 0 restauration fausse sur
  11 890 documents. Les 7 restes : six ne laissent qu'un « et » ou un « fr » isolé, un
  est un NIR réduit à 7 mots, sous le seuil de 9, sans avertissement.
  **Ce que cela coûte, à ne pas cacher** :
  - **des séries de nombres de soin dictées (glycémies, tensions, poids) ont la même
    forme et sont masquées aussi.** Sur le témoin de soin synthétique
    (`bench/generate_corpus_series_soin.py`, 420 phrases par graine), la série est
    masquée dans 277 phrases (graine 42) et 303 (graine 43) : c'est un pire cas
    construit, **pas une fréquence** ; la part de telles séries dans de vraies dictées
    n'est pas connue. Ces phrases portaient déjà l'avertissement avant P2-811 ; ce qui
    change est que la réponse du modèle ne voit plus la série ;
  - **taux par famille, sur un second témoin de soin** (P2-857, `Ecluse.redact`,
    graines 42 et 43, 300 phrases synthétiques par famille, sans aucun identifiant ;
    masquées à tort, tous types confondus) : glycémies 111 et 95, tensions 84 et 82,
    poids 75 et 88, dosages 46 et 64, numéros de chambres 159 et 153. **Ce sont les
    taux de formes de phrases choisies, à parts égales, pas des fréquences réelles.**
    Est en cause une liste de nombres sans mot entre eux (espaces, virgules, « et ») ;
    les formes essayées où un mot revient (« puis », « sur », « virgule », une unité,
    « matin », « chambre ») ne sont pas masquées. Sur 1 500 phrases, 358 et 368 sont
    masquées en « identifiant » (P2-811) ; 117 et 114 le sont en « nir », comme avant
    P2-811, parfois dès 7 ou 8 mots-nombres. Coût accepté tel quel (décision 242) ;
  - derrière « code », « digicode » ou « mot de passe » (décision 214, D3 : un digicode
    ou un mot de passe est lui-même un secret), la suite est masquée aussi : 49 phrases
    sur 630 du témoin durci, 41 sur 630 d'un témoin neuf (graine 43), 337 sur 5 600 phrases
    ordinaires. Ce sont des masquages à tort assumés ; hors ces mots, 0 sur les mêmes
    témoins ;
  - une virgule entre la suite et un nombre qui suit peut être masquée avec elle ; elle
    revient à la restauration.

  **Hors périmètre** : une suite de moins de 9 mots-nombres n'est ni masquée ni signalée
  (voir « Pas de mot-nombre isolé » ci-dessus) ; une vraie transcription n'a pas été
  mesurée (banc synthétique) ; le temps de traitement de ce masquage n'est pas mesuré.
  Deux cas gardent l'ancien comportement (suite signalée, non masquée, message « non
  masquée ») : le masquage refusé dans l'aperçu, et une application qui fournit ses
  propres détecteurs.
- **Mot voisin qui coupe le signalement (P2-282)** : si « code », « digicode »,
  « mot de passe », « mdp » ou « pin » figure dans les 100 caractères qui précèdent
  la suite, sans libellé d'identifiant (nir, sécu, iban, rib, compte, banque,
  virement, rpps, finess, siren, adeli, identifiant…) dans la même fenêtre, la suite
  n'est pas signalée « non reconnu ». Mesuré par `Ecluse.redact` : signalements à tort
  sur le témoin durci 49 → 0 (graine 42, critère choisi après lecture de ce témoin) et
  41 → 0 sur un témoin neuf (graine 43) ; 0 → 0 sur le témoin d'origine (300).
  **Avertissement distinct (P2-299, décision du 26 novembre, point 3)** : la suite
  n'était pas masquée pour autant (elle l'est depuis P2-811, voir plus haut), et sans mot de plus elle partait sans aucun
  message (P2-292 : 6 214 identifiants dictés abîmés sur 6 580, soit 94,4 %, sans
  libellé, à au plus 100 caractères d'un mot voisin). Elle reçoit maintenant
  « suite de nombres dictés précédée d'un mot comme « code » : non masquée, à
  vérifier » (positions et compte, jamais la valeur), moins pressant que le
  signalement ordinaire. Sur les témoins de phrases ordinaires, cela fait 49
  (durci), 41 (neuf) et 0 (d'origine) avertissements distincts : ce sont les phrases
  que le signalement ordinaire signalait à tort avant P2-282 ; le prix de la garde
  est donc un message moins pressant sur des codes d'accès, au lieu de rien sur des
  identifiants. **Réserve** : un code d'accès dicté chiffre par chiffre reçoit ce
  message (et, depuis P2-811, est masqué) sans être une donnée personnelle ; le texte
  ne dit pas lequel des deux c'est.
- **FINESS dicté derrière un nom d'établissement (P2-271)** : le nom d'établissement
  qui chevauche un identifiant dicté validé est rogné autour de lui, les deux
  étendues sont gardées (avant P2-271, 6 à 9 FINESS sur 129 restaient en partie en
  clair, jusqu'à 17 caractères). Mesuré par `Ecluse.redact` : 129 / 129 couverts en
  entier sur chacune des cinq variantes dictées. Seul le nom d'établissement est
  rogné ; un autre type qui chevaucherait un identifiant dicté (adresse, nom)
  garde la règle du plus long.
- **Coût** : linéaire ; pour des centaines de milliers de caractères de mots-nombres
  sans identifiant, compter quelques secondes (la suite est lue par fenêtres de 240
  mots et un budget de lectures borné).

#### Âge en lettres (décision du 26 novembre)

Un âge dit ou écrit en toutes lettres (« quarante-cinq ans ») n'est ni masqué ni
signalé : il est hors lot depuis P2-155. Un âge seul n'identifie pas une
personne ; il compte dans un faisceau d'indices, que mesure le rapport de
ré-identification (§ 7), pas la détection.

### RIB sans IBAN (P2-1407)

Un RIB français écrit seul (banque 5, guichet 5, compte 11, clé 2) est masqué quand sa clé est juste :
collé, à blancs ou à tirets (mesure synthétique : 160 à 180 sur 200 en clair avant, 0 après). Restent en
clair : un RIB à clé fausse ou mal recopié (aucun avertissement), un autre découpage (groupes de quatre,
points, barres, chiffres répartis sur plusieurs lignes ou cellules séparées par des barres). La clé ne
discrimine qu'à un sur 97 : une référence de 23 chiffres de la même forme est masquée à tort dans
environ 1 cas sur 97.


## 3. Lieux et quasi-identifiants

Une adresse postale complète (numéro + type de voie + code postal + commune)
est masquée. Un simple nom de ville ou de lieu, mentionné sans cette
structure (« reçu à Nantes »), ne l'est pas.

Ce n'est pas un oubli : la généralisation géographique — remplacer un lieu
trop précis par une zone plus large — est un traitement **différent** du
masquage, prévu en phase 2. En attendant, un lieu isolé reste un
quasi-identifiant en clair dans le texte envoyé au LLM.

Depuis P2-04, `Ecluse.redact(texte, riskReference: référence)` ajoute un
**rapport de risque** (`RedactResult.risque`) qui repère le lieu, l'âge et la
profession de santé restés dans le texte masqué et estime la ré-identification.
Il **ne change pas le texte envoyé** : le lieu reste en clair tant que
l'application n'agit pas (la généralisation appliquée est prévue ensuite, à la
demande de l'appelant). Sans référence, rien n'est évalué et `risque` est nul.

**Pathologies : signalées, pas évaluées (P2-125 à P2-127).**
`extrairePathologies` repère les mentions de pathologie (table maison
validée, P2-110, et Orphanet), leur rattachement à une personne et leur négation.
Depuis P2-127, le rapport de risque **liste** les pathologies rattachées
(`RiskReport.pathologies`, et une ligne dans `limites`), mais elles **ne
comptent pas dans l'estimation** (aucune prévalence ne permet de chiffrer F)
et **restent en clair**, sauf les maladies rares depuis P2-143 (ci-dessous).
Depuis P2-135, le rapport
propose des généralisations (catégorie, puis « maladie rare » ou « maladie
chronique ») que l'application applique **sur demande**
(`appliquerGeneralisationsPathologie`), sans F chiffré ; les formes
adjectivales (« diabétique ») n'en reçoivent pas. Les maladies rares
ne sont repérées que si l'appelant a chargé `reference.rareDiseases`.

**Jamais « faible » quand un indice visible n'est pas compté (P2-1452).** Quand
le texte masqué garde un code postal, un lieu-dit (« hameau », « lieu-dit »),
une année de naissance sans âge (« né en 1944 »), un métier hors de ceux que
l'estimation compte (liste **fermée**), un ancien métier, une « maladie de X »
ou un « syndrome de X » (hors Alzheimer, Parkinson, Crohn ; ou une maladie
d'Orphanet si le catalogue est chargé), ou un indice du médico-social, la bande
rendue est **au mieux « moyen »**, et le rapport nomme le type de l'indice,
jamais sa valeur (`RiskReport.evaluation.indicesNonComptes`). F n'est **pas**
recalculé : il reste surestimé. **Ce que cela ne voit pas** : un métier absent
de la liste, un employeur, une maladie rare sans nom propre quand le catalogue
n'est pas chargé, deux personnes dans le même texte, tout indice dit autrement.
Un « faible » reste donc une estimation sur ce qui a été repéré, pas une
garantie. Un code à cinq chiffres qui n'est pas un code postal (hors unité,
« dossier », « n° ») plafonne aussi la bande.

**Fonctions du médico-social et mesure de protection : signalées, jamais
chiffrées (P2-471, décision 89).** Le rapport de risque
(`RiskReport.evaluation.indicesNonChiffres`, et une ligne dans `notes`) signale,
dans le texte masqué, une **liste fermée** de fonctions (moniteur d'atelier,
moniteur éducateur, éducateur spécialisé ou technique spécialisé, référent
éducatif, AES, AMP, mandataire judiciaire, tuteur, curateur, et leurs
féminins) et la mention d'une mesure de protection (tutelle, curatelle,
sauvegarde de justice, habilitation familiale, « mesure de protection »). Le
rapport donne le **type** et la position de chaque indice, jamais le texte.
**Aucun calcul de rareté** (aucune donnée d'effectifs de ces fonctions) : ces
indices n'entrent pas dans l'estimation (depuis P2-1452 ils interdisent
seulement la bande « faible »), ne changent pas le statut (« aucun
quasi-identifiant » reste dit tel quel, avec la note d'indices) et n'agissent
pas sur le texte envoyé, qui reste identique octet pour octet. Une fonction
absente de la liste n'est pas vue, et un mot de la liste hors sens médico-social
(« tuteur de stage ») est signalé à tort : le signalement est une alerte, pas un
verdict.

**Maladies rares masquées (P2-143).** Avec `Ecluse.redact(…, maladiesRares:
catalogue)` (catalogue **chargé**, sinon refus), une maladie rare non niée est masquée si
elle est rattachée à une personne (« atteinte de »), ou si le texte nomme
quelqu'un (« Mme Verdier. Diagnostic : maladie de Wilson »). Est rare : une mention d'Orphanet ; une mention de la
table maison qu'Orphanet connaît aussi (mucoviscidose, drépanocytose,
phénylcétonurie, maladie de Gaucher), sauf tuberculose et bilharziose ; une
mention de la table suivie d'un éponyme (« myopathie de Duchenne »). Mesure
(`run_maladies_rares_bench.dart`) : 51 sur 51 mentions rares du corpus P2-112
masquées (0 avant), aucune pathologie fréquente ni aucun mot du témoin
masqué. Sur 300 noms Orphanet tirés au hasard (graine 42, nom préféré tel
qu'écrit), 276 masqués en phrase rattachée ou qui nomme une personne, 0 en
phrase niée ou générale sans personne. Les 24 manqués sont des intitulés
longs (plus de mots que la fenêtre de repérage) ou à formule
(« 46,XY », « del(16) »). Les mentions de mucoviscidose et de drépanocytose
du corpus, annotées comme pathologies de la table maison, sont désormais
masquées : c'est voulu (maladies rares au sens d'Orphanet).
**Ce qui reste en clair** : une maladie rare non rattachée dans un texte où
aucun nom n'est détecté, un nom absent du catalogue ou écrit autrement, et
toute maladie rare quand l'application ne passe pas le catalogue. Le masquage retire aussi la mention du rapport de risque, qui ne
lit que le texte masqué.

**Lieux à tort et professions manquées, corrigés (P2-175).** Un patronyme
homonyme d'une commune de la référence publique (ex. « Chevrier »,
Haute-Savoie) n'est plus lu comme un second lieu quand il suit une civilité,
un titre ou un métier (sauf s'il suit un nom commun de lieu comme
« commune » ou « village »). Les abréviations « pneumo » et « gynéco » et les
graphies sans accent (« pediatre », « generaliste »...) sont désormais lues
comme une profession. Mesure (`ecluse_reid` seul, corpus QI) : précision
lieu 88,2 % → 100 % (réaliste) et 92,3 % → 100 % (adversarial) ; rappel
profession 96,2 % → 100 % (adversarial). **Reste possible** : un homonyme non
couvert par les motifs ajoutés (un nom commun de métier ou une civilité
absents des tables `_civiliteAvant` / `_nomCommunAvant`) resterait lu comme
un lieu ; aucun cas de ce type n'a été trouvé sur les corpus mesurés.

**Mots courants lus comme une commune : liste d'exclusion (P2-302, décision du
26 novembre, point 6).** La référence publique porte pour communes des mots
courants (« Son », « Aucun », « Salles », « La Réunion », « ARS »…). Lus comme un
lieu, ils fabriquaient un quasi-identifiant fantôme, et **un seul mot courant en
tête de phrase suffisait à faire passer un rapport de `evalue` à `nonEvaluable`**
(`agent/specs/P2-287.md` § 5). `motsCourantsSansLieu` (`ecluse_reid`, 21 mots,
extensible) les écarte, **sauf derrière un locatif écrit en minuscules** (« né à La
Réunion », « habite à Fontaine »). Mesuré par `Ecluse.redact` avec référence, graine
42 : documents du corpus sans personne (60 000) portant un lieu qui est un mot courant
17 333 → 0 ; lieux de mots courants écartés 18 650 sur 18 653 (les 3 restants sont
« Chevrier », volontairement hors liste) ; 0 lieu perdu sur les corpus de
quasi-identifiants (320 et 396 lieux lus avant et après) ; sonde isolée de 112 mots,
15 lus comme un lieu → 0 ; sonde combinée : les 7 mots qui faisaient perdre le rapport le
laissent évalué (bande moyen, F = 31,6, comme sans la phrase). **La liste ne couvre que
ce qu'elle contient** : elle est écrite d'après les mots observés dans les corpus
synthétiques du dépôt et la sonde de 112 mots, donc le « 0 perdu » et le « 100 % écartés »
mesurent ce qu'elle couvre, pas ce qu'elle manque ; tout autre mot courant homonyme d'une
commune reste lu comme un lieu. **Coût assumé** : un vrai lieu de la liste écrit sans
locatif en minuscules (« Domicile : Fontaine », « Mont (25) », un titre « Résidence De
Salles ») n'est plus lu ; le rapport de risque l'ignore (fausse rassurance possible, du côté
d'un F plus grand), le masquage du texte n'est pas concerné. « Plan » seul est aussi dans
la liste (sans lui, exclure « Le Plan » laissait « Plan »).

**QI par `Ecluse.redact` : patronyme en clair derrière un métier sans
civilité (P2-175, non corrigé).** La ligne « QI par `Ecluse.redact` » du
tableau de bord (`bench/score_qi_redact.py`) mesure, sur le texte que
`Ecluse.redact` laisse réellement partir (pas `ecluse_reid` seul), si le
patronyme de la personne reste lisible. Un patronyme qui suit un métier
**hors périmètre** d'`ecluse_reid` (infirmière, kinésithérapeute,
orthophoniste, aide-soignante, ergothérapeute, diététicienne) sans civilité
(« L'infirmière Chevrier », « Le kinésithérapeute Marchand ») n'est pas
masqué : `NameDetector` (`ecluse_redact`) ne déclenche que sur une civilité
(M., Mme, Dr...) ou un titre professionnel d'un ensemble fermé, jamais sur un
nom de métier quelconque. Mesuré sur le corpus QI adversarial : 29 documents
sur 400 (0 sur 400 en réaliste, où ce tour de phrase n'apparaît pas). Non
corrigé ici (hors périmètre de ce volet, la correction porterait sur
`NameDetector`, pas sur `ecluse_reid`) ; à reprendre dans une tâche dédiée si
le mainteneur le juge prioritaire.

## 4. Fichiers pris en charge (`ecluse_ingest`)

Sont ingérés par défaut : `.txt`, `.md`, `.csv`, `.tsv`, `.json`, `.html`/`.htm` et `.xml`
(lus comme du **texte brut** : UTF-8 strict, sans rendu, voir P2-67 en § 5.2.10),
et `.pdf` à texte natif. Tout autre format est refusé avec un motif.

**Word et LibreOffice Writer en option (P2-777, P2-780).** `.docx` et `.odt` ne sont lus que
si l'application les demande, par le paramètre `formats` d'`ingestFile`
(`{...formatsParDefaut, ...formatsBureautiques}`) ; la démo les active et l'écrit au démarrage.
Sans cette demande, le fichier est refusé **avant toute lecture de ses octets**
(`format_non_active`), et un refus journalisé porte le motif `unsupported_format`, le même que
pour un format inconnu : le rapport DPO ne distingue donc pas les deux cas.
Les limites de `.docx` et `.odt` décrites plus bas valent quand ces formats sont activés.
Test : `formats_en_option_test.dart`.

**Ce qui n'est pas lu dans un `.docx` et un `.odt` (P2-875, P2-896).**

- **Texte supprimé** en suivi des modifications : non lu. **Texte déplacé** d'un `.docx` : non lu
  à son point de départ, lu à son arrivée. **Texte inséré** et non encore accepté : **lu**.
- **Commentaires** : non lus.
- **En-têtes et pieds de page** : non lus. **Notes** de bas de page et de fin : non lues dans un
  `.docx`, mais **lues avec le corps** dans un `.odt`.
  Dans ce cas, le numéro d'appel est collé au texte de la note et au mot qui le précède : un
  établissement ou une date de naissance placés au début d'une note peuvent rester en clair.
- **Avertissement** (`ignored_parts`) : levé pour les en-têtes, pieds de page et notes non lus qui
  portent du texte, pour les commentaires, et pour un `.odt` qui porte un suivi des modifications
  (même fait de seules insertions). Pour un `.docx`, il est levé quand du texte **supprimé** ou
  **déplacé** du corps a été écarté (P2-1442), mais pas pour de seules insertions, ni pour une
  suppression de mise en forme, de tabulation ou de blancs.
- **SmartArt, graphiques, équations et contenu importé** (`altChunk`) d'un `.docx` : affichés par
  Word mais non lus, avec l'avertissement `ignored_parts` (P2-1316).
- **Graphiques, équations et autres objets incorporés** d'un `.odt` : non lus, avec
  l'avertissement `ignored_parts` quand ils portent du texte (P2-1331).
- **Espaces codées** d'un `.odt` (`text:s`) : rendues par **une** espace, là où il n'y en a pas
  déjà. L'alignement fait d'espaces répétées n'est pas reproduit.
- **Image ou forme entre deux mots** d'un `.docx` ou d'un `.odt`, sans espace : une espace est
  ajoutée devant un mot à majuscule, ou un nombre qui suit une lettre. Sinon les deux mots sortent
  collés (deux mots en minuscules, ou en capitales quand le second n'est pas suivi d'une minuscule),
  pour ne pas couper un nom ou un numéro autour d'une image ancrée au milieu : un nom peut alors
  rester en clair.
- **Sans lecture ni avertissement** dans un `.docx` : texte de remplacement d'une forme, propriétés
  du fichier, auteur d'une modification suivie, code de champ, cible d'un lien.

Tests : `suivi_des_modifications_test.dart`, `contenus_non_lus_test.dart`.

**PDF.** Un PDF n'est accepté que si Écluse peut affirmer que **tout son
contenu informatif est du texte lu** ; sinon le document entier est refusé,
avec un motif stable (`IngestRefused.code`) :

| Motif | Cas |
|---|---|
| `sans_texte` | scan pur, image avec quelques caractères |
| `partiellement_numerise` | pages de texte et pages image mêlées (pages listées) |
| `numerise_couche_ocr` | texte invisible (`3 Tr`) laissé par un OCR sur un scan |
| `texte_illisible` | police sans table `ToUnicode`, caractères de zone privée / U+FFFD, bruit hors du jeu de caractères d'un texte français ; **document sans page lue** (un PDF sans page : `texte_illisible` depuis P2-699, journalisé `unreadable` et non `pdf_image`) |
| `chiffre` | PDF chiffré, **même ouvrable sans mot de passe** |
| `malforme` | pas d'en-tête, pas de `%%EOF`, `startxref` qui ne pointe pas sur une table de références, bibliothèque en échec |
| `plafond_operateurs` | travail estimé au-delà du plafond **de la page** (affichages de glyphes Type3 rejeux compris, P2-589 ; poids de chaque ombre `sh`, P2-610 et P2-617) ou au-delà du **budget du document** (P2-602, étendu aux polices Type3 par P2-609). Message fixe, aucun nombre lu dans le fichier. Détail dans les sections sur ces plafonds, plus bas |
| `plafond_executions_formulaires` | un motif de pavage dont la cellule dessine des formulaires, rempli plus de fois que le seuil (P2-546, partie E ci-dessous). Message fixe |
| `plafond_taille`, `plafond_pages`, `plafond_duree` | plus de 50 Mo de fichier, ou flux décompressés de plus de 32 Mio pour une page ou 128 Mio pour le document (P2-430) ; plus de 200 pages ; plus de 30 s |
| `filtre_non_pris_en_charge` | flux compressé dont les paramètres de décompression ne sont pas pris en charge par la mesure des octets décodés : prédicteur hors de la norme (autre que 1, 2 et 10 à 15), nombre de composantes, de bits par composante ou de colonnes hors des valeurs admises (P2-460). Le flux n'est pas décodé ; le message ne cite ni le paramètre ni sa valeur. Une ligne de prédicteur plus longue que le plafond reste `plafond_taille` |
| `imbrication_excessive` | formulaires, motifs de pavage ou procédures de glyphe de polices Type3 imbriqués sur plus de huit niveaux (P2-466, décision du mainteneur du 9 décembre 2026). La bibliothèque ne lit pas le texte au-delà : le PDF était accepté sans ce texte, et la mesure des octets décodés s'y arrêtait. Le message est fixe |
| `type3_ressource_citee` | police Type3 dont un glyphe cite une autre ressource (police, formulaire ou image, état graphique, dégradé, motif, espace de couleur nommé), nommée par un contenu lu ou choisie par l'état graphique d'un contenu lu (P2-498, P2-530). Le texte du glyphe était perdu sans avertissement. **Lue depuis P2-1544** : une police d'émojis en images (voir plus bas). Message fixe. Voir [la liste des refus de PDF sains](#refus-motivés-de-pdf-sains-et-sur-masquage-accepté-depuis-le-10-décembre-2026-p2-534-décision-106) |
| `texte_masque_souple` | texte affiché dans le groupe `/G` d'un masque souple cité par un contenu lu (P2-518) : la bibliothèque exécute ce groupe pour calculer le masque, pas pour la page, et ce texte était absent de l'extraction. Message fixe |
| `texte_taille_nulle` | texte affiché en taille de police nulle (taille `0`, `0.0`, absente ou non numérique), ou **avant toute police** (tête de page, cellule de motif de pavage, formulaire qui en hérite). La bibliothèque ne l'extrait pas : le PDF était accepté sans ce texte, sans refus (perte ancienne relevée par la sonde de #955). Refusé depuis P2-587 (#976, décision 120 ; décision 123), règle 4 de CLAUDE.md. Message fixe, sans valeur du document. Voir [ce que le motif couvre ou non](#texte-en-taille-de-police-nulle--ce-que-texte_taille_nulle-couvre-ou-non-p2-594) |

Le refus d'un PDF tronqué, à table `xref` cassée ou chiffré sans mot de passe
est une **politique** d'Écluse, pas la conséquence d'un échec de lecture : la
bibliothèque (`pdf_graphics`, version fixée) reconstruit sans erreur ces
fichiers ; un contrôle de structure préalable les refuse.

Avertissements (`IngestedText.warnings`) pour ce qui n'est **pas lu** :
`images_non_traitees:<pages>` (image sur une page de texte : tampon,
signature), `metadonnees_non_extraites`, `annotations_non_extraites`,
`formulaires_non_extraits`, `javascript_ignore` (jamais exécuté),
`pages_blanches:<n>`. **Le contenu des métadonnées, annotations et champs de
formulaire n'est pas détecté** : il peut contenir un identifiant.

Limites propres au PDF :

- **Tableau sur plusieurs pages** (P2-1491). Les pages sont jointes sans ligne
  vide, pour que l'en-tête vaille jusqu'au bout, seulement quand la dernière
  ligne d'une page et la première de la suivante ont autant de colonnes et
  portent, dans une même colonne, une date en chiffres, un numéro d'au
  moins huit chiffres ou un matricule d'une ou deux lettres et d'au moins
  quatre chiffres (P2-1533). **Restent séparées**, avec la perte de l'en-tête à
  partir de la deuxième page : un tableau sans date ni long numéro (noms et
  services seuls), une page qui finit par un numéro de page ou un pied de
  page, une dernière page d'une seule rangée. Un second tableau dont
  l'en-tête porte lui-même des dates aux mêmes places (un planning) serait,
  à l'inverse, lu sous le premier en-tête. Mesuré sur 357 rangées produites
  par LibreOffice (données inventées, trois graines) : 60 à 61 dates de
  naissance en clair avant, 0 après.
- **Dates de naissance sous des colonnes douteuses** (P2-1533). Un PDF dont
  les colonnes sont douteuses, qui dit « naissance », « né le » ou « DDN » et
  porte au moins deux rangées tabulées datées, est **refusé** : la date ne se
  rattache plus à son en-tête. Passent encore : un tableau d'une seule
  personne, des rangées sans aucune tabulation, une colonne nommée autrement
  (« DN », « DOB »), et des colonnes mal lues que l'extraction ne juge pas
  douteuses. Une lettre à deux colonnes qui remplit les trois conditions est
  refusée à tort.
- **Dates de naissance sous un en-tête soudé** (P2-1577). Sans colonnes
  douteuses, un PDF est aussi **refusé** quand une rangée d'au moins trois
  cellules porte une date sous un en-tête de naissance qui ne la couvre pas :
  libellé fondu avec son voisin, ou rangée d'un autre nombre de colonnes.
  Passent encore : une rangée de deux cellules, des rangées sans tabulation,
  une page suivante séparée par une ligne vide, un en-tête qui n'écrit que
  « Naissance », « DN » ou « DOB » au milieu d'une cellule soudée. Refusé à
  tort : un tableau lisible dont une rangée datée a un autre nombre de
  colonnes que l'en-tête. Mesuré sur 120 plannings PDF inventés (graines 1523
  et 9901) : Chromium, 463 dates de naissance sur 469 en clair avant, 18
  documents lus qui sont maintenant refusés (60 refus sur 60, aucun planning
  imprimé par ce navigateur n'est plus lu) ; LibreOffice, résultats
  identiques.
- **Cellule repliée** (P2-1533). Une cellule sur une ou deux lignes suivie du
  reste de sa rangée est recollée quand le nombre de colonnes le prouve. Les
  autres formes de repli referment toujours le tableau. Mesuré sur trente
  plannings inventés rendus en PDF par LibreOffice (graine 1523) : 75 dates de
  naissance sur 75, 150 matricules et 23 noms en clair avant ; 0 date, 19
  matricules et 1 nom après, tous dans des documents qui portent
  `colonnes_douteuses` ; **16 documents sur 30 refusés** (9 avant).

- **Nom de famille replié** (P2-1543). « Nom⏎Prénom⏎reste de la rangée » est
  masqué quand le nom est seul sur sa ligne, le prénom connu, et la rangée
  reprend par un matricule ou une cellule vide devant une tabulation. Restent
  en clair : un prénom hors des listes, une rangée qui reprend par un mot
  (« Matin⇥Soir »), un nom coupé sur deux lignes. Mesuré sur 100 plannings
  étroits inventés (graine 1535) : sur les 34 PDF lus, 60 noms repliés sur 86
  en clair avant, 0 après ; 66 refusés, inchangé.

- **Émojis en images** (P2-1544). Une police Type3 est lue quand chaque glyphe
  ne pose que des images (`/Image`) et annonce, par `/ToUnicode`, des symboles
  seulement (ni lettre ni chiffre) ; la page porte alors
  `images_non_traitees`. Ce que la règle ne ferme pas : une image de texte
  derrière un symbole annoncé (un « ⚠ » qui montre un nom) n'est pas lue,
  comme toute image d'une page. L'émoji écrit en tête de ligne ressort en fin
  de ligne. Essayé sur des exports de LibreOffice (police Noto Color Emoji)
  seulement ; aucun PDF de Word ni d'un navigateur ; les polices d'émojis
  vectorielles ne sont pas essayées. Une page très courte faite surtout de
  symboles reste refusée par la garde de qualité du texte.
- **Ordre de lecture** (colonnes, tableaux) et **coupures de ligne** : un
  identifiant coupé par une fin de ligne entre deux groupes de chiffres est
  détecté depuis P2-38 ; une césure au milieu d'un groupe, ou une coupure
  après une lettre, peut encore échapper à la détection.
- Une image atteinte seulement par un XObject de formulaire n'est pas vue
  (pas d'avertissement `images_non_traitees`). Une page de texte avec une
  image qui porte du texte (texte incrusté dans une image) est acceptée avec
  avertissement ; le texte de l'image n'est pas lu.
- Le plafond de durée est vérifié **entre** les pages, et entre les pages
  relues pour les éléments hors texte (P2-430) ; une seule page
  pathologique ne peut pas être interrompue.
- Plafond des flux décompressés (P2-430) : il couvre les flux de contenu
  des pages et les XObjects de formulaire de leurs ressources (huit
  niveaux), mesurés avant le décodage par la bibliothèque. Depuis P2-459,
  P2-465 et P2-466 il couvre aussi les tables `/ToUnicode`, les programmes de
  police, les `/CIDToGIDMap`, les motifs de pavage et les procédures de glyphe
  Type3 ; il ne couvre pas les apparences d'annotations (non lues). La taille
  d'un flux `LZWDecode` est **calculée exactement** (P2-455) : seul un LZW
  réellement plus gros que le plafond est refusé ; `RunLengthDecode` garde le pire
  gonflement (64 fois) ; `CCITTFaxDecode` est refusé (`pdf_graphics_source.dart`). (Test : `pdf_to_unicode_test.dart`.)
- Seuils de départ non calibrés sur des documents réels (aucun n'est
  utilisé) : 20 caractères alphanumériques pour qu'une page « ait du texte »,
  5 % de caractères parasites, 50 % de lettres/chiffres. Mesure sur le jeu
  synthétique : 18 fichiers, tous conformes à `bench/pdf/expected.json` ;
  200 pages de 30 lignes en ~0,3 s.
- `pdf_graphics` est récent (dix versions majeures en trois semaines au moment
  du choix), à mainteneur unique, et exige Dart ≥ 3.5. Ses dépendances
  transitives (dont `bidi`) n'ont pas été auditées par nous. La version est
  fixée exactement.

**Aucune image, aucun scan, aucun manuscrit n'est traité.** Un OCR ou une
reconnaissance manuscrite introduirait des erreurs de lecture qui feraient
échouer silencieusement la validation structurelle : un chiffre mal reconnu
dans un NIR le fait rejeter comme invalide — et donc **fuir en clair**.
C'est une posture assumée, pas une limite technique temporaire.

### Tableurs en option, `.xlsx` et `.ods` (P2-810, P2-816, P2-817)

`.xlsx` et `.ods` suivent la même règle, avec leur propre ensemble, `formatsTableurs` : activer
`formatsBureautiques` ne les active pas. La démo les active. `.xls`, `.xlsm`, `.xlsb`, `.xltx` et
`.ots` sont toujours refusés (`format_non_traite`). Le lecteur rend les valeurs **affichées**, une
ligne par ligne du tableau. Il ne réécrit jamais le classeur.

| Dans le classeur | Ce que fait Écluse |
|---|---|
| Feuille, ligne, colonne ou case masquée, ligne filtrée | non lue, signalée (`contenu_masque_non_lu`) |
| Commentaire, graphique, lien, nom défini, en-tête, tableau croisé | non lu, signalé (`ignored_parts`) |
| Formule | seul son dernier résultat enregistré est lu, signalée (`formules_non_extraites`) ; sans résultat enregistré, fichier refusé (`valeur_formule_absente`) |
| Pourcentage, monnaie, format conditionnel | valeur brute, signalée (`formats_non_appliques`) |
| Nombre de plus de 15 chiffres | déjà arrondi par le tableur, signalé (`nombres_arrondis`) : un identifiant ainsi abîmé peut rester en clair |
| Nombre de 8 ou 9 chiffres | signalé (`zeros_de_tete_peut_etre_perdus`) : un téléphone ou un FINESS a peut-être perdu son zéro |

**Ce qui peut rester en clair :**

- **Un zéro de tête perdu, hors d'une colonne reconnue.** « 612345678 » est masqué sous un en-tête de
  téléphone, huit chiffres à clé juste sous un en-tête FINESS (P2-818). Sous un autre en-tête, ou
  sans en-tête, la valeur peut partir en clair.
- **Colonnes « Occupant » et « Qui »** (P2-1720). Un nom seul ou « J. Nom » y est masqué ; « Qui » n'est lu
  que dans un tableau qui a une colonne « Chambre » ou « Lit ». La case masquée n'est ni reprise ailleurs dans le
  texte ni apprise par le dossier. **Masqués à tort** : un mot ordinaire absent des listes (« Plomberie »,
  « Départ », « Volet ») ou un service (« Oncologie »). Sur 40 mots d'usage non prévus par ces listes, 160 cases
  sur 320 sont masquées. **Restent en clair**, comme avant : un patronyme homonyme d'une commune, d'un mot courant
  ou d'un état de chambre, et un patronyme de cinq lettres au plus écrit en capitales.
- **Un tableau sans ligne d'en-tête.** Mesure de la spec P2-809 (100 tableaux synthétiques, graine 42,
  `Ecluse.redact`) : 500 dates de naissance sur 500 et 34 noms sur 500 en clair sans en-tête, 0 avec.
- **En-têtes abrégés ou coupés entre guillemets** (P2-1296). « NOM_PAT », « PRE_PAT », « NOMPAT »,
  « PRENPAT », « PAT_NOM » et une cellule d'en-tête passée à la ligne sont lus, par listes fermées.
  Un tableau mal formé sous un tel en-tête n'est pas refusé. Une colonne unique (« NOM_PAT » puis des
  noms) reste en clair. « Patient Name » et « Job Title » en en-tête restent masqués à tort.
- **En-têtes anglais** (P2-1356). « Full Name », « Patient Name », « Resident Name », « Client Name »,
  « Customer Name », « Employee », « Employee Name », « Staff Name », « Contact Name », « Tenant Name »,
  « Guardian Name », « Beneficiary Name », « Legal Name » et « Maiden Name » désignent une colonne de
  personnes. Liste fermée : sous « Name » seul, « Display Name », « Manager » ou « Next of Kin », un
  patronyme que rien d'autre ne reconnaît reste en clair.
- **Une valeur cachée par le format `"";"";"";""` dans un `.xlsx`.** Elle est lue comme une valeur
  visible, sans le signalement des cases masquées (essai du 20 décembre 2026). Celle que cache le
  format `;;;` ne l'est pas. LibreOffice écrit la première forme quand il convertit la seconde. Le
  texte lu passe par la détection, mais l'utilisateur ignore qu'il part.

**Mesuré** : les mêmes 100 tableaux écrits en `.xlsx` et en `.ods` ne laissent aucune valeur en clair
sur 500 dans chacune des sept colonnes d'identité. **Non vérifié** : aucun fichier écrit par Excel ou
Google Sheets n'a été essayé, seulement des classeurs fabriqués par les tests, `openpyxl` et
LibreOffice.

### Présentations en option, `.pptx` et `.odp` (P2-1243, P2-1187, P2-1188)

Lues seulement si l'application les demande (`formatsPresentations` ; la démo
les active). Sont lus : titres, corps, zones de texte, formes groupées,
tableaux et notes du présentateur.

- **Ordre de lecture** : les diapositives suivent l'ordre de la présentation ;
  dans une diapositive, le texte sort dans **l'ordre du fichier** (ordre
  d'empilement), sans tri par position. Un titre peut suivre le corps du texte.
  Relisez l'aperçu avant l'envoi.
- **Non lus, signalés** : diapositives, formes et cases masquées (comptées),
  commentaires, texte des masques et dispositions, pieds de page déclarés d'un
  `.odp`, texte de remplacement des images, graphiques, SmartArt, équations,
  objets incorporés ; les images ont leur avertissement.
- **Refusés** : mot de passe, XML douteux, archive trop dense, présentation
  sans texte faite d'images ou d'objets ; `.ppt`, `.pptm`, `.ppsx`, `.potx`.
- **Non vérifié** : aucun fichier écrit par Microsoft PowerPoint n'a été
  essayé ; en `.odp`, une forme posée sur un calque invisible serait lue.

### Intégrité des archives `.docx` et `.odt` (P2-27)

Un `.docx` ou `.odt` dont le contenu ne correspond plus à la somme de contrôle
(CRC-32) de l'archive est **refusé** (« archive corrompue »). Avant P2-27,
`package:archive` 4.x ne vérifiait pas ce CRC (son option `verify` est sans
effet dans la version utilisée) : sur 4 000 `.docx` synthétiques abîmés au hasard
(graine 42 : octets modifiés, tronqués, supprimés ou insérés), 81 étaient lus avec
un texte **altéré** (« JulienGVasseur ») et 34 avec un texte vide, tous comme des
succès. Après : 0 texte altéré, 0 texte vide, 0 exception ; 3 654 refus, 346
fichiers lus à l'identique (octets sans effet sur le contenu). Un fichier fabriqué
avec un CRC volontairement faux pour un contenu modifié passe, bien sûr : le CRC
détecte l'accident, pas l'adversaire. Les PDF (lecteur maison) ne sont pas concernés
par cette vérification.

### Plafonds et ambiguïtés des archives `.docx` et `.odt` (P2-733, P2-741 à P2-744)

Issus de la mesure P2-730 (558 dépôts hostiles contre la démo, chemin : ingestion seule,
`ingestFile`) ; tous les contenus de test sont synthétiques :

- **Parties non lues d'un `.docx` (P2-741).** Les en-têtes, pieds de page et notes ne sont
  décompressés que pour savoir s'ils contiennent du texte. Un **budget commun de 8 Mio**
  d'octets décompressés (`maxSafeIgnoredPartsBytes`) vaut pour toutes ces parties ; au-delà,
  l'avertissement `ignored_parts` est levé **sans lire la suite**, par prudence, et le corps
  du document reste lu. Avant, 60 en-têtes de 49 Mio de blancs tenaient dans 3 Mo et gelaient
  la démo plus de 60 s. Test : `docx_budget_parties_non_lues_test.dart`.
- **Texte extrait trop long (P2-742).** Le plafond de 50 Mio ne bornait que le XML
  décompressé, pas le texte qu'on en tire (une cellule fusionnée de 40 octets rend 64
  tabulations : un `.docx` de 108 ko donnait 64 millions de caractères en 12 à 15 s). Au-delà de
  **2 Mi caractères** (`maxSafeExtractedChars`), le texte est refusé `archive_trop_dense`, sans
  lire la suite, pour un `.docx` comme pour un `.odt`. Test : `texte_extrait_trop_long_test.dart`.
- **Entrée lue en double (P2-743).** Une archive qui porte deux fois `word/document.xml`
  (ou `content.xml` pour un `.odt`), casse ignorée, est **refusée** par un message fixe
  (« figure plusieurs fois dans l'archive (contenu ambigu) »), car la bibliothèque ZIP garde
  la dernière et un autre logiciel peut montrer la première. Ce refus n'a **pas de code
  stable** : le journal d'audit le range sous `other`. Test : `entree_lue_en_double_test.dart`.
- **Entité XML déclarée (P2-733).** Un `.docx` ou `.odt` dont le XML déclare une entité
  (`<!ENTITY`) est refusé `xml_malforme`, par un message fixe. Avec le XML tronqué ou mal
  emboîté, ce motif est rangé par le journal d'audit sous `unreadable` (P2-693, P2-744), et
  `archive_trop_dense` sous `too_large`.
- **Ce qui ne change pas.** Un refus reste un refus avec motif, jamais un « rien à masquer ».
  Aucune de ces limites n'a été mesurée sur de vrais fichiers.

### PDF abîmés : pages perdues (P2-28)

Sur 1 500 copies de `bench/pdf/texte_multipage.pdf` abîmées au hasard (graine 42,
script jetable), 63 étaient lues comme des succès **sans une page** et sans
avertissement (exemple : la page 3, celle du RPPS et de l'IBAN, disparaissait de
l'arbre des pages). La page perdue n'est pas envoyée au tiers (seul le texte extrait
est masqué puis envoyé), mais l'utilisateur croit avoir traité tout le document.
Depuis P2-28, un PDF qui contient plus d'objets `/Type /Page` en clair que de pages
atteignables est refusé (motif `malforme`). Après : 6 cas restants sur 1 500 (-90 %),
1 080 refus au lieu de 1 020, 0 exception, et les 40 PDF intacts du jeu de bench sont
toujours acceptés ou refusés comme avant. **Limites** : (1) les objets de page rangés
dans un flux compressé ne sont pas comptés (l'écart ne joue que dans un sens) ; (2) un
PDF mis à jour par ajout peut contenir d'anciennes versions d'une page et être refusé à
tort : refus explicite, à mesurer sur de vrais fichiers ; (3) un octet modifié dans le
texte d'une page, sans effet sur la structure, n'est pas détecté (un PDF n'a pas de
somme de contrôle) : 82 sur 1 500 copies sont lues avec un texte différent.

### PDF à polices Type3 qui citent d'autres ressources : texte perdu sans refus (P2-497)

*État actuel : ces documents sont **refusés** `type3_ressource_citee` depuis P2-498 (#859) et P2-530 (#896) ; la description qui suit est celle d'avant ces refus. Ne reste perdu sans refus que ce que la règle ne juge pas : une police choisie par `gs /Font` sans Type3, une apparence d'annotation (tests `pdf_type3_ressource_citee_test.dart`).*

Une police Type3 dessine chacun de ses caractères avec une petite procédure (`/CharProcs`),
que la bibliothèque exécute comme un contenu. Quand cette procédure affiche du texte (`Tf`),
dessine un formulaire (`Do`) ou cite une autre police Type3, **le texte qu'elle porte peut
être perdu sans avertissement** : le PDF est accepté, la ligne de page est lue, le texte
« profond » manque. Ce texte n'est pas envoyé en clair au tiers, il est absent ; mais
l'utilisateur croit avoir traité tout le document (règle 4 : refus explicite plutôt
qu'échec silencieux).

Cas mesurés sur `main`, sur des PDF synthétiques :

- **Type3 sans `/Resources`.** D'après la sonde, la bibliothèque exécute ses glyphes avec
  des ressources vides, et non avec celles de la page qui l'appelle. Sonde sur #845 (P2-484, PR fermée
  sans fusion) : chaînes de 2 à 8 Type3 sans `/Resources`, glyphe qui dessine 1, 2 ou
  7 formulaires imbriqués, cycles de 2 ou 3 Type3, formulaires et Type3 alternés. Le
  texte profond est perdu dans 23 cas au 1er passage et 35 au 2e.
- **Type3 à `/Resources` propres.** Sur les témoins de P2-498, une Type3 dont le glyphe
  affiche du texte en Helvetica sans `/ToUnicode` le perd aussi, tout comme un glyphe qui
  choisit sa police par `gs` ou pose un motif par `sc`. Avec une `/ToUnicode`, le même
  montage est lu (témoin de P2-466, « x a »). La cause n'est pas établie.
- Une chaîne de plus de huit niveaux reste refusée (`imbrication_excessive`, P2-466). Seuls
  les montages de huit niveaux au plus sont concernés.

#845 (P2-484) cherchait à lire des Type3 sans `/Resources` que `main` refuse pour
imbrication ; ses sondes ont relevé la perte décrite ici, qu'elle ne corrigeait pas. Elle
a été fermée sans fusion (décision 96) : à sa 3e sonde, elle introduisait une boucle sans
fin, un arrêt pour mémoire et 62 nouvelles pertes silencieuses. La perte décrite ici reste
donc entière sur `main` avant P2-498. **Mise à jour du 11 décembre 2026 :** la règle qui n'ajoute que des
refus (P2-498, #859 : refuser toute Type3 dont un glyphe cite une autre ressource) est fusionnée, et P2-530
(#896) l'étend aux Type3 choisies par un état graphique ; ces documents sont refusés `type3_ressource_citee`. Ce
que ce refus coûte en PDF sains est listé dans la [partie A](#refus-motivés-de-pdf-sains-et-sur-masquage-accepté-depuis-le-10-décembre-2026-p2-534-décision-106)
de la section sur les refus de PDF sains. La perte reste entière pour ce que la règle ne juge pas (police choisie par
`gs /Font` sans Type3, apparence d'annotation).

**Deux écritures de plus refusées (P2-813).** P2-498 découpait les glyphes autrement que la bibliothèque, et deux
écritures lui échappaient : le PDF était accepté sans le texte du glyphe (mesure P2-806). Elles sont refusées
`type3_ressource_citee` :

- une image en ligne dont la fin `EI` est collée aux données, suivie d'un texte (`ID …\xffEI BT /F1 500 Tf (…) Tj ET`) ;
- un nombre collé à l'opérateur (`/Fm 0Do`), **même quand le texte était lu** (police à `/Resources` propres), comme
  `/Fm Do` avant elle.

Ces écritures sont fabriquées ; aucun outil connu ne les produit. **Reste lu sans refus** : un glyphe dont le texte est
avalé par une chaîne hexadécimale jamais fermée (`<`) ou par une image sans aucun `EI`. Rien n'indique alors que ce
texte devait s'afficher.

### Texte en taille de police nulle : ce que `texte_taille_nulle` couvre ou non (P2-594)

Avec `pdf_graphics` 16.2.0, une chaîne affichée en **taille de police nulle**, ou **avant toute police**, n'est pas
extraite. Le PDF était accepté, la ligne de page lue, et ce texte absent sans avertissement : l'utilisateur croyait avoir
traité tout le document (règle 4). Ce texte n'est pas envoyé en clair au tiers, il est absent du texte traité. Depuis
P2-587 (#976, décision 120, relevé par la décision 123), ces PDF sont **refusés** avec le motif `texte_taille_nulle`.
Chemin : `ingestPdf`, PDF synthétiques (aucun PDF réel : règle 1). Le refus ne change pas l'extraction, il n'ajoute
qu'un verdict.

**Ce qui est refusé** (17 constructions sur 17 perdues sur `main` avant P2-587, 17 refusées après) :

- `Tf` de taille `0`, `0.0`, `-0`, `-.0`, absente ou non numérique, suivi d'un affichage `Tj`, `TJ`, `'` ou `"` ;
  `Tf` hors de `BT`, ou resté actif après `ET` ;
- un affichage placé avant tout `Tf` (tête de page, tête de cellule de motif de pavage, où la bibliothèque repart d'un
  état neuf) ;
- un formulaire dessiné par `Do` qui hérite de la taille 0 ou la pose ;
- une police Type3 affichée en taille 0.

Toute chaîne **non vide** compte, même faite d'espaces : ses octets ne disent rien du texte sans la police. Exemple
synthétique, nom inventé : `BT /F1 0 Tf 40 700 Td (Mme ZORGLUB Odile) Tj ET` sous une ligne en taille 12. Avant :
lu sans « Mme ZORGLUB Odile », sans refus. Après : refus `texte_taille_nulle`. Le message est fixe et ne cite ni valeur,
ni nom de police.

**Ce qui reste lu** (13 témoins identiques à `main`) : `0 Tz`, une taille minuscule (1e-6) ou négative, une matrice
`Tm` ou `cm` nulle (la bibliothèque lit ce texte) ; une taille 0 rétablie par `Q` ou suivie d'une taille non nulle ; une
chaîne vide ou un `TJ` sans chaîne ; un formulaire jamais dessiné. `3 Tr` garde son motif `numerise_couche_ocr`.

**Ce que le motif ne couvre pas, ou pas encore.** Les deux premières puces sont **corrigées** (gardées comme historique) ; la perte sans refus reste entière dans les suivantes :

- **Formulaire partagé sans `/Resources`** (défaut ancien, sonde de #976, corrigé par #983, tâche P2-593, fusionnée le 12
  décembre ; d'après la description de #983, les montages de la sonde sont refusés `texte_taille_nulle` ; non rejoué
  pour cette ligne). Un formulaire sans `/Resources` hérite de celles de son appelant ; la détection mémorisait son
  résultat sans tenir compte de ces ressources. Rejoué sur `main` avant #983 (30f355f, `ingestPdf`) : une page qui dessine deux formulaires `/A1` et `/A2`, tous
  deux appelant le même formulaire sans `/Resources` qui dessine `/Fx`, avec `/Fx` sain dans `/A1` et
  `BT /F1 0 Tf 40 700 Td (Mme ZORGLUB Odile) Tj ET` dans `/A2` : PDF lu sans cette ligne, sans refus. Le même montage
  avec `/Fx` en taille 12 la rend lisible, ce qui montre que la perte vient de la taille 0.
- **Taille ou couleur rétablie par un `Q` en trop** (défaut ancien relevé par la sonde de #965, tâche P2-592, décision 123).
  Depuis #986 (décision 125), un `Q` orphelin dans un contenu imbriqué est refusé `malforme` : voir la section suivante.
- **Procédures de glyphe des polices Type3** : une procédure qui cite une police est déjà refusée
  (`type3_ressource_citee`) ; les autres ne sont pas relevées par cette règle.
- **Groupes de masque souple** (tout texte y est refusé, `texte_masque_souple`) et **apparences d'annotation** (non
  lues, avertissement `annotations_non_extraites`) : non relevés ici.
- Un autre chemin par lequel la bibliothèque réinitialiserait l'état d'une cellule de motif n'a pas été vérifié.

**Faux refus acceptés** (principe 0, décision 100 : un refus de trop vaut mieux qu'une perte tue). Sont refusés alors que
rien d'identifiant n'est perdu : un PDF qui affiche des espaces ou du texte caché volontairement en taille 0 ; une
cellule de motif choisie par `sc`, `scn`, `SC` ou `SCN` mais jamais peinte (relevé large : 1 témoin sain sur 10 dans la
sonde de #976) ; un formulaire sans `/Resources` dessiné une fois en taille 12 puis une fois en taille 0 (la première
copie était lue, seule la seconde se perd). Trois PDF « sains » de P2-572 (E11, taille `0.0`, taille absente) sont passés
de « lu » à « refusé » : ils affichent `<0001>` en taille 0. Le taux sur des PDF réels **n'est pas connu**. Sur les 46
PDF sains de P2-547 et P2-563, le verdict est celui de `main` (45 lus, 1 refus `plafond_operateurs`).

Aucune promesse nouvelle : cette section décrit un refus, pas une extraction. Un PDF accepté n'est pas garanti sans
perte pour les cas non couverts ci-dessus.

### Refus `malforme` d'un `Q` orphelin et plafond d'affichages Type3 (P2-600, décision 125)

Chemin : `ingestPdf`, PDF synthétiques construits pour les sondes (aucun PDF réel : règle 1). Ces deux refus n'envoient rien
en clair au tiers : ils arrêtent la lecture avec un motif, et le message est fixe (aucune valeur du fichier).

| # | Forme refusée | Exemple synthétique | Motif | PR, tâche | Décision | Taux mesuré par la sonde |
|---|---|---|---|---|---|---|
| Q1 | Contenu **imbriqué exécuté** (formulaire `Do`, cellule de motif, procédure de glyphe Type3) dont un `Q` n'a pas de `q` dans le même flux et dépile donc un état de la page | formulaire `0 0 1 1 re f Q` dessiné par `q /Fm Do Q` ; glyphe Type3 `1000 0 d0 Q 0 0 500 500 re f` ; cellule `Q 0 0 1 1 re f` | `malforme` (« PDF illisible ou malformé ») | #986 (P2-592) | 125 (accepté, décisions 100 et 118) | **11/11** PDF sans piège de cette forme refusés (formulaire 7/7, glyphe Type3 2/2, cellule 2/2), tous lus sur la base. 0/12 sur les témoins équilibrés |
| Q2 | Pièges de #965 : taille 0 puis `q q`, couleur, police substituée ou mode 7 rétablis côté bibliothèque par ce `Q` en trop | S1 et S2, et leurs variantes par glyphe Type3 et par cellule de motif | `malforme` (avant : `texte_taille_nulle` ou lu) | #986 | 125 | 18/18 refusés en moins de 80 ms ; sur la base, 3,2 à 3,8 s, S2 lu en 3,7 s. R01 à R04 de #965 gardent `plafond_executions_formulaires` (4/4) |
| Q3 | Plus de **2 000 000 d'affichages de glyphes Type3 sur une page**, rejeux de formulaires et de motifs compris | `BT /T3 10 Tf (A×10 000 000) Tj ET` sur une page | `plafond_operateurs` | #978 (P2-589) | 122, 125 | sonde de #978 : 15/15 formes du plafond refusées en 0,2 à 0,45 s (1,9 à 8,3 s et jusqu'à 1,26 Go lus sur la base) ; **12/12** témoins de 1 000 000 d'affichages ou moins lus ; 2 000 000 lus, 2 000 001 refusés |

**Q1 : pourquoi ce refus est large.** La bibliothèque (`pdf_graphics` 16.2.0) n'a qu'**une** pile d'états pour toute la
page. Un `Q` sans `q` propre dans un contenu imbriqué dépile donc un état de l'appelant, et tous les champs peuvent être
touchés (taille, couleur, police, mode, matrice). Le suivi champ par champ de P2-579 laissait un contournement. #986 refuse
donc la page dès qu'un contenu imbriqué exécuté dépile un état. Avant, ce montage pouvait faire **perdre une ligne sans
refus** (sens inverse relevé par la sonde : « Mme ZORGLUB Odile » absente du texte lu, aucun refus ; règle 4). Le refus vient
après les budgets : les pièges de coût gardent leur motif.

**Faux refus acceptés** (principe 0, décision 100 : un refus de trop vaut mieux qu'une perte tue). Un PDF dont un formulaire,
un glyphe Type3 ou une cellule de motif contient un `Q` orphelin est refusé **même sans piège**, alors qu'il était lu
avant. Ces flux ne sont pas conformes à la norme (`q` et `Q` appariés dans un même flux). Le taux de 11/11 vaut pour ces onze
montages construits, **pas** pour des PDF réels : il n'est pas connu. Sur les 46 PDF sains de P2-547 et P2-563, le verdict
est celui de `main` (45 lus, 1 refus `plafond_operateurs`), ce qui montre seulement qu'aucun ne contient ce défaut, pas que
les PDF réels n'en ont pas.

**Ce que Q1 ne couvre pas, ou pas encore.**
- **Groupe de masque souple (`/SMask /G`)** : il s'exécute aussi sur la pile de la page et un `Q` en trop y dépilerait un
  état de l'appelant. Le relevé a été retiré de #986 (une lecture de plus d'un groupe sain de 22 Mo sortait du critère de
  la décision 100). Trois montages de la sonde (cellule qui appelle un formulaire `Q`, cellule exécutée par un trait,
  masque souple à `Q` orphelin) sont refusés `texte_taille_nulle` en moins de 70 ms sur la base comme sur la tête, mais
  **le décalage de pile visé ne s'y est pas produit** : ils ne prouvent pas que ces chemins sont couverts.
- Un contenu **non exécuté** (formulaire jamais dessiné, glyphe jamais affiché) n'est pas relevé : il n'est pas lu par la
  bibliothèque.
- Le relevé suit le découpage de lecture de `pdf_cos` ; une divergence de découpage dans une procédure de glyphe est
  théorique et n'a pas été cherchée. Un autre moteur que `pdf_graphics` 16.2.0 n'a pas été essayé.

**Q3 : ce que le plafond laisse lire.** Le plafond vaut **par page** (voir la section « Plafond d'affichages de glyphes
Type3 par page » plus bas). **À l'époque de #978**, dix pages de 1 999 999 codes étaient lues (12 s, 300 Mo) et trente sortaient par
`plafond_duree` vers 31 s. **Depuis le budget du document (P2-602, étendu aux Type3 par P2-609)**, la mesure P2-746 (#1191) a relevé sur
main que 2, 10 et 30 pages de 1 999 999 codes sont toutes refusées `plafond_operateurs` en 6 à 8 s (sonde d'un sous-agent, non rejouée ici) ;
le plafond de 2 000 000 reste par page. La sonde de #978 avait aussi relevé, sur la
base comme sur la tête, des lectures de 100 000 000 de caractères en 6 s et 1 Go **sans** chemin Type3 (même structure en
Helvetica) : défaut ancien, hors de ce plafond.

Aucune promesse nouvelle : cette section décrit des refus, pas une extraction. Un PDF accepté n'est pas garanti sans perte
pour les cas non couverts ci-dessus.

## 5. Limites résiduelles des heuristiques nom / adresse

### 5.1 Faux positifs assumés

Le détecteur de noms applique une règle symétrique (nom avant ou après le
prénom reconnu, quelle que soit la casse) : un mot capitalisé non nominal
mais adjacent à un prénom connu — une salutation ou un connecteur en début
de phrase — peut être masqué à tort. Compromis délibéré : mieux vaut un
faux positif qu'une fuite.

Les exclusions (unités de mesure dans le détecteur d'adresse, pour ne pas
confondre « 10000 UI » avec un code postal ; sigles cliniques et
administratifs dans le détecteur de noms, pour ne pas masquer une échelle
comme « EVA ») reposent sur des **listes finies et documentées**, pas sur
une détection générale. Un sigle ou une unité absents de ces listes
pourraient encore être mal classés.

**Option `prenomsInsee` (P2-149), active par défaut depuis P2-615 (décision 132).**
Avec la table des effectifs de l'INSEE compilée dans la bibliothèque (aucun chargement par
l'appelant), un prénom du fichier de l'INSEE (au moins
20 naissances depuis 1900) absent de la liste écrite à la main, suivi d'un
patronyme en casse de titre ou en capitales, est masqué : « Souleymane
Aubry », « Łukasz Kowalski ». Limites : casse ordinaire seulement (en
minuscules, ces noms partent encore en clair) ; pas d'ordre « Nom Prénom »
(sauf nom en capitales, P2-878) ; un prénom seul n'est masqué que hors début de phrase (P2-1009) ; sur-masquage possible d'un mot courant qui est aussi
un vrai prénom, suivi d'un mot capitalisé. « France Travail » et « Ange
Gardien » sont exclus comme paires (P2-150) : « France Dupuis » reste
masquée. Une autre paire de ce genre serait masquée à tort. L'application qui ne veut pas
de cette protection la coupe avec `prenomsInsee: PrenomsInsee.desactive` (la sortie est alors celle d'avant P2-615) ;
une liste `detectors` fournie par l'appelant n'est jamais complétée à son insu. Test : `prenoms_insee_defaut_test.dart`.
Mesures : `agent/specs/P2-148.md` § 6 ; mesure de P2-615 au § 5.2.

**Prénom inconnu devant un NOM en capitales (P2-1344).** « Il dit que Soanig DURAND était
là » est masqué quand aucun des deux mots n'est un mot ordinaire : c'est la seule forme du
prénom et du nom (quatre lettres au moins chacun) qui compte. Un prénom des listes garde
ses propres règles. **Sur-masquage accepté** (réponse du pilote) : un logiciel, un projet ou
un produit inconnu devant des capitales est masqué avec elles (« Orbis PHOENIX »), de même
qu'un mot ordinaire que le vocabulaire courant ne connaît pas (« Antenne CURIE »). La
restauration rend le texte ; rien n'est appris au dossier. **Restent en clair** : un prénom
qui est aussi un mot ordinaire ou un mot de lieu, un prénom écrit derrière une initiale, un prénom ou un nom de
trois lettres ou moins, et le nom seul repris plus loin ou dans la pièce suivante. Le
second fichier généré, `vocabulaire_ambigu.dart`, dépend des textes du dépôt. Test :
`nom_prenom_inconnu_capitales_test.dart`.

Le détecteur d'établissement peut, lui, absorber un mot capitalisé isolé
qui suit immédiatement un nom d'établissement, sans ponctuation ni mot
minuscule pour l'arrêter (« Hôpital Saint-Louis Réunion » où « Réunion »
introduit une phrase). C'est du sur-masquage, jamais une fuite : le nom de
l'établissement, lui, est bien protégé. Distinguer un mot appartenant au
nom d'un mot qui le suit relève du NER de la phase 2.

**Un type ou un sigle d'établissement dont l'empan avale le récit (P2-540, #916).** Sur 168
phrases synthétiques **sans nom d'établissement ni donnée personnelle** (9 types et 12 sigles,
8 gabarits de récit par type ou sigle, graine 42, chemin **`Ecluse.redact`** sans option), 81
(48,2 %, IC95 40,8 à 55,7) reçoivent un jeton `etablissement`, et dans chacune des 81 l'empan
recouvre du récit : 180 mots au total, 2,22 par phrase touchée. Exemples synthétiques :
« Retour au foyer après la sortie », « Sortie du foyer prévue après le repas ». Les types
maison, crèche, polyclinique, pharmacie et les sigles SAMSAH, CCAS, MDPH et ARS ne posent aucun
jeton sur ces gabarits (0 phrase sur 8 chacun). C'est du sur-masquage (le LLM reçoit un jeton à
la place de mots du récit, que la restauration remet), pas une fuite. Ce n'est pas une fréquence
de dossier réel : douze gabarits et des listes fixes, un IC95 par type de l'ordre de ±25 points.
La mesure compte ce qui est avalé ; elle ne dit pas si c'est gênant pour le LLM, et elle
n'étudie pas où couper l'empan. Reproduction : `bash bench/mesure_empan_etablissement_recit.sh 42`.

**Sigle d'établissement écrit avec une seule capitale (« Esat du Val ») : le nom reste en clair (P2-802, décision 209 ; écrit par P2-805).** Chemin mesuré :
`Ecluse.redact(texte)` sans option, c'est-à-dire ce que reçoit le LLM ; textes synthétiques, `bench/mesure_sigle_initiale.py` (33 sigles × 5 phrases × 4 tirages =
660 phrases par écriture). Mesure de P2-802, **rejouée pour cette section sur `main` à `710281e`** (graines 42 et 43, mêmes résultats). « En clair » = au moins une
lettre du mot distinctif du nom (« Val ») n'est pas masquée.

| Écriture du sigle | Graine 42 | Graine 43 |
|---|---|---|
| « ESAT du Val » (capitales) | 0 / 660 | 0 / 660 |
| **« Esat du Val » (initiale seule)** | **619 / 660** | **623 / 660** |
| « esat du val » dans un texte par ailleurs normal | 622 / 660 | 628 / 660 |
| tout le texte en minuscules | 369 / 660 | 369 / 660 |

Exemple (inventé, rejoué) : « Dossier de Marie Vasseur, accompagnée à l'ESAT du Val depuis mars. » donne `Dossier de [NOM_1], accompagnée à l'[ETABLISSEMENT_1] depuis mars.`,
mais « … accompagnée à l'Esat du Val depuis mars. » donne `Dossier de [NOM_1], accompagnée à l'Esat du Val depuis mars.` : le nom de l'établissement part au LLM, **sans
avertissement**. Pareil pour « Mme Vasseur est suivie à l'Ehpad Horizon. » (en clair) contre « …l'EHPAD Horizon. » (masqué). La personne nommée à côté est masquée dans les deux cas.
- **Ce n'est pas propre à « Esat »** : les 33 sigles essayés (Ehpad, Itep, Ssiad, Sessad, Savs…) se comportent de même. Les types écrits en toutes lettres avec
  une initiale (« Foyer du Val », « Clinique », « Résidence ») sont, eux, masqués.
- **Cause** (P2-802, vérifiée sur une copie jetable) : la règle d'établissement respecte la casse, et ses listes n'écrivent les sigles qu'en capitales.
- **Gravité** : un nom d'établissement n'est pas un identifiant direct, mais il réduit beaucoup le nombre de personnes possibles, surtout avec un nom ou une commune à côté.
- **Fréquence dans de vrais textes : inconnue.** Aucun des 5 955 documents des corpus de dossiers (graine 42) ne nomme un établissement : ce zéro ne dit rien, le banc ne
  pouvait pas voir ce défaut.
- **Réserves** : cinq modèles de phrase et 16 noms fictifs, sigles à poids égal : c'est un pire cas de forme, pas un taux. Le sigle en minuscules dans un texte normal et le
  texte tout en minuscules ne sont pas corrigés par la fiche proposée et n'ont pas été mesurés plus loin.
- **Conseil d'usage** : écrire le sigle en capitales (« ESAT », « EHPAD »), ou relire le texte avant envoi et masquer à la main tout nom d'établissement écrit « Esat », « Ehpad »…
- **Correction** : une règle additive est proposée (P2-803, agent B, après P2-800, soumise à la sonde) ; **elle n'est pas fusionnée au moment d'écrire, aucune date n'est
  promise**. Retirer cette mention quand elle le sera.

**Types d'établissement en capitales suivis d'un mot (P2-537, chiffré par P2-542, #918).** Sur
`main`, chemin **`Ecluse.redact`** sans option, graine 42, au moins 20 témoins synthétiques par
type et par famille. Faux positif = au moins un empan sur un témoin **sans nom** (« CENTRE
VILLE », « ÉCOLE PRIMAIRE ») ; « nom masqué en entier » = le nom d'établissement synthétique
(« LYCÉE VICTOR HUGO », « HÔPITAL SAINT JOSEPH ») est entièrement sous un empan.

| Type en capitales | Faux positifs sans nom | Nom masqué en entier |
|---|---|---|
| MAISON DE RETRAITE | 8/20 (40,0 %) | 20/20 |
| RÉSIDENCE | 19/20 (95,0 %) | 20/20 |
| FOYER | 17/20 (85,0 %) | 20/20 |
| CLINIQUE | 20/20 (100 %) | 20/20 |
| CENTRE | 22/24 (91,7 %) | 20/20 |
| HÔPITAL | 20/20 (100 %) | 20/20 |
| LYCÉE | 19/20 (95,0 %) | 20/20 |
| ÉCOLE | 0/20 (0,0 %) | **6/20** |
| COLLÈGE | 0/20 (0,0 %) | **6/20** |
| INSTITUT | 0/20 (0,0 %) | **4/20** |
| CRÈCHE | 0/20 (0,0 %) | **6/20** |

Lecture : derrière ÉCOLE, COLLÈGE, INSTITUT et CRÈCHE en capitales, la plupart des noms ne sont
pas masqués (aucun nom partiellement masqué non plus : 0 sur les quatre types) ; c'est une fuite
possible du nom de l'établissement, **non corrigée**. Un correctif jetable qui ajouterait ces
sept types (`bench/etablissement_types_capitales_extension.patch`, non fusionné) masquerait les
noms 220/220 au prix de 173/224 faux positifs sans nom (77,2 %, contre 125/224 sur `main`) ;
l'arbitrage entre les deux appartient au mainteneur. Listes de 10 à 12 mots d'usage et de noms :
un taux ne vaut que pour eux. Reproduction : `bash bench/mesure_types_capitales_faux_positifs.sh 42`.

**Un mot de nom d'établissement commence par une majuscule (P2-289).** La classe
de caractères du détecteur (`[A-ZÀ-Ÿ]`) contenait les minuscules accentuées, « à »
compris : « CHU à Lille » était masqué en entier. Corrigé (`[A-ZÀ-ÖØ-ÞŒ]`, comme
dans `coupures_de_nom.dart`). Mesuré par `Ecluse.redact`, graine 42 : sur
200 000 phrases sans personne, documents avec un établissement masqué 7 965 → 2 063
(« sigle + à + ville » 5 902 → 0) ; corpus flou réaliste, bornes exactes
317 → 400 / 400 ; adversarial 114 / 114 inchangé. Le « Ÿ » capital
(U+0178) n'est plus un début de mot.

**« Type + mot générique » : liste fermée (P2-301, décision du 26 novembre, point 5).**
Un type d'établissement écrit en toutes lettres (« Résidence », « Foyer »,
« Centre »…) suivi *seulement* de mots d'une liste fermée n'est plus masqué : Autonomie,
D'accueil, Médicalisé, Médicalisée, Services, Social, Agricole
(`EtablissementDetector.motsGeneriques`). Mesuré par `Ecluse.redact`, graine 42 :
200 000 phrases sans personne, documents avec un établissement masqué 2 063 → 0 ;
témoin de 480 documents 9 → 0 ; flou réaliste et adversarial en 7 présentations,
0 établissement annoté perdu (3 305 bornes exactes sur 3 595 avant et après).
**La liste ne connaît que ce qu'elle contient** : un établissement réellement nommé
« Résidence Autonomie », « Centre Social » ou « Lycée Agricole » ne serait pas masqué,
et c'est une fuite possible du nom de l'établissement (les corpus synthétiques n'en
contiennent aucun : le coût réel est inconnu). Ne sont pas concernés : un sigle (« CH
Services » reste masqué), un nom entre guillemets, un nom qui contient un mot hors liste
(« Résidence Autonomie Horizon » est masqué en entier). Des mots courants hors liste
(« Résidence Seniors », « Centre Médical »…) restent masqués : la liste est écrite
d'après le corpus et quelques ajouts du mainteneur, pas d'après un annuaire. Le retrait
est silencieux (pas d'avertissement) : à rapprocher de l'inventaire P2-303.

**Mots de la liste abîmés (P2-328, décision du 29 novembre, point 4).** La liste est
comparée sans accents et avec la confusion d'OCR « 1 » lu pour « l » (« Medicalise »,
« Médica1isé », « D'accuei1 » comptent comme les mots de la liste). Elle ne s'élargit
pas : seule la forme normalisée exacte d'un mot de la liste est reconnue. Ce qui n'est
pas couvert : les autres confusions d'OCR (« i » lu « 1 », « I » lu « l », « O » lu
« 0 ») et les lettres perdues ; un mot abîmé autrement reste masqué (jamais l'inverse).
Le retrait reste silencieux, comme celui de la liste elle-même. Mesuré par
`Ecluse.redact`, graine 42 : témoin de 480 documents abîmés comme par un OCR (six
conditions de P2-326, 2 880 documents) 6 masquages à tort → 0.

#### IBAN en paires : masquages à tort assumés (décision du 26 novembre)

Une référence qui a la forme d'un IBAN français écrit en paires (« FR + clé +
onze paires de chiffres »), même à clé fausse, est masquée comme `iban` :
13 documents sur 5 000 du témoin élargi de P2-279 (0,26 %), sur des références de
commande, de lot ou d'étiquette. C'est voulu : les gardes mesurées (P2-293)
feraient perdre jusqu'à 37,5 % des vrais IBAN écrits en paires sans mot bancaire.
Un masquage à tort ne fait rien fuiter ; il gêne la lecture de la référence.

### 5.2 Entités coupées par la mise en forme

#### 5.2.1 Coupures de ligne : adresses et établissements

**Règle générale : un span ne traverse jamais un saut de ligne.** Ce choix
évite qu'un span engloutisse par erreur le début d'une ligne sans rapport —
c'était un bug réel, corrigé une première fois de façon absolue, puis affiné
par l'exception ci-dessous.

**Exception unique : voie → code postal + commune.** Un span d'adresse peut
traverser exactement un séparateur de ligne, à condition stricte que la
ligne suivante soit une ligne « code postal (5 chiffres) + commune » au sens
strict — la commune devant commencer par une majuscule. Deux séparateurs
consécutifs (ligne vide) interrompent le span, tout comme une ligne suivante
qui ne correspond pas à ce motif. Cette exception ferme une fuite réelle :
le format très courant « voie sur une ligne, code postal + commune sur la
suivante » laissait jusqu'ici le numéro et l'odonyme en clair.

**Ce que l'exception ne couvre pas (hors périmètre v0, assumé) :**

- **Deux colonnes écrites rang par rang** (PDF). Depuis P2-1363, une voie terminée
  par une tabulation est masquée quand la ligne **juste en dessous** porte deux codes
  postaux (200 lignes synthétiques à deux adresses, graine 1363 : 200 premières
  adresses en clair avant, 0 après). Avec une ligne intercalée (« BP 12⇥BP 14 », ligne
  vide) ou un seul code postal en dessous, rien ne change : dans les deux exemples
  essayés avec une ligne intercalée, le numéro de gauche est masqué mais le nom de la
  voie **de droite** reste lisible.
- **Certains compléments d'adresse intercalés** entre la voie et le code postal
  (`Résidence les Tilleuls`, `BP 42`, `Chez M. Dupont`…) restent en clair.
  Depuis P2-1031, une à trois lignes faites **uniquement** de bâtiment,
  appartement, escalier, porte ou étage (avec leur numéro ou leur lettre),
  entre deux morceaux d'adresse déjà masqués, sont masquées. Une ligne qui dit
  autre chose (« Bâtiment C : chauffage en panne ») reste lisible. Une ligne
  « Porte 3 » seule entre deux adresses d'une liste est masquée elle aussi.
- **La coupure au milieu de la voie, ou entre le code postal et la ville**, comme
  un PDF ou un retour automatique en produit selon la largeur de page. Rejoué le
  25 décembre 2026 (`49375cf6`) par `Ecluse.redact`, textes synthétiques, graine 42,
  200 adresses par forme : coupée après le numéro, après « rue » ou le mot de
  liaison, entre la voie et le code postal, ou entre le code postal et la ville,
  0 en clair. Restent en clair : dans un nom de voie de deux mots coupé entre les
  deux (« rue des Trois⏎Fontaines »), le second mot (170 sur 200) ; avec une ligne
  vide entre le code postal et la ville, la ville et le dernier chiffre du code
  postal (200 sur 200) ; ce dernier chiffre reste aussi lisible quand aucune ville
  ne suit (« 3 rue des Lilas 25000 »). Ces taux disent ce qui arrive quand la coupure tombe là,
  pas à quelle fréquence elle y tombe.
- **Le destinataire** placé au-dessus de la voie (nom de personne ou de
  société sur la ligne précédente) n'est jamais absorbé dans le span
  d'adresse : il relève exclusivement du détecteur de noms.
- Toute autre entité coupée par une mise en forme multiligne reste soumise
  à la règle générale : aucun span ne traverse la ligne. Les exceptions sont
  l'adresse (forme voie → CP + commune, ci-dessus), l'identifiant coupé entre
  deux groupes (P2-38, plus bas) et, depuis P2-173, le nom d'établissement ou
  de commune coupé à un endroit où il continue visiblement (ci-dessous).

**Nom d'établissement ou de commune coupé par une fin de ligne (P2-173).**
Chemin : `Ecluse.redact`. Sur le corpus flou réaliste recoupé
(`bench/ETAT.md`, « Mise en page »), 44 établissements coupés à 90 colonnes
restaient en clair (37 en entier : « Centre⏎Hospitalier de Dole », « CH⏎de
Vesoul », « EHPAD⏎Les Tilleuls » ; 7 en partie : « IME La⏎Source »), soit
9,2 % des caractères d'établissement ; à 60 colonnes, 13 adresses laissaient
le dernier mot de la commune (« 70180 DAMPIERRE SUR⏎SALON », 1,3 %) et
4 établissements leur fin. La fin de ligne est maintenant remplacée par une
espace **dans la vue de détection seulement** (le texte n'est pas réécrit,
`ecluse_core` n'est pas touché), dans quatre cas :

1. la ligne finit par un mot de liaison derrière un mot-clé d'établissement
   (« CH de⏎Vesoul », « IME La⏎Source ») ou derrière un code postal et le
   début d'une commune (« DAMPIERRE SUR⏎SALON », « 25000 SAINT⏎VIT ») ;
2. la ligne suivante commence par un mot de liaison en minuscules suivi d'un
   nom propre (« CH⏎de Vesoul ») ;
3. la ligne suivante commence par un nom propre qui n'ouvre pas une phrase
   (« EHPAD⏎Les Tilleuls », « Centre⏎Hospitalier de Dole ») ;
4. la coupure tombe dans un mot-clé de plusieurs mots (« centre⏎hospitalier »,
   « Maison de⏎retraite »).

Jamais à travers une ligne vide ; au plus deux fins de ligne de suite. Après :
établissements à 90 colonnes 9,2 % → **0 %**, adresses à 60 colonnes 1,3 % →
**0 %**, les 44 et les 4 établissements coupés couverts, témoins recoupés à
0 prédiction, prose de 78 fichiers `.md` du dépôt (13 791 fins de ligne) :
détections identiques avant et après. **Ce qui reste :**

- Le cas 3 est ambigu par nature. Ne sont pas recollés : un pronom, un
  déterminant, une conjonction, une civilité, une étiquette (« Contact : »),
  un article suivi d'une minuscule (« EHPAD⏎Les résidents déjeunent »). Un nom
  propre qui ouvrait une phrase sans ponctuation avant (« …à l'EHPAD⏎Bellevue
  est fermée ») ou un article suivi d'une majuscule (« EHPAD⏎Les Tilleuls sont
  en fleurs ») **est** recollé : sur-masquage, jamais une fuite.
- Une commune coupée ailleurs que derrière un mot de liaison (« 42260 SAINT
  GERMAIN⏎LAVAL ») n'est pas recollée : rien ne distingue « LAVAL » du début
  de la ligne suivante. Le dernier mot reste en clair. Non mesuré : le corpus
  ne contient pas cette forme.
- Un nom d'établissement sur plus de trois lignes, ou coupé deux fois par un
  article seul sur sa ligne (« EHPAD⏎Les⏎Tilleuls »), n'est pas recollé.
- Texte tout en minuscules ou tout en capitales : la règle lit les mots-clés
  dans leur casse d'origine, comme `EtablissementDetector` ; les détecteurs de
  casse (P2-120, P2-122) ne recollent pas. Non mesuré.
- **Un refus de plus à 60 colonnes** (2 → 3 documents sur 400). Une fois
  « PORT SUR⏎SAONE » recollé, la ligne « demeurant …, 70160 PORT SUR SAONE, »
  retrouve la forme qu'elle a sans coupure, et le détecteur de tableaux la lit,
  avec ses voisines, comme un tableau à colonnes inégales : refus explicite,
  rien n'est envoyé. C'est le défaut déjà connu des faux tableaux (les deux
  autres refus ont la même cause, sans ligne recollée), pas une règle
  nouvelle. Des 13 adresses, 12 sont maintenant couvertes et 1 est dans ce
  document refusé.
- **Coût des faux tableaux selon la largeur** (P2-296, `Ecluse.redact`, flou
  réaliste, 400 documents, graine 42) : 0 document refusé à partir de 70
  colonnes, 3 à 60, 14 à 15 à 50-55. Le refus fait ce qu'il doit : rien ne part,
  mais le document n'est pas traité. Les trois règles plus souples mesurées
  enverraient de vrais tableaux de noms à tort (jusqu'à 80 documents de la
  sonde) : aucune n'est retenue (règle 4 de `CLAUDE.md`). Le message d'exception
  parle de « tableau de noms » même quand la colonne en cause est une date de
  naissance.
- **Établissements en capitales masqués comme une personne** (P2-297) : en
  capitales, 69 établissements sur 400 (flou réaliste) et 98 sur 114
  (adversarial) sont masqués par un jeton de personne (`[NOM_k]`) au lieu de
  `[ETABLISSEMENT_k]`, à cause de l'article élidé en tête (« L'HÔPITAL… »). Rien
  ne part en clair, la restauration est exacte et le rapport de risque n'en
  dépend pas ; seul le type du jeton est faux.

Dans tous les autres cas, le coût reste symétrique : entre « fusionner deux
lignes à tort » et « rater une entité coupée par la mise en forme », le
second risque est jugé préférable — mais les deux méritent une vigilance
humaine sur des documents à la mise en page inhabituelle.

#### 5.2.2 Noms sans civilité et titres

**Patronyme sans civilité : hors périmètre v0.** Le correctif qui absorbe le
patronyme en casse de titre (« Nathalie Loyer », « Sophie Dupont-Martin »,
« Jean de La Fontaine ») ne s'arme qu'après une civilité reconnue (`Madame`,
`Mademoiselle`, `Monsieur`, `Dr`, `Docteur`, `Pr`, `Professeur`, `Me`…)
suivie d'un prénom. Un patronyme mentionné sans civilité (« Camille Verdier
a signé le devis. », sans « Mademoiselle » devant) suit le comportement v0
inchangé : seul le prénom du gazetteer est détecté par la règle
bidirectionnelle générique : le nom de famille adjacent n'est absorbé que
s'il est en MAJUSCULES, ou s'il a déjà été établi ailleurs dans le document
(voir § 5.4). Élargir l'ancrage à « tout mot capitalisé après un prénom,
civilité ou non » ferait exploser les faux positifs sur les débuts de
phrase — cet arbitrage n'est pas tranché ici, il attend le NER local de la
phase 2.

*Mise à jour (P2-14).* Le patronyme seul établi dans un document précédent du
même `Dossier` est désormais masqué ; le patronyme seul en première mention
reste non couvert. Mesures et coût : voir § 5.4.

> **Remplacé par P2-343 (décision du 30 novembre 2026, point 24, précision de
> 12 h 33).** Les paragraphes ci-dessous décrivent l'état d'avant : c'est
> aujourd'hui l'inverse. La **civilité de genre est masquée avec le nom** ; le
> **titre professionnel reste en clair**, hors du masque (« Dr Martin » devient
> « Dr [NOM_1] », « M. Martin » devient « [NOM_1] »). Voir « Civilité masquée
> avec le nom (P2-343) » plus bas dans ce paragraphe.

**Titres professionnels masqués, civilités de genre en clair (état d'avant P2-343).** Le
détecteur distingue désormais deux familles. Les **titres professionnels**
(`Dr`, `Docteur`, `Pr`, `Professeur`, `Me`) sont masqués AVEC le nom qu'ils
introduisent : « Dr Martin » devient « [NOM_1] », le titre ne fuit plus.
La profession, quasi-identifiant de premier ordre en contexte hospitalier,
est donc protégée. Les **civilités de genre** (`M.`, `Mme`, `Mademoiselle`,
`Monsieur`, `Madame`) restent, elles, en clair : « Monsieur Martin »
devient « Monsieur [NOM_1] ». Le genre reste donc visible dans le texte
envoyé au LLM. Ce choix est délibéré : en français, le genre porte
l'accord grammatical, et le masquer dégraderait la réponse du modèle
(« [NOM_1] est venue » deviendrait irrécupérable). Un DPO doit savoir que
le genre, lui, n'est pas retenu par l'écluse en v0. Son masquage optionnel
est un arbitrage prévu en phase 2.

**Civilité masquée avec le nom, titre professionnel en clair (P2-343, décision
du 30 novembre 2026, point 24, précision de 12 h 33 ; contraire de P2-145 et du
paragraphe précédent).** « M. Julien Chevrier » devient `[NOM_1]` en entier,
civilité comprise (« M. », « Mme », « Mlle », « Monsieur », « Madame »,
« Mademoiselle » et leurs variantes) ; la table de correspondance garde
« M. Julien Chevrier », et `Ecluse.restore` redonne la civilité d'origine. En
revanche « Dr », « Pr », « Me », « Mgr », « Prof. », « abbé » restent **en
clair**, hors du masque : « Dr Martin » devient « Dr [NOM_1] ». Conséquence à
connaître : **la profession d'une personne nommée reste visible du LLM** (c'est
le choix du mainteneur ; avant P2-343 elle était masquée). Chemin mesuré :
`Ecluse.redact` (`bench/etat.sh`, graine 42), corpus synthétiques.
- *Fuite au caractère des noms* (corpus flou) : réaliste **27,7 % → 2,5 %**,
  adversarial **11,0 % → 2,8 %** (même chemin) ; il reste des caractères en clair
  uniquement là où le corpus annote le titre professionnel dans le nom
  (« Pr Perrot » : « Pr » reste visible, 78 cas du réaliste). F1 strict des noms :
  réaliste 16,3 % → 83,7 %, adversarial 72,3 % → 80,1 % ; l'annotation de
  l'adversarial est mixte (civilité comprise dans certains noms, 105 « trop
  larges » sur des noms annotés sans civilité).
- *Restauration non exacte quand une même personne est citée avec puis sans
  civilité — corrigé par P2-400.* Au moment de P2-343, un jeton ne portait qu'une
  forme (la plus complète) : « Mme Sophie Verdier » puis, dans un autre document du
  dossier, « Sophie Verdier » seul recevaient le même jeton et la seconde mention
  était restaurée **avec** « Mme ». Chiffres d'alors (historiques, non rejoués),
  `Dossier` / `RegleNoms.identiteComplete` : documents restaurés non identiques
  réaliste **0 / 397 → 93 / 397**, adversarial 52 → 73 / 398, mixte 95 → 119 / 397,
  majuscules 0 → 13 / 397 ; les 93 écarts du réaliste étaient tous une civilité
  ajoutée. **Depuis P2-400**, chaque écriture a son jeton (« Mme Sophie Verdier » :
  `[NOM_2]`, « Sophie Verdier » : `[NOM_2.2]`) et la restauration rend le texte
  d'origine (sonde du 18 décembre 2026, `Dossier`, N1 et N2 : 6 textes sur 6
  restaurés à l'identique ; tests `jeton_variante_test.dart` et
  `civilite_masquee_avec_le_nom_test.dart`). Voir § 5.3.
- *Texte envoyé moins naturel* : « [NOM_1] est venue » ne dit plus le genre, le
  LLM peut mal accorder (coût accepté le 30 novembre).
- *Mot composé* : une civilité collée par un trait d'union (« BOURG-MADAME ») n'est
  pas absorbée, sans quoi le nom absorbé écrasait l'adresse voisine (mesuré sur le
  balayage des communes avant correction : « 66930 BOURG- » restait en clair).
- Une initiale ou un mot resté en clair avant le nom (« S. Reynaud ») se restaurait,
  avant P2-400, à côté de la forme complète, civilité comprise (« S. Mme Sandra
  Reynaud »). Depuis P2-400 la mention porte son propre jeton et la restauration
  la rend telle qu'écrite (non rejoué sur cet exemple précis : même mécanisme que
  la sonde ci-dessus).

Sondage de robustesse (26 octobre 2026, graine 42, script jetable) : 3 000 textes
synthétiques assemblés au hasard à partir de civilités, noms, téléphones, courriels,
adresses, dates, NIR, IBAN, émojis (dont séquences ZWJ et drapeaux), lettres
mathématiques, accents composés, espaces insécables et de largeur nulle, retours à
la ligne et crochets. Sur 2 544 entités détectées : 0 exception, 0 chevauchement,
0 désordre, 0 valeur différente du texte à l'offset indiqué, 0 coupure d'une paire de
substituts UTF-16. 7 textes se restauraient de façon non identique : c'étaient les cas
d'harmonisation des re-mentions (§ 5.3) sur des enchaînements absurdes (« Dr Dr »),
harmonisation supprimée par P2-400 (« Dr Bernard Dr Costa » se restaure à l'identique
sur main, sonde du 18 décembre 2026 ; le sondage de 3 000 textes n'a pas été rejoué).
Un sondage aléatoire n'est pas une preuve ; il n'a pas cherché les mises en forme
propres aux vrais documents (§ 5.2).

#### 5.2.3 Caractères invisibles et accents décomposés

**Caractères invisibles et séparateurs typographiques dans un identifiant (P2-29).**
Un copier-coller depuis le web ou un PDF glisse souvent un espace sans chasse (U+200B),
un trait d'union conditionnel (U+00AD) ou un lien de mots (U+2060) dans un numéro ; un
traitement de texte remplace parfois le trait d'union par un tiret demi-cadratin ou
insécable. Avant P2-29, un NIR, un IBAN ou un téléphone ainsi écrit n'était **pas
détecté** (donc non masqué) : sur 11 séparateurs et 3 types (33 cas), 22 étaient
détectés en entier (tous les cas U+200B, U+2011 et U+2013 manquaient, ainsi que
l'espace fine U+2009 et la tabulation pour le téléphone). Les détecteurs tournent
désormais sur une vue du texte : espaces Unicode ramenés à l'espace, tirets
typographiques à `-` (même longueur), caractères invisibles retirés ; les positions et
la valeur sont ramenées au texte d'origine, qui n'est jamais réécrit. Après : 32 cas sur
33 (reste : tabulation dans un téléphone) ; 47 sur 48 avec cinq séparateurs de plus
(U+200C, U+2060, U+FEFF, U+00AD, U+2212). Sorties inchangées, octet pour octet, sur les
corpus du banc (dossiers et flou), qui ne contiennent aucun de ces caractères. Limite :
un séparateur absent de ces listes, ou un caractère invisible *dans* un mot (nom,
adresse) qui le coupe pour les détecteurs de noms, n'est pas couvert.

Formes d'autres systèmes d'écriture (P2-30) : sur 17 variantes sondées après P2-29 (courriel,
date, noms, téléphone), 4 restaient non détectées : chiffres et lettres pleine chasse
(« ０１ ９９ … »), arobase pleine chasse, barre de fraction dans une date. La vue des
détecteurs ramène aussi les formes pleine chasse (U+FF01 à U+FF5E), les chiffres arabes
orientaux et les barres de fraction et de division à leur équivalent ASCII (une unité pour
une unité : positions et valeur d'origine inchangées). Après : les 4 variantes sont
détectées, ainsi que 2 de plus (NIR et IBAN pleine chasse, téléphone en chiffres arabes
orientaux) ; banc inchangé octet pour octet. Non couverts : les autres jeux de chiffres
(devanagari, etc.), les homoglyphes de lettres (cyrillique, grec) dans un identifiant
alphanumérique comme l'IBAN, et la normalisation NFKC complète (les ligatures changent la
longueur).

**Accents décomposés (NFD) (P2-32).** Un nom dont les accents sont écrits en lettre de base
plus diacritique combinant (« E » + U+0301 pour « É », forme courante des noms de fichiers
macOS et de certains copier-coller de PDF) était coupé au premier diacritique : « Élodie
Lefèvre » devenait `Mme [NOM_1]́lodie Lefèvre`, le reste du nom **restait en clair**. Sur les
397 documents accentués du corpus dossiers (réaliste, graine 42) convertis en NFD par un
script jetable, 371 donnaient autant de jetons qu'en forme composée ; après P2-32 : 397 sur
397. Les diacritiques combinants (U+0300 à U+036F, U+1DC0 à U+1DFF, U+20D0 à U+20FF,
U+FE20 à U+FE2F) sont retirés de la vue des détecteurs et rattachés à leur lettre quand une
entité est ramenée au texte d'origine.

#### 5.2.4 Casse : minuscules, capitales, casse de phrase

**Casse de phrase (P2-138).** Un texte dont les seules majuscules ouvrent
les phrases (« Rdv avec m. julien chevrier ») est traité comme un texte sans
majuscule : fuite globale du corpus réaliste 64,2 % → 0,6 %, adversarial
82,7 % → 14,4 %, 0 faux positif. Une majuscule après « M. » ou une initiale
compte comme celle d'un nom propre. L'avertissement n'est émis que si un nom,
une adresse ou un établissement a été trouvé ; un patronyme seul (« rdv avec
chevrier ») passe donc sans avertissement. Depuis P2-139, l'ordre « nom prénom » (« suivi par perrot olivier »),
l'initiale (« présent : t. lefèvre ») et les particules (« monsieur jean de la
fontaine ») sont couverts après un champ ou un mot qui introduit une personne :
adversarial en minuscules, fuite des noms 27 % → 5,9 %. Un prénom absent du
gazetteer n'est pas reconnu.

**Une capitale après une élision (« l'EHPAD ») ne fait plus passer le texte en casse
ordinaire (P2-333, corrigé le 29 novembre) ; un mot à capitale, lui, le fait encore.**
Avant, `casseDuTexte` lisait « l'EHPAD » comme un mot portant une capitale après
l'apostrophe : texte « ordinaire », détecteurs des textes sans majuscule coupés, et « Rdv
avec m. julien chevrier à l'EHPAD lundi. » sortait **inchangé, sans avertissement**.
Mesuré (P2-332, `agent/specs/P2-332.md`, `Ecluse.redact`, corpus synthétique de 2 700
phrases, graine 42) : « l' », « d' », « qu' », « jusqu' » devant un sigle laissaient 100 %
des noms en minuscules en clair (960 documents sur 960). **Après P2-333** (mot jugé sans
son élision, pour ces quatre formes devant une capitale), même corpus, même chemin : **0 sur
960**, avec l'avertissement de casse de phrase sur chaque document ; « 1' » (0 sur 240) et les
témoins sans élision sont inchangés (le témoin « jusqu' » garde ses 8 documents sur 120,
cause non explorée). Témoin abîmé de P2-330 (480 documents, graines 42 à 46, toutes les
combinaisons) : identique avant et après.
**Ce qui reste.** (1) Un mot à initiale capitale hors début de phrase (« à l'Hôpital », mais
aussi « à Hôpital » sans élision) classe toujours le texte en casse ordinaire : 100 % des noms
en minuscules en clair, sans avertissement, élision ou non (P2-332, groupe « mot », 900
documents) ; c'est la limite générale d'un nom en minuscules dans un texte qui porte une autre
capitale, mesurée plus largement par P2-334. **Fermé par P2-337** (voir plus bas) : 0 sur les
600 documents « élision / mot » ; le texte reste en casse ordinaire, mais le détecteur des noms
en minuscules s'y applique aussi. (2) **Coût de P2-333, levé par P2-336.** « l'EHPAD le mardi » en casse
de phrase était masqué comme un établissement (comme « 1'EHPAD le mardi », P2-330), et
« Suivi à l'EHPAD⏎BELLEVUE depuis mars. » masquait « depuis mars » avec le nom : en casse de
phrase, le texte d'ombre capitalise « Mardi » et « Mars » et le détecteur d'établissement les
lisait comme la suite du nom. P2-336 borne l'étendue (`MinusculesRecapitaliseDetector
.borneEtablissement`) : en fin de nom, « depuis », un jour ou un mois (avec son « le », « en »,
« au »…) ne sont plus masqués, et « EHPAD le mardi » ne l'est plus du tout. **Ce qui reste
masqué par prudence** : un jour ou un mois juste après le type (« EHPAD Mars »), derrière « de »
ou « du » (« EHPAD de Mars », « EHPAD Bellevue de Mars » : une commune est possible) ou
accroché par un trait d'union (« Saint-Mars »). **Coût accepté** : un établissement dont le nom se
termine réellement par un jour, un mois ou « depuis » (« Résidence Bellevue Mai ») serait écrit
sans ce dernier mot dans le masquage (le début du nom reste masqué, avertissement de casse de
phrase inchangé). P2-331 (lire « 1' » comme « l' » devant une capitale) n'est pas faite ; les
trois tests de `elision_un_ocr_test.dart` ne sont plus mis de côté et passent sans elle.
(3) Autres
élisions (« j' », « m' », « t' », « s' », « n' », « c' », « lorsqu' »…) : non lues, donc
inchangées. La fréquence de ces tournures dans des textes réels reste **inconnue**.

**Un jour, un mois ou un titre écrit avec sa capitale ne fait plus passer le texte en casse
ordinaire (P2-335) ; une commune ou un établissement, eux, le font encore.** Avant, « Lundi »,
« en Mars », « Dr », « Dr. », « Mme » ou « M. » devant un nom en minuscules classaient le texte
en casse ordinaire : « Rdv avec Dr julien chevrier demain. » sortait **inchangé, sans
avertissement**. Mesuré (P2-334, `agent/specs/P2-334.md`, chemin `Ecluse.redact`, corpus
synthétique de 2 160 documents, graines 42 à 44) : 120 documents sur 120 avec le nom entièrement
en clair, pour chacune de ces cinq formes. **Après P2-335** (ces mots sont neutres pour le seul
calcul de la casse, comme un sigle ; un titre ne l'est que suivi d'un mot en minuscules) : **0
sur 120 pour chacune des cinq formes, sur les trois graines**, avec l'avertissement de casse de
phrase sur chaque document ; les trois autres formes (`commune`, `etab_mot`, `etab_nom`)
restent à **120 sur 120 en clair**, inchangées. Témoin de 480 documents sans entité annotée : 0
masqué avant, 0 après. **Ce qui reste ouvert.** (1) Une commune (« à Dijon »), un type
d'établissement (« au Centre hospitalier ») ou un nom d'établissement (« à la Résidence Les
Tilleuls ») à capitale font toujours passer le texte en casse ordinaire ; **piste B retenue et
faite par P2-337** (voir plus bas) : le nom en minuscules n'y reste plus en clair. (2) « Mars » ou « Mai » employé comme prénom ou
patronyme, seul mot à capitale du texte, **n'est plus lu comme un nom propre** par ce calcul
(décision du 30 novembre, point 20) : les détecteurs des textes sans majuscule s'appliquent alors.
Non mesuré. (3) Un titre suivi d'un mot en minuscules est neutre aussi quand il n'introduit pas un
nom (« M. est venu » pour une initiale) : non mesuré. (4) **P2-338** : « Me », « Mgr » et « Prof »
(« Prof. », point facultatif) rejoignent m, mme, mlle, mr, dr, pr, avec la même condition (neutres
seulement si un mot en minuscules suit : « Me Dupont » et « Mgr Durand » restent en casse
ordinaire, comme « M. Chevrier »). Mesuré (chemin `Ecluse.redact`, corpus de P2-334 étendu des
formes `titre_me`, `titre_mgr`, `titre_prof`, 120 documents par forme et par graine, graines 42 à
44) : nom **entièrement en clair 120 sur 120 avant, 0 sur 120 après**, pour les trois formes, avec
l'avertissement de casse de phrase sur chaque document. **Fermé par P2-345 (décision du 30 novembre, point 25) :** « me », « mgr » et « prof » sont
des civilités du détecteur des noms en minuscules. Avant, « Rdv avec Me julien chevrier demain. »
sortait « Rdv avec [NOM_1] chevrier demain. » : le **patronyme restait en clair** (34 à 40 % des
caractères du nom sur les graines 42 à 44, formes `titre_me` et `titre_mgr`) ; après, fuite au
caractère **0** sur les trois formes et les trois graines (chemin `Ecluse.redact`). **Gardes, parce
que « me » est le pronom et « prof » un mot courant :** « me » vaut civilité seulement devant un
prénom connu suivi d'un patronyme qui n'est pas un mot outil (« me julien chevrier » oui ; « il me
dit », « il me semble fatigué » non) ; « prof » seulement devant un prénom connu ou avec son point
(« prof. chevrier » ; « le prof principal » non). **Ce que ça coûte, mesuré** (corpus
`generate_corpus_pronom_me.py`, 360 phrases sans personne, graine 42) : 41 documents masqués à tort
avant (le couple prénom + mot, « me lucie ordonnance » → « lucie ordonnance », défaut antérieur,
non corrigé ici), 43 après : **2 nouveaux masquages à tort (0,6 %)**, « me » suivi d'un mot qui est
aussi un prénom (« claire », « rose ») et d'un mot sans valeur d'outil (« difficulté »). Limite
connue : « me » + un mot qui est aussi un prénom + un mot sans valeur d'outil est masqué en entier,
« me » compris (« il me marie lundi »). Témoin de 480 documents : inchangé, 0.
(5) La fréquence de ces tournures dans des textes réels reste
**inconnue**.

**Un nom écrit en minuscules reste masqué même quand le texte porte une autre capitale
(P2-337, piste B de P2-334, décision du 30 novembre, point 18).** Avant, une commune (« à
Dijon »), un type d'établissement (« au Centre hospitalier »), un nom d'établissement (« à la
Résidence Les Tilleuls ») ou tout autre mot à capitale faisait rendre `ordinaire` à
`casseDuTexte` ; `NameDetector` cherche des noms à capitale, `NomMinusculesDetector` se taisait,
et « Rdv avec m. julien chevrier à Dijon lundi. » sortait **inchangé, sans avertissement**.
Mesuré (chemin `Ecluse.redact`, P2-334, 3 formes × 120 documents × graines 42 à 44) : **120 sur
120 en clair avant, 0 sur 120 après**, pour `commune`, `etab_mot`, `etab_nom`, sur les trois
graines ; corpus de P2-332 (2 700 documents) : groupe « élision / mot » 600 sur 600 en clair
avant, **0 après** ; témoin de 480 documents sans entité annotée : 0 masqué avant, 0 après.
**Ce que fait le code.** Le détecteur analyse aussi le texte ordinaire, mais ne **garde** que les
noms écrits en minuscules (la civilité ou le titre en tête, « Dr », « M. », est écarté du test) :
capitale sur le premier ou le deuxième mot du nom (« Julien chevrier », « julien Chevrier ») :
laissé à `NameDetector`, aucune entité en double ; capitale plus loin (« mme sofia benali
Établissement ») : le nom est tronqué devant le mot à capitale, qui reste en clair ; une capitale collée à une élision
(« jusqu'Atelier ») n'est pas comptée, comme dans `casseDuTexte`. Un « m » collé à un chiffre
(« Syndrome 3M proposée ») n'est pas lu comme la civilité de monsieur **en casse ordinaire
seulement**. Le prototype de P2-334 gardait toutes les entités : il faisait passer le F1 strict
des noms du corpus flou adversarial de 72,3 à 61,2 % et 3 pathologies sur 300 étaient masquées
à tort ; cette forme filtrée ne touche pas ce corpus (voir `bench/ETAT.md` pour chaque écart).
**Coût accepté, mesuré** (`Ecluse.redact`) : voir le tableau de P2-337 dans `bench/ETAT.md`.
**Ce qui reste ouvert.** (0) **Un prénom en minuscules suivi d'un patronyme capitalisé**
(« m. julien Chevrier », « julien Chevrier ») restait en clair après P2-337. Ce n'est plus le cas : les
deux sont masqués (`m. [NOM_1]`, `[NOM_1]`, rejoué le 26 décembre 2026). À la date de P2-337, le garder
entier (essai de P2-337) masquait « habite Saint-Martin » (13 documents sur 400 du
corpus QI adversarial) et « Suivi : 51943 a. Rapport » (7 sur 31 200, corpus « mots neutres »), et
la commune masquée comme nom échappait au score de ré-identification. Non mesuré : la part de
ces graphies dans des textes réels. (1) **Aucun avertissement** n'est émis pour ces noms : l'avertissement
de casse de phrase n'existe qu'en casse de phrase, le texte reste ici « ordinaire » ; le nom est
masqué, mais l'utilisateur n'est pas informé qu'il aurait pu ne pas l'être. (2) Un patronyme
établi par `NameDetector` dans le même texte n'amorçait pas le détecteur en minuscules : « DUBREUIL
Thomas ouvre la séance. dubreuil thomas clôt la séance. » laissait « dubreuil » en clair ;
depuis P2-1279 il est repris (voir § 5.4 pour ce qui reste). (3) « 3M » collé à un mot : la même confusion existe en
casse de phrase, non corrigée ici (« Formation sur syndrome 3M proposée… » masque « proposée »).
(4) Le gazetteer de prénoms reste la limite : un prénom hors liste n'est pas reconnu. (5) Corpus
synthétique, un nom par phrase : la fréquence de ces tournures dans des textes réels reste
**inconnue**. (6) La forme « jusqu' » du témoin en minuscules garde ses 8 documents sur 120
(cause non explorée avant P2-337, inchangée).

**Initiale et patronyme après un libellé (P2-147).** En casse ordinaire,
« Présent : T. Lefèvre » ou « Présents : S. Verdier, K. Perrot » sont masqués
quand le libellé annonce une personne (présent, excusé, absent, rédacteur,
signé, auteur, référent, destinataire, participant, validé par…). Un autre
libellé (« Annexe : A. Introduction ») ne déclenche rien. Corpus adversarial :
fuite des noms 18,3 % → 13,9 %, fuite globale 9,3 % → 7,2 % ; autres corpus et
témoins inchangés. Le témoin ne contient pas de piège de cette forme : les
faux positifs ne sont vérifiés que par les tests unitaires.
À la date de la mesure P2-89, un prénom absent de la liste suivi d'un
patronyme restait en clair (572 caractères sur l'adversarial, chiffre non
rejoué). L'exemple « Contacter Yaroslav Delaunay » est aujourd'hui masqué
(`Contacter [NOM_1]`, rejoué le 26 décembre 2026).

**Patronyme repris seul et casse mixte (P2-144, P2-145).** Un patronyme établi
par une mention sûre (« mme aurélie hautecoeur », « julien chevrier ») est
ensuite reconnu seul (« compte rendu : hautecoeur a confirmé »), dans le même
texte et dans les documents suivants d'un dossier : sur les dossiers en
minuscules, noms non détectés 116 → 4 (réaliste), 47 → 10 (adversarial), en
capitales 104 → 28 ; 0 faux positif sur les témoins. Un mot courant égal à un
patronyme établi est masqué (même sur-masquage que § 5.4). Depuis P2-145, la
**civilité de genre restait en clair** en minuscules et en capitales : la fuite
des noms mesurée passait alors de 2,2 % à 30 % sur le réaliste en minuscules,
**uniquement par la civilité** (hors civilité : 185 caractères avant comme après,
`leak_hors_civilite.py`). **Depuis P2-343, la civilité de genre est masquée avec le
nom** (point 4 de l'essentiel : « rdv avec m. julien chevrier » donne
`rdv avec [NOM_1]`, sonde du 18 décembre 2026) : ce 30 % est obsolète, non rejoué.
Effet recherché de P2-145 : une même personne citée en casses différentes dans un
dossier (« M. Antoine Lacombe », puis « m. antoine lacombe ») est reconnue comme
la même. **Restauration en casse mixte** : avant P2-400, un jeton ne gardait qu'une
graphie par dossier et 95 documents sur 397 du corpus réaliste à casse mixte
étaient restaurés avec une autre casse que l'original (chiffre d'alors, la casse
seule différait). **Depuis P2-400**, chaque graphie a son jeton (`[NOM_1]`,
`[NOM_1.2]`, `[NOM_1.3]` pour « M. Antoine Lacombe », « m. antoine lacombe »,
« ANTOINE LACOMBE ») et la restauration est exacte (sonde du 18 décembre 2026,
`Dossier`, N1 et N2 ; `jeton_variante_test.dart`).

**Texte sans majuscules (P2-117).** Sur un texte mis en minuscules, ponctuation
intacte, la fuite au caractère est de 100 % pour les noms, les adresses et les
établissements (corpus flou réaliste, 400 documents), contre 27,7 % et 0 % sur
le texte d'origine : ces détecteurs reposent sur la majuscule initiale. Cela
vaut pour une dictée transcrite comme pour un message tapé tout en minuscules.
Depuis P2-118, `Ecluse.redact` le **signale** dans `warnings` (texte d'au
moins trois mots et sans aucune majuscule ; message ajusté par P2-133 : la
détection y est « moins sûre », plus « absente »). Depuis P2-119, un détecteur
dédié (`NomMinusculesDetector`, actif seulement sans aucune majuscule)
rattrape les **noms** : civilité suivie d'un nom, ou prénom connu suivi d'un
mot (P2-124 : pas si ce mot est un adjectif et le prénom un mot courant,
« rose pâle » ; 280 → 0 faux positif sur un témoin de faux amis écrit par le
projet). Fuite des noms sur le corpus réaliste en minuscules : 100 % → 2,2 % ;
adversarial : 100 % → 27 % ; 0 faux positif sur le témoin en minuscules.
Depuis P2-120, adresses et établissements y sont rattrapés aussi
(`MinusculesRecapitaliseDetector` : les détecteurs habituels lisent un texte
d'ombre recapitalisé, de même longueur). Fuite sur le corpus réaliste en
minuscules : adresses 100 % → 0 %, établissements 87 % → 0 % ; adversarial :
94 % → 26,6 % et 47 % → 0 % ; 0 faux positif sur le témoin en minuscules et
sans ponctuation. Pour les adresses, seule la commune après un code postal
est recapitalisée, et le nom de voie seulement après un indice d'adresse
(« située », « demeurant », « domicilié », « adresse … : », P2-131 ;
adversarial 26,6 % → 1,9 %) : **une voie sans code postal ni indice
(« rdv au 3 route de vellexon ») reste non détectée** en minuscules, pour ne
pas masquer « 3 chemin de fer » ou « 12 place disponible ». Les mots outils, unités et noms de comptage
(« 70000 euros », « 21000 dossiers ») ne sont pas recapitalisés ; un autre
nom commun après un code postal peut être pris pour une commune
(sur-masquage). Un patronyme seul sans civilité ni prénom connu n'est pas
détecté, sauf s'il a été établi plus haut ou dans le dossier (P2-144).
**Lexique de formes verbales fourni par l'application (P2-251, option
`formesVerbales`, désactivée par défaut).** Avec le fichier de
`packages/ecluse_lexique` (511 245 formes de Morphalou 3.1), un prénom suivi
d'une forme verbale est masqué seul : sur la sonde de P2-240 (`Ecluse.redact`),
verbes masqués 810 → 0 sur 1 280 phrases (reserve 180 → 0 sur 200, reserve2 630
→ 0 sur 680), 0 prénom en clair. **Fuite connue et assumée seulement si
l'application active l'option** : un patronyme homographe d'une forme du
lexique (« laurent », « roche », « martinez »…) passe **en clair** derrière un
prénom dans un texte sans majuscule ou en casse de phrase (« rdv avec marc
laurent ») ; 5 583 patronymes du fichier de l'INSEE (4,5 % des naissances) sont
dans ce cas. Aucun nom annoté des 76 corpus du dépôt n'est perdu (listes de
patronymes courtes) : ce zéro ne dit rien des noms réels. Retirer du lexique les formes qui sont
des patronymes fréquents réduit la fuite au prix de verbes de nouveau masqués
(voir la PR de P2-251 pour le chiffrage par seuil).
**Homonymes écartés par les listes d'exclusion : signalés (P2-310, 27 novembre
2026).** Quatre listes retirent un mot de ce qui serait masqué comme nom :
`verbes_conjugues`, `statuts`, `mots_voisins_neutres` et `mots_de_role` (inventaire
`agent/specs/P2-308.md`). Un patronyme qui s'écrit comme un de leurs mots (« Madame
Marié », « le dossier de Avril », « le dossier de Maître », « sophie porte a
rappelé ») **n'est pas masqué** : choix assumé (aucun verbe masqué, P2-240 ; « dans
le doute, masquer » ne vaut pas pour un mot courant). `Ecluse.redact` le signale
désormais « mot pris pour un nom commun derrière un prénom, une civilité ou « le
dossier de », non masqué : à vérifier » (compte et positions, jamais la valeur), sauf
si une entité couvre le mot. Aucun masquage ne change. Sonde de P2-308 (chemin
`Ecluse.redact`) : verbes 0 → 170 / 170, statuts 0 → 29 / 29, jours et mois 0 →
30 / 30, mots de rôle 0 → 30 / 30 patronymes en clair signalés ; les autres listes
restent silencieuses (hors fiche). **Coût** : dans un texte **entièrement en
minuscules** (dictée, transcription), chaque « sophie rappelle » légitime est aussi
signalé quand il est aussi un patronyme INSEE (un verbe, pas un nom) : sur la sonde
de P2-240 mise en minuscules, 240 documents sur 1 280 ; en casse ordinaire, 0 sur
1 280. Seuls les mots qui sont aussi un patronyme (≥ 30 naissances, 236 mots, fichier
généré `homonymes_patronymes.dart`) sont signalés : « M. Bénéficiaire du RSA » ne
l'est pas. Témoins propres rejoués :
0 document averti sur 43 680 (mots neutres 31 200, commune neutre 400, neutre
cedex 400, faux amis 400, réaliste 400, adversarial 400, v3 1 000, commune suivie
480, durci élargi 5 000, mots-nombres durci élargi 5 600, libellé fort 3 000). Ces
corpus ne contiennent aucune de ces tournures : le coût sur un texte naturel n'est
pas mesuré.
**Homonymes écartés, texte sans majuscule (P2-315, 27 novembre 2026).** Les chemins
« civilité » et « le dossier de » de l'avertissement ci-dessus exigeaient une
majuscule : dans un texte tout en minuscules (dictée, transcription, courriel
pressé), 243 des 607 homonymes en clair de la sonde de P2-308 n'étaient pas
signalés (« le dossier de avril », « madame fait est venue »). Ils le sont
désormais : **607 / 607** (364 avant) ; en casse ordinaire, 77 / 77, inchangé.
Chemin mesuré : `Ecluse.redact`. Aucun masquage ne change. Un mot suivi
immédiatement d'une entité masquée n'est pas signalé (« le dossier de monsieur
pelletan » : « monsieur » est un titre, le nom est masqué). **Coût** : un nom
commun qui est aussi un verbe conjugué, un statut, un jour, un mois ou un mot de
rôle **et** un patronyme INSEE est signalé derrière « dossier de », « à la demande
de » ou « entretien avec » : « le dossier de contrôle » (8 documents sur 400 du
témoin `tournures_sans_nom`, 2,0 %, tous « contrôle » ; 0 avant). Sur 100 992
documents des corpus du dépôt, 0 autre avertissement nouveau. **Limite qui
demeure** : une civilité **capitalisée** devant un mot en minuscules (« Madame fait
un malaise ») n'est pas signalée ; ce chemin n'est pas celui du texte sans
majuscule. Mesurée par P2-322 (`agent/specs/P2-322.md`, `Ecluse.redact`, graine 42),
puis réduite par P2-325 (27 novembre 2026) : voir le paragraphe suivant.
**Civilité capitalisée devant un mot en minuscules (P2-322, P2-325, 27 novembre 2026).**
Sonde de 1 388 documents (treize listes × « Monsieur », « Madame », « M. », « Mme »
capitalisés, un homonyme de patronyme en minuscules derrière) : 1 092 (78,7 %) déjà
masqués, **296 (21,3 %) en clair sans avertissement**, 74 mots × 4 civilités. P2-325
signale **sept mots pleins** : `doit`, `fait`, `va`, `vient` (`verbes_conjugues`),
`demain`, `matin`, `soir` (`mots_voisins_neutres`), avec l'avertissement « mot pris
pour un nom commun » existant (compte et positions, jamais la valeur ; aucun masquage
ne change). Résultat sur la sonde : **28 / 28 signalés** (0 avant), 268 silencieux.
**Limite assumée, écrite** : les **67 mots-outils** (articles, prépositions, pronoms,
« est » : « Madame est venue », « Monsieur de… ») restent en clair sans avertissement,
un signalement avertirait sur presque toute phrase naturelle. Bruit du signalement
ajouté : **0** document de plus sur les 298 949 documents témoins propres de P2-322
(75 corpus, dont 200 000 phrases de soin sans personne) ; tableau de bord de P2-320
(`etat.sh`) inchangé, pire corpus 2,25 % (seuil : 5 %). Prédictions des 77 fichiers du
banc identiques octet pour octet avant et après (aucun masquage changé).
**Homonymes écartés : les treize listes signalées (P2-318, reprise de P2-316,
27 novembre 2026).** Les neuf autres listes d'exclusion des noms (`non_noms`,
`mots_structure`, `sigles_organismes`, `mots_contexte_non_noms`,
`articles_capitalises`, `sigles_exclus`, `prenoms_insee_exclus`, `mots_neutres`,
`outils_initiale`) laissaient aussi en clair, sans un mot, un patronyme qui s'écrit
comme un de leurs mots (« le dossier de Sans », « Madame Ma »). Elles sont signalées
comme les quatre premières : **aucune liste d'exclusion des noms n'est plus
silencieuse**. Sonde de P2-308, chemin `Ecluse.redact` : neuf listes 2 → **148 / 148**
patronymes en clair signalés, quatre listes 259 / 259 (inchangé) ; en minuscules
607 / 607, en casse ordinaire 77 / 77 (inchangés). Aucun masquage ne change. Trois
règles évitent le bruit : un faux ami de prénom écrit en minuscules (« iris sans
particularité », liste de `NomMinusculesDetector`) n'est pas lu comme un prénom ;
le mot qui suit un nom complet déjà masqué (« rappel chloé martin est ») n'est pas
signalé, mais « sophie porte » (seul « sophie » masqué) l'est ; un article suivi d'un
mot à majuscule (« à la demande de la Préfecture ») n'est pas signalé (règle ajoutée
hors fiche : sans elle, 59 documents sur 400 du témoin `tournures_sans_nom`, 14,75 %,
contre 8 avant). **Coût mesuré** (`bench/mesure_temoins_homonymes.sh`, 74 corpus,
`Ecluse.redact`) : `corpus_flou_fauxamis` 0 / 400 (38 / 400 avec le code de P2-316) ;
`tournures_sans_nom` 8 / 400 (inchangé) ; 0 en casse ordinaire sur les autres témoins
propres ; en texte sans majuscule, en casse mixte ou de phrase, au plus 9 / 400
(2,25 %, `flou_realiste_minuscules`), surtout « est », « pour », « au » derrière un
prénom connu seul (« monsieur gauthier est »). **Limite
qui demeure** : « le dossier de la » suivi d'un mot en minuscules reste signalé, voulu
(« la » peut être un patronyme).
**Prénom + verbe conjugué (P2-240).** « Sophie rappelle. » donnait un seul nom
de deux mots, puis le verbe était retenu comme patronyme et masqué dans toute
la suite d'un dossier (sonde reproductible `bench/generate_corpus_prenom_verbe.py` :
320 verbes masqués sur 400 phrases avec un verbe courant). Exigence du
mainteneur : aucun verbe n'est masqué, le LLM en a besoin. Une **liste fermée**
de formes verbales courantes (`verbes_conjugues.dart`, écrite par le projet) et
les terminaisons « -ait », « -aient », « -erait », « -eraient », « -eront »
écartent le mot qui suit un prénom : seul le prénom est masqué (320 → 0). Deux
limites assumées. **(1) Un verbe absent de la liste reste masqué avec son
prénom** : après l'extension de P2-242 (558 formes), 20 verbes écrits
après la première liste donnent encore 180 phrases sur 200, et 68 verbes
écrits avant la seconde extension 630 sur 680 (« Sophie sollicite. »),
sur-masquage seulement ; la liste ne couvre pas tout et ne généralise presque
pas. **(2) Fuite connue :
un patronyme homographe d'un verbe de la liste passe en clair derrière un
prénom** (« marc porte », « julien marche » : le nom n'est pas masqué ; un
patronyme en « -ait » ou « -aient » aussi). P2-242 étend la fuite : tout verbe ajouté (« marc dispose »,
« julien documente ») et les formes dérivées (pluriel, futur) sont en clair
s'ils sont aussi un patronyme ; mesure ponctuelle (21 novembre, texte en minuscules « rdv avec
marc calme ce matin. », 20 verbes ajoutés par P2-242 pris comme patronymes × 10 prénoms,
chemin `Ecluse.redact`) : **200 patronymes sur 200 en clair** (même chose
pour 20 verbes de P2-240 : 200 sur 200), c'est-à-dire que la fuite est totale
pour tout mot de la liste, par construction ; les terminaisons ajoutées (« -ifie »,
« -ionne », « -isent »…) ont été mesurées contre les noms annotés et les prénoms
INSEE d'effectif au moins 1 000, pas contre de vrais patronymes. Aucun mot de nom annoté des corpus
du dépôt (107 mots de plus de 4 lettres) n'est reconnu comme verbe, et aucune forme de la liste n'est un
prénom du gazetteer : la fuite n'est donc **pas mesurée** sur des patronymes
réels (le dépôt n'a pas de référentiel de patronymes, voir P2-231) ; à lire
comme un risque, pas comme un chiffre. Un texte entièrement en MAJUSCULES n'est
pas concerné ; relire avant envoi. La branche « civilité + prénom + mot » garde
son défaut équivalent (« monsieur marc loyer présente » : le verbe est masqué),
non traité ici. Dates et
téléphones ne sont pas touchés tant que les chiffres restent des chiffres.

**Texte entièrement en MAJUSCULES (P2-121).** Fuite globale doublée par
rapport à la casse ordinaire (corpus flou réaliste : 7,5 % → 14,8 % ;
établissements 0 % → 27,2 %, noms 27,7 % → 35,6 %), et faux positifs
d'adresse sur des montants ou des références (« 70000 EUROS », « 75015 POUR
L'ANTENNE ») : 194 sur le témoin. Depuis P2-122 : `AdresseDetector`
écarte en capitales une commune qui commence par un mot neutre, et les
établissements passent par le texte d'ombre de P2-120 ; fuite globale
14,8 % → 9,7 % (réaliste), établissements 27,2 % → 0 %, **0 faux positif** sur
le témoin. Depuis P2-123, les noms en capitales passent par `NomMinusculesDetector`
(texte mis en minuscules, même longueur) : 35,6 % → 2,2 % (réaliste),
23,7 % → 18,7 % (adversarial) ; fuite globale réaliste en capitales 9,7 % →
0,6 % ; 0 faux positif sur le témoin. Aucun avertissement n'est émis pour un
texte en capitales.

**Texte en capitales : communes en « LA », « LE », « LES », « L' » (P2-187).**
Une commune qui commence par un déterminant (« 01097 LA BOISSE CEDEX 1 », 2 222
communes du référentiel) était écartée avec les mots neutres : ni la commune,
ni le code postal, ni le CEDEX n'étaient masqués. Balayage des communes en
capitales, chemin `Ecluse.redact` : 8 736 adresses sur 139 500 en partie en
clair → 95 ; cause « déterminant initial » 8 457 → 4. **Coût, dit
franchement : un masquage en trop.** Un nombre à cinq chiffres suivi d'un
déterminant et d'un mot ordinaire non neutre (« VOIR 12345 LE SERVICE DES
ADMISSIONS. ») est masqué comme une adresse, et en capitales la « commune »
avale tous les mots qui suivent (« VOIR [ADRESSE_1]. »). Témoin versionné
(400 phrases, `bench/generate_corpus_determinant.py`) : phrases masquées en
capitales 26 / 200 → 107 / 200, en casse ordinaire 113 / 200 (inchangé).
Décision du mainteneur (15 novembre, `DECISIONS.md`) : un masquage en trop
coûte de la lisibilité, une commune en clair est une fuite. Le coût sur du
texte réel en capitales n'est pas mesuré.

**Texte en capitales sans « CEDEX » : nom exact du référentiel (P2-214).**
Décision du 16 novembre. En texte tout en capitales, la commune qui suit un
code postal est portée jusqu'à la fin de son nom quand ce nom, écrit en entier,
est l'un des 261 noms du référentiel que le motif ne lit pas seul : 251 de
cinq mots ou plus (« DHUYS ET MORIN EN BRIE »), 9 à parenthèse, tiret isolé ou
blancs multiples (« CHATEAU CHINON (VILLE) », « SARROUX - SAINT JULIEN ») et
« LES PLACES » (déterminant puis mot neutre). La table est écrite dans le
paquet (`communes_nom_exact.dart`, générée par
`tools/build_communes_nom_exact.py`) : le détecteur reste pur, rien n'est
chargé. Balayage en capitales sans CEDEX (`Ecluse.redact`, 139 500 adresses) :
**309 → 57** adresses en partie en clair. **Ce qui reste, par décision : la
forme B**, 57 adresses de 15 communes dont le premier mot est un mot neutre
(« SON », « VERS », « SOUS PARSAT », « AUX MARAIS », « JOURS LES BAIGNEUX ») :
sans « CEDEX », ni le nom ni le code postal ne sont masqués, parce que les
reconnaître ferait une adresse de « 08061 SON » ou « 70000 VERS » dans une
phrase (200 phrases sur 200 au témoin construit). **Ce que la règle ne
couvre pas** : une faute de lettre, une lettre omise, une ancienne commune
garde la limite d'avant, fin du nom en clair ; un texte en casse ordinaire n'est
pas concerné par la règle. **Écritures postales lues depuis P2-244** : « ST » et
« STE » sont lus « SAINT » et « SAINTE », et les noms sont comparés **collés**
(sans espace des deux côtés), ce qui absorbe une apostrophe ou un tiret perdu sans
espace (« DAURELLE », « CHATEAUCHINON »). Mesure (`Ecluse.redact`, 1 007 adresses
de 261 communes écrites hors référentiel, tout en capitales, sans CEDEX) :
**392 → 284** adresses en partie en clair ; « ST »/« STE » 66 → 0, apostrophe collée
9 → 0, tiret collé 33 → 0 ; les deux écritures qui restent sont la lettre fautive
(143) et la lettre omise (141), **non traitées** : pas de distance d'édition (option 2
de la spec P2-215, reportée après un témoin de noms longs). Ne sont pas lus non plus :
« ST. » avec un point, « S/ » pour « SUR », « STS », deux fautes dans un même nom. Le
dépliement ne vaut que sur la table réduite (261 noms) : la table complète
changerait le risque de faux positifs, non mesuré ici. La fréquence réelle de ces
écritures dans des adresses réelles n'est pas connue (aucune mesure sur des
adresses réelles : règle 1 de `CLAUDE.md`). **Coût mesuré** : « LES PLACES » est le seul nom de la table qui se
lit aussi comme du texte ; « VIREMENT DE 99307 LES PLACES EFFECTUE LUNDI », en
capitales, est masqué jusqu'à « PLACES » (8 phrases sur 200 au témoin des noms
de forme neutre, 0 avant ; les autres témoins sans adresse sont inchangés).
« LA REUNION », que la simulation de P2-206 donnait comme faux positif (1
phrase sur 200 au témoin déterminant), **n'en est pas un ici** : la table ne
contient que les noms que le motif ne sait pas lire, et « LA REUNION » n'en
fait pas partie ; ce témoin reste à 107 / 200.

**Texte en capitales : communes devant « CEDEX » (P2-201).** Cinq formes de
nom laissaient une commune en partie en clair quand « CEDEX » la suit sur la
même ligne : un mot neutre en tête (« 46090 VERS CEDEX 2 »), un déterminant
puis un mot neutre (« LES PLACES »), un complément entre parenthèses
(« CHATEAU CHINON (VILLE) »), un tiret entouré de blancs et deux ou trois
blancs de suite (« SARROUX - SAINT JULIEN »). Elles sont levées **devant
« CEDEX » seulement**. Balayage des communes en capitales avec « CEDEX n »,
chemin `Ecluse.redact` : 95 adresses sur 139 500 en partie en clair → 1 (« SAINT
M HERVE » : le « M » isolé est lu comme une civilité, `_titres`, et le numéro
de CEDEX reste). Balayage **sans** « CEDEX » : inchangé (338), la règle du mot
neutre y reste entière. **Coût, dit franchement : un masquage en trop.** Un
nombre à cinq chiffres, un mot neutre et « CEDEX » à la suite (« VIREMENT DE
70000 EUROS CEDEX 3 ») est masqué comme une adresse. Témoin du pire cas
(`bench/generate_corpus_neutre_cedex.py`, 400 phrases construites, aucune
adresse annotée) : phrases masquées en capitales 0 / 200 → 113 / 200, en casse
ordinaire 0 / 200 (inchangé). Les tournures de quantité (« total de », « lot »,
« réf. ») protègent toujours le nombre quand il suit un autre mot : 13 phrases
sur 200 au milieu d'une phrase contre 100 sur 200 en tête de phrase. Le témoin
dit le pire cas, pas une fréquence ; « nombre + mot neutre + CEDEX » est rare
dans un vrai texte, mais le coût n'est pas mesuré sur du texte réel.
Conséquence non demandée : les parenthèses, tirets isolés et blancs multiples
devant « CEDEX » sont aussi admis en casse ordinaire (le motif est partagé) ;
balayage en casse ordinaire avec « CEDEX n » : 41 → 8 adresses en partie en
clair, aucun autre chiffre du tableau de bord ne change.

**Commune dont le nom contient un mot de voie (P2-213).** 52 communes du
référentiel ont un type de voie dans leur nom (« Graffigny-Chemin », « La
Chaussée-Tirancourt », « Cours-la-Ville », « Rue »). Suivies d'une ligne « code
postal + mot » (une liste d'adresses, une ligne de quantité), elles étaient lues
à partir du mot de voie, la ligne suivante devenant le code postal de cette
« voie » : « 52417 GRAFFIGNY [ADRESSE_1] », le vrai code postal et le début du
nom en clair ; pour la commune de Rue, le premier chiffre du code postal seul
(« 8[ADRESSE_1] »). Balayage `bench/generate_corpus_commune_voie.py`
(`Ecluse.redact`, 3 744 documents, capitales et casse ordinaire, avec et sans
CEDEX) : documents à adresse en partie en clair **641 → 26**, dont code postal
ou début du nom en clair **615 → 0**. **Ce qui reste (26 documents, 4 communes,
tous sans CEDEX)** n'a pas le mot de voie pour cause : c'est la fin d'un nom de
plus de quatre mots (« SAINT JEAN DE LA RUELLE » derrière une vraie voie,
« VILLERS CHEMIN ET MONT LES ETRELLES ») ou lié par « au », « et »
(« Villeneuve au Chemin »), la limite des communes longues sans CEDEX décrite
dans ce document (P2-181, P2-205) ; ces 26 documents étaient déjà en défaut avant, à l'identique.
**Jetons fusionnés (levé en grande partie par P2-344, 3 décembre 2026).** Quand les
deux lignes sont chacune un « code postal + commune » reconnu, elles gardent un
jeton chacune. Sinon l'adresse était étendue jusqu'au vrai code postal et **les
deux lignes partageaient un seul jeton** : c'était le cas en capitales quand la
commune commence par un déterminant (« 80691 LA CHAUSSEE TIRANCOURT » puis
« 80000 AMIENS »). Depuis P2-344 l'adresse s'arrête devant le dernier « code
postal + commune » **quand celui-ci est retenu à part** (voir « Bornes des
adresses » plus bas) : 92 adresses trop larges à 0 au balayage `commune_voie`.
Reste fusionné : quand le code postal suit une tournure de référence (« Lot
52417 GRAFFIGNY CHEMIN CEDEX 7 » : le nombre, qui seul resterait en clair, est
masqué avec l'adresse) ou quand la ligne qui suit n'est pas retenue seule (une
posologie « 10000 UI »). Rien ne fuit, la restauration est exacte, mais le LLM voit
une adresse là où il y en a deux. La ligne « code postal + mot » qui suit reste
masquée en trop (1 248 / 1 248 au balayage) : sans référentiel des communes, rien
ne la distingue d'une commune. Le balayage ne couvre ni un texte tout en
minuscules, ni une commune hors référentiel.

**Bornes des adresses (P2-344, décision du 3 décembre 2026, point 26).** Mesure :
chemin `Ecluse.redact`, corpus de base, `bench/carte_precision.py` rejoué avant /
après (carte de P2-341).

- *Adresse trop courte (fuite partielle).* Un nom de commune ne finit jamais sur
  un mot de liaison. Quand le motif s'arrête au plafond de mots sur « ET », « EN »,
  « LE », « LA », « LES », « L », « D », « SUR », « SOUS », « SAINT(E) », « ST(E) » ou
  « MONT », le ou les mots de commune qui suivent sur la **même ligne** sont pris
  (au plus trois, majuscule initiale, jamais un titre). `adresse_tronquee` :
  **345 → 116**, adresses en partie en clair du corpus « écritures hors
  référentiel » (variantes fautives, 1 007) : **284 → 95**, fuite au caractère de
  ce corpus : 2 262 → 1 053 caractères sur les 42 182 annotés, aucun document moins
  couvert. **Coût** : un mot de plus masqué quand le plafond tombe sur un mot de
  liaison dans un texte qui n'est pas une commune (« 02213 DHUYS ET MORIN EN
  ATTENTE » : « ATTENTE » est masqué, épinglé jusqu'ici comme « un début de nom
  sans sa fin ») ; mesuré sur le corpus `commune_suivie` : 13 documents sur 480
  prolongés d'un mot (« DOSSIER EN COURS »), 3 739 → 3 855 caractères de suite
  masqués sur 6 659.
- *Ce qui reste trop court (116).* **99** du corpus « écritures hors référentiel »
  (+ 10 « Villeneuve au Chemin » de `commune_voie`, + 7 de `cedex_balayage`) :
  85 fois le plafond tombe sur un mot qui n'est pas de liaison (« … LA VILKE AUX
  BOIS [LES DIZY] », nom coupé par la faute de frappe), 14 fois sur « DE », « DU »,
  « DES », « AU » ou « A » (laissés de côté exprès : « BESANÇON ET ENVIRONS DU
  [GRAND EST] » est un texte ordinaire, épinglé). Sans lexique des communes, « …EN [BRIE] » et
  « …EN [ATTENTE] » ont la même forme ; ces cas ne se corrigent pas sans le
  référentiel. Les 7 de `cedex_balayage` ont un mot en minuscules devant
  « CEDEX » (« plages », « ses environs », « sans Avoir ») ou un titre
  (« Bourg Madame »).
- *Prolongation au plafond (P2-351, 3 décembre 2026).* Quand le nom a atteint le plafond
  de quatre mots et que le mot suivant est une liaison (« ET », « EN », « SUR », « SOUS »,
  « LES », « LE », « LA », « L », « D », « DE », « DU », « DES », « AU », « AUX ») suivie d'un
  mot à majuscule initiale, le nom est prolongé (« SAINT FELIX DE EILLAC [ET MORTEMART] »).
  `adresse_tronquee` : **116 → 73** ; adresses en partie en clair du corpus « écritures hors
  référentiel » (1 007) : **95 → 52** ; aucun document moins masqué (comparaison document
  par document). **Coût** : un mot ordinaire derrière un nom de quatre mots est pris pour
  la suite du nom (« 12345 LA CHAPELLE ST MARTIN [EN ATTENTE] », devenu masqué ; épinglé
  jusqu'ici comme lisible) : `commune_suivie` +14 documents sur 480, +594 caractères de suite
  masqués sur 6 659 (3 855 → 4 449), `adresse_prolongee` 297 → 311. **Garde** : refusée si un
  détecteur de noms ou d'établissements trouve une entité qui chevauche les mots à
  avaler ; sans elle, « … ET Sophie Verdier » devenait « [ADRESSE_1] Verdier » (4 fuites sur
  6 textes éprouvés).
- *Ce qui reste trop court (73) après P2-351.* 31 : un mot de commune sans liaison après le
  plafond (« … EN TOURNE [A FUY] ») ; 12 : complément entre parenthèses hors CEDEX (« (CANTON
  DE …) ») ; 10 : nom coupé sur un « DE » final (« … ET MONT DE [JEUX] ») ; 9 : « au », « de »
  derrière un nom court (« Villeneuve [au Chemin] ») ; 6 : liaison derrière un nom court ou
  voisin refusé par la garde ; 4 : mot en minuscules devant CEDEX (« plages », « sans
  Avoir ») ; 1 : titre devant CEDEX (« Bourg Madame »). Sans lexique des communes, aucune
  de ces classes n'a de borne sûre : « EN TOURNE A FUY » et « EN ATTENDANT A FUY » ont la
  même forme.
- *Nom voisin après une liaison finale (P2-352, 3 décembre 2026).* Une commune qui
  **finit** sur une liaison (« 12000 LA CHAPELLE SUR », « SAINT ERME OUTRE ET ») prenait le
  mot suivant comme dernier mot de commune ; devant « Sophie Verdier », l'adresse plus longue
  l'emportait au chevauchement et « Verdier » restait **en clair** (constat de P2-351). Balayage
  `generate_corpus_liaison_finale.py` (480 documents) : **46 documents à voisin en partie en
  clair → 0** (348 caractères), 0 adresse moins couverte, 0 document moins masqué sur
  489 583 (comparaison document par document). Règle : quand la commune contient une liaison
  et qu'un nom ou un établissement détecté **dépasse** la fin de l'adresse en commençant dans
  ses mots de commune, l'adresse s'arrête avant lui. **Limites** : (1) un nom qu'aucun détecteur
  ne reconnaît (inconnu du lexique, en minuscules) reste avalé comme avant ; (2) **coût** :
  une fin de commune lue comme un nom (« SAYNT MARTIN DE ») est masquée sous `nom` et non
  `adresse` (7 documents des écritures hors référentiel, qui en gagnent : 52 → 49 en partie
  en clair), et un faux nom (« ENTRE NOËL ET », capitales) n'est plus avalé par l'adresse mais
  masqué seul : +12 caractères ordinaires sur le témoin `commune_suivie` en capitales. Le
  masquage ne peut que s'élargir : c'est du sur-masquage, pas une fuite.
- *Code postal seul : devant une civilité, sur sa ligne (P2-363, 4 décembre 2026).* Mesure P2-360 :
  « 75001 M. JEAN DUPONT » → « 75001 [NOM_1] » et « 75001⏎Paris » non masqué. Corrigé : après un
  code postal, une civilité ou un titre suivi d'un nom retenu ne fait plus une « commune » (le code
  postal est masqué seul) ; un code postal seul sur sa ligne est masqué quand la ligne suivante est
  une commune ou ouvre par une civilité ou un titre. Corpus de P2-360 (`Ecluse.redact`) : **code
  postal en clair 354 → 79 sur 640**, « 75001⏎Paris » 80 → 0 sur 160. **Limites** : (1) « code
  postal seul sur sa ligne, puis un nom nu » (sans civilité ni titre : 60 documents) reste en clair :
  un nombre seul au-dessus d'un nom est souvent un numéro ; (2) la « commune » de la ligne suivante
  est reconnue par un nom du référentiel embarqué (grandes communes, noms longs) **ou par sa forme**
  (un à trois mots à majuscule initiale, ni mot neutre, ni titre, ni nom retenu) : aucun référentiel
  complet n'est chargé dans le détecteur, donc un mot ordinaire isolé à majuscule sous un nombre à
  cinq chiffres seul (« 54321⏎Remarques ») est masqué à tort si ce n'est pas un mot neutre ; (3) un
  nom **sans civilité** derrière un code postal (« 75001 Jean Dupont ») reste masqué comme adresse
  (jeton faux, aucune fuite) ; (4) « titre professionnel + nom seul » en capitales (« DR WEBER ») :
  le code postal de la ligne d'avant reste en clair si le détecteur de noms ne retient pas le nom
  (19 documents).
  *Code postal seul sous un nom ou un établissement (P2-674, 17 décembre 2026).* Mesure P2-660 (famille
  F7) : « Mme Durand⏎25290 » (rien derrière, ou une ligne de prose) laissait le code postal en clair.
  Corrigé : un code postal de département valide, seul sur sa ligne, sous une ligne (une ligne vide
  permise) qui **finit** par un nom ou un établissement que les détecteurs retiennent, est masqué.
  Corpus `cp_sous_ligne` (`Ecluse.redact`) : code postal en clair 640 → 325 sur 1 280 ; 0 sur 160 pour
  les lignes de nom, de civilité + nom et de libellé + nom. **Limites** : (1) restent en clair les
  lignes d'avant qui ne sont ni un nom ni un établissement retenu (« BP 42 », « Bâtiment B », « Né le
  … », « Adresse : » : 310 documents ; « Centre hospitalier de Vesoul », que rien ne détecte : 15) ;
  (2) **coût** : sur le témoin de nombres à cinq chiffres (640
  documents), les nombres masqués à tort restent à 360 : la règle ne vaut que sans ligne derrière ou
  derrière une ligne qui n'a pas la forme d'une commune (phrase, téléphone, courriel) ; derrière une
  commune probable, la règle de P2-363 décide seule, comme avant. Hors corpus, un nombre à cinq
  chiffres seul sous un nom, en fin de texte, est masqué comme adresse (sur-masquage, pas une fuite).
  *Faux positifs gardés (P2-368 → P2-375 abandonnée, 5 décembre 2026, décision 43).* Le témoin de
  #669 (480 documents sans adresse, `Ecluse.redact`) masque 374 fois à tort un nombre de cinq
  chiffres seul sur sa ligne suivi d'un mot à majuscule (« Score :⏎12345⏎Bon » → « Score :⏎
  [ADRESSE_1] »). Quatre règles successives ont été essayées pour l'éviter (annonce d'adresse,
  mots courants, annonce sur deux lignes, libellé non postal) ; chacune a fait repasser en clair un
  code postal que `main` masquait (17 à 81 régressions selon la sonde). Ces faux positifs sont donc
  assumés : un nombre masqué en trop vaut mieux qu'un code postal qui fuit (principe 0). Un critère
  sûr (référentiel des codes postaux réellement attribués, par exemple) permettrait d'y revenir.
- *Courriel, téléphone ou identifiant voisin d'une adresse à liaison (P2-361, 4 décembre 2026).*
  La garde de P2-352 ne regardait que les noms et les établissements : « 02494 BHUYS ET MORIN EN
  Brie.Duprat@exemple.fr » donnait « [ADRESSE_1].Duprat@exemple.fr ». Elle couvre maintenant aussi
  le courriel, le téléphone, l'identifiant, le NIR et l'IBAN, et reconnaît la liaison portée par le
  premier mot (« Bourg-en », « Villeneuve-les »). Balayage `generate_corpus_liaison_finale.py
  --etendu` (480 documents, mesuré sur `Ecluse.redact`) : **95 → 39 documents à voisin en partie en
  clair** ; le témoin sans commune en donne 35 : il en reste donc 4 dus à la liaison. **Limites** :
  (1) un détecteur de **noms** qui lit « Chapelle-sur Marie.Garnier » comme un nom l'emporte sur le
  courriel au chevauchement : le nom est masqué, le domaine « @exemple.fr » reste en clair (même
  sans adresse devant : « Chapelle-sur Marie.Garnier@exemple.fr » → « [NOM_1]@exemple.fr ») ; le
  défaut est dans la résolution des chevauchements, pas dans l'adresse (P2-362) ; (2) une
  adresse arrêtée avant son dernier mot de liaison (« 73421 SAINT ERME OUTRE » + « ET » en clair, 2
  à 3 caractères, aucun voisin concerné) ; (3) « NOM, Prénom » sans civilité n'est pas toujours lu
  comme un nom, avec ou sans commune devant (16 documents sur 48, identiques au témoin).
  *Correction P2-365 (4 décembre 2026, régression trouvée par la sonde sur #659).* La liaison lue
  dans le premier mot coupait « 12000 Bourg-en Bresse, Marie.Garnier@exemple.fr » devant un
  candidat nom (« Bresse, Marie ») qui perdait ensuite contre le courriel : « Bresse » restait en
  clair. L'adresse ne se coupe plus devant un nom ou un établissement qui chevauche un candidat à
  format sûr. Le défaut de fond (un candidat écarté laisse un morceau non couvert) reste celui de
  P2-362 / P2-366.
- *Adresse trop longue.* Sans référentiel, la suite d'une commune sur la même
  ligne (« 84014 PORT SUR SAONE ACCUEIL DU PUBLIC », « 54916 BESANCON Secteur
  Nord ») ne se coupe pas : rien ne la distingue d'un nom de commune de plusieurs
  mots. **297 adresses trop larges** restent (corpus `commune_suivie`, 0 %
  coupé) ; le masquage est plus large que l'annotation, jamais plus étroit. Borne
  sûre posée : devant un « code postal + commune » retenu à part (voir plus haut),
  `adresse_prolongee` : **389 → 297** (les 92 du balayage `commune_voie` à 0).
- *Rien n'est coupé à l'aveugle.* La coupe ne se fait que devant un code postal
  suivi d'une commune que le dernier passage retient de toute façon ; sinon le
  motif est celui d'avant, au caractère près.

- **Civilité, particule, nom en minuscules** (P2-1145). « mme le quorvaux »,
  « m. de quorvaux », « mme van quorvaux » sont masqués. Restent en clair :
  « mme de l'quorvaux » et, derrière « informer, prévenir, aviser, annoncer »,
  « mme du quorvaux » ; depuis P2-1166, « mme du quorvaux », « mme des quorvaux » et « mme de la quorvaux » sont masqués
  et le nom repris, sauf s'il figure dans une liste fermée de lieux, de services et de soins. **Coût** : tout autre mot derrière
  ces formes est masqué et repris ensuite (« mme du tableau ») : 63 textes sur 176 (avant l'ajout de 35 mots, décision 315) composés à partir des mots qui suivent « du,
  des, de la » dans les corpus de travail et témoin. Restent aussi en clair un patronyme égal à une fonction, un lieu ou un
  complément courant (« le maire », « de garde ») ou, derrière « le, la, les »,
  à un verbe conjugué. **Coût** : un mot ordinaire absent des listes fermées
  est masqué à tort (« m. le plaignant », « mme de corvée », « mme le
  dément »), comme l'était déjà le même mot collé à la civilité (« mme
  corvée ») ; dans un dossier, ce mot est ensuite repris seul. Sur 480 textes
  synthétiques construits pour cela avec des mots absents des listes,
  `Ecluse.redact` en masque 360 (0 avant).
  Une commune aussi (« mme de besançon appelle »). Quand deux noms suivent un
  prénom (« mme de marie brelin perrot »), le second est masqué (P2-1166), sans être repris seul plus loin.
- **Civilité collée, « Mr », nom entre guillemets** (P2-1146). En minuscules,
  « vu mr quorvaux », « m.quorvaux » et « mme «quorvaux» » sont masqués (entre
  guillemets, le nom seul). Restent en clair : « mme (quorvaux) », « mme
  'quorvaux' » (apostrophes droites), « me.quorvaux », « m.li » (collé ou entre
  signes, trois lettres au moins), et un patronyme égal à un mot écarté
  (fonction, lieu, participe, forme conjuguée). En casse ordinaire, le nom de
  « Vu M.quorvaux » n'est pas repris par la pièce suivante d'un dossier.
  **Coût** : « mr » suivi d'un mot quelconque (« mr propre ») est masqué, comme
  « m. » l'était déjà ; un identifiant technique (« pr.title ») peut l'être.
- **Le nom qui précède « née », « ép. », « veuve » (P2-1726).** Sans civilité, le mot à capitale collé devant, si un mot
  à capitale suit la tournure, est masqué (« Zelgof née Tulvec »). **Restent en clair** : devant « épouse » ou
  « divorcée » ; un patronyme homonyme d’un mot courant ou d’une commune, sauf quelques patronymes très portés
  (« Bernard », « Roux ») ; un nom en deux mots sans trait d’union (seul le second est lu). **Masqué à tort** : un mot
  à capitale d’aucune liste devant « née X ». Le dossier n’apprend pas ce nom : seul, il reste en clair dans la suite.

- **Prénom en tête devant un verbe de personne (P2-1712).** « Julie a mal dormi », « Karim refuse » : le prénom reconnu
  est masqué devant une liste fermée de verbes (dormir, refuser, réclamer, pleurer, crier, déambuler, « va mieux »,
  « a chuté », « est agité »…). **Restent en clair** : un autre verbe ; un prénom absent de la table ou qui est aussi un
  mot ; un patronyme seul (« Zorbel a mal dormi »).

- **« Kiné : Zelgof » (P2-1867).** Derrière un métier ou une fonction d'une liste fermée et deux-points, un mot à
  capitale seul dans son champ est masqué. **Restent en clair** : un patronyme qui est aussi une commune (« Roux »,
  « Blanc », « Boyer ») ou un mot courant (« Petit ») ; deux mots (« Zelgof Vorzec », « Zelgof et Vorzec ») ; un mot
  suivi d'un autre (« Zelgof mardi ») ; une fonction hors liste (« Cadre : ») ; « Référent : » et « Tuteur : » (P2-1403,
  P2-1119 : signalé ou laissé hors d'un formulaire) ; un texte tout en capitales. Le dossier
  n'apprend pas ce nom : repris seul plus loin, il reste en clair. **Masqué à tort** : 0 des 100 mots du test, mais
  22 sur 98 d'un second jeu écrit après la règle (« Férié », « Garage », « Buanderie », « Suture »).
- **« Appeler AS Zelgof avant midi » (P2-1734).** Le nom derrière « AS », « Psy » et les autres métiers abrégés est lu
  aussi quand « avant » ou « après » le suit, derrière une tournure de personne (« Appeler », « Vu avec »). **Restent en
  clair** : un nom en deux mots sans prénom derrière « AS » (« AS Zelgof Tulvec avant midi ») ; la même phrase sans
  tournure de personne ni verbe.
- **« née », « épouse », « veuve » en minuscules** (P2-1172). Le mot écrit en
  minuscules qui suit (« née quorvaux », « l'épouse quorvaux », « veuve josette
  quorvaux ») est masqué et repris dans le texte et le dossier. **Coût fort** :
  un adjectif ou un nom commun absent de la liste fermée est masqué de même
  (« épouse accablée » l'est par la terminaison, « épouse lucide. » est
  masqué) et repris ensuite : sur 240 textes dont le vocabulaire a été écrit
  après la règle, 144 sont masqués. Une phrase dont seule la première lettre est capitale
  compte comme « en minuscules » : le coût vaut aussi pour elle. « son épouse quorvaux » est masqué (`son épouse [NOM_1]`, comme « mon épouse
  quorvaux »), mais « sa veuve quorvaux » et « ma veuve quorvaux » restent en clair (rejoué le 26 décembre 2026 ; les
  autres possessifs et « une » n'ont pas été rejoués). Restent aussi en clair : un nom égal à un mot de la liste, à une
  forme conjuguée ou terminé comme un participe (« -é », « -ée », « -ant »,
  « -inte »), comme un adjectif en « -euse », « -ible », « -able », « -ique »,
  « -ive » ; et « né x ». Un texte
  tout en capitales n'est pas lu par cette règle.

- **« la famille x » hors casse ordinaire** (P2-1173). Dans un texte tout en
  minuscules ou tout en capitales, le mot derrière « famille », « couple », « consorts » ou « les
  époux, les enfants » est masqué et repris. **Coût fort** : un mot ordinaire
  absent des listes fermées l'est de même (« les enfants lucides ») : 6 témoins
  sur 200 écrits avant la règle, mais 66 sur 126 (52 %) sur un vocabulaire qui
  n'a pas servi à l'écrire. Une phrase dont seule la première lettre est capitale
  compte comme « en minuscules » : le coût vaut aussi pour elle. **Restent en clair** : la casse ordinaire, un nom
  égal à un mot des listes ou à une forme conjuguée, ou terminé comme un
  participe, un nom abstrait (« -ence », « -ment ») ou un adjectif.

#### 5.2.5 Variantes d'écriture : noms, dates, civilités, voies, CEDEX

**Lettres hors du jeu français usuel dans un nom (P2-33).** La majuscule initiale d'un mot de
nom ne couvrait que A-Z et quelques lettres françaises : un nom commençant par Á, Ó, Ñ, Œ,
Ł, Ş, Ž… ou contenant des lettres vietnamiennes n'était masqué qu'en partie (« François Œil »
donnait `[NOM_1] Œil`). Sur 20 formes de noms sondées, 15 étaient détectées en entier ;
après P2-33, 11 noms de test sur 11 (espagnols, portugais, polonais, tchèque, turc,
vietnamien, scandinave) sont masqués en entier avec une restauration identique, sans mot
capitalisé isolé pris pour un nom (« Œuvre », « Ångström » seuls). Les prédictions du banc
(dossiers, flou, patronymes y compris les leurres de faux positifs) sont inchangées octet pour
octet : les corpus ne contiennent pas ces lettres. Reste non détecté : un nom écrit sans
majuscule. La détection de noms reste une heuristique sans liste exhaustive (§ 1) ; aucune
mesure de faux positifs n'a été faite sur de vrais textes espagnols, polonais ou vietnamiens.
**Constat de P2-765 : le « 11 sur 11 » ci-dessus est trop optimiste** pour les lettres ư, ơ, ș et ț, qui laissent un fragment
du nom en clair derrière une civilité : voir [la section dédiée](#noms-à-lettres-vietnamiennes-ou-étendues--un-fragment-reste-en-clair-p2-765-décision-191).

**Dates de naissance aux séparateurs espacés (P2-34).** Sonde de 23 formulations d'une date
de naissance : 16 détectées. Parmi les 7 manquées, deux sont des formes numériques courantes :
des blancs autour des séparateurs (« né le 12 / 03 / 1950 ») et des blancs pour tout
séparateur (« née le 12 03 1950 »). Elles sont désormais détectées (11 tests, contexte « né
le », « DDN »… toujours obligatoire ; les négatifs restent non détectés : année sur 5 chiffres,
jour sur 3 chiffres, date sans contexte) ; banc inchangé octet pour octet. **Restent non
détectées, par choix de périmètre** (le détecteur exige un contexte de naissance et une date
complète) : une année seule (« née en 1950 » ; le mois et l'année sont lus depuis P2-1853, plus bas), un
âge seul (« âgé de 73 ans »). Ce sont des quasi-identifiants que le masquage ne retire pas ; le
rapport de risque (`Ecluse.redact(riskReference: …)`) repère l'âge en chiffres, mais pas une
année de naissance seule (rappel limité, § 7). La date suivie ou précédée d'un âge sans mot de
naissance (« 12/03/1950 (73 ans) ») est révisée par P2-474, ci-dessous.

**Quatre écritures d'une date entière (P2-1843).** « 13 01 33 », « 13/janv/1933 », « 13 du 01 1933 » et « 19330113 »
sont masquées derrière un libellé de naissance ou dans une colonne de naissance (mesure `agent/specs/P2-1824.md`,
`Ecluse.redact`, graine 1824, 200 tirages : 200 en clair sur 200 avant, 0 après, sept chemins). « 13 01 33 » suivi de
« ch » sans numéro reste lisible, comme un jour ou un mois impossible. Un numéro qui a l'une de ces formes derrière un
libellé de naissance est masqué (et se restaure). **Restent en clair** : mois et année seuls, année seule.

**« nés le … et le … » (P2-1833).** « nés le », « nées le », « né(e)s le » sont des libellés de naissance ; derrière eux et derrière « né(e) le », la date
qui suit immédiatement par « et le » est masquée aussi. **Restent en clair** : une troisième date, une seconde date
écrite sans « le », ou séparée de la première par d'autres mots (« … à Lyon et le … »).

libellé de naissance est masqué (et se restaure). **Restent en clair** : année seule.

**Mois et année (P2-1853, décision du mainteneur).** « DDN : janvier 1933 », « née en janvier 1933 », « 01/1933 » sont masqués
derrière un libellé de naissance ou dans une colonne de naissance (année 1900 à 2099). **L'année seule reste lisible**
(« née en 1933 », « DDN : 1933 ») : elle sert au soin. **Masqué à tort** : « né en mars 2019 » dit d'une chose (un projet,
un dispositif). **Restent en clair** : sans libellé, année à deux chiffres (« 01/33 »), « janvier de l'année 1933 ».
Derrière un chiffre ou un nombre en lettres, « mois année » n’est pas lu seul : la date entière, avec son jour, passe devant.

**Six chiffres collés (P2-1665).** « DDN 280872 » et « né(e) [à lieu] le 191082 » sont masqués (aussi « D.D.N. » et
« n. le ») quand le jour (01 à 31) et le mois (01 à 12) sont plausibles ; l'année est quelconque. **Restent en clair** :
six chiffres derrière un autre libellé (« Date de naissance : 280872 », « DOB 280872 », « né 280872 », une colonne de
naissance), sans libellé, ou dans un autre ordre (AAMMJJ quand il ne donne pas un jour et un mois plausibles). Un
numéro de six chiffres qui a la forme d'une date, écrit derrière ces deux libellés, est masqué (et se restaure). Avec
une date de référence, la date n'est pas généralisée : le jeton reste.

**Date collée à un nom (P2-1851).** « Mme Zorvor (12/03/1948) », « Zorvor Julie 12/03/48 », « ZORVOR Paul -
12/03/1948 », « Mme Zorvor° 12/03/1948 » : une date `jj/mm/aa(aa)` collée à un nom **déjà masqué** (parenthèse,
virgule, « du », « ° », « * », tiret ou blanc) est masquée jusqu'à l'année **2010**, borne fixe écrite dans le code
(elle vieillit : le détecteur ne lit pas l'horloge). **Coût accepté** : la date d'un antécédent écrit ainsi perd sa
date pour le LLM (39 sur 100 antécédents inventés, années 1965 à 2026), comme la date d'un couple (« M. et Mme X,
12/06/1976 ») ; elle reste restaurée dans la réponse. Sur deux chiffres, la date est masquée dans le doute
(« 00 » à « 10 » et à partir de « 28 »). De « 11 » à « 27 » elle reste lisible : une naissance de 1911 à 1927 écrite
ainsi **reste en clair** (« Mme Zorvor, 12/03/24 » pour une personne née en 1924). Reste lisible aussi la case d'un
tableau (tabulations, ou virgules quand elle ne porte qu'une date, une heure ou une mention courte) placée sous un en-tête de date qui n'est pas une naissance (« Date d'admission »,
« Entrée », « Sortie », « Dernière visite », « Vaccin », « Échéance »), par liste fermée, et seulement si la ligne
d'en-tête porte aussi une colonne des personnes (« Nom », « Prénom », « Patient », « Résident »… : sans elle, « Bonjour,
départ » se lirait comme un en-tête) : sous « Date » seul, un intitulé inconnu ou un tableau sans colonne des
personnes, la date collée à un nom est masquée, comme dans un tableau sans en-tête ou après une ligne vide. Restent aussi en clair : les
années 2011 et suivantes sur quatre chiffres, une date entre crochets, derrière « : » ou « ; » ou à la ligne, un mot entre le
nom et la date (« opérée le »), et un nom que Écluse ne masque pas (« Enfant Zorvor (12/03/1948) »). Une date derrière
un nom de lieu (« École Jules Ferry, 19-12-1981 ») ou un intitulé de diplôme reste lisible, par listes fermées.

**Date de naissance à côté d'un âge (P2-1802).** « Patiente de 78 ans (12/03/48) », « Femme de 78 ans du 12/03/1948 »,
« M. Zorvor, 12-03-1948, 78 ans » : la date est masquée sans mot de naissance et sans date de référence, quand au plus
quelques signes la séparent de « N ans » (blancs, virgule, parenthèses, tiret, « du ») et que « année de la date + âge »
tombe entre **2015 et 2036** (bornes fixes écrites dans le code : le détecteur ne lit pas l'horloge). Une date placée
**avant** l'âge doit en plus ouvrir la phrase ou suivre une personne. Restent en clair : un mot entre la date et l'âge
(« veuve », quand la date n’est pas non plus collée à un nom masqué, voir P2-1851), une cellule ou un `;`, « 78 ans, le 12/03/48 », un texte rédigé hors de ces bornes, un nom de plus de deux
mots sans civilité avant la date, une date aux chiffres séparés par des blancs. Masqué à tort : la date d'un événement
collée à un âge quand l'addition tombe dans les bornes (« Enfant Zorvor, 12/03/2022, 12 ans »), ou la date d'une durée
dont le mot n'est pas dans les listes fermées (« Abonnement… » l'est, « Stage 20 ans (12/03/2006) » ne l'est pas).

**Second en-tête collé sous un tableau (P2-1805).** Il n'est relu que si toutes ses cellules remplies (au moins deux)
sont des intitulés connus et s'il a la même largeur que le premier. Ses colonnes s'ajoutent à celles du premier : les
valeurs du second tableau placées sous une colonne du premier peuvent être masquées à tort. Un seul intitulé inconnu (« Lit »), ou un second
tableau sans en-tête avec les colonnes dans un autre ordre, laisse ses noms et matricules en clair.

**Date de naissance reprise ailleurs (P2-1888).** Une date de naissance masquée est aussi masquée partout où le même
jour est écrit, dans le même texte et dans les pièces suivantes d'un dossier : « 12/03/1948 », « 12-3-1948 »,
« 1948-03-12 », « 12 mars 1948 », « 12/03/48 », « 12031948 ». La même écriture reçoit le même jeton, une autre
écriture une variante (`[DATE_NAISSANCE_1.2]`), pour que la restauration rende le texte exact. **Coût accepté** : un
événement tombé le même jour que la naissance est masqué aussi ; sur deux chiffres le siècle n'est pas lu
(« 12/03/48 » vaut 1948 comme 2048) ; huit chiffres collés égaux à la date (un numéro) sont masqués. **Restent en
clair** : le jour écrit sans année (« le 12 mars »), en anglais, dicté en lettres, à l'envers sur deux chiffres
(« 48-03-12 »), ou dans une pièce du dossier passée **avant** celle qui établit la naissance.

**Date de naissance sans libellé sur une ligne de coordonnées (P2-1362).** Une date complète à année sur quatre
chiffres est masquée quand elle occupe seule son champ sur une ligne qui porte à la fois un courriel et un numéro de
téléphone français (« … – 24/06/1999 – Bât. B »), ou derrière « 🎂 ». Restent en clair : une ligne avec un seul des
deux, une année sur deux chiffres, une année hors de 1920 à 2012 (bornes fixes, le détecteur ne lit pas l'horloge :
une personne née après 2012 n'est pas lue), deux lignes voisines de coordonnées (liste de personnes, où la date peut
être une entrée en poste), une ligne de tableau commençant par « | », une date en lettres abrégées. Masqué à tort :
une date de cette époque, sans libellé, seule dans son champ sur la ligne d'un courriel et d'un téléphone.

**Date de naissance implicite « date + âge » (P2-474, révise P2-34 ; décision 90).** Mesure
P2-470 rejouée (`Ecluse.redact`, 200 phrases par type, graine 42) : « Mme Quenelle, D, N ans »,
« Le résident (D) a N ans » et formes voisines laissent, par défaut, la date en clair dans
**71,5 %** des cas (IC95 % 64,9 à 77,3). Règle ajoutée au détecteur de dates de naissance, active seulement avec une
**date de référence fournie par l'appelant** (`DateNaissanceDetector(reference: (a, m, j))`),
jamais lue sur l'horloge. Une date complète (année sur 4 chiffres) est masquée comme date de
naissance quand, à la fois :

- un âge en années est à au plus 40 caractères, dans la même phrase (ni saut de ligne, ni `.`,
  `!`, `?` suivi d'un blanc, ni `;`, ni points de suspension entre eux), et **cohérent** avec
  elle : écart d'au plus un an avec l'âge calculé à la référence ;
- l'âge et la date se rapportent à **une personne désignée** (reprise 2, deux sondes de #832) : un
  nom trouvé par le détecteur de noms, ou une civilité au singulier suivie d'un nom, **accolé** à la
  date (« Mme Quenelle, D, N ans », « Odile Brinquet (D) a N ans ») ou dans la même suite sans
  autre mot (« Mme Quenelle, N ans, D », « D, N ans, Odile Brinquet »). Un mot entre le nom et la
  date (« opérée D », « entrée le D ») en fait une date d'événement, sauf devant « âgé(e) de » ou
  « âge : ». Ne comptent pas : un groupe (« les résidents », « M. et Mme X »), un nom commun (« le
  patient »), deux mots capitalisés (« Projet Associatif »), un nom d'établissement, de lieu ou
  de voie (« École Jules Ferry ») ;
- aucune étiquette de durée, de contrat ou d'âge d'une chose ne précède l'âge (« ancienneté »,
  « durée », « garantie », « terme », « délai », « bail », « anniversaire », « âge du »…).

**Anniversaire (P2-1455, même option).** « Mme X fêtera ses 83 ans le 14/03/2027 » donnait la date
de naissance entière (jour, mois, et l'année par soustraction). Le jour et le mois (avec l'année si
elle est écrite) sont masqués quand le verbe (« fêtera », « a fêté », « soufflera », « aura »,
« a eu », « atteindra »), suivi de l'âge et de « ans » ou « bougies », puis de « le » ou « ce », a
pour sujet une personne désignée juste devant, « il » / « elle », « le résident » ou « la patiente ».
Une association, un établissement ou un contrat n'est pas lu. **Restent en clair** : les tournures
sans ces verbes (« les 83 ans de Mme X, le 14 mars », « son anniversaire le 14 mars »), « sa mère
fêtera », une date écrite avant le verbe, et une personne inconnue du détecteur de noms. **Masqués à
tort** : « Le chien de Mme X fêtera ses 10 ans le 3 mai » ; « elle » qui désigne un bâtiment nommé
sans les mots connus (« La caserne… Elle fêtera ses 100 ans le 14 juillet »). L'âge reste en clair.

Avec la référence injectée, la naissance implicite de P2-470 reste en clair dans **50 %** des cas
(100 sur 200, contre 143 par défaut) avant P2-509. Les deux gabarits qui restaient étaient « Le résident (D) a N ans »
(nom commun) et « Quenelle Zorglub - D - N ans » (deux mots inconnus du détecteur de noms). **P2-509**
les masque (option seulement, chemin `Ecluse.redact` par la démo et le sas : 0 sur 43 et 0 sur 57 en clair)
par deux formes étroites : rôle au singulier avec son déterminant juste devant la date et « a N ans » /
« est âgé(e) de N ans » juste derrière ; un ou deux mots capitalisés en tête de phrase, puis « - D - N ans ».
Limite : la seconde forme devine un nom à sa seule place ; « Mardi - 12/03/2016 - 10 ans » est masqué en trop
(sur-masquage, jamais une fuite), et seule une liste fermée de mots de titre (« Projet », « Contrat »…) l'évite. La
version précédente de la règle les masquait, au prix de 48 à 100 % de faux positifs sur des titres,
des établissements et des groupes. Faux positifs après reprise 2 : 0 sur 200 dans chacune de douze
familles de témoins synthétiques adverses (la durée y vaut toujours le temps écoulé depuis la
date). Dates d'événements, administratives, de tableau et seules inchangées. Règle additive :
aucun masquage existant n'est retiré.

**Sur option, désactivée par défaut (P2-488, décision 94).** Depuis P2-1802 (décision 94 révisée),
une date **collée** à un âge est masquée sans l'option (voir plus haut) ; le taux qui suit a été mesuré
avant et n'a pas été remesuré. Sans l'option, **71,5 %** des dates de
naissance implicites de P2-470 (143 sur 200) partent en clair, dans `Ecluse.redact` comme dans la
démo et le sas. L'option s'active par `dateDeReference` (`Ecluse.redact`, `Ecluse.detect`,
`Dossier`), par la case « Masquer les dates de naissance déduites d'un âge » de la démo, ou par
`--dates-deduites` au lancement du sas. Elle n'est pas active par défaut parce que la sonde de #846
mesure plus de 10 % de faux positifs dans sept familles de témoins écrits pour la piéger (durées,
étiquettes de contrat, groupes, mots d'usage, établissements, actes signés, âge d'une chose) ;
l'activation par défaut attend que chaque famille passe sous 10 %.

**Limites.** (1) **Sans date de référence, la règle est inactive**, et `dateDeReference` est sans
effet quand l'appelant fournit sa propre liste `detectors:`. (2) **Restent en clair, par prudence** : une date et
un âge sans personne désignée (« Le 14/03/1958, 68 ans », « Patiente de 68 ans, D », « Elle a 81 ans
(D) ») ; un nom que le détecteur de noms ne trouve pas, ou qu'il ne connaît que par le dossier ; la
personne sur une autre ligne ou de l'autre côté d'un `;` (donc les lignes CSV `Nom;D;N ans`) ; un
nom sans civilité collé derrière un mot (« Concernant Odile Brinquet, D ») ; l'année sur deux
chiffres, l'âge en lettres ou en mois, l'âge à plus de 40 caractères. (3) « Mme X, D, N ans » où
N est une durée cohérente par hasard est **toujours** masquée à tort : la forme ne se distingue
pas d'une naissance (sur-masquage, jamais de fuite). (4) Les listes (étiquettes de durée, verbes de
cumul, mots d'institution) sont fermées. Tous ces taux viennent de témoins synthétiques écrits par
l'auteur de la règle : ils ne mesurent pas la fréquence dans des textes réels.
(5) **Le journal d'audit ne dit pas si l'option était active (P2-493, observation O1 de P2-492).**
Avec `dateDeReference`, `Ecluse.redact` remplace le détecteur `date_naissance` par une version
paramétrée qui **garde le même nom** ; `descriptionMoteur` ne liste que des noms de détecteurs
(version du moteur et noms, jamais un réglage) et la date de référence ne lui est pas transmise.
La chaîne écrite dans une entrée est donc **identique avec et sans l'option**, dans `Ecluse.redact`
comme dans la démo et le sas (lecture du code de `ecluse.dart` et de `redact_service.dart`, pas une
nouvelle mesure). Une entrée de journal **ne permet pas de prouver**, pour un DPO, que les dates
déduites d'un âge étaient masquées ; un compte `date_naissance` plus élevé n'en est pas une preuve
(il dépend du texte). L'application qui doit pouvoir le démontrer tient elle-même la trace de son
réglage. C'est le même choix que pour la liste de patronymes connus (« Le journal ne la voit
pas », liste de patronymes connus) : aucun champ n'a été ajouté au schéma d'audit.

**Civilités abrégées avec point (P2-35).** « Mme. » et « Mlle. » (avec point) ne déclenchaient
pas la règle de civilité, seules les formes sans point étaient reconnues : un prénom inconnu ou
un patronyme de deux mots restait en clair (« Mme. Sophie Mac Donald » laissait « Donald »).
Tests d'abord (3 rouges), puis correction d'une expression régulière ; banc inchangé octet pour
octet. Le patronyme seul dans un champ étiqueté, relevé par la même sonde, est traité en P2-36.

**Patronyme derrière une étiquette de champ (P2-36).** « Nom : Dupont ; Prénom : Jean » masquait
« Jean » (gazetteer) mais laissait « Dupont » : un patronyme n'a pas d'autre indice que
l'étiquette. Sont maintenant masqués le ou les deux mots capitalisés qui suivent « Nom de
naissance », « Nom d'usage », « Nom de famille », « Nom patronymique », « Nom marital » (toujours),
et « Nom » seul **à condition que « Prénom » apparaisse dans les 300 caractères suivants, sur la
même ligne ou la suivante** (« Nom : Aspirine » reste intact : l'étiquette seule est ambiguë).
Tests d'abord (6 rouges) ; banc inchangé (aucun corpus ne contient cette étiquette : la mesure
ne couvre donc pas cette règle, elle repose sur les tests). **Limites** : « NOM DE NAISSANCE »
tout en majuscules, « Nom et prénom : Jean Dupont » (ordre mixte, déjà couvert par le prénom),
un patronyme en minuscules (« Nom : dupont ») et une fiche où « Prénom » est plus loin ne sont pas
reconnus ; un médicament ou un produit nommé dans une fiche qui contient aussi « Prénom » dans la
fenêtre serait masqué à tort (sur-masquage, jamais de fuite). Un premier essai avec une
anticipation d'expression régulière était **cubique** (1000 « Nom » répétés : 40 s ; 2000 :
126 s) : remplacé par un contrôle en code sur une fenêtre bornée, avec un test de non-régression.

**Numéro de voie suivi d'une lettre (P2-37).** « 12 B rue des Lilas » laissait « 12 B » en clair
devant l'adresse masquée : seuls « bis », « ter »… étaient admis après le numéro. Une lettre
majuscule A à F isolée est maintenant acceptée (« 12 B rue », « 12B rue », « 3 A avenue »). Le type
de voie reste obligatoire, donc « Annexe 12 B : voir page 3 » n'est pas une adresse (3 tests de
non-détection). Tests d'abord (4 rouges) ; banc inchangé octet pour octet ; coût linéaire
(« 1 B rue » × 4000 : ~0,2 s). **Restent non traités** : lettre minuscule (« 12 b rue »), lettres
au-delà de F, « Lieu-dit », boîte postale, adresse sans code postal.

**Boîte postale (P2-1668).** « BP N », « B.P. N », « CS N », « TSA N », « Boîte postale N » partent avec l'adresse quand ils
précèdent un code postal et sa commune, sur la même ligne ou la ligne d'avant. **Restent en clair** : une boîte postale sans
adresse derrière, ou séparée d'elle par une ligne vide, un autre mot ou une virgule en fin de ligne (« BP 120, » puis
l'adresse à la ligne suivante).

**Numéro de CEDEX (P2-164, 13 novembre).** Mesure P2-157 : « 70000 VESOUL CEDEX 9 » était masqué jusqu'au mot
« CEDEX », et le numéro de distribution restait en clair (« [ADRESSE_1] 9 ») ; « cedex » en minuscules et
« , CEDEX 9 » restaient entiers en clair. Le motif « code postal + commune » accepte maintenant « CEDEX » dans toutes
les casses, après une virgule facultative, et **1 ou 2 chiffres** derrière lui, sur la même ligne. Tests d'abord
(12 rouges sur 20) ; par `Ecluse.redact`, adresses du corpus flou adversarial : 1,9 % → **0 %** de caractères en
clair (global 7,2 % → 6,7 %), toutes variantes de casse et de mise en page comprises ; corpus réaliste, témoins et
reste du tableau de bord inchangés. Contre-exemples testés : « 70000 VESOUL 3 agents » (pas de CEDEX : le nombre
reste), « CEDEX 2026 dossiers », « CEDEX 9e étage », un nombre à la ligne suivante, « Le service CEDEX 9 » hors
adresse. **Restent en clair** : la boîte postale (« BP 12 », « CS 40001 », « TSA »), avant le code postal ou sur
sa propre ligne (complément intercalé, hors périmètre v0, voir plus haut), et, sans « CEDEX » derrière elle, la fin d'une
commune de plus de quatre mots (ci-dessous, P2-181).

**Nom de commune masqué en partie (mesure P2-178 ; corrigé par P2-180 et, devant « CEDEX » seulement, par P2-181).** Par
`Ecluse.redact`, sur des adresses « code postal + commune + CEDEX » dont la commune vient du référentiel
(`agent/specs/P2-178.md`, `bench/generate_corpus_cedex.py`) : en écriture postale (capitales, espaces), une commune de
**cinq mots ou plus** laissait sa fin en clair, et « CEDEX » et son numéro avec elle (20,8 % des caractères de l'adresse
à cinq mots, 27,6 % à six, 34,9 % à sept ; 0 % jusqu'à quatre). Le CEDEX n'est pas la cause : dès que la commune est
masquée en entier, il l'est aussi.

**Corrigé devant « CEDEX » (P2-181).** Ce qui sépare un code postal du mot « CEDEX », sur la même ligne, est la
localité : devant « CEDEX », le nom accepté va jusqu'à neuf mots et admet les mots de liaison absents de la liste
courante (« et », « au », « à », « près », « devant », « di », « ès »…). Balayage : `postale` **145 → 7**,
`libelle_espaces` **626 → 15**, `libelle` 26 → 10, `capitales_tirets` 14 → 9. **Sans « CEDEX » derrière, rien ne
change** : « 07590 SAINT LAURENT LES BAINS LAVAL D AURELLE » seul sur sa ligne laisse toujours « LAVAL D AURELLE » en
clair, « 40660 Moliets et Maa » laisse « et Maa » (corpus par longueur, sans CEDEX : 263 adresses en défaut sur 1 960,
avant comme après). Allonger le nom sans cette borne masquerait davantage le texte ordinaire qui suit une commune : le
témoin `bench/generate_corpus_commune_suivie.py` mesure déjà 56 % des caractères d'une telle suite masqués (« 70000
VESOUL SERVICE DES ADMISSIONS » est pris en entier), et une règle « jusqu'à la fin de la ligne » le porterait à 73 %
(`bench/ETAT.md`). Le choix revient au mainteneur ; une table des communes le trancherait mieux (P2-182). Hypothèse
assumée de la règle : une mention placée entre la commune et « CEDEX » (« 70000 VESOUL SERVICE DES ADMISSIONS BATIMENT B
CEDEX 3 ») est masquée avec l'adresse.

Deux autres causes, **indépendantes de la longueur**, sont corrigées (P2-180) : la lettre « œ »/« Œ » (U+0153/U+0152),
hors des classes Latin-1 (`À-ÖØ-Þ`/`à-öø-ÿ`, qui s'arrêtent à U+00FF) du motif de commune — « 59112 Annœullin » perdait
tout après « Ann », une commune qui **commence** par « Œ » (« Œuilly ») n'était pas reconnue comme commune du tout ;
et un mot qui commence comme un titre abrégé (« M », « Me », « Pr », « Dr »…) suivi d'une lettre accentuée, refusé
comme une civilité annonçant un nom (« 93310 Le **Pr**é-Saint-Gervais », « 04190 Les **M**ées ») — `\b` de Dart se
fonde sur `\w` ASCII (sans drapeau `unicode`) : il voit une frontière de mot entre un « r »/« m » et une lettre
accentuée qui suit directement, comme si la civilité s'arrêtait là. Une vraie civilité devant un nom est toujours
suivie d'un espace ou d'un point (« Mme Durand », « M. Durand », « Dr Faure », « Me Blanc ») : inchangée. Balayage des
34 875 communes, une fois par écriture : `libelle` (officiel) **163 → 26**, `capitales_tirets` **143 → 14** ; `postale`
inchangé à 145 (cause dominante : la longueur, non traitée ici) ; `libelle_espaces` descend en sous-produit (901 → 626,
il partage ces deux causes avec sa cause dominante, les mots de liaison absents de la liste, non traités).

**Reste en clair, non corrigé** : sans « CEDEX », la fin d'une commune de cinq mots ou plus en écriture postale et un
mot de liaison absent de la liste courte quand le nom est écrit sans tirets (« Moliets et Maa », « Pont à Mousson »,
« au », « près », « devant »…) ; **sans** « CEDEX », une parenthèse dans le nom (« Bors (Canton de …) » ; devant
« CEDEX », levée par P2-201) et, avec ou sans « CEDEX », un mot en minuscules hors liste (« et ses environs »). Mesuré en casse ordinaire ; un texte tout en capitales ou sans
majuscule passe par d'autres détecteurs (mesure P2-183).

**Nombre à cinq chiffres hors adresse (P2-167, 13 novembre).** Par `Ecluse.redact`, « Commande de 70000 unités,
cedex 9 non concerné. » sortait avec « 70000 unités » masqué comme adresse. Deux règles : `AdresseDetector` seul
(code postal + mot à majuscule, même en casse ordinaire : « Réf. 55090 Standard ») et, dans un texte sans
majuscule hors début de phrase, le texte d'ombre de `MinusculesRecapitaliseDetector` (code postal + nom commun :
« 70000 unités »). Témoin `bench/generate_corpus_cinq_chiffres.py` (400 phrases sans adresse) : **130 → 74** adresses
prédites à tort (nombre après des mots : 64 → **8**). Le motif « code postal + commune **sans voie** » écarte
maintenant un nombre introduit par une tournure de quantité ou de référence (« environ », « lot », « réf. »,
« n° », « dossier », « commande », « facture », « total », et « de » **seulement après un de ces noms** : « commande
de 70000 unités »), jamais d'après le mot qui suit. **Restent masqués à
tort** : un nombre **en tête de phrase** suivi d'un mot (« 58699 Alpha livrés », 66 sur 200), qui a la forme d'un
code postal en tête de ligne (« 70000 Vesoul ») ; un nombre derrière une tournure absente de la liste, dont « de » seul
(8 sur 200). **Choix du 13 novembre** : « de » seul n'écarte rien, pour que « la mairie de 70000 Vesoul » ou « originaire
de 25000 Besançon » restent masqués ; mieux vaut un nombre masqué à tort qu'un code postal en clair. Une adresse avec numéro et voie (« rue du Lot 46000 Cahors ») n'est pas concernée. Adresses des corpus flous
et reste du tableau de bord inchangés.

**Nombre à cinq chiffres en tête de phrase : le masquage à tort est gardé (P2-177).** « 58699 Alpha livrés. » et
« 71344 boîtes expédiés. » (texte sans majuscule) restent masqués comme des adresses : 66 phrases sur 200 du témoin,
inchangé. La seule tournure qui les distingue de « 70000 Vesoul » est ce qui **suit** le nom : un mot en minuscules sur
la même ligne. Mesure par `Ecluse.redact` (`run_cp_tete_bench.dart`, règle simulée dans le banc, jamais dans `lib/`) :
écarter « nombre en tête + nom + mot en minuscules » retirerait les **66** prédictions à tort, mais ferait partir en
clair **108 adresses sur 432** du corpus `bench/generate_corpus_cp_tete.py` (toutes celles que suit un mot en minuscules :
« 25000 Besançon depuis 2019 », « domiciliée au⏎25000 Besançon depuis 2019 » dans une prose recoupée comme la rend un
PDF, « 70000 vesoul et environs » tapé sans majuscule), dont 36 en début de ligne, 36 en début de texte et 36 après une
phrase. Les adresses des corpus flous du tableau de bord, elles, ne seraient pas touchées (0 perdue) : aucune n'a
cette forme, ce qui dit seulement qu'ils ne l'exercent pas. Les deux formes ne se séparent donc pas sans perte, et
une adresse en clair est une fuite quand un nombre masqué à tort ne coûte que de la lisibilité : **rien n'est
changé dans le détecteur**. Pistes écartées sans mesure : juger les deux premiers chiffres (un département qui
n'existe pas) ne retirerait presque rien, un nombre quelconque ayant presque toujours un préfixe de département
valide, et ferait perdre des adresses étrangères à cinq chiffres ; une liste de noms de comptage (« unités »,
« boîtes ») reviendrait à ajuster le détecteur au témoin. Ce qui séparerait vraiment : reconnaître la commune
(table des communes d'`ecluse_reference`), ce que ce détecteur ne fait pas.

#### 5.2.6 Identifiants coupés, dates et étiquettes de champ

**Identifiant coupé par une fin de ligne (P2-38).** Sonde de 14 formes : un téléphone, un NIR, un
IBAN ou une date coupés entre deux groupes (« 01 99 00⏎12 34 », « FR76 3000 6000⏎0112 … ») n'étaient
pas détectés, alors que l'extraction d'un PDF ou le retour automatique d'un traitement de texte les
produisent souvent. La coupure est neutralisée **dans la vue de détection seulement** (le texte n'est
jamais réécrit) : entre deux chiffres elle devient une espace, après `/ . -` elle disparaît ; les
blancs et un `\r` autour sont absorbés. Tests d'abord (11 rouges) ; banc inchangé octet pour octet ;
coût linéaire (40 000 fins de ligne : < 1 s). Garde-fous testés : « Total : 150⏎Page 12 », « Chambre
12⏎Lit 3 » et « Tableau⏎12⏎34⏎56 » restent intacts, deux numéros sur deux lignes restent deux
numéros. La règle générale du § 5.2 (« un span ne traverse jamais un saut de ligne ») demeure pour les
noms, adresses et établissements ; **seuls les identifiants à chiffres sont concernés**, car leur
validation (clé NIR, clé IBAN) ou leur forme étroite limite le risque de fusionner deux lignes sans
rapport. **Restent non détectés** : l'adresse e-mail coupée après le `@`, une date écrite avec le
mois en lettres sur deux lignes (« 12 mars⏎1950 »), un identifiant coupé au milieu d'un groupe.
*P2-152 (11 novembre)* : sur un échantillon de 400 documents du corpus structurel remis en page (retours
à la ligne d'une page, sans autre changement), 5 identifiants sur 316 restaient en clair : coupure après
une lettre de groupe (« 461K⏎4056 », « 2A ⏎073 ») ou bordée d'espaces insécables (« 7460⏎\u00A08432 »).
La coupure est maintenant admise après **une** majuscule précédée d'un chiffre et avec les mêmes blancs
que `DigitCompaction` ; ce qui suit doit toujours être un chiffre. Tests d'abord (4 rouges sur 6) ;
4 contre-exemples intacts (« Chambre 12B⏎34 lits »…) ; échantillon : 5 → 0 ; tableau de bord et
fichiers de prédiction inchangés octet pour octet ; coût mesuré sur 4 entrées de 400 000 caractères : 1,5 à 2,4 s.
*P2-153 puis P2-158 (12 novembre)* : sur le corpus structurel (1 000 documents, 778 identifiants) remis en
page à 60 colonnes, **`Ecluse.redact`** (le chemin que reçoit le LLM) détectait 777 identifiants sur 778 : un
IBAN coupé juste avant un groupe qui commence par une lettre (« …0270⏎D932… ») restait en clair. La coupure est
maintenant aussi admise devant **une** majuscule suivie d'un chiffre : 778 / 778 à 60 et à 90 colonnes. Contre-
exemples intacts, testés : « Salle 4⏎A2 fermée », « Vol 12⏎B7 porte », « le 3⏎C4 du plan », « Étage 2⏎A1 ». Le
**moteur seul** (`EcluseEngine`, `ecluse_core`) n'a pas cette neutralisation : à 60 colonnes il ne détecte que 87,7 %
des identifiants (NIR 91,8 %, RPPS 90,4 %, IBAN 72,9 %), à 90 colonnes 96,5 % ; une application qui l'appellerait
directement manquerait les identifiants coupés (voir P2-162).

**Limite du moteur seul et des détecteurs appelés seuls (décision du 13 novembre, option B de P2-162 ; P2-171).**
Un détecteur d'`ecluse_core` appelé directement (`NirDetector().detect(texte)`, l'exemple de son README) ou le
moteur seul (`EcluseEngine`) **ne lit pas un identifiant coupé par une fin de ligne** : aucun des deux ne franchit
un saut de ligne. Mesuré sur le corpus structurel synthétique remis en page (778 identifiants, `bench/ETAT.md`,
section « Mise en page ») : **682 / 778** détectés à 60 colonnes (96 manqués : 22 NIR, 16 RPPS, 58 IBAN) et
**751 / 778** à 90 colonnes (27 IBAN manqués), par l'appel direct comme par le moteur seul. Depuis le 22 novembre
(48 IBAN à clé fausse annotés, 826 identifiants) : moteur seul 730 / 826 et 799 / 826 (mêmes coupures manquées),
détecteur appelé seul 682 / 826 et 751 / 826 (il écarte en plus la clé fausse, que le moteur et `Ecluse.redact`
masquent). Le morceau qui reste
sur une ligne peut en plus être pris pour un autre identifiant (9 fins d'IBAN lues comme un RPPS). Par
**`Ecluse.redact`**, le seul chemin du produit et ce que reçoit le LLM : **778 / 778** aux deux largeurs (826 / 826 depuis le 22 novembre). Un texte
qui vient d'un PDF, d'un courriel ou d'un formulaire passe donc par `Ecluse.redact`, pas par un détecteur seul.
Ces chiffres valent pour un corpus synthétique recoupé mécaniquement ; ils ne disent pas la fréquence d'une
coupure dans des documents réels. Descendre la neutralisation dans le cœur (option A1) n'est pas décidé : les deux
mesures qui manquaient sont dans `agent/specs/P2-171.md`.

**Date de naissance séparée de son étiquette (P2-39).** Sonde de formats de formulaire : « Date de
naissance :⏎12/03/1950 » (étiquette sur sa ligne, valeur sur la suivante), « Date de naissance |
12/03/1950 » (tableau) et « Date de naissance;12/03/1950 » (CSV) n'étaient pas détectées : seules des
espaces étaient admises entre l'étiquette et la date. Sont maintenant admis des blancs, un `|` ou un
`;`, ou **un seul** saut de ligne. Tests d'abord (10 rouges) ; banc inchangé octet pour octet ; coût
linéaire (16 000 répétitions < 1 s). Restent intacts, testés : une ligne vide entre les deux, une ligne
étrangère entre les deux, une virgule, « La naissance du projet⏎12/03/1950 », une date sans étiquette.
**Non couverts** : la date d'une colonne dont l'en-tête est sur une autre ligne (CSV à en-tête :
« Date de naissance;Tél⏎Quenelle;Zorglub;12/03/1950 »), et une étiquette nue sans « : » ni « date de »
(« Naissance⏎12/03/1950 »). La sonde a aussi confirmé qu'un nom **absent du gazetteer**, sans civilité,
dans un tableau, un CSV ou un JSON (« Quenelle ; Zorglub ») n'est pas détecté : limite connue des
noms (§ 5.4), pas traitée ici.

**Prénom derrière une étiquette de champ, fiche « Prénom » avant « Nom » (P2-40).** Contrôle de P2-36 :
dans « Nom : Quenelle⏎Prénom : Zorglub », le patronyme était masqué mais un prénom **hors gazetteer**
(« Zorglub ») restait en clair, et « Prénom : Zorglub⏎Nom : Quenelle » (prénom avant nom) laissait le
patronyme, la fiche n'étant cherchée que *après* « Nom ». Sont maintenant masqués les un à trois mots
capitalisés derrière « Prénom », « Prénoms », « Prénom usuel », « Prénom de naissance », « Prénom
d'usage », « Prénom à l'état civil » (jamais l'étiquette suivante : « Prénom : Zorglub Nom : Quenelle »
sur une ligne donne deux noms distincts), et « Nom : » seul est retenu si « Prénom » figure **avant** (ligne
courante ou précédente) comme après (ligne courante ou suivante), dans une fenêtre de 300 caractères.
Tests d'abord (8 rouges) ; banc inchangé octet pour octet (aucun corpus ne contient ces étiquettes :
règle couverte par les tests seulement) ; 563 tests. Intacts, testés : « Prénom du chat : Zorglub »,
« Prénom : inconnu » (minuscules), « Prénom : » vide, « Nom : Aspirine » sans « Prénom » proche.
**Coût** : la recherche de la fenêtre est bornée (un premier calcul remontait toute la ligne, quadratique
sur une longue ligne de « Nom » répétés). Les 32 000 mentions successives d'un même type (« Mme Anne
Quenelle », « Prénom : Zorglub ») coûtent plusieurs secondes, croissance **déjà présente** pour les
règles de civilité existantes et non propre à cette règle.

**Étiquettes « Nom du patient », « Nom de l'assuré »… (P2-41).** Sonde d'étiquettes courantes
(26 octobre 2026) : « Nom du patient : Quenelle » restait en clair. Comme « Nom de naissance » (P2-36),
ces étiquettes désignent sans ambiguïté une personne : sont ajoutées « Nom du patient / bénéficiaire /
demandeur / salarié / résident », « Nom de la patiente », « Nom de l'assuré(e) / de l'employé(e) »
(minuscules ou tout en majuscules), sans exiger « Prénom » à proximité. Tests d'abord (10 rouges) ;
banc inchangé octet pour octet (aucun corpus ne contient ces étiquettes) ; intacts, testés : « Nom du
médicament / du fichier / du projet », valeur en minuscules, valeur vide. **Non traité, par choix** :
les étiquettes génériques (« Contact : », « Destinataire : », « Personne à prévenir : », « Représentant
légal : », « Patient : ») suivies d'un nom **hors gazetteer sans civilité** (« Hector Quenelle ») ne sont
pas détectées. C'est la limite connue des noms (§ 5.4) ; l'étendre à ces étiquettes est une décision de
périmètre (ces mots précèdent aussi des noms de service ou d'organisme) laissée au mainteneur.

**Clé du NIR nommée à part (P2-42).** Sonde de variantes de NIR (métropole, Corse 2A/2B, DOM, naissance
à l'étranger) : toutes les écritures à clé collée ou séparée par une espace étaient détectées, mais
« 2550814168025 clé 38 » (le mot « clé » entre le numéro et sa clé) ne l'était pas et laissait les 13
chiffres en clair dans les quatre familles. Le mot (« clé », « cle », « clef », avec `(` et `:`
facultatifs) est neutralisé **dans la vue de détection seulement** quand il suit un chiffre et précède
deux chiffres : le détecteur de NIR de `ecluse_core` reste inchangé et valide toujours la clé, donc
une clé fausse (« clé 39 ») ou un nombre quelconque suivi de « clé 99 » n'est pas masqué (4
contre-exemples testés). Tests d'abord (10 rouges) ; banc inchangé octet pour octet ; coût linéaire
(32 000 occurrences : < 1 s). Effet de bord assumé : « 01 99 00 12 clé 34 » peut être lu comme un
téléphone (sur-masquage possible, jamais de fuite). **Non couvert** : la clé sur une autre ligne ou dans
une autre colonne que le numéro.

**Variantes du contexte et de la date de naissance (P2-43).** Sonde de 23 écritures : 12 manquées.
Sont maintenant détectées : le département entre parenthèses après le lieu (« né(e) à Lyon (69) le … »),
les abréviations « Date de naiss. », « Date naiss. » et « D.D.N. », un jour de semaine devant la date
(« né le mardi 12 mars 1950 »), l'année à deux chiffres avec le mois en lettres (« née le 12 mars 50 »),
et, derrière un contexte anglais (« DOB », « Date of birth », « Birth date », « born on »), les mois
anglais. Tests d'abord (18 rouges) ; banc inchangé octet pour octet ; 617 tests ; coût linéaire.
Le contexte de naissance reste obligatoire : « Rendez-vous le mardi 12 mars 1950 », « le 12 mars 50 » et
« on 12 March 1950 the board met » ne sont pas des dates de naissance (7 contre-exemples testés).
Depuis P2-1575, « 12-mars-1950 » et « 12-sept.-1950 » sont lus derrière un libellé de naissance ou dans
une colonne de naissance ; sans libellé, ils restent en clair. Les séparateurs mêlés (« 12/mars/1950 »,
« 12-mars 1950 ») ne sont pas couverts par cette règle.
Depuis P2-1756, derrière un libellé de naissance ou dans une colonne de naissance, sont lus le mois en chiffres romains
(« 12.III.1950 », « 3 XII 1929 ») et le jour en toutes lettres (« douze mars 1950 », « douze mars mille neuf cent
cinquante ») : 0 date en clair sur 100 par étiquette, graines 1742 et 7, `Ecluse.redact` seul. **Restent non détectées** :
ces mêmes écritures sans libellé (entre parenthèses ou entre virgules) ; un mois et une année
seuls sans étiquette, ou une année seule.
Depuis P2-1793, l'année en lettres est lue aussi avec « septante », « octante », « huitante », « nonante » et « soixante
et douze », coupée par une fin de ligne, et un jour en lettres accepte un mois abrégé (« douze sept. 1950 »).
**Masqué à tort** : « Poids de naissance : 3 V 2000 g » ; un mot-nombre en minuscules ou tout en capitales qui ouvre la ligne suivante (« deux chutes ») ; un nombre à deux chiffres juste après « Né le deux mars. » (« 20 mg »). Un mot-nombre à
majuscule en début de ligne (« Deux chutes ») n'est pas pris pour la fin de l'année. **Restent en clair** : « mil neuf cent »,
« dix-neuf cent cinquante », « de l'an deux mille », une année à deux chiffres dite (« douze mars cinquante ») et
« douze-mars-1950 ».

#### 5.2.7 Téléphones, noms de naissance, titres et particules

**Téléphone : écritures à séparateurs rares (P2-1837).** « 06 - 39 - 98 - 12 - 34 », « 06, 39, … », « 06..39.. » et
les groupes 3-3-2-2 et 2-2-3-3 sont masqués **derrière un indice de téléphone seulement** (« Tél », « joindre »,
« contact », « numéro »…, 60 caractères avant). Mesure `agent/specs/P2-1817.md`, graine 42, `Ecluse.redact` : 0 en
clair sur 200 par forme, témoins de la mesure au même compte. **Restent en clair** : les mêmes formes sans indice, les
séparateurs mêlés. Une liste de cinq paires à virgules derrière un indice est masquée à tort (et se restaure).

**Téléphone : préfixe entre parenthèses, outre-mer, numéros étrangers (P2-44).** Sonde de 22 numéros :
« (+33) 6 12 34 56 78 » laissait « (+33) » et classait le reste en FINESS (masqué, mais sous un mauvais
type), et les numéros d'outre-mer écrits avec leur indicatif (« +262 692 12 34 56 » à La Réunion et à
Mayotte, « +590 » Guadeloupe, « +594 » Guyane, « +596 » Martinique) n'étaient pas détectés alors que leur
forme nationale (« 0692 12 34 56 ») l'est. Sont maintenant détectés « (+33) » (avec ou sans « (0) ») et ces
quatre indicatifs (10 tests, 4 contre-exemples intacts : trop peu de chiffres ou un chiffre de trop) ;
banc inchangé octet pour octet ; 631 tests ; coût linéaire (32 000 répétitions : 1,3 s au plus).
**Limite jusqu'ici non écrite, désormais documentée : les numéros étrangers ne sont pas détectés**
(« +32 2 123 45 67 », « +41 21 123 45 67 », « +44 20 7946 0958 », « +1 (555) 123-4567 », « +352 621 123 456 »),
le détecteur étant celui des numéros français. Autres collectivités d'outre-mer (« +687 », « +689 »,
numéros à 6 chiffres) et numéros courts (« 3949 », « 15 ») non détectés non plus.

**Nom de naissance ou d'épouse (P2-45).** Sonde de 24 civilités et titres : « Mme Quenelle née Dupont »
masquait le nom d'usage mais laissait le **nom de naissance** en clair ; « épouse Dupont », « ép. »,
« veuve », « divorcée » et « nom de jeune fille » de même. Seul un nom figurant aussi au gazetteer des
prénoms (« épouse Martin ») était masqué, par hasard. Sont maintenant masqués les un ou deux mots à
majuscule initiale qui suivent « née », « épouse », « ép. », « veuve », « divorcée » ou « nom de jeune fille
(:) » (le marqueur peut ouvrir une phrase). Tests d'abord (17 rouges) ; banc inchangé octet pour octet
(aucun corpus ne contient ces marqueurs) ; 657 tests. Intacts, testés : « née le 12/03/1950 », « née à Lyon »,
« née en France », « Elle est née Lundi / Janvier » (mois et jours exclus), « épouse de l'intéressé », « sa
veuve est présente ». **Sur-masquage assumé** : « La veuve Clicquot est une marque » masque « Clicquot ».
**Coût** : 32 000 « née Dupont » successifs : ~5 s, même ordre de grandeur que les civilités existantes.
**Titres et fonctions encore non reconnus** (relevés par la même sonde) : « Père », les grades
(« Capitaine »), et les fonctions suivies d'un nom (« Infirmière Zorglub Quenelle », « IDE », « Pharmacien »)
sans civilité ni prénom connu : même limite que § 5.4. Les titres « Professeure », « Docteure », « Dre »,
« Ms », « Mgr » et « Abbé » sont traités en P2-46.

**Titres supplémentaires (P2-46).** « Professeure », « Docteure », « Dre » (avec ou sans point), « Ms »,
« Mgr » et « Abbé » / « abbé » déclenchent maintenant la règle de civilité : le nom qui suit est masqué
même sans prénom connu. Les titres professionnels (Professeure, Docteure, Dre) sont masqués avec le nom,
comme « Dr » et « Professeur » ; « Ms », « Mgr » et « Abbé » restent visibles comme « M. » ou « Mme ». Tests
d'abord (10 rouges) ; banc inchangé octet pour octet ; 672 tests ; coût du même ordre que les civilités
existantes. Intacts, testés : « Les msg arrivent », « Un abbé est venu », « Le mgr de la boîte », « La
professeure est venue » (le titre est suivi d'un mot en minuscule : aucun nom). **Sur-masquage possible** :
un mot capitalisé après « Ms » ou « Abbé » qui n'est pas un nom (« Abbé Pierre » est bien une personne).

**Particules de noms d'origine étrangère (P2-47).** Sonde de 27 noms à particules : « M. Pedro dos Santos »,
« M. Luis da Silva », « M. Ahmed ben Ali » et « Mme Fatima bint Ali » étaient masqués à moitié
(« M. [NOM_1] dos Santos », « M. [NOM_1] ben [NOM_2] ») : la particule et le nom, ou le nom seul, restaient en
clair. Sont ajoutées aux particules reconnues : « da », « das », « do », « dos », « di », « del », « della » (portugais,
italien, espagnol), « ben », « bin », « bint », « ibn » (arabe), « ter », « ten » (néerlandais), « zu » (allemand) et
« af » (suédois), en minuscules ou capitalisées, devant un mot à majuscule initiale. Tests d'abord (15 rouges) ;
banc inchangé octet pour octet ; 691 tests. Intacts, testés : « Le dossier dos Santos est clos », « Une salade da
Vinci », « le ben oui du jour » (aucune civilité ni prénom connu). **Sur-masquage possible** : un mot courant
de la liste suivi d'un mot capitalisé après une civilité et un nom (« Mme Dupont do Something »). **Coût** : un
texte de 4 000 « Mme Dupont ben Ali ter ten » prend ~5 s ; le coût quadratique sur des mentions identiques est
**antérieur** à P2-47 (10,9 s sur la base avant la modification) et reste à traiter.

**Coût de la détection de noms sur un texte à milliers de mentions (P2-48).** Mesure : 4 000 mentions
(« Mme Dupont ben Ali ter ten » répétées) prenaient **11 s** et 32 000 plus de 100 s. Cause trouvée en
chronométrant les passes (le détecteur de noms seul : 6 s, les autres : moins de 20 ms) : à chaque prénom
candidat, le mot capitalisé qui le précède était cherché dans une **copie de tout le texte précédent**, donc
un coût proportionnel à la position. La recherche est bornée à une fenêtre de 400 caractères, et les plages
déjà réservées sont tenues dans un masque par caractère plutôt qu'une liste parcourue à chaque mot. Mesure
après : 4 000 mentions en 0,5 s (22 fois plus vite), 32 000 en 13 s. Un test de non-régression est ajouté.
Équivalence vérifiée : 1 500 textes aléatoires (graine 42) donnent exactement les mêmes sorties avant et
après, le banc est inchangé octet pour octet et tous les tests passent. **Limites** : un mot de plus de 400
caractères n'est plus reconnu en entier derrière un prénom ; un coût superlinéaire résiduel subsiste au-delà
de ~10 000 mentions identiques d'un même texte (hors du détecteur de noms : la résolution des jetons), à
traiter si un cas réel l'exige.

#### 5.2.8 Types de voie, balisage, courriels, signatures, rôles

**Types de voie et abréviations (P2-49).** Sonde de 26 adresses : « 25 R. de la Paix, 75002 Paris »,
« 3 pl. de la Bastille, 75004 Paris » et « 14 sentier des Roses, 44000 Nantes » ne masquaient que « code postal
+ commune » et laissaient le **numéro et le nom de rue en clair** (les types « r », « pl », « sentier » n'étaient
pas reconnus). Sont ajoutés : « sentier », « ruelle », « traverse », « venelle », « parvis », « promenade »,
« montée », « clos » et les abréviations « r », « pl », « ch », « imp », « all », « sq », « crs » (point facultatif).
Tests d'abord (17 rouges) ; banc inchangé octet pour octet ; 715 tests ; coût linéaire. Le code postal + commune
reste obligatoire en fin de motif : « Le 25 R de la table », « Chapitre 3 pl. de la liste », « Il a fait 6 clos de la
saison », « Page 6 ch. 3 » restent intacts (5 contre-exemples testés). **Restent non couverts** : « Rond-point »,
« Cour », « Mail », « Domaine », « Résidence » (complément d'adresse), « Cedex 03 » (le suffixe restait en clair ; **traité par P2-164**, voir § adresses ci-dessous),
une adresse sans code postal (« 12 rue des Lilas »), « Paris 11e ». Les abréviations d'une
lettre (« R ») ne sont reconnues que suivies d'un nom puis d'un code postal et d'une commune.

**Recherche de la fiche « Prénom » bornée (P2-50).** Sonde de robustesse sur 16 textes pathologiques d'environ
1 Mo : un seul sortait nettement du lot, **« Nom : » répété 160 000 fois sans saut de ligne : 43,6 s**. Cause trouvée
en chronométrant le détecteur seul (0 entité détectée, coût quadratique) : le contrôle de P2-36 cherchait la fin de
ligne avec `indexOf('\n', …)` dans **tout le reste du texte** à chaque occurrence. La recherche se fait maintenant
dans une fenêtre de 300 caractères extraite d'abord. Mesure après : 1,8 s (24 fois plus vite). Équivalence vérifiée :
2 000 textes aléatoires (graine 99, étiquettes Nom/Prénom, sauts de ligne, ponctuation) donnent exactement les mêmes
sorties avant et après ; banc inchangé octet pour octet ; 718 tests. Tests de non-régression ajoutés (160 000 « Nom : »
et 64 000 « Nom : Aspirine », moins de 15 s : 43 s et plus avant la correction ; une première borne de 4 s,
posée sur 60 000 répétitions, était trop serrée pour l'exécuteur d'intégration continue — 4,09 s — et a été
remplacée). **Reste mesuré, non traité** : le coût superlinéaire de la résolution
des jetons au-delà de ~50 000 mentions de noms dans un même texte (« née Dupont » ×90 000 : 18 s pour 990 Ko ;
« Prénom : » ×110 000 : 9 s), hors de la détection ; irréaliste pour un document ordinaire, noté pour mémoire.

**Étiquettes décorées en Markdown ou en HTML (P2-51).** Sonde de 16 présentations : « **Date de naissance :**
12/03/1950 », « **Né le** 12/03/1950 », « **Nom :** Quenelle », « *Nom* : Quenelle », « `Nom` : … » et
« <b>Nom :</b> … » laissaient la date, le nom et le prénom **en clair**, les marques de gras, d'italique ou de
code séparant l'étiquette de sa valeur (les formats `.md` sont pris en charge à l'ingestion). Les marques sont
neutralisées **dans la vue de détection seulement** : le texte n'est jamais réécrit et le masquage laisse les
marques en place (« **Nom :** [NOM_1] »). Une suite de `*`, `_` ou `` ` `` d'ouverture n'est retirée que devant un
mot et hors d'un mot, une suite de fermeture que derrière un mot ou une ponctuation et hors d'un mot, de sorte que
`jean_dupont`, `[NOM_1]`, `3 * 4`, `__init__` et « une **phrase** en gras » restent intacts (5 contre-exemples
testés), ainsi que les balises `<b>`, `<i>`, `<u>`, `<em>`, `<strong>`. Tests d'abord (17 rouges) ; banc inchangé
octet pour octet ; 747 tests. **Incident de conception, corrigé avant fusion** : la première expression
utilisait des alternatives qui se recouvrent (`\*\*|\*` répétées) et avait un retour arrière exponentiel : 50 000
étoiles prenaient 51 s (0,1 s sans la règle). Une batterie de stress sur 10 textes d'1 Mo l'a révélé ; remplacée
par une classe de caractères (1 Mo d'étoiles : 1,6 s), avec 6 tests de non-régression. Contrôle d'intégrité : sur
3 000 textes aléatoires riches en marques, la restauration redonne exactement l'original dans tous les cas où
aucun nom n'est masqué, avant comme après la modification ; les écarts restants (141 sur la base, 159 avec la
règle) concernent exclusivement des textes contenant un nom, dont les mentions partielles sont restaurées sous
leur première écriture (fusion d'alias, voulue). **Non couvert** : un titre Markdown (« ## **Nom**… »), une
étiquette entre crochets ou en tableau HTML, un lien (« [Nom](url) »).

**Date de naissance derrière une clé de données (P2-52).** Sonde d'exports structurés : `{"date_naissance":
"12/03/1950"}`, `dateNaissance = …`, `<dateNaissance>…</dateNaissance>`, `birth_date`, `dob`, `ddn` laissaient la
date **en clair**, alors que `telephone`, `nir`, `iban` et `adresse` sont masqués par leur structure même.
Le contexte de naissance accepte maintenant les clés `date_naissance`, `date-naissance`, `dateNaissance`,
`date_de_naissance`, `birth_date`, `birthDate`, `date_of_birth`, `dob`, `ddn` et `naissance` (suivie de `:`, `=`
ou `>`), avec des guillemets, des `=`, des `:` ou des `>` entre la clé et la valeur (JSON, YAML, XML, paramètres
d'URL). Tests d'abord (18 rouges) ; banc inchangé octet pour octet ; 774 tests ; coût linéaire et identique à la
base (≈ 4 µs par caractère pour une suite de « date_ »). Le contexte reste obligatoire et testé : `date_creation`,
`date_naissance_projet`, `naissance_projet`, `dobby`, `update`, `date`, `ddns`, « la naissance du projet: … » et
`"date_naissance": "inconnue"` ne sont pas des dates de naissance (9 contre-exemples). **Non traité (nom et
prénom en clé de données)** : `{"nom": "Quenelle", "prenom": "Zorglub"}`, `nom: …`, `<nom>…</nom>`,
`nom=…&prenom=…` ne sont pas détectés — un nom n'a pas de structure vérifiable et la clé « nom » est ambiguë
(`"nom": "Aspirine"`) ; la règle P2-36 (« Nom : » + « Prénom » proche) ne couvre que la prose. Les en-têtes d'un
CSV (« Nom;Prénom;Date de naissance⏎Quenelle;Zorglub;12/03/1950 ») ne sont pas non plus associés à leurs colonnes.


**« nom: X » et « nom => X » (P2-1200).** En YAML (clé « nom » en tête de ligne, deux-points collé) et dans un tableau associatif
(« 'nom' => 'X' »), la valeur est lue, sauf devant un nom de chose d'une liste fermée. **Restent en clair** : une ligne « nom: Quorvaux » seule, sans retrait, tiret, guillemets ni autre clé ; « nom: X » au milieu d'une
ligne ou dans une écriture en ligne (« {nom: X} ») ; un patronyme qui est aussi un nom de logiciel ou de chose de ces
listes. La même ligne en minuscules, « nom: quorvaux », est au contraire masquée (`nom: [NOM_1]`, rejoué le 26 décembre
2026). À l'inverse, une
chose à majuscule absente des listes (« nom: Kubernetes ») est masquée.

**Paire champ et valeur (P2-1201).** La valeur est lue dans `<input name="nom" value="X">` et dans
`{"champ": "nom", "valeur": "X"}` (ou `field` / `value`), dans les deux ordres, quand le champ est « nom », « patronyme »,
`lastname`, `family_name`, `surname` ou leurs variantes, sauf nom de chose ou de logiciel des listes fermées. **Restent en
clair** : un autre nom de champ (`nom_patient`, `ln`) ou d'attribut (`data-value`) ; la valeur d'un `<select>` ou d'un
`<textarea>` ; un objet qui en contient un autre ; une balise ou un objet de plus de 500 caractères ; une valeur qui contient
`<`, `>` ou un guillemet échappé. Une chose absente des listes, sous un champ « nom », est masquée. À part, et avant cette
lecture : la clé elle-même peut être masquée à tort (`name="service"` donne `name="[NOM_n]"`).

**Nom d'un correspondant dans un en-tête de courriel (P2-53).** Sonde : « From: Zorglub Quenelle <z@exemple.fr> »,
« De : Quenelle, Zorglub <…> », « Le 12 mars, Zorglub Quenelle <…> a écrit : » ne masquaient que l'adresse quand
le prénom n'est pas au gazetteer (11 cas rouges). Deux structures sont maintenant reconnues : une étiquette
d'en-tête en début de ligne (`De`, `From`, `À`, `To`, `Cc`, `Cci`, `Bcc`, `Expéditeur`, `Destinataire`, `Reply-To`,
citée ou non par `>`) suivie d'un nom de 1 à 3 mots puis de `<` (« Nom, Prénom » et guillemets tolérés) ; ou un nom
devant `<adresse>` suivi de « a écrit », « wrote », « ha scritto » ou « schrieb ». Banc inchangé octet pour octet ;
coût identique à la base sur 7 entrées pathologiques de 0,5 à 1 Mo. Contre-exemples intacts (5) : « Service
Qualité <…> » (mot-clé d'établissement), « De : <…> », « Voir la note <…> » (pas d'étiquette), minuscules.
**« Nom, Prénom <adresse> a écrit » (P2-1310)** est lu quand le nom ouvre la ligne (citée ou non) ou suit une
virgule. **Non traité** : « Le 3 mars Zavrillec, Ouandrine » sans virgule après la date, ligne « a écrit » coupée en
deux, adresse absente, et un patronyme qui est aussi un jour, un mois ou un mot courant.

**Étiquettes d'en-tête et de signature (P2-1311).** « Cc : », « Cci : », « Bcc : » sous un prénom ne sont plus lus
comme un patronyme ; « Tél. », « Téléphone » et « Fax » suivis d'un numéro ne sont plus pris avec l'établissement de
la ligne d'avant. **Non traité** : « Tel. », « Port. » et « Mail. » restent masqués avec lui (noms de l'Insee).
**Traité depuis** : « Cordialement,⏎Zorglub Quenelle » sort `Cordialement,⏎[NOM_1]`, et les deux destinataires
de « À : Zorglub Quenelle <a@…>, Yaroslav Quorvaux <b@…> » sont masqués (rejoué le 26 décembre 2026).
**En-tête sans adresse (P2-1309).** « De : ZAVRILLEC Ouandrine » est lu quand la ligne commence par l'étiquette et
qu'un morceau entre « ; » est fait de deux ou trois mots à majuscule, rien d'autre. Un mot de service, de rôle,
d'établissement ou du vocabulaire courant écarte le morceau. **Non traité** : « Nom, Prénom » sans adresse, nom tout
en capitales, nom suivi d'une mention (« , IDE », « (Secrétariat) »), un seul mot, prénom seul repris plus loin.
**Masqué à tort** : deux mots à majuscule qui sont aussi des noms de l'Insee (« À : Lure Héricourt », « De : Franche
Comté ») : 5 sur 60 sur une liste de rubriques écrite pour la mesure.

Un nom de service hors liste des mots-clés devant `<…>` après « De : » est masqué à tort.

**Nom de signature sous une formule de clôture (P2-54).** Sonde : « Cordialement,⏎Zorglub Quenelle⏎Infirmier » laissait
le nom en clair quand le prénom n'est pas au gazetteer (10 cas rouges). Une formule de clôture seule sur sa ligne
(`Cordialement`, `Bien à vous`, `Bonne journée`, `Respectueusement`, `Cdt`, `Best regards`, `Sincerely`… ; 20
formules) suivie, sur la ligne suivante (une ligne vide tolérée), d'un nom seul de 1 à 3 mots en majuscule
initiale, est masquée. Exclus : articles élidés (« L'équipe »), mots-clés d'établissement, débuts de ligne désignant
une structure (« Service », « Direction », « Équipe », « Pôle », « Pour »…) et une ligne de trois mots tout en
majuscules (« POUR LE SERVICE »). Banc inchangé octet pour octet ; 810 tests ; 50 000 signatures : 6,9 s
(coût de résolution des pseudonymes, déjà documenté au-delà de ~50 000 mentions), sans signature : linéaire.
**Non traité** : signature sans formule (nom seul en fin de message), nom suivi d'une fonction sur la même ligne
(« Zorglub Quenelle, infirmier »), formule hors liste ; une structure hors liste sur la ligne suivante (« Cabinet
Médical Dupont » est exclu, « Maison Bleue » ne l'est pas) est masquée à tort.

**Nom derrière une étiquette de rôle sans ambiguïté (P2-55).** Sonde : « Patient : Zorglub Quenelle », « Résident : … »,
« Bénéficiaire : … », « Usager : … », « Personne de confiance : … », « Médecin traitant : … » laissaient le nom en
clair quand le prénom n'est pas au gazetteer (15 cas rouges). Ce point était laissé au mainteneur en P2-41 (« par choix ») ;
il est repris sous une forme **bornée et révocable** : seules les étiquettes qui désignent une personne
(`Patient(e)`, `Résident(e)`, `Bénéficiaire`, `Usager(ère)`, `Personne accompagnée / de confiance / à prévenir`,
`Médecin traitant`, en minuscules, capitale ou majuscules) sont retenues, et la valeur doit compter **2 à 3 mots** en
majuscule initiale (une valeur d'un seul mot, « Patient : Oui », est trop souvent un état). Exclus : mots-clés
d'établissement (ces valeurs restent des `ETABLISSEMENT`, jamais des `NOM`), `Cabinet`, `Association`, `Service`,
`Pôle`, `Direction`, `Équipe`…, `Non`, `Oui`, `Aucun`, `Sans`, `Inconnu`, `Voir`, articles élidés. Les étiquettes
qui précèdent aussi des organismes (« Contact », « Tuteur », « Représentant légal », « Destinataire ») restent
**hors périmètre**. Banc inchangé octet pour octet ; 838 tests ; un seul mot après l'étiquette (« Patient :
Quenelle ») n'est toujours pas détecté ; 100 000 étiquettes consécutives : 28 s (coût de résolution des pseudonymes
déjà documenté au-delà de ~50 000 mentions ; 2 s sans cette règle). Pour revenir en arrière : retirer
`_etiquetteRole` de la boucle de `detect`.

**Ce que le dossier retient d'une donnée ou d'une adresse (P2-1253, 26 décembre 2026).** Un nom masqué dans un JSON,
un XML, un `INSERT` SQL, un message HL7, une ressource FHIR ou une adresse `prénom.nom@` est repris dans les pièces
suivantes, tel quel et avec sa capitale (`Ecluse.redact` avec `Dossier` : 0 nom sur 100 en clair par voie structurée,
contre 100). **Restent en clair** : une donnée sans rien qui montre une personne (ni prénom, ni segment `PID`, ni
vCard, ni `resourceType` de personne : sans cela un produit suivrait le dossier) ; les clés `name`, `titulaire`,
`destinataire` ; une adresse dont la seconde moitié est aussi un prénom ; un nom accentué dont l'adresse a perdu
l'accent (15 noms inventés sur 100 sur la voie de l'adresse) ; la reprise en minuscules.

**Un seul nom derrière « Patient : » ou « Résident : » (P2-1252, 26 décembre 2026).** « Patient : Quorvaux » partait
en clair : 100 noms inventés sur 100 et 92 sur 100 tirés des fréquences de l'Insee (`Ecluse.redact`). La règle de
P2-55 exigeait deux mots, « Patient : Oui » étant un état. Un mot seul à capitale (particule admise) est maintenant
masqué s'il remplit le champ et n'est ni du vocabulaire courant, ni un état, ni une chose, ni un verbe, ni un mot
d'une liste fermée de réponses et de sigles de soin : 0 nom inventé sur 100 et 1 sur 100 de l'Insee restent en clair.
Le dossier le reprend tel quel, avec sa capitale. **Coût, plus haut que visé** : sur 105 valeurs ordinaires écrites
après le prototype et sans servir à régler la liste, 31 sont masquées (30 %), surtout des termes médicaux
(« Tachycardie », « Arthrose ») et des adjectifs (« Sévère », « Discret »). Sur les 397 valeurs de tous les jeux :
47 (12 %). Le masque est restauré dans la réponse, mais le LLM ne lit pas le mot. **Restent en clair** : un nom en
minuscules derrière une étiquette à capitale, un patronyme homonyme d'un mot courant (« Rabat »), un nom suivi d'une
suite de phrase (hors virgule, parenthèse, tiret, chiffre ou « né »), la reprise en minuscules.

#### 5.2.9 Adresses sans code postal, identifiants étiquetés, IBAN, téléphones étrangers

**Adresse sans code postal (P2-56).** Sonde de 18 formulations d'adresse : « 12 rue des Lilas », « 27 boulevard
Haussmann », « Adresse : 12 cours Victor Hugo », « 8, Av. Jean Jaurès à Lyon » restaient **en clair** (ou, pour les
deux dernières, le nom de la voie était pris pour un nom de personne et « 12 cours » fuyait), la détection exigeant un
code postal. Une adresse = numéro (suffixe `bis`/`ter`/lettre A-F toléré) + type de voie + nom de voie de 1 à 5
mots en majuscule initiale (ou nombre : « rue du 8 Mai 1945 ») est maintenant masquée, confiance 0.55. Types de voie :
ceux de la forme avec code postal, **sauf** les abréviations ambiguës (`r`, `pl`, `ch`, `all`, `sq`, `crs`, `imp`).
Tests d'abord (11 rouges) ; 9 contre-exemples intacts (« 3 places libres », « 2 cours à suivre », « 3 chemin de fer »,
« 12 place disponible », « Annexe 12 B », « Chapitre 3 Cours de biologie »…). Un test existant a changé d'attendu :
`adresse_multiligne` cas 4 (voie, ligne vide, code postal) donne maintenant **deux** adresses séparées (la voie, la
commune) au lieu d'une ; l'intention (aucun span ne traverse la ligne vide) est conservée. Banc inchangé octet pour
octet ; 861 tests ; coût : ×1,2 à ×1,5 sur des entrées pathologiques (le motif existant avec code postal est déjà
superlinéaire sur « 12 rue » répété : 8 s pour 1 Mo, avant comme après). **Non traité** : nom de voie en minuscules
(« 12 rue des lilas »), ville seule (« Paris 11e »), numéro en toutes lettres, lieu-dit sans numéro, type de voie
tronqué ; un nom d'œuvre ou de produit « 12 Place Value » sera masqué à tort.

**Identifiants étiquetés (P2-57).** Sonde de 20 identifiants (27 octobre 2026) : 17 restaient **en clair** — IPP,
numéro de dossier, de patient, d'adhérent, d'allocataire, de contrat, passeport, CNI, permis de conduire, plaque
d'immatriculation, adresse IP, dossier MDPH. Ils n'ont aucune clé de contrôle ni type d'entité. **Nouveau type
`identifiant`** (jeton `[IDENTIFIANT_n]`), qui ajoute une valeur à `EntityType` dans `ecluse_core` (changement
d'API publique : `ecluse_audit` liste les types connus depuis l'énumération, donc sans autre modification). Le
détecteur `IdentifiantDetector` (`ecluse_redact`, niveau « motif », confiance 0.7) exige une **étiquette** (`IPP`, `IEP`,
« N° de dossier / patient / adhérent / allocataire / contrat / police / client », « Dossier MDPH n° », `Passeport`,
`CNI`, « Carte (nationale) d'identité », « Permis de conduire », `Immatriculation`, `Plaque`, `IP`, « adresse IP ») **et**
une valeur qui ressemble à un identifiant (au moins 5 chiffres, ou 3 chiffres + une lettre sur 6 caractères au
moins) : « Dossier n° 12 », « Passeport 2024 », « IPP : à renseigner » restent intacts. Seule la plaque au format SIV
(`AB-123-CD`, sans les lettres I, O, U) est masquée sans étiquette ; une adresse IPv4 exige l'étiquette `IP` et des
octets ≤ 255. Tests d'abord (22 rouges) ; 14 contre-exemples intacts ; banc inchangé octet pour octet ; 898 tests
(`ecluse_redact`), tous les paquets verts. **Non traité** : ancienne plaque (`1234 AB 56`, traitée depuis par P2-1117, voir plus bas), IPv6, identifiants sans
étiquette (une suite de chiffres isolée), SIREN/SIRET (entreprise, hors personne), numéro d'étiquette en minuscules
sans « n° ». **À arbitrer par le mainteneur** : le choix d'un type dédié (plutôt que des types par catégorie) et le
libellé du jeton ; retour arrière : retirer `IdentifiantDetector` de `Ecluse.defaultDetectors`.

**« Numéro de dossier » en tableau, en clé de données et groupé (P2-1210).** « Numéro / n° » suivi de dossier, patient,
adhérent ou matricule est lu comme les numéros d'une personne soignée (P2-1174) : en ligne, derrière « : », en colonne de
tableau, en clé JSON, la valeur groupée (« 123 456 789 ») comprise. **Restent en clair** : moins de 5 chiffres ; un
libellé abrégé (« N° doss. ») ou suivi d'un autre qualificatif. À l'inverse, un numéro de dossier technique (projet,
sinistre matériel) écrit ainsi est masqué.

**Colonnes d'un export de soin (P2-1754).** Sous un en-tête « IPP », « IEP », ou « N° / numéro (de) » suivi d'IPP, IEP,
allocataire, contrat ou salarié, une case qui porte un chiffre est masquée (`;`, tabulation et les autres tableaux à
en-tête). **Restent en clair** : « Contrat » ou « Allocataire » seuls en en-tête ; un en-tête abrégé (« N° alloc. »,
« N° sal. ») ou suivi d'un autre mot. À l'inverse, un « contrat » commercial ou un taux d'IPP (incapacité) écrit sous ces
en-têtes est masqué, comme un médicament quand « IPP » veut dire « inhibiteur de la pompe à protons » (« oméprazole 20 mg »,
P2-1768).

**Autres colonnes d'une personne (P2-1804).** « ID », « identifiant » ou « code » + patient ou résident, « code » +
usager, agent, salarié, client, « N° » + usager, résident, client, NDA, INS, Sécu, mutuelle, CAF, MDPH, « IPP patient »,
« NIP », « NDA », « N° séj. », « Mat. », « INS » et « Badge » sont lus quand la valeur porte trois chiffres de suite.
**Restent en clair** : un numéro plus court ou espacé chiffre à chiffre, et sous « Référence », « Dossier », « Contrat »,
« Séjour », « Id », « Agent » ou « Adhérent » seuls. Depuis P2-1815, les mêmes sont lus avec l'article (« ID du
patient », « N° de la mutuelle ») et « Badge », « Mat. », « INS », « NIP », « NDA » avec « n° » après. Sous « Badge » et
« Mat. », une case qui est en entier une date en 20xx, un horaire ou « lot » + trois chiffres au plus reste lisible : un numéro
écrit sous l'une de ces formes (« 12/03/2026 ») n'est donc pas masqué comme identifiant.

**Valeur groupée par trois (P2-1755).** Derrière « IPP », « IEP », « matricule », « numéro / n° » d'allocataire ou de
salarié, une valeur en deux à quatre groupes de trois chiffres (espace ou insécable) est masquée en entier, et « Numéro
de salarié » est lu sans deux-points. **Restent non lus** : un autre groupement, un libellé abrégé (« Mat. ») ou placé
après la valeur.

**Numéro groupé, écritures ajoutées (P2-1771).** La valeur en groupes de trois est aussi lue derrière « IPP n° », « IPP
- », à la ligne sous l'étiquette, avec deux espaces ou des tabulations entre les groupes. Un montant rond (« 100 000 », « 150 000 000 » : des
groupes « 000 » écrits séparés après le premier, suivis de « euros », « € » ou « UI »), sauf sous « Matricule », et une période de deux années qui se suivent
(« 2026-2027 ») restent lisibles. Tout autre nombre suivi d'une unité est masqué. **Écart connu** : un nombre de trois
chiffres en tête de la ligne suivante part avec le numéro.

**« Institut », « FJT », « Centre hospitalier » + un nom (P2-1788).** Lus quand le type est suivi d'un seul mot à
capitale, hors du vocabulaire courant, des étiquettes et des adjectifs d'institution. **Restent en clair** : un nom de
plusieurs mots, suivi de « : », « = », « n° » ou d'un nombre court (« Institut Zelgof : »), ou précédé d'un article (« FJT Le Clos Joli »), un nom qui est aussi un mot courant, « Pavillon X », et la
reprise du nom seul plus loin. **Masqués à tort** : « Tuteur » et « Mutualiste » derrière ces trois types.

**En-tête de tableau sur deux lignes (P2-1751).** Un intitulé entre guillemets qui passe à la ligne (« "Date de⏎
naissance" ») est **aussi** lu comme une seule ligne d'en-tête, en tête de bloc, sur quatre lignes et 400 caractères au
plus. Cette lecture s'ajoute à la lecture ligne à ligne : elle ne démasque rien. Si elle refuse un tableau alors que la lecture
ligne à ligne en a lu un autre, le refus est abandonné : le tableau à en-tête coupé reste alors non lu, sans motif. **Restent non lus** : un tel en-tête
dont la rangée suivante n'a pas le même nombre de colonnes, sous une ligne qui porte déjà le séparateur, sur plus de
quatre lignes, sans guillemets, ou suivi d'une ligne vide ; un séparateur final sur l'en-tête seul (le numéro reste en
clair) ; un intitulé « Numéro⏎matricule » (le numéro reste en clair). Une case de **données** sur deux lignes reste
refusée avec son motif.

**Numéros d'un salarié (P2-1175).** « Numéro / n° » suivi d'agent, badge, carte professionnelle, carte d'accès, carte de
cantine, bulletin de paie, candidature, stagiaire, intérimaire, travailleur, habilitation, accident du travail, arrêt de
travail ou sanction disciplinaire est lu comme les numéros d'une personne soignée (P2-1174). **Restent en clair** : moins de
5 chiffres ; un libellé hors de cette liste fermée, abrégé ou au pluriel.

**Ancienne plaque (P2-1117, décision 302).** « 1234 AB 56 » (un à quatre chiffres, une à trois lettres en capitales,
département) n'est masquée que derrière « immatriculation », « immatriculé(e) » ou « plaque », collés à la valeur
(« : », « est », « sous le numéro », « n° » admis entre les deux). Restent **en clair** : la même plaque sans libellé,
séparée de lui par d'autres mots, écrite en minuscules, ou avec deux séparateurs différents (« 1234 AB-56 »).

**Carte d'identité et plaque à distance (P2-1136).** La phrase ci-dessus sur les autres mots et les minuscules ne vaut
plus telle quelle. Une plaque (ancienne ou SIV, aussi « 2 610 WP 25 » et « AB 123 CD ») est masquée derrière
« immatriculation » ou « plaque » suivis de quelques mots et de « : » ou « est », ou derrière « immatriculé à Vesoul » ;
les neuf signes d'une carte d'identité aussi. « CNI de Mme Durand RJHM9T4ZX » ne laisse rien
en clair : le numéro part dans le jeton du nom (`CNI de [NOM_1]`), et non sous un jeton de pièce d'identité.
Restent **en clair** : sans « : » ni « est », derrière « CNI de ma mère » ou « CNI du patient »
(rejoué le 26 décembre 2026),
après un point ou une fin de ligne dans l'intervalle ; en minuscules, derrière « plaque » seul, les lettres qui sont une
unité (« mm », « mn », « m »…) et, partout, celles qui sont un mot (« de », « le », « an ») : 5 à 7 sur 200 en
fabrication ; une carte d'identité en minuscules faite de lettres puis d'un chiffre, avec deux voyelles ou plus
(5 sur 200). En contrepartie, derrière ces libellés, une référence de neuf signes à la place d'une carte d'identité,
ou de la forme d'une plaque, est masquée aussi.

**Permis et CNI derrière leur étiquette (P2-1433).** « Permis » seul, « CNI » et « Carte (nationale) d'identité » sont
masqués devant douze chiffres (groupés ou non), « 12AB34567 » et derrière « est le ». Sans « : », « n° » ni « est », il faut
neuf signes au moins ; « a permis 150000 … » (le verbe) reste lisible. Mesuré sur les textes inventés de P2-1425,
chemin `Ecluse.redact` : avec étiquette, 58 sur 202 en clair avant, 0 après. **Restent en clair** : le numéro sans
étiquette (89 sur 99 pour la CNI, 86 sur 99 pour le permis, inchangé) ; l'écriture « 12 AB 34567 » (elle relève de
P2-1408) ; une étiquette séparée du numéro par d'autres mots, hors des cas décrits plus bas. **En contrepartie**, un
nombre de six chiffres ou plus écrit juste après « CNI : » ou « permis : » sans être un numéro de pièce est masqué.

**Numéro séparé de son libellé (P2-1078, décision 290).** « Le numéro de passeport associé à cette demande est le
X12345678 », « numéro de sécurité sociale (123-45-6789) » : la valeur est masquée quand huit mots au plus la séparent
d'un libellé de pièce d'identité, de compte, de routage, de client ou de salarié, et que ces mots finissent par « est »,
« est le », « est la », « : » ou une parenthèse ouvrante (« est le » compte dans les huit mots). La valeur garde la forme
que chaque règle exige déjà. Derrière un libellé de client, de salarié ou de matricule, c'est celle de la lecture
directe : « CL-863940 », « RH.44812 » (P2-1087) ; un mot suivi d'un chiffre placé là l'est aussi (« le matricule est
la page-2 »). Une date, un montant ou un téléphone gardent leur type. « sécurité sociale » seule est lue
de cette façon, avec neuf chiffres au moins. **Restent en clair** : plus de huit mots ; un point, un point-virgule, une
fin de ligne ou une parenthèse fermée dans l'intervalle (« M. », « Dr. » et « Pr. » admis) ; un autre verbe (« porte la
référence 4458123 », « vaut ») ; après « compte bancaire » ou « account » sans « numéro », une phrase qui parle d'un
solde, d'un montant, d'un total, d'une somme ou d'un prix. **Masqué à tort** : un autre nombre de la forme attendue
placé là (« Le numéro de client est perdu, la commande est le 4458123 »).

**Adresses IP sans libellé, IPv6, coordonnées GPS (P2-1012, décision 271 ; resserré par P2-1030, décision 274).** Ceci
remplace, pour l'IP, l'exigence de l'étiquette écrite ci-dessus. Sont masquées (type `reseau`, sans étiquette) : une
IPv4 à quatre octets valides ; une IPv6 complète, ou abrégée (« :: ») avec au moins trois groupes écrits (deux si
« IP » est devant) ; un couple latitude, longitude séparé par « , », « ; », « / », « | » ou des points cardinaux. Le
couple doit porter un point cardinal ou « ° », **ou** suivre de près « GPS », « coordonnées », « latitude »,
« longitude », « position », « lieu », « carte », « domicile », « adresse », « habite », « réside »,
« localisation » ou « geo: » (quatre décimales suffisent alors), **ou** avoir au moins cinq décimales aux deux nombres sans unité derrière. La forme à clés `lat` /
`lon` / `lng` est inchangée.
**Restent en clair** : une IPv4 de quatre nombres d'un seul chiffre (« 8.8.8.8 », prise pour une numérotation) ;
« ::1 » ; une IPv6 sans aucun chiffre ; une IPv6 abrégée à deux groupes sans « IP » devant (« fe80::1 ») ; une IPv4
collée derrière une lettre (« v10.0.0.12 ») ou derrière un mot de version ou de rubrique (« Chrome », « critère »,
« exigence », « item », « pilote », « logiciel » compris, collés au numéro ; les quatre derniers ne libèrent jamais
une adresse en 192.168 ou 172.16 à 172.31) ; **un couple à quatre décimales sans libellé de lieu ni point cardinal**
(« Domaine visité : 47.2378, 6.0241 ») ; des coordonnées à trois décimales ou moins, en degrés-minutes-secondes, ou
séparées par le seul espace ou la seule tabulation sans point cardinal ; une latitude seule.
**Masqué à tort** : un numéro de version à quatre nombres qu'aucun mot n'annonce ; deux mesures à cinq décimales ou
plus sans unité ; deux mesures à quatre décimales précédées de « carte », « lieu » ou « position ». Un devant-mot
(« version », « article »…) laisse aussi en clair une adresse IP écrite juste après, sans « IP » devant.

**Coût d'un mot composé très long (P2-58).** Défaut **introduit par P2-53** (« nom devant `<adresse>` a écrit »),
trouvé en mesurant P2-57 : un mot en majuscule initiale fait de segments reliés par des tirets (« Aa-Aa-Aa-… »,
« AB-123-AB-123-… ») était traité en temps cubique, le motif repartant de chaque segment du mot : 12 000 segments
(36 Ko) prenaient 16 s, 140 Ko plus de 45 s, et le coût croît encore plus vite au-delà. Le motif exige maintenant un
début de mot strict (le tiret et l'apostrophe ne comptent pas comme une frontière). Mesuré : 36 Ko en 16 s → moins
de 5 s (test de coût, trois formes de mots composés) ; 0,9 à 1,05 Mo de mots composés en 1,3 à 5,7 s ; version avant
P2-53 : 5 ms (le défaut venait bien de cette règle). Banc inchangé octet pour octet ; 865 tests. Les autres motifs
de P2-53, P2-54 et P2-55 ont été mesurés sur les mêmes entrées : linéaires. Leçon de méthode : la batterie de coût
de P2-53 ne contenait aucun mot composé ; elle en contient maintenant.

**Téléphones étrangers : voisins et Maghreb (P2-60).** Arbitrage du 27 octobre (question 5). Un correspondant à
l'étranger (`+32 475 12 34 56`, `0032…`, `+41 (0)79 123 45 67`) restait en clair. Sont maintenant masqués les numéros de
Belgique (+32), Suisse (+41), Luxembourg (+352), Allemagne (+49), Espagne (+34), Italie (+39), Royaume-Uni (+44),
Maroc (+212), Algérie (+213) et Tunisie (+216), avec l'indicatif **obligatoire** (`+cc`, `(+cc)` ou `00cc`), le `(0)`
facultatif, tous les séparateurs déjà admis, et un **nombre de chiffres propre au pays** (par exemple 9 pour la
Suisse, 8 pour la Tunisie, 8 à 13 pour l'Allemagne). Tests d'abord (25 rouges) ; 10 contre-exemples intacts (numéro
trop court ou trop long, pays non couvert, `+1 202 555 0143`, indicatif sans `+`). Un test existant a changé
d'attendu : « 0044 20 7946 0958 » était rejeté comme « préfixe 00 non FR » ; il est maintenant détecté, et le
rejet portait sur « 001 202 555 0143 » (États-Unis, lus depuis P2-1005). Banc inchangé octet pour octet ; 937 tests ; coût linéaire sur
7 entrées pathologiques de 0,8 à 0,9 Mo (2,2 à 6,1 s). **Non traité** : les numéros sans
indicatif écrits à la locale du pays, les extensions. **Depuis P2-1005**, tout indicatif attribué est lu derrière
« + » ou « 00 » (7 à 14 chiffres après lui) ; les pays listés ci-dessus gardent leur longueur exacte, sauf écriture à
parenthèses. Restent en clair : un numéro « 00 » collé à un mot de référence sans deux-points (« Dossier 0045
821345678 ») et un numéro « 00 » sans séparateur de moins de onze chiffres. Peut être masqué à tort un nombre signé
ou précédé de « 00 » de cette longueur, sans unité ni monnaie reconnue (« Référence : 0045 821345678 »). Sur des témoins
écrits exprès avec « + » ou « 00 » (sonde de #1575, qui ne disent pas la fréquence dans un texte réel) : 10 références
sur 13 masquées à tort, 5 sigles sur 11, 4 mots d'usage sur 11. Avec l'option « dates et heures », les dates et les
heures passent d'abord : le numéro étranger qui les chevauche est rogné à leur bord. Un numéro
suivi d'un espace et de chiffres (« +32 475 12 34 56 78 ») est masqué sur sa partie valide, le reste restant en clair
(choix prudent : masquer la partie reconnue plutôt que rien). Les longueurs par pays sont des plages usuelles, non
une validation d'un plan de numérotation : un numéro réel hors plage serait manqué.

**Un type par catégorie d'identifiant (P2-59).** Arbitrage du 27 octobre (question 1) : `identifiant` est scindé en
quatre types, avec des jetons distincts — `identifiant` (`[IDENTIFIANT_n]` : dossier, patient, adhérent, allocataire,
contrat, IPP/IEP), `pieceIdentite` (`[PIECE_IDENTITE_n]` : passeport, CNI, permis de conduire), `vehicule`
(`[VEHICULE_n]` : plaque) et `reseau` (`[RESEAU_n]` : adresse IP). Le type `identifiant` est **conservé** pour la
catégorie administrative : il existe depuis P2-57 et `ecluse_audit` refuse les types inconnus de son énumération,
donc un journal déjà écrit avec ce nom reste lisible. Ajout de trois valeurs à `EntityType` (`ecluse_core`) : changement
d'API publique, pas de retrait. Test d'abord (11 rouges), détections identiques à P2-57 (mêmes 22 + 14 cas) ; banc
inchangé octet pour octet ; 902 tests (`ecluse_redact`), tous les paquets verts. Un même numéro n'a qu'un type : un
passeport étiqueté et un n° de dossier identique en chiffres restent deux jetons, de types différents. **Non traité** :
la pondération du risque ou le refus à l'aperçu par catégorie — la scission le permet, aucune règle n'est définie.

**IBAN de l'espace SEPA (P2-62).** Arbitrage du 27 octobre (question 8). Seul l'IBAN français était détecté : un IBAN
belge, suisse, allemand ou espagnol (RIB d'un résident frontalier) restait en clair. `IbanDetector` (`ecluse_core`)
couvre 38 pays — AD, AT, BE, BG, CH, CY, CZ, DE, DK, EE, ES, FI, FO, FR, GB, GI, GR, HR, HU, IE, IS, IT, LI, LT, LU,
LV, MC, MT, NL, NO, PL, PT, RO, SE, SI, SK, SM, VA — avec la **longueur propre au pays** et la même clé ISO 7064 mod
97-10 que le détecteur français (confiance 1.0, séparateurs espace, tiret, point, barre oblique, minuscules admis).
`Ecluse.defaultDetectors` l'utilise à la place de `IbanFrDetector`, qui reste exporté et inchangé. Tests d'abord (IBAN
**générés**, jamais copiés : 38 pays en forme compacte et groupée, 5 rejets, 6 rouges d'intégration) ; banc inchangé octet
pour octet ; core 212 et redact 945 tests, tous les paquets verts ; coût équivalent à la base (≤ +25 %, 6 entrées d'~1 Mo).
**Vérification des longueurs** : 23 des 38 ont été recoupées avec des documents bancaires publics (liste consultée par
recherche, 27 octobre 2026) ; CH, ES, SE, FO, GI, LI, LT, LV, MC, MT, RO, SI, SK, SM, VA n'ont pas pu l'être, le registre
SWIFT (ISO 13616) n'étant pas joignable depuis l'environnement d'exécution ; elles sont reprises du registre de mémoire. Une
longueur fausse entraînerait un IBAN **manqué**, jamais un faux positif (la clé reste exigée) : à confirmer par le
mainteneur contre le registre. Luxembourg : 20 (trois sources) contre 19 dans une quatrième. **Non traité** : BIC/SWIFT,
IBAN hors espace SEPA (Maroc, Algérie, Tunisie, Royaume-Uni hors SEPA…), IBAN coupé par un saut de ligne au milieu d'un groupe.

#### 5.2.10 Tableaux, formats structurés et coût de calcul

**Noms en clés de données explicites et tableaux CSV à en-tête (P2-61).** Arbitrage du 27 octobre (question 7).
*Clés* : `nom_patient`, `nom_famille`, `nom_naissance`, `nom_usage`, `nom_de_naissance`, `lastname`, `family_name`,
`surname`, `firstname`, `given_name`, `prenom(s)` (snake_case, kebab-case ou camelCase) sont reconnues en JSON
(`"cle": "v"`), XML (`<cle>v</cle>`), paramètres (`cle=v`) et texte brut ou YAML (`cle: Valeur`, majuscule initiale). La
valeur peut être en minuscules hors du texte brut (la clé est l'indice) ; `null`, `inconnu`, `vide`, `oui`, `non`, `n/a`, un
nombre, une valeur absente ne sont jamais des noms. **La clé nue « nom » est lue** en JSON, en XML
et en `nom=v` depuis l'arbitrage du 25 décembre 2026 (P2-1021), sauf devant un nom de chose d'une liste fermée (« Aspirine »,
« Salle de réunion »). Coût : un produit, un lieu ou un logiciel que la liste ne connaît pas est masqué. `nom_fichier` et
`nom_projet` restent exclus. *CSV* : une ligne d'au moins 2 champs courts dont l'un est une colonne de personne (« Nom »,
« Prénom », « Nom de naissance », « Nom d'usage », `LastName`, `FirstName`…), suivie d'une ligne de données de même largeur,
est un tableau : les cellules de ces colonnes sont masquées, quelle que soit leur casse. Séparateurs `;`, tabulation, `|`,
`,` ; guillemets doublés admis. **Refus explicite** : une ligne de données qui n'a pas le nombre de colonnes de l'en-tête
(virgule non protégée, colonne manquante) ou un guillemet non fermé (cellule sur plusieurs lignes, non prise en charge)
lève `TableauAmbiguException` (ligne et motif, jamais le contenu) au lieu de laisser des noms en clair ; une ligne sans
séparateur ou une ligne vide met fin au tableau (texte qui suit). Un en-tête sans ligne de données conforme n'est pas un
tableau (« Nom, prénom et adresse seront demandés »). Tests d'abord (36 rouges : 21 clés, 15 CSV) ; 23 contre-exemples intacts (16 clés, 7 non-tableaux) ; banc inchangé
octet pour octet ; 962 tests. **Conséquence à connaître** : `Ecluse.redact` et ses dérivés peuvent maintenant lever
`TableauAmbiguException` ; un appelant qui ne la gère pas verra l'envoi refusé (comportement voulu : pas d'échec
silencieux). **Non traité** : cellules sur plusieurs lignes entre guillemets, colonnes dont l'en-tête est une autre langue ou
une abréviation (`NOM_USUEL`, `patient`), tableaux sans en-tête, colonnes combinées « Nom Prénom » dans la clé nue.
Un tableau à virgule suivi directement d'une phrase qui contient une virgule est refusé : séparer par une ligne vide.

**« Nom » et « Matricule » seuls sur leur ligne (P2-1798).** « Nom ; Quorvaux » (ou « Nom | Quorvaux », « Nom de
famille », « Nom d'usage », « Nom de naissance ») et « Matricule ; 48213 » sont masqués quand la ligne n'est pas un
rang de tableau. La valeur est jugée comme dans « | Nom | Quorvaux | ». **Restent en clair** : la même ligne « Nom »
avec une tabulation ou dans un `.docx`, ou à côté d'une autre ligne à « ; » qui n'est pas un « Matricule » ; un nom en
minuscules ou qui est un mot courant ; un matricule sans chiffre. **Masqué à tort possible** : « Nom ; Prix » ou
« Nom ; Lever » sont lus comme un nom, et le mot est alors repris dans le texte et par un `Dossier` (« Nom ; Lever »
fait masquer « il ne faut pas la lever » dans la pièce suivante).

**Tableau sans en-tête reconnu (P2-1295, décision 326).** « QUORVAUX;Sophie » sous « NOM_PAT;PRE_PAT » ou sans en-tête
laissait le patronyme en clair une fois sur deux (P2-1290). Désormais : au moins trois lignes de même largeur, une
colonne faite de prénoms (liste de la détection et fichier de l'Insee, mois et jours exceptés) et, à côté, une colonne
en capitales : la colonne est masquée. Preuve à moitié là (entre la moitié et les quatre cinquièmes) : l'envoi est
**refusé** (`TableauAmbiguException`). **Restent en clair** : un patronyme en minuscules (« Quorvaux;Sophie »), une
colonne de noms qui n'est pas voisine de celle des prénoms, un tableau de moins de trois lignes, une colonne de
prénoms qui répète le même, un tableau HTML sans en-tête ; et le patronyme ainsi trouvé n'est pas repris plus loin
dans le texte ni dans le dossier. **Masqué à tort** : un mot en capitales à côté d'une colonne de prénoms qui n'en
est pas une (couleurs ou fleurs à côté d'articles) ; en tableau à tabulations, le service voisin du prénom est plus
souvent avalé (mesure P2-1290 : 335 cellules contre 270 sur 3 000). **Mise à jour (décision 330)** : une colonne dont la moitié
des valeurs sont des mots ordinaires, des états, des services, des sigles ou de grandes villes reste lisible, comme tout
tableau dont un en-tête de personne est connu. Restent masqués à tort une colonne de médicaments ou de petites communes en
capitales à côté de prénoms. Le mot ainsi masqué peut être repris dans le dossier.

**Tableaux et blocs HTML (P2-63).** Arbitrage du 27 octobre (question 9). *Mesuré d'abord* : les titres Markdown
(`## Date de naissance⏎12/03/1950`, `### Né le …`) étaient déjà traités ; `## Nom : Quenelle` reste en clair à cause de la
règle « Nom » seul (une fiche d'identité exige « Prénom » à proximité, P2-36), pas à cause du titre. Les fuites étaient les
balises entre l'étiquette et sa valeur (`<td>Date de naissance</td><td>12/03/1950</td>`) et `&nbsp;`. Dans la vue de
détection seulement (le texte n'est jamais réécrit, les positions restent exactes), les balises `td`, `th`, `tr`, `table`,
`thead`, `tbody`, `tfoot`, `p`, `div`, `li`, `ul`, `ol`, `h1` à `h6`, `br` et `&nbsp;` sont retirées et remplacées par un
séparateur : U+001F entre deux cellules (lu comme `:` par les étiquettes de nom, de prénom, de date de naissance et
d'identifiant, et comme séparateur de colonnes par le CSV de P2-61), U+001E entre deux cellules d'en-tête `<th>`
(séparateur de colonnes seulement : un en-tête « Nom, Prénom, Service » ne se lit jamais « Prénom : Service »), saut de
ligne entre deux blocs (jamais deux de suite), espace pour `&nbsp;`. Les attributs ne sont tolérés que s'ils sont de pure
mise en forme (`class`, `style`, `colspan`, `rowspan`, `width`, `height`, `align`, `valign`, `bgcolor`, `id`, `border`) :
`title`, `href`, `alt` restent visibles des détecteurs, donc une donnée personnelle dans un attribut est toujours
détectée (`<a href="mailto:…">`, `<td title="Mme Dupont">`). Un tableau à en-tête `<th>` est lu comme un CSV (colonnes de noms
masquées) ; les sauts de ligne réels entre les lignes `<tr>` sont admis. **Refus explicite** : dans un tableau HTML à
en-tête, une première ligne de données dont le nombre de cellules diffère de l'en-tête (cellule fusionnée `colspan`, colonne
manquante) lève `TableauAmbiguException`, la structure HTML étant certaine ; une ligne à une seule cellule (« Total »)
met fin au tableau sans refus, et les lignes qui la suivent ne sont plus lues. Tests d'abord (9 rouges sur 21, puis 2 cas ajoutés en vérifiant : sauts de ligne réels, cellule fusionnée) ; 6 contre-exemples intacts ; banc inchangé octet pour octet ; 1022 tests ; 10
entrées pathologiques d'~1 Mo en 0,3 à 1,9 s. **Non traité** : balises avec un attribut libre (`<td data-x="…">`), tableaux
imbriqués, listes de définitions (`dl`, `dt`, `dd`), liens Markdown (texte et URL) et listes à puces, que l'arbitrage n'a
pas retenus. Un en-tête écrit avec `<td>` plutôt que `<th>` (`Nom`, `Prénom` en `td`) peut faire lire « Nom : Prénom » comme un
nom : la valeur « Prénom » ou « Nom » est écartée, mais pas un autre libellé de colonne.

**Coût de la résolution des pseudonymes (P2-64).** Arbitrage du 27 octobre (question 12). Le coût résiduel « au-delà de
~50 000 mentions » (P2-48, P2-53 à P2-56) dépendait en réalité du nombre d'identités **distinctes**, non du nombre de
mentions : 10 000 noms distincts (110 Ko) prenaient 37 à 43 s, 10 000 mentions d'un même nom 0,6 s, 10 000 « Marie X »
14 s. Mesuré avant de corriger (détection : 0,5 s ; tout le reste dans la résolution). **Cause principale** (trouvée après
une première piste insuffisante, un index des identités seul : 43 s → 36 s) : `_freshToken` appliquait le motif de jeton
à **tout le texte** pour chaque nouveau jeton (10 000 jetons × 110 Ko). Il ne regarde plus que les segments `[...]` sans
crochet intérieur, relevés une fois par texte (même raisonnement que `jetonsLitteraux`, P2-25) : 37 s → 0,55 s.
**Seconde cause** : chaque mention était comparée à toutes les identités du dossier ; un index les retrouve par segment le
plus rare de la mention (identités qui contiennent tous ses segments) et par sous-ensemble exact de ses segments
(identités incluses dans la mention), le prédicat d'inclusion exact restant appliqué ensuite : « Marie X » ×10 000 :
14 s → 1,1 s. Mesuré : 10 000 / 20 000 / 40 000 noms distincts en 0,55 / 2,0 / 5,2 s (légère croissance résiduelle, due au
reste de l'attribution) ; 10 000 / 20 000 « Marie X » en 1,1 / 2,8 s. **Équivalence vérifiée** : 3 000 exécutions
(1 500 graines × 2 règles de noms × 3 documents d'un dossier, civilités, initiales, ordres inversés) puis 2 000 avec des
jetons littéraux dans le texte (`[NOM_1]`, `[ nom_2 ]`, `\[NOM\_3\]`…), comparées à `main` : sorties identiques
(texte masqué et carte de restauration). Banc inchangé octet pour octet ; 1033 tests ; trois tests de coût
(`cout_noms_distincts_test.dart`, bornes de 10 s pour des mesures de 0,5 à 1,1 s). **Non traité** : la croissance résiduelle
au-delà de 40 000 noms distincts, non mesurée plus loin ; la détection des noms elle-même (0,5 s pour 10 000 noms).

**Résolveur de chevauchements linéaire (P2-66).** Mesuré en traitant un tableau de 40 000 rangées (P2-65) : la détection de noms seule
prenait 0,7 s, mais `Ecluse.detect` 18 s. La cause est dans `ecluse_core` : `resolveOverlaps` comparait **chaque** entité candidate à
**toutes** les entités déjà retenues (`kept.any(...)`), soit un coût quadratique dès qu'un texte contient beaucoup d'entités (80 000
entités disjointes : 14 s ; 80 000 entités se chevauchant par paires : 9,8 s). C'est aussi la **cause restante** des coûts « au-delà de
~50 000 mentions » signalés de P2-48 à P2-56 : la résolution des pseudonymes (P2-64) n'en était qu'une partie. Les entités retenues étant
disjointes, seule celle qui commence le plus tard avant la fin du candidat peut le chevaucher : une `SplayTreeMap` triée par début la
donne en O(log n). L'ordre de priorité (longueur, confiance, tier, position) est inchangé. **Équivalence vérifiée** : 5 000 tirages
aléatoires (jusqu'à 40 entités, longueurs, confiances, tiers et types variés, égalités) comparés à l'ancienne implémentation, gardée dans
le test : sorties identiques. Mesuré : 80 000 entités en moins de 3 s (borne du test) ; tableau CSV de 10 000 / 20 000 / 40 000 / 80 000
rangées en 0,8 / 1,2 / 2,3 / 4,3 s (avant : 1,5 / 4,7 / 18 s pour 10 000 / 20 000 / 40 000) ; « née Dupont » ×100 000 (1,1 Mo) en 3,1 s
et ×200 000 (2,2 Mo) en 5,9 s ; 80 000 noms distincts en 4,4 s. Banc inchangé octet pour octet ; core 215 tests, tous les paquets verts.
`ecluse_core` reste pur (la bibliothèque standard `dart:collection` seule, aucune dépendance ajoutée).

**Tableaux Word et ODT (P2-65).** Sonde d'ingestion (1ᵉʳ novembre 2026), faite sur des fichiers `.docx` et `.odt` générés : les
cellules d'un tableau étaient aplaties en **un paragraphe chacune** (« Nom⏎Quenelle⏎Prénom⏎Zorglub »), sans lien entre l'étiquette et sa
valeur, ni entre l'en-tête d'un tableau et ses colonnes. Les noms d'un tableau étiquette / valeur et d'un tableau à en-tête
(« Nom ⇥ Prénom ⇥ Service ») restaient **en clair** ; seuls la date de naissance et le téléphone (reconnus par leur forme ou par un
saut de ligne unique) étaient masqués. Les tableaux sont le format dominant des fiches et plannings des établissements : c'est la fuite
la plus étendue trouvée depuis P2-34. **Maintenant** (`ecluse_ingest`) : les cellules d'une rangée sont séparées par une tabulation et les
rangées par un saut de ligne (`</w:tc>` / `</w:tr>` pour le docx, `table:table-cell` / `table:table-row` pour l'odt). Dans une cellule,
les paragraphes, tabulations et sauts de ligne deviennent des espaces ; une cellule fusionnée (`w:gridSpan`, cellule couverte ou répétée
d'un odt) garde le même nombre de champs ; un tableau imbriqué reste dans la cellule parente. Hors tableau, l'extraction est inchangée.
**Refus (P2-1806).** Un tableau imbriqué sort sur une seule ligne : l'en-tête d'une colonne de naissance ne vaut plus, et 68 à
77 % des dates partaient en clair (P2-1791). Un `.docx` ou un `.odt` qui porte, dans un tableau placé dans un autre, une colonne
de naissance datée est **refusé**. Non couverts : une liste transposée (intitulé en première colonne, plusieurs dates sur la
rangée), un intitulé de naissance non reconnu (« Date nais. », « Birth »), une date sans année ou en lettres, une zone de texte
hors tableau ; les **noms** d'une liste imbriquée sans en-tête restent en clair à 72 à 75 % (P2-1807). Une liste encadrée où
une colonne « Naissance » sans aucune date précède une autre colonne datée est refusée à tort.
`ecluse_redact` lit alors le texte : un tableau à en-tête (colonne « Nom », « Prénom »…) est traité comme un CSV tabulé (P2-61, avec son
refus explicite si une rangée n'a pas le nombre de colonnes de l'en-tête, par exemple après une fusion de cellules) ; une rangée de **deux
champs** « étiquette ⇥ valeur » est lue comme « étiquette : valeur » pour les étiquettes de nom, de prénom et de rôle. Une rangée de plus de
deux champs ne l'est jamais (« Prénom ⇥ Service ⇥ Chambre » n'est pas un prénom). Tests d'abord (11 rouges sur 15 pour l'extraction et le
masquage de bout en bout, 5 rouges sur 9 pour la tabulation) ; contre-exemples : tableau sans colonne de personne, « Nom ⇥ Aspirine » seul, texte hors
tableau ; banc inchangé octet pour octet ; ingest 136 tests, redact 1042. Coût : 6 entrées pathologiques de 0,35 à 8,6 Mo en 0,2 à 3,5 s
(extraction) ; un tableau de 50 000 rangées (8,6 Mo) met 4,3 s d'extraction et 28 s de détection, le reste étant le coût quadratique du
résolveur de chevauchements (`resolveOverlaps`), traité en P2-66. **Non traité** : tableaux des PDF (hors périmètre ; voir la frontière des colonnes, P2-1260, ci-dessous), formules de champs et zones de texte flottantes, en-têtes et pieds de page (déjà signalés dans
`ignored_parts`), cellules à plusieurs lignes dont le contenu relève d'une seule valeur (les paragraphes d'une cellule sont joints
par une espace).

**Colonnes d’un PDF (P2-1260, P2-1271).** Un PDF ne dit pas où finit une colonne. Hors des listes prouvées par
l’alignement (P2-1511, plus bas), l’espace devient une tabulation seulement quand le blanc dépasse la hauteur du texte, que la suite commence à la même abscisse qu’une autre suite de
grand blanc à trois lignes au plus, et que les blancs de la ligne ne sont pas tous égaux (justification). Une cellule
vide garde sa tabulation. Sur PDF construits (`reportlab`, LibreOffice), noms inventés : 60 noms sur 480 en clair avant
P2-1260, 0 après. **Restent en clair** : colonnes centrées ou alignées à droite, tableau d’une seule rangée, rangée dont
les blancs tombent égaux (12 noms sur 250 dans des tableaux alignés à gauche). **Depuis P2-1271 ces documents portent
l’avertissement `colonnes_douteuses`**, avec les numéros de page : grand blanc resté une espace, ou rangée aux blancs
égaux très larges ou alignés sur une voisine. L’avertissement ne masque rien : le texte est à relire. Il manque toujours
pour des colonnes séparées de moins d’une hauteur de texte, pour une rangée unique aux blancs égaux et de moins de trois
hauteurs, et pour une rangée qui commence et finit exactement comme une ligne de prose voisine. Il paraît aussi à tort, sur un texte justifié qui place
chaque mot (56 documents sur 600 avec police incorporée, paragraphes très lâches ; 78 sur 300 sans police incorporée) ;
une partie de ces textes reçoit déjà des tabulations depuis P2-1260 (26 sur 600 et 55 sur 300). Aucun sur 300 textes
justifiés par `reportlab` ni sur 300 par LibreOffice. Une mise en page en deux blocs (en-tête de courrier, signature)
peut le déclencher. **Refus** : deux tableaux de largeurs différentes à la suite, sans titre de section reconnu, sont
refusés à l’envoi comme le même contenu collé. Aucun PDF réel ni produit par Word n’a été essayé.

**Formats texte structurés à l'ingestion (P2-67).** Les fichiers `.csv`, `.tsv`, `.json`, `.html`/`.htm` et `.xml` étaient refusés
(« Format non traité ») alors que la détection lit désormais leur structure : en-tête CSV (P2-61), clés de données explicites (P2-61), tableaux
HTML (P2-63). Ils sont maintenant lus comme du **texte brut**, avec les garde-fous de `.txt` : UTF-8 strict (BOM retiré), refus d'un
contenu binaire déguisé (signature reconnue), d'un NUL, de l'UTF-16 et d'un encodage non reconnu. **Conséquence à connaître** : un export
Excel français est souvent en Windows-1252 : il est refusé avec le motif « ré-enregistrez en UTF-8 », jamais deviné (un accent mal décodé
décalerait les caractères et casserait le masquage). Aucun rendu : la syntaxe brute est le texte que la détection voit. Une cellule CSV sur
plusieurs lignes entre guillemets, ou un CSV dont une ligne n'a pas le nombre de colonnes de l'en-tête, lève `TableauAmbiguException` à la
détection. `IngestFormat` gagne cinq valeurs (`csv`, `tsv`, `json`, `html`, `xml`) : aucune autre partie du dépôt n'énumère ces valeurs. Tests
d'abord (20 tests, dont le bout en bout par format et les refus) ; ingest 156 tests, redact 1042, demo 37. **Non traité** : `.rtf`,
`.doc`, `.pptx` (refusés avec motif), `.yaml`/`.yml`, `.ini`, `.log`, les encodages autres qu'UTF-8. **Décision de périmètre, révocable** :
retirer la ligne correspondante du `switch` de `ingest_file.dart` rétablit le refus.

#### 5.2.11 Prénoms, civilités au pluriel, chemins, noms coupés

**Diversité des prénoms du gazetteer (P2-68).** Sonde de 143 prénoms courants d'origines variées (« Il a vu {prénom} Zxqvlorn hier. », un
nom de famille inconnu) : **82 n'étaient pas détectés** (61 sur 143 seulement). Étaient manqués, entre autres, des prénoms du Maghreb
(Rachid, Nabil, Hakim, Aicha, Khadija), d'Afrique de l'Ouest (Moussa, Ousmane, Cheikh, Fatou, Aminata), d'Europe du Sud et de l'Est
(Giuseppe, Luigi, Carlos, Piotr, Olga, Svetlana), d'Asie (Linh, Hiroshi, Priya, Ravi), des prénoms anciens (Mauricette, Ginette) et récents
(Dylan, Océane, Maëlys, Nolan). Le gazetteer du détecteur de noms (une liste de démonstration, 97 lignes) ne contenait que les prénoms
français les plus répandus. **68 prénoms sont ajoutés**, d'origines variées ; ceux qui sont aussi des mots courants sont **écartés** (Jan et
Jun, mois abrégés ; Lou ; Said, verbe anglais ; Manuel, adjectif et titre d'ouvrage ; Mario ; Li ; Thi). Tests d'abord (69 rouges sur 78) ;
phrases ordinaires intactes (« Manuel d'utilisation », « en Jan et en Jun », « Mario Kart »). **Faux positifs mesurés** sur 3 896 textes
des corpus synthétiques du dépôt (graine 7, 300 textes par corpus : dossiers, flou, patronymes y compris les « leurres », QI ; avant /
après) : **32 textes changent, tous dans le corpus « flou adversarial »**, conçu pour les prénoms étrangers, et tous pour de **vrais prénoms**
désormais masqués (Aïcha, Krzysztof, Mei-Ling, Ibrahim…) ; aucun changement dans les corpus témoin, réaliste ni leurres. Banc inchangé octet pour
octet ; 1120 tests. **Non traité, et à ne pas surestimer** : la liste reste une liste de démonstration. Le gazetteer INSEE des prénoms
(155 000 entrées, `ecluse_reference`) n'était pas branché au détecteur à ce stade : sans fréquences, il contient trop de mots courants pour servir de
masque (voir son avertissement) ; un seuil de fréquence demandait le fichier INSEE avec les effectifs (DATA_SOURCES.md), non retenu ici. *Mise à
jour (P2-149, P2-615)* : les effectifs sont embarqués et servent à l'option `prenomsInsee` (§ 5.1), **active par défaut depuis P2-615**
(seuil 20 ; table compilée dans la bibliothèque) ; la liste sans effectifs reste hors de la détection.
Un prénom d'une origine non listée reste manqué sans contexte (civilité, étiquette, en-tête…).

**Civilités au pluriel, en minuscules ou en majuscules, mots de parenté (P2-69).** Sonde de 26 formules de politesse (1ᵉʳ novembre 2026) :
**13 laissaient le nom (ou le patronyme) en clair** — « Mmes Quenelle et Dupont », « MM. Quenelle et Dupont », « La famille Quenelle », « Les époux
Quenelle », « Les consorts Quenelle », « le docteur Quenelle », « la doctoresse Quenelle », « Père Quenelle », « Mdme », « Melle », « MME
QUENELLE Zorglub » — et « Sœur Marie-Pierre Quenelle » masquait le prénom (avec « Sœur ») mais **laissait le patronyme** ; « Capitaine Quenelle » fait partie des 13 et n'est pas traité. **Maintenant** :
(1) civilités singulières ajoutées : `Mdme`, `Melle`, `MME`, `MLLE`, `MR`, `MONSIEUR`, `MADAME`, `MADEMOISELLE`, `DOCTEUR`, `PROFESSEUR` et
les formes en minuscules `monsieur`, `madame`, `mademoiselle`, `docteur`, `docteure`, `doctoresse`, `professeur`, `professeure` (les titres
professionnels `docteur`… sont inclus dans l'étendue masquée, comme « Dr ») ; (2) pluriels `Mmes`, `Mlles`, `MM.`, `Mesdames`, `Messieurs` :
**une entité par nom** (« Quenelle », « Dupont »), jamais un seul jeton pour deux personnes, noms séparés par une virgule, « et » ou « ou » ;
(3) mots de parenté `famille`, `époux`, `consorts`, `Sœur`/`Soeur`, `Frère`, `Père` suivis d'un nom en majuscule initiale (1 à 2 mots, jamais
un mot-clé d'établissement ni une particule seule : « la famille de la résidence » n'est pas un nom). Tests d'abord (26 rouges sur 37) ; 13
contre-exemples intacts (« La famille est présente », « Famille d'accueil », « le docteur est passé », « madame est partie », « 10 MM. de
mercure », « Père et mère »…) ; **faux positifs** : 3 896 textes de corpus synthétiques comparés à `main`, **0 changement** ; banc inchangé octet
pour octet ; 1157 tests ; coût linéaire sur 9 entrées d'~1 Mo (1,6 à 3,4 s). **Sur-masquages connus** : « Père Noël » (masque « Noël »), « madame
Rose » (Rose est un prénom) et tout mot en majuscule initiale après `famille` (« Famille Aidante » masque « Aidante »). **Non traité** : grades
(« Capitaine », « Colonel »), « tante », « oncle », « grand-mère » suivis d'un nom, « la famille de Rose » (la particule empêche la règle de
parenté ; seul « Rose » est masqué, car c'est un prénom du gazetteer).

**Prénom entre deux mots capitalisés (P2-70).** Trouvé en sondant des noms dans des noms de fichiers (1ᵉʳ novembre 2026) : « Pièce jointe :
Bilan Pierre Dupont.docx » donnait « [NOM_1] Dupont.docx ». La cause est générale : la règle bidirectionnelle (un prénom du gazetteer
et un mot capitalisé voisin) **prenait le mot qui précède et ne regardait pas celui qui suit** quand les deux existaient. Donc dès qu'un
mot capitalisé précédait « Prénom Nom » — début de phrase (« Appeler Pierre Dupont demain »), titre (« Bilan Pierre Dupont »), mot
d'état (« Patient Pierre Dupont », « Résident Pierre Dupont »), « Merci », un jour (« Mardi ») — **le patronyme restait en clair**. Mesuré :
9 formulations sur 14 sondées laissaient le patronyme (« Appeler », « Contacter », « Bilan », « Merci », « Mardi », « Rendez-vous »,
« Résident », « Patient », « Visite »). **Maintenant**, quand un mot capitalisé libre existe de chaque côté du prénom, **les deux sont couverts** (étendue de trois
mots, confiance 0.6) : on ne sait pas lequel est le patronyme (« Dupont Pierre Jean » ou « Pierre Dupont »), et en couvrir un seul laissait
l'autre en clair. Les cas à un seul voisin sont inchangés (« Il faut appeler Pierre Dupont » → « Il faut appeler [NOM_1] »). **Coût
assumé** : le mot capitalisé qui précède est masqué avec le nom (« [NOM_1] demain » pour « Appeler Pierre Dupont demain »), comme il
l'était déjà ; seul le patronyme est en plus protégé. Une mention ultérieure « Pierre Dupont » rejoint la même identité (inclusion de
segments). Tests d'abord (12 rouges sur 17) ; **comparaison sur 3 896 textes de corpus synthétiques** (`main` contre branche) : 32
textes changent, tous dans le corpus « flou adversarial », tous pour un patronyme désormais couvert (« Contacter Aïcha Gauthier »,
« Contacter Mei-Ling Vasseur »…) ; aucun changement dans les corpus témoin, réaliste ni leurres ; banc inchangé octet pour octet ; 1174
tests. **Non traité** : les noms dans les noms de fichiers, URL, logins et chemins (`Bilan_Pierre_Dupont_2024.pdf`, `pierre-dupont`,
`pierre.dupont`, `@pierre_dupont`, `C:\Users\Zorglub`) restent en clair — le séparateur `_`, `-`, `.` ou l'absence de séparation
(`BilanPierreDupont`) fait un seul mot ; « Bilan-Pierre-Dupont.pdf » masque le prénom mais pas le reste.

**Bornes des noms (P2-342, N1, décision du 30 novembre 2026, point 23).** Mesure : chemin
`Ecluse.redact`, carte de P2-341 rejouée avant / après. `nom_prolonge` : **915 → 875** (F1 strict des noms de l'adversarial 80,1 → 87,0 %). Ce qui est
corrigé : un **verbe de consigne** à l'infinitif ou à l'impératif qui ouvre la ligne (« Contacter
Mei-Ling Aubry », « Appeler Pierre Dupont ») n'est plus pris pour un voisin du prénom (liste fermée
`verbesDeConsigne`, 36 formes) : le prénom et le patronyme restent masqués, seul le verbe est rendu
(40 cas du corpus adversarial, 858 → 458 caractères masqués en trop sur ce corpus, fuite au
caractère des noms inchangée : 298 sur l'adversarial, 234 sur le réaliste). Le mot capitalisé qui
n'est **pas** dans la liste (« Bilan », « Patient », « Merci », « Mardi », un verbe hors liste) reste
couvert comme avant : la règle de P2-70 (« on ne sait pas lequel est le patronyme ») est tenue.
**Ce qui n'est pas corrigé, et pourquoi** (les 875 restants) :

- *« Thomas stérilise » (810, corpus `prenom_verbe`).* Sans casse, un prénom suivi d'un mot ne se
  distingue pas d'un prénom suivi d'un patronyme en minuscules (« julien chevrier ») : couper sans
  savoir que le mot est un verbe rendrait un patronyme silencieux (principe 0). La liste fermée des
  verbes courants (P2-240, P2-242) ne couvre que ce qu'elle nomme ; **le remède est le lexique
  optionnel** (`ecluse_lexique`, Morphalou, LGPL-LR, décision du 22 novembre) : mesuré avec
  `--formes-verbales`, chemin `Ecluse.redact` + lexique, **810 → 0 verbe masqué, 0 prénom en
  clair** sur les 1 280 phrases. Il reste hors du chemin par défaut (licence, cœur Apache 2.0) :
  c'est une décision du mainteneur, pas une correction de détecteur.
- *Civilité hors annotation (65, corpus adversarial) : corrigée (P2-350, 3 décembre 2026).*
  « M. », « Monsieur », « Madame », « Mademoiselle », « Mme » sont masqués avec le nom depuis
  P2-343 ; 65 annotations du corpus adversarial excluaient encore la civilité (118 l'incluaient) :
  défaut d'annotation du générateur, pas de masquage. Générateur corrigé, texte des documents et
  prédictions inchangés : F1 strict des noms de l'adversarial **87,0 → 98,0 %** (précision 99,3 %,
  rappel 96,8 %), global 92,9 → 98,9 %, conforme au calcul annoncé.
- *Titres professionnels annotés dans le nom (78, corpus réaliste).* « Dr », « Pr », « Me »
  restent en clair (décision du 30 novembre) alors que l'annotation les inclut : règle de la
  carte, tâche P2-347.

Les objectifs « F1 strict ≥ 99 % (réaliste) et ≥ 98 % (adversarial) » : l'adversarial est à
98,0 % depuis P2-350 (annotations corrigées) ; le réaliste est à **100,0 %** depuis P2-355
(les 78 titres professionnels « Dr », « Pr », « Me » sortis de l'annotation du générateur ;
83,7 % avant).

**Restauration d'un chemin Windows (P2-72).** Trouvé en sondant des noms dans des chemins (1ᵉʳ novembre 2026), sur un défaut introduit par P2-31
et documenté alors comme « effet de bord assumé » : `C:\Users\Jean Dupont\Documents` devient `C:\Users\[NOM_1]\Documents`, et
`Ecluse.restore` rendait `C:\UsersJean Dupont\Documents` : la tolérance à l'échappement Markdown consommait la barre oblique devant le jeton.
Le texte restauré n'était donc **pas celui de l'utilisateur** sur tout chemin Windows (poste de travail, partage réseau `\\serveur\dossier\`),
alors que la restauration exacte est un invariant du projet. L'échappement Markdown échappe les **deux** crochets (`\[NOM\_1\]`) ; une barre
oblique devant le seul crochet ouvrant est un séparateur de chemin. `tolerantTokenPattern` n'accepte plus qu'une barre oblique devant le crochet
ouvrant si la fermante est elle aussi échappée ; les formes de P2-31 (`\[NOM\_1\]`, `\[NOM_1\]`, `[NOM\_1]`, `**\[NOM\_1\]**`, `[ NOM\_1 ]`)
restent restaurées. Tests d'abord (4 rouges sur 5) ; banc inchangé octet pour octet ; 1179 tests, tous les paquets verts. **Non traité** : une
réponse de LLM qui n'échappe que le crochet ouvrant (`\[NOM_1]`) laisse désormais la barre oblique et le jeton se restaure (« \Jean Dupont »).

**Noms dans les noms de fichiers, URL, chemins et identifiants (P2-71).** Sondes (1ᵉʳ novembre 2026) : `Bilan_Pierre_Dupont_2024.pdf`,
`Dupont_Pierre_bilan.docx`, `Pierre.Dupont.pdf`, `https://exemple.fr/patient/pierre-dupont`, `/home/pierre.dupont/dossiers`,
`C:\Users\pierre.dupont\Documents`, `@pierre_dupont`, `login=pierre_dupont` restaient **en clair** (13 sur 25 formes testées) : `_` et `.`
font un seul mot, et un nom en minuscules n'a pas de majuscule pour la détection. **Deux lectures** désormais, dans le détecteur de noms.
(1) *Copie de travail* de même longueur où `_` entre deux caractères alphanumériques, et `.` entre deux mots à initiale majuscule, deviennent
une espace : `Bilan_Pierre_Dupont_2024.pdf` se lit « Bilan Pierre Dupont 2024.pdf » ; ses entités ne s'ajoutent que si elles ne chevauchent pas
celles de la lecture sur le texte d'origine, **sauf quand elles les recouvrent entièrement** (« Pierre Dupont » remplace « Pierre » seul). La
lecture d'origine reste prioritaire parce que les clés de données de P2-61 (`nom_patient`) exigent le `_`. Les valeurs sont relues dans le
texte d'origine : le texte n'est jamais réécrit. (2) *Noms en minuscules*, `pierre-dupont`, `pierre.dupont`, `pierre_dupont` : seulement dans un
contexte (après `/`, `\`, `@` ou `=`, devant une extension de fichier courante, ou derrière « identifiant : », « login = »…), avec un prénom du
gazetteer, et couvrant le prénom et ses deux voisines alphabétiques hors mots courants (documents, articles, prépositions : `bilan`, `compte`,
`rendu`, `sous`, `et`, `de`, `papier`…). Tests d'abord (13 rouges sur 25, puis 3 contre-exemples ajoutés en vérifiant) ; 13 contre-exemples
intacts (`/sous-marin`, `/pierre-et-vacances`, `/rose-des-vents`, `compte_rendu_final.docx`, `Date_Naissance`, `user_id=12345`, `pierre.js`…) ;
3 896 textes de corpus : 0 changement ; banc inchangé octet pour octet ; 1207 tests ; coût linéaire sur 9 entrées d'~1 Mo (0,2 à 5 s). **Faux
positifs connus** : un lien dont deux parties sont un prénom et un mot rare (`/louis-vuitton`, `/pierre-curie`) est masqué ; `/pierre-papier` ne l'est
que parce que `papier` est dans la liste de mots courants. **Non traité** : prénom hors gazetteer (`zorglub-quenelle`), nom sans séparateur
(`BilanPierreDupont.pdf`, `pierredupont`), nom seul (`/pierre/`), identifiants à chiffres (`pdupont42`), et le contenu des fichiers eux-mêmes.
**Depuis P2-1682** : devant une extension de fichier, « petit » et « grand » collés à un prénom font partie du nom
(`petit-julie-bilan.pdf`). Hors nom de fichier (`/petit-julie`, `login=julie.petit`), ils restent en clair ; « petit-marie-photo.jpg »
écrit pour un petit enfant est masqué.

**Nom coupé par un retour à la ligne (P2-73).** Sonde de 14 coupures (1ᵉʳ novembre 2026) : un texte extrait d'un PDF ou copié d'une mise en page coupe
les lignes n'importe où, et un nom coupé restait **en clair** — « Mme⏎Dupont », « Le Dr⏎Quenelle », « née⏎Dupont », surtout la disposition
étiquette puis valeur sur la ligne suivante (« Nom :⏎Quenelle⏎Prénom :⏎Zorglub »), très courante dans les fiches exportées en PDF. **Maintenant**, un
**seul** saut de ligne (jamais une ligne vide) est admis (1) entre une civilité et son nom, (2) entre « née », « épouse », « veuve »… et le nom de
naissance, (3) entre une étiquette « Nom : », « Prénom : », « Patient : »… (deux-points obligatoire) et sa valeur. Un mot qui ouvre ordinairement une
phrase (« Le », « Il », « Dans », « Merci »…) n'est jamais pris pour un nom derrière un saut de ligne. La règle « Nom » seul exige « Prénom » à proximité
(P2-36) : la fenêtre passe de deux à **trois** lignes, pour couvrir « Nom : / valeur / Prénom : ». Dans « Prénom : » la valeur « Nom » ou « Prénom » n'est
jamais un prénom. **Garde-fou conservé** : un nom n'est jamais prolongé au-delà de sa ligne (« Dr Martin⏎Secretaire de séance » ne masque pas
« Secretaire » : deux tests anciens l'imposent) ; un essai qui admettait le saut de ligne **entre les mots** du nom changeait 49 textes des corpus
synthétiques par des faux positifs de ce type, il est donc abandonné. Tests d'abord (8 rouges sur 18) ; 8 contre-exemples intacts (ligne vide, « Mme⏎Le
rapport », « Nom :⏎Aspirine », « Dr⏎Dans le service »…) ; 3 896 textes de corpus : 0 changement ; banc inchangé octet pour octet ; 1225 tests ; coût
linéaire sur 8 entrées d'~1 Mo (2,2 à 3,6 s). **Non traité, fuite connue** : un nom coupé **entre ses mots** (« Mme Marie⏎Dupont » masque « Marie »,
« Jean⏎Dupont est venu » masque « Jean », « Dupont⏎Jean » masque « Jean »), et une coupure par trait d'union (« Dupont-⏎Martin »). C'est le prix du
garde-fou ; une solution demande de distinguer une fin de ligne de mise en page d'une fin de phrase, ce que le texte seul ne permet pas.

**Forme « Nom, Prénom » (P2-74).** Trouvé en relisant à la main un compte rendu synthétique réaliste (1ᵉʳ novembre 2026) : « Dossier n° 2024-18 :
Marchetti, Odette » et « Marchetti, Odette (née Rossi) » donnaient « Marchetti, [NOM_1] … » — le **patronyme restait en clair**. La forme « Nom, Prénom »
est celle des listes, des fiches, des états d'effectifs et des index. Le mot capitalisé qui précède la virgule est maintenant couvert, **avec** le
prénom, quand le prénom du gazetteer qui suit est lui-même suivi d'une ponctuation (`( , ; : - — – .`), d'un chiffre ou de la fin de ligne : jamais quand
une phrase continue en minuscules (« Rappel, Odette doit venir », « Paris, Pierre est venu hier »), et jamais derrière une formule d'adresse ou de
liaison (« Bonjour, Odette », « Merci, Odette », « Cordialement, Odette », « Oui, Pierre est là », « Alors, Marie arrive »…). L'entité couvre « Marchetti,
Odette » ; la virgule est ignorée pour l'identité, donc « Marchetti, Odette » et « Odette Marchetti » reçoivent **le même jeton**. Tests d'abord (10 rouges
sur 18) ; 8 contre-exemples intacts ; 3 896 textes de corpus : 0 changement (les corpus ne contiennent pas cette forme) ; banc inchangé octet pour octet ;
1243 tests ; coût linéaire (×1,6 sur 100 000 mentions « Aa, Marie », dû aux entités en plus). **Faux positifs connus** : un mot capitalisé hors liste
suivi d'une virgule puis d'un prénom en fin de proposition (« Rappel, Odette. » → « Rappel » masqué) ; la formule « Cher Pierre » masquait déjà « Cher »
avant cette tâche (règle bidirectionnelle). **Non traité** : « Nom, Prénom » dont le prénom n'est pas au gazetteer (« Marchetti, Zorglub »), la forme à
initiales « O. Marchetti » (un nom après une initiale isolée est trop souvent une fin de phrase : « vitamine B. Le patient… »), « mme marchetti » tout en
minuscules.

#### 5.2.12 Relecture indépendante : sur-masquages, coûts et fuites

**Initiales après une civilité, variantes de « date de naissance » (P2-75, P2-76).** Premier lot issu d'une **relecture adverse par un relecteur indépendant** (un
« sage », 200 sondes synthétiques, 1ᵉʳ novembre 2026) ; chaque point est reproduit avant correction. *P2-75* : « Dr A. Faure a prescrit » donnait « [NOM_1]. Faure a
prescrit » — l'initiale masquée, le **patronyme en clair** (inversion), alors que « Dr M. Dupont », « M. J. Dupuis », « Mme M.-C. Roux » sont la forme usuelle des
soignants cités. Après une civilité, de une à trois initiales (« A. », « J.-P. », « A. B. ») font maintenant partie du nom ; sans patronyme derrière
(« Mme B. a refusé »), le comportement est inchangé ; le patronyme seul alimente la seconde passe (« Dr Faure » plus loin = même jeton). *P2-76* : « DN
12.09.1938 », « D.N. : 12/09/1938 », « Date nais. 12/09/1938 », « née 12/9/1938 » (sans « le »), « né à Lyon 12/09/1938 », « n. le 12 sept. 1938 » (mois abrégé
suivi d'un point) et « âge : 87 ans (12/09/1938) » laissaient la date **en clair** ; elles sont maintenant des contextes de naissance ; la date doit toujours
suivre (« DN 12 », « Né 3 fois », « Date nais. inconnue », « Rendez-vous le 12/09/2026 » restent intacts). **Analyse bénéfice / risque** : la fuite (patronyme d'un
soignant, date de naissance complète) est directe et fréquente ; le risque de faux positif est nul pour les initiales (ancrées sur une civilité) et borné pour
les dates (un contexte de naissance est toujours exigé, la forme de date aussi). Tests d'abord (21 rouges sur 35) ; 3 896 textes de corpus : 0 changement ; banc
inchangé octet pour octet ; 1278 tests ; coût linéaire (0,9 Mo en 2,1 à 4,0 s). **Non traité, décision motivée** : un nom en minuscules après `mme`, `mr`, `m.`
(« mme roux a chuté ») — sans majuscule, rien ne distingue un patronyme d'un mot courant (« mme est partie »), le faux positif serait massif ; les initiales
isolées sans civilité (« N. Haddad », « Girault N. ») sauf en signature — trop souvent une fin de phrase (« vitamine B. Le patient… »).

**Sur-masquages fréquents (P2-77).** Deuxième lot de la relecture adverse indépendante (un « sage » chargé des faux positifs, ~370 phrases) ; chaque cas est reproduit
avant correction. Étaient masqués à tort, au point de dégrader le prompt : (1) la **fonction** après une civilité — « Madame la Directrice a signé », « Monsieur le
Président de la République », « Madame le Maire » ; (2) un **mot de statut** — « Mme Décédée », « Madame Âgée de 82 ans », « Mme Aidante principale », « M. Bénéficiaire
du RSA » ; (3) la **situation familiale** — « Famille Monoparentale / Recomposée / Nombreuse », « Père Divorcé », « Époux Décédé » ; (4) un champ d'état civil — « Situation
familiale : **Marié**, deux enfants » (« Marié » vaut « Marie » une fois les accents ôtés) ; (5) un **jour ou un adverbe** avalé avec le prénom — « Lundi Marie viendra »
donnait « [NOM_1] viendra », la date disparaissait ; (6) les **toponymes « Saint-… »** — « Saint-Denis », « Seine-Saint-Denis », « Saint-Malo » ; (7) les **éponymes
médicaux** — « Maladie de Charcot-Marie-Tooth », « Syndrome de Gilles de la Tourette » ; (8) un **numéro de lot** au format d'une plaque — « Numéro de lot : AB-123-CD ».
**Maintenant** : (1) après une civilité, un article en minuscules (`le`, `la`, `les`) n'ouvre jamais un nom (« de la Fontaine » et « La Fontaine » restent des noms) ; (2) à
(4) une liste de 60 mots de statut est exclue de la civilité, des mots de parenté et de la règle du prénom ; (5) jours, mois, adverbes de temps (`hier`, `demain`,
`ensuite`) et formules de politesse (`merci`, `bonjour`) ne sont plus pris pour le patronyme voisin d'un prénom — le prénom reste masqué, le jour reste lisible, et
« Merci Pierre Dupont » masque toujours « Pierre Dupont » (le voisin de droite) ; (6) un mot qui commence par `Saint-` ou `Sainte-` ou contient `-Saint-` n'est pas un prénom ;
(7) un mot qui suit « maladie / syndrome / trouble / échelle / test / score / loi / indice / signe » + `de`, `de la`, `d'` n'est pas un prénom ; (8) une plaque précédée de « lot »,
« série », « référence », « modèle », « article », « code » n'en est pas une. **Analyse bénéfice / risque** : chaque exclusion retire du texte masqué un mot qui n'identifie
personne et que le LLM utilise (la fonction, la date, le statut) ; le risque est une fuite si un vrai patronyme coïncide avec un de ces mots (« Mme Seul », « Mme Cadet » sont
possibles) — il est jugé faible et borné aux seuls cas où la civilité est directement suivie du mot. **Changement de comportement à connaître** : les communes
« Saint-… » étaient masquées **par accident** (« Étienne », « Jean », « Denis » sont des prénoms) alors que toutes les autres communes restaient en clair, conformément à la
politique du projet (le lieu est un quasi-identifiant évalué par le rapport de risque, § 3, et non masqué par la détection). Elles restent maintenant en clair comme les autres :
10 textes du corpus de quasi-identifiants changent pour cette seule raison, tous « demeure à Saint-Étienne » ; le rapport de risque, qui lit le texte, est inchangé (tests verts).
Tests d'abord (32 rouges sur 46, 13 témoins qui prouvent que les vrais noms restent masqués) ; 3 896 textes de corpus : 10 changements, tous la raison ci-dessus ; banc inchangé
octet pour octet ; 1324 tests, tous les paquets verts. **Non traité** : titres de structure qui contiennent un prénom (« Foyer Jean Moulin », « Rue Victor Hugo » restent masqués
en NOM, par prudence), mots de fête (« Noël »), noms de marques (« Le Robert »), éponymes médicaux hors cues (« le docteur Alzheimer » reste un nom, il l'est).

**Coût d'une chaîne de particules et de balises ouvertes (P2-79).** Troisième lot de la relecture indépendante (le « sage » chargé du code), **défaut bloquant**
introduit par moi en P2-53 et P2-54 : une chaîne de particules en majuscules ou en minuscules prenait un temps polynomial dans les règles « nom devant `<adresse>` a
écrit » (P2-53) et « signature après une formule de clôture » (P2-54), parce que `_unite` répétait les particules **sans borne**. Mesuré avant correction : `Van Der ` × 80
(**640 octets**) = 14,8 s ; × 250 (2 Ko) = 50 s ; `de la ` × 4 000 (24 Ko) = 11 s ; 10 Ko = 53 s par `Ecluse.redact` ; 1 Mo ne se termine pas. Un seul message de
cette forme gelait l'application (déni de service local). Ma batterie de coût de P2-53 et de P2-58 ne contenait ni particules répétées ni balises ouvertes ; elle en contient
maintenant. **Correctif** : au plus **trois particules d'affilée** (`{0,3}`) — « de la », « van der », « de la Ben » tiennent en trois ; une chaîne plus longue n'est pas un nom.
Même défaut de borne ailleurs, corrigé dans la foulée : `<prenom ` sans `>` (balise XML de clé de données, P2-61) était quadratique (`[^>]*` → `[^>\n]{0,200}`) ; l'extracteur
docx/odt (`<[^>]*>`, `ecluse_ingest`) l'était aussi sur un XML mal formé : 50 000 `<` sans `>` = 20 s, 100 000 = 70 s, donc un `document.xml` mal formé gelait l'ingestion
(`<[^<>]*>`, linéaire). Mesuré après : 640 octets en 0,0 s ; 24 Ko en moins d'une seconde ; 100 000 `<` en moins de 3 s (test). Tests d'abord (7 + 2 tests de coût) ; 3 896 textes de
corpus : 0 changement ; banc inchangé octet pour octet ; redact 1285 tests, ingest 158. **Analyse bénéfice / risque** : le bénéfice est de supprimer un déni de service d'une
chaîne de 640 octets ; le risque, qu'un nom portant plus de trois particules ne soit plus reconnu en entier (aucun cas réel connu ; « de la », « van den », « von der » en font deux).
**Leçon de méthode** : toute répétition `(...)*` ou `(...)+` d'un sous-motif qui peut se recouvrir lui-même doit être bornée, et la batterie de coût d'une règle doit contenir la
répétition de son propre motif.

**Identifiants administratifs sans « n° » (P2-80).** Fuite signalée par la relecture indépendante (« sage » n° 1), reproduite avant correction : « Caisse : CPAM 49, **dossier
4900123456** », « **dossier APA 2026/0412** », « **N° résident : 000123** », « **Plan d'aide n° PA-2026-0042** » restaient en clair, alors que « dossier n° 2024-0412 »,
« N° de dossier », « adhérent n° » l'étaient depuis P2-57. Ajoutés : les étiquettes « n° de résident / usager », « Plan d'aide n° », et « dossier » **suivi directement d'une
valeur** (« dossier 4900123456 », « Référence dossier : AB-2026-00412 »). Garde-fous, plus stricts que pour les formes avec « n° » : au moins **six chiffres**, jamais une date
(`dossier du 12/03/2026`), jamais un mois d'année (`dossier 2024-04`), jamais une année seule (`Dossier 2024`), jamais un mot (`dossier en cours`, `Dossier médical complet`). Même
type `identifiant` que P2-57 (aucune API modifiée). Tests d'abord (8 rouges sur 21) ; 12 contre-exemples intacts ; 3 896 textes de corpus : 0 changement ; banc inchangé octet pour octet ;
1352 tests ; coût linéaire sur 5 entrées jusqu'à 1,1 Mo (2,2 à 3,7 s). **Analyse bénéfice / risque** : bénéfice, des numéros de dossier ou de résident qui identifient une personne
auprès d'un organisme ; risque, un nombre à six chiffres ou plus derrière le mot « dossier » qui ne serait pas un identifiant de personne (un numéro de lot de documents), masqué à
tort sans conséquence pour le sens. **Non traité** : « Réf. : 884412 » (une référence n'est pas forcément personnelle), « Numéro de sécurité : 12345 » (cinq chiffres),
identifiants sans aucune étiquette.

**Colonne « Date de naissance » d'un tableau (P2-78).** Fuite signalée par la relecture indépendante (« sage » n° 1), reproduite avant correction : dans un
tableau CSV, TSV, Word, ODT ou HTML à en-tête, la colonne « Date de naissance », « Naissance », « Né(e) le », « DDN », « DN » ou « DOB » restait **en clair**
(`Nom⇥Prénom⇥Né(e) le⇥Tél` / `ROUX⇥Hélène⇥12/03/1938⇥0612345678` donnait la date intacte) : les noms de colonnes étaient lus (P2-61), pas les dates, faute de contexte de
naissance dans la cellule. Les tableaux étant le format dominant des plannings et des fiches, c'est une fuite fréquente. **Maintenant**, le contexte de naissance est l'en-tête
de la colonne : chaque cellule de cette colonne qui est une date entière (`12/03/1938`, `12-03-1938`, `12.03.1938`, `1938-03-12`, `12 mars 1938`) est masquée comme date
de naissance ; une cellule vide ou qui n'est pas une date (« inconnue ») est laissée. Une colonne « Date de visite », « Date d'entrée » ou « Date de péremption » n'est jamais
lue. Le même refus explicite que pour les noms s'applique (`TableauAmbiguException` si une rangée n'a pas le nombre de colonnes de l'en-tête). Tests d'abord (11 rouges sur 17) ;
6 contre-exemples intacts ; 3 896 textes de corpus : 0 changement ; banc inchangé octet pour octet ; 1302 tests ; coût linéaire sur 4 entrées jusqu'à 1,8 Mo (1,5 à 4,8 s).
**Analyse bénéfice / risque** : le bénéfice est la fermeture d'une fuite directe de la date de naissance complète ; le risque est un faux positif sur une colonne nommée
« Naissance » qui contiendrait une autre date (négligeable : une colonne de ce nom contient la naissance). **Non traité** : en-tête sur une autre ligne que la première
rangée, dates abrégées sur deux chiffres d'année dans une colonne sans contexte, colonnes de naissance dans une langue autre que le français ou l'anglais.

**Colonne de naissance après une ligne vide (P2-1692, P2-1728, P2-1772).** Une ligne vide au milieu d'une liste (`.xlsx`,
`.ods`, `.odt`, mesure P2-1649 : 300 dates sur 600 en clair sans refus) ne ferme plus la colonne de naissance : la suite est
lue tant que la ligne porte autant de cellules. Une case sans date (« NC », « inconnue », « ? », « 1950 », « voir dossier »),
une rangée à case vide, une ligne vide juste sous l'en-tête, une ligne de blancs ou jusqu'à quatre intertitres de suite
(80 caractères au plus) ne l'arrêtent plus ; une date suivie d'un renvoi (« * », « ° », « (1) ») est masquée. Une date entre guillemets sous un second en-tête qui porte un
chiffre peut être masquée comme une naissance. **Masqué à
tort possible** : un second tableau sans en-tête, de même largeur, avec des dates à la même place, y compris derrière un
titre (« Visites ») ; un second en-tête qui porte un chiffre sans commencer par « Date », ou qui a une case vide, colonne
finale comprise (« Référence;Objet;Livraison;Quai; ») ; une ligne « Besançon, 05/02/2026 » après un CSV à deux colonnes
(« Tours » ou « Laval » sont aussi des patronymes). **Restent en clair** : une suite d'une autre largeur, ou derrière une
phrase de plus de 40 caractères, une ligne de plus de 80 ou un cinquième intertitre ; après une ligne vide, tout ce qui suit
une rangée sans chiffre ni case vide dont la case de naissance porte un texte hors des mentions courantes (« non
retrouvée ») : elle est prise pour un en-tête ; l'année seule (« 1950 ») reste lisible.

**CSV à « ; » ou « , » coupé d'une ligne vide (P2-1749).** Les colonnes de noms et d'identifiants continuent après la ligne
vide quand la ligne suivante a autant de cellules et n'est pas un en-tête ; les dates entre guillemets aussi. Après une
ligne vide, aucun refus nouveau : ce qui ne prolonge pas la liste la termine. Une date entre guillemets sous un second en-tête qui porte un chiffre peut être masquée comme une naissance. **Masqué à tort possible** : un second tableau
de même largeur dont l'en-tête n'a aucun intitulé connu et porte un chiffre, ou suit une liste sans aucun chiffre ; une
ligne de même largeur sous une liste sans chiffre. **Restent en clair** : la suite après une rangée écrite avec un blanc
puis une minuscule (« quorvaux, julie ») ; une rangée sans chiffre ni case vide en tête de reprise, sous une liste à
chiffres ; une suite d'une autre largeur (une adresse citée qui contient une virgule, dans un CSV à « , », pour les dates).

**En-tête « Date de naissance » coupé sur deux lignes (P2-1391).** Dans une liste en PDF à colonne étroite, l'en-tête passe
à la ligne et aucune date de la colonne n'était lue (synthétique, 200 dates par forme : 26 en clair avec une colonne de
téléphone à côté, qui masquait les autres par hasard, 200 sans elle). Depuis P2-1391, « Date de⏎naissance » et
« Date⏎de naissance » sont lus quand la première moitié occupe une cellule entière et que la ligne suivante porte la
seconde : 0 en clair. Restent hors de cette lecture : une coupure au milieu d'un mot (« nais⏎sance »), un autre intitulé
coupé (« Né(e)⏎le »), un en-tête éclaté sur plus de deux moitiés, des colonnes séparées par des blancs et non par des
tabulations, barres, virgules ou points-virgules, et un tableau interrompu par une ligne vide.

**Colonne « Date » nue d'un tableau : en clair, par choix (P2-473, décision 90).** Une colonne intitulée seulement « Date »
(`Date⇥Acte` / `12/03/2026⇥Pansement`) n'est **pas** lue comme une date de naissance : c'est une date d'événement (visite, admission, rendez-vous, échéance), et les dates
d'événement sont **hors périmètre** (décision P2-07 n° 7), comme les colonnes « Date de visite », « Date d'entrée » ou « Date de péremption » de P2-78. Elle reste donc **en
clair** dans le texte que reçoit le LLM. **Mesure (P2-470, rejouée pour P2-473, graine 42)** : 300 phrases synthétiques d'un CSV à colonne « Date » nue, une date plausible chacune,
**300 sur 300 en clair (100 %, IC95 % 98,7 à 100)**. Chemin mesuré : `Ecluse.redact`, donc le texte masqué que reçoit le LLM, **sur du texte brut** (CSV passé tel quel, ni
`ecluse_ingest` ni le chemin tableau). Le même 100 % vaut pour les événements de soin, les dates administratives et la date seule ; la naissance explicite (« née le ») est à
0 % en clair. Les intervalles ne décrivent que le tirage des dates sur 4 à 6 gabarits écrits par l'agent : ils ne couvrent pas la diversité des documents réels.
**Chemin fichier (P2-479)** : CSV, TSV et HTML sont lus comme du texte brut, donc le chiffre ci-dessus vaut pour eux. En CSV, TSV et DOCX,
94,2 % des dates d'une colonne nue sont entièrement en clair ; pour les autres, un téléphone à dix chiffres lu à cheval sur deux lignes en masque une partie : voir
[fusions des 9 et 10 décembre](#fusions-des-9-et-10-décembre-2026--ce-qui-reste-en-clair-p2-491-décision-95).
**Limite, surtout pour les petites structures** : une date d'entrée, d'admission, de sortie ou de rendez-vous n'identifie pas une personne seule, mais **dans une structure
de quelques dizaines de personnes** (un établissement, une équipe, un atelier), elle peut suffire à la retrouver, seule ou recoupée avec une fonction, un lieu ou un âge, y compris
quand le nom est masqué. **Écluse ne promet donc pas que les dates d'événement sont protégées** : le rapport de risque ne les compte pas non plus ([§ 7](#7-estimation-de-ré-identification-ecluse_reid-ecluse_reference)). **Pas de réglage
aujourd'hui** : une option qui masquerait ou généraliserait les dates d'événements n'est ajoutée **que si un client la demande**, avec sa mesure avant/après et son coût en
lisibilité (un planning sans date n'a plus de sens pour le LLM).

**Deux signataires sur une ligne (P2-1320).** Une ligne faite seulement de « X. Patronyme » séparés par un tiret,
« / », « , » ou « ; » (libellé « Signatures : » ou « Signé : » facultatif) masque chaque signataire. **Non traité** :
« et » entre les deux, une qualité « (avocat) », une ville ou une date sur la même ligne. Un intertitre hors du
vocabulaire (« B. Méthode ») est masqué, comme déjà quand il est seul sur sa ligne.

**Signature avec initiale, nom de naissance « (ex-X) » (P2-81).** Deux fuites sûres signalées par la relecture indépendante (« sage » n° 1), reproduites avant correction : (1) la
signature « N. Haddad » (ou « Haddad N. ») derrière une formule de clôture laissait le nom en clair, l'initiale empêchant la règle de P2-54 ; (2) « Mme Roux (ex-Garnier) » masquait
« Roux » et laissait « Garnier », nom de naissance, un identifiant fort. **Maintenant** : la ligne qui suit une formule de clôture accepte de une à deux initiales devant le nom, ou
une initiale derrière (« A. B. Quenelle », « J.-P. Zxqvlorn », « Haddad N. ») ; « (ex-Garnier) », **entre parenthèses seulement**, est traité comme « née Garnier ». Hors parenthèses,
« ex-patient », « ex-fumeur », « l'ex-Yougoslavie » ne sont jamais des noms ; « Mme Roux, ex-Garnier » (sans parenthèses) reste non traité, volontairement. Tests d'abord (6 rouges sur 11) ;
contre-exemples intacts ; 3 896 textes de corpus : 0 changement ; banc inchangé octet pour octet ; 1359 tests ; coût linéaire sur 4 entrées jusqu'à 1,6 Mo (2,3 à 19 s : 100 ms par millier
de « Van Der » sur une même ligne, linéaire de 25 000 à 100 000 répétitions). **Analyse bénéfice / risque** : bénéfice direct (nom de soignant, nom de naissance) ; risque d'un faux
positif sur « (ex-Marseille) », parenthèse rare, jugé acceptable.

### 5.3 Cohérence des pseudonymes et fidélité de la restauration

Deux mentions reconnues comme la même personne reçoivent le **même numéro**,
pour que le LLM ne croie pas à deux personnes distinctes. Cas couverts :

- ordre nom/prénom inversé (« Dubreuil Thomas » / « Thomas Dubreuil ») ;
- nom de famille seul après une présentation complète (« Dr Costa » après
  « Dr Nadia Costa ») ;
- initiale + nom (« S. Reynaud » après « Mme Sandra Reynaud ») ;
- prénom seul après une mention complète.

**Format de jeton (P2-400, décisions 59 et 60, `agent/specs/P2-399.md`).** La
première écriture d'une personne reçoit `[NOM_1]` ; une écriture **distincte**
de la même personne reçoit `[NOM_1.2]`, la suivante `[NOM_1.3]`. Une écriture
est la suite exacte de caractères détectée (casse, blancs et ponctuation
compris) : « VERDIER » puis « Verdier » donnent deux jetons. Un jeton n'a
qu'une valeur : la restauration est exacte, y compris l'ordre nom/prénom, la
civilité masquée avec le nom et la casse. Seul le type `nom` a des variantes ;
`length` d'une table compte les variantes. **L'harmonisation sur la forme la
plus complète n'existe plus** (elle faisait restaurer « Dr Costa » en « Nadia
Costa »).

**Variante inconnue.** Si le LLM écrit `[NOM_1.3]` alors que la table n'a pas ce
jeton mais a `[NOM_1]`, il est remplacé par l'écriture principale (celle de
`[NOM_1]`) et **signalé** (`JetonNonRestaure.parRepli`). Sans `[NOM_1]` dans la
table, le jeton reste dans le texte et est signalé comme tout jeton inconnu. Un
espace autour du point (`[NOM_1. 2]`) n'est pas toléré : le jeton reste et est
signalé. Un LLM qui supprime ou déforme le point (`[NOM_12]`, `[NOM_1,2]`) produit
un jeton inconnu, jamais une autre valeur devinée. Le comportement avec un vrai
LLM n'est pas mesuré par le dépôt (protocole du § 5 de la spec, à exécuter par le
mainteneur).

**Deux personnes, un patronyme.** Deux civilités de sexe différent
(« M. Jean Dupont », « Mme Dupont ») ne sont jamais fusionnées : un couple
garde deux numéros. Deux personnes **de même sexe** (ou sans civilité) qui
partagent un patronyme sont en revanche fusionnées (« M. Jean Dupont » et
« M. Dupont » peuvent désigner deux frères) : mieux vaut un numéro partagé
qu'un patronyme en clair. **Limite de lecture** : la restauration reste exacte
(chaque écriture a son jeton, `[NOM_1]` et `[NOM_1.2]`), mais le LLM voit le
même numéro et croit à une seule personne. P2-401 réduit le cas « NOM, Prénom »
suivi d'un verbe ; le reste est assumé.

**Segments identiques (P2-1563).** Une mention qui répète exactement les mots
d'une identité la rejoint, même si d'autres identités partielles la recoupent
(« Julie », « M. Zorbel », puis deux fois « Julie Zorbel » : un seul numéro pour
les deux dernières). Avant, chacune recevait un numéro neuf. Deux conséquences
restent : deux personnes écrites avec les mêmes mots (même sexe ou sans
civilité) partagent ce numéro ; « Julie », « M. Zorbel » et « Julie Zorbel »
gardent trois numéros.

Le texte restauré est donc octet-pour-octet identique à l'original pour les
noms, **hors dossier** comme dans un dossier (voir ci-dessous).

**La table de correspondance : opaque, non chiffrée, non conservée (P2-193).**
`RedactResult.mapping` est une `TableDeCorrespondance` (plus un
`Map<String, String>`) : `print`, interpolation, message d'exception ou
`toString` ne montrent que le nombre de jetons, `jsonEncode` la refuse, elle n'a
pas d'`==`, et `vider()` en efface le contenu. Ce que cela **ne** fait **pas** :
elle n'est **pas chiffrée**, et il n'y a rien à chiffrer au repos puisque rien
n'est écrit sur disque ni conservé (ni la table, ni le dossier, § ci-dessous) ;
chiffrer une structure en mémoire ne protégerait pas de quelqu'un qui lit la
mémoire du processus (décision du 15 novembre, `DECISIONS.md`). L'opacité
protège de l'affichage accidentel, pas d'un appelant qui lit volontairement
`entrees` ou `[]`. Rupture d'API assumée en 0.2.0 : `Ecluse.restore` et
`restoreAvecRapport` exigent le nouveau type ; une table construite à la main
passe par `TableDeCorrespondance.depuis(carte)`. La recopie de la carte
laisse la carte d'origine en clair chez l'appelant qui la possédait.

**Entre plusieurs documents (dossier).** Sans `Dossier`, chaque appel repart de
`[NOM_1]` : la même personne reçoit des jetons différents d'un document à
l'autre et deux personnes peuvent recevoir le même jeton. Avec
`Ecluse.redact(texte, dossier: d)`, l'état est conservé **en mémoire
seulement** (jamais sérialisé ; perdu au redémarrage ; un dossier fermé refuse
de masquer et de restaurer). Règle de noms entre documents (décision N1) :
seule une identité **complète** identique (au moins deux segments) garde son
jeton ; une mention partielle (« Mme Verdier » après « Mme Sophie Verdier »)
reçoit un **nouveau** jeton, car la fusion par patronyme entre documents
exposerait à de fausses fusions sans qu'on puisse les mesurer. Conséquence
assumée mais coûteuse : le LLM voit deux personnes là où il n'y en a qu'une.

**Un seul mot change toujours de numéro (P2-1170, P2-1192).** « M. Quorvaux. »
puis « M. Quorvaux. » dans la pièce suivante donne `[NOM_1]` puis `[NOM_2]` :
une identité d'un seul mot, civilité écartée, n'est jamais rejointe d'une pièce
à l'autre. Sur 200 dossiers inventés (graine 1170, casse ordinaire) qui
écrivent la même personne sous des formes variées, elle garde son numéro 59
fois : seulement quand les deux pièces portent prénom et nom (59 sur 65) ;
cinq pièces qui écrivent « M. X » donnent cinq numéros
(200 dossiers sur 200). Programme et commande : `agent/specs/P2-1170.md` § 2
et § 7.

Sur les corpus de dossiers (400 documents demandés, graines 42 puis 7, ligne
« nom » du scoreur, identités citées au moins deux fois) :

| Corpus | un seul jeton (N1 comme N2) | un seul numéro, N1 | un seul numéro, N2 |
|---|---:|---:|---:|
| réaliste | 9 / 161 ; 8 / 168 | 28 / 161 ; 31 / 168 | 161 / 161 ; 168 / 168 |
| adversarial | 25 / 128 ; 23 / 119 | 36 / 128 ; 40 / 119 | 100 / 128 ; 90 / 119 |
| témoin | 0 / 129 ; 0 / 137 | 0 / 129 ; 0 / 137 | 129 / 129 ; 137 / 137 |

Au jeton exact, `[NOM_1]` et `[NOM_1.2]` comptent pour deux : c'est la colonne
« numéro » qui dit ce que le LLM peut suivre. Aucune restauration non identique
sur ces douze passages ; 3 fausses fusions sur 664 jetons de document
(adversarial, graine 7, N1), aucune ailleurs. Commandes, pour chaque graine et
chaque corpus (`--regle=n2` pour N2, `<dossier>` existant) :

```bash
python3 bench/generate_corpus_dossiers.py --n 400 --seed 42 --out-dir <dossier>
cd packages/ecluse_redact && dart run bin/run_dossiers_bench.dart \
  <dossier>/corpus_dossiers_realiste.jsonl <dossier>/pred.jsonl --dossier
python3 ../../bench/score_dossiers.py \
  --corpus <dossier>/corpus_dossiers_realiste.jsonl --pred <dossier>/pred.jsonl
```

Mesure sur les corpus synthétiques de dossiers (P2-06) : les collisions
disparaissent (réaliste 16–17 % → 0 %), mais la cohérence des noms baisse
(réaliste 63 % → 44–46 %) car l'ancienne valeur tenait en partie à la
coïncidence de la numérotation.
**N2 à la demande.** `Dossier(regle: RegleNoms.inclusion)` applique entre
documents la règle d'inclusion d'un document : une mention partielle rejoint
l'unique identité qu'elle recoupe, avec les mêmes garde-fous (civilités de sexe
différent, plusieurs identités possibles → nouveau jeton). Mesure sur les
corpus synthétiques de dossiers (P2-13, 400 documents, graines 42 et 7) :
cohérence des noms 100 % (réaliste, témoin) et 83–88 % (adversarial) contre
44–46 %, 0 % et 28–34 % avec N1 ; aucune collision ni fausse fusion mesurée ;
mais, au moment de la mesure, **restaurations non identiques** 25 % (réaliste),
40–42 % (adversarial) et 78 % (témoin) contre 0 %, 9–13 % et 0 % avec N1, car un
jeton ne restituait qu'une graphie : « Mme Verdier » était restaurée « Mme Sophie
Verdier ». **Ces trois chiffres sont d'avant P2-400 et n'ont pas été rejoués** :
depuis P2-400, « Mme Verdier » reçoit la variante `[NOM_1.2]` et se restaure à
l'identique (sonde du 18 décembre 2026, `RegleNoms.inclusion`, 6 textes sur 6
restaurés à l'identique). Les chiffres de cohérence des noms ci-dessus restent ceux
de la mesure d'origine. Le corpus
ne contient pas de vrais homonymes inconnus du dossier ; le risque de fausse
fusion entre documents, non mesuré hors ce corpus, reste entier.
**Le risque de N2 est mesuré sur une grille construite pour lui** (P2-1170 § 3,
graine 1170) : deux personnes différentes de même patronyme reçoivent le même
numéro 75 fois sur 200 en casse ordinaire et en minuscules, 10 sur 200 en
capitales (N1 : 0). Ce sont « M. N » puis « M. N », « M. Paul N » puis « M. N »
et « M. N » puis « M. Marc N » : quand la civilité ou les deux prénoms
diffèrent, N2 les sépare.
Un **passage du texte qui a la forme d'un jeton** (`[NOM_1]`, `[NOM_1.2]`,
`[ADRESSE_1.2]`, `[ nom_1 ]`…, tous types, avec la tolérance de la restauration) est
protégé dès `redact` (P2-400, reprise 1) : il reçoit un jeton neuf `[LITTERAL_n]`
dont la valeur est le passage lui-même, jamais confondu avec un jeton émis, et la
restauration le rend à l'octet près (`Ecluse.redact`, `Dossier`, `SasSession`). Le
passage n'est pas une donnée personnelle : ce masquage en plus est accepté, et un
avertissement en donne le nombre, jamais la valeur. **Reste** : un passage de forme
jeton qui fait **partie de la valeur** d'une entité masquée (un mot de passe contenant
`[NOM_1]`) ne peut pas être remplacé à part ; la numérotation évite alors son numéro, et,
dans un dossier, un avertissement signale le jeton déjà attribué. Le rapport
`restoreAvecRapport` signale un littéral restauré comme un jeton resté dans le texte
(fausse alerte sans conséquence sur le texte rendu). Le dossier ne protège
pas du contenu en clair, des quasi-identifiants ni des métadonnées de requête,
et la menace de recoupement entre dossiers (T1) reste une hypothèse non
confirmée : le cloisonnement retenu (C0) ne rend pas les numérotations
indistinguables.

**Jeton déformé par le LLM à la restauration (P2-31).** Sonde de 17 déformations d'un jeton
(`[NOM_1]`) dans une réponse : 8 étaient restaurées avant P2-31 (jeton exact, casse, espaces,
sans soulignement, gras, point final, possessif, code en ligne). Non restaurées, donc laissées
telles quelles dans la réponse : l'échappement Markdown (`\[NOM\_1\]`, très courant quand
le LLM répond en Markdown), les crochets échappés seuls, les jetons sans crochets, entre
parenthèses, accolades, chevrons ou guillemets, le tiret à la place du soulignement et les
crochets pleine chasse. Depuis P2-31, l'échappement Markdown (barre oblique inversée devant un
crochet ou un soulignement) est restauré : 2 formes de plus de la sonde (l'échappement
complet et les crochets échappés seuls), soit 10 sur 17 (mesuré). Le reste
n'est **volontairement pas** restauré : changer les délimiteurs ou deviner un jeton sans
crochets exposerait à restaurer la mauvaise valeur ; un jeton non restauré reste visible dans
la réponse plutôt que remplacé à tort. Le numéro reste exact : `\[NOM\_10\]` ne restaure
jamais `[NOM_1]`. Effet de bord de P2-31, **corrigé en P2-72** : une barre oblique
inversée placée devant un jeton exact était consommée avec lui (voir P2-72).

**Fonction courte avalée dans le nom, ligne de planning (P2-186, corrigé).**
Dans une ligne de planning relue sans séparateurs (texte issu d'un tableau à
barres disparues, ex. OCR), une fonction courte en capitales collée au
prénom (« LEFÈVRE Olivier AS 02 61 91 76 57 ») pouvait être avalée dans
l'étendue du nom : la règle bidirectionnelle prénom connu / mot capitalisé
adjacent ne distinguait pas une fonction d'un patronyme. Deux mentions de la
même personne avec une fonction différente d'une ligne à l'autre (« ASH »
puis « AS ») recevaient alors des valeurs différentes, fusionnées en une
seule identité par inclusion de segments ; la restauration réinjectait la
forme la plus longue sur la mention qui n'avait jamais perdu sa fonction —
**troisième cas** de restauration non octet-pour-octet, celui-ci une
véritable rupture (du texte apparaissait en double : « LEFÈVRE Olivier AS
ASH »), pas seulement une harmonisation de graphie. Corrigé en ajoutant `AS`
et `ASD` à la liste des sigles exclus de `NameDetector` (qui protégeait déjà
`ASH`, `AMP`, `IDE`). **Limite résiduelle** : la liste reste fermée — une
fonction courte en capitales absente d'elle (variante locale non vue,
nouvelle abréviation de poste) est encore avalée dans l'étendue du nom : la
fonction part dans le jeton, sans fuite d'un nom (sur-masquage de la fonction,
parfois une variante `[NOM_1.2]` pour la même personne). **Depuis P2-400, ce
défaut ne fausse plus la restauration** : chaque écriture a son jeton, le texte
ne se double plus, et la restauration est exacte (sondes du 18 décembre 2026,
`Ecluse.redact` : « LEFÈVRE Olivier ES 02 61 91 76 57 » et la même ligne avec « EJE »
donnent `[NOM_1] [TELEPHONE_1]` ; « ASH » puis « ES » sur deux lignes donnent
`[NOM_1] ASH [TELEPHONE_1]` puis `[NOM_1.2] [TELEPHONE_1]` ; restauration identique
dans les quatre cas). Aucune règle générale (longueur du mot, présence d'un
nombre juste après) n'a été retenue pour ne pas élargir à l'aveugle le risque de
perdre un vrai patronyme court.

### 5.4 Portée du rattrapage des mentions partielles

Les mentions partielles sont rattrapées **uniquement via un patronyme établi
dans le document courant** — jamais de liste externe, jamais
d'apprentissage ; seule exception, la liste que l'application donne elle-même au
`Dossier` (P2-243, § 8). Limites de cette approche :

- Le patronyme n'est extrait que de mentions **certaines** (civilité, ou
  couple prénom + nom d'au plus deux mots) ; jamais d'une mention déjà
  incertaine.
- Le rattrapage n'apparie un patronyme qu'avec le mot capitalisé qui le
  **suit**, jamais celui qui le précède — pour limiter le risque de faux
  positif en début de phrase. Un prénom hors gazetteer précédant un
  patronyme connu n'est donc pas rattrapé.
- **Homonymie non résolue** : si le même patronyme a été établi pour deux
  personnes distinctes dans le document, une mention partielle ultérieure
  ne fusionne avec aucune des deux. Elle est masquée, mais reçoit un jeton
  à part — pas de fuite, pas de rattachement non plus.
- **Un nom déjà masqué, récrit tout en minuscules** (P2-1279) : « quorvaux va
  mieux » après « Mme Julie Quorvaux » est masqué dans le même texte et dans la
  session du sas (le `Dossier` le faisait déjà). Mesure : `Ecluse.redact` et
  `SasSession.redact`, 200 noms inventés et 200 noms de l'Insee, 4 reprises
  chacun ; avant, 232 et 244 reprises sur 800 en clair dans un même texte, 800
  et 800 dans le sas ; après, 0 et 14, 0 et 38. Restent en clair :
  - un nom qui se lit aussi comme un mot (« petit », « blanc », « pierre »)
    hors civilité et hors des verbes de personne de la liste (« prévenir
    petit »), dans un même texte ; la session du sas le masque depuis P2-1605 ;
  - un nom connu seulement par un métier, une parenté, une donnée ou un tableau
    (repris avec sa capitale seulement) ;
  - un nom récrit sans ses accents (« lefevre » après « Lefèvre »), ou collé à
    un point ou à un trait d'union.
  La liste des noms qui sont aussi des mots est fermée et écrite à la main : un
  mot qui y manque (« lever » y manquait au premier essai) est masqué dans les
  phrases ordinaires. Le `Dossier` de la bibliothèque, lui, masquait et masque
  encore « un petit pain » après « Mme Petit » ; le sas fait de même depuis
  P2-1605.
- **Particule + Nom d'une personne déjà masquée** (P2-1639) : « de la Tour a
  mal dormi » ou « DE LA TOUR » après « Mme Jeanne de la Tour » est masqué
  (de, du, de la, des, le, la, van, von, ben, el ; même texte et `Dossier`).
  Mesure (`bench/mesure_particules_minuscules.dart`, chemin `dossier`) : 163 à
  180 noms sur 200 en clair avant pour de, du, de la, des, ben ; 0 après ;
  témoins inchangés (28 sur 200). **Restent en clair** : le nom écrit en
  minuscules après la particule, le nom sans sa particule, les particules
  élidées (« d' »), une personne masquée sous « Nom Prénom » seulement.
  **Masqués à tort** : le même mot à majuscule derrière la même particule
  (« LA ROCHE est glissante » après « Mme La Roche »).
- **« Salle⇥Fournisseur »** (P2-1693) : « Salle » et l'intitulé qui la suit ne
  sont lus comme deux colonnes que sur une ligne d'en-tête : au moins trois cases
  séparées par des tabulations, la première « Référence » ou « Désignation »,
  toutes parmi « Référence », « Désignation »,
  « Date de contrôle », « Livré le », « Échéance », « Salle », « Fournisseur ».
  **Reste masqué à tort** : « Salle⇥Fournisseur » seul, tout autre en-tête, les
  mêmes mots séparés par une espace, ou « Salle » seule sur sa ligne (c'est aussi
  la forme d'une liste d'un nom par ligne).
- Un patronyme coïncidant avec un mot du quotidien (au-delà des sigles et
  médicaments déjà exclus) pourrait, en théorie, déclencher un rattrapage à
  tort. Aucune liste ne peut garantir une couverture exhaustive.
- **Un nom masqué sous un en-tête de tableau établit son patronyme pour le même
  document** (P2-845) : « Vu Allard hier. » après un tableau « Nom » / « Prénom » reste en
  clair dans **0 document sur 200** en `.txt`, `.csv` et `.xlsx`, avec ou sans `Dossier`
  (188 à 189 sur 200 avant). Mesure : `Ecluse.redact`, noms inventés absents du détecteur,
  200 documents par ligne (`agent/specs/P2-830.md`), rejouée sur `main` à `52eb414`.
  Restent en clair :
  - avec le nom et le prénom dans une même case (« Nom Prénom »), le nom seul repris plus
    loin : **6,5 à 13,5 %** selon le format, inchangé ;
  - après « Solène Allard est venue. » ou « Josiane Allard est venue. » en prose, le nom
    seul : 27 des 29 documents portant ces deux prénoms (0 des 171 autres), inchangé ;
  - dans le **document suivant** du même `Dossier`, depuis P2-1242 : seulement le nom écrit
    tout en minuscules (« malvaux a bien dormi »), ou un mot courant ;
  - « Vasseur » seul après « Dupré-Vasseur » dans le tableau, un nom écrit avec « œ »
    (« Lebœuf ») et un patronyme qui est aussi un mot de document (« Compte »).
- **Une colonne « Nom » qui ne contient pas des personnes fait masquer ses mots partout**
  (P2-845 ; à corriger ou retirer après P2-902). « Gants » sous « Nom » fait lire « Mettre
  des [NOM_1.2] avant la toilette. » ; de même pour un médicament, un établissement ou une
  étiquette reprise plus loin. La sonde de la PR #1363 compte 160 phrases sur 160 touchées
  avec 40 mots d'usage hors des listes d'exclusion (chiffre du rapport, non rejoué ici). Même
  avec une colonne de personnes, « née », « épouse » ou « veuve » écrits dans la case sont
  ensuite masqués dans tout le document (« La courbe [NOM_2] la forme du dos. »). Ce ne sont
  pas des fuites ; l'IA reçoit un jeton à la place du mot.

**Prénom absent de la liste écrite (mesure P2-847, à retirer après P2-877 à
P2-879).** La liste écrite à la main ne contient pas, par exemple, « Solène » ni
« Josiane » : 22 716 des 24 762 prénoms d'effectif INSEE d'au moins 20 n'y sont pas
(22,7 % des naissances de 1900 à 2025, ce qui n'est pas la part des patients).
Mesuré par `Ecluse.redact` sur des phrases synthétiques, 300 prénoms de cette
catégorie (graine 42), un seul patronyme (« Allard »), un seul gabarit de phrase :

- à la date de P2-847, « Vu Allard hier. » restait en clair après « Solène Allard est
  venue. » dans 299 cas sur 300. L'exemple est aujourd'hui masqué
  (`[NOM_1] est venue. Vu [NOM_1.2] hier.`), et « Allard » reste en clair dans **0 cas sur 300** ;
- « Allard Solène » sort `Allard [NOM_1]` : « Allard » reste **en clair dans 283 cas sur 300**.
  « ALLARD Solène » est masqué (`[NOM_1]`) ; sur 300 prénoms, « ALLARD » reste en clair **1 fois**
  (à la date de P2-847, ces deux formes : 300 sur 300). Rejeu du 26 décembre 2026 : 300 prénoms d'effectif
  d'au moins 20 absents de `french_first_names.dart`, graine 42, ce n'est pas le tirage de P2-847 ;
- un patronyme en « é » n'est plus pris pour un participe dans les formes essayées :
  « Solène Dupré attend. » et « Josiane Carré attend. » sont masqués (0 en clair sur 40
  phrases, 2 prénoms, 10 patronymes, 2 gabarits, 25 décembre 2026). En capitales ou en
  minuscules, « SOLÈNE DUPRÉ » et « solène dupré est venue. » restent en clair.

Avec une civilité (« Mme Josiane Allard »), le nom est masqué et rattrapé plus loin.
Ce sont des taux de phrases construites, pas des fréquences réelles.

**Patronyme seul : ce qui est couvert (P2-14).** Mesure sur les corpus
synthétiques de `bench/` (400 documents, graines 42 et 7) :

- *Après une mention complète du même document* : 100 % détecté (inchangé).
- *Dans un document ultérieur d'un dossier* : **2 à 6 % avant, 100 % après**.
  Les patronymes établis par une mention certaine (civilité ou titre, ou couple
  prénom + nom dont un seul mot est un prénom connu) des documents précédents
  d'un `Dossier` amorcent la deuxième passe de `NameDetector`. Jamais de liste
  externe : seul ce que l'application a déjà fait établir par le dossier. Sans
  `Dossier`, rien ne change. Des détecteurs fournis par l'appelant ne sont pas
  modifiés.
- *En première mention, sans ancrage* : **non couvert** (2 à 5 %, et seulement
  des patronymes qui sont aussi des prénoms du gazetteer). La seule règle sans
  liste ni NER testée, « tout mot capitalisé hors début de phrase est un nom »,
  touche 76 à 78 % des documents du témoin flou (budget : 1 %) : impossible
  sans NER ni liste.
- *Derrière une tournure de personne (P2-220)* : « le dossier de X », « à la
  demande de X », « l'entretien avec X » et « X a confirmé » masquent le mot
  capitalisé, avec ou sans dossier (patronyme seul : 112 manqués sur 116 avant,
  4 après, corpus de dossiers réaliste, `Ecluse.redact` document par document).
  **Coût, mesuré sur le témoin de P2-218 (400 phrases sans nom de personne) :
  80 phrases sur 400 (20 %) masquées à tort, alors que la fiche en tolérait 1 %.**
  Toutes sont un nom commun écrit avec une majuscule derrière la tournure (« le
  dossier de Presse », « Succès a confirmé »). Les mots de rôle et de parenté
  (« Madame a confirmé », « l'entretien avec Mère », « le dossier de Tuteur »)
  sont, depuis P2-227, en clair (96 sur 96 masqués à tort au témoin de P2-226
  avant, 0 après) : liste fermée de civilités, de parenté et de fonctions
  soignantes et sociales, plus les terminaisons de métier (« -thérapeute »,
  « -logue », « -iatre », « -phoniste », « -pédiste »). Un rôle hors des deux
  (« Aidant », « Veuve », « Concierge ») reste masqué ; un mot de rôle suivi
  d'un nom (« Tante Quenelle ») laisse le rôle en clair et masque le nom ; un
  patronyme identique à un mot de la liste n'est plus rattrapé par la tournure
  seule (« Parent », « Cousin » et « Neveu » en sont exclus pour cette raison).
  Les organismes de la liste
  fermée de P2-229 (« France Travail », « Emmaüs », « Assurance Maladie », les
  sigles CAF, CPAM, URSSAF, MSA…) sont en clair derrière ces tournures (86 sur
  96 masqués à tort au témoin de P2-226 avant, 43 après) ; les **marques
  commerciales** (« Doctolib », « SNCF », « Amazon »…) et tout organisme hors
  liste restent masqués, dans le doute. Un organisme suivi d'un nom (« Emmaüs
  Quenelle ») masque le nom.
  Pour les autres mots : sans dictionnaire, rien ne le
  distingue d'un patronyme. Minuscule (« dossier de presse »), organisme précédé
  de son article (« de la Mairie », « La Mairie a confirmé ») et mots neutres ne
  sont pas masqués. Une commune de **100 000 habitants et plus** (table
  `communes_grandes.dart` générée du référentiel, 58 noms, les communes sans
  population renseignée comprises : Paris, Lyon, Marseille, Mayotte) n'est
  écartée qu'après « à la demande de » (« à la demande de Paris » reste en clair,
  P2-228 ; le seuil était de 10 000 habitants, relevé par P2-239 sur décision du
  mainteneur du 20 novembre). Derrière les trois autres tournures, elle est
  masquée comme un nom, dans le doute : **coût mesuré, 60 phrases `lieu` sur 100
  du témoin de P2-218 masquées à tort** (toutes celles de ces trois tournures :
  « le dossier de Besançon », « Paris a confirmé »), plus une marque qui est aussi
  une commune (« Orange »). **Coût assumé du seuil de 100 000** : une ville de
  10 000 à 100 000 habitants est masquée derrière « à la demande de » (« à la
  demande de Vesoul » : 60 sur 60 au témoin de P2-238, 20 par tranche de
  population ; il ne contient aucune personne, c'est de la lisibilité perdue, pas
  une fuite). En échange, un patronyme qui est aussi le nom d'une commune de
  10 000 à 100 000 habitants (« à la demande de Gaillard ») est masqué : la
  fuite connue de P2-228 (24 sur 24 au témoin de P2-226 pour cette tournure) est
  supprimée. Reste en clair, et c'est alors le même défaut en sens inverse, le
  patronyme qui est aussi une commune de **100 000 habitants et plus** (« à la
  demande de Rouen » : lu comme un lieu) ; le témoin de P2-226 n'en contient pas.
  Un petit nom de commune (« Quingey »)
  est masqué, dans le doute. Un couple
  « Prénom inconnu Nom a confirmé » reste en clair (le mot capitalisé devant le
  sujet écarte la règle : « France Travail a confirmé » en est la raison) ; devant
  « dossier de », le couple de deux mots est masqué. « Le Gall a confirmé » n'est
  pas lu (article capitalisé en tête, comme « La Mairie »).
- *Coût du rattrapage par le dossier* : un mot courant égal au patronyme établi
  est masqué (« Petit déjeuner » avec un patient nommé Petit : 100 % des 265 et 266
  documents de leurre des deux graines, par construction). Sur les corpus de
  dossiers dont toutes les personnes sont annotées, aucune détection hors
  annotation, avant comme après (0 sur environ 480 à 620 détections par corpus). La
  fréquence réelle de ce cas n'est pas mesurée.
- Le jeton d'un patronyme seul d'un autre document est séparé en N1 (nouvelle
  mention partielle) et fusionné en N2 (voir § 5.3).

#### Coûts acceptés des numéros relus comme après un OCR (P2-826, P2-837)

Écluse relit « O » comme 0 et « l » ou « I » comme 1 pour masquer des numéros abîmés.
Ces lettres existent aussi dans un texte normal : il arrive donc qu'un mot ou des
nombres soient masqués **en trop**. Ce ne sont pas des fuites ; l'IA reçoit un jeton
à la place de l'information. La correction (P2-846) est reportée (décision 244). Les taux ci-dessous viennent
de phrases synthétiques écrites pour provoquer le cas (chemin `Ecluse.redact`) : ils
ne disent pas à quelle fréquence il survient dans de vrais documents.

- **« Il » et « l' » masqués, sans aucune erreur d'OCR** : après un numéro
  étranger (Luxembourg, Allemagne, Italie ; Belgique et Algérie pour « l' »
  seulement), « Tél +352 26 12 34 Il rappellera » devient « Tél [TELEPHONE_1]
  [TELEPHONE_2] rappellera » ; après « né le » suivi d'un jour et d'un mois sans
  année, « Il » est pris pour l'année. Mesure : 22 phrases sur 32 de cette
  famille, et 6 témoins sur 12 (sonde de la PR #1327).
- **Séries de mesures de soin et listes de chambres** lues avec une lettre d'OCR,
  en partie masquées comme numéro FINESS : sept glycémies à la suite, 18,4 % des
  textes avec une valeur abîmée et 40,8 % quand toutes le sont ; six numéros de
  chambre, 19,8 % et 33,0 % (1 000 textes par ligne, sonde de la PR #1342).
- **Même sans OCR** : « Annexe III 988 440 pages » devient « Annexe [FINESS_1]
  pages » (106 textes sur 1 000, soit 10,6 %, même sonde).

### 5.5 Coût d'un dossier volumineux

Mesure du 26 octobre 2026 (machine de développement, textes synthétiques courts,
environ trois jetons par document ; mesure unique, sans répétition ni intervalle de
confiance). Avant P2-25, le temps d'un appel `Ecluse.redact` dans un même `Dossier`
croissait plus vite que linéairement avec le nombre de documents déjà masqués :
environ 1 ms après 100 documents, 3 ms après 500, 9 ms après 1 000 et 53 ms après
2 000. Cause isolée par un sondage : la recherche des jetons déjà attribués écrits en
clair dans le texte compilait un motif par jeton et par appel (environ 38 ms sur 53
à 2 000 documents).

P2-25 ne cherche ces jetons que dans les segments `[...]` du texte (un motif de jeton
ne peut pas se trouver ailleurs) et garde les motifs compilés. Résultat identique
(test d'équivalence à l'ancienne définition, 13 variantes et 300 textes aléatoires,
graine 42 ; prédictions du banc dossiers inchangées octet pour octet). Après : 0,3 ms
par appel à 2 000 documents pour un texte sans crochet, 3,3 ms pour un texte qui en
contient un. `Apercu.risque`, qui copie l'état du dossier, coûte environ 3 ms à
100 documents, 6 ms à 1 000 et 105 ms à 5 000 (copie de l'état, non optimisée).

**Mot courant capitalisé après « avec » ou un mot du récit : masqué à tort, accepté (P2-545, #924, décision 114).**
Forme : « avec », « puis », « ensuite », « aussi » ou « enfin », puis un seul mot qui commence par une majuscule suivie de
minuscules. Ce mot est masqué comme nom, y compris quand c'est un mot d'usage (« Elle est venue avec Patience » :
`Patience` part sous un jeton `[NOM`). Cause : rien ne distingue « avec Patience » de « avec Ferrandou » (même gabarit,
même casse) ; sans cette règle, 79/80 noms isolés restaient en clair (P2-543). Principe 0 : une fuite de nom pèse plus
qu'un sur-masquage. Écartés : jours et mois, sigles, types d'établissement, grandes communes, particules, mots des
listes d'exclusion (verbes conjugués, statuts, mots de rôle…). Hors de la règle : le mot écrit en minuscules (« avec
ferrandou » reste en clair, 80/80 en minuscules) ou en capitales. Sur les 80 textes « mots d'usage » du corpus de P2-543
(chemin `Ecluse.redact`, graine 42), 80/80 sont masqués à tort ; le chiffre dit ces 20 mots et ce gabarit, pas le français.

### Formes encore en clair, mesurées le 22 décembre 2026 (P2-905)

Toutes les mesures de cette section passent par `Ecluse.redact` sans option, **ce que reçoit le LLM**. Elles ont été
rejouées sur `main` à `52eb414`, avec les mêmes nombres que les rapports cités. Ce sont des **taux de phrases
construites**, choisies pour chercher des défauts : ce ne sont pas des fréquences réelles. Chaque forme tient dans un
paragraphe, à retirer ou corriger quand la tâche citée est fusionnée et la mesure rejouée.

#### Noms (`agent/specs/P2-891.md` § 4)

Dix noms synthétiques par forme, un seul gabarit par forme : un ordre de grandeur, pas un taux.

**Étiquette « Nom : » seule (P2-899) et métier (P2-901), corrigés.** Rejoué le 23 décembre 2026 :
« Nom : Quenelle » suivi de « Service : gériatrie », et « L'infirmière Quenelle a fait le pansement. », patronyme en
clair **0 / 10** chacun (avant : 10 / 10). Le prix est écrit plus bas, dans
[Masquages à tort acceptés](#masquages-à-tort-acceptés-par-la-décision-255-p2-933).

**Initiale et patronyme (P2-900, P2-957), corrigés en partie.** Rejoué le 23 décembre 2026 sur `main` (`61afc77d`),
une phrase par forme : « Compte rendu transmis à J. Quenelle ce soir. » → `… à J. [NOM_1] ce soir.` ; « Avis du
Prof. Quenelle demandé. » → `Avis du Prof. [NOM_1] demandé.` (ces deux formes étaient en clair 10 / 10). Sans mot
introducteur, « J. Nom » n'est lu que devant un verbe de personne d'une liste fermée : « J. Quenelle demande un
retour. » est masqué, « J. Vauvic pourra venir. » reste **inchangé** (109 cas sur 240 encore en clair, mesure de
#1486, non rejouée).

**Sans indice (aucune tâche de correction ouverte).**

| Forme | Exemple | Patronyme en clair | Prénom en clair |
|---|---|---:|---:|
| patronyme seul, sans mention complète | « Hier Quenelle est venu au service. » | 10 / 10 | — |
| « les » et patronyme | « Les Quenelle viendront dimanche. » | 10 / 10 | — |
| cellule de tableau sans en-tête | « chambre 12 ; Quenelle ; régime sans sel » | 10 / 10 | — |
| prénom seul | « Hier Yaroslav est venu au service. » | — | 4 / 10 |
| prénom et patronyme en minuscules | « hier julie quenelle est venu au service. » | 4 / 10 | 4 / 10 |
| civilité, prénom et patronyme en minuscules | « vu mme julie quenelle ce matin. » | 4 / 10 | 0 / 10 |

Avec une civilité et une majuscule (« Vu Mme Quenelle ce matin. ») : 0 / 10.

#### Prénom rare en capitales, adverbe, prénom seul (P2-988, P2-994)

Exemples exécutés le 23 décembre 2026 sur `main` (`afc1cc0e`), `Ecluse.redact` sans option, une phrase par ligne : ce
sont des exemples, pas des taux. Aucune tâche de correction n'est ouverte pour les deux premières formes ; la règle
« prénom seul » a été mesurée par P2-993 (#1534) puis
livrée par P2-1009.

| Forme | Entrée | Sortie |
|---|---|---|
| prénom hors liste écrite et patronyme en capitales, sans civilité | « Vu SOIZIC LEFLOCH ce matin. » | `Vu SOIZIC LEFLOCH ce matin.` (**en clair**) |
| même chose, texte tout en capitales | « VU SOIZIC LEFLOCH CE MATIN. » | `VU SOIZIC LEFLOCH CE MATIN.` (**en clair**) |
| témoin : casse de titre | « Vu Soizic Lefloch ce matin. » | `Vu [NOM_1] ce matin.` |
| témoin : avec civilité | « Vu Mme SOIZIC LEFLOCH ce matin. » | `Vu [NOM_1] ce matin.` |
| groupe de mots entre « a » et le participe | « Moreau a de nouveau refusé ses gouttes. » | `Moreau a de nouveau refusé ses gouttes.` (**en clair**) |
| même chose | « Moreau a à nouveau refusé ses gouttes. » | `Moreau a à nouveau refusé ses gouttes.` (**en clair**) |
| même chose | « Moreau a peut-être refusé ses gouttes. » | `Moreau a peut-être refusé ses gouttes.` (**en clair**) |
| témoin | « Moreau a encore refusé ses gouttes. » | `[NOM_1] a encore refusé ses gouttes.` |
| prénom seul en tête de phrase | « Josiane est à peser avant le repas. » | `Josiane est à peser avant le repas.` (**en clair**) |
| prénom seul en minuscules | « Pensez à peser josiane avant le repas. » | `Pensez à peser josiane avant le repas.` (**en clair**) |
| prénom seul en capitales | « Pensez à peser JOSIANE avant le repas. » | `Pensez à peser JOSIANE avant le repas.` (**en clair**) |
| prénom seul au milieu d'une phrase (P2-1009) | « Pensez à peser Josiane avant le repas. » | `Pensez à peser [NOM_1] avant le repas.` |
| coût : une salle au nom de prénom | « La visio se tient dans la salle Émeraude. » | `La visio se tient dans la salle [NOM_1].` |

Depuis P2-1009 (décision 270), l'option `prenomsInsee`, active par défaut, masque un prénom de la table écrit seul
avec sa majuscule au milieu d'une phrase, hors mois, jours, fêtes et mots courants ; un tel prénom n'établit aucun
patronyme dans le dossier. Les trois premières lignes « en clair » ci-dessus ont été exécutées le 23 décembre 2026.

Mesures (`Ecluse.redact`, texte seul, `bench/run_spans_reglages.dart`, contre `04c56e7f`) : sur les 383 noms de
`generate_corpus_noms_isoles.py`, 113 → 71 en clair ; sur 800 phrases sans personne écrites à l'aveugle après la
règle précédente, 64 → 93 phrases masquées (29 de plus, 3,6 %), dont les salles 13 → 28 sur 100 et les logiciels
15 → 22 sur 100.

#### Données coupées par une fin de ligne (`agent/specs/P2-882.md`)

200 tirages par ligne (graine 882), la coupure placée à un endroit choisi ; témoin sans coupure à 0 / 200. De vrais PDF
(reportlab, LibreOffice) produisent ces coupures, même à largeur de texte normale (mesure du rapport, **non rejouée
ici**). Aucun PDF de Word, d'un navigateur, d'un logiciel métier ou d'un scanner n'a été essayé. NIR et IBAN : aucune
coupure essayée n'a rien laissé en clair.

**Nom (P2-903, puis P2-1261).** Coupure entre le prénom et le patronyme : **fermée en grande partie** (P2-1261). Sur
600 phrases construites (graine 1261, chemin `Ecluse.redact`), 471 patronymes en clair avant, 0 après ; la
population ne tire que des prénoms connus. Après le trait d'union d'un nom composé : corrigé (0 / 200 à la mesure de
#1491). **Restent en clair** : un patronyme qui est aussi un mot ordinaire ou un mot du soin (« Sommeil »,
« Marche »), derrière un prénom hors des listes, après une virgule ou une ligne vide, ou écrit en minuscules.
**Coût** : derrière un prénom en fin de ligne, un mot à capitale absent du vocabulaire courant est masqué (« Vu
Josiane⏎Pensez à la clé. ») : 241 des 1 815 débuts de phrase des corpus ordinaires, placés là exprès, sont masqués
en plus.

**Courriel (P2-904), corrigé.** Coupure après le point de la partie locale, avant ou après « @ », après le trait
d'union du domaine ou avant l'extension : **200 / 200** en clair le 22 décembre ; le 23, un exemple par endroit est
masqué en entier (les 200 tirages ne sont pas rejoués).

**Établissement derrière un type en minuscules, toujours ouvert.** « à la clinique⏎Saint-Aubrac », et de même
« foyer », « résidence », « hôpital » : **200 / 200** (0 / 200 sans coupure) ; rejoué sur un exemple le 23 décembre,
inchangé. « Clinique », « EHPAD », « CH », « maison de retraite » : 0 / 200.

**Date de naissance (P2-907), corrigé.** Coupure entre « né » et « le » : **200 / 200** en clair le 22 décembre ;
« Il est né⏎le 12/03/1950. » est masqué le 23.

**Téléphone (aucune tâche ouverte).** Coupure au milieu d'un couple de chiffres : **200 / 200** ; aucun des PDF essayés
par le rapport ne l'a produite.

#### « Allard Solène » en casse de titre : pas de règle générale (`agent/specs/P2-884.md`)

Un patronyme suivi d'un prénom absent de la liste écrite reste en clair : **300 / 300** (§ 5.4). Une règle « mot à
majuscule suivi d'un prénom INSEE » sur tout le texte a été essayée en prototype et **n'est pas retenue** : au seuil
d'effectif 20, elle couvre 299 cas sur 300 mais masque à tort **33 phrases-pièges sur 200** (16,5 %, « Fiche Vanille »,
« Fête Toussaint ») ; au seuil 1 000, les masquages à tort passent sous 10 % (19 / 200) mais elle ne couvre plus que
**32 cas sur 300**. Une règle limitée à un contexte (cellule « Nom », ligne d'identité) n'a pas été mesurée.

### Second nom en capitales derrière une naissance ou une parenté (P2-1054)

Derrière « NÉE », « NÉ », « ÉPOUSE », « VEUVE » (après un nom déjà lu, ou suivis
de « : ») et « SON FILS », « SA FILLE », « SA SŒUR », « SON FRÈRE », « SON MARI »,
« SA FEMME », un mot en capitales qui n'est pas un mot courant connu est masqué,
avec sa particule. Restent en clair :

- derrière une parenté, un nom suivi d'un mot qui n'est ni un verbe connu ni un
  mot de liaison (« SON FILS ZAVRILLEC MENUISIER ») ;
- un patronyme à terminaison d'adjectif ou de participe (« LABBÉ ») ;
- les mêmes tournures en casse ordinaire (« Demande son fils Quorvaux »).

Coût connu : un adjectif absent de la liste est masqué à tort (« MME X NÉE
GAUCHÈRE » ; 26 phrases de ce genre sur 116 écrites pour l'essai, chiffre non
rejoué ; « SON MARI LA STIMULE » en fin de phrase sort `SON MARI [NOM_1]`, alors que « Il a vu SA FILLE
ENCEINTE. » n'est plus masqué, rejoué le 26 décembre 2026), et un mot ainsi lu est
ensuite masqué ailleurs dans le texte.

### Consigne écrite derrière un nom en capitales (P2-1112)

« MME QUORVAUX N’A AUCUNE RESTRICTION » : derrière une civilité, un nom en
capitales s’arrête devant une négation, et devant une liste fermée de
prépositions, de moments et de verbes suivis d’un mot de phrase. La liste est
courte : toute autre tournure reste avalée par le nom. Restent aussi avalés :

- la consigne écrite derrière un nom qui est aussi un prénom, sauf devant
  « N’ » ou « NE » suivi d’un verbe (« M. MARTIN NE DOIT PAS SORTIR » reste
  lisible, « M. MARTIN SANS SEL » masque « SANS ») ;
- « PORTE » suivi de son complément (« MME QUORVAUX PORTE SES LUNETTES ») ;
- les mentions sans civilité d’un nom déjà établi (« QUORVAUX REFUSE »).

Coût : des patronymes sont aussi des mots de consigne (INSEE : SANS, MARCHE,
MANGE, BOIT, SUR, PLUS, JAMAIS, TOUS, NE, DOIT, PAS, DORT, RESTE, AU, EST).
Écrit en second nom et suivi d’un mot de phrase (« MME QUORVAUX MARCHE AVEC »),
ce second nom reste en clair.

### Noms à position fixe dans un format d'échange (P2-1202, P2-1256)

Aucun libellé ne touche la valeur : la place la désigne. Sont lus : la colonne
de nom d'un `INSERT` SQL, `N:` d'une vCard ; en HL7, `PID-5`, `PID-6` (nom de
la mère), `PID-9` (alias, de la forme « Nom^Prénom »), `NK1-2` (proche),
`NK1-30` (personne à contacter), `PV1-7`, `PV1-8`, `PV1-9` et `PV1-17`
(médecins) ; en FHIR, JSON ou XML, `family`, `given`, l'extension
`patient-mothersMaidenName` et, depuis P2-1277, le `display` d'une référence à
une `Patient`, `Practitioner`, `RelatedPerson` ou `Person` (ou, sans
référence, d'un `generalPractitioner`, `requester`…). **Restent en clair** : un
alias de `PID-9` écrit seul, sans « ^ » ; les autres champs HL7 ; en FHIR, le
`display` d'une référence sans cible sous un autre attribut (`subject`,
`performer`…), d'un `PractitionerRole`, d'un objet qui contient un autre objet
avant ou après le `display`, et le `text` d'un nom, sauf si le détecteur de
noms les lit ; en XML, une balise d'un autre préfixe que `f:`, un nom à entité
hors d'une ressource de personne ; dans `PV1`, un nom écrit seul, sans « ^ »
(la norme y met un identifiant : un code de service reste ainsi lisible).
**Masqué à tort** : un libellé qui n'est pas un nom dans le `display` d'une
référence à une personne.

### Longue suite de blancs derrière un début d'adresse (P2-1405)

Jusqu'à P2-1405, « 12 rue » suivi de 2 000 espaces bloquait la lecture 53 s (mesure
P2-1369). Ce cas se lit maintenant en moins d'une seconde, sans changer ce qui est
masqué. Il reste une croissance plus rapide que la longueur, faible, quand les espaces
de la suite sont séparées par plus de 80 tabulations ou espaces insécables. Cette
correction ne borne pas le temps des autres textes hostiles : un plafond de taille et
de durée reste à la charge de l'application qui expose Écluse à des textes non choisis.

## 6. Hors périmètre v0

- Généralisation **automatique** du texte envoyé : le moteur ne généralise
  jamais de lui-même. L'application peut appliquer les suggestions du rapport
  de risque (`appliquerGeneralisations`, P2-92) ; c'est irréversible, voir § 7.
- Dictée vocale.
- Journal de l'aperçu : `Apercu.applique` ne laisse aucune entrée dans le
  journal d'audit (décision P2-08 n° 5) ; seul `Ecluse.redact` en laisse.
- Le mode par défaut est automatique et invisible ; l'aperçu avec validation
  manuelle avant envoi est une option de confort, pas une garantie de
  contrôle a priori sur chaque détection.
- Nom ajouté à la main dans l'aperçu (P2-1546) : le dossier le retient, entier et
  mot par mot, et le reprend dans les pièces suivantes écrit tel quel, en
  capitales ou à capitale initiale. **Ne sont pas retenus** : une civilité, un
  jour, un mois, un mot du vocabulaire courant — donc un patronyme qui est aussi
  un mot (« Petit ») repart en clair à la pièce suivante, comme un nom écrit
  autrement (accent ajouté ou retiré). Un mot ordinaire absent de ces listes,
  ajouté par erreur, sera masqué dans tout le dossier. Sans `Dossier`, rien
  n'est retenu.

- Reprise d'un nom sans son accent (P2-1547) : dans un dossier, « Lefévre »
  appris reprend « Lefevre », et l'inverse, pour « é », « è » et « ë »
  seulement (« ê », « ç », « ô » restent distincts). **Restent en clair** : une
  variante qui est un mot du vocabulaire courant ou un verbe courant une fois
  sans accent, et une variante derrière un déterminant (« le Lefevre »). Une
  variante qui est un mot absent de ces listes (« mare » après « Maré ») est
  masquée. Sans `Dossier`, rien ne change.

- « Julie de X » dans un dossier (P2-1548) : « X » est appris si « Julie » est un
  prénom connu et « X » écrit avec sa majuscule. **Non appris** : une commune, un
  mot courant, un prénom, et « julie de x » en minuscules (que la première pièce
  ne masque d'ailleurs pas en entier). Une personne nommée comme une commune
  repart en clair. « D’X » en capitales est repris pour un nom appris, « D’ » reste
  lisible.
- Aperçu avec validation (`Apercu`, P2-18) : composant de bibliothèque, sans
  interface ni test avec des utilisateurs. **Refuser une détection envoie la
  valeur en clair au tiers** : c'est un acte de l'utilisateur, pas une
  protection d'Écluse. Avec `journal:` passé à `Apercu.applique`, un refus
  laisse une entrée `apercu_refus` (comptes par type, sans valeur, position ni
  longueur) ; sans `journal:`, rien n'est écrit. Un secret ne peut ni
  être refusé ni ajouté à la main ; refuser une entité à validation
  structurelle exige une option explicite. La proposition est liée au texte
  analysé et au dossier qui l'a produite : si le dossier a masqué un autre
  document entre l'aperçu et l'application, elle est refusée comme périmée
  (P2-19). Le rapport de risque est calculé à
  l'application, sur le texte réellement masqué ; avant elle, `Apercu.risque`
  (ou `Proposition.risque`, tout accepté, si l'appelant fournit une référence)
  le calcule sur une copie de l'état, sans rien modifier (P2-23). Mesuré sur
  2 191 documents synthétiques avec refus aléatoires (graine 42), dans un
  dossier : 0 différence de statut, d'estimation ou de positions avec le
  rapport de l'application (259 documents évalués).
  Pour un fichier (`ecluse_ingest`), l'aperçu porte sur le **texte extrait**
  (P2-24) : ce qui n'est pas lu (en-têtes, pieds de page, notes, images,
  scans) n'apparaît pas dans la proposition ; l'application doit afficher les
  avertissements d'ingestion (`ignored_parts`) avec l'aperçu, sans quoi
  l'utilisateur croira avoir validé tout le document. Mesure (26 octobre 2026,
  3 391 documents synthétiques des corpus dossiers, flou et étendu, 6 163
  entités) : « tout accepté » donne un texte masqué, une carte et des
  avertissements identiques à `Ecluse.redact` (0 différence) ; des refus
  aléatoires (graine 42, hors entités structurelles et secrets) n'ajoutent
  aucune restauration non identique à celles que `redact` produisait alors (60
  documents sur 3 391, avant P2-400 : harmonisation des re-mentions, supprimée
  depuis, point 5 de l'essentiel ; chiffres d'alors, non rejoués).
  En dossier (530 dossiers, 2 382 documents, règles N1 et N2, 26 octobre 2026),
  la séquence propose puis applique « tout accepté » reste identique à la
  séquence d'`Ecluse.redact` : 0 différence de texte masqué, de carte ou
  d'avertissement.
  Les blancs en bordure d'un ajout manuel ne sont pas masqués (P2-20) : deux
  mentions qui ne différaient que par eux partageaient un jeton et la
  restauration ajoutait des espaces. Un ajout de type `nom` était soumis, avant
  P2-400, à l'harmonisation des re-mentions : sur 2 431 ajouts aléatoires de
  texte quelconque, 2 documents sur 2 191 y gagnaient une restauration non
  identique (un ajout « le » inclus dans un ajout « le mardi »). Cette
  harmonisation n'existe plus (point 5 de l'essentiel) : sonde du 18 décembre 2026,
  ajouts « le mardi » et « le », `Rdv [NOM_1] avec [NOM_1.2] patient`, restauration
  identique ; ces 2 / 2 191 n'ont pas été rejoués.
  Un ajout dont une borne coupe une paire de substituts UTF-16 (un émoji, par
  exemple) est refusé (P2-21) : accepté, il laissait une moitié de caractère
  isolée dans le texte envoyé, non encodable. Les détecteurs n'ont produit
  aucune coupure de ce genre sur 7 entités d'un échantillon d'émojis et de
  lettres mathématiques : sondage étroit, pas une garantie.
- Signal « à vérifier » de l'aperçu (P2-232) : `EntiteProposee.aVerifier`
  (et `Proposition.aVerifier`, la liste des identifiants) est vrai quand la
  **seule** preuve d'un nom est une tournure de personne (« le dossier de X »,
  « X a confirmé »), ou une autre occurrence du même mot : ni civilité, ni
  couple prénom + nom, ni champ étiqueté, ni patronyme établi ailleurs, y
  compris dans un document précédent du dossier. **C'est une information, pas
  un jugement** : « à vérifier » ne veut pas dire « probablement faux ». Sur le
  témoin des tournures (P2-226, 480 documents, une phrase par mot, chemin
  `Apercu.propose`), 307 noms sont proposés et les 307 sont signalés : 168 sont
  de vrais patronymes, 139 sont des mots qui ne sont pas des personnes. Le
  signal ne sépare donc pas le vrai du faux ; il dit seulement qu'un seul indice
  soutient le nom. Sur le corpus v3 (1 000 documents), 415 noms sont proposés,
  aucun n'est signalé (aucune tournure dans ce corpus). **Tout reste masqué par
  défaut** ; le signal ne démasque rien, et refuser à tort un nom signalé le
  laisse en clair chez le tiers. L'aperçu reste un confort, pas une garantie :
  aucun utilisateur n'a vu ce signal, et rien ne mesure qu'il aide à trier. Il
  n'entre ni dans le journal d'audit (aucun compte « à vérifier »), ni dans
  `descriptionMoteur`, ni dans la version du moteur ; `Ecluse.redact` ne change
  pas d'un octet.
- Poste partagé : le serveur de démo (`ecluse_demo`, `bin/serve.dart`) et le
  serveur sas (`bin/sas.dart`, utilisé par le mod `ecluse-sas`) écoutent sur
  l'adresse locale de la machine, **sans authentification**. Ils supposent
  **un seul utilisateur par poste**. Sur un poste partagé ou un serveur de
  bureau à distance, où plusieurs sessions d'utilisateurs partagent la même
  adresse locale, un autre utilisateur pourrait modifier les réglages LLM de
  la démo, ou évincer les sessions du sas. Il ne peut pas lire une table de
  correspondance du sas sans l'identifiant de session, et aucune clé ne part
  vers une adresse saisie dans la page (#767). Un secret partagé par
  lancement entre le mod et le sas est un **préalable** à tout déploiement
  sur un tel poste ; il n'est pas fait (décision sur P2-433, audit de
  sécurité run-1, 7 décembre 2026). Le sas ne décide que sur l'en-tête
  `Host` brut (boucle locale, port d'écoute) et ignore `X-Forwarded-*` et
  `Forwarded` (P2-442) : il n'est pas fait pour tourner derrière un relais.
  Quand une requête porte plusieurs `Host`, `dart:io` ne transmet que le
  dernier ; un navigateur ne peut pas en poser, seul un processus local le
  peut, et il atteint déjà le sas directement.
- « Local » sur la molette de la démo (point vert, « le texte masqué ne
  quitte pas cette machine ») repose sur **l'adresse et le nom du modèle**,
  rien d'autre : adresse de boucle locale (`localhost`, `127.0.0.1`, `::1`)
  et nom sans segment `cloud`. Les modèles « cloud » d'Ollama
  (`gpt-oss:120b-cloud`, `glm-4.6:cloud`…) passent par `localhost` mais
  l'inférence se fait chez Ollama : ils sont affichés comme fournisseur
  distant (P2-436). Écluse ne voit pas ce que fait le serveur local : un
  service sur `localhost` qui relaie ailleurs sous un autre nom (proxy,
  passerelle, autre logiciel) serait encore affiché « local ». Pour une
  démonstration, désactiver les fonctions cloud d'Ollama et vérifier
  soi-même ce que relaie le service local.

Voir `ROADMAP.md` pour le calendrier de ces briques.

### Masquage étendu en option : dates et heures (P2-1023)

**Éteint par défaut.** `Ecluse.redact(texte, etendu: {FamilleEtendue.dates,
FamilleEtendue.heures})` ; même paramètre sur `Ecluse.detect`. Sans lui,
aucune date ni aucune heure n'est masquée (hors date de naissance, masquée
dans les deux cas). `Apercu.propose` l'accepte ; la démo propose les dates, pas les heures.

Les entités ajoutées ne prennent que les passages qu'aucune autre entité ne
couvre : un nom ou une adresse l'emporte, et un quantième pris dans une autre
entité peut rester lisible à côté.

| Famille | Témoin écrit à l'aveugle | Rappel | Faux positifs (critère) |
| --- | --- | --- | --- |
| dates | `generate_corpus_temoins_dates_heures.py`, premier passage | 307 / 335 (91,6 %) | 3 / 300 (1,0 %, ≤ 2 %) |
| heures | `generate_corpus_temoins_heures.py`, jamais vu avant la mesure | 319 / 330 (96,7 %) | 9 / 250 (3,6 %, **≤ 3 % non tenu**) |

Chemin : `Ecluse.redact`, sans dossier, par
`dart run bench/mesure_masquage_etendu.dart <corpus.jsonl>`. Les témoins sont
synthétiques et écrits par un agent : ils ne disent rien du taux sur des
écrits réels.

**Restent lisibles** :

- les heures en toutes lettres (« huit heures et quart ») ;
- « 1h30 » ou « 3 h » de 0 à 5 heures sans mot de moment devant ni « du
  matin » derrière, lus comme des durées ;
- « 3 heures » sans « à », « vers », « dès »… devant ;
- « jj/mm » sur un chiffre sans « le, du, au, depuis, avant » (« 5/10 ») ;
- les dates avec « - », « . » ou des blancs sans année à quatre chiffres ;
- les jours nommés sans mois (« vendredi 13 », « lundi prochain »).

Certaines durées sont masquées comme des heures (« une formation de 14 h »).

**Retour de sonde (P2-1036).** Les heures collées à une étiquette
(« Heure:14:30 ») ou à une date (« 12/03/2026,14h30 ») et les dates à espaces
insécables ou tirets longs sont lues. Restent lisibles « _14h30_ », « /10h/ »,
« -6h30- ». « 1:50 » ou « 3:16 » sans mot de moment (échelle, verset) ne sont
plus pris pour des heures : écrire « 03:16 » pour qu'ils le soient.

Heures, sur trois corpus écrits à l'aveugle avant de voir la correction
(`Ecluse.redact`, sans dossier, `bench/mesure_masquage_etendu.dart`) : sur les
deux qui ont servi à régler, faux positifs 0 / 250 et 4 / 400 ; sur le
troisième, **jamais vu avant la mesure, rappel 298 / 331 (90,0 %) et faux
positifs 24 / 400 (6,0 %)**, contre 27 / 400 avant. **Le budget de 3 % n'est
pas tenu** : environ une durée, un code ou un quota sur vingt écrit comme une
heure est masqué.

### Masquage étendu en option : communes et pays (P2-1024)

**Éteint par défaut** : `etendu: {FamilleEtendue.communes, FamilleEtendue.pays}`,
jeton `[LIEU_1]`. `Apercu.propose` l'accepte ; la démo propose les communes, pas les pays. Le
score de ré-identification ne compte pas ces masquages.

| Famille | Témoin écrit à l'aveugle | Rappel | Faux positifs (critère) |
| --- | --- | --- | --- |
| communes, derrière une préposition | `generate_corpus_temoins_communes_pays.py` | 85 / 97 (87,6 %) | 7 / 300 (2,3 %, ≤ 3 %) |
| communes, derrière un code postal | même corpus | 56 / 56 | (compris ci-dessus) |
| communes, sans préposition | même corpus | **3 / 80 (3,8 %)** | (compris ci-dessus) |
| pays | même corpus | 126 / 129 (97,7 %) | **5 / 210 (2,4 %) à l'aveugle, ≤ 2 % non tenu** ; 4 / 210 (1,9 %) après l'ajout de « square » aux noms de voie, mesure qui n'est plus aveugle |

Chemin : `Ecluse.redact`, sans dossier, une famille à la fois, par
`dart run bench/mesure_masquage_etendu.dart <corpus.jsonl> --familles=…`. Le
témoin est synthétique et écrit par un agent qui n'avait pas lu les détecteurs :
il ne dit rien du taux sur des écrits réels.

**Restent lisibles** :

- une commune sans préposition de la liste ni code postal : en tête, en liste,
  après « secteur », « antenne », « habite », « entre … et » ;
- après « au, aux, du, des » (« au Valdahon », « des Rousses ») ;
- un nom d'un seul mot suivi d'un mot à majuscule (« à Dole Centre ») ;
- en capitales, après « DE, D', SUR, A, DEPUIS » (« DE MORTEAU ») : seuls « À,
  VERS, PRÈS DE, MAIRIE DE, COMMUNE DE » et un code postal y sont lus ;
- la France, les régions, les départements, les villes étrangères, les
  adjectifs de nationalité ;
- « Maurice », « Dominique », « Salomon », « Grenade », « Kenya », « Israël »
  sans le mot qui en fait un pays.

**Masqués à tort** : une commune homonyme d'un mot derrière une préposition
(« à Table », « à Change ») ; un prénom ou une expression homonyme d'un pays
(« Géorgie », « Malte », « cochon d'Inde », « le Pérou »).

La liste des pays vient de la « Dénomination des pays et des habitants » (2019)
du ministère de l'Europe et des Affaires étrangères, recopiée par un outil de
lecture de page : elle n'a pas été relue contre le PDF par un humain.

### Masquage étendu en option : organisations (P2-1025)

**Éteint par défaut** : `etendu: {FamilleEtendue.organisations}`, jeton
`[ORGANISATION_1]`. `Apercu.propose` l'accepte ; la démo ne la propose pas.

**Seul un nom collé à une forme juridique est lu** (SARL, SAS, SASU, SA, SCI,
EURL, SNC, SELARL, SCM, SCP, GIE). La règle « après association, cabinet,
groupe… » a été retirée : 39 faux positifs sur 355 (11,0 %) pour 3 % au plus.

Mesure sur `generate_corpus_temoins_organisations.py`, écrit à l'aveugle par un
agent, chemin `Ecluse.redact` sans dossier
(`dart run bench/mesure_masquage_etendu.dart <corpus.jsonl>`) :

| Forme | Rappel |
| --- | --- |
| forme juridique devant le nom | 59 / 66 (89,4 % ; 56 / 66 au premier passage aveugle) |
| forme juridique après le nom | 39 / 43 (90,7 %) |
| après un introducteur | **9 / 77 (11,7 %)** |
| nom seul | **7 / 77 (9,1 %)** |
| faux positifs | 7 / 355 (2,0 %, ≤ 3 %) |

Les rappels hors forme juridique viennent d'autres détecteurs ou d'une forme
juridique présente ailleurs. **Restent lisibles** aussi : « SA » dans un
texte en capitales, les formes pointées (« S.A.R.L. »). **Masqués à tort** : le
local « SAS » suivi d'un mot à majuscule (« SAS Logistique »), un mot de début
de phrase collé au nom (« Relancer Toitures … EURL »).

## 7. Estimation de ré-identification (`ecluse_reid`, `ecluse_reference`)


**Année de naissance (P2-1514).** « né en 1944 » ne compte comme un âge qu'avec une date de référence fournie, sous la
forme des deux âges possibles (81-82), et seulement si aucun autre âge n'est écrit. La règle est étroite : la personne
doit être désignée juste avant (« homme », « Mme [NOM_1] », « il est ») ou la mention ouvrir la ligne. Ailleurs, et
sans date, l'année reste signalée non comptée. **Compté à tort** : « elle est née en 1987 » quand une personne a été
citée plus haut et qu'« elle » désigne autre chose (une association). **Non compté** : « née le… », « de 1944 »,
« un habitant de Dole né en 1944 ».

**Faux quasi-identifiants (P2-136).** Une durée (« signé pour 9 ans »,
« il y a 3 ans ») n'est plus lue comme un âge, et une commune homonyme d'un
mot courant (« Tours de garde ») ne compte comme lieu qu'après une
préposition de lieu. Corpus témoin de QI : 412 extractions à tort → 57.
Depuis P2-142, un lieu d'événement introduit par « aura lieu à », « se
tiendra à », « organisé à »… n'est plus compté (témoin : 57 → 0). **Reste** :
un lieu d'événement formulé autrement (« réunion à Brest jeudi ») est encore
compté comme lieu d'une personne.

Bibliothèque, **utilisée par `Ecluse.redact` seulement si l'appelant fournit
`riskReference`** (rapport seul, désactivé par défaut) : elle estime la
taille F de la classe d'équivalence d'une combinaison de quasi-identifiants
(profession de santé, lieu, âge) et suggère une généralisation. Ce n'est
pas une garantie d'anonymat. Limites connues :

- **Rappel limité, sans NER.** Les quasi-identifiants ne sont repérés que par
  des règles (13 spécialités et 4 professions par mot-clé, communes par nom
  capitalisé, âge en chiffres). « Aucun quasi-identifiant détecté » n'est pas
  un risque faible. Le rapport porte sur le **texte masqué** : un lieu déjà
  masqué par un autre détecteur n'y est pas évalué.
- **Plusieurs personnes dans un document.** Le dépôt ne sait pas attribuer un
  quasi-identifiant à une personne : plusieurs QI du même type donnent « non
  évaluable » ; des QI de types différents (un lieu d'une personne, un âge
  d'une autre) s'évaluent ensemble, ce qui peut surestimer ou sous-estimer F.
- **Statut changé par le masquage.** Sur les corpus synthétiques de QI, le
  rapport sur le texte masqué diffère de l'évaluation du texte d'origine pour
  0 à 36 documents sur 400 selon le corpus et la graine (0 sur le témoin ;
  mesure de la PR P2-04).

- **Hypothèse d'indépendance lieu × âge** (population du lieu × part d'âge) ;
  pas de facteur sexe.
- **Cas profession** : F est l'effectif du département (borne haute, plafonnée
  à la population du lieu) ; l'âge fourni est ignoré. Le palier
  « professionnel de santé » ne somme que les médecins et quatre professions
  (pharmacien, chirurgien-dentiste, sage-femme, pédicure-podologue) :
  infirmiers, kinésithérapeutes et autres sont absents.
- **Lieux** : le niveau grande zone n'est pas calculable. Le niveau région l'est
  pour 14 régions sur 18 (P2-447, somme des départements) ; les régions 06, 11,
  84 et 93 sont **refusées** (`ArgumentError`) ; Paris, Lyon, Marseille
  (agrégés) et Mayotte n'ont pas de population complète dans les données, leur
  département est **refusé** (`ArgumentError` de `estimate` ; le rapport de
  `Ecluse.redact` le restitue en « non évaluable »).
  Les arrondissements ne sont pas modélisés.
- **Communes homonymes** (« Saint-Denis », ~3 700 communes concernées) :
  `extractLieu` retient la **plus petite** commune de ce nom (cas le plus
  prudent : F le plus bas, donc le risque le plus élevé) et
  `extractQisDetailed` / `extractLieuAmbigu` signalent l'ambiguïté. Un mot
  capitalisé qui coïncide avec un nom de commune ambigu (« La Chapelle »)
  produit désormais un QI de lieu prudent, parfois à tort.
- **Âges** : la pyramide couvre 0 à 104 ans ; une tranche de 10 ans qui
  chevauche 65 ans passe directement au retrait.
- **Âges écrits** (P2-159) : sont lus « 72 ans », « soixante-douze ans » (2 à
  120, avec « et », trait d'union ou espace, « quatre-vingt(s) », « cent »),
  et la tranche « de 80 à 85 ans » / « entre 60 et 65 ans » (une tranche, pas
  deux âges). **Non lus**, choix de produit : « la soixantaine », « octogénaire »,
  « dans sa quatre-vingtième année », « septante / huitante / nonante ».
  Une durée précédée d'une préposition (« depuis trente ans ») ou suivie de
  « de / d' » (« de 2 à 3 ans de suivi ») n'est pas un âge ; **« Suivi de 2 à
  3 ans. »** (sans rien après) est lu comme une tranche d'âge : indiscernable
  d'un âge sans contexte.
- **Durées lues comme un âge** (P2-165) : « N ans », en chiffres ou en
  lettres, n'est pas un âge après « au bout de », « voilà », « cela fait »,
  « d'ici », après un nom d'engagement (« un contrat / bail / mandat / stage
  de trois ans ») ni devant « plus tard », « plus tôt », « auparavant » ou
  « de prison / de suivi / d'ancienneté / d'expérience… » (liste fermée).
  Corpus témoin de durées : 400 extractions à tort sur 400 documents → 53.
  **Choix assumé** : en cas de doute, la durée est lue comme un âge (le risque
  est surestimé) plutôt que l'inverse. Restent donc lus comme un âge : « le
  service fêtera ses vingt ans » (indiscernable de « fêtera ses 80 ans »),
  « 3 ans après », « 5 ans de » suivi d'un nom hors liste, et toute durée
  sans tournure reconnaissable.
- **Données embarquées** : millésimes mélangés (populations communales
  2023→2026, pyramide 2026 France entière) ; provenance et licence documentées
  dans `DATA_SOURCES.md` et `NOTICE`. Les données restent sous la Licence Ouverte
  v2.0 de leurs producteurs (non relicenciées sous Apache 2.0) ; la redistribution
  d'extraits transformés a été décidée par le mainteneur le 25 octobre 2026, sans
  avis juridique extérieur. La date de téléchargement d'origine des assets n'a pas
  été enregistrée.

### Ce qui sort à côté du texte : `toString`, messages d'erreur et trace d'audit (P2-169, P2-170, P2-172)

Une application qui appelle `ecluse_reid` ou `ecluse_reference` directement
peut écrire un de leurs objets dans un journal, ou envoyer une exception à
son outil de suivi d'erreurs. Depuis P2-170 :

- `Qi.toString` rend le type, le niveau et la longueur de la valeur ;
  `Generalization.toString` s'appuie dessus ; `BirthDate.toString` ne rend
  aucune composante ; `PathologieMention.toString` rend les bornes, la source
  et le rattachement, ni le texte ni la catégorie.
- Les `ArgumentError` de l'estimateur (âge, commune, code de profession), de
  `GeoHierarchy.populationOfDep` (département) et de `BirthDate` (date
  inexistante) ont un motif fixe, sans la valeur reçue. Le motif
  « estimation impossible : … » d'une évaluation, qui recopie ce message,
  n'en porte donc plus non plus.
- `ReidTrace.toAuditMap` (la carte destinée à une preuve conservée) ne porte
  plus de valeur depuis P2-172 : `qisInitiaux` donne, par quasi-identifiant,
  le type et le niveau de généralisation. **Le format de `qisInitiaux` a
  changé** (une carte `{type, niveau}` par QI au lieu d'une chaîne).
- **L'effectif F ne sort plus par ces canaux** (P2-176) : ils donnent la
  **tranche de risque** (élevé, moyen, faible) à sa place.
  `ReidEstimate.toString`, `Generalization.toString` et `ReidTrace.toString`
  n'écrivent plus F. Dans `toAuditMap`, **le format a changé** : la clé
  `fInitial` disparaît (`bandeInitiale` reste), `fAvant` et `fApres` de
  chaque candidat deviennent `bandeAvant` et `bandeApres`, `raisonDuChoix`
  dit « F remonte » ou « F ne remonte pas » avec les deux tranches, et la
  note de plafonnement ne cite plus la population du lieu (elle change donc
  aussi dans `ReidEstimate.notes`). Les seuls nombres de la carte sont les
  niveaux de généralisation et le seuil visé. Cette carte n'a pas de numéro
  de version de schéma, et celui d'`ecluse_audit` (§ 8) n'est pas concerné.
  **Ce que la tranche ne dit plus** : deux estimations de la même tranche ne
  se distinguent plus dans la trace ; une preuve qui doit montrer de combien
  F a remonté doit garder les champs numériques elle-même, en connaissant
  le risque ci-dessous.

**Reste** :

- Les **champs** portent toujours la valeur (`Qi.value`,
  `PathologieMention.text`, `BirthDate.year`…) : c'est leur rôle. Une
  application qui les écrit elle-même dans un journal les y met.
- Les **champs numériques** portent toujours l'effectif F
  (`ReidEstimate.f`, `fBefore` et `fAfter` d'une généralisation ou d'un
  candidat) : l'application en a besoin pour décider. Pour un lieu seul, F
  est la population légale de la commune, et ce nombre désigne souvent la
  commune : dans `geo_communes.csv.gz`, il est unique en France pour 2 964
  communes sur 34 855 (8,5 %) et unique dans son département pour 24 416
  (70,1 %). Une application qui écrit F dans un journal peut donc y écrire
  la commune.
- `ReidTrace.explainNarrative` cite **volontairement** les valeurs (commune,
  âge, profession) et l'effectif F : c'est le récit rendu à l'application
  pour un lecteur humain. L'écrire dans un journal y met ces valeurs.
- `ageOn` cite la date de **référence** (fournie par l'application, pas tirée
  du texte) quand elle précède la naissance.
- Les motifs et avertissements d'une évaluation, et les limites du rapport de
  risque, nomment volontairement un lieu ou une pathologie restés en clair :
  ils sont rendus à l'application pour l'utilisateur, pas à un journal.

### Généralisation appliquée (P2-91, P2-92)

- **Suggestions** : `RiskReport.suggestions` liste les paliers d'un cran qui
  font remonter F, positionnés dans le **texte masqué**. Ce sont des
  propositions ; rien n'est appliqué sans appel explicite.
- **Irréversible** : `appliquerGeneralisations` remplace le QI par son palier
  (« département 57 », « 70-74 ans », « médecin (toute spécialité) »). La
  valeur d'origine n'entre pas dans la table : la restauration rend la forme
  généralisée. Les jetons et la table ne changent pas.
- **Libellés envoyés tels quels** : un retrait s'écrit « (âge retiré) » ou
  « (profession retirée) » dans le texte qui part chez le tiers.
- **F recalculé, pas garanti** : le rapport est recalculé sur le texte
  généralisé. Depuis P2-102, les tranches d'âge (« 70-74 ans ») et les
  professions généralisées (« médecin (toute spécialité) ») se relisent à
  leur palier ; avant, la mesure P2-93 trouvait F inchangé ou en baisse dans
  6 documents sur 170 (réaliste), 32 documents adversariaux devenus non
  évaluables, et un bouclage sur les âges de 100 ans et plus. Le lieu
  généralisé (« département 57 ») n'était pas relu non plus (P2-103 : F
  surestimé, médiane ×157, bande « faible » au lieu de « moyen ») ; il l'est
  depuis P2-116 : sur les 24 cas mesurés, F recalculé = F simulé. Depuis P2-132,
  la préposition qui précède est réécrite avec le lieu (« habite à Rioz » →
  « habite dans le département 70 », « vient de Rioz » → « vient du
  département 70 ») ; une autre tournure garde le libellé seul. **Palier région
  (P2-448)** : l'échelle du lieu est commune → département → **région** →
  France quand la région est calculable et plus peuplée que le département, et
  reste commune → département → France sinon (régions 06, 11, 84, 93 ;
  régions d'un seul département, 971 à 974). Le texte se réécrit « dans la
  région Bretagne », « de la région Bretagne » (un « dans le département 35 »
  déjà réécrit devient « dans la région … ») et se relit au palier 2 : sur les
  départements à palier région (70 sur 102 codes testés), F relu = F simulé.
  Une région écrite par l'utilisateur (« région Île-de-France ») est maintenant
  lue comme un lieu ; si sa population n'est pas calculable, le document est
  « non évaluable » au lieu d'ignorer ce lieu. Le palier région n'est pas
  combinable avec une profession (le cas A exige un département) : la
  simulation l'écarte, comme déjà pour France. **Reste** : le palier France
  n'est pas relu, ce qui revient à l'absence de lieu ; « grande zone » n'existe
  pas.
- **Rien n'est signalé dans `warnings`** : c'est l'application qui sait
  qu'elle a généralisé.
- **Date de naissance relâchée sur demande (P2-445)** :
  `proposerGeneralisationsDates` puis `appliquerGeneralisationsDates` remplacent
  `[DATE_NAISSANCE_n]` par « mars 1958 », « 1958 », « 65-69 ans » (« 85 ans et
  plus » dès 85 ans) ou « années 1950 », à la **date de référence fournie par
  l'appelant** (aucune horloge). Option explicite, **jamais par défaut**,
  irréversible : la restauration rend la forme généralisée. « née le » devient
  « née en 1958 » ; sans « le », le libellé seul. Les formes numériques se lisent
  jour avant mois. Une année sur deux chiffres, une date inexistante ou
  postérieure à la référence sont **refusées avec un motif** et le jeton reste. Un résultat dont
  les occurrences du jeton choisi ne sont plus celles de la proposition (ajoutée,
  retirée, déplacée, dupliquée) est **refusé** (`GeneralisationException`).
  **Limite** : seule la tranche d'âge est relue par le rapport de risque ; si le
  texte contient déjà un âge, le rapport devient « non évaluable » (deux QI de
  même type, § 7 plus haut), et mois-année, année et décennie ne sont pas lus par
  le rapport : un F inchangé n'y veut pas dire « sans risque ».
- **Journal des généralisations (P2-446)** : `appliquerGeneralisationsJournalisees`
  (et `…PathologieJournalisees`) écrivent une entrée `generalisation` (schéma 3
  du journal) avant de rendre le texte : comptes par **dimension et palier**
  (`lieu.1`, `age.2`, `profession.1`, `pathologie.1`), jamais la valeur, le
  texte ni la position. Les quatre sorties (JSON, texte, AIPD, rapport DPO)
  montrent ces comptes, avec le même seuil de faible effectif que les entités.
  **Limites** : l'application qui appelle `appliquerGeneralisations` (sans
  « Journalisees ») ne laisse aucune trace, et rien ne l'en empêche ; le palier
  est un numéro d'échelle, pas un libellé ; la date de naissance relâchée
  (P2-445) se journalise par `appliquerGeneralisationsDatesJournalisees` (clé
  `date_naissance.N`, N = rang du palier), et par elle seule : l'appel direct
  d'`appliquerGeneralisationsDates` ne laisse aucune trace.

**Explication du rapport (P2-862).** `RiskReport.expliquer(reference)` rend un
texte qui **contient des valeurs** : commune, âge, profession ou pathologie
restés dans le texte masqué, et F, qui pour un lieu seul peut désigner la
commune. Il est destiné à l'écran de la personne. Écluse ne l'envoie pas et ne
l'écrit ni dans le journal ni sur disque, mais **une application qui
l'écrit dans son journal y met ces valeurs**, et Écluse ne peut pas l'en
empêcher. Il n'explique que les quasi-identifiants repérés : ses limites le
suivent toujours, même quand le risque estimé est faible.

## 8. Journal d'audit (`ecluse_audit` v0)

Le paquet fabrique et vérifie des entrées chaînées par SHA-256 ; il **n'écrit
nulle part** (l'application fournit un `AuditSink`). Une entrée contient :
version de schéma, numéro d'ordre, horodatage UTC **à la minute**, version du
moteur et détecteurs actifs, opération, comptes par type d'entité, code de
motif d'un refus, hash précédent, hash. Elle ne contient **jamais** le
texte, une valeur détectée, un jeton, une position ou une longueur, une
empreinte du texte, l'identité de l'utilisateur ni un nom de fichier.

Ce que la vérification **détecte** : modification d'une entrée,
suppression ou insertion au milieu, réordonnancement. Ce qu'elle **ne
détecte pas** (un test l'affirme) :

- la **troncature en fin de journal** : la chaîne restante reste valide. Il
  faut ancrer régulièrement le dernier `hash` hors du journal ;
- la **réécriture complète** par qui contrôle tout le fichier et recalcule la
  chaîne : un hash chaîné n'est **pas une signature** (signature et ancrage
  externe sont hors v0) ;
- la **justesse de l'horloge** : l'horodatage vient de l'appareil. Ce n'est
  pas un horodatage qualifié (RFC 3161 / eIDAS).

**Branchement (P2-96, décisions P2-96a)** : `Ecluse.redact(journal: …)` écrit une
entrée par appel avant de rendre le résultat, et avant tout changement d'un
`Dossier` ; si l'écriture échoue, l'exception remonte et rien n'est masqué. La
description du moteur est construite par Écluse (version et noms des détecteurs
actifs). `JournalAudit` sérialise les écritures : la chaîne reste linéaire sous
appels concurrents, et un échec d'écriture ne la fait pas avancer. Un refus de
secrets (`refuseSecrets`) laisse une entrée `secrets_refused` avec le nombre de
secrets : c'est la **version 2** du schéma ; les entrées de version 1 restent
vérifiables. Le schéma est depuis en **version 4** (la plus haute lue :
`auditSchemaVersion`) : la version 3 (P2-446) ajoute l'opération `generalisation`, la
version 4 (P2-637) l'opération `apercu_refus`, sans changer la forme canonique ; une
entrée est écrite à la plus basse version qui la décrit, donc les entrées d'avant
gardent leurs octets et leurs hachages. Ce que le branchement ne fait pas : journaliser l'aperçu, les
appels à `restore`, ni les refus d'`ecluse_ingest` (l'application peut les
écrire elle-même avec `enregistrerRefusIngestion`).

`AuditExporter.agrege` (P2-15) produit un agrégat de ce journal pour alimenter un
registre ou une analyse d'impact : matière première factuelle, comptes de faible
effectif remplacés par « moins de 5 » (seuil provisoire), mentions d'honnêteté
dans la sortie ; **ce n'est ni un registre ni une attestation de conformité**.
Un compte masqué ne doit pas se retrouver par soustraction (P2-26) : le nombre
d'entrées de la chaîne, qui publiait le total exact même sous « moins de 5 », suit
le masquage du total ; le total n'est communiqué que si aucune opération n'est
masquée ; et dès qu'un code de refus est masqué, le nombre de refus et le total sont
« non communiqué (recoupement) » (P2-719) : retenir seulement un second code, comme
avant, laissait retrouver le compte (sur 6 refus, dont 1 chiffré, ce 1). Vérifié par
énumération sur trois codes de 0 à 12 ; **reste connu** : quatre motifs présents dans un
journal de quatre entrées valent forcément 1 chacun.
Ces règles couvrent les sommes que l'export publie lui-même ; elles ne protègent pas
contre un attaquant qui connaît d'autres comptes (autres exports, journaux de
l'application) : le seuil reste provisoire.

**Rendu par case du gabarit AIPD (P2-329, spec P2-97, décision du 29 novembre,
points 1 et 2).** `AipdRendu.markdown` et `AipdRendu.texte` rendent un `AuditExport`
case par case, sous les trois rubriques du modèle d'AIPD de la CNIL (« Étude du
contexte », « Étude des principes fondamentaux », « Étude des risques liés à la
sécurité des données » ; aucun texte du modèle n'est repris, P2-441, spec P2-420).
Trois sortes de
cases : **E** (faits de l'export : comptes, types, versions, période, chaîne), **T**
(textes types, versionnés par `versionTextesAipd`, chacun suivi de « à valider par le
responsable de traitement ») et **R** (rendues vides, « au responsable de
traitement » : finalité, destinataires, durées, droits, sous-traitance…). Un journal
vide rend les cases E avec « aucune donnée sur la période », sans les omettre. Les
limites de `LIMITES.md` sont reprises en fin de rendu (liste `limitesAipd`, à relire
à chaque version : le détail de ce fichier fait foi). **Ce n'est pas une AIPD** : Écluse
est une mesure d'un traitement ; les textes types sont une base écrite sans avis d'un
DPO (décision du 7 novembre) et ne valent que relus par le responsable de traitement.
L'import JSON de l'outil PIA de la CNIL n'est pas visé (format non lu). Le rendu ne
contient que ce que l'export contient déjà : aucune valeur tirée d'un texte.

**Changement de moteur dans un journal (P2-202, spec P2-198).** `engine`
(version et détecteurs) reste dans l'empreinte chaînée ; un journal qui mêle
deux versions est valide, `AuditVerifier.verify` n'y change rien. C'est
l'export qui le signale : `AuditExport.moteurs` liste les valeurs distinctes
**dans l'ordre de première apparition** (pas alphabétique : `0.10.0` suit
`0.2.0`), chacune avec son rang (1, 2…) et le **jour** de sa première entrée ;
`changementsDeMoteur` compte les entrées dont `engine` diffère de la
précédente (un retour à une version antérieure compte pour un changement de
plus), et le texte dit « Le moteur a changé N fois pendant la période » dès que
N ≥ 1. Dans le JSON et le texte de l'export, N est masqué sous le seuil (« moins de
5 », P2-719) : 3 changements imposent 4 entrées. `AuditExport.changementsDeMoteur`
reste exact, et `AipdRendu` et `RapportDpo` l'affichent encore **sans masquage** ; la
liste des moteurs, elle, donne toujours un minimum (k moteurs, au moins k − 1
changements). **Aucun compte par version** (il serait retrouvé par soustraction,
P2-26) ni rang d'entrée. La comparaison porte sur la chaîne entière : un
changement de détecteurs sans changement de version est aussi un changement, et
une description tronquée à 200 caractères (nombre de détecteurs seul) ne voit
pas une liste qui change à nombre égal. Le journal n'écrit pas d'entrée
« changement de moteur » : le marqueur est déduit à la lecture, il n'est pas, à
lui seul, une preuve. Format de l'export passé en **version 2** à l'époque (`moteurs` est
une liste d'objets `rang`/`moteur`/`depuis`, nouvelle clé
`changements_de_moteur`) ; l'export écrit aujourd'hui `version: 3`
(`AuditExport.toJson`, qui ajoute notamment `generalisations` et `refus_apercu`).

Falsification de la chaîne (26 octobre 2026, 2 000 journaux synthétiques de 3 à 12
entrées, graine 42, script jetable) : toute modification d'un champ (comptes,
moteur, horodatage, rang), suppression au milieu ou de la première entrée, échange
de deux entrées ou duplication est détectée (0 non détecté sur 10 000 essais
environ) ; la troncature en fin de journal n'est **jamais** détectée (2 000 sur
2 000), comme annoncé. Une réécriture complète par qui contrôle le fichier n'a pas
été essayée : elle reste hors de portée d'un hash chaîné.

Le journal prouve la cohérence interne de la chaîne, pas la vérité des
événements. Les comptes révèlent la nature d'un document (deux NIR et un IBAN
évoquent un dossier de paie) et un horodatage rapproché des journaux d'une
application peut relier une entrée à une personne : **l'affirmation « ce
journal n'est pas une donnée personnelle » n'est pas validée** (avis d'un DPO
attendu ; ceci n'est pas un avis juridique). Le README parle d'un journal
« signé » : ce n'est pas le cas en v0 (le README a été corrigé en ce sens).

**Restauration sans coût quadratique (P2-82).** `Ecluse.restore` faisait un remplacement par jeton, soit « jetons × taille du
texte » : 12,5 s pour 10 000 mentions et 61,6 s pour 20 000 (mesuré avant correction). Il fait désormais un seul parcours des
segments `[...]` : 188 ms et 328 ms. Si une valeur du dictionnaire contient `[`, `]` ou `\`, l'ancien parcours est conservé, car
l'équivalence n'y est plus garantie. Équivalence vérifiée par un test différentiel contre l'ancien algorithme.

**Valeurs vides d'un champ étiqueté (P2-84).** `Prénom : Non renseigné` masquait « Non » et laissait « renseigné ». Une liste fermée de valeurs vides
(non, inconnu, néant, sans, idem, identique, anonyme, anonymisé, confidentiel, exemple, test, « à compléter »), comparées au mot entier, n'est plus prise pour un nom
derrière `Nom …` / `Prénom …` et les clés de données. Coût de fuite : un patronyme réel égal à l'un de ces mots (« Idem », « Néant »), négligeable.
**Décidé, non traité** (relecture du 1er novembre) : la clé JSON/XML nue `nom` / `name` (arbitrage du 27 octobre : elle désigne aussi un fichier ou un projet) ;
`Nom :` seul sans `Prénom` voisin (conception P2-36).

**Variantes de date de naissance (P2-83).** Trouvées par relecture indépendante, reproduites avant correction : mois français abrégés
(`janv.`, `févr.`, `fév.`, `avr.`, `juil.`, `déc.`, point facultatif), libellés `Naiss.` / `Naiss :` / `Naissance le` / `Naissance du`, et date compacte
`JJMMAAAA` après un contexte de naissance. Le contexte reste obligatoire : une date abrégée sans contexte (« réunion le 12 janv. 2027 ») n'est pas touchée.
**Non traité, décidé** : `Anniversaire :` (vœux et fêtes, faux positifs réels), année à deux chiffres séparée par des blancs (`né le 12 03 50`),
tableau aligné par espaces sans séparateur (colonne introuvable sans analyse de position).

**Quatre coûts quadratiques corrigés (P2-85).** Trouvés par relecture indépendante, mesurés avant correction : un chiffre suivi de milliers de blancs
(`_cleNommee` et adresse : deux `[ \t]*` séparés par un élément facultatif), une longue suite de minuscules suivie d'un point (regard arrière non borné du
séparateur « Prénom.Nom »), `sk-ant-` répété (clé OpenAI), `restore` avec une valeur contenant un crochet inoffensif (`jean[at]example.fr`). Tous ramenés à un coût
linéaire ; une clé OpenAI dont la première partie dépasse 512 caractères n'est plus reconnue (les clés réelles en font moins de 150).
**Mesuré, non traité** : (a) la résolution des jetons garde un coût « jetons × segments `[...]` » (5 000 téléphones + 40 000 crochets : 10 s ; un journal de 1 Mo
avec 80 000 segments : de l'ordre de la minute) ; (b) *corrigé par P2-400* : la restauration n'était pas toujours identique au texte d'origine quand deux noms adjacents étaient fusionnés en
une seule mention (`Dr Bernard Dr Costa`, `Marie Marie Marie`) ; sur main, ces deux textes se restaurent à l'identique (`Dr [NOM_1]`, `[NOM_1] [NOM_1.2]`, aucun avertissement nécessaire, sonde du 18 décembre 2026) ; (c) **entités numériques HTML et échappements
`\uXXXX`** (`jean&#46;dupont&#64;example&#46;fr`, `06&#32;12…`) ne sont pas décodés par l'ingestion : l'identifiant correspondant reste en clair, sans avertissement ;
(d) un journal d'audit importé n'est pas validé (`ts` arbitraire, clés de comptes libres) et l'export peut lever une exception.

**Liste de patronymes fournie par l'application (P2-243).** Une application qui
connaît ses patients ou ses salariés avant la première pièce peut les donner au
`Dossier` (`Dossier(patronymesConnus: PatronymesConnus([...]))`, puis
`ajouterPatronymes`). La liste amorce la deuxième passe de `NameDetector` comme un
patronyme établi par une pièce précédente. Ce qu'elle **ne fait pas**, et ce que
l'application déclenche en la fournissant :

- **Le journal ne la voit pas.** Aucun compte, aucun nombre d'entrées ni aucun
  champ ajouté : le schéma d'audit ne change pas (la taille d'une liste de
  patients est elle-même une donnée de l'application), et `descriptionMoteur`
  ne liste que des noms de détecteurs, qui ne changent pas. Une entrée de journal
  ne dit donc pas qu'une liste a servi.
- **Une liste est une liste de mots, pas de personnes.** Un nom qui est aussi un
  mot courant (« Petit », « Marchand », « Boulanger ») ou une commune (« Vesoul »)
  est masqué partout où il s'écrit avec une majuscule ou en capitales, y compris
  dans « Petit déjeuner » ; une commune fournie est masquée (décision du
  21 novembre). Mesure : 265 phrases de leurres, chacune seule dans son dossier,
  sont masquées à tort 265 fois quand la liste contient le mot, 0 fois sinon.
  Aucun budget de faux positifs ne tient pour un mot courant fourni comme nom.
- **La liste ignore les accents (P2-1827).** « Maelric » est masqué quand la
  liste porte « Maëlric », et l'inverse. Le coût suit celui des homonymes :
  « Côté » sur la liste masque aussi « cote », et « Cote » sur la liste masque
  aussi « côté » (« à côté »), partout, minuscules comprises ; de même
  « Marie » et « marié », « Marché » et « marche ». Un mot grammatical ou une
  particule (« le », « de », « ne ») n'est jamais pris pour l'écriture d'un nom
  (« Lê », « Dé », « Né »). Ne sont pas
  repliés : « œ », « æ » et les lettres hors de l'alphabet français courant.
- **La liste amorce aussi les minuscules (P2-1606, décision 375).** « vu
  verdier » est masqué. **Coût accepté** : le mot ordinaire homonyme d'un nom de
  la liste est masqué partout (« un petit effort » quand la liste contient
  « Petit »). Mesuré par `Ecluse.redact` avec un dossier neuf par texte : sur les
  200 phrases sans personne de P2-1553 où le mot n'est écrit qu'en minuscules,
  les 156 sont touchées quand la liste contient le patronyme qui est aussi ce mot
  (1 sur 156 avant). Sans liste, la sortie ne change pas.
  Dans une signature en minuscules après « cordialement », si un des deux mots
  vient de la liste, les deux sont masqués ; sinon la signature se lit comme
  sans liste. Le sas de la démo n'est
  pas concerné : les noms qu'il a appris sont aussi déclarés « déjà masqués »
  (`ajouterNomsDejaMasques`), et un nom déclaré ainsi garde sa règle de reprise
  (P2-1279), même s'il figure dans la liste. De même, un prénom
  qui s'écrit comme un sigle clinique (« Eva ») n'amorce pas les minuscules.
- **Comparaison mot à mot, sur les formes écrites dans la liste.** Un nom à
  particule ou à élision (« de La Fontaine », « L'Hermite ») est cherché en
  entier (P2-1063, décision 289), si le mot derrière la particule commence par
  une majuscule dans le texte et n'est pas un mot courant ; il reste alors aussi
  masqué dans un lieu homonyme (« Rue de La Fontaine »). Un pluriel ou une
  variante d'accent ne sont pas rattrapés.
- **Deux fautes de frappe seulement (P2-1840)**, pour un mot de la liste d'au
  moins six lettres : une lettre doublée (« Zelggof ») ou deux lettres voisines
  échangées (« Zeglof »), accents repliés. Une lettre oubliée, ajoutée, remplacée
  ou tapée à côté n'est pas rattrapée, ni un nom plus court, ni un nom composé
  avec trait d'union ou apostrophe. Un mot ordinaire à l'une de ces deux fautes
  d'un nom de la liste est masqué.
- **Une entrée de plusieurs mots vaut aussi pour chacun (P2-1574).** « Julie
  Zorbanec » ou « ZORBANEC Julie » (jusqu'à quatre mots) masquent « Zorbanec »
  et « Julie » écrits seuls, avec leur coût : chaque mot de l'entrée qui est aussi
  un mot courant ou une commune est masqué partout où il porte une majuscule
  (« Julie Petit » masque « Petit déjeuner »), et « Saint » d'un nom « Saint
  Martin » aussi. Ne sont pas retenus seuls : particules, civilités, titres,
  « née », « épouse », initiales, mots d'une lettre et sigles exclus écrits en
  capitales (une « EVA » d'une liste tout en capitales n'est donc pas rattrapée
  seule). Une entrée faite de particules et d'un seul autre mot (« de La
  Fontaine », « Le Gall ») reste cherchée en entier seulement : « Fontaine » écrit
  sans sa particule n'est pas rattrapé par la liste.
- **Deux noms de la liste côte à côte** (« Verdier Lenoir a confirmé ») donnent
  **un seul** jeton (une seule entité) ; une re-mention par un seul des deux noms
  reçoit une variante (`[NOM_1.2]`) et se restaure telle qu'écrite (P2-400).
- **Entrées refusées à la construction**, avec un motif et un nombre, jamais la
  valeur : vide, un seul mot d'une lettre, un sigle exclu du détecteur de noms
  **écrit en capitales** (« EVA », « HTA »), plus de quatre mots. Tout ou rien : une
  entrée refusée et la liste n'est pas construite. **P2-253** : une entrée écrite
  avec une majuscule initiale et des minuscules (« Eva ») est acceptée même si sa
  forme en capitales est un sigle exclu : une patiente prénommée Eva ne rend plus la
  liste entière inutilisable. Dans le texte, « Eva Martin est venue » est masqué ;
  le sigle « EVA 6/10 » en capitales n'est **jamais** masqué à cause de la liste
  (le mot en capitales reste exclu de la deuxième passe). Conséquence : une
  patiente « Eva » écrite en capitales n'est pas rattrapée par la liste seule :
  mesuré, « EVA MARTIN est venue » devient « EVA [NOM_1] est venue » (le prénom
  reste en clair) et « Pour EVA » reste intact. Écrit comme sigle, « EVA » est
  indiscernable d'une échelle de douleur ; c'est le choix du sigle protégé.
- **Aucun gain mesurable sur les corpus de dossiers** : le patronyme seul manqué y
  est déjà à 0 sans liste (P2-220). Le gain existe en première mention sans
  tournure reconnue (corpus `b` : 204 noms sur 400 en clair sans liste, 0 avec la
  liste exacte ou large) ; une liste **sans la bonne personne** ne change rien.
- **Copies.** La bibliothèque n'écrit rien sur disque et efface sa copie à
  `fermer()` ; l'application garde ses propres copies de sa liste, et l'opacité de
  `PatronymesConnus` (`toString`, pas d'`==`, `jsonEncode` refusé) protège de
  l'affichage accidentel, pas de la mémoire du processus.
- **Coût linéaire en la taille de la liste, à chaque pièce** : à 10 000 noms
  distincts, une passe sur 397 documents prend environ trois fois plus de temps
  qu'avec 0 nom (voir `bench/ETAT.md`).

**La liste dans la démo (P2-1561).** Dans la carte « Chez vous », sous « Votre texte », la page a
une liste « Personnes du service » (une personne par ligne, ou un fichier CSV lu par le navigateur). La démo ne
passe pas les lignes telles quelles : **chaque mot** devient une entrée (et la
ligne entière, jusqu'à quatre mots), civilités, titres de colonne et particules
seules mis à part ; un mot refusé (lettre seule, sigle en capitales) ou portant
un chiffre ou « @ » est écarté seul et compté. Conséquences : tout autre mot
d'un CSV (un service, une ville) est lui aussi masqué partout où il porte une
majuscule, et une personne nommée comme une particule ou un titre de colonne
(« Ben » à côté d'un autre mot, « Agent ») n'est pas retenue par ce mot. La
liste part avec la demande, vit dans le fil d'analyse et disparaît avec lui ; ni
disque, ni journal, ni message d'erreur. Elle reste dans le champ de la page
jusqu'à « Effacer la liste » ou la fermeture de l'onglet. Au-delà de 100 000
caractères, elle est refusée en entier. Le sas n'a pas ce champ. Mesuré sur les
200 documents de P2-1358 par `/api/process` : 28 mots de noms sur 539 en clair
sans liste, 0 avec la liste exacte du corpus, ce qui ne dit rien d'une liste
imparfaite (P2-1562 : en minuscules la liste ne sert à rien).


### IBAN à clé fausse écrit en groupes inhabituels (P2-300, 26 novembre 2026)

Un IBAN dont la clé mod 97 est fausse n'est retenu que s'il est écrit en groupes
usuels (4-4-…-4-3, ou la forme RIB 4-5-5-11-2 / 4-5-5-5-5-3) ou sans séparateur.
Écrit en autres groupes (par exemple par trois), il n'est **pas masqué** : sur le
témoin durci cette garde fait passer les faux accords de 10 à 2 documents sur 450
(`Ecluse.redact`), au prix de la sonde « trois » : 0/40 couverts. Ces 40 sont tous
**signalés** (« à vérifier », avertissement sans la valeur) ; aucun identifiant
annoté n'est perdu sur v3, libellé fort, OCR ni 200 000 documents.
Limites : un IBAN à clé fausse **précédé d'un libellé** et écrit en groupes
inhabituels n'est pas exempté de la garde.

**Les trois autres gardes de P2-272 (P2-276) signalent maintenant ce qu'elles
écartent (P2-304).** Un NIR à clé fausse ou un FINESS sans contexte suivi d'un
groupe court à lettre de confusion d'OCR (« … 85 I2 »), et un « code postal + mot
fait de chiffres et de confusions d'OCR commençant par une majuscule » (« 05214
OO1l »), sont pris pour un numéro de pièce plus long et **ne sont pas masqués** ;
`Ecluse.redact` les signale « à vérifier » (type, compte et positions, jamais la
valeur). Sonde de 118 candidats : 0 / 118 signalés avant, 118 / 118 après ; aucun
masquage ne change. Coût : 21 documents sur 5 000 du témoin durci portent cet
avertissement sans aucun identifiant (code pièce de la même forme), 1 négatif sur
1 000 du corpus à libellé fort. **Reste silencieux** (`agent/specs/P2-303.md`) : le
RPPS suivi d'une date, le SIRET et la TVA sans libellé ; chacun est une tâche à part.

**La garde `nir_coupures` signale aussi ce qu'elle écarte (P2-305).** Un NIR à clé
fausse écrit en groupes qui ne sont pas ceux d'un NIR ni cinq groupes de trois
(« 1850 5780 0608 436 ») n'est **pas masqué** ; `Ecluse.redact` le signale « à
vérifier » (compte et positions, jamais la valeur), sauf si une autre entité le
couvre en entier. Sonde de 40 NIR : 0 / 40 signalés avant, 40 / 40 après ; les 642
caractères sur 720 qui restent en clair le restent (aucun masquage ne change : 77
fichiers de prédictions identiques). Coût : 2 documents sur 5 000 du témoin durci
élargi (codes de colis) portent cet avertissement, 0 sur v3, libellé fort et
mots-nombres. Un NIR à clé juste n'est pas concerné (il est masqué).
NIR à clé fausse en groupes qui n'en sont pas (« 1850 5780 0608 436 ») et le RPPS
suivi d'une date ; chacun est une tâche à part.

**Le SIRET sans le mot « siret » et la TVA sans libellé sont signalés (P2-307).**
Quatorze chiffres de **clé de Luhn juste** sans le mot « siret » à moins de 40
caractères, et un numéro de TVA (« FR » + clé + SIREN) à clé fausse ou à lettre
sans « TVA » ni « intracommunautaire », **ne sont pas masqués** : un SIRET
d'entrepreneur individuel identifie pourtant une personne. `Ecluse.redact` les
signale « à vérifier » (type, compte et positions, jamais la valeur), sauf si une
autre entité les couvre en entier. Sonde de P2-303 (chemin `Ecluse.redact`) : 0 / 80
signalés avant, 80 / 80 après ; les 576 caractères sur 680 (SIRET) et 476 sur 520
(TVA) restent en clair : aucun masquage ne change. Quatorze chiffres de clé
**fausse** ne sont pas signalés (rien ne les distingue d'un nombre ordinaire).
Coût du signalement, et de ce que serait le masquage (un masquage porterait sur les
mêmes documents) : 0 document sur 215 080 des témoins (durci élargi 5 000,
mots-nombres durci élargi 5 600, 200 000 phrases sans personne, 480 « commune
suivie », v3 1 000, libellé fort 3 000). Ces témoins ne contiennent aucun
quatorze chiffres de Luhn juste hors libellé : le coût sur des textes naturels
(numéros de suivi, références de 14 chiffres, dont un sur dix passe Luhn) n'est
pas mesuré. La décision de masquer est au mainteneur.

**P2-323 (27 novembre 2026) : le SIRET de clé juste sans le mot « siret » et la TVA
sans libellé sont masqués (décision du 27 novembre, `DECISIONS.md`).** Type `siren` :
SIRET à confiance 0,5, TVA à clé fausse à 0,3. L'avertissement « à vérifier » de
P2-307 est conservé (compte et positions, jamais la valeur) et dit désormais
« masqué » et non « non masqué » : il n'est tu que si une entité à confiance
**forte** (≥ 0,9) couvre déjà le passage. **Masqué seulement écrit comme un
SIRET** (quatorze chiffres collés, ou 3-3-3-5) : une suite écrite autrement
(4-4-4-2, ou onze chiffres suivis d'un nombre que la compaction soude) reste
**signalée sans être masquée** ; sans cette restriction, un RPPS suivi d'un nombre
était lu « siren » dans 5 documents de plus du témoin « identifiant suivi » et le
moteur seul gagnait 4 faux positifs sur le corpus structurel recoupé (rejeu d'`etat.sh`
avant correction). Chemin mesuré : `Ecluse.redact`, graine 42.
Sonde de P2-303 (`bash bench/mesure_gardes_silencieuses.sh`) : TVA **40 / 40** masquées
en entier (0 / 40 avant) ; SIRET groupé **27 / 40** masqués en entier (0 / 40 avant), 13
signalés. **Limite qui demeure, non corrigée (fiche : « sonde 80 / 80, 0 caractère en
clair » non tenue)** : pour ces 13, le détecteur d'adresses lit les cinq derniers
chiffres suivis d'un mot (« 33565 puis ») comme un code postal et une commune, l'entité
adresse est plus longue que le SIRET (20 contre 17 caractères) et `resolveOverlaps`
garde la plus longue : les neuf premiers chiffres (le SIREN) restent en clair, signalés ;
156 caractères sur 221 en clair (576 / 680 avant). Coût mesuré
(`bash bench/mesure_references_14.sh`, 3 000 textes logistiques sans donnée personnelle) :
**186** références de quatorze chiffres masquées à tort sur les 206 de clé juste (144
collées, 42 groupées 3-3-3-5 ; les 20 écrites 4-4-4-2 sont signalées, non masquées) et
**600 / 600** TVA ; 206 SIRET et 600 TVA signalés comme avant. Témoins propres
(`bash bench/mesure_siret_tva_a_tort.sh`, avant / après) : **0 / 214 560** documents
avec une entité `siren` en plus (témoin de 480, 200 000 phrases sans personne, durci
élargi 5 000, mots-nombres durci élargi 5 600, commune suivie 480, libellé fort 3 000) ;
v3 : 72 / 72, inchangé. 200 000 documents d'identifiants rejoués par `Ecluse.redact` :
prédictions identiques octet pour octet, rappel 100 % sur les cinq types (0 % de fuite
tenu). Le coût sur des textes réels (numéros de suivi, références de quatorze chiffres)
n'est pas mesuré : environ une sur dix passe Luhn (P2-311).

**P2-324 (27 novembre 2026) : le SIRET groupé que recouvrait une « adresse » est
masqué en entier.** Les 13 cas de la sonde de P2-303 (`siret_sans_mot`, « 449 562 131
33565 puis signature ») : le détecteur d'adresses lisait les cinq derniers chiffres et le
mot suivant comme code postal et commune, et l'adresse (20 caractères) l'emportait sur le
SIRET (17). Règle ajoutée, et elle seule : une adresse qui **commence à l'intérieur** d'un
SIRET de clé juste écrit collé ou en 3-3-3-5 (avec ou sans le mot « siret ») est écartée
par `AdresseDetector` ; `resolveOverlaps` n'a pas changé. Chemin mesuré :
`Ecluse.redact`, graine 42. Sonde (`bash bench/mesure_gardes_silencieuses.sh`) : SIRET
groupé **40 / 40** masqués en entier et **40 / 40** signalés (27 / 40 avant), 0 caractère
en clair (156 / 221 avant) ; TVA 40 / 40 inchangée. `bash bench/etat.sh` rejoué en entier :
`controle_etat.py` conforme, aucune ligne ne change (adresses : réaliste 159 / 159,
adversarial 155 / 155, balayages CEDEX et communes inchangés). **Limite** : un SIRET de
clé juste écrit autrement (4-4-4-2, ou soudé à un nombre voisin) reste signalé sans être
masqué (P2-323) ; une vraie adresse dont le code postal tomberait à l'intérieur d'un
SIRET de clé juste n'existe pas dans les corpus, mais ne serait plus lue.

**P2-309 (27 novembre 2026) : un identifiant qui finit au milieu d'une date
complète est signalé.** `DigitCompaction` écarte, pour tous les détecteurs, un
candidat dont les deux derniers chiffres ouvrent une date complète en chiffres
(« NIR 1 85 05 78 006 084 12/03/2024 ») : ses derniers chiffres sont lus comme le
jour de la date. Un NIR, un RPPS ou un FINESS de clé juste écrit ainsi **n'est pas
masqué**. `Ecluse.redact` le signale désormais « à vérifier » (type, compte et
positions, jamais la valeur), sauf si une autre entité le couvre en entier. Aucun
masquage ne change. Sonde de P2-309 (chemin `Ecluse.redact`, identifiants
fabriqués, clés calculées) : NIR 156 / 156, RPPS 160 / 160, FINESS 400 / 400
signalés après, aucun avant (l'avertissement n'existait pas). Un IBAN n'est pas
concerné par les groupements usuels (dernier groupe de trois caractères, ou
paires) : aucun cas constructible. Les candidats de clé fausse ne sont pas
signalés. Coût : 10 documents sur 4 800 du témoin « identifiant suivi » portaient
l'avertissement, tous à tort (l'identifiant réel y est déjà masqué en entier sous
un autre type ; la lecture NIR du même nombre mord sur les chiffres de la date) ;
**2 depuis P2-312** : l'avertissement n'est plus émis quand une entité à confiance
≥ 0,9 masque déjà les chiffres d'identifiant ; les 2 restants (FINESS sans libellé,
confiance 0,5) ont la forme de 16 cas de la sonde RPPS où il est le seul signe d'un
RPPS en partie en clair, et sont conservés ;
0 document sur 14 080 des autres témoins rejoués (durci élargi 5 000,
mots-nombres durci élargi 5 600, « commune suivie » 480, v3 1 000, libellé fort
3 000). Les 200 000 phrases sans personne n'ont pas été rejouées. L'ADELI, qui
passe aussi par la compaction, n'est pas couvert (hors fiche).

### Reste d'un identifiant écarté au chevauchement (P2-366, P2-371, 4 décembre 2026)

`resolveOverlaps` garde, comme avant P2-366, le morceau d'un identifiant structurel écarté
des deux côtés de son gagnant (« 12 » de « N° FINESS : 12 785 847 0 1250 jours », P2-362),
sauf si le gagnant est plus sûr que lui. P2-366 avait essayé de ne garder que la **tête** ;
la sonde a montré que cela laisse en clair la queue d'un FINESS précédé d'une date lue
comme un téléphone (« Finess : 03/09/2026 66 625 276 2 », 7 chiffres sur 9, 44 documents
sur 400) et masque à tort un nombre ordinaire devant un NIR valide. Le choix est annulé
(P2-371) : une fuite pèse plus qu'un masquage en trop (principe 0).

Restes connus, mesurés sur le témoin « morceau écarté »
(`bench/generate_corpus_morceau_ecarte.py`, graine 42, chemin `Ecluse.redact`) :

- **Un nombre ordinaire collé après un identifiant est parfois masqué à tort** :
  27 documents sur 720 (RPPS pointé, NIR à clé fausse, FINESS libellé, FINESS sans libellé).
  La piste (ne pas garder la partie qui précède une unité : « euros », « jours », « ans »,
  « lits », « mg ») demande le texte au résolveur, qui ne reçoit que des entités : elle
  touche les appelants de `resolveOverlaps` hors du périmètre de P2-371.
- **FINESS sans libellé devant une fenêtre RPPS plus sûre** : la tête (« 93 » de
  « 93 726 167 5 3645 jours ») reste en clair, 9 documents sur 720.
- **RPPS libellé groupé 1-2-2-2-2-2 précédé d'un nombre séparé par une espace ou un saut
  de ligne** (« RPPS : 78 1 52 21 70 77 95 ») : identifiant resté en clair, fuite ancienne
  (identique sur `main`), non traitée ici.

### Nombre groupé pris pour un FINESS (P2-383, P2-390, 5 décembre 2026)

Un nombre écrit en groupes 3-3-3 (montant, numéro vert, référence) dont les neuf chiffres
forment par coïncidence un FINESS à clé valide est masqué, même sans le mot « FINESS »
(« Facture : 1 234 567 890 124 euros. », « 0 800 850 547 »). Deux filtres ont été essayés
(un « 0 » isolé devant, une unité derrière) : chacun laissait en clair, dans un autre
contexte, un vrai FINESS. Le masquage en trop est donc conservé (principe 0).

### Mot du soin en capitales pris pour « NOM, Prénom » (P2-377, P2-379, 5 décembre 2026)

Un mot du soin ou un sigle écrit en capitales devant « , Prénom » (« CAF, Pierre… »,
« PLANNING, Marie… ») est masqué comme un patronyme. Cinq tentatives de l'écarter ont
chacune laissé passer un vrai patronyme (homonyme INSEE, nom abîmé par un chiffre, nom écrit
avec un tiret). Le masquage en trop est conservé (principe 0).

### Commune homonyme et grande commune sous un nombre (P2-391, 5 décembre 2026)

Deux faux positifs sont **assumés** (principe 0) :

- Une commune qui est aussi un mot courant (« Mer », « Eu », « Y », « Tours », « Orange »,
  « Sens »…) est masquée quand elle suit un code postal de son département, même sous une
  ligne qui n'a rien d'une adresse (« Total 3⏎37000⏎Tours », « Score⏎84100⏎Orange »).
- Une grande commune est masquée après un nombre même si ce nombre n'est pas un code de son
  département (« RIB 30006 00001⏎Paris » est masqué).

Deux exceptions ont été essayées puis retirées, chacune remettant de vraies adresses en clair
(même échec que P2-375) : lire la ligne d'avant pour exclure un « libellé chiffré » (720 vraies
adresses, « Lot 3 », « PAGE Inès » au-dessus d'un homonyme) et contrôler le département d'une
grande commune après un nombre (696 cas, dont « Mme Inès Durand⏎BP 42 17100⏎Aix-en-Provence » :
un code qui ne correspond pas à la commune est d'abord une faute de frappe dans une vraie
adresse). Seul reste corrigé : les 109 communes à « œ », absentes de la table (la clé vient du
libellé, ligature développée), ce qui masque davantage.

### Chiffre isolé après un téléphone daté (P2-404, 6 décembre 2026)

Dans « Vu le 05/01/1999 03 11 08 25 55 5 fin », le numéro de téléphone est masqué, mais le chiffre
seul qui le suit reste en clair. Avant P2-404, ces onze chiffres étaient masqués ensemble par une
lecture RPPS ou NIR fortuite (clé valide par coïncidence), et huit chiffres du vrai numéro restaient
en clair dans d'autres formes. Un chiffre seul n'identifie personne : on accepte ce compromis.

### Exclusions de paires de `prenomsInsee` (P2-415, 6 décembre 2026)

Quand l'option `prenomsInsee` est active (elle l'est par défaut depuis P2-615), les paires « Paris Cedex »
et « Patient Stable » ne sont plus prises pour un « Prénom Nom ». Conséquence assumée : une vraie
personne qui porterait le patronyme « Cedex » ou « Stable » après un prénom ne serait pas masquée
par cette option (sonde sur #748, 5 cas ; mesurée avant P2-615, quand l'option était encore désactivée par défaut). Test : `prenoms_insee_paires_test.dart`.

### Rapport d'activité pour le DPO (`RapportDpo`, P2-422, 6 décembre 2026)

`ecluse_audit` rend une page HTML locale (une feuille A4, deux au plus) à partir d'un `AuditExport`
seulement : aucune valeur, aucun jeton, aucun script, aucun lien, aucune ressource externe, aucune
horloge (même export, mêmes octets). Ce qu'elle ne dit pas, et que la page répète elle-même :

- ses quantités sont des **appels** à `Ecluse.redact` et des détections, pas des documents ni des
  personnes ;
- les **avertissements du moteur ne sont pas journalisés** (le schéma d'audit n'en contient pas) : le
  rapport ne peut ni les compter ni dire qu'il n'y en a pas eu ;
- les **refus de lecture d'un fichier** n'y figurent que si l'application les a écrits dans le journal :
  « 0 » ne veut pas dire que rien n'a été refusé ;
- aucun total, aucune moyenne, aucun pourcentage (un nombre dérivé permettrait de retrouver un compte
  masqué) ; le seuil « moins de N » est celui, provisoire, de l'export ;
- les légendes et l'ordre des sections n'ont pas été relus par une référente RGPD ; la mise en page à
  l'impression (Chrome, Firefox, A4) n'a pas été vérifiée à la main.

### Canaux numériques composables du journal d'audit (P2-423, décision 73, 6 décembre 2026)

Les sorties du journal (export texte et JSON, AIPD, rapport DPO) ne recopient **aucune valeur tirée
d'un texte traité** : types connus seulement, moteur de forme stricte dont les noms de détecteurs sont
connus, horodatage relu, comptes bornés. Ce que ces bornes **ne garantissent pas** : les nombres
affichés (comptes, versions, nombre de détecteurs) sont ceux que l'application a écrits dans le journal.
Une application qui détourne délibérément l'API (`enregistrerMasquage`, `enregistrerRefusIngestion`,
moteur à la main) peut y composer des chiffres arbitraires, donc y faire passer un identifiant
découpé : plusieurs moteurs successifs dont les versions mises bout à bout forment un NIR, plusieurs
types dont les comptes se concatènent, une somme de comptes, un nombre de détecteurs accolé à une
version. Les cas de la sonde sont dans les commentaires de la PR #760 (rapports du 6 décembre,
« Cas non OK »).

Choix : **ne pas ajouter de nouvelles bornes** (chaque borne fermée a laissé une composition voisine
ouverte). Écluse n'écrit jamais ces nombres elle-même à partir d'un texte ; `Ecluse.redact` ne produit
que des comptes et une description de moteur issus de ses propres détecteurs. Le risque ne concerne
qu'une application qui écrit dans le journal un nombre qu'elle a tiré d'un texte, c'est-à-dire un
code d'application malveillant ou fautif, contre lequel le journal ne protège pas. Les sorties le
disent (pied du rapport DPO, case 2.1 de l'AIPD). Un journal destiné à être transmis hors de
l'organisation doit être produit par `Ecluse.redact` seul.

### Fusions des 9 et 10 décembre 2026 : ce qui reste en clair (P2-491, décision 95)

Cette section reprend, fusion par fusion, ce que chaque PR laisse en clair, avec sa mesure et son chemin.
**Chemin par défaut : `Ecluse.redact`, donc le texte que reçoit le LLM**, sauf mention contraire. Tous les
corpus et toutes les phrases sont synthétiques ; une mesure de forme ne donne pas une fréquence réelle.
Les chiffres sont ceux des PR citées, non rejoués. Les comportements marqués « vérifié » ont été rejoués le
10 décembre 2026 sur `main` (`532a581`, phrases synthétiques, `Ecluse.redact`). Aucune promesse nouvelle : ce qui
n'est pas écrit ici comme masqué ne l'est pas.

**Commune suivie de son code postal, sans voie (P2-458, #823).** « Né à Dole (39100) » et « Domicile : Vesoul
70000 » sont masqués comme lieu (vérifié). Restent en clair :
- un texte tout en capitales sans ponctuation devant (« NE A DOLE (39100) ») ;
- une commune derrière un mot à majuscule ou une liaison (« Ime de Dole (39100) », « Claire Martin Dole (39100) ») ;
- une commune frontalière dont le code postal relève d'un autre département (déjà écrit pour P2-386) ;
- une commune écrite en minuscules (« dole (39100) »), non vérifiée par la PR.

Faux positifs assumés : une vraie commune homonyme d'un mot courant, suivie d'un code de son département, est
masquée (« Port », « Pont », « Bois », « Mont », « Val »). Mesure de #823, première version (témoins générés,
`Ecluse.redact`) : mots d'usage 22 sur 6 060 (0,36 %), jours et mois 8 sur 5 454 (0,15 %) ; budget de 10 % tenu.
Une liste fermée d'étiquettes et de mots d'usage écarte les cas relevés par la sonde (« Salle 88100 », « Mont
64300 » en début de phrase restent lisibles, vérifié ; après « à », « né à Mont (64300) » est masqué). **Une liste fermée
réduit ce risque sans l'annuler** : sur une seconde liste de 179 mots courants, 30 sont des clés de commune et 28
d'entre eux sont absents des listes (« Barre », « Chaise », « Chaume », « Colombier », « Verger »…) ; chacun, en
début de phrase et suivi d'un code de son département, **reste masqué à tort** (mesure de #823, reprise 1). La garde
de couverture ne contient pas ce motif : elle ne prouve que l'absence de régression.

**Sigles d'établissements du soin (P2-454 #813, P2-462 #824, P2-463 #828).** HAD, SAVS, SAMSAH, CMP, CMPP, SSR,
CATTP, PASA, SAAD, SMR, CSAPA, CHRS et « Hôpital de jour » suivis d'un nom sont masqués comme établissements.
P2-462 admet l'espace insécable (U+00A0, U+202F) entre le sigle et le nom, dans les guillemets français, et un
sigle derrière un mot outil (liste fermée de 24 mots : « au », « le », « chez », « rendez-vous »…) ; une lecture
ajoutée ne commence jamais dans une voie (« 12 rue du CMP⍽Vesoul »). Mesure de #824 : 155 cas, 114 en clair sur
l'état précédent, 0 maintenant ; grille de 39 000 textes (additivité) : 0 moins masqué. Ce qui reste en clair :
- **« Foyer⍽Les Tilleuls »** : ce point est **périmé**. P2-487 est fusionnée (décision 93, #843) ; rejoué sur `main`
  avec `Ecluse.redact`, « Il travaille au Foyer⍽Les Tilleuls. » et « … à la Clinique⍽Les Tilleuls. » donnent
  `…au [ETABLISSEMENT_1].` et `…à la [ETABLISSEMENT_1].` (P2-607, 12 décembre 2026, 2 phrases seulement) ;
- **« 2 rue du CH⍽Nord »**, **« Mme Marie Dans CMP Vesoul »**, **« Le CMP⍽ᶠAdultes, Vesoul »** : fuites anciennes,
  non traitées (#824, reprise 2) ;
- **un sigle suivi d'un jour, d'un mois ou d'un qualificatif de la liste fermée de P2-463** (Lundi à Dimanche, mois,
  « Mobile », « Adulte(s) », « Renforcé », « Spécialisé », « Territorial »…) n'est plus masqué : « au CMP Lundi »,
  « le SAMSAH Renforcé » restent lisibles (vérifié). **Un établissement réellement nommé « SAVS Mobile » ou « CMP Adulte » n'est
  donc pas masqué** (vérifié) : compromis de la fiche. Mesure de #828 (jeu reconstruit de 198 phrases, 12 sigles, non
  versionné) : 132 phrases à jour, mois ou qualificatif, masquées avant et lisibles maintenant ; 66 phrases à nom de
  lieu ou mot hors liste (Vesoul, « Les Tilleuls », « Domicile », « Hiver », « Alzheimer »…) masquées avant et après.
  Ces 66 comprennent des faux positifs possibles non traités (« SAVS Domicile ») : liste volontairement fermée,
  dans le doute on masque. La garde de couverture est aveugle à « sigle + jour » (aucun corpus ne le contient).

Faux positifs connus après P2-462 : 2 sur les 73 témoins de la sonde, « UHR Mer » (« Mer » est une commune) et
« IEM Octobre Rose » (« Rose » est un prénom). Un mot hors liste suivi d'aucune donnée ne se distingue pas d'un
patronyme par sa forme : il est masqué. Un mois suivi d'un nom propre est absorbé avec le nom (« Au CMP Mars
Claire Martin ») : masqué, sans fuite. Coût à 64 Kio (`Ecluse.redact`) : 958 ms sur `main`, 1 016 ms avec P2-462 (+6 %).

**Mot capitalisé derrière un patronyme à particule en capitales (P2-456 #814, P2-467 #826).** P2-456 masque le
mot qui suit « Prénom NOM À PARTICULE » (« Claire LE FORT Roux »). P2-467 le laisse lisible quand c'est : une
étiquette de formulaire (liste fermée : « Adresse », « Tél », « Rpps », « Adeli », « Ipp »…), un mot d'usage du
soin ou du courrier (« Prescription », « Synthèse », « Rapport », « Ordonnance », « Hospitalisation »), un type
d'établissement (« Institut », « Préfecture », « Tribunal », « Gendarmerie », « Atelier ») ou un sigle en casse
de titre (« Savs »). La donnée qui suit l'étiquette reste masquée (« Adresse » lisible, adresse masquée).
- **Les mots homonymes d'une commune ou d'un prénom restent masqués** (« Claire LE FORT Lure »), par principe 0
  (décision 49) : 21 patronymes-communes de la sonde sur 21 masqués. Le prix est que les 8 témoins « commune » sur
  40 du corpus de P2-468 restent masqués à tort, comme sur `main`.
- Mesure (`Ecluse.redact`, corpus de P2-468, 480 documents, graine 42) : 25 documents moins masqués que `main`, 0
  plus masqué, tous des mots non personnels (aucun patronyme inventé, aucune donnée d'étiquette démasquée) ; sans
  P2-467, 40 faux positifs de ce corpus, 2 après la première version de la PR.
- Hors périmètre, donc encore masqués à tort : 16 mots relevés par la sonde (« Excusée », « Sortante »,
  « Admission », « Domicile », « Projet »…) et les étiquettes de naissance en casse de titre ; toute étiquette,
  tout mot d'usage ou type d'établissement absent des listes fermées.
- Fuite connue, non traitée : 178 patronymes sur 240 du corpus de P2-468 (lignes suivantes et ponctuation)
  restent en clair, sur `main` comme avant P2-467 (mesure de #826, première version).
- **Nom à particule multiple** : « Mme Anne VAN DER BERG » n'est plus coupé, il sort `[NOM_1]` en entier
  (rejoué le 26 décembre 2026 ; fiche P2-489, décision 94).

**Fonctions du médico-social : rappel et faux signalements (P2-471, mesures P2-476 #835 et P2-477 #836).** Chemin :
`Ecluse.redact(riskReference: …)`, rapport lu dans `indicesNonChiffres` ; corpus de 200 puis 231 textes, graine 42, rappel
**de forme** (non une fréquence réelle).

| Famille | Résultat | IC95 % (Wilson) |
|---|---|---|
| fonction de la liste fermée (60 textes) | 60 sur 60 signalées | 94,0 à 100 |
| mesure de protection de la liste (20) | 20 sur 20 | 83,9 à 100 |
| fonction courante **hors liste** (60 textes, 30 formes) | 2 sur 60 (3,3 %), par hasard | 0,9 à 11,4 |
| mot de la liste dans un autre sens (40 textes, 12 gabarits) | 37 sur 40 signalés à tort | 80,1 à 97,4 |

- **Non vues** : 29 fonctions sur 30 testées hors liste (psychologue, assistante sociale, AESH, éducateur de jeunes
  enfants, veilleur de nuit, infirmière coordinatrice, ergothérapeute, TISF, personne de confiance…), et « moniteur-éducateur »
  avec trait d'union (la liste porte « moniteur éducateur »). Les fonctions écrites en toutes lettres (« aide
  médico-psychologique ») ne le sont pas : seuls les sigles AES et AMP sont lus.
- **Signalées à tort** : « tuteur de stage », « tuteur » d'une plante, « curateur » d'un musée, « tutelle du
  ministère », « mesure de protection des données », « AES » (accident d'exposition au sang), « AMP » (cyclique).
  Le rapport dit que les indices sont non chiffrés ; il ne dit pas que le sens peut être autre. La correction
  (P2-481, #840) est en cours de relecture et **n'est pas fusionnée** : rien ne l'annonce ici.
- **Fonction absorbée dans le jeton de nom** : « L'AES Nora Hérisson a appelé » devient « l'[NOM_1] a appelé » ; le
  rapport ne voit plus la fonction. 21 textes sur 231 (9,1 %, IC 6,0 à 13,5), **tous** des sigles AES ou AMP en
  forme « article + sigle + prénom nom » (AES 14 sur 39, AMP 7 sur 39) ; 0 sur 153 pour les autres fonctions.
  « AMP Sophie Brunet » sans « L' » donne « AMP [NOM_1] », signalé. Le texte envoyé au LLM n'y perd rien (la
  fonction part avec le nom) : c'est le **rapport** qui perd l'indice, pas la protection.

**Établissement médico-social écrit sans sigle (P2-478, #837).** Chemin : `Ecluse.redact` (sans rapport de risque) ; fuite = mot
distinctif du nom visible. 510 textes, noms fictifs, graine 42.
- **Remesuré le 16 décembre 2026 sur `main` (P2-626), même corpus et même graine 42, chemin `Ecluse.redact`** (le texte
  masqué est reconstruit à partir des positions des entités rendues, `Ecluse.redact` ayant produit ces entités) : type **en
  minuscules** après un article (« le foyer Les Tilleuls », « la clinique des Cerisiers ») : mot distinctif en clair
  **0 sur 210** (IC95 % 0 à 1,8), pour les sept types ; type **capitalisé** : **0 sur 210** (IC 0 à 1,8), y compris
  « Maison d'Accueil Spécialisée » et « Établissement et Service d'Aide par le Travail » en toutes lettres ;
  témoin avec sigle : 0 sur 60. (La ligne « type seul sans nom : jeton posé à tort 0 sur 30 » publiée par P2-626 était
  **fausse** : le banc d'alors ne reconstruisait pas les jetons, donc le compteur restait à 0 ; corrigée par P2-631
  ci-dessous.)
- **Mesure d'origine (P2-478, avant les corrections, donnée pour l'historique, plus valable)** : type en minuscules en clair
  210 sur 210 ; type capitalisé 60 sur 210 en clair (30 sur 30 pour « Maison d'Accueil Spécialisée » et « Établissement et
  Service d'Aide par le Travail ») ; type seul : jeton à tort 9 fois sur 30. P2-482 a traité le type en minuscules et les
  formes longues ; la cause de la baisse du jeton à tort sur le type seul n'a pas été cherchée ici.
- **Type seul sans nom (« le foyer », « l'IME ») remesuré le 16 décembre 2026 sur `main` (P2-631), même corpus et graine 42,
  chemin `Ecluse.redact` (texte masqué et table de correspondance lus dans le résultat, pas reconstruits)** : jeton
  d'établissement posé à tort **9 sur 30** (30 %, IC95 % 16,7 à 47,9), comme à l'origine (9 sur 30) ; **les 9 jetons avalent
  un ou plusieurs mots voisins** (9 sur 9, IC 70,1 à 100) : « Orientation vers l'IME après la sortie de l'hôpital. » →
  `Orientation vers l'[ETABLISSEMENT_1] de l'hôpital.` (5 sur 5, « après la sortie » avalé) ; « Réunion de synthèse prévue dans
  l'IME jeudi. » → `…dans l'[ETABLISSEMENT_1].` (4 sur 5, « jeudi » avalé). Les quatre autres gabarits (« dans le foyer. »,
  « dans la clinique ce matin. », « destinataire : la résidence. », « dans l'ESAT, en équipe de jour. ») : 0 sur 20. Sens :
  sur-masquage (principe 0), pas une fuite ; le coût est un mot de contexte perdu pour le LLM, et un jeton posé sur un type
  qui n'identifie personne. Cause non cherchée (mesure, aucune correction). Commande :
  `bash bench/mesure_type_seul_mot_suivant.sh` (voir `bench/mesure_type_seul_mot_suivant.py`). Corpus écrit par le projet :
  deux gabarits sur six déclenchent le défaut, la part des textes réels n'est pas mesurée.
- Ce corpus a été écrit par le projet : 0 sur 210 dit que **ces formes-là** sont lues, pas qu'un nom d'établissement écrit
  autrement l'est.
- La mesure ne dit pas quelle part des dossiers réels écrit ainsi.

**Colonne « Date » nue par le chemin fichier (P2-479, #839 ; complète P2-473).** Chemin : `ingestFile` puis
`Ecluse.redact`. `.csv`, `.tsv` et `.html` sont lus comme texte brut : le texte masqué est **identique octet pour
octet** au texte brut de P2-470 (150 sur 150 et 50 sur 50 tableaux). Seul `.docx` a un chemin tableau (cellules
séparées par des tabulations) et donne les mêmes chiffres que le CSV. Corpus de 200 tableaux, 3 dates chacun, graine 42 :

| Groupe | Format | Dates entièrement en clair | IC95 % |
|---|---|---|---|
| colonne « Date » nue (450 dates) | csv, tsv, docx | 424 sur 450 (94,2 %) | 91,7 à 96,0 |
| colonne « Date » nue | html | 450 sur 450 | 99,2 à 100 |
| témoin « Date de naissance » (150 dates) | quatre formats | 0 sur 150 | 0 à 2,5 |

Les trois dates d'un tableau ne sont pas indépendantes : les intervalles sont indicatifs. **Les 26 dates qui ne
sont pas en clair sont mal masquées, pas protégées à dessein** : dans la disposition « Dossier ; Service ; Date »
(date numérique en dernière colonne), la ligne suivante commençant par un numéro de dossier à quatre chiffres,
« 17/05/2024⏎1307 » est lu comme un **téléphone** de dix chiffres : il devient « 17/[TELEPHONE_1] », le jour reste
visible, le mois, l'année **et le numéro de dossier suivant** partent (vérifié sur `main`). Le 94,2 % dépend de
cette forme construite (numéros de quatre chiffres commençant par 1). ODT, PDF à tableau et un DOCX réel de Word
ne sont pas mesurés. **« Colonne Date en clair » n'est donc pas une promesse de « toujours en clair »**, ni de
« jamais partiellement masquée ».

**Documents à plusieurs personnes et rapport de risque (P2-480, #841, T6 de la spec P2-443).** Chemin :
`Ecluse.redact(riskReference: …)`, corpus de 400 textes par jeu, graine 42. Le rapport refuse d'évaluer un texte
où plusieurs quasi-identifiants du même type ne peuvent pas être attribués à une personne : sur le corpus
adversarial, 172 textes sur 400 (43 %) sont « non évaluables » (« plusieurs QI du même type » 96 sur 400, 24,0 %) et
**108 documents sur 108** de deux personnes ou plus le sont. Les corpus réaliste, témoin et dossiers : 0 sur 400
(une personne, ou aucun QI). Le corpus adversarial est fait de pièges : ce ne sont pas des fréquences réelles. Sur 200
textes à attribution connue (419 personnes), le comportement actuel (refus maintenu) refuse 379 personnes sur 419
(90,5 %). **Rien n'a changé** : le choix entre ce refus et une attribution par proximité reste au mainteneur ; une
attribution « dans la même phrase » perdrait des QI sans le dire (40 sur 419 personnes, risque sous-estimé) et
n'est pas retenue.

**Date de référence et règle « date + âge » (P2-474 #832, P2-475 et P2-488 #846).** Voir le détail en
[5.2.5](#525-variantes-décriture--noms-dates-civilités-voies-cedex). En bref : **par défaut, désactivée** ; sans
`dateDeReference`, 71,5 % des dates de naissance implicites de P2-470 (143 sur 200) partent en clair par `Ecluse.redact`, la démo et le
sas ; avec l'option, 0 % (0 sur 200) depuis P2-509. Ce 0 vaut pour les quatre gabarits de ce corpus seulement : sur
les variantes, avec l'option, la date reste en clair quand l'âge est écrit en toutes lettres (73 sur 100), quand
l'année a deux chiffres (74 sur 100) et quand l'âge ne concorde pas (+ 2 ans : 67 sur 100 ; − 3 ans : 76 sur 100 ;
ces deux derniers cas sont voulus). Elle laisse aussi en clair une date et un âge sans personne désignée
(« Le 14/03/1958, 68 ans »), un nom inconnu du détecteur de noms (sauf « Nom - D - N ans » en tête de phrase et « Le
résident (D) a N ans ») et une personne sur une autre ligne. Elle n'est pas active par défaut parce qu'elle masque à
tort : sur 226 témoins écrits pour P2-853, 147 dates (65,0 %) sont masquées avec l'option et pas sans, **12 familles
sur 13 au-dessus de 10 %** (seule « point-virgule » est à 0 %). Ces témoins ont un âge toujours cohérent avec la date,
le cas le plus défavorable : ce n'est pas une fréquence d'usage. Sur les quatre familles non-naissances de P2-470 :
0 sur 200 chacune.

Rejoué le 22 décembre 2026 (P2-864, `main` `6e4ac1d`), graine 42, date de référence 31/12/2026, chemin démo et sas :
`bench/generate_corpus_dates_sans_naissance.py --n 200 --seed 42`, puis `bench/mesure_date_age_option.dart` et
`bench/score_date_age_option.py` (`Ecluse.redact` sans option : `bench/mesure_dates_sans_naissance.dart`) ;
`bench/mesure_date_age_variantes.py generer --n 100 --seed 42`, puis le même
script Dart et `scorer`. Témoins : annexes A et B de `agent/specs/P2-853.md` (`Ecluse.redact`, référence
9 décembre 2026, aucun tirage).

**PDF à polices Type3 (P2-466 #834).** Le refus `imbrication_excessive` (plus de huit niveaux de formulaires, motifs
ou procédures de glyphe) est décrit au [§ 4](#4-fichiers-pris-en-charge-ecluse_ingest). **Sur-refus corrigé par
P2-813 :** une police Type3 comptait pour un niveau même quand aucun de ses glyphes n'ouvrait de ressource, et une page
plate était refusée dès 9 polices Type3 (mesure P2-806, dont des figures `matplotlib`). Ces PDF sont lus. Neuf vrais
niveaux restent refusés. Un glyphe que la mesure ne sait pas décoder garde l'ancien compte.

Ce que cette section ne dit pas : aucune mesure sur de vrais dossiers, aucune fréquence réelle, aucun chiffre de
sonde non versionné rejoué (le rapport de la sonde de #828 et la liste des 73 faux positifs de #826 n'étaient pas
disponibles aux auteurs des PR).

### Refus motivés de PDF sains et sur-masquage accepté depuis le 10 décembre 2026 (P2-534, décision 106)

Cette section liste, pour un DPO, ce que les fusions des 10 et 11 décembre 2026 (#854 à #905) font **en plus** de ce
qui précède : des PDF lisibles que l'ingestion refuse désormais avec un motif (partie A), et des mots sans donnée
personnelle que le moteur masque à tort, par choix (partie B). Chaque ligne donne sa forme, un exemple synthétique, la
PR et la décision. **Aucune promesse nouvelle** : une forme qui n'est pas écrite ici comme refusée ou masquée ne l'est
pas. Tous les exemples sont inventés ; les chiffres viennent des PR citées, sauf ceux marqués « rejoué » (rejoués le
11 décembre 2026 sur `main` à `22fc6f4`).

#### A. Refus motivés de PDF sains, acceptés (décisions 100 et 106)

Règle posée par la décision 100 : un document sain refusé avec un motif explicite est un écart toléré, s'il est listé
(règle 4 de `CLAUDE.md` : refus explicite plutôt que perte silencieuse). **Sauf mention contraire, `main`
acceptait le document**, et la bibliothèque de lecture en perdait un morceau sans le dire (texte d'un glyphe, d'un
masque) ou n'était pas bornée. Chemin mesuré : `ingestPdf` (ingestion seule, aucun détecteur) ; PDF synthétiques,
aucun vrai PDF n'a été essayé. La part de vrais PDF concernée (notamment ceux produits par TeX, aux polices Type3)
**n'est pas connue**.

| # | Forme refusée | Exemple synthétique | Motif | PR, tâche | Décision | Mesure de la PR (non rejouée sauf mention) |
|---|---|---|---|---|---|---|
| A1 | Police Type3 dont un glyphe cite une autre ressource : image XObject (`Do`), état graphique (`gs`), dégradé (`sh`), motif ou espace de couleur nommé (`sc`, `cs`), propriétés (`BDC`) ; y compris un `cs` nommé qui n'est qu'un alias de `DeviceRGB` | glyphe `1000 0 d0 /Im1 Do` (image XObject) ; glyphe qui pose un transfert ou une trame par `gs` | `type3_ressource_citee` | #859 (P2-498) | 96, 100 | 1 500 PDF lus sur `main` : 776 refusés (glyphe citant, dessiné), 724 lus à l'identique, **0 refusé sans citation** ; 800 PDF déjà refusés sur `main` : même motif. Une image **en ligne** dans un glyphe (polices bitmap) reste lue |
| A2 | Même règle, nom d'état graphique ou de police relevé « large » : tout jeton `/G0` du contenu compte, même dans une chaîne, un commentaire ou un autre rôle, si l'état `/G0` mène à une Type3 qui cite | page qui affiche `(Reglage /G0 gs note)` alors que `/G0` n'est jamais appliqué | `type3_ressource_citee` | #896 (P2-530) ; relevé large de #859 | 106 | sonde de #896 : **9 témoins sur 10** de cette famille refusés (texte lu sur `main`). Cas C01 **rejoué** sur `main` : `type3_ressource_citee` |
| A3 | 9 Type3 distinctes ou plus, sans `/Resources`, chacune choisie par son propre `/Gi gs` (chaîne de niveaux) ; 300 états graphiques et 300 Type3 de 50 glyphes | page de 9 Type3 saines à glyphe `re f`, chacune posée par `gs` | `imbrication_excessive` ; **lu depuis P2-813** si aucun glyphe ne cite de ressource | #896 (P2-530) ; seuil déjà posé pour `Tf` par #834 (P2-466) | 106 | sonde de #896 : N = 9, 10, 16 refusés, N = 2, 7, 8 lus ; 300 états refusés (lu en 48 ms sur `main`). **Rejoué** : 8 Type3 par `gs` lues, 9 et 16 refusées |
| A4 | Glyphe Type3 sain de plus de 32 Mo décodés choisi par `gs` ; profil ICC de plus de 32 Mio ; profil de sortie `/OutputIntents` au-delà du plafond de page | glyphe de 33 Mo décodés ; profil ICC de 33 Mo | `plafond_taille` | #896 (P2-530), #882 (P2-517, test de garde seul), #891 (P2-529) | 100, 103, 106 | sonde de #896 : glyphe de 33 Mo lu sur `main`, refusé sur la tête. #882 : « profil de 33 Mo refusé `plafond_taille` », écart toléré cité par la décision 100. #891 : un profil de sortie de plus de 32 Mio est refusé même si la bibliothèque ne l'aurait lu qu'une fois |
| A5 | Flux de masque souple (`/SMask`) à filtre ou prédicteur non pris en charge, **posé dans une page ou un formulaire** où la bibliothèque ne l'exécute pas | état graphique à `/SMask` dont le flux porte un filtre hors liste | `filtre_non_pris_en_charge` | #872 (P2-501) | 97, 100 | 4 témoins de la sonde de P2-499 lus sur `main`, refusés. Gardé « par prudence » : la bibliothèque exécute ce masque depuis un glyphe ou un motif, rien ne garantit qu'une version suivante ne l'exécutera pas ailleurs. Un masque souple **sain** n'est pas refusé (aucun refus de plus sur 400 PDF aléatoires dont 1 page sur 8 en porte un) |
| A6 | Plus de 64 niveaux d'objets sous une couleur, un dégradé ou une fonction, sur un chemin que la bibliothèque lit ; borne de 2 Mi entrées sur les listes gardées ; fonction assemblée qui se contient | 66 niveaux imbriqués sur un chemin que la bibliothèque lit | `imbrication_excessive` (profondeur, cycle), `plafond_taille` (2 Mi entrées) | #872 (P2-501) | 97, 100 | refus voulus. Le cycle, refusé `malforme` sur `main`, l'est maintenant `imbrication_excessive` : **le motif change**, pas l'acceptation |
| A7 | Profil de sortie `/OutputIntents` à prédicteur `/Predictor 12 /Colors 0` | `/DestOutputProfile` Flate à `/Predictor 12 /Colors 0` | `filtre_non_pris_en_charge` | #891 (P2-529) | 103 | « écart toléré à lister » selon la PR : la bibliothèque ignorait ce profil sans boucler. `/Predictor 2` à `/BitsPerComponent` 1, 2, 4 ou 0 reste **lu comme sur `main`** (reprise 1). Les autres refus de la PR portent sur des pièges (bombe de 200 Mo, `/Colors 32 /Columns` de 2^31) |
| A8 | Texte (`Tj`, `TJ`, `'`, `"`) dans le groupe `/G` d'un masque souple cité par un contenu lu | masque souple dont le groupe affiche `(Ligne) Tj` | `texte_masque_souple` | #898 (P2-518) | 100, 105 | `main` acceptait le document sans ce texte (perte silencieuse, sonde de #872). Images en ligne saines dans le groupe : 0 sur 120 refusées. Le cas du **motif de pavage** qui peindrait du texte reste ouvert, non reproduit |

**Écarts de coût connus, sans refus.** #878 (P2-516) et #882 (P2-517) ne refusent rien : elles ramènent le coût sous le
critère de la décision 100 (au plus 2 × `main` ou au plus 300 ms de plus). #891 ajoute de +2 à +161 ms pour un profil
de sortie sain (jusqu'à +24 ms à 20 Mio après sa reprise). **Non tenu à l'époque** : un glyphe Type3 sain de 16 à 30 Mo
choisi par `gs` coûte de +425 à +750 ms de plus que `main` (sonde de #896) ; la fiche P2-535, alors à faire, est
**fusionnée** (non rejouée ici). Le refus `plafond_executions_formulaires` (P2-502) est fusionné : il est décrit
en partie E ci-dessous (test `pdf_executions_formulaires_test.dart`).

**Ce que ces refus ne couvrent pas.** Une police choisie par `gs /Font` est ignorée par la bibliothèque, quelle que
soit sa nature : le texte qui suit est lu avec la police précédente, sans avertissement (mesure de l'agent C : « Jean
Dupont » extrait « abcd Dupont »). Cette lecture silencieuse erronée **n'est pas refusée** à ce jour. Les boucles de
`/ObjStm` et de `/XRef` à prédicteur illisible dépassent aussi le délai sur `main`, sans motif. La Type3 posée par
`gs` dans l'apparence `/AP` d'une annotation n'est pas lue (`annotations_non_extraites`).

#### B. Sur-masquage accepté depuis le 10 décembre (principe 0, décisions 99 à 107)

Ce sont des mots **sans donnée personnelle** que le moteur masque, parce que la fuite d'un nom pèse plus que la
lisibilité d'un mot d'usage (décision 105 : « au titre du principe 0, la fuite d'un nom pèse plus que le sur-masquage »).
Le texte reste restaurable ; le LLM reçoit un jeton à la place du mot. Aucune de ces familles n'est une fréquence
réelle : les témoins sont fabriqués avec des listes fixes de mots.

Chemin : **`Ecluse.redact`** (ce que reçoit le LLM), sans option, `bash bench/mesure_surmasquage_temoins.sh 42`
(P2-533, #904), **rejoué sur `main` à `22fc6f4`**, graine 42, 414 témoins synthétiques. Le chemin avec
`Dossier(regle: inclusion)` donne exactement les mêmes empans. « Mot visé masqué » = le mot mis à l'épreuve, pas les
mots voisins. « INSEE » = le mot visé est un patronyme ou un prénom des fichiers INSEE du dépôt : il reste masqué
**par choix** (critère de #826, décisions 94 et 100). « Hors INSEE » masqué = à examiner, pas un choix.

| # | Forme | Exemple synthétique | PR, tâche | Décision | Mesure rejouée (phrases dont le mot visé est masqué) |
|---|---|---|---|---|---|
| B1 | Libellé « Nom : » suivi d'une particule et d'un mot en capitales : le mot est masqué avec la particule comme nom | « Nom : DU LUNDI », « Nom : DE LA DEMANDE », « Nom : DE LA CLINIQUE » | #894 (P2-520) | 106 | mots d'usage 18/58 (INSEE 18/18, hors INSEE 0/40) ; jours et mois 38/38 (tous INSEE) ; communes 40/40 (hors INSEE : « Lure », « Tours », 4/4) ; types d'établissement seuls 16/26 (INSEE 16/16, hors INSEE 0/10) ; sigles 20/38 (INSEE 8/8, **hors INSEE 12/30** : AAH, APA, CASF, CNSA, CPOM, RGPD) ; étiquettes 18/28 (INSEE 2/2, **hors INSEE 16/26** : ABSENCE, AES, FAX, MOBILE, PROFESSION, RELEVE, SEANCE, SECU). Sans particule : 0/8 (PR) |
| B2 | Mot en capitales derrière une civilité et un nom à particule : absorbé dans le nom | « Mme Anne DE LA PORTABLE prévu. », « Dr Paul DE LA SEANCE le 3 mars » | #868 (P2-489), #901 (P2-528) | 103 (fiche P2-528 ; #901 est fusionnée après la décision 107) | étiquettes 3/14 (3/14 avant #868 ; **11/14 avant #901** sur `36301a6`) ; mots d'usage 16/29 (8/29 avant #868 ; 17/29 avant #901) ; sigles 10/19 (3/19 ; 12/19) ; types 3/13 (1/13) ; jours et mois 7/19 (7/19). Restent masqués les patronymes INSEE (DOMICILE, PRISE, MAISON, CRECHE, PAIX, ROSA, MOTTE, COSTA, FONTAINE, ROCHE, BERG) et les mots hors INSEE non traités (CONJOINT, DOCUMENT, FICHIER, GROUPE, LISTE, MOLÉCULE, MÉDICAMENT, PIÈCE, PRESTATION, PRODUIT, RUBRIQUE, CASF, CNIL, CNSA, CPOM, DMP, RGPD, RSA, SAMU, SEANCE, TÉLÉPHONE). Derrière **trois** particules, la sortie est celle de `main` : l'étiquette part avec le nom (prix de l'additivité, #901 reprise 1) |
| B3 | Date d'un objet derrière « âgé de N ans (date) » en toutes lettres : lue comme une date de naissance | « Chaudière âgée de trois ans (05/11/2023) », « Bâtiment âgé de dix ans (D) » | #900 (P2-532) | 106 | objets 11/12 phrases (date masquée comme naissance). Durées en lettres sans « âgé de » (« garantie dix ans (D) ») : 0/8 phrases ; 0/1 287 (#900) |
| B4 | Un à trois mots capitalisés en tête de ligne, un séparateur, puis une date : masqués comme nom (confiance 0,5) | « Rendez-vous - 12/03/2026 », « Facture - 12/03/2026 », « Projet Associatif - 12/03/2016 - 10 ans » | #902 (P2-531) | 105, 107 | têtes de ligne 28/30 phrases, 28/84 mots (0/84 avant #902, sur `36301a6`). Étiquettes de formulaire (« Date », « Naissance », « Admission »…) 36 sur 40 (décision 107). Lisible malgré la règle : « Compte rendu » seul. Mesure de #902 sur 129 témoins de #892 (`main` → PR) : mots d'usage 0 → 15/15, jours et mois 0 → 1/12, communes 1 → 10/11, sigles 0 → 3/12, objets et durées 0 → 10/12. **Prix en précision** (`etat.sh` de #902, non rejoué) : flou, ligne `nom`, précision 99,3 → 97,5 % ; corpus en majuscules 49,7 → 43,8 % ; garde de couverture : 0 moins masqué, 82 plus masqués |
| B5 | Voie en minuscules devant un type d'établissement : un mot d'usage placé comme une voie est lu comme une adresse | « Il reste 1 place du lycée Victor Hugo pour l'atelier », « On compte 2 cours du lycée Jean Moulin annulés », « Chapitre 3 rue de la clinique Pasteur » | #885 (P2-521) | 104 | sonde de #885 : « places et cours » 10/10 et « Chapitre / Page / Figure / Annexe N voie du type Nom » 10/10 masqués en `[ADRESSE_n]`. **Rejoué par P2-539** (`bench/mesure_surmasquage_b5_b7.sh`, graine 42, `Ecluse.redact`, 48 témoins sans donnée personnelle ; noms d'établissement exclus du compte) : 140 mots sur 356 masqués (39,3 %, IC95 34,4 à 44,5), mot visé masqué 30/48 ; « Chapitre / Page / Figure / Annexe N rue de la type Nom » 20/24 phrases, 100/144 mots (0/144 avant #885) ; « N place / cours du type [Nom] » 10/24 phrases, 40/212 mots (0/212 avant #885). Sans nom d'établissement derrière le type (« 2 places du lycée pour l'atelier »), 0/12 phrases masquées |
| B6 | Type d'établissement en toutes lettres ou en minuscules, sans sigle | « Fête au foyer Noël prochain », « Repas au foyer Pâques », « résidence Samedi Soir », « clinique dentaire » | #862 (P2-482) | 99, 100 | sonde de #862 : mots d'usage 10 sur 16 masqués (Dentaire, Privée, Conjugal, Logement, Universitaire, Étudiante, Mutualiste, Restaurant, Occupationnel, Médicale), jours et mois 4 sur 12. Les mots « Noël », « Pâques », « Mail », « Nir » et les quatre saisons sont **dans les fichiers INSEE** (#875) : fiches P2-510 à P2-512 abandonnées. Le type seul sans nom (« le foyer ») pose un jeton d'établissement à tort : 9 fois sur 30 (#837, P2-478) ; décision 107 : conservé ; le récit avalé derrière ce jeton est chiffré par P2-540 (81 phrases sur 168, 180 mots, #916). **Rejoué par P2-539** (`bench/mesure_surmasquage_b5_b7.sh`, graine 42, `Ecluse.redact`, 56 témoins) : 85 mots sur 328 masqués (25,9 %, IC95 21,5 à 30,9), mot visé masqué 33/56 ; jours et mois 8/16 phrases et fêtes 13/16 apparaissent avec #862 (0/80 et 2/80 mots avant), les mots d'usage (12/24) sont masqués dès avant #862 |
| B7 | Option « date + âge » (`dateDeReference`, désactivée par défaut) : mots d'usage, jours, mois, communes en tête de ligne devant une date et un âge | « Projet Associatif - 12/03/2016 - 10 ans » : lu comme nom + date + âge, la date est masquée | #892 (P2-523, arrêtée) ; sonde de #846 (P2-488) | 104 | sonde de #846 : plus de 10 % de faux positifs dans sept familles de témoins ; l'option reste désactivée par défaut. Quand elle est activée, son sur-masquage est accepté. Seuil d'effectif INSEE : écarté par la décision 105 (au seuil qui ramène les faux positifs sous 10 %, 39 noms réels sur 40 communes restent en clair). **Rejoué par P2-539** (`bench/mesure_surmasquage_b5_b7.sh`, graine 42, `Ecluse.redact`, 72 témoins « mot - 12/03/2016 - 10 ans », référence 31/12/2026) : sans l'option 54 mots sur 299 masqués (18,1 %, IC95 14,1 à 22,8), date de document masquée 0/72 ; avec `dateDeReference` 117 sur 299 (39,1 %, IC95 33,8 à 44,8), date masquée comme naissance 63/72, phrases touchées 69/72 |

**Lecture d'ensemble, rejouée.** Sur les 414 témoins (`Ecluse.redact`, `22fc6f4`, graine 42), 240 phrases ont au moins un
mot masqué et 461 mots sur 1 318 (35,0 %, IC95 32,4 à 37,6) : ce n'est **pas** une fréquence de dossier réel, c'est la
part de mots masqués dans un jeu de pièges. Sur `36301a6` (mesure publiée par #904) c'était 223 phrases et 444 mots
(33,7 %) : l'écart vient de #902 (+28 mots de têtes de ligne) moins #901 (−11 mots derrière une particule). Deux
familles sont **antérieures** à ces PR et ne leur sont pas attribuables : « type seul dans une phrase » (8/16
phrases, 29/115 mots, jeton d'établissement posé à tort : « foyer après la sortie », « clinique vétérinaire ferme ») et
« sigle dans une phrase » (4/16, 18/125 mots), identiques avant #824.
`etat.sh` imprime une ligne par famille de ce corpus depuis P2-541 (#917) : types seuls dans une
phrase 8/16 phrases et 29/115 mots, sigles dans une phrase 4/16 et 18/125, types seuls après un
champ 16/26 et 37/87, sigles après un champ 20/38 et 44/123. Ce que l'empan avale derrière ces
jetons est chiffré par P2-540 (paragraphe « Un type ou un sigle d'établissement dont l'empan
avale le récit », plus haut).

**Ce que cette partie ne dit pas.** Les mots visés viennent de listes fixes (une trentaine de mots d'usage, 19 jours et
mois, 20 communes, 13 types, 19 sigles, 14 étiquettes) : un taux ne vaut que pour ces mots et ces gabarits. Aucun seuil
« acceptable » n'est posé. Les 239 phrases de la sonde de #894 et les grilles de #826 et #868 ne sont pas versionnées :
leur reconstitution par famille est celle de #904. Les familles B5 à B7 ne sont pas rejouées ici.

### Fusions du soir du 11 décembre 2026 : sur-masquage de #929, refus motivés de #932 et #921 (P2-567, décision 113)

La décision 113 accepte, au titre du principe 0 et de la décision 100, trois choses fusionnées le 11 décembre au soir :
le sur-masquage qui reste en texte sans casse après #929 (partie C), les PDF sains que #932 refuse (partie D) et ceux que
#921 refuse (partie E). Chaque ligne donne sa forme, un exemple synthétique, la PR et la décision. **Aucune promesse
nouvelle** : une forme qui n'est pas écrite ici comme masquée ou refusée ne l'est pas, et une forme écrite ici n'est
pas garantie de l'être (les listes de mots et les gabarits sont fixes). Tous les exemples sont inventés ; les chiffres
viennent des PR et de leurs sondes, sauf ceux marqués « rejoué » (P2-566, #946, graine 42, `main` à `b96bacb`).

#### C. Sur-masquage de #929 en texte sans casse (P2-544, décision 113)

Contexte. #929 lit un nom d'établissement écrit **tout en minuscules ou tout en capitales** comme en casse normale
et le prolonge (« foyer entre loue et doubs »). Faute de lexique des mots courants, la prolongation prend aussi des
mots sans donnée personnelle. La décision 113 l'accepte : la fuite d'un nom pèse plus que ces mots. Chemin mesuré :
`Ecluse.redact` sans option (ce que reçoit le LLM), `bash bench/mesure_surmasquage_929.sh 42`, 820 témoins synthétiques
sans donnée personnelle (410 en minuscules, 410 en capitales). « Nouveaux » = mots masqués sur `main` et lisibles sur le
parent de #929 (`7b872fb`). Le texte reste restaurable ; le LLM reçoit un jeton à la place du mot.

| # | Forme | Exemple synthétique | PR, tâche | Décision | Mesure (rejouée sauf mention) |
|---|---|---|---|---|---|
| C1 | « type entre X et Y » dont X ou Y est un mot d'usage **hors des listes fermées** du détecteur : le mot après « et » est absorbé dans le nom | « le foyer entre rires et larmes est fermé. » → `le [ETABLISSEMENT_1] est fermé.` ; « le centre entre printemps et été » | #929 (P2-544) | 113 | mots visés masqués 48/100 en minuscules comme en capitales ; mots nouveaux 48 sur 350 (13,7 %) et 40 sur 350 (11,4 %). Sonde de #929 (2e passage) : 21/42 en minuscules, 8/10 en capitales. Casse mixte : 0/10 (sonde) |
| C2 | Même forme, X ou Y est un sigle **avec voyelle absent des listes** | « le foyer entre anah et ademe est fermé. » | #929 (P2-544) | 113 | mots visés masqués 38/60 (minuscules et capitales) ; mots nouveaux 38 sur 210 (18,1 %) et 32 sur 210 (15,2 %). Sonde : 4/20 en minuscules (anah, onisep, udaf, uriopss) |
| C3 | Nom d'établissement suivi d'une espace insécable puis d'un mot courant : le mot est absorbé | « elle vit au clinique val⍽puis rentre. » (⍽ = espace insécable) | #929 (P2-544) | 113 | mots visés masqués 50/60 en minuscules, 53/60 en capitales ; mots nouveaux 50 sur 402 (12,4 %) et 41 sur 402 (10,2 %). Sonde : 15/50 (« puis », « chaque », « souvent ») |
| C4 | Étiquette « nom », « prénom », « patient » ou « résident » juste après « type entre X et » ou après un nom d'établissement + espace insécable : l'étiquette est absorbée dans le nom d'établissement | « le foyer entre loue et prénom odile. » → `le [ETABLISSEMENT_1] odile.` ; « elle vit au foyer les cèdres⍽nom ferrandou » | #929 (P2-544) | 113 | étiquette masquée 80/80 (minuscules et capitales) ; mots nouveaux 116 sur 444 (26,1 %) et 68 sur 444 (15,3 %). **Le nom qui suit reste en clair** : 80/80 en minuscules, 55/80 en capitales, **à l'identique sur le parent de #929** (fuite ancienne, non causée par #929) |
| C5 | Commune après « type entre X et » : masquée **sous le type `etablissement`** et non comme lieu | « le foyer entre ornans et baume-les-dames recrute. » | #929 (P2-544) | 113 | sonde de #929 : 18/20 (non rejoué). Le texte est masqué ; seul le type du jeton est faux |

**Ce que #929 ne change pas, rejoué.** Mots d'usage des listes fermées (« ville / campagne », « midi / deux »), nombres
en lettres, sigles de la liste, jours et mois, établissements génériques (« entre la clinique et l'ehpad ») et
`temoin_sans_nom` du banc : **0 mot nouveau** dans les deux casses (0,0 %, borne haute de l'IC95 de 1,4 à 1,8 selon la famille). Ces familles sont masquées
en partie **avant** #929 (« foyer entre ville » est déjà pris pour un établissement) : 530 mots sur 2 858 en minuscules,
816 en capitales, sur le parent. Sur l'ensemble des 820 témoins, #929 ajoute 252 mots masqués sur 2 858 (8,8 %) en
minuscules et 181 (6,3 %) en capitales, et n'en retire aucun.

**Ce que la partie C ne dit pas.** Les mots viennent de listes fixes de 6 à 10 paires par famille, sur 5 types
d'établissement et deux gabarits : un taux ne vaut que pour ces mots, pas pour un dossier réel. La limite est **lexicale**
(décision 113) : sans lexique des mots courants, un mot hors liste est pris pour un bout de nom. Restent **en clair** sur
`main` des formes que #929 visait sans les couvrir (sonde, 2e passage) : « institut » et « maison de retraite » suivis de
« entre X et Y » (16 cas sur 80, hors des 8 types qui passent) ; « ET DOUBS » après « MAISON DE RETRAITE ENTRE LOUE » en
capitales ; le nom qui suit une étiquette (ligne C4). Aucune règle qui retire du masquage n'est inscrite (décisions 94 et
107).

#### D. Refus motivés de PDF sains par #932 (P2-555, décisions 110 et 112)

Règle posée par la décision 100 : un document sain refusé avec un motif explicite est un écart toléré s'il est listé.
**`main` d'avant #932 lisait ces documents**, texte complet. Chemin : `ingestPdf`, PDF synthétiques ; la part de vrais PDF
concernée (TeX, polices Type3) **n'est pas connue**. #932 est fusionnée sur un verdict « à arbitrer » (décision 112).
Mesures de la sonde de #932 (non rejouées).

| # | Forme refusée | Exemple synthétique | Motif | PR, tâche | Décision | Mesure de la sonde |
|---|---|---|---|---|---|---|
| D1 | Type3 dont un glyphe très lourd (16 à 30 Mo de `q Q`) n'est **jamais affiché** par la Type3, mais dont le code (`a`) apparaît dans une chaîne de la page écrite dans une autre police | glyphe `a` de 20 Mo ; la page affiche « Madame Odile Vernaçon 12 rue des Tilleuls 25000 Besancon » en Helvetica | `plafond_operateurs` | #932 (P2-555) | 110, 112 | famille F4 : 10 sur 10 refusés (lus en 54 à 110 ms avant) ; sans le `a` dans les chaînes de la page, lu (témoin C1) |
| D2 | Type3 riche (26 glyphes de 45 000 à 60 000 lexèmes) dont quelques codes seulement sont affichés | seuls `x`, `y`, `z` affichés en Type3, texte Helvetica courant sur la page | `plafond_operateurs` | #932 (P2-555) | 110, 112 | famille C2 : 1 sur 2 refusé (lu en 24 ms avant) |
| D3 | Glyphe de 15 000 000 de `q` jamais exécuté, dont le code n'apparaît que dans un commentaire et dans un mot d'une autre police | `% (a)` en commentaire, « Madame » en Helvetica | `plafond_operateurs` | #932 (P2-555) | 112 | A15 : refusé en 157 ms (lu en 175 ms avant) |
| D4 | Type3 riche dont **tous** les glyphes sont affichés (1,17 M à 1,56 M de lexèmes exécutés) | les 26 glyphes affichés | `plafond_operateurs` | #932 (P2-555) | 110 | C3 : refus voulu par le budget de P2-503 ; lu en 190 à 290 ms avant |
| D5 | Glyphe de plus d'un million de lexèmes affiché | glyphe de 1,1 M de `q` affiché une fois | `plafond_operateurs` | #932 (P2-555) | 110 | mesure de la PR : lu en 777 ms et 437 Mo avant, refusé en 11 ms |

La cause de D1 à D3 est le relevé « toutes polices confondues » des codes de chaîne, **déclaré dans la PR** : il peut
refuser de trop, jamais laisser passer. Un texte lu l'est à l'identique de `main` (longueur et empreinte, sonde). Coûts
des PDF Type3 sains lus : de −122 à +111 ms, sous le critère de la décision 100. **Un refus change de motif** : un
glyphe dans un groupe de masque souple était refusé `texte_masque_souple`, il l'est `plafond_operateurs`.
**Corrigé (P2-562, P2-564, décision 117, `pdf_reexecutions_test.dart`).** Un glyphe de 400 000 lexèmes affiché en 20 tailles ou 40 couleurs
était **ré-exécuté par la bibliothèque à chaque état** : 4,3 s lu, ou refus `plafond_duree` au bout d'environ 40 s et 1 Go,
comme sur `main` alors ; il est refusé `plafond_operateurs` depuis que le compteur des ré-exécutions existe.

#### E. Refus motivés de PDF sains par #921 (P2-546, décisions 108 et 113)

Même règle (décision 100). #921 est fusionnée après le 3e passage de la sonde (« rien de bloquant »). Mesures de la PR
et des sondes (non rejouées).

| # | Forme refusée | Exemple synthétique | Motif | PR, tâche | Décision | Mesure de la PR ou de la sonde |
|---|---|---|---|---|---|---|
| E1 | Formulaire qui **se dessine lui-même une seule fois** (`/X Do` dans X) : la bibliothèque s'arrêtait à 16 niveaux et le lisait | formulaire X dont le contenu est `/X Do` | `imbrication_excessive` | #921 (P2-546) | 108, 113 | déclaré par la PR (« refus nouveau toléré ») ; sonde, 2e passage : 10 cas sur 12 de cette famille refusés, lus en 0 à 2 ms avant. Un formulaire qui **mentionne** son nom sans `Do` (police, `BMC`, chaîne, commentaire) reste lu : 22 sur 22 |
| E2 | Page qui remplit avec un motif de pavage dont la cellule dessine des formulaires, au-delà du seuil 200 000 / (3 × (c − 1)) remplissages faits avec ce motif (c = exécutions de la cellule) | cellule de 71 exécutions : 960 remplissages refusés, 940 lus ; cellule de 2 : 66 666 | `plafond_executions_formulaires` | #921 (P2-546) | 108, 113 | sonde, 2e passage : C19 refusé au seuil annoncé (lu en 274 ms avant) ; 18 cas sur 18 sous le seuil lus. Le multiplicateur 3 est relu dans `pdf_graphics` 16.2.0 : une montée de version doit le revérifier |
| E3 | Texte (`Tj`, `TJ`, `'`, `"`) rempli par un motif à formulaires avec une police **incorporée ou Type3** dans un mode de rendu qui remplit : compté comme remplissage par le motif | 50 `Tj` en police TrueType incorporée, cellule en chaîne de formulaires | `plafond_executions_formulaires` | #921 (P2-546, reprise 2) | 113 | les 5 pièges de ce cas étaient lus en 3,6 à 7,7 s sur `main` (refus voulus) ; les 13 témoins en Helvetica (H01 à H11, D08, D11) sont lus. **Une police dont le programme est illisible pour la bibliothèque compte quand même** : refus possible de trop, par prudence |
| E4 | `Do` d'un même formulaire réparti sur plusieurs flux de `/Contents`, compté sur le contenu joint | même flux `Do` cité 99 fois, ou 400 flux distincts | `plafond_executions_formulaires` | #921 (P2-546) | 108 | refus en moins de 1 s ; lus en 3,5 à 8 s ou au-delà du délai avant. Pas un document sain : le comptage de la page passe de 7 à 21 exécutions sur 3 flux, 38 PDF sains lus à l'identique, écart de coût de −22 à +58 ms |

**Traité par P2-565 (fusionnée, décision 117 ; `pdf_motif_herite_test.dart`, `pdf_plafond_contournements_test.dart`).** Quatre
contournements étaient lus lentement sur `main` et sur la tête de #921 : motif hérité
par un formulaire (R2-a), formulaire sans `/Resources` (R2-b), cycle fermé par un motif (R2-f) et flux de page opaque
(R1-f) ; les sept contournements relevés par la sonde sont refusés. Un CharProc Type3 qui remplit avec un
motif exécute la cellule à chaque glyphe, alors que le relevé ne la compte qu'une fois par affichage de texte : écart
ancien, non mesuré.

**Ce que ces trois parties ne disent pas.** Les mesures de D et E viennent de PDF construits par les sondes, souvent
reconstruits d'après leur description ; aucun PDF réel n'a été essayé. La mémoire de lecture n'a pas été mesurée pour #921.
Un refus de la partie D ou E est un refus **avec motif** (règle 4) : aucun texte n'est perdu sans le dire.

### Fusions de la nuit du 12 décembre 2026 : sur-masquage de #945 et de #924 (P2-573, décision 116)

La décision 116 accepte, au titre du principe 0, deux sur-masquages fusionnés dans la nuit du 12 décembre : celui de
#945 (nom d'établissement derrière un type en minuscules, partie F) et celui de #924 (nom capitalisé après « avec » ou un
mot du récit, partie G, qui complète la ligne de P2-545 écrite plus haut). Chaque ligne donne sa forme, un exemple
synthétique, le taux de la sonde, la PR et la décision. **Aucune promesse nouvelle** : une forme qui n'est pas écrite
ici comme masquée ne l'est pas, et une forme écrite ici n'est pas garantie de l'être (les listes de mots et les gabarits
sont fixes). Tous les exemples sont inventés. Chemin mesuré partout : `Ecluse.redact` sans option, c'est-à-dire ce que
reçoit le LLM ; la plupart des phrases d'exemple ont été rejouées sur `main` (`874592d`) pour cette page ; les autres, et tous les taux, viennent des sondes et ne sont pas rejoués. Le texte reste restaurable
(`Ecluse.restore` exact sur toutes les phrases des deux sondes) ; le LLM reçoit un jeton à la place du mot.

**Lire les taux.** « Sonde » = sonde indépendante de la PR, comptée en cas de faux positif nouveau sur la tête seulement
(masqué sur la tête, lisible sur la base). Les familles sont de 10 à 20 phrases : un taux dit ces mots et ces gabarits,
pas le français, et pas un dossier réel. Aucune des deux sondes n'a trouvé de régression (aucun caractère masqué sur la
base ne passe en clair sur la tête).

#### F. Sur-masquage de #945 : nom derrière un type en minuscules (P2-557, décision 116)

Contexte. #945 lit sept types écrits en minuscules (hôpital, lycée, crèche, école, centre, collège, institut, avec leur
forme sans accent) suivis d'un mot capitalisé comme un nom d'établissement. Un mot capitalisé après le type est, par
construction, un nom candidat : seule une **liste fermée de mots de catégorie** (Ville, Primaire, Maternelle, Public,
Médical, Social…) l'écarte. Tout mot qui n'y figure pas est masqué avec le type. Principe 0 : un nom d'établissement
laissé en clair (231 caractères sur 254 sur `main`, mesure de P2-556) pèse plus que ces mots.

| # | Forme | Exemple synthétique | PR, tâche | Décision | Taux (sonde ; PR) |
|---|---|---|---|---|---|
| F1 | Mot de **catégorie hors de la liste fermée** | « Il va au centre Aquatique le samedi. » → `Il va au [ETABLISSEMENT_1] le samedi.` ; « centre Dentaire », « hôpital Militaire », « école Normale » | #945 (P2-557) | 116 | sonde 16/20 (80 %) ; PR 294/336 (87,5 %) |
| F2 | **Mot d'usage** capitalisé derrière le type (adverbe, formule, point cardinal, mot de politique) | « Il est au centre Aujourd'hui. » ; « centre Nord », « centre Gauche », « hôpital Urgent » | #945 (P2-557) | 116 | sonde 12/14 (86 %) ; PR, mot outil capitalisé 126/210 (60 %) |
| F3 | Mot d'usage qui **suit** le type et est absorbé avec lui, le reste de la phrase est lu | « Il dort à la crèche Puis il joue. » → `Il dort à la [ETABLISSEMENT_1] il joue.` | #945 (P2-557) | 116 | compris dans F2 (« Ensuite », « Puis », « Bonjour », « Merci ») |
| F4 | **Sigle** d'établissement ou de formation derrière le type | « Formation à l'école IFSI. » ; « institut IME », « collège SEGPA » | #945 (P2-557) | 116 | sonde 3/11 (27 %) |
| F5 | **Jour ou mois** hors de la liste des mois : « Mars » est aussi un lieu (P2-463) | « Réunion à l'école Mars ou Avril. » → `Réunion à l'[ETABLISSEMENT_1] ou Avril.` | #945 (P2-557) | 116 | sonde 1/11 (9 %) ; PR 12/210 (5,7 %), tous « Mars » |
| F6 | **Étiquette de formulaire** derrière le type, suivie de sa donnée : l'étiquette est absorbée dans le jeton d'établissement, la donnée reste masquée | « Accueil au centre Adresse 12 rue des Lilas » → `Accueil au [ETABLISSEMENT_1] [ADRESSE_1]` ; « Inscrit à l'école Née le 03/04/2012 » → `… l'[ETABLISSEMENT_1] le [DATE_NAISSANCE_1]` (« Née » disparaît) | #945 (P2-557) | 116 | sonde 10/11 (91 %) : Adresse, Tél, Née, Nir, Date, Téléphone, Mail, Né, DDN, Portable |
| F7 | **Commune** derrière le type : masquée, mais sous le type `etablissement` et non comme lieu | « Il va au centre Quernaud. » → `Il va au [ETABLISSEMENT_1].` | #945 (P2-557) | 116 | sonde 10/10 mal typés (le texte est masqué, seul le type du jeton est faux) |
| F8 | **Nom de personne ou titre collé** après le nom d'établissement : absorbé dans l'empan d'établissement | « au centre Les Grives Saint-Clair Morvillier. » → `au [ETABLISSEMENT_1].` | #945 (P2-557) | 116 | observé par la sonde sur quelques phrases, non chiffré par famille |

**Conséquence de F6, F7 et F8.** Rien ne part en clair, mais le **type du jeton est faux** (établissement au lieu de
commune, nom ou étiquette) : le pseudonyme d'une personne absorbée dans F8 n'est plus celui qu'elle reçoit ailleurs dans
le texte, et l'étiquette de F6 n'est plus lisible par le LLM. La restauration reste exacte.

**Ce que #945 ne change pas.** Le mot de catégorie de la liste fermée n'est pas lu : « centre Ville », « école Primaire »
(0 faux positif sur 336 témoins de la PR, 0/10 sur la sonde). Le témoin sans nom (type seul, « elle travaille à l'école, en
équipe de jour ») : 0 faux positif nouveau sur 35 témoins de la PR, 0/14 sur la sonde, 0/1 110 sur les corpus existants
rejoués. « foyer », « clinique » et « résidence » gardent leur lecture d'avant. Mais ces témoins ne mettent pas de mot
capitalisé derrière le type : le critère de la fiche (10 %) est tenu sans avoir été mis à l'épreuve sur ce motif. La
garde de couverture (0 document moins masqué, 0 plus masqué) ne contient pas non plus ce motif.

**Reste en clair, inchangé par #945** (fuites, pas du sur-masquage ; sonde et PR) : le nom coupé au deuxième connecteur
(« lycée Bois de la Garenne » : « de la » coupe le nom, comme pour « Foyer Bois de la Garenne » sur `main`) ; « Val
d'Ormont » (« d'Ormont » reste en clair, base comme tête) ; le nom qui commence par une minuscule (« côte Verte ») ; le
trait d'union ou l'espace insécable entre le type et le nom (« lycée-Grand Fougeret ») ; les formes à initiale capitale
« École », « Crèche », « Collège », « Institut » en début de phrase, non ajoutées. Un faux positif plus ancien subsiste
aussi sur `main` avec ou sans #945 : « au centre jeudi », « à l'hôpital ferme » sont masqués (type + mot en minuscules lu
par un autre détecteur). Aucune règle qui retire du masquage n'est inscrite (décisions 94 et 107).

#### G. Sur-masquage de #924 : nom capitalisé après « avec » ou un mot du récit (P2-545, décisions 114 et 116)

Contexte. La ligne « Mot courant capitalisé après « avec » ou un mot du récit » (§ 5.5, P2-545, décision 114) donne la
forme générale et le chiffre du corpus de P2-543 (mots d'usage : 80/80). Cette partie ajoute les familles que la sonde de
#924 a relevées autour d'elle (453 phrases, 140 témoins). Forme commune : « avec », « puis », « ensuite », « aussi » ou
« enfin », puis un mot qui commence par une majuscule suivie de minuscules, masqué sous `[NOM`. Cause : rien ne distingue
« avec Patience » de « avec Ferrandou » (même gabarit, même casse).

| # | Forme | Exemple synthétique | PR, tâche | Décision | Taux (sonde) |
|---|---|---|---|---|---|
| G1 | **Mot d'usage** capitalisé (nom commun devenu prénom ou qualité) | « Elle est venue avec Patience. » → `Elle est venue avec [NOM_1].` ; « Courage » | #924 (P2-545) | 114, 116 | 12/12 ; corpus de P2-543 : 80/80 |
| G2 | **Étiquette de formulaire** après l'introducteur, suivie de sa donnée : le libellé part en `[NOM`, la donnée reste masquée | « Formulaire rempli avec Adresse 12 rue des Lilas 25000 Besançon. » → `… avec [NOM_1] [ADRESSE_1].` ; « puis Tél 06… », « aussi Nir 2 84… », « ensuite Née le… » | #924 (P2-545) | 114, 116 | 12/12 (Adresse, Tél, Nir, Née, Email, Téléphone, Domicile, Portable, Mail, Date, Contact, Naissance). **Seule famille que la sonde a renvoyée « à arbitrer »** ; la décision 116 l'accepte. Sans introducteur : 0/12, inchangé |
| G3 | **Médicament** capitalisé | « Elle est venue avec Doliprane ce matin. » → `… avec [NOM_1] ce matin.` ; « Haldol » | #924 (P2-545) | 114, 116 | 10/10 |
| G4 | **Logiciel ou fête** capitalisé | « Le groupe est parti, puis Word est rentré. » ; « Teams », « Pâques » | #924 (P2-545) | 114, 116 | 9/10 |
| G5 | **Sigle en casse mixte** absent des listes | « Le soir, aussi Samu est passé. » (Cpam, Mdph, Ehpad, Caf, Ars ne sont pas masqués) | #924 (P2-545) | 114, 116 | 1/16 |
| G6 | **Mot de liaison capitalisé** qui suit l'introducteur | « Enfin Bref, il est rentré. » → `Enfin [NOM_1], il est rentré.` ; « Puis Encore », « Ensuite Voilà », « Aussi Bien » | #924 (P2-545) | 114, 116 | 4/4 |
| G7 | **Mot de lieu ou d'organisme** capitalisé devant un nom : « Pharmacie », « Maison », « Mutuelle » sont masqués en même temps que le nom qui suit (le nom est un gain) | « Puis Pharmacie Ferrandou. » → `Puis [NOM_1].` | #924 (P2-545) | 114, 116 | relevé, non chiffré par famille |
| G8 | **Commune ou établissement** capitalisé après l'introducteur : masqué sous `[NOM`, pas sous `[ADRESSE` ni `[ETABLISSEMENT` | « Elle est venue avec Vesoul ce matin. » → `… avec [NOM_1] ce matin.` ; « Avec Saint-Ferrandou Hôpital, 25000. » → `Avec [NOM_1] Hôpital, 25000.` | #924 (P2-545) | 114, 116 | communes : 9/12 mal typées ; les grandes communes sont écartées. Une commune collée à un nom est fondue en un seul `[NOM` |

**Ce que #924 ne change pas.** Jours et mois : 0/22 sur la sonde, 0/160 sur P2-543. Témoin sans nom **sans** mot
capitalisé : 0/10 sur la sonde, 0/160 sur P2-543 (avec un mot courant capitalisé, 4/4 : ligne G6). Professions 0/10, types
d'établissement 0/10, étiquettes de formulaire sans introducteur 0/12. Les noms de personnes masqués sur `main` ne passent
pas en clair (0 caractère perdu sur 453 phrases et 800 textes). La garde de couverture donne 0 document moins masqué, 0
plus masqué, mais les corpus du dépôt ne contiennent pas le gabarit « avec Nom » : elle ne prouve que l'absence d'effet de
bord.

**Reste en clair, hors de la règle** (fuites, pas du sur-masquage ; sonde de #924) : le nom en **minuscules** (« avec
ferrandou », 20/20 en clair) ou en **capitales** (« avec FERRANDOU », 20/20) ; l'introducteur en capitales (« AVEC
Ferrandou ») ; le saut de ligne ou le tiret entre l'introducteur et le nom ; l'apostrophe (« O'Ferrandou », « d'Ferrandou ») ;
l'initiale hors de la plage `À-Þ` (« Œtinger », « Ćorović ») ; la majuscule au milieu du mot (« FerranDou ») ; la
particule ou le mot écarté devant le nom (« Avec De Ferrandou », « avec Mars Ferrandou », « avec Infirmière Ferrandou »,
dont le nom qui suit n'est pas repris) ; le nom au-delà du troisième mot ; le second nom après « de », « / » ou « & » ; le
nom en fin de liste après « et » (« … Mme Brisemotte et Ferrandou »), « et » n'étant pas un introducteur ; le prénom
(« Josiane ») qui suit un nom masqué. Aucune règle qui retire du masquage n'est inscrite (décisions 94 et 107).

**Ce que ces deux parties ne disent pas.** Les mesures viennent de gabarits courts et de listes de mots fixes ; aucun
texte réel n'a été essayé (règle 1). Le coût en temps de la règle de #924 sur de gros textes n'est pas mesuré à part. Un
texte sans casse (tout en minuscules ou en capitales) reste hors de #924 : voir la partie C pour #929.

### Fusions du matin du 12 décembre 2026 : sur-masquage de #949 et de #956 (P2-577, décisions 117 et 118)

La décision 117 accepte, au titre du principe 0, le sur-masquage de #949 (P2-561, nom en minuscules et nom de trois
mots en tête de ligne devant une date) ; la décision 118 accepte celui de #956 (P2-568, nom derrière « nom », « prénom »,
« patient », « résident » en texte sans casse). Chaque ligne donne sa forme, un exemple synthétique, le taux de la sonde,
la PR et la décision. **Aucune promesse nouvelle** : une forme qui n'est pas écrite ici comme masquée ne l'est pas, et une
forme écrite ici n'est pas garantie de l'être (les listes de mots et les gabarits sont fixes). Tous les exemples sont
inventés. Chemin mesuré partout : `Ecluse.redact` sans option, c'est-à-dire ce que reçoit le LLM. Toutes les phrases
d'exemple de cette page ont été rejouées sur `main` (`7d4646b`) ; les taux viennent des sondes des deux PR et ne sont pas
rejoués. Le texte reste restaurable (`Ecluse.restore` exact sur tous les cas des deux sondes) ; le LLM reçoit un jeton à
la place du mot.

**Lire les taux.** « Sonde » = sonde indépendante de la PR, comptée en « faux positif nouveau » (masqué sur la tête de la
PR, lisible sur sa base). Les familles sont de 10 à 44 cas : un taux dit ces mots et ces gabarits, pas le français, et pas
un dossier réel. Aucune des deux sondes n'a trouvé de régression (aucun caractère masqué sur la base ne passe en clair
sur la tête). Les critères chiffrés des fiches (10 points) sont tenus sur leurs corpus (112 libellés de P2-559, 820
témoins de #946) ; **ces corpus ne contiennent pas les mots ci-dessous**, d'où les taux élevés des sondes : tenir le
critère n'a pas mis ces familles à l'épreuve.

#### H. Sur-masquage de #949 : nom en minuscules ou de trois mots devant une date (P2-561, décision 117)

Contexte. #949 lit, en tête de ligne, « un à trois mots en minuscules + séparateur + date » comme un nom, à deux gardes
près : le séparateur n'est pas « : » et au moins un mot est un prénom connu (`frenchFirstNames`). Sans la première garde,
« date de sortie : 12/03/2026 » serait un nom ; sans la seconde, la PR a mesuré 58 % de faux positifs sur les libellés
en minuscules. La garde du prénom connu ne distingue pas un prénom d'un nom commun qui en est aussi un : c'est la cause
de H1 et H2. Principe 0 : un nom de personne laissé en clair (« zorglub quenelle - 12/03/1950 », voir plus bas) pèse plus
que ces mots. Taux de la sonde de #949 : 46 faux positifs nouveaux et 8 mots mal typés sur 456 phrases.

| # | Forme | Exemple synthétique | PR, tâche | Décision | Taux (sonde) |
|---|---|---|---|---|---|
| H1 | **Mot commun qui est aussi un prénom**, seul en tête de ligne, en minuscules | « rose - 12/03/2026 » → `[NOM_1] - 12/03/2026` ; « claire ; … », « iris – … », « victoire », « ambre », « jade », « fleur » | #949 (P2-561) | 117 | 16/44 (36,4 %), tous en minuscules (16/22 des témoins en minuscules) ; 0 en casse de titre |
| H2 | **Fête ou jour** en minuscules (le mot « saint » ou « sainte » suivi d'un prénom, « noël ») | « noël \| 12/03/2026 » → `[NOM_1] \| 12/03/2026` ; « saint nicolas / … », « sainte catherine — … », « saint valentin », « saint patrick » | #949 (P2-561) | 117 | 7/36 (19,4 %) |
| H3 | **Mot d'usage devant un vrai nom** : le nom est masqué (gain), le mot d'usage qui le précède est absorbé dans le même jeton | « réunion paul ferandol — 12/03/2026 » → `[NOM_1] — 12/03/2026` ; « rdv », « bilan », « appel », « courrier », « suivi », « atelier », « groupe » | #949 (P2-561) | 117 | en minuscules 16/24 (66,7 %) ; en casse de titre ou en capitales 2/36 (5,6 %, « Rappeler Anne Vantouil - … ») |
| H4 | **Liste de plusieurs lignes** : la première ligne ou toutes les lignes sont lues | « rose - 12/03/2026⏎tulipe - 14/03/2026⏎pivoine - 16/03/2026 » → seule « rose » est masquée ; trois lignes de fêtes : les trois sont masquées | #949 (P2-561) | 117 | 2 listes sur 2 |
| H5 | **Étiquette de formulaire en casse de titre** devant sa donnée : « Le » est déjà lu comme nom sur `main`, la tête ajoute « Née » | « Née Le - 12/03/1950 » → `[NOM_1] - 12/03/1950` | #949 (P2-561) | 117 | 2/24 (8,3 %) en casse de titre ; famille des étiquettes en minuscules 1/28 (3,6 %) |
| H6 | **Commune ou établissement dont le premier mot est un prénom** : masqué sous `[NOM`, pas sous `[ADRESSE` ni `[ETABLISSEMENT` ; le type d'établissement est absorbé | « saint-louis \| 12/03/2026 » → `[NOM_1] \| 12/03/2026` ; « école jean jaurès ; 12/03/2026 » → `[NOM_1] ; 12/03/2026` (sur `main` avant #949 : `école [NOM_1]`) | #949 (P2-561) | 117 | communes 0/28 faux positif, 5 mal typées ; établissements 0/24 faux positif, 3 mal typés |

**Conséquence de H3, H5 et H6.** Rien ne part en clair, mais le jeton absorbe un mot de plus que le nom (« réunion »,
« école ») ou porte un type faux : le LLM ne voit plus le mot d'usage, et le pseudonyme d'un lieu devient un pseudonyme de
personne. La restauration reste exacte. **H5 : la date de naissance reste en clair** dans « Née Le - 12/03/1950 » (rejeu
sur `main`) : c'est une fuite ancienne du motif « étiquette sans valeur + date », que #949 ne change pas.

**Ce que #949 ne change pas.** Mots d'usage seuls en tête de ligne (« facture », « livraison », « inventaire ») : 0/30.
Sigles (« cpam », « mdph », « caf ») : 0/24. Étiquette de formulaire + donnée + adresse sur deux lignes : 0/10.
Libellés de P2-559 : 0 document change sur 2 688, en casse d'origine comme en minuscules. Garde de couverture : 0 document
moins masqué, 0 plus masqué (493 478 identiques) : aucun corpus du dépôt ne contient le motif, elle ne voit pas ces
familles.

**Reste en clair, hors de la règle** (fuites, pas du sur-masquage ; sonde de #949, identiques sur la base) : le **nom en
minuscules sans prénom connu** (« zorglub quenelle - 12/03/1950 », 10/10 en clair en 2 mots) ; le nom de trois mots avec
« : » (« nathalie pélissac dourmace : 1951-07-02 » → `[NOM_1] dourmace : …` : les deux premiers mots sont masqués, le troisième reste en clair, 10/10) ; la **casse mixte** (« nathalie
Pélissac - 4 novembre 1948 » en clair ; « quintarel Hélène \| … » : seul « Hélène » est masqué) ; « nom, prénom » en
minuscules suivi d'une date (« quintarel, jean \| 03-11-49 », 3/3 en clair) ; le premier mot de « NOM NOM, Prénom » (« KERDAVIL
[NOM_1], [NOM_2] »). Atteindre le nom sans prénom connu coûterait 58 % de faux positifs sur les libellés en minuscules
(mesure de la PR) : choix de la fiche, non levé. Aucune règle qui retire du masquage n'est inscrite (décisions 94 et 107).

#### I. Sur-masquage de #956 : mot sans majuscule derrière « nom », « prénom », « patient », « résident » (P2-568, décision 118)

Contexte. #956 lit, **en texte sans casse ordinaire** (tout en minuscules ou tout en capitales), le mot qui suit « nom »,
« prénom », « patient » ou « résident » (avec « : » ou un blanc, étiquette au féminin et sans accent comprises) comme un
`nom`, et un second mot s'il suit. Seules des **listes fermées** écartent un mot (mots outils, verbes conjugués, états,
jours et mois, autres étiquettes, quelques qualificatifs cliniques : « agité », « anxieux », « suivi »…, mots à élision,
sigles de la liste, types d'établissement, grandes communes, organismes). Tout autre mot est masqué : rien ne distingue
« patient marcelin » de « patient diabétique ». Principe 0 : le nom laissé en clair derrière l'étiquette (80/80 en
minuscules et 55/80 en capitales sur la grille de #946 avant #956, 0/80 et 0/80 après) pèse plus que ces mots. La règle
ne masque jamais l'étiquette elle-même. Taux de la sonde de #956 : 4 faux positifs en voisinage, 81 en témoins, 34 mots
mal typés, sur 491 phrases (plus 1 en complément : « rue », ligne I8).

| # | Forme | Exemple synthétique | PR, tâche | Décision | Taux (sonde) |
|---|---|---|---|---|---|
| I1 | **Mot d'usage ou état clinique** hors de la liste fermée | « le patient diabétique est suivi. » → `le patient [NOM_1] est suivi.` ; « patient coopérant ce matin. » ; « LE PATIENT ALITÉ REFUSE. » ; « le nom patronymique est requis. » ; « le prénom composé est requis. » ; « hémiplégique », « fumeur », « grabataire » | #956 (P2-568) | 118 | 34/40 (85 %), minuscules et capitales réunies |
| I2 | **Sigle** hors de la liste | « patient tsa suivi. » → `patient [NOM_1] suivi.` ; « patient hdt levée. » → `patient [NOM_1].` ; « tdah », « vih », « sep », « tca » | #956 (P2-568) | 118 | 14/24 (58 %) |
| I3 | **Étiquette de formulaire après le nom**, suivie de sa donnée : l'étiquette est absorbée comme second mot du nom, la donnée reste masquée si un détecteur la lit | « patient marcelin nir 1 50 03 25 056 123 17 » → `patient [NOM_1] [NIR_1]` ; « nom ferrandou mail f@exemple.fr » → `nom [NOM_1] [EMAIL_1]` ; « patient marcelin chambre 12 » → `patient [NOM_1] 12` ; « nom ferrandou ville besançon » → `nom [NOM_1] besançon` ; « nom ferrandou mutuelle mgen » → `nom [NOM_1] mgen` ; « ipp », « poids », « taille » | #956 (P2-568) | 118 | 18/40 (45 %) |
| I4 | **Étiquette seule, puis un champ** : le mot du champ est lu comme un nom | « patient : chambre 12 » → `patient : [NOM_1] 12` ; « nom : idem » → `nom : [NOM_1]` ; « nom : champ vide » → `nom : [NOM_1] vide` ; « patient : sortant demain » | #956 (P2-568) | 118 | 7/24 (29 %) |
| I5 | **Type d'établissement** derrière l'étiquette | « résident maison de retraite. » → `résident [NOM_1] de retraite.` ; « patient institut suivi. » → `patient [NOM_1] suivi.` | #956 (P2-568) | 118 | 4/24 (17 %) |
| I6 | **Commune** derrière l'étiquette : masquée sous `[NOM`, pas sous `[ADRESSE` | « résident vesoul accueilli. » → `résident [NOM_1].` (« accueilli » est absorbé) ; « patient belfort suivi. » → `patient [NOM_1] suivi.` | #956 (P2-568) | 118 | 4/20 (20 %) faux positifs ; 18/20 mal typées (commune → nom) |
| I7 | **Profession** derrière l'étiquette : masquée sous `[NOM` | « patient boulanger retraité. » → `patient [NOM_1] retraité.` | #956 (P2-568) | 118 | 0/20 faux positif ; 16/20 mal typées (profession → nom) |
| I8 | **Mot voisin du nom absorbé comme second mot**, lu par un autre détecteur ou non | « nom ferrandou rue des lilas » → `nom [NOM_1] des lilas` (« rue » est masqué, « des lilas » reste en clair) ; « patient marcelin https://exemple.fr/dossier » → `patient [NOM_1]://exemple.fr/dossier` (« https » est masqué, le reste de l'URL reste en clair) | #956 (P2-568) | 118 | 4 cas de voisinage sur 52 (NIR, URL) ; « rue » : 1 cas |

**Conséquence de I3, I6, I7 et I8.** Rien de ce que `main` masquait ne passe en clair, mais le jeton absorbe un mot de
l'entourage : le LLM ne voit plus « nir », « mail », « chambre » ni « rue », et une commune ou une profession est
pseudonymisée comme une personne. La restauration reste exacte. Pour I8, le reste de l'URL (« ://exemple.fr/dossier ») et
« des lilas » restent lisibles : c'est une fuite ancienne, la base ne les masquait pas non plus.

**Ce que #956 ne change pas.** Texte en casse ordinaire : la règle est éteinte (« Nom : Aspirine », « Nom d'usage :
Néant » ne bougent pas). Mots écartés par la liste fermée : « le patient agité refuse le repas, le résident est calme. »
reste en clair, sans jeton (rejeu sur `main`). Phrases sans étiquette (« patienter », « surnom », « pronom ») : 0/20.
Jours et mois : 0/24. Grille de #946 (10 familles, 820 témoins, 2 casses) : 0 mot nouveau. Garde de couverture : 0
document moins masqué ; **52 documents plus masqués**, tous dans `flou/pred_sonde_gardes.jsonl`, que ni l'agent de la PR ni
la sonde n'ont relus un à un : on ne sait pas dire combien sont un nom gagné et combien un faux positif.

**Reste en clair, hors de la règle** (fuites, pas du sur-masquage ; sonde de #956, identiques sur la base) : la **valeur
en capitales dans un texte en minuscules** (« nom : FERRANDOU, prénom : odile », « le résident VAUTHIER est suivi. »,
gardée par la règle) ; le nom en casse ordinaire derrière l'étiquette (« Nom Ferrandou », « PATIENT Marcelin », texte hors
de la règle) ; l'élision (« le nom d'hérouville ») ; les noms de deux lettres (« le nom li ») ; les noms identiques à un
mot écarté ou à un mois (« le patient seul », « le résident nouveau », « le prénom avril », « le patient nancy ») ; le
pluriel (« les patients ferrandou et marcelin ») ; « nom de famille », « nom de naissance », « nom d'usage » + nom ;
« patient(e) », « patient - ferrandou », « nom = ferrandou » ; le saut de ligne entre l'étiquette et le nom (« nom⏎ferrandou
»). Un texte entièrement en capitales dont le mot qui suit l'étiquette est un libellé (« NOM : COURRIEL ») est masqué
(`NOM : [NOM_1]`) si ce libellé n'est pas dans les listes. Aucune règle qui retire du masquage n'est inscrite (décisions 94 et 107).

**Ce que ces deux parties ne disent pas.** Les mesures viennent de gabarits courts, de listes de mots fixes et de noms
inventés ; aucun texte réel n'a été essayé (règle 1), et la fréquence de ces formes dans un dossier réel n'est pas
mesurée. Le coût en temps des deux règles sur de gros textes n'est pas mesuré à part. Les taux de la sonde de #949 (456
phrases) et de #956 (491 phrases) ne se comparent pas entre eux : gabarits, séparateurs et familles diffèrent.

### Sur-masquage de main, mesuré par #959 : type d'établissement en minuscules + mot courant (P2-581, décision 118)

#### J. Type d'établissement en minuscules suivi d'un mot courant en minuscules (P2-576, #959)

Contexte. La ligne de la partie F (« au centre jeudi », « à l'hôpital ferme ») n'avait pas de taux. #959 (P2-576, mesure,
fusionnée par la décision 118) en donne un. Ce n'est pas un effet de #945 : c'est une lecture de `main`, qui existait
avant elle. Trois des sept types (« centre », « hôpital », « lycée »), écrits en minuscules avec leur préposition et suivis
d'**un mot quelconque en minuscules**, sont masqués avec ce mot comme un nom d'établissement. Le mot n'a pas besoin d'être
un nom : jours, mois, verbes conjugués, adverbes et noms communs sont masqués de la même façon. Principe 0 : un nom
d'établissement laissé en clair pèse plus que ces mots. **La cause dans le code n'est pas établie** par la mesure (elle
mesure, elle ne lit pas la règle) ; ce texte ne dit donc pas pourquoi, seulement ce qui est masqué.

| # | Forme | Exemple synthétique (rejoué sur `main` à `e908cef`) | PR, tâche | Décision | Taux (mesure ; chemin `Ecluse.redact`) |
|---|---|---|---|---|---|
| J1 | « centre » + mot en minuscules | « Rendez-vous au centre jeudi. » → `Rendez-vous au [ETABLISSEMENT_1].` ; « Réunion au centre demain. » | #959 (P2-576) | 118 | 158/160 = 98,8 % (IC 95,6 à 99,7) ; 100 % pour jours, verbes et adverbes, 38/40 pour les noms communs |
| J2 | « hôpital » + mot en minuscules (après l'élision « l' ») | « Elle est passée à l'hôpital ferme. » → `Elle est passée à l'[ETABLISSEMENT_1].` | #959 (P2-576) | 118 | 158/160 = 98,8 % (IC 95,6 à 99,7), mêmes familles |
| J3 | « lycée » + mot en minuscules | « Il travaille au lycée mardi. » → `Il travaille au [ETABLISSEMENT_1].` | #959 (P2-576) | 118 | 158/160 = 98,8 % (IC 95,6 à 99,7), mêmes familles |
| J4 | « école », « collège », « institut », « crèche » + mot en minuscules : **pas masqués** | « Il va à l'école jeudi. », « Il est à la crèche jeudi. » restent en clair | #959 (P2-576) | 118 | 0/160 chacun (IC 0,0 à 2,3) |
| J5 | **Même mot sans type d'établissement** : pas masqué | « Rendez-vous au bureau jeudi. » | #959 (P2-576) | 118 | 0/1 120 (IC 0,0 à 0,3) |

**Ensemble.** 474 témoins sur 1 120 avec type sont masqués (42,3 %, IC 39,5 à 45,2), tous sous le type `etablissement`.
Les 2 240 témoins (graine 42, deux cadres de phrase, 20 mots par type et par famille) sont fabriqués et ne contiennent aucun
nom : tout masque y est un faux positif. Le taux ne dépend ni du cadre (« au centre jeudi » ou « Voir au centre jeudi. » :
79/80 dans les deux pour chacun des trois types) ni de la famille de mots : il tient **au type**. Le seul mot épargné
derrière les trois types est « dossier » (2 témoins par type).

**Ce que la ligne J ne dit pas.**
- **Elle n'annonce aucun masquage nouveau et n'en promet aucun** : un mot courant derrière un autre type, derrière un
  autre article (« le centre », « ce lycée ») ou après une autre préposition n'a pas été mesuré ; il peut être masqué ou
  non. Les listes de mots sont fixes (23 à 25 entrées par famille) : un mot absent des listes n'est pas mesuré.
- **Le type écrit n'est pas toujours masqué.** Pour J2, la mesure de #959 note que le type écrit « à l'hôpital » reste
  lisible : le rejeu de cette page montre l'inverse sur nos exemples (« hôpital ferme » est un seul empan masqué, le « l' »
  reste lisible). Les deux lectures portent sur le même chemin ; l'écart tient sans doute à ce que l'une compte des
  témoins et l'autre des positions, mais ce n'est pas élucidé. Dans les deux cas, le mot qui suit est masqué.
- **Le type du jeton est celui d'un établissement**, même si le mot masqué est un jour ou un verbe. Rien ne part en clair ;
  le LLM reçoit un jeton à la place du mot, et `Ecluse.restore` rend le texte exact.
- 20 mots par cellule : l'IC à 95 % d'une cellule à 40/40 va de 91,2 à 100 %. Un taux dit ces gabarits, pas le français.
- Aucun texte réel n'a été essayé (règle 1).

**Décision.** Sur-masquage accepté au titre du principe 0 ; **aucune règle qui retire du masquage n'est inscrite**
(décisions 94 et 107). Pas de correction proposée ici : c'est une décision du mainteneur, comme pour #945.

### Fusions du matin du 12 décembre 2026, suite : sur-masquage de #953 et de #963 (P2-586, décision 120)

La décision 120 accepte, au titre du principe 0, le sur-masquage de #953 (P2-569 : « institut », « maison de retraite »,
« établissement » + « entre X et Y ») et de #963 (P2-575 : mot capitalisé après « et » ou « ou » qui suit un nom déjà
masqué). Chaque ligne donne sa forme, un exemple synthétique, le taux relevé, la PR et la décision. **Aucune promesse
nouvelle** : une forme qui n'est pas écrite ici comme masquée ne l'est pas, et une forme écrite ici n'est pas garantie de
l'être (listes de mots et gabarits fixes). Tous les exemples sont inventés. Chemin mesuré partout : `Ecluse.redact` sans
option, c'est-à-dire ce que reçoit le LLM. Les phrases d'exemple de cette page ont été rejouées sur `main` (`5136cfc`) ;
les taux viennent des deux PR et de leurs sondes indépendantes et ne sont pas rejoués. Le texte reste restaurable
(`Ecluse.restore` exact sur les 900 + 486 cas des sondes de #953 et les 433 de #963) : le LLM reçoit un jeton à la place
du mot.

**Lire les taux.** « Faux positif nouveau » = masqué sur la tête de la PR, lisible sur sa base, dans un témoin fabriqué
sans donnée personnelle. Les familles sont de 10 à 30 cas : un taux dit ces mots et ces gabarits, pas le français, et pas
un dossier réel. Les deux sondes n'ont trouvé **aucune régression** (aucun caractère masqué sur la base ne passe en clair
sur la tête) et **aucune restauration fausse**. Les critères chiffrés des fiches sont tenus pour les gains (#953 : 30
témoins sur 30 par forme ; #963 : 24 listes sur 24), mais **les corpus des fiches ne contiennent pas les mots ci-dessous**.
Garde de couverture des deux PR : 0 document moins masqué, 0 plus masqué, 493 478 identiques ; **aucun corpus du dépôt
ne contient ces formes**, la garde ne voit donc ni le gain ni ces faux positifs. #953 ne tient pas le critère « mots d'usage
hors liste non aggravés » de sa fiche (voir K1) : c'est un choix du mainteneur (décision 120), non une erreur de mesure.

#### K. Sur-masquage de #953 : « institut », « maison de retraite », « établissement » + « entre X et Y » (P2-569, décision 120)

Contexte. #953 masque le type et ce qui suit « entre » jusqu'à « et Y » (X et Y compris), en casse normale, en minuscules
et en capitales. Avant elle, ces trois types n'étaient pas lus (« foyer entre X et Y » l'était, par la prolongation de
P2-544). Les gardes de la règle écartent des **listes fermées** (durées, nombres en lettres, sigles connus, groupes, mots
d'usage de la liste, jours, mois, civilités, étiquettes de formulaire en tête de X ou Y, nom de voie) ; tout autre mot de
part et d'autre de « et » est lu comme un lieu. Aucune garde ne lit le sens de « entre » : verbe ou préposition, la règle
ne le distingue pas. Principe 0 : un nom d'établissement laissé en clair (« maison de retraite entre Loue et Doubs » :
9 cas sur 9 en minuscules avant #953) pèse plus que ces mots. C'est un sur-masquage **nouveau** de `main`, pas un effet
ancien : sur la base, rien de ces phrases n'était masqué.

| # | Forme | Exemple synthétique (rejoué sur `main` à `5136cfc`) | PR, tâche | Décision | Taux (sondes de #953) |
|---|---|---|---|---|---|
| K1 | **Mots d'usage hors liste** de part et d'autre de « et » | « l'institut entre théorie et pratique est fermé. » → `l'[ETABLISSEMENT_1] est fermé.` ; « un établissement entre hôpital et domicile, au calme. » → `un [ETABLISSEMENT_1], au calme.` | #953 (P2-569) | 120 | PR, par type : 12/12 pour chacun des 3 types ; sonde 1 : 30/30 textes en minuscules (120/180 mots, 66,7 %) et 25/30 en capitales (100/180, 55,6 %) ; lot de témoins 14/24 (58 %) ; sonde 2 : 16/24 (67 %). **Critère de la fiche (« non aggravés ») non tenu** |
| K2 | **« entre » verbe**, suivi d'un adverbe ou d'une locution, puis « et » | « L'institut entre lentement et sûrement dans la démarche qualité. » → `L'[ETABLISSEMENT_1] dans la démarche qualité.` ; « L'établissement entre ici et maintenant… » | #953 (P2-569) | 120 | 10/12 (83 %) ; sonde 2 : « entre eux et nous », « entre autres et surtout » masqués aussi |
| K3 | **Sigle** hors liste, ou sigles de formation | « UN INSTITUT ENTRE ORS ET URPS POUR LA COORDINATION. » → `UN [ETABLISSEMENT_1] POUR LA COORDINATION.` ; « L'institut entre IFSI et IFAS organise les cours. » | #953 (P2-569) | 120 | sondes 1 : 18/18 en minuscules (72/108 mots, 66,7 %), 15/18 en capitales ; lot de témoins 6/24 (25 %) ; sonde 2 : 2/20 (10 %) ; sigles de la liste (« CHU et EHPAD ») : 0 |
| K4 | **Étiquette de formulaire** comme borne | « formulaire de l'institut entre nom et prénom à remplir. » → `formulaire de l'[ETABLISSEMENT_1] à remplir.` ; « entre patient et résident », « médecin et infirmier », « sexe et âge » | #953 (P2-569) | 120 | 5/12 (42 %) ; sonde 2 : 8/20 (40 %) |
| K5 | **Saison, mot composé** : le type est masqué avec les deux mots de part et d'autre, quelle que soit leur nature | « fermeture de la maison de retraite entre été et automne pour travaux. » → `fermeture de la [ETABLISSEMENT_1] pour travaux.` ; « sous-établissement entre gare et port. » → `sous-[ETABLISSEMENT_1].` | #953 (P2-569) | 120 | jours et mois : 2/24 (« été », « automne ») ; « sous-établissement » : 1/12 ; autres voisins graphiques (« établissements », « institution », « rétablissement ») : 0 |
| K6 | **Commune réelle** de part et d'autre : masquée sous `[ETABLISSEMENT`, pas sous `[ADRESSE` | « un institut entre Vesoul et Lure accueille des adultes. » → `un [ETABLISSEMENT_1] accueille des adultes.` | #953 (P2-569) | 120 | 12/12 mal typés (type `etablissement` au lieu du quasi-identifiant lieu) |
| K7 | **Le type absorbe un voisin de ligne** et le jeton de l'étiquette change autour | « Institut entre cours et stages⏎Tél 06 41 27 93 58 » → `[ETABLISSEMENT_1]⏎Tél [TELEPHONE_1]` (l'étiquette « Tél » reste lisible, la donnée est masquée) ; « Prénom : institut entre eux et nous » → `Prénom : [NOM_1] [ETABLISSEMENT_1]` (#956 lit « institut » comme un nom, puis #953 lit le reste) | #953 (P2-569), #956 (P2-568) | 120 | sonde 2 : étiquette suivie de sa donnée 4/20 (20 %) ; l'étiquette elle-même n'est jamais masquée par #953 |

**Conséquence.** Rien de ce que `main` masquait ne passe en clair. Le LLM ne voit plus ni le type ni les deux mots qui
suivent « entre » ; il reçoit un jeton `[ETABLISSEMENT_n]` à la place d'un verbe, d'un adverbe, d'une étiquette ou d'une
commune. Les mots d'usage **de la liste** (« midi et deux », « ville et campagne », jours, mois, nombres en lettres,
durées) ne sont pas masqués : « l'institut entre midi et deux, mme perrin. » → `l'institut entre midi et deux, [NOM_1].`
(rejeu sur `main`).

**Reste en clair, hors de la règle** (fuites anciennes, pas du sur-masquage ; identiques sur la base, sondes de #953) :
le nom ou le prénom qui suit « et Y » sans civilité (« établissement entre clairfonds et rouvenne grandperrin lucie » →
`[ETABLISSEMENT_1] grandperrin lucie`, rejeu sur `main`) ; le même nom sur la ligne suivante (« maison de retraite entre
vaudrelle et morvanche⏎boillotat jeanne » → `[ETABLISSEMENT_1]⏎boillotat jeanne`) ; l'étiquette de formulaire dans Y
(« institut entre morvaine et Nom Vernoux Prénom Odile. » → `[ETABLISSEMENT_1] Vernoux [NOM_1].` : « Vernoux » reste en
clair, « Nom » et « Prénom » partent dans le jeton) ; une URL en Y (« institut entre morvaine et www.vernoux-odile.fr »
reste en clair, la règle ne s'applique pas) ; la civilité en Y en capitales (« INSTITUT ENTRE MME PERRICHON ET M.
BOILLOTAT » → `INSTITUT ENTRE [NOM_1]. BOILLOTAT`, « BOILLOTAT » en clair) ; le code postal seul après la forme.
Aucune règle qui retire du masquage n'est inscrite (décisions 94 et 107). La seule piste de la PR pour K1 (exiger une commune
connue en X ou Y) est un lexique et une perte de rappel : décision du mainteneur, non prise.

#### L. Sur-masquage de #963 : mot capitalisé après « et » ou « ou » qui suit un nom masqué (P2-575, décision 120)

Contexte. #963 masque le mot capitalisé qui suit « et » ou « ou » (en minuscules) **juste après un nom déjà masqué**,
et au plus deux mots capitalisés de plus (nom à deux mots). Liste de proche en proche (« A, B et C », « A et B et C »).
Mots écartés par listes fermées : jours, mois, sigles, communes de la liste, civilités, types d'établissement,
organismes, mots neutres, fêtes du calendrier et mots de raison sociale (« Associés », « Fils », « Cie »). Tout autre mot
capitalisé est masqué comme un `nom` : rien ne distingue « Mme Brisemotte et Ferrandou » de « Mme Brisemotte et Urgent ».
La règle n'a pas de lexique des mots courants, des marques ni des pathologies. Principe 0 : le dernier nom d'une liste
laissé en clair (« Mme Brisemotte et Ferrandou » : 0/24 masqués sur `main`, 24/24 sur la tête) pèse plus que ces mots.
Le lien n'est lu qu'en minuscules : « ET » et « Et » ne déclenchent rien, donc **aucun faux positif en capitales** dans
la sonde.

| # | Forme | Exemple synthétique (rejoué sur `main` à `5136cfc`) | PR, tâche | Décision | Taux (sonde de #963, casse normale) |
|---|---|---|---|---|---|
| L1 | **Mot courant capitalisé** (début de phrase, titre, intitulé) | « Entretien prévu par Mme Brisemotte et Urgent. » → `Entretien prévu par [NOM_1] et [NOM_2].` ; « Important », « Conclusion », « Remarque », « Objet », « Suite », « Résultat », « Rappel », « Information » | #963 (P2-575) | 120 | 9/14 (64 %) |
| L2 | **Logiciel ou marque** | « … et Doctolib. » → `… et [NOM_2].` ; « Google », « Excel », « Teams », « Outlook », « Zoom », « Copilot », « Word » | #963 (P2-575) | 120 | 8/10 (80 %) |
| L3 | **Pathologie** : une donnée de santé masquée sous un type de personne | « … et Alzheimer. » → `… et [NOM_2].` ; « Parkinson », « Covid », « Crohn », « Asperger », « Down », « Charcot », « Huntington », « Basedow », « Lyme » | #963 (P2-575) | 120 | 10/10 (100 %) |
| L4 | **Collectif, pronom, fête composée** hors des listes | « … et Collaborateurs. » → `… et [NOM_2].` ; « Entourage », « Voisins » ; « Moi » ; « Mardi-Gras » | #963 (P2-575) | 120 | raison sociale et famille 3/12 (25 %) ; pronoms et quantifieurs 1/10 (« Moi ») ; fêtes 1/10 (« Mardi-Gras ») |
| L5 | **Commune, établissement** : masqués, mais sous `[NOM`, pas sous `[ADRESSE` ni `[ETABLISSEMENT` | « Entretien prévu par Mme Brisemotte et Ornans. » → `… et [NOM_2].` ; « Belfort » ; « et Maison Saint-Joseph » | #963 (P2-575) | 120 | communes petites 10/10 mal typées, grandes 1/10 (« Belfort »), établissements 3/10 ; faux positif au sens strict : 0 |
| L6 | **Étiquette de formulaire** suivie de sa donnée : l'étiquette est lue comme le dernier nom, la donnée reste masquée par son détecteur | « Coordonnées de Mme Brisemotte et Adresse 12 rue des Lilas. » → `… et [NOM_2] [ADRESSE_1].` ; « … et Tél 06 12 34 56 78. » → `… et [NOM_2] [TELEPHONE_1].` ; « Mail », « Portable », « Domicile », « Téléphone », « Courriel », « Fax », « Contact », « Nir », « Date de naissance » | #963 (P2-575) | 120 | 24/24 (100 %), espace simple et insécable |
| L7 | **Étiquette avalée après un vrai nom** : le nom est gagné, l'étiquette ou le mot qui le suit part dans le même jeton | « Mme Brisemotte et Ferrandou Né le 04/11/1948. » → `[NOM_1] et [NOM_2] le [DATE_NAISSANCE_1].` (« Né » absorbé) ; « … Ferrandou Tél 06 12 34 56 78. » → `… [NOM_2] [TELEPHONE_1].` ; « … Ferrandou Chambre 12 Pavillon Est. » → `[NOM_2] 12 Pavillon Est.` (« Chambre » absorbé) | #963 (P2-575) | 120 | sonde : « Né », « Tél », « Nir », « Adresse », « Domicile », « Finess », « Iban », « Rpps », « Chambre », « Lieu-dit » ; pas de taux (gabarits non répétés par famille) |
| L8 | **Nom suivi d'une commune ou d'une voie** : l'empan ajouté prend jusqu'à deux mots, l'adresse proche est mal typée | « Mme Brisemotte et Ferrandou Grande Rue 25290 Ornans. » → `[NOM_1] et [NOM_2] [ADRESSE_1].` (« Grande Rue » dans le jeton nom) ; « … Ferrandou Ornans le 12/03. » → `[NOM_2] le 12/03.` | #963 (P2-575) | 120 | 3 cas mal typés sur 44 en R3 |

Familles à 0 sur la sonde : jours et mois (0/19), témoin sans nom avant « et » (0/14), sigles (0/10), professions (0/10) ;
tout le tableau en capitales (0 sur chaque famille).

**Conséquence.** Rien de ce que `main` masquait ne passe en clair. Le LLM ne voit plus le mot (« Urgent »,
« Doctolib », « Alzheimer ») ni, pour L6 à L8, l'étiquette ou le mot de voisinage ; un lieu ou une maladie est pseudonymisé
comme une personne. **L3 est le cas le plus sensible** : une pathologie citée après le nom d'une personne (« Mme X et
Alzheimer ») est remplacée par un jeton de personne : le LLM ne voit plus le nom de la maladie, et le jeton ne porte
pas d'information sur elle. La restauration reste exacte.

**Reste en clair, hors de la règle** (fuites anciennes, pas du sur-masquage ; identiques sur la base, sonde de #963, rejeu
sur `main`) : l'**ancre elle-même non masquée** (au moment de #963, « Présents : Josiane Brisemotte et Lampourdin. » était en clair en entier :
`prenomsInsee` était alors désactivé par défaut, `Josiane Brisemotte` n'était pas lu, donc la règle ne se déclenchait pas ; 20 cas de
la sonde avaient cette ancre. **Depuis P2-615**, `prenomsInsee` est actif par défaut : sur main, cette phrase donne
`Présents : [NOM_1] et Lampourdin.` (sonde du 18 décembre 2026) ; « Lampourdin » reste en clair ; les 20 cas n'ont pas été rejoués) ; l'**ancre lue en minuscules** (« vu avec mme brisemotte et Ferrandou. » → `vu avec [NOM_1] et Ferrandou.`) ; la
**virgule** (« Présents : Mme Brisemotte, Ferrandou et Quenouillet. » → `[NOM_1], Ferrandou et Quenouillet.`) ; « et/ou »
(« Mme Brisemotte et/ou Ferrandou. » : « Ferrandou » en clair) ; « et FERRANDOU » en capitales (« Mme Brisemotte et
FERRANDOU. » : en clair) ; le saut de ligne autour de « et » ; les particules (« D'Almeyrac », « Le Gouarnec », « de La
Ferrandière », « Van Der Ferren ») ; « et sa fille Ferrandou » ; un troisième nom après une virgule (« Mme Brisemotte et Ferrandou, Quenouillet et Bardanou. » : « Ferrandou » gagné, « Quenouillet » et « Bardanou » en clair) ;
le nom perdu par un conflit avec une adresse (« Mme Brisemotte et Ferrandou Rue Pasteur 25000 Besançon. » →
`[NOM_1] et Ferrandou [ADRESSE_1].` : l'ajout perd contre l'adresse et « Ferrandou » reste en clair). Aucune règle qui
retire du masquage n'est inscrite (décisions 94 et 107).

**Ce que ces deux parties ne disent pas.** Les mesures viennent de gabarits courts, de listes de mots fixes et de noms
inventés ; aucun texte réel n'a été essayé (règle 1), et la fréquence de ces formes dans un dossier réel n'est pas
mesurée. Le coût en temps des deux règles sur de gros textes n'est pas mesuré à part. Les taux de #953 (900 et 486 cas) et
de #963 (433 cas) ne se comparent pas entre eux : gabarits, familles et tailles diffèrent. Les deux sondes de #953 ne
comptent pas pareil (« textes » ou « mots », cadres de phrase différents) : les deux sont donnés. Une ligne de #956
(partie I) et une de #953 (K7) se superposent sur « Prénom : institut… » : le jeton nom vient de #956, le jeton
établissement de #953.


### Plafond de lexèmes exécutés par document PDF (P2-602, décision 126)

Chaque page d'un PDF pèse une **estimation de son temps de lecture**, en unités d'environ 0,25 µs sur la machine de la
mesure, tirée des seuls comptes de la marche : lexèmes exécutés (formulaires redessinés et rabais de P2-590 compris),
redessins comptés une seconde fois, dix unités par dessin de formulaire, et pour chaque chaîne affichée 4 unités plus
une par octet. Le budget du document après *k* pages est de **2 000 000 + 150 000 × *k*** unités, sans dépasser
**8 000 000**. La page qui le dépasse est refusée `plafond_operateurs` (message fixe, aucun nombre lu dans le fichier)
par la marche, avant que la bibliothèque ne l'exécute. La première page n'est jugée que par ses propres budgets : aucun
document d'une page ne change de verdict.

Pourquoi : chaque page avait son budget, mais rien ne bornait leur somme. D'après la sonde de #982, une page
synthétique au bord du budget (formulaire de 100 000 `n` dessiné 72 fois) se lit en 0,3 à 0,7 s : 20 pages identiques
se lisaient en 7 à 8 s sans refus. Pourquoi des parts par page plutôt qu'un plafond fixe : un plafond fixe de
2 000 000 de lexèmes (première tête de #999) refusait des documents sains longs lus en moins de 1,6 s (5 sur 13 dans la
sonde de #999). Une page saine pèse de 3 000 à 125 000 unités et ne consomme jamais sa part ; une page lourde la
dépasse et le document est refusé dès la deuxième page. Pourquoi le poids des chaînes : `(a) Tj` coûte environ 1,7 µs
par chaîne, contre 0,1 à 0,25 µs pour un lexème de tracé ; sans lui, deux pages de 480 000 `(a) Tj` étaient lues en
2,6 s et trois refusées après 2,5 à 2,9 s (sonde de #999).

Mesures de la reprise 1 de #999 (une machine, une passe, `ingestPdf`) : les documents hostiles de la sonde (formulaire
de 100 000 `n` × 72 sur 3, 6 et 20 pages ; `(a) Tj` × 480 000 sur 2 et 6 pages ; un `TJ` de 320 000 chaînes sur 3 et 6
pages ; petit formulaire dessiné 60 000 fois sur 6 pages) sont refusés en 0,5 à 1,0 s, une page lue au plus ; 60 pages
de 28 000 `(a) Tj` (2,4 s sur `main`) sont refusées au plafond en 1,7 s, et 40 de ces pages sont lues en 1,6 s.

Ce que ce budget ne fait pas :
- une page seule reste lue jusqu'aux budgets de la page : le petit formulaire dessiné 198 700 fois se lit en 1,1 s, et
  sur deux pages le refus arrive après 1,7 s ;
- le tracé ouvert redessiné de la sonde de #982 reste à environ 200 Mo sur une page (le budget borne le nombre de pages
  lues, pas la mémoire d'une page) ;
- il compte les affichages de glyphes Type3 **depuis P2-609** (décision 131, `pdf_budget_document_type3_test.dart` : chaque
  code affiché pèse son coût et non un octet) ; le plafond propre aux Type3 (ci-dessous) reste, lui, par page. Il ne compte pas les motifs et
  masques souples au-delà de ce que compte l'exécution à blanc ;
- l'estimation n'est pas une durée : elle est calée sur une machine, et compte large le texte placé glyphe par glyphe
  (les nombres de `Tm` coûtent peu) et les longues chaînes. Sous le plafond, la lecture la plus longue mesurée est de 1,6 s ;
  une machine deux fois plus lente la porterait au-delà de 2 s.

Écarts connus, refus motivés (décision 100) : **200 pages de 3 000 glyphes placés un à un** (8 400 000 unités, lues en
1,5 s par `main`) sont refusées ; c'est 1 des 13 documents sains longs de la sonde de #999. Un document de dessins
vectoriels de 1 Mio de tracé par page (environ 408 000 lexèmes, cas L10 de la sonde de #797) est lu jusqu'à 7 pages et
refusé à partir de 8 ; 40 pages se lisaient en 4,8 à 6 s. Plus largement, tout document de plus de 8 000 000 d'unités
est refusé, sain ou non. Aucune mesure sur de vrais documents.

### Pages PDF mixtes : ombres lourdes et dégradés simples refusées (P2-616, décision 134)

**Ce qui est refusé.** À l'époque de #1014 (P2-616) : une page PDF qui mêlait une ombre (`sh`, ou peinture sous un motif d'ombre) **lourde**, c'est-à-dire un
maillage ou une fonction PostScript longue, et des dégradés **simples** était refusée `plafond_operateurs` (message
fixe, aucun nombre lu dans le fichier) : le poids d'un `sh` était celui de **l'ombre la plus lourde
citée par la page**, et chaque peinture sous motif d'ombre pesait la plus lourde des ombres de motif. **Depuis P2-617, chacun pèse sa propre ombre**
(voir plus bas) ; une page qui porte une ombre réellement lourde dépasse toujours le plafond. Le choix est volontairement grossier (« un `sh`
de trop, jamais un de moins ») ; le total passe dans le plafond de page et dans le budget du document de P2-610.

**Pourquoi.** Avant, un `sh` pesait 128 unités quelle que soit son ombre. La sonde de #1009 a montré des PDF hostiles lus
en 3,7 à 17,7 s sur `main` (1 000 `sh` à fonction PostScript de 3 000 opérations : 3,75 s ; maillage de 5 000 triangles,
200 `sh` × 20 pages : 15,9 s ; motif d'ombre peint 20 000 fois × 20 pages, sans `sh` : 17,7 s). Ils sont maintenant
refusés en moins de 60 ms. Chemin mesuré : `ingestFile` / `ingestPdf` (ingestion seule, aucun détecteur) ; une machine à 2 cœurs,
une passe ; PDF synthétiques.

**Corrigé par P2-617 (décision 134, `pdf_ombres_melees_test.dart`).** Chaque `sh` et chaque peinture sous motif d'ombre
pèsent désormais **leur propre** ombre, et non la plus lourde de la page : les six pages mixtes ci-dessous sont **de nouveau lues**
(groupe de tests « pages mixtes de la sonde de #1014 : lues »). Restent refusés : l'ombre lourde elle-même, et les formes
hostiles (nom échappé par `#`, premier opérande qui n'est pas le nom relevé), qui pèsent l'ombre la plus lourde de la page
(« un de trop, jamais un de moins »). Le paragraphe qui suit décrit l'état de #1014, **avant** P2-617.

**Écart accepté à l'époque de #1014 (décisions 100, 118 et 134), levé par P2-617.** La sonde de #1014 a trouvé **6 pages mixtes**, construites exprès,
lues en 6 à 195 ms sur la base et **refusées** alors : un maillage de Coons de 100 carreaux puis 200 `re f` sous un
motif axial ; un maillage de 500 triangles puis 2 000 `re f` ; un maillage de 5 000 triangles peint une fois sur 10 pages, puis 2 000 `re f` sous un motif léger par page ; un Coons de 100 carreaux puis 200
`sh` axiaux ; un Coons puis 50 `sh` légers × 10 pages ; un maillage de 500 triangles puis 500 `sh` légers × 5 pages. Aucun
PDF réel de cette forme n'a été essayé, et **la part de vrais PDF concernée n'est pas connue** (une page de plaquette avec
un dégradé de maillage et quelques dizaines de dégradés simples en est une forme plausible, non mesurée). Un PDF sain refusé
avec motif est toléré ; garder les refus prime. Sur le même banc : 0 refus nouveau sur 8 dégradés courants, mêmes verdicts
sur les 46 PDF sains et les 25 formulaires. Le plafond de page baisse aussi pour les fonctions PostScript plus longues :
environ 15 000 `sh` avec un programme de 200 octets, contre 31 250 avant.

**Ce que cela ne dit pas.** Un refus n'est jamais un « rien à masquer » : le document n'est pas lu et l'appelant en est
informé avec le motif. Les types 6 et 7 avec fonction, le type 7 seul, le texte affiché sous un motif d'ombre et une
ombre placée dans un masque souple n'ont pas été mesurés. P2-617 (fusionnée) pèse chaque ombre selon la sienne : ces six pages
sont lues. Cette ligne n'est pas une promesse.

### Plafond d'affichages de glyphes Type3 par page (P2-589, décision 122)

Une page PDF qui affiche plus de **2 000 000 de codes en police Type3**, rejeux compris, est refusée
`plafond_operateurs` (message fixe, aucun nombre lu dans le fichier). Ces rejeux sont les formulaires redessinés et
les carreaux d'un motif dont la cellule affiche du texte. La bibliothèque garde le glyphe dessiné, mais chaque code
affiché coûte encore son placement et l'extraction de son caractère. D'après la mesure de #971
(`bench/mesure_affichages_repetes.py`, graine 42), cela fait environ 520 ns et 120 octets par code : 10 000 000 de
codes étaient lus en 5 à 6 s et 1,2 Go, sans refus. Les pages de 1 000 000 de codes ou moins restent lues, et un
test lit encore 1 900 000 codes ; aucune mesure sur de vrais documents. Le plafond vaut **par page** : une page de
1 500 000 codes est lue, mais **deux** pages de 1 500 000 codes sont refusées `plafond_operateurs` par le **budget du
document** (P2-602, P2-609 ; test `pdf_type3_affichages_repetes_test.dart`, « deux pages de 1 500 000 codes »). Chaque code d'une chaîne Type3 compte, même sans procédure de glyphe ou en mode invisible :
on peut refuser de trop, jamais laisser passer.

### Sur-masquage de #973 : « établissement » en minuscules suivi d'un mot capitalisé (P2-596, décision 124)

**La règle.** Depuis #973 (P2-585, décision 124), « établissement » et « etablissement » (sans accent) sont lus comme un
type écrit en minuscules : un nom capitalisé juste derrière est masqué en entier (« à l'établissement Les Tilleuls »).
Elle ne fait qu'ajouter du masquage. Un filtre l'a resserrée avant la fusion : il écarte des listes fermées d'étiquettes,
de civilités, de mots de phrase et de sigles de 2 à 6 capitales. La PR de reprise suivante (#984) a été **fermée sans
fusion** (décision 125) ; ce qui suit décrit donc la règle telle qu'elle est sur `main`. Principe 0 : un nom
d'établissement laissé en clair pèse plus qu'un mot d'usage masqué à tort. **Le sur-masquage est accepté** (décision 124,
comme le mot capitalisé après « avec », décision 114) et **aucune règle qui retire du masquage n'est inscrite**.

**Ce que c'est, et ce que ce n'est pas.** Le mot capitalisé (ou la donnée qui le suit) est remplacé par un jeton
`etablissement`, et `Ecluse.restore` rend le texte exact. Les deux passages de la sonde de #973 n'ont trouvé **aucune
régression** (un nom de personne masqué sur la base qui repasse en clair : 0 sur 136 cas au 1er passage, 0 sur 202 au 2ᵉ)
et **aucune restauration fausse** (298, puis 389 cas). Un nom de personne voisin que l'empan avale reste masqué, parfois
sous le type `etablissement`.

Taux : **FP** = témoin synthétique sans nom d'établissement dont un mot ou une donnée est masqué avec la règle, en clair
avant. Chemin mesuré : **`Ecluse.redact`**, donc ce que reçoit le LLM. 1er passage : tête `afa12e9`, **avant** le filtre,
298 phrases. 2ᵉ passage : tête `c6831e4`, **après** le filtre, 389 phrases. Les rejeux de la colonne « exemple » ont été
faits à nouveau sur `main` (`e5b5c24`) le 12 décembre 2026.

| # | Forme | Exemple synthétique (rejoué sur `main`) | PR, tâche | Décision | Taux (sonde ; chemin `Ecluse.redact`) |
|---|---|---|---|---|---|
| EM1 | Mot d'usage capitalisé derrière le type : adjectif, participe, nom de rôle | « L'établissement Hôtelier est fermé. » → `L'[ETABLISSEMENT_1] est fermé.` ; « Un établissement Agréé est fermé. » | #973 (P2-585) | 124 | 1er passage 17/20 ; 2ᵉ passage 21/50 (42 %) : 0/19 pour les mots déjà dans les listes, **21/31** pour les mots voisins hors liste. « Scolaire », « Bancaire » sont, eux, restés en clair. **P2-608 (12 décembre, `main`) : 30/30 mots d'usage hors liste masqués** derrière « Un établissement » comme derrière « L'établissement » (Wilson 95 % : 88,6 à 100) ; exemples rejoués : « Un établissement Bailleur doit déclarer ses effectifs. » → `Un [ETABLISSEMENT_1] doit…`, « L'établissement Candidat ferme ses portes le lundi. » → `L'[ETABLISSEMENT_1] ferme…` ; commande `bash bench/mesure_usage_hors_liste_etablissement.sh 42` |
| EM2 | Sigle ou nom en casse mixte | « l'établissement Esat » et « l'établissement AGEFIPH » → `l'[ETABLISSEMENT_1]` ; « E.S.A.T. » → `l'[ETABLISSEMENT_1].S.A.T.` (les points restent lisibles) ; « ESAT » seul reste en clair | #973 | 124 | 1er passage 12/12 ; 2ᵉ passage 6/26 (23 %) : 1/9 déjà listés (`ESAT-IME`), 5/17 hors liste (plus de 6 lettres, casse mixte, points) |
| EM3 | Début de phrase sans ponctuation, mot capitalisé après le type | « Dans l'établissement Toutefois le directeur a signé. » → `Dans l'[ETABLISSEMENT_1] le directeur a signé.` ; « Cela », « Néanmoins » de même | #973 | 124 | 1er passage 9/12 ; 2ᵉ passage 11/22 (50 %) : 0/3 listés, **11/19** hors liste |
| EM4 | Étiquette de formulaire suivie de sa donnée | « Coordonnées de l'établissement Portable 06 12 34 56 78 » → `…l'[ETABLISSEMENT_1] [TELEPHONE_1]` ; « N° Finess 250784121 » → `l'[ETABLISSEMENT_1]° Finess [FINESS_1]` ; « Capacité 40 lits » | #973 | 124 | 1er passage 27/28 ; 2ᵉ passage 24/52 (46 %) : 0/18 listées, **24/34** hors liste (Portable, E-mail, Mél, Interlocuteur, Référent, N° Finess, Raison sociale, Coordonnées, Localisation, Capacité, Cedex, Matricule) |
| EM5 | Étiquette ou mot qui **absorbe** une donnée voisine | « Coordonnées de l'établissement Raison sociale Les Tilleuls » → `…l'[ETABLISSEMENT_1] sociale Les Tilleuls` (le nom reste **en clair sur la base comme sur `main`**, l'empan est mal posé) ; « Interlocuteur Anouk Ferrandou » : le nom est avalé par le jeton | #973 | 124 | cas relevés par le 2ᵉ passage, non chiffrés à part. Les données qui suivent (téléphone, courriel, FINESS, adresse) restent masquées sous leur propre type |
| EM6 | Jour ou mois | « À l'établissement Mars prochain nous ouvrons. » → `À l'[ETABLISSEMENT_1] prochain nous ouvrons.` | #973 | 124 | 1er passage 2/16 (`Mars`, `Avril`) ; 2ᵉ passage 2/15 (les mêmes deux) ; 0/13 pour les autres mois et jours |
| EM7 | Commune derrière le type : **mal typée** | « L'établissement Besançon recrute. » → `L'[ETABLISSEMENT_1] recrute.` ; « Vesoul » de même | #973 | 124 | 1er passage 20/20, 2ᵉ passage 12/12 mal typés. La commune était en clair sur la base : la protection augmente, mais le jeton dit `etablissement`, pas `adresse` |
| EM8 | Type absorbé devant un nom de personne | « Le directeur de l'établissement Maëlys Quintard a signé. » → `Le directeur de l'[ETABLISSEMENT_1] [NOM_1] a signé.` ; « À l'établissement Mme Quintard est arrivée. » → `À l'établissement [NOM_1] est arrivée.` (ce second cas est **resserré**, le premier ne l'est pas) | #973 | 124 | 1er passage 30 cas ; 2ᵉ passage 8/24 (R2) et 3/18 (nom collé au nom d'établissement). Le nom de personne reste masqué dans tous |
| EM9 | Témoin de contrôle sans nom | « Le chef d'établissement Adjoint a signé. » reste en clair sur `main` | #973 | 124 | 1er passage 1/10, 2ᵉ passage 2/10 (`Mars prochain`, `projet d'établissement Commun`) |

**Ce que le tableau dit, et ne dit pas.**
- **Le filtre de la reprise couvre les mots qu'il énumère**, pas la famille. Les mots voisins non listés restent
  masqués : EM1 à EM4 retombent à 0 sur les mots déjà vus, mais à 21/31, 5/17, 11/19 et 24/34 sur des mots nouveaux. Un
  mot capitalisé seul ne se distingue d'un nom que par un lexique, que ni la règle ni le dépôt n'embarquent.
- **Mots d'usage hors liste : le taux dépend du choix des mots.** Trois batteries de 30 mots, chacune de la main d'un agent,
  donnent des résultats très différents sur `Ecluse.redact` : la batterie de #973 (agent B, **non versionnée**, ses mots ne sont ni
  dans le dépôt ni dans les comptes rendus de #973 et #984) **17/30** derrière « Un établissement » et « L'établissement » sur `main` ; celle de #984 (« mots neufs »,
  non versionnée) **16/30** derrière « Un » sur `main` d'alors ; celle de P2-608 (versionnée dans `bench/`, graine 42,
  chaque mot absent des listes fermées et des terminaisons filtrées par la règle) **30/30** dans les deux cadres.
  Lecture : le filtre de la règle écarte des listes fermées et des terminaisons (-aire, -al, -ique, -if, -é, -ant,
  -ent, -el…) ; les mots de P2-608 sont choisis hors de ces deux familles, d'où 30/30. L'écart avec 17/30 et 16/30 vient
  **probablement** de mots à terminaison filtrée dans les batteries de B, mais ses mots ne sont pas disponibles :
  hypothèse non vérifiée. Le taux dépend donc du choix des mots, pas d'une propriété du français. 7/30 seulement avec #984, fermée sans fusion. Aucune de ces
  batteries n'a la valeur d'un taux sur des textes réels.
- **Ce que la règle ne protège pas** (fuites anciennes ou coût assumé, rejoués sur `main`) : « Il vit à l'établissement
  Le Floréal. » et « … Notre Dame. » restent **en clair** (terminaison en -al, ou « notre » dans la liste des mots qui ne
  nomment pas) ; « Bellevue » est masqué. Ni « ÉTABLISSEMENT » en capitales, ni « Établissement » à initiale capitale, ni
  l'espace insécable après le type ne sont lus par cette règle : le nom reste en clair comme avant. Un nom de personne
  isolé après le type (« Anouk Ferrandou vit à l'établissement Soleiade. ») reste en clair quand le prénom est inconnu
  (suite : P2-595 et P2-597).
- **La garde de couverture ne voit pas ce motif** : 66 jeux, 0 document moins masqué, 0 plus masqué, 493 478 identiques,
  car aucun corpus ne contient « établissement » suivi d'un mot capitalisé non déjà masqué. « 0 plus masqué » ne dit
  donc pas que le sur-masquage est nul.
- Mots et noms de listes fixes, gabarits courts : un taux ne vaut que pour eux, pas pour le français. Aucun texte réel
  essayé (règle 1).

Aucune promesse nouvelle : cette section décrit un sur-masquage accepté, pas une garantie.

### Noms en clair avant et après P2-613 et P2-615 (P2-595, P2-597, P2-606, P2-607, P2-614, décisions 129, 132, 133 et 134)

Cette section chiffre ce que `Ecluse.redact` laisse en clair sur deux formes de noms, **avant** et **après** les deux
changements du mainteneur : #1016 (P2-613, décision 132 : nom de famille seul devant « a » + participe) et #1015 (P2-615,
décisions 132 et 133 : `prenomsInsee` actif par défaut, table intégrée à la bibliothèque). Elle ne promet aucune
correction. **Chemin mesuré : `Ecluse.redact`, ce que reçoit le LLM**, graine 42, phrases fabriquées et noms inventés ;
aucun texte réel. Les taux « après » ont été **rejoués sur `main` à `9c207ce` par P2-614** (`bash
bench/mesure_prenom_inconnu_devant_nom.sh 42`, `bash bench/mesure_nom_seul_sans_civilite.sh 42`, `bash
bench/mesure_nom_colle_apres_nom.sh 42`) et sont égaux à ceux des PR. Ils valent pour ces phrases, pas pour le français.

#### Ce qui est masqué maintenant

| Réf. | Forme | Exemple synthétique (`Ecluse.redact`, rejoué sur `main` à `9c207ce`) | En clair avant | En clair après | PR | Décision |
|---|---|---|---|---|---|---|
| PN1 | Prénom **absent de `frenchFirstNames`** suivi d'un nom, sans civilité ni libellé | « Lundi, Andrée Brisemotte est arrivée au guichet. » → `Lundi, [NOM_1] est arrivée au guichet.` ; « Le colis attendait Marcelle Brisemotte au guichet lundi. » → `…attendait [NOM_1] au guichet lundi.` | **223/240 = 92,9 %** (Wilson 95 % : 89,0 à 95,5) | **1/240 = 0,4 %** (0,1 à 2,3) ; le seul cas est un prénom de la tranche 10 000 naissances et plus, après virgule (1/20) ; témoin prénom connu 0/60 | #1015 (P2-615) | 132, 133 |
| PN3a | Nom de famille **seul**, devant « a demandé… » | « Un colis est arrivé. Brisemotte a demandé un rendez-vous mardi. » → `Un colis est arrivé. [NOM_1] a demandé un rendez-vous mardi.` | 80/80 = 100 % | **0/80 = 0 %** (0,0 à 4,6) | #1016 (P2-613) | 132 |
| PN3b | Nom seul derrière un nom masqué : « …a dit que Nom a… » (`que_nom`), « Le Dr X, Nom a… » (`apres_virgule`) | « Le Dr Haddad, Moreau a refusé le transfert vers l'EHPAD Saint-Joseph. » → `Le Dr [NOM_1], [NOM_2] a refusé le transfert vers l'[ETABLISSEMENT_1].` | 80/80 = 100 % pour chacune | `que_nom` **0/80 = 0 %** (0,0 à 4,6) ; `apres_virgule` **1/80 = 1,2 %** (0,2 à 6,7), le cas restant est de la famille « commune » (1/20) ; témoin `apres_et` 1/80 | #1016 (P2-613) | 132 |
| PN4 | Nom seul derrière « a confirmé » (liste fermée de P2-220) | « Un colis est arrivé. Brisemotte a confirmé le rendez-vous mardi. » → `…[NOM_1] a confirmé…` | 0/80 | 0/80 | #997 | 129 |

Les nouvelles lignes PN1 et PN3 sont des **taux mesurés sur ces textes**, pas une garantie : « au plus 1 % » et « au plus 5 % »
étaient les critères des fiches, et ils sont tenus sur ces phrases fabriquées.

#### Ce qui reste en clair

| Réf. | Forme | Exemple synthétique (`Ecluse.redact`, rejoué sur `main` à `9c207ce`) | Taux en clair | Mesure |
|---|---|---|---|---|
| PN5 | Nom de famille seul **après** le verbe ou au milieu de la phrase : « …attendait Nom au guichet » (`milieu_ligne`) | « Le colis attendait Brisemotte au guichet lundi. » → **inchangé** | **80/80 = 100 %** (95,4 à 100), pour les quatre familles de noms | #997, rejoué par P2-614 |
| PN6 | Nom seul devant un autre verbe que « a » + participe : **depuis P2-619 (#1037), 42 des 48 phrases de la sonde de #1016 sont masquées** ; les **6 formes restées en clair** sont listées une à une dans « Après P2-619 » ci-dessous | « Un colis est arrivé. Garmondin demande un rendez-vous. » → **inchangé** | **6 phrases sur les 48** de la sonde de #1016 (48 avant P2-619) ; autres formes vues hors de ces 48 : voir ci-dessous | #1037 (P2-619), P2-645 ; sonde de #1016 ; la file de travail n'en fait pas une promesse |
| PN7 | Nom de commune qui suit un nom : « Pontarlier » dans « Marcelle Brisemotte habite à Pontarlier, 25000 Besançon. » → `[NOM_1] habite à Pontarlier, [ADRESSE_1].` | **inchangé** : la commune seule n'est pas masquée, le code postal l'est | défaut antérieur, non mesuré par taux | rejoué par P2-614 |

PN5 est la limite principale : **un nom de famille seul, placé après son verbe ou au milieu d'une phrase, part en clair
vers le LLM**, même quand le même nom serait masqué devant « a demandé ».

#### Après P2-619 : les 6 formes encore en clair (P2-645, décision 140)

Cette sous-section liste, une à une, les 6 phrases des 48 de la sonde de #1016 que `Ecluse.redact` laisse en clair après
P2-619 (#1037, fusionnée le 16 décembre 2026). **Chemin mesuré : `Ecluse.redact(texte)` sans option, ce que reçoit le LLM**,
rejoué sur `main` à `8e9edec` ; phrases fabriquées, noms inventés, aucun texte réel. Elles valent pour ces phrases, pas pour
le français ; aucun taux n'est donné, ce sont six cas.

| # | Phrase synthétique | Sortie de `Ecluse.redact` | Pourquoi elle reste en clair |
|---|---|---|---|
| 1 | « Un colis est arrivé. Garmondin demande un rendez-vous. » | **inchangée** | Verbe au présent : sans lexique de verbes (optionnel, désactivé par défaut), « mot capitalisé + mot en minuscules » est trop banal pour être lu. |
| 2 | « Un colis est arrivé. garmondin a demandé un rendez-vous. » | **inchangée** | Nom en minuscules : « il / qui / on a demandé » est partout, rien ne distingue un nom. |
| 3 | « La fille de garmondin a été prévenue. » | **inchangée** | Même motif que le 2 : minuscules après « de ». |
| 4 | « Un colis est arrivé. Garmondin a demandé un rendez-vous. » avec le « é » écrit en lettre + accent combinant (NFD) | **inchangée** | Les détecteurs lisent un texte sans accent combinant : « demande » devient la forme du présent, comme au 1. |
| 5 | « Garmondin a demandé à Pruvostel un rendez-vous. » | `[NOM_1] a demandé à Pruvostel un rendez-vous.` | `Garmondin` est masqué ; `Pruvostel`, après « à », ne l'est pas : aucune règle « à + nom ». |
| 6 | « La sœur de Garmondin, Pruvostel, a appelé. » | **inchangée** | Nom suivi d'un complément ou d'une apposition entre virgules : le sujet réel est « La sœur » ; aucune règle « sœur de + nom ». |

**Autres formes en clair, vues en rejouant la sonde de #1037 sur `main` (hors des 6 ci-dessus).** Phrase isolée, en tête de
texte, avec le nom inventé `Garmondin` : « Garmondin est hospitalisé. », « Garmondin est transmis. », « Garmondin dit non. »,
« Garmondin a PRÉVENU le dossier. » (participe en capitales), « Garmondin ne peut pas venir. », « « Garmondin » a refusé. »,
« Assistante Sociale Garmondin a appelé. » et un double saut de ligne entre le nom et le verbe : toutes **inchangées**.
La même forme précédée d'une phrase d'amorce n'a pas été rejouée ici pour chaque cas : certaines sont masquées dans ce
contexte (42 des 48), et la différence n'est pas chiffrée. Ces formes ne sont pas comptées dans les 6.

#### Rôle suivi d'un mot capitalisé : faux positifs de P2-619 (famille « rôle + mot capitalisé »)

P2-619 (`_precedeParRoleOuChez`) fait qu'un mot de rôle capitalisé devant le mot ne bloque plus la garde « mot capitalisé
devant ». Conséquence mesurée par la sonde de #1037 (**chemin : `Ecluse.redact`**, 12 phrases de cette famille, mots et noms
inventés) : « Médecin Traitant a été prévenu. » → `Médecin [NOM_1] a été prévenu.` ; « Cadre Supérieur a validé. » →
`Cadre [NOM_1] a validé.` ; « Assistante Sociale a été contactée. » → `Assistante [NOM_1] a été contactée.` (les trois
rejoués sur `main` à `8e9edec`).

- **9 sur 12 (75 %)** masqués à tort ; **6 sur 12 (50 %) hors patronymes INSEE** (Clinicienne, Coordonnateur, Sociale,
  Spécialisé, Supérieur, Traitant) ; les trois autres (Garde, Libérale, Orange) sont aussi des patronymes INSEE, donc
  acceptés au titre du principe 0.
- Le budget de P2-618 (moins de 10 % de faux positifs par famille) est **dépassé** pour cette seule famille une fois les
  patronymes INSEE retirés ; le mainteneur l'a accepté comme sur-masquage (décision 140). Ce n'est pas une fuite : le texte
  est plus masqué qu'avant, et la restauration reste exacte.
- Non mesuré : la fréquence de cette forme dans de vrais plannings ou notes de soins (règle 1 : aucun texte réel).

#### Faux positifs acceptés (décisions 132 et 134, principe 0 : on préfère masquer de trop)

| Réf. | Source | Ce qui est masqué à tort (exemple synthétique, rejoué) | Mesure | Chemin |
|---|---|---|---|---|
| FP1 | #1016 (P2-613), sigles en capitales sujets de « a » + participe | « Un colis est arrivé. CVS a validé le plan. » → `…[NOM_1] a validé le plan.` ; sigles vus : CVS ×10, COPIL ×8, CHSCT ×7 | **25 documents sur les 2 280 des quatre corpus de #997 = 1,1 %** (tous dans le corpus « flou réaliste » : 25/400 = 6,2 %), contre 2,2 à 2,6 % attendus par la fiche ; 0 sur les trois autres corpus ; précision du `nom` de ce corpus 100 % → 95,0 % | `Ecluse.redact` |
| FP2 | #1016 (P2-613), sonde de #1016 : noms communs, établissements en nom commun, sigles, étiquettes de formulaire, rôles en début de phrase devant « a » + participe | « Un colis est arrivé. Courrier a été envoyé. » → `…[NOM_1] a été envoyé.` ; de même « Bilan a montré… », « Pharmacie a envoyé… », « CNIL a validé… », « Adresse a été modifiée… » (le mot masqué est lu comme un nom) | **45 phrases nouvellement masquées à tort sur les 242 de la sonde** ; la fiche de la file de travail relève 75 % des mots d'usage et 73 % des étiquettes de la sonde ; aucune restauration fausse (la sonde a vérifié `restore`) | `Ecluse.redact` |
| FP3 | #1015 (P2-615), `prenomsInsee` par défaut : prénom du fichier INSEE écrit en **casse de titre** devant un mot capitalisé | « Constant Rappel des consignes au personnel. », « Prudence Maximale pour les escaliers. », « Patience Requise pour les transferts. » → `[NOM_1] …` | 12 régressions de la sonde corrigées (reprise 1) ; ces faux positifs-ci acceptés, non chiffrés par un taux | `Ecluse.redact` |
| FP4 | #1015 (P2-615), communes masquées comme `NOM` | « Paris Montparnasse », « Retour Nancy Laxou », « Gare de Valence Ville » | acceptés, non chiffrés | `Ecluse.redact` |
| FP5 | #1015 (P2-615), prose du dépôt | noms inventés écrits en exemple dans `LIMITES.md` et `DECISIONS.md` | 16 nouvelles détections sur 9 fichiers `.md`, toutes des noms inventés ; 0 faux positif relevé à la main | `run_prenoms_insee_prose.dart` |

Sur les corpus de `bench/etat.sh`, P2-615 n'ajoute **aucun** faux positif, et P2-613 n'en ajoute que ceux de FP1.
La garde de couverture donne 0 document moins masqué pour les deux : P2-613 en masque 84 de plus (25 faux positifs de FP1
et 59 gains annotés), P2-615 en masque 19 de plus (corpus flou adversarial). Le mainteneur a accepté FP1 à FP4 (décisions
132 et 134) ; leur réduction est inscrite dans la file (P2-618), ce qui n'est pas une promesse.

#### Désactiver, et ce qui n'est pas mesuré

- `PrenomsInsee.desactive` remet le comportement d'avant P2-615 (PN1 à 92,9 % en clair). Une liste `detectors` fournie par
  l'appelant n'est jamais complétée : `prenomsInsee` ne s'y ajoute pas à son insu.
- Coût de la table intégrée (mesure de #1015, trois processus, une machine) : première lecture de 4,5 à 22 ms,
  de 2 à 5 Mo de mémoire en plus, aucun accès disque.
- Quand le détecteur INSEE trouve une paire, `Ecluse.redact` relit le texte une seconde fois sans lui (reprise 1 de
  #1015) : le temps de ces seuls documents peut doubler, non mesuré.
- Non mesurés : un taux sur des textes réels (règle 1 : aucun texte réel) ; les prénoms INSEE sont écrits en casse de titre
  sans accent, ce qui n'est pas la graphie d'un vrai document ; les noms de PN1 viennent d'une liste fixe de 25 noms ; la
  table ne contient que les prénoms d'au moins 20 naissances (24 762 prénoms) : un prénom plus rare n'est pas couvert par
  cette règle, et son taux en clair n'a pas été mesuré.
- Le journal d'audit décrit « [19 detecteurs] » au lieu de les nommer (limite de 200 caractères de `ecluse_audit`).

**Commandes** (graine 42, rejouées par P2-614) : `bash bench/mesure_prenom_inconnu_devant_nom.sh 42` ;
`bash bench/mesure_nom_seul_sans_civilite.sh 42` ; `bash bench/mesure_nom_colle_apres_nom.sh 42`.

Aucune promesse nouvelle. En l'état, **un nom de famille seul placé après son verbe (PN5) et les 6 formes de PN6 restantes (et les autres formes
listées sous « Après P2-619 ») partent en clair vers le LLM**, et les faux positifs FP1 à FP5 sont du sur-masquage accepté, non une garantie de détection.

### Deux noms coordonnés par « / » derrière « dossier de » : deux noms seuls restent en clair, la fuite n'est réduite que derrière un prénom (P2-734, décisions 179 et 199)

**Fuite ouverte (réduite, pas fermée).** Le contexte K3 (P2-740, fusionné) ajoute le second terme (un mot, ou prénom connu + un mot) à un nom
que `Ecluse.redact` a **déjà retenu juste avant la barre « / »**, derrière « dossier de », « à la demande de » et « entretien avec ». La fuite
décrite à l'origine, **deux noms de famille seuls** (« vasseur / perrot »), **n'est pas touchée** : le premier terme, un seul mot, n'est pas retenu, K3
ne joue pas, et `Ecluse.redact` laisse les **deux** noms en clair vers le LLM, en minuscules, en capitales et sans espaces autour de la barre.
Avec la majuscule initiale (« Dossier de Vasseur / Perrot »), le premier nom est masqué et le second reste en clair, comme avant. Derrière **prénom
+ nom**, le second terme est maintenant masqué en minuscules et en capitales.

| Forme (synthétique) | Sortie de `Ecluse.redact(texte)` avant K3 | Sortie sur `main` |
|---|---|---|
| « dossier de brisemotte / delmotte. bilan fait. » | `dossier de brisemotte / delmotte. bilan fait.` | idem (**fuite**) |
| « dossier de festaine/quentavel. bilan fait. » (sans espaces) | `dossier de festaine/quentavel. bilan fait.` | idem (**fuite**) |
| « DOSSIER DE VASSEUR / PERROT. BILAN FAIT. » | `DOSSIER DE VASSEUR / PERROT. BILAN FAIT.` | idem (**fuite**) |
| « Dossier de Vasseur / Perrot. bilan fait. » | `Dossier de [NOM_1] / Perrot. bilan fait.` | idem (**fuite du second nom**) |
| « dossier de marie vasseur / perrot. bilan fait. » (prénom devant le premier terme) | `dossier de [NOM_1] / perrot. bilan fait.` | `dossier de [NOM_1]. bilan fait.` |
| « dossier de jean vasseur / claire perrot. bilan fait. » (avec prénoms, **témoin**) | `dossier de [NOM_1] / [NOM_2]. bilan fait.` | idem |

**Mesure rejouée par P2-779** (décision 199). Chemin mesuré : `Ecluse.redact(texte)` sans option, **ce que reçoit le LLM**.
Phrases fabriquées, **16 noms inventés** (aucun n'est un prénom ni un mot courant) et les 12 prénoms de `generate_corpus_noms_temoins.py`,
tirage de graine 42, **60 cas par forme et par écriture**, modèle « dossier de X. bilan fait. ». Trois écritures : minuscules ;
**majuscule initiale** (« Dossier de Hélène Fervaieux Beltuier. bilan fait. », liens en minuscules) ; capitales. Un cas est « en clair »
si au moins un mot du nom garde un caractère hors de tout masque. **Avant** = `b34a23f` (socle P2-737, aucun contexte actif : le comportement
de P2-705 et de la mesure d'origine) ; **après** = `main` à `f56440f` (K1, K2 et K3 fusionnés). Même script, mêmes 60 cas pour les deux
colonnes. Le script n'est pas versionné (fiche P2-779) ; les tirages ne sont pas ceux de P2-705 : l'écart de un ou deux cas est du
tirage. 16 noms et un modèle de phrase : l'ordre de grandeur vaut, pas la décimale.

| Forme | Écriture | Cas avec un nom en clair, avant → après | Mots en clair, avant → après |
|---|---|---|---|
| nom / nom | minuscules | 60 / 60 → **60 / 60** | 120 / 120 → 120 / 120 |
| nom / nom | capitales | 60 / 60 → **60 / 60** | 120 / 120 → 120 / 120 |
| nom / nom | majuscule initiale | 60 / 60 → **60 / 60** | 60 / 120 → 60 / 120 (le second) |
| nom/nom (sans espaces) | minuscules, capitales | 60 / 60 → **60 / 60** | 120 / 120 → 120 / 120 |
| nom/nom (sans espaces) | majuscule initiale | 60 / 60 → **60 / 60** | 60 / 120 → 60 / 120 |
| prénom nom / nom | minuscules | 60 / 60 → **0 / 60** | 60 / 180 → 0 / 180 |
| prénom nom / nom | capitales | 60 / 60 → **0 / 60** | 60 / 180 → 0 / 180 |
| prénom nom / nom | majuscule initiale | 60 / 60 → **60 / 60** | 60 / 180 → 60 / 180 |
| prénom nom / prénom nom (**témoin**) | les trois | 0 / 60 → 0 / 60 | 0 / 240 → 0 / 240 |

Derrière « à la demande de » et « entretien avec », les chiffres sont les mêmes pour « nom / nom » (60 / 60 → 60 / 60 dans les trois
écritures) et pour « prénom nom / nom » (60 / 60 → 0 / 60 en minuscules et en capitales, 60 / 60 → 60 / 60 en majuscule initiale). Mesure d'origine :
P2-705 (#1143), minuscules, 60 / 60 et 120 / 120 mots ; rejouée par P2-734 sur `main` à `7e49662`, même résultat. **Écarts avec P2-734** : la
majuscule initiale donne ici 60 / 60 cas (P2-734 : 56 / 60, les 4 cas masqués étant des tirages où les deux noms sont le même mot) ; les capitales
60 / 60 comme avant. Autre tirage, 16 noms inventés : l'ordre de grandeur est **« toujours, pour deux noms seuls »**.

**Ce qui reste ouvert.**
- **Deux noms seuls, sans prénom** : la fuite d'origine, entière (ci-dessus). Sur les jeux de la PR #1227 (graine 42, 108 documents par forme), 40 à 50 %
  des documents à barre ont un premier terme d'un seul mot que `Ecluse.redact` ne retient pas : K3 ne les touche pas. Une règle qui n'exigerait pas un
  premier terme retenu sortirait du tableau fermé de la spec P2-735 § 4 : **décision du mainteneur**, non prise.
- La **casse ordinaire** : 60 / 60, aucun changement, même derrière un prénom.
- Un second terme collé à un bloc de chiffres (« louis festaine/quentavel 12 avenue… ») : la règle refuse (borne N6), le second terme reste en clair.
- « mot + prénom » après la barre (« / pasteur nina ») : le mot est masqué, le prénom qui le suit reste en clair, comme sur l'ancien comportement.
- Le verbe conjugué absent du lexique embarqué est lu comme un nom (l'ensemble `formesVerbales` de l'application n'est pas transmis à la règle).
- D'autres séparateurs (« - », « ; »), trois noms ou plus et les textes réels (règle 1 : aucun texte réel) ne sont pas mesurés.

**Historique.** La première correction (P2-716, PR #1155) a été fermée sur deux verdicts « bloquants » de la sonde (décision 179) ; elle a été remplacée
par la spec P2-735, le socle P2-737 et le contexte K3 (P2-740, PR #1227, fusionné après recalage).

**Faux positifs acceptés** (décisions 180, 199). Mesure de la PR #1227 (documents à barre des jeux 5 et 8, 36 par famille, mot touché par un masquage,
avant → après K3, `Ecluse.redact`, **non rejouée ici**) : communes 2 → 15, mots courants 2 → 8, verbes 2 → 7, états 3 → 6, types d'établissement seuls 1 → 3,
mots d'usage 0 → 1 ; sigles, étiquettes, fonctions, calendrier inchangés ; second terme qui est un patronyme réel (homonymes, 108 documents) 10 → 64.

**Ce que cela veut dire pour l'utilisateur.** Deux noms séparés par « / » derrière « dossier de » (« nom du résident / nom de sa mère ») ne
sont **pas masqués de façon fiable** : seul le cas « prénom nom / nom », en minuscules ou en capitales, l'est désormais. Relire l'aperçu
(`Ecluse.redact` ne remplace pas la relecture) avant tout envoi.

### Nom de trois mots derrière « dossier de » : corrigé en minuscules, en capitales et à majuscule initiale (P2-727, P2-800, décisions 175, 199 et 209)

**Fuite ouverte (réduite, pas fermée).** Derrière « dossier de », `Ecluse.redact` masquait un nom de **deux** mots et laissait le
troisième en clair. Le contexte K1 (P2-738, fusionné, `agent/specs/P2-735.md`) ajoute ce troisième mot, ou « de / du / des » + un mot,
à un nom **déjà retenu** de deux mots, derrière « dossier de », « à la demande de » et « entretien avec ». Il ne joue que sur un texte
tout en **minuscules** ou tout en **capitales** ; **depuis P2-800** il joue aussi sur un nom à **majuscule initiale à chaque mot**
(« Dossier de Hélène Fervaieux Beltuier »). Reste en clair, comme avant : le troisième mot suivi d'un bloc de chiffres (téléphone, IBAN en
blocs : N6 de la spec), un nom de quatre mots ou plus, et la **reprise seule** du troisième mot plus loin dans le texte (le mot ajouté
n'est pas un patronyme établi, N7). La fréquence de ces écritures dans de vrais textes n'est pas mesurée (règle 1).

| Forme (synthétique) | Sortie de `Ecluse.redact(texte)` avant K1 | Sortie sur `main` |
|---|---|---|
| « dossier de louis gaudrel brisemotte. bilan fait. » | `dossier de [NOM_1] brisemotte. bilan fait.` | `dossier de [NOM_1]. bilan fait.` |
| « dossier de anne brisemotte de molinard. bilan fait. » | `dossier de [NOM_1] de molinard. bilan fait.` | `dossier de [NOM_1]. bilan fait.` |
| « Le dossier de Jean Garmondin Pruvostel a été transmis à la mairie. » (**majuscules ordinaires**) | `Le dossier de [NOM_1] Pruvostel a été transmis à la mairie.` | `Le dossier de [NOM_1] a été transmis à la mairie.` (**corrigé par P2-800**) |
| « dossier de hugo festaine. bilan fait. » (deux mots, **témoin**) | `dossier de [NOM_1]. bilan fait.` | `dossier de [NOM_1]. bilan fait.` |

**Mesure rejouée par P2-779** (décision 199). Chemin mesuré : `Ecluse.redact(texte)` sans option, **ce que reçoit le LLM**.
Phrases fabriquées, **16 noms inventés** (aucun n'est un prénom ni un mot courant) et les 12 prénoms de `generate_corpus_noms_temoins.py`,
tirage de graine 42, **60 cas par forme et par écriture**, modèle « dossier de X. bilan fait. ». Trois écritures : minuscules ;
**majuscule initiale** (« Dossier de Hélène Fervaieux Beltuier. bilan fait. », liens en minuscules) ; capitales. Un cas est « en clair »
si au moins un mot du nom garde un caractère hors de tout masque. **Avant** = `b34a23f` (socle P2-737, aucun contexte actif : le comportement
de P2-705 et de la mesure d'origine) ; **après** = `main` à `f56440f` (K1, K2 et K3 fusionnés). Même script, mêmes 60 cas pour les deux
colonnes. Le script n'est pas versionné (fiche P2-779) ; les tirages ne sont pas ceux de P2-705 : l'écart de un ou deux cas est du
tirage. 16 noms et un modèle de phrase : l'ordre de grandeur vaut, pas la décimale.

| Forme | Écriture | Cas avec au moins un mot en clair, avant → après | Mots du nom en clair, avant → après |
|---|---|---|---|
| prénom + nom + nom | minuscules | 60 / 60 → **0 / 60** | 60 / 180 → 0 / 180 |
| prénom + nom + nom | capitales | 60 / 60 → **0 / 60** | 60 / 180 → 0 / 180 |
| prénom + nom + nom | **majuscule initiale** | 60 / 60 → **60 / 60** (P2-779) ; **0 / 120** sur `main` après P2-800 (autre jeu, voir plus bas) | 60 / 180 → 60 / 180 |
| prénom + nom + « de » + nom | minuscules | 60 / 60 → **0 / 60** | 60 / 180 → 0 / 180 |
| prénom + nom + « de » + nom | capitales | 60 / 60 → **0 / 60** | 60 / 180 → 0 / 180 |
| prénom + nom + « de » + nom | **majuscule initiale** | 60 / 60 → **60 / 60** (P2-779) ; **0 / 120** sur `main` après P2-800 (autre jeu, voir plus bas) | 60 / 180 → 60 / 180 |
| deux mots (**témoin**) | les trois | 0 / 60 → 0 / 60 | 0 / 120 → 0 / 120 |

Même résultat, chiffre pour chiffre, derrière « à la demande de » et « entretien avec » pour prénom + nom + nom (minuscules et capitales
60 / 60 → 0 / 60 ; majuscule initiale 60 / 60 → 60 / 60) : ces deux contextes, « non mesurés » jusqu'ici, le sont maintenant sur cette forme.
Mesure d'origine : P2-705 (#1143), minuscules, 59 / 60 et 58 / 60 ; rejouée par P2-727 sur `main` à `ef84784`, 60 / 60 ; l'ancien texte
écrivait que la majuscule initiale « ne change pas le résultat » : c'est exact, et K1 ne la change pas non plus.

**P2-800 (décision 209).** Chemin mesuré : `Ecluse.redact(texte)`, ce que reçoit le LLM. Jeu `bench/generate_corpus_dossier_trois_mots.py`
(graine 42, 120 textes par famille, 40 par contexte « dossier de », « à la demande de », « entretien avec »). Documents avec au moins un mot
du nom en clair, avant → après : prénom + nom + nom **118 / 120 → 0 / 120** ; prénom + nom + « de » + nom **119 / 120 → 0 / 120**.
Faux positifs de la règle : un mot à majuscule initiale collé après le nom (jour, mois, mot d'usage, commune) est avalé quand aucun mot de
la liste de N4 ne l'écarte : témoin de 120 documents, **3 → 27 documents** où le mot voisin n'est plus lisible ; les 24 en plus sont des
noms de **commune** écrits sans virgule après le nom (« Dossier de Marie Vasseur Besançon »), aucune liste de communes n'étant utilisée
pour ne jamais exempter un patronyme homonyme (principe 0). Le troisième mot d'un nom à majuscules ne passe plus le test de terminaison
de qualificatif (« Dupré », « Tardivaux » sont masqués).

**Faux positifs acceptés** (décisions 180, 193). K1 masque aussi des mots qui ne sont pas des noms de famille. Taux déclarés par la PR #1215
(`Ecluse.redact`, jeux de P2-736, graine 42, 108 documents par famille, **non rejoués ici**) : documents où un mot de plus est masqué qu'avant K1
: mots d'usage 13, états 16, verbes 7 (sans l'option `formesVerbales`), types d'établissement seuls 16, communes 36, mots courants 15 ;
sigles, étiquettes de formulaire, fonctions, calendrier : 0 ; un troisième mot qui est un patronyme réel : 71 / 108. Le choix est celui du
principe 0 (ne pas laisser un nom en clair) ; la garde de couverture de la PR donne 0 document moins masqué.

**Historique.** La première correction (P2-714, PR #1153) a été fermée sur deux verdicts « bloquants » de la sonde (décision 174) ; elle a été
remplacée par la spec de bornage P2-735, le socle P2-737 et le contexte K1 (P2-738, PR #1215).

**Ce qui reste ouvert.**
- La **casse ordinaire** (majuscule à chaque mot), ci-dessus : 60 / 60, aucun changement. Aucune tâche n'est inscrite pour la fermer.
- Un nom dont **`Ecluse.redact` ne retient aucun mot** (prénom inconnu, ordre « nom prénom particule nom ») : K1 ne joue pas. Mesure de la PR #1215,
  prénom inconnu : nom entier masqué 95 / 108 ; fuite résiduelle de l'ensemble du premier jeu 21 / 540 (3,9 %), **au-dessus du seuil de 1 %** de la spec.
- Un mot suivi d'un bloc de chiffres (« dossier de léa talmilot coret 25000 besançon ») : la règle refuse (borne N6), le dernier mot reste en clair.
- Les noms de quatre mots ou plus, et les textes réels (règle 1 : aucun texte réel), ne sont pas mesurés.

**Ce que cela veut dire pour l'utilisateur.** Derrière « dossier de », un nom long écrit **avec des majuscules ordinaires** n'est pas masqué en
entier : relire l'aperçu (`Ecluse.redact` ne remplace pas la relecture) et ne pas se fier au masquage du dernier mot.

**Voisines relevées en passant, hors fiche** (observation de P2-705) : un nom de **un seul** mot en minuscules derrière « dossier de » reste en
clair (« dossier de rousseau. ») ; non rejoué par P2-779. **Traité par P2-799** : un mot plein seul derrière « dossier de », « à la demande de »
ou « entretien avec » (y compris « l'entretien avec ») est masqué en minuscules et en capitales ; corpus témoin `bench/generate_corpus_dossier_nom_seul.py`
(graine 42, chemin `Ecluse.redact`) : 120 / 120 en clair → 0 / 120, et 0 / 240 faux positifs sur vingt compléments courants (« bilan », « mesure »,
« travail », « presse »…, liste fermée `_complementsSeuls`) et sur « la voisine ». **Ce qui reste ouvert** : en **casse ordinaire** (une capitale
ailleurs dans le texte), un nom seul écrit en minuscules (« dossier de ferrandou, Esat du Val… ») reste en clair, comme les noms à deux mots avant lui ;
un complément de dossier absent de la liste fermée (« dossier de transport ») est masqué à tort (principe 0).

### Masquages à tort acceptés par la décision 255 (P2-933)

Le mainteneur et le pilote préfèrent masquer un mot de trop que laisser un nom ou une adresse en clair (principe 0).
Ces coûts sont connus. La restauration remet le texte d'origine, mais **le LLM reçoit une phrase amputée**. Chaque
exemple a été exécuté le 23 décembre 2026 avec `Ecluse.redact` sans option, ce que reçoit le LLM. Les taux viennent
des sondes des PR citées, sur des phrases construites : ce ne sont pas des fréquences réelles.

| Ce qui est masqué à tort | Exemple → ce que reçoit le LLM | Taux relevé par la sonde |
|---|---|---|
| « Nom : X » seul sur sa ligne, où X est un produit ou un logiciel (P2-899, #1440) | « Nom : Excel » → `Nom : [NOM_1]` (mais « Nom : Aspirine » reste intact) | produits 35 / 42, logiciels et fichiers 35 / 43 |
| mot à majuscule derrière « CCAS de » ou « Ehpad de » (P2-918, P2-923, #1441, #1443) | « Le CCAS de Droit commun répond. » → `Le [ETABLISSEMENT_1] commun répond.` | mots d'usage capitalisés 120 / 192 (#1441) ; « Ehpad de Grande capacité » 12 / 40 (#1443) |
| « mot@mot » suivi de `fr, com, org, net, eu` (P2-894, #1446) | « lot 3@15 net à payer » → `lot [EMAIL_1] à payer` | quantité ou prix 10 / 10, « version app@2 net » 10 / 10 |
| date d'avant 2020 collée après un NIR dont la clé va de 01 à 09 (P2-913, #1437 ; réduit par P2-941) | « NIR 1 85 06 25 056 016 09 06/06/2018 » → `NIR [NIR_1] [TELEPHONE_1]` ; la même phrase avec « 06/06/2024 » laisse la date lisible | 12 / 12 après une clé 01 à 09 avant P2-941 ; non rejoué depuis |
| quantité collée après un IBAN dont les derniers chiffres commencent un numéro de téléphone (P2-913, #1437) | « Virement FR23 3000 4028 3700 1234 0612 345 150 unités. » → `Virement [IBAN_1] [TELEPHONE_1] unités.` | non chiffré par famille |

Avec une virgule entre l'identifiant et la date (« … 016 09, 06/06/2018 »), la date n'est pas avalée. Depuis P2-941,
une date à partir de 2020 collée à la clé reste lisible ; une date d'avant 2020 est encore masquée, parce qu'elle peut
être une naissance (accepté, décision 257). Les mots en minuscules derrière « Ehpad de » (« un Ehpad de grande
capacité ») ne sont pas masqués.

#### Compléments des décisions 256 et 257 : masquages à tort acceptés (P2-947)

Chaque exemple a été exécuté le 23 décembre 2026 sur `main` (`3fa5cf78`) avec `Ecluse.redact` sans option, et la
sortie est recopiée telle quelle. La restauration a rendu le texte d'origine dans tous les cas. `⏎` = fin de ligne.
Les taux viennent des descriptions des PR citées, sur des phrases construites : ce ne sont pas des fréquences réelles.

| Ce qui est masqué à tort | Exemple → ce que reçoit le LLM | Taux relevé dans la PR |
|---|---|---|
| nom commun derrière un article, après un type d'établissement (P2-936, #1453) | « Retour à l’Ehpad La Pharmacie lundi. » → `Retour à l’[ETABLISSEMENT_1] lundi.` (même sortie pour « Ehpad La Source », un vrai nom : la forme ne les distingue pas) | familles réservées : 47 / 60 et 60 / 60 |
| même chose derrière « pharmacie » ou « SARL » (P2-926, #1454) | « Passer à la pharmacie Les Vacances. » → `Passer à la [ETABLISSEMENT_1].` ; « La SARL Les Congés a livré. » → `La [ETABLISSEMENT_1] a livré.` | famille réservée : 26 / 60 (6 / 60 avant la PR) |
| « cher » ou « merci » devant un mot qui est aussi un prénom (P2-934, #1457) | « merci victoire. » → `merci [NOM_1].` ; « merci rose. » → `merci [NOM_1].` (« merci beaucoup, » et « cher collègue, » restent lisibles) | non chiffré |
| mot à point, chiffre ou trait d'union en fin de ligne, avant une adresse électronique (P2-904, #1424) | « p.ex⏎zkervadec@exemple.fr » → `[EMAIL_1]` ; « COVID-19⏎zkervadec@exemple.fr » → `[EMAIL_1]` ; « voir ci-⏎zkervadec@exemple.fr » → `voir [EMAIL_1]` | mots ponctués 17 %, sigles 15 %, étiquette et donnée 25 % (48 par famille) |
| type d'établissement en minuscules près d'une date mal lue (P2-885, #1398) | « né le 12/O3/1950. Retour à l’ehpad prévu. » → `né le [DATE_NAISSANCE_1]. Retour à l’[ETABLISSEMENT_1].` ; la date bien lue, ou absente, donne le même masque | établissements 5 / 8 |
| « nouveau » devant « cours » ou « clos », après un nombre (P2-925, #1466) | « RDV au 3 nouveau cours. » → `RDV au [ADRESSE_1].` ; « Il a cité 5 nouveau clos. » → `Il a cité [ADRESSE_1].` | non chiffré |

**Ce qui reste en clair** (même protocole) :

| Forme | Exemple → ce que reçoit le LLM | Taux relevé dans la PR |
|---|---|---|
| « service » ou « unité » suivi d'un article et d'un nom qui n'est pas un nom de nature (P2-926) | « Courrier transmis au service des Vasperlac. » → inchangé ; « Accueil à l’unité de la Brilmon. » → inchangé (« Accueil à l’unité Les Tilleuls. » est masqué) | « service » 58 / 58, « unité » 57 / 57 |
| lieu-dit, hameau (P2-911, repris par P2-943) | « Elle habite lieu-dit Les Vasperlacs. » → inchangé ; « Le courrier part au hameau de Vasperlac. » → inchangé ; « Elle habite au lieu-dit La Croix Brilmon, 25000 Besançon. » → `Elle habite au lieu-dit La Croix Brilmon, [ADRESSE_1].` | 200 / 200 |
| « bât. C » d'une résidence (P2-943) | « Il habite bât. C, résidence Les Tilleuls. » → `Il habite bât. C, [ETABLISSEMENT_1].` | 200 / 200 |
| voie à adjectif en minuscules suivie d'un mot (P2-925) | « RDV au 18 grande place depuis mai. » → inchangé (« RDV au 18 grande place. » est masqué) | non chiffré |

#### Compléments des décisions 260 à 264 (P2-979)

Chaque exemple a été exécuté le 23 décembre 2026 sur `main` (`61afc77d`, puis `0ab91650` avec la même sortie) avec
`Ecluse.redact` sans option, et la sortie est recopiée telle quelle. La restauration a rendu le texte d'origine dans
tous les cas. `⏎` = fin de ligne. Les taux viennent des descriptions des PR citées, sur des phrases construites : ce ne
sont pas des fréquences réelles.

| Ce qui est masqué à tort | Exemple → ce que reçoit le LLM | Taux relevé dans la PR |
|---|---|---|
| mot inconnu entre guillemets, derrière « unité », « Association », « pharmacie », « C.H. »… (P2-950, #1501) | « Atelier à l’unité « Snoezelen » lundi. » → `Atelier à l’[ETABLISSEMENT_1] lundi.` ; « La pharmacie « Pilote » ferme à midi. » → `La [ETABLISSEMENT_1] ferme à midi.` | 120 / 180 (30 mots capitalisés, 6 phrases) |
| mot qui suit un nom fini par un trait d'union en bout de ligne (P2-903, #1491) | « Mme Durand-⏎Observations : rien à signaler. » → `[NOM_1]⏎[NOM_2] : rien à signaler.` | non chiffré |
| « mot arobase domaine point fr » dans une consigne (P2-954, #1482) | « Retirez arobase zanmail point fr » → `[EMAIL_1]` | 18 / 40 |
| date suivie d'une heure ou de deux nombres (P2-968, #1499) | « Appel le 05/06/24 14 15 au foyer. » → `Appel le [TELEPHONE_1] au foyer.` ; « Appel le 05/06/2024 09 30 au foyer. » → `Appel le [TELEPHONE_1] 30 au foyer.` (« 14 h » et « 14h15 » restent lisibles) | année à 2 chiffres 26 / 40, sans année 6 / 10 |

**Ce qui reste en clair** (même protocole) :

| Forme | Exemple → ce que reçoit le LLM | Taux relevé dans la PR |
|---|---|---|
| patronyme homonyme d'un mot du soin, passé à la ligne (P2-1261) | « Suivi par Camille⏎Marche. » → `Suivi par [NOM_1]⏎Marche.` | non chiffré |
| établissement entre guillemets simples ou `<< >>` (P2-950) | « L’Ehpad ‘Les Vasperlacs’ accueille. » → inchangé ; « L’Ehpad << Vasperlac >> accueille. » → inchangé | non chiffré |
| établissement entre guillemets coupé sur deux lignes, ou derrière un type hors de la liste de P2-950 | « L’Ehpad « Les⏎Vasperlacs » accueille. » → inchangé ; « Le service « Vasperlac » accueille. » → inchangé | non chiffré |
| « Prénom de NOM » avec un prénom hors des listes écrites (P2-959, en revue au moment d'écrire) | « Tymea de MALVAUX est passée. » → inchangé ; « Yaroslav de QUORVEL est passé. » → inchangé | 200 / 200 (#1507) |
| le même en casse de titre | « Tymea de Malvaux est passée. » → inchangé | 200 / 200 (#1507) |

**Décision 264** (mêmes conditions, sur `main` `0ab91650`) :

| Forme | Exemple → ce que reçoit le LLM | Taux relevé dans la PR |
|---|---|---|
| en clair : e-mail dicté sans aucun point et sans annonce (P2-970, #1504) | « zélvina zanmin arobase example fr » → inchangé ; « Écrivez à zélvina zanmin arobase example fr » → `Écrivez à [EMAIL_1]` | 160 / 160 en clair sans annonce, 0 / 160 avec |
| en clair : voie en minuscules sans code postal et sans mot qui l'annonce devant le numéro (P2-953, #1505) | « le 12 rue des écoles est en travaux » → inchangé ; « Il habite au 12 rue des écoles. » → `Il habite au [ADRESSE_1].` | 6 / 20 tournures |
| en clair : « rue de l'hôpital », « rue de la clinique », « rue du foyer » en minuscules (P2-953) | « Il habite au 12 rue de l'hôpital. » → inchangé | non chiffré |
| masqué à tort : libellé suivi d'une ponctuation, puis numéro et voie (P2-953) | « Séquence 2 : 4 chemin de la mémoire » → `Séquence 2 : [ADRESSE_1]` ; « - 3 rue de la réflexion (atelier) » → `- [ADRESSE_1] (atelier)` | 2 / 40 témoins |

### Sur-masquage connu derrière un nom : mots ordinaires à majuscule initiale et étiquettes de formulaire (P2-799, P2-800, P2-821, décision 219)

**Ce que c'est.** Pour ne pas laisser un nom de famille en clair (principe 0 : un nom oublié est une fuite, un mot de trop masqué est un
inconfort), les règles de P2-799 (un mot seul derrière « dossier de », « à la demande de », « entretien avec ») et de P2-800 (troisième mot d'un
nom à majuscules ordinaires, contexte K1) masquent **tout mot plein** qui suit, sauf s'il figure dans une liste fermée de compléments
courants. Résultat : des mots qui ne sont pas des noms partent avec le nom, remplacés par le même jeton, et **leur libellé disparaît de ce
que reçoit le LLM**. Ce n'est pas une fuite : la restauration remet le texte d'origine, sans écart d'offset (0 défaut de restauration dans les
deux verdicts de la sonde). Le coût est de lisibilité pour le LLM et pour l'aperçu.

Exemples **inventés, rejoués sur `main` pour cette section** (chemin `Ecluse.redact(texte)` sans option, ce que reçoit le LLM) :

| Texte | Ce que reçoit le LLM | Ce qui se perd |
|---|---|---|
| « Dossier de Marie Vasseur Allergies : aucune. » | `Dossier de [NOM_1] : aucune.` | le mot « Allergies » |
| « Dossier de Marie Vasseur Nationalité française. » | `Dossier de [NOM_1] française.` | « Nationalité » |
| « Dossier de Marie Vasseur Taille : 170 cm. » | `Dossier de [NOM_1] : 170 cm.` | « Taille » (idem « Âge », « Poids » avec deux-points) |
| « Dossier de Marie Vasseur Schizophrénie, à classer. » | `Dossier de [NOM_1], à classer.` | un mot de soin, de fonction, d'état ou d'usage |
| « dossier de transport. » | `dossier de [NOM_1].` | un mot d'usage absent de la liste fermée devient « nom » |
| « Dossier de Marie Vasseur Besançon, à classer. » | `Dossier de [NOM_1], à classer.` | la commune est masquée sous le type **nom**, pas **adresse** |

La donnée qui suit l'étiquette reste en général lisible (« : aucune », « : 170 cm ») ; ce qui manque est ce qu'elle désigne. Les libellés
Adresse, Tél, Téléphone, Portable, Née, Nir, Iban, Siret, Mail, Courriel, Email, Sécu, Domicile, Chambre, Contact, Numéro et Profession **ne sont pas**
avalés (relevé de la sonde sur #1296).

**Chiffres.** Ils viennent des verdicts de la sonde indépendante, **repris tels quels, non rejoués ici** : textes synthétiques, chemin
**`Ecluse.redact`** sans option, chaque mot essayé derrière plusieurs contextes. Taux = phrases où le mot voisin est avalé, sur phrases essayées.

*PR #1296 (P2-800), à la tête de la PR, mots à **majuscule initiale** collés après un nom à deux mots :*

| Famille de mots voisins | Avalés |
|---|---|
| soin (maladies, traitements) | 96 / 96 (100 %) |
| états et qualificatifs (décédé, hospitalisée, célibataire, clos…) | 120 / 144 (83 %) |
| mots d'usage (traitement, ordonnance, facture, contrat…) | 90 / 120 (75 %) |
| fonctions et proches (psychiatre, avocat, tante…) | 72 / 120 (60 %) |
| organismes et documents sans personne (le 3ᵉ mot) | 30 / 54 (56 %) |
| types d'établissement seuls (crèche, école, pharmacie…) | 60 / 120 (50 %) |
| **étiquettes de formulaire + donnée** | **96 / 240 (40 %)** |
| ponctuation et particule (« du Samu », « de Orange ») | 5 / 20 (25 %) |
| sigles | 36 / 156 (23 %) |
| jours et mois | 0 / 114 |
| communes | 0 / 84 avalées comme mot d'usage, mais **84 / 84 masquées sous le type nom** |

Les mêmes mots écrits **en minuscules** étaient déjà avalés avant P2-800 (soin 96 / 96, mots d'usage 72 / 120, états 72 / 144, fonctions 66 / 120,
types d'établissement 60 / 120, sigles 36 / 156) : P2-800 étend à la majuscule initiale un sur-masquage existant, et l'augmente pour les états
(72 → 120), les mots d'usage (72 → 90) et les fonctions (66 → 72).

*PR #1275 (P2-799), à la tête de la PR (mot **seul**, minuscules et capitales ; la liste fermée de vingt compléments, elle, ne pose aucun faux
positif : 0 / 30 et 0 / 20) :*

| Famille de mots voisins hors liste fermée | Avalés (derrière « dossier de ») | Derrière « l'entretien avec » |
|---|---|---|
| mots d'usage (transport, remboursement, logement…) | 50 / 50 (100 %) | 20 / 20 (100 %) |
| structures génériques (foyer, clinique, école…) | 19 / 22 (86 %) | 18 / 20 (90 %) |
| interlocuteurs génériques (parents, conjoint, direction…) | 18 / 24 (75 %) | 16 / 20 (80 %) |
| sigles (samu, irm, ecg…) | 23 / 30 (76 %) | 13 / 20 (65 %) |
| jours et mois | 2 / 24 (8 %) | 0 / 20 |

Seuls les chiffres de la tête de #1275 sont donnés : la version fusionnée peut différer ; seules quelques phrases ont été rejouées sur `main` (P2-821)
(« dossier de transport », « dossier de foyer », « dossier de samu » : masqués). Étiquette collée à « dossier de » en minuscules (ddn, fax, gsm, mobile,
domicile, sécu) : 12 / 28 (42 %) ; la date qui suit « ddn » reste masquée sous son propre type. Après une virgule ou un saut de ligne, 0 / 56.

**Pourquoi c'est accepté.** Distinguer « Allergies » d'un patronyme sans liste de mots ou sans modèle n'est pas possible à coup sûr : toute liste
d'exceptions exempterait un jour un vrai nom homonyme et le laisserait en clair, ce que le principe 0 interdit. Le coût d'un mot de trop est
un libellé perdu ; le coût d'un nom oublié est une personne identifiable. La garde de couverture de #1275 donne 0 document moins masqué
(verdict de la sonde) ; celle de #1296 est dans la description de la PR, non reprise ici. **Aucune correction n'est inscrite** : la liste fermée de
P2-799 ne couvre que vingt compléments, et élargir une liste d'exceptions reste le choix du mainteneur, sous la sonde.

**Ce que cela veut dire pour l'utilisateur.** Un texte de type formulaire, dont les libellés sont collés derrière « dossier de Prénom Nom »
sans ponctuation, peut arriver au LLM avec des champs sans nom (« : aucune »). Il peut mal les interpréter : mettre une virgule ou un saut de ligne avant chaque
libellé (0 / 56 avalé dans la mesure de #1275) ou relire l'aperçu. La **fréquence dans de vrais textes n'est pas mesurée** (règle 1 : aucun texte réel).

### Nom d'épouse derrière « ep. » ou « épouse » : masqué en minuscules et en capitales, ouvert quand le nom est aussi un prénom ou un mot de dossier (P2-731, décisions 178 et 199)

**Fuite ouverte (réduite, pas fermée).** Quand un nom était suivi de « ep. » ou « épouse » puis d'un second nom, `Ecluse.redact` masquait le
premier nom et laissait le nom d'épouse en clair. Le contexte K2 (P2-739, fusionné) ajoute le conjoint (un mot, ou prénom connu + un mot) derrière
un nom **déjà retenu** et un des liens « ep. », « ep », « épouse », « epouse », derrière « dossier de », « à la demande de » et « entretien
avec ». Sur des noms inventés qui ne sont ni des prénoms ni des mots de dossier, la fuite mesurée **disparaît** ; elle **reste** quand le nom du
conjoint est aussi un prénom ou un mot de dossier (voir plus bas).

| Forme (synthétique) | Sortie de `Ecluse.redact(texte)` avant K2 | Sortie sur `main` |
|---|---|---|
| « dossier de brisemotte ep. delmotte. bilan fait. » | `dossier de [NOM_1]. delmotte. bilan fait.` | `dossier de [NOM_1]. bilan fait.` |
| « dossier de festaine épouse quentavel. bilan fait. » | `dossier de [NOM_1] quentavel. bilan fait.` | `dossier de [NOM_1]. bilan fait.` |
| « dossier de marie vasseur ep. perrot. bilan fait. » | `dossier de [NOM_1] ep. perrot. bilan fait.` | `dossier de [NOM_1]. bilan fait.` |
| « Le dossier de Vasseur ep. Perrot a été transmis à la mairie. » (majuscules ordinaires, **témoin**) | `Le dossier de [NOM_1] ep. [NOM_2] a été transmis à la mairie.` | idem |

**Mesure rejouée par P2-779** (décision 199). Chemin mesuré : `Ecluse.redact(texte)` sans option, **ce que reçoit le LLM**.
Phrases fabriquées, **16 noms inventés** (aucun n'est un prénom ni un mot courant) et les 12 prénoms de `generate_corpus_noms_temoins.py`,
tirage de graine 42, **60 cas par forme et par écriture**, modèle « dossier de X. bilan fait. ». Trois écritures : minuscules ;
**majuscule initiale** (« Dossier de Hélène Fervaieux Beltuier. bilan fait. », liens en minuscules) ; capitales. Un cas est « en clair »
si au moins un mot du nom garde un caractère hors de tout masque. **Avant** = `b34a23f` (socle P2-737, aucun contexte actif : le comportement
de P2-705 et de la mesure d'origine) ; **après** = `main` à `f56440f` (K1, K2 et K3 fusionnés). Même script, mêmes 60 cas pour les deux
colonnes. Le script n'est pas versionné (fiche P2-779) ; les tirages ne sont pas ceux de P2-705 : l'écart de un ou deux cas est du
tirage. 16 noms et un modèle de phrase : l'ordre de grandeur vaut, pas la décimale.

| Forme | Écriture | Cas avec un nom en clair, avant → après | Mots en clair, avant → après |
|---|---|---|---|
| nom ep. nom | minuscules | 60 / 60 → **0 / 60** | 60 / 120 → 0 / 120 |
| nom ep. nom | capitales | 60 / 60 → **0 / 60** | 60 / 120 → 0 / 120 |
| nom ep. nom | majuscule initiale (**témoin**) | 0 / 60 → 0 / 60 | 0 / 120 → 0 / 120 |
| nom épouse nom | minuscules | 60 / 60 → **0 / 60** | 60 / 120 → 0 / 120 |
| nom épouse nom | capitales | 60 / 60 → **0 / 60** | 60 / 120 → 0 / 120 |
| nom épouse nom | majuscule initiale (**témoin**) | 0 / 60 → 0 / 60 | 0 / 120 → 0 / 120 |
| prénom nom ep. nom | minuscules | 60 / 60 → **0 / 60** | 60 / 180 → 0 / 180 |
| prénom nom ep. nom | capitales | 60 / 60 → **0 / 60** | 60 / 180 → 0 / 180 |
| prénom nom ep. nom | majuscule initiale (**témoin**) | 0 / 60 → 0 / 60 | 0 / 180 → 0 / 180 |

Même résultat derrière « à la demande de » et « entretien avec » pour « nom ep. nom » (60 / 60 → 0 / 60 en minuscules et en capitales). Mesure
d'origine : P2-705 (#1143), minuscules, 60 / 60 ; rejouée par P2-731 sur `main` à `7e49662`, même résultat. Les liens « ep » (sans point) et « epouse » (sans accent) **ne sont pas rejoués ici** ; la PR #1220 donne 960 / 960 → 0 / 960 pour ces liens et pour les
contextes « à la demande de » et « entretien avec ».

**Ce qui reste ouvert (mesure de la PR #1220, `Ecluse.redact`, noms inventés ou listés, **non rejouée ici**).**
- Un conjoint dont le **nom est aussi un prénom** pouvait rester en clair (384 / 384 à la date de la PR #1220). « ep. gauthier »
  est aujourd'hui masqué (`ep. [NOM_1]`), « ep. martin » reste en clair (rejoué le 26 décembre 2026). Le prénom seul n'est jamais avancé
  sans le mot de nom qui le suit (spec P2-735 § 4) ; la PR #1220 note que l'ajouter ne demanderait que quelques lignes ; ce choix n'était pas pris à la date de la PR.
- Un conjoint dont le nom est un **mot de dossier ou un mois** (« ep. blanc », « épouse mars ») reste en clair : 97 / 108 et 108 / 108 (borne N4).
- Le lien « née » (« vasseur née perrot ») n'est pas couvert par K2 ; il n'a pas été mesuré.
- Les textes réels (règle 1 : aucun texte réel).

**Historique.** La première correction (P2-715, PR #1154) a été fermée sur deux verdicts « bloquants » de la sonde (décision 178) ; elle a été remplacée
par la spec P2-735, le socle P2-737 et le contexte K2 (P2-739, PR #1220, fusionné après reprise).

**Faux positifs acceptés** (décisions 193, 196). Documents où un mot de plus est masqué qu'avant K2, mesure de la PR #1220 (108 documents par
famille, **non rejouée ici**) : mots d'usage 2, états 6, verbes 10 (un verbe absent du lexique embarqué est lu comme un nom), types d'établissement
seuls 15, communes 28, mots courants 14 ; sigles, étiquettes, fonctions, calendrier : 0 ; un conjoint qui est un patronyme réel (homonymes) : 53 / 108.
Une commune seule derrière « ep. » est masquée comme NOM (mal typée, même masque).

**Ce que cela veut dire pour l'utilisateur.** Un nom d'épouse inventé derrière « ep. » ou « épouse » est masqué dans les textes en minuscules
et en capitales ; **s'il ressemble à un prénom ou à un mot courant, il peut rester en clair** : relire l'aperçu (`Ecluse.redact` ne remplace pas la
relecture) avant tout envoi.

### « Prof. Nom » et « Prof Nom » : le nom reste en clair (P2-761, décision 187)

**Fuite ouverte, réduite à la forme en minuscules sans point.** Le titre de cette section date de P2-761. Rejeu du
26 décembre 2026 : « Prof. Nom » et « Prof Nom » avec une majuscule ou tout en capitales sont masqués ; « prof Nom »
écrit tout en minuscules, sans point, peut encore laisser **le nom en clair vers le LLM** :
10 noms sur 12 essayés dans « le prof X passe demain. ».

| Forme (synthétique) | Sortie de `Ecluse.redact(texte)` sans option, 26 décembre 2026 |
|---|---|
| « Le Prof. Dubois passe demain. » | `Le Prof. [NOM_1] passe demain.` |
| « Le Prof Dubois passe demain. » | `Le Prof [NOM_1] passe demain.` |
| « le prof dubois passe demain. » | `le prof dubois passe demain.` |
| « LE PROF DUBOIS PASSE DEMAIN. » | `LE PROF [NOM_1].` (le nom est masqué, la suite de la phrase avec lui) |
| « le prof martin passe demain. » | `le prof [NOM_1] demain.` (masqué, « passe » avec lui) |
| « Le Prof. Dubois et le Dr Martin passent. » | `Le Prof. [NOM_1] et le Dr [NOM_2] passent.` |
| « le prof. dubois passe demain. » | `le prof. [NOM_1] passe demain.` |
| « LE PROF. DUBOIS PASSE DEMAIN. » | `LE PROF. [NOM_1].` |
| « Le Prof. Marie Dubois passe demain. » | `Le Prof. [NOM_1] passe demain.` |
| « Le Dr Dubois passe demain. » (**témoin**) | `Le Dr [NOM_1] passe demain.` |

**Taux mesuré à la date de P2-761** (périmé pour les formes à majuscule, voir le tableau ci-dessus). Chemin mesuré : `Ecluse.redact(texte)` sans option, **ce que reçoit le LLM** ; phrases fabriquées, 8 noms
inventés, un modèle de phrase par forme (« Le Prof. X passe demain. »), mesure rejouée par P2-761 sur `main` à `25a3caf`. Un
cas est « en clair » si le nom reste dans le texte masqué.

| Forme | Cas avec le nom en clair |
|---|---|
| « Prof. Nom », majuscule initiale | 8 / 8 |
| « Prof Nom », majuscule initiale | 8 / 8 |
| « prof Nom », minuscules, sans point | 8 / 8 |
| « PROF NOM », capitales, sans point | 8 / 8 |
| « Prof. Nom » devant un « Dr » voisin | 8 / 8 |
| « prof. nom », minuscules, avec point (**témoin**) | 0 / 8 |
| « PROF. NOM », capitales, avec point (**témoin**) | 0 / 8 |
| « Prof. Prénom Nom » et « Prof Prénom Nom » (**témoins**) | 0 / 8 |
| « Dr Nom », « Pr Nom », « Professeur Nom » (**témoins**) | 0 / 8 |

Huit noms et un modèle de phrase : **ordre de grandeur, pas un taux**. Le résultat est le même pour les huit noms dans
chaque forme : le nom seul derrière « Prof. » ou « Prof » est en clair à chaque fois, quel que soit le nom essayé.

**Pourquoi la correction est reportée.** P2-752 devait ajouter ces titres à la liste des titres du détecteur de noms. Sa PR
(#1198) a été fermée sur le second verdict « bloquant » de la sonde indépendante : un patronyme comme « Maitre » ou « Abbé »
derrière une civilité, deux personnes sur une ligne, ou un établissement après le nom laissaient en clair un nom que `main`
masquait. Le mainteneur a reporté la tâche (décision 187) plutôt que d'échanger une fuite contre une autre. **Aucune date de
correction n'est promise.**

**Ce que cela veut dire pour l'utilisateur.** Le titre « Prof » reste en clair par choix du mainteneur (§ 5.2.2). Dans un
texte écrit en minuscules (saisie rapide, dictée), « prof dubois » **laisse aussi le nom en clair**. Relire l'aperçu
(`Ecluse.redact` ne remplace pas la relecture) avant tout envoi.

**Non mesuré** : « Prof. » devant un nom composé ou à particule ; « Prof. » suivi d'un nom d'établissement ; les textes
réels (règle 1 : aucun texte réel).

### Tableau dont la première ligne de données n'a pas la largeur de l'en-tête : le nom reste en clair, sans refus (P2-762, décision 188)

**Limite ouverte, contraire à la règle 4 (refus explicite).** Quand un tableau texte à en-tête (colonnes séparées par une
virgule, un point-virgule ou une tabulation, avec une colonne « Nom » ou « Prénom ») a une **première ligne de données dont
le nombre de cellules diffère de celui de l'en-tête**, `Ecluse.redact` ne le lit pas comme un tableau et **ne le refuse pas** :
il le traite comme du texte ordinaire. Sur ce chemin, **le nom de famille de cette première ligne reste en clair vers le
LLM** ; son prénom est masqué (la cause n'a pas été recherchée : cette tâche décrit, elle ne corrige pas), et les lignes suivantes, si elles ont la bonne largeur,
sont masquées. Constat de la mesure P2-746 (#1191), qui parlait de « nom et prénom » : la mesure ci-dessous, rejouée par
P2-762 sur `main`, ne trouve que le **nom** en clair (0 prénom sur 8 dans chaque forme). La correction, P2-754, a été
reportée (décision 188) : voir plus bas.

| Forme (synthétique) | Sortie de `Ecluse.redact(texte)` sans option |
|---|---|
| « Nom,Prénom,Service⏎Dubois,Marie⏎Martin,Paul,Soins » (première ligne **plus courte**) | `Nom,Prénom,Service⏎Dubois,[NOM_1]⏎[NOM_2],[NOM_3],Soins` |
| « Nom,Prénom⏎Dubois,Marie,Soins⏎Martin,Paul » (première ligne **plus longue**) | `Nom,Prénom⏎Dubois,[NOM_1],Soins⏎[NOM_2],[NOM_3]` |
| « Nom;Prénom;Service⏎Dubois;Marie⏎Martin;Paul;Soins » (point-virgule) | `Nom;Prénom;Service⏎Dubois;[NOM_1]⏎[NOM_2];[NOM_3];Soins` |
| « Nom,Prénom,Service⏎Dubois,Marie,Soins⏎Martin,Paul,Soins » (**témoin** : tableau régulier) | `Nom,Prénom,Service⏎[NOM_1],[NOM_2],Soins⏎[NOM_3],[NOM_4],Soins` |
| « Nom,Prénom,Service⏎Martin,Paul,Soins⏎Dubois,Marie » (**témoin** : c'est la **deuxième** ligne qui est irrégulière) | refus : `TableauAmbiguException`, « ligne 3 : 2 colonnes au lieu de 3 » |
| tableau HTML à en-tête `<th>` dont la première ligne a une cellule fusionnée (**témoin**) | refus : `TableauAmbiguException` (voir le traitement des tableaux HTML) |

**Taux mesuré.** Chemin mesuré : `Ecluse.redact(texte)` sans option, **ce que reçoit le LLM** ; phrases fabriquées, 8 noms et
8 prénoms inventés (un couple par essai), un modèle de tableau par forme, mesure rejouée par P2-762 sur `main` à `d433c14`.
Un mot est « en clair » s'il reste dans le texte masqué comme mot entier.

| Forme | Nom en clair | Prénom en clair | Refus |
|---|---|---|---|
| Virgule, en-tête à 3 colonnes, première ligne à 2 | 8 / 8 | 0 / 8 | 0 / 8 |
| Virgule, en-tête à 2 colonnes, première ligne à 3 | 8 / 8 | 0 / 8 | 0 / 8 |
| Point-virgule, en-tête à 3 colonnes, première ligne à 2 | 8 / 8 | 0 / 8 | 0 / 8 |
| Tabulation, en-tête à 3 colonnes, première ligne à 2 (**hors fuite**) | 0 / 8 | 0 / 8 | 0 / 8 |
| Virgule, première ligne à une seule cellule « Nom Prénom » (**hors fuite**) | 0 / 8 | 0 / 8 | 0 / 8 |
| Tableau régulier (**témoin**) | 0 / 8 | 0 / 8 | 0 / 8 |
| Deuxième ligne irrégulière (**témoin**) | 0 / 8 | 0 / 8 | 8 / 8 |

Huit couples et un modèle de tableau par forme : **ordre de grandeur, pas un taux**. Le résultat est le même pour les huit
noms dans chacune des trois premières formes. La tabulation et la ligne à une seule cellule ne fuient pas dans ces cas
fabriqués (la raison n'a pas été recherchée) : ne pas en déduire que ces formes sont sûres, elles n'ont été
essayées qu'avec ce modèle.

**Pourquoi la correction est reportée.** P2-754 devait refuser ces tableaux avec un motif fixe. Sa PR (#1199) a été fermée
après deux reprises : le refus frappait aussi des textes que `main` masquait déjà entièrement (une énumération de prose
comme « nom, prénom, date de naissance », des formulaires à étiquettes), et plus de 10 % de refus à tort dans sept familles
de témoins. Un refus bloque **tout le document** : refuser des courriers ordinaires rendrait l'outil inutilisable, et le
mainteneur a jugé que fermer une fuite rare ne compense pas ce coût (décision 188). **Aucune date de correction n'est
promise.**

**Ce que cela veut dire pour l'utilisateur.** Un export en colonnes (CSV, copier-coller d'un tableur) dont la première ligne
de données a une cellule de plus ou de moins que l'en-tête (cellule vide non écrite, colonne ajoutée à la main) laisse le nom
de cette ligne en clair, **sans aucun refus ni avertissement**. Vérifier que chaque ligne a autant de cellules que l'en-tête
avant de déposer un tableau, et relire l'aperçu (`Ecluse.redact` ne remplace pas la relecture) avant tout envoi.

**Non mesuré** : les tableaux à plus de trois colonnes ; les guillemets dans les cellules ; une première ligne irrégulière
suivie d'une ligne vide ; les colonnes autres que « Nom » et « Prénom » (naissance, identifiant) ; les textes réels (règle 1 :
aucun texte réel).

---

**Écluse réduit le risque, il ne l'annule pas.**

### Noms à lettres vietnamiennes ou étendues : un fragment reste en clair (P2-765, décision 191)

**Fuite partielle ouverte.** Quand un nom de famille contient l'une des lettres **ư, ơ, ș ou ț** (lettres vietnamiennes et
roumaines), `Ecluse.redact` ne masque que **le début du mot**, jusqu'à cette lettre, et **laisse la suite en clair vers le
LLM** : « Mme Nguyễn Thị Hương » donne `[NOM_1]ương`, « Mme Rușeau » donne `[NOM_1]șeau`. Quand le nom **commence** par l'une
de ces lettres en capitale (Ș, Ț), c'est **le nom entier** qui reste en clair : « Mme Țibuleac » est inchangé. Constat de la
mesure P2-746 (#1191). La correction, P2-753, a été reportée (décision 191) : voir plus bas.

Le passage de § 5.2.5 qui annonçait « 11 noms de test sur 11 » masqués en entier (P2-33, vietnamien compris) **est trop
optimiste** pour ces quatre lettres : il n'a pas essayé des noms qui les portent derrière une civilité.

| Forme (synthétique) | Sortie de `Ecluse.redact(texte)` sans option |
|---|---|
| « Mme Nguyễn Thị Hương est venue lundi. » | `[NOM_1]ương est venue lundi.` |
| « Dr Vũ Đức Trường passe demain. » | `Dr [NOM_1]ường passe demain.` |
| « Mme Rușeau est venue lundi. » (ș, virgule souscrite) | `[NOM_1]șeau est venue lundi.` |
| « Mme Gațin est venue lundi. » | `[NOM_1]țin est venue lundi.` |
| « Mme Thưrand est venue lundi. » | `[NOM_1]ưrand est venue lundi.` |
| « Mme Țibuleac et Mme Dubois passent. » (nom **commençant** par Ț) | `Mme Țibuleac et [NOM_1] passent.` |
| « Dr Rușeau, 15 rue des Lilas, 25000 Besançon » | `Dr [NOM_1]șeau, [ADRESSE_1]` |
| « Mme Nguyen Thi Huong est venue lundi. » (**témoin** : même nom sans accents) | `[NOM_1] est venue lundi.` |
| « Mme Ruseau est venue lundi. » (**témoin** : s sans virgule) | `[NOM_1] est venue lundi.` |
| « Mme Ruşeau est venue lundi. » (**témoin** : ş avec cédille, turc) | masqué en entier |
| « Mme Lăcoste est venue lundi. » (**témoin** : ă) | `[NOM_1] est venue lundi.` |

**Taux mesuré.** Chemin mesuré : `Ecluse.redact(texte)` sans option, **ce que reçoit le LLM** ; phrases fabriquées, 8 noms
inventés par ligne, un modèle de phrase par civilité (« Mme X est venue lundi. », « Dr X passe demain. », « Monsieur X est
parti hier. »), mesure rejouée par P2-765 sur `main` à `be90151`. Un cas est « fragment » si une suite de lettres du nom
reste dans le texte masqué sans être un mot entier du nom ; « nom entier » si un mot du nom reste intact.

| Noms essayés | Civilité | Fragment en clair | Nom entier en clair |
|---|---|---|---|
| Noms vietnamiens à trois mots (ư ou ơ dans le dernier mot) | Mme, Dr, Monsieur | 8 / 8 pour chaque civilité | 0 / 8 |
| Noms d'un mot avec ș, ț, ư ou ơ **au milieu** (6 noms) | Mme, Dr, Monsieur | 6 / 6 pour chaque civilité | 0 / 6 |
| Noms d'un mot **commençant** par Ș ou Ț (2 noms) | Mme, Dr, Monsieur | 0 / 2 | 2 / 2 pour chaque civilité |
| Mêmes noms vietnamiens, sans accents (**témoin**) | Mme, Dr, Monsieur | 0 / 8 | 0 / 8 |
| Mêmes noms roumains ou vietnamiens, sans accents (**témoin**) | Mme, Dr, Monsieur | 0 / 8 | 0 / 8 |
| 8 noms à ă, đ, ê, ô, ạ, ł, č, ő (**témoin**) | Mme, Dr, Monsieur | 0 / 8 | 0 / 8 |

Huit noms et un modèle de phrase par civilité : **ordre de grandeur, pas un taux**. Une sonde lettre par lettre (un nom
inventé par lettre, derrière « Mme ») montre que seules **ư, ơ, ș et ț** coupent le mot ; ă, đ, ê, ô, ạ, ễ, ế, ả, ũ, ợ, ł, č, ž,
ő, œ, ø, å, ğ, ı et ń ne le coupent pas. Les autres lettres de l'alphabet latin étendu B (ǎ, ǧ, ȯ…) **n'ont pas été
essayées** : ne pas en déduire qu'elles sont sûres.

**Derrière « dossier de ».** Sur ce chemin, un nom vietnamien à trois mots laisse son dernier mot **entier** en clair (8 / 8,
« Le dossier de [NOM_1] Hương est ouvert. »). Cette mesure **ne distingue pas** la cause : le même nom écrit sans accents
laisse déjà son dernier mot en clair dans 3 cas sur 8 (nom de trois mots derrière « dossier de », limite P2-727). Ne pas
attribuer ce résultat aux lettres vietnamiennes.
Dans le même essai, « Le dossier de Đurand est ouvert. » (Đ en tête de nom) laisse le nom **entier** en clair alors que « Le dossier de
Durand est ouvert. » le masque : derrière « Dossier de », une capitale initiale étendue autre que Ș et Ț est aussi touchée (1 nom sur 8
essayés, non exploré).

**Pourquoi la correction est reportée.** P2-753 devait traiter toutes les lettres Unicode comme des lettres dans les
détecteurs de noms. Sa PR (#1208) a été fermée après deux verdicts « bloquant » de la sonde indépendante : un nom à lettre
étendue (œ, č, ł, ț, ơ) après « avec », « puis », « et » ou « ou » passait en clair, un prénom à capitale étendue faisait
perdre le masquage du nom devant un verbe, puis 185 phrases perdaient un masquage (noms dans des noms de fichier, devant
« EPOUSE »). Le mainteneur a reporté la tâche (décision 191) plutôt que d'échanger une fuite contre une autre. **Aucune date de
correction n'est promise.**

**Ce que cela veut dire pour l'utilisateur.** Un texte qui nomme une personne dont le nom porte ư, ơ, ș ou ț (noms
vietnamiens, noms roumains) a une **suite du nom en clair**, qui peut suffire à l'identifier, et un nom qui commence par Ș ou
Ț est **en clair en entier**. Aucun refus ni avertissement n'est émis. Relire l'aperçu (`Ecluse.redact` ne remplace pas la
relecture) avant tout envoi, surtout pour des noms de ces origines.

**Non mesuré** : les noms à ư, ơ, ș ou ț sans civilité devant ; les noms composés ou à particule ; les majuscules Ư et Ơ en
tête de nom (« Mme Ưng », « Mme Ơn » sont restés en clair dans un essai isolé, sans mesure) ; les textes réels (règle 1 : aucun
texte réel).

### Texte dicté : ce que la mesure P2-768 chiffre (P2-770, décision 194)

**Chemin mesuré : `Ecluse.redact(texte)` sans option**, c'est-à-dire ce que reçoit le LLM (`packages/ecluse_redact/bin/run_redact_bench.dart
--confiance`), jamais le moteur seul (`ecluse_core`). Mesure P2-768 sur `main` à `be90151`, graine 42, 120 cas par famille ; rejeu :
`bash bench/mesure_dictee_p2768.sh 42` ; détail dans `agent/specs/P2-768.md`. Une entité est « couverte » si chacun de ses caractères non
blancs est dans une détection, quel qu'en soit le type ; « caractères en clair » = caractères non blancs de l'entité non couverts
(définition de `bench/rappel_structurel.py --fuite`).

**Ce qui n'est pas mesuré : aucun audio, aucune vraie transcription.** Les textes sont fabriqués (`bench/generate_corpus_dictee_p2768.py`)
pour imiter la **forme** d'une transcription : mots à la place des chiffres, minuscules, pas de ponctuation, noms réécrits
phonétiquement. Un vrai transcripteur fait d'autres erreurs, que personne n'a mesurées. Toutes les données sont inventées (téléphones des
plages ARCEP réservées à la fiction, NIR à clé calculée, domaine `example.org`). Un modèle de phrase par contexte : ordre de grandeur, pas un
taux sur de vrais textes. Deux graines jouées (42 et 7) : mêmes nombres d'entités couvertes, taux de caractères en clair à 3 points près. Rejeu de P2-770 sur `main` à `938afec` (graine 42) : tous les chiffres du tableau ci-dessous sont retrouvés à l'identique. **Rejeu de P2-784 sur `main` à `64b9d12`** (après P2-776, e-mail dicté, et P2-780, formats en option ; graine 42, même commande) : **les sept lignes du tableau sont encore identiques**, chiffre pour chiffre. Ni P2-776 ni P2-780 n'ont changé ces familles. Le seul changement porte sur l'e-mail dicté avec le mot « point » écrit, hors de ce tableau (voir « E-mail dicté » plus bas).

| Famille (120 cas chacune) | Entités entièrement couvertes | Caractères en clair | Documents avec un caractère en clair | Signalés « à vérifier » |
|---|---|---|---|---|
| NIR dicté en toutes lettres (chiffres, paires, groupes) | 120 / 120 | **0,0 %** | 0 / 120 | — |
| Téléphone dicté en toutes lettres | 26 / 120 | **70,3 %** | 94 / 120 | 0 |
| Dates de naissance et adresses en toutes lettres | 0 / 120 | **93,1 %** (dates 100 %, adresses 88,3 %) | 120 / 120 | 0 |
| Noms mal transcrits, minuscules | 93 / 120 | **19,5 %** | 27 / 120 | 0 |
| Même contexte, nom bien écrit (**témoin**), minuscules | 96 / 120 | 17,7 % | 24 / 120 | 0 |
| Noms mal transcrits ou bien écrits, capitale initiale | 120 / 120 (chaque jeu) | 0,0 % | 0 / 120 | — |
| Texte sans ponctuation, chiffres conservés (480 entités) | 400 / 480 | 11,6 % (e-mail 48,2 %, tous les autres types 0,0 %) | 80 / 120 | 0 |

**Aucun des 345 documents qui fuient (somme des familles) n'est signalé « à vérifier »** : sur ces formes, la fuite est **silencieuse**.

**Téléphone dicté : couvert seulement derrière le mot « téléphone », et jamais en « plus trente-trois ».** C'est la limite « mot-clé
obligatoire » de P2-267 (§ ci-dessus), que cette mesure **chiffre** pour la première fois :

| Façon de dicter | « numéro de téléphone X » | « appelez le X » | « joignable au X » |
|---|---|---|---|
| chiffre par chiffre | 13 / 13 | 0 / 14 | 0 / 13 |
| par paires | 13 / 13 | 0 / 14 | 0 / 13 |
| « plus trente-trois cinq trente-six… » | **0 / 13** (35,0 % en clair) | 0 / 14 | 0 / 13 |

Sans le mot « téléphone » : 0 / 81 couverts (100 % des caractères en clair pour les deux premières façons de dicter, 91,6 à 92,3 % avec
« plus trente-trois »). **Nouveau par rapport à `LIMITES.md` d'avant** : la forme « plus trente-trois » n'est pas lue, même avec le mot-clé.
Réserves : trois contextes seulement, dont un seul porte le mot « téléphone » ; seuls les préfixes réservés à la fiction ont été essayés.

**Dates et adresses en toutes lettres : non couvertes** (0 / 60 dates, 100 % en clair ; 0 / 60 adresses). Dans les adresses, 11,7 % des
caractères sont masqués **par hasard** : « adresse du patient cent treize impasse du moulin deux cinq zéro zéro zéro besançon » donne
`adresse du patient [NOM] impasse du moulin deux cinq zéro zéro zéro besançon` (le numéro en lettres est pris pour un nom). Le code postal
en lettres et la commune restent en clair. Réserve : les dates n'ont été essayées que derrière « née le » ou « date de naissance ».

**Adresse dictée en toutes lettres : en clair dans presque tous les cas, sans avertissement (P2-792, décision 206).** Chemin mesuré :
`Ecluse.redact(texte)` sans option, c'est-à-dire ce que reçoit le LLM. Mesure P2-768, graine 42, rejouée pour cette section sur `main` à
`d7c8065` (`bash bench/mesure_dictee_p2768.sh 42`, famille « dates et adresses ») : **0 adresse sur 60 entièrement masquée**, 88,3 % des
caractères non blancs de ces adresses restent en clair (2 824 sur 3 199), 60 documents sur 60 en ont au moins un, et **aucun n'est signalé
« à vérifier »**. Ce qui fuit : le numéro (« cent treize »), le nom de la voie (« impasse du moulin »), le code postal (« deux cinq zéro zéro
zéro », « vingt-cinq mille ») et la commune. Seule petite part masquée : le numéro en lettres pris par hasard pour un nom, ce qui ne
suffit pas à protéger l'adresse. **Ce qui reste masqué** : une adresse dont le numéro et le code postal sont écrits en chiffres (80 sur 80
couvertes, 0,0 % en clair, famille « sans ponctuation, chiffres conservés » : « 25 rue des lilas 70000 vesoul »). Le problème est donc le chiffre en lettres, pas l'adresse en soi.
Limites de la mesure : textes fabriqués, quelques modèles de phrase, aucun audio ni vraie transcription ; un vrai transcripteur peut
écrire les nombres en chiffres, auquel cas l'adresse est couverte comme ci-dessus, ou autrement, ce que personne n'a mesuré.
**Conseil d'usage** : avec la dictée vocale, dicter les numéros d'une adresse en chiffres si le transcripteur le permet, ou relire le texte
avant envoi et corriger à la main toute adresse qui apparaît en lettres. **Pas de correction prévue à ce jour** : une première tentative
(P2-783) a été reportée après deux verdicts « bloquant » de la sonde, qui avait trouvé des données voisines (téléphone, e-mail, nom) laissées
en clair à côté de l'adresse dictée ; aucune date n'est promise.

**Date de naissance dictée en toutes lettres : en clair dans tous les cas, sans avertissement (P2-798, décision 208).** Chemin mesuré :
`Ecluse.redact(texte)` sans option, c'est-à-dire ce que reçoit le LLM. Mesure P2-768, graine 42, rejouée pour cette section sur `main` à
`6bbaa53` (`bash bench/mesure_dictee_p2768.sh 42`, famille « dates et adresses », 60 dates) : **0 date sur 60 masquée**, 100 % des
caractères non blancs de ces dates restent en clair (2 222 sur 2 222), 60 documents sur 60 en ont, et **aucun n'est signalé « à vérifier »**.
Exemple (inventé) : « patiente née le vingt et un avril mille neuf cent soixante-quatre admission ce matin » ressort **identique** : le jour,
le mois et l'année partent au LLM. **Ce qui reste masqué** : la même date en chiffres derrière « née le » (« née le 28 12 1961 » : 40 sur 40
couvertes, 0,0 % en clair, famille « sans ponctuation, chiffres conservés »). Le problème est le jour, le mois ou l'année écrits en lettres,
pas la date en soi.
**Forme mixte (mois en lettres, année en chiffres) : non masquée non plus.** Contrôle de P2-798, 7 phrases inventées à la main, même chemin :
« née le vingt et un avril 1964 » reste en clair, alors que « née le 21 avril 1964 » est masquée (`[DATE_NAISSANCE]`). Ce contrôle est trop petit
pour donner un taux : il montre seulement que la forme mixte n'est pas lue.
**Un nom voisin est masqué, la date à côté ne l'est pas** : « Mme Nadia Gauthier née le vingt et un avril mille neuf cent soixante-quatre »
donne `[NOM] née le vingt et un avril mille neuf cent soixante-quatre`. Sur les 7 phrases du contrôle, le nom, le téléphone en chiffres,
l'établissement et l'adresse en chiffres voisins sont masqués comme ailleurs ; seule la date en lettres fuit.
Limites de la mesure : textes fabriqués, un modèle de phrase par contexte, aucun audio ni vraie transcription ; les dates n'ont été essayées
que derrière « née le » ou « date de naissance » ; un vrai transcripteur peut écrire la date en chiffres, auquel cas elle est couverte comme
ci-dessus, ou autrement, ce que personne n'a mesuré.
**Conseil d'usage** : avec la dictée vocale, dicter la date de naissance en chiffres si le transcripteur le permet, ou relire le texte avant
envoi et corriger à la main toute date qui apparaît en lettres. **Pas de correction prévue à ce jour** : une première tentative (P2-772) a été
reportée après deux verdicts « bloquant » de la sonde ; aucune date n'est promise.

**« dossier de » + un nom seul en minuscules : non masqué, non signalé (0 / 24).** « dossier de mecier à compléter avant lundi » reste
intact, que le nom soit mal écrit ou bien écrit : **l'orthographe n'est pas le facteur** (le témoin bien écrit fuit autant, 96 / 120 contre
93 / 120). Les quatre autres contextes (« madame X », « le docteur X », « monsieur X », « je suis Prénom X ») sont couverts à 93 / 96 avec le
nom mal écrit (les 3 manques sont dans « je suis Prénom X ») et à 96 / 96 avec le nom bien écrit. L'avertissement de P2-310 ne vise que les
mots des quatre listes d'exclusion : il ne s'applique pas ici.

**E-mail dicté : couvert avec « @ », point gardé ou perdu, ou avec « arobase » et « point » (P2-771, P2-776, P2-894).** Chemin mesuré :
`Ecluse.redact(texte)` sans option, graine 42, 120 e-mails inventés par forme (domaine `example.org`). Rejeu : `bash bench/mesure_dictee_p2768.sh 42`
construit les trois corpus `email_point_*` dans `bench/transcrit/` ; la mesure de chacun se fait avec
`cd packages/ecluse_redact && dart run bin/run_redact_bench.dart --confiance ../../bench/transcrit/corpus_dictee_<famille>.jsonl ../../bench/transcrit/pred_dictee_<famille>.jsonl`
puis `python3 bench/rappel_structurel.py --fuite --corpus <corpus> --pred <pred>`.

| Façon de transcrire le point | Exemple | Couverts avant P2-776 (`863ca3f`) | Couverts sur `main` (rejoué le 23 décembre 2026) | Caractères en clair |
|---|---|---|---|---|
| point gardé | « nadia.benali@example.org » | 120 / 120 | 120 / 120 | 0,0 % |
| point écrit « point » | « nadia point benali arobase example point org » | 0 / 120 (55,7 % en clair) | **120 / 120** | **0,0 %** |
| point perdu | « nadia benali@example org » | 0 / 120 | **120 / 120** | **0,0 %** |

Le « 0 / 80, 48,2 % » du tableau ci-dessus est la même forme « point perdu », mesurée avant P2-894 ; rejouée le 23
décembre 2026, elle est à 80 / 80. **Restent en clair, sans avertissement** (rejoué le 23 décembre 2026 sur `0ab91650`) : « nadia benali arobase
example org » (aucun point, et aucune annonce ; voir la décision 264 plus bas), « nadia benali at example org », et
« nadia benali@example ch » (point perdu devant une extension hors de la liste `fr, com, org, net, eu`) : « nadia benali » est
masqué, le reste ne l'est pas. « nadia benali arobase example point org » et « nadia point benali arobase example
org » sont maintenant masqués (P2-954, P2-955). Réserves : aucune vraie transcription essayée ; un
seul domaine ; la règle de P2-776 exige la forme complète (au moins un « point » avant « arobase », puis « point » et une extension) et ne lit
pas « nadia benali arobase example point org », « at », « tiret » ni « souligné » (voir la description de la PR #1237). **Une adresse dictée peut recevoir
plusieurs jetons** (`[NOM_1] [EMAIL_1] [NOM_1.2] [EMAIL_2]`) : la restauration est exacte, mais le LLM lit moins bien l'adresse.

**« point » dicté comme ponctuation : des mots voisins sont masqués en trop (sur-masquage, pas une fuite).** La règle de P2-776 prend jusqu'à
cinq « point » avant « arobase » : quand le « point » dicté est la fin d'une phrase, le dernier mot de cette phrase est avalé par l'adresse.
Chemin mesuré : `Ecluse.redact(texte)` sans option, graine 42, 30 phrases par position (10 étiquettes de formulaire, 10 jours, 10 sigles),
rejeu : `bash bench/mesure_point_ponctuation_p2784.sh 42`. « Masqué à tort » = au moins un caractère du mot voisin est dans une détection, quel qu'en soit le type.

| Position du mot voisin | Masqué à tort avant P2-776 (`863ca3f`) | Masqué à tort sur `main` (`64b9d12`) | Dont sur `main` : étiquettes, jours, sigles |
|---|---|---|---|
| avant l'adresse (« tel point nadia point benali arobase example point org ») | 6 / 30 | **30 / 30** | 10 / 10, 10 / 10, 10 / 10 |
| après l'adresse en `.org` (« … example point org point lundi rappeler ») | 6 / 30 | 6 / 30 | 0 / 10, 0 / 10, 6 / 10 |
| après l'adresse en `.ch`, extension hors liste `fr, com, org, net, eu` | 28 / 30 | 30 / 30 | 10 / 10, 10 / 10, 10 / 10 |

Lecture : **avant l'adresse, tout mot placé juste avant un « point » dicté disparaît** (30 / 30, contre 6 / 30 avant P2-776 : les 24 cas nouveaux
sont masqués en type `email`, donc dus à la règle d'e-mail dicté). Après une adresse en `.org`, aucun changement ; les 6 sigles masqués le sont par le détecteur
d'établissement, déjà avant P2-776. Après une extension hors liste, le mot suivant est aussi avalé ; il l'était déjà 28 fois sur 30 (par le détecteur d'établissement), la règle d'e-mail dicté n'en ajoute que 2. Le mainteneur a accepté ce sur-masquage (décision 201, principe 0 : en cas de doute, masquer). **Le prix** : le LLM reçoit une phrase
amputée d'un mot (« le patient va [EMAIL_1] »). Réserves : une seule forme de phrase par position, 30 mots choisis à la main, aucune vraie
transcription ; la mesure compte les mots masqués, pas leur effet sur la réponse du LLM.

**NIR dicté : rien en clair** (120 / 120 aux trois façons de dicter), cohérent avec P2-267.

**Voisins observés (hors fiche, non mesurés).** Dans « madame lambert appelez le zéro six… » et « madame lambert habite cent treize
impasse… », le masque de nom en minuscules **absorbe les mots qui suivent** (« appelez le zéro », « habite cent » disparaissent dans
`[NOM_1]`) : sur-masquage, et le reste du numéro ou de l'adresse dicté reste en clair. À mesurer avant d'en tirer une conséquence.

**Budget des nombres dictés : un texte trop coûteux est refusé en entier (P2-794, décision 208 ; écrit par P2-796).** Chemin concerné :
`Ecluse.redact`, `Ecluse.detect` et `Apercu.propose` (donc ce que reçoit le LLM). Lire des nombres écrits en toutes lettres (« zéro six
soixante… ») coûte cher : sans borne, un texte de 50 pages (212 682 caractères) construit exprès occupait le moteur 28,7 s (« contournement »)
ou 11,6 s (phrase répétée) sur `main` (PR #1269), et la démo ne répondait plus à personne pendant ce temps (spec `agent/specs/P2-791.md`, § 2). Depuis P2-794, le moteur
compte son travail : une unité par caractère d'une lecture, 12 par caractère relu par tous les détecteurs, et refuse au-delà de **10 millions d'unités**.
- **Ce que le refus fait.** Le texte **entier** est refusé, avant tout masquage : `TexteTropLourdException`, au message fixe (« Texte refusé : il contient
  trop de nombres dictés en lettres pour être vérifié en entier. Rien n'a été envoyé… »), sans extrait, sans position ni nombre tiré du texte. Rien n'est
  masqué en partie, le dossier et le journal restent intacts (testé). Une application qui n'attrape pas cette exception n'envoie rien, mais affiche une erreur
  non prévue.
- **Pourquoi pas un délai.** Le budget compte le travail, pas les secondes : le même texte reçoit le même verdict sur toute machine et à toute heure.
  Il n'est **pas réglable** par l'application (un réglage trop haut rouvrirait le problème sans le dire).
- **Ce qui est refusé, chiffres de la PR #1269** (textes synthétiques de 50 pages, graine 42, une passe, 2 cœurs) : le texte construit et le contournement,
  en 4,6 à 5,0 s ; les téléphones dictés du banc **plus un seul nom** (« Souleymane Aubry »), en 6,2 s, alors que les mêmes téléphones sans ce nom (9,2 M
  d'unités) sont lus. Ce dernier cas montre que la limite réelle est plus basse que sur le papier : un nom peut faire relire tout le document, ce qui
  multiplie le coût par 2 (prénom de l'INSEE, établissement en minuscules), 3 (« DE LA DE PORTABLE ») et 6 en cumulant. D'après la PR (calculé, non
  mesuré) : environ 200 pages de dictée ordinaire passent sans relecture, 100 avec un facteur 2, 33 avec un facteur 6 ; environ 25 pages de numéros
  dictés par paires seuls (92 unités par caractère), 12 avec un facteur 2.
- **Ce qui n'est pas refusé à tort, sur ce qui a été essayé** : 0 refus sur les 8 250 textes courts de P2-768 (le plus coûteux : 19 034 unités), sorties
  identiques à `main` octet pour octet ; 0 refus et 0 document moins masqué sur la garde de couverture de #1269 (75 jeux, 501 470 documents identiques).
- **Avec vos propres `detectors`**, le filtre est coupé : chaque lecture est relue en entier et la limite arrive plus tôt (écrit dans le README du paquet).
- **Ce que le budget ne couvre pas.**
  - **Un texte long sans nombre dicté** : il ne consomme aucune unité. D'après la spec (calculé, pas rejoué ici), 2 millions de caractères écrits prennent
    environ 28 s ; la démo accepte 2 Mio et le sas 8 Mio. La bibliothèque ne borne pas la taille : c'est à la charge de l'application. La démo et le sas refusent
    au-delà de 500 000 caractères (P2-797).
  - **Le reste du moteur** : le budget borne les nombres dictés, pas toutes les règles. Le pire texte possible n'est pas connu ; les deux textes hostiles
    viennent d'une phrase choisie et d'une sonde au hasard, un texte pire existe peut-être.
  - **Plusieurs requêtes à la fois** : le budget borne chaque requête, pas leur somme. Une requête qui s'approche de la limite occupe encore le moteur
    quelques secondes, et la démo et le sas ne l'isolent pas des autres (décision D4 : pas d'isolat pour l'instant, la démo est locale).
  - **De vraies transcriptions** : aucune n'a été essayée, seulement des textes synthétiques.
- **Démo et sas.** Les deux affichent le message fixe ci-dessus, avec le code 413 (P2-795). Rien n'est envoyé au LLM.
- **Conseil d'usage** : écrire les numéros en chiffres, ou envoyer un document en plusieurs parties coupées entre deux paragraphes. Un texte refusé
  n'est jamais masqué en partie : rien ne part.

**Formats de fichier : seuls le texte et le PDF à texte natif sont lus par défaut (P2-780).** Un texte transcrit déposé en `.txt`, `.md`, `.csv`, `.tsv`,
`.json`, `.html`/`.htm`, `.xml` ou `.pdf` à texte natif est lu sans réglage. Un `.docx` ou un `.odt` est **refusé** (`format_non_active`, sans lire ses octets) tant que
l'application n'a pas activé `formatsBureautiques`, un `.xlsx` ou un `.ods` tant qu'elle n'a pas activé `formatsTableurs` ; le serveur de démo lancé par
`bin/serve.dart` les active. Les chiffres de cette section ont été mesurés sur du texte brut, donc ne dépendent pas de ce choix. Non mesuré : un texte dicté déposé en Word ou
LibreOffice (lecture de tableaux, en-têtes ignorés) n'a pas été essayé.

**Ce que cela veut dire pour l'utilisateur.** La dictée vocale reste **absente** (§ 6) : Écluse ne reçoit pas d'audio. Un texte déjà
transcrit à partir d'une dictée peut laisser en clair un téléphone, une date de naissance, une adresse ou un nom en minuscules, **sans
aucun avertissement**. Relire l'aperçu avant tout envoi.

## Nom d'un seul mot derrière un rôle (P2-1057, reportée)

Un nom **seul** derrière un rôle peut rester en clair : « Émetteur : Ostrom » le reste, « Titulaire : Quorvaux »
est aujourd'hui masqué (`Titulaire : [NOM_1]`, rejoué le 26 décembre 2026). La mesure de P2-1057 (1 544 cas en clair sur 1 800
avec des patronymes INSEE) n'a pas été rejouée. Deux règles ont été mesurées ; toutes deux masquent aussi « Titulaire :
Cadre » ou « Émetteur : Banque », bien au-delà du seuil accepté. Avec un prénom,
une civilité ou une seconde mention établie, le nom est masqué. Rapport :
`agent/specs/P2-1057.md`.

**Libellés de rôle d'un formulaire (P2-1093).** Derrière « Tuteur », « Curateur », « Médecin traitant », « Référent », « Personne de
confiance », « Conjoint », « Père », « Mère »…, dans un formulaire qui porte un code postal, un courriel, un téléphone ou une date de
naissance, le nom est masqué. Dans un bloc « libellé : valeur » (pas dans un tableau), « Tél. : », « Portable : » et « Mail : » suivis d'un numéro
ou d'un courriel comptent aussi (P2-1415, décision 343) ; les valeurs ordinaires que « Téléphone : » masque déjà à tort le sont alors de même
(« Contact : Pédiatrie »). « Gsm : » ne compte pas, ni un numéro écrit sur la ligne du rôle. **Restent en clair** : une valeur toute en minuscules sans titre (« Tuteur ; drouvier ») ; un nom qui est
aussi un métier, un état ou un mot grammatical des listes fermées (« Juge », « Absent », « Sans ») ; ce qui suit un nom d'organisme (« UDAF, Drouvier ») ;
la colonne d'un tableau qui n'a pas aussi une colonne de noms (« Tuteur;Ville »).

**Nom seul derrière un libellé de suivi (P2-1403).** « Dossier suivi par : X », « Référent : X », « Contact : X »… sans rien qui prouve
un formulaire : le nom **part en clair**. Il est signalé « à vérifier » (compte et positions, jamais la valeur), en tête de ligne, pour
un seul mot à majuscule derrière « Dossier suivi par », « Affaire suivie par », « Suivi par », « Référent(e) », « Contact », « Interlocuteur »,
« Interlocutrice » ou « Correspondant(e) ». Mesure sur textes inventés (graine 42, `Ecluse.redact`) : les 164 noms restés en clair sur
200 sont signalés ; 13 valeurs ordinaires sur 200 (services, métiers) le sont aussi, à tort. **Non signalés** : un nom de deux mots, un
nom tout en minuscules, un libellé au milieu d'une ligne, un nom qui est aussi un métier ou un mot des listes fermées. La démo affiche
pour ce signalement son message générique.

**Noms de famille qui sont des mots grammaticaux (P2-1105).** « Sans », « Deux », « Celle », « Pas »… sont aussi des noms. Masqués derrière
une civilité, ils ne sont repris dans la suite du texte et du dossier qu'avec leur capitale (« Sans refuse le repas »). **Restent en
clair** : le nom écrit en minuscules (« sans refuse ») ; tout en capitales, à côté d'un autre mot grammatical ou d'un infinitif (« VOIR DEUX
DEMAIN ») ; les noms « Pas », « Plus », « Jamais » en capitales à côté d'une particule (« DOSSIER DE PAS »). À l'inverse, « Sans sel » en tête de phrase est masqué quand une « Mme Sans » est dans le dossier.

**Consignes de soin tout en capitales (P2-1099).** Derrière une civilité, le nom peut avaler un à trois mots qui suivent : « MME X N'A
AUCUNE RESTRICTION HYDRIQUE » partait « [NOM_1] RESTRICTION HYDRIQUE », de sens contraire (mesure d'avant P2-1112 : 24 consignes inventées
sur 150 perdaient au moins un mot ; aucune en prose). P2-1112 en corrige l'essentiel, pas tout. Rien ne fuit et la restauration rend le texte exact, mais **le modèle lit une consigne tronquée**. Préférer
la casse ordinaire pour une consigne.

**Tableaux et formulaires avec un établissement (décision 304).** Un nom d'établissement coupé par une fin de ligne à l'intérieur d'une
cellule (« Centre hospitalier Louis⏎Pasteur;Dole ») laisse le mot de la seconde ligne en clair : elle est lue comme un autre rang.

**Nom double en capitales sans civilité (P2-1139).** « VEUVE QUORVAUX BRELARD », « SA FEMME QUORVAUX BRELARD » : les deux mots restent
en clair (200 cas inventés sur 200) quand aucun des deux n'est lu ailleurs. Derrière une civilité ou un nom déjà lu, ils sont masqués.

**« G. dos » derrière une partie du corps (décision 305).** « Appui côté G. DOS Calé » se lit gauche et dos : un « G. Dos Santos »
écrit juste derrière « côté », « bras » ou « hanche » reste donc en clair.

**Nom repris d'une pièce à l'autre (P2-1106).** Un mot à capitale écrit derrière « Nom : », « Sa fille », « née » ou en signature est
repris dans les pièces suivantes, même s'il n'est pas un nom (« Nom : Besançon »), sauf ceux d'une liste fermée. En minuscules, il ne
l'est pas.

**Prénom derrière un lien de parenté (P2-1154).** « sa fille yvette », « son frère, simone » : le prénom connu écrit en minuscules
derrière un déterminant et un lien est masqué. Mesuré sur 200 phrases : 189 en clair avant, 8 après ; 200 témoins, 1 masqué avant et
après. **Restent en clair** : un prénom absent de la table, un prénom qui est aussi un mot courant (« pierre », « claire ») suivi d'un
mot qui n'est pas un verbe reconnu, un lien absent de la liste (« amie », « voisine »).

**Patronyme derrière un lien de parenté (P2-1254).** « sa fille quorvaux », « son fils tassvaux » : un mot qui n'est ni un prénom ni
un mot ordinaire est masqué, établi et repris par le dossier. Mesuré sur 200 lignes à noms inventés (chemin `Ecluse.redact`) : 200
en clair avant, 0 après. **Coût** : sur 215 qualificatifs écrits derrière un proche, 9 sont masqués (1 avant), surtout des métiers ;
sur un second jeu de 165 adjectifs et métiers écrit après la liste d'exclusion, **63 le sont** (0 avant), et le mot mal lu est alors
repris dans les pièces suivantes. Dans un nom écrit avec une capitale, la règle ne fait rien. **Restent en clair** : un patronyme qui est aussi un mot ordinaire, un état ou un rang
(« cadet », « veuf »), derrière une particule (« sa fille de quorvaux ») ou une élision (« sa fille l’hermitte ») ou un lien absent de la liste.

**Patronyme égal à un mot d'état (P2-1189).** « Nom : Absent », « Nom : Repas » (seuls sur leur ligne) et « M. Absent est venu. » sont
masqués. **Restent en clair** : « M. Absent ce matin » et « Mme Absente. » (aucun verbe), les autres mots d'état derrière une civilité
(« M. Seul est venu », signalés « à vérifier »), « Nom : Sortie » et les autres noms communs derrière « Nom : ». **Coût** : un patronyme ainsi appris est repris, y compris « il est absent », dans le texte et le dossier.

**Nom derrière une personne suivie (décision 309).** « La patiente Quorvaux dort », « Résident X », « Usager X », « Bénéficiaire X »,
« Hébergée X », « Pensionnaire X » : le mot à capitale est masqué, et repris seul dans le texte et dans la pièce suivante. **Coût** : un
qualificatif écrit avec une capitale (« Résidente Retraitée ») est masqué s'il n'est pas dans une liste fermée ; sur 138 qualificatifs
écrits après la liste, 87 l'étaient (ajoutés depuis) ; en minuscules (« résidente agitée »), aucun ne l'est. **Restent en clair** : un nom qui est aussi une
commune ou un de ces qualificatifs, et le second nom de « Résidentes Quorvaux et Drouvier ».

**Nom derrière un rôle d'employeur, d'école ou de commerce (P2-1203).** « La salariée Quorvaux », « Le stagiaire X », « L'élève X »,
« Le client X » : le mot à capitale est masqué et repris, comme derrière une personne suivie. **Coût** : sur 200 témoins écrits avant la
règle, 18 ont un mot masqué (8 avant) : qualificatifs hors de la liste fermée et intitulés en capitales initiales (« Espace Salarié
Connexion »). **Restent en clair** : un nom qui est aussi une commune ou un qualificatif de la liste, un texte tout en capitales, et le
nom écrit en minuscules.

**Rôle et nom en minuscules ou en capitales (P2-1231).** « la salariée quorvaux », « LE CLIENT QUORVAUX » : dans un texte écrit tout
en minuscules ou tout en capitales, le mot qui suit le rôle est masqué et repris. **Coût** : le mot ordinaire absent des listes fermées
est masqué de même : 7 témoins sur 200 écrits avant la règle, mais 39 sur 126 (31 %) sur un vocabulaire qui n'a pas servi à
l'écrire (« le client lucide »). Une phrase dont seule la première lettre est capitale compte comme
« en minuscules » : « Le client lucide a payé. » est masqué aussi. **Restent en clair** : un texte de casse ordinaire ; un nom égal à un mot
des listes ou à une forme conjuguée, ou terminé comme un participe (« -é », « -ant », « -inte ») ou un adjectif (« -euse », « -ible »,
« -able », « -ique », « -ive », « -if ») ; et un nom en « -aux » n'est pas repris seul plus loin.

**« La petite X », « La jeune X », « Le couple X » (P2-1204).** En casse ordinaire, le mot à capitale est masqué et repris (« petit » et
« jeune » derrière un déterminant seulement). **Coût** : un nom commun écrit avec une majuscule et absent des listes fermées est masqué
aussi (« La petite Pièce ») : 48 témoins masqués sur 83 (3 avant) sur un vocabulaire qui n'a pas servi à écrire la règle. **Restent en
clair** : la même tournure tout en capitales ou en minuscules, et un nom égal à une commune, à un mot des listes, ou terminé en « -ée »,
« -euse », « -ible », « -able », « -ique », « -ive ».

**Nom derrière une fonction abrégée (P2-1153).** « IDE benali informée », « vu avec l'AS BRELARD » : le mot est masqué si un indice de personne
l'entoure, et n'est jamais appris. **Restent en clair** : 112 noms sur 200 lignes écrites à l'aveugle (178 avant). **Masqués à tort** : 11 témoins
sur 200 (0 avant).
Une commune derrière « transmis à IDE » est masquée comme un nom.

**Nom derrière un numéro de chambre ou de lit (P2-1177).** « Ch 7 Chevalier : selles », « lit 4 Drouvier agité » : le mot à
majuscule écrit derrière le numéro est masqué s'il est suivi d'un indice (« : », virgule, tiret détaché, fin de ligne, verbe,
état, « RAS »). **Restent en clair** : toute ligne écrite tout en minuscules ou tout en capitales ; un nom suivi d'autre chose
(« Ch 7 Chevalier hier soir ») ; un patient homonyme d'un mot du soin ou d'une étiquette de formulaire ; un patronyme qui est
aussi une commune, seul en fin de ligne (« Ch 7 Roux. ») ; un numéro sans « ch », « chambre » ou « lit » devant, sauf trois
chiffres en tête de ligne suivis de « : ». **Masqué à tort** : un mot à majuscule qui n'est pas un nom et qui porte le même
indice (« Ch 3 Siphon bouché » sort `Ch 3 [NOM_1] bouché` ; « Ch 34 Pyrexie » n'est plus masqué, rejoué le 26 décembre 2026) ; en minuscules après le numéro, il reste lisible. La restauration rend le
texte exact.

**Nom derrière une heure de relève (P2-1610).** « relève 21h : Zelgof dort », « 16h Zelgof fébrile » : le nom est masqué si
l'heure suit « relève » ou ouvre la ligne (puce admise, ou après un point) et si un mot le suit que la chambre reconnaît
(verbe, état, participe, « RAS »). **Restent en clair** : « 16h Zelgof » seul, « 16h Zelgof : » suivi d'autre chose, les suites
« chute », « douleur », « à revoir » (83 et 70 sur 200 dans la mesure P2-1601, 184 et 139 avant), une heure au milieu d'une
phrase (« De 8h à 16h Zelgof dort »), une ligne tout en minuscules, et les suites qui disent le sort d'un évènement
(« annulé », « reporté », « présent », « a lieu »), même quand le mot est un nom. **Masqué à tort** : un mot d'agenda absent
des listes du soin devant un verbe ou un participe d'un autre sens (« 14h Scrabble continue » sort `14h [NOM_1] continue`).

**« chute », « douleur », « à revoir » derrière la chambre (P2-1611).** « Ch 6 Zelgof chute » est masqué (mesure P2-1601 :
83 et 70 noms sur 200 en clair avant, 0 et 9 après). **Masqué à tort** : un mot à majuscule absent des listes du soin,
devant ces suites (« Ch 3 Barrière à revoir ») ; sur 50 mots de matériel, de soin et de médicaments écrits avant la règle,
16 le sont, les mêmes que `main` masque devant « dort ».

**Prénom en minuscules devant un nom à capitale (P2-1182).** « La toilette de josette Brelard » : le prénom et le nom sont
masqués quand le prénom est dans la liste écrite à la main ou compte au moins 500 naissances à l'Insee. **Restent en clair** :
un prénom qui est aussi un mot courant (« pierre », « violette », « olivier », « claire », « constant »), un prénom plus rare,
un patronyme qui est aussi une grande commune, un temps ou un sigle, un nom coupé par une fin de ligne. Le patronyme lu ainsi **n'est pas appris** par le dossier :
repris seul dans une autre pièce, il reste en clair. Sur 200 lignes
fabriquées (prénoms tirés selon les effectifs de l'Insee) : 11 gardent le prénom ou le nom en clair (200 avant). **Masqué à
tort** : un mot courant absent de la liste, homonyme d'un prénom, devant un mot à majuscule ; un mot à majuscule qui suit un prénom sans point (« merci sylvie Doliprane »). La restauration rend le texte
exact.

**Prénom en capitales derrière une fonction du soin (P2-1199).** « L'IDE JOSIANE », « LA PSYCHOLOGUE DANIELLE » : le prénom est
masqué derrière « IDE », « AIDE-SOIGNANT(E) », « INFIRMIER », « INFIRMIÈRE », « L'AS », « ASH », « AMP », « AES »,
« ÉDUCATEUR », « ÉDUCATRICE », « PSYCHOLOGUE », s'il compte au moins 100 naissances à l'Insee, sur une ligne tout en capitales.
**Restent en clair** : un prénom qui est aussi un mot courant (« ROSE », « CLAIRE », « REINE », « PRUDENCE »), un prénom plus
rare, « AS » sans article, un prénom derrière une particule (« L'IDE DE MALVAUX JOSIANE ») ou derrière un nom (« L'INFIRMIÈRE
BRELARD JOSIANE »). Sur 200 lignes fabriquées : 4 prénoms en clair (41 avant). Le prénom lu ainsi n'est pas appris par le dossier.

**Prénom seul dans un texte tout en minuscules (P2-1167).** Dans un texte sans aucune majuscule, un prénom d'au moins 1 000
naissances à l'Insee est masqué. Un prénom qui est aussi un mot courant ou une commune (« rose », « marie », « leon ») ne l'est que
derrière un verbe ou un mot de liaison (« de » excepté). **Restent en clair** : les prénoms plus rares, les mois, jours et fêtes (« avril »,
« noël »), un homographe en tête de phrase (« francois a manqué le transport »). Sur 300 phrases écrites à l'aveugle : 26
prénoms en clair (218 avant). **Masqué à tort** : un mot courant absent de la liste, homonyme d'un prénom. Le dossier n'apprend
rien de cette lecture.

**« Nom I. : » en tête de ligne (P2-1178).** « Quorvaux J. : pansement fait » est masqué. **Restent en clair** : sans point (« Quorvaux J : »),
sans deux-points (« Quorvaux J. refuse »), et le nom repris seul plus loin.
La date (« 12/03 ») et l’heure espacée (« 08 h 00 ») ouvrent la ligne comme l’heure collée (P2-1247) ; une date derrière un
chiffre et une espace (« Secteur 2 12/03 ») aussi.

**Numéros d'une personne soignée (P2-1174).** « Numéro de séjour », « n° de venue », « d'ordonnance »… suivis d'au moins cinq chiffres sont
masqués, en prose, en colonne et en clé JSON. **Restent en clair** : les libellés abrégés (« N° séj. ») ou suivis d'un qualificatif.

**« M. JEAN X DORT. » (P2-1207).** En capitales, X est repris, seul, dans le texte et les pièces suivantes quand il suit un prénom connu et précède un verbe ou « EST », « A », « CE »… **Restent en clair** : un patronyme qui est aussi un verbe, un mot courant ou un mot du soin (« M. JEAN CHUTE DORT. »), la reprise en minuscules et « M. JEAN X » suivi d’un second nom de famille. Depuis P2-1246, X est repris aussi quand le verbe est suivi d’un « à » (« M. JEAN X DORT À LA CHAMBRE. »). Le verbe de ces phrases reste masqué quand il revient dans la pièce suivante (« X DORT. »), comme avant. Un mot hors de la liste du soin écrit à cette place (« M. SIMON CAMION EST LÀ. ») est pris pour un nom et masqué aux pièces suivantes.

**« X J. : », puis X seul (P2-1208).** Derrière un nom suivi de son initiale en tête de ligne, X est repris, avec sa capitale ou en capitales, dans le texte et les pièces suivantes. **Restent en clair** : la reprise en minuscules, un prénom connu, un patronyme qui est aussi un mot courant ou un verbe, et la forme « Nom Prénom J. ». **Coût** : un mot ordinaire écrit à cette place (« Budget B. : ») est pris pour un nom et masqué partout ensuite ; sur 226 mots d’un témoin sans donnée écrits ainsi, 104. Les mots qui portent couramment une lettre (« Annexe », « Salle », « Feuille ») sont écartés par une liste fermée, donc incomplète.

**Deux lignes de rôle qui se suivent (P2-1225).** « Tuteur : Malvaux » puis « Médecin : Quorvaux » : les deux noms sont masqués. **Reste en
clair** : une seule ligne de rôle sans autre preuve de formulaire. **Coût** : une valeur ordinaire à majuscule est masquée (« Responsable :
Achats »), 91 sur 490 dans `bench/generate_corpus_roles.py --seed 42`.

**Rang tronqué d'un tableau (P2-1216).** Un nom resté seul sur sa ligne entre deux rangs fait refuser le tableau. À la fin du tableau, il est
masqué ; un mot ordinaire à cette place (« Gants ») l'est aussi. **Restent en clair** à la toute fin : « J. Quorvaux », « Quorvaux 12 ».

**Vocabulaire courant (décision 318).** Derrière « née », « la famille », « la salariée », « La petite »…, un mot de
`vocabulaire_courant.dart` reste lisible. Les taux de masquage à tort donnés plus haut pour P2-1172, P2-1173, P2-1204 et P2-1231 datent
d'avant cette liste. **Reste masqué à tort** : un mot ordinaire qui est aussi un nom de famille (« modeste », « lucide »), ou absent de la
liste.
Un accord (« s », « e ») d'un mot de la liste ne rend pas lisible un nom de l'Insee (« Chèze », « Gardère », P2-1251).

**Badge et poste interne (P2-1240).** « Badge : 4512 » est masqué. Un numéro de poste interne (« poste interne 214 ») reste lisible.

**« | Nom | X | » (P2-1236).** Un rang de deux cellules dont la première est « Nom » ou « Manager » est lu. **Masqué à tort** : un titre de colonne
absent de la liste fermée (« | Nom | Kubernetes | »).

**Titre de fonction (P2-1238).** « Mme la Présidente Quorvaux » : le nom est masqué. **Reste en clair** : un nom à particule (« M. le Président
de Montrévault »).

**« Bonjour Zelgof, » (P2-1725).** « Bonjour » ou « Bonsoir » qui ouvre le texte, un mot à capitale et une virgule : le
mot est masqué. **Restent en clair** : un patronyme homonyme d’un mot courant ou d’une commune (« Fontaine », « Boyer »,
« Roche »), sauf « Roux » et « Blanc » ; un nom en capitales ; la salutation plus bas dans le texte ; la salutation sans
virgule. **Masqué à tort** : ce qui n’est dans aucune liste (« Bonjour Bienvenue, »). Le dossier n’apprend pas ce nom.

**Civilité en minuscules ou « DR » (P2-1721).** « dr », « dr. », « DR », « pr », « mlle », « mme », « mr » et « m. » devant
un mot à capitale masquent ce mot ; la civilité reste lisible. **Restent en clair** : un patronyme homonyme d'une commune ou
d'un mot courant (« mme Dole », « dr Garde »), sauf « Roux » et « Blanc » ; un nom coupé de la civilité par un saut de
ligne. **Masqués à tort** : ce qui n'est dans aucune liste derrière « pr » (« pour ») ou « DR » (« rdv pr Doliprane »).
Depuis P2-1769, le dossier apprend le nom derrière « dr », « DR », « mlle », « mme » et « mr », et le reprend avec sa
capitale seulement. « dr » et « DR » n'apprennent que derrière « par », « avec », « au », « du », « le », « voir »,
« appeler » ou en tête de phrase (« droit », « direction régionale »). Derrière « pr » et « m. », il ne l'apprend pas : écrit seul dans le document suivant, le nom reste en
clair. **Coût** : un mot masqué à tort à la présentation (56 sur 102 mots hors liste, mesure P2-1747) l'est désormais aussi
dans les pièces suivantes du dossier.

**« Visa : », « Signature : », « À : », « De : » (P2-1235).** « Visa : A. du Plessac » est masqué. **Reste en clair** : un second libellé sur la même
ligne. **Masqué à tort** : « De : A. Prévoir un envoi ».

**Patronyme seul derrière « que » ou une virgule (P2-1265).** « On note que Quorvaux refuse » et « Ce matin, Quorvaux dort »
sont masqués devant une **liste fermée** de verbes de personne. Devant tout autre verbe (« demande », « sonne », « marche »,
« semble »), le nom reste en clair : sur 200 phrases de soin écrites à l'aveugle, 114 noms restent en clair (171 avant).
Lire tout verbe conjugué en aurait laissé 29, mais masquait 93 témoins sur 200 (noms de produits, de logiciels) : écarté.
Un produit absent du vocabulaire courant qui « refuse » ou « chute » est masqué à tort (4 témoins sur 200).

**« NOM (Prénom) » et « Prénom (NOM) » (P2-1292).** « Quorvaux (Karim) » et « Karim (Quorvaux) » sont masqués, et le
patronyme est repris seul dans le même texte et le dossier. Un **prénom connu** (listes d'Écluse ou de l'Insee) est exigé
d'un côté : « Quorvaux (Priyan) », prénom absent des listes, **reste en clair**. Restent aussi en clair : un patronyme qui
est un mot du vocabulaire courant, trois capitales au plus (« LUC (Karim) »), derrière « Prénom » un patronyme qui est une
grande commune (« Karim (Besançon) »), une parenthèse qui porte autre chose (« Quorvaux (Karim, IDE) »). **Masqué à tort** :
une chose dont le nom n'est ni du vocabulaire courant ni une chose connue, devant un prénom (« Salle (Karim) »,
« Seresta (Teva) » quand le laboratoire se lit comme un prénom) — 2 témoins sur 200 en fabrication.

**Numéros de procédure et de dossier (P2-1239, P2-1176).** « RG 24/8394 », « Toque S2389 », « Dossier D40169 », « numéro de tutelle : 445566 » sont
masqués. **Restent en clair** : une référence de moins de quatre chiffres, « police » sans « n° », « : » ni lettres, un libellé abrégé ou hors
liste. **Masqué à tort** : un numéro technique écrit ainsi (sinistre ou prêt de matériel, projet).

**Numéros du médico-social (P2-1268).** « Allocataire CAF : 8096244 A », « N° d’allocataire 7174648K », « Réf. MDPH : 286047 », « N° MDPH »,
« Dossier MDPH n° », « projet personnalisé n° 2026-156-D » sont masqués. **Restent en clair** : moins de trois chiffres, une année seule
(« Dossier MDPH 2026 »), « MDPH » ou « projet » sans « réf. », « n° », « numéro » ni « dossier », une demande d’ACTP sans libellé
listé, une valeur à la ligne suivante. **Masqué à tort** : un autre nombre de cinq à neuf chiffres écrit juste derrière « allocataire ».

**Signature avec « prénom.nom@ » (P2-1330, F1).** Quand le texte porte une adresse `a.b@…`, les deux parties écrites côte à côte avec
une majuscule (« Dorlan ZANNIER », « ZANNIER, Dorlan », « Zannier⏎Dorlan ») ou derrière une initiale sont masquées, si l'une est un
prénom connu ou si une seule des deux est tout en capitales. **Restent en clair** : « Dorlan Zannier » en casse ordinaire ou tout en
capitales avec un prénom absent des listes, un prénom et un nom éloignés l'un de l'autre, une adresse sans point ni souligné
(« dzannier@ »), un nom en plusieurs mots (« Le Goff »). Sur 400 signatures inventées à prénoms tirés au hasard dans le fichier de
l'Insee : 178 noms de famille en clair avant, 93 après (`agent/specs/P2-1326.md`). **Masqué à tort** : une adresse de service dont
l'une des parties est un prénom et manque à la liste des mots de service (« Claire Fontaine » avec `claire.fontaine@`).

**Signature en capitales sans courriel (P2-1346, F2).** Une ligne seule « PRÉNOM NOM » ou « MAÎTRE PRÉNOM NOM », ou « NOM » au-dessus
d'un prénom, est masquée quand elle ouvre un bloc et qu'un téléphone ou une adresse suit dans les quatre lignes. **Restent en
clair** : un prénom absent des listes sans « MAÎTRE » ni ligne de fonction sous le nom ; le même en tête
de document, où rien ne le distingue d'un titre (« TABLEAU NUTRITION ») ; un nom qui est aussi un mot courant dans la
forme « NOM⏎Prénom » ; « PRÉNOM NOM » sous une autre ligne non close (un nom de service) ; les noms en trois mots. Sur 400 blocs
inventés à prénoms pour moitié tirés au hasard dans le fichier de l'Insee : 246 noms de famille en clair avant, 3 après.
**Masqué à tort** : une raison sociale de deux mots en capitales qui commence par un prénom, ou faite de deux mots absents des
listes suivis d'une ligne de texte (« LEROY MERLIN ») ; sur 976 mots d'enseigne des mêmes essais, 21 de plus qu'avant
(le moteur en masquait déjà 428).

**Prénom hors des listes près d'un nom (P2-1437).** « NOM⏎Prénom » ou « Prénom⏎NOM » en signature : le prénom est masqué quand le
nom l'est déjà ; les deux le sont quand un téléphone suit aussitôt. Sur `Ecluse.redact`, 200 blocs inventés « NOM⏎Prénom » : 39 pas
entièrement masqués avant, 7 après. **Restent en clair** : les deux mots inconnus au-dessus d'une adresse seule ; un prénom ou un nom
qui est aussi un mot courant, un mot de service ou une grande commune ; « Prénom⏎NOM » dont le prénom est tout en capitales.
**Masqué à tort** (restaurable) : deux mots inconnus, l'un en capitales, sur deux lignes juste au-dessus d'un téléphone (une enseigne
de fantaisie).

**Troisième mot d'un nom en capitales (P2-1376).** Sur une ligne faite de trois mots en capitales dont les deux premiers
sont déjà masqués, le troisième l'est aussi. **Restent en clair** : un troisième mot de trois lettres ou moins, fini par « É »
(« ANDRÉ »), ou présent dans les listes de mots courants, de métiers ou de mentions (500 patronymes de l'Insee tirés au
hasard : aucun écarté) ; une ligne dont les deux premiers mots ne sont pas lus. **Masqué à tort** : un mot ordinaire absent de
ces listes écrit après un nom (« PAUL MARTIN CARDIOLOGIE ») ; sur 58 mots choisis après le gel de la liste, 19 sont masqués
(0 avant).

**Reprise du nom prouvé (P2-1348).** Un nom prouvé par « prénom.nom@ » est aussi masqué là où le même texte le reprend avec sa
majuscule (« Merci à Zavrillec. »). **Restent en clair** : la reprise d'un nom qui est aussi un mot courant, sauf si une autre règle la lit,
une reprise en minuscules, et toute reprise d'un nom prouvé autrement que par l'adresse. Sur 400 courriels inventés : 112 reprises
en clair avant, 1 après ; 200 témoins à adresses de service, aucun caractère masqué de plus.

**Initiale collée au nom (P2-1436).** « SZorbel » seul sur sa ligne est masqué quand le texte écrit aussi un mot à la même
initiale suivi de ce nom (« Sophie Zorbel »), ou une adresse « s.zorbel@ » ou « szorbel@ ». **Reste en clair** hors des règles
plus anciennes : sans l'une de ces deux preuves, ou avec d'autres mots sur la même ligne.

### Nom à particule ou « Prénom NOM » seul sur sa ligne (P2-1361, décision 336)

Une ligne seule « Prénom de la NOM » ou « Prénom NOM » est masquée quand elle ouvre un bloc et
qu'un téléphone, une adresse, un courriel ou une date de naissance suit dans les quatre lignes.
Mesure sur `Ecluse.redact`, 200 blocs inventés : 43 pas entièrement masqués avant, 9 après.

- Restent en clair : un prénom absent des listes en capitales (« SOANIG DIALLO »), même à particule ; deux mots
  tout en capitales sans particule, hors des formes de la signature (P2-1346) ; la même ligne sans
  coordonnées ni naissance dessous.

**Prénom rare en casse de titre (P2-1466).** « Prénom Nom » seul sur sa ligne, ouvrant un bloc, est aussi masqué quand le
prénom a de 5 à 19 naissances à l'Insee (sous le seuil des listes) : au-dessus d'un téléphone, derrière un tiret, ou en fin de
texte. Sur `Ecluse.redact`, 200 signatures inventées (graine 1466, prénoms tirés du fichier hors des listes) : 76 pas
entièrement masquées avant, 0 après, à chacune des trois places. **Restent en clair** : un prénom absent du fichier (moins de
5 naissances, ou inventé) ; un prénom qui est aussi un mot courant ; au milieu d'un paragraphe ; au-dessus d'un courriel ou
d'une adresse seuls ; « Prénom Nom - Fonction ». **Masqué à tort** : deux mots dont le premier est un prénom rare, aux mêmes
places : 3 blocs de plus sur 194 fins de message neuves, aucun sur 184 enseignes neuves.
- Masqué à tort (restaurable) : une enseigne ou un titre qui commence par un prénom, avec particule,
  au-dessus de coordonnées (« PIERRE DE TAILLE »).

### Initiales d'une personne (P2-1360, décision 336)

« O.L.G. = salariée » n'est masqué que si les lettres sont, dans l'ordre, les initiales d'un nom
d'au moins deux mots déjà lu dans le texte ou dans le dossier (« NOM Prénom » est aussi lu à
l'endroit). Mesure sur `Ecluse.redact`, 200 textes synthétiques : 472 jeux d'initiales sur 487 en
clair avant, 5 après.

- Restent en clair : des initiales sans point (« OLG ») ou d'une seule lettre, de quatre lettres ou
  plus (« O.V.D.B. »), et celles d'une personne que rien ne nomme ou nommée par son seul nom de
  famille (« M. Durand »).
- Masqués à tort (restaurables) : un sigle qui a les lettres d'une personne nommée (« C.V. » dans le
  CV de « Claire Vidal », « R.H. » à côté de « Rachid Hamel »).

**Mot de tête devant un prénom (P2-1432).** Cinquante et un mots qui ne sont ni une clé des fichiers de
l'Insee ni une partie d'une clé (« Ajoute », « Contacte », « Aussi », « Parmi »…) restent lisibles devant un
prénom. La liste est fermée : un autre verbe ou adverbe est encore masqué avec le nom. Les 33 mots de la
mesure P2-1383 qui sont aussi des noms de l'Insee (« Pour », « Appelle », « Note »…) restent masqués, de
même que « Si », « Mets » et « Et », qui composent des noms (« Si Ahmed », « De Mets »). Une personne dont
le nom serait un de ces 51 mots, absent de l'Insee, et écrit devant son prénom, garderait ce nom en clair.

### « P. Nom » sous un en-tête de rôle d'un tableau sans colonne « Nom » (P2-1399, décision 339)

Sous « Juriste », « Avocat », « Gestionnaire », « Collaborateur », « Référent », « Responsable », « Rédacteur », « Chargé de
dossier », « Suivi par » et les autres libellés de rôle ou de proche, une cellule faite d'**une initiale pointée et d'un
nom** (« P. Nom », « J.-P. de Nom ») est masquée, même sans colonne « Nom ». Mesure (`Ecluse.redact`, 200 tableaux de trois
lignes, 600 noms inventés, quatre formes) : 535 en clair avant, 0 après ; 200 tableaux sans personne inchangés.
**Coût** : « E. Coli » placé sous un tel en-tête serait masqué (sous « Germe » ou « Molécule », il reste lisible).
**Pas couvert** : un en-tête hors de la liste, un nom sans initiale sous ces en-têtes, deux personnes dans une cellule.

## Troisième mot d'une ligne en capitales (P2-1421, partiel)

Quinze mots de transmission absents des fichiers de l'Insee restent lisibles derrière les deux noms. « REFUS », « DECES »,
« SOMMEIL », « BAIN » ou « SALON » y sont portés comme patronymes : ils restent masqués. Sur 152 mots écrits sans relire
la liste, 26 sont dans ces fichiers (17 %) : la cible de 5 % n'est pas atteignable par une liste.
## « J. Nom » avec son métier, et « Appelant : » (P2-1400)

« J. Nom » seul sur sa ligne est masqué quand un métier d'une liste fermée le suit, et derrière « Appelant : »,
« Appelante : » ou « Rédigé par : ». **Restent en clair** : au milieu d'une phrase (« Bonne journée. J. Nom »), derrière un
tiret sans métier (« — J. Nom »), suivi d'un métier absent de la liste, et un patronyme qui est aussi un mot courant ou
une grande commune. **Masqué à tort** : un sigle inconnu des listes, précédé d'une initiale et suivi d'un métier.

### « Réf. » sous « c/ Nom » (P2-1375, décision 337)

« REF » est au fichier des prénoms de l'Insee : « Réf. » au début d'une ligne était masqué comme un nom. Il reste lisible
dans un seul cas, accordé par le mainteneur : écrit avec son accent et son point, au début de la ligne qui suit
immédiatement « c/ Nom », un chiffre venant juste après le point (espaces permises). **Restent masqués** : « Réf » sans
point, « Ref. », « RÉF. », « Réf. : 24 », « Réf. n° 45 », « Réf. » suivi d'un mot, « Réf. » sous « M. Nom » ou ailleurs.

## « Prénom Nom - Métier » à prénom rare (P2-1480)

Aux places de P2-1466 (au-dessus d'un téléphone, derrière un tiret, en fin de texte), la ligne « Prénom Nom - Métier »
est lue et seul le nom est masqué. Le métier vient d'une **liste fermée** (soin, social, encadrement) : « Famata
Drizorba - Chargée de mission » reste en clair. Sur les 200 fins de message de P2-1446 suivies d'un métier (dont une
partie commence exprès par un mot qui est aussi un prénom rare), 8 de plus sont masquées (63 → 71).

## « Prénom Nom et Prénom Nom » à prénoms rares (P2-1481)

Aux places de P2-1466, les deux noms sont lus quand les **deux** prénoms sont au fichier des prénoms. Si l'un d'eux n'y
est pas, la ligne n'est pas lue et le prénom rare de l'autre part en clair. Trois personnes sur une ligne, « & » et « / »
ne sont pas lus.

## Courriel seul sous un prénom rare (P2-1482)

Un courriel dans les quatre lignes du bloc prouve un « Prénom Nom » à prénom rare, comme un téléphone. Une adresse
postale ne suffit pas pour un prénom rare. Sur les 200 fins de message de P2-1446 placées au-dessus d'un courriel
(dont une partie commence exprès par un mot qui est aussi un prénom rare), 9 de plus sont masquées (63 → 72).

## Signature en minuscules après « Cordialement, » (P2-1508)

La ligne de deux mots en minuscules qui suit « Cordialement », « Bien cordialement » ou « Très cordialement » et
**termine le message** est lue comme un nom si aucun des deux mots n'est courant et si le second peut être un nom. Sur les
200 signataires inventés et étrangers de P2-1483, 18 restent en clair (tous inventés : le second mot ressemble à un
verbe ou à un participe). Sur les 200 fins ordinaires, 18 sont masquées (« roman policier », « bon courage »). Ne sont
pas lus : une autre formule (« Bien à vous »), des coordonnées sous la signature, un seul mot, trois mots.

### Civilité, mot de tête en minuscules, puis le nom (P2-1497)

« Mme appelle Zorbavel » masque maintenant le nom, en plus du mot (déjà masqué pour 75 des 100 mots mesurés). La liste
des cent mots de tête est **fermée** (P2-1476) : un autre mot en minuscules entre la civilité et le nom (« Mme téléphonera
Zorbavel ») laisse toujours le nom en clair, comme une civilité en minuscules (« mme appelle Zorbavel »), « Me », et un
nom à la ligne suivante. Un nom qui est aussi un mot courant de l'application reste en clair. **Masqué à tort** : un mot à
majuscule qui ne nomme personne derrière cette forme (« Mme envoie Doliprane »).

**Liste à tabulations exportée en PDF (P2-1493, P2-1511).** La valeur commence à un taquet, souvent à moins d'une
hauteur de texte du nom. Depuis P2-1511 la colonne se prouve aussi par **l'alignement** : au moins trois lignes d'une même
liste reprennent à la même abscisse, derrière des blancs inégaux dont un d'au moins 0,7 hauteur, avec au plus quatre
valeurs par ligne. Sur 40 documents inventés « Nom, tabulation, Heures », 224 noms sur 240 étaient en clair, 0 après
(216 puis 0 à une autre graine). Sur 120 documents d'autres formes (une à dix rangées, deux ou trois colonnes, valeurs en
mots) : **68 noms restent en clair** (315 avant), tous dans des documents qui portent `colonnes_douteuses`. **Ne sont pas
prouvées** : une liste de deux lignes, une liste sans aucun blanc net, une rangée aux espaces doublées, une ligne de plus
de quatre valeurs. Un document de ce genre peut ne porter aucun avertissement. Mesuré avec LibreOffice seulement ; aucun
PDF produit par Word n'a été essayé.

**Réponse structurée (P2-1516).** La restauration remplace du texte brut : elle n'échappe rien. Une réponse qui était,
en entier, un objet ou un tableau JSON valide et ne l'est plus est signalée par `restoreAvecRapport` (démo et sas :
champ `reponseJsonInvalide`). **Ne sont pas signalés** : un JSON entouré d'un bloc ``` ou de prose, un CSV ou un HTML
cassés, et un JSON resté valide mais dont la valeur est altérée (`\n` lu comme un saut de ligne). Le mod `ecluse-sas`
ne lit pas encore ce champ.

## FINESS, ADELI, SIREN, SIRET ponctués (P2-1542)

Écrits avec des points, des traits d'union, des barres ou « espace, tiret, espace », ces numéros sont masqués derrière
leur sigle (même ligne, ligne précédente, collé, parenthèses) et sous une colonne qui porte le sigle, **à clé de Luhn
juste seulement**.

**Restent en clair** : les mêmes écritures sans sigle ; à clé fausse ; derrière un autre libellé (« RCS », « n°
d'établissement ») ; sous une colonne d'un tableau à virgules ; une cellule qui porte autre chose que le numéro.

## « Prénom⏎Nom » en signature, prénom rare (P2-1549)

Juste sous une formule de clôture (« Cordialement », « Bien à vous »…), deux lignes d'un mot à majuscule chacune sont
masquées, sauf mot courant, sigle, statut ou mot de structure. Aucune liste de prénoms ne le prouve : deux noms communs
posés ainsi le sont aussi.

**Restent en clair** : la même signature sous « -- », en tête de message ou en fin de texte sans formule (200 sur 200,
mesure P2-1522) ; en minuscules ; un nom de famille qui est aussi un mot courant.

## « espace, tiret, espace » entre les groupes (P2-1540)

Un NIR ou un IBAN FR écrit « 1 - 85 - 05… » (trait d'union ou tiret demi-cadratin, deux tirets au moins) est lu comme
avec des espaces. Derrière « NIR », « IBAN », « RPPS » ou « ADELI », la même écriture est masquée aussi.

**Restent en clair** : un RPPS écrit ainsi **sans libellé** (la clé de Luhn prendrait une plage de nombres sur dix : 16
masquées à tort sur 200) ; un numéro coupé par un seul tiret espacé, sans libellé ; le tiret cadratin.

## Prénom hors liste et nom en « M’ » ou « N’ » (P2-1586)

« Mathéo N’Zorel » est masqué quand le patronyme s'élide devant une **consonne**, en casse de titre ou en capitales.

**Restent en clair** : la paire prise dans une suite de prénoms (« Nadia Mathéo N’Zorel ») ou coupée par une tabulation,
pour ne pas évincer la lecture qui apprend le nom au dossier ; devant une voyelle ou un h (« Mathéo N’Aït »), l'écriture se confond avec « me » et « ne » élidés ;
le nom seul, sans civilité ; « N’Zorel Mathéo », nom puis prénom. « M’Sieur » et « M’Dame » ne sont pas lus comme des noms.

**NIR épelé ou par paires (P2-1541).** Derrière « NIR », « sécurité sociale », « N° SS » ou « n° d'assuré » (même
ligne ou ligne suivante), un NIR **dont le premier chiffre est 1 ou 2** est masqué, clé juste ou fausse, quand il est
écrit en groupes d'un ou deux caractères séparés par des blancs, un point ou un trait d'union. Un groupe plus long
(code postal, année) arrête la lecture (P2-1568). Sous une colonne « NIR » d'un tableau, la cellule entière ainsi écrite
est masquée de même.

**Restent en clair**, en tout ou en partie :

- derrière le libellé, à clé fausse, un premier chiffre 3 à 8 ; des paires ou des chiffres séparés par « espace, tiret, espace » ;
- derrière un autre libellé (« N° INSEE », « NIR n° », « NIR = ») ;
- sans libellé, à clé fausse : il ne se distingue pas d'une suite de numéros de téléphone ;
- sans libellé, par paires ou chiffre par chiffre, même à clé juste : avec des points ou des traits d'union entre les groupes ; avec un nombre juste devant
  ou juste derrière ; un NIR corse chiffre par chiffre séparé par des tabulations, des espaces insécables (U+00A0) ou des
  espaces doubles.


## Planning à tabulations : le code du premier jour peut être masqué (P2-1531, P2-1532, P2-1599)

Derrière un nom complet écrit dans une seule cellule, ou derrière un matricule à cinq chiffres, le code qui suit
(« Matin », « Soir ») peut être masqué avec lui, et repris sur les autres lignes. Rien n'est découvert, mais le
planning perd de l'information. Mesuré : 361 codes sur 4 444 sur trente plannings inventés (P2-1554). Quatre
corrections à partir de la ligne seule ont été refusées : elles découvraient des patronymes homonymes d'un code. Une
cinquième, plus étroite (`agent/specs/P2-1599.md` : 3 codes masqués au lieu de 361), laisserait lisible une personne
nommée « Matin » sous un en-tête de jour : le mainteneur l'a écartée le 28 décembre 2026. En attendant : « Prénom
Nom » sans matricule devant le premier jour, ou un CSV à point-virgule.

## Lettres de jours en tête d'un planning (P2-1598)

« L Ma Me J V S D », les sept lettres entières et dans l'ordre, séparées par des espaces ou des tabulations, reste
lisible : « Me » n'y est plus lu « Maître » devant des initiales. Coût : une personne désignée par ces seules
initiales au milieu de cette suite exacte serait lisible. Restent masqués à tort, comme avant : « Je Ve Sa » dans
« Lu Ma Me Je Ve Sa Di », « M M » dans « L M M J V S D », et l'en-tête suivi d'un point.

**Transmissions en style télégraphique (P2-1781).** Un nom sans civilité, sans prénom connu et sans verbe de personne (« Vorlinet : dort. », « Sonnette Vorlinet », « Pimou pas mangé ») part en clair : 75 mots de noms sur 114 dans soixante messages de nuit écrits à l’aveugle, 69 avec un dossier. Les surnoms ne sont presque jamais lus (22 sur 25 en clair).

## Mot de tête de transmission avant « Prénom Nom » (P2-1748, partiel)

Derrière « Vu », « Vue », « Revu », « Revue », « Reçu », « Reçue », « Appelé », « Appelée », « Rdv », « RDV »,
« Patient » et « Patiente », le patronyme est désormais repris à sa seconde mention. La première mention reste
masquée en entier, mot de tête compris : « Vu » est aussi un patronyme. Le patronyme reste **non appris**, donc
lisible s'il est seul, quand le mot de tête est tout en capitales (« VU »), quand le patronyme est aussi un prénom
ou un mot d'usage (« Petit », « Boulanger »), quand quatre mots se suivent, et derrière d'autres mots de tête. À l'inverse, un mot que
ces listes ignorent (« Vu Julie Zorglub. ») est repris, comme il l'est déjà sans mot de tête (« Julie Zorglub. »).

**Date de naissance sans étiquette (P2-1790).** « Mme Zorvor, 78 ans (12/03/48) » ou « Zorvor Julie 12/03/1948 » : la date part en clair, dans 19 formes sur 20. Elle n'est masquée que derrière une étiquette (« né le », « DDN », « Âge : ») ou dans une colonne de naissance.

**« Vve » et « fratrie » (P2-1774).** « Vve Pochet » et « la fratrie Delorgue » sont masqués. **Restent en clair** :
« chez les Delorgue » (non lu : trop souvent un groupe, « chez les Aînés »), et derrière « fratrie » un nom homonyme
d'un mot courant ou finissant en « -ée ». Derrière « Vve » comme derrière « fratrie », un mot courant, une réponse
de formulaire ou un sigle n'est pas lu : un nom homonyme (« Vve Aide ») ou un patronyme en capitales sans voyelle
reste en clair. **Masqué à tort** : un mot rare à capitale derrière ces deux indices (« Champagne Vve Clicquot »).

**« Naissance » sans « de » ni deux-points (P2-1794).** « Naissance;12/03/1951 » (aussi « | », tabulation, « , », « : »)
masque la date quand « Naissance » est à lui seul toute la case, en tête de ligne ou après un séparateur. **Restent en
clair** : « Naissance 12/03/1951 » sans séparateur, et une case « Naissance » précédée d'une puce (« - Naissance ; … »).
**Masqué à tort** : « naissance ; 12/03/2024 » dans une case, même quand la date n'est pas celle d'une personne ; et le mot
« Naissance » lui-même, lu comme un nom : c'est aussi un patronyme, et le rendre lisible le laissait partir (sonde).

**« 12b rue » (P2-1778).** La lettre minuscule **collée** au numéro (a à d, f) est lue. **Restent en clair** : la forme
espacée « 12 b rue » (« La 12 a passage » serait masqué), « 12e rue », et un type de voie hors de la liste de
`lettre_de_numero.dart`. La lecture n'ajoute que sur ce qui est encore en clair : l'adresse peut sortir en deux jetons
autour d'un nom.

**« De : Zelgof », un seul mot (P2-1775).** Masqué seulement si la même ligne porte une adresse de courriel, ou si les
deux lignes suivantes sont « Objet : » et « Date : » / « Envoyé : ». **Restent en clair** : toute autre disposition, un
patronyme homonyme d'un mot courant, d'une commune ou d'un mot de la liste fermée, un nom tout en capitales.
**Masqué à tort** : un mot rare hors de cette liste dans la même disposition.

## Signature en minuscules sous « merci » (P2-1779)

Deux mots en minuscules sur la ligne qui suit « merci », en fin de message (au plus une ligne ensuite), sont masqués
quand les deux peuvent être un nom. **Restent en clair** : un nom d'un seul mot, trois mots, ou une signature suivie de
deux lignes ; un nom homonyme d'un mot courant. **Masqués à tort** : deux mots rares qui ne nomment personne
(« superbe boulot » : 1 sur 60 suites essayées).

## Second numéro abrégé (P2-1839)

Derrière un numéro masqué, « / 35 » ou « ou 12 35 » est masqué aussi.

- Un numéro d'urgence écrit « … ou 15 » est masqué comme une fin de numéro.
- Restent en clair : « puis 35 », « , 35 », « - 35 », un chiffre seul, un
  troisième numéro abrégé, et la paire suivie d'un millier, d'une voie ou d'un
  mot en minuscules qui n'est pas une liaison (« h », « mg », « janvier »).

## Patronyme seul derrière un mot d'unité (P2-1850)

Derrière « unité », « service », « aile », « bâtiment », « pavillon »,
« secteur », un mot à capitale hors du vocabulaire courant est
masqué comme un nom : « l'unité Zorbel ». Restent lisibles les points
cardinaux, les jours, mois et fêtes, quelques étiquettes de formulaire (« Tél »,
« Date », « Chambre »…) et une liste fermée de spécialités et de fonctions. Un
patronyme qui est aussi un mois, une fête ou un mot de cette liste (« Avril »,
« Noël », « Bloc », « Cadre », « Ligne ») y reste donc en clair, comme avant cette
règle. « UHR » n'est pas
repris ici : la règle d'établissement le lit déjà.

- **Coût accepté** (décision 417) : un nom d'unité ou de bâtiment à nom propre
  (« unité Kalliope », une spécialité absente de la liste) est masqué aussi ; il revient à
  la restauration.
- Le mot n'est **pas** repris ailleurs : ni plus loin dans le texte, ni dans la
  pièce suivante d'un dossier. « … à l'unité Zorbel. Zorbel rappelle. » laisse
  le second « Zorbel » lisible s'il n'a pas d'autre indice.
- Restent en clair : un nom tout en capitales ou en minuscules (« unité
  ZORBEL »), au pluriel (« les unités Zorbel »), ou qui est aussi un mot
  courant (« service Boulanger »), « Da Silva », « N'Diaye », « J. Zorbel »,
  et un nom séparé du mot d'unité par une tabulation ou une ponctuation.
- Un mot d'unité écrit avec sa capitale n'est lu que derrière un déterminant
  (« l'Unité Zorbel ») : « Service Zorbel » en tête de ligne reste en clair, et
  « Service Prescripteur : » reste lisible.

## Type qualifié suivi de « de / du / des » et d'un nom (P2-1860)

« Clinique ophtalmologique de la Lanterne », « établissement de santé mentale du
Vallon » sont masqués. Un qualificatif d'une liste fermée est exigé, sauf pour
« pharmacie du / de la / des ». **Restent en clair** : un qualificatif hors
liste, le nom d'un lieu qui contient un prénom connu sans « Saint » devant
(« de la Marie Louise »), un nom en minuscules. **Masqués à tort** : un nom à
majuscule qui ne désigne aucun lieu (« la pharmacie des Urgences »).

**Autre moitié d'un nom double (P2-1865).** Après « M. Dorvik-Kermel dort. », « Vu Dorvik-Lemel » est masqué en entier :
la mention d'une moitié connue s'étend au mot à capitale relié par un trait d'union, sans rien apprendre de plus. Ne
s'étendent pas : un saint (« Saint-Dorvik »), une commune du référentiel, un jour, un mois, un mot de service. Coût : un
autre mot à capitale collé part avec le nom (« Dorvik-Pharmacie »). Un nom écrit en minuscules (« dorvik-lemel ») reste
en clair.

## Règles « qui remplacent » : union de lectures (P2-1884, P2-1752)

Une adresse ou un établissement collé à « Mme Talnedon » reste masqué en entier,
comme avant : rien n'est raccourci. Le `Dossier` apprend en plus le nom, repris
dans les pièces suivantes. **Restent en clair** dans ces pièces : le nom derrière
un « M » sans point suivi de « NOM, Prénom ». **Appris à tort**, comme le fait
déjà la même civilité hors d'une adresse : « Mme La Directrice », « Dr
Cardiologie » derrière une adresse font masquer « Directrice », « Cardiologie »
dans la suite du dossier. Coût : un texte où la règle joue est lu deux fois.

Dans un même texte aussi (P2-1893) : un nom à trait d'union resté en clair, dont une partie est connue, est masqué en
entier si chacune de ses parties à capitale peut être reprise seule (« Dorvik-Pharmacie » reste tel quel dans ce cas).

## « centre social Les Tilleuls », « maison de quartier La Ruche » (P2-1859)

« centre » ou « maison », suivis d'un qualificatif d'une liste fermée (social,
socioculturel, d’accueil, d’enfants, des adolescents, de quartier…), puis d'un
article à majuscule et d'un nom à majuscule : masqués comme établissement. Le
nom s'arrête devant une tabulation, une civilité, un prénom connu, un métier, un
rôle ou une étiquette de formulaire, dont tout libellé suivi de deux-points (le dernier mot d’un nom d’établissement devant « : » reste alors lisible). Restent en clair : un qualificatif hors
liste, un article en minuscules (« centre social la Ruche »). Restent masqués
avec l'établissement : un patronyme collé derrière son nom (« … Les Tilleuls
Zelgof attend »), que le dossier n'apprend alors pas. « maison des usagers La
Ruche » n'est pas lu par cette règle : il reste lu comme une personne.

## Listes « Mmes Prénom Nom, … » (P2-1832)

- Une personne « Prénom Nom » donne deux jetons (« Mmes [NOM_1] [NOM_2] »),
  un par mot.
- Prénom hors liste : le patronyme est masqué dans la liste mais n'est pas
  repris plus loin.
- Restent en clair, comme avant : « mmes » en minuscules, liste tout en
  capitales, « Mesdemoiselles », le cinquième nom d'une liste et les suivants.

## « wifi : tulipe-2024 », « Code porte 48B12 », « CAF 1234567 K » (P2-1885)

Derrière « wifi » et « : » ou « = », une valeur d'au moins six caractères à
chiffre ou à signe est un secret, **sur les seuls passages qu'aucune autre
lecture ne couvre** : un courriel, un téléphone ou un nom écrit là garde son
type. Un code de lieu peut porter une lettre A à D entre deux chiffres. « CAF »
suivi de sept chiffres et de leur lettre, ou « n° CAF » suivi de sept chiffres,
est un identifiant. **Restent en clair** : « wifi tulipe-2024 » sans « : », un
mot de passe en lettres seules ou de cinq caractères, la part d'un mot de passe
lue comme un nom, « Code porte 48 B 12 », « CAF 1234567 » sans lettre ni « n° ».
**Masqués à tort** : le nom d'un réseau à chiffres écrit « wifi : Livebox-4F2A »
(jamais restitué sans `restoreSecrets`), « CAF 1200000 F » (des francs).
