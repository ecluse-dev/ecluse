# Lots des agents (tenu par le pilote)

Ce fichier remplace le texte de lancement quand un agent démarre seul, à heure fixe (décision 148).
Il est écrit par le pilote uniquement. Un agent le lit, ne le modifie jamais, et prend les tâches
de SA section dans l'ordre ; une tâche qui n'est plus « à faire » sur main est sautée comme d'habitude.

## AGENT A
LOT : P2-664, P2-671, P2-668, P2-667
VEILLE : non
AUTRE LOT (ne pas toucher) : B → P2-660, P2-665 (ecluse.dart, audit_chain.dart, journal_audit.dart, bench/, bench/ETAT.md) ; C → P2-666, P2-670, P2-669 (mesures ; packages/ecluse_ingest/ pour P2-670)
COMPTE RENDU SUR : #1084

## AGENT B
LOT : P2-660, P2-665
VEILLE : oui
AUTRE LOT (ne pas toucher) : A → P2-664, P2-668, P2-667 (packages/ecluse_demo/) ; C → P2-666, P2-670, P2-669 (mesures ; packages/ecluse_ingest/ pour P2-670)
Notes : P2-665 autorise la modification de bench/ETAT.md.
COMPTE RENDU SUR : #1084

## AGENT C
LOT : P2-666, P2-670, P2-669
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-664, P2-668, P2-667 (packages/ecluse_demo/) ; B → P2-660, P2-665 (bench/, bench/ETAT.md)
COMPTE RENDU SUR : #1084
