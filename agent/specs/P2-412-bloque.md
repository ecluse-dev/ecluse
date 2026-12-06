# P2-412 — bloqué : la correction est dans `name_detector.dart`

Agent B, `main` au commit `d6ec002`. Aucune ligne de `lib/` n'est touchée.

## Pourquoi la tâche est arrêtée

Le lot de l'agent B interdit `name_detector.dart` (l'agent A y reprend P2-398, #720). Or la fuite
de P2-412 y est produite : dans « Dossier suivi : Joris Marchetti est arrivée hier. Puis Mme
Marchetti a signé. », la première mention n'est pas reconnue comme un nom complet (pas de
civilité) ; seul le patronyme, établi par « Mme Marchetti », est rattrapé par la **deuxième
passe** (`name_detector.dart`, « Deuxième passe : rattrapage des mentions partielles via un
patronyme déjà établi », vers la ligne 1709) comme un mot seul. Le prénom qui le précède n'entre
pas dans l'entité. Ni `identites_de_noms.dart` (attribution des jetons après détection) ni
`ecluse.dart` (hors « Fichiers prévus ») ne voient ce prénom : l'étendre là serait un contournement.

## Mesure sur `main` (chemin : `Ecluse.redact`, configuration par défaut)

`bench/generate_corpus_prenom_devant_nom.py --seed 42`, scoreur `bench/score_prenom_devant_nom.py` :
forme `repetee` : **16 / 48** documents avec prénom en clair (rare 12/24, mot courant 4/24), 0 / 96
patronyme en clair : identique à P2-406. Exemples (synthétiques) : « Joris [NOM] est arrivée hier.
Puis [NOM] a signé. », « Ysaline [NOM]. Puis [NOM] a signé. ».

## Proposition pour le pilote

Reprendre P2-412 sur l'agent qui détient `name_detector.dart`, ou après la fusion de #720. Piste :
dans la deuxième passe, quand un patronyme établi est précédé d'un prénom de la liste (même
critère que pour « Prénom NOM » déjà détecté), étendre l'entité au prénom ; témoins de la tâche B
de `agent/specs/P2-406.md` (« Rose Querlin » dont « Rose » est le seul mot, « Pierre » seul).
