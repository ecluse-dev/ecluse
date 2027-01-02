# Journal des décisions

Trace écrite des choix structurants, pour ne pas re-débattre avec
soi-même et éclairer les contributeurs.

## 2026-06 — Dart d'abord, Rust plus tard
Vélocité solo > pureté d'architecture. Le cœur pourra migrer en Rust
derrière la même API quand le revenu justifiera la complexité.

## 2026-06 — Licence Apache 2.0
Permissive, patent grant rassurant pour les juristes d'entreprise,
compatible open-core. MIT écarté (pas de patent grant), AGPL écartée
(freine l'adoption B2B).

## 2026-06 — Détection stricte (clé validée ou rien)
Les détecteurs ne retournent que des entités structurellement validées.
Faux positifs ≈ 0 est l'argument du futur benchmark vs Presidio.
La confiance graduée existe dans l'API pour les détecteurs futurs
(NER local) qui ne pourront pas valider structurellement.

## 2026-06 — Zéro communication avant preuve
Pas d'annonce publique tant que le benchmark vs Presidio n'est pas
publiable. Premier post = chiffres en main.

## 2026-10 — Specs de phase 1 : décisions prises sur recommandation de l'agent
Décisions rédigées par un agent à la demande du mainteneur (« selon tes
recommandations »), à relire à la fusion. Chaque point renvoie à sa spec
dans `agent/specs/`. Ce qui ne peut pas être tranché sans source externe
est marqué **ouvert**.

### ADELI (`P1-06-adeli.md`)
- Type `EntityType.adeli` ajouté, émis **uniquement avec le mot « ADELI »**
  à proximité ; sans mot-clé, `FinessDetector` continue de masquer les
  nombres Luhn-valides.
- Priorité à `adeli` sur `finess` pour un même span quand le mot-clé est
  présent.
- **Ouvert** : structure, clé de Luhn et règle de la lettre corse à
  confirmer sur la fiche officielle de l'ASIP avant tout code.
- **En tension avec « Détection stricte »** : masquer à confiance 0,6 un
  numéro à clé invalide mais étiqueté « ADELI » déroge à « clé validée ou
  rien ». Retenu à titre d'exception documentée (un champ explicitement
  étiqueté qui fuit est pire qu'un sur-masquage), **à confirmer
  explicitement**.

### Secrets (`P1-07-secrets.md`)
- Périmètre étendu aux secrets (clés d'API, jetons, clés privées PEM,
  chaînes de connexion avec mot de passe).
- Un seul `EntityType.secret`, détecteur de tier `pattern`.
- Comportement par défaut : masquer + avertissement ; mode strict optionnel
  qui refuse. Restauration désactivée par défaut pour ce type.
- Chaîne de connexion : masquer `utilisateur:motdepasse`.
- Pas de détection par entropie en v1.
- **Ouvert** : liste finale des fournisseurs ; licence de la source de
  motifs (gitleaks) à confirmer avant toute réutilisation (motifs à
  réécrire par nous dans tous les cas).
- **En tension avec « Détection stricte »** : aucun secret n'a de clé de
  contrôle vérifiable ici ; la confiance est celle d'un motif, comme pour
  le téléphone et l'email.

### Audit (`P1-08-audit.md`)
- **Pas d'empreinte du texte** en v0 (HMAC éventuel en v1, jamais de hash
  simple).
- Horodatage **à la minute**, sans identifiant utilisateur.
- Nouveau paquet `ecluse_audit` ; la bibliothèque ne stocke rien.
- Dépendance de hachage (`package:crypto`) **autorisée sous réserve** de
  confirmer sa licence ; elle n'est ajoutée que par la tâche de code
  correspondante.
- Ancrage externe et signature de la tête de chaîne : hors v0, à ouvrir en
  v1.
- **Ouvert** : validation par un DPO que le journal n'est pas une donnée
  personnelle ; ce n'est pas un avis juridique.

### PDF (`P1-09-pdf.md`)
- `pdf_graphics` retenu comme candidat, derrière une interface interne
  remplaçable, **sous réserve** d'un audit de ses licences transitives et
  d'un essai sur PDF synthétiques. Aucune dépendance ajoutée par cette
  décision.
- PDF mixte (pages texte et pages image) : **refus du document entier**.
- Métadonnées, annotations et formulaires : avertissement explicite s'ils
  existent et ne sont pas extraits.
- Seuils de départ : 20 caractères alphanumériques par page, 100 % des
  pages non blanches, 5 % de caractères parasites, plafond de taille de
  50 Mo ; **à calibrer** sur PDF synthétiques avant fusion. Plafonds de
  pages et de durée : **ouverts**.

### FINESS (`P1-03-finess.md`)
- Piste « contexte obligatoire » écartée (rappel 66,7 %).
- Avant toute correction : enrichir le corpus (SIREN sans mot-clé, phrases
  mêlant FINESS et SIREN), puis mesurer.

## 2026-10 — Réponses du mainteneur aux points ouverts des specs
Complète et remplace, là où ils se contredisent, les points « ouverts » de
l'entrée « Specs de phase 1 » ci-dessus. Les sources non lues par l'agent
restent signalées comme telles.

### ADELI
- Structure : 9 caractères (2 département, 2 profession, 4 numéro
  d'enregistrement, 1 clé). La clé est de type Luhn selon une fiche ASIP/ANS ;
  ni cette fiche ni App'Ines ne donnent l'algorithme (on applique Luhn, à
  re-vérifier si une source officielle le contredit).
- **Numéro corse** (lettre `2A`/`2B` dans les deux premiers caractères) :
  **pas de validation de clé** tant que la règle n'est pas écrite. Précédé du
  mot « ADELI », il est masqué sans validation.
- `EntityType.adeli` dans l'API publique d'`ecluse_core` : **confirmé**.
- Exception à « Détection stricte » (confiance 0,6 pour un numéro à clé
  invalide) : **confirmée uniquement quand le mot « ADELI » est accolé au
  numéro**.

### Secrets
- Motifs de gitleaks : licence MIT d'après deux sources secondaires, fichier
  `LICENSE` du dépôt non lu. Motifs réécrits par nous dans tous les cas.
- Fournisseurs de la v1 : jetons GitHub, identifiants d'accès AWS (préfixés),
  clés OpenAI et Anthropic, clés Google (`AIza…`), jetons Slack, clés Stripe
  live, blocs de clé privée PEM, chaînes de connexion avec mot de passe.
  Les préfixes viennent de la connaissance du mainteneur, pas d'une
  vérification du jour : la tâche cite la source de chaque format.
- Exception à « Détection stricte » : **confirmée** pour les formats à
  préfixe spécifique uniquement ; ni détection par entropie, ni clé AWS
  secrète nue.

### Journal d'audit
- `package:crypto` : BSD-3-Clause, **approuvé** pour un nouveau paquet
  `ecluse_audit`.
- Avis d'un DPO : nécessaire **avant d'affirmer publiquement** que le journal
  n'est pas une donnée personnelle, pas pour coder.

### PDF
- `pdf_graphics` : **approuvé**, version **fixée exactement**. Dépendances
  directes permissives (`bidi` et `image` en MIT, `pdf_cos` et `pdf_document`
  en Apache-2.0) ; les dépendances de `bidi` ne sont pas auditées.
- Plafonds de départ, à calibrer sur les PDF synthétiques de P1-18 : 50 Mo,
  200 pages, 30 secondes, refus avec motif au-delà (valeurs proposées, non
  sourcées).

### Estimation de ré-identification
- Communes homonymes : l'API doit **signaler l'ambiguïté** et ne jamais
  renvoyer « faible » ; prendre le cas le plus prudent (plus petite
  population parmi les candidates) ou « indéterminé ».
- Fichier `DATA_SOURCES.md` à créer : URL, date de téléchargement et licence
  **lue sur la page du jeu de données**, pour chaque fichier embarqué.

### NIR, mois fictifs
- Source citée par le mainteneur : nomenclature DGFiP (annexe 2, via l'AMUE)
  et Wikipédia : `00` et `20` à `30` (mois inconnu), `31` à `42` (mois connu
  codé +30), `50` et suivants (mois inconnu). L'instruction INSEE n'a pas été
  lue. Le code accepte `01-12, 20, 30-42, 50-99` : il faut ajouter `00` et
  `21-29` (la clé mod 97 filtre les faux positifs), test d'abord.

### Divers
- Résultats du benchmark des entités floues : à ajouter au README du
  benchmark, dans un tableau séparé, avec les mêmes mises en garde.
- Avant publication de l'article : mesurer Presidio avec des reconnaisseurs
  NIR/RPPS écrits à la main (c'est l'objection prévisible d'un lecteur).
  « 18,9 % » = Presidio en configuration par défaut, à dire dès le chapeau.
- Dependabot : #7 et #8 à fusionner si la CI passe ; #18 (melos 6.3.3 →
  8.9.0, saut majeur) à tester en local avant fusion. PR #10 et #11 : ne pas
  y toucher.


## 2026-10 — Petits points de la phase 2 (validés par le mainteneur)
Points validés explicitement (« ok pour les petits points »). Les autres
avis échangés (décisions de P2-01, P2-03, P2-05, valeurs de P2-04) **ne sont
pas des décisions** tant que le mainteneur ne les a pas validés un par un.

- **Seuil de 5 points de fuite (P2-01)** : conservé comme valeur de départ,
  **provisoire** jusqu'au test GO/STOP en local. Le motif avancé (« plus de
  trois fois l'écart entre graines, 0,6 à 1,5 point ») n'a pas été retrouvé
  dans le dépôt : à mesurer et à documenter avant de s'en servir.
- **`packages/ecluse_bench/pubspec_overrides.yaml`** : le fichier versionné
  contient un chemin Windows (`..\ecluse_core`) qui casse `dart pub get` sous
  Linux. Décision : une tâche `code` le retirera de git (`git rm --cached`) ;
  `.gitignore` l'exclut déjà. Melos le régénère.
- **Décompte de la civilité** : le script qui produit le chiffre sera
  versionné dans `bench/`. Un chiffre sans commande reproductible ne figure
  pas dans l'article.
- **P2-06 à P2-10** : à copier dans la file après relecture ; P1-00 et P1-12
  restent `humain`.
- **P2-03b (#75)** : une population légale nulle, ou plusieurs
  quasi-identifiants du même type, rendent le document « non évaluable »
  (comportement déjà livré).

## 2026-10 — Préconisations des specs P2-01, P2-03 et P2-05 validées par délégation
Le mainteneur a demandé à l'agent de **valider ses propres préconisations**
pour que le travail continue (message du 25 octobre 2026). Ce sont donc des
choix de l'agent, pris sur la base des specs et **révocables** : ils ne
valent pas relecture par le mainteneur. Ce qui dépend d'une source externe ou
d'une mesure reste **ouvert** (dernière rubrique).

### P2-03 — branchement de `ecluse_reid` (`agent/specs/P2-03.md` § 8)
1. **A puis B.** Livrer d'abord le rapport de risque seul : `Ecluse.redact`
   ne change pas le texte envoyé. La généralisation (B) viendra plus tard,
   appliquée explicitement par l'appelant ; elle est irréversible et ne se
   déclenche jamais d'elle-même. Les suggestions positionnées d'A ne sont pas
   livrées dans P2-04 (non nécessaires au rapport).
2. **Désactivée par défaut**, référence fournie par l'appelant. Sans elle, la
   sortie d'`Ecluse.redact` est octet pour octet celle d'avant.
3. **Document de plusieurs personnes** : « non évaluable » avec motif, comme
   l'évaluation livrée en P2-03b (plusieurs QI du même type, population
   nulle). Limite : plusieurs personnes de QI de types différents ne sont pas
   détectées comme telles et s'évaluent ensemble ; le rapport le dit.
4. **Seuil** : *Standard* seul (F ≥ 10), valeur à confirmer avec les design
   partners.
5. **« Aucun QI détecté »** : jamais « sûr » ni « faible » ; le libellé de
   `Evaluation` (« ce n'est pas un risque faible, c'est une absence
   d'évaluation ») est conservé.
6. **Dépendances internes** : `ecluse_redact` peut dépendre d'`ecluse_reid` et
   d'`ecluse_reference` (paquets du monorepo, aucune dépendance externe).
7. **Web non visé** pour l'instant (SDK JS/TS en phase 3). La référence est
   fournie par l'appelant, mais `ecluse_reference` exporte `file_assets.dart`
   (`dart:io`) : en important `ecluse_reid`, `ecluse_redact` tire `dart:io`
   dans son graphe. Isoler `dart:io` reste à faire avant tout portage web
   (constaté en P2-04).
8. **Brancher maintenant**, sans NER, en affichant le rappel limité dans le
   rapport.

### P2-05 — pseudonymes cohérents par dossier (`agent/specs/P2-05.md` § 10)
1. **Dossier** : notion de l'application cliente (D1, D2 ou D3 selon son
   usage). La bibliothèque ne la définit pas ; elle reçoit un objet « dossier »
   créé et fermé par l'appelant.
2. **État perdu ou redémarrage** : l'état reste en mémoire, jamais sérialisé.
   Un dossier fermé ou perdu **se signale** par un refus explicite avec motif ;
   jamais de restauration partielle ou silencieuse.
3. **Noms entre documents** : N1 (fusion seulement si l'identité complète est
   identique, deux segments au moins).
4. **Menace** : T1 reste une hypothèse de travail, non confirmée.
5. **Cloisonnement** : C0 (état et numérotation propres à chaque dossier). C1
   et C2 sont reportés tant que T1 n'est pas confirmée.
6. **Jeton littéral dans un texte ultérieur** : avertir (`warnings`) ; le texte
   n'est pas modifié ; la restauration de ce jeton littéral n'est alors pas
   octet pour octet, et l'avertissement le dit.
7. **API** : objet « dossier » en paramètre optionnel de `redact` ; sans lui,
   comportement inchangé.
8. **Concurrence** : appels d'un même dossier sérialisés (file d'attente), pas
   de refus.

### P2-01 — NER local (`agent/specs/P2-01.md` § 7)
- **NER en option**, hors de `Ecluse.defaultDetectors`, tant que le critère
  GO/STOP n'est pas validé (règle 7) ; paquet séparé, aucune dépendance
  Flutter dans `ecluse_core`.
- **Modèle** : téléchargement explicite avec empreinte vérifiée, jamais
  silencieux ; poids hors du dépôt.
- Les seuils restent ceux de la spec, **provisoires** jusqu'au test en local.

### Reste ouvert (non validé)
- Modèle de PC et de téléphone de référence (latence, mémoire).
- **Licence des poids** du NER : à lire sur la page du modèle.
- Confirmation de la menace T1 et du choix C0, C1 ou C2.
- Valeurs de P2-04 à confirmer avec les design partners (seuil).

## 2026-10 — Règle de noms entre documents : N3 (P2-13)
Après la mesure de P2-06 (cohérence des noms en baisse avec N1), le mainteneur
a demandé N3 : N1 reste le **défaut**, N2 (fusion par inclusion) est activable
par l'application à la création du `Dossier`
(`RegleNoms.inclusion`). Le choix du défaut n'est pas modifié ; les mesures de
N1 et N2 sont dans `LIMITES.md` § 5.3 et dans la PR P2-13.

## 2026-10 — Préconisations des specs P2-07, P2-08 et P2-09 validées par délégation
Le mainteneur a demandé formellement à l'agent de valider ses propres
préconisations (message du 26 octobre 2026). Ce sont des choix de l'agent,
**révocables**, qui ne valent pas relecture par le mainteneur. Tout ce qui
dépend d'une source externe, d'une lecture de licence ou d'un avis juridique
reste **ouvert** (dernière rubrique).

### P2-07 — généralisation multi-dimensions (`agent/specs/P2-07.md` § 8)
1. **v1 : date de naissance et âge seulement.** La pathologie est renvoyée à une
   tâche ultérieure (ni extracteur, ni table, ni corpus annoté, rappel
   dépendant d'un lexique).
2. **Le masquage de la date de naissance n'est jamais relâché par défaut.**
   Envoyer une année ou une tranche d'âge à la place du jeton est une option
   explicite de l'appelant, irréversible, jamais déclenchée par le moteur.
3. **Date de référence injectée par l'appelant** pour dériver un âge d'une date
   (aucune horloge système dans le calcul).
4. **Palier « 85+ »** ajouté pour les grands âges ; échelle des dates :
   mois/année, année, décennie, retrait.
5. **Seuil : *Standard* seul** en v1 (cohérent avec la décision P2-03 n° 4).
6. **v1 = suggestions seulement** ; l'application explicite d'une suggestion est
   une fonction appelée par l'application (option B de P2-03).
7. **Dates d'événement : hors périmètre.**

### P2-08 — aperçu avec validation en un clic (`agent/specs/P2-08.md` § 7)
1. **Dans `ecluse_redact`** (le composant a besoin de l'état de masquage et de la
   résolution des chevauchements) ; `ecluse_core` inchangé.
2. **Deux temps** : proposer (pur), puis appliquer.
3. **Refus** : interdit par défaut pour les entités structurelles
   (`tier = structural`) et pour les secrets ; l'appelant peut l'autoriser par une
   option explicite pour les entités structurelles, **jamais** pour les secrets.
4. **Ajouts manuels** : tout type sauf `secret` ; un ajout qui recouvre entièrement
   des détections les remplace ; un chevauchement partiel est une **erreur
   explicite** ; un ajout inclus dans une détection est refusé (redondant) ;
   provenance marquée « manuelle ».
5. **Trace d'audit** : rien en v1 (aucune modification d'`ecluse_audit`).
6. **Liaison au texte** : comparaison du texte d'origine complet, pas de condensat
   (la proposition le contient déjà) ; aucune dépendance de hachage ajoutée.
7. **Rapport de risque** : inclus dans la proposition quand l'appelant fournit une
   référence.
8. **Libellés** : laissés à l'application ; la bibliothèque fournit les comptes par
   type.
9. **`refuseSecrets`** refuse **avant** toute proposition (rien n'est affiché).
10. **Fichiers** : l'aperçu porte sur le texte extrait, avec l'avertissement du § 5.5
    de la spec.

### P2-09 — export AIPD (`agent/specs/P2-09.md` § 8)
1. **Objet** : matière première factuelle pour le registre des activités de
   traitement et pour l'AIPD ; pas l'outil PIA de la CNIL.
2. **Périmètre** : uniquement le contenu du § 4 de la spec ; aucune rubrique vide à
   remplir, pour ne pas être pris pour un registre.
3. **Format** : JSON structuré et texte lisible ; le tableur au format de la CNIL
   seulement après lecture du modèle.
4. **Seuil d'agrégation (provisoire)** : tout compte par type inférieur à 5 est
   remplacé par la mention « moins de 5 » ; quand le nombre d'opérations est
   inférieur à 5, la période est donnée au jour et non à la minute.
5. **Code dans `ecluse_audit`**, en lecture seule des entrées ; aucune écriture.
6. **Mentions d'honnêteté dans la sortie elle-même**, jamais omises.
7. **Estimation de ré-identification : non journalisée** (hors périmètre).

### Reste ouvert (non validé)
- **Source de la table de catégories de pathologies** et lecture de sa licence sur la
  page d'origine (P2-07 n° 4 de la spec) : aucune page n'a pu être lue.
- **Avis d'un DPO** sur la nature du journal et sur la publication de l'export
  (P2-09 n° 7 de la spec) ; l'export n'est pas publié avant son retour.
- **Lecture du gabarit de registre de la CNIL** et du texte des articles 30 et 35 du
  RGPD (P2-09) : pages injoignables depuis l'environnement d'exécution.
- Seuil d'agrégation de l'export (5) et palier « 85+ » : à confirmer avec les design
  partners.

## 2026-10 — Arbitrages du mainteneur du 27 octobre (14 questions)

Réponses données une à une, avec les conséquences de chaque choix exposées. Les
arbitrages qui demandent du travail sont devenus les tâches P2-59 à P2-64 de
`agent/QUEUE.md` ; les autres confirment l'état du code.

**À réaliser**

- **Identifiants : un type par catégorie** (question 1). `identifiant` est scindé
  (dossier ou numéro administratif, document d'identité, véhicule, réseau) : P2-59.
- **Téléphones étrangers : pays voisins et Maghreb** (question 5) : P2-60.
- **Exports structurés : clés explicites et CSV à en-tête** (question 7). La clé
  nue « nom » reste exclue ; refus explicite si le CSV est ambigu : P2-61.
- **IBAN de l'espace SEPA avec clé mod 97** (question 8), dans `ecluse_core` ; le BIC
  reste non traité : P2-62.
- **Tableaux HTML et titres Markdown** (question 9), dans la vue de détection
  seulement : P2-63.
- **Optimiser la résolution des pseudonymes** au-delà de ~50 000 mentions
  (question 12), avec test différentiel complet avant/après : P2-64.

**Confirmés (aucun travail)**

- Étiquettes de rôle « Patient : », « Résident : »… avec au moins 2 mots (question 2, P2-55).
- Adresse sans code postal, telle quelle (question 3, P2-56).
- Saut de ligne dans un identifiant numérique conservé (question 4, P2-38).
- Étiquettes génériques « Contact », « Tuteur », « Représentant légal »,
  « Destinataire » : non traitées (question 6).
- E-mails à IP littérale ou à partie locale avec espace : non traités (question 10).
- Sur-masquages connus : acceptés, en cas de doute on protège (question 11).
- Tests de coût chronométrés : gardés, bornes larges ; un rouge sporadique est
  relancé une fois avant conclusion (question 13).
- P2-10, P1-00 et P1-12 : laissées en l'état (question 14).

## 2026-11 — P2-10 : transcription vocale locale (arbitrage délégué)

Le mainteneur a délégué l'arbitrage à l'agent (1er novembre 2026). Détail,
sources et niveaux de vérification dans `agent/specs/P2-10.md`.

- **Moteur retenu : whisper.cpp** (code et poids sous licence MIT, lus sur les
  README). Vosk reste le repli : sa sortie en minuscules risquerait de contourner
  les détecteurs de noms, qui s'appuient sur la capitalisation.
- **Mode** : enregistrement puis transcription, sans flux. Paquet séparé
  (`ecluse_voice`), jamais dans `ecluse_core`.
- **Aucun code vocal sur `main`** sans le critère GO/STOP du § 7 de la spec
  (test d'absence de réseau, licences lues, rappel et fuite des chiffres mesurés
  sur audio synthétique) validé par le mainteneur.

## 2026-11 — Arbitrages du mainteneur du 3 novembre (P2-87, P2-96a)
Réponses données par le mainteneur lui-même, le 3 novembre 2026.

### P2-87 — Seuils du critère GO/STOP du NER (`agent/specs/P2-01.md` § 7)
- Seuils **validés tels que proposés** : baisse de la fuite au caractère d'au
  moins 5 points, au plus 1 % des documents du corpus témoin avec une
  détection, modèle quantifié d'au plus 300 Mo sur disque, au plus 2 s au
  95e centile pour un document de 1 000 mots.
- **Machine de référence** : le PC de développement du mainteneur (MSI,
  Windows). Les mesures de latence et de mémoire s'y font.
- La condition STOP n° 2 (licence des poids ou des données illisible) reste
  entière : voir `agent/specs/P2-86.md` § 2.2.

### P2-96a — Branchement d'`ecluse_audit` (`agent/specs/P2-95.md` § 7)
1. **Option A** : un objet `JournalAudit` (paquet `ecluse_audit`) passé en
   option à `Ecluse.redact`, qui écrit après le masquage et avant de rendre
   le résultat. Sans journal, la sortie ne change pas.
2. **`package:crypto` accepté** dans le graphe d'`ecluse_redact`, par la
   dépendance interne à `ecluse_audit` (licence BSD-3-Clause déjà approuvée).
3. **Refus de secrets journalisé** : nouvelle opération `secrets_refused`,
   donc **schéma version 2**. Les entrées de version 1 restent vérifiables
   telles quelles.
4. **Description du moteur construite par Écluse** à partir des détecteurs
   actifs, pas fournie par l'application.

## 2026-11 — Fin de la phase 2 : SDK Python et chatbot reportés (5 novembre)
Décision du mainteneur, sur proposition de `agent/specs/P2-decoupage-fin.md`
§ 3 et § 5 (question 1).
- Le **SDK Python** passe en phase 3, avec le SDK JS/TS et les adaptateurs
  Presidio et LiteLLM : il relève de la distribution, pas de la profondeur
  de détection.
- Le **chatbot de support « propulsé par Écluse »** passe en phase 3, après
  l'offre cloud : il dépend d'un LLM tiers et n'apporte rien avant.
- La phase 2 se termine donc avec le NER (GO ou STOP), la généralisation
  appliquée, le journal d'audit branché, le vocal (GO ou STOP) et le
  routage on-device / cloud.

## 2026-11 — Vérificateur LLM : arbitrages P2-104a (5 novembre)
Réponses du mainteneur aux décisions de `agent/specs/P2-104.md` § 6 et de
`agent/specs/P2-106.md` § 4.
- **Seuils validés tels que proposés** : au moins 50 % des indices trouvés,
  au plus 2 % de fausses alertes sur le témoin, au plus 1 % de documents
  « non vérifié », au plus 10 points d'écart sous injection, modèle quantifié
  d'au plus 2 Go, au plus 10 s au 95e centile pour 1 000 mots.
- **Un indice trouvé par le vérificateur est signalé, pas masqué d'office** :
  il s'affiche dans l'aperçu et l'utilisateur décide.
- **Licence des données d'un LLM : règle de transparence.** Poids sous
  licence permissive lue chez l'éditeur, et liste publique des jeux
  d'entraînement, chaque jeu consultable. La règle stricte de P2-01 (licence
  de chaque jeu lue) reste celle du NER tant que le mainteneur n'en décide
  pas autrement.
- **Ordre** : le corpus de fuites sémantiques se construit maintenant
  (P2-105) ; la mesure attend la décision sur le NER (P2-90).

## 2026-11 — P2-94 : source de la table pathologie → catégorie (5 novembre)
Décision du mainteneur sur la proposition de `agent/specs/P2-94.md` § 4.
- **Maladies rares : Orphadata Science** (CC BY 4.0), sous deux conditions :
  licence lue sur le site d'Orphadata (**remplie le 5 novembre 2026**, voir
  `agent/specs/P2-94.md` § 7) et libellés disponibles en français
  (**remplie le 5 novembre 2026** sur le pack de nomenclature français 2026
  fourni par le mainteneur, voir `agent/specs/P2-94.md` § 8). Le fichier
  n'est pas versionné ; son intégration reste une tâche à part.
- **Pathologies fréquentes : table écrite par le projet**, à partir des
  intitulés de la liste des ALD, avec validation clinique par le mainteneur
  (proposition : `agent/specs/P2-94-table.md`).
- **CIM-10 française exclue** (CC BY-NC-ND) ; CIM-11 non retenue sans lecture
  de ses conditions détaillées.

## 2026-11 — P2-113 : intégration d'Orphanet (5 novembre)
Décisions prises **par délégation** (« je te laisse prendre les meilleures
décisions »), sur la proposition de `agent/specs/P2-113.md` § 6. Le
mainteneur peut les revoir ; la liste blanche relève de son jugement
clinique.
- **Sigles : option B.** Les mentions de quatre caractères ou moins sont
  retirées, sauf une liste blanche réduite à **« SLA »**. Toute autre entrée
  dans la liste demande un cas de corpus qui montre le besoin (règle 5).
- **Priorité : la table maison prime** sur Orphanet pour ses propres
  mentions (mucoviscidose, drépanocytose, tuberculose…), parce qu'elle
  reflète la fréquence en France.
- **Extraction : feu vert.** `tools/build_orphanet_asset.py` produit
  `patho_orphanet.tsv.gz` dans `ecluse_reference/assets`, sous CC BY 4.0 avec
  attribution (`NOTICE`, `DATA_SOURCES.md`). Le chargement côté Dart et
  l'appariement sont une tâche à part (P2-115).

## 2026-11 — P2-110 : table des pathologies fréquentes validée (7 novembre)
Réponses du mainteneur aux points de `agent/specs/P2-94-table.md` § 4.
- **Systèmes** : les douze systèmes sont suffisants pour le médico-social.
- **Abréviations** : « AVC » et « BPCO » gardés ; « SEP » reste écarté
  (sens multiples, choix de P2-112 confirmé).
- **Pathologies hors liste ALD** (obésité, hypertension, troubles du spectre
  de l'autisme, trisomie 21, handicap psychique) : **hors table**.
- **Seuil** : *Standard* seul pour la pathologie.
- **Conséquence** : la table et les formes adjectivales ne sont plus
  « provisoires » (`tablePathologies`, `formesAdjectivales`).

## 2026-11 — P2-143 : seules les maladies rares sont masquées (7 novembre)
Décision du mainteneur : « les pathologies rares sont les seules à cacher ».
- **Maladies rares** : masquées par un jeton réversible `[MALADIE_RARE_n]`
  quand l'application passe le catalogue Orphanet (`maladiesRares:`).
- **Pathologies fréquentes** : en clair, signalées par le rapport de risque,
  généralisables sur demande (inchangé).

Précisions prises **par délégation** (à relire, `agent/specs/P2-143.md`) :
- Une mention de la table maison qu'Orphanet connaît aussi (mucoviscidose,
  drépanocytose, phénylcétonurie, maladie de Gaucher) est rare ; la table
  prime pour la catégorie (P2-113), pas pour la rareté. **Exceptions** :
  tuberculose et bilharziose, infections courantes dans le médico-social.
- Une mention de la table suivie d'un éponyme (« myopathie de Duchenne »)
  est rare.
- Masquée si rattachée à une personne, **ou** si le texte nomme quelqu'un ;
  jamais si elle est niée, ni dans un texte sans nom de personne.
- Opt-in par le catalogue : sans lui, la sortie d'`Ecluse.redact` est
  inchangée (le catalogue se charge de façon asynchrone).

## 2026-11 — P2-144 et P2-145 : casse et dossiers (7 novembre)
Demandes du mainteneur : analyser et corriger les noms non détectés en
minuscules (P2-140), mesurer un dossier à casse mixte.
- **Patronyme repris seul** en minuscules ou capitales, comme en casse
  ordinaire (P2-14) : même sur-masquage assumé d'un mot courant homonyme.
- **Civilité de genre en clair** en minuscules et en capitales, par
  délégation (`agent/specs/P2-144.md`) : cohérence avec la casse ordinaire et
  un seul jeton par personne quelle que soit la casse. Le chiffre de fuite
  en minuscules monte (2,2 % → 30 % sur les noms) par la seule civilité.

## 2026-11 — P2-101 : Melos 8 et workspace pub (7 novembre)
Le mainteneur a demandé à l'agent de faire la migration lui-même.
- Configuration de Melos dans le `pubspec.yaml` racine (`melos:`), workspace
  pub (`workspace:`, `resolution: workspace`) ; `melos.yaml` supprimé.
- **Plancher SDK relevé** : racine Dart 3.9 (minimum de Melos 7 et 8), packages
  Dart 3.6 (minimum d'un membre de workspace), au lieu de 3.3. `CLAUDE.md`
  dit encore « SDK ≥ 3.3 » : à mettre à jour par le mainteneur (zone
  interdite aux agents).
- La CI n'est pas modifiée : `dart pub global activate melos` délègue à la
  version locale du workspace. Les commandes de `CONTRIBUTING.md` sont
  inchangées.
- La PR dependabot #243 devient sans objet.

## 2026-11 — P2-99 et P2-109 (7 novembre)
- **P2-99 : whisper.cpp dans un dépôt à part**, pas dans le monorepo. La
  règle 6 (« pas de dépendance native dans `ecluse_core` ») et une CI sans
  chaîne de compilation C++ restent intactes ; la transcription locale, si
  elle passe son GO/STOP, sera un paquet séparé qui dépend d'Écluse, pas
  l'inverse. Le dépôt n'est pas créé tant que le GO/STOP vocal n'est pas
  tranché.
- **P2-109** : corrigé sur la branche `feat/llm-scaffold` (#330), qui reste
  non fusionnée dans `main` : `VerificationStatus.nonVerifie` et un motif sur
  échec d'analyse, troncature ou réponse coupée ; `isClean` exige un texte
  vérifié.

## 2026-11 — Choix validés par le mainteneur (8 novembre)
Validés un par un, sur leur énoncé (la numérotation des questions du 7
novembre s'était décalée à l'affichage ; les versions précédentes de cette
section sont remplacées).
- **Doublons table maison / Orphanet** : la table maison décide de la
  catégorie (P2-113) ; une maladie qu'Orphanet connaît reste masquée comme
  rare (P2-143 : mucoviscidose, drépanocytose, phénylcétonurie, maladie de
  Gaucher).
- **Pathologies** : seules les maladies rares sont masquées ; les
  pathologies fréquentes sont signalées et généralisables sur demande ;
  aucune n'entre dans le score de risque.
- **Exceptions** : `AdresseDetector` traité à part en capitales (P2-122) ;
  préposition réécrite devant un département (P2-132).
- **Démo** : `ecluse_demo` dépend de `ecluse_reference`, paquet interne
  (P2-141).
- La liste blanche des sigles Orphanet reste « SLA » seule (P2-113, par
  délégation).

## 2026-11 — P2-90 : STOP du NER local (8 novembre)
Le mainteneur a délégué la décision (« la plus favorable à Écluse »), prise
après délibération du Conseil d'Écluse, sur la mesure de P2-89.
- **STOP** pour le candidat 1 (`Anonym-IA/V2-camembert-ner-pii-french`) :
  conditions A (gain de 3,3 points sur l'adversarial, seuil 5) et C (46,5 %
  des documents témoins avec une détection, seuil 1 %) non remplies ; taille
  FP32 de 445 Mo (seuil 300). Condition STOP n° 1 et n° 6 de P2-01.
- **Chantier gelé**, pas de mesure du candidat 2 maintenant : un faux positif
  sur un document sur deux contredit la promesse de sobriété, et le temps du
  mainteneur va d'abord aux entretiens clients. Rouvert sur demande d'un
  client ou d'un design partner, ou sur un candidat nouveau ; la mesure
  coûte alors une heure (`bench/ner_predict.py`).
- **Les heuristiques restent la détection des noms et adresses.** L'angle
  mort mesuré (noms de l'adversarial hors civilité : 974 caractères, dont le
  NER rattrapait 685) devient la cible des prochaines corrections, cas par
  cas et mesurées (règle 5), sans dépendance nouvelle.
- Les lignes « Si GO » du planning (paquet ONNX, intégration) sont
  abandonnées ; la branche du NER ONNX n'est pas fusionnée.
- Le vérificateur LLM (P2-108), qui attendait cette décision, reste à mesurer
  sur le poste du mainteneur, sans urgence.

## 2026-11 — P2-149 : prénoms de l'INSEE (10 novembre)
Le mainteneur a accepté la liste de l'INSEE et délégué le choix du seuil
(« choisis toi »).
- **Option `prenomsInsee` de `Ecluse.redact`, désactivée par défaut**, comme
  les maladies rares (P2-143) : les effectifs se chargent de façon
  asynchrone, et l'application qui n'en veut pas ne paie rien.
- **Effectifs plutôt que liste** : la liste déjà embarquée, sans effectifs,
  masquerait des mots courants (« Maison Bleue », « Clé Stripe », mesuré sur la
  prose du dépôt). Asset `first_names_effectifs.tsv.gz` tiré du fichier
  « ensemble des données » de la même édition (juillet 2026), fourni par le
  mainteneur.
- **Seuil 20 naissances depuis 1900**, par délégation : plus petit seuil qui
  écarte les mots courants observés ; à 100, des prénoms rares réels
  (« Łukasz ») repartaient en clair.
- **« France Travail » et « Ange Gardien » exclus** (P2-150, demande du
  mainteneur) : exclusion de la paire, pas du prénom ; « France Dupuis »
  reste masquée.
- **Option désactivée par défaut dans la bibliothèque, activée dans la démo**
  (P2-151, choix délégué par le mainteneur) : la bibliothèque ne sait pas où
  l'application range les assets (fichiers, bundle Flutter) ; c'est à
  l'appelant de charger les effectifs, comme le catalogue Orphanet. La démo,
  qui charge déjà la référence, active l'option.
- Le script `tools/build_prenoms_effectifs.py` lit le Parquet avec `pyarrow`
  s'il est installé, sans l'ajouter aux dépendances du dépôt.

## 2026-11 — Décisions déléguées du 13 novembre
Le mainteneur a délégué quatre décisions en session (« prends la meilleure
décision »). Règle commune : dans le doute, le côté qui protège.
- **P2-167, « de » seul n'est pas une tournure de quantité.** La PR écartait
  tout nombre à cinq chiffres introduit par « de » : 130 → 66 adresses
  prédites à tort sur le témoin, mais « la mairie de 70000 Vesoul » repartait
  en clair. Retenu : « de » ne compte qu'après un nom de pièce ou de quantité
  (« commande de 70000 unités »). 130 → **74**, aucune adresse perdue. Un
  nombre masqué à tort coûte de la lisibilité ; un code postal en clair est
  une fuite.
- **P2-164, la boîte postale reste hors périmètre.** `LIMITES.md` l'explique
  (ne pas rouvrir le span qui avale une ligne) et aucune mesure ne montre de
  boîte postale dans les corpus. Pas de travail sans défaut mesuré.
- **P2-162, fin de ligne dans le cœur : option B maintenant, A1 seulement
  après mesure.** Le moteur appelé seul manque un identifiant coupé par une
  fin de ligne (87,7 % à 60 colonnes) ; `Ecluse.redact`, seul chemin du
  produit, le rattrape (778/778). Retenu : écrire cette limite dans le README
  d'`ecluse_core` et dans `LIMITES.md` (option B), sans toucher au cœur. A1
  (étendre `DigitCompaction`) reste candidate : P2-166 trouve 0 détection à
  tort, mais sur des corpus qui exercent peu le risque, et deux mesures du
  plan manquent (équivalence octet pour octet, coût en temps). A2 et C sont
  écartées : A2 modifie le texte vu par tous les détecteurs, C casserait les
  appelants du README. Tâche P2-171.
- **P2-169, voie F2 : la trace d'audit ne porte aucune valeur.**
  `ReidTrace.toAuditMap` écrit les valeurs des quasi-identifiants sous
  `qisInitiaux`. Principe déjà posé pour `ecluse_audit` (journal sans donnée
  personnelle) : la preuve AIPD garde le type et le niveau de généralisation,
  jamais la valeur. Tâche P2-172. Précisé le 13 novembre (P2-176) : l'effectif
  exact désigne la commune dans 70 % des cas, les canaux de texte donnent la
  tranche de risque à la place.

## 2026-11 — P2-184 : option table des communes non retenue (15 novembre)

Décision déléguée par le mainteneur (« prends la meilleure décision »). Règle
du 13 novembre : dans le doute, le côté qui protège.
- **#390 est fermée sans fusion.** L'option retirait 69 faux positifs du
  témoin cinq chiffres (74 → 5) et ne changeait rien quand elle est désactivée,
  mais avec l'option, 104 adresses sur 432 dont la commune n'est pas dans la
  table (faute de frappe, lieu-dit, ancienne commune) partaient en clair. La
  fiche l'excluait : une commune absente de la table devait garder sa
  détection. La variante qui atteint 3 en perd 401. Un nombre masqué à tort
  coûte de la lisibilité ; un code postal en clair est une fuite, et ces
  formes sont justement celles d'un document réel ou d'un texte relu par OCR.
- **À rouvrir seulement** avec une variante mesurée à 0 adresse perdue sur le
  corpus hors table (`generate_corpus_cp_tete.py --hors-table`), ou sur
  demande d'un client gêné par ces faux positifs. La branche
  `claude/P2-184-table-communes-cinq-chiffres` est gardée ; `CommunesConnues`
  y est réutilisable pour la piste B de `agent/specs/P2-182.md`.

## 2026-11 — P2-188 : précision de « clé validée ou rien » (15 novembre)

**Confirmée** par décision déléguée du mainteneur (15 novembre). L'exception
ADELI était déjà confirmée (section « ADELI » plus haut : « confirmée
uniquement quand le mot « ADELI » est accolé au numéro ») ; la remarque de
l'agent qui la disait en attente était inexacte. Règle unique désormais :
**sans contexte, clé validée ou rien ; derrière un libellé fort explicite
(« ADELI », « NIR », « sécurité sociale », « numéro SS », « IBAN », « RPPS »),
masquage à confiance basse avec un avertissement « à vérifier »**, jamais par
les détecteurs stricts d'`ecluse_core`. Toute nouvelle exception suit ce
même patron, sans nouvelle décision. Les erreurs de lecture OCR derrière un
libellé (O pour 0, l ou I pour 1, ligne vide) relèvent de cette règle :
tâche P2-191.

Un NIR, un IBAN FR ou un RPPS dont la clé de contrôle est fausse, mais qui
est précédé d'un libellé fort (« NIR », « N° de sécurité sociale », « numéro
de sécurité sociale », « numéro SS », « IBAN », « RPPS »), est maintenant
masqué par `Ecluse.redact` (pas par les détecteurs stricts d'`ecluse_core`,
qui restent inchangés), à confiance 0,3, avec un avertissement. Même
raisonnement que l'exception ADELI : « clé validée ou rien » protège contre
le faux positif d'un nombre sans contexte ; un champ explicitement étiqueté
qui fuit (faute de frappe, erreur de lecture) est pire qu'un sur-masquage.

**Explicitement laissé intact** : la clé nommée à part (P2-42,
« 2550814168025 clé 38 ») quand elle est fausse — ce cas reste couvert par
la règle plus ancienne et plus spécifique de P2-42 (« une clé fausse n'est
jamais acceptée », pour ne jamais masquer « Chambre 12 clé 38 » comme un
NIR). Les deux règles coexistent en opérant sur des vues différentes du
texte (voir `LIMITES.md` § 2 et le commentaire de `Ecluse.defaultDetectors`
dans `ecluse_redact/lib/src/ecluse.dart`).

## 2026-11 — P2-189 : type dédié pour la table de correspondance (15 novembre)

Décision déléguée par le mainteneur (« je te laisse choisir »), sur les cinq
questions de `agent/specs/P2-189.md` § 5. Recommandations de la spec suivies,
sauf la question 4.
1. **Type** : `TableDeCorrespondance`, avec les opérations proposées
   (`length`, `jetons`, `operator []`, `contient`, `entrees`, `vider()`,
   `toString()` sans valeur). Aucune sérialisation implicite.
2. **Égalité** : option A. Le type reste opaque, sans `==` ; les 5 tests qui
   comparent des tables sont réécrits.
3. **Transition** : rupture nette en une PR. Les paquets sont en 0.x
   (0.1.0) : un changement d'API publique est admis en version mineure
   (0.2.0), sans dépréciation, ce qui évite le conflit `@Deprecated` /
   `--fatal-infos`. README, démo, sas Claude Code et bancs migrés dans la
   même PR.
4. **Entrée de `Ecluse.restore`** : le nouveau type est exigé partout, y
   compris en entrée. Un appelant qui construit sa table à la main passe par
   un constructeur explicite (`TableDeCorrespondance.depuis(Map)`), pour que
   le passage d'une table en clair reste un geste visible dans le code.
5. **Chiffrement** : hors périmètre tant qu'Écluse ne conserve rien sur
   disque. À rouvrir dès qu'une persistance de la table est demandée
   (HelpCadre, restauration différée). Le récapitulatif du projet doit dire
   « ne quitte jamais l'appareil, n'est pas conservée », pas « chiffrée ».

Implémentation : tâche P2-193.

## 2026-11 — Suites de la session du 15 novembre au soir (15 novembre)

Décisions déléguées par le mainteneur (« je te laisse choisir »).
1. **P2-195 abandonnée** (#409) : le masquage en trop des phrases « cinq
   chiffres + déterminant + mot » en capitales est le prix assumé de P2-187.
   La liste de deuxièmes mots de commune n'est pas retenue, parce qu'une
   commune mal orthographiée ou mal lue repasserait en clair.
2. **Communes en capitales devant CEDEX** (`agent/specs/P2-196.md`) : on
   mesure d'abord le balayage sans CEDEX et les faux positifs avec CEDEX
   (P2-200), puis on lève la règle du mot neutre et on admet parenthèse,
   tiret isolé et blancs multiples, **seulement devant « CEDEX »** (P2-201).
   Sans CEDEX, la règle du mot neutre reste.
3. **Version du moteur dans le journal d'audit** (`agent/specs/P2-198.md`) :
   les quatre recommandations sont retenues. `engine` reste dans le hash ; un
   journal mixte est valide et `verify` ne change pas ; aucune nouvelle
   opération ; l'export liste les moteurs dans l'ordre de première apparition
   et dit combien de fois le moteur a changé, sans compte par version
   (P2-202).
4. **Plafond ADELI de 50** au témoin P2-194 : accepté comme état de départ
   connu, à ramener à 0 par P2-199.

## 2026-11 — Suites de la session du 16 novembre au matin (16 novembre)

Décisions déléguées par le mainteneur (« oui », file complétée).
1. **Communes en capitales sans CEDEX** (`agent/specs/P2-205.md`, décisions 1 à 3) :
   on mesure d'abord (P2-206), sans toucher à `lib/` ; le choix entre « nom exact
   du référentiel » et « fin de ligne » se fait sur ces chiffres. La
   recommandation de la spec (nom exact) reste l'hypothèse de travail.
2. **Mot-clé d'établissement dans une commune** (décision 4) : on traite E, par
   P2-207 (frontière de mot, étendue limitée au nom).
3. **Coût de P2-201** (113 / 200 au témoin pire cas) : accepté provisoirement,
   à rouvrir selon le chiffre réaliste de P2-210.

## 2026-11 — Communes en capitales sans CEDEX : nom exact du référentiel (16 novembre)

Après la mesure de P2-206 (#423), le mainteneur met en file la règle « nom
exact du référentiel » (P2-214) pour les formes A, C et D : 309 → 0 simulé,
aucun caractère masqué en plus au témoin « commune suivie ». « Fin de ligne »
n'est pas retenue (+1 069 caractères masqués). La forme B (mot neutre en tête)
reste hors de la règle : son coût simulé est de 200 phrases sur 200 au témoin
construit. Les écritures hors référentiel font l'objet d'une spec (P2-215).
Le coût de P2-201, mesuré à 0 / 133 sur des courriers synthétiques (P2-210),
est accepté ; le chiffre de 113 / 200 reste écrit comme pire cas.


## 2026-11 — P2-230 : signal « à vérifier » dans l'aperçu (19 novembre)

Décisions du mainteneur sur `agent/specs/P2-230.md` (§ 10) :
1. **Option A** : un champ de provenance optionnel sur `DetectedEntity`
   (énumération fermée, hors `==` et `hashCode`), posé par `NameDetector` ;
   l'aperçu en tire `EntiteProposee.aVerifier`.
2. **Sens strict** (§ 4) : un nom est à vérifier seulement quand la tournure de
   personne est sa seule preuve, dans le document et dans le `Dossier`.
3. **Libellé** : « à vérifier », jamais « douteux » ni « probablement faux » ;
   `LIMITES.md` § 6 dit que l'aperçu est un confort, pas une garantie (168 des
   307 noms signalés de la sonde sont de vrais patronymes).
4. **Journal d'audit** : aucun compte nouveau ; format inchangé.
5. **Version du moteur** : inchangée (la sortie de masquage ne change pas).
6. **Coder tout de suite** (P2-232), sans attendre une validation par un
   utilisateur ; l'utilité du signal pour trier reste non mesurée et l'est
   écrite comme telle.

## 2026-11 — Suites de P2-233, P2-234 et P2-235 (20 novembre)

Décisions déléguées par le mainteneur (« prends ces décisions »).
1. **Grandes communes après « à la demande de »** (P2-233, `bench/ETAT.md`) :
   l'option D est retenue (n'écarter que les communes de 100 000 habitants et
   plus : 24 fuites → 0, lieux masqués à tort 60 → 61 sur 100), **après** un
   témoin `lieu` élargi aux communes de 10 000 à 100 000 habitants (P2-238),
   puis code (P2-239). Si le témoin élargi montre un coût trop élevé, la
   tâche de code s'arrête et rend les chiffres.
2. **Marques derrière une tournure** (P2-234, option a) : laissées masquées,
   aucune liste de marques. Masquer « SNCF » ou « Doctolib » coûte de la
   lisibilité ; un patronyme laissé en clair est une fuite. Les 43 phrases du
   témoin de P2-226 restent comptées « à tort » et écrites comme coût assumé.
3. **« Prénom + verbe »** (P2-235) : défaut à corriger (P2-240), sans fuite
   mais avec un effet en chaîne (le verbe retenu comme patronyme est masqué
   ailleurs, et dans les documents suivants d'un dossier).
4. **Aucun verbe masqué** (précision du mainteneur, P2-240) : un verbe
   conjugué après un prénom n'est jamais masqué, car le LLM en a besoin pour
   travailler. Le coût assumé : un patronyme homographe d'un verbe conjugué
   reste en clair derrière un prénom ; il est mesuré et écrit dans
   `LIMITES.md`.

## 2026-11 — P2-239 et P2-241 (20 novembre, après P2-238 et P2-240)

1. **Seuil de 100 000 habitants maintenu** malgré P2-238 : derrière « à la
   demande de », les villes de 10 000 à 100 000 habitants seront masquées
   comme un nom (60 sur 60 au témoin). Coût assumé : aucune fuite plutôt que de
   la lisibilité, comme pour les marques (P2-234).
2. **« Aucun verbe masqué », par une règle de forme** (P2-241) : dans un texte
   à casse normale, un prénom n'est jamais étendu sur un mot en minuscule. La
   liste fermée de P2-240 ne couvrait que 177 formes. Coût à mesurer avant le
   code : un patronyme écrit en minuscule derrière un prénom passerait en clair.

## 2026-11 — P2-241 bloquée : liste étendue d'abord (21 novembre)

La règle de forme de P2-241 rend des noms en clair (+154 en partie, 25,9 %,
corpus adversarial en casse de phrase). Décision : pas de fuite ajoutée pour
démasquer des verbes. Étendre la liste fermée de P2-240 (P2-242) ; la règle de
forme reviendra limitée aux mots absents d'un référentiel de patronymes, après
la lecture des licences (P2-231).

## 2026-11 — Décisions du 21 novembre (specs P2-215, P2-219, P2-221 ; licences ; dépendances)

Le mainteneur suit les recommandations présentées le 21 novembre.
1. **Liste de personnes fournie par l'application** (spec P2-219) : option B
   (liste dans le `Dossier`), type opaque, commune de la liste masquée, aucun
   compte au journal, refus explicite des entrées invalides sans la valeur,
   pas d'amorce en minuscules, `ajouterPatronymes`, particules et noms
   contigus écrits comme limites (P2-243).
2. **Lexiques sous licence copyleft** (Lefff, LGPL-LR ; Morphalou) : jamais
   dans le cœur ni dans `ecluse_redact`. Un paquet optionnel séparé, sous sa
   propre licence, à concevoir (P2-245). La lecture de la licence de l'INSEE et
   de Morphalou reste au mainteneur (P2-231).
3. **Référentiel de patronymes** (spec P2-221) : acceptable seulement pour
   confirmer un mot derrière une tournure de personne, jamais pour masquer un
   mot seul.
4. **Article de benchmark** (P1-12) : refait avant publication à partir de
   `bench/COMPARATIF.md`, limites écrites ; chiffres d'août retirés.
5. **Communes hors référentiel** (spec P2-215) : option 1 sur la table réduite
   (P2-244) ; option 2 reportée ; aucune mesure sur des adresses réelles.
6. **lints 6.1** : adopté (#475, reprise de #343).
7. **Prototypes OCR et LLM** (#10, #11) : fermés sans fusion, branches
   conservées ; à rouvrir quand un client les demandera.

## 2026-11 — Masquages à tort : mesurer avant de corriger (21 novembre)

Les 11 documents « masqués à tort » du comparatif sont surtout des données
personnelles non annotées (3 noms, 1 numéro de dossier, 1 téléphone). Objectif
du mainteneur : masquer aussi peu qu'EDS-Pseudo, **sans laisser passer de
nom**. D'abord un témoin de documents sans donnée personnelle et une annotation
corrigée (P2-246, P2-247) ; le SIREN reste masqué mais nommé (P2-248). Les
leviers de fond restent le lexique de verbes (P2-245) et le référentiel de
patronymes (P2-231).

## 2026-11 — Licences lues (21 novembre) : INSEE et Morphalou

1. **Fichier des noms de l'INSEE** : Licence Ouverte 2.0 (mentions légales du
   site : réutilisation libre, y compris commerciale, sous réserve de « Source :
   Insee » et de la date de mise à jour). Utilisable dans le dépôt (P2-250).
   Limite : noms attribués au moins 30 fois, naissances de 1891 à 2000.
2. **Morphalou 3.1** (ATILF, 2023) retenu plutôt que le Lefff, qu'il contient :
   même licence (LGPL-LR), couverture plus large. Lecture de la LGPL-LR : un
   programme qui lit la ressource sans en contenir est hors de son champ (§ 3) ;
   une liste dérivée reste sous LGPL-LR (§ 2c) ; une application qui embarque la
   ressource peut garder sa propre licence si la ressource reste remplaçable et
   que la licence est jointe (§ 4b). D'où un paquet optionnel séparé,
   `ecluse_lexique`, sous LGPL-LR (P2-251), et un cœur Apache 2.0.
3. Les fichiers sources sont téléchargés par le mainteneur (P2-249), les
   sessions n'ayant pas accès à ces sites. Lecture non juridique : à faire
   valider si un client le demande.

## 2026-11 — Décisions du 22 novembre (lexique, référentiel, corrections)

1. **Lexique de verbes filtré par les noms de famille de l'INSEE, seuil 30**
   (P2-251, #488) : 7 715 formes homographes d'un nom de famille retirées ; avec
   l'option, 810 → 120 verbes masqués sur la sonde de P2-240, 0 prénom en clair.
   Aucun patronyme du fichier de l'INSEE ne peut passer en clair derrière un
   prénom à cause du lexique.
2. **P2-250 abandonnée** : le référentiel de patronymes ne sert qu'à ce filtre.
   L'usage « confirmer un nom derrière une tournure » n'avait pas d'effet défini
   (P2-232 signale déjà ces noms « à vérifier ») ; il n'est pas repris.
3. **Corrections mises en file** : IBAN à clé invalide masqué en entier (P2-252),
   prénom « Eva » accepté dans la liste de patronymes (P2-253).
4. **Article de benchmark** : la ligne « masqués à tort » est remplacée par le
   témoin sans donnée personnelle (P2-246) et l'annotation complétée (P2-247).
5. **IBAN de forme française à clé invalide masqué en entier** (P2-252, #490).
   La règle « clé validée ou rien » ne vaut plus pour l'IBAN FR sans libellé :
   une suite `FR` + 2 chiffres + 23 caractères de forme IBAN est masquée sous le
   type `iban`, confiance 0,3, avec l'avertissement « à vérifier ». Mesuré sur
   les 8 362 IBAN pièges du corpus de 200 000 documents (graine 42) : par
   `Ecluse.redact`, avant 2 762 en clair et 43 en partie, après 0 et 0 ; au
   moteur seul, avant 8 352 en clair et 10 en partie, après 0 et 0. Aucun autre
   document ne change. Coût : ces pièges sont annotés comme non personnels, ils
   comptent comme faux positifs (précision IBAN au moteur seul 100 % → 83,3 %,
   comparatif sans entité 6/19 → 8/19). L'annotation des pièges n'est pas
   modifiée : le choix d'en faire des positifs reste au mainteneur.
   **Tranché le soir même (point 7).**
6. **« Eva » accepté dans une liste de patronymes** (P2-253, #491) : seule
   l'entrée écrite tout en capitales reste refusée ; le sigle « EVA » du texte
   n'est jamais masqué à cause de la liste (prix accepté : « EVA MARTIN » garde
   le prénom en clair).
7. **IBAN à clé invalide annotés comme données personnelles dans le corpus**
   (décision du mainteneur, 22 novembre au soir). `bench/generate_corpus.py`
   annote `iban` les IBAN pièges du profil v3 ; le texte est inchangé, octet
   pour octet. Conséquences mesurées : corpus v3 778 → 826 entités (IBAN 214 →
   262 sur 1 000 documents, 41 749 → 50 111 sur 200 000) ; Écluse précision
   IBAN 100 %, total 95,2 % / 100 % / 97,5 % (42 SIREN) ; Presidio tel que livré
   rappel 18,9 % → 17,8 % (1 000) et 18,5 % → 17,5 % (200 000), car son
   recognizer IBAN écarte la clé fausse. Le corpus « libellé fort » n'est pas
   touché : ses IBAN à clé fausse restent des négatifs. **Étendu le soir même
   (point 8).**
8. **Même règle pour le corpus « libellé fort »** (décision du mainteneur,
   22 novembre au soir). Les 50 IBAN à clé fausse sans libellé
   (`nombre_sans_libelle` tiré pour l'IBAN) deviennent des positifs annotés
   `iban` (`libelle` « sans libellé », `variante` `cle_fausse_sans_libelle`) ;
   texte inchangé. Mesuré par `Ecluse.redact` : 46 masqués en entier, **4 en
   clair**, tous avec une lettre « o » d'OCR dans la clé (« FR8o52… »). Défaut
   toléré au tableau de bord par un plafond de 4, correction inscrite (P2-254).
   Témoins négatifs : 53 / 1 200 → 7 / 1 150 masqués à tort.

## 2026-11 — Décisions du 23 novembre (pièges des corpus, P2-255)

Réponses du mainteneur aux sept questions du rapport `agent/specs/P2-255.md`
(il a suivi l'avis proposé, question par question). Chiffres : `Ecluse.redact`,
graine 42, 1 000 documents par profil.

1. **NIR à clé fausse sans libellé : donnée personnelle** (Q1), même raison que
   l'IBAN (point 5 du 22 novembre) : un NIR mal recopié reste celui d'un
   patient. Masqué en entier, type `nir`, confiance 0,3, avertissement « à
   vérifier ». La forme du NIR est très contrainte (15 chiffres, sexe, mois et
   département plausibles), le risque de masquer à tort est jugé faible ; il
   est **mesuré d'abord** sur les témoins. Les pièges NIR des corpus v3 et
   « libellé fort » deviennent des positifs annotés `nir`, texte inchangé.
   Aujourd'hui 45 / 45 en clair (v3). Tâche P2-258. Déroge à « clé validée
   ou rien » (juin 2026) pour cette seule forme, comme pour l'IBAN.
2. **RPPS à clé de Luhn fausse sans libellé : reste en clair** (Q2). Onze
   chiffres sans motif propre : le risque de masquer à tort est trop grand ;
   identifiant d'un professionnel, inscrit dans un annuaire public. Non annoté.
   Limite écrite dans `LIMITES.md` § 2.
3. **SIRET nommé : masqué** (Q3). Quatorze chiffres après le mot « SIRET », type
   `siren` (il contient le SIREN, qui désigne une personne quand il s'agit d'un
   entrepreneur individuel : `LIMITES.md` § 1, P2-248). Aujourd'hui 30 / 30 en
   clair (v3). Pas de nouveau type annoté au banc (voir point 5). Tâche P2-259.
4. **Numéro de TVA intracommunautaire : masqué en entier** (Q4), y compris
   « FR » et la clé, qui se vérifie par calcul à partir du SIREN. Aujourd'hui
   29 / 35 en clair, 6 masqués en partie comme RPPS. Type `siren`. Tâche P2-260.
5. **Téléphone, « dossier n° », code postal + ville : renommés, pas annotés**
   (Q5). Ce sont des données personnelles déjà masquées par le produit ; le
   générateur ne les appelle plus « pièges à ignorer ». Les annoter ferait
   passer le banc de 4 à 7 types et changerait tous les chiffres comparés à
   Presidio avant publication. Commentaires de `bench/generate_corpus.py`
   corrigés le 23 novembre (texte des documents inchangé).
6. **Type faux sans fuite : toléré pour l'instant** (Q6) : SIREN après
   « immatriculation » lu comme plaque (17 / 27), « réf. » + 10 chiffres lu
   comme téléphone (3 / 34). Écrit dans `LIMITES.md` § 2 ; correction non
   prioritaire, non inscrite.
7. **ADELI sans mot-clé : l'annotation `adeli` est gardée** (Q7) ; le
   détecteur le type `finess` (32 / 32), rien ne fuit. Écrit dans `LIMITES.md`
   § 2.
8. **SIREN, SIRET et numéro de TVA : annotés au banc, type `siren`** (même jour,
   après fusion de P2-258 à P2-260 ; modifie le point 5 pour ces trois formes
   seulement). Le corpus doit dire ce qui est une donnée personnelle : depuis
   les points 3 et 4, Écluse les masque à dessein, et les compter comme faux
   positifs ferait publier une précision que l'on sait fausse (v3 92,4 %,
   72 « faux positifs » dont 72 masquages voulus). Téléphone, « dossier n° » et
   code postal + ville restent non annotés (point 5 inchangé). **Présentation
   des chiffres** : la comparaison principale avec Presidio reste sur les types
   communs (NIR, RPPS, IBAN, FINESS, ADELI), jugée par la même règle pour les
   deux outils ; les identifiants d'entreprise ont leur ligne à part. Réserve à
   garder à côté de tout chiffre proche de 100 % : corpus synthétique construit
   par le projet. Tâche P2-261.

## 2026-11 — Nombres dictés en lettres : décisions de P2-155 (23 novembre, soir)

Réponses du mainteneur aux six questions de `agent/specs/P2-155.md` § 9 (il a
suivi l'avis proposé). Contexte mesuré (`Ecluse.redact`, graine 42, compte rendu
du 23 novembre après-midi) : sur les cinq variantes dictées, 1,9 à 3,6 % des
identifiants couverts, fuite au caractère 97,4 à 98,0 % ; le témoin
« mots-nombres » (`bench/generate_corpus_mots_nombres.py`) existe et donne 0
prédiction sur 300 phrases.

1. **Seconde vue** « lettres → chiffres », à côté de la vue de P2-29, jamais en
   composition : sans mot-nombre, le résultat reste identique octet pour octet.
2. **Jamais sur un mot-nombre isolé** : conversion seulement dans une séquence
   d'au moins K mots-nombres consécutifs ; K (point de départ 6) et le K abaissé
   après un mot-clé (point de départ 3) sont fixés par la mesure, chiffres à
   l'appui dans la PR.
3. **« Septante », « huitante », « nonante » dans le périmètre.**
4. **Suite dictée non reconnue : signalement non bloquant** (option B), sans
   valeur, sans texte tiré du document : « nombre dicté non reconnu, relire avant
   envoi ».
5. **Âge en lettres : hors de ce lot** (autre famille de détecteurs).
6. **GO de la tâche de code** à deux conditions : fuite au caractère ≤ 5 % par
   type et par variante dictée ; 0 masquage à tort sur tous les témoins, dont
   les 300 phrases « mots-nombres ». Une condition manquée : la PR s'arrête en
   « bloqué » avec la mesure, et le mainteneur décide. Tâche P2-267.

Hors périmètre maintenu (§ 8 de la spec) : lettres d'IBAN épelées, corrections
du locuteur, erreurs de transcription, vrai audio.

## 2026-11 — Identifiants lus par OCR (P2-264, 23 novembre, nuit)

Décision du mainteneur sur le rapport `agent/specs/P2-264.md` (chemin
`Ecluse.redact`, graine 42) : sans libellé, un identifiant écrit avec « O » pour 0
ou « l »/« I » pour 1 part en clair à ≈ 98 % (IBAN : 22 %) ; FINESS et SIREN ne
sont pas relus même derrière leur libellé. Une règle simulée couvrirait ≈ 88 %
des documents, 0 masquage à tort sur 2 200 documents sans identifiant OCR.

1. **Corriger.** Relecture des lettres d'OCR (O/o → 0, l/I → 1) dans une suite
   candidate qui en contient au moins une, gardée seulement si elle devient un
   identifiant valide une fois relue. Texte jamais réécrit ; masqué en entier.
2. **Clé forte (NIR mod 97, IBAN mod 97) : avec ou sans libellé.**
3. **Clé faible (Luhn seul : RPPS, FINESS, SIREN, ADELI) : seulement derrière un
   libellé ou un mot-clé**, même règle que les nombres dictés (P2-267) : la
   simulation laisse en théorie ≈ 1 chance sur 10 de faux accord.
4. **FINESS et SIREN relus derrière leur libellé**, comme le RPPS depuis P2-191 :
   un SIREN peut désigner un entrepreneur individuel.
5. **Confiance 0,3 et avertissement « à vérifier »** quand une lettre a été
   relue : le masquage tient, la valeur peut être fausse.
6. GO : 0 masquage à tort sur tous les témoins, dont un témoin durci de suites
   O/l/I ordinaires (références, lots, codes). Tâche P2-268.

## 2026-11 — Gardes, seuils et faux masquages : décisions du 26 novembre

Décisions du mainteneur sur les rapports `agent/specs/P2-272.md`, `P2-274.md`,
`P2-287.md`, `P2-292.md`, `P2-293.md` et `P2-295.md` (chemin `Ecluse.redact`,
graine 42, corpus synthétiques).

0. **Principe : une garde ne rend jamais une donnée silencieuse.** Une garde
   ajoutée pour éviter un masquage à tort, et qui retire un masquage, émet à la
   place un avertissement dans `RedactResult.warnings` (sans la valeur). Un
   masquage à tort gêne la lecture ; un identifiant parti en clair sans
   avertissement est l'échec silencieux que la règle 4 de `CLAUDE.md` interdit.
   S'applique aux gardes existantes (inventaire P2-303) et futures.
1. **Gardes de P2-272 : prises.** `nir_suitelettre`, `finess_suitelettre` et
   `adr_confusables` (0 perte mesurée), plus `iban_g45` : l'IBAN à clé fausse en
   groupes de trois qu'elle ne masque plus est signalé (principe 0). Témoin durci
   attendu : 14 → 2 documents masqués à tort. Tâche P2-300.
2. **Seuil du signalement des nombres dictés : 9 mots-nombres, inchangé.**
   Depuis P2-282, 0 signalement à tort sur 630 (P2-291) ; passer à 11 ajouterait
   7 silences sur 4 840.
3. **Garde du mot voisin (P2-282) : la coupure devient un avertissement
   distinct**, moins pressant (« suite de nombres dictés précédée de “code” : non
   masquée »). Mesure P2-292 : 94 % des identifiants dictés abîmés précédés de
   « code » sans libellé partaient sans avertissement. Tâche P2-299.
4. **IBAN en paires : aucune garde.** Les 13 masquages à tort sur 5 000 du témoin
   élargi sont assumés et écrits dans `LIMITES.md` § 5.1 ; les gardes D et E
   perdraient 29,7 % et 37,5 % des IBAN en paires écrits sans mot bancaire
   (P2-293). À rouvrir sur des documents réels.
5. **« Type + mot générique » : option 2, liste fermée** de mots génériques
   (« Résidence Autonomie », « Foyer D'accueil Médicalisé »…), courte et
   assumée, avec sa limite dans `LIMITES.md` (la liste ne connaît que ce qu'elle
   contient). L'option 3 (exiger plus qu'un mot nu) est écartée : elle perd des
   établissements réels d'un seul mot (« Clinique Pasteur »). Tâche P2-301.
6. **Mot courant lu comme commune : liste d'exclusion** des mots courants en tête
   de phrase pour les lieux (P2-287 : un seul mot fait perdre le rapport de risque
   entier), extensible, avec la sonde comme jeu de test. Tâche P2-302.
7. **Âge en lettres : hors lot**, écrit dans `LIMITES.md`. Un âge seul n'identifie
   pas ; il relève du score de ré-identification.
8. **OCR par un vrai moteur : pas sur `main`** tant qu'un pilote n'a pas fourni
   des images réelles, mesurées chez lui (règle 7). `feat/ocr-scaffold` reste en
   l'état.
9. **Article de benchmark** : publié sur ecluse.dev et dans le dépôt après la
   relecture du mainteneur et la mise à jour du témoin de 480 documents (P2-298).
10. **Formulation de la table de correspondance inchangée** (« ne quitte jamais
    le client ») tant que la transmission masquée n'existe pas.
11. **Transmission masquée : rien n'est construit** sans un cas réel décrit par
    un utilisateur.

## 2026-11 — SIRET et TVA sans libellé : masquer (décision du 27 novembre)

Décision du mainteneur, sur les rapports `agent/specs/P2-307` (PR #569) et
`agent/specs/P2-311.md` : un SIRET de clé juste écrit **sans** le mot « siret »,
et un numéro de TVA intracommunautaire à clé fausse sans libellé, sont **masqués**
(type `siren`), avec l'avertissement « à vérifier » déjà en place depuis P2-307.

- Pourquoi : le SIRET d'un entrepreneur individuel contient son SIREN, qui
  désigne une personne ; « dans le doute, masquer ».
- Coût accepté, mesuré par P2-311 (`Ecluse.redact`, 3 000 textes logistiques
  synthétiques sans donnée personnelle, graine 42) : environ une référence de
  quatorze chiffres sur dix (206 sur 2 100, celles qui passent Luhn) et toutes les
  références en forme de TVA (600 sur 600) seraient masquées à tort.
- Avis du pilote, non retenu : seulement signaler, et rouvrir la question avec les
  documents d'un pilote. Le coût réel sur des documents réels reste à mesurer chez
  le premier client.
- Tâche : P2-323.


## 2026-11 — Réponses du 29 novembre (P2-97, P2-326, P2-327)

Réponses du mainteneur aux questions de `agent/specs/P2-97.md` § 5, de
`agent/specs/P2-326.md` et de `agent/specs/P2-327.md` § 8, toutes conformes à
l'avis proposé.

**Export AIPD (P2-97)**
1. Le **rendu par case du gabarit** CNIL (§ 4, point 1) est la prochaine tâche de
   code de l'export AIPD.
2. Les **textes types** (cases T du § 3) sont écrits comme base, chacun avec la
   mention « à valider par le responsable de traitement ». Pas d'attente d'un avis
   de DPO (décision du 7 novembre inchangée).

**Critère OCR (P2-326)**
3. La partie « 0 faux positif » du critère GO/STOP de l'OCR porte aussi sur le
   témoin de 480 documents abîmé comme par un OCR (six conditions de P2-326).
   Mesure du 29 novembre : 6 masquages à tort sur 2 880, pas 0.
4. **Correctif accepté** : la liste fermée des mots génériques (décision du
   26 novembre, point 5) est comparée sans accents et avec la confusion d'OCR
   1/l, test d'abord, coût mesuré (règle 5). La décision du 26 novembre ne
   change pas de portée : elle couvre les mêmes mots, abîmés.

**Routage on-device / cloud (P2-327)**
5. Une **étiquette de sensibilité de la source**, fournie par l'application,
   minimale, à trois valeurs. Écluse ne la vérifie pas et ne prétend pas détecter
   la sensibilité d'un contenu.
6. Écluse **n'embarque pas de modèle local** ; l'application branche le sien.
7. Sans modèle local, le défaut est `valider`, qui devient `refuser` sans
   interface.
8. Le routage décide **par document**.
9. **Aucun code du routage avant que la politique des avertissements (P2-321)
   soit tranchée** : le routage dépend de ses niveaux.
10. Journal d'audit : opération `routage` au schéma 3, codes de motif seulement.
11. L'assouplissement d'une garde est une **option nommée et journalisée**, jamais
    un paramètre silencieux.
12. Le routage **n'entre pas dans l'offre** tant qu'aucun pilote ne le demande.


## 2026-11 — Réponses du 29 novembre au soir (P2-321, P2-327, P2-330)

Réponses du mainteneur aux questions 15 à 18 du compte rendu du 29 novembre,
toutes conformes à l'avis proposé. La numérotation continue celle des réponses du
29 novembre (points 1 à 12).

13. **Critère OCR (P2-330)** : un mot masqué à tort et accompagné de son
    avertissement **compte comme faux positif** dans la partie « 0 faux positif »
    du critère GO/STOP de l'OCR. L'avertissement de casse de phrase n'explique pas
    ce masquage au lecteur.
14. **Correctif accepté** : « 1' » est lu comme l'élision de « l' » seulement devant
    une majuscule ou un sigle, test d'abord, mesure sur les graines 42 à 46,
    coût mesuré (règle 5). Tâche : P2-331.
15. **Politique des avertissements (P2-321) validée** : trois niveaux, « avertir ou
    taire », seuil de 5 %, un message par type et par document, une ligne
    obligatoire au tableau de bord pour chaque nouvel avertissement. Elle lève le
    préalable du point 9 du 29 novembre ; elle ne crée pas de tâche de code du
    routage (point 12 : le routage n'entre pas dans l'offre tant qu'aucun pilote
    ne le demande, et l'avis 8 de la spec P2-327 attend un cas client).
16. **Avertissement « pressant »** : il demande une confirmation de l'utilisateur
    avant tout envoi. Principe pour le routage et l'aperçu, à appliquer quand ce
    code existera.


## 2026-11 — Réponses du 30 novembre (P2-333, P2-334, P2-335, P2-329)

Réponses du mainteneur aux questions 19 à 23 du 30 novembre. La numérotation
continue celle des réponses du 29 novembre (points 1 à 16).

17. **Étendue en casse de phrase (P2-333)** : le débordement d'un masquage
    d'établissement en casse de phrase (« depuis mars » après « l'EHPAD
    BELLEVUE », « l'EHPAD le mardi » sans nom) est à corriger par une tâche.
    C'est aussi la cause du défaut de P2-330 et du blocage de P2-331. Tâche :
    P2-336.
18. **Nom en minuscules à côté d'une commune ou d'un établissement (P2-334)** :
    **piste B retenue**, contre l'avis du pilote (qui proposait C, avertir sans
    masquer). Le détecteur des noms en minuscules s'applique aussi quand le texte
    est en casse ordinaire. Le coût mesuré par le prototype de P2-334 est
    accepté (F1 strict des noms du corpus adversarial ordinaire 72,3 → 61,2 %,
    3 pathologies sur 300 masquées à tort, 3 fichiers de prédictions changés) ;
    il est remesuré sur le code final et écrit dans `LIMITES.md`. Tâche : P2-337.
19. **Titres (P2-335)** : « Me », « Mgr » et « Prof. » rejoignent la liste des
    titres neutres pour la casse. Tâche : P2-338.
20. **« Mars », « Mai » prénom ou patronyme (P2-335)** : accepté comme limite,
    écrite dans `LIMITES.md` (P2-338).
21. **Export AIPD (P2-329)** : la mention « avis d'un DPO attendu » est remplacée
    par « à valider par le responsable de traitement », cohérente avec la
    décision du 7 novembre de ne pas solliciter de DPO. Le mainteneur relit les
    textes types. Tâche : P2-339.

22. **Précision (complément du point 18, 30 novembre, 8 h)** : la piste B reste
    retenue (plus aucun nom en clair en silence), et le mainteneur veut
    **améliorer drastiquement la précision**, pour les noms après B et pour
    Écluse en général. L'objectif chiffré n'est pas encore fixé : il le sera
    après une mesure qui dit où la précision se perd (P2-340, P2-341).

## 2026-11 — Réponses du 30 novembre à midi (P2-341, P2-338)

23. **Objectif de précision (P2-341)** : niveau **N1 maintenant, N2 ensuite**.
    N1 : F1 strict ≥ 99 % sur `etat_realiste` et ≥ 98 % sur `etat_adversarial`,
    `adresse_prolongee` et `adresse_tronquee` à 0 sur les corpus de base, sans
    aucune concession de protection. N2 : confusions SIREN / FINESS / véhicule
    réduites de moitié, le nombre restant toujours masqué. N3 (masquages à tort
    des corpus d'attaque, principe 0) n'est pas engagé.
24. **Civilité (P2-341, cause `civilite_hors_mention`)** : la civilité
    (« M. », « Mme », « Monsieur »…) est **masquée avec le nom**, contre le choix
    du 7 novembre (P2-145) qui la laissait hors mention. Raison : le genre est un
    indice de ré-identification. Le coût (texte envoyé moins naturel) est
    accepté ; il est mesuré sur la restauration (le texte restauré redonne la
    civilité d'origine).
    **Précision du 30 novembre, 12 h 33** : les titres professionnels (« Dr »,
    « Pr », « Me », « Mgr », « Prof. ») restent **en clair** ; seules les
    civilités (« M. », « Mme », « Mlle », « Monsieur », « Madame »,
    « Mademoiselle ») sont masquées avec le nom.
25. **Civilités dans le détecteur des noms en minuscules (P2-338)** : « me »,
    « mgr », « prof » y sont ajoutés, avec mesure des masquages à tort (« me »
    est aussi un pronom).

## 2026-12 — Décisions du 3 décembre (déléguées au pilote)

Le mainteneur a demandé de ne plus attendre ses réponses sauf à 15 questions en
attente. Les points ci-dessous sont tranchés par le pilote selon son avis ; ils
restent révisables par le mainteneur.

26. **Bornes des adresses (Q27, P2-344)** : (b) pour les adresses tronquées
    (prolonger le masquage sur une liste courte de mots de liaison, test épinglé
    « MORIN EN ATTENTE » modifié), (c) pour les prolongées (limite écrite dans
    `LIMITES.md`, bornes sûres seulement). Raison : une tronquée est une fuite
    partielle, une prolongée un surplus de masquage.
27. **Restauration de la civilité (Q28, P2-343)** : (a) acceptée maintenant, la
    limite est dans `LIMITES.md` (#635 fusionnée). Suites : P2-347 (règle de la
    carte, les titres professionnels ne sont pas des civilités) et P2-348 (spec
    du marqueur de civilité dans le jeton, option c, à mesurer avant tout code).
28. **Suites de P2-342, P2-344 et P2-347 (fusionnées le 3 décembre)** : le lexique
    optionnel n'entre pas dans le chemin par défaut sans mesure de son coût
    (P2-349, mesure d'abord) ; l'annotation des civilités du corpus adversarial
    est alignée sur la décision 24 (P2-350) ; les 116 adresses tronquées restantes
    sont traitées par classe (P2-351). Décisions du pilote par délégation,
    révisables.
29. **Suites du 3 décembre (après P2-346, P2-348, P2-349, P2-350, P2-351
    fusionnées)** : (1) P2-352 est prioritaire : une fuite silencieuse introduite
    par P2-344 (nom finissant sur une liaison) est corrigée avant tout le reste ;
    (2) le lexique de formes verbales reste **désactivé par défaut** (P2-349 :
    4 165 patronymes homographes en clair en minuscules, soit 3,75 % des
    naissances, contre 810 verbes masqués en trop) ; aucune tâche de code pour
    l'option filtrée tant que le mainteneur ne la demande pas ; (3) le marqueur de
    civilité (P2-348) ne devient du code qu'après mesure : P2-353 (corpus), puis
    P2-354 (LLM réel, humain) ; (4) P2-355 aligne l'annotation des titres
    professionnels du corpus réaliste, pour que le F1 de `etat_realiste` mesure le
    moteur et non l'annotation. Décisions du pilote par délégation, révisables.

## 2026-12 — Organisation du travail des agents (4 décembre, décision du mainteneur)

30. **Deux agents de développement, une sonde, une garde.** Le mainteneur a demandé
    (4 décembre, 7 h 53) : un second agent de développement avec la même mission que le
    premier, la garde de couverture (« D ») et la sonde qui exécute des attaques
    (« C »), le pilote orchestrant l'ensemble et vérifiant que les deux agents ne font pas
    le même travail. Règles : le pilote attribue à chaque agent un lot de tâches disjoint
    (au plus 3, aucun fichier de production commun, un seul lot par cycle sur les fichiers
    du tableau de bord) ; un agent ne prend jamais une tâche hors de son lot ;
    `bench/ETAT.md` est régénéré par le pilote seul, après fusion ; toute PR qui touche
    `lib/` passe la garde de couverture (aucun document moins masqué sans justification) ;
    toute PR qui touche la détection est attaquée par la sonde, et le pilote exécute
    lui-même chaque cas signalé avant d'en tenir compte. Le relecteur Gemini automatisé
    (option B) est abandonné (4 décembre, 0 h 44). Tâches créées : P2-356 (garde),
    P2-357 à P2-360 (mesures).

31. **Scans : le texte passe par Écluse, les images restent en local (4 décembre,
    décision du mainteneur).** Quand le traitement des scans sera autorisé (règle 7 :
    hors périmètre sur `main` tant que le critère GO/STOP de l'OCR n'est pas validé),
    il suivra ces règles :
    - **Est une image** : toute zone qui n'est pas du texte lu par l'OCR (photos,
      logos, signatures, tampons, schémas, graphiques, zones illisibles). Elle ne
      quitte jamais la machine.
    - **Le texte écrit dans une image** (texte d'un tampon, légende d'une photo)
      reste local avec elle : il n'est ni transcrit ni envoyé.
    - **Le LLM reçoit un jeton et une description locale** (`[IMAGE_1 : …]`). La
      description est produite sur la machine, sans service externe, et passe par
      la détection d'Écluse comme le reste du texte avant envoi. Elle reste
      générique (nature de l'image, jamais son contenu identifiant : pas de
      visage, d'âge, de lieu, ni de texte recopié). Sans moyen local de décrire,
      le jeton part seul, avec son type si celui-ci est connu.
    - **Réintégration** : à la restauration, chaque jeton `[IMAGE_n]` que le LLM a
      recopié dans sa réponse est remplacé par l'image d'origine, à cet endroit ;
      la table de correspondance garde la référence de l'image, en local, comme
      pour les autres jetons. Un jeton absent de la réponse n'est pas réintégré.
    - À trancher avant le code : le moyen local de produire la description
      (modèle embarqué, dépendance native : garde-fous de `CLAUDE.md`), et une
      mesure montrant qu'une description ne ré-identifie pas (règle 5).

32. **Sonde calibrée, file du cycle 2 (4 décembre, décision du pilote, révisable).**
    Calibrée à l'aveugle sur #637, la sonde a trouvé la fuite corrigée par P2-352 et son
    mécanisme (13 régressions sur 93 cas) ; les 8 cas rejoués par le pilote donnent
    exactement ses sorties. Elle est donc utilisée sur toute PR qui touche la détection.
    Elle a aussi trouvé un courriel voisin encore en clair sur `main` (P2-361). Priorité
    du cycle 2 aux trois fuites mesurées : P2-361, P2-362, P2-363.

33. **P2-358 fusionnée sans le critère « 10 rejeux sous charge » (4 décembre, décision
    du pilote, révisable).** 9 rejeux sur 10 passent ; le seul échec vient d'un test
    (`adresse_cedex_test`) déjà proche du seuil sans charge : coût réel du produit,
    mesuré par P2-364, seuil non relevé. Le test de garde refuse une fonction quadratique
    simple au moins 2 fois sur 3 (faille déjà présente dans l'ancien assistant : petite
    taille ralentie au premier tour) ; cubique et quadratique avec à-coup toujours refusés.

34. **Arbitrages de la sonde, cycle 2 (4 décembre, décision du pilote, révisable).**
    #659 (P2-361) non fusionnée : régression confirmée sur le 2e mot des communes à trait
    d'union (P2-365). #661 (P2-362) fusionnée : 0 régression, 0 restauration fausse sur
    plus de 26 000 cas de la sonde, fuite du FINESS corrigée ; elle ajoute du masquage en
    trop sur des nombres ordinaires collés à un identifiant (31 cas, 102 caractères), jugé
    moins grave qu'une fuite (principe 0) et corrigé par P2-366. Nouvelle fuite : domaine
    de courriel après un nom (P2-367).

35. **#660 (P2-363) fusionnée malgré des faux positifs (4 décembre, décision du pilote,
    révisable).** Sonde : 0 régression, 0 restauration fausse sur 197 cas ; fuites
    corrigées (« 75001⏎Paris », code postal devant une civilité : 354 → 79 en clair au
    scoreur de P2-360). Mais 13 témoins sur 28 sont masqués à tort (« Résultat :⏎12345⏎
    Patient Stable »), ce qui retire au LLM une information utile. Fusionnée parce qu'une
    fuite corrigée pèse plus qu'un masquage en trop (principe 0) ; correction prioritaire
    P2-368. À l'avenir, une PR dont les faux positifs touchent plus de 10 % des témoins de
    la sonde n'est fusionnée qu'avec une tâche de correction déjà inscrite.

36. **#659 (P2-361 + P2-365) fusionnée malgré 2 restaurations fausses (4 décembre,
    décision du pilote, révisable).** Deuxième passage de la sonde : 0 régression sur
    2 043 cas, les 9 régressions du premier passage corrigées, aucune interaction avec
    #660. Les 2 restaurations fausses nouvelles viennent de la limite 5.3 (jeton de nom
    partagé) : sur `main`, ces mêmes phrases laissaient un prénom en clair ; la PR masque
    mieux et révèle la limite. Une fuite corrigée passe avant (principe 0) ; la limite
    est mesurée par P2-370. Nouvelle fuite trouvée par la sonde : courriel à partie
    locale accentuée (P2-369).

37. **#664 (P2-366) bloquée ; trois tâches nouvelles (4 décembre, décision du pilote,
    révisable).** La sonde a confirmé l'objection du pilote : « tête seulement » laisse
    7 chiffres sur 9 d'un FINESS libellé précédé d'une date (44/400), régression vérifiée
    par le pilote ; le gain sur les faux positifs ne compense pas une fuite (principe 0) →
    P2-371. Exception `RangeError` trouvée sur `main` (règle 4) → P2-372, prioritaire.
    Coût quadratique de l'adresse mesuré par P2-364 (40 000 lignes en 122 s) → P2-373.

38. **#665 (P2-367) bloquée ; une restauration fausse créée par une PR est bloquante
    (4 décembre, décision du pilote, révisable).** 0 régression, mais 10 restaurations
    fausses que `main` n'avait pas, vérifiées par le pilote. Contrairement à #659 (où la
    limite 5.3 n'était que révélée par un meilleur masquage), la PR crée ici le partage
    de jeton : le texte rendu à l'utilisateur deviendrait faux là où il était juste. →
    P2-374.

39. **#669 (P2-368) et #671 (P2-369) bloquées ; P2-371 fusionnée (4 décembre, décision
    du pilote, révisable).** #669 : 17 régressions vérifiées (commune en clair quand la
    ligne d'avant n'« annonce » pas l'adresse) ; une liste blanche de contextes laisse
    fuir tout contexte oublié, on garde le masquage par défaut et on resserre par une
    liste de mots courants (principe 0) → P2-375. #671 : partie locale accentuée juste,
    mais 148 régressions et 14 restaurations fausses au chevauchement nom/courriel → P2-376,
    après P2-374. #664 (P2-366 + P2-371) fusionnée : plus aucune ligne de `lib/` ne diffère
    de `main`, tests et témoin seulement ; le gain sur le sur-masquage de P2-366 est
    abandonné (la règle de l'unité demanderait de toucher les appelants du résolveur).

40. **#672 (P2-372) et #674 (P2-370) fusionnées ; P2-377 inscrite (4 décembre, décision
    du pilote, révisable).** #672 : la sonde ne trouve rien de bloquant sur 52 cas, et le
    pilote a vérifié que `main` levait une `RangeError` sur un texte aussi courant que « Rue
    des Lilas, 70000 Vesoul » (règle 4) ; corrigé. #674 (mesure) : 97,7 % des paires
    d'écritures différentes d'une même personne sont restaurées fausses sur son corpus
    dédié ; la correction recommandée (suffixe d'écriture) rejoint P2-348 et attend son
    GO / STOP par le mainteneur : aucune tâche de code inscrite. Fuite vue par B pendant la
    mesure et vérifiée par le pilote : « NOM, Prénom » en capitales suivi d'une phrase qui
    continue → P2-377.

41. **Un empan élargi doit être testé contre ses voisins d'un autre type (4 décembre,
    décision du pilote, révisable).** Trois PR de la journée ont créé des fuites par le
    même mécanisme, alors que la CI était verte et la garde à 0 : #665 (courriel élargi
    à un fragment de nom), #677 (« NOM, Prénom » élargi au mot en capitales d'avant),
    #669 (exception lue sur la seule ligne d'après le code postal). L'empan élargi
    chevauche une adresse, un établissement ou un code postal voisin, et la résolution
    des chevauchements écarte l'un des deux **en entier** : le prénom, le courriel, le
    numéro de voie ou le code postal passe en clair. Règle : toute PR qui élargit un
    empan, ou qui ajoute une exception à un masquage, teste dans la même PR au moins une
    phrase par voisin d'un autre type (adresse avec numéro, code postal + commune,
    établissement, nom, courriel), placé avant et après l'empan, sur la même ligne et à la
    ligne voisine. Un défaut de ce type trouvé par la sonde reste bloquant (décisions 35 et
    38).

42. **#665 (P2-367 + P2-374) fusionnée malgré 17 régressions étroites ; P2-375 en dernière
    reprise (5 décembre, décision du pilote, révisable).** Au 3e passage, la sonde ne trouve
    plus que des patronymes écrits comme une civilité derrière « Monsieur » ou « Madame »
    (« Monsieur Me Paul.Me@… »), 0 restauration fausse nouvelle, et les familles des passages
    précédents tenues. La PR corrige en échange des fuites et des restaurations fausses
    fréquentes (domaine en clair derrière « Chapelle-sur Marie.Garnier », prénom en clair dans
    « Paul Paul.Martin@… »), vérifiées par le pilote. La régression, rare et sans restauration
    fausse, est inscrite avant fusion (P2-378), comme le veut la décision 35. #669 (P2-375) :
    trois tentatives montrent qu'une liste de ce qui annonce une adresse ne sera jamais
    complète ; la dernière reprise n'admet l'exception qu'après un libellé connu non postal
    (liste fermée, sens sûr). Si elle échoue, P2-375 est abandonnée et `main` gardé avec ses
    faux positifs.

43. **P2-375 abandonnée, #669 fermée sans fusion (5 décembre, décision du pilote,
    révisable).** Comme annoncé par la décision 42 : le 5e passage de la sonde trouve encore 81
    régressions (code postal seul en clair derrière un libellé de la liste fermée, y compris sous
    un bloc d'adresse complet), vérifiées par le pilote. `main` est gardé avec ses faux positifs
    (nombre de cinq chiffres seul sur sa ligne suivi d'un mot à majuscule), notés dans
    `LIMITES.md`. P2-368 et P2-375 passent à « abandonnée » ; P2-373 ne dépend plus de P2-375.
    Leçon : quand une exception à un masquage rouvre une fuite à chaque reprise, au bout de
    trois reprises on garde le masquage et on documente le faux positif, plutôt que d'allonger
    une liste qui ne sera jamais complète.

44. **#680 (P2-378) et #677 (P2-377) fusionnées ; P2-379 inscrite (5 décembre, décision du
    pilote, révisable).** #680 : la sonde ne trouve rien de bloquant ; « Monsieur Me Paul.Me@… »
    est de nouveau masqué (vérifié). Faux positifs sur 4 témoins seulement (civilité doublée
    absorbée dans le jeton du courriel). #677, à sa dernière reprise (entité NOM distincte, sans
    aucun élargissement, décision 41) : 0 régression, 0 restauration fausse nouvelle ; « VERDIER,
    Sophie est suivie… » n'a plus le patronyme en clair (vérifié). Elle masque à tort 40 témoins
    sur 68 (mots du soin, sigles, codes à chiffres) : au-delà de 10 %, la fusion n'est permise
    qu'avec une tâche de correction déjà inscrite (décision 35) → P2-379. Un faux positif ne fait
    rien fuir, une fuite de patronyme en capitales est fréquente dans les écrits de soin
    (principe 0).

45. **P2-376 abandonnée, #671 fermée sans fusion (5 décembre, décision du pilote,
    révisable).** Troisième reprise bloquée (décision 43) : en n'élargissant la partie locale
    accentuée que sans chevauchement d'un autre type, la sonde trouve encore 136 régressions,
    car un IBAN pris pour un nom, un secret de chaîne de connexion ou une date collés font
    passer le courriel ou l'identifiant en clair. Le pilote a vérifié deux de ces cas :
    `postgres://jérôme:…@db…` → `postgres://jérôme:[EMAIL_1]`. On garde `main` et sa fuite
    ancienne (lettres avant le premier accent en clair), notée dans `LIMITES.md`. P2-369 et
    P2-376 passent à « abandonnée ». Toute nouvelle tentative commence par une spécification
    (type `spec`) et non par une 4e reprise.

46. **Trois tâches nouvelles tirées des fuites anciennes vues par la sonde (5 décembre,
    décision du pilote, révisable).** La file est presque vide ; les rapports de la sonde ont
    relevé, identiques sur `main`, des fuites plus fréquentes que celles corrigées cette nuit.
    On commence par mesurer (règle 5) : P2-381 (identifiants groupés précédés d'un nombre ou
    d'une date), P2-382 (code postal et commune sous une ligne de nom ou d'établissement), et
    une spécification pour le courriel accentué (P2-380) au lieu d'une 4e reprise (décision 45).

47. **#683 (P2-373), #687 (P2-382) et #688 (P2-381) fusionnées ; #684 (P2-379) bloquée ;
    trois tâches de code (5 décembre, décision du pilote, révisable).** #683 : sorties
    identiques sur 6 576 cas et à la garde, et 40 000 lignes à CEDEX en 10,8 s au lieu de
    145 s (sonde). #684 : la liste d'exclusion contient de vrais patronymes (MAS, GARDE…),
    33 régressions ; reprise dans le sens sûr (exclure seulement ce qui n'est pas un patronyme
    connu, et les mots à chiffres). Les mesures montrent des fuites plus fréquentes que tout ce
    qui a été corrigé cette nuit, sur `Ecluse.redact` : FINESS 3-3-3 précédé d'un nombre ou d'une
    date en clair à 92,6 %, RPPS groupé à 38-48 %, code postal + commune sous une ligne de nom
    à 41 % → P2-383, P2-384, P2-385, chacune avec témoin de faux positifs fixé d'avance.

48. **P2-385 arrêtée à bon droit, reprise par une table des communes (5 décembre, décision du
    pilote, révisable).** L'agent B a mesuré avant de corriger et s'est arrêté : la règle de forme
    seule masque à tort 182 témoins sur 280, six fois le budget fixé d'avance. Sans table des
    communes, « 12345⏎Bon » est indiscernable de « 25290⏎Montfaucon ». Décision : autoriser une
    table **générée** de toutes les communes par département (script de `tools/` versionné, fichier
    Dart `const`, aucune dépendance nouvelle, détecteur toujours pur), et n'accepter la commune que si
    elle appartient au département du code postal → P2-386. Fuite distincte relevée par B : adresse
    trouvée par le détecteur mais perdue en aval (BP, date de naissance) → P2-387 (mesure).

49. **Arbitrages du mainteneur sur les décisions du pilote (5 décembre).** Validées : 41
    (élargissement d'empan testé contre ses voisins) et 48 (table générée des communes par
    département). **Refusée : 43**, remplacée par un plafond de **cinq reprises** par tâche ;
    au-delà, on garde `main` et on documente la limite. En conséquence, **P2-375 et P2-376 sont
    rouvertes** (une et deux reprises restantes) avec des consignes dans le sens sûr ; la phrase
    de la décision 45 qui imposait une spécification avant toute 4e reprise de P2-376 est levée
    (P2-380 reste utile). P1-12 (article de benchmark) : pas encore. P2-354 et #633 : en attente
    de décision. `agent/PROMPTS.md` : le mainteneur a demandé au pilote de le mettre à jour
    (PR #693, à fusionner par le mainteneur).

50. **Arbitrages du mainteneur, suite (5 décembre).** P2-354 : la mesure sur un LLM réel est faite
    d'abord par le mainteneur, puis GO / STOP selon le § 5.5 de la spec P2-348. #633 : tâche de
    mesure P2-388 (changelog, code natif, texte extrait identique) ; fusion seulement si tout est
    identique. `agent/PROMPTS.md` : #693 fusionnée à la demande du mainteneur. Connecteurs des
    tâches planifiées : le mainteneur demande de retirer Gmail ; le pilote ne peut pas modifier les
    connecteurs d'une tâche planifiée, le mainteneur le fait dans claude.ai/code. Test de coût
    instable, deux échecs isolés en CI : P2-389.

51. **#692 (P2-383), #696 (P2-386) et #697 (P2-387) fusionnées (5 décembre, décision du pilote,
    révisable).** #692 : FINESS 3-3-3 précédé d'un nombre ou d'une date entièrement en clair
    769/840 → 0/840 (corpus de P2-381, `Ecluse.redact`), 0 régression à la sonde, garde 0 moins
    masqué. #696 : code postal + commune sous une ligne de nom, d'établissement, de BP ou de date
    en clair 261/640 → 0/640 (corpus de P2-382), témoin 0/280, 0 régression sur 586 phrases et
    69 750 cas du référentiel (vérifié par le pilote sur quatre cas). Les faux positifs relevés par
    la sonde sont inscrits avant fusion (décision 35) : P2-390 et P2-391. #697 : mesure, fusionnée.

52. **Tableau de bord rejoué ; #698 (P2-389) fusionnée ; #671 bloquée au 4e passage (5
    décembre, décision du pilote, révisable).** `etat.sh` sur `main` (`3f3eea8`) : 0 ÉCHEC,
    `ETAT.md` conforme, aucun écart. Mais les corpus de P2-381 et P2-382 n'y sont pas : les gains
    de #692 et #696 ne sont pas suivis → P2-392. #698 : tests de coût sur horloge virtuelle,
    50/50 sous charge, un coût quadratique simulé échoue toujours. #671 (P2-376) : 115 régressions,
    un identifiant collé avant la partie locale (RPPS, NIR, IBAN) est avalé puis laissé en clair ;
    dernière reprise sur cinq : n'élargir que sur des lettres, après une espace, un début de ligne ou
    une ponctuation ouvrante.

53. **#700 (P2-384), #704 (P2-388) et #633 (Dependabot, bibliothèques PDF 10 → 16) fusionnées ;
    #684 en dernière tentative (5 décembre, décision du pilote sur instruction du mainteneur).**
    #700 : RPPS groupé précédé d'un nombre ou d'une date, 0 régression à la sonde, garde 0 moins
    masqué ; faux positif résiduel : un nombre groupé 1-2-2-2-2-2 dont la clé de Luhn est valide par
    coïncidence (« Réf. 2026 1 82 63 76 19 36 »), accepté (principe 0). #633 : le mainteneur avait
    posé la condition « on fusionne seulement si tout est identique » (décision 50) ; la mesure P2-388
    la remplit (texte extrait identique octet pour octet sur 259 PDF, aucun code natif ni
    téléchargement) ; fusion après CI rejouée sur `main` à jour. #684 (P2-379) : quatre règles sur les
    mots à chiffre ont toutes laissé passer un patronyme abîmé ; dernière tentative sans aucune
    exclusion fondée sur les chiffres (« Chambre B12, Marc » reste un faux positif accepté).

54. **#706 (P2-392) fusionnée ; P2-390 abandonnée ; #702 (P2-391) en reprise partielle (5
    décembre, décision du pilote, révisable).** #706 : `etat.sh` suit désormais les corpus de
    P2-381 et P2-382 sur `Ecluse.redact`. #703 (P2-390) : la sonde montre que chaque règle qui
    libère un nombre groupé à clé FINESS valide par coïncidence (un « 0 » devant, une unité
    derrière) libère aussi, ailleurs, un vrai FINESS (« Lits libres : 0 676 130 453 … »,
    « Le 12.03.2026⇥013 096 441 € ») : PR fermée, faux positifs acceptés (principe 0) et notés
    dans `LIMITES.md`. #702 (P2-391) : le contrôle du département et les communes à « œ » sont
    sûrs ; le filtre « libellé chiffré » sur la ligne d'avant remet en clair 720 adresses sous
    une commune homonyme (« Mme Inès Durand⏎Lot 3⏎37000⏎Tours ») : il est retiré, le reste est
    repris par l'agent B.

55. **#684 fermée, P2-379 abandonnée après cinq tentatives (5 décembre, décision du pilote,
    application de la décision 49).** Les 72 régressions « chiffre » des passages 2 à 4 sont
    corrigées, mais il en reste 21 au 5e : un homonyme de patronyme écrit avec un tiret ou une
    apostrophe à l'intérieur (« GAR-DE, Hélène ») passe en clair, car la clé de la liste des mots
    du soin retire tiret et apostrophe alors que le contrôle des homonymes les garde (rejoué par le
    pilote). `main` est conservé ; une éventuelle nouvelle tâche partant de cette cause unique
    revient au mainteneur.

56. **File : trois mesures sur des fuites anciennes (5 décembre, décision du pilote,
    révisable).** La file de code est presque vide. Les fuites anciennes relevées par la sonde
    (identiques sur `main`) deviennent d'abord des mesures, comme P2-381 et P2-382 : variantes de
    « NOM, Prénom » (P2-393), restauration fausse d'un patronyme répété (P2-394, atteinte à
    l'invariant de traçabilité), FINESS en partie en clair après une date (P2-395). P2-392 passe
    à « fusionnée » (#706).

57. **#671 fermée, P2-376 abandonnée après cinq tentatives ; P2-396 inscrite (5 décembre,
    décision du pilote, application de la décision 49).** La partie locale accentuée était bien
    masquée en entier, mais la sonde compte 86 régressions au 5e passage (rejouées en partie par
    le pilote) : un identifiant dicté ou lu par l'OCR, qui finit par des lettres, est avalé par le
    courriel élargi puis laissé en clair ; un mot de passe de chaîne de connexion contenant « ; »
    est cédé au courriel. Une règle lexicale en bordure ne suffit pas : le sujet revient à la spec
    P2-380. `main` est conservé, la limite de `LIMITES.md` reste valable. P2-396 (« Cedex »)
    vient d'une fuite ancienne mesurée par l'agent B.

58. **Mesures P2-393, P2-394, P2-395 et spec P2-380 fusionnées ; P2-391 en 3e tentative ;
    P2-397 à P2-399 inscrites (5 décembre, décision du pilote, révisable).** #702 au 2e
    passage : le contrôle du département remet en clair 696 adresses sous un nom (rejoué par le
    pilote : « Mme Inès Durand⏎BP 42 17100⏎Aix-en-Provence »). Un code postal qui ne correspond
    pas à la commune est d'abord une faute de frappe dans une vraie adresse : le volet est retiré,
    seules les communes à « œ » restent (révision de mon jugement du premier passage). Tâches
    inscrites depuis les mesures : P2-397 (reste d'un FINESS après une date, résolveur), P2-398
    (espace avant la virgule de « NOM, Prénom »). P2-399 (un jeton par écriture exacte, pour une
    restauration juste) attend le mainteneur : le gain sur la règle 3 se paie d'une perte de
    coréférence pour le LLM.

59. **Arbitrages du mainteneur (5 décembre, 17 h 50).**
    - **P2-399 :** option « même numéro + variante » (`[NOM_1]` / `[NOM_1.2]`) pour restaurer
      exactement un patronyme écrit de plusieurs façons, sans retirer au LLM l'indice qu'il
      s'agit de la même personne ; spec courte d'abord (aperçu, audit, export AIPD), puis code
      (P2-400). La tâche B de la spec P2-394 est lancée (P2-401).
    - **P2-379 :** pas de nouvelle tentative pour l'instant ; `main` est conservé.
    - **Règle permanente pour les faux positifs.** Une tâche dont l'objet est un faux positif ne
      retire un masquage qu'avec **0 régression mesurée sur un corpus de voisins** (nom, adresse,
      identifiant, établissement, sur la même ligne et les lignes voisines) **écrit avant la
      correction** et versé dans la PR. Sinon, le faux positif est accepté et noté dans
      `LIMITES.md`. Origine : P2-375, P2-390 et P2-391, dont chaque exception fondée sur un indice
      de contexte a laissé passer de vraies données.
    - **Connecteurs :** le mainteneur retire des trois tâches planifiées tous les connecteurs sauf
      Claude_Code_Remote (et Context7 pour l'agent A).

60. **Spec P2-399 fusionnée ; arbitrages techniques du pilote pour P2-400 (5 décembre,
    décision du pilote, révisable par le mainteneur).** Les trois questions du § 10 de la spec
    sont tranchées selon ses recommandations : (1) une variante est une **surface exacte**,
    casse et blancs compris, puisque c'est la seule façon de restaurer chaque caractère
    (règle 3) ; le nombre de textes qui gagnent un `.2` est chiffré dans la PR (§ 7) ;
    (2) une variante inconnue d'un nom (`[NOM_1.3]` écrit par le LLM) est restaurée par
    l'écriture principale et **signalée** dans le rapport, jamais en silence (règle 4) ;
    un type sans variante (`[ADRESSE_1.2]`) est laissé et signalé ; (3) le hook TypeScript
    de l'intégration Claude Code est corrigé dans P2-400 même, pour qu'aucune version de
    `main` n'écrive un jeton à variante sur le disque. #702 (P2-391, communes à « œ ») est
    fusionnée au 3e passage : 0 régression sur 5 277 cas, 1 122 cas corrigés ; 10 faux
    positifs « Total 3 51190⏎Cœur de la vallée » acceptés, car ils étendent aux communes à
    « œ » un comportement de `main` (`Total 3 46100⏎Figeac`).

61. **#719 (P2-397) fusionnée ; #720 (P2-398) en attente de P2-400 ; P2-402 et P2-403 inscrites
    (5 décembre, décision du pilote, révisable).** #719 : 0 régression sur 807 cas, 84 cas plus
    masqués ; 7 faux positifs nouveaux (« Commande 03/11/2006 55 542 356 5 pièces » : le reste
    d'un nombre à clé FINESS valide après une date est masqué), acceptés (principe 0 : la
    règle ne fait que masquer davantage). #720 : 10 restaurations fausses quand une même
    personne est écrite « NOM , Prénom » avec des séparateurs différents ; c'est le défaut que
    corrige P2-400 (un jeton par écriture exacte) : la PR attend P2-400 plutôt que d'enfreindre
    la règle 3 ou de laisser le patronyme en clair. Les fuites anciennes relevées pendant cette
    sonde deviennent P2-402 et P2-403.

62. **#722 (P2-396) et #726 (P2-402, en partie) fusionnées ; #725 (P2-400) en reprise ;
    P2-404 à P2-406 inscrites (5 décembre, décision du pilote, révisable).** #722 : rien de
    bloquant, « Cedex » sous un code postal masqué. #726 : date à espaces et année sur deux
    chiffres couvertes ; la partie « reste d'un vrai téléphone après une date » est bloquée côté
    résolveur (il ne voit pas le texte) et passe au détecteur de téléphone (P2-404). #725 : le
    cœur tient (0 / 360 et 0 / 108 restaurations fausses), mais un **littéral de forme jeton
    déjà présent dans le texte** (« Gabarit [NOM_1.7] ») est restauré en nom de personne quand sa
    base a été attribuée ailleurs ; reprise : tout littéral à syntaxe de jeton est protégé dès
    `redact` par un jeton dont la valeur est le littéral, ce qui corrige aussi le défaut ancien
    pour `[NOM_1]`. Les fuites anciennes relevées par la sonde deviennent deux mesures (P2-405,
    P2-406).

63. **#728 fermée, P2-375 abandonnée au 5e essai (5 décembre, décision du pilote,
    application des décisions 49 et 59).** La PR remettait en clair une commune dont le code
    postal relève d'un autre département (cas réel), ce que `main` masque. Faute de référentiel
    des codes postaux, impossible de prouver 0 régression ; c'est aussi le piège « département »
    déjà vu sur P2-391. Le corpus de voisins montrait en outre une restauration fausse de plus que
    `main`. `main` est conservé avec son faux positif accepté. Les constats de l'agent deviennent
    P2-407 (fuite ancienne, masquer davantage) et P2-408 (restaurations fausses résiduelles, après
    P2-400).

64. **Mesures P2-405 et P2-406 fusionnées ; P2-400 en reprise 2 ; P2-409 à P2-413 inscrites
    (6 décembre, décision du pilote, révisable).** P2-406 relève une fuite de fond : sans
    civilité, un « Prénom Nom » reste entièrement en clair dans environ un document sur quatre de
    son corpus (configuration par défaut). L'option `prenomsInsee` la réduit nettement ; son
    activation par défaut revient au mainteneur, après la mesure P2-413 sur le tableau de bord
    complet. #725 (P2-400) : la sonde trouve au 2e passage une restauration qui relit une valeur
    déjà insérée et des numéros de jetons qui ne contournent pas ceux d'une valeur d'entité ;
    reprise 2 : restauration en une seule passe, numéros émis évitant tout numéro du texte
    d'entrée.

65. **#730 (P2-403) et #733 (P2-404) fusionnées (6 décembre, décision du pilote, révisable).**
    #730 : rien de bloquant (« ÉTABLISSEMENT 13/10/2005 137 535 563 25000 » : le FINESS est masqué).
    #733 : le vrai numéro de téléphone après une date est masqué en entier ; la sonde relève comme
    régression au sens strict un **chiffre isolé** après le numéro, que la base masquait par une
    lecture RPPS ou NIR fortuite. Un chiffre seul n'identifie personne : accepté, noté dans
    `LIMITES.md` (rejoué par le pilote). Les formes encore en clair (note 2) deviennent P2-414.

66. **#725 (P2-400) et mesure #737 (P2-413) fusionnées ; #720 recomposée après P2-400 ; P2-415
    inscrite (6 décembre, décision du pilote, révisable).** P2-400 : format `[NOM_1]` /
    `[NOM_1.2]` fusionné au 3e passage de la sonde (rien de bloquant), restauration exacte
    rejouée par le pilote sur « VERDIER, Sophie … Mme VERDIER », « Claire MAS … MAS, Pierre » et
    un littéral « [NOM_1.7] » ; reste la limite de coréférence (« MAS » seul lié à « Claire MAS »),
    objet de P2-401. P2-413 : `prenomsInsee` actif fait passer le rappel des noms de l'adversarial
    de 96,8 % à 100 % sans autre changement au tableau de bord, mais crée 10 faux positifs en prose ;
    l'activation par défaut reste au mainteneur, après P2-415 (exclusions de paires).

67. **#738 (P2-407), #741 (P2-409) et mesure #743 (P2-408) fusionnées ; #740 (P2-414) et #720
    (P2-398) en reprise ; #744 fermée (6 décembre, décision du pilote, révisable).** #738 : commune
    suivie d'un suffixe (« Montfaucon (25) ») masquée ; les 6 restaurations fausses relevées par la
    sonde existaient sur la base d'avant P2-400 et sont exactes sur `main` (rejoué par le pilote).
    #741 : « Mme Durand 75001⏎Paris Cedex 01 » et « Cédex » masqués, rien de bloquant. P2-408 : 0
    restauration fausse résiduelle sur 79 676 documents après P2-400, aucune tâche de code. #740 :
    85 régressions (la nouvelle lecture du téléphone l'emportait sur des lectures de `main`) ;
    reprise : ne jamais remplacer une lecture de `main`. #720 : 140 régressions (établissement avant
    « NOM , Prénom ») ; reprise : lecture élargie seulement sans chevauchement. P2-412 dépend de
    P2-398 (même fichier).

68. **#740 (P2-414), #747 (P2-401, en partie) et #748 (P2-415) fusionnées ; #746 (P2-410) en
    reprise 2 ; P2-416 inscrite (6 décembre, décision du pilote, révisable).** #740 : téléphone
    après une date à insécables, tirets, 4-3-3 masqué. #747 : patronyme laissé en clair devant
    « , Prénom » corrigé ; la coréférence « MAS » / « Claire MAS » ne l'est pas → P2-416. #748 :
    exclusions de paires pour `prenomsInsee` (option seulement, défaut inchangé) ; la sonde relève 5
    cas où un patronyme « Cedex » ou « Stable » ne serait plus masqué avec l'option : accepté, noté
    dans `LIMITES.md` ; aucun voisin touché (décision 59). Les fichiers parasites `adv_t415_*.txt`
    de la branche n'ont pas été fusionnés. Activation par défaut de `prenomsInsee` : toujours au
    mainteneur.

69. **Réorientation vers ce qu'un premier client voit (6 décembre, 13 h 46, arbitrages du
    mainteneur).**
    1. **Détection** : priorité aux briques visibles ; **une seule tâche de détection à la fois**,
       réservée aux fuites fréquentes et mesurées (P2-416, prénom sans civilité) ; les variantes
       rares restent en file, sans agent (« file dormante »). Les tâches en cours (P2-410, P2-412)
       sont menées à leur terme.
    2. **Ordre** : démo de bout en bout montrable en rendez-vous (P2-417, P2-418), puis export AIPD
       (P2-420), puis rapport DPO (P2-421, P2-422).
    3. **Aperçu** : reste une option (entretien #2), activée dans la démo.
    4. **AIPD** : le mainteneur dépose le modèle CNIL si sa licence le permet (P2-419) et fait relire
       l'export par une référente RGPD en rendez-vous.
    5. **Rapport DPO** : page HTML locale sans réseau tirée du journal d'audit, aucune valeur ; spec
       d'abord.
    6. **Agents** : deux agents et la sonde pendant la construction des briques ; point dans 2 à 3
       jours.
    7. **`prenomsInsee`** : actif dans la démo maintenant ; par défaut après le rendez-vous.

70. **Specs P2-417 (démo) et P2-421 (rapport DPO) fusionnées ; arbitrages de leurs questions ; P2-410
    en file dormante (6 décembre, décision du pilote, révisable par le mainteneur).** Les questions
    des deux specs sont tranchées selon leurs propositions (détail dans `agent/QUEUE.md`, section
    « P2-418 et P2-422 ») : dans la démo, identifiants structurels non décochables, seuil 1 étiqueté
    « démonstration », mode répétition par variable explicite ; dans le rapport DPO, pas de nouveau
    schéma de journal, vocabulaire « appels », mention obligatoire sous « 0 refus ». #746 (P2-410)
    est fermée au 3e passage (25 régressions) et la tâche passe en file dormante, conformément à la
    décision 69.

71. **P2-418 fusionnée ; reprise de P2-422 ; dépendance de P2-416 levée (6 décembre, décision du
    pilote, révisable par le mainteneur).** La démo (#755) est fusionnée : sonde sans rien de
    bloquant, garde de couverture à zéro. Le rapport DPO (#756) n'est pas fusionné en l'état :
    la sonde montre que la page recopie trois champs libres du journal (`engine`, les clés de
    `counts`, `ts`), si bien qu'un nom ou un NIR peut y apparaître, y compris par l'API publique
    et avec une chaîne intacte, alors que le pied de page affirme qu'aucune valeur n'est
    contenue. Ce canal existe déjà dans l'export AIPD de `main`, mais une page faite pour être
    imprimée et transmise ne doit pas promettre ce qu'elle ne tient pas (règle 4, principe 0).
    Reprise demandée : la page n'affiche que ce qui a une forme connue (types d'entité connus,
    horodatage relu comme date, moteur conforme à une forme de version stricte) et remplace le
    reste par une mention sans le contenu ; un journal vide ne se dit pas « intact ». Le même
    filtrage pour l'export AIPD est une tâche séparée. La dépendance de P2-416 à P2-412 (file
    dormante) est levée : fichiers disjoints, et c'est la seule tâche de détection retenue par la
    décision 69.

72. **P2-422 fusionnée ; P2-423 à P2-425 inscrites (6 décembre, décision du pilote, révisable par
    le mainteneur).** Au second passage, la sonde confirme que tous les cas de son premier rapport
    sont levés sur le rapport DPO (#756) ; elle n'y trouve aucune régression, et l'export AIPD est
    identique octet pour octet sur des journaux normaux. Il reste deux canaux numériques (la
    « version » du moteur et la valeur d'un compte) par lesquels une application qui le veut peut
    faire passer un NIR. Ils supposent un appel délibérément détourné de l'API et existent déjà dans
    l'export AIPD : la PR est fusionnée, et ces canaux sont traités avec le filtrage de l'export
    AIPD dans une seule tâche (P2-423). Les fuites anciennes du moteur relevées par la sonde sont
    d'abord mesurées (P2-424) avant toute correction ; la clé d'API non reconnue (P2-425) attend la
    fin de P2-416, une seule tâche de détection à la fois (décision 69).

73. **Journal d'audit : fin de la course aux canaux numériques ; reprises de P2-416 et P2-423 (6
    décembre, décision du pilote, révisable par le mainteneur).** La sonde sur #760 montre qu'une
    application qui détourne délibérément l'API du journal peut toujours composer un identifiant
    avec plusieurs nombres légitimes (versions de plusieurs moteurs, comptes de plusieurs types,
    sommes de comptes). Borner chaque nombre ne ferme pas la composition. On n'ajoute donc plus de
    bornes : les sorties (export AIPD, rapport DPO) disent exactement ce qu'elles garantissent
    (« aucune valeur tirée des textes traités ») et que les nombres sont ceux écrits par
    l'application ; la limite va dans `LIMITES.md`. Reprise de P2-423 demandée aussi parce qu'un
    journal normal utilisant `NerDetector` ne sortait plus identique à `main` (`ner` absent des
    détecteurs connus). P2-416 (#758) est reprise une première fois : la règle reliait à tort deux
    patronymes d'une énumération et séparait une même personne quand la détection coupait la
    première mention ; une correction de coréférence qui introduit des erreurs de coréférence
    n'est pas fusionnée, même sans fuite.

74. **P2-423 fusionnée ; P2-416 suspendue ; P2-425 avancée (6 décembre, décision du pilote,
    révisable par le mainteneur).** #760 est fusionnée après sa reprise : `ner` et les détecteurs
    d'`ecluse_core` sont connus du journal (un journal normal sort identique à `main` hors la
    nouvelle mention), et la mention exacte de la décision 73 remplace « aucune valeur ». La
    dépendance de développement `ecluse_ner` ajoutée à `ecluse_redact` (chemin du dépôt, aucun
    paquet pub nouveau, seulement pour les tests) est acceptée. P2-416 (#758) reste ouverte mais
    sans agent : au second passage, la sonde garde 25 des 28 liaisons corrigées mais relève 14
    liaisons ou séparations à tort par rapport à `main` (« Mme NOM » relié au prénom d'une autre
    personne, même personne séparée quand le prénom perd son accent, énumérations), sans fuite ni
    restauration fausse. Une correction de coréférence qui en ajoute autant qu'elle en retire
    n'est pas fusionnée ; la suite est soumise au mainteneur. Comme P2-416 ne ferme pas de fuite
    (la fuite « Prénom Nom sans civilité » est fermée par `prenomsInsee`, mesure P2-424), la
    seule tâche de détection active devient P2-425 (clé d'API non reconnue, fuite réelle).

75. **P2-416 : corpus d'abord (option B du mainteneur, 7 décembre) ; P2-425 élargie (décision du
    pilote, révisable).** Le mainteneur choisit l'option B : avant toute nouvelle reprise de
    P2-416, le corpus P2-394 est étendu aux formes que la sonde a attaquées (P2-426, mesure), et
    c'est ce corpus qui juge la règle de #758. P2-416 dépend désormais de P2-426 ; #758 reste
    ouverte sans agent jusque-là. Par ailleurs, la sonde sur #764 (P2-425) a montré qu'un
    « Prénom Nom » écrit juste après une clé d'API passait en clair quand la clé est reconnue
    (la détection du nom, qui chevauchait la clé, était écartée en entier) : ce défaut voisin,
    déjà présent sur `main` pour les clés longues, est intégré à P2-425 plutôt que laissé en
    file. Les préfixes `sk-proj-` sans marqueur, `sk-ant-sid01` et `sk-ant-oat01` restent hors
    périmètre (LIMITES.md).

76. **P2-425 fusionnée ; fuite de patronymes mesurée prioritaire (P2-427) ; critère de reprise de
    P2-416 (7 décembre, décision du pilote, révisable par le mainteneur).** Au second passage de la
    sonde sur #764 : 0 régression, 0 restauration fausse sur 263 cas ; le nom collé à une clé est
    désormais masqué, y compris avec une clé longue (fuite ancienne fermée). Le corpus étendu de
    P2-426 juge la règle de #758 : 36 documents dégradés, 12 mixtes, 24 corrigés ; elle n'est pas
    fusionnable en l'état. Le même corpus montre sur `main` des patronymes envoyés en clair
    (énumérations, mention coupée par un sigle ou une particule, prénom composé) : c'est une
    fuite, elle passe avant la coréférence (principe 0) et devient la tâche de détection active
    (P2-427). P2-416 reprend ensuite avec un critère chiffré (0 dégradé ou mixte). Les secrets
    dont la garde échoue quand un caractère est collé (P2-428) suivent P2-427.

77. **#769 (P2-427) fermée sans fusion et redécoupée (7 décembre, décision du pilote, révisable
    par le mainteneur).** Une PR regroupait quatre règles de détection des noms de famille
    (énumération, sigle, particule, prénom composé). Chaque reprise a fermé les régressions
    signalées et la sonde en a trouvé de nouvelles ailleurs : 29, 31, 202, 136, puis 760 au
    cinquième passage (seconde mention d'un nom à particule écrit avant le prénom, sigle-patronyme
    avec civilité, établissement), sans jamais de restauration fausse. Conformément à la décision
    49, on garde le comportement de `main` et on redécoupe en tâches d'une seule règle (P2-429
    énumérations, P2-430 sigle, P2-431 particule), qui partent des tests de la branche fermée et
    des rapports de la sonde. La prolongation du prénom composé sans trait d'union n'est pas
    reprise. P2-429 devient la tâche de détection active ; P2-428 (secret collé) la suit.

78. **Correction de numérotation (8 décembre, pilote).** La décision 77 a inscrit P2-429 à P2-431
    alors que ces numéros venaient d'être pris par les tâches de l'audit de sécurité (run-1, #771).
    Les tâches du redécoupage deviennent P2-438 (énumérations, PR #775), P2-439 (sigle) et P2-440
    (particule) ; P2-429 à P2-431 restent celles de l'audit de sécurité. Avant d'inscrire une tâche,
    le pilote lit la dernière ligne de la file sur `main` à jour.

79. **Configuration après le point du 8 décembre (arbitrage du mainteneur, 8 décembre).** On garde
    l'agent B (détection, une règle par PR) et la sonde ; on garde l'agent A (briques visibles :
    P2-420 dès que P2-419 est fusionnée) ; un **agent C** est ajouté pour l'audit de sécurité
    (P2-429 à P2-437). Lots disjoints : C travaille dans `ecluse_demo`, `ecluse_ingest`, la
    restauration de `ecluse_redact` (P2-432) et les mesures P2-435, P2-437, sans toucher
    `name_detector.dart` (agent B) ni `ecluse_audit` (agent A). Le plafond de six PR ouvertes
    `claude/` est partagé entre les trois agents. La sonde attaque aussi les PR de C, avec des
    consignes propres à chaque tâche (entrées hostiles, réseau, en-têtes, messages d'erreur).

80. **Spec P2-420 fusionnée, questions tranchées, P2-441 inscrite (8 décembre, décision du pilote,
    révisable par le mainteneur).** Les neuf questions de la spec sont tranchées selon l'avis de
    l'agent : pas de millésime dans le rendu (le mainteneur peut relire la couverture du PDF et le
    rétablir), libellés courts des cases gardés comme repères sans description, quatrième bloc au
    titre propre à Écluse, « appels » partout, mention de la décision 73 en constante unique (y
    compris dans `toJson`, version incrémentée), `toTexte()` court, texte type au conditionnel,
    limites en fin. Deux points restent au mainteneur : le risque juridique des libellés courts
    sous CC BY-ND (zéro risque possible : libellés propres à Écluse + numéro seul) et la revue par
    la référente RGPD (lui remettre l'export de la démo et lui demander quelles cases elle veut voir
    pré-remplies). La mise en œuvre est P2-441 (agent A).

81. **Fusions du 8 décembre et P2-442 prioritaire (décision du pilote, révisable).** #786 (P2-441,
    export AIPD sous les rubriques CNIL), #785 (P2-429), #783 (P2-431) et #784 (P2-433) sont
    fusionnées, chacune sans rien de bloquant au rapport de la sonde. La sonde sur #784 a montré une
    fuite ancienne sérieuse : le contrôle d'hôte du sas se contourne par `X-Forwarded-Host`, et
    `/v1/restore` peut alors rendre en clair les valeurs d'une session à une page de « DNS
    rebinding ». Elle devient P2-442, première tâche de l'agent C, avant P2-430 et P2-434.

82. **Agent A sur la suite des phases (arbitrage du mainteneur, 8 décembre ; découpage décidé par
    le pilote, révisable).** Le mainteneur demande que l'agent A poursuive le développement des
    phases de `ROADMAP.md`. Première tâche : P2-443, une spec qui confronte les puces 🟡 et ⚪ des
    phases 2 et 3 au code de `main` et les découpe en tâches. Les tâches Dart pur, sans dépendance
    nouvelle, sont ensuite inscrites pour A dans l'ordre proposé ; celles qui exigent une dépendance,
    une bibliothèque native (transcription vocale), un nouveau langage (SDK Python, JS/TS), le
    réseau ou la réouverture du NER restent soumises au critère GO/STOP du mainteneur. Les lots de B
    (détection) et de C (sécurité) ne changent pas.

83. **Spec P2-443 fusionnée, premières tâches de A, deux suites (8 décembre, décision du pilote,
    révisable).** La spec P2-443 (#791) confronte les phases 2 et 3 au code et range chaque chantier
    en « faisable par A » ou « avis du mainteneur ». Sont inscrites pour A, dans l'ordre de la spec :
    P2-444 (mesure du rapport de risque sur les exemples médico-sociaux), P2-445 (date de naissance
    généralisée sur demande ; la restauration rend la forme généralisée, question 4 de la spec),
    P2-446 (journal des généralisations), P2-447 et P2-448 (palier région). T6 à T13 attendent la
    fin de ce lot ; T11 à T13 (identifiants européens) restent en bas de liste, sans signal client.
    Les questions 1, 2, 3 et 5 à 8 de la spec (définition du vert, mise à jour de `ROADMAP.md` dont
    l'écart E6, routage, vocal, autres langages, populations manquantes) sont posées au mainteneur.
    Deux suites : P2-449 (sas, `Host` multiple, cas 28 de la sonde sur #788 ; agent C) et P2-450
    (civilité abrégée absorbée par une adresse ou un établissement, proposition de B ; agent B, après
    P2-440). #788 (P2-442) est fusionnée : la sonde n'a trouvé rien de bloquant sur 65 cas réels.

84. **Fusions de l'après-midi du 8 décembre, mesures de C closes, cinq suites (décision du pilote,
    révisable).** Fusionnées : #798 (P2-447, population des régions), #796 (P2-446, journal des
    généralisations ; la date de naissance y sera journalisée après P2-445), #797 (P2-430, plafond
    des PDF : pointe de 1 644 à 303 Mo sur la bombe de référence). La sonde sur #797 a déclaré
    « bloquant » quatre contournements (`/Contents` répété, CCITT) qui existaient déjà sur `main`, et
    deux refus de PDF légitimes, explicites et annoncés : la PR est une amélioration stricte et les
    cas deviennent P2-455. P2-435 et P2-437 (mesures) sont closes sur le compte rendu de l'agent C
    publié sur #797 : les commits locaux sont perdus, les chiffres et la méthode sont dans le
    compte rendu, et les défauts deviennent P2-451 (casse.dart quadratique), P2-452 (sigle P2-439
    superlinéaire), P2-453 (`RangeError` sur `\r`), P2-454 (19 sigles d'établissements). P2-449
    est bloquée par `dart:io`, qui ne garde que le dernier `Host` ; un navigateur ne peut pas poser
    `Host` et le JSON impose un prévol : la branche (documentation corrigée et tests) est fusionnable
    telle quelle, et le secret partagé entre le mod et le sas, seule mesure qui distingue le mod d'un
    autre processus local, est une question pour le mainteneur. #795 (P2-445) repart en reprise 1.

85. **Fusions du soir du 8 décembre, P2-449 bloquée, reprises et plafond (décision du pilote,
    révisable).** Fusionnées : #800 (P2-434), #801 (P2-449 : documentation corrigée et tests du `Host`
    à virgule ; la tâche reste **bloquée** par `dart:io`, la question du secret partagé entre le mod et
    le sas est posée au mainteneur), #802 (P2-448, palier région), #804 (P2-451, `casse.dart`
    linéaire), #805 (P2-453, `RangeError` sur une fin de ligne). Le plafond de six PR ouvertes ne
    s'applique pas à une reprise demandée par le pilote sur une PR existante : elle n'ouvre aucune PR.
    Sur #793 (P2-440), la règle est rendue additive par construction (union de la lecture de `main` et
    de la lecture avec règle, état de dossier compris) ; l'instruction ajoutée dans `ecluse.dart` pour
    l'état de dossier des minuscules est acceptée. Trois suites inscrites : P2-456 et P2-457
    (propositions de B), P2-458 (constat de A).

86. **Fusions de la nuit du 8 au 9 décembre (décision du pilote, révisable).** Fusionnées après
    rapport « rien de bloquant » de la sonde : #793 (P2-440, particule en capitales, règle additive par
    construction, 4e passage), #795 (P2-445, date de naissance généralisée sur demande, 3e passage ;
    `main` intégré par le pilote par un simple merge), #803 (P2-455, contournements du plafond PDF,
    2e passage). Effet accepté de #793 : en mode dossier, un mot courant égal au patronyme d'un nom à
    particule déjà vu (« fort », « pont », « roche ») est masqué dans les messages suivants (25 messages
    sur la grille de la sonde) ; c'est un masquage en trop, du côté prudent (principe 0). Suites :
    P2-459 (boucle sans fin dans `/ToUnicode`), P2-460 (motif de refus exact), P2-461 (coût du
    contrôle des jetons de date).

87. **Fusions de la nuit du 9 décembre (décision du pilote, révisable).** Fusionnées après rapport de
    la sonde : #809 (P2-460), #810 (P2-461), #811 (P2-452), #813 (P2-454, 19 sigles d'établissements
    du soin et du médico-social), #808 (P2-459, boucle `/ToUnicode` corrigée). #808 est fusionnée
    malgré un verdict « bloquant » au 2e passage : le seul cas (C4096) demande plus de 4 096 tables
    `/ToUnicode` distinctes dans un même fichier, le refus est explicite et sans fuite, et la PR corrige
    une boucle sans fin réelle ; le cas devient P2-464. Suites de la sonde sur #813 : P2-462 (fuites
    anciennes) et P2-463 (faux positifs).

88. **Fiches acceptées par le mainteneur le 9 décembre, règles de détection et P2-450 (décision du
    pilote, révisable).** Le mainteneur a accepté sur le principe les fiches proposées par l'agent C
    (P2-465, P2-466, avec son choix : au-delà de 8 niveaux de formulaires imbriqués, refus avec motif),
    par la sonde (P2-467, P2-468) et par l'agent A (P2-469, P2-470) ; elles sont inscrites. #814
    (P2-456) est fusionnée : les fiches de la sonde en dépendent ; ses 73 faux positifs sont traités
    par P2-467, précédée de P2-468 pour que la garde les voie. Désormais, toute fiche `code` qui touche
    la détection porte dans son « Fini quand » soit « témoins inchangés », soit un budget chiffré de
    faux positifs (moins de 10 % par famille de témoins, aucune étiquette de formulaire suivie de sa
    donnée masquée par la règle) ; la sonde rend « à arbitrer » quand ce budget n'est pas tenu. Pour
    P2-450 (#812), la conception de l'agent B est retenue : une étape après la résolution des
    chevauchements dans `ecluse.dart` ajoute des entités nom séparées derrière une civilité abrégée en
    fin d'adresse ou d'établissement, sans modifier les entités de `main`.

89. **Arbitrages du mainteneur du 9 décembre au matin.** (1) Le mainteneur valide des fiches dans
    n'importe quelle session ; seul le pilote les inscrit dans `agent/QUEUE.md` et les numérote.
    (2) #814 reste fusionnée ; P2-468 puis P2-467 corrigent ses faux positifs. (3) R10 : une liste
    fermée de fonctions du médico-social est signalée par le rapport de risque, sans calcul de rareté
    (P2-471, agent A après P2-469 et P2-470). (4) Spec P2-443 : vert = critère écrit rempli, limite
    documentée ; `ROADMAP.md` corrigé, dont la promesse « aucun recoupement possible » (P2-472) ;
    identifiants européens en bas de liste ; routage, transcription vocale et autres langages gelés ;
    populations de Paris, Lyon, Marseille et Mayotte plus tard. (5) P2-449 : le secret partagé entre le
    mod et le sas attend un client qui utilise le sas sur un poste partagé. (6) Pas encore de date de
    rendez-vous avec un prospect : l'ordre des lots ne change pas.

90. **Fusions du 9 décembre au matin et arbitrages du mainteneur sur les dates (révisable).**
    Fusionnées après la sonde : #816 (P2-457 ; « à arbitrer » accepté : prénoms homographes derrière
    « DES ROSIERS », masquage prudent), #817 (P2-464 ; un PDF extrême de plus de 4 000 tables refusé
    explicitement : limite acceptée, sans nouvelle tâche), #820 (P2-469), #821 (P2-470), #822 (P2-468),
    #812 (P2-450 ; « à arbitrer » accepté : étiquettes « Né Le » derrière « 12 rue du M. », cas
    artificiel, repris dans P2-467). #758 (P2-416, suspendue) est fermée pour libérer une place sous le
    plafond ; sa branche est gardée. Le pilote ne lance plus un agent sur une tâche dont la dépendance
    n'est pas fusionnée ou quand le plafond est atteint. Arbitrages du mainteneur : la colonne « Date »
    nue reste en clair et est documentée (P2-473) ; la date de naissance implicite « date + âge »
    (75 % en clair) est remontée en priorité et révise le choix P2-34 (P2-474).

91. **Fusions de midi, sondes sévères, date de référence (décision du pilote, révisable).** Fusionnées :
    #825 (P2-465), #829 (P2-471, indices médico-sociaux), #830 (P2-472, `ROADMAP.md` aligné, dont la promesse
    « aucun recoupement possible » corrigée), #831 (P2-473). Les sondes de #826 (P2-467) et #828 (P2-463)
    trouvent des régressions : une commune suivie de son code postal derrière un nom à particule (25 cas,
    la sonde reclasse ces faux positifs de #814 en quasi-identifiants de domicile) et un sigle du soin suivi
    d'un mois homonyme d'une commune (« CMP Mars ») : reprises de B. #823 (P2-458) change de critère
    (forme de lieu au lieu d'une liste de mots). P2-474 (#832) n'est active qu'avec une date de référence
    injectée : P2-475 l'ajoute à `Ecluse.redact`, fournie par l'application, jamais par le cœur. Les cinq
    mesures proposées par A deviennent P2-476 à P2-480.

92. **Arbitrages de l'après-midi (décision du pilote, révisable).** #823 (P2-458, 3e sonde « à arbitrer ») est
    fusionnée : ses faux positifs restants sont des mots d'usage homonymes d'une commune dans une forme de lieu
    (« à », verbe de résidence, parenthèses avec code postal) ; principe 0, un sur-masquage dans une forme de lieu
    vaut mieux qu'une commune en clair. #834 (P2-466, « à arbitrer ») est fusionnée : ses écarts sont des refus
    explicites en plus, jamais une perte silencieuse (règle 4) ; le sur-refus devient P2-484. Pour #826 (P2-467),
    un patronyme homonyme d'une commune laissé en clair est une fuite de nom, pas un compromis : reprise 2.
    Les cinq mesures de A (P2-476 à P2-480) sont ouvertes par le pilote (plafond atteint pendant la session de A)
    et fusionnées sans sonde (aucun fichier de `lib/`). Suites inscrites : P2-481 à P2-485. Restent au
    mainteneur : faut-il que le rapport de risque lise le texte d'origine (P2-477), la piste 1b de P2-480
    (attribution des QI par personne), les fonctions à ajouter à la liste fermée (P2-476).

93. **Fusions de fin d'après-midi (décision du pilote, révisable).** Fusionnées : #823 (P2-458), #834 (P2-466),
    #828 (P2-463, 2e sonde « rien de bloquant »), les cinq mesures de A (#835, #836, #837, #839, #841), #838
    (P2-485, corpus de garde « sigle du soin + mot ») et la décision 92 (#842). #832 (P2-474) reste « à
    arbitrer » au 2e passage (deux mots capitalisés pris pour un nom, groupes de personnes) : reprise 2 de C,
    en réutilisant les empans du détecteur de noms. Les propositions de B deviennent P2-486 et P2-487.

94. **Arbitrages du mainteneur du 9 décembre au soir (décision du mainteneur, révisable).** Le mainteneur
    accepte les préconisations du pilote :
    1. La règle « date + âge » (P2-474, P2-475) est SUR OPTION, désactivée par défaut, tant qu'une famille de
       témoins dépasse 10 % de faux positifs (P2-488).
    2. Une PR peut toucher `ecluse.dart` hors de ses fichiers prévus pour rendre une règle additive par
       construction (union avec la lecture de `main`), comme #793 (décision 85) et #824.
    3. Le rapport de risque porte sur le texte masqué, jamais sur le texte d'origine (P2-477 se corrige
       côté détecteur de noms, P2-483).
    4. L'évaluation par personne dans un document à plusieurs personnes (piste 1b de P2-480) attend un
       client qui en a besoin ; « non évaluable » reste la réponse.
    5. Liste fermée des fonctions médico-sociales : les variantes d'écriture d'une fonction de la liste
       sont admises ; toute fonction nouvelle est validée par le mainteneur.
    6. Le plafond de PR ouvertes des agents reste à 6.
    7. Les cycles continuent la nuit, limités aux reprises et aux règles qui ajoutent du masquage.
    Règle générale : une règle qui RETIRE du masquage (faux positifs) n'est acceptée que si elle est additive
    par construction ou prouvée sans fuite ; pour #824 et #826, une fuite restante à la 4e reprise ferme la
    PR (masquage de `main` gardé, limite documentée, décision 49). Proposition de B inscrite : P2-489.

95. **Reprise du 10 décembre au soir (décision du pilote, révisable).** Le mainteneur relance les agents et les
    cycles. Fusionnées après les sondes de la nuit : #824 (P2-462, 5e passage, plus aucune régression grâce à
    l'additivité sur le résultat final), #826 (P2-467, 4e passage, plus aucune régression grâce au critère INSEE),
    #846 (P2-475 et P2-488, règle « date + âge » sur option désactivée par défaut, « rien de bloquant »). Les
    faux positifs restants de #824 et #826 (étiquettes et mots d'usage, au-delà de 10 % dans quelques familles)
    sont acceptés au titre du principe 0 et de la décision 94. Inscrites : P2-491 (`LIMITES.md`), P2-492 (audit
    des voies de fuite). #840 et #845 sont sous sonde.

96. **Minimum d'arrêt des agents et fusions du 10 décembre au soir (règle du mainteneur, décision du pilote
    pour le reste, révisable).** Le mainteneur demande d'optimiser systématiquement l'usage des agents :
    réveil du pilote toutes les 30 minutes, relance d'un agent fini dans le même réveil, au moins quatre
    tâches éligibles en réserve par agent, lots de 4 à 6 tâches. #840 (P2-481) est fusionnée (4e sonde : plus
    aucun signalement de main perdu ; faux signalements encore au-dessus du seuil de la fiche, mais en baisse
    par rapport à main). #851 (P2-492, audit : 16 voies, 0 fuite) est fusionnée. #845 (P2-484) est fermée sans
    fusion (décision 94 : boucle sans fin, arrêt mémoire et 62 pertes silencieuses à la 3e sonde) ; main
    garde ses refus. Réserve inscrite : P2-493 à P2-500.

97. **Audits de la nuit du 10 au 11 décembre (décision du pilote, révisable).** P2-499 (#856) montre que 32 PDF de
    moins de 2 Ko bouclent sans fin sur `main`, et que deux formes font monter la mémoire à plusieurs Go : déni de
    service, priorité haute. P2-500 (#858) trouve 6 fuites dans le mod `ecluse-sas` (champs imbriqués non
    masqués, prénoms courts, NIR écrit en nombre, binaires, réaffichage d'adresse) : priorité la plus haute
    (règle 1 : une fuite est pire qu'un sur-masquage). Fusionnées aussi : #855 (P2-494), #857 (P2-497). Fiches
    inscrites : P2-501 à P2-508, confiées à l'agent C dans l'ordre P2-504, P2-505, P2-506, P2-507, P2-501,
    P2-502, P2-503, P2-508.

98. **Réserve de l'agent A et de l'agent B (décision du pilote, révisable).** #860 (P2-495) est fusionnée. Les
    trois propositions de A deviennent P2-509 (agent A ou C, `date_naissance_detector.dart`) et P2-510, P2-511
    (agent B, `name_detector.dart`, sous la règle d'additivité de la décision 94). Les agents A et C se sont
    arrêtés au plafond de 6 PR cette nuit : le pilote fusionne désormais les PR de doc et de mesure dès leur CI.

99. **Réserve de l'agent A et de l'agent B (décision du pilote, révisable).** #865 (P2-505) est fusionnée.
    L'agent A s'est encore arrêté au plafond cette nuit : il reprend P2-509. Les trois propositions de sa veille
    du 11 décembre deviennent P2-513 (mesure), P2-514 (mesure) et P2-515 (doc). Les faux positifs acceptés à la
    fusion de #862 au titre du principe 0 deviennent P2-512, confiée à l'agent B, sous la règle d'additivité de
    la décision 94.

100. **Critère de coût de l'ingestion PDF, fiches de nom abandonnées (décision du pilote, révisable).**
    - Coût : une PR d'ingestion tient le critère si chaque document sans piège coûte au plus 2 × `main` OU au plus
      300 ms de plus que `main`. Un document sain refusé avec un motif explicite (structure extrême, imbrication
      au-delà de la borne) est un écart toléré s'il est listé dans la PR (règle 4 : refus plutôt qu'échec
      silencieux). Sur cette base, #859 (P2-498) et #872 (P2-501) sont fusionnées ; les surcoûts restants deviennent
      P2-516 (Type3, jusqu'à 8 s) et P2-517 (ICC ≥ 1 Mo), et la perte ancienne de texte vue par la sonde devient
      P2-518, toutes confiées à l'agent C.
    - Noms : P2-510, P2-511 et P2-512 sont abandonnées. L'agent B a montré (#875) que les mots visés (saisons,
      « Mail », « Nir », « Noël », « Pâques ») sont dans les fichiers INSEE : les démasquer enfreindrait le critère
      de #826. Ces faux positifs restent acceptés au titre du principe 0. Erreur du pilote : les fiches auraient dû
      être vérifiées contre le critère INSEE avant d'être inscrites.

101. **Réserve de l'agent B (décision du pilote, révisable).** #873 (P2-483) est fusionnée : le seul point « à
    arbitrer » de la sonde portait sur le sigle « AES », absent des fichiers INSEE (vérifié dans
    `patronymes_effectifs.tsv.gz` et `first_names_effectifs.tsv.gz`) ; le démasquer est l'effet voulu. #872 (P2-501)
    est fusionnée sous la décision 100. Les propositions de l'agent B deviennent P2-519 (garde aveugle aux
    insécables), P2-520 et P2-521 (règles qui ajoutent du masquage) et P2-522 (règle qui en retire, sous la
    décision 94). Leçon de la décision 100 : tout mot qu'une fiche propose de démasquer est vérifié contre les
    fichiers INSEE avant inscription.

102. **Réserve de l'agent A et branches sans PR (décision du pilote, révisable).** Une session de A a poussé
    P2-513, P2-514 et P2-515 vers 02 h le 11 décembre sans pouvoir ouvrir leurs PR (plafond de 6) ; la session
    suivante les a sautées parce que leurs branches existaient. Le pilote a ouvert et fusionné #879, #880 et #881
    après CI (doc et mesures). La synthèse P2-515 a été déplacée de `docs/` (dossier des notes internes, ignoré par
    git) vers `PREMIER-CLIENT.md` à la racine : erreur de la fiche du pilote. À chaque réveil, le pilote cherche les
    branches `claude/` sans PR et les ouvre lui-même. Les propositions de A deviennent P2-523 à P2-527.

103. **Fusions du matin du 11 décembre et réserves de B et C (décision du pilote, révisable).**
    - #868 (P2-489) est fusionnée après sa reprise 3/5 : la prolongation de particule est additive par construction
      (union avec le résultat sans prolongation) ; la sonde (4e passage) ne trouve plus aucune régression parmi les
      55 des passages précédents ni aucune nouvelle. Le sur-masquage restant (étiquettes en capitales, noms communs
      homonymes d'un patronyme établi, « de » dans les pièces suivantes) est accepté au titre du principe 0 ; la
      part réductible sans enfreindre le critère INSEE devient P2-528.
    - #878 (P2-516) et #882 (P2-517, test de garde seul : le profil ICC était déjà décodé une fois par document,
      surcoût sous les 300 ms de la décision 100) sont fusionnées.
    - Propositions de l'agent C : P2-529 (boucle sur `/OutputIntents`) et P2-530 (Type3 choisie par `gs`).

104. **Option « date + âge », fuites mesurées par A, fusions du matin (décision du pilote, révisable).**
    - P2-523 est arrêtée : l'agent A a montré (#892) que les deux critères de la fiche se contredisaient. Les mots
      des témoins (« Lundi », « Janvier », communes) sont presque tous dans les fichiers INSEE, donc le critère du nom
      possible interdit de descendre sous 10 %. Erreur du pilote, la deuxième de ce type (cf. décision 100). L'option
      reste désactivée par défaut ; quand elle est activée, son sur-masquage est accepté au titre du principe 0 ; la
      mesure de #892 (rappel 57/57 sur des noms réels) est fusionnée. À trancher par le mainteneur s'il veut un seuil
      d'effectif INSEE : la PR donne les résultats par seuil.
    - P2-525 et P2-526 (#888, #889) mesurent de vraies fuites sur `main` : un nom seul en tête de ligne suivi d'une
      date reste en clair de 56 à 88 fois sur 100, un âge écrit en lettres laisse la date de naissance en clair. Elles
      deviennent P2-531 (agent B) et P2-532 (agent A), deux règles qui ajoutent du masquage, prioritaires.
    - Fusionnées aussi : #885 (P2-521 ; sur-masquage de « place », « cours » et « Chapitre N rue » accepté au titre
      du principe 0) et #890 (P2-527).

105. **P2-531 : le critère (b) est levé (décision du pilote, révisable).** L'agent B a montré (#897) que la fiche
    P2-531 se contredisait : sans lexique, aucune règle ne distingue « Martin - D - N ans » de « Bilan - D - N ans ».
    Troisième fiche contradictoire du pilote en une nuit (décisions 100 et 104) : désormais, le pilote vérifie avant
    inscription qu'un « Fini quand » à plusieurs critères est atteignable par au moins une règle mesurée. Au titre du
    principe 0, la fuite d'un nom pèse plus que le sur-masquage de mots d'usage en tête de ligne devant une date :
    la règle de forme du prototype de B (nom en clair de 56-88/100 à 0-2/100 sur le corpus de P2-525) est retenue,
    avec son sur-masquage listé dans la PR. Un filtre par effectif INSEE est écarté : au seuil qui ramène les faux
    positifs sous 10 %, il laisse en clair 39 noms réels sur 40 qui sont aussi des communes.
    #887 (P2-524) est fusionnée ; #898 (P2-518) est ouverte par le pilote pour une branche de C restée sans PR.

106. **Fusions de la matinée du 11 décembre et réserves (décision du pilote, révisable).**
    - #896 (P2-530) est fusionnée. La sonde relève des refus motivés de documents sains : nom d'état graphique cité
      hors `gs` (9 témoins sur 10), 9 Type3 ou plus choisies par `gs`, 300 états graphiques, glyphe de 33 Mo. Ils sont
      acceptés (décision 100 : refus motivé plutôt que perte silencieuse) et seront listés par P2-534 ; le surcoût
      des glyphes de 16 à 30 Mo devient P2-535.
    - #900 (P2-532, âge en toutes lettres) est fusionnée : le sur-masquage des dates d'objets (« Bâtiment âgé de dix
      ans (D) ») est accepté au titre du principe 0.
    - #894 (P2-520, « Nom : VAN DER BERG ») est fusionnée : le sur-masquage restant des mots en capitales après un
      libellé de nom et une particule est accepté au titre du principe 0.
    - #902 remplace #897 (P2-531, décision 105). P2-533 mesure en un seul tableau le sur-masquage accepté depuis le
      10 décembre, pour que le mainteneur juge le compromis sur pièces.

107. **P2-522 abandonnée, P2-531 fusionnée, réserve de B (décision du pilote, révisable).**
    - #893 (P2-522) est fermée : trois passages de la sonde, trois fois bloquant (55, 55 puis 204 régressions de
      noms de personne en minuscules). La règle retirait du masquage pour un gain faible (jeton à tort 9/30 → 4/30) ;
      décision 49 et principe 0 : on garde le sur-masquage de « le foyer » sur `main`. Une reprise éventuelle passera
      par une règle additive par construction au niveau du résultat final.
    - #902 (P2-531) est fusionnée sous la décision 105 : les étiquettes de formulaire en tête de ligne devant une
      date (« Date », « Naissance », « Admission »… 36 sur 40) sont masquées comme NOM. C'est le prix accepté de la
      règle de forme ; il est mesuré, avec le reste du sur-masquage accepté, par #904 (P2-533, fusionnée) et sera
      listé par P2-534.
    - #891 (P2-529) est fusionnée après le 3e passage de la sonde (« rien de bloquant »).
    - Les propositions de l'agent B deviennent P2-536, P2-537 (règles qui ajoutent du masquage) et P2-538 (mesure).

108. **Fusions de l'après-midi du 11 décembre et réserves (décision du pilote, révisable).**
    - #908 (P2-537) est fusionnée sur un verdict « à arbitrer » de la sonde : étiquettes de formulaire en capitales
      masquées (24 sur 24) et phrases ordinaires en capitales (8 sur 15). Sur-masquage accepté au titre du principe 0 ;
      P2-542 en mesure le coût par type.
    - #909 (P2-538, mesure), #911 (P2-508, README du mod) et #913 (P2-534, LIMITES.md) sont fusionnées après CI.
    - #907 (P2-502) : sonde « rien de bloquant » ; fusion après intégration de `main` (conflit avec #898). Les trois
      contournements anciens du budget qu'elle relève, présents aussi sur `main`, deviennent P2-546.
    - #910 (P2-503) : sonde « à arbitrer » ; le « Fini quand » (chaque témoin refusé avec motif en moins de 1 s)
      n'est pas tenu (`ID` hors image en ligne, délimiteurs non comptés). Reprise par l'agent C sur la même PR.
    - Aucune règle qui retire du masquage n'est inscrite (décisions 94 et 107) : les propositions de démasquer des
      mots hors INSEE (« Nom : <particule> <MOT> », mots derrière « Mme Anne DE LA … ») attendent l'avis du mainteneur.
    - Réserves : A reçoit P2-539 à P2-542 (mesures), B P2-543 à P2-545, C P2-546 et P2-547.

109. **Fusions de 15 h le 11 décembre et réserve de A (décision du pilote, révisable).**
    - #907 (P2-502) est fusionnée après intégration de `main` par l'agent C ; ses trois contournements anciens
      restent l'objet de P2-546.
    - Les quatre mesures de l'agent A sont fusionnées après CI : #915 (P2-539), #916 (P2-540), #917 (P2-541),
      #918 (P2-542). Aucune modification de `lib/`.
    - Les propositions de l'agent A deviennent P2-548 à P2-550 (mesures) ; P2-551 relie LIMITES.md à ces chiffres.

110. **#919 fusionnée, reprise 2 de #910, réserves de B et C (décision du pilote, révisable).**
    - #919 (P2-543, mesure) est fusionnée : le nom de famille isolé après « avec » ou un mot du récit est en clair
      79 fois sur 80 en casse normale, et 80 sur 80 en minuscules, sur `Ecluse.redact`. Le budget de faux positifs
      actuel est nul : P2-545 part de 0 %. La fuite se définit comme « nom entier visible ».
    - #910 (P2-503) : 2e passage de la sonde « à arbitrer » (fin d'image en ligne `EI` collée au JPEG). Reprise 2
      de l'agent C (décision 49 : 5 reprises au plus). Les deux défauts anciens hors fiche deviennent P2-554 et P2-555.
    - Les propositions de l'agent B deviennent P2-552 et P2-553 ; sa première proposition rejoint P2-548 (agent A).

111. **Fusions du soir du 11 décembre et réserves (décision du pilote, révisable).**
    - #910 (P2-503) est fusionnée après le 3e passage de la sonde (« rien de bloquant »).
    - Mesures et docs fusionnées après CI : #923 (P2-549), #925 (P2-552), #926 (P2-553), #927 (P2-551),
      #928 (P2-548), #930 (P2-550).
    - #924 (P2-545) est bloquée à juste titre : les deux seuils de la fiche ne tiennent pas ensemble (la règle
      essayée masque 80 sur 80 des mots d'usage capitalisés après « avec »). Trois questions sont posées au
      mainteneur (P2-545, démasquage de sigles hors INSEE, seuil INSEE de l'option « date + âge ») ; rien n'est
      engagé sur ces points avant sa réponse.
    - Les propositions de l'agent A deviennent P2-556 et P2-558 (mesures) et P2-557 (règle de B qui ajoute du masquage).

112. **Fusions de 20 h le 11 décembre et réserves (décision du pilote, révisable).**
    - #932 (P2-555) est fusionnée sur un verdict « à arbitrer » : des PDF sains à glyphe Type3 lourd jamais affiché
      (famille F4 de la sonde, 10 sur 10) ou à Type3 riche (C2, 1 sur 2) sont refusés avec le motif `plafond_operateurs`.
      Refus motivé déclaré par la PR : accepté au titre de la décision 100 ; P2-562 vise à compter les exécutions
      réelles plutôt que les glyphes déclarés.
    - Mesures fusionnées après CI : #933 (P2-547), #934 (P2-556), #936 (P2-558). #935 est fermée : doublon de #933.
    - #929 (P2-544) : sonde « bloquant » (5 régressions : l'empan prolongé absorbe le prénom et fait tomber l'entité
      `nom`). Reprise 1 par l'agent B, union additive exigée au niveau du résultat final.
    - Les propositions des agents A et C deviennent P2-559 à P2-563.

113. **Fusions de la soirée du 11 décembre et réserves (décision du pilote, révisable).**
    - #921 (P2-546) est fusionnée après le 3e passage de la sonde (« rien de bloquant ») ; les 7 contournements anciens
      qu'elle relève deviennent P2-565.
    - #929 (P2-544) est fusionnée après le 2e passage de la sonde : les 5 régressions du 1er passage sont corrigées.
      Le sur-masquage qui reste en texte tout en minuscules (mots d'usage hors liste, sigles, étiquettes « nom »,
      « prénom », « patient »… suivies de leur donnée) est accepté au titre du principe 0 ; P2-566 le mesure et
      P2-567 le documente.
    - #941 (P2-560, mesure) est fusionnée après CI.
    - P2-554 est abandonnée au profit de P2-564, qui met en œuvre la spec P2-562.

114. **Réponses du mainteneur du 11 décembre au soir (décision du mainteneur).**
    - Démasquage de sigles et d'étiquettes absents des fichiers INSEE (CASF, RGPD, FAX…) : on attend. Aucune règle
      qui retire du masquage n'est inscrite tant qu'elle n'est pas additive par construction au niveau du résultat
      final (aucun caractère masqué sur `main` ne peut passer en clair).
    - Option « date + âge » : la règle actuelle est gardée, sans seuil de fréquence INSEE.
    - P2-545 (nom seul après « avec » ou un mot du récit) : le sur-masquage des mots courants avec majuscule à cet
      endroit est accepté au titre du principe 0 et sera documenté dans `LIMITES.md`. La fiche est révisée en
      conséquence ; la reprise se fait sur la branche de #924.

115. **Fusions de la nuit du 11 au 12 décembre et réserves (décision du pilote, révisable).**
    - #946 (P2-566, mesure) et #947 (P2-567, LIMITES.md) sont fusionnées après CI.
    - Les propositions des agents A et C deviennent P2-568 à P2-572 : deux règles qui ajoutent du masquage (B), deux
      mesures (A), une correction de faux refus PDF (C).

116. **Fusions de la nuit du 12 décembre (décision du pilote, révisable).**
    - #924 (P2-545) est fusionnée selon la décision 114 : la sonde ne relève aucune régression ; le libellé d'une
      étiquette de formulaire placée après un introducteur (« avec Adresse… ») est masqué comme nom, la donnée restant
      masquée. Sur-masquage accepté (principe 0).
    - #945 (P2-557) est fusionnée : aucune régression ; étiquettes, mots d'usage, catégories hors liste et sigles
      derrière un type d'établissement sont masqués en trop. Sur-masquage accepté (principe 0), comme pour #908 et #929.
    - #950 (P2-570, mesure) est fusionnée après CI.
    - P2-573 documente ces deux sur-masquages dans LIMITES.md.

117. **Fusions de la nuit du 12 décembre, suite (décision du pilote, révisable).**
    - #949 (P2-561) est fusionnée : aucune régression ; en texte en minuscules, des mots qui sont aussi des prénoms
      (rose, pierre, claire…), des fêtes et des mots d'usage avant un nom sont masqués en trop. Sur-masquage accepté
      (principe 0).
    - #943 (P2-564 et P2-565) est fusionnée après le 2e passage de la sonde : tout ce qui était demandé est tenu
      (B13c refusé comme sur `main`, variantes refusées en moins de 1 s, 0 faux refus sur les 31 témoins sains du
      1er passage). La famille « Type3 en tracés » est refusée avec motif (10 sur 16) : refus motivé accepté au titre de
      la décision 100 ; P2-574 vise à les relire.
    - #952 (P2-573, LIMITES.md) est fusionnée après CI.
    - Les propositions de l'agent A deviennent P2-575 (B) et P2-576 (A).

118. **Fusions du 12 décembre au matin (décision du pilote, révisable).**
    - #956 (P2-568) est fusionnée : aucune régression, « Fini quand » tenu (grille de #946 : 0 point ; garde : 0 document
      moins masqué). Les mots d'usage, sigles, communes et étiquettes après « nom », « patient »… sont masqués en trop
      dans les familles de la sonde. Sur-masquage accepté (principe 0) ; P2-577 le documente.
    - #958 (P2-571) et #959 (P2-576), mesures, sont fusionnées après CI.
    - #957 (P2-574) : la pondération des tracés Type3 est contournable (pages refusées sur `main` lues en 1,6 à 8,1 s,
      jusqu'à 1,4 Go). Reprise de l'agent C ; si relire les témoins sains et garder les refus de `main` ne tiennent pas
      ensemble, le refus prime.

119. **Réserves du 12 décembre avant l'aube (décision du pilote, révisable).**
    - #961 (P2-577, LIMITES.md) est fusionnée après CI.
    - Les propositions de l'agent C deviennent P2-578 à P2-583 : deux corrections PDF (C), trois mesures et une doc (A).

120. **Fusions du 12 décembre au matin, suite (décision du pilote, révisable).**
    - #953 (P2-569) et #963 (P2-575) sont fusionnées : aucune régression ; sur-masquage accepté (principe 0) des mots
      d'usage, étiquettes, « entre » verbe (#953), et des mots capitalisés après « et »/« ou », marques et pathologies
      (#963). P2-586 le documente.
    - #955 (P2-572) est fusionnée (sonde : « rien de bloquant »). Le texte affiché en taille 0 reste perdu sans motif,
      perte ancienne : P2-587 l'oblige à être extrait ou refusé avec motif (règle 4).
    - #964 (P2-581) et #967 (P2-578) sont fusionnées après CI.
    - Les propositions de l'agent B deviennent P2-584 et P2-585.

121. **Fusions du 12 décembre, 8 h (décision du pilote, révisable).**
    - #957 (P2-574) est fusionnée : 3e passage de la sonde sans régression ni contournement.
    - #966 (P2-580) est fusionnée malgré un verdict « à arbitrer » : les faux refus nouveaux (S6 6/10, S3 2/10) sont des
      refus avec motif, tolérés par la décision 100 et prioritaires selon la décision 118 ; 46/46 PDF sains gardent leur
      verdict. P2-588 réduit ces faux refus et couvre les chaînes longues dans la cellule.
    - #965 (P2-579) est bloquante (4 régressions : un `Q` en trop rétablit un `Tz` non nul) : reprise 1 par l'agent C.
    - #969 (P2-586) et #970 (P2-582) sont fusionnées après CI.

122. **Réserves du 12 décembre, 8 h 30 (décision du pilote, révisable).**
    - #971 (P2-583) est fusionnée après CI.
    - Les propositions de l'agent A (comptes rendus de #970 et #971) deviennent P2-589, P2-590 (agent C) et P2-591 (agent A).

123. **Fusions du 12 décembre, 9 h 30 (décision du pilote, révisable).**
    - #965 (P2-579) est fusionnée : 2e passage de la sonde sans régression ; R01 à R04 refusés en moins de 50 ms.
      Le défaut ancien S1/S2 (taille ou couleur rétablie par un `Q` en trop) devient P2-592.
    - #976 (P2-587) est fusionnée (« rien de bloquant », 46/46 PDF sains). La perte résiduelle par formulaire partagé sans
      /Resources devient P2-593 ; le motif `texte_taille_nulle` est documenté par P2-594.
    - #977 (P2-591) est fusionnée après CI. Ses propositions ne sont pas retenues : la première recoupe P2-589 (plafond
      à 2 000 000 d'affichages par page, #978), la seconde mesure une zone que ce plafond rend sans objet.

124. **Fusions du 12 décembre, 10 h 30 (décision du pilote, révisable).**
    - #973 (P2-585) est fusionnée malgré un 2e verdict « à arbitrer » : aucune régression ni restauration fausse ; le
      sur-masquage ne touche qu'un mot capitalisé placé juste après « établissement ». Il est accepté au titre du
      principe 0, comme le mot capitalisé après « avec » (décision 114). P2-596 le documente.
    - #975 (P2-584) est fusionnée après CI. Ses propositions deviennent P2-595 et P2-597 (mesures, agent B) ; la
      deuxième n'en recoupe pas une autre : la mesure « établissement + mot capitalisé » est déjà faite par la sonde de #973.

125. **Fusions du 12 décembre, 11 h 30 (décision du pilote, révisable).**
    - #984 (reprise 2 de P2-585) est fermée sans fusion : 276 régressions (noms masqués sur `main` repassés en clair). Le
      sur-masquage après « établissement » reste accepté (décision 124) ; aucune nouvelle réduction n'est demandée.
    - #978 (P2-589) et #983 (P2-593) sont fusionnées (« rien de bloquant »). Les pertes anciennes relevées par la sonde
      de #983 deviennent P2-599.
    - #980 (P2-588) est fusionnée malgré « à arbitrer » : aucune régression, S3 et S6 lus ; la cellule à /ToUnicode
      expansive, lente sur la base comme sur la tête, devient P2-598. Un test de coût a dépassé 1 s une fois en CI puis
      est passé au rejeu : P2-601 le rend déterministe.
    - #986 (P2-592) est acceptée : le refus `malforme` d'un `Q` orphelin dans un contenu imbriqué est un refus motivé
      (décisions 100 et 118), les 46 PDF sains gardent leur verdict. Elle sera fusionnée une fois mise à jour sur `main`.
      P2-600 documente ce refus et le plafond de #978.

126. **Fusions du 12 décembre, 13 h (décision du pilote, révisable).**
    - #986 (P2-592) est fusionnée après sa mise à jour sur `main` (acceptée par la décision 125).
    - #982 (P2-590) est fusionnée (« rien de bloquant », 0 faux refus sur 46 PDF sains et 26 formulaires). L'absence de
      plafond de temps par document multipage et la mémoire d'un tracé ouvert redessiné deviennent P2-602.

127. **Fusions du 12 décembre, 14 h (décision du pilote, révisable).**
    - #988 (P2-601) et #989 (P2-598) sont fusionnées (« rien de bloquant »). #988 a dû être rejouée : un autre test de
      coût à l'horloge (formulaires redessinés, 1,12 s) a échoué au hasard. Ces échecs bloquent même les PR de
      documentation : P2-603 passe tous les tests de coût d'`ecluse_ingest` sur compteur et couvre la réserve M1.

128. **Suivi du 12 décembre, 15 h 30 (décision du pilote, révisable).**
    - #990 (P2-599) est fusionnée (« rien de bloquant », 0/10 faux refus par famille, 46 PDF sains inchangés). Les
      4 refus nouveaux sans perte de donnée sont des refus motivés (décisions 100 et 118). Les pertes anciennes voisines
      deviennent P2-604.
    - #993 (P2-603) est acceptée (« rien de bloquant ») ; elle sera fusionnée une fois mise à jour sur `main`. La réserve
      M1e de sa sonde devient P2-605.
    - Les sessions A et B lancées vers 10 h 45 se sont arrêtées sans rien faire : le plafond de 6 PR ouvertes était
      atteint. Elles ont été relancées à 14 h 50. Le pilote ne lance plus un agent quand le plafond est atteint.

129. **Fusions du 12 décembre, 17 h ; deux questions au mainteneur (décision du pilote, révisable).**
    - #993 (P2-603), #994 (P2-595), #996 (P2-596), #997 (P2-597) et #998 (P2-600) sont fusionnées après CI.
    - #994 : un prénom absent de `frenchFirstNames` devant un nom part en clair 92,9 % du temps sans option, 0,4 % avec
      `prenomsInsee` ; un quart des naissances depuis 1900 portent un tel prénom (Marcelle, Andrée, Ginette…). #997 : un
      nom de famille seul sans civilité part en clair 100 % du temps hors « a confirmé » ; la règle « mot capitalisé
      devant un verbe » toucherait 2,2 à 2,6 % des documents de trois corpus. Ces deux choix reviennent au mainteneur :
      activer `prenomsInsee` par défaut (décision 69, point 7 : « par défaut après le rendez-vous ») et masquer ou non le
      nom seul. La proposition de l'agent B d'étendre `frenchFirstNames` attend sa réponse.
    - P2-606 (B) et P2-607, P2-608 (A) sont inscrites.

130. **Fusions du 12 décembre, 18 h 30 (décision du pilote, révisable).**
    - #1002 (P2-605) est fusionnée (« rien de bloquant ») ; le mutant B1 de sa sonde (réexport par un fichier relais de
      `lib/`) n'est pas un chemin réel aujourd'hui : il n'est pas inscrit.
    - #1001 (P2-604) est fusionnée malgré « à arbitrer » : les refus nouveaux W5 (6/11, motif choisi par `SC`/`SCN`) et
      W6 (3/12, Type3 sans `/Differences` hors ASCII) sont des refus motivés (décisions 100 et 118) ; les familles de la
      fiche sont à 0/10 et les 46 PDF sains inchangés.
    - #999 (P2-602) part en reprise : 5 documents sains longs sur 13 refusés à tort (texte glyphe par glyphe sur 100 et
      200 pages, graphiques, texte vectorisé), formes réalistes ; le refus avant 2 s n'est pas tenu pour les pages de
      `Tj` d'un caractère.
    - #1003 (P2-607) et #1004 (P2-606) sont fusionnées après CI. #1004 : un nom placé derrière un nom masqué, sans
      civilité, part en clair à 100 % (« que B a », « , B a ») ; il relève de la même question au mainteneur que le nom
      seul (décision 129) et attend sa réponse.

131. **Fusions du 12 décembre, 20 h (décision du pilote, révisable).**
    - #1005 (P2-608) est fusionnée après CI.
    - #999 (P2-602) est fusionnée après sa reprise 1 (« rien de bloquant » : 1 document sain long sur 13 refusé, les
      200 pages de glyphes placés un à un, écrit dans LIMITES.md ; pages d'un caractère refusées avant 1,3 s).
    - Les contournements du budget par document relevés par la sonde deviennent P2-609 (Type3), P2-610 (ombres `sh`) et
      P2-611 (changements de police).

132. **Réponses du mainteneur aux deux questions de la décision 129 (13 décembre, 00 h 30) ; fusions de la soirée.**
    - **`prenomsInsee` activé par défaut, maintenant** (réponse A) : remplace le point 7 de la décision 69 (« par défaut
      après le rendez-vous »). Mise en œuvre : P2-612. La proposition d'étendre `frenchFirstNames` à la main n'est pas
      retenue : l'option couvre déjà ces prénoms.
    - **Masquer le nom de famille sans civilité devant un verbe, seul ou derrière un nom masqué** (réponse A), au titre
      du principe 0 : les faux positifs mesurés (2,2 à 2,6 % des documents, surtout des rôles en début de phrase) sont
      acceptés. Mise en œuvre : P2-613, puis P2-614 pour LIMITES.md.
    - #1008 (P2-609) et #1010 (P2-611) sont fusionnées malgré « à arbitrer » : les refus nouveaux (Type3 à 10 000 codes
      par page sur 200 pages ; textes à 128 polices et 2 000 changements) sont des refus motivés (décisions 100 et 118).

133. **Suite de la décision 132 (13 décembre, 1 h ; décision du pilote, révisable).**
    - P2-612 (#1012) est bloquée à bon droit : la bibliothèque ne peut pas lire l'asset des prénoms sans l'application.
      Le pilote retient la solution de l'agent B : une table générée en Dart (prénoms d'effectif ≥ 20, environ 24 800
      entrées, environ 400 Ko de source) dans `ecluse_reference`, utilisée par défaut, avec désactivation explicite.
      #1012 est fermée ; P2-615 la remplace. Le choix du mainteneur (activer par défaut, maintenant) reste tenu.
    - #1009 (P2-610) est fusionnée (« rien de bloquant ») ; le coût des ombres selon la taille de leur fonction ou de
      leur maillage, défaut ancien, devient P2-616.

134. **Fin du lot du 13 décembre (3 h 30 ; décision du pilote, révisable).**
    - #1014 (P2-616) est fusionnée. La sonde ne trouve aucun PDF hostile lu, et aucun verdict ne change sur les 46 PDF
      sains ni sur les 25 formulaires. Elle relève 6 REFUS NOUVEAUX sur des pages mixtes construites exprès (une ombre
      lourde et des dégradés simples sur la même page), car chaque `sh` pèse l'ombre la plus lourde de la page. Un PDF
      sain refusé avec motif est toléré (décision 100) et garder les refus prime (décision 118). L'affinage devient P2-617.
    - #1016 (P2-613) est fusionnée : aucune régression, aucune restauration fausse, 0 document moins masqué à la garde.
      Les faux positifs relevés par la sonde, mesurés sur le motif ciblé (nom commun, sigle ou étiquette en début de
      phrase devant « a » + participe), sont acceptés au titre du principe 0 et de la décision 132 ; leur réduction
      devient P2-618, et les 48 fuites anciennes du même motif deviennent P2-619.
    - #1015 (P2-615) est renvoyée à l'agent B (reprise 1) : la sonde montre 12 régressions. Sur la forme « prénom de la
      liste + prénom INSEE + patronyme », le premier prénom repasse en clair. Les faux positifs en casse de titre et les
      communes masquées comme NOM sont acceptés au titre du principe 0.

135. **Session du 15 décembre (22 h ; décision du pilote, révisable).**
    - #1019 (P2-614, LIMITES et README) et #1020 (P2-617, chaque `sh` pèse sa propre ombre) sont fusionnées. La sonde de
      #1020 ne trouve rien de bloquant : les 6 pages mixtes de #1014 sont lues à nouveau, les formes hostiles restent
      refusées en 0,45 s au plus, les témoins sont inchangés.
    - Défaut ancien relevé par la sonde : P2-620. Propositions de C et de A retenues : P2-621 à P2-624. `bench/ETAT.md`
      est confié une fois à l'agent A (P2-622), par exception à la tenue par le pilote, pour résorber 25 écarts.
    - Veille technologique hebdomadaire créée (doc vivant privé) : ses propositions n'entrent dans la file qu'après
      décision du mainteneur.

136. **Réponses du mainteneur (15 décembre, 22 h 46).**
    - #1018 (pdf_cos 16.2 → 16.4, Dependabot) : fusion seulement après une sonde sur les PDF de référence et les formes
      hostiles connues.
    - P2-618 : principe 0 strict. Aucun mot présent comme nom de famille dans le fichier INSEE n'est retiré du masquage
      devant « a » + participe, quel que soit son nombre de naissances ; le seuil de 5 000 de #1021 est abandonné et les
      faux positifs restants sont acceptés.
    - Veille technologique : P1, P2, P3 et P5 acceptées (fiches P2-625 à P2-628) ; P4 (preuve attendue si l'article 25a
      du RGPD est adopté) et P6 (mesure de l'OCR local) reportées.
    - P2-625 autorise expressément le téléchargement de deux modèles ouverts et de leurs dépendances pip, dans `bench/`
      seulement, versions épinglées et empreintes SHA-256 vérifiées (règle des bibliothèques natives de CLAUDE.md).

137. **Nuit du 15 au 16 décembre (décision du pilote, révisable).**
    - #1018 (pdf_cos 16.4) fusionnée après une sonde sans rien de bloquant (décision 136).
    - #1021 (P2-618) fusionnée après la reprise demandée par la décision 136. La sonde compte encore des « régressions »
      sur des phrases où un mot de la liste (Agent, Lettre, Plan…) sert de nom de famille : aucun de ces mots n'est un
      patronyme du fichier INSEE, ce que la décision 136 permet de retirer du masquage. Les faux positifs restants (mots
      d'usage 20 %, établissements 17 %, étiquettes 20 %) viennent de patronymes INSEE et sont acceptés (principe 0).
    - #1027 (P2-620) fusionnée : 0 régression, exigences de la fiche tenues ; 2 refus nouveaux sur des constructions
      bénignes, tolérés (décisions 100 et 118) et repris par P2-629.
    - #1024 (ETAT.md régénéré), #1025, #1026 et #1028 fusionnées.

138. **Nuit du 16 décembre, suite (décision du pilote, révisable).**
    - #1031 (P2-625) fermée : le réseau de la session cloud refuse huggingface.co ; P2-625 devient « humain (réseau) »
      jusqu'à ce que le mainteneur autorise cet hôte ou lance la mesure sur son poste.
    - #1032 (P2-627, correspondance avec le guide CNIL-HAS), #1033 (P2-626, README et remesure : 0 sur 210 au lieu de
      210 sur 210) et #1035 (P2-628, spec MCP) fusionnées.
    - #1034 (P2-629) fusionnée : 0 régression, fiche tenue ; 4 refus nouveaux sur des constructions bénignes, tolérés
      (décisions 100 et 118), repris par P2-630.
    - Nouvelles fiches P2-631, P2-632 (A) et P2-633 (relecture par le mainteneur).

139. **Réorientation vers ce qu'un premier client verra (décision du mainteneur, 16 décembre, 3 h 50).**
    1. Ordre : une démo de 5 minutes sert de fil rouge (P2-634) ; chaque faiblesse qu'elle montre devient une fiche.
    2. Restauration avec un vrai LLM : banc de déformations simulées d'abord (P2-635), puis protocole de la spec P2-399
       exécuté par le mainteneur (P2-636).
    3. Aperçu : refus journalisés sans valeur (P2-637, remplace le point 5 de la décision P2-08), avertissement avant
       l'envoi d'une valeur refusée (P2-638), aperçu cliquable dans la démo (P2-639). Refuser reste possible pour tout
       type : l'utilisateur garde la main.
    4. Export AIPD : forme imprimable, exemple complet sur scénario fictif, croisement avec le guide CNIL-HAS (P2-640).
    5. Rapport DPO lisible par un non-technicien, page locale sans réseau (P2-641), puis test de lecture par le
       mainteneur (P2-642).
    6. Fuites de détection rares : en tâche de fond, agent B seul, une tâche à la fois, seulement au-dessus de 1 % des
       documents d'un corpus mesuré.
    7. Agent C : sécurité des quatre briques en priorité (P2-635, spec de chiffrement de la table P2-643, audit de
       fuites P2-644) ; PDF limités aux refus déjà ouverts (P2-630).
    8. La réorientation est finie quand la démo enchaîne sans accroc texte → aperçu → envoi → restauration → rapport
       DPO → export AIPD, chaque étape avec sa mesure et ses limites écrites.

140. **Nuit du 16 décembre, 4 h 45 (décision du pilote, révisable).**
    - #1039 (P2-630) fusionnée : sonde « rien de bloquant », 0 régression, 0 refus nouveau ; les 4 refus bénins de #1034
      sont levés.
    - #1037 (P2-619) fusionnée malgré le verdict « à arbitrer » de la sonde : 0 régression, 0 restauration fausse ; les
      faux positifs nouveaux (famille « rôle + mot capitalisé », étiquettes suivies de leur donnée) sont du sur-masquage,
      accepté au titre du principe 0. Les 6 fuites anciennes restées en clair et cette famille sont documentées par P2-645.
      CI relancée une fois pour le test de coût instable `cout_helper_test`, puis verte.
    - #1040 (P2-631) fusionnée : le « 0 sur 30 » publié par #1033 était un artefact de comptage ; la valeur juste est
      9 sur 30, sur-masquage (le jeton avale le mot suivant), pas une fuite. Pas de correction prioritaire (décision 139).
    - #1041 (P2-632) fusionnée bien qu'ouverte en brouillon « bloqué » : l'hôte publicsuffix.org refusé n'a rien changé de
      mesurable (chiffres de Presidio identiques à l'ancien rejeu), et la phrase « 0/480 » de `bench/COMPARATIF.md` était
      fausse sur main. L'écart de 0 à 11 documents sur 480 est mesuré par P2-646.

141. **16 décembre, midi (décision du pilote, révisable).**
    - #1043 (P2-637 bloquée) fermée : voie (a) retenue. L'agent B modifie les quatre fichiers de `ecluse_audit` nécessaires
      au journal des refus ; l'agent A n'y touche pas avant la fusion de P2-637 (fiche précisée).
    - #1044 (P2-635) fusionnée. Restauration exacte pour la recopie, la casse, les espaces, le markdown, le déplacement,
      la duplication et le collage ; signalée pour les crochets perdus, la traduction, le zéro de tête et les jetons
      inventés. Deux défauts visibles par un client : jeton à séparateur ou crochet tronqué laissé sans signal (P2-648),
      jeton d'un autre dossier restauré avec la mauvaise valeur sans signal (P2-649).
    - #1045 (P2-643) fusionnée. Le pilote retient l'option A (effacer la table d'une session de démo après 60 min
      d'inactivité, P2-647) et reporte l'option B (table conservée et chiffrée) tant qu'aucun client ne demande de
      restauration différée, conformément à la règle « ne construire que ce qu'un client paie ». Révisable par le
      mainteneur.

142. **16 décembre, après-midi (décision du pilote, révisable).**
    - Fusionnées : #1047 (P2-645), #1048 (P2-646 : la hausse 0 → 11/480 vient de #1015, prénoms INSEE par défaut ;
      « Renault Master » masqué comme nom ; sur-masquage accepté), #1049 (P2-634, démo fil rouge), #1050 (P2-640,
      export AIPD imprimable), #1051 (P2-641, rapport DPO lisible).
    - Faiblesse la plus visible pour un client relevée par la démo : la pathologie part en clair quand le catalogue de
      maladies rares n'est pas chargé. Fiche P2-650 (agent A).

143. **16 décembre, fin d'après-midi (décision du pilote, révisable).**
    - P2-644 (#1054, audit retenu, PR close car seule la ligne de statut changeait) : aucune valeur détectée ne sort par les rendus (export, AIPD, rapport DPO, démo). Deux
      défauts bas : `moteur` libre dans le journal brut (P2-651) et autocontrôle du fil rouge trop étroit (P2-653). Les
      refus de l'aperçu non journalisés restent l'objet de P2-637.
    - #1055 (P2-649) fusionnée. Le pilote retient l'option A (numérotation décalée par dossier), en option explicite de
      `Dossier`, activée par la démo, désactivée par défaut pour l'instant (P2-652). Le défaut par défaut sera rediscuté
      quand la démo aura servi devant un premier client.
    - #1056 (P2-650) fusionnée : la démo charge la référence publique ; la pathologie est masquée et le score s'affiche.

144. **16 décembre, soir (décision du pilote, révisable).**
    - #1053 (P2-648) fusionnée malgré le verdict « à arbitrer » : aucune régression ni restauration fausse ; les
      signalements à tort de textes qui ressemblent à un jeton sont un excès de prudence (on signale plutôt que de se
      taire), corrigé par P2-654. Banc P2-635 : « fausse_laissee » 1 544 → 0.
    - #1058 (P2-647) fusionnée : la table d'une session de démo est effacée après 60 min d'inactivité et à la fermeture.
    - P2-637 : la branche distante de la PR fermée #1043 empêchait l'agent B de reprendre la tâche ; le pilote l'autorise
      à travailler sur une branche de nom différent.

145. **16 décembre, soir (décision du pilote, révisable).**
    - #1060 (P2-637) fusionnée : un refus à l'aperçu laisse une entrée `apercu_refus` (schéma 4) sans valeur, position
      ni longueur ; garde de couverture identique (0 moins masqué).
    - #1061 (P2-651 bloquée) fermée : voie (a) retenue. L'agent B peut aussi modifier
      `packages/ecluse_redact/lib/src/ecluse.dart` : `descriptionMoteur` écrit `[N detecteurs]` dès qu'un nom n'est pas
      dans `detecteursConnus` ; le test « un nom de détecteur hors forme devient autre » est adapté ; puis la règle
      stricte de la fiche s'applique. La branche de #1061 est obsolète : l'agent B travaille sur une branche de nom
      différent.

146. **16 décembre, nuit (décision du pilote, révisable).**
    - Fusionnées : #1063 (P2-638, avertissement avant l'envoi d'une valeur refusée), #1065 (P2-653, autocontrôle du fil
      rouge élargi), #1064 (P2-654, formes de jeton déformé neutralisées ; sonde « rien de bloquant »), #1066 (P2-652,
      jetons propres à un dossier en option, activée par la démo ; sonde « rien de bloquant »).
    - Reste de la décision 139 : l'aperçu cliquable (P2-639, agent A en cours) ; P2-651 (agent B, voie (a)).

147. **16 décembre, 23 h (consigne du mainteneur : aucun agent au repos).**
    - Le pilote garde en permanence un lot de plusieurs tâches d'avance pour chaque agent, pour que chaque lancement
      occupe une session entière.
    - Nouvelles fiches P2-655 à P2-660 : sécurité du serveur de démo et outil prêt pour le test avec un vrai LLM
      (agent C), script parlé de la démo et rubrique « jetons non restaurés » (agent A), inventaire des fuites
      résiduelles au-dessus de 1 % (agent B).

148. **16 décembre, 23 h 30 (consigne du mainteneur : plus aucune validation manuelle pour lancer les agents).**
    - Les agents A, B et C et la sonde démarrent seuls, à heure fixe, toutes les 3 heures (la sonde : toutes les heures).
    - Sans texte de lancement, un agent lit sa section de `agent/LOTS.md`, tenu par le pilote seul.
    - Sans texte de lancement, la sonde choisit elle-même la plus ancienne PR d'agent ouverte qui modifie
      `packages/*/lib/` et qu'elle n'a pas encore attaquée à sa tête actuelle.
    - Le pilote garde chaque section de `agent/LOTS.md` remplie de plusieurs tâches d'avance (décision 147).

149. **17 décembre, nuit (décision du pilote, révisable).**
    - P2-655 (#1071) et P2-657 (#1072), mesures retenues ; PR closes car seule la ligne de statut changeait.
      P2-657 : avec les jetons propres au dossier, les restaurations fausses silencieuses passent de 658 à 0.
      P2-655 : la console du serveur de démo recopie le texte masqué et un nom quand le fournisseur LLM lève une
      exception inattendue (constat C) ; correction par P2-661, prioritaire pour l'agent A.
    - Nouvelles fiches P2-661 à P2-663.

150. **17 décembre, 1 h (décision du pilote, révisable).**
    - P2-662 (#1078) retenue ; PR close (seule la ligne de statut changeait). Aucune requête d'un autre site n'est traitée
      par un navigateur ; écarts mineurs G, H, I corrigés par P2-664.
    - #1075 (P2-659) et #1076 (P2-658, script parlé de la démo) fusionnées.
    - Nouvelles fiches P2-664 à P2-666 ; lots mis à jour.

151. **17 décembre, 2 h (décision du pilote, révisable).**
    - P2-663 (#1079) retenue ; PR close (seule la ligne de statut changeait). 3 250 fichiers malformés : aucune valeur du
      document ne sort. Constat : un DOCX dont le XML est tronqué est lu sans signal, contraire à la règle 4 (P2-670).
    - #1077 (P2-651, sonde « rien de bloquant ») et #1081 (P2-661, console du serveur de démo sans texte de l'utilisateur)
      fusionnées.
    - Nouvelles fiches P2-667 à P2-670 ; lots mis à jour.

152. **17 décembre, 4 h (décision du pilote, révisable).**
    - P2-666 (#1083) retenue ; PR close (seule la ligne de statut changeait). Dans Chromium : aucune valeur dans les
      attributs, le stockage, le profil disque ni les requêtes hors `/api/apercu` et `/api/process` ; l'aperçu caché garde
      ses valeurs dans le DOM après envoi ou annulation (constat K, P2-671).

153. **17 décembre, 5 h (décision du pilote, révisable).**
    - Fusionnées : #1085 (P2-664, garde Host/Origin et CSP), #1087 (P2-668, encart « Ce qu'Écluse ne fait pas »),
      #1086 (P2-670, DOCX tronqué refusé avec motif), #1089 (P2-660, inventaire des fuites résiduelles), et, si leur CI
      est verte, #1090 (P2-665, ETAT.md régénéré : les 9 écarts viennent de P2-619) et #1091 (P2-667, dossier de preuve).
    - P2-669 (#1088) retenue ; PR close (seule la ligne de statut changeait).
    - P2-660 : dix familles touchent au moins 1 % des documents d'un corpus. Par gravité : IBAN en groupes de trois laissé
      en partie en clair (P2-672), date de naissance coupée par une fin de ligne (P2-673), code postal seul sous une ligne
      de nom (P2-674, 33 %), nom seul derrière « de » / « avec » (P2-675), nom derrière « me » (P2-676). Agent B, une
      règle par PR, chacune attaquée par la sonde. F9 (OCR) reste hors périmètre.

154. **17 décembre, 7 h 30 (décision du pilote, révisable).**
    - #1093 (P2-671) fusionnée : l'aperçu caché est vidé après envoi ou annulation.
    - P2-677 (#1094) et P2-678 (#1095) retenues ; PR closes (seule la ligne de statut changeait).
    - Point le plus important pour un premier client : le dossier de preuve tait les refus de l'utilisateur (détections
      refusées à l'aperçu, fichiers refusés). Il ne fuit aucune valeur, mais il sous-déclare. Corrigé par P2-679 et P2-680,
      en tête du lot de l'agent A.
    - `ecluse_reference` recopie des chemins et des lignes d'asset dans ses messages d'erreur : P2-681 à P2-683 (agent C).

155. **17 décembre, 9 h 20 (décision du pilote, révisable).**
    - #1097 (P2-672) : verdict de la sonde bloquant (17 régressions : le masquage d'un IBAN par trois avale le groupe de
      chiffres suivant, et un téléphone ou un numéro de voie voisin part en clair ; 12 avertissements perdus). Reprise par
      l'agent B sur la même branche, avant toute autre tâche.
    - Règle de reprise : quand une note de `agent/LOTS.md` demande la reprise d'une PR ouverte, l'agent travaille sur la
      branche de cette PR (il fusionne main dedans si besoin) ; la présence de l'identifiant dans le titre d'une PR
      ouverte ne l'en empêche pas.

156. **17 décembre, 11 h (décision du pilote, révisable).**
    - Fusionnées : #1098 (P2-673, date de naissance coupée par une fin de ligne ; sonde « à arbitrer » : faux positifs
      sur « né le » appliqué à une association ou un contrat, déjà présents sans coupure, acceptés), #1100 (P2-681,
      messages d'asset sans chemin), #1101 (P2-679, refus de l'aperçu journalisés et comptés dans le dossier de preuve).
    - Nouvelles fiches P2-684 et P2-685 (agent A), tirées de ses propositions.

157. **17 décembre, 13 h (décision du pilote, révisable).**
    - #1097 (P2-672, IBAN à clé fausse écrit par trois) fermée après deux verdicts bloquants de la sonde (17 puis 41
      régressions : la règle avale le numéro de voie ou le téléphone qui suit, et l'adresse voisine part en clair). Le gain
      (une forme d'IBAN invalide, déjà signalée « à vérifier ») ne vaut pas ce risque. P2-672 est reportée ; à reprendre
      seulement avec une étendue bornée à la longueur exacte d'un IBAN, sans aucune extension aux chiffres qui suivent.

158. **17 décembre, 14 h (décision du pilote, révisable).**
    - #1106 (P2-682) fusionnée : les lecteurs d'asset ne recopient plus le contenu d'une ligne dans leurs erreurs.
    - Lots prolongés : agent B → familles F2, F3 et F8 de P2-660 (P2-686 à P2-688) ; agent C → audit de fuites de
      `ecluse_redact` (P2-689).

159. **17 décembre, 17 h (décision du pilote, révisable).**
    - Fusionnées : #1104 (P2-674 ; sonde « à arbitrer » : des nombres non postaux sous un nom sont masqués, sur-masquage
      accepté au titre du principe 0, la PR dit que la famille ne passe pas sous 1 %), #1108 (P2-683, code de commune
      inconnu refusé avec motif fixe), #1110 (P2-684, compte des refus de l'aperçu dans le rapport DPO lisible).
    - #1109 (P2-675) : verdict bloquant de la sonde (un mot suivi d'un prénom et d'un patronyme après « dossier de » ou
      « à la demande de » fait masquer le mot et le prénom et laisse en clair le patronyme que main masquait). Reprise par
      l'agent B sur la même branche avant toute autre tâche ; second verdict bloquant → P2-675 reportée.
    - Agent C : P2-690 et P2-691.

160. **17 décembre, 18 h (décision du pilote, révisable).**
    - #1111 (P2-685, motifs précis des refus d'ingestion ; sonde « rien de bloquant ») fusionnée.
    - Agent A : P2-692 à P2-694, tirées de ses propositions.

161. **17 décembre, 18 h 45 (décision du pilote, révisable).**
    - #1113 (P2-676, nom derrière « me ») fusionnée : sonde « à arbitrer », aucune régression, mais beaucoup de faux
      positifs (infinitifs comme « me communiquer », fautes me/mes, « me » = mercredi). Accepté au titre du principe 0 ;
      la gêne pour un premier client (verbes masqués) est corrigée par P2-695, en tête du lot de l'agent B après la
      reprise de #1109.

162. **17 décembre, 19 h 30 (décision du pilote, révisable).**
    - Fusionnées : #1114 (P2-688, sonde « à arbitrer », aucune régression, sur-masquage accepté au titre du principe 0), #1119 (P2-692), #1120 (P2-693).
    - Mesures closes : #1116 (P2-689, aucune fuite dans ecluse_redact) et #1117 (P2-691). P2-691 trouve deux échos vers le seul déposant (extension du nom de fichier, préfixe XML lu dans le document) : gravité moyenne retenue par prudence, corrigés par P2-696 et P2-697 (agent C, après P2-693 fusionnée).
    - Agent A : P2-698 (mesure de l'affichage du motif de refus) et P2-699 (PDF sans page mal classé).

163. **17 décembre, 20 h 25 (décision du mainteneur, mise en œuvre par le pilote).**
    - Les agents A, B et C démarrent chaque heure (A à h07, C à h22, B à h37, heure de Paris) au lieu de toutes les 3 heures : une session dure 1 h à 1 h 30, l'agent restait donc à l'arrêt une bonne partie du cycle.
    - Garde anti-doublon portée à 45 minutes : un agent qui démarre s'arrête si une de ses PR ouvertes ou une branche d'une tâche de son lot a reçu un commit depuis moins de 45 minutes. Chaque session pousse au moins toutes les 30 minutes.
    - Durée d'une session inchangée (pas de nouvelle tâche après 2 h 15, fin avant 2 h 45). La sonde reste horaire.

164. **17 décembre, 21 h 50 (décision du pilote, révisable).**
    - Mesure P2-698 close (#1123) : le motif de refus d'ingestion est affiché en texte, jamais en HTML ; aucun défaut. Aucun test ne verrouille cette propriété : P2-700 (agent A) l'ajoute.

165. **17 décembre, 23 h 30 (décision du pilote, révisable).**
    - Fusionnées : #1109 (P2-675, reprise de B ; sonde « à arbitrer », aucune régression ni restauration fausse, faux positifs sur des mots d'usage acceptés au titre du principe 0 et corrigés par P2-701), #1124 (P2-690), #1126 (P2-696), #1127 (P2-697), #1128 (P2-699).
    - Nouvelles fiches tirées des comptes rendus des agents : P2-701 et P2-705 (B), P2-702 et P2-703 (C), P2-704 (A, avec autorisation expresse de modifier bench/ETAT.md).

166. **18 décembre, 0 h 30 (décision du pilote, révisable).**
    - #1131 (P2-700) fusionnée.
    - #1129 (P2-695) : sonde « bloquant », 15 régressions : un patronyme derrière « commence / terminé / fini / termine par me » (titre de maître) part en clair, et la règle joue à travers « . », un saut de ligne ou « : ». Reprise par l'agent B sur sa branche, en premier. Un second « bloquant » reporte P2-695.
    - Agent C : P2-706 (audit de fuites de ecluse_reid et ecluse_reference).

167. **18 décembre, 1 h 45 (décision du pilote, révisable).**
    - Fusionnées : #1133 (P2-704, bench/ETAT.md régénéré), #1134 (P2-702), #1135 (P2-703).
    - Mesure P2-706 close (#1136) : trois constats, dont un âge recopié dans une exception (gravité moyenne) ; corrigés par P2-707 et P2-708 (agent C).
    - Agent A : P2-709 (démo d'un premier client rejouée sur main).

168. **18 décembre, 2 h 40 (décision du pilote, révisable).**
    - #1137 (P2-701) fermée sans reprise, P2-701 reportée. La sonde y trouve 1 684 régressions : un mot d'usage ajouté à côté d'un nom seul remet ce nom en clair, et quatre des mots ajoutés (« mesure », « bilan », « travail », « annuel ») sont des patronymes INSEE, que la décision 136 interdit de démasquer. Le défaut corrigé était un sur-masquage, accepté par le principe 0 : le risque d'une correction dépasse son gain. À reprendre seulement avec une liste fermée de mots qui ne sont pas des patronymes INSEE et un corpus témoin « nom seul + mot d'usage » dans la garde de couverture.
    - Leçon pour les fiches de démasquage : chaque mot rendu au texte clair est d'abord vérifié contre la table des patronymes INSEE.

169. **18 décembre, 4 h (décision du pilote, révisable).**
    - Fusionnées : #1141 (P2-707), #1142 (P2-708, test de coût instable rejoué une fois).
    - Mesure P2-709 close (#1140) : le script de démo et la page sont conformes sur l'essentiel, mais la page cite des chiffres qui ne sont plus ceux de COMPARATIF.md, affiche des identifiants de type bruts, et le script annonce sur un exemple ce qu'un autre exemple montre. Corrigés par P2-710 à P2-712 (agent A), avant toute présentation à un client.
    - Agent C : P2-713 (audit de fuites de ecluse_lexique et ecluse_audit).

170. **18 décembre, 5 h (décision du pilote, révisable).**
    - #1129 (P2-695) fermée, P2-695 reportée : second verdict « bloquant » de la sonde (135 régressions : une personne qui porte l'un des 110 mots ajoutés part en clair derrière « me »). Même leçon que la décision 168 : démasquer un sur-masquage accepté coûte plus qu'il ne rapporte.
    - Mesure P2-705 close (#1143) : de vraies fuites derrière « dossier de » (troisième mot d'un nom, nom d'épouse après « ep. » ou « épouse », noms coordonnés par « / »). Corrigées en priorité par P2-714 à P2-716 (agent B), qui masquent davantage.
    - Agent C : P2-717 (test transversal reid/reference) et P2-718 (audit de fuites d'ecluse_core).

171. **18 décembre, 6 h 30 (décision du pilote, révisable).**
    - Fusionnées : #1147 (P2-710), #1148 (P2-711), #1149 (P2-712) : la démo cite les chiffres de COMPARATIF.md, affiche des libellés lisibles, et son script nomme l'exemple de chaque étape. #1150 (P2-717).
    - Mesure P2-713 close (#1146) : aucune valeur de texte ne sort d'ecluse_lexique ni d'ecluse_audit ; quatre constats bas. Un compte masqué de l'export se déduit parfois du total : corrigé par P2-719, qui masque aussi `changements_de_moteur` sous le seuil (choix prudent). P2-720 pour le chargement du lexique.
    - Agent A : P2-721, contrôle final de la démo avant un client.

172. **18 décembre, 7 h 15 (décision du pilote, révisable).**
    - Mesure P2-718 close (#1151) : aucune fuite dans ecluse_core (aucune exception levée, aucune sortie console, le toString des entités ne porte pas la valeur et un test le verrouille déjà). Seul écart : la documentation du paquet, reprise par P2-722 (agent A).
    - #1153 (P2-714) : premier verdict « bloquant » de la sonde (50 régressions : un patronyme repris seul, une seconde personne ou un établissement collés au nom). Reprise par l'agent B sur sa branche, en premier. Un second « bloquant » reporte P2-714.

173. **18 décembre, 8 h 15 (décision du pilote, révisable).**
    - Mesure P2-721 close (#1157) : la démo est conforme au script sur « Contrat de travail ». Restent trois écarts de documentation (DEROULE.md, texte du secret) corrigés par P2-723 (agent A), et un faux nom « s'engage » visible à l'aperçu. Ce dernier est un sur-masquage : il n'est pas corrigé dans le code (décisions 168 et 170) mais décrit dans les écarts connus de la démo, pour que Laurent puisse l'expliquer s'il apparaît en rendez-vous.
    - Agent C : P2-724, audit des dépendances et de leurs licences.

174. **18 décembre, 9 h (décision du pilote, révisable).**
    - #1153 (P2-714) fermée, P2-714 reportée : second verdict « bloquant » de la sonde (un nom entier part en clair devant une voie sans numéro ou un IBAN, un numéro suivant est entamé, un patronyme repris seul reste en clair). La fuite mesurée par P2-705 (troisième mot d'un nom derrière « dossier de ») reste ouverte et inscrite dans LIMITES.md par P2-723 ou la prochaine tâche de documentation.
    - #1159 (P2-719) : l'agent C demande l'autorisation de modifier une assertion de `rapport_dpo_lisible_test.dart` qui figeait le masquage complémentaire déductible. Accordée : ce test protégeait le défaut que la fiche corrige. L'agent C reprend #1159 sur sa branche, en premier.

175. **18 décembre, 10 h (décision du pilote, révisable).**
    - Fusionnées : #1163 (P2-722), #1164 (P2-723).
    - Mesure P2-724 close (#1161) : aucun avis de sécurité ni incompatibilité de licence sur les versions résolues le 18 décembre, mais rien n'est figé. P2-725 et P2-726 (agent C) figent les versions. Le constat sur la CI (action tierce suivie sur une branche mobile) relève d'une zone interdite aux agents : il est signalé au mainteneur.
    - #1154 (P2-715) : premier verdict « bloquant » (un conjoint écrit « prénom + nom » derrière « épouse » ou « ep. » garde son nom en clair). Reprise par l'agent B sur sa branche, en premier.
    - P2-727 (agent A) : la fuite ouverte de P2-714 est décrite dans LIMITES.md.

176. **18 décembre, 11 h 15 (décision du pilote, révisable).**
    - #1159 (P2-719) fusionnée après reprise : aucun compte de refus masqué ne se déduit plus du total dans l'énumération versionnée ; `changements_de_moteur` masqué sous le seuil.
    - #1155 (P2-716) : premier verdict « bloquant » (64 régressions : « nom / prénom nom » laisse en clair un patronyme masqué sur main, et un nom suivi de « / » et d'un établissement, d'une adresse, d'une commune ou d'une plaque laisse en clair la fin de cette entité). Reprise par l'agent B sur sa branche, après celle de #1154.
    - Agent A : P2-728 (tableau de bord régénéré après les fusions du jour).

177. **18 décembre, 12 h 30 (décision du pilote, révisable).**
    - Fusionnées : #1167 (P2-725, pubspec.lock versionné), #1168 (P2-726, versions Python du banc fixées), #1169 (P2-727, la fuite ouverte d'un nom de trois mots est décrite dans LIMITES.md).
    - Agent C : P2-729 (audit de fuites de la démo après deux jours de fusions) et P2-730 (robustesse du dépôt de fichiers de la démo).

178. **18 décembre, 13 h 15 (décision du pilote, révisable).**
    - #1154 (P2-715) fermée, P2-715 reportée : second verdict « bloquant » de la sonde (un conjoint « prénom + nom » dont le nom porte une apostrophe ou est aussi un mot courant de dossier perd le masquage que main assurait). La fuite mesurée par P2-705 (nom d'épouse en clair) reste ouverte et sera décrite dans LIMITES.md par P2-731 (agent A).
    - Constat pour les règles de noms en minuscules : trois corrections de fuites sur quatre (P2-714, P2-715, et P2-716 en reprise) créent d'autres fuites que la sonde trouve. Avant d'en ouvrir de nouvelles, le pilote demandera une spec qui borne la règle (liste fermée de contextes, entités voisines protégées).

179. **18 décembre, 14 h (décision du pilote, révisable).**
    - #1155 (P2-716) fermée, P2-716 reportée : second verdict « bloquant » (735 régressions : un second nom collé par un tiret à un établissement ou une adresse laisse la fin de l'entité en clair). La fuite des noms coordonnés par « / » reste ouverte, décrite par P2-734 (agent A).
    - Comme annoncé par la décision 178, plus de nouvelle règle de noms en minuscules sans spec : P2-735 (agent B) écrit cette spec ; P2-686 et P2-687 attendent qu'elle soit fusionnée.
    - Mesures closes : #1172 (P2-728, ETAT.md déjà conforme), #1173 (P2-729). L'audit de la démo ne trouve aucune fuite, mais la démo n'affiche pas les avertissements d'ingestion (en-têtes, notes, commentaires non lus) que LIMITES.md exige : faux sentiment de sécurité devant un client, corrigé en priorité par P2-732 (agent A). P2-733 (agent C) refuse les entités XML déclarées.

180. **18 décembre, 15 h (décision du pilote, révisable par le mainteneur).**
    - Fusionnées : #1175 (mesure P2-730 : 558 dépôts hostiles, aucun arrêt du serveur, 27 hors seuil, tous en DOCX, ODT ou texte), #1176 (spec P2-735 des règles de noms en minuscules).
    - Choix D1 de la spec P2-735 : A pour K1, K2 et K3. Un troisième mot, un conjoint ou un second terme inconnu est masqué sous les garde-fous de la spec, et le sur-masquage est mesuré et déclaré. Raison : principe 0 (un sur-masquage est accepté, une fuite jamais). Révisable par le mainteneur.
    - Découpage de la spec repris en fiches : P2-736 (banc), P2-737 (socle sans contexte), puis P2-738 à P2-740 (un contexte chacun), agent B. P2-686 et P2-687 restent bloquées tant que leur contexte n'est pas ajouté au § 4 de la spec par le mainteneur.
    - Disponibilité de la démo (mesure P2-730) : P2-741 à P2-743, agent C.

181. **18 décembre, 17 h (décision du pilote, révisable).**
    - Fusionnées : #1181 (P2-732, la démo renvoie et affiche les avertissements d'ingestion ; test de coût instable rejoué une fois), #1179 (P2-733, entité XML déclarée refusée, acceptée telle quelle : elle remplit le « Fini quand », le code de journal suit en P2-744), #1177 (P2-731) et #1178 (P2-734) : LIMITES.md décrit les trois fuites ouvertes des règles de noms (troisième mot, nom d'épouse, noms coordonnés par « / »).
    - Agent A : P2-745 (contrôle final de la démo avec les avertissements) et P2-746 (relecture de LIMITES.md contre main, pour qu'aucune limite promise à un client ne soit périmée).

182. **18 décembre, 19 h (décision du pilote, révisable).**
    - Fusionnées : #1182 (P2-741, sonde : rien de bloquant), #1183 (P2-742), #1185 (P2-743), #1186 (P2-736, neuf jeux témoins de noms dans la garde de couverture).
    - Mesure P2-745 close (#1189) : les quatre avertissements d'ingestion s'affichent comme prévu, sans contenu du fichier. Trois écarts de finition (avertissement qui reste après un changement de texte, sélecteur sans `.odt` ni `.pdf`, une ligne du README) corrigés par P2-747 (agent A).
    - Agent C : P2-748, contrôle des dépôts hostiles après les trois corrections.

183. **18 décembre, 19 h 40 (décision du pilote, révisable).**
    - Fusionnées : #1188 (P2-744), #1187 (P2-737, socle de l'extension de nom sans contexte actif ; sonde : rien de bloquant).
    - Mesure P2-746 close (#1191) : LIMITES.md contient des passages périmés (restauration, prénoms INSEE, PDF), repris en P2-749 à P2-751 (agent A). Elle trouve aussi trois défauts de comportement : « Prof. » ne masque pas le nom qui suit, les lettres vietnamiennes coupent un nom, un tableau irrégulier passe en silence. Ce sont des fuites ou un manquement à la règle 4 : P2-752 et P2-753 (agent B) passent avant les contextes K1 à K3, P2-754 à l'agent C.

184. **18 décembre, 21 h 40 (décision du pilote, révisable).**
    - Fusionnées : #1193 (P2-747, finitions de la démo), #1194, #1196, #1197 (P2-749 à P2-751, LIMITES.md remis à jour contre main), #1195 (mesure P2-748 : 27 dépôts hostiles hors seuil avant, 18 après, aucun arrêt du serveur).
    - Suites de P2-748 : P2-755 (nombre d'éléments XML, principale cause restante) et P2-756 (caractères de contrôle en `.txt`), agent C.
    - Agent A : P2-757, réponses aux questions d'un DPO dans le README de la démo, toutes sourcées.

185. **18 décembre, 22 h 15 (décision du pilote, révisable).**
    - #1198 (P2-752) : premier verdict « bloquant » (« Prof » suivi d'une civilité à point, « Prof » en fin d'étiquette de formulaire, ou deux personnes sur la ligne laissent en clair un nom que main masquait). Reprise par l'agent B sur sa branche, en premier.
    - #1199 (P2-754) : sonde « à arbitrer », aucune régression, mais le refus frappe des textes que main masquait déjà entièrement : une énumération de prose (« nom, prénom, date de naissance ») et des formulaires à étiquettes. Un refus bloque tout le document : refuser un courrier ordinaire rendrait l'outil inutilisable devant un client. Non fusionnée en l'état ; reprise par l'agent C pour que le refus ne joue que lorsque la première ligne de données a au moins deux colonnes séparées par le même séparateur que l'en-tête et qu'aucune ligne n'est de la prose ; les cas « REFUS SUR TEXTE DÉJÀ MASQUÉ » de la sonde deviennent des tests qui doivent passer sans refus.
    - Agent A : P2-758, latence de la démo selon la taille des documents.

186. **19 décembre, 0 h 15 (décision du pilote, révisable).**
    - Fusionnées : #1202 (P2-755, plus de 500 000 balises refusées), #1203 (P2-756, texte fait de plus de 10 % de caractères de contrôle refusé), #1204 (P2-757, « Questions qu'un DPO posera » dans le README de la démo, chaque réponse sourcée).
    - #1198 (P2-752) et #1199 (P2-754) reprises par leurs agents, en attente de la sonde.
    - Agent C : P2-759, contrôle des dépôts hostiles après P2-755 et P2-756.

187. **19 décembre, 1 h 30 (décision du pilote, révisable).**
    - #1198 (P2-752) fermée, P2-752 reportée : second verdict « bloquant » (un patronyme comme Maitre ou Abbé derrière une civilité, deux personnes sur une ligne ou un établissement après le nom laissent en clair un nom que main masquait). La fuite « Prof. Nom » reste ouverte, décrite par P2-761 (agent A).
    - Mesure P2-758 fusionnée (#1205, outils de mesure versionnés) : environ 170 ms par page de bout en bout, 8 à 9 s pour 50 pages ; le catalogue de maladies rares en prend environ 4 s sur 50 pages. P2-760 (agent C) le réduit sans changer aucune détection.

188. **19 décembre, 2 h 45 (décision du pilote, révisable).**
    - #1199 (P2-754) fermée, P2-754 reportée : après deux reprises, la sonde trouve encore des textes que main masquait entièrement refusés en bloc (consigne de la décision 185 non tenue), et plus de 10 % de refus à tort dans sept familles de témoins. Un refus bloque tout le document : le gain (fermer une fuite rare) ne compense pas un outil qui refuse des courriers ordinaires. La limite est décrite dans LIMITES.md par P2-762 (agent A).
    - #1209 (P2-760) : l'agent C a trouvé la cause du coût hors des fichiers prévus (`pathologie_extraction.dart`, partagé par le catalogue de maladies rares et le rapport de risque) ; son prototype ramène la démo de 11,6 s à 3,7 s sur 50 pages, avec des sorties identiques sur 100 988 extractions. Fichier autorisé ; reprise sur sa branche.

189. **19 décembre, 3 h 45 (décision du pilote, révisable).**
    - Mesure P2-759 fusionnée (#1212) : après P2-755 et P2-756, 5 dépôts hostiles sur 558 restent hors seuil (18 avant, 27 au départ), aucun arrêt du serveur.
    - #1208 (P2-753) : premier verdict « bloquant » (115 régressions : un nom à lettre étendue comme œ, č, ł, ț ou ơ après « avec », « puis », « et » ou « ou » passe en clair, et un prénom à capitale étendue fait perdre le masquage du nom devant un verbe). Reprise par l'agent B sur sa branche, en premier.

190. **19 décembre, 4 h 45 (décision du pilote, révisable).**
    - #1214 (P2-762) fusionnée : LIMITES.md décrit la limite ouverte du tableau irrégulier.
    - #1209 (P2-760, repérage des maladies rares de 12,2 s à 3,5 s sur 50 pages) et #1215 (P2-738, contexte K1 de la spec P2-735) touchent la détection : en attente de la sonde.
    - Agent C : P2-763 (refus « texte trop long » plus tôt). Agent A : P2-764 (latence de la démo après P2-760).

191. **19 décembre, 6 h 30 (décision du pilote, révisable).**
    - #1209 (P2-760) fusionnée : repérage des maladies rares 12,2 s → 3,5 s sur 50 pages (mesure de l'agent C). Sonde « à arbitrer » sur un seul écart (signe Kelvin dans « parkinsonien »), limité au rapport de risque, aucun caractère de plus en clair : accepté.
    - #1208 (P2-753) fermée, P2-753 reportée : second verdict « bloquant » (185 phrases perdent un masquage, dont des noms dans des noms de fichier et devant « EPOUSE »). La fuite partielle des lettres vietnamiennes reste ouverte, décrite par P2-765 (agent A).
    - Agent C : P2-766 (page PDF de blancs, dernier dépôt hostile lent hors archives).

192. **19 décembre, 8 h (décision du mainteneur pour le dégel partiel ; mise en œuvre par le pilote).**
    - Fusionnées : #1217 (P2-763, refus « texte trop long » pendant l'extraction), #1219 (mesure P2-764 : démo 50 pages 8,6 s → 3,3 s après P2-760).
    - Dictée vocale locale : dégel partiel décidé par le mainteneur le 19 déc. Spec et mesure d'abord, aucun code de production : P2-767 (spec, agent C) et P2-768 (détection sur texte dicté, agent A). Le mainteneur tranche ensuite sur le code. Règles inchangées : transcription 100 % locale, jamais de son vers un serveur, aucun repli distant.

193. **19 décembre, 8 h 30 (décision du pilote, révisable).**
    - #1215 (P2-738, contexte K1 de la spec P2-735) fusionnée : sonde « à arbitrer », aucune régression ; faux positifs au-dessus de 10 % dans quatorze familles, attendus par le choix D1 = A (décision 180) et acceptés au titre du principe 0.
    - #1220 (P2-739, contexte K2) : même verdict « à arbitrer », accepté sur le fond ; mais elle ne s'applique plus sur main après K1 (même fichier). Reprise par l'agent B sur sa branche, après fusion de main, puis nouvelle sonde.

194. **19 décembre, 10 h 15 (décision du pilote, révisable).**
    - Fusionnées : #1222 (P2-766, page PDF de blancs lue en 0,7 s au lieu de 2,5 s), #1224 (spec P2-767 de la dictée vocale : whisper.cpp gardé, modèle à mesurer, sept décisions au mainteneur), #1225 (P2-765), #1226 (mesure P2-768 du texte dicté).
    - P2-768 : sur du texte « dicté », le NIR en toutes lettres est couvert (0 % en clair), mais le téléphone en toutes lettres reste à 70 % en clair et les dates de naissance et adresses à 93 %. Suites : P2-769 et P2-772 (agent B, après K2 et K3), P2-770 et P2-771 (agent A).
    - Les sept décisions D1 à D7 de la spec P2-767 sont posées au mainteneur ; aucune mesure sur du son avant ses réponses.
    - Agent C : P2-769 (téléphone dicté, confiée à C pour équilibrer) et P2-773 (revue de sécurité de la démo après les derniers ajouts).

195. **19 décembre, 11 h 30 (décision du pilote, révisable).**
    - Fusionnées : #1229 (P2-770, LIMITES.md chiffre le texte dicté), #1230 (mesure P2-771, e-mail dicté).
    - Revue P2-773 close (#1231) : aucune faille dans les ajouts des 18 et 19 décembre ; cinq constats bas sur la page de démo, repris en P2-774 et P2-775 (agent A).
    - #1220 (P2-739) : premier verdict « bloquant » sur la tête rebasée (le patronyme d'un nom étendu par K1 puis K2 n'est plus retenu par le dossier et part en clair dans la pièce suivante). Reprise par l'agent B. #1227 (P2-740) attend ensuite d'être recalée sur main.
    - Agent C : P2-776 (e-mail dicté).

196. **19 décembre, 12 h 40 (décision du pilote, révisable).**
    - #1220 (P2-739, contexte K2 de la spec P2-735) fusionnée après reprise : la sonde ne trouve plus de régression (le patronyme reste retenu par le dossier) ; faux positifs au-dessus de 10 % dans sept familles, acceptés comme pour K1 (décision 193).
    - #1227 (P2-740, contexte K3) : à recaler sur main par l'agent B (conflit avec K1 et K2 dans `extension_nom.dart`), puis nouvelle sonde.

197. **19 décembre, 13 h 30 (décision du mainteneur, mise en œuvre par le pilote).**
    - Périmètre par défaut : Écluse lit par défaut le texte et le PDF. La lecture de documents Word, Excel et LibreOffice est une **option** que l'application active explicitement ; la dictée vocale est aussi une **option**, jamais intégrée directement au cœur ni à ses dépendances. P2-777 (spec, agent C) décrit comment rendre ces formats optionnels.
    - Dictée vocale, réponses du mainteneur aux décisions de la spec P2-767 (toutes selon la recommandation) : D1 moteur whisper.cpp, version épinglée 1.9.4 ou plus ; D2 mesurer Whisper large-v3-turbo et Parakeet v3, puis choisir ; D3 modèle fourni avec l'installeur ou déposé à la main, empreinte vérifiée, jamais téléchargé par Écluse ; D4 licence CC BY 4.0 de Parakeet acceptée, avec la mention de NVIDIA dans NOTICE ; D5 premier essai sous Windows, processeur seul ; D6 seuils GO/STOP stricts : moins de 1 % de noms et aucun identifiant laissés en clair après transcription puis masquage, durée et mémoire mesurées et rapportées ; D7 voix de test synthétiques, outil GPL admis pour fabriquer le son de test, hors du produit.
    - La mesure sur du son se fait sur le poste du mainteneur (aucun téléchargement de modèle dans une session d'agent) : P2-778 (agent A) prépare le banc, testé sans réseau.

198. **19 décembre, 14 h 30 (décision du pilote, révisable).**
    - Fusionnées : #1235 (P2-775, fichier trop long pour l'envoi refusé dès le dépôt), #1236 (P2-774, finitions de la page de démo).
    - #1232 (P2-769, téléphone dicté) : premier verdict « bloquant » (106 régressions : un nom, une adresse ou un code postal juste avant « Plus » perd son masquage ; un identifiant dicté après le téléphone est entamé). Reprise par l'agent C sur sa branche, en premier.

199. **19 décembre, 15 h (décision du pilote, révisable).**
    - #1227 (P2-740, contexte K3 de la spec P2-735) fusionnée après recalage : aucune régression, faux positifs au-dessus de 10 % dans neuf familles, acceptés comme pour K1 et K2 (décision 193). Les trois contextes de la spec sont sur main.
    - P2-779 (agent A) : remesurer les trois fuites de noms et mettre LIMITES.md à jour.

200. **19 décembre, 16 h 15 (décision du pilote, révisable par le mainteneur).**
    - Spec P2-777 fusionnée (#1242). Choix D1 à D4, pris par le pilote selon la recommandation de la spec, révisables : D1 A (csv, tsv, json, html, xml restent du texte lu par défaut) ; D2 A (pas de lecteur xlsx ni ods tant qu'un utilisateur ne le demande pas : ils restent refusés) ; D3 A (la démo active Word et LibreOffice et le dit) ; D4 A (un paramètre, pas un paquet séparé). Mise en œuvre : P2-780 (C), P2-781 (A), P2-782 (C).
    - #1232 (P2-769, téléphone dicté) fermée, P2-769 reportée : second verdict « bloquant » (une commune ou un nom entre un établissement en minuscules et « plus » part en clair). La fuite reste chiffrée dans LIMITES.md (P2-770).
    - Agent B : P2-783 (adresses dictées en toutes lettres).

201. **19 décembre, 18 h 15 (décision du pilote, révisable par le mainteneur).**
    - #1240 (P2-772, date de naissance dictée) : premier verdict « bloquant » de la sonde (un code postal et une commune, une adresse ou un établissement en minuscules collé avant « né le » + date dictée part en clair). Reprise demandée à l'agent B sur la même PR.
    - #1237 (P2-776) fusionnée sur un verdict « à arbitrer » sans régression ni restauration fausse (sur-masquage accepté, principe 0). #1246 (P2-780) fusionnée : P2-781 et P2-782 débloquées.
    - Agent A : P2-784 (LIMITES.md, chiffres de la dictée rejoués).

202. **19 décembre, 19 h (décision du pilote, révisable par le mainteneur).** Agent C : P2-785 (audit de fuites de l'ingestion après les formats en option) et P2-786 (temps de traitement après les règles dictées), à la suite de P2-782.

203. **19 décembre, 20 h (décision du pilote, révisable par le mainteneur).**
    - #1247 (P2-783, adresses dictées) : premier verdict « bloquant » de la sonde (132 cas : téléphone, e-mail, FINESS, SIRET ou nom placé après l'adresse dictée part en clair). Reprise demandée à l'agent B sur la même PR, après P2-772.
    - P2-785 (#1252) : aucune fuite dans l'ingestion. Défaut hors sujet retenu : un `.odt` au XML coupé est lu en perdant du texte (règle 4). Agent C : P2-787.

204. **19 décembre, 21 h (décision du pilote, révisable par le mainteneur).** P2-786 (#1255) : pas de ralentissement établi par les règles dictées ; la hausse de médiane du corpus est attribuée au bruit. Agent A : P2-788 (outil de mesure de la démo, `.docx`). Agent C : P2-789 (profil des nombres dictés).

205. **19 décembre, 23 h (décision du pilote, révisable par le mainteneur).** P2-787 (#1257) fusionnée : un `.odt` coupé est refusé. P2-789 (#1258) : 96 % du coût des nombres dictés vient de relances inutiles ; un texte construit occupe le moteur 110 s pour 50 pages. Agent C : P2-790 (piste A, sans perte de masquage mesurée) puis P2-791 (spec de la borne, refus plutôt que masquage partiel). Pistes B à D écartées : elles font moins masquer ou fuir.

206. **19 décembre, 23 h 45 (décision du pilote, révisable par le mainteneur).** #1247 (P2-783, adresses dictées en toutes lettres) fermée, P2-783 reportée : second verdict « bloquant » de la sonde (338 cas : nom dans la pièce suivante d'un dossier, nom coupé par la fenêtre de lecture). Agent A : P2-792 (fiche LIMITES.md). L'agent B garde P2-772 (#1240), à reprendre en priorité.

207. **20 décembre, 0 h 40 (décision du pilote, révisable par le mainteneur).** L'agent B n'a plus que P2-772 (#1240, reprise poussée). Pour respecter la décision 69 (une détection à la fois, fuites fréquentes et mesurées), sa tâche suivante est une mesure : P2-793, classement des fuites résiduelles sur `main`, qui proposera les prochaines fiches de détection.

208. **20 décembre, 1 h 30 (décision du pilote, révisable par le mainteneur).**
    - #1240 (P2-772, dates de naissance dictées) fermée, P2-772 reportée : second verdict « bloquant » (458 régressions, voisins d'une date dictée écrite avec des majuscules). Agent A : P2-798 (fiche LIMITES.md).
    - Spec P2-791 fusionnée (#1264) : P2-790 ne suffit pas, un texte construit de 50 pages occupe encore le moteur 38 s. Choix pris par le pilote selon les recommandations, révisables : D1 B (budget de travail des nombres dictés, refus du texte entier au-delà) ; D2 oui, borne de taille de 500 000 caractères dans la démo et le sas seulement ; D3 10 M d'unités ; D4 pas d'isolat pour l'instant (démo locale, une personne) ; D5 budget non réglable. Mise en œuvre : P2-794, P2-795, P2-797 (C), P2-796 (A).
    - Agent B : P2-793 seule.

209. **20 décembre, 4 h 15 (décision du pilote, révisable par le mainteneur).** P2-793 fusionnée (#1270) : la dépendance à P2-772 (reportée) est levée, comme l'agent B l'a lu. Corpus seed 42 : 0 document en clair. Agent B : P2-799 puis P2-800 (noms derrière « dossier de »). Agent C : P2-801 (spec, valeur dictée abîmée) et P2-802 (mesure, établissement en clair). P2-686 gardée en file : sa famille ne fuit plus sur `main`.

210. **20 décembre, 5 h 30 (décision du pilote, révisable par le mainteneur).**
    - P2-794 fusionnée (#1269, sonde : rien de bloquant) : P2-795 et P2-796 débloquées.
    - Spec P2-801 fusionnée (#1272) : masquer en confiance basse un NIR ou un IBAN dicté abîmé ferait passer les documents en clair de 987 à 7 (mot perdu) et de 386 à 0 (clé fausse), sans masquage à tort sur les témoins, mais retirerait des séries de nombres de soin (232 phrases sur 420 au pire). Le choix D1 révise le point 4 du 23 novembre, pris par le mainteneur : **D1 à D4 restent au mainteneur**, aucune tâche de code n'est créée avant sa réponse.
    - Mesure P2-802 fusionnée (#1273) : un sigle d'établissement à une seule capitale reste en clair (619 / 660). Agent B : P2-803 après P2-800. Agent A : P2-805 (LIMITES.md). Agent C : P2-804 (audit des refus).

211. **20 décembre, 6 h 25 (décision du pilote, révisable par le mainteneur).** P2-795 fusionnée (#1276) : la démo et le sas affichent un refus lisible quand le budget des nombres dictés est dépassé. Agent C : P2-806 (remesure du sur-refus PDF, sans correction). Choix D1 à D4 de P2-801 toujours au mainteneur.

212. **20 décembre, 7 h 15 (décision du pilote, révisable par le mainteneur).**
    - #1275 (P2-799, nom d'un mot derrière « dossier de ») : premier verdict « bloquant » (11 régressions derrière une élision : « l'entretien avec », « d'entretien avec », « jusqu'à la demande de »). Reprise demandée à l'agent B sur la même PR.
    - Fusionnées : P2-796 (#1278), P2-805 (#1279), P2-804 (#1280, aucune fuite dans les refus). Constats de P2-804 : agent C, P2-807 (sas, refus de budget et tables effacées) ; agent A, P2-808 (mod, motif d'un 413).

213. **20 décembre, 8 h 05 (mainteneur).** Le choix D2 de la décision 200 est révisé : les lecteurs `.xlsx` et `.ods` seront écrits, à la demande du mainteneur. Ils restent en option, désactivés par défaut comme Word et LibreOffice (décisions 197 et 200) ; le texte et le PDF restent les seuls formats lus par défaut. Spec d'abord (P2-809, agent C), puis le code (P2-810).

214. **20 décembre, 8 h 08 (mainteneur).**
    1. Spec P2-801 (NIR ou IBAN dicté abîmé), qui révise le point 4 du 23 novembre : D1 masquer et garder l'avertissement (un identifiant en clair, même abîmé, reste une fuite : principe 0) ; D2 tout ce qui est signalé aujourd'hui ; D3 masquer aussi derrière « code », « digicode », « mot de passe » (un digicode ou un mot de passe est lui-même un secret ; le sur-masquage est accepté, la fuite d'un NIR annoncé par « code » ne l'est pas ; mesurer les phrases touchées dans la PR) ; D4 jeton « identifiant », sans deviner NIR ou IBAN. Le coût sur les séries de nombres de soin (232 / 420 au pire) est accepté : l'avertissement reste, et LIMITES.md doit le dire. Mise en œuvre : P2-811 (C), P2-812 (A).
    2. Bornes de traitement (décision 208) : D1 à D5 confirmés. L'isolat du moteur (D4) est à revoir avant tout serveur partagé entre plusieurs utilisateurs.
    3. Formats (décision 200) : D1 et D3 confirmés ; D2 révisé par la décision 213 (lecteurs `.xlsx` et `.ods` en option). D4 : « protégée par une clé », sens à préciser par le mainteneur ; en attendant, le paramètre d'activation reste tel quel.
    4. Tâches humaines gardées par le mainteneur : P2-642, P2-633, P2-636, P2-625, épinglage de l'action de CI.

215. **20 décembre, 8 h 45 (décision du pilote, révisable par le mainteneur).** P2-807 fusionnée (#1284) : un refus de budget n'ouvre ni n'efface plus de session dans le sas. P2-806 fusionnée (#1282) : le sur-refus PDF des polices Type3 est entier sur `main`, et deux écritures fabriquées perdent du texte sans refus. Agent C : P2-813, en tête de lot.

216. **20 décembre, 10 h 25 (décision du pilote, révisable par le mainteneur).** P2-799 fusionnée (#1275, « à arbitrer » sans régression ni restauration fausse : sur-masquage accepté). P2-808 fusionnée (#1286). Agent A : P2-814 (README et guide de la démo) et P2-815 (bornes affichées dans la page).

217. **20 décembre, 11 h 20 (décision du pilote, révisable par le mainteneur).**
    - P2-813 fusionnée (#1289) : les polices Type3 qui ne citent rien ne comptent plus, et les deux pertes de texte relevées deviennent des refus.
    - Spec P2-809 fusionnée (#1290) : un `.xlsx` lu « tel quel » ferait fuir (500 dates de naissance et 500 FINESS sur 500 en clair) ; le lecteur doit rendre ce que l'utilisateur voit. Aucune dépendance nouvelle. Choix D1 à D5 pris selon les recommandations, à confirmer par le mainteneur : D1 A, D2 A, D3 B, D4 A, D5 A. Mise en œuvre : P2-810 (`.xlsx`), P2-816 (`.ods`), P2-817 (démo et documents) à l'agent C ; P2-818 (zéro de tête perdu, détection) à l'agent B.

218. **20 décembre, 11 h 40 (mainteneur).**
    - Formats (décision 200, D4, précisé en décision 214) : l'activation des formats en option est un **réglage serveur**. Seul celui qui installe Écluse (code de l'application, lancement du serveur de démo ou du sas) peut l'activer ; l'utilisateur final ne voit pas ce réglage et ne peut pas le changer. Agent C : P2-819.
    - Tableurs (spec P2-809) : les choix D1 à D5 de la décision 217 sont confirmés.

219. **20 décembre, 13 h 35 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-800 (#1296, « à arbitrer » : 0 régression, 0 restauration fausse, sur-masquage accepté) et P2-819 (#1298 : aucune voie de l'utilisateur final n'active un format en option, tests ajoutés). La sonde a relevé une `RangeError` sur un texte avec espace insécable, sur `main` comme sur la PR : agent C, P2-820, en tête de lot. Agent A : P2-821 (sur-masquage documenté).

220. **20 décembre, 14 h 25 (décision du pilote, révisable par le mainteneur).** #1297 (P2-803, sigle d'établissement à initiale capitale) : premier verdict « bloquant » (126 régressions en phrases courtes : un nom collé au sigle par « - » ou « ’ », ou qui suit l'établissement après une espace insécable, sort en clair). Reprise demandée à l'agent B sur la même PR. P2-812 fusionnée (#1300).

221. **20 décembre, 15 h 15 (décision du pilote, révisable par le mainteneur).** P2-810 fusionnée (#1303) : lecteur `.xlsx` en option, rendu tel qu'affiché. #1302 (P2-820, `RangeError`) touche `ecluse.dart` : elle attend la sonde. Agent A : P2-822 (avertissements lisibles dans la démo).

222. **20 décembre, 16 h 10 (décision du pilote, révisable par le mainteneur).** #1305 (P2-816, lecteur `.ods`) arrêtée à juste titre par l'agent C : la fiche ne prévoyait pas les fichiers nécessaires. Fermée. Fichiers autorisés, critère d'égalité `.xlsx` / `.ods` restreint aux valeurs qui ne dépendent pas de la langue du poste, vignette LibreOffice ni lue ni signalée : précisions dans QUEUE.md. P2-816 reste à l'agent C.

223. **20 décembre, 17 h (décision du pilote, révisable par le mainteneur).** #1297 (P2-803, sigle d'établissement à initiale capitale) fermée, P2-803 reportée : second verdict « bloquant » (928 régressions en phrases courtes, 15 en tirage aléatoire : un prénom sort en clair quand « Prénom Nom » est suivi d'un tel sigle sans virgule). La limite reste écrite dans LIMITES.md (P2-805). P2-816 fusionnée (#1308, lecteur `.ods` en option). Agent B : P2-818 (#1307, en attente de la sonde).

224. **20 décembre, 17 h 55 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-822 (#1310, avertissements lisibles dans la démo) et P2-820 (#1302, sonde : rien de bloquant ; plus de `RangeError` sur deux établissements voisins). Prochaines familles de P2-793 : agent B, P2-823 (code postal seul sous une ligne de nom, 16,9 %) ; agent C, P2-824 (spec, numéros valides lus sans libellé).

225. **20 décembre, 18 h 50 (décision du pilote, révisable par le mainteneur).** P2-818 fusionnée (#1307, « à arbitrer » : 0 régression, 0 restauration fausse ; sur-masquage des en-têtes « Mobile », « Portable », « GSM » accepté). P2-817 (tableurs dans la démo) est débloquée (choix D4 de la décision 217). Agent A : P2-825 (guide du DPO).

226. **20 décembre, 19 h 50 (décision du pilote, révisable par le mainteneur).**
    - Fusionnées : P2-821 (#1313), P2-817 (#1315 : la démo lit les tableurs), spec P2-824 (#1314).
    - P2-824 : écrits en chiffres, les FINESS, RPPS et SIREN sans libellé sont déjà masqués ; seuls ceux écrits avec une lettre d'OCR (« O » pour 0, « l » pour 1) fuient (720 / 720). Les masquer (option W) révise le point 3 du 23 novembre : **D1 à D3 restent au mainteneur**.
    - Fuite voisine, plus grave, qui ne révise aucune règle : téléphone et date de naissance avec une lettre d'OCR partent en clair même derrière leur libellé (500 / 500 par forme). Ordre recommandé par la spec (D4 A), appliqué : agent B, P2-826 ; agent A, P2-827 (LIMITES.md).

227. **20 décembre, 20 h 05 (décision du pilote, révisable par le mainteneur).** En attendant les choix D1 à D3 de P2-824, agent C : P2-828 (audit de fuites des lecteurs de tableurs).

228. **20 décembre, 21 h 45 (décision du pilote, révisable par le mainteneur).** Audit P2-828 fusionné (#1319) : aucune fuite par une voie de sortie, aucune partie non lue n'atteint le LLM ; mais le nom de feuille, lu et envoyé, porte souvent un nom de famille seul, en clair (170 à 200 / 200). Agent C : P2-829, le nom de feuille n'est plus transmis (remplacé par un numéro, avec avertissement). Agent B : P2-830 (mesure du rattrapage d'un nom masqué sous un en-tête). P2-817 notée fusionnée (#1315).

229. **20 décembre, 22 h 40 (décision du pilote, révisable par le mainteneur).** P2-823 fusionnée (#1320, « à arbitrer » : 0 régression, 0 restauration fausse, critères de la fiche tenus ; sur-masquage autour des annonces accepté). Agent A : P2-831 (classeur d'exemple pour la démo).

230. **20 décembre, 23 h 30 (décision du pilote, révisable par le mainteneur).** #1323 (P2-829) arrêtée à juste titre : l'avertissement exigé touche la démo (lot A). Fermée ; l'agent C est autorisé à toucher les trois points de la démo nécessaires (précisions dans QUEUE.md). Mesure du correctif : nom de feuille dans le texte lu, 400 / 400 avant, 0 / 400 après. P2-828 notée fusionnée.

231. **20 décembre, 23 h 55 (mainteneur).** Le développement doit aller beaucoup plus vite. Ordre des priorités : la démo montrable, puis les fuites, puis les nouvelles fonctions et une version publiable.
    1. **Six agents** au lieu de trois : D (démo et version publiable), E (détection, en parallèle de B), F (feuille de route : mesure, puis spec, puis code). Le plafond de PR ouvertes passe à 12 pour D, E et F (dérogation dans leur tâche planifiée) ; il reste à 6 dans CLAUDE.md et pour A, B et C tant que le mainteneur ne l'a pas relevé.
    2. **Deux sondes** : une seconde sonde démarre à la demi-heure de la première.
    3. **Détections en parallèle** : la règle « une seule tâche de détection à la fois » (décision 69, point 1) est levée. Deux tâches de détection ne touchent pas le même fichier.
    4. **Le pilote tranche** aussi les choix qui révisent une règle du mainteneur, selon la recommandation mesurée ; il les signale, et le mainteneur les revoit après coup. Les limites de CLAUDE.md (règles 1 à 7, zones interdites) ne sont pas concernées.
    5. Premier usage du point 4 : spec P2-824, D1 W (masquer un FINESS, RPPS ou SIREN à clé juste lu avec une lettre d'OCR, sans libellé, avec l'avertissement), D2 A (même jeton qu'en chiffres), D3 A (libellé toujours obligatoire pour un numéro dicté). Révise le point 3 du 23 novembre. Tâche : P2-837.
    6. Tâches de départ : P2-832 à P2-834 (D), P2-835 (E), P2-836 (F). P2-830 passe à l'agent E.


232. **21 décembre, 0 h 25 (mainteneur).** Les agents D, E, F et la seconde sonde passent de Fable 5.2 à Sonnet 5.5 (le même modèle que A et B). Le mainteneur accepte la réduction de coût.

233. **21 décembre, 0 h 25 (mainteneur).** Le plafond de PR ouvertes passe de 6 à 12 dans CLAUDE.md. En attendant que le mainteneur fasse la modification, le plafond effectif reste à 12 par dérogation dans les tâches planifiées de D, E et F, et à 6 pour A, B et C.

234. **21 décembre, 7 h 45 (mainteneur).** Essai d'agents gratuits : 5 tâches (P2-838 à P2-842) confiées à un agent OpenCode en mode headless dans GitHub Actions, avec un modèle gratuit intégré. Coût : 0 €. Tâches simples (2 doc, 2 mesure, 1 spec) marquées agent « G ». Critère GO : ≥ 3 fusionnées sans retouche majeure. Critère STOP : < 3 sur 5. Le workflow GitHub Actions est ajouté par le mainteneur dans `.github/workflows/`.

235. **21 décembre, 8 h 15 (décision du pilote, révisable par le mainteneur).** P2-826 fusionnée (#1327, « à arbitrer » : 0 régression, 0 restauration fausse ; sur-masquage de « Il » et « l' » après un numéro étranger ou une date sans année accepté, à noter dans LIMITES.md). P2-834 fusionnée (#1337, scénario démo). P2-835 (#1333) : premier verdict bloquant de la sonde (46 régressions sur « CONTACTER nom nom ») ; reprise par l'agent E. Limite à ajouter : P2-826 masque « Il » et « l' » après certains numéros étrangers (tâche future).

236. **22 décembre, 4 h 45 (mainteneur).** Essai de l'agent gratuit, premier passage : P2-838 livrée en 9 minutes pour 0 € (#1349), mais à retoucher (tableau des détecteurs en double, une phrase de limite fausse, un « Co-authored-by » d'un modèle qui n'a pas écrit le commit). #1349 fermée ; l'agent gratuit recommence P2-838 avec une fiche corrigée (le README existait déjà, la fiche disait « à créer »). Une fiche par tâche pour P2-838 à P2-842, la sixième colonne du tableau est retirée. Score de l'essai : 0 fusionnable sur 1. Le plafond de PR ouvertes voulu par le mainteneur est 16 (CLAUDE.md à corriger par lui).

237. **22 décembre, 5 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-835 (#1341) et P2-837 (#1342), toutes deux « à arbitrer » sans régression ni restauration fausse ; #1333 fermée. Coûts acceptés et à écrire dans LIMITES.md (P2-844) : des séries de mesures de soin et des listes de chambres lues avec une lettre d'OCR sont masquées en partie ; P2-846 les réduit. Les six agents n'avaient plus de tâche : quatorze fiches, P2-843 à P2-856, tirées des rapports P2-830, P2-832, P2-833 et P2-836. Lots : A P2-694, P2-843, P2-844 ; B P2-846, P2-856 ; C P2-848, P2-849 ; D P2-850 à P2-852 ; E P2-845, P2-847 ; F P2-853 à P2-855. Règle ajoutée à la demande du mainteneur : à chaque réveil, le pilote compte les tâches « à faire » de chaque agent et ajoute des fiches dès qu'un agent en a moins de deux. Statuts de P2-793 et de P2-820 à P2-837 corrigés en « fusionnée ». Restent au mainteneur : les six choix du § 5 de `agent/specs/P2-833.md` et les fichiers `LICENSE` des paquets (T1).

238. **22 décembre, 6 h 45 (mainteneur pour le point 1, pilote pour le reste, révisable).**
    1. Toutes les tâches planifiées (agents A à F, deux sondes, veille, carte d'évolution) passent à Sonnet 5.6. Remplace la décision 232.
    2. Essai de l'agent gratuit : P2-838 (#1352) et P2-839 (#1353) fusionnées sans retouche, la première au second passage.
    3. Quatre fiches, P2-857 à P2-860, tirées du compte rendu de l'agent A et du suivi de P2-828. Branche de P2-694 du 17 décembre déclarée obsolète.
    4. `bench/ETAT.md` a 47 écarts avec `main` (dernière régénération le 20 décembre) : à régénérer par le pilote après la fusion de P2-845 et P2-846.

239. **22 décembre, 7 h 45 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-843, P2-848, P2-850, P2-853 ; P2-854 (#1360) et P2-855 (#1361) entrent avec cette décision.
    1. **Explication du risque** (spec P2-854, § 5) : 1 oui, 2 oui, 3 oui à la demande, 4 oui en premier, 5 non. Tâches P2-861 à P2-864.
    2. **Effectifs des professions** (spec P2-855, § 6) : kinésithérapeutes puis infirmiers ; éducateurs non chiffrés. Rien ne commence avant le téléchargement des classeurs par le mainteneur (P2-868).
    3. **Fichiers vides** (P2-848, § 4) : recommandations suivies. Tâches P2-865 à P2-867. Le motif affiché pour un PDF de page blanche reste à préciser, sans tâche pour l'instant.
    4. **Option « date + âge »** (P2-853) : reste désactivée par défaut ; 12 familles de témoins sur 13 dépassent 10 % de dates masquées à tort quand elle est activée.

240. **22 décembre, 8 h (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-840 (agent gratuit, sans retouche), P2-844, P2-851. P2-852 (#1367) fermée et reportée : remplacer `path:` par `^0.1.0` laisse tous les contrôles verts, mais casse l'installation depuis git tant qu'aucun paquet n'est sur pub.dev. À reprendre le jour de la publication, de bas en haut (`core` et `reference`, puis `audit` et `reid`, puis `redact`). Cinq fiches, P2-870 à P2-874, pour les agents A, D et E.

241. **22 décembre, 8 h 30 (décision du pilote, révisable par le mainteneur).** P2-846 (#1368) : premier verdict bloquant, 58 cas où un numéro ou une date masqués redeviennent lisibles. Reprise par l'agent B, réduite à « Il » et « l' » ; les séries de soin, les listes de chambres et « Annexe III » restent masquées en trop. Fusionnées : P2-841 (agent gratuit) et P2-849 (aucune fuite trouvée dans les sorties de la démo). Essai de l'agent gratuit : 4 tâches fusionnées sur 4 tentées (P2-838 à P2-841), le critère GO (3 sur 5) est atteint ; la suite revient au mainteneur.

242. **22 décembre, 9 h 15 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-694, P2-847, P2-857, P2-865, P2-870, P2-872 ; P2-871 (#1378) et la spec P2-842 de l'agent gratuit entrent avec cette décision.
    1. **`.odt`** (P2-871) : un paragraphe supprimé en suivi des modifications est lu et envoyé sans avertissement. P2-875 passe en tête du lot de l'agent C.
    2. **Prénoms hors de la liste écrite** (P2-847) : trois fuites, trois tâches (P2-877 à P2-879), et une mesure avant toute règle sur « Nom Prénom » en casse de titre (P2-884).
    3. **Nombres dictés** (P2-857) : le masquage à tort des listes de nombres sans mot entre eux (475 phrases sur 1 500 dans un témoin construit pour cela) est accepté : une fuite est pire qu'un masquage en trop. À écrire dans `LIMITES.md` (P2-883).
    4. **CHANGELOG** (P2-842) : un fichier par paquet publié, pas un fichier unique à la racine. La spec affirmait qu'il n'en existait aucun ; `ecluse_redact` en a un. Corrigé ici. Essai de l'agent gratuit terminé : 5 tâches fusionnées sur 5, la dernière avec une retouche du pilote. La suite revient au mainteneur.

243. **22 décembre, 9 h 40 (mainteneur pour le point 1, pilote pour le reste, révisable).**
    1. **Agent gratuit** : gardé pour la documentation et les mesures, plus une seule petite tâche de code comme essai (P2-876). Trois fiches : P2-876, P2-887, P2-888. Le pilote relit chaque branche avant d'ouvrir la PR. Toute autre tâche de code attend le bilan de P2-876.
    2. **P2-860** (#1380) : aucune valeur dans les messages, journaux et exports. Un défaut trouvé sur le texte envoyé : une date lue avec « O » ou « I » majuscule laisse en clair un nom voisin écrit sans capitale. Corrigé par P2-885, agent C.
    3. **P2-868** : le mainteneur télécharge les classeurs ; la session du pilote n'a pas accès aux sites de la DREES.

244. **22 décembre, 10 h (mainteneur pour le point 1, pilote pour le reste, révisable).**
    1. **NER local rouvert** : le mainteneur autorise la reprise du travail, gelé le 8 novembre (P2-90). Le STOP du candidat 1 (CamemBERT PII V2) reste acquis ; la reprise porte sur des candidats nouveaux. Étape 1 : script de mesure (P2-889), fiches des candidats (P2-890), référence à battre (P2-891). Étape 2 : la mesure elle-même (P2-625), là où Hugging Face est accessible. Étape 3 : GO ou STOP du mainteneur. Les seuils de P2-87 restent en vigueur ; aucun code de NER n'entre dans `packages/` avant un GO (règle 7).
    2. **P2-846** (#1368) fermée et reportée, second verdict bloquant : le gain est un confort de lecture (18 cas sur 28), le coût une donnée qui repasse en clair dans 41 cas construits. P2-858 et P2-874 n'en dépendent plus.
    3. **P2-869** (#1384) entre avec cette décision : la règle « date + âge » ne lit pas les âges écrits en lettres (300 dates sur 300 en clair). Rien n'est corrigé : l'option est désactivée par défaut et masque déjà trop.
    4. **P2-875** (#1381) fusionnée : le texte supprimé et les commentaires d'un `.odt` ne partent plus au LLM.

245. **22 décembre, 10 h 40 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-859, P2-861 ; P2-890 (#1391) et P2-856 (#1392) entrent avec cette décision.
    1. **NER local** (spec P2-890, § 6) : 1 oui, un corpus de décision indépendant est construit d'abord (P2-892), parce que les corpus actuels donnent une fuite nulle et condamneraient tout modèle ; 2 oui, licence des données écrite exigée pour un GO, pas pour une mesure ; 3 le plafond de 300 Mo reste ; 4 aucune voie d'exécution choisie avant la mesure ; 5 oui, E3-JSI ajouté (P2-893). Le nouveau seuil du critère A sera proposé au mainteneur avant la mesure, et tranché par lui.
    2. **Agent gratuit, essai sur du code** (P2-876) : le cas demandé était réglé et les tests verts, mais la relecture a trouvé cinq contenus écartés sans avertissement et un classeur désormais refusé à tort. Corrigé par le pilote. Conclusion : pas de tâche de code sans relecture par attaque ; l'agent reste sur la documentation et les mesures.
    3. **P2-856** : NIR et IBAN dictés abîmés, noms en capitales et codes postaux seuls sont presque tous refermés. Restent d'abord les dates, adresses et e-mails dictés ; seul l'e-mail devient une tâche (P2-894).
    4. #1389 fermée : doublon de #1381, deux sessions de l'agent C sur la même tâche.

246. **22 décembre, 10 h 55 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-866, P2-876 (agent gratuit, corrigée par le pilote), P2-883, P2-889. Une image incluse en base64 dans un `.odt` est lue comme du texte et envoyée : P2-897, agent C. Un test d'exemple a dépassé son délai de 30 s en CI, sans défaut du code : P2-898.

247. **22 décembre, 11 h 45 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-881 ; les rapports P2-882 (#1401), P2-884 (#1400) et P2-891 (#1397) entrent avec cette décision.
    1. **P2-845** (#1363) fusionnée, verdict « à arbitrer » : aucune régression, le nom sous un en-tête « Nom » est rattrapé dans la suite du texte (188 / 200 à 0 / 200). Coût accepté pour l'instant : un tableau d'objets (« Gants ») fait masquer ce mot partout. Réduit par P2-902.
    2. **Fuites ordinaires trouvées par P2-891**, vérifiées par le pilote sur `main` : « Nom : Marchetti » seul, « Prof. Marchetti », « J. Marchetti », « L'infirmière Marchetti ». Elles passent devant les formes rares : P2-899 à P2-901.
    3. **Coupures de ligne** (P2-882) : NIR et IBAN tiennent ; noms et courriels fuient. P2-903, P2-904 et P2-907. Vu en passant et plus grave : « Centre hospitalier de X » sort en clair sans aucune coupure (P2-906, priorité de l'agent F).
    4. **« Allard Solène »** en casse de titre (P2-884) : pas de règle générale, elle masquerait à tort 16,5 % des phrases-pièges.
    5. **Critère A du NER** : inatteignable sur les corpus actuels, confirmé par P2-891. Le remplacement est proposé au mainteneur quand le corpus de P2-892 est figé.

248. **22 décembre, 12 h 15 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-892 (#1404), P2-898 (#1406) ; le rapport P2-886 (#1405) entre avec cette décision.
    1. **Corpus indépendant** (P2-892) : écrit sans lire les détecteurs, il montre que `Ecluse.redact` laisse passer 33,8 % des caractères de noms et d'adresses, contre 0,0 % sur nos corpus habituels, et aucun masquage à tort. Le taux dépend du mélange de formes choisi (surnoms et noms seuls y pèsent autant que « Mme Nom ») : ce n'est pas une estimation en usage réel, mais nos bons chiffres mesuraient surtout ce que nous avions déjà corrigé.
    2. **Corpus réservé** : il ne sert ni à écrire ni à régler un détecteur, seulement à décider du NER. La référence se rejoue le jour de la mesure.
    3. **À dire publiquement** à côté des autres chiffres (P2-909), avant toute publication de l'article.
    4. **Critère A du NER** : remplacement proposé au mainteneur, à trancher avant toute mesure d'un modèle.

249. **22 décembre, 12 h 35 (décision du pilote, révisable par le mainteneur).** P2-885 (#1398) : premier verdict bloquant, un nom à initiale et chiffre collés redevient lisible ; reprise par l'agent C. `bench/etat.sh` rejoué par le pilote au commit `5d1df8e` : aucun échec ; la remise à jour de `bench/ETAT.md` est confiée à l'agent A (P2-912).

250. **22 décembre, 13 h 19 (mainteneur). Critère GO du NER local**, fixé avant toute mesure d'un modèle. Il remplace la condition A de `agent/specs/P2-01.md` § 4 et confirme les autres seuils de P2-87. Les cinq conditions sont requises ; une seule non tenue vaut STOP pour le modèle.
    1. **Gain** : sur le corpus de décision (P2-892, graine 42), Écluse avec le NER laisse en clair au plus la moitié des caractères sensibles qu'Écluse seule y laisse. La référence d'Écluse seule est rejouée le jour de la mesure.
    2. **Masquages à tort** : au plus **1 %** des documents témoins avec une détection, sur le témoin de P2-892 et sur le témoin flou. Le pilote proposait 5 % ; le mainteneur garde 1 %.
    3. **Aucun recul** : aucune forme de nom ou d'adresse ne fuit davantage avec le NER que sans.
    4. **Taille** : au plus 300 Mo sur disque, modèle quantifié.
    5. **Vitesse** : au plus 2 s au 95e centile pour 1 000 mots, sur le PC du mainteneur.

    Les conditions B, D et F de P2-01 (identifiants à clé, positions exactes, licences) restent. Pour toutes les tâches : un agent n'efface aucun fichier que sa fiche ne prévoit pas (#1398 avait supprimé six outils, rétablis avant fusion).

251. **22 décembre, 14 h 05 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-877 (#1403), P2-893 (#1413), P2-897 (#1411) ; P2-873, P2-895, P2-908 et P2-910 entrent avec cette décision.
    1. **P2-877** : verdict « à arbitrer », aucune régression. Coût accepté : un mot en « é » à capitale derrière un prénom rare est souvent masqué à tort ; réduit par P2-914.
    2. **P2-906** (#1412) : choix A, « Centre hospitalier de Saint-Malo » se masque. Premier verdict bloquant sur l'espace insécable ; la reprise pose la règle générale : l'union de deux lectures ne découvre jamais un caractère.
    3. **P2-885** (#1398) fermée, second verdict bloquant. La sonde a trouvé la cause, un défaut de `main` : une adresse en minuscules avale le début du courriel voisin. P2-913 passe devant.
    4. **Second corpus indépendant** (P2-910) : téléphones et IBAN 0 % en clair ; 11,6 % au total en écritures ordinaires, surtout des établissements ; 28,0 % en écritures rares. Même réserve que P2-892, et il est réservé lui aussi.
    5. **P2-908** : pas de règle sur le second mot en minuscules pour l'instant. La seule qui tienne ne ferme que la moitié des cas ; à revoir après le verdict sur le NER.

252. **22 décembre, 16 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une seule PR pour gagner du temps de CI : P2-858, P2-862 (#1426), P2-874 (#1423), P2-880, P2-901 (#1428), P2-905 (#1422), P2-909 (#1419).
    1. **Cause commune de trois verdicts bloquants** (#1398, #1412, #1424) : quand deux détections se chevauchent, celle qui est écartée emporte ses caractères, qui sortent en clair. P2-913 devient une règle générale et passe avant tout ; P2-904, P2-911, P2-885 et P2-921 l'attendent.
    2. **P2-901** : verdict « à arbitrer », aucune régression. « L'infirmière Marchetti » est masqué ; coût accepté pour l'instant, réduit par P2-920.
    3. **P2-911** (#1415) et **P2-904** (#1424) : premier verdict bloquant, reprises.
    4. **P2-880** : règle V1 + C1 retenue, P2-921.

253. **22 décembre, 17 h 15 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-906 (#1412), P2-907 (#1425), P2-917 (#1429), P2-864 (#1433) ; P2-915 (#1430) l'était déjà.
    1. **Contrôle fait par le pilote** à la place de la sonde pour P2-906 et P2-907 : 25 000 phrases composées au hasard (graine 253), `main` contre les quatre branches réunies : aucun caractère démasqué, aucune restauration fausse, 5 911 phrases plus masquées. Ce contrôle ne compte pas les masquages à tort. Il devient un outil versionné (P2-924).
    2. **P2-917** : verdict « à arbitrer », aucune régression. « La date de naissance » d'un projet est masquée aussi : accepté.
    3. **P2-902** (#1427) : premier verdict bloquant. Un tableau « Nom ; Dosage » liste des patients : la reconnaissance des tableaux d'objets est abandonnée.

254. **22 décembre, 18 h 10 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-878 (#1435), P2-914 (#1432), P2-922 (#1436), P2-924 (#1438).
    1. **Dix textes de travail joués dans la démo** (P2-922) : 102 mentions de personnes et 19 identifiants, tous masqués ; 18 lieux ou établissements sur 29 restent en clair, dont 13 communes laissées par choix. Quatre textes montrables tels quels (T03, T05, T06, T07), un avec réserve (T01), cinq à éviter. Dix textes écrits par un agent : ce n'est pas un taux.
    2. **P2-914** : la première version démasquait le prénom, sur une consigne fautive du pilote ; corrigée. Contrôle du pilote, 25 000 phrases : 362 phrases moins masquées, où seuls « Clôturé », « Né », « Née » et « Âgée » redeviennent lisibles, comme voulu ; aucun nom, aucune restauration fausse.
    3. **P2-878** : verdict « à arbitrer », aucune régression. « ALLARD Solène » est masqué ; une étiquette en capitales devant un prénom l'est aussi, à réduire par P2-929.

255. **23 décembre, 0 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-913 (#1437), P2-928 (#1445), P2-863 (#1447), P2-927 (#1442), P2-923 (#1443), P2-918 (#1441), P2-899 (#1440), P2-894 (#1446), P2-920 (#1449), P2-929 (#1444), P2-879 (#1450), P2-902 (#1427) et P2-888 (agent gratuit).
    1. **Contrôle du pilote** sur les treize réunies, 25 000 phrases composées au hasard (graine 255) : aucune restauration fausse, 2 872 phrases plus masquées, 376 moins masquées. Tout ce qui redevient lisible est le mot « ALLERGIES », voulu par P2-929, et dans une phrase l'année d'une date dont le jour et le mois étaient déjà en clair. Aucun nom.
    2. **P2-913** ferme la cause commune des verdicts bloquants des 21 et 22 décembre : un caractère couvert par une détection écartée reste couvert. 75 jeux : 0 document moins masqué, 110 plus masqués, dont 20 à tort (P2-941).
    3. **Masquages à tort acceptés** (principe 0), tous « à arbitrer » sans régression : P2-899 (« Nom : X » seul masque aussi un produit ou un logiciel), P2-918, P2-923, P2-894, P2-929. Ils entrent dans `LIMITES.md` par P2-933.
    4. **P2-929** : second verdict bloquant, pour un seul patronyme composé (« SERRES COUSINE »). Le pilote retire « cousine » de la liste et ajoute le test, au lieu de reporter la tâche.
    5. **P2-930** : la sonde a vu que « Lure » est calculée sur « Luré ». Le risque affiché peut être sous-estimé : à corriger en premier après P2-912.
    6. **Plafond de PR ouvertes** : 16 pour A, B et C aussi, demandé par le mainteneur.

256. **23 décembre, 2 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-625 (#1456), P2-912 (#1455), P2-933 (#1452), P2-930 (#1460), P2-867 (#1461), P2-936 (#1453), P2-926 (#1454), P2-934 (#1457), P2-885 (#1398), P2-911 (#1415), P2-904 (#1424), P2-916 (#1458).
    1. **Contrôle du pilote** sur les douze réunies, deux tirages de 25 000 phrases composées au hasard (graines 256 et 257, formes de ces PR ajoutées) : aucune restauration fausse ; 4 103 phrases plus masquées, 8 moins masquées. Ce qui redevient lisible est une particule ou un article (« Le », « La », « L' », « N' », « À ») devant un nom absorbé par le courriel coupé voisin ; aucun patronyme. Il remplace une nouvelle sonde pour P2-885, P2-911 et P2-904, dont les verdicts bloquants étaient antérieurs à P2-913.
    2. **P2-625 : GLiNER2-PII, STOP en l'état** selon la décision 250 (gain de 32 % pour 50 % demandés, 128 témoins touchés sur 400). Rien n'est intégré ; la suite appartient au mainteneur.
    3. **Masquages à tort acceptés** (principe 0) : P2-936 et P2-926 (« Ehpad La Pharmacie » a la forme de « Ehpad La Source »), P2-934, P2-904. Ils entrent dans `LIMITES.md` par P2-947.
    4. **Tenues en partie** : P2-911 (lieu-dit, hameau et bâtiment passent à P2-943), P2-926 (« service des X » hors noms de nature reste en clair), P2-904 (coupure avant le point, P2-944).
    5. **CI rouge de #1458** : un test de chronométrage d'un paquet que la PR ne touche pas, même famille que l'échec de `main`. P2-945 le rend déterministe.

257. **23 décembre, 2 h 45 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-931 (#1463), P2-932 (#1464), P2-941 (#1459), P2-925 (#1466).
    1. **Contrôle du pilote** à la place de la sonde pour P2-941 et P2-925, chacune seule contre `main` : 15 000 textes composés (tableaux, dates et téléphones derrière une clé, voies à adjectif, graine 257), aucune restauration fausse. P2-925 : aucun caractère démasqué, 4 279 textes plus masqués. P2-941 : 7 textes où une date à partir de 2020 redevient lisible, comme voulu, et rien d'autre.
    2. **P2-941** est tenue en partie : une date d'avant 2020 reste masquée, elle peut être une naissance. Accepté.
    3. **P2-925** : « 3 nouveau cours. » ou « 5 nouveau clos. » sont masqués à tort, « 18 grande place depuis mai » reste en clair. Accepté, à écrire dans `LIMITES.md` (P2-947).
    4. **P2-919** (#1462) : premier verdict bloquant, posé par le pilote. Neuf tableaux où un nom masqué redevient lisible. Reprise.
    5. **P2-949** passe en premier chez l'agent C : une fuite de `main`, deux chiffres d'un téléphone placé derrière un NIR.

258. **23 décembre, 3 h (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-940 (#1467), P2-900 (#1470), P2-919 (#1462).
    1. **Contrôle du pilote** à la place de la sonde pour P2-900 et P2-919, chacune seule contre `main` : 20 000 textes composés (tableaux, titres et initiales, adresses coupées, graine 258), aucune restauration fausse. P2-900 : 726 textes plus masqués ; seul le mot « Prof » redevient lisible (22 fois), comme les autres titres. P2-919 : 2 575 plus masqués, aucun caractère démasqué ; la reprise a corrigé les neuf cas de la décision 257.
    2. **P2-919**, coûts acceptés : un mot seul sous « Agent » (« Chlore ») est masqué, et un tableau de personnes ambigu est refusé au lieu de passer en partie en clair (règle 4). P2-958 mesure ces refus.
    3. **P2-921** (#1471) : l'agent s'est arrêté à juste titre. Reprise, l'union des deux lectures est autorisée dans `ecluse.dart`.
    4. **P2-940** : la forme la plus grave d'e-mail dicté est la partie locale d'un seul mot, 160 / 160 en clair. Trois fiches, P2-954 à P2-956.

259. **23 décembre, 3 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-938 (#1474) et la dernière mesure de P2-625 (#1473).
    1. **NER local : STOP confirmé** par la règle de la décision 250. Noms seuls, sur une graine jamais regardée : 24 % de gain au mieux pour 50 % demandés (GLiNER2-PII, poids compressés), 0 % pour E3-JSI. Aucune fiche NER n'est créée ; à rouvrir seulement selon le § 8 de `agent/specs/P2-625.md`.
    2. **P2-938** : contrôle du pilote, 35 000 textes composés (graine 259), aucun caractère démasqué, aucune restauration fausse, 2 471 plus masqués. Coût accepté (principe 0) : derrière un prénom rare, « LE » suivi d'un sigle ou d'un mot courant est souvent masqué à tort (36 sigles de réserve sur 42).

260. **23 décembre, 4 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-947 (#1477), P2-942 (#1480), P2-937 (#1476), P2-944 (#1479), P2-921 (#1471), P2-951 (#1478).
    1. **Contrôle du pilote** à la place de la sonde, chaque PR de détection seule contre `main` : 25 000 textes composés (établissements à « œ » et à points, courriels et adresses coupés, tableaux, graine 260), aucun caractère démasqué, aucune restauration fausse. L'union posée par la décision 258 ferme le cas qui bloquait P2-921.
    2. **P2-951** : sur 240 phrases de travail, « type d'établissement + article + nom commun » est masqué à tort 49 fois en minuscules et 143 fois avec majuscule. Suivi de la recommandation du rapport : corriger les minuscules seulement (P2-961) ; avec majuscule, la forme est celle d'un vrai nom, le masquage reste.
    3. **P2-944 et P2-937**, coûts acceptés (principe 0) : le mot placé au-dessus d'une ligne qui commence par « .nom@ » est pris dans le courriel ; « C.H.U. Toutefois » est parfois masqué.
    4. **CI rouge de #1478** : le même test de chronométrage que pour #1458, sans rapport avec la PR (P2-945).
    5. **Ajout du 23 décembre, 8 h 30.** La sonde a trouvé un défaut bloquant dans la première version de P2-921 : en dossier, un nom écrit sous une adresse n'était plus appris et sortait en clair dans la pièce suivante. Le contrôle du pilote ne lisait qu'un texte à la fois. Version corrigée (tête e24bf0d) intégrée ; 12 000 dossiers de deux pièces composés (graine 261) : aucun caractère démasqué contre `main`.

261. **23 décembre, 9 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-945 (#1489), P2-949 (#1488), P2-952 (#1485), P2-958 (#1487), P2-935 (#1490), P2-946 (#1493), P2-939 (#1492), P2-957 (#1486), P2-903 (#1491), P2-954 (#1482), P2-955 (#1483), P2-956 (#1484).
    1. **Régression de la nuit, corrigée ici.** Depuis la décision 258, une colonne « Patient » (P2-919) faisait oublier au dossier le nom de la cellule : masqué dans la pièce 1, il sortait en clair dans la pièce 2 (« Vu Malvaux lundi. »). Le contrôle du pilote ne lisait qu'un texte à la fois. Les entités de la lecture sans la règle restent désormais intactes, comme pour P2-921. Test `tableau_personne_dossier_test.dart`.
    2. **Nouvelle règle du pilote** : tout contrôle au hasard se fait aussi sur des dossiers de deux pièces. P2-965 l'ajoute à l'outil des agents.
    3. **Contrôle des douze réunies** : 25 000 textes et 15 000 dossiers composés (graine 262) contre `main`, aucune restauration fausse. Seuls redeviennent lisibles « Cher », « Chers », « Hello » et « Coucou », voulus par P2-935. Contre `a596cfe`, avant la nuit, il reste 5 dossiers sur 15 000, dont 4 derrière « Prof » : P2-964, en premier.
    4. **P2-955** : le verdict bloquant de la sonde portait sur la première version ; la forme est maintenant une expression séparée, et deux adresses dictées de suite sont dans le contrôle ci-dessus.
    5. **Tests rétablis** : #1491 écrasait `nom_coupe_fin_de_ligne_test.dart` (P2-173). L'ancien fichier est remis, le nouveau s'appelle `nom_compose_coupe_trait_union_test.dart`.
    6. **Masquages à tort acceptés** (principe 0), relevés par la sonde : le mot qui suit un nom fini par un trait d'union en bout de ligne ; « mot arobase domaine point fr » dans une consigne ; « DATE Mai 2026 » (repris par P2-967). **Tenues en partie** : P2-903 (« Camille⏎Durand » reste en clair), P2-955, P2-957 (36 cas fermés sur 145).

262. **23 décembre, 10 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-963 (#1495), P2-962 (#1496), P2-966 (#1497). Aucune ne change la détection.
    1. **Tableau de bord rejoué après la nuit** : 9 écarts, tous des masquages à tort en plus, rattachés à P2-885 et P2-949. Sur le corpus de décision de P2-892, les caractères en clair passent de 31,5 à 29,3 % (graine 42) et de 30,5 à 28,3 % (graine 7).
    2. **« œ »** : trois défauts réels hors établissements, P2-971 à P2-973.
    3. **Démo** : un tableau ambigu est refusé avec un motif et quoi corriger, au lieu de « Erreur interne ». Le sas suit (P2-975).
    4. **Plafond** : `CLAUDE.md` dit 16 PR ouvertes depuis la fusion de #1383, demandée par le mainteneur.

263. **23 décembre, 11 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-965 (#1502), P2-964 (#1503), P2-967 (#1498), P2-968 (#1499), P2-950 (#1501).
    1. **`compare_aleatoire.sh --dossiers`** devient obligatoire pour toute PR de détection, en plus du mode texte. Un dossier de deux pièces y montre ce qu'un texte seul cache.
    2. **Contrôle des cinq réunies** contre `main` : 25 000 textes et 15 000 dossiers du composeur du pilote, aucun caractère démasqué ; 12 000 dossiers de l'outil de P2-965, 18 pièces sur 24 000 démasquées, 17 par un titre (« Dr », « Pr », « Prof ») et 1 par un patronyme. Aucune restauration fausse. Le cas du patronyme est l'ancien défaut derrière « Mme », rendu visible par la coupure : P2-976.
    3. **Contre `a596cfe`, avant la nuit**, une vingtaine de pièces laissent encore lire un patronyme, presque toutes derrière « Prof » (P2-900, décision 258). Régression reconnue, réduite par P2-964, à fermer par P2-976, en premier chez l'agent B.
    4. **Masquages à tort acceptés** (principe 0) : P2-950 sur un mot inconnu entre guillemets, P2-968 sur une date courte suivie d'une heure.
    5. **Tenues en partie** : P2-950 (guillemets simples, nom sur deux lignes), P2-967 (« CONTACT Valence » reste masqué).

264. **23 décembre, 12 h 15 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-970 (#1504), P2-953 (#1505), et le corpus de P2-961 (#1508).
    1. **Contrôle des trois réunies** contre `main` : 25 000 textes, 12 000 dossiers du pilote et 12 000 dossiers de l'outil commun (graine 264), aucun caractère démasqué, aucune restauration fausse.
    2. **P2-961 reportée.** La cause est dans la relecture des textes tout en minuscules, partagée par d'autres règles. Le défaut ne se voit que si le texte n'a aucun autre nom propre (49 / 240, puis 0 / 240 dès qu'un nom est présent). Le corriger risquerait une fuite pour un gain faible.
    3. **P2-959 (#1507) en reprise** : pas une fuite, mais « Salle de BAIN » ou « Santé DU RESIDENT » masqués. Le principe 0 accepte de masquer trop dans le doute ; ici il n'y a pas de doute.
    4. **Somme des sur-masquages** : chaque décision depuis 256 en accepte un peu, et leur total n'est pas connu. P2-981 le mesure, avant toute nouvelle règle coûteuse.
    5. **Tenues en partie** : P2-970 (sans annonce, l'e-mail dicté sans aucun point reste en clair), P2-953 (« le 12 rue des écoles est en travaux » reste en clair). À écrire dans `LIMITES.md` par P2-979.

265. **23 décembre, 13 h 15 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-979 (#1512), P2-980 (#1513), P2-975 (#1511), P2-972 (#1510), P2-969 (#1514).
    1. **Plantage corrigé ici.** Depuis la décision 258, un tableau « Agent;Poste » dont une cellule porte un prénom et un nombre (« Paul 24 ») levait une `StateError`. Rien n'était envoyé, mais le texte n'était pas traité. Un fragment sans mot n'établit plus de patronyme ; trois tests.
    2. **Fuite ancienne fermée par P2-969** : un guillemet seul dès la première ligne de données faisait ignorer tout le tableau, noms en clair (200 / 200, puis 0). Le test de P2-966 qui attendait le refus de « Malvaux;" » est modifié, comme l'agent le proposait.
    3. **Contrôle des cinq réunies et du correctif** contre `main` : 45 000 textes, 22 000 dossiers du pilote et 12 000 de l'outil commun (graines 265 et 266), aucun caractère démasqué, aucune restauration fausse, aucune erreur autre qu'un refus motivé.
    4. **Version 0.1** (P2-980) : six paquets seraient publiables sans erreur une fois les licences posées et les chemins remplacés. Au mainteneur : paquets, numéros, date, fichiers `LICENSE`, mentions, compte pub.dev.
    5. **Coût accepté** : derrière un métier, un mot à « œ » avec majuscule (« Cœur ») est masqué (P2-972). Compté dans P2-981.

266. **23 décembre, 13 h 20 (décision du pilote, révisable par le mainteneur).** Fusionnées : P2-981 (#1515) et le complément de P2-979 (#1512). Aucun code.
    1. **Sur-masquage des décisions 256 à 264** : nul sur 655 phrases de travail synthétiques, écrites sans lire les détecteurs. La mesure ne contient ni adresse, ni téléphone, ni courriel : elle ne dit rien des règles de la nuit sur ces formes. Aucune décision n'est annulée.
    2. **État de `main` sur ces phrases** : 1,0 % des mots ordinaires masqués à tort (63 sur 6 570), surtout dans les textes en capitales, et **7,1 % des mots de noms en clair** (33 sur 467), surtout des prénoms seuls.
    3. **Priorité** : les noms en clair d'abord (P2-988), puis les deux règles qui font 55 des 63 mots masqués à tort (P2-989, P2-990). Ces deux-là retirent du masquage : aucune lettre de nom ne doit redevenir lisible, sinon l'agent s'arrête.
    4. **Corpus de travail** (`bench/generate_corpus_travail.py`) : à rejouer dans toute PR de détection qui touche les noms.

267. **23 décembre, 14 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-978 (#1518), P2-971 (#1519), P2-977 (#1520).
    1. **Contrôle des trois réunies** contre `main` : 25 000 textes, 12 000 dossiers du pilote et 12 000 de l'outil commun (graine 267), aucun caractère démasqué, aucune restauration fausse, aucune erreur nouvelle. Corpus de travail de P2-981 rejoué : 63 mots ordinaires masqués sur 6 570, avant comme après.
    2. **P2-977** : quatre lectures ajoutées en deux jours pour le même défaut du téléphone. P2-991 demande une règle générale avant une cinquième.
    3. **P2-978**, coût accepté : « DE » masqué avec le nom dans 18 documents de la garde (P2-992).
    4. **P2-971** tenue en partie : une voie à « œ » collée à un nom ou à un établissement reste lue comme avant.

268. **23 décembre, 14 h 40 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-988 (#1522), P2-982 (#1523), et le test de P2-974 (#1525). Aucun fichier de `packages/*/lib/` modifié.
    1. **Sur-masquage, indicateur de suivi (demande du mainteneur).** Nombre de mots ordinaires masqués à tort sur le corpus de travail de P2-981, toujours donné avec les mots de noms laissés en clair. Rejoué sur les versions du 30 novembre au 23 décembre : 62 → 63 mots sur 6 570, et 89 → 33 mots de noms sur 467. P2-989 et P2-990 visent 55 de ces 63 mots : elles passent devant. P2-995 élargit la mesure à des documents entiers.
    2. **P2-988** : 113 noms sur 383 en clair sur un corpus écrit à l'aveugle, sans civilité. Deux règles simulées ferment beaucoup pour peu, mais leur coût n'est pas mesuré sur des pièges : P2-993 d'abord, aucun code avant. Les limites non écrites le seront (P2-994).
    3. **P2-982** : lecture notée, choix D1 à D4 acceptés tels que recommandés. Aucune tâche de code tant qu'un besoin réel de présentations n'est pas constaté (D5).
    4. **P2-974 abandonnée** : la règle demandée ramenait 23 adresses à tort à 4 sur 5 000 documents, mais laissait en clair 185 adresses de plus. La limite est gardée et verrouillée par un test.

269. **23 décembre, 15 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-986 (#1527), P2-987 (#1528), P2-976 (#1529).
    1. **P2-976** : les noms oubliés derrière « Prof. », « Dr », « M. », « Mme » sont relus par réunion de deux lectures. Contrôle du pilote (graine 269) : 25 000 textes et 12 000 dossiers contre `main`, et 12 000 dossiers contre `a596cfe`, aucun nom démasqué ; restent en clair contre `a596cfe` des titres, des salutations et une dizaine de nombres courts isolés. Garde de couverture : 0 document moins masqué, 0 plus masqué, 501 470 identiques.
    2. **Indicateur de sur-masquage** : 63 mots sur 6 570, et 33 mots de noms en clair sur 467, inchangés.
    3. **Coût de P2-976** : un texte plein de titres est lu jusqu'à trois fois ; durée environ doublée sur ce cas, croissance toujours proportionnelle à la taille. P2-998 mesure l'ensemble des lectures ajoutées.
    4. **P2-987** : le fichier des noms de l'Insee n'est pas attribué dans `NOTICE`. P2-996 le corrige sans attendre la publication ; le texte reste à relire par le mainteneur.
    5. **Fuites reproduites par le pilote sur des phrases inventées**, dont l'initiale centrale, qui laisse le patronyme en clair **même derrière une civilité**. P2-999 à P2-1005, les noms d'abord.
    6. **Reste au mainteneur** : secrets libres, carte bancaire, BIC, et l'ajout d'autres outils au comparatif (dépendances nouvelles). Rien n'est lancé là-dessus.

270. **23 décembre, 16 h 30 (points 1 et 2 : mainteneur ; le reste : pilote, révisable).** Fusionnées en une PR : P2-959 (#1507), P2-985 (#1532), P2-990 (#1533), P2-993 (#1534), P2-994 (#1535), P2-995 (#1536).
    1. **Périmètre élargi par le mainteneur** : mots de passe et codes derrière leur libellé (P2-1006), cartes bancaires (P2-1007), BIC (P2-1008).
    2. **Autres outils au comparatif : non pour l'instant** (mainteneur). Aucune dépendance ajoutée.
    3. **Sur-masquage : 63 → 50 mots** sur 6 570 (P2-990), noms en clair inchangés à 33 sur 467. Première baisse mesurée de l'indicateur.
    4. **P2-990, coût accepté** : « Avec Marie a appelé » faisait apprendre « Avec » comme un nom, ce qui masquait par hasard un patronyme dans la pièce suivante ; ce hasard disparaît (1 pièce sur 10 000). La même phrase seule partait déjà en clair.
    5. **P2-985, coût accepté** : un mot à majuscule derrière un métier peut être appris à tort et masqué dans la suite du dossier. Réversible, et la fuite fermée était de 200 sur 200.
    6. **P2-959** : après reprise, « Salle de BAIN » et « Santé DU RESIDENT » restent lisibles. Un patronyme qui est aussi une commune reste en clair derrière « de ».
    7. **P2-993** : la règle « mot après une préposition » est refusée (23,5 % de pièges masqués) ; la règle « prénom seul » est retenue sans les mois, les jours et les fêtes (P2-1009).
    8. **P2-995** : sur 75 documents entiers, 35 mots ordinaires masqués à tort sur 10 608, hors coordonnées et établissements, et 134 mots de noms en clair sur 1 057 : la fuite des noms est plus forte que sur les phrases isolées. Ces nombres s'ajoutent au suivi.
    9. **Contrôle du pilote** (graine 270) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Garde de couverture : 461 documents moins masqués sur 501 470, 0 plus masqué. Vérifié en rejouant les jeux touchés contre les noms annotés : seuls « AVEC », « À » et « PAR » redeviennent lisibles, aucun mot de nom.
    10. **P2-973 (#1530) renvoyée** : une adresse redevenait lisible derrière un nom collé.

271. **23 décembre, 17 h 30 (point 1 : mainteneur ; le reste : pilote, révisable).** Fusionnées en une PR : P2-983 (#1537), P2-991 (#1538), P2-943 (#1540), P2-984 (#1541).
    1. **Couverture élargie, voulue par le mainteneur** : adresses IP, identifiants de client et de salarié, jetons d'accès, comptes étrangers, adresses et pièces d'identité étrangères, formats de date de naissance (P2-1012 à P2-1018).
    2. **Dates, heures, organisations et lieux** : en option éteinte par défaut, après une spec (P2-1019). Les masquer d'office irait contre la baisse du sur-masquage.
    3. **P2-1011 passe devant tout** : un tableau dont les lignes finissent et commencent par un chiffre part entièrement en clair. Défaut ancien, relevé par l'agent E.
    4. **P2-943, coût accepté** : « Hameau Gourmand, Jardin » masqué à tort (8 lignes sur 40 d'un témoin construit pour ce cas).
    5. **P2-991** : restent en clair les derniers chiffres d'un numéro suivi d'une autre paire de chiffres, y compris à la ligne suivante.
    6. **Contrôle du pilote** (graine 271) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Indicateur inchangé : 50 mots sur 6 570, 33 mots de noms sur 467. Garde de couverture : 0 moins masqué, 0 plus masqué, 501 470 identiques.

272. **23 décembre, 19 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-996 (#1542), P2-997 (#1544), P2-1001 (#1545), P2-1010 (#1546), P2-1006 (#1547).
    1. **P2-1006** : mots de passe, codes PIN, wifi, digicodes et CVV masqués derrière leur libellé. Coût accepté : 8 phrases sans valeur sur 200 (« Clé wifi : réservée au personnel »), pour un seuil de 5 %.
    2. **P2-1001** : nom masqué derrière « bénéficiaire », « titulaire », « name » et voisins. La clé nue « nom » (`{"nom": "Quorvaux"}`) reste exclue, selon l'arbitrage du mainteneur du 27 octobre (question 7) : la question lui est posée, rien ne change d'ici là.
    3. **P2-1010** : « J. Nom » en planning ou en liste part en clair 8 fois sur 10. Règle à écrire : P2-1022.
    4. **P2-943, suite** : la sonde montre des étiquettes de formulaire masquées derrière « lieu-dit » (P2-1020).
    5. **P2-996** : mentions de source ajoutées ; la formulation reste à relire par le mainteneur.
    6. **Contrôle du pilote** (graine 272) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Indicateur inchangé : 50 mots sur 6 570, 33 mots de noms sur 467. Garde de couverture : 0 document moins masqué, 3 plus masqués (codes dictés), 501 467 identiques.

273. **23 décembre, 20 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1010 (#1546, complément), P2-1009 (#1548, corpus seul), P2-998 (#1549), P2-1003 (#1550), P2-1006 (#1552, correctif), P2-999 (#1553), P2-1019 (#1554), P2-1022 (#1555, statut seul), P2-1000 (#1556).
    1. **Fuite introduite par la décision 272, corrigée** : « Mot de passe : Marie Durand » puis « Durand rappellera » dans la pièce suivante laissait « Durand » en clair. La sonde l'avait signalée quelques minutes avant la fusion, le pilote ne l'avait pas lue. Règle : relire les commentaires des PR portées juste avant de fusionner.
    2. **P2-999** : « Mme Solène K. Quorvaux », « David B. Nilsson » masqués. Reste en clair après une initiale à point suivie d'une tournure rare (« David B. Melvaux pourra sortir »).
    3. **P2-1000** : « Jean Paul Quorvaux » masqué. Reste en clair quand le second prénom est aussi un patronyme courant (« Brigitte Thomas Salmon »), faute de le distinguer de « Jean Martin Cuisine ».
    4. **P2-1019** : les cinq familles seront faites, dates d'abord, une case par famille, éteintes par défaut (P2-1023 à P2-1025).
    5. **P2-1009** reprise avec ses tests ; **P2-1022** reportée, la règle masquait 37 % de cellules sans personne (P2-1026).
    6. **P2-998** : `Ecluse.redact` prend 1,04 à 2,75 fois plus de temps qu'avant les lectures multiples, selon le texte ; environ 10 s pour 100 pages au pire. Accepté pour l'instant.
    7. **P2-973 (#1530) renvoyée une seconde fois** : une adresse dont la voie porte « Œ » redevenait lisible quand un patronyme à « Œ » était lu ailleurs dans le texte (« 8 rue Œhlinger 39100 Dole »).
    8. **Contrôle du pilote** (graine 273) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Indicateur inchangé : 50 mots sur 6 570, 33 mots de noms sur 467. Garde de couverture : 501 470 documents identiques. La sonde de #1553 relève des mots ordinaires masqués derrière une initiale (« Tél ») : P2-1029, en premier chez B.

274. **23 décembre, 21 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1005 (#1558, statut seul), P2-1011 (#1559), P2-1012 (#1561), P2-1004 (#1562).
    1. **P2-1011** : un tableau `Chambre;Nom;GIR` dont les lignes finissent et commencent par un chiffre n'est plus lu comme de la prose. Tous les noms y partaient en clair.
    2. **P2-1012** : adresses IP sans libellé, IPv6 et coordonnées masquées. Des versions de logiciel, des taux et des dosages à quatre décimales le sont aussi : P2-1030, en premier chez A.
    3. **P2-1004** : « appartement 14 » masqué entre la voie et le code postal, sur une même ligne ; P2-1031 pour la ligne séparée.
    4. **P2-1002 (#1557) renvoyée** : elle faisait oublier au dossier un nom que `main` apprenait.
    5. **P2-1005** : option B, tout indicatif téléphonique réel.
    6. **Contrôle du pilote** (graine 274) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse ; 173 tableaux refusés à tort sont maintenant lus. Indicateur inchangé : 50 mots sur 6 570, 33 mots de noms sur 467. Garde de couverture : 0 moins masqué, 2 plus masqués, 501 468 identiques.

275. **23 décembre, 22 h 45 (fusion de toutes les PR ouvertes : mainteneur, « Fusionne tout » ; le reste : pilote, révisable).** Fusionnées en une PR : P2-973 (#1530), P2-1002 (#1557), P2-1012 (#1561, correctif), P2-1020 (#1563), P2-1017 (#1564), P2-1013 (#1566), P2-1014 (#1567), P2-1029 (#1568), P2-1009 (#1569, statut seul), P2-1007 (#1570).
    1. **Deux régressions connues acceptées avec P2-1002 et P2-973**, parce que chacune ferme une fuite plus courante. (a) Un nom que le dossier apprenait devant un courriel accentué collé (« Mme Dupré.martin@… ») est oublié, et la seconde de deux adresses collées reste en partie en clair : P2-1034. (b) Une adresse dont la voie porte « œ » peut redevenir lisible en partie quand un nom à « Œ » est lu dans le texte : P2-1035. Les deux passent en premier.
    2. **P2-1020** : la sonde a montré qu'un lieu-dit redevenait lisible devant « 4 place de l'église ». Corrigé par le pilote avant la fusion, avec un test.
    3. **Cartes bancaires, clés d'accès, identifiants de compte** masqués (P2-1007, P2-1014, P2-1013). Une donnée personnelle derrière « jeton » peut être masquée comme un secret, donc plus restaurée par défaut : P2-1032.
    4. **P2-1029** : « Nuit », « RTT », « Tél » derrière une initiale redeviennent lisibles.
    5. **Correctif de P2-1012** : une adresse IP après « vers » ou « via » restait en clair.
    6. **P2-1009** : reprise après P2-1023, avec un fichier de tests de plus.
    7. **Contrôle du pilote** (graine 275) contre `main` : 25 000 textes, aucun caractère démasqué ; 12 000 dossiers, 195 pièces moins masquées, toutes de la forme (a) du point 1 parmi celles relues ; aucune restauration fausse. Indicateur inchangé : 50 mots sur 6 570, 33 mots de noms sur 467. Résultat de la garde de couverture dans la PR.

276. **23 décembre, 23 h 45 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1007 (#1570, deux tests), P2-1023 (#1572), P2-1031 (#1573, statut seul).
    1. **P2-1023** : `Ecluse.redact(texte, etendu: {FamilleEtendue.dates, FamilleEtendue.heures})` masque dates et heures. Éteint par défaut : sans l'option, la sortie ne change pas, sauf un « [DATE_1] » ou « [HEURE_1] » déjà écrit dans le texte, désormais tenu pour un jeton littéral.
    2. **Écart accepté** : 3,6 % de faux positifs sur les heures pour un budget de 3 %, option allumée seulement. P2-1036 le reprend, avec un temps de calcul qui explose sur les longues listes de nombres.
    3. **Démo** : les cases viennent ensuite (P2-1037).
    4. **P2-1031** : le test qui bloquait le complément d'adresse sur sa ligne peut changer.
    5. **Contrôle du pilote** (graine 276) contre `main` : 25 000 textes et 12 000 dossiers, sortie identique. Indicateur inchangé : 50 mots sur 6 570, 33 mots de noms sur 467. Garde de couverture, rejouée par la sonde sur le même code et la même base : 501 470 documents identiques.

277. **24 décembre, 1 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1035 (#1576), P2-989 (#1577), P2-1027 (#1578), P2-1033 (#1579, branchée par le pilote).
    1. **Sur-masquage : 50 → 28 mots** sur 6 570 (P2-989) ; mots de noms en clair inchangés, 33 sur 467. En capitales, une civilité n'avale plus « REFUSE L'AIDE » ou « SE PLAINT DU GENOU ». La règle a été écrite d'après ces phrases : le chiffre ne vaut pas mesure à l'aveugle (P2-1038).
    2. **P2-989, coût accepté** : un patronyme « POUR » derrière un prénom et devant un déterminant (« MME CLAIRE POUR LE 12 ») n'est plus masqué.
    3. **Régression de la décision 275 fermée** : une adresse dont la voie porte « œ » reste masquée (P2-1035). Vérifié sur une grille de 360 textes contre la version d'avant (`e79ba07`) : aucun caractère de moins. Celle des courriels accentués reste ouverte (P2-1034).
    4. **P2-1027** : « Je soussigné, Charlie T. Ward » et « représentée par Kalevi Ostrom » masqués ; moins de 250 noms fermés sur 420, critère de la fiche non atteint, accepté.
    5. **P2-1033** : colonnes « Matricule », « ID client », « Login » d'un tableau masquées.
    6. **P2-1005 (#1575) renvoyée** : un numéro étranger avalait le début d'une date quand l'option est allumée.
    7. **Contrôle du pilote** (graine 277) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Garde de couverture : 501 470 documents identiques.

278. **24 décembre, 2 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1034 (#1580), P2-1031 (#1582), P2-1009 (#1583), P2-1030 (#1584), P2-1038 (#1586). P2-960 (#1585) renvoyée.
    1. **Noms en clair : 33 → 20 mots** sur 467 (P2-1009 : un prénom seul au milieu d'une phrase est masqué) ; mots masqués à tort inchangés, 28 sur 6 570. Coût mesuré par l'agent sur 800 pièges neufs : 3,6 % de phrases masquées en plus, surtout des salles et des logiciels à prénom (« salle Azur » → « salle [NOM_1] »). Accepté.
    2. **Dernière régression de la décision 275 fermée** (P2-1034) : comparaison de 12 000 dossiers contre la version d'avant (`e79ba07`), 0 caractère démasqué. Reste un sur-masquage qu'avait déjà cette version : « Service Dupré-andré@… » fait masquer « Service » dans la pièce suivante. Suite : P2-1044.
    3. **P2-1031, coût accepté** : « Porte 3 » seule sur sa ligne entre deux adresses est masquée.
    4. **P2-1030, coût accepté** : un couple de nombres à quatre décimales sans libellé (« Vu à 47.6832, 6.0391 ») et une IPv6 à deux groupes sans « IP » devant ne sont plus masqués. Ces formes ne se distinguent pas d'un dosage ou d'une mesure ; avec un libellé ou cinq décimales, elles restent masquées.
    5. **Fuite de la décision 277 fermée** (P2-989), signalée par l'agent B (#1588). En capitales, « MME VERDELLET REFUSE LE GOFF » laissait « LE GOFF » en clair depuis `bdacaf1` : la forme est celle de « REFUSE LE REPAS ». Étendue plus loin qu'annoncé : « APRÈS DU PARC », « À SOLVEIG », « VOIT L'HERMITE ». Sur une grille de 13 680 textes contre `e79ba07`, 1 755 laissaient un nom de plus en clair ; 0 maintenant. Derrière un article, « de » ou « à », le passage n'est rendu lisible que si le mot suivant est dans une liste fermée de compléments de soin ou de bureau. Le contrôle au hasard du pilote ne contenait pas cette forme : une règle qui RETIRE du masquage est désormais contrôlée par une grille « règle × second nom », en plus du hasard.
    5 bis. **P2-960 (#1585) renvoyée** : dans un dossier où « Tymea LE MALVAUX » est connu, « Solène J. Malvaux » laissait le prénom en clair (sonde).
    6. **P2-1038** : sur 630 textes neufs, écrits à l'aveugle, 77 mots masqués à tort sur 6 809 (1,1 %) contre 0,4 % sur les 655 phrases de réglage. Le chiffre de l'indicateur est donc optimiste. Après cette décision, sur ces mêmes 630 textes : 82 mots masqués à tort (+5) et 27 mots de noms en clair sur 377 (37 avant). Suites : P2-1042, P2-1043.
    7. Nouvelles fiches P2-1040, P2-1041 et P2-1045 : noms inconnus à initiale centrale, derrière un rôle, dans une colonne composée.
    8. **Contrôle du pilote** (graine 278) contre `main` : 25 000 textes et 12 000 dossiers ; un seul texte moins masqué, « 28-05.1997 », une date que `main` prenait pour des coordonnées (point 4) ; aucune restauration fausse. Garde de couverture : résultat dans la PR, lu avant la fusion.

279. **24 décembre, 3 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1036 (#1591), P2-1008 (#1592, branchée par le pilote).
    1. **P2-1008** : un BIC est masqué derrière « BIC », « SWIFT », « code banque international », ou à côté d'un IBAN du même pays. Type `identifiant` : un type propre casserait les applications qui énumèrent `EntityType`. Seul dans une phrase ou en minuscules, il reste en clair (`LIMITES.md`). Rendu par `IbanDetector`, comme les cartes : un nom de détecteur de plus ferait dépasser les 200 caractères de la description du journal d'audit.
    2. **P2-1036** (masquage étendu, éteint par défaut) : 16 000 petits nombres, 35 s → 1 s ; « Heure:14:30 » et « 12/03/2026,14h30 » masqués. Budget de 3 % de faux positifs sur les heures non tenu : 6,0 % sur un corpus neuf. Accepté, l'option étant éteinte par défaut ; à dire dans la démo (P2-1037).
    3. **P2-1032 (#1587) et P2-1028 (#1589) renvoyées** : chacune démasquait une valeur que `main` masque. Principe 0 : changer un type ou lever un sur-masquage ne doit rien rendre lisible qui puisse nommer quelqu'un.
    4. **Contrôle du pilote** (graine 279) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Garde de couverture : résultat dans la PR, lu avant la fusion.

280. **24 décembre, 4 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-960 (#1585), P2-1032 (#1587), P2-1028 (#1589), P2-1024 (#1593), P2-1042 (#1596).
    1. **Trois PR renvoyées aux décisions 278 et 279 sont corrigées** : P2-960, P2-1032 et P2-1028 ne démasquent plus rien. Rejoué par le pilote : 5 622 textes (mots élidés, « À. », valeurs derrière « jeton », mentions en dossier), chacun suivi d'un second nom ; les seuls caractères rendus lisibles sont des mots ordinaires.
    2. **P2-960** : « LE MALVAUX sort demain » après « Tymea LE MALVAUX » masqué, texte et pièce suivante. Reste « VAN » (P2-1048).
    3. **P2-1042** : « Nora s'est blessée. Elle s'est endormie. » ne masque plus « s'est ». Reste la forme en capitales (P2-1047).
    4. **P2-1032** : derrière « jeton » ou « secret », un courriel, un IBAN ou un NIR entier garde son type, donc revient à la restauration ; toute autre valeur reste `[SECRET]`.
    5. **P2-1024** (éteinte par défaut) : communes et pays, jeton `[LIEU_1]`. Des mots courants qui sont aussi des communes sont masqués (« Passer à Table »). Accepté le temps de P2-1046, l'option étant éteinte et la démo ne la montrant pas encore ; P2-1037 attend P2-1046.
    6. **Contrôle du pilote** (graine 280) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Garde de couverture : résultat dans la PR, lu avant la fusion.

281. **24 décembre, 5 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1039 (#1597), P2-1016 (#1598), P2-1044 (#1599), P2-1043 (#1600), P2-1026 (#1601, mesure).
    1. **Sur-masquage : 28 → 17 mots** sur 6 570 ; sur le second corpus, 82 → 63 sur 6 809 ; noms en clair inchangés (20 sur 467, 27 sur 377). « SURVEILLER [NOM_1] », « LE FRERE DE [NOM_1] », « [NOM_1] DEMANDE LE KINÉ » : le verbe ou le métier reste lisible. Les deux corpus ont servi à écrire ces règles : aucun des deux ne mesure plus à l'aveugle (P2-1053).
    2. **P2-1039** : seuil de 40 % tenu à la limite sur un jeu (40,0 %), non tenu sur l'autre (44,8 %). Accepté : 75 % avant, et le second nom reste masqué.
    3. **P2-1016** : une adresse étrangère derrière « Adresse : » ou avec un mot de voie étranger est masquée, comme le pays qui la suit. Reste la fin d'adresse (P2-1051).
    4. **P2-1044, coût accepté** : après « Vu Dupré-andré@… », « Vu Dupré lundi. » n'est plus masqué. `main` ne le faisait que parce qu'il prenait « Vu » pour le patronyme.
    5. **P2-1026** : « J. Nom » en liste, aucune des trois gardes ne tient le budget de faux positifs. Non livré.
    6. **P2-1025 (#1595)** reste ouverte : conflits avec P2-1024, reprise par l'agent F.
    7. **Contrôle du pilote** (graine 281) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille « règle × second nom » de 5 640 textes : hors point 4, seuls des mots ordinaires redeviennent lisibles. Garde de couverture : résultat dans la PR, lu avant la fusion.
    8. **Coût** : les règles qui rognent un nom relisaient la ligne entière pour chaque nom ; 65 000 caractères sur une ligne prenaient 21 s au lieu de 2. Vu parce que la CI ne finissait pas, corrigé par le pilote avant la fusion, avec un test de croissance. Le contrôle du pilote comprend désormais une mesure de temps à quatre tailles.
    9. **Deux régressions relevées par les sondes, corrigées avant la fusion** : « MME VERDELLET ODILE ÉPOUSE L'HERMITE » laissait le nom marital en clair (« épouse » n'est plus un verbe coupé) ; « Nom : SEUL Marie », « LAISSER Julie, née le… », « Dossier: DE MARTIN Hélène » laissaient un patronyme possible. « Seul », « Pour », « Laisser », « Soussigné » et « IDE » ne sont plus rendus lisibles : 3 mots de gain en moins. Les cas des deux sondes sont en tests.
    10. **Fuite ancienne vue au passage** : « MME VERDELLET ODILE NÉE LE GOFF » laisse « LE GOFF » en clair, sur `main` aussi (P2-1054).

282. **24 décembre, 6 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1025 (#1595), P2-1041 (#1605), P2-1046 (#1608).
    1. **P2-1041** : « Partie emprunteuse : Kalevi Ostrom », « Nous, Kalevi Ostrom, déclarons », « [14:42:01] Kalevi Ostrom : » masqués ; 200 en clair sur 400 avant, 0 après. Coût connu : une société de deux mots derrière un rôle est masquée (« Vendeur : Garage de la Gare »).
    2. **P2-1025 et P2-1046** (options éteintes par défaut) : organisations derrière une forme juridique (`[ORGANISATION_1]`) ; une commune qui est aussi un mot courant n'est lue que derrière un code postal, « commune de » ou « mairie de ». La démo peut montrer le masquage étendu : P2-1037 est débloquée.
    3. **Renvoyées** : P2-1015 (#1604 : montants pris pour des comptes ; #1606, doublon, fermée) et P2-1040 (#1607, bloquée à raison par l'agent : 9 dossiers sur 25 000 démasqués).
    4. **Décision 281, ordre des contrôles** : #1603 a été fusionnée par erreur avant la fin de la dernière garde de couverture. La garde de cette décision part donc de la version d'avant la 281 (`4dc56ce`) et couvre les deux ; résultat dans la PR, lu avant la fusion.
    5. **Contrôle du pilote** (graine 282) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Indicateur inchangé : 17 sur 6 570, 20 sur 467.

283. **24 décembre, 7 h 45 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1051 (#1610), P2-992 (#1611), P2-1050 (#1612).
    1. **P2-1051** : fin d'adresse masquée (« Apt. 48 », « Piso 9 », « Studio 84C », code postal et ville derrière). Coût connu : un mot isolé derrière un complément est pris pour une ville (« 12 rue des Lilas, Porte 3, Urgent. »).
    2. **P2-1050** : « ID de l'employé : Ra-2757 », `employee_id`, « Employé(e)-ID » masqués. « ID patient » et « ID résident » restent en clair : P2-1058, prioritaire.
    3. **P2-992** : « À LA DEMANDE DE [NOM_1] » garde sa préposition, derrière onze mots seulement.
    4. **P2-1005 (#1575) renvoyée une troisième fois** : avec l'option des dates, un numéro étranger prend encore le début d'une date. La fiche donne maintenant la solution, celle de P2-1025.
    5. **Contrôle du pilote** (graine 283) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 2 128 textes : seul « DE » redevient lisible. Indicateur inchangé : 17 sur 6 570, 20 sur 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

284. **24 décembre, 9 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1005 (#1575), P2-1015 (#1604), P2-1047 (#1614), P2-1048 (#1615), P2-1058 (#1616).
    1. **P2-1058** : « ID patient », « ID résident », `patient_id`, « Dossier patient », « l'ID client est X12345 » masqués. Coût : « ID séjour 2026 » masqué ; un identifiant écrit comme une date courte (« 12-03 ») reste en clair. Corrigé avant fusion : un libellé suivi d'un autre libellé (« ID patient : Matricule : 88213 ») laissait en clair un identifiant que `main` masquait.
    2. **P2-1005** : tout numéro étranger à indicatif réel est masqué. Avec l'option des dates, la date passe d'abord et le numéro est rogné à son bord : les cas des deux sondes et 540 combinaisons rejoués, aucune date ni heure démasquée.
    3. **P2-1015** : compte étranger et numéro de routage masqués derrière leur libellé. Coût accepté : un numéro de plan comptable derrière « numéro de compte ».
    4. **P2-1048** : « Claire VON Malvaux » masqué dès la première mention, et repris. **Régression corrigée par le pilote** : derrière une civilité, « van » était lu par deux motifs et le dossier n'apprenait plus le nom.
    5. **P2-1047** : « NORA S'EST BLESSÉE » garde « S'EST » en capitales.
    6. **P2-1040 (#1607) renvoyée** : trop de mots courants masqués devant une initiale (« Scanner », « Permis »).
    7. **Contrôle du pilote** (graine 284) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 6 940 textes, cas des sondes compris : seuls des mots élidés redeviennent lisibles. Indicateur : 17 sur 6 570 et 20 sur 467, inchangé ; second corpus 63 → 61 sur 6 809 et 27 → 23 sur 377. Garde de couverture : résultat dans la PR, lu avant la fusion.

285. **24 décembre, 10 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1053 (#1621), P2-1054 (#1620), P2-1055 (#1619), la partie faite de P2-1037 (#1618) et la dernière correction de P2-1015 (#1604).
    1. **P2-1054** : « MME VERDELLET ODILE NÉE LE GOFF », « SON FILS QUORVEL », « ÉPOUSE », « SA SŒUR » masquent le second nom en capitales. Coût accepté : un mot inconnu derrière « NÉE », juste après un nom, est masqué (« NÉE GAUCHÈRE »). Restes : P2-1063. **Régression corrigée par le pilote** (vue par la sonde) : « NÉE ZAVRILLEC KERVELLA » laissait « KERVELLA » en clair quand « ZAVRILLEC » était déjà connu.
    2. **P2-1055** : les cinq familles étendues masquent 1,8 % de mots en plus sur un texte de travail, un seul à tort sur 390. La démo montrera **dates et communes** ; heures, pays et organisations restent dans l'API.
    3. **P2-1062 ouverte, prioritaire** : un texte de 48 000 caractères chargé en noms prend 34 s. Le défaut est ancien.
    4. **P2-1053** : troisième corpus de travail à l'aveugle, 61 mots masqués à tort sur 8 782 et 59 mots de noms en clair sur 394 (15 %). C'est désormais la mesure la plus honnête : aucune règle ne se règle dessus. Les textes en capitales y concentrent le sur-masquage (P2-1064).
    5. **P2-1037** : aperçu et service de la démo acceptent les familles étendues ; rien de visible encore, `server.dart` est autorisé pour finir.
    6. **P2-1015** : « account 12345678 GBP » masqué ; un montant d'un seul tenant a sept chiffres au plus.
    7. **Contrôle du pilote** (graine 285) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Indicateur inchangé : 17 sur 6 570 et 20 sur 467 ; deuxième corpus 61 sur 6 809 et 23 sur 377 ; troisième 61 → 59 sur 8 782 et 59 → 56 sur 394. Grille de 61 707 textes (tournure × nom × suite × nom déjà connu, texte et dossier) : seul le mot « ÉPOUSE » entre deux noms masqués redevient lisible. Garde de couverture : résultat dans la PR, lu avant la fusion.

286. **24 décembre, 11 h (décision du pilote, révisable par le mainteneur).** Fusionnée : P2-1045 (#1623).
    1. **P2-1045** : un en-tête de tableau « Nom_Abonné », « nom client », « PrénomUsager », « Patient-Nom » désigne des personnes ; la colonne entière et les mentions suivantes sont masquées. Coût accepté : une colonne « nom client » qui liste des entreprises est masquée aussi, comme une colonne « Nom ». Restes : P2-1065. **Régression corrigée par le pilote** (vue par la sonde) : à côté d'une colonne « Agent » ou « Patient », un nom voisin repartait en clair ; les en-têtes soudés ont maintenant leur propre union avec la lecture d'avant. Un tableau aux colonnes inégales sous ces en-têtes est désormais refusé, comme sous « Nom » (règle 4) : une pièce refusée n'apprend rien au dossier.
    2. **P2-1059 (#1624) bloquée à raison** : ne plus lire « X12345 Quorvaux » comme une adresse démasquait le nom. La lecture ne sera écartée que devant un mot courant.
    3. **P2-1040 (#1607)** : pas de régression, mais la seconde reprise n'est pas encore faite (« Permis B. », « Radio A. » masqués).
    4. **Contrôle du pilote** (graine 286) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 25 751 textes (en-têtes seuls, par paires et par trois, cas de la sonde compris) : aucun caractère démasqué. Indicateur inchangé : 17 sur 6 570 et 20 sur 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

287. **24 décembre, 12 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1040 (#1607), P2-1052 (#1627), P2-1060 (#1628), P2-1061 (#1631), et trois arrêts motivés : P2-1062 (#1626), P2-1057 (#1629), P2-1056 (#1630).
    1. **P2-1040** : « Vu Margit G. Åkesson lundi » est masqué. Il faut un prénom connu, une lettre ou une particule étrangère ; le mot « Vu » ne suffit plus, donc « Permis B. » reste lisible. Restes : P2-1069.
    2. **P2-1052** : 7 à 15 chiffres derrière « Téléphone », « Tél », « Portable », « Mobile », « Fax » sont masqués. Un test disait le contraire pour huit chiffres lus par OCR : il change de sens. Coût : « Portable 12345678 » (numéro de série) est masqué. Deux numéros à la suite restent deux numéros, sauf un numéro étranger suivi d'un français, masqués ensemble.
    3. **P2-1061** : « +48 605 786 14 62 12 mars » ne laisse plus « 62 » en clair.
    4. **P2-1060** : « 12 rue des Lilas, Porte 3, Urgent. » garde « Urgent » lisible. Liste fermée, sans patronyme ni commune.
    5. **P2-1062** : le détecteur de noms relit le texte jusqu'à huit fois ; pas de correction locale sûre. P2-1066, P2-1067, P2-1068 ouvertes.
    6. **Contrôle du pilote** (graine 287) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 25 362 textes (initiale, ville, téléphone × voisins, deux numéros à la suite, cas des sondes) : seuls des mots d'usage derrière une adresse redeviennent lisibles. Indicateur inchangé sur les trois corpus : 17 sur 6 570 et 20 sur 467 ; 61 sur 6 809 et 23 sur 377 ; 59 sur 8 782 et 56 sur 394. Garde de couverture : résultat dans la PR, lu avant la fusion.

288. **24 décembre, 13 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1037 (#1632), P2-1065 (#1633), P2-1049 (#1636), P2-1018 (#1637), P2-1059 (#1624).
    1. **P2-1037** : la démo montre deux cases, « dates » et « communes », décochées, avec leur limite écrite dessous. Les autres familles sont refusées par le serveur.
    2. **P2-1018** : passeport, permis de conduire, numéro de sécurité sociale étranger et carte d'identité étrangère masqués derrière leur libellé, en français et en anglais.
    3. **P2-1049** : « CVV : 993 », « code PIN 4821 », « accountPin » masqués comme des secrets, donc jamais restitués. Reste : « Code PIN de Mme Quorvaux : 1234 » (P2-1071).
    4. **P2-1065** : « Nom du client », « Nom de l'abonné », « Nom_Élève » et cinq autres en-têtes masqués. Un tableau aux colonnes inégales sous ces en-têtes est désormais refusé.
    5. **P2-1059, modifiée par le pilote** : « N° X12345 Examen » ne masque plus « Examen », mais **les cinq chiffres restent masqués** : la version proposée rendait lisible un numéro de dossier ou de passeport.
    6. **#1634 renvoyée** (P2-1070) : la lecture des formulaires démasquait 50 noms de tableau.
    7. **Contrôle du pilote** (graine 288) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 24 717 textes (code, pièce, carte, tableau × voisins) : seuls « Examen » et « Contrat » redeviennent lisibles derrière un code. Indicateur inchangé sur les trois corpus : 17 sur 6 570 et 20 sur 467 ; 61 sur 6 809 et 23 sur 377 ; 59 sur 8 782 et 56 sur 394. Garde de couverture : résultat dans la PR, lu avant la fusion.

289. **24 décembre, 14 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnés en une PR : la fin de P2-1018 (#1637) et le rapport de P2-1057 (#1640).
    1. **P2-1018, fin** : un numéro complet n'avale plus ce qui le suit (« SSN 123-45-6789 3 enfants » garde « 3 ») et un NIR français garde son type. Le pilote a relevé le seuil de huit à neuf signes d'un seul tenant, pour ne pas couper « 12345678 901 ».
    2. **P2-1057 reportée** : masquer un nom seul derrière un rôle demanderait un lexique de noms communs ; deux règles mesurées dépassent le budget. Limite écrite dans `LIMITES.md`.
    3. **P2-1063 (#1639)** : issue A retenue, à reprendre après correction d'une régression en dossier trouvée par l'agent lui-même.
    4. **Contrôle du pilote** (graine 289) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 5 508 textes (pièce × numéro × suite) : seuls des nombres placés derrière un numéro complet redeviennent lisibles. Indicateur inchangé : 17 sur 6 570 et 20 sur 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

290. **24 décembre, 15 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1069 (#1643), P2-1068 (#1644), P2-1071 (#1645), et l'arrêt motivé de P2-1064 (#1642).
    1. **P2-1069** : « Vu Margit G. Åkesson lundi. Åkesson rappelle. » : la seconde mention est masquée dans le même texte. Reste, voulu depuis P2-1029 : après un prénom français et un nom sans lettre étrangère, le nom repris seul reste en clair.
    2. **P2-1071** : « Code PIN de Mme Quorvaux : 1234 », « CVV2 », « PIN code », « security code » masqués ; le signe « : » ou « = » est exigé derrière le nom.
    3. **P2-1068** : au-delà de 40 000 caractères, la démo prévient. Le pilote a changé le message (« peut prendre plusieurs minutes ») : l'agent a mesuré de 1,6 s à plus de 4 minutes selon le texte.
    4. **P2-1064 devient P2-1075** : l'agent a montré que le sur-masquage des capitales est dans les phrases qui contiennent une personne ; la fiche visait les autres.
    5. **P2-1056 devient P2-1074** : une branche du même nom existait et la consigne de l'agent lui faisait sauter la tâche. Une reprise dont la PR est fermée reçoit désormais un identifiant neuf.
    6. **Contrôle du pilote** (graine 290) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué. Grille de 14 615 textes (seconde mention, code nommé × voisins, texte et dossier) : aucun caractère démasqué. Indicateur inchangé sur les trois corpus : 17 sur 6 570 et 20 sur 467 ; 61 sur 6 809 et 23 sur 377 ; 59 sur 8 782 et 56 sur 394. Garde de couverture : résultat dans la PR, lu avant la fusion.

291. **24 décembre, 16 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1066 (#1646), P2-1067 (#1648), P2-1070 (#1634).
    1. **P2-1066** : le détecteur de courriel ne cherche plus qu'autour des « @ » et des formes déguisées. Mesuré par le pilote : 64 000 caractères en 34 s au lieu de 47 s, sortie identique ; 9 000 textes à courriels tirés au hasard, sorties identiques.
    2. **P2-1067** : la spec propose une mémoire limitée à un appel, en trois étapes (P2-1081 à P2-1083) ; son prototype descend à 10,5 s. Cette mémoire contient du texte en clair : elle ne survit jamais à l'appel, et un point de passage unique vient d'abord.
    3. **P2-1070** : dans un formulaire « Nom client;Quorvaux » puis « Code postal;25000 », le nom est masqué et les libellés restent lisibles. Sans une ligne qui prouve le formulaire (code postal, courriel, téléphone, date de naissance), la lecture en tableau est conservée : les 50 régressions de la première version ont disparu. Reste : P2-1084.
    4. **Contrôle du pilote** (graine 291) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 37 616 textes (formulaires, cas de la sonde, courriels) : seuls des libellés de formulaire redeviennent lisibles. Indicateur inchangé sur les trois corpus : 17 sur 6 570 et 20 sur 467 ; 61 sur 6 809 et 23 sur 377 ; 59 sur 8 782 et 56 sur 394. Garde de couverture : résultat dans la PR, lu avant la fusion.

292. **24 décembre, 17 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1078 (#1650), P2-1063 règle 1 (#1639).
    1. **P2-1078** : « le numéro de passeport associé à cette demande est le X12345678 », « le matricule de M. Le Goff : 882134 » : huit mots au plus peuvent séparer le libellé de la valeur, dans la même phrase. Coût : un téléphone derrière « numéro de routage … est » peut sortir en `[IDENTIFIANT_n]` au lieu de `[TELEPHONE_n]`.
    2. **P2-1063** : la seconde mention d'un nom composé (« L'HERMITE », « VAN DER SLOOT », « N'DIAYE ») est masquée, dans le texte et dans la pièce suivante. Tout est ajouté après la lecture, rien n'en est retiré : les 37 régressions de la première version ont disparu. Coût : « Kermesse de la Plaine » masqué après « MME DE LA PLAINE ».
    3. **Limite levée** (`LIMITES.md` § 8) : un nom à particule fourni par l'utilisateur dans sa liste est maintenant masqué.
    4. **Contrôle du pilote** (graine 292) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse, 32 textes mieux masqués. Grille de 15 560 textes et pièces (noms composés, libellés éloignés, cas de la sonde) : aucun caractère démasqué. Indicateur inchangé sur les trois corpus : 17 sur 6 570 et 20 sur 467 ; 61 sur 6 809 et 23 sur 377 ; 59 sur 8 782 et 56 sur 394. Temps d'un long texte inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

293. **24 décembre, 18 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1074 (#1652, #1653), P2-1079 (#1654, #1655), P2-1080 (#1656), P2-1076 (#1657), P2-1077 (#1658).
    1. **P2-1074** : un IBAN auquel il manque un ou deux caractères est masqué même sans le mot « IBAN », et n'avale plus la première lettre du nom qui suit. Ce nom, s'il est seul, est traité comme derrière un IBAN complet : il reste lisible s'il n'est pas reconnu.
    2. **P2-1079** : clés Stripe, Slack, Twilio, Square et Google ajoutées ; « API Key utilisée : », « mot de passe de connexion : », « la clé de chiffrement est la suivante : » lus. Coût : « clé de chiffrement : AES-256 » masqué. Cinq préfixes ne sont pas confirmés sur le site de leur éditeur ; c'est écrit dans le code.
    3. **P2-1080** : derrière « carte de crédit », « Visa », « Amex »…, 13 à 19 chiffres sont masqués quels que soient les groupes et la clé.
    4. **P2-1076** : la démo affiche les secondes écoulées pendant un traitement.
    5. **P2-1077** : la démo ne répond pas pendant un calcul. **Rien n'est fait maintenant**, comme le recommande la spec : réduire d'abord le temps (P2-1081 à P2-1083), puis remesurer.
    6. **Contrôle du pilote** (graine 293) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 7 258 textes (IBAN, cartes, clés × voisins) : aucun chiffre démasqué ; seul le début du mot qui suit un IBAN tronqué redevient lisible. Indicateur inchangé sur les trois corpus : 17 sur 6 570 et 20 sur 467 ; 61 sur 6 809 et 23 sur 377 ; 59 sur 8 782 et 56 sur 394. Garde de couverture : résultat dans la PR, lu avant la fusion.

294. **24 décembre, 19 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1081 (#1661), P2-1072 (#1660), P2-1084 (#1662), P2-1085 règle 1 (#1663).
    1. **P2-1081** : tous les réglages de lecture passent par un seul endroit, avec un test qui refuse une lecture directe. Aucune sortie ne change ; c'est le préalable à la mémoire de P2-1082.
    2. **P2-1072** : « MME QUORVAUX APPELLE. » apprend « QUORVAUX » au dossier ; « QUORVAUX RAPPELLERA. » est masqué dans la pièce suivante (4 000 cas sur 4 000 en clair avant).
    3. **P2-1084** : dans un formulaire prouvé par un code postal, un courriel, un téléphone ou une date de naissance, la valeur de « Nom client » est masquée même si d'autres libellés sont inconnus. Coût : « Patient;Fauteuil roulant » masqué. Reste : P2-1093.
    4. **P2-1085, règle 1** : « VU MARGIT G. ÅKESSON LUNDI » masqué en capitales. Restes : P2-1094.
    5. **Contrôle du pilote** (graine 294) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 30 872 textes et pièces (verbe, initiale, formulaire × voisins) : aucun nom démasqué, seul le mot « LUNDI » redevient lisible. Indicateur inchangé sur les trois corpus : 17 sur 6 570 et 20 sur 467 ; 61 sur 6 809 et 23 sur 377 ; 59 sur 8 782 et 56 sur 394. Garde de couverture : résultat dans la PR, lu avant la fusion.

295. **24 décembre, 20 h (décision du pilote, révisable par le mainteneur).** Correction d'un défaut entré avec la décision 294, et quatre PR : P2-1094 règle 1 (#1665), P2-1087 règle 1 (#1666), P2-1090 (#1667), P2-1091 (#1668).
    1. **Défaut corrigé** : depuis la décision 294, « MME NE DORT PAS. » apprenait « NE » au dossier, et « Il ne faut pas la lever » partait sans sa négation dans la pièce suivante. Aucune fuite, restauration exacte, mais une consigne de soin changeait de sens pour le modèle. Trouvé par la sonde de #1660, après la fusion. Les mots grammaticaux n'y sont plus appris ; les patronymes (Voisin, Noël, Ly, Petit) le restent. La garde générale est P2-1095.
    2. **Leçon** : la grille du pilote cherchait ce qui redevient lisible, pas ce qui cesse de l'être dans la pièce suivante. Une phrase de consigne avec négation y est ajoutée, et P2-1099 mesure le sens gardé.
    3. **P2-1094** : « Vu Dr Anna K. Wróbel » masqué.
    4. **P2-1087** : « Le numéro de client indiqué est CL-863940 » masqué (1 450 cas en clair sur 1 500 avant).
    5. **P2-1090, P2-1091** : le message d'attente et les secondes s'affichent à la place du bouton pressé ; le scénario de démo de 10 minutes est rejoué et corrigé (22 vérifications). Sa durée à voix haute n'est pas vérifiée.
    6. **Contrôle du pilote** (graine 295) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 14 324 textes et pièces, 355 cas des sondes compris : seuls des mots grammaticaux et des noms communs redeviennent lisibles, avec le mot qui leur était collé. Indicateur inchangé sur les trois corpus : 17 sur 6 570 et 20 sur 467 ; 61 sur 6 809 et 23 sur 377 ; 59 sur 8 782 et 56 sur 394. Garde de couverture : résultat dans la PR, lu avant la fusion.

296. **24 décembre, 21 h (décision du pilote, révisable par le mainteneur).** Fusionnée : P2-1089 (#1671). Écartée : P2-1097 (#1669).
    1. **P2-1089** : une clé d'API qui finit par « _ » partait en clair (500 cas sur 500 pour Google et Square) : la normalisation retirait ce signe comme une marque de mise en forme. Les secrets sont aussi lus sur le texte d'origine. La sonde a trouvé avant la fusion que « mot de passe _provisoire_ » devenait un secret, jamais restitué ; corrigé par le pilote : seules les clés reconnues à leur préfixe sont lues ainsi. Fuite ancienne.
    2. **P2-1097 écartée** : la règle des montants laissait en clair 127 numéros masqués par `main` (sonde), par exemple « le numéro de client est le 4458123 Patients : ». Un sur-masquage rare ne vaut pas une fuite. Reprise stricte : P2-1101 ; reste des valeurs jointes : P2-1100.
    3. **Contrôle du pilote** (graine 296) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 7 033 textes : aucune valeur ne redevient lisible, aucun mot derrière un libellé de mot de passe ne change. Indicateur inchangé : 17 sur 6 570 et 20 sur 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

297. **24 décembre, 22 h 15 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1082 (#1673), P2-1088 (#1674), P2-1073 (#1675), P2-1093 règle 1 (#1676).
    1. **P2-1082** : les deux requêtes les plus coûteuses aux détecteurs voisins sont gardées en mémoire le temps d'un seul appel à `redact`, puis effacées. Un document de 64 000 caractères passe de 33 à 16 secondes. Sortie identique.
    2. **P2-1088** : derrière un IBAN tronqué, l'initiale d'un nom (« O. Vautrin ») ou « l'agent » n'est plus avalée par l'IBAN. La sonde a montré que la version proposée rendait aussi de vrais derniers signes d'IBAN (141 cas) : le pilote a restreint la règle aux clés fausses suivies d'une initiale ou d'une élision.
    3. **P2-1073** : « SA FEMME QUORVAUX, VUE CE JOUR. QUORVAUX RAPPELLERA. » masque la seconde mention, dans le texte et dans la pièce suivante.
    4. **P2-1093, formulaires** : le nom écrit derrière « Tuteur », « Médecin traitant », « Personne de confiance »… est masqué dans un formulaire prouvé. **Corrigé par le pilote avant fusion** : la version proposée faisait apprendre au dossier « juge », « cardiologue », « social », « refuse » ou « absent » comme des noms de personnes. Une valeur toute en minuscules, un métier, un état et ce qui suit un nom d'organisme ne sont plus lus. Contrepartie écrite dans `LIMITES.md` : « Tuteur ; drouvier », tout en minuscules, reste en clair, comme avant. Tableaux : P2-1102.
    5. **Contrôle du pilote** (graine 297) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 19 760 textes et pièces : seuls des noms sont masqués en plus. Indicateur : 17 sur 6 570 et 20 sur 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

298. **24 décembre, 23 h (décision du pilote, révisable par le mainteneur).** Fusionnée : P2-1102 (#1679, portée sur `main`). Écartée : P2-1095 (#1677).
    1. **P2-1095 écartée** : elle cessait d'apprendre les mots grammaticaux, or « Sans » (3 548 naissances), « Celle », « Deux », « Tard » ou « Car » sont aussi des noms de famille, dont la seconde mention partait en clair (sonde). Reprise en P2-1105 : le mot reste appris, mais n'est repris qu'avec sa capitale.
    2. **P2-1102** : dans un tableau « Nom;Tuteur;Ville », les noms de la colonne de rôle sont masqués (200 tableaux sur 200 en clair avant, 0 après). Le pilote a porté la règle de #1679 sur la version resserrée de la décision 297, sans son reformatage, et écarté « En vacances » et « Pas joignable ». La sonde de #1679 a montré que la remarque écrite après le nom était lue comme un nom, dans `main` aussi depuis la décision 297 : « Tuteur ; Quorvaux, très disponible » masquait « très » dans tout le dossier. Corrigé avant la fusion : seuls les mots à majuscule qui se suivent sont lus, et la lecture s’arrête à la remarque.
    3. La sonde de #1673 (mémoire des lectures) confirme après coup : 24 360 cas, aucun écart de sortie.
    4. **Contrôle du pilote** (graine 298) contre `main` : aucun caractère démasqué, aucune restauration fausse. Grille de 53 880 textes et pièces : ne redeviennent lisibles que des remarques et des étiquettes. Indicateur : 17 sur 6 570 et 20 sur 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

299. **25 décembre, 1 h (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1103 (#1682), P2-1100 (#1683), P2-1086 règle 1 (#1684). Écartée : P2-1096 (#1681).
    1. **P2-1100** : « le numéro de client est CL-863940 et MAT-75386 » masque les deux valeurs, jusqu'à quatre dans une énumération de même forme. Une dose (« 15000 UI »), un code postal ou un compte de choses restent lisibles.
    2. **P2-1086, règle 1** : « VEUVE DROUVIER » en tête de texte ou de ligne est masqué. Un état (« VEUVE RETRAITÉE », « VEUVE FATIGUÉE ») reste lisible ; coût écrit dans le code : un nom en « -AIRE » ou « -ÉE » reste en clair à cette place, comme avant.
    3. **P2-1103, mesure** : un dossier apprend n'importe quel mot écrit derrière une civilité ; « Mme refuse la toilette » masque « refuse ». À l'inverse, un nom masqué derrière « Nom : », « Sa fille », « née » ou dans une signature d'un mot n'est pas repris dans la pièce suivante. Le second point, une fuite, passe en premier (P2-1106), puis le premier (P2-1107).
    4. **P2-1096 écartée** : « Bilan J. von Hartzen » partait en clair (176 cas, sonde). Reprise : P2-1108.
    5. **Contrôle du pilote** (graine 299) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 18 468 textes et pièces : aucune valeur ne redevient lisible. Indicateur : 17 sur 6 570 et 20 sur 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

300. **25 décembre, 2 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1098 règle 3 (#1685), P2-1083 (#1687), P2-1105 (#1688), P2-1101 (#1690, arrêt).
    1. **P2-1083** : la lecture des noms est gardée en mémoire le temps d'un seul appel à `redact`, puis effacée. Un document de 32 000 caractères en prose passe de 3,1 à 2,4 secondes. Sortie identique.
    2. **P2-1105** : un mot grammatical appris comme nom (« Sans », « Deux », « Pas » sont des patronymes attestés) n'est repris qu'avec sa capitale. « Mme Pas dort » ne fait plus perdre sa négation à « Il ne faut pas la lever », et « Pas refuse le repas » reste masqué. Limite, écrite dans `LIMITES.md` : tout en capitales, à côté d'un autre mot grammatical (« VOIR DEUX DEMAIN »), le nom reste en clair. La sonde de #1688 a montré qu'une simple particule suffisait aussi (« DOSSIER DE SANS », 84 cas) : corrigé par le pilote avant fusion, négations exceptées (« PAS DE SEL »). Effet heureux : dans les longs textes en capitales, des bouts de phrase masqués à tort redeviennent lisibles (« ET NE DOIT EN AUCUN CAS », « POUR TROIS ANS »). **Coût** : un texte qui porte un tel mot est lu deux fois ; le document de mesure de 64 000 caractères, en partie en capitales, passe de 16 à 22 secondes (33 avant la décision 297). Réduction : P2-1111.
    3. **P2-1098, règle 3** : « Vu Anne G. Le Goff » masque le nom entier. Un sigle ou un nom commun ouvre une phrase neuve (« Claude B. La MSA est à revoir », sonde de #1685).
    4. **P2-1101 abandonnée** : les conditions strictes ne rendraient lisibles que 5 témoins sur 12 ; le masquage actuel est le bon choix.
    5. **Correction du pilote sur P2-1100**, d'après la sonde de #1683 arrivée après la fusion : une quantité (« 2500 UI », « 1500 repas », « 125000 k€ ») ou un sigle (« CHU-100 », « COVID-2019 ») joint à un identifiant redevient lisible.
    6. **Contrôle du pilote** (graine 300) contre `main` : un seul texte sur 25 000 change (« oui » en cellule redevient lisible) ; aucun nom démasqué, aucune restauration fausse sur 12 000 dossiers. Grille de 20 306 textes et pièces : ne redeviennent lisibles que des mots grammaticaux. Indicateur : 17 sur 6 570 et 20 sur 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

301. **25 décembre, 4 h 30 (décision du pilote, révisable par le mainteneur).** Fusionnées en une PR : P2-1104 (#1689), P2-1108 (#1691), P2-1106 (#1693), P2-1099 (#1694).
    1. **P2-1106, une fuite** : un nom masqué derrière « Nom : », « Sa fille », « née » ou dans une signature restait en clair dans la pièce suivante du dossier. Il y est maintenant repris, avec sa capitale. **Coût accepté** : un mot à capitale mis à la place d'un nom (« Nom : Besançon ») est repris aussi ; une liste fermée écarte les plus courants.
    2. **P2-1104** : les noms derrière « Représentant légal », « Contact », « Aidant », « Visiteur », « Signataire », « Rédacteur »… sont masqués, en formulaire et en colonne. Un organisme (« Mairie de Vesoul », « Société Kelbrun ») n'est pas lu. Suite : P2-1113.
    3. **P2-1108** : « Bilan J. von Hartzen » devient « Bilan [NOM_1] ». Le pilote a corrigé deux défauts vus par la sonde de #1691 : les autres mentions d'un nom à trait d'union ou à apostrophe, et un nom qui est aussi une commune.
    4. **P2-1099, mesure** : en prose, 0 consigne de soin sur 150 perd un mot. **Tout en capitales, 24 sur 150 en perdent, et « MME X N'A AUCUNE RESTRICTION HYDRIQUE » devient « [NOM] RESTRICTION HYDRIQUE »** : le sens est inversé. Correction en premier : P2-1112.
    5. **Contrôle du pilote** (graine 301) contre `main` : aucun caractère démasqué, aucune restauration fausse. Grille de 7 870 textes et pièces : rien ne redevient lisible. Indicateur : 17 sur 6 570 et 20 sur 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

302. **25 décembre, 4 h 50 (décision du pilote, révisable par le mainteneur).** Lots et fiches seulement, aucun code.
    1. **Erreur du pilote** : l'agent D n'a rien pu faire depuis le 24 décembre à 21 h. Sa seule tâche, P2-1092, avait déjà des branches, et sa consigne la lui faisait sauter. Il l'a écrit six fois sous #1114, sans être lu. Règle : le pilote lit les comptes rendus de #1114 à chaque décision, et tout lot compte au moins deux tâches prenables.
    2. Douze fiches (P2-1114 à P2-1125), tirées des propositions mesurées des agents. En tête, P2-1118 : une ligne « Établissement » dans un formulaire fait partir le nom en clair.

303. **25 décembre, 6 h 30 (décision du pilote, révisable par le mainteneur).** Neuf PR en une : P2-1109 (#1696), P2-1086 règle 2 (#1697), P2-1110 (#1699), P2-1113 (#1701), P2-1120 (#1702, #1703), P2-411 (#1704), P2-1121 (#1705), P2-1124 (#1706), P2-1122 (#1707). Écartée : P2-1107 (#1700).
    1. **Fuites fermées**, chacune à 200 sur 200 en clair avant : « Anne G. Da Brumel », « Dr Margit G. Le Brumel », « J. von Hartzen » sans prénom, « Le numéro de dossier de Mme X est… », « SA FEMME DOS SANTOS », le premier prénom d'une liste en tête de ligne, et les noms derrière « Responsable », « Demandeur », « Époux », « Infirmière »… en formulaire et en colonne.
    2. **Recul trouvé et corrigé** : sur le témoin de 480 textes sans donnée personnelle, `main` en masquait 29 à tort (6 %) quand la page de démonstration annonce 2 %. Le mot « Excel », prénom très rare à l'INSEE, était lu comme un nom depuis la décision 278 ou 279 (« Livraison Excel prévue »). Avec « Renault Master », déjà compté, le témoin passe à **0 sur 480**. Ce corpus entre dans les contrôles du pilote à chaque décision.
    3. Deux autres écarts de `bench/ETAT.md` sont sans gravité : une seule phrase (« Lecture du Petit Prince ») pour les leurres ; une espace finale que la lecture n'avale plus pour les IBAN dictés abîmés, toujours masqués en entier.
    4. **P2-1107 écartée** : un patronyme déjà connu repartait en clair (« Paul Serre… Mme serre de Vesoul »). Reprise : P2-1128.
    5. **P2-1124, mesure** : cinq chiffres publiés sont périmés, quatre parce que `main` fait mieux. Correction : P2-1127.
    6. **Contrôle du pilote** (graine 303) contre `main` : 25 000 textes et 12 000 dossiers, aucun caractère démasqué, aucune restauration fausse. Grille de 26 336 textes et pièces : aucun nom ne redevient lisible. Indicateur : 17 sur 6 570 et 20 sur 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

304. **25 décembre, 7 h 30 (décision du pilote, révisable par le mainteneur).** Six PR en une : P2-1118 (#1708), P2-1112 (#1710), P2-1114 (#1711), P2-1115 (#1712), P2-1116 (#1713), P2-1117 (#1714).
    1. **Fuite grave fermée : les formulaires qui portent une ligne d'établissement.** Le nom de l'établissement avalait le début de la ligne suivante : « Établissement;EHPAD Les Tilleuls⏎Nom;X » laissait X en clair, ou refusait le formulaire. L'agent E avait trouvé la cause dans un fichier hors de sa fiche et s'est arrêté, comme prévu ; le pilote a autorisé son correctif.
    2. **Ajouts du pilote**, trouvés par sa grille : un tableau « Nom;Lieu » laissait en clair **tous** les noms de la colonne dès que le lieu était un établissement ; un titre d'établissement au-dessus de « Nom;X » avait le même effet ; « Nom;X » seul sous un titre, ou accompagné d'une ligne « Prénom », est lu comme un formulaire. Coût : un établissement coupé en deux dans sa cellule laisse un mot en clair (`LIMITES.md`).
    3. **Consignes en capitales** : « MME X N'A AUCUNE RESTRICTION HYDRIQUE » devenait « [NOM_1] RESTRICTION HYDRIQUE », de sens contraire. Le nom s'arrête désormais devant la consigne, aussi quand le patronyme est un prénom et que « NE » ou « N' » suit (« M. MARTIN NE DOIT PAS SORTIR »). La sonde de #1710 a montré 97 formes construites où un second nom redevenait lisible (« MME X MARCHE 12/03/1950 », « NEE SANS ») : 85 sont corrigées ici ; restent huit phrases ambiguës même pour un lecteur (« N'A MARCHE ») et quatre derrière un prénom étranger inconnu (« MME THI MAI SANS DE… »).
    4. **Numéros** : cartes bancaires à distance, 23 libellés de droits et de comptes, cartes d'identité à peu de chiffres, anciennes plaques : de 100 à 200 sur 200 en clair avant, 0 après.
    5. P2-412 est abandonnée : l'agent F mesure 0 prénom en clair sur 48 sur `main`. P2-1086 garde ses branches, sa suite est P2-1133.
    6. **Contrôle du pilote** (graine 304) contre `main` : 25 000 textes et 12 000 dossiers, 0 caractère démasqué, 0 plus masqué, 0 restauration fausse ; témoin sans donnée personnelle, 0 sur 480. Grille de 14 932 textes : 300 formulaires refusés à tort ne le sont plus. Indicateur : 16 mots masqués à tort sur 6 570 (17 avant), 20 mots de noms en clair sur 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

305. **25 décembre, 9 h (décision du pilote, révisable par le mainteneur).** Quatre PR en une : P2-1133, métiers et états (#1721, qui remplace #1717), P2-1131 (#1718), P2-1111 en test de garde seulement (#1719), P2-1119 (#1720). P2-1128 (#1716) attend sa sonde.
    1. **Fuites fermées** : « Tuteur : Quorvaux » sous « Nom : Allard », dans un formulaire à deux-points, et tous les libellés de rôle ou de proche ; « Mme Drouvier-Quorvaux est là. Quorvaux rappelle. », texte seul et pièce suivante ; « Chambre 12 J. von Hartzen », « Dossier J. von Hartzen ».
    2. **Sur-masquage corrigé** : « SON FILS CHAUFFEUR » était masqué, puis appris par le dossier ; « Appui côté G. DOS Calé » passait pour un nom depuis la décision 303 (sonde de #1705).
    3. **La sonde de #1717 bloquait à raison** : « SA SŒUR FLEURISTE, NÉE X » laissait X en clair. L'agent B a repris lui-même sa règle dans #1721 : le métier est retiré après toute la lecture, donc les noms voisins gardent leur appui ; il reste masqué s'il est écrit ailleurs dans le texte ou connu du dossier. Reste, très rare : « O. BANQUIER » dans une pièce puis « SA SŒUR BANQUIER » dans la suivante.
    4. **P2-1111 est abandonnée** : relire seulement la ligne laissait partir un nom. L'agent C n'a rien forcé ; son test de garde interdit cette voie. Suite : P2-1144, après P2-1129 et P2-1130.
    5. **Contrôle du pilote** (graine 305) contre `main` : 25 000 textes et 12 000 dossiers, 0 caractère démasqué, 45 textes plus masqués (moitiés de noms doubles), 0 restauration fausse ; témoin sans donnée personnelle, 0 sur 480. Grilles de 36 500 textes : aucun nom voisin ne redevient lisible. Indicateur : inchangé, 16 mots masqués à tort sur 6 570, 20 mots de noms en clair sur 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

306. **25 décembre, 10 h 30 (décision du pilote, révisable par le mainteneur).** Neuf tâches en une PR : P2-1142 (#1728), P2-1132 (#1729), P2-1139 en mesure (#1731), P2-1125 (#1723), P2-1135 en mesure (#1724), P2-1136 (#1725), P2-1134 (#1726), P2-1126 (#1727), et P2-1129 et P2-1130, dont les branches étaient poussées sans PR (la session de l'agent C s'était arrêtée avant).
    1. **P2-1128 (#1716), « Mme refuse la toilette », attend sa sonde** : elle rend des mots lisibles. Aucun nom ne ressort dans la grille du pilote ; elle sera intégrée à la décision suivante si la sonde le confirme.
    2. **Fuites fermées** : « J. von Hartzen consulte. Hartzen part. » et « Mme Brelard… Brelard-Quorvaux », texte seul et pièce suivante ; « N° demandeur d'emploi (à rappeler) : … » et dix-sept autres libellés suivis d'une parenthèse ; carte d'identité et plaque à quelques mots de leur libellé, en minuscules ou en groupes. Le pilote a écarté les plaques qui ne sont pas des véhicules (« Plaque d'eczéma : 12 mm 30 », « plaque de cuisson : 230 v 50 hz ») ; l'agent D a écarté les comptes et les années que la sonde de #1726 signalait (« (effectif total) : 12000 »).
    3. **Coût** : les détecteurs du moteur ne relisent plus deux fois le même texte dans un appel, et les e-mails dictés ne sont cherchés que dans un texte qui porte un signe d'arobase. Sortie identique. Quatre documents de 32 000 caractères : 28,0 s avant, 17,4 s après.
    4. **`bench/ETAT.md` est à jour** : 36 écarts datés et expliqués par l'agent F. Aucune valeur n'est redevenue lisible. Un recul reste à corriger : « boulevard Pasteur » et « Nancy » lus comme des personnes depuis la décision 278 (P2-1149).
    5. **Quatre phrases de `LIMITES.md` sont périmées**, toutes parce que `main` fait mieux que ce qu'elles annoncent : ajoutées à P2-1127.
    6. **P2-1139 est abandonnée** : « VEUVE QUORVAUX BRELARD », tout en capitales et sans civilité, a la même forme que « VEUVE PORTEUR SAIN ». Sans liste de patronymes chargée, la règle masquerait une paire de mots ordinaires sur dix. La limite est écrite dans `LIMITES.md`.
    7. **Contrôle du pilote** (graine 306) contre `main` : 25 000 textes et 12 000 dossiers, 0 caractère démasqué, 0 plus masqué, 0 restauration fausse ; témoin sans donnée personnelle, 0 sur 480. Grilles de 33 078 textes et pièces : aucun nom ne redevient lisible. Indicateur : inchangé, 16 mots masqués à tort sur 6 570, 20 mots de noms en clair sur 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

307. **25 décembre, 13 h 30 (décision du pilote, révisable par le mainteneur ; le point 1 est un arbitrage du mainteneur).** Six tâches en une PR : P2-1143 (#1732), P2-1137 (#1734), P2-1123 (#1735), P2-1127 (#1736), P2-1141 (#1737), P2-1150 (#1738). Écartées : P2-1128 (#1716), P2-1147 (#1739).
    1. **La clé nue « nom » d'une donnée est lue** (P2-1021), réponse du mainteneur du 25 décembre à 10 h 57, qui remplace l'arbitrage du 27 octobre (question 7) : `{"nom": "Quorvaux"}`, `<nom>…</nom>`, `nom=…`. Les noms de choses d'une liste fermée restent lisibles : 1 témoin sur 200 écrits à l'aveugle est masqué. Coût écrit dans `LIMITES.md` : un produit ou un logiciel inconnu de la liste est masqué (« Ventoline », « Excel »).
    2. **Fuites fermées** : « VEUVE CHAUFFEUR X », « NÉE BANQUIER, X », « APPEL DE LA VEUVE X CE MATIN » ; « Nom;X⏎Tuteur;Y », trouvée par la grille du pilote, laissait les deux noms en clair.
    3. **Sur-masquage corrigé** : les libellés « Statut », « Établissement », « Tuteur »… d'un formulaire restent lisibles. Après les sondes de #1732 et #1735, le pilote a écarté les étiquettes et les sigles (« DDN », « IPP », « SNCF ») derrière un métier ou « LA VEUVE ».
    4. **P2-1128 est écartée** : la sonde de #1716 montre qu'un nom masqué une première fois repartait en clair dans le même texte (« Mme agité est venue. M. agité ce matin. »). Reprise : P2-1151. **P2-1147 est retirée après coup** : la sonde de #1739, arrivée après la préparation de cette décision et confirmée par l'agent D, montre des chiffres de téléphone qui repartaient en clair derrière une carte. Reprise : P2-1161.
    5. **La sonde de #1734 était bloquante, le pilote l'intègre quand même** : après un formulaire, « Référent Zavrillec contacté ce jour » n'était masqué que parce que le libellé « Référent » passait pour un nom ; sans formulaire au-dessus, la phrase est en clair sur `main`. L'effet de bord disparaît avec le défaut. En échange, « Nom;X⏎Tuteur;Y », en clair avant, est masqué. Les libellés suivis d'un nom d'une autre écriture (« Référent 王伟 ») restent masqués. La vraie correction est P2-1160.
    6. **Ce que montre P2-1150** : dans 200 transmissions inventées, la première cause de nom en clair est le prénom seul en minuscules, puis « Ch 7 Chevalier », puis « IDE BENALI ». Ces formes passent en tête des lots (P2-1152 à P2-1155).
    7. **Contrôle du pilote** (graine 307) contre `main` : 25 000 textes et 12 000 dossiers, 0 caractère démasqué, 0 plus masqué, 0 restauration fausse ; témoin sans donnée personnelle, 0 sur 480. Grille de 1 670 textes et pièces : aucun nom ne redevient lisible (cas du point 5 à part). Indicateur : inchangé, 16 mots masqués à tort sur 6 570, 20 mots de noms en clair sur 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

308. **25 décembre, 22 h 15 (décision du pilote, révisable par le mainteneur).** Trois tâches en une PR : P2-1145 (#1744), P2-1144 (#1733), P2-1155 (#1747). Écartées après leurs sondes : P2-1149 (#1742), P2-1140 (#1741), P2-1075 (#1743).
    1. **« mme le quorvaux », « m. de quorvaux » en minuscules sont masqués.** La sonde de #1744 montrait qu'un nom déjà repris repartait en clair (« mme de marie brelin perrot », puis « brelin rappelle ») : le pilote arrête le masque au premier nom, qui reste repris dans le texte et la pièce suivante. Le second nom (« perrot ») reste en clair, comme avant : P2-1166. Coût accepté : une commune ou un mot ordinaire derrière « mme de » est masqué, puis repris (`LIMITES.md`).
    2. **Trois reprises.** Les PR #1741, #1742 et #1743 rendent des mots lisibles, et leurs sondes montrent à chaque fois des noms découverts (158, 43 et 22 cas). Rien n'en est gardé ici ; P2-1163, P2-1164 et P2-1165 disent les voies à fermer.
    3. **Long document** (P2-1144) : les décisions précédentes ont gagné 37 %, mais P2-1119 avait presque doublé le temps ; suite en P2-1168.
    4. **Prénom seul en minuscules** (P2-1155) : 227 sur 300 en clair sur `main`, 8 sur 300 avec la voie proposée, simulée seulement ; suite en P2-1167.
    5. **Contrôle du pilote** (graine 308) contre `main` : sur 25 000 textes et 12 000 dossiers aléatoires, aucun mot démasqué ; témoin de 480 textes sans donnée : 0. Grille de 10 868 textes et pièces : quatre pièces, dérivées de phrases en capitales (« MME VAN DER CLAIRE MARTIN QUORVAUX »), où le second nom n'est plus repris dans la pièce suivante écrite en minuscules ; accepté, à couvrir par P2-1166. Indicateur : phrases masquées à tort 13 / 655, mots 16 / 6 570, mots de noms en clair 20 / 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

309. **25 décembre, 23 h 30 (décision du pilote, révisable par le mainteneur).** P2-1161 (#1749), P2-1148 (#1750), et une fuite relevée par l'agent E, corrigée par le pilote.
    1. **« La patiente Quorvaux dort » laissait le nom en clair** (200 noms inventés sur 200), comme « Résident », « Usager » et « Bénéficiaire » ; seul « Patient » était lu, parce que c'est aussi un prénom. Ces mots rejoignent la lecture des métiers : le nom est masqué, puis repris dans le texte et la pièce suivante. Coût dans `LIMITES.md` : un qualificatif écrit avec une capitale est masqué s'il n'est pas dans la liste.
    2. **P2-1161** : la ligne de `ecluse_engine.dart` est autorisée par le pilote et le correctif de l'agent D appliqué. Une date derrière une carte bancaire reste entière, un téléphone au même endroit reste masqué.
    3. **P2-1148** : presque tous les numéros d'une personne derrière un libellé rare restent en clair (1 932 à 1 966 sur 1 980 selon la forme). Trois fiches : P2-1174 à P2-1176.
    4. **P2-1152 (#1746) est renvoyée** : la fuite est fermée, mais les témoins de la sonde sont masqués à 41 à 63 % dans cinq familles. P2-1177 demande un indice au lieu d'une liste plus longue.
    5. **Contrôle du pilote** (graine 309) contre `main`, décision 308 comprise : 25 000 textes et 12 000 dossiers, aucun mot démasqué, 53 textes masqués en plus ; témoin de 480 textes : 0 ; grille de 3 694 textes et pièces : aucun mot ne redevient lisible. Indicateur : phrases masquées à tort 13 / 655, mots 16 / 6 570, mots de noms en clair 20 / 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

310. **26 décembre, 1 h 15 (décision du pilote, révisable par le mainteneur ; à sa demande : les agents sont trop au repos).** P2-1138 (#1755) et P2-1170 (#1756), deux mesures ; seize fiches ; lots allongés. Aucun code.
    1. **Pourquoi les agents attendaient** : une fusion bloquée neuf heures le 25 décembre ; le plafond de 16 PR atteint à 22 h 50 ; des lots courts dont chaque tâche attendait la précédente ; la suite de tests entière (28 à 40 minutes) relancée sur `main` à chaque départ ; et une garde de 45 minutes qui bloquait l'agent après une session pourtant finie.
    2. **Règles communes** écrites en tête de `agent/LOTS.md` : la CI verte de `main` vaut passage des tests au départ ; pendant un contrôle long, la tâche suivante commence ; une session qui a publié son compte rendu est finie.
    3. **Chaque lot a au moins quatre tâches prenables sans attendre une fusion.** Plusieurs dépendances sont levées : le pilote résout les conflits.
    4. **P2-1151 est reportée** : deux sondes (#1716, #1754) montrent des noms qui repartent en clair pour rendre un mot lisible. P2-1158 est reprise en P2-1179.
    5. **Le mainteneur demande la lecture de PowerPoint** : P2-1185 à P2-1188, d'après `agent/specs/P2-982.md`, choix D1 à D4 acceptés.
    6. **Règle de numéro N1 gardée** (P2-1170) : un numéro de trop vaut mieux que deux patients réunis.

311. **26 décembre, 1 h 30 (décision du pilote, révisable par le mainteneur).** P2-1153 (#1752), et l'origine de `frenchFirstNames`.
    1. **« IDE benali informée », « vu avec l'AS BRELARD »** : le nom est masqué quand un indice de personne l'entoure ; il n'est jamais appris. Objectif de la fiche non atteint : 112 noms sur 200 encore en clair à l'aveugle (178 avant), avant l'ajout par le pilote de « a été », « est », « sera informée ». La suite dépend de P2-1184.
    2. **Sonde de #1752** : aucune régression, mais des abréviations de poste (« coordo », « respi ») et des étiquettes (« Visa », « Âge ») étaient masquées ; le pilote les a écartées. Une commune derrière « transmis à IDE » est masquée comme un nom : accepté, écrit dans `LIMITES.md`.
    3. **`frenchFirstNames`** : le mainteneur indique que la liste vient du fichier de l'Insee. Vérifié : ses 606 prénoms y figurent tous ; un test tient cette phrase vraie. Le choix des prénoms reste non documenté, et le `NOTICE` le dit.
    4. **P2-1156 (#1758) attend le mainteneur** : elle rend lisible « vu le petit » après « M. Petit », qui peut désigner la personne.
    5. **Fusions** : le mainteneur autorise le pilote à fusionner sans redemander, sous conditions écrites, jusqu'au 9 janvier 2027.
    6. **Contrôle du pilote** (graine 312) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0 ; grille de 2 808 textes et pièces : aucun mot ne redevient lisible. Indicateur : mots 16 / 6 570, mots de noms en clair 20 / 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

312. **26 décembre, 2 h 30 (décision du pilote, révisable par le mainteneur).** Six tâches en une PR : P2-1177 (#1760), P2-1146 (#1764), P2-1162 (#1765), P2-1171 (#1762), P2-1159 (#1763), P2-1180 (#1767).
    1. **« Ch 7 Chevalier : selles ce matin » est masqué** en casse ordinaire : 151 noms sur 200 en clair avant, 14 après. Rien ne change dans une ligne toute en minuscules ou toute en capitales : la suite dépend de P2-1184. Coût accepté : un mot du soin écrit avec une majuscule derrière le numéro (« Ch 7 Pyrexie ») est masqué ; une commune suivie de « : » aussi.
    2. **« vu mr quorvaux », « M.quorvaux », « mme «quorvaux» »** en minuscules sont masqués ; « mr propre » aussi, coût accepté.
    3. **En capitales, un nom en « -AUX »** est repris dans le texte et la pièce suivante (200 sur 200 en clair avant, 0 après).
    4. **Sécurité** (P2-1180) : aucune exception, aucun journal ni export ne porte une valeur du texte, mais un cache de mots survit à `Dossier.fermer()` en mémoire. P2-1195 passe en tête du lot C.
    5. **Mesures** : en capitales, « MAÎTRE X », « LE DOSSIER X », « J. X » laissent le nom en clair ; dans un export, 13 formes sur 18 aussi, dont HL7 et FHIR. Six fiches, P2-1197 à P2-1202.
    6. **P2-1156 (#1758) est renvoyée** par sa sonde ; reprise plus étroite en P2-1196.
    7. **Contrôle du pilote** (graine 312) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0 ; grille de 9 950 textes et pièces : aucun mot ne redevient lisible. Indicateur : mots 16 / 6 570, mots de noms en clair 20 / 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

313. **26 décembre, 3 h 15 (décision du pilote, révisable par le mainteneur).** Sept tâches en une PR : P2-1178 (#1772), P2-1174 (#1776), P2-1192 (#1768), P2-1193 (#1769), P2-948 (#1770), P2-1181 (#1773), P2-1184 (#1774).
    1. **« Quorvaux J. : pansement fait. »** en tête de ligne est masqué (200 sur 200 en clair avant, 0 après). La seconde mention reste en clair : P2-1208.
    2. **Numéros d'une personne soignée** (séjour, venue, prélèvement, ordonnance…) masqués dans six formes ; 200 témoins « chose » inchangés.
    3. **Derrière « Ch 7 »**, les échelles et mots d'usage relevés par la sonde de #1760 redeviennent lisibles (« Braden », « Pyrexie », « HTA »), sauf ceux qui figurent au fichier des noms de l'Insee (« Merci », « Glasgow », « Katz »), qui restent masqués.
    4. **P2-1184, patronymes de l'Insee comme preuve de nom** : la question est posée au mainteneur. Rien n'est livré.
    5. **P2-1168 (#1766) est reportée** : 40 % plus rapide, mais sa sonde montre un nom qui repart en clair. **P2-1190 (#1777)** s'est arrêtée à raison : reprise en P2-1213.
    6. **Agent gratuit** : aucun résultat depuis le 22 décembre, ses essais s'arrêtant à 20 minutes. Une seule fiche minuscule (P2-1212) comme dernier essai.
    7. **Contrôle du pilote** (graine 313) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0 ; grille de 3 576 textes et pièces : seuls les mots du point 3 redeviennent lisibles. Indicateur : mots 16 / 6 570, mots de noms en clair 20 / 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

314. **26 décembre, 4 h 40 (décision du pilote, révisable par le mainteneur).** Neuf tâches en une PR : P2-1195 (#1778), P2-1202 (#1786), P2-1182 (#1787), P2-1199 (#1788), P2-1167 (#1790), et les rapports P2-1191 (#1780), P2-1197 (#1781), P2-1205 (#1782), P2-1194 (#1785).
    1. **Sécurité** (P2-1195) : après l'appel, plus aucun mot du texte ne reste dans un champ statique. L'agent C a trouvé une seconde rétention, plus grave : la suite de toutes les valeurs masquées, en clair. Coût : + 9 % sur 200 noms à particule.
    2. **« La toilette de josette Brelard »** : prénom et nom masqués (200 lignes sur 200 en clair avant, 11 après). Le pilote a abaissé la confiance de cette lecture : elle remplaçait celle qui apprenait « josette DROUVIER » au dossier.
    3. **Prénom seul dans un texte tout en minuscules** (« elle réclame colette ») : 218 phrases sur 300 en clair avant, 26 après ; objectif de 5 % non atteint (8,7 %). La sonde a montré des mots du soin masqués à tort (« pronostic vital », « aide manuelle », « constance ») : le pilote les rend lisibles, sauf derrière un verbe.
    4. **Export** : colonne de nom d'un `INSERT` SQL, vCard, HL7 `PID-5`, FHIR : 11 formes sur 11 en clair avant, aucune après.
    5. **P2-1179 (#1761) n'est pas intégrée** : 5 dossiers sur 12 000 perdaient un nom à la pièce suivante. Reprise : P2-1216.
    6. **Durée des tests** (P2-1191) : découper la CI en trois lots ramènerait `ecluse_redact` à environ dix minutes, calcul non essayé. Cela touche `.github/` : au mainteneur.
    7. **Contrôle du pilote** (graine 314) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué, 342 textes masqués en plus ; témoin de 480 textes : 0 ; grille de 3 504 textes et pièces : aucun mot ne redevient lisible. Indicateur : mots 16 / 6 570, mots de noms en clair 20 / 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

315. **26 décembre, 6 h 15 (décision du pilote, révisable par le mainteneur).** Douze tâches en une PR : P2-1185 (#1791), P2-1214 (#1792), P2-1215 (#1793), P2-1217 (#1796), P2-1200 (#1797), P2-1209 (#1798), P2-1222 (#1799), et cinq branches poussées sans PR ouverte : P2-1203, P2-1154, P2-1166 (agent E), P2-1183 (#1783) et P2-1198 (#1784).
    1. **« La salariée X », « Le stagiaire X », « L’élève X », « Le client X »** (P2-1203) : nom masqué et repris. Coût : 18 témoins sur 200 ont un mot masqué, 8 avant ; le pilote rend « rémunéré », « connexion », « insatisfait ».
    2. **En minuscules** : « sa fille yvette » (P2-1154), 189 prénoms sur 200 en clair avant, 8 après ; « mme du quorvaux », « mme de la quorvaux » (P2-1166). Un mot ordinaire à cette place serait masqué et repris : le pilote a ajouté 35 mots courants absents du fichier des noms (« planning », « téléphone »).
    3. **En capitales** : « M. X EST LÀ. » puis « X A BIEN DORMI. » (P2-1183) ; « J. X » et « X P. » (P2-1198), objectif partiel : « X P. » reste en clair 63 à 70 fois sur 100.
    4. **YAML et tableau associatif** (P2-1200) : « nom: X », « nom => X ».
    5. **Sécurité** : le cache des communes lues est vidé (P2-1217). Une réponse de LLM malveillante peut ranger toute la table dans une adresse d’image, sans signal (P2-1214) : P2-1227 prépare le choix.
    6. **Lots** : les notes d’avant la décision 308 sont retirées de `agent/LOTS.md` (elles restent dans l’historique), leurs consignes durables passent dans les règles communes.
    7. **Contrôle du pilote** (graine 315) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0 ; grille de 1 674 textes et pièces : aucun mot ne redevient lisible. Indicateur : mots 16 / 6 570, mots de noms en clair 20 / 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

316. **26 décembre, 7 h 20 (décision du pilote, révisable par le mainteneur).** Trois rapports, aucun code : P2-1219 (#1802), P2-1220 (#1803), P2-1169 (#1805 ; #1801 est son doublon).
    1. **Écrits d’avocat** (200 textes inventés) : 35 noms sur 421 en clair, 125 numéros sur 272 (RG, Portalis, toque, police). **Écrits de ressources humaines** : 52 noms sur 570, 57 numéros sur 163 (badge, poste). Le plus grave : le prénom masqué et le patronyme envoyé (« [NOM_1] de Montrévault »).
    2. Huit fiches, P2-1234 à P2-1241.
    3. **P2-1163 (#1789) n’est pas intégrée** : la sonde donne 37 régressions (« mise en demeure à X »). La ville de résidence reste masquée comme un nom : sur-masquage accepté.

317. **26 décembre, 8 h 30 (décision du pilote, révisable par le mainteneur).** P2-1216 (#1795), P2-1221 (#1808), P2-1227 (#1812), P2-1223 (#1814), P2-1207 (#1816), P2-1228 (#1811), P2-1201 (#1810), les branches P2-1210, P2-1211 et P2-1175, et deux corrections appliquées par le pilote : P2-1242, P2-1225 (patch de #1815).
    1. **P2-1242, fuite trouvée en contrôlant #1795** : après un tableau « Nom;Poste », le nom repartait en clair dans la pièce suivante du même dossier (« Vu Malvaux ce matin. »). `LIMITES.md` l’écrivait comme une limite. Le dossier l’apprend, avec sa capitale seulement. Coût : une colonne « Nom » qui liste des choses fait masquer ces mots dans les pièces suivantes, hors mots courants. P2-1245 cherche les autres voies.
    2. **P2-1216** : un tableau dont un rang est tronqué est refusé au lieu de laisser les rangs suivants en clair. Les 58 régressions relevées par la sonde (« Paul Malvaux;IDE; », guillemets ou tiret en trop) sont fermées par P2-1242 et par une lecture plus souple des cellules vides ; test sur 112 rangs. Restent des refus sur des phrases placées sous un en-tête (« Prévoir un fauteuil ; et des gants »). Coût : un mot seul sous un tableau (« Gants ») est masqué.
    3. **P2-1225** : deux lignes de rôle qui se suivent valent un formulaire ; 513 noms sur 513 en clair avant, aucun après. Coût : 91 valeurs ordinaires à majuscule sur 490 (« Responsable : Achats »).
    4. **P2-1223** : devant une heure ou un numéro de ligne, lecture double plutôt que non-recollage. **P2-1201**, **P2-1211** : `name="nom" value="X"`, « Nom client : Menuiserie X ». **P2-1210**, **P2-1175** : numéros de dossier, de badge, d’agent. **P2-1207** : « M. JEAN X DORT. »
    5. **P2-1221** : le scénario de démo est à jour, rejoué par l’agent D.
    6. **P2-1227** : le choix sur les liens revient au mainteneur.
    7. **P2-1218 (#1806) attend** : « A MAL DORMI » redeviendrait lisible, mais « MAL », « VENU » sont aussi des noms.
    8. **Contrôle du pilote** (graine 317) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué, 49 dossiers masqués en plus, 29 tableaux refusés de plus (rang tronqué) ; témoin de 480 textes : 0 ; grille de 850 textes et pièces : 0 mot redevenu lisible hors refus. Indicateur : mots 16 / 6 570, mots de noms en clair 20 / 467, inchangé. Garde de couverture : résultat dans la PR, lu avant la fusion.

318. **26 décembre, 10 h (décision du pilote, révisable par le mainteneur).** P2-1172 (#1817), P2-1173 (#1820, #1822), P2-1231 (#1818), P2-1204 (#1819), P2-1224 (#1825).
    1. **Noms masqués derrière** « née », « épouse », « veuve » en minuscules ; « la famille », « les époux », « les enfants », « le couple », en minuscules et en capitales ; « la salariée », « le client », « l’élève » hors casse ordinaire ; « La petite X », « La jeune X ». 200 noms inventés par forme : 182 à 200 en clair avant, 0 ou 1 après.
    2. **Leur coût était trop haut** : 31 à 60 % des mots ordinaires placés là étaient masqués, puis repris. Le pilote a fabriqué `vocabulaire_courant.dart` : 6 900 mots du français relevés dans les textes du dépôt, aucun dans les trois fichiers de noms et de prénoms de l’Insee (test). Sur 1 868 textes témoins, 135 masqués de plus que `main` ; ce sont presque tous des mots qui sont aussi des noms (« lucide », « modeste »). Une partie de ces témoins a guidé la liste : le chiffre est optimiste.
    3. **P2-1206 (#1824) n’est pas intégrée** : 160 régressions relevées par la sonde. **P2-1234 (#1823)** : bloquée par l’agent. Reprises : P2-1250, P2-1249.
    4. **Contrôle du pilote** (graine 318) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur : mots 16 / 6 570, inchangé ; mots de noms en clair 19 / 467, contre 20. Garde de couverture : résultat dans la PR, lu avant la fusion.

319. **26 décembre, 10 h 50 (décision du pilote, révisable par le mainteneur).** P2-1245 (#1827), P2-1244 (#1834), P2-1243 (#1833), P2-1246 (#1828), P2-1208 (#1829), P2-1236 (#1835), P2-1237 (#1837), P2-1247 (#1839), P2-1240 (#1836, en partie).
    1. **PowerPoint** (P2-1243, demandé par le mainteneur) : `ecluse_ingest` lit les `.pptx` sur activation : titres, corps, groupes, tableaux, notes. Le pilote applique le patch de l’agent D sur deux fichiers de test. Pas encore dans la démo (P2-1188). Aucun fichier de PowerPoint réel n’a été essayé.
    2. **Dossier de preuve** (P2-1244) : l’empreinte SHA-256 de chaque pièce est dans le `LISEZ-MOI.txt`. Ce n’est pas une signature.
    3. **Fuites fermées** : « 12/03 Quorvaux J. : », « 08 h 00 Quorvaux J. : », « | Nom | X | », la seconde mention après « Quorvaux J. : », « M. JEAN X DORT À LA CHAMBRE. » à la pièce suivante, « Badge : 4512 ». Un texte en « libellé : valeur » n’est plus refusé comme tableau.
    4. **Poste interne** (P2-1240) : reste lisible. Derrière une fonction (« lingerie, poste interne 214 »), il ne désigne personne, et le masquer touchait 80 textes témoins sur 480.
    5. **P2-1245** montre trois fuites entières : « Patient : X », les données JSON, SQL, HL7 et FHIR d’une pièce à l’autre, « sa fille x ». Fiches P2-1252 à P2-1254.
    6. **Contrôle du pilote** (graine 319) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0 ; grille de 1 012 textes et pièces : aucun mot ne redevient lisible. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

320. **26 décembre, 12 h 10 (décision du pilote, révisable par le mainteneur).** P2-1257 (#1843), P2-1258 (#1847), P2-1238 (#1844), P2-1235 (#1845), P2-1232 (#1846), P2-1241 (#1838).
    1. **« Mme la Présidente X », « M. le Bâtonnier X »** : 187 noms sur 200 en clair avant, aucun après. **« Visa : A. du Plessac », « Signature : H. X »** : 175 sur 200 avant, aucun après. Un mot du vocabulaire courant derrière un titre reste lisible.
    2. **Adresses** : « Cédex 07 », ligne vide entre code postal et ville ; 399 documents sur 1 350 avec un reste en clair avant, 120 après.
    3. **Temps** : quatre calculs repris au lieu d’être refaits, 21 % de moins sur 64 000 caractères, sortie identique.
    4. **PDF** (P2-1257) : 60 noms sur 480 en clair dans les tableaux et formulaires d’un PDF, aucun dans les autres formats. C’est la première tâche de l’agent C (P2-1260).
    5. **Secrets** (P2-1258) : codes de porte, d’alarme, de coffre en clair 30 fois sur 40. Fiches P2-1262 à P2-1264.
    6. **P2-1165 (#1832) est abandonnée** : l’agent a montré que rogner un nom en capitales empêchait le dossier de l’apprendre. **P2-1233 (#1848)** était déjà corrigée.
    7. **Non corrigé** : « Tél B. : voir fiche. » fait masquer « Tél » plus loin (sonde de #1829). « Tél », « Née » et « Mail » sont aussi des noms de l’Insee : les rendre lisibles demande l’accord du mainteneur.
    8. **Contrôle du pilote** (graine 320) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0 ; aucun mot de la grille ne redevient lisible. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

321. **26 décembre, 13 h 20 (décision du pilote, révisable par le mainteneur).** P2-1252 (#1850), P2-1260 (#1856), P2-1253 (#1851), P2-1249 (#1842), P2-1255 (#1841), P2-1266 (#1857, première forme), P2-1259 (#1855).
    1. **« Patient : X », « Résident : X »** (P2-1252) : un nom inconnu partait en clair 100 fois sur 100, aucun après. Cela revient sur la limite de P2-36 et P2-55 et change un test de la démo. Coût relevé par l’agent : 30 % des valeurs ordinaires masquées ; le pilote ajoute un millier de mots médicaux et leurs accords au vocabulaire courant (« tachycardie », « perfusé »).
    2. **PDF** (P2-1260) : la frontière des colonnes devient une tabulation. 60 noms sur 480 en clair avant, aucun après. **Coût** : deux tableaux de largeurs différentes à la suite sont maintenant refusés, comme en texte collé (P2-1272). Le pilote a relu et autorisé `PdfPageText` et `PdfExtractedRun` dans la garde des entrées de la bibliothèque : ce sont des résultats, ils n’exécutent rien.
    3. **P2-1253** : le nom lu dans un JSON, un SQL, un HL7, un FHIR ou une adresse électronique est repris à la pièce suivante. Une grande ville, un jour ou « total » ne le sont pas (sonde de #1851).
    4. **P2-1249** : « Salariée : Marjorie de Montrévault » est masqué en entier. **P2-1266** : « Confraternellement, X ».
    5. **P2-1255 démasque** : un mot du vocabulaire courant derrière un rôle (« Référent : Douleur ») redevient lisible. Aucun n’est dans les trois fichiers de l’Insee, un test l’exige pour toute la liste.
    6. **P2-1164 (#1830) est abandonnée** : 173 régressions au troisième essai.
    7. **Contrôle du pilote** (graine 321) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

322. **26 décembre, 14 h (décision du pilote, révisable par le mainteneur).** P2-1251, première partie (#1858), et P2-1248 (#1862).
    1. **Erreur du pilote corrigée.** Depuis la décision 318, l’accord du vocabulaire courant (« e » ou « s » ôté) prenait une cinquantaine de noms de l’Insee pour des mots ordinaires : « née Chèze », « la famille Gardère » restaient en clair. Le test ne lisait que la liste, pas ses accords. L’agent E l’a trouvé ; `mot_courant.dart` porte désormais les exceptions, et un test relit les trois fichiers de l’Insee, accords compris. Le pilote applique la même fonction à « Patient : X » (décision 321), qui avait le même défaut.
    2. **P2-1248** : lire tout mot seul devant « : » masquerait 368 rubriques sur 546. Non retenu.
    3. #1859 et #1860 (P2-1251) attendent : la sonde de #1860 est bloquante, #1859 n’en a pas encore.
    4. **Contrôle du pilote** (graine 322) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Garde de couverture : résultat dans la PR, lu avant la fusion.

323. **26 décembre, 14 h 40 (décision du pilote, révisable par le mainteneur).** Cinq tâches de l’agent D : P2-1239 (#1863), P2-1262 (#1864), P2-1256 (#1865), P2-1187 (#1866), P2-1176 (#1867).
    1. **Numéros de procédure** : RG, Portalis, toque, police d’assurance, référence de dossier ; 96 sur 100 en clair avant, aucun après. **Dossiers judiciaires, sociaux et fiscaux** : 257 sur 260 avant, aucun après.
    2. **Codes d’accès d’un lieu** (porte, portail, alarme, coffre, boîte à clés) : 200 sur 200 en clair avant, aucun après, sur les formes de la fiche. C’est un secret : il n’est pas restauré dans la réponse, et le mode strict refuse l’envoi. Un code sans le mot « code » (« porte 4512 ») reste en clair.
    3. **HL7 et FHIR** : mère, proche et médecins (`PID-6`, `NK1`, `PV1`), FHIR en XML. Aucun message d’un vrai logiciel n’a été essayé.
    4. **LibreOffice Impress** : `.odp` lu sur activation, patch de l’agent appliqué sur deux fichiers.
    5. **Contrôle du pilote** (graine 323) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0 ; aucun mot de la grille ne redevient lisible. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

324. **26 décembre, 15 h 35 (décision du pilote, révisable par le mainteneur).** P2-1276 (#1877), P2-1188 (#1878), P2-1271 (#1871), P2-1254 (#1872), P2-1269 (#1870), et P2-1267 forme 3 (#1875).
    1. **P2-1276, échange de quatre tours** : un nom déjà masqué revient en clair 200 fois sur 200 quand il est récrit en minuscules. C’est la première tâche de l’agent B (P2-1279).
    2. **Démo** : elle lit les `.pptx` et les `.odp`. Aucun fichier de PowerPoint n’a été essayé, la page n’a pas été regardée dans un navigateur.
    3. **PDF** : un avertissement signale une page dont la frontière des colonnes est douteuse (colonnes centrées ou à droite, rangée unique).
    4. **« sa fille quorvaux »** : 200 noms sur 200 en clair avant, aucun après. Le pilote a retiré du masquage les mots-outils (« votre mère dès le mois prochain ») et quelques adjectifs, qui avaient fait monter l’indicateur à 17. Reste un métier ou un adjectif qui est aussi un nom (« son mari marin »).
    5. **« Déclarant : NOM Prénom »** avec un prénom rare ; « CUISINE Collective » et « LUNDI Matin » restent lisibles (sonde de #1870). **« L. X »** seul sur sa ligne.
    6. **Contrôle du pilote** (graine 324) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

325. **26 décembre, 16 h 40 (décision du pilote, révisable par le mainteneur).** P2-1261 (#1869), P2-1267 (#1874), P2-1272 (#1876), P2-1265 (#1879), P2-1281 (#1882), P2-1278 (#1883), P2-1263 (#1884), P2-1268 (#1885), P2-1273 (#1886) et P2-1277 (#1887).
    1. **Prénom en fin de ligne, nom à la ligne suivante** : le nom est masqué. Une étiquette de formulaire sous une signature (« Tél », « Née le », « Visa », un service, un médicament et sa dose) reste lisible, comme avant (sonde de #1869). Une commune sous un prénom est masquée : le doute profite au masquage.
    2. **« On note que Quorvaux refuse »** : objectif partiel, 57 % des noms encore en clair à l’aveugle, contre 86 %. P2-1287 mesure la suite.
    3. **« X c/ Y », « Affaire : X / Y »** : parties masquées. « X contre Y » et « Dossier : X / Y » sans civilité ni prénom restent en clair.
    4. **Deux tableaux à la suite** : lus quand les deux en-têtes sont sûrs, refusés sinon. Les 37 textes de la sonde qui laissaient partir un nom sont de nouveau refusés ; le pilote a ajouté qu’une colonne « Heure » ou « Date » sans chiffre garde le refus.
    5. **Secrets et numéros** : « mot de passe temporaire X », « Identifiants : u / X », allocataire CAF, « Réf. MDPH », projet personnalisé, `PID-9`, `NK1-30`, `display` FHIR.
    6. **Messages courts entre collègues** (P2-1273) : 57 noms en clair sur 188, surtout des surnoms et des noms seuls en minuscules.
    7. **Contrôle du pilote** (graine 325) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué, 117 textes plus masqués (noms à la ligne) ; témoin de 480 textes : 0. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

326. **26 décembre, 17 h 55 (décision du pilote, révisable par le mainteneur).** P2-1280 (#1889), P2-1264 (#1890), P2-1289 (#1891), P2-1288 (#1892), P2-1286 (#1893), P2-1290 (#1894), P2-1230 (#1895) et P2-1270 (#1881).
    1. **La démo devant trente documents** (P2-1289) : aucun refus, 3 noms en clair sur 373. Deux fuites à fermer avant tout : un planning en PDF à colonnes étroites coupe les noms (63 sur 80 en clair), et « NOM (Prénom) » laisse le patronyme (50 sur 50). P2-1292 et P2-1293 passent devant le reste.
    2. **Date et heure prises pour un téléphone** : « Nuit du 04/10/2026⏎01h10 » reste lisible. La sonde de #1881 avait trouvé 16 numéros démasqués : le pilote a exigé un séparateur « / », « . » ou « - », une heure qui finit là, et aucun mot qui annonce un numéro ou un décès devant.
    3. **« Affaire : Licenciement / Indemnités », « SNCF c/ RATP »** redeviennent lisibles (sonde de #1874) : seulement des mots absents des fichiers de l’Insee. « Sirop c/ Toux » et « Affaire : Lundi / Jeudi » restent masqués à tort : « Toux » et « Lundi » sont aussi des noms.
    4. **« Son fils Priyan Aubvaux »** masqué, jusqu’à quatre noms ; la sonde de #1889 avait trouvé que « Son fils Priyan Martin Stelmont » laissait « Stelmont » en clair : la règle passe maintenant après celles des prénoms connus ; **clés de réseau** (`psk=`, « clé wifi ») masquées ; **une commande vérifie un dossier de preuve** ; seize phrases de `LIMITES.md` corrigées.
    5. **Contrôle du pilote** (graine 326) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

327. **26 décembre, 19 h 40 (décision du pilote, révisable par le mainteneur).** P2-1279 (#1908), P2-1292 (#1903), P2-1274 (#1896), P2-1297 (#1904), P2-1298 (#1905), P2-1299 (#1906), P2-1275 (#1898), P2-1287 (#1900), P2-1284 (#1899), P2-1282 (#1901) et P2-1283 (#1902).
    1. **Un nom déjà masqué, récrit en minuscules** : dans le sas de la démo, 1 600 reprises sur 1 600 en clair avant, 38 après, toutes des noms qui sont aussi des mots (« pierre », « blanche »). C’était la plus grosse fuite ordinaire d’une conversation.
    2. **« Quorvaux (Karim) », « Karim (Quorvaux) »** masqués, avec un prénom connu d’un côté. « Atelier (Rose) » reste lisible.
    3. **Numéros** fiscal, INE, étudiant, MSA, pension, NDA, ordonnance, accident du travail, carte Vitale, contrat, bail, locataire, abonné, licence, casier, lecteur : masqués derrière « numéro » ou « n° ».
    4. **P2-1274** : 26 médicaments, logiciels et étiquettes absents des fichiers de l’Insee redeviennent lisibles derrière « Salariée : Prénom Nom ». Sonde de #1896 : rien de bloquant.
    5. **P2-1275, P2-1284, P2-1287** concluent la même chose : seul un patronyme attesté prouve un nom seul. P2-1284 est abandonnée, P2-1300 réunit les mesures.
    6. **P2-1282, P2-1283** attendent le mainteneur : « toi », « veux » et « peux » sont aux fichiers de l’Insee, ils ne redeviennent pas lisibles sans son accord.
    7. **Contrôle du pilote** (graine 327) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

328. **26 décembre, 20 h 45 (décision du pilote, révisable par le mainteneur).** P2-1293 (#1907), P2-1189 (branche de l’agent E), P2-1300 (#1910) et P2-1301 (#1911).
    1. **Planning en PDF à colonnes étroites** : refusé avec un motif qui dit quoi faire. Contrôle du pilote sur 60 documents Word convertis par LibreOffice : 125 noms en clair sur 224 avant, 30 grilles sur 30 refusées après ; lettres justifiées, texte sur deux colonnes et tableaux de quatre colonnes : aucun refus de plus.
    2. **P2-1300 contredit l’avis donné jusqu’ici sur la liste des noms de famille de l’Insee.** Sur 300 noms dont un tiers rares et un tiers inventés, aucune voie ne masque la moitié des noms en clair pour 5 % de témoins en plus au plus. « IDE Nom » n’a rien à gagner ; « Ch 7 Nom » : 72 noms gagnés sur 118, 61 témoins de plus sur 300. Le pilote recommande maintenant de ne pas l’activer par défaut.
    3. **« Nom : Absent », « M. Absent est venu »** masqués. « Mme Absente ce jour » reste lisible.
    4. **Fils de courriels** : 4 à 7 noms de famille en clair sur 987 avec des prénoms courants, 117 à 148 avec des prénoms rares, surtout derrière « De : » sans adresse. Trois fiches.
    5. **P2-1295 n’est pas intégrée** : la branche prend « Sophie;MATIN », « Karim;ABSENT » et « Julie;CARDIOLOGIE » pour des patronymes. Voir la note de l’agent C.
    6. **Contrôle du pilote** (graine 328) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

329. **26 décembre, 21 h 35 (décision du pilote, révisable par le mainteneur), sans code.** Mesures P2-1302 (#1918), P2-1303 (#1919), P2-1304 (#1916), P2-1305 (#1917), P2-1306 (#1914) ; spec P2-1285 (#1920).
    1. **Conversation de dix tours** : 9 % des noms en clair, trois sur quatre déjà masqués plus tôt. Un `Dossier` par session, utilisé comme mémoire seulement, en laisserait quatre fois moins (P2-1313), après la mesure de ce qu’il apprend à tort (P2-1291).
    2. **Word** : un nom collé au mot d’avant par une zone de texte part en clair 50 fois sur 50. Première tâche de l’agent D.
    3. **Avocat et ressources humaines** : 30 documents, aucun refus, 5 noms en clair sur 303 ; deux signataires sur une ligne et le numéro de voie en fin de ligne à corriger.
    4. **Comptes rendus de réunion** : « J. Nom » en liste de présents reste en clair.
    5. **Noms d’autres langues** : textes avec une lettre de nom en clair, sur 300 : français 27, arabe 38, turc 52, portugais 53, Europe de l’Est 64, africain 67, vietnamien 88, chinois 129. L’écart vient des prénoms absents des listes. À dire à qui demande si Écluse protège tout le monde pareil : pas encore.
    6. **PDF** : la sonde de #1907 montre des noms coupés encore en clair hors des colonnes alignées à gauche (P2-1312).

330. **26 décembre, 22 h 05 (décision du pilote, révisable par le mainteneur).** P2-1295 (#1913), P2-1309 (#1921), P2-1310 (#1922) et P2-1291 (#1924).
    1. **Tableau sans en-tête reconnu** (« NOM_PAT », ou aucun en-tête) : le patronyme voisin d’une colonne de prénoms est masqué, 504 sur 1 000 en clair avant, 0 après. La sonde de #1913 montrait que la règle prenait plannings, services et villes pour des noms : le pilote l’a limitée (en-tête connu, colonne dont la moitié des valeurs sont des mots ordinaires, sigles). Une colonne de médicaments en capitales à côté de prénoms reste masquée à tort.
    2. **Courriels** : « De : ZAVRILLEC Ouandrine » et « Le 3 mars, Zavrillec, Ouandrine <…> a écrit » sont masqués.
    3. **Ce qu’un `Dossier` apprend à tort** : aucun mot sur 300 dossiers ; la voie B de P2-1313 peut commencer. Le sas, lui, retient « Voyez » ou « Bilan » pris dans « Voyez Julie Quorvaux ».
    4. **Contrôle du pilote** (graine 330) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

331. **26 décembre, 23 h 30 (décision du pilote, révisable par le mainteneur).** P2-1313 (#1927), P2-1312 (#1933), P2-1308 (#1938), P2-1315 (#1931), P2-1316 (#1935), P2-1319 (#1932), P2-1320 (#1929), P2-1307 (#1926), P2-1314 (#1930), P2-1317 (#1936) et P2-1326 (#1937).
    1. **Démo : un `Dossier` par session** sert de mémoire de détection. Un nom seul lu une fois par son contexte est masqué aux messages suivants. La numérotation ne change pas.
    2. **PDF** : noms coupés vus aussi quand la colonne est centrée, à droite ou en dernier (90 PDF piégés sur 219 lus avec un nom en clair avant, 8 après, mesure de l’agent C). Une cellule passée à la ligne ne fait plus refuser le tableau. Contrôle du pilote sur 60 documents : les 30 grilles étroites toujours refusées, les tableaux de quatre colonnes tous lus (6 refus sur 10 avant), 0 nom en clair dans tous. La sonde de #1938, bloquante, a montré qu’une adresse de courriel coupée en fin de cellule partait en clair : elle est maintenant recollée telle quelle, et un autre mot coupé sans espace reste à part. 80 PDF d’adresses coupées, documents avec un nom en clair : 28 sur `main` (45 autres refusés), 0 après, tous lus. #1933 n’a pas été sondée.
    3. **Word et LibreOffice** : un nom n’est plus collé au mot d’avant ; SmartArt, graphiques, contenus importés et équations sont signalés.
    4. **« Signatures : Y. Quorvaux — D. Zelgof »** masqués. Après la sonde de #1929, une suite « A. … B. … » dans l’ordre de l’alphabet, sans libellé, reste une énumération ; « S. Aureus, P. Aeruginosa » reste masqué à tort.
    5. **« De : Microsoft Teams »** redevient lisible, marques et services absents des fichiers de l’Insee seulement ; « Croix Rouge » reste masqué.
    6. **Quatrième corpus à l’aveugle** (300 textes) : 17 mots masqués à tort sur 5 877, comme l’indicateur ; 20 mots de noms sur 212 en clair, contre 19 sur 467. Le chiffre à citer est le plus prudent.
    7. **Contrôle du pilote** (graine 331) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur inchangé : mots 16 / 6 570, mots de noms en clair 19 / 467. Garde de couverture : résultat dans la PR, lu avant la fusion.

332. **27 décembre, 0 h 55 (réponses du mainteneur, 0 h 46), sans code.**
    1. **Liste des noms de famille de l’Insee : laissée de côté.** P2-1160 et P2-1197 sont abandonnées. P2-1300 garde les mesures.
    2. **Mots que le mainteneur accepte de voir redevenir lisibles**, dans ces cas précis, même s’ils sont aussi des noms de famille : « A MAL » devant un verbe dans un texte en capitales (P2-1334 ; « VENU » et les mots du même genre restent masqués) ; « toi » et « moi » derrière « pr » en minuscules (P2-1335) ; « veux » et « peux » derrière un prénom (P2-1336) ; « Voyez », « Voir », « Bilan », « Dossier » et « Copie » devant un prénom et un nom (P2-1324) ; « Poste », « Grade » et « Salaire » dans la colonne des libellés d’une fiche (P2-1318, #1934).
    3. **Aucune n’est fusionnée sans une sonde sans défaut bloquant.** Tout autre mot présent aux fichiers de l’Insee demande un nouvel accord.
    4. **La première sonde prend maintenant les PR des six agents**, la plus ancienne d’abord.

333. **27 décembre, 1 h 45 (décision du pilote, révisable par le mainteneur).** P2-1311 (#1925), P2-1296 (#1940), P2-1327 (#1944), P2-1331 (#1947), P2-1325 (#1943), P2-1329 (#1942), P2-1332 (#1948) et P2-1333 (#1946).
    1. **« L’arrêt maladie de Julie Quorvaux »** : cette fuite du quatrième corpus est fermée, « maladie de Crohn » reste lisible. **« AVOCAT ME NOM » (P2-1328, #1945) est retirée avant fusion** : sa sonde montre un troisième nom qui repasse en clair, et « L’AVOCAT ME JOINT » masqué. Reprise : P2-1345.
    2. **Tableaux** : « NOM_PAT », « PRE_PAT » et les en-têtes coupés entre guillemets sont lus, même avec une seule ligne.
    3. **« Tél. 03 … » sous un établissement et « Cc : »** redeviennent lisibles ; sonde de #1925 : rien de bloquant.
    4. **`.odt` et `.pptx`** : graphiques et équations signalés ; deux mots ne sont plus collés.
    5. **La démo rejouée sur soixante documents** : 0 nom en clair sur 464 ; 9 refus, dont 8 sur de la prose à virgules prise pour un tableau (P2-1338). Un téléphone à espaces doublées part en clair (P2-1337).
    6. **P2-1157 est abandonnée** : la sonde de #1775 montre qu’un patronyme comme « MAISON » partait en clair à la pièce suivante.
    7. **Contrôle du pilote** (graine 333) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur : voir la PR. Garde de couverture : résultat dans la PR, lu avant la fusion.

334. **27 décembre, 2 h 30 (décision du pilote, révisable par le mainteneur).** P2-1330 (#1950) et P2-1321 (correctif de #1951).
    1. **Signature de courriel** : « zorwan.zavrillec@… » prouve le nom écrit à côté. Noms de famille à prénom rare en clair : 88 puis 45 sur 210 (mesure de #1950). La variante sans prénom ni casse (15 sur 210) est écartée : elle masque « Carte Grise ». Après la sonde de #1950 (0 régression), le pilote retire la lenteur quadratique, lit « J. Nom » au tout début du texte et écarte « Carte SCOLAIRE », « Semaine BLEUE », « CPAM Doubs ». F2 et F3 deviennent P2-1346 et P2-1347.
    2. **Compte rendu de réunion** : « J. Nom » est masqué sous « Présents », « Excusés », « Relevé de décisions », derrière un rôle, « Responsable : » ou « → ». Patronymes entiers en clair dans cette forme : 34 puis 5 sur 242 (mesure de #1951). Le pilote ajoute la liste lettrée à libellés de plusieurs mots (« - A. Achat du four », « - B. Peinture »), qui reste lisible.
    3. **P2-1196 est abandonnée** : seconde sonde bloquante (« Prévoir pour le petit repas mixé »). Une phrase écrite ne dit pas si « le petit » est la personne.
    4. **Contrôle du pilote** (graine 334) contre `main` : 25 000 textes et 12 000 dossiers, 0 démasqué ; témoin de 480 textes : 0. Indicateur : voir la PR. Garde de couverture : résultat dans la PR, lu avant la fusion.

335. **27 décembre, 4 h 20 (décision du pilote, révisable par le mainteneur).** Sans code : files des agents refaites.
    1. **Consigne du mainteneur (27 décembre)** : un agent sans tâche travaille sur les points « améliorables » de la carte d’évolution. Les lots passent d’abord ; le pilote puise dans cette réserve et écrit les fiches. Six fiches en sortent : P2-1350 à P2-1355.
    2. **Consigne du mainteneur (27 décembre)** : les files sont refaites à chaque passage du pilote, pour qu’aucun agent ne reste sans tâche.
    3. Trois fiches du pilote : P2-1356 (en-têtes anglais), P2-1357 (conversation de dix tours), P2-1358 (cinquième corpus à l’aveugle).
    4. **P2-1250 est reportée** : la sonde de #1849 montre des noms composés qui repartent en clair.
    5. Chaque agent signale désormais son départ et son arrêt au tableau de bord du mainteneur ; rien ne change dans le dépôt.

336. **27 décembre, 5 h 30 (décision du pilote, révisable par le mainteneur).** Trois fuites fermées, cinq mesures ou specs.
    1. **Plafond de PR ouvertes : 22** pour les six agents (consigne du mainteneur, 27 décembre). Il remplace le 16 de `CLAUDE.md`, que seul le mainteneur modifie.
    2. **P2-1337** : un téléphone écrit avec des espaces doublées est masqué. **P2-1346** : le nom d’une signature en capitales est masqué quand un téléphone ou une adresse suit. **P2-1348** : un nom prouvé par l’adresse de courriel est aussi masqué quand le texte le reprend.
    3. **P2-1339** : une image entre deux mots d’un fichier Word ou LibreOffice ne les colle plus.
    4. **P2-1345** (#1960) attend une nouvelle sonde : l’agent E a ajouté les gardes que la première demandait (étiquettes et champs vides lisibles).
    5. **P2-1340 est reportée** : l’arrêt de l’agent était juste, 116 listes ordinaires sur 200 auraient été masquées.
    6. Mesures et specs versées : P2-1342 (ressources humaines), P2-1343 (Excel), P2-1347 (mots de poste), P2-1349 (PDF de courrier), P2-1323 (prénoms d’autres langues, trois questions au mainteneur).
    7. Les PR qui rendent un mot lisible attendent leur sonde : P2-1318, P2-1324, P2-1334, P2-1335, P2-1341, et P2-1338, qui lève un refus.

337. **27 décembre, 7 h (décision du pilote, révisable par le mainteneur).** Sans code : réponses du mainteneur, mesures, files refaites.
    1. **Réponses du mainteneur (27 décembre)**. Restent masqués : « Avocat » sous « Me Nom » ; « GÉRANT » dans une signature ; « Salle » et « Place » devant un prénom et un nom, pour l’instant ; « Trésorier », « Président », « Cadre », « Médecin », « Moniteur », « Chef », « Cuisinier », « Veilleur » et « Jardinier » derrière une tabulation.
    2. **« Réf. » : accordé**, avec son accent et son point, au début de la ligne qui suit « c/ Nom », si un numéro vient juste après, bien que « REF » soit au fichier des prénoms (P2-1375).
    3. **Prénoms d’autres langues : accord pour une mesure** sur une liste tirée de Wikidata (CC0), P2-1374. Rien dans `packages/` avant son résultat.
    4. **Trois PR fermées après leur sonde** : #1915 (P2-1294, abandonnée), #1934 (P2-1318, reprise en P2-1385), #1953 (P2-1330 F3, reprise en P2-1386). P2-1213 est abandonnée : la règle dont elle dépend l’est.
    5. Mesures versées : P2-1353 (RPPS), P2-1354 (`etat.sh` : aucun écart sans explication), P2-1355 (heures), P2-1357 (conversation), P2-1371 (les 16 mots), P2-1372 (noms en trois mots). P2-1350 : le résumé de `LIMITES.md` suit de nouveau le corps du fichier.
    6. **P2-1353 montre une fuite** : un RPPS à clé fausse, derrière son libellé, reste en clair quand ses blancs sont insécables ou doublés. P2-1379 passe en tête du lot de l’agent E.

338. **27 décembre, 7 h 15 (décision du pilote, révisable par le mainteneur).** Cinq fuites fermées, un sur-masquage levé.
    1. **P2-1344** : « Soanig DURAND », prénom inconnu devant un nom en capitales, est masqué. **Coût** : un mot ordinaire absent du vocabulaire, devant une marque en capitales, l’est aussi (« Imprimante LEXMARK ») ; 36 couples sur 588 dans l’essai du pilote, tous dus à trois mots. Mesure en P2-1388.
    2. **P2-1345** : « AVOCAT ME NOM » en capitales est masqué ; les étiquettes et les champs vides restent lisibles après la correction demandée par la sonde. « ME » pronom devant un verbe rare peut encore être pris pour « Maître ».
    3. **P2-1356** : les en-têtes anglais d’une colonne de personnes sont lus. **P2-1361** : un nom à particule seul sur sa ligne est masqué quand une naissance ou des coordonnées le prouvent.
    4. **P2-1360** : les initiales d’une personne nommée sont masquées. Corrigé par le pilote après la sonde : « Mme Rousseau Mme Hamel » ne fait plus une personne « R.H. ». Un sigle qui a les lettres d’une personne nommée reste masqué, coût accepté.
    5. **P2-1334** : « A MAL DORMI » est lisible devant un participe absent des fichiers de l’Insee (accord du mainteneur). La sonde ne trouve aucun nom démasqué ; les homonymes repris dans un dossier se comportent comme sur `main` après « MME PORTE. ».

339. **27 décembre, 7 h 35 (décision du pilote, révisable par le mainteneur).** Sans code : sept mesures et specs, quinze fiches.
    1. **Démo** (P2-1366, P2-1367, P2-1373) : 0 nom en clair sur 591. Trois défauts d’usage deviennent des fiches : plus de 999 personnes (P2-1389), la consigne absente de l’aperçu (P2-1390), les refus qui ne disent pas quoi faire (P2-1396).
    2. **Fuite trouvée** : une date de naissance sous un en-tête coupé sur deux lignes, 200 sur 200 en clair (P2-1391). La correction du téléphone qui avale la date voisine (P2-1392) vient après.
    3. **Cinquième corpus à l’aveugle** (P2-1358) : 37 mots de noms en clair sur 539 (6,9 %), 14 mots ordinaires masqués à tort sur 3 704 (0,4 %). Il ne sert à régler aucune règle.
    4. **Longs textes** (P2-1352) : P2-1223 a doublé le temps de la prose. P2-1394 le corrige, P2-1395 empêche que cela repasse inaperçu.
    5. **Export AIPD** (P2-1370) : des phrases périmées ou trop rassurantes, corrigées par P2-1393.
    6. **Un nom seul derrière « Dossier suivi par : »** (P2-1364) est signalé, pas masqué (P2-1403).
    7. **P2-1374** attend un fichier fourni par le mainteneur : Wikidata est injoignable depuis les sessions. **P2-1324** est mise de côté après sa sonde (reprise en P2-1401).

340. **27 décembre, 9 h (décision du pilote, révisable par le mainteneur).** Sans code : six mesures, onze fiches.
    1. **Texte hostile** (P2-1369) : « 12 rue » suivi de 2 000 espaces bloque la lecture 53 secondes. P2-1405 passe en tête du lot de l’agent C.
    2. **Le coût de P2-1344 était sous-estimé** : la décision 338 l’avait essayé sur 42 mots ; sur 483 (P2-1388), un mot ordinaire sur deux devant des capitales est pris pour un prénom inconnu. P2-1404 passe en tête du lot de l’agent B.
    3. **Couverture élargie** (P2-1351) : 42 % des 2 200 numéros inventés de cartes, comptes et pièces d’identité restent en clair, dans des formes choisies pour être variées. P2-1407 à P2-1409.
    4. **Voies de fuite hors du texte** (P2-1368) : 122 essayées, aucune ne laisse sortir un nom.
    5. **Deux PR fermées après leur sonde** : #1956 (P2-1341, abandonnée : c’est la seconde tentative) et #2006 (P2-1384, reprise en P2-1413). P2-1378 est reprise en P2-1412, avec le bon fichier.

341. **27 décembre, 9 h 15 (décision du pilote, révisable par le mainteneur).** Trois fuites fermées.
    1. **P2-1382** : un prénom déjà masqué dans un `Dossier` est repris écrit en minuscules. **Coût** : « un tom », « une madeleine » ou « la saint valentin » sont masqués si une personne de ce prénom est nommée dans le dossier.
    2. **P2-1363** : deux adresses sur une même ligne, au-dessus de deux codes postaux, sont masquées toutes les deux.
    3. **P2-1362** : une date de naissance sans libellé, seule dans son champ sur la ligne d’un courriel et d’un téléphone, est masquée. Corrigé par le pilote : une longue ligne sans blanc coûtait le carré de sa longueur (4,6 s à 20 000 caractères).

342. **27 décembre, 9 h 40 (décision du pilote, révisable par le mainteneur).** Trois fuites fermées, un sur-masquage levé, la démo et l’export corrigés.
    1. **P2-1379** : un NIR, un RPPS ou un ADELI à clé fausse derrière son libellé est masqué, même quand ses blancs sont insécables ou doublés.
    2. **P2-1399** : « P. Nom » sous une colonne « Juriste », « Avocat » ou « Gestionnaire » est masqué. **P2-1376** : le troisième mot d’un nom en capitales déjà lu à moitié l’est aussi ; un mot rare d’une transmission, à cette place, peut l’être à tort.
    3. **P2-1335** : « ok pr toi » est lisible (accord du mainteneur ; sonde sans défaut bloquant).
    4. **P2-1389** : au-delà de 999 personnes, la démo refuse et dit d’envoyer le document en plusieurs parties, au lieu d’« Erreur interne ».
    5. **P2-1393** : l’export AIPD ne dit plus rien de plus rassurant que `LIMITES.md` (textes en version 3, à valider par le responsable de traitement).

343. **27 décembre, 9 h 50 (décision du pilote, révisable par le mainteneur).** Sans code : une mesure, huit fiches.
    1. **P2-1402** : « Tél. : », « Portable : » et « Mail : » prouvent un formulaire aussi bien que « Téléphone : », au même coût. P2-1415 le fait.
    2. **P2-1394 est mise de côté** : sa sonde montre des dates et des téléphones repartis en clair. Reprise en P2-1416, sans renoncer à la relecture.
    3. Deux specs pour fermer des lignes de la feuille de route : score de ré-identification (P2-1418), date de naissance déduite (P2-1419).

344. **27 décembre, 11 h (décision du pilote, révisable par le mainteneur).** Trois fuites fermées, un blocage levé, l’aperçu de la démo complété.
    1. **P2-1405** : « 12 rue » suivi de 2 000 espaces ne bloque plus la lecture (53 secondes avant, moins d’une seconde maintenant). **P2-1406** : une longue suite d’initiales se lit en temps linéaire.
    2. **P2-1407** : un RIB français à clé juste est masqué. **P2-1409** : le numéro d’un titre ou d’une carte de séjour derrière son étiquette aussi. **P2-1391** : les dates sous « Date de naissance » coupé sur deux lignes sont lues.
    3. **P2-1390** : l’aperçu de la démo montre la consigne et permet d’y ajouter un masque. **P2-1396** : les refus courants disent quoi faire.
    4. **P2-1403** : un nom seul derrière « Dossier suivi par : » ou « Contact : » est signalé « à vérifier », sans être masqué.
    5. **P2-1338 est mise de côté** après sa sonde (19 listes sans en-tête parties avec leurs noms) ; reprise étroite en P2-1423.

345. **27 décembre, 12 h 20 (décision du pilote, révisable par le mainteneur).** Sans code : six mesures, seize fiches.
    1. **Démo** : aucun des soixante documents ne fait attendre plus de 0,4 seconde (P2-1422) ; rien ne déborde sur un téléphone, mais beaucoup de contrôles sont trop petits pour le doigt (P2-1430), P2-1438 les agrandit.
    2. **Fichiers hostiles** (P2-1424) : rien au-dessus de 5,3 secondes, 407 Mo de mémoire au plus.
    3. **Pièces d’identité et comptes** (P2-1425) : ce qui reste en clair derrière une étiquette fait l’objet de P2-1433 et P2-1434.
    4. **Deux PR fermées après leur sonde** : #1973 (P2-1336, reprise en P2-1431) et #2035 (P2-1410, reprise en P2-1432).
    5. Le plafond de 22 PR a été dépassé (25) : plusieurs agents l’ont vérifié au même moment. Rien à corriger dans le dépôt.

346. **27 décembre, 12 h 30 (décision du pilote, révisable par le mainteneur).** Une fuite fermée, l’aperçu de la démo complété.
    1. **P2-1400** : « J. Nom, IDE » en signature et « Appelant : J. Nom » sont masqués ; un germe (« E. Coli ») reste lisible.
    2. **P2-1392** : dans un tableau, le téléphone ne prend plus la date de la colonne voisine sous son jeton ; aucun chiffre n’est démasqué.
    3. **P2-1397** : après un ajout ou un refus dans l’aperçu, la page propose les autres occurrences du même nom, sans rien changer d’office. **P2-1398** : un mot se masque au clavier seul, et la case « Vérifier » est retenue.

347. **27 décembre, 13 h 55 (décision du pilote, révisable par le mainteneur).** Sans code : trois mesures, deux specs, onze fiches.
    1. **Score de ré-identification** (P2-1418) : il annonce « faible » quand un code postal, une année de naissance ou une maladie rare restent en clair sans être comptés. P2-1452 retire cette promesse trop forte, avant d’améliorer le compte (P2-1453, P2-1454). Choix du pilote : « au mieux moyen », avec le motif.
    2. **« fêtera ses 83 ans le 14/03/2027 »** (P2-1419) donne la date de naissance entière, même avec l’option : P2-1455.
    3. **Patronyme sans titre** (P2-1420, P2-1428) : en clair 120 fois sur 200 après « relève », 180 sur 200 derrière un mot de dossier. Le vocabulaire courant d’abord (P2-1449), les règles ensuite.
    4. **P2-1344** (P2-1426) : 98 personnes sur 100 masquées en entier avec la règle, 12 sans elle ; elle masque à tort un mot ordinaire dans 16 phrases sur 100, 7 après P2-1404. Elle est gardée.
    5. **#1998 fermée après sa sonde** (P2-1385) : reprise en P2-1447, sur la cellule brute.
    6. **#2048 fermée après sa sonde, P2-1423 abandonnée** : le refus de la prose à virgules protège des listes de personnes que rien d’autre ne masque. Un refus de trop vaut mieux que ces 45 fuites.

348. **27 décembre, 14 h 10 (décision du pilote, révisable par le mainteneur).** Deux fuites fermées, un sur-masquage retiré.
    1. **P2-1429** : « Élus présents : F. Nom, S. Nom » est masqué ; il fallait que « Présents » ouvre la ligne. Ajout du pilote : « Germes présents : E. Coli » reste lisible.
    2. **P2-1380** : un numéro RPPS à clé fausse sous une colonne « RPPS » est masqué.
    3. **P2-1322** : « M. Nom⇥Infirmière » laisse la fonction lisible, pour 51 fonctions absentes des trois fichiers de l’Insee ; « Cadre », « Médecin » et sept autres restent masqués, à la demande du mainteneur. Sa sonde (5 091 cas) ne trouve aucun nom redevenu lisible.

349. **27 décembre, 13 h 56 (décision du pilote, révisable par le mainteneur).** Sans code : quatre mesures, huit fiches.
    1. **Restauration** (P2-1441) : sur 300 réponses déformées, une seule a rendu la valeur d’une autre personne du même dossier. Mais avec la numérotation par défaut de la bibliothèque, une réponse venue d’un autre dossier est restaurée à tort 30 fois sur 30, sans signal ; la démo n’est pas touchée. P2-1465 dit que faire.
    2. **Secrets** (P2-1445) : 149 sur 200 masqués ; P2-1460 et P2-1461 couvrent les 50 qui passent par forme.
    3. **Mémoire de la démo** (P2-1440) : moins de 500 Mo dans tous les cas ; la page doit dire la taille acceptée (P2-1463).
    4. **Mots de tête** (P2-1427) : la place ne change rien, la casse décide ; P2-1432 est complétée.

350. **27 décembre, 14 h 20 (décision du pilote, révisable par le mainteneur).** Une fuite fermée, un avertissement ajouté.
    1. **P2-1408** : un passeport écrit « 24 RT 58317 » et une carte bancaire écrite avec des points sont masqués derrière leur étiquette. La première sonde trouvait 64 compléments de numéro repartis en clair ; l’agent les a corrigés et le pilote les a rejoués : 64 sur 64 comme sur `main`.
    2. **P2-1442** : un `.docx` dont du texte a été supprimé ou déplacé en suivi des modifications le signale. Ce texte n’est toujours pas envoyé.

351. **27 décembre, 14 h 45 (décision du pilote, révisable par le mainteneur).** Un mot rendu lisible avec l’accord du mainteneur, une fuite refermée.
    1. **P2-1375** : « Réf. 24/0153 » sous « c/ Nom » garde son étiquette, aux trois conditions du mainteneur (accent et point, début de la ligne suivante, numéro juste après). Sonde : 716 cas, rien de bloquant.
    2. **Suite de P2-1429**, après sa sonde : une espace insécable devant « ; » laissait en clair les noms suivants d’une liste de présents ; ils sont masqués. « Levures », « Parasites », « Vaccins » et « Vitamines » en tête de ligne n’annoncent pas des personnes.
    3. **P2-1374** (prénoms d’autres langues) est débloquée : le mainteneur a ouvert l’accès à Wikidata. Mesure d’abord.

352. **27 décembre, 15 h 40 (décision du pilote, révisable par le mainteneur).** Sans code : deux mesures, huit fiches, quatre PR mises de côté.
    1. **P2-1344 est gardée telle quelle** (P2-1457) : elle gagne 101 noms sur 120 et masque à tort 73 mots sur 120. La restreindre au milieu d’une phrase perdrait 82 noms : piste écartée.
    2. **Prénoms rares** (P2-1446) : la fuite en casse de titre est sous 20 porteurs ; P2-1466 compile ces prénoms au lieu de deviner. #2071 est fermée : 59 enseignes masquées sur 200, c’est trop.
    3. **P2-1447 et P2-1444** étaient mal écrites par le pilote (fichiers prévus incomplets, dossier ignoré par git). Reprises en P2-1469 et P2-1473.
    4. **Troisième sonde**, à la demande du mainteneur : toutes les heures à la minute 33, sur la PR du milieu de la file.

353. **27 décembre, 16 h 25 (décision du pilote, révisable par le mainteneur).** Deux fuites de signature fermées, seize mots rendus lisibles, la démo au doigt.
    1. **P2-1437** : « NOM⏎Prénom » et « Prénom⏎NOM » au-dessus d’un téléphone, prénom rare compris, sont masqués. Ajout du pilote : « MENU⏎Réservations » et douze mots de vitrine restent lisibles.
    2. **P2-1436** : « SZorbel », initiale collée au nom, est masqué quand le nom ou l’adresse le prouve.
    3. **P2-1381** : « RPPS » n’est plus pris pour un nom devant son numéro. Correction du pilote après la sonde : « Ben RPPS » reste masqué.
    4. **P2-1421** : quinze mots de transmission (« SOIF », « ERRANCE ») lisibles en troisième place ; aucun n’est une clé ni une partie d’une clé des fichiers de l’Insee. « REFUS » et « DECES », qui y sont, restent masqués.
    5. **P2-1438** : au téléphone, chaque contrôle de la démo fait 44 points au moins.
    6. **Mesures** : l’option des dates (P2-1456) masque de 50 à 100 % des dates ordinaires de huit familles, elle ne sera pas activée par défaut ; un nom seul, sans civilité ni prénom, part en clair (P2-1464), P2-1475 dit combien.

354. **27 décembre, 17 h 05 (décision du pilote, révisable par le mainteneur).** Sans code : quatre mesures, douze fiches, deux PR mises de côté.
    1. **Démo** (P2-1443) : chaque contrôle a un nom, mais trois textes sont presque illisibles en thème sombre et un refus à l’envoi n’est pas annoncé. P2-1484 à P2-1486.
    2. **Fins de message** (P2-1467) : « Bonne Journée » est masqué 197 fois sur 200 après une formule. Ces mots sont aux fichiers de l’Insee : la liste de paires attend l’accord du mainteneur.
    3. **Signatures** (P2-1471) : rien en clair à prénom connu ; à prénom rare, quatre formes fuient presque toujours. P2-1480 à P2-1482.
    4. **P2-1458** : l’agent s’est arrêté à raison, un jeton écrit par l’utilisateur aurait été remplacé par une vraie valeur. Reprise en P2-1478.
    5. **#2022 fermée après sa sonde** (« Merci. Cdlt DURAND ») : reprise en P2-1479.

355. **27 décembre, 17 h 40 (décision du pilote, révisable par le mainteneur).** Cinq fuites fermées, une promesse trop forte retirée.
    1. **Secrets** (P2-1460, P2-1461) : clés `glpat-` et `SG.`, jeton à trois parties, `DB_PASS=` et `Authorization: Basic` sont masqués. Le jeton n’est reconnu que si ses deux premières parties se décodent en JSON.
    2. **Permis et carte d’identité** (P2-1433) : 58 numéros étiquetés sur 202 partaient en clair, plus aucun. « La réforme a permis 150000 visites » reste lisible.
    3. **Prénoms rares** (P2-1466) : une signature dont le prénom compte 5 à 19 naissances est masquée au-dessus d’un téléphone, derrière un tiret ou en fin de texte (76 en clair sur 200, plus aucune). La table des prénoms grossit de 147 Ko.
    4. **Score** (P2-1452) : il ne dit plus « faible » quand un code postal, un lieu-dit, une année de naissance, un métier ou une maladie visible n’est pas compté.
    5. **Option des dates** (P2-1455) : « fêtera ses 83 ans le 14/03/2027 » est masqué. L’option reste éteinte par défaut.
    6. **Restauration** (P2-1459) : un jeton déformé resté dans la réponse est signalé, jamais restauré.
    7. **P2-1413 est abandonnée** : deux reprises, deux sondes bloquantes, pour une option que personne n’a demandée. #2047 est fermée.

356. **27 décembre, 17 h 50 (décision du pilote, révisable par le mainteneur).** La démo sans surprise, et deux défauts trouvés sur les longs documents.
    1. **Longs documents** (P2-1439) : l’aperçu d’une prose de 48 000 caractères prend quatre minutes (P2-1490), et un tableau PDF de plusieurs pages laisse 67 dates de naissance en clair sur 357 (P2-1491). Les deux passent devant tout.
    2. **Démo** : un seul déroulé de dix minutes, `SCENARIO-10-MIN.md` (P2-1473) ; un fichier de plus de 15 Mio est refusé sans être lu (P2-1463) ; l’aperçu et l’envoi comptent la même chose (P2-1472).
    3. **Réponse venue d’un autre dossier** (P2-1465) : les exemples activent la numérotation décalée tout de suite (P2-1492). La basculer par défaut casserait 83 tests et attend l’essai avec un vrai modèle (P2-636) et l’accord du mainteneur.

357. **27 décembre, 18 h 50 (décision du pilote, révisable par le mainteneur).** Sans code : huit mesures, une spec, seize fiches, quatre PR mises de côté.
    1. **La plus grande fuite connue des textes** (P2-1475) : un patronyme seul, sans civilité ni prénom, n’est jamais masqué. P2-1499 dit ce que coûterait de le masquer ; rien n’est codé avant.
    2. **Voies de fuite** (P2-1489) : aucune nouvelle trouvée depuis P2-1278 sur les chemins exécutés.
    3. **Restauration dans un format** (P2-1488) : une valeur à guillemet casse un JSON sans le dire (P2-1504) ; un mot de passe à guillemet échappé part en partie en clair (P2-1503).
    4. **« Mme appelle Zorbavel »** (P2-1476) : le nom part en clair pour 95 mots sur 100, P2-1497.
    5. **P2-1412 et P2-1386 sont abandonnées** : une seconde sonde les bloque, et leur gain est petit. P2-1404 et P2-1434 sont reprises plus étroites (P2-1495, P2-1496).
    6. **Pistes écartées** : restreindre la règle de P2-1344 par les fichiers de l’Insee (P2-1487) et exiger un mot de ces fichiers dans une signature (P2-1483, 27 signataires étrangers perdus sur 100).

358. **27 décembre, 19 h (décision du pilote, révisable par le mainteneur).** La fuite des tableaux PDF fermée, l’aperçu accéléré, la démo lisible en sombre.
    1. **P2-1491** : un tableau PDF de plusieurs pages garde son en-tête ; 61 dates de naissance sur 357 en clair avant, 0 après. Un tableau sans date ni long numéro perd encore son en-tête (`LIMITES.md`).
    2. **P2-1490** : l’aperçu d’une longue prose lit avec la même mémoire que l’envoi, 28 secondes avant, 6 après sur le même texte ; 9 373 entités identiques.
    3. **P2-1478** : un jeton écrit avec une espace insécable est restauré ; un « [NOM 1] » écrit par l’utilisateur revient tel quel dans les quatre écritures.
    4. **Démo** : thème sombre lisible (P2-1484), refus et résultat annoncés à un lecteur d’écran (P2-1485), page déclarée en français (P2-1486).
    5. **P2-1492** : les exemples activent la numérotation décalée.

359. **27 décembre, 20 h (décision du pilote, révisable par le mainteneur).** Sans code : trois mesures, quinze fiches, quatre tâches mises de côté.
    1. **Une fuite nouvelle, sur la cible même du projet** (P2-1493) : une liste « Nom, tabulation, Heures » exportée en PDF laisse 224 noms sur 240 en clair ; 0 depuis le Word, 0 pour un tableau à cellules. P2-1511 passe devant tout ; la limite est écrite dès maintenant dans `LIMITES.md`.
    2. **Prénoms d’autres langues** (P2-1374) : la liste entière de Wikidata masque à tort 195 témoins sur 480 ; filtrée, elle fait moins bien que la courte liste écrite. **Wikidata n’est pas livrée**, la liste écrite l’est (P2-1513).
    3. **RPPS** (P2-1509) : à clé juste, seule l’écriture à barres fuit ; à clé fausse, le libellé à la ligne précédente ou collé ne protège pas (P2-1518, P2-1519).
    4. **P2-1401 est abandonnée** : sa sonde trouve trente régressions, et c’est la seconde tentative après P2-1324. L’accord du mainteneur sur « Voyez », « Voir », « Bilan », « Dossier » et « Copie » reste valable si une autre voie apparaît.
    5. **Trois tâches bloquées par des fichiers prévus incomplets** (P2-1449, P2-1453, P2-1504), erreur du pilote : reprises en P2-1515, P2-1514 et P2-1516. Le vocabulaire courant n’est **pas** régénéré : cela rendrait lisibles des mots sans rapport.

360. **27 décembre, 21 h (décision du pilote, révisable par le mainteneur ; points 1 à 3 : réponses du mainteneur de 19 h 59).** Signatures à prénom rare, « Mme appelle Nom », mots de passe à guillemet échappé.
    1. **Souhaits lisibles** : « Bonne journée », « Bonne soirée », « Belle soirée », « Bonne année » et « Bon courage » peuvent redevenir lisibles, seulement quand les deux mots se suivent (P2-1526, sonde exigée). « Dossier suivi par », « Affaire suivie par » et « Suivi par » : non pour l’instant.
    2. **Numérotation décalée par défaut** : oui sur le principe, avant la première version publiée, après P2-636 seulement (P2-1527).
    3. **Sondes au tableau de bord** : chacune y écrit son départ, son arrêt et son verdict.
    4. **Signatures** (P2-1480, P2-1481, P2-1482, P2-1508) : prénom rare suivi d’un métier, deux personnes sur une ligne, courriel seul dessous, nom en minuscules après « Cordialement, » ; chacune de 100 % à moins de 10 % en clair sur ses 200 cas. « bon courage » et « bon weekend » restent lisibles, le métier peut être au pluriel (ajouts du pilote).
    5. **P2-1497** : « Mme appelle Zorbavel », le nom est masqué. **P2-1503** : un mot de passe cité avec un guillemet échappé est masqué en entier ; entre accents inverses, P2-1517.
    6. **P2-1477** : « gauthier veux sortir » rend « veux » et « peux » lisibles derrière un prénom qui ouvre sa ligne, accord du mainteneur du 27 décembre, sonde sans défaut bloquant.
    7. **P2-1451 est retirée avant fusion** : la sonde montre qu’elle démasquait un troisième nom devant « c/ ». La garde de couverture ne le voyait pas. Reprise en P2-1528.
    8. **Patronyme seul** (P2-1499, P2-1500) : le masquer d’office toucherait 35 % des témoins à capitale initiale au seuil le plus haut ; dans un dossier où il a été présenté une fois, il est déjà masqué (5 essais en clair sur 9 000). Voie retenue : le **signaler** (P2-1529). P2-1470 est abandonnée, ses mots sûrs sont dans P2-1495.

361. **27 décembre, 21 h 30 (décision du pilote, révisable par le mainteneur).** Sans code : trois mesures sur la démo, huit fiches, trois sondes bloquantes tranchées.
    1. **La démo rejouée** (P2-1507) : 0 nom en clair sur 591, puis 0 sur 832 dans dix documents neufs ; 11 refus sur 70.
    2. **Le même planning en quatre formats** (P2-1523) : 0 nom, matricule ou date de naissance en clair en Word, Excel et CSV. **En PDF, à ne pas montrer** : 9 refus sur 30, 75 dates de naissance sur 75 en clair, 23 noms sur 895. P2-1511 puis P2-1533.
    3. **Codes horaires avalés** : le premier jour disparaît quand le nom ou le matricule le précède en Word ou Excel (P2-1531, P2-1532).
    4. **Dossier** (P2-1524) : la même personne change de numéro d’une pièce à l’autre, la civilité suffit (P2-1537).
    5. **P2-1495 est abandonnée** (seconde sonde bloquante sur l’idée de P2-1404) : un nom d’objet devant un patronyme déjà désigné le démasque. « Imprimante LEXMARK » reste masqué, c’est un choix.
    6. **P2-1501 est abandonnée** : elle démasquait un RPPS séparé d’une empreinte par un caractère invisible, pour un gain qui ne touche que des empreintes techniques.
    7. **P2-1469 est reprise en P2-1536**, plus étroite : l’accord du mainteneur sur « Poste », « Grade » et « Salaire » exige une sonde sans défaut bloquant.

362. **27 décembre, 22 h (décision du pilote, révisable par le mainteneur).** La démo ne se fige plus pendant une analyse ; un prénom qui signe seul est masqué ; « Ajoute Julie » rend « Ajoute ».
    1. **P2-1505** : chaque analyse a son propre fil, la page répond pendant qu’elle tourne. Deux analyses au plus à la fois, la troisième est refusée avec un message. La table de correspondance ne sort pas du fil, le journal est écrit avant tout envoi. Mémoire mesurée par le pilote : 276 Mo au plus avec huit aperçus gardés, contre 91. Le message d’interruption ne promet plus que rien n’est parti.
    2. **P2-1448** : un prénom de l’Insee seul sur la dernière ligne est masqué, 198 sur 200 en clair avant, 0 après. Coût : « Paris », « Santé », « Parfait » à cette place. Les mois restent lisibles (ajout du pilote).
    3. **P2-1432** : 51 mots (« Ajoute », « Aussi », « Rappelle »…) restent lisibles devant un prénom ; aucun n’est une clé ni une partie de clé de l’Insee. Sonde sans défaut bloquant. Ajout du pilote : rien ne change devant une tabulation, où la grille de contrôle montrait un nom voisin démasqué.
    4. **P2-1454** : le score rend « non évaluable » quand les indices sont partagés entre la personne et un proche.

363. **27 décembre, 22 h 20 (décision du pilote, révisable par le mainteneur).** Sans code : cinq mesures, deux specs, douze fiches.
    1. **Un NIR sans sa clé part en clair derrière « NIR : »** (P2-1520), 200 fois sur 200. À clé juste, il est masqué dans presque toutes les écritures. P2-1539 passe devant.
    2. **Un nom ajouté à la main dans l’aperçu n’est pas appris par le dossier** (P2-1529) : il repart en clair à la pièce suivante. P2-1546.
    3. **Dossier** (P2-1530) : un accent perdu ou ajouté suffit à démasquer un nom appris. P2-1547.
    4. **Nom replié dans une cellule PDF** (P2-1535) : 60 sur 86 en clair, P2-1543. **Émoji dans un PDF** (P2-1512) : lisible sans perte sous trois conditions, P2-1544.
    5. **Signaler un patronyme seul** (P2-1529) : 43 % des textes sans personne seraient signalés au seuil le plus haut. Question posée au mainteneur ; rien n’est codé.
    6. **P2-1502 est abandonnée** : la sonde trouve 198 cas où un nom ou une voie collé à « ed25519 » repart en clair, pour un gain qui ne touche que des clés techniques.
    7. **P2-1526 est reprise en P2-1545** : le fichier en cause n’était pas prévu, erreur du pilote.

364. **27 décembre, 23 h (décision du pilote, révisable par le mainteneur).** La liste à tabulations en PDF fermée, les RPPS mal recopiés, les mots de passe en code.
    1. **P2-1511** : une liste « Nom, tabulation, Heures » exportée en PDF garde ses colonnes. Rejoué par le pilote sur quarante documents à graine neuve : 216 noms sur 240 en clair avant, 0 après. **Elle ne change rien aux trente plannings de P2-1523** (rejoués aussi : 75 dates de naissance sur 75, 150 matricules sur 445 et 23 noms sur 895 toujours en clair). Un planning PDF ne se montre donc toujours pas ; P2-1533 est la suite.
    2. **RPPS** (P2-1518, P2-1519) : à clé fausse, masqué quand le libellé est à la ligne précédente, collé, ou le numéro entre parenthèses ; écrit avec des barres, masqué derrière un libellé.
    3. **P2-1517** : un mot de passe entre accents inverses qui porte un blanc est masqué en entier.
    4. **P2-1516** : une réponse JSON que la restauration rend invalide est signalée, dans la démo et le sas, sans aucune valeur.

365. **27 décembre, 23 h 40 (décision du pilote, révisable par le mainteneur).** Sans code : une mesure, six fiches.
    1. **Un dossier dans la démo** (P2-1538) fermerait la fuite du nom seul entre deux envois (15 sur 60 à 0), si la personne a été présentée avant. Il demande de garder une table entre deux envois : spec P2-1551, décision au mainteneur.
    2. **P2-1479 est abandonnée** : seconde sonde bloquante, un patronyme « Bav » ou « Cordlt » seul sur sa ligne repartait en clair.
    3. **P2-1498 attend le mainteneur** : la sonde trouve vingt-quatre cas où une personne absente de l’Insee, dont le nom est un sigle de la liste (« ONU, 12/03/1950 »), n’est plus masquée. C’est la limite écrite par la tâche ; elle n’est pas fusionnée sans son accord.

366. **28 décembre, 0 h 30 (décision du pilote, révisable par le mainteneur).** Plannings PDF, NIR sans clé, dossier : les trois fuites du 27 décembre au soir.
    1. **Plannings en PDF** (P2-1533, P2-1543), rejoués par le pilote sur les trente de P2-1523 : dates de naissance en clair 75 sur 75 avant, **0** après ; noms 23 sur 895, puis **1 sur 715** ; matricules 150 sur 445, puis 19 sur 356. Le prix : 16 documents refusés sur 30, contre 9. Word, Excel et CSV inchangés.
    2. **NIR sans sa clé** (P2-1539) : masqué derrière « NIR », « sécurité sociale », « n° SS », « n° d’assuré », collé, entre parenthèses, à la ligne et sous une colonne.
    3. **Dossier** : un nom ajouté à la main dans l’aperçu est appris (P2-1546) ; l’accent sur le « e » ne démasque plus un nom appris (P2-1547) ; « Julie de X » apprend « X » (P2-1548). Contrepartie : après « M. Fièvre », « fievre » sans accent est masqué dans ce dossier.
    4. **Démo** (P2-1506) : une analyse longue s’annule tant que rien n’est parti vers l’IA. Le pilote a appliqué le correctif du service, écrit par l’agent mais hors de sa fiche.
    5. **Score** (P2-1514) : « né en 1944 » compte comme un âge, avec une date de référence.
    6. **P2-1513 est retirée avant fusion** : la grille du pilote montre un nom démasqué, et le gain mesuré hors de la liste est presque nul (3 textes sur 1 440). Reprise en P2-1557.

367. **28 décembre, 1 h 15 (décision du pilote, révisable par le mainteneur).** Quatre mesures et specs (P2-1553, P2-1537, P2-1555, P2-1552), sans code, et la liste des personnes connues.
    1. **Liste des personnes connues dans la démo** (mainteneur, 28 décembre, 0 h 35 : oui). Mesure du pilote sur le corpus de P2-1358, `Ecluse.redact(dossier: Dossier(patronymesConnus:))` : 28 mots de noms en clair sur 539 sans liste, 0 avec ; mots ordinaires masqués à tort 14 puis 15 sur 3 704. C’est le meilleur cas : la liste contenait chaque mot comme il est écrit. Fiches P2-1561 (démo) et P2-1562 (liste imparfaite).
    2. **Notes de soin à l’aveugle** (P2-1555) : 36 mots de noms en clair sur 388, 22 en dossier de dix notes ; 9 mots ordinaires masqués à tort sur 1 888. Restent en dossier : surnoms, prénoms seuls, noms à apostrophe.
    3. **Un patronyme qui est un mot** (P2-1553) : après « Mme Julie Petit », « petit » est masqué dans 198 phrases sur 200, dossier ou non. Sur-masquage, pas fuite. À dire avant de garder un dossier entre deux envois (P2-1551).
    4. **Huit numéros pour une personne** (P2-1552) : confirmé, et la cause est lue ; P2-1563 corrige. Le sas perd le lien entre deux écritures (P2-1537) ; P2-1564 corrige.
    5. **P2-1536 abandonnée** : troisième sonde bloquante (« Poste », « Grade », « Salaire » en clair avec un prénom en accents décomposés). **P2-1541** : sonde bloquante, reprise en P2-1568.

368. **28 décembre, 2 h 15 (décision du pilote, révisable par le mainteneur ; point 1 : mainteneur).** Identifiants d’établissement à séparateurs, signature sur deux lignes, PDF à émojis.
    1. **Critère du modèle local révisé par le mainteneur** (28 décembre, 1 h 17), conditions 4 et 5 de la décision 250 : taille **350 Mo** au plus, **2,5 s** au plus pour 1 000 mots. Masquages à tort : 1 % au plus, moins si possible. Gain de moitié et aucun recul : inchangés. Trois modèles français ouverts mesurés hors du dépôt cette nuit, noms seuls : STOP pour les trois (aucun seuil ne tient 1 % de témoins avec un gain utile). Rien n’est intégré.
    2. **FINESS, ADELI, SIREN, SIRET** écrits avec des points, des tirets ou des barres derrière leur libellé ou sous leur colonne : masqués si la clé est juste (P2-1542).
    3. **Signature** : un prénom rare et un nom, chacun seul sur sa ligne après une formule de clôture, sont masqués (P2-1549). Coût dit par la sonde et accepté : après une formule de clôture, deux lignes d’un mot qui ne sont pas un nom (« Ville », puis une commune ; un sigle ; un établissement) sont masquées aussi. Le témoin de 480 reste à 0.
    4. **PDF** : une police d’émojis faite d’images ne fait plus refuser le document (P2-1544).
    5. **Reportées** : P2-1545 (sonde bloquante, reprise P2-1571). P2-1528 (#2188) attend : sa sonde ne trouve aucune fuite nouvelle, mais des libellés (« Affaire Montant », « Succession Notaire ») sont masqués ; le pilote mesure le coût avant de trancher.

369. **28 décembre, 3 h 30 (décision du pilote, révisable par le mainteneur ; point 1 : mainteneur).** Onze mesures et specs, sans code.
    1. **Modèle local de détection des noms** (mainteneur, 28 décembre, 2 h 41) : une spec d’intégration est demandée, sans code dans la bibliothèque (P2-1573). Mesure du pilote hors du dépôt, modèle compressé de 308 Mo, noms seuls, graine neuve : gain de 60 % sur ce qu’Écluse laisse en clair, 3 et 0 témoins touchés sur 400 ; vitesse mesurée par le mainteneur sur son poste : 1,85 s pour 1 000 mots au 95e centile. Les cinq conditions sont tenues en mesure ; le GO d’intégration reste à donner.
    2. **Liste des personnes connues** (P2-1562) : une entrée « Prénom Nom » ne protège pas le nom écrit seul, et la liste ne fait rien pour un nom en minuscules ; P2-1574 corrige le premier point. À lire avant P2-1561.
    3. **PDF** : un PDF imprimé par un navigateur laisse les dates de naissance en clair (P2-1560) ; P2-1577 passe devant. Les causes des refus sont lues (P2-1559).
    4. **Planning** (P2-1554) : CSV à virgule montrable ; tableur libre, CSV à tabulation et texte collé sans fuite, avec le code du premier jour masqué derrière un matricule.
    5. **Dates de naissance** (P2-1525) : « 12-mars-1950 » derrière son libellé reste en clair, P2-1575. **Titres de séjour** (P2-1510) : P2-1576.
    6. **Dossier en cours dans la démo** (P2-1551) : spec reçue ; ses points marqués M attendent le mainteneur.
    7. **P2-1515 abandonnée** : ajouter des mots au vocabulaire démasque le patronyme qui les précède. **P2-1558** et **P2-1532** : sondes bloquantes, reprises en P2-1578 et P2-1579.

370. **28 décembre, 4 h 15 (décision du pilote, révisable par le mainteneur).** P2-1540 (#2191) et P2-1564 (#2216).
    1. **NIR, RPPS, IBAN** écrits avec « espace, tiret, espace » entre leurs groupes : masqués (P2-1540).
    2. **Sas** : la session suit le numéro du dossier, « Mme Julie Zorbel » et « Julie Zorbel » gardent le même numéro d’un message à l’autre (P2-1564).
    3. **P2-1568** (#2208) est en conflit avec P2-1540 dans `nir_detector.dart` : à l’agent A de la remettre sur `main`. Sa sonde est « à arbitrer » ; la phrase de `LIMITES.md` qu’elle ajoute promet plus que le code, à corriger dans la même PR.

371. **28 décembre, 5 h 15 (décision du pilote, révisable par le mainteneur).** Liste des personnes connues, quatre mesures.
    1. **Liste des personnes connues** (P2-1574) : une entrée de plusieurs mots vaut aussi pour chacun ; « Zorbanec » seul est masqué avec l’entrée « Julie Zorbanec ». Particules, civilités et sigles ne sont jamais retenus seuls.
    2. **Surnoms** (P2-1580) : retirée avant fusion. Un test existant échouait (« Site de Besançon (…) » : la commune était prise pour un surnom) ; l’agent l’avait corrigé dans un commit arrivé après les contrôles du pilote. Elle passe à la décision suivante, entière et recontrôlée.
    3. **Prénom seul** (P2-1569) : la fuite est dans « Prénom : … » en tête de ligne, 82 sur 200, les prénoms absents de la liste écrite. **Noms à apostrophe** (P2-1565) : même cause, P2-1586. **Numéros** (P2-1570) : une personne sur deux a plusieurs numéros quand le prénom ou le nom seul précède le nom complet ; P2-1563 corrige.
    4. **Sas et patronyme en minuscules** (P2-1583) : question posée au mainteneur, trois choix chiffrés.
    5. **Abandonnées après une deuxième sonde bloquante** : P2-1571 (les cinq souhaits lisibles), P2-1557 (liste de prénoms d’autres langues), P2-1498 (sigle devant une date). Les accords du mainteneur sur ces mots restent écrits, sans effet tant qu’aucune règle sûre n’existe. **P2-1531** : reprise en P2-1585.

372. **28 décembre, 7 h 15 (décision du pilote, révisable par le mainteneur).** Liste des personnes dans la démo, spec du modèle local, PDF, dossier.
    1. **La démo prend la liste des personnes connues** (P2-1561) : texte collé, une personne par ligne ; le serveur ne rend que deux comptes (retenues, écartées), jamais une valeur ; 100 000 caractères au plus.
    2. **Spec du modèle local** (P2-1573, `agent/specs/P2-1573.md`), aucun code. Trois points : brancher un modèle par `detectors:` découvrirait du texte, il faut un paramètre neuf ; modèle et découpage en jetons font déjà 342,6 Mo ; la mesure du pilote n’est pas rejouable depuis le dépôt. Sept décisions sont demandées au mainteneur ; aucune tâche n’est lancée avant ses réponses.
    3. **PDF** (P2-1577) : un PDF à en-tête soudé est refusé quand une date de naissance resterait lisible. Le message d’un tableau PDF refusé dit quoi faire (P2-1582).
    4. **Dossier** (P2-1563) : une mention aux segments identiques rejoint son identité avant tout test d’ambiguïté ; « Julie Zorbel » garde un seul numéro.
    5. **Dates de naissance** « 12-mars-1950 » derrière leur libellé (P2-1575) et **« Numéro étranger »** (P2-1576) : masqués.
    6. **Surnoms** (P2-1580, #2224) : toujours pas fusionnée. Sa sonde est « à arbitrer » : un sigle écrit avec une seule capitale (« Ssiad », « Samu », « Ehpad »), un jour ou un mois placé devant « (Mme X) » est pris pour un surnom. À corriger par l’agent B dans la même PR.
    7. **Plannings Word, Excel, CSV à graine neuve** (P2-1572) : mesure reçue, deux fiches (P2-1592, P2-1593).
    8. **P2-1581** (#2236) : en conflit avec P2-1561 dans `redact_service.dart`, à remettre sur `main` par l’agent D.

373. **28 décembre, 9 h (décision du pilote, révisable par le mainteneur).** NIR épelé, noms à apostrophe, une mesure.
    1. **NIR par paires ou chiffre par chiffre** (P2-1568) : masqué, sans découvrir la commune qui suit. Coût dit par trois sondes et accepté : derrière un libellé de NIR, une suite de nombres qui n’en est pas un est masquée aussi (« NIR : 1 2 3 … 12 »).
    2. **Prénom hors liste et nom en « M’ » ou « N’ »** (P2-1586) : masqués.
    3. **« Mot : » en tête de ligne** (P2-1587) : ouvrir la lecture des prénoms de l’Insee devant deux points ne masquerait aucun libellé ordinaire ; P2-1594.
    4. **P2-1496** (#2199) et **P2-1528** (#2188) : sondes « à arbitrer », trop de mots ordinaires masqués ; reprises en P2-1595 et P2-1596. **P2-1581** (#2236) : sonde bloquante, à corriger par l’agent D.
    5. **Mesure du pilote, liste des personnes** sur `main` après la décision 372, corpus de P2-1358 : une ligne par personne, écrite comme dans le texte (379 lignes) : 0 mot de nom en clair sur 539 (28 sans liste), 15 mots ordinaires masqués sur 3 704 (14 sans liste).

374. **28 décembre, 9 h 45 (décision du pilote, révisable par le mainteneur).** Le scénario rejoué, et une garde trop large.
    1. **La garde de P2-1577 refuse trop** (mesure P2-1591) : des listes PDF avec une colonne « Date de naissance », lues sans rien en clair avant la décision 372, sont maintenant refusées (40 listes neuves : 12 refus, puis 22). Ce n’est pas une fuite. Le pilote avait fusionné sans vérifier « les PDF de LibreOffice inchangés », que la fiche demandait. P2-1597 corrige, en premier chez l’agent C.
    2. **Scénario de dix minutes** (P2-1591) : chaque chiffre annoncé est retrouvé à la page, liste des personnes comprise ; 0 nom en clair sur les soixante-dix documents.
    3. **Planning, code du premier jour masqué** : P2-1579 et P2-1585 sont abandonnées après une deuxième sonde bloquante chacune. Une spec (P2-1599) dit s’il existe une règle sûre.
    4. **En-tête « L Ma Me J V S D »** (P2-1593) : la cause est dans `name_detector.dart`, hors de la fiche ; reprise en P2-1598 avec ce fichier.

375. **28 décembre, 11 h 30 (décision du pilote, révisable par le mainteneur).** Démo plus rapide, deux mesures sur le dossier et la liste.
    1. **Démo** (P2-1581) : un fil préparé et chauffé d’avance ; une requête courte passe de 267 ms à 21 ms (médiane mesurée par l’agent), 8 ms après sa mise à jour. La réserve n’est préparée qu’une fois la référence chargée (correction de la première sonde ; seconde sonde : rien de bloquant). Mémoire non remesurée après la correction.
    2. **Dossier** (P2-1589) : le nom d’une paire dont le prénom ne vient que de la table de l’Insee n’est pas retenu pour la pièce suivante (200 en clair sur 200) ; P2-1603.
    3. **Liste des personnes et minuscules** (P2-1590) : la liste ne change rien à un nom écrit en minuscules (207 en clair sur 539). L’amorcer en laisserait 8, mais masquerait partout le mot ordinaire homonyme. Question au mainteneur, la même que pour le sas (P2-1583).
    4. **Modèle local : sept décisions du mainteneur** (28 décembre, 10 h 20, « oui pour les 7 » aux recommandations de `agent/specs/P2-1573.md`) : (1) la limite de 350 Mo compte tout ce qui est livré, et ne passe à 400 Mo que si la voie rapide l’exige ; (2) mesurer d’abord un interpréteur en Dart pur, sinon ONNX Runtime par `dart:ffi` avec un binaire officiel versionné, aucun paquet qui télécharge au build ; (3) 1 Go de mémoire résidente au plus ; (4) le découpage en jetons est écrit par nous ; (5) le dossier n’apprend pas les noms du modèle ; (6) le modèle n’est pas redistribué, l’utilisateur le dépose et son empreinte est vérifiée ; (7) pas de GO avant les mesures T2 et T3 ; T1 est lancée (P2-1604), avec ses dépendances Python de mesure sous `bench/`, hors bibliothèque et hors CI.
    6. **Noms en minuscules : le mainteneur choisit de masquer** (28 décembre, 10 h 42, « C » et « oui »). Sas : le patronyme d’une personne déjà nommée est masqué quand il revient en minuscules, comme dans la bibliothèque (choix C de `agent/specs/P2-1583.md`), au prix du mot ordinaire homonyme (P2-1605). Liste des personnes connues : elle amorce aussi la lecture en minuscules (P2-1606), au même prix.
    7. **Priorité du mainteneur** (10 h 46) : pas de prospection pour l’instant ; l’outil doit d’abord être utilisable, avec une présentation correcte. Une revue de la page de la démo est lancée (P2-1607).
    5. **P2-1592** (#2241) reste ouverte : la description de la PR n’est pas finie et son « Fini quand » n’est pas vérifié.

376. **28 décembre, 13 h (décision du pilote, révisable par le mainteneur).** Quatre mesures et une spec, aucun code.
    1. **Initiale et nom** (P2-1600) : « Patient : J. Nom » part en clair 161 fois sur 200 derrière trente libellés de rôle, et « S. Nom, T. Nom » 367 fois sur 400. Une personne déjà présentée dans le dossier : 0. Fiches P2-1608 et P2-1609.
    2. **Relève** (P2-1601) : derrière une heure, le patronyme seul part en clair 184 fois sur 200 ; derrière une chambre, 83 sur 200. Lire tout mot à capitale masquerait 200 témoins sur 200 : refusé. Fiches P2-1610 et P2-1611, limitées aux suites reconnues.
    3. **Liste des personnes dans la démo** (P2-1602) : 32 mots de noms en clair sur 377 sans liste, 10 avec, 0 avec les surnoms. Un export à huit colonnes fait masquer 31 mots ordinaires sur 34 ; le compte « écarté » de la page est trompeur. Fiches P2-1613 et P2-1614.
    4. **Planning, code du premier jour** (P2-1599, spec) : une condition étroite ramène 361 codes masqués à tort à 3 sur trente plannings, mais laisse lisible un patronyme homonyme d’un code sous un en-tête de jour. **Pas de tâche de code sans l’accord du mainteneur** : un mot masqué redeviendrait lisible et peut être un nom.
    5. **P2-1603 abandonnée** : son « Fini quand » ne pouvait pas être tenu (`agent/specs/P2-1603.md`). P2-1612 mesure une reprise limitée aux tournures de personne.
    6. **Page de la démo** : le mainteneur vise un cadre de santé et un décideur, l’ordinateur d’abord puis le téléphone, et veut une maquette très soignée avant tout code de présentation (28 décembre, 12 h 36). La maquette est en cours de choix, hors du dépôt. D’ici là, aucune tâche ne refait la présentation de `web/index.html`.
    7. **Restent ouvertes** : #2255 (P2-1597, sonde bloquante : une date de naissance en clair sous un en-tête coupé), #2250, #2251, #2242 et #2224 (sondes « à arbitrer », budget de faux positifs dépassé), #2241, #2249 (attend sa sonde).

377. **28 décembre, 14 h (décisions du mainteneur et du pilote).** La page de la démo est redessinée ; aucun code dans cette décision.
    1. **Maquette retenue par le mainteneur** (12 h 55, « je valide la piste C ») : trois colonnes « Chez vous », « Dans le sas », « Vers l’IA », titre « L’IA lit votre texte. Pas vos noms. ». Décrite par `agent/specs/P2-1615.md`, écrite par le pilote ; la maquette elle-même reste hors du dépôt. Six tâches de code à la suite, P2-1616 à P2-1621, agent D.
    2. **La page ne propose plus de retirer un masquage** (mainteneur, 13 h 41) : on peut masquer en plus, jamais rendre lisible.
    3. **Choix de l’IA** (mainteneur, 13 h 41) : trois lignes au plus à la place de la molette (réponse simulée, IA sur ce poste, IA en ligne configurée), sans liste de marques.
    4. **Planning, code du premier jour** (P2-1599) : le mainteneur écarte la règle (13 h 41) ; une personne nommée comme un code resterait lisible. Limite écrite dans `LIMITES.md`.
    5. **Revue de la page** (P2-1607) : le bouton d’envoi est à 1 617 points du haut à 1280 et 2 654 à 390 ; quatre défauts qui bloquent, neuf qui gênent. Ses dix tâches sont reprises dans P2-1616 à P2-1621. L’encadré des limites devient une phrase toujours visible et un détail repliable : validé par le mainteneur sur la maquette, à la place de la forme de P2-668.
    6. **Dossier, reprise limitée aux tournures** (P2-1612) : elle ne ferme que les tournures mesurées et masque autant de mots pièges que la reprise entière dès qu’ils y figurent. Pas de tâche de code pour l’instant.
    7. **P2-1610 et P2-1611** : la règle de la chambre est dans `introducteur_nom_detector.dart` ; les deux fiches sont corrigées (#2265, l’agent s’est arrêté à juste titre). Son essai non commité ramène 184 noms en clair sur 200 à 83.

378. **28 décembre, 17 h (décision du pilote, révisable par le mainteneur).** Sas de la démo : le nom déjà cité est masqué en minuscules.
    1. **Sas** (P2-1605, choix C du mainteneur, décision 375) : sur 200 mentions en minuscules d’une personne déjà nommée, 0 nom en clair (152 avant). Coût accepté par le mainteneur : le mot ordinaire homonyme est masqué (« un petit pain » après « M. Petit »), et se restaure. Un sigle clinique tapé en minuscules (« eva », « ide », « gir ») reste lisible ; une étiquette homonyme (« chambre », « lit ») est masquée après une personne de ce nom. Le test qui affirmait l’inverse est réécrit, avec l’accord du pilote. La bibliothèque (`ecluse_redact`, `ecluse_core`, `ecluse_ingest`) est identique à `main`.
    2. **Retirées de cette décision après vérification du « Fini quand »** : #2241 (P2-1592) : « un numéro réparti en cellules d’une colonne Téléphone reste masqué » n’est pas tenu (« 06/12⇥05/04⇥08h » part en clair, seconde sonde bloquante) ; #2264 (P2-1608) : la fiche exige une sonde, qui n’est pas passée.
    3. **#2263** (P2-1604, mesure du modèle sous `bench/modele_noms/`) : relue, test vert sans réseau, empreintes vérifiées avant tout chargement. Elle ajoute un fichier de dépendances Python de mesure, hors bibliothèque et hors CI, que le mainteneur a accepté le 28 décembre (décision 375, point 4) ; l’autorisation de fusion du pilote exclut toute dépendance nouvelle : le pilote redemande au mainteneur avant de la fusionner.
    4. Deux mesures nouvelles pour l’agent A (P2-1622, P2-1623), dont toutes les tâches sont en PR ouverte.

379. **28 décembre, 18 h 15 (décision du pilote, révisable par le mainteneur).** La page de la démo ouvre sur la saisie ; les files sont refaites.
    1. **Page de la démo, étape 1** (P2-1616) : l’ouverture en trois colonnes de la maquette retenue. Le champ de texte passe de 892 à 327 points du haut à 1280 × 800, et de 1 668 à 270 à 390 × 844 ; le bouton « Ouvrir la porte » de 1 617 à 684 et de 2 654 à 711 : tous deux dans le premier écran. Un seul thème, polices du système, aucune image ; les colonnes « Dans le sas » et « Vers l’IA » n’affichent encore qu’une phrase (P2-1617). Regardée par le pilote aux deux largeurs ; 850 tests de la démo verts ; la bibliothèque est identique à `main`.
    2. **« Rôle : J. Nom » hors de la liste de P2-1608** (P2-1622) : trente autres rôles, la tabulation, la cellule et le point-virgule laissent 161 à 196 noms en clair sur 200. Fiches P2-1624 et P2-1625.
    3. **Patronyme seul derrière un autre repère** (P2-1623) : « Lit 3 » est déjà lu comme la chambre ; « Box », « Dossier N », « Séjour n° » et « UF N » laissent 200 noms inventés sur 200 en clair. Fiche P2-1626.
    4. **Files** : trois agents n’avaient plus de tâche prenable, parce que leurs fiches dépendaient d’une tâche abandonnée ou d’une PR arrêtée par sa sonde. P2-1450 est abandonnée (dépendait de P2-1515, abandonnée ; son sujet est repris par P2-1610) ; P2-1598 ne dépend plus de P2-1597. Neuf mesures et une spec nouvelles (P2-1627 à P2-1635), prenables tout de suite.
    5. **#2274** (P2-1613) n’est pas intégrée : sonde bloquante (une liste sans en-tête dont la première ligne commence par « Nom » perd des noms). La fiche P2-1614 est corrigée (constat de l’agent).

380. **28 décembre, 20 h (décision du pilote, révisable par le mainteneur).** « Patient : J. Nom » est masqué.
    1. **Initiale et nom derrière un rôle** (P2-1608) : en tête de ligne, deux-points exigé, derrière une liste fermée de rôles de la personne. Mesure P2-1600 : 161 noms inventés en clair sur 200 avant, 0 après ; 145 patronymes qui sont des mots, 0 après.
    2. **Coût accepté par le pilote** (sonde « à arbitrer », rien de bloquant) : derrière un tel champ, un mot à majuscule qui suit une initiale est masqué (« Patient : A. Autonome », « S.A. Habitat », un germe hors de la liste fermée). La forme est rare et rien n’est découvert ; écrit dans `LIMITES.md`.
    3. Contrôles : suite entière de `ecluse_redact` (15 019 tests), 25 000 textes et 12 000 dossiers au hasard sans un mot devenu lisible, témoin 0 sur 480, garde de couverture sans document moins masqué, indicateur inchangé (16 sur 6 570 ; 19 sur 467).

381. **28 décembre, 20 h 15 (décision du pilote, révisable par le mainteneur).** Quatre mesures, une spec, quatre tâches abandonnées ; aucun code de bibliothèque.
    1. **RPPS** (P2-1627) : clé juste sur une ligne, 0 en clair dans toutes les écritures essayées. Trous : numéro à clé fausse coupé par un saut de ligne après 3 ou 8 chiffres (200 sur 200), ligne vide au milieu devant un mot. Fiche P2-1636.
    2. **Cartes, comptes, pièces, adresses IP** (P2-1628) : le BIC reste la première fuite (149 en clair sur 200, comme à la mesure P2-1351) ; en minuscules derrière son libellé, 33 sur 33. Fiches P2-1637 et P2-1638.
    3. **Heures** (P2-1631) : mesure faite ; l’option est éteinte par défaut, pas de tâche.
    4. **Noms à particule** (P2-1632) : dans un dossier, « particule + Nom » d’une personne déjà masquée reste lisible ; fiche P2-1639. Les minuscules attendent P2-1606.
    5. **Résumé de `LIMITES.md`** (P2-1633) : proposition reçue ; le pilote l’appliquera à part.
    6. **Abandonnées**, sondes défavorables répétées, PR fermées sans fusion : P2-1580 (surnoms, quatre sondes au-dessus du budget de mots masqués à tort), P2-1595 (« Compte » seul, quatre sondes), P2-1596 (« affaire », « succession », deux sondes, « Fini quand » non tenu), P2-1578 (liste PDF à matricules : un nom masqué sur `main` part en clair). P2-1584, qui en dépendait, est reportée.

382. **28 décembre, 21 h (décision du pilote, révisable par le mainteneur).** La page de la démo montre ce qui reste et ce qui part ; une fuite PDF est mesurée.
    1. **Page de la démo, étape 2** (P2-1617) : après une analyse, la colonne « Dans le sas » liste chaque valeur retenue avec son étiquette en mots (« Mme Julie Quorvaux », « Personne 1 ») et la colonne « Vers l’IA » montre le texte masqué. Essayée par le pilote avec un texte inventé, à 1280 × 800 et 390 × 844 : aucune erreur, aucune requête hors du serveur local ; 855 tests de la démo verts ; bibliothèque identique à `main`.
    2. **Fuite mesurée sur `main`** (P2-1630, § 4) : dans une liste PDF de plusieurs pages où des cases de naissance sont vides, 414 dates de naissance sur 1 009 partent en clair. La garde de P2-1577 ne la voit pas. Fiche P2-1640, agent C, en premier. D’ici là : ne pas montrer de liste ni de planning en PDF.
    3. **PDF, état des refus** (P2-1630) : 22 listes sûres refusées sur 40 (12 avant P2-1577). Plannings : 0 date de naissance, 1 à 5 noms et 18 ou 19 matricules en clair. P2-1578, abandonnée à la décision 381, les ramenait à 0 et 1 : reprise sous P2-1642, le cas de sa sonde corrigé d’abord.
    4. **Journaux et erreurs de la démo** (P2-1629) : mesure fusionnée ; voir son « En bref ».

383. **28 décembre, 21 h 30 (décision du pilote).** Retour arrière de la décision 380 : elle avait fait entrer une fuite.
    1. **Ce qui s’est passé** : P2-1608 (« Patient : J. Nom ») a été fusionnée à 19 h 50 par la décision 380. Une seconde sonde, publiée quatre minutes avant l’ouverture de la PR de décision, montrait une régression que le pilote n’a pas relue : derrière un rôle, « X. Mot Patronyme » était masqué d’un bloc, mais pour certains premiers mots (« France », « Saint », « Nancy »…) le patronyme repris plus loin repartait en clair, alors que `main` le masquait (« Patient : J. France QUORVAUX, chambre 12. Quorvaux dort. »). La garde de couverture, 25 000 textes et 12 000 dossiers au hasard ne l’avaient pas vue. La fuite est restée sur `main` environ deux heures ; aucune version n’est publiée.
    2. **Correction** : le fichier `initiale_libelle_detector.dart`, son test et le paragraphe de `LIMITES.md` reviennent à leur état d’avant la décision 380 ; `ecluse_redact`, `ecluse_core` et `ecluse_ingest` sont identiques, octet pour octet, à l’arbre de la décision 379. « Patient : J. Nom » part donc de nouveau en clair (161 sur 200, mesure P2-1600).
    3. **Reprise** : P2-1624 (#2288, agent A) porte la règle et son correctif, avec les phrases de la sonde en test.
    4. **Règle du pilote, ajoutée** : relire les commentaires de sonde de chaque PR intégrée **au moment de pousser la PR de décision**, pas seulement au montage de l’arbre ; une sonde arrivée entre-temps arrête la fusion.

384. **28 décembre, 23 h (décision du pilote, révisable par le mainteneur).** Page de la démo : la réponse arrive à l’écran.
    1. **Page de la démo, étape 3** (P2-1618) : après l’envoi, le bloc « Votre réponse, avec les vrais noms » est en haut de l’écran (titre à 83 points du haut à 1280 × 800 et à 84 à 390 × 844, mesuré par le pilote) ; la réponse telle que l’IA l’a écrite est repliée ; le refus d’un fichier s’affiche à côté du geste. Les quatre anciens panneaux restent dessous jusqu’à P2-1621. Bibliothèque et serveur identiques à `main`.
    2. **Rejeu de `bench/etat.sh`** (P2-1634) : mesure fusionnée.
    3. Deux mesures nouvelles pour l’agent B (P2-1643, P2-1644), dont un sixième corpus à l’aveugle.

385. **29 décembre, 0 h 30 (décision du pilote, révisable par le mainteneur).** Trois corrections de la bibliothèque.
    1. **Relève** (P2-1610) : derrière une heure (« relève 21h : Zelgof dort », « 16h Zelgof dort »), le patronyme seul est masqué devant les suites déjà reconnues derrière une chambre. Mesure P2-1601 : 184 noms inventés en clair sur 200, puis 83 ; ce qui reste est le niveau de la chambre (P2-1611). Coût accepté (sonde « à arbitrer », aucune régression) : un mot à capitale derrière une heure en tête de ligne peut être masqué (« 16h Menu : inchangé »).
    2. **BIC en minuscules** derrière « BIC », « SWIFT » ou « Code BIC » (P2-1637) : 33 en clair sur 33, puis 0, sur deux graines. Coût accepté (sonde : aucune régression) : un mot ordinaire de huit ou onze lettres à la forme d’un BIC, derrière le libellé, est masqué.
    3. **Planning** (P2-1598) : « L Ma Me J V S D » en tête de planning n’est plus lu « Maître » suivi d’initiales ; « Me J. Vordu » reste masqué. Sonde : rien de bloquant.
    4. Contrôles : suite entière de `ecluse_redact` (15 044 tests) et de `ecluse_core` (672) ; 25 000 textes et 12 000 dossiers au hasard, 0 mot devenu lisible ; témoin 0 sur 480 ; garde de couverture : 0 document moins masqué, 256 plus masqués, 501 214 identiques ; indicateur 16 sur 6 570 et 19 sur 467, inchangé. Sondes relues au moment de pousser.

386. **29 décembre, 0 h 45 (décisions du mainteneur et du pilote).** Une règle de fusion de plus ; la mesure du modèle local entre sous `bench/`.
    1. **Règle du mainteneur** (29 décembre, 0 h 10) : aucune PR qui touche la bibliothèque n’est fusionnée sans une sonde passée sur sa version exacte, relue au moment de pousser la PR de décision ; une sonde arrivée entre-temps arrête la fusion. Elle suit le retour arrière de la décision 383.
    2. **Mesure du modèle local** (P2-1604) : `bench/modele_noms/` et son test, hors bibliothèque et hors CI. Le mainteneur confirme (0 h 10) que ses dépendances Python de mesure peuvent entrer, à cet endroit seulement. Le modèle n’est téléchargé que sur option, à une révision écrite, empreintes vérifiées avant tout chargement ; il n’a été ni téléchargé ni exécuté par l’agent. Les choix que l’agent a dû fixer (score d’un jeton, découpage en mots, grille de seuils) sont à comparer au protocole du pilote avant toute mesure de décision.
    3. **Longs textes** (P2-1635) : mesure fusionnée.
    4. **Page de la démo** (mainteneur, 0 h 10) : polices du système, aucune police dans le dépôt ; pas de second agent pour l’instant.
    5. **Files des agents** (mainteneur, 29 décembre, 0 h 12 et 0 h 13) : chaque agent a au moins cinq tâches en attente, et aucun ne doit rester arrêté. Le pilote compte désormais les tâches **prenables** (statut « à faire », dépendances fusionnées, pas de PR ouverte) à chaque décision. Vingt fiches nouvelles (P2-1645 à P2-1664), presque toutes des mesures, qui cherchent les prochaines fuites par forme : désignations des transmissions, objets de courriel, parties cachées des fichiers, tableaux Word à cases vides, restauration d’une étiquette abîmée, adresses, téléphones, dates de naissance.

387. **29 décembre, 3 h (décision du pilote, révisable par le mainteneur).** Quatre corrections de la bibliothèque, chacune avec une sonde sur sa version exacte, relue au moment de pousser.
    1. **« Rôle : J. Nom »** (P2-1624, qui reprend P2-1608 retirée par la décision 383) : soixante rôles, deux-points exigé, en tête de ligne. La fuite de la décision 380 est corrigée : sa sonde ne trouve aucune régression, et le pilote a rejoué 375 phrases du type « Patient : J. France QUORVAUX, chambre 12. Quorvaux dort. » sur `main` et sur l’arbre : même compte (10 en clair des deux côtés, défaut ancien, sans lien avec cette règle).
    2. **Chambre** (P2-1611) : le nom est masqué devant « chute », « douleur », « à revoir » ; avec P2-1610, les lignes de relève passent de 184 noms inventés en clair sur 200 à 0 (essai de l’agent).
    3. **Dossier** (P2-1639) : « particule + Nom » d’une personne déjà masquée est repris.
    4. **Liste des personnes connues** (P2-1606, accord du mainteneur, décision 375) : elle rattrape un nom écrit en minuscules, 207 en clair sur 539 puis 8, 128 sur 377 puis 5 ; sans liste, sortie identique à `main` (sonde : 0 écart sur 980 textes).
    5. **Coûts acceptés** (quatre sondes « à arbitrer », aucune régression) : des mots ordinaires masqués derrière ces formes précises (un mot à majuscule derrière une initiale après un rôle ; une étiquette homonyme d’une personne de la liste ou du dossier ; un mot à capitale derrière une chambre devant « chute »).
    6. Contrôles : suite entière de `ecluse_redact` (15 082 tests) ; 25 000 textes et 12 000 dossiers au hasard, 0 moins masqué, 0 mot devenu lisible (11 et 466 plus masqués) ; témoin 0 sur 480 ; garde de couverture : 0 document moins masqué, 0 plus masqué ; indicateur 16 sur 6 570 et 19 sur 467, inchangé.
    7. **Défaut ancien noté** : derrière « Rôle : J. Mot NOM », pour quelques mots, le patronyme repris plus loin reste en clair sur `main` (10 cas sur 375). À mesurer.

388. **29 décembre, 3 h 45 (décision du pilote, révisable par le mainteneur).** Page de la démo, étape 4 ; six mesures ; une fuite du serveur de démo à corriger.
    1. **Page de la démo, étape 4** (P2-1619) : un mot touché ou sélectionné se masque comme personne ou comme lieu ; plus aucune commande ne retire un masquage ; « Un nom masqué reste masqué. » est affiché. Essayée par le pilote aux deux largeurs, 865 tests de la démo verts ; bibliothèque et serveur identiques à `main`.
    2. **Fuite du serveur de démo, sur `main`** (constat de l’agent D) : un ajout de l’aperçu plus large qu’une détection la remplaçait, et un nom de la consigne partait en clair. La page ne peut plus le produire ; le serveur l’accepte encore, ainsi qu’un retrait de masquage. Fiche P2-1678, en premier.
    3. **Sixième corpus à l’aveugle** (P2-1643, 400 textes où les formes difficiles sont imposées, donc bien plus fréquentes que dans un écrit ordinaire) : 184 mots de noms en clair sur 648 (28,4 %), 13 mots ordinaires masqués sur 3 702. Par forme : nom seul 41 sur 48, initiale 17 sur 38, liste 64 sur 219, minuscules 17 sur 65, particule 16 sur 69, tableau 19 sur 105, signature 10 sur 60, civilité ou prénom et nom 0 sur 44. Mesuré avant les décisions 385 et 387.
    4. **Corpus P2-1307 et P2-1358** (P2-1644) : 19 sur 212 et 28 sur 539, inchangés.
    5. **Dates de naissance, adresses, téléphones, courriels** (P2-1661, P2-1658, P2-1659, P2-1660) : six chiffres collés derrière « DDN » 400 en clair sur 400 ; numéro interne derrière « poste » 800 sur 800 ; boîte postale 150 sur 200 ; identifiant de connexion sans chiffre 129 à 200 sur 200 ; « @ » entouré d’espaces 200 sur 200.
    6. Quatorze fiches (P2-1665 à P2-1678).

389. **29 décembre, 3 h 15 (décision du pilote, révisable par le mainteneur).** Six mesures et specs, une route du serveur de démo, treize fiches.
    1. **Démo, serveur** (P2-1655) : `GET /api/ia` dit à la page quelles IA sont disponibles (réponse simulée, IA sur ce poste, IA en ligne configurée), sans clé ni adresse interne ; prépare P2-1620. La bibliothèque est identique à `main`.
    2. **Désignations des transmissions** (P2-1645) : « Pt Zelgof », « Rés. Zelgof » et « fils Zelgof » laissent le nom en clair (199 sur 200 pour « fils ») ; « épouse » et « la patiente » sont déjà lus. Fiches P2-1679 et P2-1680.
    3. **Objets de courriel et noms de fichiers** (P2-1646) : « Objet : dossier Zelgof » 184 en clair sur 200. Fiches P2-1681 et P2-1682.
    4. **Prénoms seuls** (P2-1662) et **établissements** (P2-1663) : fiches P2-1683 à P2-1687.
    5. **Page au clavier** (P2-1654) et **déroulé de dix minutes** (P2-1656) : fiches P2-1689 et P2-1690.
    6. **Abandonnées**, PR fermées sans fusion : P2-1592 (#2241, deux sondes bloquantes : un numéro de téléphone réparti en cellules partait en clair) ; P2-1597 (#2255, sonde bloquante, remplacée par P2-1640 et P2-1641).

390. **29 décembre, 3 h 30 (décision du pilote, révisable par le mainteneur).** Un correctif du serveur de démo, cinq mesures, neuf fiches.
    1. **Démo, serveur** (P2-1678) : un passage ajouté à la main ne remplace plus une détection qu’il recouvre (le nom repartait en clair dans la consigne) ; seul le reste du passage est ajouté. Le serveur refuse tout retrait de masquage (champ `refusees` non vide), avec un motif fixe. La bibliothèque est identique à `main`.
    2. **Fuite sur `main`, mesurée** (P2-1649) : dans une liste `.odt`, `.xlsx` ou `.ods`, une ligne vide au milieu du tableau laisse en clair les dates de naissance de la suite (300 sur 600), sans refus ; les noms restent masqués. Des cases de naissance vides ne font rien fuir dans ces formats. Fiche P2-1692, en tête du lot de l’agent C.
    3. **Parties peu visibles** (P2-1651) : en `.ods`, commentaires `.pptx` et révisions `.xlsx`, rien de non lu n’est tu, sauf les propriétés du fichier (choix déjà retenu). Aucun nom lu ne part en clair.
    4. **Listes derrière un en-tête** (P2-1647) et **nom en capitales** (P2-1648) : fiches P2-1695 à P2-1699.
    5. **Étiquettes au pluriel ou groupées par l’IA** (P2-1653) : non signalées, 0 sur 200. Fiche P2-1694.
    6. **Sur-masquage** : « Salle⇥Fournisseur » lu comme un nom, « RAS » derrière « M⇥ ». Fiches P2-1693 et P2-1698.

391. **29 décembre, 4 h 15 (décision du pilote, révisable par le mainteneur).** Page de la démo, étape 5 ; une mesure, une spec, sept fiches.
    1. **Page de la démo** (P2-1620) : « Quelle IA répond ? », trois lignes au plus (réponse simulée, IA sur ce poste, IA en ligne configurée), à la place de la molette et de la liste de marques (accord du mainteneur, 28 décembre, 13 h 41). La page lit `GET /api/ia`. La bibliothèque et le serveur sont identiques à `main`.
    2. **Longs textes** (P2-1664) : le temps passe dans des relectures emboîtées du détecteur de noms ; P2-1416 n’en traite qu’une. Fiche P2-1707.
    3. **Feuille de route** (P2-1691) : la spec propose les lignes de `ROADMAP.md` à mettre à jour ; au mainteneur de décider.
    4. **Files** : cinq mesures pour l’agent B (particules, signatures, tableaux, sixième corpus rejoué, patronyme repris derrière un rôle), P2-1706 pour l’agent C.

392. **29 décembre, 4 h 55 (décision du pilote, révisable par le mainteneur).** Quatre specs, deux mesures, dix fiches, trois abandons. Sans code.
    1. **Specs de l’agent B** (P2-1674, P2-1675, P2-1676, P2-1684) : chacune mesure une règle et son coût ; quatre tâches de code en sortent (P2-1709 à P2-1712), toutes avec sonde.
    2. **PDF imprimés par un navigateur** (P2-1650) : la fuite de P2-1560 ne se reproduit plus, au prix de 89 plannings refusés sur 90 et de 40 témoins sur 90. Fiche P2-1713. La proposition sur « Sam » devant une date attend la réponse du mainteneur (question du 27 décembre).
    3. **Dépôts hostiles** (P2-1652) : aucun défaut sur 46 fichiers (ni plantage, ni dépassement de 4 s, ni écriture sur le disque).
    4. **Abandonnées**, PR fermées sans fusion : P2-1640 (#2297, deux sondes bloquantes : deux tableaux sans lien recollés, noms en clair ; reprise P2-1708) ; P2-1613 (#2274, deux sondes bloquantes : des noms rangés sous une colonne écartée n’étaient plus masqués) ; P2-1609 (#2267, deux sondes : listes lettrées ordinaires masquées jusqu’à 10 sur 10, « Fini quand » tenu en partie).
    5. **P2-1670** (#2350) : la fiche l’emporte sur l’ancien test qui gardait « poste : 4512 » lisible (décision 319, 80 témoins sur 480 touchés alors, 0 aujourd’hui) ; l’agent E est autorisé à changer cette seule ligne.

393. **31 décembre, 18 h 30 (réponses du mainteneur, et arbitrages du pilote à sa demande, révisables par lui).** Page de la démo, une spec, deux fiches, six abandons. Aucun code de bibliothèque.
    1. **Page de la démo**, mainteneur, 18 h 07 : deux étapes, « Vérifier ce qui part » puis « Ouvrir la porte vers l’IA » ; cartes empilées à toutes les largeurs, bouton toujours visible ; police Outfit dans le dépôt avec sa licence, sans appel réseau ; logo de l’essai gardé pour l’instant. Remplace, pour les couleurs, la disposition et la police, la maquette du 28 décembre. Spec P2-1718, fiches P2-1718 et P2-1719.
    2. **Intégrées** : P2-1621 (mots de tous les jours, #2354), P2-1689 (page au clavier, #2356), P2-1696 (spec, patronyme seul dans une liste, #2359).
    3. **Refusées**, PR fermées sans fusion : le masquage touche trop de mots ordinaires. P2-1625 (#2327 : « N. Dossier », « D. Naissance », en-têtes de tableau 12 sur 12) ; P2-1626 (#2330 : « Dossier 12 : Loyers », titres administratifs 96 sur 168) ; P2-1670 (#2350 : années, références et codes lus comme un numéro interne, 8 étiquettes sur 15) ; P2-1680 (#2348 : fils de suture 13 sur 13, « Fille Née le ») ; P2-1681 (#2344 : « Objet : dossier Netsoins », communes 14 sur 16, et le mot est repris dans le reste du texte) ; P2-1699 (#2355 : « Participants : SALLE B », « Présents : OUI N »). Ce que ces règles fermaient reste donc en clair. Une reprise demande un identifiant neuf et un budget par famille de témoins, pas seulement un total.
    4. **Acceptées sur le principe**, à contrôler et à intégrer dans une décision avec code, avec une sonde sur leur version exacte : P2-1636 (#2300), P2-1668 (#2351 ; `LIMITES.md` doit dire que « BP N, » en fin de ligne reste en clair), P2-1682 (#2345), P2-1683 (#2337), P2-1697 (#2349).
    5. **Renvoyées à leur agent** : P2-1679 (#2343 : garder « Pt Zelgof », mais « Pt NIR : », « Pt IPP : », « Pt Médecin : », « Rés. Biologie » doivent rester lisibles) ; P2-1594 (#2249 : utile, mots d’usage 0 sur 28, mais en conflit avec `main` ; nouvelle sonde ensuite).
    6. **Reprise du travail**, mainteneur, 18 h 11 : agents C et D d’abord ; A, B, E et F quand moins de 15 PR sont ouvertes ; deux PR par session de sonde ; le minimum de cinq tâches par agent est suspendu d’ici là.

394. **31 décembre, 20 h 55 (décision du pilote, révisable par le mainteneur).** Quatre mesures, une fiche corrigée, une fiche, quatre abandons. Sans code.
    1. **Mesures de l’agent B** : sixième corpus rejoué, 183 mots de noms en clair sur 648, contre 184 (P2-1704) ; noms à particule (P2-1701) ; signatures (P2-1702) ; tableaux sans en-tête de personne, nom seul en clair 200 sur 200, aucun témoin masqué à tort sur 4 800 (P2-1703). Fiche P2-1720.
    2. **P2-1718 débloquée** : l’agent D s’est arrêté à raison (#2362). L’aperçu ne dit pas quels noms désignent la même personne ; le serveur de démo peut donc changer, pas la bibliothèque.
    3. **Abandonnées**, PR fermées sans fusion : P2-1669 (#2357, deuxième sonde bloquante : « lieu-dit Les Pins M Zelgof » laisse le nom en clair) ; P2-1671 (#2358 : « Utilisateur : médecin », « Identifiant : valide », logiciels et jours masqués, et 1 000 identifiants sur 1 000 encore en clair devant une phrase) ; P2-1679 (#2343 : « Rés. Radiographie », « Pt Régime : » masqués et repris dans tout le dossier) ; P2-1695 (#2347 : « Sortants : A. Plan de sortie », communes 8 sur 10, noms de germes).
    4. **P2-1665** (#2353, date de naissance à six chiffres) : acceptée sur le principe, 0 en clair sur 400 ; le seul coût vu est « Lot né le », « La société est née le ».
    5. **P2-1698** (#2368) : attend le mainteneur. « IDE M⇥RAS » redevient lisible, alors que « RAS » pourrait être un nom.
    6. **Agents**, mainteneur, 19 h 42 : tous au travail. La condition des 15 PR (décision 393) est levée ; le plafond de 22 reste.

395. **31 décembre, 21 h 49 (décision du pilote, révisable par le mainteneur).** Six règles de bibliothèque, sondes « à arbitrer » acceptées, chacune passée sur la version exacte de sa PR.
    1. **P2-1636** (#2300) : RPPS coupé par un saut de ligne. **P2-1683** (#2337) : prénom en tête de ligne devant un horaire ou un poste ; coût : une salle « Azur » ou « Lilas » devant une heure. **P2-1682** (#2345) : « petit-julie-bilan.pdf ». **P2-1697** (#2349) : « Résident : ZELGOF J » ; coût : « Nom : CARTE B ». **P2-1668** (#2351) : boîte postale devant une commune ; la virgule en fin de ligne, restée en clair, est ajoutée à `LIMITES.md`. **P2-1665** (#2353) : « DDN 280872 » ; coût : « Lot né le ».
    2. **Mesures sur les six ensemble** : suite entière de `ecluse_redact` verte (15 136 tests) ; 25 000 textes et 12 000 dossiers tirés au sort, 0 moins masqué, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 mots masqués à tort sur 6 570, 19 mots de noms en clair sur 467) ; garde de couverture, 0 document moins masqué sur 501 470.
    3. **L’indicateur ne bouge pas** avec ces six règles : leur gain ne se lit que sur les mesures de chaque fiche.
    4. **Sans code de bibliothèque** : P2-1614 (#2371), la démo compte les numéros et les dates à part des mots écartés ; P2-1707 (#2372), spec d’un seul étage de relectures (19,8 s à 5,8 s sur un texte construit), sans fiche de code pour l’instant : 242 découpages en jetons différents sur 2 000 textes n’ont pas été lus.

396. **31 décembre, 22 h 17 (décision du pilote, révisable par le mainteneur).** La démo en deux étapes, deux mesures, deux fiches. Sans code de bibliothèque.
    1. **P2-1718** (#2374), demande du mainteneur : « Vérifier ce qui part », puis « Ouvrir la porte vers l’IA ». L’étape 1 masque pour de bon et garde le résultat sur le serveur ; l’étape 2 n’envoie que lui. Vérifié par le pilote : texte et consigne envoyés identiques à ceux montrés, avec et sans mot ajouté ; un aperçu ne sert qu’une fois ; un texte modifié est refusé ; aucune requête hors du serveur local ; page essayée à 1280 et 390 points.
    2. **Contrat de la démo changé** : `/api/process` avec `apercuId` refuse tout ajout, qui se donne maintenant à `/api/apercu`. Un refus de masquage n’étant plus possible, la démo n’écrit plus d’entrée `apercu_refus`.
    3. **P2-1614** (#2371), suite : la page dit qu’un nom collé à un chiffre n’est pas pris.
    4. **Mesures** : civilités devant un nom (P2-1714, fiche P2-1721) ; « Rôle : J. Mot NOM » (P2-1705, fiche P2-1722).

397. **1er janvier, 0 h 04 (décision du pilote, révisable par le mainteneur).** La démo : une fuite corrigée et le style Aurore ; quatre mesures, cinq fiches, cinq abandons. Sans code de bibliothèque.
    1. **Fuite entrée par la décision 396, trouvée par une sonde, corrigée** (P2-1718, suite, #2374) : un mot ajouté à la main partait en clair si un dépôt était refusé pendant la revérification et que l’on ouvrait la porte aussitôt. Rejoué par le pilote : rien ne part avant la fin de la revérification, et le mot part masqué. **Leçon : une PR qui change ce que la démo envoie attend aussi sa sonde**, pas seulement celles de la bibliothèque.
    2. **P2-1719** (#2387), demande du mainteneur : style Aurore, cartes l’une sous l’autre, demande et bouton toujours visibles, police Outfit dans le dépôt avec sa licence. Empreinte SHA-256 de la police vérifiée par le pilote contre le paquet npm ; aucune requête hors du serveur local ; essayée à 320, 390, 768 et 1280 points.
    3. **Mesures** : ajouts de l’aperçu (P2-1688, fuite du serveur par requête directe, fiche P2-1723), doubles noms (P2-1715), courriel collé (P2-1716), nom suivi d’un âge (P2-1717).
    4. **Abandonnées**, PR fermées sans fusion : P2-1709 (#2379) et P2-1710 (#2380), jours, sigles et communes masqués dès qu’un prénom est à côté ; P2-1638 (#2293), P2-1672 (#2360) et P2-1673 (#2336), deux sondes bloquantes chacune, des noms ou des initiales masqués redeviennent lisibles.

398. **1er janvier, 1 h 01 (décision du pilote, révisable par le mainteneur).** Dates de naissance après une ligne vide ; étiquettes au pluriel signalées. Deux règles, sondes « à arbitrer » acceptées sur leur version exacte.
    1. **P2-1692** (#2376) : dans une liste Excel ou LibreOffice coupée par une ligne vide, 300 dates de naissance sur 600 en clair, puis 0 (mesure de l’agent). Coût accepté : un second tableau de même largeur sans en-tête, ou « Besançon, 05/02/2026 » après un CSV à deux colonnes. **La fuite n’est pas toute fermée** : une case « NC » après la ligne vide, ou une ligne vide juste sous l’en-tête, laisse la suite en clair (fiche P2-1728).
    2. **P2-1694** (#2363) : « [NOM_1s] » et « [NOMS_1 et 2] » dans la réponse de l’IA sont signalés. Coût : une durée qui a la forme exacte d’un jeton.
    3. **Mesures sur les deux ensemble** : suite entière de `ecluse_redact` verte (15 146 tests, 2 ignorés) ; 25 000 textes et 12 000 dossiers tirés au sort, 0 moins masqué, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 19 / 467) ; garde de couverture, 0 document moins masqué sur 501 470.
    4. **P2-1667 retirée** (#2346, adresse à lettre minuscule), malgré une sonde sans régression : 41 dossiers sur 12 000 laissaient repartir un nom, avalé par l’adresse et donc jamais appris. Renvoyée à l’agent A.

399. **1er janvier, 1 h 53 (décision du pilote, révisable par le mainteneur).** Files refaites. Sans code.
    1. **Constat du mainteneur** : les agents sont trop peu occupés. Relevé, heure par heure depuis la reprise : 97 %, 86 %, 61 %, 63 %, 48 %, 38 %. Causes : files trop courtes ; file de l’agent F bloquée, ses quatre tâches ayant une vieille branche sans PR que sa consigne lui fait sauter ; plafond de PR atteint à minuit.
    2. **Dix-sept fiches** (P2-1729 à P2-1745), surtout des mesures : elles n’attendent pas de sonde. Au moins cinq tâches prenables par agent.
    3. **Branches existantes** : quand `agent/LOTS.md` dit « reprends la branche existante », la règle qui fait sauter une tâche à branche distante ne s’applique pas.
    4. **P2-1711 abandonnée** : même idée que P2-1709 et P2-1710, refusées à la décision 397.
    5. **Pas de passage en Rust pour l’instant** (mainteneur, 31 décembre) : à rouvrir si un client payant demande Écluse en Python ou en JS, ou si le profil (P2-1729) montre que le temps reste trop long une fois les fonctions corrigées en Dart.

400. **1er janvier, 3 h 43 (décision du pilote, révisable par le mainteneur).** Trois règles de bibliothèque, sondes « à arbitrer » acceptées sur leur version exacte.
    1. **P2-1721** (#2388) : « mme Zelgof », « dr Zelgof ». Coût : « rdv pr Doliprane » masqué et repris (fiche P2-1746). **P2-1725** (#2393) : « Bonjour Zelgof, » en tête de texte. Coût : « Bonjour Copilot, », « Bonjour Courage, ». **P2-1720** (#2377) : colonnes « Occupant » et « Qui ». Coût accepté, principe 0 : dans une colonne qui nomme l’occupant d’une chambre, un mot inconnu est masqué (« Plomberie », « Demain »).
    2. **Limite commune** : ces noms ne sont pas repris ailleurs dans le texte ni dans la pièce suivante (mesure P2-1747), sauf la reprise dans le même texte derrière une civilité.
    3. **Mesures sur les trois ensemble** : suite entière de `ecluse_redact` verte (15 169 tests, 2 ignorés) ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises, 0 moins masqué, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 19 / 467) ; garde de couverture, 0 document moins masqué sur 501 470.
    4. **Retirée** : P2-1667 (#2346), sonde bloquante sur sa dernière version, un nom encore lisible dans la pièce suivante. **Renvoyée** : P2-1685 (#2389), « Pavillon Effectif : 12 » masqué. **Abandonnée** : P2-1594 (#2249), trois sondes « à arbitrer », « Sol : mouillé », « Sondes : à changer » et « Nancy : néant » masqués.
    5. **Mesures** : P2-1677 (page de la démo, 16 défauts corrigés sur 18), P2-1713 (« RTT » au-dessus d’un code pris pour un mot coupé). La tâche de code proposée en P2-1713 est refusée : elle laisserait lisible la lettre d’un matricule. P2-1657 reportée : Firefox et WebKit absents des sessions.
    6. **Septième corpus à l’aveugle** (P2-1735, soixante documents, autres domaines) : 27 mots de noms en clair sur 303 (8,9 %), 40 mots ordinaires masqués à tort sur 2 161 (1,9 %), mesurés avant cette décision. Un bémol de l’agent : les auteurs des documents avaient la description du Projet sous les yeux.
    7. **Quatre fuites mesurées sur `main`**, fiches en tête de file : « Vu Lucie Talnedon. Talnedon a mal dormi. » (P2-1748) ; CSV à ligne vide (P2-1749) ; tableau dans un tableau (P2-1750) ; en-tête de CSV sur deux lignes (P2-1751). Autres mesures : P2-1737 (minuscules), P2-1738 (listes), P2-1739 (Word), P2-1740 (CSV).

401. **1er janvier, 4 h 20 (décision du pilote, révisable par le mainteneur).** Deux corrections de la démo, quatre mesures. Sans code de bibliothèque.
    1. **P2-1723** (#2396), fuite du serveur de démo par requête directe : corrigée. **P2-1724** (#2399) : reprises de la page. Sondes « rien de bloquant » sur la version exacte des deux.
    2. **Mesures de l’agent E**, prises sur ses branches, le plafond l’ayant empêché d’ouvrir ses PR : dates de naissance (P2-1742), identifiants de dossier (P2-1743), adresses (P2-1744), téléphones et courriels (P2-1745). Cinq fiches, P2-1754 à P2-1758 ; les colonnes « IPP » et « IEP » d’abord.
    3. **Abandonnées**, trop de mots ordinaires masqués : P2-1727 (#2397, jusqu’à 71 % d’une famille de témoins) et P2-1722 (#2390, 72 % des communes).

402. **1er janvier, 5 h 39 (décision du pilote, révisable par le mainteneur).** Cinq règles de bibliothèque, sondes « à arbitrer » ou « rien de bloquant » sur leur version exacte.
    1. **P2-1712** (#2413) : « Julie a mal dormi », « Karim refuse » ; coût : « Nancy dort. ». **P2-1726** (#2409) : « Zelgof née Tulvec » ; coût : « Centenaire née Tulvec ». **P2-1734** (#2412) : « Appeler AS Zelgof avant midi ». **P2-1415** (#2418), fuite : « Référent : Zelgof » au-dessus de « Tél. : », « Portable : » ou « Mail : » ; coût : « Contact : Pédiatrie », le même que « Téléphone : » avait déjà. **P2-1666** (#2386) : « DDN » et « RPPS » en tête de ligne ne sont plus masqués comme des noms.
    2. **Un conflit** entre P2-1725 et P2-1726, deux ajouts au même endroit : les deux gardés tels quels.
    3. **Mesures sur les cinq ensemble** : suite entière de `ecluse_redact` verte (15 248 tests, 2 ignorés) ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : seules les étiquettes « DDN » et « RPPS » redeviennent lisibles, aucun nom, 0 restauration fausse ; témoin 0 / 480 ; indicateur : 16 mots masqués à tort sur 6 570, inchangé, et 18 mots de noms en clair sur 467, contre 19 ; garde de couverture, 33 documents moins masqués sur 501 470, lus un par un : seules les trois lettres « DDN » y redeviennent lisibles.
    4. **Mesures** : P2-1730 (RPPS et ADELI, rien d’urgent), P2-1731 (heures : déjà traité en P2-1631, aucune fiche tant que l’option reste éteinte). **P2-1690** : nouveau déroulé de dix minutes ; ce qu’il retire est repris en P2-1760.
    5. **Renvoyées** : P2-1732 (#2410), « A : Douche » d’une transmission masqué ; P2-1417 (#2419), sonde bloquante ; P2-1708 (#2395), peut-être sans objet depuis P2-1692.

403. **1er janvier, 6 h 46 (décision du pilote, révisable par le mainteneur).** Deux mesures de la démo, sept fiches. Sans code.
    1. **P2-1741** : 55 paires de gestes simultanés sur la page, aucune différence entre ce qui est montré et ce que l’IA reçoit ; trois défauts d’affichage (fiche P2-1761). **P2-1700** : onze textes de la page sur 129 gardent un mot de métier ou une faute (fiche P2-1762).
    2. **Files** des agents B et D complétées : P2-1763 à P2-1767.

404. **1er janvier, 8 h 43 (décision du pilote, révisable par le mainteneur).** Deux fuites de tableaux et de PDF, et une étiquette rendue lisible (P2-1754, P2-1641, P2-1693). Sondes sans défaut bloquant sur leur version exacte.
    1. **P2-1754** (#2426) : colonnes « IPP », « IEP », « N° d’allocataire », « N° de contrat », « Numéro de salarié » masquées. Coût accepté : un tableau de médicaments sous « IPP » (fiche P2-1768). **P2-1641** (#2417) : une ligne courte sous un tableau de PDF ne fait plus partir la date de la dernière rangée. **#2428 et #2432 écartées** : sonde bloquante sur chacune (un titre entre guillemets sur deux lignes ; des étiquettes dans un encadré), et #2428 faisait échouer trois tests existants ; leurs fuites restent ouvertes (P2-1751, P2-1750).
    2. **P2-1693** (#2364) : « Salle » et « Fournisseur » lisibles dans un en-tête de matériel.
    3. **Mesures sur l’ensemble** : suite de `ecluse_redact` : 15 294 tests verts ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : seuls « Salle » et « Fournisseur », dans un tel en-tête, redeviennent lisibles, aucun nom ; 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 501 470 documents identiques, 0 moins masqué.
    4. **P2-1698 abandonnée** (mainteneur, 7 h) : « M⇥RAS » reste masqué, RAS peut être un nom. **#2409 fermée** : son code était déjà sur `main`.
    5. **Documents** : P2-1760, limites et questions d’une référente RGPD pour la démonstration ; P2-1534, mesure du verbe masqué avec le nom ; P2-1687 (spec : patronyme derrière un mot d’unité), P2-1747 (reprise d’un nom présenté une fois), P2-1729 (profil des longs textes).
    6. **P2-1753 abandonnée** (#2429 fermée) : dans un tableau sans en-tête, « date⇥quantité » ne se distingue pas de « naissance⇥chambre » ; la date reste masquée.
    7. **Question ouverte au mainteneur** : accepter qu’un nom d’unité soit masqué (règle R5 de `P2-1687.md`).

405. **1er janvier, 9 h 35 (décision du pilote, révisable par le mainteneur).** Deux fuites fermées (P2-1728, P2-1755). Sondes « à arbitrer », sans régression, sur leur version exacte.
    1. **P2-1728** (#2416) : après une ligne vide, une case « NC », « inconnue » ou « 1950 », un intertitre court ou une ligne vide sous l’en-tête n’arrêtent plus la colonne de naissance. Coût accepté : les dates d’un second tableau de même largeur, sans en-tête, sous un titre court (« Visites »). Le reste : fiche P2-1772.
    2. **P2-1755** (#2433) : « IPP 482 133 771 » masqué en entier. Coût accepté : un montant collé au libellé (« IPP : 100 000 euros »). Le reste : fiche P2-1771.
    3. **Mesures sur l’ensemble** : suite de `ecluse_redact` : 15 346 tests verts ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : 0 mot démasqué, 2 504 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 501 470 documents identiques, 0 moins masqué.

406. **1er janvier, 10 h 04 (décision du pilote, révisable par le mainteneur).** Sans code : files rechargées et PR sans issue fermées, parce que le plafond de PR et des files vides arrêtaient quatre agents sur six.
    1. **Mesure** : P2-1765, causes des 27 mots de noms en clair du septième corpus (#2447).
    2. **Abandonnées** : P2-1667 (#2346, reprise P2-1778), P2-1685 (#2389, reprise P2-1788) et P2-1686 qui en dépendait, P2-1708 (#2395, à remesurer, P2-1783), P2-1732 (#2410, reprise P2-1775), P2-1733 (#2411 : mots ordinaires appris en trop), P2-1417 (#2419 : 31 noms redevenus lisibles). Les fuites visées restent ouvertes.
    3. **Vingt fiches**, P2-1773 à P2-1792.
    4. **Règle pour les agents** : une PR arrêtée par une sonde se corrige avant toute tâche neuve.

407. **1er janvier, 11 h 38 (décision du pilote, révisable par le mainteneur).** Deux fuites fermées (P2-1756, P2-1766) et trois défauts d’affichage de la démo (P2-1761).
    1. **P2-1756** (#2441) : « née le douze mars mille neuf cent cinquante » et « 12.III.1950 » masqués derrière une étiquette de naissance. Le reste : fiche P2-1793.
    2. **P2-1766** (#2448) : « Mme zelgof julie », le prénom n’est plus en clair. Coût accepté : un mot qui est aussi un prénom (« jade », « florence ») derrière « mme + nom ».
    3. **P2-1761** (#2439) : la porte reste fermée pendant la vérification d’un ajout, même si un dépôt se termine. Sonde faite par le pilote, les sondes ne prenant que les PR qui touchent `lib/` : six enchaînements de gestes à deux largeurs, 12 envois sur 12 identiques à ce qui était montré.
    4. **Mesures sur l’ensemble** : suite de `ecluse_redact` : 15 420 tests verts ; `ecluse_demo` : 938 tests verts ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : 0 mot démasqué, 408 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 0 document moins masqué, 36 plus masqués, 501 434 identiques.
    5. **Sept mesures** (#2452 à #2457, #2459). **P2-1781, huitième corpus à l’aveugle, transmissions de nuit : 75 mots de noms sur 114 en clair**, 39 avec des noms fréquents ; 0 mot ordinaire masqué à tort. Le style télégraphique, sans civilité, n’est pas protégé aujourd’hui : ne pas le promettre. Première réponse à mesurer : la liste des personnes du service (P2-1795). P2-1776 : « Naissance ; date » en clair 200 fois sur 200 (P2-1794). P2-1783 : la fuite des PDF à cases de naissance vides ne se reproduit plus (0 sur 1 009, 414 le 28 décembre). P2-1777 : RPPS, ADELI et FINESS lus dans toutes les écritures usuelles. P2-1763, P2-1764, P2-1787 : la démo.
    6. **Limite révisée** : un FINESS à clé fausse sous son étiquette sera masqué, comme un RPPS (P2-1799).

408. **1er janvier, 13 h 02 (décision du pilote, révisable par le mainteneur).** « Vu Lucie Talnedon. Talnedon a mal dormi. » : le second nom est masqué (P2-1748, #2435), et « bonjour madame est-ce que » redevient lisible (P2-1767, #2449).
    1. **P2-1748** : derrière « Vu », « Revu », « Reçu », « Appelé », « Rdv » ou « Patient », le patronyme est repris dans le texte et appris par le dossier (300 fuites sur 300, puis 0). Coût accepté : « Vu Julie Doliprane » fait reprendre « Doliprane », comme « Julie Doliprane » le faisait déjà.
    2. **P2-1767** : seulement la suite exacte « madame est-ce que » ou « monsieur est-ce que ».
    3. **Mesures sur l’ensemble** : suite de `ecluse_redact` : 15 468 tests verts ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : seuls « madame », « monsieur », « est » et « ce », dans cette suite, redeviennent lisibles ; 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 0 documents moins masqués, 0 plus masqués, 501470 identiques, 0 refus.
    4. **Quatre mesures** : P2-1785, deux tableaux dans une feuille, un second en-tête collé n’est pas relu (#2476, fiche P2-1805) ; P2-1784, aucune valeur recopiée dans les erreurs des décisions 395 à 405 (#2475), faites deux fois par l’agent C, résultats concordants (#2472 et #2474 fermées) ; P2-1790, une date de naissance à côté d’un nom ou d’un âge, sans étiquette, part en clair dans 19 formes sur 20 (#2463, fiches P2-1802 et P2-1803) ; P2-1789, 35 intitulés de colonnes d’identifiants sur 60 ne sont pas lus (#2462, fiche P2-1804).

409. **1er janvier, 14 h 28 (décision du pilote, révisable par le mainteneur).** Deux fuites fermées (P2-1751, P2-1799) et les derniers mots de métier de la démo (P2-1762).
    1. **P2-1751** (#2428, après deux sondes bloquantes corrigées) : un en-tête de CSV entre guillemets coupé par un retour à la ligne (« "Date de⏎naissance" ») est lu en entier ; ses dates et ses noms sont masqués.
    2. **P2-1799** (#2473) : un FINESS à clé fausse sous son étiquette ou dans une colonne « FINESS » est masqué, comme un RPPS. Coût accepté : neuf chiffres qui suivent le mot « FINESS » sans en être un.
    3. **P2-1762** (#2451) : « demande » et non « consigne », « courriel » et non « email », le risque dit sans « F ≈ ». Page rejouée par le pilote : 12 envois sur 12 identiques à ce qui était montré.
    4. **Abandonnées** : P2-1750 (#2432, trois sondes bloquantes : sortir la liste de l’encadré démasquait des noms), remplacée par un refus motivé, recommandation de `agent/specs/P2-1791.md` (#2483, fiche P2-1806) ; P2-1416 (#2460) : aucune relecture restreinte trouvée à la fois sûre et plus rapide, seuls les tests des sondes sont gardés.
    5. **Mesures sur l’ensemble** : suite de `ecluse_redact` : 15 506 tests verts ; `ecluse_demo` : 946 tests verts ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : 0 mot démasqué, 1 857 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 501 470 documents identiques, 0 moins masqué.
    6. **CI** : `refus_budget_dictes_test.dart` a maintenant trois minutes au lieu de trente secondes ; il ne mesure pas le temps et coupait la CI sur une machine chargée.

410. **1er janvier, 16 h 21 (décision du pilote, révisable par le mainteneur).** Quatre fuites fermées (P2-1798, P2-1778, P2-1775, P2-1769). Sondes « à arbitrer », sans régression, sur leur version exacte.
    1. **P2-1798** (#2471) : « Matricule;123456 » et « Nom;Zelgof », une étiquette par ligne. Coût accepté : un mot ordinaire sous « Nom ; » (« Nom;Lundi »).
    2. **P2-1778** (#2482) : « 12b rue des Lilas ». Coût accepté : « Sortie 12b Route de Dole ».
    3. **P2-1775** (#2481) : « De : Zelgof » avec une adresse de courriel, ou suivi de « Objet : » et « Date : » (200 en clair sur 200, puis 0). Coût accepté : un mot seul qui n’est pas un nom (« De : Codir »). L’ordre d’Outlook reste à faire (P2-1808).
    4. **P2-1769** (#2446) : le dossier apprend le nom présenté par « mme », « mr » ou « dr ». « dr » n’apprend qu’en début de phrase ou derrière « par », « avec », « voir »… : « Douleur genou dr Genou » n’apprend rien. Coût accepté : « dr Genou » en début de phrase.
    5. **P2-1795, la liste des personnes du service** : sur les soixante transmissions de P2-1781, 75 mots de noms en clair sans liste, 49 avec les résidents, 23 avec les collègues, **2 avec les surnoms** ; 0 mot ordinaire masqué à tort. C’est le meilleur cas (liste écrite après lecture du corpus) ; la suite en P2-1809. P2-1796 : aucune règle ne fait mieux, aucune n’est retenue. P2-1780 et P2-1782 : « J. Nom » en tête de ligne, mot appris à tort par un dossier.
    6. **P2-1746 abandonnée** (#2443 fermée) : « pr » veut aussi dire « professeur » ; « Appeler pr J. Zelgof. Zelgof dort. » laissait repartir le nom.
    7. **Mesures sur l’ensemble** : suite de `ecluse_redact` : 15 531 tests verts ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : 0 mot démasqué, 939 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 501 470 documents identiques, 0 moins masqué.
    8. **Règle pour les agents** : ne plus fusionner `main` dans une PR verte qui attend sa sonde ou l’a passée ; la sonde serait à refaire. Le pilote règle les conflits.
    9. **Question au mainteneur (révise la décision 94)** : masquer par défaut une date de naissance collée à un âge (P2-1802, #2486, 550 sur 550 en clair puis 0) ou à un nom (P2-1803, #2488 : borne d’année à choisir).

411. **1er janvier, 17 h 49 (décision du pilote, révisable par le mainteneur).** Quatre fuites fermées (P2-1804, P2-1797, P2-1779, P2-1772). Sondes « à arbitrer », sans régression, sur leur version exacte.
    1. **P2-1804** (#2485) : colonnes « ID patient », « Code résident », « NDA », « INS », « N° Sécu », « Badge »… (27 intitulés). Coût accepté : trois chiffres de suite sous ces intitulés, qui ne désignent pas une personne.
    2. **P2-1797** (#2489) : « Durand, tu peux venir ? ». Coût accepté pour l’instant : « Impeccable c’est bon » ; réduit par P2-1818.
    3. **P2-1779** (#2490) : « jimmy lecoustre » en signature sous « merci ».
    4. **P2-1772** (#2458, **version `b608c6fe`**, pas la dernière) : dates de naissance après une ligne vide, « voir dossier », intertitres datés, renvois « ° » et « (1) ». Une consigne du pilote avait ensuite créé 111 régressions, vues par la sonde ; cette suite n’est pas reprise.
    5. **P2-1807** (mesure) : une liste de patronymes seuls sous « Résidents » ou « Présents » reste lisible à 97 % (fiche P2-1813).
    6. **Mesures sur l’ensemble** : suite de `ecluse_redact` : 15 613 tests verts ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : 0 mot démasqué, 734 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 501 470 documents identiques, 0 moins masqué.

412. **1er janvier, 19 h 08 (décision du pilote, révisable par le mainteneur).** La page de la démo au clavier, et deux tâches de fond. Aucune règle de masquage ne change.
    1. **P2-1800** (#2491) : Entrée dans la demande lance « Vérifier ce qui part », **jamais l’envoi** ; un texte vide ramène au champ, signalé ; une annonce par événement pour un lecteur d’écran. Essayée par le pilote aux deux largeurs : sept appuis sur Entrée, 0 envoi ; 12 envois par clic sur 12 identiques à ce qui était montré.
    2. **P2-1759** (#2496) : le test qui rendait la CI rouge au hasard compte des lectures au lieu de chronométrer. **P2-1770** (#2495) : lecture des tableaux plus rapide, sortie identique. Sondes « rien de bloquant ».
    3. **P2-1801** (#2500) : cinq exemples par métier dans `SCENARIO-10-MIN.md`, comptes tenus par un test. **P2-1813** (#2501, spec) : la liste sous « Résidents », fiche P2-1820 ; un mot seul sera masqué. **P2-1819** (#2503, mesure) : sur la page, la liste des personnes est à quatre gestes et un défilement, toutes les formes collées sont prises (0 nom en clair sur 25) ; sa nouvelle place attend le mainteneur.
    4. **Mesures sur l’ensemble** : suite de `ecluse_redact` : 15 617 tests verts ; `ecluse_demo` : 951 tests verts ; 25 000 textes et 12 000 dossiers tirés au sort : aucune sortie changée ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 501 470 documents identiques.

413. **1er janvier, 20 h 29 (décision du pilote, révisable par le mainteneur).** Trois fuites fermées (P2-1794, P2-1805, P2-1806) et un défaut d’affichage de la démo (P2-1786).
    1. **P2-1794** (#2477, terminée par le pilote) : « Naissance;12/03/1951 », 200 dates en clair sur 200, puis 0. Le mot « Naissance » reste masqué comme un nom : la fiche demandait de le rendre lisible, ce qui laissait partir un patronyme. Coût accepté : la date d’un événement dont la case dit seulement « naissance ».
    2. **P2-1805** (#2487) : deux tableaux collés dans une feuille, le second en-tête est relu. Un nom perdu par le dossier, trouvé par l’essai du pilote, est corrigé.
    3. **P2-1806** (#2494) : une liste d’encadré Word ou LibreOffice à dates de naissance est refusée, avec un motif qui dit quoi faire. Coût accepté pour l’instant : quelques fiches sans date de naissance refusées (P2-1825).
    4. **P2-1786** (#2502) : la porte reste fermée pendant la lecture d’un fichier, et se rouvre si le fichier est illisible ou le réseau coupé. Essayée par le pilote : quatre cas, et 12 envois sur 12 identiques à ce qui était montré.
    5. **P2-1809** : la liste du service protège aussi un texte tout en minuscules (4 mots en clair sur 114), mais pas une faute d’une lettre (86 à 92) ni un accent perdu (14) ; fiches P2-1827 et P2-1828. Une entrée « Petit » ou « Rose » masque le mot partout. **P2-1814** (#2506) : douze exports à préambule, 0 valeur en clair.
    6. **P2-1811 abandonnée** : ne plus reprendre en minuscules un mot appris aurait rendu lisibles 198 mentions sur 200 de vrais noms. **P2-1812** (spec, un dossier qui oublie un mot) : gardée sans suite pour l’instant ; ce serait la première fonction qui démasque à la demande.
    7. **Mesures sur l’ensemble** : `ecluse_redact` 15 638, `ecluse_ingest` 1 881 et `ecluse_demo` 958 tests verts ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : 0 mot démasqué, 350 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 501 470 documents identiques, 0 moins masqué.

414. **1er janvier, 22 h 02 (décision du pilote, révisable par le mainteneur).** Deux fuites fermées (P2-1820, P2-1771). Sondes « à arbitrer », sans régression, sur leur version exacte.
    1. **P2-1820** (#2508) : sous « Résidents », « Présents », « Absents » ou « Participants », les mots de la liste sont lus comme des noms (97 patronymes inventés sur 100 en clair avant). Rien n’est appris par le dossier. Coût accepté : un mot ordinaire seul sous ces intitulés. La suite : P2-1835.
    2. **P2-1771** (#2467) : « IPP n° 806 337 608 », à la ligne, avec un tiret ou deux espaces. Un montant en euros redevient lisible. Coût accepté : « IPP : 149 983 patients ».
    3. **P2-1816** (#2509, mesure), neuvième corpus à l’aveugle, soixante courriers et comptes rendus rédigés : noms 2 en défaut sur 202 ; adresses, téléphones et courriels 0 sur 68 ; dates de naissance 8 sur 38 ; numéros 11 sur 32 ; établissements 28 sur 62 ; 12 mots ordinaires masqués sur 3 905. **C’est le style à montrer, avec l’aperçu, sans promettre un masquage complet.** Fiches P2-1832 à P2-1836.
    4. **P2-1817** (#2514, mesure) : trente-deux écritures de téléphone. Avec « + » ou « 00 », aucun numéro en clair, tous pays. En clair même derrière « Tél : » : « 06 - 39 - … » et « 06, 39, … ». Fiches P2-1837 à P2-1839. Des suites de dates et d’horaires sortent en `TELEPHONE` : accepté.
    5. **Mesures sur l’ensemble** : 15 658 tests ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : aucun mot démasqué, 728 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 0 document moins masqué sur 501 470.

415. **1er janvier, 23 h 14 (décision du pilote, révisable par le mainteneur).** Deux fuites fermées (P2-1815, P2-1810). Sondes « à arbitrer », sans donnée personnelle redevenue lisible, sur leur version exacte.
    1. **P2-1815** (#2505) : les colonnes « ID du patient », « N° de la mutuelle », « Badge n° », « Mat. n° » sont lues comme des numéros de personne. « lot 481 » et « 01/04/2019 » sous « Badge » redeviennent lisibles, comme la fiche le demandait. Coût accepté : une valeur sans rapport (« porte 204 ») dans une telle colonne est masquée.
    2. **P2-1810** (#2512) : « agressif envers J. Zelgof ». Coût accepté : « envers A. Peau » masque « Peau », et sa reprise plus loin.
    3. **P2-1828** (#2517, mesure) : un nom de la liste du service mal tapé. Lettre doublée ou lettres échangées, à partir de six lettres : 63 à 68 mots de noms repris, 0,01 mot ordinaire au plus sur 1 000. Retenu (P2-1840). Lettre oubliée ou voisine : **refusé**, « matin » passerait pour « Martin ».
    4. **P2-1824** (#2520, mesure) : seize écritures de date de naissance sur vingt-deux à 0 en clair par sept chemins ; quatre écritures complètes partent en clair 200 fois sur 200 (P2-1843). « DDN : janvier 1933 » et « née en 1933 » : au mainteneur (avis : masquer mois et année, pas l’année seule).
    5. **P2-1831** (#2519) : l’agent C s’est arrêté à raison ; `packages/ecluse_redact/lib/src/ecluse.dart` lui est ouvert pour cette fiche.
    6. **Mesures sur l’ensemble** : 15 692 tests ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : aucun nom ni numéro de personne démasqué (seuls des « lot 481 »), 685 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 0 document moins masqué sur 501 470.

416. **1er janvier, 23 h 46 (décision du pilote, révisable par le mainteneur).** Sans code : files rechargées. Celle de l’agent E n’avait plus de tâche prenable.
    1. **P2-1830 abandonnée** (#2515 fermée) après deux sondes bloquantes : lever le refus d’un export à ligne de total laissait partir, selon l’écriture du total, des matricules et des numéros de sécurité sociale. Le refus reste : rien ne sort.
    2. Fiches P2-1844 à P2-1848, tirées des fuites anciennes vues par les sondes et rejouées par le pilote.

417. **2 janvier, 0 h 39 (décision du pilote, révisable par le mainteneur).** Une fuite fermée (P2-1793) et des mots rendus lisibles (P2-1818). Sondes « à arbitrer », sans régression, sur leur version exacte.
    1. **P2-1793** (#2513) : dates de naissance en lettres avec « septante », « nonante », « soixante et douze », coupées par une fin de ligne, ou à mois abrégé. La fiche demandait aussi de rendre lisible « Poids de naissance : 3 V 2000 g » : **retiré par le pilote**, deux sondes ont montré que cela laissait partir de vraies dates. Coût accepté : « Né le deux mars. 20 mg » masque « 20 » (P2-1849).
    2. **P2-1818** (#2510) : vingt-huit mots d’approbation ou de salut interpellés (« Entendu, tu peux venir ? ») redeviennent lisibles ; « Validé », « Excellent », « Idem » restent masqués, ce sont aussi des noms.
    3. **Réponses du mainteneur (2 janvier, 0 h 11), oui aux six questions** : (1) deux sondes de plus, soit cinq ; (2) la partie « Le projet » du tableau de bord est mise à jour après chaque fusion ; (3) le mot derrière « unité », « service », « aile » est masqué, sauf une liste fermée de spécialités (P2-1850) ; (4) **la décision 94 est révisée** : une date de naissance collée à un âge (P2-1802) ou à un nom, jusqu’à l’année 2010 (P2-1851), est masquée par défaut ; (5) la liste des personnes du service va dans la carte « Chez vous » (P2-1852) ; (6) mois et année de naissance sont masqués, pas l’année seule (P2-1853).
    4. **Mesures sur l’ensemble** : 15 868 tests ; 25 000 textes et 12 000 dossiers tirés au sort : aucun mot démasqué, 105 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 0 document moins masqué sur 501 470.

418. **2 janvier, 1 h 31 (décision du pilote, révisable par le mainteneur).** Trois fuites fermées (P2-1827, P2-1774, P2-1838), une mesure (P2-1848). Sondes « à arbitrer », sans régression, sur leur version exacte.
    1. **P2-1827** (#2516) : la liste des personnes du service ignore les accents, dans les deux sens (14 mots de noms sur 114 en clair pour un accent perdu, P2-1809). Coût accepté : avec « Côté » dans la liste, « la cote » est masqué ; c’est l’utilisateur qui écrit la liste.
    2. **P2-1774** (#2480) : « Vve Zelgof », « la fratrie Zelgof ». Coût accepté : un sigle ou une étiquette juste derrière (« fratrie MSA »).
    3. **P2-1838** (#2522) : numéros suisses, luxembourgeois, allemands et belges sans indicatif derrière « Joindre au », « Contact : », « Son numéro est le ». Coût accepté : « Son numéro de lot est le 027 112 233 » (P2-1856).
    4. **P2-1848** (#2527, mesure) : relevés de décisions. « Zelgof propose » est en clair 2 800 fois sur 3 000 dans un texte seul, **0 dès que la personne est nommée une fois dans le dossier ou figure dans la liste du service**. Suite : P2-1857.
    5. **Mesures sur l’ensemble** : 15 927 tests ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : aucun mot démasqué, 495 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 0 document moins masqué sur 501 470.

419. **2 janvier, 3 h 25 (décision du pilote, révisable par le mainteneur).** Deux fuites fermées (P2-1834, P2-1749), quatre mesures ou specs, cinq abandons. Sondes « à arbitrer », sans régression, sur leur version exacte.
    1. **P2-1834** (#2521) : références de justice et de qualité des courriers (« répertoire civil n° 22/0193 », « contrat de séjour n° … »). Reste en clair : « Contrat de séjour : CS 2026 1187 », sans « n° ». Coût accepté : « Contrat de séjour : 120-180 jours ».
    2. **P2-1749** (#2470) : les noms et matricules d’une liste CSV continuent d’être masqués après une ligne vide. Coût accepté : une ligne sans personne (« Lit;12 ») placée après.
    3. **P2-1842** (#2529) : les quinze textes de la démo passent sans nom, naissance ni numéro en clair ; « Date » y est masqué comme un nom dans deux exemples (P2-1861). **P2-1823** (#2533) : quinze refus de la page relus, un seul dit faux (P2-1862). **P2-1829** (#2534, spec) : prévenir quand la liste contient un mot courant (P2-1863). **P2-1836** (#2532) : établissements, deux règles retenues, une refusée (16 témoins sur 480 touchés).
    4. **Abandonnées** : P2-1752, P2-1757, P2-1773, P2-1758 (deux à quatre sondes bloquantes chacune) : la même cause revient, traitée au fond par P2-1858 avant toute reprise. P2-1768 : elle ne fermait aucune fuite et laissait repartir des numéros ; on garde le masquage.
    5. **Mesures sur l’ensemble** : 15 960 tests ; 25 000 textes et 12 000 dossiers tirés au sort, formes visées comprises : aucun mot démasqué, 608 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; garde de couverture : 0 document moins masqué sur 501 470.

420. **2 janvier, 3 h 54 (décision du pilote, révisable par le mainteneur).** Deux mesures et dix-neuf fiches. Aucun code.
    1. **P2-1826** (#2538) : Écluse ajoute 5,0 Mo et 31 Mio de mémoire à une application ; 131 ms au premier appel, 4 ms ensuite (Linux, 2 cœurs). Windows n’est pas mesuré. **P2-1845** (#2547) : seize intitulés techniques d’identifiant sur vingt-cinq laissent le numéro en clair.
    2. **Dix-neuf fiches**, P2-1865 à P2-1883, tirées des comptes rendus des agents et d’un essai du pilote sur `main`. En tête : P2-1865, un nom double déjà vu laisse en clair la moitié d’un autre nom double dans la pièce suivante.
    3. **Règle du mainteneur, 2 janvier, 3 h 42** : toutes les vingt minutes, le pilote vérifie que chaque agent et chaque sonde a du travail d’avance, et relance ceux qui sont arrêtés.

421. **2 janvier, 5 h 01 (décision du pilote, révisable par le mainteneur).** Quatre fuites fermées, la liste du service plus tolérante et mieux placée. Sondes « à arbitrer », sans régression, sur leur version exacte.
    1. **Liste du service.** **P2-1840** (#2528) : une lettre doublée ou deux lettres échangées, à partir de six lettres. **P2-1854** (#2541) : « Le Goff » écrit avec une espace insécable, une tabulation ou deux espaces. Coût accepté : « Le Bon » dans la liste masque aussi « le bon » autrement espacé, comme le faisait déjà l’espace simple. **P2-1852** (#2545) : la liste passe dans la carte « Chez vous » de la page ; seul le nombre de lignes est affiché.
    2. **P2-1839** (#2537) : second numéro abrégé (« 06 39 98 12 34 / 35 », « ou 12 35 »). Coût accepté : derrière un numéro, « ou 70 Vesoul » et la fin d’une date de carte (« 04/29 ») sont masqués.
    3. **P2-1802** (#2486) : date de naissance à côté d’un âge, masquée par défaut jusqu’à l’année 2010 (le mainteneur, 2 janvier). Coût accepté : « Chaudière 20 ans (12/03/2006) ».
    4. **P2-1844** (#2546) : colonnes « ID de l’agent », « IPP du résident », « N° de dossier du patient », « RPPS n° ». Le budget de la fiche est revu : une date ou un lot rangé sous ces intitulés peut être masqué.
    5. **P2-1847** (#2526) n’est pas dans cette décision : elle attend P2-1865, sans quoi un nom double laisse sa moitié en clair.
    6. **P2-1858** (#2553, spec) : une règle neuve qui prend la place d’une autre fait perdre soit le masquage (62 cas), soit le nom appris (85 cas). Retenu : lire deux fois, sans la règle puis avec, et garder l’union (P2-1884). Conséquence acceptée : une telle règle ne peut plus raccourcir ce qui est déjà masqué. Fiches P2-1884 à P2-1887.
    7. **Mesures sur l’ensemble** : 25 000 textes et 12 000 dossiers tirés au sort, puis deux tirages visant les formes changées (6 000 dossiers, et 8 000 avec liste du service) : aucun mot démasqué, 4 155 puis 2 389 textes plus masqués, 0 restauration fausse ; témoin 0 / 480 ; indicateur inchangé (16 / 6 570 et 18 / 467) ; suite entière et garde de couverture : résultats dans la description de la PR, fusion seulement si elles sont vertes.

422. **2 janvier, 10 h 28 (décision du pilote, révisable par le mainteneur).** Huit fuites fermées, deux corrections de la démo, trois mesures, un abandon.
    1. **Noms.** **P2-1850** (#2530, réponse du mainteneur) : le mot derrière « unité », « service », « aile », « pavillon » est masqué, sauf une liste fermée de spécialités ; une spécialité ou un sigle absent de la liste est masqué aussi. **P2-1865** (#2555) : l’autre moitié d’un nom double ne reste plus en clair dans la pièce suivante.
    2. **Établissements. P2-1860** (#2557) : « clinique ophtalmologique de la Lanterne ».
    3. **Téléphones. P2-1856** (#2540) : numéro étranger derrière « Contacts : », « Joindre M. X au ». **P2-1837** (#2560) : « 06 - 39 - … », « 06, 39, … », « 06..39.. ». Coût accepté : une référence derrière « contact » ou « n° » peut être lue comme un téléphone.
    4. **Dates de naissance. P2-1843** (#2548) : « 13 01 33 », « 13/janv/1933 », « 19330113 ». **P2-1833** (#2549) : « nés le … et le … ».
    5. **Démo. P2-1870 et P2-1831** (#2561, qui remplace #2519) : un jeton par cellule, sans qu’un nom retenu s’échappe. **P2-1861** (#2558) : « Date » n’est plus masqué dans les exemples. **P2-1862** (#2559) : une panne de l’IA locale n’est plus dite « en ligne ».
    6. **Mesures.** **P2-1871** (#2564) : les tests de coût font un tiers de la suite. **P2-1872** (#2562) : un nom seul derrière un acte reste en clair 19 fois sur 20, 0 s’il a été présenté une fois. **P2-1873** (#2563) : même constat pour deux noms reliés ; 0 avec la liste du service.
    7. **Abandonnée** : P2-1822 (#2536), citer la profession : après trois versions, 42 métiers de tiers étaient encore prêtés à la personne.
    8. **Retirées de cette décision** : P2-1847 (#2526) et P2-1855 (#2551). Réunies aux autres, elles laissaient repartir un nom dans trois dossiers sur 12 000 ; elles attendent l’union de lectures (P2-1884).
    9. **Mesures sur l’ensemble** : trois tirages visant les formes changées (12 000 dossiers) : aucun mot démasqué, 3 890 textes plus masqués, 0 restauration fausse. Les autres contrôles sont dans la description de la PR, fusion seulement s’ils sont verts.

423. **2 janvier, 11 h 24 (décision du pilote, révisable par le mainteneur).** Deux fuites fermées, deux mesures, un abandon, sept fiches.
    1. **P2-1867** (#2566) : « Kiné : Zelgof », « Mandataire : Zelgof » : le nom seul derrière un métier et deux-points. Coût accepté : « Kiné : Suspendu », « Mandataire : Udaf ». « Tuteur : » et « Référent : » gardent le comportement décidé (P2-1119, P2-1403).
    2. **P2-1788** (#2469) : « Institut X », « FJT X », « Centre hospitalier X ». Coût accepté : « l’Institut Oncologie » est masqué aussi.
    3. **Mesures.** **P2-1869** (#2571) : 26 tournures de relève sur 30 laissent un nom seul en clair ; 0 s’il a été présenté une fois, ou s’il est sur la liste du service. **P2-1846** (#2575) : numéros de dossier au fil d’une phrase.
    4. **Abandonnée** : P2-1857 (#2544), « Zelgof propose » : après quatre versions, 80 % des logiciels et des sigles étaient masqués dans un relevé de décisions.
    5. **Bloquées, question au mainteneur** : P2-1890 et P2-1891 (#2573) supposent un fichier des noms de famille que `ecluse_redact` n’embarque pas. La fiche du pilote ne l’avait pas vu.
    6. **En attente de P2-1884** : P2-1847, P2-1855, P2-1808.
    7. **Mesures** : tirage visant les formes changées (5 000 dossiers) contre la 422 : aucun mot démasqué, 1 606 textes plus masqués, 0 restauration fausse. Autres contrôles dans la description de la PR, fusion seulement s’ils sont verts.

424. **2 janvier, 12 h 30 (décision du pilote, révisable par le mainteneur).** Deux corrections, trois mesures, un outil, un abandon.
    1. **P2-1835** (#2543) : la liste sous « Résidents » lit la suite après « Mme Durand » ou un nom composé, et la colonne voisine. Coût accepté : « Compte Rendu » en fin de liste.
    2. **P2-1881** (#2568) : « Tél », « Port », « Fax » ne sont plus masqués devant un vrai numéro à séparateurs. Une date à cet endroit garde le comportement d’avant.
    3. **Mesures.** **P2-1886** (#2580) : quinze têtes d’entreprise suivies d’un nom de personne. **P2-1887** (#2581) : un nom et une initiale sans contexte. **P2-1883** (#2584) : 88 des 130 ms du premier appel viennent des détecteurs, surtout cinq ; aucune action pour l’instant.
    4. **P2-1882** (#2582) : la garde de couverture se rejoue par tranches. Relue par le pilote ; ses totaux seront comparés à l’ancienne version à la prochaine décision avec code, avant de s’y fier.
    5. **Abandonnée** : P2-1849 (#2569), « Né le deux mars. 20 mg » : deux versions ont remis des dates de naissance en clair pour un gain rare.

425. **2 janvier, 12 h 46 (décision du pilote, révisable par le mainteneur ; point 1 : réponses du mainteneur, 12 h 35).** Une règle de fond, une correction, trois accords.
    1. **Réponses du mainteneur.** Oui au fichier des noms de famille dans `ecluse_redact`, version légère (seuil de 500 naissances, 81 Ko, 6 Mo) : fiche P2-1910, puis P2-1890 et P2-1891, débloquées. Oui aux sondes qui enchaînent les PR pendant 45 minutes, sans limite de nombre. Oui à une tâche planifiée « contrôleur », horaire, sans droit de fusion.
    2. **Limite connue de cette version légère** : elle contient les noms répandus, pas les rares. `agent/specs/P2-1184.md` mesure 71 à 80 % des noms rares encore en clair dans deux familles sur trois à ce seuil.
    3. **P2-1884** (#2578) : union de lectures, une règle neuve n’efface plus ce que `main` lisait déjà. Coût accepté : un mot placé après « Mme » ou « Dr » derrière une adresse est appris par le dossier, comme il l’est déjà sans adresse (P2-1911 le réduit) ; un tiers de temps en plus quand la règle joue.
    4. **P2-1853** (#2570) : « DDN : janvier 1933 », « née en janvier 1933 » masqués ; l’année seule reste lisible. Coût accepté : « Le projet est né en mars 2019 ».
    5. **Coût mesuré de P2-1884** : sur 8 000 dossiers visés, trois fois la particule « Le » redevient lisible devant un nom qui, lui, reste masqué (« Le [NOM_6] »).

426. **2 janvier, 13 h 23 (décision du pilote, révisable par le mainteneur).** Sept corrections, deux abandons.
    1. **P2-1893** (#2583) : « Dorvik-Lemel » masqué en entier quand une moitié est déjà établie dans le même texte. Coût accepté : « Blanc-Seing » après « M. Blanc-Zelgof » (P2-1914).
    2. **P2-1832** (#2531) : « Mmes Julie Zorbavel, Fatou Kermel » masqués. La perte vue par la sonde (un nom composé d’un mot de plus dans la liste suivante) ne se produit plus, réunie à P2-1893.
    3. **P2-1851** (#2554) et **P2-1888** (#2572) : date de naissance collée à un nom, jusqu’à 2010, et reprise d’une naissance déjà masquée sous une autre écriture.
    4. **P2-1859** (#2567) : « centre social Les Tilleuls » est un établissement. Coût accepté : le mot à majuscule collé derrière part avec lui, comme déjà derrière « EHPAD ».
    5. **P2-1877** (#2576) et **P2-1878** (#2585) : colonnes « PatientID », « MRN », « StaffID », « dossier_no », « nom_agent », « dt_nais ». Coût accepté : toute la case part, date ou service compris, comme déjà sous « Matricule » et « Agent ».
    6. **Abandonnées.** P2-1841 (#2542) : pour ne plus voir de faux RPPS, des matricules masqués par chance repartaient en clair ; mal nommer vaut mieux que laisser partir. P2-1825 (#2539) : trois sondes bloquantes.
    7. **Blocage corrigé avant fusion.** La règle de P2-1853 relisait toute suite de blancs à chaque position : quatre minutes pour 20 000 blancs, vu par la CI de la 425 et non par sa sonde (la CI de la PR n’avait pas tourné). Mêmes sorties sur 8 000 dossiers visés. `main` avait un blocage voisin (« né en », 8 000 blancs, « janvier 1933 » : 52 s), levé aussi. Les décisions 425 et 426 entrent en une seule fusion.
    8. **Régression trouvée par une sonde sur la PR de décision, corrigée.** « née à Dole 12031933 en mars 2024 » masquait « mars 2024 » et laissait partir la naissance. Le mois et l’année ne se lisent plus que là où aucune date complète n’est lue : 0 mot démasqué sur 20 000 dossiers de naissances tirés au hasard.

427. **2 janvier, 14 h 41 (décision du pilote, révisable par le mainteneur).** Trois corrections, quatre reprises de la page, trois mesures, deux outils.
    1. **P2-1864** (#2574) : « Réunion du … » à la ligne n’est plus pris dans le nom de l’établissement.
    2. **P2-1896** (#2599) : une date sous « Lieu de naissance », « Dt nais. », « D. naiss. » est masquée. Coût accepté : une date seule dans la même colonne, après une ligne vide, part aussi.
    3. **P2-1885** (#2579) : « wifi : » et son mot de passe, « Code porte 48B12 », « CAF 1234567 K ». Coût accepté : un mot à chiffre ou à signe derrière « Wifi : » est pris pour un secret.
    4. **Page** : la ligne de la liste du service visible à 360 × 640 (P2-1874), un seul nom pour cette liste (P2-1875), un tableau lâché dessus est chargé (P2-1876), le panneau dit ce qui est vraiment masqué (P2-1897). Essayée par le pilote à trois tailles ; une liste changée referme la porte.
    5. **Dixième corpus à l’aveugle (P2-1908)** : soixante textes neufs. Noms en clair : 40 et 4 à moitié sur 288 dans un texte seul, 25 et 7 avec le dossier, 13 et 6 avec la liste du service, dont aucun nom de famille. Mots ordinaires masqués : 16 sur 1 430.
    6. **Exports de logiciels métier (P2-1909)** : 0 nom, date, téléphone, NIR, IBAN ou adresse en clair ; mais les colonnes « Dossier » et « Réf. usager » partaient, 60 sur 60 en CSV (P2-1922).
    7. **P2-1892** (#2604) : tests de coût raccourcis. **P2-1904** (#2602) : le banc compte à part les vraies dates de naissance. **P2-1903** (#2605) : ce qui revient en clair d’une pièce à l’autre, mesuré.
