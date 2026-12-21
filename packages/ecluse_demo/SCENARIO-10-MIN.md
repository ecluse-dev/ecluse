# Scénario de démonstration de 10 minutes (P2-834, décision 231)

Pour un rendez-vous avec une référente RGPD ou un décideur, devant un écran.
Complète le parcours de 5 minutes de [DEROULE.md](DEROULE.md) et le script
parlé du [README](README.md) : ce document ajoute les **fichiers déposés**
(tableur, Word, PDF), les **refus**, et les **questions probables** avec l'endroit
où se trouve la réponse. Il ne remplace ni l'un ni l'autre.

Tout ce qui suit a été rejoué sur `main` le 21 décembre 2026, **mode répétition**,
dans Chromium, à 1280 px de large. Données synthétiques seulement. Aucun nom de
prospect ni de structure : ne jamais en citer (au plus « entretien #N »).

**Ce que ce scénario ne prouve pas** : il n'a pas été chronométré à voix haute (les
durées sont des estimations) ; il n'a été joué qu'avec la réponse simulée, jamais
avec un vrai modèle ; aucun fichier enregistré par Word ou Excel n'a été essayé
(seulement LibreOffice et des générateurs de fichiers) ; aucun téléphone, aucun
autre navigateur. À dire si on vous le demande.

## 1. Avant de commencer (la veille, puis 5 minutes avant)

1. La liste de vérification de [DEROULE.md](DEROULE.md) (§ « Liste de vérification »).
2. Lancer en mode répétition si vous n'avez pas de clé :
   `ECLUSE_DEMO_REPETITION=1 dart run bin/serve.dart` depuis `packages/ecluse_demo`.
   La ligne de démarrage doit dire :
   « formats lus : texte, PDF ; en option, activés ici : Word (.docx), Excel (.xlsx), LibreOffice (.odt, .ods) ».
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
source ne se relit pas. Essai du 21 décembre : le `.docx`, le `.pdf` et un `.odt`
écrits par LibreOffice à partir du texte du « Contrat de travail » donnent chacun
**18 éléments protégés**, comme l'exemple collé. Seul le PDF ajoute un avertissement
(« métadonnées… ne sont pas lues ni masquées »). Ils n'ont pas été relus avec un
Word ou un Excel réels.

## 2. Le déroulé

Durées estimées. Les phrases en citation sont dites ; les *indications en italique*
sont des gestes. Si vous êtes en retard, sautez d'abord l'étape 7, puis l'étape 5.

| Min | Écran | Geste | Ce qu'on voit (vérifié) | Phrase clé |
|---|---|---|---|---|
| 0:00 | Page vide | Montrer le bandeau et l'encart « Ce qu'Écluse ne fait pas » | quatre limites toujours visibles : fuite résiduelle, lieux isolés, images, restauration non mesurée avec un vrai modèle | « Écluse réduit le risque, il ne l'annule pas. Je commence par ce qu'il ne fait pas, c'est écrit en haut de la page. » |
| 1:00 | Zone de texte | Bouton « Charger : Contrat de travail », puis « Envoyer à l'IA » (interrupteur « Vérifier avant d'envoyer » **décoché**) | compteur : 18 éléments protégés (3 établissements, 2 adresses, 7 noms, 1 date de naissance, 1 NIR, 1 RPPS, 1 IBAN, 1 téléphone, 1 e-mail) ; aucun avertissement | « Pour l'utilisateur, un seul bouton. Le document est inventé. » |
| 2:00 | Panneaux 1 à 4 | Lire le panneau « Ce qui part vers l'IA », puis le panneau restauré | des jetons `[NOM_…]` à la place des valeurs ; en mode répétition, le panneau 3 est titré « Réponse simulée » ; le texte restauré redonne les vraies valeurs | « L'IA ne reçoit que ceci. Les vraies valeurs reviennent ici, sur cette machine. La réponse est simulée : je ne la commente pas. » |
| 3:00 | Aperçu | Activer « Vérifier avant d'envoyer », « Envoyer », décocher un **établissement** | 18 cases dont 3 grisées (NIR, RPPS, IBAN) ; message « Attention : 1 détection refusée … restera en clair » ; bouton « Envoyer quand même (1 en clair) » ; après envoi, 17 éléments protégés | « Pour garder la main : on voit chaque passage. Décocher, c'est envoyer en clair, et la page le dit avant l'envoi. Un numéro de sécurité sociale ne se décoche pas. » |
| 4:00 | Dépôt de fichier | « Parcourir… », choisir `classeur_exemple.xlsx` | « Fichier chargé » ; **trois messages sous la zone de dépôt** (voir § 3) ; 10 éléments protégés : 4 noms, 2 dates de naissance, 2 NIR, 2 téléphones ; l'onglet devient « Feuille 1 » | « Les tableurs sont lus, mais la page vous dit ce qui n'a pas été lu. Ici, une feuille masquée. » |
| 5:30 | Dépôt de fichier | Même chose avec `classeur_exemple.ods` | résultat identique à celui du `.xlsx` (10 éléments) | « Même résultat dans LibreOffice. » (ne pas dire « Excel » : voir § 1) |
| 6:00 | Dépôt de fichier | `contrat.docx`, puis `contrat.pdf` | 18 éléments chacun ; pour le PDF : « Les métadonnées de ce PDF (auteur, titre…) ne sont pas lues ni masquées. » | « Même document, deux formats. Ce que le fichier cache dans ses métadonnées, Écluse ne le lit pas, et le dit. » |
| 7:00 | Dépôt de fichier | `photo.png` | refus : « Format « .png » non traité (formats gérés : …). Écluse ne traite ni l'image, ni le scan, ni le manuscrit pour le moment. » ; rien n'est chargé | « Une photo de document est refusée, pas lue à moitié. C'est une limite : je ne vous promets pas l'image. » |
| 7:45 | Risque | Texte tapé à la main (voir ci-dessous), « Envoyer » | 2 noms masqués ; « Indices restés visibles : âge « 78 ans », lieu « Nantes » » ; « Pathologies restées visibles … « maladie de Parkinson » … « diabète » » ; « 4 généralisations possibles, non appliquées » | « Même sans nom, on peut reconnaître quelqu'un. Les pathologies courantes restent en clair : elles sont signalées, pas masquées. » |
| 8:45 | Export | Cliquer « Dossier de preuve » | téléchargement `ecluse-dossier-de-preuve-session-demo-simulee.zip` : `LISEZ-MOI.txt`, `rapport-dpo.html`, `export-aipd-imprimable.html`, `journal-audit.jsonl` | « Des comptes par type, jamais une valeur. De la matière première pour votre analyse d'impact, à relire : ni registre, ni attestation. » |
| 9:30 | — | Rien à cliquer | — | « Voici ce que je n'ai pas essayé : un vrai modèle, vos documents, un fichier enregistré par Word. À vous de me dire sur quoi vous voulez qu'on mesure. » |

