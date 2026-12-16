# ecluse_demo

Interface de démonstration d'[Écluse](https://github.com/ecluse-dev/ecluse) :
le trajet complet **redact → LLM → restore**, en direct dans le navigateur.
Serveur Dart local (`shelf`), page HTML unique, sans Flutter ni étape de
build — zéro friction d'installation pour une démo devant un prospect.

## Lancer la démo

```sh
cd packages/ecluse_demo
$env:ANTHROPIC_API_KEY = "sk-ant-..."   # PowerShell ; export sous bash
dart run bin/serve.dart
```

Puis ouvrir <http://localhost:8080>.

Variables d'environnement :

| Variable | Requise | Défaut | Rôle |
|---|---|---|---|
| `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `GEMINI_API_KEY`, `…_API_KEY` | au moins un modèle utilisable, sauf mode répétition | — | Clés des fournisseurs, lues dans l'environnement seulement : jamais en dur, ni dans une réponse, une page, un export, un journal ou le fichier des paramètres. |
| `ECLUSE_DEMO_REPETITION` | non | — | `1` (ou l'option `--repetition`) : **mode répétition**, réponse simulée localement, sans IA et sans aucun appel réseau. `jeton-altere` ajoute le scénario d'un jeton rendu sans crochets. Jamais activé automatiquement : sans clé et sans cette variable, la démo refuse de démarrer. |
| `ECLUSE_LLM_SETTINGS` | non | `ecluse_llms.local.json` | Fichier des paramètres LLM (voir ci-dessous). |
| `ECLUSE_LLM_MODEL` (ou `ECLUSE_ANTHROPIC_MODEL`), `ECLUSE_OPENAI_MODEL`, `ECLUSE_OPENAI_BASE_URL`, `ECLUSE_OPENAI_LABEL`, `ECLUSE_GEMINI_MODEL`, `ECLUSE_OLLAMA_MODEL`, `ECLUSE_OLLAMA_URL`, `ECLUSE_LLM_DEFAULT` | non | Claude : `claude-sonnet-5` | Pré-remplissent les paramètres **seulement** tant que le fichier n'existe pas. |
| `PORT` | non | `8080` | Port d'écoute local. |
| `ECLUSE_REFERENCE` | non | `ecluse_reference/assets` à côté du paquet (résolu depuis le script) | Dossier des données publiques (communes, professions, Orphanet, prénoms de l'INSEE). Présent : la démo affiche le rapport de risque, masque les maladies rares et les prénoms INSEE suivis d'un patronyme (P2-151). Absent : la page l'affiche en avertissement et le démarrage le dit ; **ne pas montrer la démo dans cet état**. |

Si vous préférez un fichier `.env`, il est déjà couvert par le
`.gitignore` racine (`.env*`) — ne jamais le committer.

## Choisir le LLM cible : la molette et l'écran Paramètres

Au-dessus du bouton « Envoyer à l'IA », une molette porte les modèles
retenus (8 au plus) : on la tourne à la souris ou au doigt, on clique un
nom, ou on utilise les flèches du clavier. Un point vert signale un modèle
local : le texte masqué ne quitte pas la machine. « Local » se déduit de
l'adresse (boucle locale) **et** du nom du modèle : un modèle « cloud »
d'Ollama (`gpt-oss:120b-cloud`, `glm-4.6:cloud`, tout nom avec un segment
`cloud`) passe par `localhost` mais tourne chez Ollama ; il est affiché
comme fournisseur distant, sans point vert. La démo ne voit pas ce que fait
le serveur local : un service sur `localhost` qui relaie ailleurs sous un
autre nom resterait affiché « local ». Pour une démonstration, désactivez
les fonctions cloud d'Ollama (`LIMITES.md` § 6). En mode répétition, la
molette n'a qu'une position, « Répétition », et l'écran Paramètres est
absent.

Le bouton « ⚙ Paramètres » ouvre la liste de **tous** les modèles définis :
nom affiché, fournisseur (Anthropic, compatible OpenAI, Gemini, Ollama),
nom exact du modèle, adresse de l'API le cas échéant, case « Sur la
molette » et présélection. Plusieurs modèles d'un même fournisseur sont
possibles. Les paramètres sont enregistrés dans `ecluse_llms.local.json`
(ignoré par git).

**Les clés ne se saisissent jamais dans la page.** Chaque modèle indique
seulement le *nom* de la variable d'environnement qui porte sa clé
(`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `GEMINI_API_KEY` par défaut, ou un
autre nom en `…_API_KEY`, par exemple `MISTRAL_API_KEY` pour un service
compatible OpenAI). Un modèle distant dont la clé manque reste défini mais
sort de la molette, avec un avertissement.

