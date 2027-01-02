# Scénario de démonstration de 10 minutes (P2-1690)

Pour un rendez-vous avec une référente RGPD ou un décideur, devant un écran. La page se joue en deux gestes : « Vérifier
ce qui part », puis « Ouvrir la porte vers l'IA ». Les trois cartes « Chez vous », « Dans le sas » et « Vers l'IA » sont
l'une sous l'autre : la page défile. La demande et le bouton restent en bas de l'écran tant qu'on est dans les trois
cartes ; sous elles (réponse, réglages, exports), ils sortent de l'écran : remonter pour relancer.

Rejoué le 1er janvier 2027 dans un navigateur piloté par script à 1280 × 800 et 390 × 844, en réponse simulée, avec
des textes inventés (`agent/specs/P2-1787.md`). **Non rejoué** : à voix haute (les durées sont des estimations), avec une vraie IA, sur téléphone, dans un
autre navigateur, ni le contenu du dossier de preuve.

## Avant le rendez-vous

- Lancer la démo en réponse simulée (voir la section repliée ci-dessous). Ouvrir une fenêtre neuve : rien d'un essai
  précédent ne doit rester.
- Vérifier la pastille « Réponse simulée » en haut à droite.
- Avoir sur le bureau : le tableur d'exemple fourni avec la démo, et une image inventée.
- Avoir le courrier, la demande et le cas d'un risque prêts à coller ; au besoin, l'exemple du métier de la personne.
- Relire [les limites à dire et les questions d'une référente RGPD](QUESTIONS-RGPD.md), avec la liste des fichiers.

<details>
<summary>Pour les développeurs : lancer la démo, fichiers, provenance</summary>

Depuis `packages/ecluse_demo` : `ECLUSE_DEMO_REPETITION=1 dart run bin/serve.dart`, puis ouvrir
`http://127.0.0.1:8080`. Le tableur d'exemple est `exemples/classeur_exemple.xlsx` ; l'image peut être un fichier
`photo.png` de quelques octets. Déroulé repris de `agent/specs/P2-1656.md`, adapté à la page de `main` au
commit `c4dedb61`, rejoué sur `8e6d5c27`.

</details>

**Courrier** (inventé) :

```
Madame Ouandrine Quorvaux
12 rue Pasteur
39100 Dole

Objet : suivi à domicile

Madame,

Suite à votre appel, le Dr Bastien Zelgof passera chez vous mardi.
Votre numéro de sécurité sociale 2 38 03 39 198 123 88 figure au dossier.
Vous pouvez joindre le service au 06 39 98 41 27 ou à secretariat@example.org.
Votre voisine Tassvaux garde un double des clés.

Aurélie Brunet, infirmière coordinatrice
```

**Demande** :

```
Résume ce courrier pour Madame Quorvaux et prépare la réponse.
```

**Cas d'un risque** (inventé) :

```
Mme Lucie Martin, 78 ans, habite à Nantes, ancienne infirmière, suivie pour une maladie de Parkinson et un diabète. Son médecin traitant est le Dr Paul Giraud.
```

## D'autres exemples, selon le métier de la personne (P2-1801)

À coller à la place du courrier, avec la demande « Fais une synthèse claire de ce texte. » : cinq textes inventés,
rejoués par les routes de la page. Les étiquettes remplacent des noms et des établissements, pas le reste.

**Ne pas coller de transmissions en style télégraphique** (« Durand sonne », « Durand : dort ») : elles ne sont pas
protégées de façon fiable aujourd’hui (P2-1781 : sans liste des personnes du service, 70 mots de noms sur 114 restaient
lisibles).

### Feuille de présence (ressources humaines)

- **Compte attendu** : « 11 protégés » : les onze personnes, colonnes « Nom » et « Prénom » comprises.
- **Reste lisible, à dire** : l'intitulé de la formation et sa date.

```
Feuille de présence – Formation gestes et postures – 9 janvier
Nom	Prénom	Signature
AZOULAI	Myriam	
BRETONNEAU	Loïc	
DIALLO	Fatoumata	
SZYMCZAK	Piotr	
VAN DER HEYDE	Joris	
Formatrice : Clémence Aubertot
```

### Courriel d’arrivée (social)

- **Compte attendu** : « 7 protégés » : « M. Anselme Crouzillat » puis « M. Crouzillat » sont la même personne (« Personne 1 » et « Personne 1.2 ») ; le foyer est un « Établissement ».
- **Reste lisible, à dire** : « allergie aux fruits à coque » (une donnée de santé), « Son frère », « Coordinatrice ».

```
Objet : accueil de jour – arrivée de M. Anselme Crouzillat
Bonjour à tous,
Nous accueillons lundi M. Crouzillat, orienté par le foyer de vie des Aulnes.
Référente : Maëlys Jourdren. Remplaçant : Fabio Santangelo.
Attention allergie aux fruits à coque, voir protocole.
Son frère Lucien reste la personne à prévenir.
Cordialement
P. Vasseur-Holm
Coordinatrice
```

### Tableau de contentieux (juridique)

- **Compte attendu** : « 6 protégés » : les parties, les avocats et le référent.
- **Reste lisible, à dire** : les dates d'audience, les montants, « sans avocat », « prud'homaux ».

```
Service juridique – suivi des contentieux prud'homaux
Demandeur	Conseil adverse	Audience	Provision
Sabrina Koskas	Me Delorme-Faucher	12/03	8 000
T. Wieczorek	Me Abitbol	04/04	15 500
Jean-Baptiste d'Orval	sans avocat	22/05	3 200
Référent interne : Amandine Sechet.
```

### Visite de tutelle (juridique)

- **Compte attendu** : « 6 protégés » : le majeur protégé (repris par son prénom), sa résidence, l'infirmière, la nièce, le mandataire.
- **Reste lisible, à dire** : « Tutelle », la date de visite, « infirmière », « nièce », la somme de 600 euros.

```
Tutelle – compte rendu de visite
Majeur protégé : M. Gaspard Lemoigne, résidence Les Tilleuls Blancs.
Visite du 3 septembre en présence de l'infirmière, Mme Rakotomalala.
Gaspard va bien, demande un nouveau poste de radio et des chaussons.
Sa nièce Aline passe un dimanche sur deux.
À faire : requête au juge pour le déblocage de 600 euros.
Mandataire : H. Vanterpool
```

### Matinée d’un relais petite enfance

- **Compte attendu** : « 6 protégés » : les cinq personnes, et « Yamina » reconnue quand son prénom revient seul.
- **Reste lisible, à dire** : le métier (« Assistantes maternelles »), le jour et l'activité.

```
Relais petite enfance – matinée d'éveil du jeudi
Assistantes maternelles inscrites : Corinne Passelègue, Yamina Belkacem, Mme Trouvé, Rosa Pinheiro
Animatrice : Élodie Charvaz
Thème : transvasement et semoule.
Prévoir des bâches, Yamina apporte les bacs.
```

## Le déroulé (10 minutes)

En cas de retard, sauter dans cet ordre : le choix de l'IA (étape 7), le dossier de preuve (9), le tableur (6).

### 1. L'ouverture — 1 min

- **À l'écran** : « L'IA lit votre texte. Pas vos noms. », la carte « Chez vous » ; en faisant défiler, « Dans le sas »
  puis « Vers l'IA ». En bas, « Votre demande à l'IA » et le bouton « Vérifier ce qui part ». Sous les cartes : « Écluse
  réduit le risque, il ne l'annule pas. Un nom de famille seul peut passer, les images ne sont pas lues. Relisez
  toujours ce qui part. »
- **On montre** : les trois cartes, puis cette phrase.
- **On dit** : « D'abord ce que vous écrivez. Ensuite ce qui reste sur ce poste. Enfin ce que l'IA reçoit. Écluse
  réduit le risque, il ne l'annule pas. »

### 2. Coller — 1 min

- **Geste** : coller le courrier dans « Votre texte », puis la demande dans « Votre demande à l'IA ».
- **On dit** : « Un courrier de suivi, entièrement inventé. »

### 3. Vérifier ce qui part — 1 min 30

- **Geste** : « Vérifier ce qui part ».
- **À l'écran** : « Dans le sas » affiche « 7 protégés » et la liste de ce qui reste ici. « Vers l'IA » montre
  « Vérifiez avant d'ouvrir la porte », « Touchez un mot pour le masquer. Un nom masqué reste masqué. », « 7 éléments
  protégés : 3 noms, 1 adresse, 1 numéro de sécurité sociale, 1 téléphone, 1 courriel. Votre demande, comptée à part : 1 nom. »,
  puis le texte avec ses étiquettes (« Personne 1 », « Adresse 1 »…). Le bouton devient « Ouvrir la porte vers l'IA ».
- **On montre** : les étiquettes, puis « Tassvaux », qui n'en a pas.
- **On dit** : « Rien n'est encore parti. Lisons ensemble ce qui n'a pas d'étiquette. »

### 4. Corriger un raté — 1 min 30

- **Geste** : toucher « Tassvaux » dans le texte, puis « Masquer comme une personne ».
- **À l'écran** : « 8 protégés », 4 noms ; « Tassvaux » est devenu une étiquette.
- **On dit** : « Un nom sans « Madame » ni prénom peut passer. C'est pour cela qu'on relit. »

### 5. Ouvrir la porte, puis lire — 2 min

- **Geste** : « Ouvrir la porte vers l'IA ».
- **À l'écran** : la page descend sur « Votre réponse, avec les vrais noms ». En remontant : « Dans le sas » liste
  chaque valeur et son étiquette, « Vers l'IA » montre le texte parti.
- **On montre** : la réponse, puis les deux cartes. Si la personne le demande, « Voir ce que l'IA a écrit » : les
  étiquettes y ont la forme envoyée à l'IA, entre crochets.
- **On dit** : « L'IA n'a reçu que les étiquettes. Les noms reviennent ici, sur ce poste. La réponse est simulée : je
  ne la commente pas. »

### 6. Un tableur, puis une image — 1 min 30

- **Geste** : remettre la demande « Fais une synthèse claire de ce texte. », « Déposer un fichier » (le tableur),
  « Vérifier ce qui part », « Ouvrir la porte vers l'IA ». Puis « Déposer un fichier » (l'image).
