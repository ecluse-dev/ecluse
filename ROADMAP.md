# Roadmap Écluse

Écluse vise un coin de marché que personne n'occupe : **open source ET
spécialisé français/européen ET mobile/on-device ET audit AIPD**. Les
gateways génériques (Presidio, Grepture, LLM Guard) couvrent la largeur ;
Écluse couvre la profondeur réglementaire locale. Chaque jalon ci-dessous
pousse dans cette direction plutôt que vers la généralité.

Statut : 🟢 fait · 🟡 en cours · ⚪ à venir · ⛔ gelé

**Définition du vert (décision 89, 9 décembre 2026).** Une puce passe au vert
quand son **critère écrit** est rempli ; la limite qui reste est **écrite dans la
puce**, pas passée sous silence. Un vert ne dit pas « sans reste » : il dit « ce
qui est promis ici est tenu », et le détail des limites fait foi dans
`LIMITES.md`. Une puce jaune a un critère écrit pas encore rempli ; une puce
blanche n'est pas commencée ; une puce gelée attend un besoin client ou une
décision du mainteneur.

---

## Périmètre d'entrée — arbitrage de juillet 2026

Décision structurante, posée avant les phases : **quels formats Écluse
accepte-t-il en entrée ?** Elle conditionne ce qui est développable et ce
qui ne le sera pas.

### HORS PÉRIMÈTRE : image et manuscrit

Photos, scans, PDF-image, écriture manuscrite : **non traités**.

- **Raison technique.** OCR et HTR (reconnaissance de manuscrit) injectent
  des erreurs de lecture. Un NIR mal lu échoue à sa clé mod 97 → il est
  rejeté comme invalide → **il fuit en clair**. La validation structurelle,
  meilleur atout d'Écluse, se retourne en mécanisme de fuite silencieuse
  dès qu'elle s'applique à du texte deviné. Un modèle de vision lit mieux
  le manuscrit qu'un OCR classique, mais il hallucine des chiffres
  plausibles : même fuite, moins détectable.
- **Raison produit.** Une image contient des éléments identifiants **non
  textuels** — signature, tampon, en-tête, logo d'établissement, visage —
  qu'aucun pipeline OCR ne « lit ». Couvrir l'image sans les traiter
  produit un faux sentiment de sécurité, la faille n°1 de
  `LIMITES.md`.
