# Lots des agents (tenu par le pilote)

Ce fichier remplace le texte de lancement quand un agent démarre seul, à heure fixe (décision 148).
Il est écrit par le pilote uniquement. Un agent le lit, ne le modifie jamais, et prend les tâches
de SA section dans l'ordre ; une tâche qui n'est plus « à faire » sur main est sautée comme d'habitude.

## AGENT A
LOT : P2-661, P2-664
VEILLE : non
AUTRE LOT (ne pas toucher) : B → P2-651, P2-660, P2-665 (ecluse.dart, audit_chain.dart, journal_audit.dart, bench/, bench/ETAT.md) ; C → P2-663, P2-666 (mesures, rien de versionné dans packages/)
COMPTE RENDU SUR : #1079

## AGENT B
LOT : P2-651, P2-660, P2-665
VEILLE : oui
AUTRE LOT (ne pas toucher) : A → P2-661, P2-664 (packages/ecluse_demo/) ; C → P2-663, P2-666 (mesures)
Notes : P2-651 a une PR ouverte (#1077) : elle sera sautée tant qu'elle est ouverte. P2-665 autorise la modification de bench/ETAT.md.
COMPTE RENDU SUR : #1079

## AGENT C
LOT : P2-663, P2-666
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-661, P2-664 (packages/ecluse_demo/) ; B → P2-660, P2-665 (bench/, bench/ETAT.md)
COMPTE RENDU SUR : #1079
