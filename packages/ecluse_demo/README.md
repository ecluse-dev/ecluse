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
   (`LIMITES.md` § 3 et § 7). Sous le rapport, le bouton **« Expliquer »**
   déplie, à la demande, le récit du calcul et ses limites
   (`RiskReport.expliquer`). Le récit cite les indices restés visibles
   (commune, âge, profession) : il reste sur la page locale, sans nouvelle
   requête, et n'entre ni dans la console ni dans le journal. Sans référence,
   il n'y a ni rapport ni bouton.
5. Quatre panneaux affichent le trajet complet : document d'origine
   (entités surlignées), texte envoyé à l'IA (jetons + compteur), réponse
   brute de l'IA, résultat final restauré.

Deux bornes, qui refusent le texte **en entier** (rien n'est masqué en partie,
rien n'est envoyé au LLM, le refus est journalisé avec le motif fixe
`too_large`, sans extrait) :

- **Taille : 500 000 caractères** (unités UTF-16, un emoji compte pour deux)
  pour le texte, la consigne et le texte extrait d'un fichier déposé ; le sas
  `bin/sas.dart` applique la même borne. Au-delà : réponse 413 et le message
  fixe « Texte ou consigne de plus de 500 000 caractères : refusé en entier… »
  (`messageTexteTropLong`, `lib/src/server.dart`). La bibliothèque
  `ecluse_redact` n'a **pas** cette borne : c'est à l'application qui
  l'appelle de borner (`LIMITES.md`, « Budget des nombres dictés », puce « Ce
  que le budget ne couvre pas »). Mesure de la borne : P2-797.
