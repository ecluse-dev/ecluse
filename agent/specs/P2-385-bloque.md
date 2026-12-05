# P2-385 — bloquée : le budget de faux positifs et deux fuites hors des fichiers prévus

Tâche de type `code`, arrêtée avant toute modification de `lib/` (aucune ligne de production dans
cette PR). Agent B, 5 décembre. Corpus de P2-382 rejoué (graine 42, 1 920 documents).

## Chemin mesuré

`Ecluse.redact` (options par défaut), via `packages/ecluse_redact/bin/run_redact_bench.dart`, sur
`main` (`f6c3619`) puis sur un essai local non commité (variante A ci-dessous). Ce n'est pas le moteur
seul.

## Constat de départ (main) : identique à P2-382

Code postal et commune en clair, formes avec commune : **261/640**. Témoin `temoin_nombre`, sans ligne
vide, hors libellé : **0/280** masqués à tort.

## Variante A essayée : la règle de forme de la fiche, sans liste de libellés

Dans `_finCommuneLigneSuivante`, on lève l'exigence de contexte (`_contexteAdresse`) et on garde le
reste (une ligne de un à trois mots à majuscule, ni mot neutre, ni titre, ni nom retenu), plus un
département valide (01–95, 97, 98) pour le code postal.

| Mesure (`Ecluse.redact`) | main | variante A | budget |
|---|---|---|---|
| code postal + commune en clair (formes avec commune) | 261/640 | **92/640** | < 64/640 |
| témoin sans ligne vide, hors libellé (7 × 40) | 0/280 | **182/280 (65 %)** | ≤ 28/280 |

Détail du témoin par ligne précédente (sans ligne vide) : nom 38/40, civilité + nom 38/40,
établissement 39/40, « libellé + nom » 38/40, complément 29/40, **BP 0/40, date 0/40**.

La règle de forme seule dépasse donc le budget fixé d'avance (décisions 35 et 47) de plus de six fois :
un nombre à cinq chiffres seul sur sa ligne, suivi d'un mot courant (« Bon », « Merci », « Total »…), est
indiscernable d'un code postal suivi d'une commune sans table des communes.

## Repli prévu par la fiche : « code postal suivi d'une commune du référentiel embarqué »

Le référentiel embarqué dans le détecteur est celui de `communes_grandes.dart` (100 000 habitants et
plus) et de `communes_nom_exact.dart` (noms longs). Les grandes communes sont **déjà** masquées sans
contexte (19 Besançon sur 20 au corpus) ; les noms longs n'ont aucune occurrence dans le corpus de
P2-382 (Montfaucon, Vesoul, Dole, Belfort, Pontarlier, Lure, Lons-le-Saunier, Héricourt, Montbéliard).
Le repli ne changerait donc pas le chiffre : 261/640 resterait 261/640.

Le seul repli qui atteindrait < 64/640 est une table de **toutes** les communes (34 875 dans
`packages/ecluse_reference/assets/geo_communes.csv.gz`, chargement asynchrone et non disponible au détecteur,
qui est synchrone et pur). Cela demande un fichier généré nouveau (script `tools/` + fichier Dart) :
hors des « Fichiers prévus » de la fiche.

## Deuxième cause, hors des fichiers prévus : BP et date

Pour les familles **BP** (« BP 42⏎25000⏎Besançon ») et **date** (« Né le 12/03/1950⏎25000⏎Besançon »),
`AdresseDetector.detect` trouve bien l'adresse (essai local, empan 6-20 pour « BP 42 »), mais
`Ecluse.redact` ne la restitue pas : la sortie la laisse en clair (40/40 en clair dans les deux familles
sur la variante A, comme sur `main`). L'écart vient donc d'une étape qui suit le détecteur ou de la vue de
détection (`coupures_de_nom.dart`, qui recolle des lignes), pas de `_contexteAdresse`. **Non vérifié** :
je n'ai pas cherché plus loin, ces fichiers n'étant pas dans la fiche. Fuite mesurée, à confier à une
tâche de mesure ciblée.

## Ce que le pilote doit trancher

1. Autoriser une table de toutes les communes pour le détecteur (nouveau fichier généré, taille ~0,6 Mo
   en Dart ? à mesurer) : seule voie vers < 64/640 avec un témoin dans son budget. Le témoin se
   mesurerait avec la table, contre 0/280 aujourd'hui.
2. Ou renoncer à la fuite « nom / établissement / complément » (laisser les limites dans `LIMITES.md`).
3. Tâche de mesure séparée : pourquoi BP et date ne sont pas masqués par `Ecluse.redact` alors que le
   détecteur les trouve.

Reproduction : `python3 bench/generate_corpus_cp_sous_ligne.py --seed 42 --out bench/flou/corpus_cp_sous_ligne.jsonl`
puis `run_redact_bench.dart` et `python3 bench/score_cp_sous_ligne.py`.
