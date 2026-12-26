# Scénario de démonstration de 10 minutes (P2-834, décision 231)

Pour un rendez-vous avec une référente RGPD ou un décideur, devant un écran.
Complète le parcours de 5 minutes de [DEROULE.md](DEROULE.md) et le script
parlé du [README](README.md) : ce document ajoute les **fichiers déposés**
(tableur, Word, PDF), les **refus**, et les **questions probables** avec l'endroit
où se trouve la réponse. Il ne remplace ni l'un ni l'autre.

Tout ce qui suit a été rejoué sur `main` (commit `91a15207`) le 26 décembre 2026
(P2-1221), **mode répétition**, dans Chromium piloté par script, à 1280 px de
large. Données synthétiques seulement. Aucun nom de
prospect ni de structure : ne jamais en citer (au plus « entretien #N »).

**Ce que ce scénario ne prouve pas** : il n'a **pas été chronométré à voix haute** (les
durées sont des estimations, et les 10 minutes ne sont pas vérifiées) ; il n'a été joué qu'avec la réponse simulée, jamais
avec un vrai modèle ; aucun fichier enregistré par Word ou Excel n'a été essayé
(seulement LibreOffice et des générateurs de fichiers) ; les jetons changent d'un essai
à l'autre ; aucun téléphone, aucun
autre navigateur. À dire si on vous le demande.

## 1. Avant de commencer (la veille, puis 5 minutes avant)

1. La liste de vérification de [DEROULE.md](DEROULE.md) (§ « Liste de vérification »).
2. Lancer en mode répétition si vous n'avez pas de clé :
   `ECLUSE_DEMO_REPETITION=1 dart run bin/serve.dart` depuis `packages/ecluse_demo`.
   La ligne de démarrage doit dire :
   « formats lus : texte, PDF ; en option, activés ici : Word (.docx), Excel (.xlsx), LibreOffice (.odt, .ods), présentations (.pptx, .odp) ».
3. Page : « Référence chargée : prénoms INSEE, maladies rares, risque. » (sinon **ne
   pas montrer**) et bandeau « MODE RÉPÉTITION — réponse simulée localement, ce n'est
   pas une IA ».
4. **Préparer les fichiers sur le bureau**, avant d'arriver :

