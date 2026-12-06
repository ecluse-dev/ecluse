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
| `ANTHROPIC_API_KEY` | oui, sauf mode répétition | — | Clé API Anthropic, lue dans l'environnement seulement : jamais en dur, ni dans une réponse, une page, un export ou un journal. |
| `ECLUSE_DEMO_REPETITION` | non | — | `1` (ou l'option `--repetition`) : **mode répétition**, réponse simulée localement, sans IA et sans aucun appel réseau. `jeton-altere` ajoute le scénario d'un jeton rendu sans crochets. Jamais activé automatiquement : sans clé et sans cette variable, la démo refuse de démarrer. |
| `ECLUSE_LLM_MODEL` | non | `claude-sonnet-5` | Modèle Claude utilisé. |
| `PORT` | non | `8080` | Port d'écoute local. |
| `ECLUSE_REFERENCE` | non | `ecluse_reference/assets` à côté du paquet (résolu depuis le script) | Dossier des données publiques (communes, professions, Orphanet, prénoms de l'INSEE). Présent : la démo affiche le rapport de risque, masque les maladies rares et les prénoms INSEE suivis d'un patronyme (P2-151). Absent : la page l'affiche en avertissement et le démarrage le dit ; **ne pas montrer la démo dans cet état**. |

Si vous préférez un fichier `.env`, il est déjà couvert par le
`.gitignore` racine (`.env*`) — ne jamais le committer.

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
   `ecluse_redact`), envoie **uniquement le texte masqué** à Claude avec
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
```

Il n'appelle aucun LLM et ne demande aucune clé. Deux routes :
`POST /v1/redact` et `POST /v1/restore`, corps `{session, text}`. La réponse
de `/v1/restore` garde son champ `text` et ajoute `nonRestaures` : la liste
`{type, numero}` des jetons de forme connue que le LLM a laissés sous une
forme non restaurable (jeton sans crochets, inventé, traduit ; jamais de
valeur ; P2-192). La page de démo l'affiche en une ligne (« 2 jetons non
restaurés ») et la sortie console ne porte que le nombre. La table de
correspondance reste en mémoire, par session, avec des jetons stables sur
toute la conversation ; elle n'est jamais renvoyée, journalisée ni écrite
sur disque. Un hôte autre que la machine locale ou un corps non JSON est
refusé.