**Une clé ne part que vers l'hôte qui lui est lié, réglé côté serveur.**
`ANTHROPIC_API_KEY` ne part que vers `api.anthropic.com`, `OPENAI_API_KEY`
vers `api.openai.com`, `GEMINI_API_KEY` vers
`generativelanguage.googleapis.com`. Pour toute autre clé, l'hôte se
déclare dans la variable d'environnement correspondante en `…_API_HOST`
(par exemple `MISTRAL_API_HOST = api.mistral.ai` pour `MISTRAL_API_KEY`),
jamais depuis la page. Hors de la machine, la clé ne part qu'en HTTPS. Un
réglage qui enverrait une clé ailleurs est refusé à l'enregistrement ; un
serveur local (Ollama, compatible OpenAI sur `localhost`) est appelé sans
clé, sauf si son hôte est déclaré de la même façon. L'écran Paramètres
n'indique la présence d'une clé que si elle est liée à l'adresse du
modèle. Une adresse link-local ou de métadonnées (169.254.0.0/16,
fe80::/10, y compris écrite en décimal, en hexadécimal ou dans une IPv6)
est refusée, qu'elle vienne de la page, du fichier ou des variables
d'environnement ; une variable invalide écarte son modèle avec un
avertissement au lancement. Les appels au fournisseur ne suivent jamais une
redirection (une clé ne part pas vers l'hôte proposé) et une réponse de
plus de 4 Mio est refusée. Si aucun modèle n'est
utilisable, la démo refuse de démarrer (le mode répétition n'est jamais
une bascule automatique).

## Ce que fait la démo

1. Vous collez un texte (ou chargez un des sept documents d'exemple, dont
   trois du secteur médico-social, tous synthétiques).
2. Un seul bouton, « Envoyer à l'IA » : aucune étape manuelle de
   préparation, conformément au principe « embarqué et transparent » de
   la démo. En option, l'interrupteur **« Vérifier avant d'envoyer »**
   (désactivé à chaque chargement de la page) ajoute un aperçu : chaque passage
   détecté est une case cochée, on peut en décocher ou en ajouter à la main.
   *Décocher, c'est envoyer ce passage en clair à l'IA.* Les secrets et les
   identifiants à clé de contrôle valide (NIR, RPPS, IBAN) ne se décochent pas
   dans la démo.
3. Le serveur masque le texte localement (`Ecluse.redact`, package
   `ecluse_redact`), envoie **uniquement le texte masqué** au LLM choisi sur
   la molette, avec
   une consigne système lui demandant explicitement de préserver les
   jetons tels quels, puis restaure les vraies valeurs dans la réponse
   (`Ecluse.restore`) — toujours localement.
4. Dans le panneau « Ce qui part vers l'IA », deux encadrés peuvent
   s'ajouter au compteur : les **avertissements** du moteur (texte sans
   majuscule, secret masqué…) et le **rapport de risque de
   ré-identification** (bande, nombre approximatif de personnes qui
   partagent les indices restés visibles — âge, lieu, profession —,
   pathologies signalées, généralisations possibles). Ce rapport porte sur
   le texte masqué ; il ne modifie rien et n'est pas une garantie
   (`LIMITES.md` § 3 et § 7).
5. Quatre panneaux affichent le trajet complet : document d'origine
   (entités surlignées), texte envoyé à l'IA (jetons + compteur), réponse
   brute de l'IA, résultat final restauré.

## Mode répétition

