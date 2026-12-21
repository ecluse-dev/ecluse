# Lots des agents (tenu par le pilote)

Ce fichier remplace le texte de lancement quand un agent démarre seul, à heure fixe (décision 148).
Il est écrit par le pilote uniquement. Un agent le lit, ne le modifie jamais, et prend les tâches
de SA section dans l'ordre ; une tâche qui n'est plus « à faire » sur main est sautée comme d'habitude.

## AGENT A
LOT : P2-827, P2-831, P2-694
VEILLE : oui
AUTRE LOT (ne pas toucher) : B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/) ; C → P2-681 à P2-683 (packages/ecluse_reference/)
Notes : après P2-671, faire la veille de mesure et proposer jusqu'à trois tâches « premier client » dans le compte rendu.
COMPTE RENDU SUR : #1114

## AGENT B
LOT : P2-826, P2-837
NOTE DU PILOTE (décision 232) : REPRISE de la PR #1327 (P2-826) sur sa branche : verdict bloquant de la sonde (1er), `RangeError` quand le texte commence par le numéro OCR (position 0, `lastIndexOf('\n', start - 1)` avec `start` = 0 dans `_annonce`). Corriger le cas `start == 0`, ajouter les 14 cas du rapport de sonde en test, relancer le contrôle complet.
NOTE DU PILOTE (décision 231) : un agent E travaille aussi sur la détection ; ne touche pas à `nom_minuscules_detector.dart`.
NOTE DU PILOTE (décision 225) : P2-818 est fusionnée. Fais P2-823. P2-772, P2-783 et P2-803 restent reportées.
NOTE DU PILOTE (décision 191) : P2-753 est reportée, ne reprends pas la PR #1208.
NOTE DU PILOTE (décision 187) : P2-752 est reportée, ne reprends pas la PR #1198.
NOTE DU PILOTE (décision 180) : la spec agent/specs/P2-735.md fait foi pour P2-736 à P2-740 (fichiers prévus et « Fini quand » de T1 à T5). Choix D1 : A. Ne reprends aucune des PR fermées #1129, #1137, #1153, #1154, #1155. P2-686 et P2-687 restent bloquées.
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-825, P2-827, P2-831, P2-694 (packages/ecluse_demo/, packages/ecluse_audit/, LIMITES.md) ; C → P2-829 (nom de feuille) ; E → P2-835, P2-830 (nom_minuscules_detector.dart)
Notes : REPRISE EN PREMIER de la PR #1327 (P2-826) sur sa branche (voir note ci-dessus). P2-823 est fusionnée. Ancienne reprise : PR #1109 (P2-675) sur sa branche (décision 159) : verdict bloquant de la sonde, un mot suivi d'un prénom et d'un patronyme après « dossier de » / « à la demande de » / « entretien avec » laisse le patronyme en clair ; l'étendue doit couvrir tout le nom ou rien, jamais un nom à moitié ; mettre les cas des deux rapports de sonde en test ; réduire aussi les faux positifs sur les étiquettes de formulaire. Puis une règle par PR ; rejouer bench/inventaire_fuites.py avant et après. P2-672 est reportée (décision 157).
COMPTE RENDU SUR : #1114

## AGENT C
LOT : P2-829
NOTE DU PILOTE (décision 230) : pour P2-829, lis les précisions de la décision 230 en bas de QUEUE.md ; repars de main sur une branche neuve, #1323 est fermée.
NOTE DU PILOTE (décision 200) : P2-769 est reportée, ne reprends pas la PR #1232. La spec agent/specs/P2-777.md fait foi pour P2-780 et P2-782 (choix D1 à D4 : A).
NOTE DU PILOTE (décision 188) : REPRISE EN PREMIER de la PR #1209 (P2-760) sur sa branche : `packages/ecluse_reid/lib/src/pathologie_extraction.dart` et ses tests sont autorisés ; livre le correctif avec le test à compteur d'opérations, l'équivalence des sorties et la garde de couverture. P2-754 est reportée, ne reprends pas la PR #1199.
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-684, P2-685 (packages/ecluse_audit/lib/src/rapport_dpo.dart, packages/ecluse_demo/, motifs de refus de packages/ecluse_ingest/) ; B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/)
COMPTE RENDU SUR : #1114