| Fichier | D'où il vient | Ce qu'il montre |
|---|---|---|
| `classeur_exemple.xlsx` et `classeur_exemple.ods` | versionnés dans `packages/ecluse_demo/exemples/` (générés par `tool/generer_classeur_exemple.dart`) | un tableau de deux personnes inventées ; une feuille masquée signalée ; un téléphone dont le zéro de tête est perdu |
| `contrat.docx`, `contrat.pdf` | **à fabriquer** : charger « Contrat de travail » dans la page, copier le texte du champ dans LibreOffice Writer, « Enregistrer sous » `.docx`, puis « Exporter au format PDF » | le même document que l'exemple de la page, dans deux formats de bureau |
| `photo.png` (n'importe quelle image inventée, ou un fichier vide renommé) | à fabriquer | le refus d'une image |

Les fichiers Word et PDF ne sont **pas versionnés** : un fichier binaire sans sa
source ne se relit pas. Essai du 24 décembre, fichiers convertis par LibreOffice en
ligne de commande à partir du texte du « Contrat de travail » : le `.docx` donne
**17 éléments protégés**, comme l'exemple de la page ; le `.pdf` en donne **18**, parce
qu'une adresse coupée par la mise en page devient deux jetons (3 adresses au lieu de 2).
Seul le PDF ajoute un avertissement (« métadonnées… ne sont pas lues ni masquées »).
Refaites l'essai avec **vos** fichiers avant le rendez-vous.

## 2. Le déroulé

Durées estimées. Les phrases en citation sont dites ; les *indications en italique*
sont des gestes. Si vous êtes en retard, sautez dans l'ordre : le formulaire (8:15),
puis le `.ods` (4:45), puis le `.docx` et le `.pdf` (5:00).

| Min | Écran | Geste | Ce qu'on voit (vérifié) | Phrase clé |
|---|---|---|---|---|
| 0:00 | Page vide | Montrer le bandeau et l'encart « Ce qu'Écluse ne fait pas » | quatre limites toujours visibles : fuite résiduelle, communes et lieux isolés, images, restauration non mesurée avec un vrai modèle | « Écluse réduit le risque, il ne l'annule pas. Je commence par ce qu'il ne fait pas, c'est écrit en haut de la page. » |
| 1:00 | Zone de texte | Bouton « Charger : Contrat de travail », puis « Envoyer à l'IA » (« Vérifier avant d'envoyer » **décoché**) | 17 éléments protégés : 3 établissements, 2 adresses, 6 noms, 1 date de naissance, 1 NIR, 1 RPPS, 1 IBAN, 1 téléphone, 1 e-mail ; aucun avertissement ; « lieu « Nantes » » resté visible | « Pour l'utilisateur, un seul bouton. Le document est inventé. » |
| 1:45 | Panneaux 1 à 4 | Lire « Ce qui part vers l'IA », puis le texte restauré | des jetons `[NOM_…]` à la place des valeurs ; panneau 3 titré « Réponse simulée » ; le texte restauré redonne les vraies valeurs | « L'IA ne reçoit que ceci. Les vraies valeurs reviennent ici, sur cette machine. La réponse est simulée : je ne la commente pas. » |
| 2:30 | Aperçu | Cocher « Vérifier avant d'envoyer », « Vérifier, puis envoyer », décocher un **établissement** | 17 cases dont 3 grisées (NIR, RPPS, IBAN) ; « Attention : 1 détection refusée … restera en clair » ; bouton « Envoyer quand même (1 en clair) » ; après envoi, 16 éléments protégés. Puis **décocher « Vérifier avant d'envoyer »** | « Pour garder la main : on voit chaque passage. Décocher, c'est envoyer en clair, et la page le dit avant l'envoi. Un numéro de sécurité sociale ne se décoche pas. » |
| 3:30 | Dépôt de fichier | « Parcourir… », `classeur_exemple.xlsx`, « Envoyer » | « Fichier chargé » ; **trois messages** sous la zone de dépôt (§ 3) ; 10 éléments protégés : 4 noms, 2 dates de naissance, 2 NIR, 2 téléphones ; « Feuille 1 » à la place du nom d'onglet | « Les tableurs sont lus, et la page vous dit ce qui n'a pas été lu. Ici, une feuille masquée. » |
| 4:45 | Dépôt de fichier | `classeur_exemple.ods`, « Envoyer » | mêmes 10 éléments | « Même résultat dans LibreOffice. » (ne pas dire « Excel » : voir § 1) |
| 5:00 | Dépôt de fichier | `contrat.docx`, « Envoyer », puis `contrat.pdf`, « Envoyer » | 17 éléments, puis 18 (voir § 1) ; pour le PDF : « Les métadonnées de ce PDF (auteur, titre…) ne sont pas lues ni masquées. » | « Même document, deux formats. Ce que le fichier cache dans ses métadonnées, Écluse ne le lit pas, et le dit. » |
| 6:00 | Dépôt de fichier | `photo.png` | « Format « .png » non traité (formats gérés : …). Écluse ne traite ni l'image, ni le scan, ni le manuscrit pour le moment. Le texte affiché est celui d'avant : il ne vient pas de ce fichier. » | « Une photo de document est refusée, pas lue à moitié. C'est une limite : je ne vous promets pas l'image. » |
| 6:30 | Risque | Texte A (ci-dessous), « Envoyer » | 2 noms masqués ; âge « 78 ans » et lieu « Nantes » restés visibles ; « Pathologies restées visibles … « maladie de Parkinson » … « diabète » » ; « 4 généralisations possibles, non appliquées » | « Même sans nom, on peut reconnaître quelqu'un. Les pathologies courantes restent en clair : elles sont signalées, pas masquées. » |
| 7:15 | Nom composé, code, cases | Texte B, cocher « Les dates écrites » et « Les communes », « Envoyer », puis **décocher les deux cases** | 5 éléments : 2 noms, 1 date, 1 commune, 1 secret ; les deux écritures du nom portent le même numéro (`[NOM_n]` et `[NOM_n.2]`) ; le code devient `[SECRET_n]` ; « ⚠ Un secret … a été masqué » et « ⚠ 1 jeton non restauré » ; « lieu « PIN » » resté visible | « Le nom composé est lu entier, et repris la seconde fois. Un code masqué n'est jamais remis dans la réponse : la page le signale. « PIN » affiché comme un lieu est une erreur : c'est aussi le nom d'une commune. » |
| 8:15 | Rôle sans civilité | Texte C, « Envoyer » | « Aucun élément détecté. » ; **« Drouvier » reste en clair** ; « lieu « Besançon » » visible | « Et voici un raté : derrière « Tuteur », sans « Mme » ni « M. » et sans autre indice qu'il s'agit d'un formulaire, le nom part en clair. C'est pour cela qu'on relit. » |
| 8:45 | Export | Cliquer « Dossier de preuve (zip …) » | téléchargement `ecluse-dossier-de-preuve-session-demo-simulee.zip` : `LISEZ-MOI.txt`, `rapport-dpo.html`, `export-aipd-imprimable.html`, `journal-audit.jsonl` | « Des comptes par type, pas les valeurs. De la matière première pour votre analyse d'impact, à relire : ni registre, ni attestation. » |
| 9:30 | — | Rien à cliquer | — | « Voici ce que je n'ai pas essayé : un vrai modèle, vos documents, un fichier enregistré par Word. À vous de me dire sur quoi vous voulez qu'on mesure. » |

