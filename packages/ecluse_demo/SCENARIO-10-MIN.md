# Scénario de démonstration de 10 minutes (P2-834, P2-1473)

Pour un rendez-vous avec une référente RGPD ou un décideur, devant un écran.
**Un seul déroulé** : cinq moments sur un courrier inventé collé dans la page
(coller, voir l'aperçu, corriger, envoyer, lire la réponse restaurée), puis un
fichier, un refus, le risque et la trace. Complète le parcours de 5 minutes de
[DEROULE.md](DEROULE.md) et le script parlé du [README](README.md).

Le déroulé et les compléments ont été rejoués le 27 décembre 2026
sur `main` (commit `3f17b3a3`), **mode répétition**, dans Chromium piloté par
script, à 1280 points de large. Données synthétiques seulement. Aucun nom de
prospect ni de structure : ne jamais en citer (au plus « entretien #N »).

**Ce que ce scénario ne prouve pas** : il n'a **pas été chronométré à voix haute**
(les durées sont des estimations) ; réponse simulée, jamais un vrai modèle ;
aucun fichier enregistré par Word ou Excel (seulement LibreOffice et des
générateurs de fichiers) ; les numéros des jetons changent d'un essai à
l'autre ; aucun téléphone, aucun autre navigateur.

## 1. Avant de commencer (la veille, puis 5 minutes avant)

1. La liste de vérification de [DEROULE.md](DEROULE.md) (§ « Liste de vérification »).
2. Lancer en mode répétition si vous n'avez pas de clé :
   `ECLUSE_DEMO_REPETITION=1 dart run bin/serve.dart` depuis `packages/ecluse_demo`,
   puis ouvrir `http://127.0.0.1:8080` en navigation privée.
   La ligne de démarrage doit dire :
   « formats lus : texte, PDF ; en option, activés ici : Word (.docx), Excel (.xlsx), LibreOffice (.odt, .ods), présentations (.pptx, .odp) ».
3. Page : « Référence chargée : prénoms INSEE, maladies rares, risque. » (sinon **ne
   pas montrer**), bandeau « MODE RÉPÉTITION — réponse simulée localement, ce n'est
   pas une IA », bouton « Vérifier ce qui part ».
4. **Mettre l'ordinateur et le navigateur en thème clair** : en thème sombre, le
   compte des éléments protégés et le motif d'un refus sont presque illisibles
   (mesure P2-1443).
5. **Préparer les fichiers sur le bureau**, avant d'arriver :

| Fichier | D'où il vient | Ce qu'il montre |
|---|---|---|
| `classeur_exemple.xlsx` (et `.ods` en complément) | versionnés dans `packages/ecluse_demo/exemples/` (générés par `tool/generer_classeur_exemple.dart`) | un tableau de deux personnes inventées ; une feuille masquée signalée ; un téléphone dont le zéro de tête est perdu |
| `photo.png` (image inventée, ou fichier vide renommé) | à fabriquer | le refus d'une image |
| `contrat.docx`, `contrat.pdf` (complément) | **à fabriquer** : charger « Contrat de travail », copier le texte dans LibreOffice Writer, enregistrer en `.docx`, exporter en PDF | le même document en deux formats de bureau |

## 2. Le déroulé

Durées estimées. Si vous êtes en retard, sautez dans l'ordre : l'export (8:30),
puis le risque (7:30), puis le tableur (5:45). **Gardez toujours** les cinq
moments et le refus.

| Min | Écran | Geste | Ce qu'on voit (rejoué) | Phrase clé |
|---|---|---|---|---|
| 0:00 | Page vide | Montrer le bandeau et l'encart « Ce qu'Écluse ne fait pas » | quatre limites : fuite résiduelle, communes et lieux isolés, images, restauration non mesurée avec un vrai modèle | « Écluse réduit le risque, il ne l'annule pas. Je commence par ce qu'il ne fait pas. » |
| 0:45 | **1. Coller** | Coller le courrier (ci-dessous), remplacer la consigne | le bouton dit « Vérifier ce qui part » | « Un courrier de suivi, entièrement inventé. » |
| 1:45 | **2. Aperçu** | « Vérifier ce qui part » | « 7 éléments protégés : 3 noms, 1 adresse, 1 NIR, 1 téléphone, 1 email. Consigne, comptée à part : 1 nom. » ; « Risque de ré-identification : aucun indice repéré (ce n'est pas une garantie). » ; NIR grisé, « clé de contrôle valide : toujours masqué » ; « consigne : nom « Madame Quorvaux » (toujours masqué) » | « Rien n'est encore parti. Le surligné ne partira pas tel quel. Lisons ce qui n'est **pas** surligné. » |
| 3:15 | **3. Corriger** | Montrer « Tassvaux » non surligné ; « Mot à masquer (au clavier) » : `Tassvaux`, puis « Masquer ce mot » | « ajout manuel : nom « Tassvaux » » avec « Retirer » ; « 8 éléments protégés : 4 noms… » | « Voilà un raté : un nom sans civilité ni prénom. C'est pour cela qu'on relit. » |
| 4:15 | **4. Envoyer** | « Ouvrir la porte vers l'IA » | « Ce qui part vers l'IA » : `[NOM_n]`, `[ADRESSE_n]`, `[NIR_n]`… et « Votre voisine [NOM_n] » ; compteur « 8 éléments protégés : 4 noms… » | « L'IA reçoit ce texte-là. Ce qui n'a été ni reconnu ni ajouté partirait tel quel. » |
| 5:00 | **5. Réponse restaurée** | Lire « Réponse simulée » puis « Résultat final restauré » | des lignes « Le document mentionne [NOM_n]. », puis les mêmes avec les valeurs, dont « Tassvaux » | « Les vraies valeurs reviennent ici, sur cette machine. La réponse est simulée : je ne la commente pas. » |
| 5:45 | Dépôt de fichier | Remettre la consigne « Fais une synthèse claire de ce texte. », « Parcourir… », `classeur_exemple.xlsx`, « Vérifier ce qui part », « Ouvrir la porte vers l'IA » | « Fichier chargé » ; **trois messages** sous la zone de dépôt (§ 3) ; 10 éléments protégés : 4 noms, 2 dates de naissance, 2 NIR, 2 téléphones ; « Feuille 1 » à la place du nom d'onglet | « La page vous dit ce qui n'a pas été lu : ici, une feuille masquée. » |
| 6:45 | **Refus** | « Parcourir… », `photo.png` | « Format « .png » non traité (formats gérés : …). Écluse ne traite ni l'image, ni le scan, ni le manuscrit pour le moment. », et près du bouton « Le texte affiché est celui d'avant : il ne vient pas de ce fichier. » | « Une photo de document est refusée, pas lue à moitié. Je ne vous promets pas l'image. » |
| 7:30 | Risque | Coller le texte A, « Vérifier ce qui part », « Ouvrir la porte vers l'IA » | 2 noms masqués ; « 78 ans » et « Nantes » restés visibles ; « Pathologies restées visibles … « maladie de Parkinson » … « diabète » » ; « 4 généralisations possibles, non appliquées » | « Même sans nom, on peut reconnaître quelqu'un. Les pathologies courantes restent en clair : elles sont signalées, pas masquées. » |
| 8:30 | Export | « Dossier de preuve (zip …) » | `ecluse-dossier-de-preuve-session-demo-simulee.zip` : `LISEZ-MOI.txt`, `rapport-dpo.html`, `export-aipd-imprimable.html`, `journal-audit.jsonl` | « Des comptes par type, pas les valeurs. De la matière première pour votre analyse d'impact : ni registre, ni attestation. » |
| 9:15 | — | Rien à cliquer | — | « Vous avez vu un raté et sa correction. À vous de me dire sur quels documents, inventés ou non identifiants, vous voulez qu'on mesure. » |

**Courrier** (inventé, à coller) :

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

**Consigne** (à coller) :

```
Résume ce courrier pour Madame Quorvaux et prépare la réponse.
```

**Texte A** (inventé) :

```
Mme Lucie Martin, 78 ans, habite à Nantes, ancienne infirmière, suivie pour une maladie de Parkinson et un diabète. Son médecin traitant est le Dr Paul Giraud.
```

**« Consigne, comptée à part : 1 nom »** : le nom écrit dans la consigne est masqué lui
aussi. Il n'entre pas dans le compte du courrier, le même à l'aperçu et après l'envoi.

**Ce qui reste affiché d'un fichier précédent** : après le tableur ou un PDF,
« Fichier chargé : … » et les avertissements du fichier restent sous la zone de dépôt
pendant qu'on colle d'autres textes. Ils concernent le fichier d'avant.

### Ce qu'il ne faut pas montrer

- **Aucun vrai document**, même proposé par la personne en face ; aucune photo réelle.
- **Aucun nom de prospect**, d'établissement ou de personne rencontrée.
- **Pas de planning en PDF** : plus d'un sur deux est refusé, et des matricules restent en
  clair dans quelques autres (mesure de la décision 366). Montrer le même en
  CSV, ou en Word ou Excel si aucun matricule ne précède le premier jour.
- **Pas de planning Word ou Excel avec « Nom Prénom » dans une seule colonne** : le code du
  premier jour est masqué avec le nom (mesure P2-1507). « Prénom Nom » convient.
- Ne pas ouvrir d'onglet ni de terminal qui montre une clé ou un fichier `.env`.
- Ne pas promettre que « Tassvaux » sera toujours manqué, ni toujours trouvé.

### Compléments, s'il reste du temps ou si on demande (hors des 10 minutes)

Chaque ligne a été rejouée.

| Sujet | Geste | Ce qu'on voit |
|---|---|---|
| Un document plus fourni | « Charger : Contrat de travail », « Vérifier ce qui part », « Ouvrir la porte vers l'IA » | 17 éléments : 3 établissements, 2 adresses, 6 noms, 1 date de naissance, 1 NIR, 1 RPPS, 1 IBAN, 1 téléphone, 1 e-mail ; « lieu « Nantes » » resté visible ; à l'aperçu, 17 cases dont 3 grisées |
| LibreOffice | `classeur_exemple.ods`, « Vérifier ce qui part », « Ouvrir la porte vers l'IA » | les mêmes 10 éléments |
| Word et PDF | `contrat.docx` puis `contrat.pdf` | 17 éléments, puis 18 (une adresse coupée par la mise en page devient deux jetons) ; pour le PDF : « Les métadonnées de ce PDF (auteur, titre…) ne sont pas lues ni masquées. » |
| Nom composé, code, cases | texte B, cocher « Les dates écrites » et « Les communes », « Vérifier ce qui part », « Ouvrir la porte vers l'IA », puis **les décocher** | 5 éléments : 2 noms, 1 date, 1 commune, 1 secret ; les deux écritures du nom portent le même numéro ; « ⚠ Un secret … a été masqué » et « ⚠ 1 jeton non restauré » ; « lieu « PIN » » resté visible, une erreur (« Pin » est aussi une commune). Cases décochées : date et commune visibles, risque « non évaluable » |
| Liste des personnes connues | recoller le courrier et sa consigne, déplier « Personnes connues », écrire `Tassvaux`, « Vérifier ce qui part » ; puis « Effacer la liste » | 8 éléments au lieu de 7 : « Tassvaux » ne part plus. Dire : « la liste ne protège que les personnes qui y sont » (rejoué par le serveur, pas à la page) |
| Un autre raté | texte C, « Vérifier ce qui part » | « Aucun élément détecté. » ; **« Drouvier » reste en clair** : derrière « Tuteur », sans « Mme » ni « M. » et sans autre indice de formulaire |
| Un refus sur un texte | coller les trois lignes du texte D, « Vérifier ce qui part » | « Envoi refusé : un tableau de noms n'a pas pu être lu sans ambiguïté, rien n'a été envoyé. », puis quoi corriger ; les panneaux d'avant restent affichés |

**Texte B** (inventé) :

```
Mme Anne-Sophie Le Goff, vue le 12 mars à Besançon. Code PIN de Mme Le Goff : 4821.
```

**Texte C** (inventé, deux lignes, sans ligne « Nom : » ni téléphone) :

```
Ville : Besançon
Tuteur : Drouvier
```

**Texte D** (inventé) :

```
Nom;Prénom
Quorvaux;Ouandrine;x;y;z
"Tassvaux
```

**Si on vous pose la question, sans le jouer :**

- **Code PIN écrit autrement.** « Code PIN de Mme Le Goff : 4821 » est masqué, mais
  « Son code PIN est le 4821 » et « Code secret de Mme Le Goff : 4821 » **partent en
  clair**, sans avertissement de secret (liste fermée de libellés, `LIMITES.md`,
  « Codes de carte et codes PIN »).
- **Texte long.** Au-delà de 40 000 caractères, la page affiche « Texte long : le
  traitement peut prendre plusieurs minutes. ». Au-delà de 500 000, le texte est refusé
  en entier. Ne promettez pas de durée.

## 3. Le tableur : lire les trois messages avant de parler

Sous la zone de dépôt, `classeur_exemple.xlsx` et `.ods` font afficher (ordre de la page) :

1. « Un nombre de 8 ou 9 chiffres a peut-être perdu son zéro de tête (téléphone, FINESS) : il
   peut rester en clair. Relisez-le avant tout envoi. »
2. « Ce tableur contient des feuilles, lignes, colonnes ou cases masquées : elles n'ont pas été
   lues… »
3. « Les noms des onglets de ce tableur ne sont pas envoyés : ils sont remplacés par « Feuille 1 »,
   « Feuille 2 »… »

Ces trois phrases s'ajoutent aux phrases habituelles de la zone (formats, bornes). Elles
sont voulues. Ne les lisez pas toutes ; dites : « La page vous prévient de trois choses
qu'elle n'a pas pu garantir. » Le téléphone du classeur, dont le zéro est perdu, **est**
masqué ici parce qu'il est sous l'en-tête « Téléphone » ; hors d'un tel en-tête, il ne le
serait pas forcément (`LIMITES.md` § 4, « Tableurs en option »).

Trois constats de l'essai (P2-832), à connaître si on vous les fait remarquer, **à ne
pas corriger devant le client** :

- **Les jetons d'un tableur ne désignent pas des personnes.** On voit quatre numéros de
  `[NOM_…]` mais deux de `[NIR_…]` pour deux personnes : le numéro est un compteur par
  type. La page l'écrit sous le panneau. Phrase à dire si on le remarque : « Le chiffre
  n'est pas un numéro de personne. »
- **Les colonnes ne sont pas alignées** dans les panneaux : un tableur devient du texte à
  tabulations (défaut 3 du même rapport). Seul l'affichage est en cause.
- **Le message « 1 etablissement »** de l'aperçu (aperçu du « Contrat de travail ») s'écrit sans accent. Constaté le
  21 décembre, revu le 24, sans effet sur le masquage.

## 4. Ce qu'il faut dire des limites, et où c'est écrit

Ne pas les réciter : en choisir deux ou trois selon la salle. Chaque ligne renvoie à
la source ; en cas d'écart, `LIMITES.md` fait foi.

| Limite, dite simplement | Où |
|---|---|
| Pseudonymisation, pas anonymisation. Ce qui n'est pas détecté part en clair. | `LIMITES.md`, « Résumé » et « L'essentiel en dix lignes » |
| Un NIR à clé valide est une quasi-certitude ; un nom est une estimation. | `LIMITES.md`, « L'essentiel », point 1 |
| Écluse masque parfois à tort (« en cas de doute, Écluse masque »). | `LIMITES.md`, « L'essentiel », point 4 ; section « Ce que disent les mesures » de la page |
| Les pathologies fréquentes, les lieux isolés, le BIC, les mots de passe sans libellé ni préfixe connus restent en clair. | `LIMITES.md`, « L'essentiel », points 2 et 7 ; § 3 |
| Images, scans, PDF-image, manuscrit : refusés. | `LIMITES.md` § 4 ; refus montré à 6:45 |
| En-têtes, pieds de page, commentaires, métadonnées : non lus, signalés. | `LIMITES.md` § 4 ; avertissements de la page |
| Les taux viennent de textes **synthétiques**. | section « Ce que disent les mesures » de la page |
| Dictée vocale : non couverte ; un texte dicté ne l'est qu'en partie. | `LIMITES.md`, « Texte dicté » ; [DEROULE.md](DEROULE.md) point 10 |
| La restauration n'a pas été mesurée avec un vrai modèle. | encart de la page ; `LIMITES.md`, « Restauration » |

À ne **pas** dire : « conforme RGPD », « anonyme », « tout est masqué », « ça lit
Excel » (seul un tableur fabriqué a été essayé), le moindre taux de F1 comme performance
sur de vrais documents. Voir la liste complète dans [DEROULE.md](DEROULE.md).

## 5. Questions probables d'une référente RGPD, et où est la réponse

Les réponses détaillées sont dans le [README](README.md), § « Questions qu'un DPO
posera », et la page courte [GUIDE-DPO.md](GUIDE-DPO.md). Ce tableau dit où chercher
pendant le rendez-vous.

| Question | Réponse en une ligne | Où |
|---|---|---|
| « Où vont mes données ? » | Le fournisseur reçoit le texte **masqué** et la consigne, jamais l'original. Avec un modèle distant, ce texte masqué quitte le poste. | README, question 1 ; test `redact_service_test.dart` |
| « Le point vert "local" me garantit que rien ne sort ? » | Non : il repose sur l'adresse et le nom du modèle. | README, question 1 ; `LIMITES.md` § 6 |
| « Et un formulaire ? » | Derrière « Tuteur », le nom est masqué quand une autre ligne prouve le formulaire (essayé avec un téléphone, ou une ligne « Nom : ») ; sans elle, il est resté en clair à l'essai. | complément « texte C » ; `LIMITES.md`, « Libellés de rôle d'un formulaire » |
| « Que garde Écluse ? » | La table jeton ↔ valeur reste en mémoire, non chiffrée, perdue à l'arrêt. | README, question 2 ; `LIMITES.md` § 5.3 |
| « Qui a accès, plusieurs utilisateurs ? » | Pas d'authentification : un utilisateur par poste. | `LIMITES.md` § 6, « Poste partagé » ; GUIDE-DPO § 1 |
| « Et ce qu'il ne lit pas ? » | Voir § 4 ci-dessus. | README, question 3 ; GUIDE-DPO § 2 |
| « Quel est votre taux de détection ? » | Chiffres mesurés sur des textes synthétiques, jamais sur vos documents ; chaque chiffre a sa réserve sur la page. | section « Ce que disent les mesures » ; README, question 4 |
| « Est-ce une pièce de conformité ? » | Non : de la matière première pour votre analyse d'impact, ni registre, ni attestation. | README, question 5 ; GUIDE-DPO § 6 point 9 |
| « Peut-on s'en servir en production aujourd'hui ? » | Pas sur la base de cette démo : jamais éprouvée sur de vrais documents, pas relue par un référent RGPD, un seul utilisateur par poste. | GUIDE-DPO § 7 |
| « Et la dictée vocale ? » | Écluse ne reçoit pas d'audio ; un texte déjà transcrit n'est couvert qu'en partie. | GUIDE-DPO § 5 ; `LIMITES.md`, « Texte dicté » |
| « Pourquoi le téléphone d'un tableur est masqué ici et pas ailleurs ? » | Le zéro de tête perdu n'est rattrapé que sous un en-tête de téléphone ou de FINESS. | `LIMITES.md` § 4, « Tableurs en option » |

Si une question n'a pas de ligne ici : ne pas improviser. Dire « je ne sais pas, je
vérifie et je reviens vers vous », et le noter pour le mainteneur.

## 6. Écarts relevés en rejouant ce document

À signaler au mainteneur, non corrigés ici (fichiers hors de la fiche) :

- `DEROULE.md` annonce **18 éléments** sur le « Contrat de travail » ; la page en
  montre 17 (revu le 27 décembre).
- Relevés les 24 et 26 décembre, **non revérifiés le 27** : `GUIDE-DPO.md` § 2 dit que
  la démo n'active pas les tableurs ; l'encart de la page ne cite pas la case « Les
  communes » ; un formulaire « ; » sans titre (« Nom client;Quorvaux » puis
  « Ville;Besançon ») masque les mots « client » et « Ville » (**ne pas montrer cette
  forme**) ; l'avertissement « Le texte manque de majuscules » apparaît sur de courts
  formulaires qui en ont.