- **À l'écran** : « Fichier chargé : relisez le texte avant de l'envoyer. », trois avertissements sous le dépôt, « 10
  protégés ». Pour l'image : « Ce fichier n'est pas parti. », « Rien n'a été envoyé à l'IA. », avec « Pourquoi » et
  « Ce que vous pouvez faire ».
- **On montre** : l'avertissement sur les feuilles masquées, puis le refus. Fermer le refus avec « Fermer ».
- **On dit** : « La page dit ce qu'elle n'a pas lu. Une photo de document est refusée, pas lue à moitié. »
- **On évite** : lire les trois avertissements en entier ; commenter les cartes restées du tableur après le refus (elles
  datent du fichier d'avant).

### 7. Qui répond ? — 30 s

- **Geste** : déplier « Réglages », plus bas, et descendre jusqu'à « Quelle IA répond ? ».
- **À l'écran** : « Quel que soit votre choix, les noms restent sur ce poste. », puis les IA que ce poste propose. En
  réponse simulée, une seule ligne : « Réponse simulée », « Pour essayer. Rien ne part sur Internet. ».
- **On dit** : « Vous choisissez l'IA, ou aucune pour essayer. »
- **On évite** : promettre que les noms restent toujours sur ce poste : un nom que la page n'a pas repéré part avec le
  texte, comme montré à l'étape 3.

### 8. Même sans nom — 45 s

- **Geste** : effacer tout le champ « Votre texte » (les avertissements du tableur partent avec), coller le cas d'un
  risque, « Vérifier ce qui part ».
- **À l'écran** : « Risque de ré-identification (estimation, pas une garantie) : moyen. » ; « 78 ans », « Nantes » et les
  maladies restent lisibles. Après « Ouvrir la porte vers l'IA », le détail s'affiche sous les cartes : indices et
  maladies restés visibles.
- **On dit** : « Sans les noms, on peut parfois encore reconnaître quelqu'un. Écluse le signale ; il ne le corrige pas
  tout seul. »
- **On évite** : présenter le nombre de personnes comme une mesure exacte : c'est une estimation.

### 9. La trace, et la suite — 15 s

- **Geste** : déplier « Exports et journal de la session », en bas de page.
- **À l'écran** : « Dossier de preuve » : une archive avec des comptes par type, sans les valeurs.
- **On dit** : « Une matière première pour votre analyse, pas une attestation. Sur quels documents, inventés,
  voulez-vous qu'on mesure ? »

## À éviter

- Un vrai document, une photo réelle, un nom de personne ou de structure connue.
- Un onglet ou un terminal qui montre une clé ou un fichier de réglages.
- **Un planning en PDF** : souvent refusé, et des matricules peuvent rester en clair.
- **Une liste de personnes en PDF** : des dates de naissance ont été mesurées en clair dans de telles listes.
- **Un planning Word ou Excel avec « Nom Prénom » dans une seule colonne** : le code du premier jour peut être masqué
  avec le nom.
- **Une liste « Personnes du service » prise d'un export à colonnes** : des mots ordinaires peuvent alors être
  masqués partout.
- Dire « conforme », « anonyme » ou « tout est masqué ».
