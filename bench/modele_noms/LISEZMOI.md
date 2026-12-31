# Mesure du modèle local de détection des noms (P2-1604)

Outil de mesure, **hors de la bibliothèque et hors CI**. Il ne donne pas le GO
(`CLAUDE.md` règle 7) et n'intègre rien : il rend rejouable la mesure décrite
par la spec `agent/specs/P2-1573.md` (§ 5 et T1).

## Commandes, sur le poste du mainteneur

Depuis la racine du dépôt, après `melos bootstrap` (le script appelle `dart`).
Les paquets vont dans un environnement à part, jamais dans celui du banc.

```bash
python -m venv .venv-modele
.venv-modele/Scripts/activate          # Linux, macOS : . .venv-modele/bin/activate
pip install -r bench/modele_noms/requirements.txt

# 1. Choisir le seuil (graine 7). --telecharger : seul accès au réseau.
python bench/modele_noms/mesure.py choisir --dossier ../modele-noms --telecharger

# 2. Garder bench/modele_noms/seuil.json (commit), puis mesurer une fois (graine 3001).
python bench/modele_noms/mesure.py mesurer --dossier ../modele-noms
```

Le dossier du modèle reste **hors du dépôt** (environ 343 Mo). Sans
`--telecharger`, le script lit les fichiers qui y sont et ne demande rien au
réseau. Modèle ou découpage à l'empreinte différente : refus avant chargement.

## Protocole (repris de la fiche)

| Point | Valeur, dans `modeles.json` |
|---|---|
| Type | « nom » seul : `PERSON_NAME` et `PERSON_ALIAS` |
| Fenêtres | 512 jetons, jetons spéciaux compris, 64 de recouvrement |
| Score | d'un mot : le plus grand score de ses caractères |
| Masquage | union avec `Ecluse.redact` sans option (`bench/run_spans.dart`) |
| Corpus | décision (P2-892), son témoin, témoin flou ; 400 documents |
| Seuil | graine 7 : le moins de caractères de noms en clair parmi les seuils qui touchent au plus 1 % de **chaque** témoin ; à égalité, le plus haut |
| Mesure | graine 3001, une fois : `mesure.json` présent, le script refuse |

**Le seuil n'est pas écrit d'avance** : la valeur retenue par le pilote n'est pas
dans le dépôt. La règle et la grille le sont ; `choisir` écrit la valeur dans
`seuil.json`, avec les empreintes. `mesurer` refuse si le modèle, le découpage,
`config.json`, les fenêtres, les étiquettes ou le script ont changé depuis.

## Ce que ce script fixe et que la fiche ne disait pas

À corriger **avant** la première exécution si la mesure du pilote faisait
autrement, sinon les chiffres ne seront pas comparables aux siens :

- score d'un jeton : somme des probabilités (softmax) des étiquettes de nom,
  `B-` et `I-` compris ;
- mot : suite de lettres et de chiffres ; « N'Guessan » fait deux mots ; un mot
  sans lettre n'est jamais masqué ;
- « témoin touché » : au moins un caractère masqué par l'union (Écluse seule
  compte comprise) ;
- « caractères en clair » : caractères non blancs annotés `nom`.

## Ce que le script ne mesure pas

Vitesse, mémoire, taille livrée, témoins de travail et de métier, textes de
10 000 et 48 000 caractères, dossier : voir le § 5 de la spec.

`config.json` n'a pas d'empreinte écrite dans la fiche : elle est seulement
relevée dans `seuil.json` (révision épinglée).
