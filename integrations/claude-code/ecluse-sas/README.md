# ecluse-sas — prototype de mod Claude Code

Sas Écluse branché dans Claude Code (v2.1.287+), en deux portes :

- **Ce que Claude reçoit** (prompts tapés, résultats des outils : fichiers lus,
  sorties de commandes…) passe d'abord par le moteur Écluse local et arrive
  pseudonymisé (`[NOM_1]`, `[NIR_1]`…).
- **Ce que Claude produit** est restauré localement : à l'écran pour ses
  réponses, sur le disque pour les fichiers qu'il écrit ou modifie.

Si le moteur ne répond pas, rien ne part : prompt bloqué, outil bloqué, ou
résultat retenu.

## Lancer

Fenêtre 1, le moteur (à la racine du monorepo) :

```powershell
cd packages\ecluse_demo
dart run bin/sas.dart        # écoute sur 127.0.0.1:8787, aucune clé API
```

Fenêtre 2, Claude Code avec le mod :

```powershell
claude --plugin-dir $HOME\Documents\ecluse-sas
```

`faux-moteur.mjs` (Node) imite le moteur pour tester le mod seul.

Adresse du moteur : option `endpoint` (défaut `http://127.0.0.1:8787`).
Toute adresse non locale est refusée et bloque tout.

## Contrat du moteur

| Route | Corps | Réponse |
|---|---|---|
| `POST /v1/redact` | `{ "session", "text" }` | `{ "text", "entities" }` |
| `POST /v1/restore` | `{ "session", "text" }` | `{ "text", "nonRestaures": [{ "type", "numero" }] }` (champ `nonRestaures` ajouté par P2-192 ; le mod en lit le nombre depuis P2-197, un moteur ancien sans le champ vaut zéro) |

La table de correspondance reste dans le moteur, en mémoire, par session,
avec des jetons stables sur toute la conversation. Le mod ne la voit jamais.

## Règles par outil

| Outil | Entrée (ce que Claude demande) | Résultat (ce que Claude lit) |
|---|---|---|
| Read, Glob, Grep | jetons restaurés (chemins réels) | pseudonymisé |
| Write, Edit, MultiEdit, NotebookEdit | jetons restaurés : le disque garde les vraies valeurs | pseudonymisé |
| Bash, WebFetch, WebSearch, MCP, autres | **jetons laissés tels quels** : le mod ne restaure rien dans le texte de la commande ou de la requête (un fichier local qu'elle cite part tel quel : voir plus bas) | pseudonymisé |
| Image ou PDF (contenu binaire) | — | retenu (non vérifiable) |

## Comportement en cas d'échec (testé)

| Situation | Résultat |
|---|---|
| Moteur injoignable, lent (30 s), HTTP ≠ 2xx, réponse illisible | prompt bloqué / outil bloqué / résultat retenu |
| Le moteur refuse le prompt (413 : texte trop long ou trop de nombres dictés, P2-808) | prompt bloqué, avec une phrase fixe du mod qui dit de couper le texte ou d'écrire les numéros en chiffres ; la réponse du moteur n'est pas recopiée. Les autres codes gardent le message « n'a pas répondu » |
| Hook qui plante ou dépasse son budget | idem (`.catch`) |
| Image ou pièce jointe dans le prompt | prompt bloqué |
| Adresse du moteur non locale | tout bloqué |
| Restauration impossible à l'affichage | la réponse s'affiche avec ses jetons |
| Le moteur signale des jetons non restaurés (jeton inventé, sans valeur dans la session) | une ligne dans le fil : « Écluse : N jeton(s) non restauré(s) », **le nombre seulement** (ni type, ni numéro, ni texte) ; rien si la liste est vide ou absente |
| Write, Edit, MultiEdit ou NotebookEdit avec un jeton que le moteur ne sait pas restaurer (session expirée, moteur redémarré, jeton déformé : `[NOM-1]`, `NOM_1`) | **outil refusé**, rien n'est écrit (sinon le fichier recevrait `[NOM_1]` au lieu du vrai nom) ; le refus ne cite ni le type ni le numéro. Read, Glob et Grep passent : un jeton resté tel quel n'y fait qu'une recherche vaine. Un `[NOM_1]` littéral d'un fichier, lu sous la forme `[LITTERAL_n]`, se réécrit normalement. Un jeton déformé que le moteur sait restaurer (`\[NOM_1\]`, `[nom_1]`) l'est ; un indice de code (`[idx_1]`) n'est pas un jeton |

`claude plugin test .` : 14 tests, 14 réussis avant P2-197 ; 4 tests ajoutés par P2-197 (jetons non restaurés), non exécutés dans la session qui les a écrits : à relancer sur le poste du mainteneur. P2-400 : 1 test ajouté (jeton à variante `[NOM_1.2]` seul restauré avant `Write`) ; 19 tests, 19 réussis, rejoués en session cloud avec `claude plugin test ecluse-sas`. P2-504 : 3 tests ajoutés (champs `type`, `mode`, `tool`… imbriqués dans un résultat : envoyés au moteur ; seuls les champs du premier niveau restent exclus) ; 22 tests, 22 réussis en session cloud. P2-505 : 4 tests ajoutés (toute chaîne non vide et tout entier de 9 chiffres ou plus d'un résultat partent au moteur) ; 26 tests, 26 réussis en session cloud. Puis 10 tests ajoutés par d'autres tâches (36 au total). Refus d'écriture d'un jeton non restauré : 3 tests ajoutés (Write et Edit refusés, `[NOM_1]` littéral réécrit via `[LITTERAL_1]` accepté) ; 39 tests, 39 réussis sur le poste du mainteneur (Claude Code 2.1.356). Jetons déformés : 16 tests ajoutés ; 55 tests, 55 réussis sur le même poste.

## Ce que le prototype NE couvre PAS

- **Commandes slash** (`/xxx args`) : partent en clair (signalé dans le fil).
- **Contexte automatique** : prompt système, CLAUDE.md, état git, rappels.
- **Fichiers locaux envoyés par une commande** : une commande Bash qui envoie
  un fichier (`curl -F f=@dossier.txt …`, `git push`, `scp`…) n'est ni
  bloquée ni signalée par le mod (sonde P2-500, voie V10). Le fichier part
  avec son contenu réel : celui qui était déjà sur le disque, comme celui que
  Write ou Edit viennent d'y écrire avec les vraies valeurs. Seul le texte de
  la commande garde ses jetons. Même limite, non mesurée, pour un outil MCP
  qui lit un fichier par son chemin. Bloquer les commandes réseau par une
  liste serait incomplet par nature : non fait, à décider.
- **Commandes Bash qui citent un jeton** : `grep "[NOM_1]"` ne trouvera rien,
  le jeton n'étant pas restauré pour Bash (choix de sécurité).
- **Noms dans les chemins de fichiers** : pseudonymisés si le moteur les
  détecte, sinon visibles.
- **À vérifier en vrai** : qu'Edit accepte toujours un fichier dont la lecture
  a été réécrite par le mod (contrôle « fichier déjà lu » de Claude Code).