## AGENT D
LOT : P2-832, P2-833, P2-834
VEILLE : non
AUTRE LOT (ne pas toucher) : A → page et serveur de la démo (`packages/ecluse_demo/lib/`, `web/`), LIMITES.md ; B et E → `packages/ecluse_redact/`, `packages/ecluse_core/` ; C → `packages/ecluse_ingest/`
Notes : tes trois premières tâches n'écrivent que des rapports, des specs et de la documentation. Un défaut vu dans la démo se rapporte, il ne se corrige pas ici.
COMPTE RENDU SUR : #1114

## AGENT E
LOT : P2-835, P2-830
NOTE DU PILOTE (décision 235) : REPRISE de la PR #1333 (P2-835) sur une branche neuve depuis `main` : verdict bloquant de la sonde (1er), 46 régressions (un troisième mot masqué sur la base passe en clair après « CONTACTER nom nom prénom ou nom ») ; faux positifs hors liste 53 %, sigles 50 %, communes 21 %. Corriger les régressions, réduire les faux positifs, relancer le contrôle. P2-830 est fusionnée.
VEILLE : non
AUTRE LOT (ne pas toucher) : B → normalisation OCR, téléphone, date, numéros (P2-826, P2-837) ; A et D → `packages/ecluse_demo/` ; C → `packages/ecluse_ingest/`
Notes : P2-772, P2-783 et P2-803 sont reportées, ne reprends aucune de leurs PR fermées. Une règle par PR.
COMPTE RENDU SUR : #1114

## AGENT F
LOT : P2-836
VEILLE : non
AUTRE LOT (ne pas toucher) : tout fichier de `packages/*/lib/` (ta première tâche est une mesure)
Notes : périmètre de CLAUDE.md règle 7 tenu ; rien n'est livré sur l'image, l'OCR, le LLM ou le NER sans critère GO/STOP du mainteneur.
COMPTE RENDU SUR : #1114

## AGENT D
LOT : P2-832, P2-833, P2-834
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-825, P2-827, P2-831, P2-694 (packages/ecluse_demo/, packages/ecluse_audit/, LIMITES.md) ; B → P2-826, P2-837 (normalisation OCR, téléphone, date) ; C → P2-829 (nom de feuille) ; E → P2-835, P2-830 (nom_minuscules_detector.dart) ; F → P2-836 (état de la feuille de route)
Notes : domaine = démo montrable et version publiable. Rapports, specs et doc uniquement : aucun code de production. P2-834 attend P2-832.
COMPTE RENDU SUR : #1114

## AGENT E
LOT : P2-835, P2-830
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-825, P2-827, P2-831, P2-694 (packages/ecluse_demo/, packages/ecluse_audit/, LIMITES.md) ; B → P2-826, P2-837 (normalisation OCR, téléphone, date, number_detector.dart) ; C → P2-829 (nom de feuille) ; D → P2-832, P2-833, P2-834 (démo, spec, doc) ; F → P2-836 (état de la feuille de route)
Notes : domaine = détection, en parallèle de B, sur des fichiers différents. Ne touche pas nom_detector.dart, number_detector.dart, date_detector.dart, phone_detector.dart (fichiers de B). P2-835 passe par la sonde.
COMPTE RENDU SUR : #1114

## AGENT F
LOT : P2-836
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-825, P2-827, P2-831, P2-694 ; B → P2-826, P2-837 ; C → P2-829 ; D → P2-832, P2-833, P2-834 ; E → P2-835, P2-830
Notes : domaine = feuille de route (ROADMAP.md). Toujours dans l'ordre : mesure, puis spec, puis code. Périmètre CLAUDE.md règle 7 tenu.
COMPTE RENDU SUR : #1114
