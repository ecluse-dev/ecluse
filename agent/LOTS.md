# Lots des agents (tenu par le pilote)

Ce fichier remplace le texte de lancement quand un agent démarre seul, à heure fixe (décision 148).
Il est écrit par le pilote uniquement. Un agent le lit, ne le modifie jamais, et prend les tâches
de SA section dans l'ordre ; une tâche qui n'est plus « à faire » sur main est sautée comme d'habitude.

## AGENT A
LOT : P2-694, P2-727, P2-728
VEILLE : oui
AUTRE LOT (ne pas toucher) : B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/) ; C → P2-681 à P2-683 (packages/ecluse_reference/)
Notes : après P2-671, faire la veille de mesure et proposer jusqu'à trois tâches « premier client » dans le compte rendu.
COMPTE RENDU SUR : #1114

## AGENT B
LOT : P2-715, P2-716, P2-686, P2-687
NOTE DU PILOTE (décision 175) : REPRISE EN PREMIER de la PR #1154 (P2-715) sur sa branche : derrière « épouse » ou « ep. », un conjoint écrit « prénom + nom » ou un nom double commençant par un prénom doit être masqué en entier (il l'était sur main). Ajoute ces cas en tests avant de corriger. Un second « bloquant » reporte P2-715. P2-714, P2-695 et P2-701 restent reportées.
NOTE DU PILOTE (décision 176) : ENSUITE, REPRISE de la PR #1155 (P2-716) sur sa branche : « nom / prénom nom » doit garder le patronyme masqué, et la règle ne doit jamais couper une entité voisine (établissement, adresse, commune, plaque) après « / ». Ajoute ces cas en tests avant de corriger. Un second « bloquant » reporte P2-716.
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-684, P2-685 (packages/ecluse_audit/lib/src/rapport_dpo.dart, packages/ecluse_demo/, motifs de refus de packages/ecluse_ingest/) ; C → P2-681 à P2-683 (packages/ecluse_reference/)
Notes : REPRISE EN PREMIER de la PR #1109 (P2-675) sur sa branche (décision 159) : verdict bloquant de la sonde, un mot suivi d'un prénom et d'un patronyme après « dossier de » / « à la demande de » / « entretien avec » laisse le patronyme en clair ; l'étendue doit couvrir tout le nom ou rien, jamais un nom à moitié ; mettre les cas des deux rapports de sonde en test ; réduire aussi les faux positifs sur les étiquettes de formulaire. Puis une règle par PR ; rejouer bench/inventaire_fuites.py avant et après. P2-672 est reportée (décision 157).
COMPTE RENDU SUR : #1114

## AGENT C
LOT : P2-719, P2-725, P2-726
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-684, P2-685 (packages/ecluse_audit/lib/src/rapport_dpo.dart, packages/ecluse_demo/, motifs de refus de packages/ecluse_ingest/) ; B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/)
COMPTE RENDU SUR : #1114
