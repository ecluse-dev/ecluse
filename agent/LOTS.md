# Lots des agents (tenu par le pilote)

Ce fichier remplace le texte de lancement quand un agent démarre seul, à heure fixe (décision 148).
Il est écrit par le pilote uniquement. Un agent le lit, ne le modifie jamais, et prend les tâches
de SA section dans l'ordre ; une tâche qui n'est plus « à faire » sur main est sautée comme d'habitude.

## AGENT A
LOT : P2-680, P2-684, P2-685
VEILLE : oui
AUTRE LOT (ne pas toucher) : B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/) ; C → P2-681 à P2-683 (packages/ecluse_reference/)
Notes : après P2-671, faire la veille de mesure et proposer jusqu'à trois tâches « premier client » dans le compte rendu.
COMPTE RENDU SUR : #1103

## AGENT B
LOT : P2-672, P2-673, P2-674, P2-675, P2-676
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-684, P2-685 (packages/ecluse_audit/lib/src/rapport_dpo.dart, packages/ecluse_demo/, motifs de refus de packages/ecluse_ingest/) ; C → P2-681 à P2-683 (packages/ecluse_reference/)
Notes : REPRISE EN PREMIER de la PR #1097 (P2-672) sur sa branche, verdict bloquant de la sonde (17 régressions : téléphone ou numéro de voie voisin d'un IBAN par trois avalé puis en clair ; 12 avertissements perdus) : mettre chaque cas du rapport de la sonde en test, corriger, pousser sur la même branche (décision 155). Puis une règle par PR ; rejouer bench/inventaire_fuites.py avant et après dans chaque PR. P2-673 a déjà sa PR (#1098).
COMPTE RENDU SUR : #1103

## AGENT C
LOT : P2-681, P2-682, P2-683
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-684, P2-685 (packages/ecluse_audit/lib/src/rapport_dpo.dart, packages/ecluse_demo/, motifs de refus de packages/ecluse_ingest/) ; B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/)
COMPTE RENDU SUR : #1103