- **Budget des nombres dictés : 10 millions d'unités de travail**, non
  réglable. Un texte qui en demande davantage (des nombres écrits en toutes
  lettres, « zéro six soixante… », sur de nombreuses pages) est refusé en
  entier (413, message fixe de `TexteTropLourdException`). Des textes
  de 50 pages construits exprès occupaient le moteur jusqu'à 28,7 s ; ils sont
  maintenant refusés en 4,6 à 5,0 s (PR #1269, synthétiques, 2 cœurs, une
  passe) ; 0 refus sur les 8 250 textes courts de P2-768. Ce qui n'est pas couvert (un texte long **sans**
  nombre dicté, plusieurs requêtes à la fois, un texte pire que ceux essayés)
  et le conseil d'usage (écrire les numéros en chiffres, ou couper le document
  entre deux paragraphes) sont dans `LIMITES.md`, « Budget des nombres dictés »
  (mesures P2-789 pour l'origine du coût, P2-791 pour le choix du budget).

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

Un troisième lien, **« Dossier de preuve »** (P2-667, `GET
/api/dossier-preuve`), télécharge en une fois une archive ZIP locale :
`rapport-dpo.html` (rapport d'activité pour le DPO), `export-aipd-imprimable.html`
(export AIPD mis en page A4), `journal-audit.jsonl` (le journal d'audit de la
session, une entrée par ligne) et un `LISEZ-MOI.txt` qui reprend le bandeau
(session de démonstration, seuil abaissé, simulée) et le nombre d'entrées du
journal : un dossier tiré avant tout envoi dit qu'il est vide. Aucune valeur
détectée n'y figure, seulement des comptes par type ; un test le vérifie sur les
documents d'exemple. Archive sans compression, écrite sans dépendance
(`lib/src/zip_stocke.dart`), sans horloge : la même session donne les mêmes
octets. Comme le journal, elle est perdue à l'arrêt du processus si on ne la
télécharge pas.

## Déroulé et liste de vérification

Voir [DEROULE.md](DEROULE.md) : parcours de 5 minutes, ce qu'il ne faut pas
promettre, liste de vérification avant rendez-vous.

## Script parlé de la démo (5 minutes) — rendez-vous client (P2-658)

Lecture à voix haute : **les phrases en citation** sont dites telles quelles,
**les indications en italique** sont des gestes, jamais lues. Les phrases
dites font environ 410 mots (comptés sur les citations), soit moins de 3
minutes à 150 mots par minute (débit de lecture à voix haute en français) ; le
reste des 5 minutes sert aux clics, aux regards sur l'écran et aux questions. Données synthétiques seulement, aucun nom de prospect ni de
structure (décision 147). Le tableau minuté plus court est dans
[DEROULE.md](DEROULE.md) ; les limites à ne pas promettre y sont aussi.

Avant de commencer : la ligne en haut de la page doit dire « Référence
chargée : prénoms INSEE, maladies rares, risque. » Si elle affiche « ⚠
Référence absente », **ne pas montrer la démo**. En mode répétition, le
bandeau « MODE RÉPÉTITION » doit être visible.

Quel exemple montre quoi (rejoué sur `main`, mode répétition, P2-712) : le
script ne dit rien qu'un exemple nommé ne montre pas. Les sept exemples sont
les boutons de la page ; deux étapes demandent autre chose qu'un exemple.

| Étape | Exemple à charger | Ce qu'il montre | Autre chose à prévoir |
|---|---|---|---|
| 0:30, 1:00, 1:45, 2:30 | « Contrat de travail » | noms, adresse, date de naissance, NIR, RPPS, IBAN, téléphone, e-mail, établissements ; aucun avertissement | — |
| 1:45 (avertissement) | « Note de liaison (clé fausse, espacements irréguliers) » | « identifiant à clé invalide masqué : à vérifier » | l'avertissement « Un secret a été masqué » et celui du texte sans majuscule n'apparaissent sur aucun exemple : les montrer avec un texte tapé à la main (voir l'étape) |
| 2:30 (jeton non restauré) | n'importe lequel | le mode répétition par défaut recopie les jetons intacts : la page n'écrit aucune ligne « jeton non restauré » (elle n'écrit rien quand il n'y en a aucun) | démarrer le serveur avec `ECLUSE_DEMO_REPETITION=jeton-altere` ; la page écrit alors « 1 jeton non restauré » |
| 3:15 | « Contrat de travail » | cases grisées (NIR, RPPS, IBAN), noms à décocher | — |
| 4:00 | « Contrat de travail » | « faible (environ … personnes partagent ces indices) », indice « lieu » | les lignes « Pathologies restées visibles » et « généralisations possibles » n'apparaissent sur aucun exemple : texte tapé à la main (voir l'étape) |

**0:00 — Ouverture** *(page vide)*

> « Écluse se place entre vos outils et une IA. Tout ce que je vais vous
> montrer se passe sur cette machine : seul le texte masqué part vers l'IA.
> Les documents sont inventés. Et une chose d'abord : Écluse réduit le risque,
> il ne l'annule pas. Je vous montre ce qu'il fait, puis ce qu'il ne fait
> pas. »

*(En mode répétition, lire le bandeau :)*

> « Ici, la réponse est simulée localement : ce n'est pas une IA. Je ne
> commenterai pas son contenu, seulement le trajet. »

**0:30 — Un document** *(charger « Contrat de travail »)*

> « Un document de travail, entièrement inventé : des noms, une adresse, une
> date de naissance, des identifiants. »

**1:00 — Un seul bouton** *(interrupteur « Vérifier avant d'envoyer »
désactivé, cliquer « Envoyer à l'IA »)*

> « Pour l'utilisateur, un seul bouton. Rien à vérifier, rien à apprendre.
> C'est ce qui fait que les gens s'en servent vraiment. »

**1:45 — Ce qui part** *(panneau « Ce qui part vers l'IA »)*

> « Les noms et les identifiants sont remplacés par des jetons : voici ce que
> l'IA reçoit. Quand le moteur doute, il le dit, ici, en avertissement : un
> secret masqué, un identifiant à vérifier, un texte sans majuscule où la
> détection des noms est moins sûre. Un nom reste une estimation. Un numéro de
> sécurité sociale à clé valide, c'est presque certain ; un nom, non. »

*(Le « Contrat de travail » ne donne aucun avertissement. Pour en montrer un,
charger « Note de liaison (clé fausse, espacements irréguliers) » : « identifiant
à clé invalide masqué : à vérifier ». Pour le secret, coller le texte inventé « Voici le jeton de test : »
suivi de `ghp_` puis des 36 caractères `aB3dE6gH9jK2mN5pQ8sT1vW4yZ7cF0hJ3kL6`,
sans espace : « Un secret a été masqué (1 occurrence) ». (Écrire « ghp_ suivi
de 36 caractères » ne donne rien : ce n'est pas un jeton.) Pour le texte sans majuscule, taper une phrase
entièrement en minuscules : « Le texte ne contient aucune majuscule … ».)*

**2:30 — La réponse, puis le texte restauré** *(panneaux 3 et 4 ; pour montrer
un jeton non restauré, avoir démarré avec `ECLUSE_DEMO_REPETITION=jeton-altere`)*

> « L'IA n'a jamais eu les vrais noms. Vous retrouvez votre texte avec les
> vraies valeurs, restaurées ici, sur cette machine. Si l'IA abîme un jeton,
> la page l'écrit : "jeton non restauré". Ça ne passe pas sous silence. »

**3:15 — Garder la main** *(sur « Contrat de travail » : activer « Vérifier avant
d'envoyer », « Envoyer » l'aperçu, décocher un nom ; les cases du NIR, du RPPS
et de l'IBAN sont grisées)*

> « Pour qui veut garder la main : on voit chaque passage détecté, on peut en
> retirer. Mais attention : décocher, c'est envoyer ce
> passage en clair à l'IA. La page l'annonce avant l'envoi, avec le nombre. Et
> un numéro de sécurité sociale ou un secret ne se décoche pas. »

**4:00 — Le risque** *(sur « Contrat de travail » : encadré « Risque de
ré-identification », indice « lieu »)*

> « Même sans nom, quelqu'un peut se reconnaître : un âge, un lieu, un métier.
> Écluse estime combien de personnes partagent ces indices. C'est une
> estimation, pas une garantie. »

*(Les pathologies restées visibles et les généralisations possibles
n'apparaissent sur aucun exemple. Pour les montrer, coller un texte inventé :
« Mme Lucie Martin, 78 ans, habite à Nantes, ancienne infirmière, suivie pour
une maladie de Parkinson et un diabète. Son médecin traitant est le Dr Paul
Giraud. » Dire alors : « Les pathologies restées visibles sont signalées, pas
comptées. »)*

**4:20 — Les mesures** *(section « Ce que disent les mesures »)*

> « Ces chiffres viennent de textes inventés par le projet : ils disent ce que
> fait chaque outil sur ces textes, pas sur les vôtres. Chaque chiffre a sa
> réserve juste dessous. Par exemple, Écluse masque encore à tort des
> documents qui ne contiennent aucune donnée personnelle : "n'est pas 0", dit
> la page. »

**4:40 — La trace** *(« Récapitulatif AIPD »)*

> « Ce récapitulatif compte, il ne cite jamais une valeur. C'est de la matière
> première pour votre analyse d'impact, à relire par vous : ni registre, ni
> attestation. Le dossier de preuve contient le rapport pour le DPO. »

**5:00 — Ce qu'Écluse ne fait pas** *(dire une limite, spontanément)*

> « Ce qu'Écluse ne fait pas : il ne rend pas anonyme, il pseudonymise, et la
> table reste chez vous. Images, scans et manuscrits sont refusés, pas lus.
> Et rien ne remplace votre jugement. »

### Limites que la démo affiche, et où le script les dit

Chaque ligne cite le texte tel que la page (`web/index.html`) ou le moteur
l'écrit. Si une ligne change dans la page, ce tableau et le script changent
avec elle.

| # | Limite affichée | Où elle s'affiche | Dite à |
|---|---|---|---|
| 1 | « Écluse réduit le risque, il ne l'annule pas. Pseudonymisation réversible — pas d'anonymisation destructive » | pied de page | 0:00 et 5:00 |
| 2 | « MODE RÉPÉTITION — réponse simulée localement, ce n'est pas une IA » ; « Réponse simulée (ce n'est pas une IA) » | bandeau et titre du panneau 3, mode répétition seulement | 0:00 |
| 3 | « ⚠ Référence absente : prénoms INSEE, maladies rares et rapport de risque désactivés » | ligne d'état en haut | avant de commencer |
| 4 | Avertissements du moteur : « Un secret a été masqué … » ; « identifiant à clé invalide masqué : à vérifier » ; « Le texte ne contient aucune majuscule : la détection des noms, adresses et établissements y est moins sûre … » | panneau « Ce qui part vers l'IA » | 1:45 |
| 5 | « N jeton(s) non restauré(s) » | même panneau | 2:30 |
| 6 | « Décocher, c'est envoyer ce passage en clair à l'IA. » ; « Attention : N détection(s) refusée(s) (…) resteront en clair dans le texte envoyé au tiers. » ; bouton « Envoyer quand même (N en clair) » | aperçu | 3:15 |
| 7 | « Risque de ré-identification (estimation, pas une garantie) » ; « aucun indice repéré … Ce n'est pas une garantie » ; « estimation haute » ; « Pathologies restées visibles (non comptées dans l'estimation) » ; « généralisations possibles, non appliquées » | encadré de risque | 4:00 |
| 8 | « corpus synthétiques produits par le projet … pas sur les vôtres » et chaque « Réserve » (dont « n'est pas 0 ») | section « Ce que disent les mesures » | 4:20 |
| 9 | « Session de démonstration … seuil d'agrégation abaissé à 1 … ni registre ni attestation » ; lien « Dossier de preuve (zip : rapport DPO, export AIPD imprimable, journal d'audit) » (P2-667) | bandeau d'export | 4:40 |
| 10 | Option « Masquer les dates de naissance déduites d'un âge » : « Peut aussi masquer des dates qui ne sont pas des naissances. » | case à cocher et sa bulle, décochée par défaut | sur question seulement |
| 11 | Encart « Ce qu'Écluse ne fait pas » (P2-668) : fuite résiduelle (« Écluse réduit le risque, il ne l'annule pas »), communes et lieux isolés en clair, images refusées (jamais lues), restauration « pas mesurée avec un vrai LLM » ; chaque ligne cite la section de `LIMITES.md` (texte, sans lien : la page ne charge aucune adresse externe) | en haut de la page, avant le texte à traiter et le bouton d'envoi, toujours visible | dès l'ouverture ; le script ne la lit pas encore |

### Écarts connus avant un rendez-vous

Rejoués sur `main` le 18 décembre 2026 (mode répétition, P2-709 puis P2-712).

- Les chiffres de la section « Ce que disent les mesures » sont ceux de
  `bench/COMPARATIF.md` ; un test de la démo échoue si la page et la source
  divergent (P2-710). Les libellés du compteur et de l'aperçu sont lisibles
  pour les types des sept exemples (P2-711).
- Un secret masqué fait écrire à la page « 1 jeton non restauré », même quand la
  réponse simulée a recopié le jeton intact : le secret n'est volontairement
  jamais restauré, mais le message laisse croire que l'IA a abîmé un jeton.
  Constat de P2-709, laissé au mainteneur : ne pas commenter ce message devant
  un client sans l'expliquer.
- Le « Contrat de travail » masque « s'engage » comme un nom : un
  établissement suivi de « s'engage » côtoie, dans le même texte, « Mme X
  s'engage » ; une phrase seule ne le fait pas. Constaté par la mesure P2-721,
  rejoué sur `main` (le texte envoyé donne « Le [ÉTABLISSEMENT] [NOM] à
  fournir… », et la case « nom « s'engage » » figure dans l'aperçu). C'est du
  sur-masquage, pas une fuite ; le client peut le voir à l'aperçu, et la
  correction relève de `ecluse_redact`, pas de la démo.
- Le débit du script : les citations font environ 410 mots (P2-709 en avait compté
  444 avant ce recalage), soit moins de 3 minutes à 150 mots par minute.

## Questions qu'un DPO posera (P2-757, décision 184)

Une page plus courte, pour un référent RGPD non développeur, est dans
[`GUIDE-DPO.md`](GUIDE-DPO.md) (P2-825).

Cinq questions, cinq réponses. Chacune dit ce qui est vrai **et** ce qui ne l'est
pas, et renvoie à la section de [`LIMITES.md`](../../LIMITES.md) ou au test qui
le prouve. Aucune réponse n'affirme plus que ces sources : en cas d'écart,
`LIMITES.md` fait foi. Un test qui passe prouve ce qu'il vérifie, sur des
textes synthétiques, rien de plus.

**1. Où vont les données ?**

- Le navigateur parle au serveur de la démo, sur la machine (boucle locale).
  Le serveur masque le texte, puis envoie **le texte masqué et la consigne**
  au modèle choisi sur la molette, jamais le texte d'origine. Preuve :
  `test/redact_service_test.dart`, « le LLM ne reçoit jamais le texte original,
  seulement le masqué ».
- Ce que reçoit le fournisseur est du texte **masqué par des heuristiques**
  (noms, adresses) et par des contrôles de clé (NIR, RPPS, IBAN) : tout ce qui
  n'est pas détecté part en clair. Voir `LIMITES.md`, « Ce qu'Écluse ne
  détecte pas » (résumé en tête) et § 5.
- Avec un modèle distant (Anthropic, OpenAI, Gemini, service compatible), le
  texte masqué quitte la machine. Le point vert « local » repose sur l'adresse
  et le nom du modèle, rien d'autre ; un relais sur `localhost` serait encore
  affiché « local ». `LIMITES.md` § 6, puces « Local » sur la molette.
- Une clé ne part que vers l'hôte qui lui est lié, sans redirection suivie :
  `test/appels_sortants_test.dart` (redirections refusées, adresses link-local
  refusées).
- En mode répétition, la réponse est simulée localement : le fichier du client
  simulé n'importe aucun module réseau (`test/client_simule_test.dart`). Ce
  n'est pas une IA.
- Le serveur n'a **aucune authentification** et suppose un utilisateur par
  poste : `LIMITES.md` § 6, puce « Poste partagé ».

**2. Que garde Écluse, et où ?**

- La table jeton ↔ valeur reste **en mémoire du processus**, non chiffrée, non
  conservée : elle n'est ni écrite sur disque ni renvoyée au navigateur
  (`test/server_test.dart`, « POST /api/process retourne les 4 panneaux » :
  la réponse n'a pas de champ `mapping`). Ce que cela ne fait pas : elle ne
  protège pas d'une lecture de la mémoire du processus. `LIMITES.md` § 5.3,
  « La table de correspondance : opaque, non chiffrée, non conservée ».
- Le journal d'audit de la session est **en mémoire**, perdu à l'arrêt. Une
  entrée porte des comptes par type, jamais un texte, une valeur, un jeton, une
  position ni un nom de fichier (`LIMITES.md` § 8, début). Le dossier de preuve
  ne contient aucune valeur détectée sur les documents d'exemple
  (`test/dossier_preuve_test.dart`, « aucune valeur détectée de la session
  dans le zip »).
- Sortie console et messages d'erreur : sur le chemin de l'aperçu, aucune
  valeur dans la sortie console (`test/apercu_test.dart`, « aucune valeur dans
  la sortie console, comptes seulement ») ; une exception du LLM chargée du
  texte donne un message fixe (`test/erreurs_serveur_test.dart`). Ces tests
  couvrent ces chemins-là, pas toutes les sorties possibles.
- L'aperçu garde le dossier en mémoire 10 minutes au plus (voir « Garanties »
  plus bas).

**3. Qu'est-ce qu'Écluse ne lit pas ?**

- Sont lus : `.txt`, `.md`, `.csv`, `.tsv`, `.json`, `.html`, `.xml` (texte
  brut) et `.pdf` à texte natif. Word (`.docx`), Excel (`.xlsx`), LibreOffice
  (`.odt`, `.ods`) et les présentations (`.pptx`, `.odp`) sont **en option**
  dans Écluse, refusés par défaut ; cette démo les active (`bin/serve.dart`). Tout autre format est refusé avec un motif.
  `LIMITES.md` § 4. Images, scans, PDF-image et manuscrit sont
  **refusés, pas lus à moitié** (résumé de `LIMITES.md`, « Ce qu'Écluse ne
  lit pas »). Les refus journalisés portent un motif fixe, d'une liste fermée :
  `pdf_image`, `encrypted`, `unsupported_format`, `unreadable`, `too_large`,
  `other` (`AuditReason` ; `test/refus_ingestion_journal_test.dart` rejoue
  `unsupported_format`).
- En-têtes, pieds de page, notes et commentaires de `.docx` et `.odt` ne sont
  **pas lus** ; la page l'écrit (`parties_non_lues`,
  `test/avertissements_ingestion_test.dart`). Avec l'aperçu, ce qui n'est pas
  lu n'y apparaît pas non plus : `LIMITES.md` § 6, puce « Aperçu avec
  validation ».
- **Présentations** : les diapositives masquées, commentaires, masques,
  graphiques et objets ne sont **pas lus**, et la page l'écrit. Le texte sort
  dans l'ordre du fichier, qui n'est pas toujours celui de l'écran
  (`test/presentations_demo_test.dart` ; `LIMITES.md` § 4, « Présentations en
  option »).
- **Tableurs** : les feuilles, lignes, colonnes et cases masquées, les
  commentaires et les formules ne sont **pas lus**, et la page l'écrit. Une
  formule sans résultat enregistré fait refuser le fichier
  (`test/tableurs_demo_test.dart` ; `LIMITES.md` § 4, « Tableurs en option »).
  **Classeur d'exemple prêt à déposer** (P2-831) : `exemples/classeur_exemple.xlsx`
  et `.ods`, données inventées (deux personnes fictives, NIR à clé calculée). Il
  montre une feuille masquée signalée, un téléphone dont le tableur a perdu le
  zéro de tête (masqué), une date de naissance et un NIR masqués. Générés par
  `dart run tool/generer_classeur_exemple.dart` (aucun aléa) ; le test
  `test/classeur_exemple_test.dart` exige les mêmes octets et le texte masqué
  attendu. Un exemple, pas une preuve : `LIMITES.md` § 4.
- Un PDF abîmé peut perdre une page sans avertissement (6 cas sur 1 500 copies
  abîmées, mesure P2-28) : `LIMITES.md` § 4, « PDF abîmés : pages perdues ».
- Le rapport DPO ne compte les refus de fichiers que si l'application les a
  journalisés : « 0 » ne veut pas dire que rien n'a été refusé
  (`LIMITES.md` § 8, « Rapport d'activité pour le DPO »).

**4. Qu'est-ce qu'Écluse ne garantit pas ?**

- **Pas d'anonymat.** C'est de la pseudonymisation réversible ; la table reste
  chez l'utilisateur. « Écluse réduit le risque, il ne l'annule pas »
  (`LIMITES.md`, première ligne ; l'encart de la page le dit, voir
  `test/encart_limites_test.dart`).
- **Noms et adresses : des heuristiques, pas des preuves.** Un nom de famille
  seul, sans civilité, peut rester en clair à sa première mention ; des lieux
  isolés, des professions et des pathologies fréquentes restent en clair.
  `LIMITES.md`, « Ce qu'Écluse ne détecte pas », § 3 et § 5.2.2.
- **Sur-masquage assumé** : en cas de doute, Écluse masque, y compris des mots
  qui ne désignent personne (`LIMITES.md` § 5.1 ; écart connu plus haut,
  « s'engage »).
- **Refuser une détection dans l'aperçu envoie la valeur en clair** : c'est un
  acte de l'utilisateur, pas une protection d'Écluse (`LIMITES.md` § 6).
- **Restauration non mesurée avec un vrai LLM** ; un jeton abîmé par le modèle
  est signalé, pas toujours restauré (`LIMITES.md`, « Restauration » ; encart de la page).
  La protection contre un jeton recopié d'un autre dossier est probabiliste et
  n'existe que si on l'active (idem, puce « Jeton recopié d'un autre
  dossier »).
- **Le rapport de ré-identification est une estimation**, de rappel limité :
  « aucun quasi-identifiant détecté » n'est pas « risque faible »
  (`LIMITES.md` § 7).
- **Le journal n'est pas une signature** : une troncature en fin de journal
  n'est pas détectée (`LIMITES.md` § 8).
- **Texte dicté (transcription) : couvert en partie, sans avertissement.**
  Chemin mesuré : `Ecluse.redact`, ce que reçoit le LLM, sur des textes
  **fabriqués** pour imiter une transcription, aucune vraie transcription
  essayée (mesure P2-768, graine 42, 120 cas par famille). Un NIR dicté en
  toutes lettres est couvert (120 sur 120) ; un téléphone dicté l'est
  rarement (26 sur 120, et seulement derrière le mot « téléphone ») ; les
  dates de naissance et les adresses dictées ne le sont pas (0 sur 120) ;
  aucun des documents qui fuient n'est signalé « à vérifier ». Un e-mail dicté
  est masqué quand le point est gardé ou écrit « point » (120 sur 120, P2-776),
  et reste en clair quand le point est perdu (« nadia benali@example org »,
  0 sur 120, P2-771). Ne pas présenter la démo comme lisant la dictée : le
  détail, les réserves et le conseil d'usage sont dans `LIMITES.md`, « Texte
  dicté » et « E-mail dicté ».

**5. Ce que la démo produit peut-il servir de pièce de conformité ?**

- Non en l'état. L'export AIPD est de la **matière première** à relire par le
  DPO : ni registre, ni attestation, ni analyse d'impact. Le seuil d'agrégation
  est abaissé à 1 pour la démo (section « Export de la session » ci-dessus) ;
  l'en-tête de l'export dit « session de démonstration » et, en mode
  répétition, « simulée » (`test/export_test.dart`).
- Les quantités du rapport DPO sont des appels et des détections, pas des
  personnes ; les avertissements du moteur n'y sont pas comptés ; sa mise en
  page et ses légendes n'ont pas été relues par une référente RGPD
  (`LIMITES.md` § 8, « Rapport d'activité pour le DPO »).
- Les chiffres de « Ce que disent les mesures » portent sur des corpus
  synthétiques produits par le projet, pas sur les documents du client : le
  dépôt n'utilise que des données synthétiques (règle 1 de `CLAUDE.md`). Rien
  ici ne dit comment le moteur se comporte sur vos documents.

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