Texte tapé à la main pour l'étape 7:45 (inventé) :
« Mme Lucie Martin, 78 ans, habite à Nantes, ancienne infirmière, suivie pour une
maladie de Parkinson et un diabète. Son médecin traitant est le Dr Paul Giraud. »

L'ordre a une logique : d'abord le chemin simple (étapes 1:00 et 2:00), puis la
**maîtrise** (3:00), puis les **fichiers** (4:00 à 7:00), puis ce qui reste visible
(7:45), puis la trace (8:45), puis les limites dites sans qu'on les demande.

## 3. Le tableur : lire les trois messages avant de parler

Sous la zone de dépôt, `classeur_exemple.xlsx` fait afficher (ordre de la page) :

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

- **Les jetons d'un tableur ne désignent pas des personnes.** On voit
  `[NOM_2951]`, `[NOM_2952]`, `[NOM_2953]`, `[NOM_2954]` mais `[NIR_2951]` et `[NIR_2952]` :
  le suffixe est un compteur par type, pas un numéro de personne. Phrase à dire si on le
  remarque : « Le chiffre n'est pas un numéro de personne ; la restauration reste juste. »
  Constat de `agent/specs/P2-832.md` § 2, défaut 2, non corrigé.
- **Les colonnes ne sont pas alignées** dans les panneaux : un tableur devient du texte à
  tabulations (défaut 3 du même rapport). Seul l'affichage est en cause.
- **Le message « 1 etablissement »** de l'aperçu (étape 3:00) s'écrit sans accent. Constaté le
  21 décembre, à signaler, sans effet sur le masquage.

## 4. Ce qu'il faut dire des limites, et où c'est écrit

Ne pas les réciter : en choisir deux ou trois selon la salle. Chaque ligne renvoie à
la source ; en cas d'écart, `LIMITES.md` fait foi.

| Limite, dite simplement | Où |
|---|---|
| Pseudonymisation, pas anonymisation. Ce qui n'est pas détecté part en clair. | `LIMITES.md`, « Résumé » et « L'essentiel en dix lignes » |
| Un NIR à clé valide est une quasi-certitude ; un nom est une estimation. | `LIMITES.md`, « L'essentiel », point 1 |
| Écluse masque parfois à tort (« en cas de doute, Écluse masque »). | `LIMITES.md`, « L'essentiel », point 4 ; section « Ce que disent les mesures » de la page |
| Les pathologies fréquentes, les lieux isolés, le BIC, les mots de passe sans préfixe restent en clair. | `LIMITES.md`, « L'essentiel », points 2 et 7 ; § 3 |
| Images, scans, PDF-image, manuscrit : refusés. | `LIMITES.md` § 4 ; refus montré à 7:00 |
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

## 6. Écarts de ce dépôt relevés en écrivant ce document

À signaler au mainteneur, non corrigés ici (fichiers hors de la fiche) :

- `GUIDE-DPO.md` § 2 dit encore que **la démo n'active pas les tableurs** et que P2-817 est à
  faire ; or P2-817 est fusionnée (#1315) et la démo les active. Le guide est en retard sur
  le code ; la ligne de démarrage et la page font foi.
- Le script parlé du README (5 minutes) et `DEROULE.md` ne passent par aucun dépôt de fichier ; ce
  scénario est le seul à le faire.
- Les lignes de statut de P2-832 et de P2-833 sont encore « PR ouverte » dans
  `agent/QUEUE.md` sur `main`, alors que #1330 et #1331 sont fusionnées.
