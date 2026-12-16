# Lots des agents (tenu par le pilote)

Ce fichier remplace le texte de lancement quand un agent démarre seul, à heure fixe (décision 148).
Il est écrit par le pilote uniquement. Un agent le lit, ne le modifie jamais, et prend les tâches
de SA section dans l'ordre ; une tâche qui n'est plus « à faire » sur main est sautée comme d'habitude.

## AGENT A
LOT : P2-661, P2-659, P2-658
VEILLE : non
AUTRE LOT (ne pas toucher) : B → P2-651, P2-660 (packages/ecluse_redact/lib/src/ecluse.dart, packages/ecluse_audit/lib/src/audit_chain.dart, journal_audit.dart, bench/ pour P2-660) ; C → P2-655, P2-657, P2-656 (bench/, mesure du serveur de démo sans modification)
COMPTE RENDU SUR : #1074

## AGENT B
LOT : P2-651, P2-660
VEILLE : oui
AUTRE LOT (ne pas toucher) : A → P2-659, P2-658 (packages/ecluse_demo/) ; C → P2-655, P2-657, P2-656 (bench/ pour P2-656 et P2-657)
Notes : P2-651, voie (a) de la décision 145 (ecluse.dart autorisé) ; branche de nom différent de celle de la PR fermée #1061, qui est obsolète et ne compte pas pour la règle du premier temps.
COMPTE RENDU SUR : #1074

## AGENT C
LOT : P2-662, P2-663
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-659, P2-658 (packages/ecluse_demo/) ; B → P2-651, P2-660 (ecluse.dart, audit_chain.dart, journal_audit.dart, bench/ pour P2-660)
Notes : P2-656 sans dépendance nouvelle ; si un client HTTP est nécessaire, PR « bloqué ».
COMPTE RENDU SUR : #1074