**Texte A** (inventé, à coller) :

```
Mme Lucie Martin, 78 ans, habite à Nantes, ancienne infirmière, suivie pour une maladie de Parkinson et un diabète. Son médecin traitant est le Dr Paul Giraud.
```

**Texte B** (inventé) :

```
Mme Anne-Sophie Le Goff, vue le 12 mars à Besançon. Code PIN de Mme Le Goff : 4821.
```

**Texte C** (inventé, deux lignes, sans ligne « Nom : » ni téléphone) :

```
Ville : Besançon
Tuteur : Drouvier
```

**Ce qui reste affiché d'un fichier précédent.** Après 6:00, pour les textes A, B et C,
« Fichier chargé : contrat.pdf » et l'avertissement sur les métadonnées du PDF restent
sous la zone de dépôt. Ils concernent le fichier d'avant, pas le texte collé.

L'ordre a une logique : le chemin simple (1:00 et 1:45), la **maîtrise** (2:30), les
**fichiers** (3:30 à 6:00), ce qui reste visible (6:30), ce qui est nouveau et ce qui
manque encore (7:15 et 8:15), puis la trace (8:45) et les limites dites sans qu'on les
demande.

**Si on vous pose la question, sans le jouer :**

- **Code PIN écrit autrement.** « Code PIN de Mme Le Goff : 4821 » est masqué, mais
  « Son code PIN est le 4821 » et « Code secret de Mme Le Goff : 4821 » **partent en
  clair**, sans avertissement de secret (liste fermée de libellés, `LIMITES.md`,
  « Codes de carte et codes PIN »).
- **Cases décochées sur le texte B** : la date et la commune restent visibles, et le
  risque est « non évaluable » (« Besançon, Pin » lus comme deux lieux).
- **Texte long.** Au-delà de 40 000 caractères, la page affiche « Texte long : le
  traitement peut prendre plusieurs minutes. » ; pendant le traitement, le temps écoulé
  s'affiche. Au-delà de 500 000, le texte est refusé en entier : « … rien n'a été
  envoyé. Envoyez le document en plusieurs parties, coupées entre deux paragraphes. »
  Ne promettez pas de durée : l'essai (153 000 caractères d'une phrase répétée, environ
  5 s) ne dit rien d'un vrai document.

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
- **Le message « 1 etablissement »** de l'aperçu (étape 2:30) s'écrit sans accent. Constaté le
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
| Images, scans, PDF-image, manuscrit : refusés. | `LIMITES.md` § 4 ; refus montré à 6:00 |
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
| « Et un formulaire ? » | Derrière « Tuteur », le nom est masqué quand une autre ligne prouve le formulaire (essayé avec un téléphone, ou une ligne « Nom : ») ; sans elle, il est resté en clair à l'essai. | étape 8:15 ; `LIMITES.md`, « Libellés de rôle d'un formulaire » |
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

## 6. Écarts relevés en rejouant ce document (24 décembre 2026, revus le 26)

À signaler au mainteneur, non corrigés ici (fichiers hors de la fiche) :

- `DEROULE.md` annonce **18 éléments** sur le « Contrat de travail » ; la page en montre 17.
- `GUIDE-DPO.md` § 2 dit encore que **la démo n'active pas les tableurs** ; elle les active.
- L'encart de la page dit qu'une commune seule reste en clair sans citer la case « Les
  communes », qui la masque derrière une préposition ou un code postal.
- Formulaire « ; » sans titre : « Nom client;Quorvaux » puis « Ville;Besançon » donne
  `Nom [NOM];[NOM]` et `[NOM];Besançon` : les mots « client » et « Ville » sont masqués
  comme des noms. **Ne pas montrer cette forme.**
- L'avertissement « Le texte manque de majuscules » apparaît sur de courts formulaires qui
  en ont (« Nom : Quorvaux », « Ville : Besançon »). Il n'apparaît pas avec le texte C.