`ECLUSE_DEMO_REPETITION=1 dart run bin/serve.dart` répète la démo hors ligne.
La réponse est un gabarit qui recopie les jetons reçus (`ClientSimule`, qui
n'importe aucun client réseau : un test le vérifie). Elle est étiquetée en
permanence : bandeau « MODE RÉPÉTITION », panneau « Réponse simulée », champ
JSON `simule`, nom et en-tête de l'export. **Ce n'est pas une IA** : ne pas
commenter cette réponse comme une analyse.

## Export de la session

Deux liens sous les panneaux : récapitulatif AIPD en Markdown ou en texte
(`GET /api/export?format=md|txt`), tiré d'un journal d'audit en mémoire (deux
entrées par envoi : texte et consigne), perdu à l'arrêt. Comptes par type,
jamais une valeur. Le seuil d'agrégation est **abaissé à 1** pour la démo
(5 par défaut dans `ecluse_audit`) : l'en-tête le dit, ainsi que « session de
démonstration » (et « simulée »). Ce n'est pas un registre ni une attestation.
Le rapport DPO est annoncé « bientôt » et inactif tant que P2-422 n'est pas
fusionnée.

## Déroulé et liste de vérification

Voir [DEROULE.md](DEROULE.md) : parcours de 5 minutes, ce qu'il ne faut pas
promettre, liste de vérification avant rendez-vous.

## Garanties

- La table de correspondance jeton ↔ valeur réelle (`RedactResult.mapping`, une
  `TableDeCorrespondance` opaque)
  ne quitte jamais `RedactService.process` : elle n'est ni renvoyée au
  navigateur, ni journalisée, ni écrite sur disque.
- Le prompt envoyé au LLM ne contient que le texte masqué et la consigne
  — jamais le texte original.
- Les logs serveur (stdout) n'affichent que des événements de haut
  niveau (nombre de caractères, nombre d'entités masquées) — jamais de
  contenu, de position ni de valeur.
- Aperçu : le dossier (donc la table) est gardé en mémoire entre les deux
  requêtes, à usage unique, 10 minutes au plus, 8 aperçus au plus ; il est
  fermé à l'expiration, à l'éviction, après l'envoi et après tout refus.
- Toute erreur réseau ou d'API est interceptée et renvoyée comme message
  clair à l'interface (`{"error": "..."}`), jamais comme plantage du
  serveur.

## Hors périmètre de cette démo

Pas d'OCR, pas de chiffrement de la table de correspondance (elle reste en
mémoire process), pas de journal d'audit écrit sur disque (celui de la
session est en mémoire). Le mode par défaut est automatique et transparent de
bout en bout ; l'aperçu est une option. La spec de cette démo est
`agent/specs/P2-417.md`.

## Sas pour Claude Code

`bin/sas.dart` lance le moteur local utilisé par le mod Claude Code
[`integrations/claude-code/ecluse-sas`](../../integrations/claude-code/ecluse-sas/) :

```sh
cd packages/ecluse_demo
dart run bin/sas.dart        # 127.0.0.1:8787, ECLUSE_SAS_PORT pour changer
dart run bin/sas.dart --dates-deduites   # masque aussi les naissances déduites d'un âge
```

Les dates de naissance déduites d'un âge (« Mme X, 14/03/1958, 68 ans ») ne
sont masquées que sur option (décision 94) : `--dates-deduites` pour le sas,
une case à cocher dans la page de la démo. Voir `LIMITES.md` § 5.2.5.

Il n'appelle aucun LLM et ne demande aucune clé. Deux routes :
`POST /v1/redact` et `POST /v1/restore`, corps `{session, text}`. La réponse
de `/v1/restore` garde son champ `text` et ajoute `nonRestaures` : la liste
`{type, numero}` des jetons de forme connue que le LLM a laissés sous une
forme non restaurable (jeton sans crochets, inventé, traduit ; jamais de
valeur ; P2-192). La page de démo l'affiche en une ligne (« 2 jetons non
restaurés ») et la sortie console ne porte que le nombre. La table de
correspondance reste en mémoire, par session, avec des jetons stables sur
toute la conversation ; elle n'est jamais renvoyée, journalisée ni écrite
sur disque. Un hôte autre que la machine locale, une requête sans en-tête
`Host`, un corps non JSON ou de plus de 8 Mio est refusé. Le serveur de la
démo refuse lui aussi une requête sans `Host`, et sert sa page avec
`X-Frame-Options: DENY` et `Content-Security-Policy: frame-ancestors
'none'` : elle ne peut pas être encadrée par un autre site.

## Fil rouge (P2-634, décision 139)

`dart run bin/fil_rouge.dart` rejoue sans réseau, sur un texte fictif et avec
une réponse simulée, les six étapes que verrait un premier client : texte,
aperçu, envoi, restauration, rapport DPO, export AIPD. Chaque étape affiche ce
qui s'est passé (comptes, jamais une valeur), la mesure de référence déjà
publiée avec son chemin et sa réserve, et la ligne de `LIMITES.md` qui dit ce
qu'elle ne garantit pas. Code de sortie 1 si une valeur détectée figure dans un
export ou si la restauration est incomplète.

Depuis P2-650 (décision 142), le fil rouge charge la référence publique comme
`bin/serve.dart` : la pathologie est masquée et le score de ré-identification
s'affiche à l'aperçu. Si le dossier de référence est introuvable, la sortie
commence par « RÉFÉRENCE NON CHARGÉE » et dit ce qui manque.
