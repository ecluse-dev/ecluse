# CLAUDE.md — règles pour les agents qui travaillent sur Écluse

Ce fichier s'applique à toute session Claude Code sur ce dépôt : session
interactive, tâche planifiée cloud ou exécution déclenchée par une PR.
Il est écrit et modifié **uniquement par le mainteneur**. Un agent ne le
modifie jamais, même pour le « corriger ».

## Le projet en bref

Écluse est un sas de pseudonymisation entre un utilisateur et un LLM tiers :
détecter et retenir localement ce qui identifie une personne, envoyer le
reste, restaurer la réponse. Monorepo Dart pur (SDK ≥ 3.3), géré par Melos,
licence Apache 2.0.

Avant toute tâche, lire au minimum : `ROADMAP.md` (phases et périmètre),
`DECISIONS.md` (choix déjà tranchés), `LIMITES.md` (ce qu'Écluse ne
prétend pas faire) et `agent/QUEUE.md` (la file de travail).

## Commandes

```bash
dart pub global activate melos
melos bootstrap
melos run format    # dart format --set-exit-if-changed
melos run analyze   # dart analyze --fatal-infos
melos run test
# Benchmark (Python) :
pip install -r bench/requirements.txt
python bench/generate_corpus.py --n 1000 --seed 42 --out bench/corpus.jsonl
```

Une PR n'est ouverte que si les trois commandes `format`, `analyze` et
`test` passent localement.

## Règles non négociables

1. **Données synthétiques uniquement.** Aucun document réel, aucun extrait
   de vrai planning, aucun identifiant réel dans le code, les tests, les
   fixtures, les prompts ou les messages. Les identifiants de test sont
   générés (clés valides calculées), jamais copiés d'une source réelle.