- **Raison prospection.** Besoin non validé : 1 confirmation (#1), 1 « je
  ne sais pas » (#2). Et aucun des deux chantiers concrets nommés par #2
  — retranscription de réunions, contrats RH — n'est manuscrit.
- **Posture assumée**, à écrire dans la doc publique : « Écluse ne traite
  ni le manuscrit ni l'image. » Annoncer une couverture qui rate un
  identifiant sur cinq est pire que ne rien annoncer.

### DANS LE PÉRIMÈTRE

**1. Fichiers texte natifs** — PDF texte, txt, markdown par défaut ; docx, odt,
xlsx et ods en option, activés par l'application (décisions 197 et 217, P2-780,
P2-817).

Extraction avec offsets fiables, aucune erreur d'entrée, pipeline existant
applicable tel quel. C'est du travail d'intégration, pas de recherche.

> ⚠️ **Garde-fou obligatoire** : détecter le PDF-image (couche texte vide
> ou quasi vide) et **refuser explicitement le document**. Ne jamais rendre
> un « rien à masquer » sur un fichier non lu — c'est la forme la plus
> vicieuse de la faille n°1.

**2. Vocal**, sous condition non négociable : **transcription 100 % locale**.

- Aucun son ne part vers un serveur externe. Sinon, pas de vocal du tout.
- La dictée « système » (bouton micro du clavier) est **exclue** : aucune
  maîtrise du comportement, le son peut partir chez Google/Apple. Écluse
  doit embarquer son propre moteur.
- Candidats techniques, à évaluer le moment venu : **Vosk** (léger, pensé
  mobile/embarqué, bons modèles FR — a priori le plus proche de l'ADN
  on-device) ou **whisper.cpp** (meilleure qualité, modèle plus lourd).
  Ne pas se fier à une app grand public en « on-device optionnel » : il
  faut une brique sans fallback cloud caché.
- **Limite honnête à documenter** : la transcription introduit des erreurs
  sur les chiffres, comme l'OCR. Les noms et le contexte survivent mieux
  que les identifiants numériques. À signaler à l'utilisateur, pas à
  masquer sous une promesse lisse.
- Argument de vente que les concurrents génériques (texte only) ne font
  pas : « même votre voix ne quitte jamais l'appareil ».
- Coût assumé : modèle plus lourd, qualité parfois moindre = prix de la
  confidentialité, justifié ici.

**Principe gravé** : « si dictée il y a un jour, elle sera locale, ou elle
ne sera pas. »

---

## Phase 1 — Le sas minimal vendable

Objectif : qu'un premier design partner l'utilise en production.

- 🟢 Détecteurs à validation structurelle : NIR, RPPS, IBAN FR
- 🟢 Résolveur de chevauchements (`resolveOverlaps`)
- 🟢 Normalisation avant détection (`digit_compaction`) — espacements
  irréguliers, NBSP, tabulations
- 🟢 Harnais de benchmark reproductible vs Presidio. Côté Écluse (moteur
  seul, identifiants, corpus v3, 1 000 documents, graine 42) rejoué le
  22 décembre 2026 : 871 sur 871, aucun faux positif. **Presidio n'a pas été
  rejoué à cette date** : ses chiffres dans `bench/README.md` datent de
  novembre
- 🟢 `ecluse_redact` — pseudonymisation réversible, map jamais sérialisée
- 🟢 `ecluse_demo` — trajet complet en 4 panneaux, réversibilité prouvée
- 🟢 `ecluse_audit` — journal chaîné horodaté, branché en option sur
  `Ecluse.redact` (P2-96 ; `agent/specs/P1-08-audit.md`, `agent/specs/P2-95.md`)
- 🟢 Détecteurs prioritaires : 🟢 FINESS (collision SIREN assumée), 🟢 INS,
  🟢 téléphone FR et email durcis (octobre 2026) ; 🟢 ADELI (`AdeliDetector`,
  avec le mot « ADELI » accolé ; algorithme de clé non vérifié, voir
  `LIMITES.md` § 2 et `agent/specs/P1-06-adeli.md`)
- 🟢 Secret scanning (clés API, tokens) — parité avec les gateways génériques
  (`SecretDetector`, spec `agent/specs/P1-07-secrets.md`)
- 🟡 Publication de l'article de benchmark — brouillon `bench/ARTICLE.md`,
  relecture du mainteneur attendue
- 🟢 **Import de fichiers texte natifs** — `ecluse_ingest` livré pour
  txt, md et PDF à texte natif avec garde-fou PDF-image ; docx, odt, xlsx et
  ods en option, refusés tant que l'application ne les active pas (P2-780,
  P2-810, P2-816)
  (`agent/specs/P1-09-pdf.md`, limites dans `LIMITES.md` § 4). Rend la
  démo nettement plus concrète — « déposez votre compte rendu, regardez ce
  qui ressort ». **Refus ajoutés au PDF** : plus de huit niveaux de formulaires,
  motifs ou procédures de glyphe de polices Type3 → `imbrication_excessive`
  (P2-466, #834). **Limites écrites** (`LIMITES.md` § 4) : une police Type3 dont
  un glyphe cite une autre ressource peut faire **perdre du texte sans refus**
  (constat P2-497, #857 ; le refus proposé, #859, n'est **pas fusionné**), et
  une police Type3 sans `/Resources` est comptée à tort comme un niveau
  (sur-refus connu)

## Phase 2 — La profondeur qui rend seul

Objectif : occuper le coin vide de la carte.

- 🟡 Export AIPD (registre de traitement pré-rempli) : agrégat factuel du
  journal d'audit (`AuditExporter.agrege`, seuil « moins de 5 », mentions
  d'honnêteté) ; **rendu par case** sous les trois rubriques du modèle d'AIPD de
  la CNIL, sans reprendre son texte (`AipdRendu`, P2-329 puis P2-441) ; rapport
  d'activité HTML hors ligne pour le DPO (`RapportDpo`, P2-422). **Matière
  première, pas un registre** : les cases de finalité, de destinataires, de
  durées et de droits sont rendues vides, « au responsable de traitement », et
  chaque texte type porte « à valider par le responsable de traitement ». Reste
  pour le vert : la **relecture par une référente RGPD ou un DPO** (P2-97, tâche
  humaine), jamais faite ; le PDF du modèle de la CNIL n'a pas été relu depuis une
  session d'agent (`agent/specs/P2-420.md`)
- ⛔ NER local embarqué : **STOP** le 8 novembre 2026 (P2-90). Le candidat
  mesuré (P2-89) gagne 3,3 points de fuite sur l'adversarial (seuil 5) et
  marque 46,5 % des documents témoins (seuil 1 %). Les détecteurs
  heuristiques restent la voie de détection des noms et adresses. Chantier
  gelé ; il ne rouvre que sur un besoin client ou un nouveau candidat,
  mesuré avec `bench/ner_predict.py`.
- 🟢 Généralisation géographique (`ecluse_reid`, `ecluse_reference`) : un lieu
  trop précis est remplacé par une zone plus large, **commune → département →
  région → France**, pour réduire la ré-identification par recoupement. Repérage
  des communes par table (gazetteer INSEE), **sans NER** (gelé, voir plus bas).
  Proposée par le rapport de risque, appliquée **seulement sur demande de
  l'application** (P2-91, P2-92), relue au même palier (P2-116), palier région
  livré (P2-447, P2-448). Mode irréversible, distinct de la pseudonymisation.
  **Limites écrites** : le palier région n'est calculable que pour 14 régions
  sur 18 ; les régions 06 (Mayotte), 11 (Île-de-France), 84 (Auvergne-Rhône-Alpes)
  et 93 (PACA) sont **refusées**, car Paris, Lyon, Marseille et Mayotte n'ont pas
  de population complète dans les données (leur département est aussi refusé :
  « non évaluable ») ; pas de niveau « grande zone » (Nord, Sud, Est, Ouest) ;
  les arrondissements ne sont pas modélisés ; le palier région ne se combine pas
  avec une profession (`LIMITES.md` § 7)
- 🟡 Score de ré-identification du texte (estimation F livrée dans
  `ecluse_reid` pour profession de santé, lieu et âge ; branchée dans
  `Ecluse.redact` comme rapport de risque, **désactivé par défaut**, avec
  suggestions de généralisation appliquées seulement sur demande — P2-04, P2-91,
  P2-92) : indice de risque (élevé/moyen/faible) calculé sur l'ensemble du texte,
  même sans identifiant direct (logique k-anonymat rendue visible). Aide à la
  décision pour le DPO, **pas une garantie d'anonymat**. Depuis P2-471, une
  liste fermée de fonctions du médico-social et la mention d'une mesure de
  protection sont **signalées sans être chiffrées** (aucune donnée d'effectifs) ;
  rappel et faux signalements mesurés (P2-476, #835), trait d'union
  (« moniteur-éducateur ») et exclusions de faux signalements (« tuteur de
  stage », tutelle d'une institution) ajoutés (P2-481, #840).
  Reste pour le vert : plusieurs personnes dans un document (aujourd'hui « non
  évaluable » pour deux QI du même type) ; professions hors des quatre listées
  (infirmiers, kinésithérapeutes, éducateurs : données d'effectifs à fournir) ;
  combinaisons de quasi-identifiants. L'**explication** du rapport est exposée
  à la demande par `RiskReport.expliquer(reference)` (P2-862) : elle n'explique
  que les quasi-identifiants repérés, la démo ne l'affiche pas encore (P2-863),
  et l'application ne doit pas l'envoyer au LLM ni la journaliser
  (`LIMITES.md` § 7). « Aucun quasi-identifiant détecté » n'est pas un risque
  faible
- 🟢 Pseudonymes cohérents et **cloisonnés par l'état** (`Dossier` en mémoire,
  règles N1/N2 ; voir `LIMITES.md` § 5.3) : même entité → même jeton au sein
  d'un dossier (le LLM garde le fil) ; chaque dossier a **son propre état**, sa
  table et sa numérotation (option C0 de `DECISIONS.md`). **Limite écrite** : la
  numérotation repart à 1 dans chaque dossier, donc deux personnes de dossiers
  distincts portent le **même** jeton (`[NOM_1]`) : les jetons ne permettent pas
  de dire que deux dossiers parlent de la même personne, mais **ils ne sont pas
  non plus indistinguables entre dossiers**. Aucun cloisonnement par décalage
  ou par jetons opaques (C1, C2) tant qu'un tiers qui recoupe des dossiers n'est
  pas une menace confirmée
- 🟢 Généralisation multi-dimensions : le principe géographique est étendu aux
  autres indices, **toujours sur demande de l'application, jamais par défaut,
  irréversible**. Âge exact → palier ; **date de naissance → mois-année, année,
  tranche d'âge ou décennie** (P2-445, date de référence fournie par l'appelant,
  aucune horloge) ; pathologie → catégorie. **Pathologies** : nomenclature
  Orphanet (CC BY 4.0) embarquée et lue (`RareDiseaseCatalog`), table maison des
  pathologies fréquentes validée cliniquement (P2-110), repérage avec
  rattachement à une personne et négation, signalé dans le rapport de risque
  **sans être compté**, généralisable en catégorie (P2-111 à P2-135,
  `LIMITES.md` § 3). **Maladies rares masquées** et restaurables quand
  l'application passe le catalogue (P2-143) ; les pathologies fréquentes restent
  en clair. Chaque généralisation appliquée peut être **journalisée** (dimension
  et palier, jamais la valeur : P2-446) **si l'application appelle les fonctions
  « journalisées »**. **Limites écrites** : le rapport de risque ne relit que la
  tranche d'âge d'une date relâchée ; une date d'événement (hors naissance) n'est
  pas généralisée (`LIMITES.md` § 7)
- 🟡 Date de naissance déduite d'un âge (« Mme X, 14/03/1958, 68 ans »), **sur
  option, désactivée par défaut** (P2-474, #832 ; option de la démo et du sas,
  P2-475 et P2-488, #846). Elle exige une **date de référence fournie par
  l'appelant** (`dateDeReference`) : sans elle, la règle est inactive et
  71,5 % des dates de naissance implicites de la mesure P2-470 (143 sur 200)
  partent en clair par `Ecluse.redact`, la démo et le sas ; avec elle, 0 %
  (0 sur 200 ; les deux chiffres rejoués le 25 décembre 2026 sur `49375cf6`). Reste pour le vert : la sonde de #846 mesure plus de 10 % de
  faux positifs dans sept familles de témoins, et l'activation par défaut
  attend que chacune passe sous 10 % ; une date et un âge sans personne
  désignée, un nom inconnu du détecteur de noms et une personne sur une autre
  ligne restent en clair (`LIMITES.md` § 5.2.5). Témoins synthétiques écrits
  pour la règle : aucune fréquence réelle
- 🟢 Textes sans casse ordinaire (P2-117 à P2-145) : un texte tout en
  minuscules (dictée transcrite, message tapé vite) ou tout en capitales
  laissait fuir noms, adresses et établissements. Détecteurs dédiés,
  mesurés sur corpus synthétiques : fuite globale au caractère 0,0 % en
  minuscules comme en capitales (corpus réaliste ; au départ 64 % et 14,8 %,
  non rejoués). `Ecluse.redact`, 400 documents, graine 42, rejoué le
  22 décembre 2026 : `bench/generate_corpus_flou.py`,
  `bench/variantes_casse.py`, `bin/run_redact_bench.dart` (`ecluse_redact`),
  `bench/score_flou.py`. **Ces corpus ont servi à régler les détecteurs** : sur
  un corpus écrit sans les lire, 22,1 % des caractères de noms et d'adresses
  passaient encore au rejeu du 25 décembre, `49375cf6` (`agent/specs/P2-892.md`). Avertissement si le texte n'a
  aucune majuscule. **Limites écrites** : une voie sans code postal
  ni indice en minuscules (« rdv au 3 route de vellexon ») n'est pas détectée,
  choix assumé pour ne pas masquer « 3 chemin de fer » ; un patronyme seul sans
  civilité reste un cas ouvert (`LIMITES.md` § 5)
- ⛔ Routage on-device / cloud selon la sensibilité : **gelé**. Spec complète
  (`agent/specs/P2-327.md`), **aucun code**. Le routage n'entre pas dans l'offre
  tant qu'aucun pilote ne le demande (`DECISIONS.md`, réponses du 29 novembre,
  point 12) ; il se rouvre sur un cas client
- ⛔ **Transcription vocale locale** : **gelée** (décision 89), avec ses
  conditions non négociables (périmètre d'entrée ci-dessus). Moteur retenu :
  **whisper.cpp**, dans un **dépôt à part** (P2-10, P2-99) ; Vosk n'est qu'un
  repli. Le GO/STOP du mainteneur n'est pas rendu et aucun code vocal n'existe.
  Les préparations en Dart pur sont faites (détecteurs de casse, nombres dictés
  en lettres, corpus transcrit). Se rouvre sur un client qui dicte. Elle
  débloquerait le cas d'usage n°1 identifié en entretien : la retranscription de
  réunions, y compris CA et CSE
- 🟡 Mode « aperçu + validation en un clic » (composant `Apercu` livré ; la
  **démo en a une interface**, `api/apercu`, mais aucun test avec des
  utilisateurs) : avant l'envoi à l'IA, l'utilisateur voit ce qui a été détecté
  et sera masqué (« 2 noms, 1 NIR repérés »), et valide d'un clic. Reste pour le
  vert : un test avec de vrais utilisateurs. L'aperçu de la démo montre aussi la
  consigne, et un refus y laisse une entrée dans le journal (P2-637, P2-679).
  **⚠️ C'est une OPTION de confort, PAS le mode par défaut** (arbitrage
  issu de l'entretien #2 : « il faut que ce soit embarqué, que ce soit
  transparent… on ne se pose pas de questions, et go »). Le défaut est
  invisible et automatique. À fournir comme composant que les apps
  clientes intègrent ; une interface Écluse autonome relève de la phase 3.

## Phase 3 — Distribution et élargissement européen

Objectif : transformer les concurrents en canaux, étendre la douve.

**Autres langages gelés (décision 89).** Les puces qui ouvrent un autre langage
que Dart (adaptateurs, SDK, extension de navigateur) sont **gelées** : rien n'est
écrit, rien n'est promis. Le sas local expose déjà `POST /v1/redact` et
`/v1/restore` (`packages/ecluse_demo/README.md`) qu'un client d'un autre langage pourrait appeler ;
ce n'est pas un SDK.

- ⛔ Adaptateurs : recognizer Presidio-compatible (Python), middleware LiteLLM
  (Python), plugin Gravitee (Java) — gelés ; Presidio ne sert aujourd'hui qu'au
  benchmark
- ⚪ Identifiants européens : NISS (BE), AVS (CH), Steuer-ID (DE) — **en bas de
  la liste** : aucun détecteur, aucun signal client ; chaque algorithme de clé
  doit d'abord être confirmé par une source citée
- ⛔ SDK JS/TS — gelé. Un essai de compilation vers JavaScript existe (spec
  P2-443 § 1) : le moteur compile, le chargement des données de référence
  (`dart:io`) bloque ; rien n'est préparé
- ⛔ SDK Python (là où sont les devs IA) — gelé ; reporté de la phase 2 le
  5 novembre 2026 (distribution, comme le SDK JS/TS)
- ⚪ Offre cloud managée (dashboard d'audit, Stripe, SLA) : seule brique
  locale présente, le rapport HTML hors ligne pour le DPO ; aucun service,
  aucun réseau, aucune facturation
- ⚪ Chatbot de support « propulsé par Écluse » (dogfooding = démo vivante) —
  reporté de la phase 2 le 5 novembre 2026 : il dépend d'un LLM tiers et
  n'apporte rien avant l'offre
- ⛔ Vitrine grand public (extension navigateur gratuite devant ChatGPT) :
  alerte l'internaute qui s'apprête à envoyer des données sensibles
  (ex. résultats d'analyses médicales). Répond au problème réel de la
  pénurie de médecins — les gens exposent leurs données de santé aux
  IA. PRINCIPE : la protection de base est gratuite pour tous, jamais
  derrière un paywall (faire payer la sécurité = contresens éthique et
  commercial pour un produit de vie privée). Rôle = vitrine, preuve,
  communauté — PAS source de revenu (le B2C confidentialité ne paie
  quasi jamais). Le revenu vient des pros/éditeurs. Un éventuel palier
  payant particulier porterait sur le confort (historique, sync,
  modèle local), jamais sur la protection elle-même.

---

## Principes directeurs

- **Profondeur locale, pas largeur générique.** Ne pas devenir « une
  gateway PII de plus ». Chaque entité FR/EU validée structurellement
  creuse l'écart.
- **Un périmètre refusé est un périmètre tenu.** Mieux vaut annoncer que
  l'image et le manuscrit ne sont pas traités que de les couvrir mal.
  L'honnêteté sur les limites est une mesure de sécurité, pas une posture.
- **Le mode par défaut est invisible et automatique.** Embarqué,
  transparent, zéro frottement. Toute étape de validation humaine est une
  option, jamais le chemin nominal.
- **Réversibilité en première phrase.** Écluse *pseudonymise* et restaure
  localement ; il ne détruit pas. Le malentendu « anonymisation
  destructive » est le premier à lever dans tout pitch.
- **Le benchmark public grandit avec le produit.** Actif marketing
  permanent ; à chaque entité ajoutée, réétendre la comparaison. Chaque
  format dégradé rencontré rejoint le corpus.
- **Les design partners guident les priorités.** Un client qui paie
  réordonne cette liste mieux que la liste elle-même. La règle « rien
  d'avancé avant un signal de paiement » a été levée en septembre 2026,
  de façon proportionnée : les garde-fous de sécurité restent (critère
  GO/STOP avant toute ouverture à l'image, mesure avant correction,
  manuscrit exclu).
- **Deux modes, pas un.** *Pseudonymiser* (réversible, pour les
  identifiants : on restaure la valeur dans la réponse) et
  *généraliser* (irréversible, pour les indices contextuels comme un
  lieu : on réduit volontairement le pouvoir d'identification).
  Raisonner sur le faisceau d'indices, pas seulement sur les entités
  isolées — c'est ce que les gateways génériques ne font pas.
- **Ship avant d'annoncer.** Du concret vérifiable avant toute
  communication.

Cette roadmap est indicative et évoluera. Contributions et retours
bienvenus via les issues.
