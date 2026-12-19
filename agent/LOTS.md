# Lots des agents (tenu par le pilote)

Ce fichier remplace le texte de lancement quand un agent démarre seul, à heure fixe (décision 148).
Il est écrit par le pilote uniquement. Un agent le lit, ne le modifie jamais, et prend les tâches
de SA section dans l'ordre ; une tâche qui n'est plus « à faire » sur main est sautée comme d'habitude.

## AGENT A
LOT : P2-781, P2-784, P2-694
VEILLE : oui
AUTRE LOT (ne pas toucher) : B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/) ; C → P2-681 à P2-683 (packages/ecluse_reference/)
Notes : après P2-671, faire la veille de mesure et proposer jusqu'à trois tâches « premier client » dans le compte rendu.
COMPTE RENDU SUR : #1114

## AGENT B
LOT : P2-772, P2-783
NOTE DU PILOTE (décision 201) : reprends d'abord la PR #1240 (P2-772) : premier verdict « bloquant » de la sonde. Un code postal et une commune, une adresse ou un établissement en minuscules placé juste avant « né le » + date dictée doit rester masqué comme sur la base. Test d'abord sur les cas cités par la sonde, puis garde de couverture à 0 moins masqué.
NOTE DU PILOTE (décision 203) : reprends ensuite la PR #1247 (P2-783) : premier verdict « bloquant ». Un téléphone, un e-mail, un FINESS, un SIRET ou un nom placé après une adresse dictée doit rester masqué comme sur la base.
NOTE DU PILOTE (décision 191) : P2-753 est reportée, ne reprends pas la PR #1208.
NOTE DU PILOTE (décision 187) : P2-752 est reportée, ne reprends pas la PR #1198.
NOTE DU PILOTE (décision 180) : la spec agent/specs/P2-735.md fait foi pour P2-736 à P2-740 (fichiers prévus et « Fini quand » de T1 à T5). Choix D1 : A. Ne reprends aucune des PR fermées #1129, #1137, #1153, #1154, #1155. P2-686 et P2-687 restent bloquées.
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-684, P2-685 (packages/ecluse_audit/lib/src/rapport_dpo.dart, packages/ecluse_demo/, motifs de refus de packages/ecluse_ingest/) ; C → P2-681 à P2-683 (packages/ecluse_reference/)
Notes : REPRISE EN PREMIER de la PR #1109 (P2-675) sur sa branche (décision 159) : verdict bloquant de la sonde, un mot suivi d'un prénom et d'un patronyme après « dossier de » / « à la demande de » / « entretien avec » laisse le patronyme en clair ; l'étendue doit couvrir tout le nom ou rien, jamais un nom à moitié ; mettre les cas des deux rapports de sonde en test ; réduire aussi les faux positifs sur les étiquettes de formulaire. Puis une règle par PR ; rejouer bench/inventaire_fuites.py avant et après. P2-672 est reportée (décision 157).
COMPTE RENDU SUR : #1114

## AGENT C
LOT : P2-782, P2-786, P2-787
NOTE DU PILOTE (décision 200) : P2-769 est reportée, ne reprends pas la PR #1232. La spec agent/specs/P2-777.md fait foi pour P2-780 et P2-782 (choix D1 à D4 : A).
NOTE DU PILOTE (décision 188) : REPRISE EN PREMIER de la PR #1209 (P2-760) sur sa branche : `packages/ecluse_reid/lib/src/pathologie_extraction.dart` et ses tests sont autorisés ; livre le correctif avec le test à compteur d'opérations, l'équivalence des sorties et la garde de couverture. P2-754 est reportée, ne reprends pas la PR #1199.
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-684, P2-685 (packages/ecluse_audit/lib/src/rapport_dpo.dart, packages/ecluse_demo/, motifs de refus de packages/ecluse_ingest/) ; B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/)
COMPTE RENDU SUR : #1114