2. **Aucun nom de prospect, d'établissement client ou de personne
   rencontrée** dans les commits, titres et descriptions de PR, commentaires
   ou fichiers versionnés. Le dépôt est public. Les entretiens se citent
   au plus par numéro anonyme (« entretien #2 »).
3. **Le LLM annote, il ne réécrit jamais le texte utilisateur.** Les offsets
   et la traçabilité sont des invariants.
4. **Refus explicite plutôt qu'échec silencieux.** Tout format illisible,
   ambigu ou hors périmètre est refusé avec un motif. Jamais de « rien à
   masquer » sur un contenu non lu.
5. **Mesurer avant de corriger.** Toute correction de détection commence
   par un test ou un cas de corpus qui montre le défaut, puis la correction,
   puis la mesure avant/après (précision, rappel, budget de faux positifs).
6. **Détecteurs purs.** Pas de réseau, pas d'effet de bord, pas de
   dépendance native dans `ecluse_core`.
7. **Périmètre tenu.** Image, scan, PDF-image et manuscrit restent hors
   périmètre sur `main`. Les branches `feat/ocr-scaffold`, `feat/llm-scaffold`
   et le NER ONNX ne sont pas fusionnés sans le critère GO/STOP validé par le
   mainteneur.

## Zones interdites à un agent autonome

Un agent ne modifie **pas** :

- `CLAUDE.md` ;
- `agent/QUEUE.md`, sauf la ligne de statut de **sa** tâche (voir plus bas) ;
- `agent/PROMPTS.md` et `agent/setup-cloud-env.sh` ;
- `GEMINI.md` (consignes du relecteur Gemini) ;
- `.github/` (workflows, dependabot, modèles) ;
- `LICENSE`, `SECURITY.md`, `CODE_OF_CONDUCT.md` ;
- la branche `main`, directement ou par force-push.

Un agent n'ajoute pas de dépendance (pub ou pip) sans que la tâche le
prévoie explicitement. S'il en faut une, il s'arrête et le signale.

## Déroulé d'une exécution autonome

1. **Vérifier la condition d'arrêt.** Compter les PR ouvertes dont la branche
   commence par `claude/`. En session cloud, `gh pr` est indisponible ;
   utiliser l'API REST :
   `gh api 'repos/ecluse-dev/ecluse/pulls?state=open&per_page=100' --jq '[.[] | select(.head.ref | startswith("claude/"))] | length'`.
   S'il y en a **112 ou plus**, ne rien faire d'autre : terminer la session
   en une phrase (« 6 PR en attente de revue, arrêt »). S'il est impossible
   de compter les PR ouvertes, s'arrêter aussi.
2. **Choisir une seule tâche** dans `agent/QUEUE.md` : la première ligne au
   statut `à faire` dont toutes les dépendances sont `fusionnée`, qui
   n'est pas marquée `humain`, et dont l'identifiant (`P2-93`, etc.)
   n'apparaît dans le **titre d'aucune PR ouverte**. Le statut `PR ouverte`
   n'existe que sur la branche de la PR tant qu'elle n'est pas fusionnée :
   sur `main`, la tâche paraît encore `à faire` (P2-93 a été faite deux nuits
   de suite, PR #261 et #262). Lister les titres avec
   `gh api 'repos/ecluse-dev/ecluse/pulls?state=open&per_page=100' --jq '.[].title'`.
   Aucune tâche éligible → s'arrêter.
3. **Lire la fiche de la tâche** (section détaillée sous le tableau) et les
   fichiers qu'elle cite.
4. **Travailler sur une branche** `claude/<id-tâche>-<slug>` partie de `main`.
5. **Respecter le type de tâche** :
   - `code` : implémentation + tests, dans le périmètre de la fiche ;
   - `spec` : un document de conception seulement, aucune ligne de code de
     production. Les specs vont dans `agent/specs/<id>.md` ;
   - `mesure` : exécuter, mesurer, rapporter ; ne rien corriger.
6. **Mettre à jour la ligne de statut** de la tâche dans `agent/QUEUE.md`
   à `PR ouverte`, dans le même commit que le travail.
7. **Ouvrir une PR** vers `main`, dont le **titre contient l'identifiant de
   la tâche** (la règle du point 2 en dépend), avec : ce qui a été fait, les
   mesures avant/après le cas échéant, ce qui reste incertain, et ce que le
   mainteneur doit vérifier. Ne jamais la fusionner.
8. **S'arrêter.** Une tâche par exécution, sauf consigne contraire du mainteneur dans la
   tâche planifiée.

## Relecture par Gemini

Le mainteneur peut faire relire une PR par Gemini CLI depuis son poste
(consignes dans `GEMINI.md`). C'est un relecteur d'une autre famille de
modèle : ses remarques servent au mainteneur. Un agent autonome n'y répond
pas et ne relance pas d'exécution pour les traiter ; le mainteneur décide
s'il crée une tâche de correction.

## Quand s'arrêter et rendre la main

Arrêter la tâche et l'expliquer dans la PR (ou, sans PR possible, dans le
compte rendu de session) quand :

- la fiche est ambiguë ou contradictoire avec `DECISIONS.md` ;
- la tâche exigerait de toucher une zone interdite ;
- la tâche exigerait des données réelles ou un accès à la machine du
  mainteneur ;
- un test existant échoue sur `main` avant tout changement ;
- deux tentatives de correction n'ont pas rendu la CI verte.

Mieux vaut une PR « bloqué, voici pourquoi » qu'un contournement.

## Discipline de changement

Adapté des consignes `andrej-karpathy-skills` (licence MIT). Ce qui figure
déjà plus haut (mesurer avant de corriger, s'arrêter plutôt que contourner)
n'est pas répété ici.

**Hypothèses explicites.** Si la fiche admet plusieurs lectures, ne pas en
choisir une en silence : retenir la plus prudente et l'écrire dans la PR, ou
s'arrêter (voir « Quand s'arrêter »). Si une approche plus simple que celle
de la fiche existe, le dire dans la PR.

**Simplicité.** Écrire le minimum de code qui remplit la fiche :

- aucune fonctionnalité, option ni configuration non demandée ;
- pas d'abstraction pour un usage unique ;
- si 200 lignes peuvent devenir 50, réécrire.

Exception : la gestion d'erreur qu'exige la règle 4 (refus explicite) n'est
jamais superflue, même pour un cas jugé improbable.

**Changements chirurgicaux.** Chaque ligne modifiée se rattache directement
à la fiche :

- en dehors de `melos run format`, ne pas reformater, renommer ni
  « améliorer » le code voisin ;
- ne pas refactorer ce qui fonctionne ;
- suivre le style existant, même si un autre semble meilleur ;
- code mort repéré hors périmètre : le signaler dans la PR, ne pas le
  supprimer ;
- supprimer seulement les imports, variables ou fonctions rendus inutiles
  par ses propres changements.

**Objectifs vérifiables.** Avant de coder, traduire la fiche en critères
vérifiables : un test qui échoue puis passe, une mesure avant/après. Pour
une tâche en plusieurs étapes, annoncer en tête de PR un plan court avec la
vérification de chaque étape.

## Style

- Code, commentaires, documentation et messages de commit en français,
  comme le reste du dépôt.
- Les commentaires de doc expliquent le *pourquoi* (cf. détecteurs
  existants), pas seulement le *quoi*.
- Tout détecteur livré avec ses tests : cas valides, rejets, positions.
- Tests reproductibles : seeds explicites, aucune dépendance à l'heure ou
  au réseau.

## Bibliothèques natives (FFI / onnxruntime)
- Le skill dart-setup-ffi-assets est autorisé, avec ces garde-fous :
- Priorité à la compilation locale (méthode 1) ou à un binaire versionné et documenté.
- Jamais de téléchargement de binaire pendant le build sans validation explicite de Laurent.
- Si un téléchargement est validé : version épinglée et empreinte SHA-256 vérifiée. Jamais MD5.
- Aucun appel réseau au runtime : Écluse traite tout en local.
