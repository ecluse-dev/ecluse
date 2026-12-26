# Lots des agents (tenu par le pilote)

Ce fichier remplace le texte de lancement quand un agent démarre seul, à heure fixe (décision 148).
Il est écrit par le pilote uniquement. Un agent le lit, ne le modifie jamais, et prend les tâches
de SA section dans l'ordre ; une tâche qui n'est plus « à faire » sur main est sautée comme d'habitude.

## RÈGLES COMMUNES (décision 310, à la demande du mainteneur)

Elles précisent le texte de lancement sur l'emploi du temps ; `CLAUDE.md` et les contrôles avant PR restent entiers.

1. **Départ.** Si la CI du dernier commit de `main` est verte (`gh api repos/ecluse-dev/ecluse/commits/main/check-runs`), ne relance pas `melos run test` sur `main` : elle vaut la vérification. Sinon, lance-la.
2. **Jamais d'attente les bras croisés.** Les contrôles longs (suite entière, garde de couverture, `compare_aleatoire.sh`) tournent en arrière-plan, dans leur propre arbre de travail (`git worktree`). Pendant ce temps, commence la tâche suivante de ton lot. Une seule suite entière à la fois, `dart test -j 2`. Pendant le développement, seulement les tests des fichiers touchés.
3. **Garde anti-doublon.** Une session dont le compte rendu est publié après son dernier commit est finie : ne t'arrête pas pour elle, même si ce commit a moins de 45 minutes.
4. **Tâche sautée** (PR déjà ouverte, branche existante, dépendance absente) : passe tout de suite à la suivante. Ne t'arrête que si aucune tâche du lot n'est prenable.
5. **Plafond de PR atteint** : pousse la branche, écris « PR à ouvrir par le pilote » dans le compte rendu avec sa description, et continue.
6. **Deux tâches qui touchent le même fichier** partent chacune de `main` : le pilote résout le conflit. Ne les enchaîne pas l'une sur l'autre.

## AGENT A
LOT : P2-1218, P2-1219, P2-1220, P2-410, P2-1163
NOTE DU PILOTE (décision 314) : P2-1182, P2-1199 et P2-1167 sont fusionnées : belle nuit. #1789 (P2-1163) attend sa sonde. P2-1197 attend la réponse du mainteneur sur les patronymes.
NOTE DU PILOTE (décision 313) : rien de neuf ; le pilote a complété la liste de « Ch 7 » d’après la sonde.
NOTE DU PILOTE (décision 312) : P2-1177 est fusionnée, bien resserrée.
NOTE DU PILOTE (décision 310) : lot allongé : cinq tâches prenables. Lis les règles communes en tête de fichier.
NOTE DU PILOTE (décision 309) : #1746 est renvoyée, bonne fermeture mais trop de mots ordinaires masqués : P2-1177 demande un indice, pas une liste plus longue.
NOTE DU PILOTE (décision 308) : P2-1155 est fusionnée, recommandation retenue : P2-1167. Finis #1746 dans sa branche. #1742 est écartée : P2-1163 n’en garde que les deux voies sûres.
NOTE DU PILOTE (décision 307) : P2-1150 est fusionnée : c’est la mesure la plus utile de la semaine. Ta proposition 1 passe devant tout.
NOTE DU PILOTE (décision 306) : P2-1142 et P2-1132 sont fusionnées. P2-1139 : réponse C, la limite est écrite ; ton arrêt était juste. P2-1149 est un recul trouvé par l’agent F.
NOTE DU PILOTE (décision 305) : P2-1131 est fusionnée ; le pilote a ajouté les particules « Das », « Do », « Bint »… que le test de la démo protégeait. P2-1142 d’abord.
NOTE DU PILOTE (décision 304) : P2-1139 est ajoutée après tes deux premières tâches.
NOTE DU PILOTE (décision 303) : P2-1109, P2-1120, P2-1121 et P2-1122 sont fusionnées : cinq fuites fermées en une nuit. P2-1131 et P2-1132 sont tes propositions. « Margit G. Le Goff » sans civilité : non, la particule française seule n’est pas un indice.
NOTE DU PILOTE (décision 302) : tes propositions sont devenues P2-1120 à P2-1122.
NOTE DU PILOTE (décision 301) : P2-1108 est fusionnée ; deux restes de sa sonde sont corrigés par le pilote. Après P2-1109, propose jusqu’à trois fiches sur les noms encore en clair.
NOTE DU PILOTE (décision 300) : P2-1098 (règle 3) est fusionnée ; ses autres formes sont P2-1109. P2-1101 : bon arrêt, la fiche est abandonnée. Ensuite, propose jusqu’à trois fiches sur les noms encore en clair.
NOTE DU PILOTE (décision 299) : P2-1100 est fusionnée du premier coup. #1681 est écartée : « Bilan J. von Hartzen » partait en clair ; P2-1108 donne la construction. Une règle qui démasque doit garder le nom et ne rendre que le mot courant.
NOTE DU PILOTE (décision 296) : #1669 (P2-1097) n'est pas fusionnée : 127 numéros redevenaient lisibles. Reprise stricte en P2-1101.
NOTE DU PILOTE (décision 295) : les règles 1 de P2-1087 et P2-1094 sont fusionnées ; leurs suites sont P2-1097 et P2-1098. P2-1096 vient de la sonde de #1663.
NOTE DU PILOTE (décision 294) : P2-1085 (règle 1) est fusionnée ; ses trois autres formes sont P2-1094.
NOTE DU PILOTE (décision 293) : P2-1087 EN PREMIER : la sonde de #1650 montre ce qui reste de P2-1078.
NOTE DU PILOTE (décision 292) : P2-1078 est fusionnée du premier coup, sans régression. P2-1085 reprend ce que la sonde a trouvé sur les initiales.
NOTE DU PILOTE (décision 290) : P2-1069 est fusionnée. P2-1078 est pour toi. Ensuite, propose jusqu’à trois fiches sur les noms encore en clair, avec leur mesure.
NOTE DU PILOTE (décision 289) : P2-1057 est reportée : tes deux mesures sont nettes, merci. Après P2-1069, propose jusqu’à trois fiches sur les noms encore en clair.
NOTE DU PILOTE (décision 287) : P2-1040 est enfin fusionnée, merci pour les deux reprises. P2-1057 : lis « P2-1057, reprise » en bas de QUEUE.md.
NOTE DU PILOTE (décision 286) : #1607 n’a aucune régression ; il reste « P2-1040, seconde reprise ». La sonde du 24 décembre, 10 h 22, liste les mots à écarter : corrige par règle (nom commun, sigle), pas un mot à la fois.
NOTE DU PILOTE (décision 284) : P2-1040 : lis « P2-1040, seconde reprise » en bas de QUEUE.md. Les dossiers sont réglés, reste le sur-masquage.
NOTE DU PILOTE (décision 282) : P2-1041 est fusionnée. P2-1040 : lis « P2-1040, reprise » en bas de QUEUE.md, `ecluse.dart` est autorisé.
NOTE DU PILOTE (décision 281) : P2-1026 est fusionnée, conclusion nette. P2-1040 EN PREMIER : c’est la première cause de noms étrangers en clair.
NOTE DU PILOTE (décision 280) : P2-1028 est fusionnée.
NOTE DU PILOTE (décision 279) : P2-1028 est renvoyée : lis « P2-1028, reprise » en bas de QUEUE.md. P2-1040 et P2-1041 viennent du lot E.
NOTE DU PILOTE (décision 278) : P2-1030 est fusionnée. Finis P2-1028.
NOTE DU PILOTE (décision 275) : P2-1017 et le correctif de P2-1012 sont fusionnés.
NOTE DU PILOTE (décision 274) : P2-1012 est fusionnée. P2-1030 EN PREMIER ; finis P2-1017 si elle est commencée.
NOTE DU PILOTE (décision 273) : P2-998 est fusionnée. P2-1012 EN PREMIER.
NOTE DU PILOTE (décision 272) : P2-996 et P2-997 sont fusionnées. Finis P2-998 si elle est commencée.
NOTE DU PILOTE (décision 271) : P2-1012 et P2-1017 ajoutées, du code de détection : `bench/compare_aleatoire.sh` avec et sans `--dossiers` obligatoire. Le mainteneur veut une couverture bien plus large : ces fiches passent devant les fuites rares.
NOTE DU PILOTE (décision 269) : P2-986 et P2-987 sont fusionnées.
NOTE DU PILOTE (décision 265) : P2-979 et P2-980 sont fusionnées.
NOTE DU PILOTE (décision 264) : P2-979 couvre aussi la décision 264, point 5.
NOTE DU PILOTE (décision 263) : P2-965 est fusionnée, très utile : elle a montré des noms oubliés. `compare_aleatoire.sh --dossiers` est obligatoire pour toute PR de détection.
NOTE DU PILOTE (décision 262) : P2-963 est fusionnée. Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 261) : P2-952 est fusionnée. Tout nom masqué doit aussi être contrôlé en dossier de deux pièces (décision 261, point 2).
NOTE DU PILOTE (décision 260) : P2-947 est fusionnée. P2-963 après P2-952.
NOTE DU PILOTE (décision 257) : P2-931 et P2-932 sont fusionnées. P2-947 couvre aussi P2-925 (voir décision 257, point 3).
NOTE DU PILOTE (décision 256) : P2-912, P2-930 et P2-933 sont fusionnées : P2-931 est débloquée.
NOTE DU PILOTE (décision 255) : P2-928 et P2-863 sont fusionnées. P2-930 vient de la sonde de #1447 : `packages/ecluse_reid/` ou `packages/ecluse_reference/` est autorisé pour elle.
NOTE DU PILOTE (décision 254) : P2-928 EN PREMIER : c'est ce que voit un visiteur de la démo.
NOTE DU PILOTE (décision 252) : P2-862, P2-874 et P2-905 sont fusionnées : P2-863 (bouton « Expliquer ») est débloquée.
NOTE DU PILOTE (décision 251) : P2-895 et P2-896 sont fusionnées. Dans P2-905, corriger aussi `packages/ecluse_demo/DOCUMENT-SCANNE.md` § 1 : une image dans un `.docx` ou un `.odt` est maintenant signalée.
NOTE DU PILOTE (décision 250) : tes scripts temporaires vont hors du dépôt. N'efface jamais un dossier versionné pour ranger ; avant chaque push, `git diff --name-status origin/main...HEAD` ne doit montrer aucun « D » que la fiche ne prévoit pas.
NOTE DU PILOTE (décision 249) : P2-912 ajoutée ; `bench/ETAT.md` est autorisé pour cette tâche.
NOTE DU PILOTE (décision 247) : P2-874 est débloquée : P2-845 est fusionnée, P2-846 est reportée.
NOTE DU PILOTE (décision 245) : P2-859 et P2-883 sont faites. P2-896 d'abord.
NOTE DU PILOTE (décision 242) : P2-694 et P2-857 sont fusionnées. Le masquage des listes de nombres dictés est accepté tel quel ; P2-883 l'écrit dans `LIMITES.md`.
NOTE DU PILOTE (décision 238) : la branche `claude/P2-694-mesure-mise-en-page-1671-1687` est obsolète (elle ne contient que la ligne de statut, sans rapport) : refais P2-694 sur une branche neuve `claude/P2-694-essai-2`. Son message de commit désigne P2-673 : à vérifier, pas à recopier. Rapport dans `agent/specs/P2-694.md`.
NOTE DU PILOTE (décision 237) : toutes tes tâches précédentes sont fusionnées. Fiches en bas de QUEUE.md.
VEILLE : oui
AUTRE LOT (ne pas toucher) : B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/) ; C → P2-681 à P2-683 (packages/ecluse_reference/)
Notes : après P2-671, faire la veille de mesure et proposer jusqu'à trois tâches « premier client » dans le compte rendu.
COMPTE RENDU SUR : #1114

## AGENT B
LOT : P2-1207, P2-1183, P2-1208, P2-1198, P2-1164, P2-1165
NOTE DU PILOTE (décision 314) : `agent/specs/P2-1205.md` chiffre la fuite de P2-1183 : 360 sur 1 600, avec sa grille.
NOTE DU PILOTE (décision 313) : P2-1178 et P2-1184 sont fusionnées ; la question des patronymes est posée au mainteneur. P2-1160 attend sa réponse.
NOTE DU PILOTE (décision 312) : P2-1162 est fusionnée. P2-1184 décide de la suite de P2-1177 et P2-1153 : fais-la tôt.
NOTE DU PILOTE (décision 310) : P2-1183 est proche de P2-1162 : si la cause est la même, une seule PR. P2-1184 est ta proposition, elle décidera de P2-1153 et P2-1160. #1752 attend sa sonde.
NOTE DU PILOTE (décision 309) : P2-1178 est ajoutée. « Patiente », « Résident », « Usager » sont maintenant lus par `metier_patronyme_detector.dart` : pars de `main` à jour.
NOTE DU PILOTE (décision 308) : #1741 et #1743 sont écartées par leurs sondes ; P2-1164 et P2-1165 disent quoi fermer. Les fuites passent devant.
NOTE DU PILOTE (décision 307) : P2-1143 et P2-1123 sont fusionnées. Le pilote a ajouté une liste d’étiquettes et de sigles jamais lus comme un nom derrière ces tournures (`_etiquettesEtSigles`) : réutilise-la.
NOTE DU PILOTE (décision 305) : P2-1133 (#1721) est fusionnée : retirer le métier après toute la lecture est la bonne construction, bien plus sûre que l’écarter pendant.
NOTE DU PILOTE (décision 304) : P2-1112 est fusionnée, étendue aux patronymes qui sont aussi des prénoms. P2-1133 remplace P2-1086, dont les branches existaient déjà.
NOTE DU PILOTE (décision 303) : P2-1086 (règle 2) est fusionnée ; reste sa règle des métiers et des états. P2-1112 d’abord. Merci pour les écarts d’`ETAT.md` : ils ont fait trouver un vrai recul.
NOTE DU PILOTE (décision 302) : P2-1112 EN PREMIER, avant toute autre règle de P2-1086 : une consigne au sens inversé est le pire effet du masquage.
NOTE DU PILOTE (décision 301) : P2-1112 EN PREMIER : une consigne au sens inversé est le pire effet du masquage.
NOTE DU PILOTE (décision 300) : P2-1105 est fusionnée : la double lecture est propre et la négation est sauvée. P2-1086 : règles 2 à 4.
NOTE DU PILOTE (décision 299) : P2-1086 (règle 1) est fusionnée ; il reste ses règles 2 à 4. P2-1105 EN PREMIER.
NOTE DU PILOTE (décision 298) : #1677 (P2-1095) est écartée : « Sans », « Celle », « Deux » sont de vrais patronymes. P2-1105 EN PREMIER, la construction est dans la fiche. Le point de passage unique était la bonne idée.
NOTE DU PILOTE (décision 297) : P2-1073 est fusionnée. P2-1095 EN PREMIER, comme déjà demandé : deux agents en dépendent.
NOTE DU PILOTE (décision 295) : P2-1095 EN PREMIER : P2-1072 apprenait « NE » et effaçait des négations. Le chemin est corrigé, la garde générale est pour toi. Dans toute PR qui apprend un nom, ajoute « Il ne faut pas la lever » en pièce suivante.
NOTE DU PILOTE (décision 294) : P2-1072 est fusionnée : 4 000 cas en clair sur 4 000 fermés.
NOTE DU PILOTE (décision 292) : P2-1063 (règle 1) est fusionnée : la lecture ajoutée après coup est la bonne forme, garde-la pour P2-1072, P2-1073 et P2-1086.
NOTE DU PILOTE (décision 290) : P2-1071 est fusionnée. Très bon arrêt sur P2-1064 : ta fiche corrigée est P2-1075.
NOTE DU PILOTE (décision 289) : lis « P2-1063, reprise » et « P2-1064, précision » en bas de QUEUE.md. Tes deux propositions sur les capitales sont P2-1072 et P2-1073.
NOTE DU PILOTE (décision 288) : P2-1049 est fusionnée. P2-1071 en est le reste.
NOTE DU PILOTE (décision 285) : P2-1053 et P2-1054 sont fusionnées, ton arbitrage « NÉE GAUCHÈRE » est accepté. Le troisième corpus ne sert à régler aucune règle, y compris les tiennes.
NOTE DU PILOTE (décision 281) : P2-1039 et P2-1043 sont fusionnées : 28 → 17 mots masqués à tort. Deux régressions vues par la sonde sont corrigées par le pilote (décision 281, point 9) : lis-les. Toute règle appliquée à chaque nom doit avoir un test de croissance.
NOTE DU PILOTE (décision 278) : P2-1038 est fusionnée : le second corpus à l’aveugle est très utile, rejoue-le pour tes deux tâches. Ta fuite signalée dans #1588 est fermée, très bon réflexe. P2-1039 : lis « P2-1039, reprise ».
NOTE DU PILOTE (décision 277) : P2-1035, P2-989 et P2-1027 sont fusionnées : 50 → 28 mots masqués à tort, le meilleur gain de la semaine.
NOTE DU PILOTE (décision 275) : P2-1029 est fusionnée, merci pour la rapidité. P2-1035 EN PREMIER, puis P2-989 : 22 des 50 mots encore masqués à tort.
NOTE DU PILOTE (décision 273) : P2-999 et P2-1000 sont fusionnées, très utiles. P2-973 : lis « P2-973, seconde reprise » en bas de QUEUE.md. P2-989 vise 22 des 50 mots encore masqués à tort.
NOTE DU PILOTE (décision 270) : P2-999 et P2-1000 EN PREMIER (fuites de patronymes). P2-973 : reprise de #1530 à la suite, lis « P2-973, reprise » en bas de QUEUE.md. P2-990 est fusionnée : l’indicateur part de 50 mots, plus de 63.
NOTE DU PILOTE (décision 269) : P2-976 est fusionnée, bonne réunion. P2-999 EN PREMIER : fuite de patronyme, même derrière une civilité. Finis P2-973 si elle est commencée.
NOTE DU PILOTE (décision 268) : P2-976 EN PREMIER, puis P2-989 (22 mots masqués à tort). P2-990 passe à l’agent D. Le mainteneur suit désormais le nombre de mots masqués à tort : donne ce nombre et celui des noms en clair (`bench/generate_corpus_travail.py --compte`), avant et après, dans toute PR sur les noms.
NOTE DU PILOTE (décision 266) : P2-989 et P2-990 ajoutées. P2-976 reste EN PREMIER.
NOTE DU PILOTE (décision 264) : P2-970 est fusionnée. P2-976 EN PREMIER.
NOTE DU PILOTE (décision 263) : P2-964 est fusionnée. P2-976 EN PREMIER. `compare_aleatoire.sh --dossiers` est obligatoire pour toute PR de détection.
NOTE DU PILOTE (décision 262) : P2-973 ajoutée. Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 261) : P2-954 à P2-957 sont fusionnées. P2-964 EN PREMIER : une régression de P2-900. Tout nom masqué doit aussi être contrôlé en dossier de deux pièces (décision 261, point 2).
NOTE DU PILOTE (décision 260) : P2-921 est fusionnée, ta reprise par union était la bonne.
NOTE DU PILOTE (décision 258) : P2-900 et P2-940 sont fusionnées. REPRISE EN PREMIER de #1471 (P2-921) : lis « P2-921, reprise » en bas de QUEUE.md, les fichiers que tu demandais sont autorisés.
NOTE DU PILOTE (décision 256) : aucune de tes PR n’attend ; continue ton lot dans l’ordre.
NOTE DU PILOTE (décision 255) : P2-899 et P2-894 sont fusionnées : P2-900 est débloquée, P2-921 aussi (P2-913 fusionnée). Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 254) : pour toute PR de détection, lance `bench/compare_aleatoire.sh origin/main HEAD` et mets son résultat dans la PR ; chaque mot démasqué est nommé et justifié.
NOTE DU PILOTE (décision 252) : P2-880 et P2-858 sont fusionnées par le pilote. P2-899 EN PREMIER : fuite la plus ordinaire d'un formulaire.
NOTE DU PILOTE (décision 250) : tes scripts temporaires vont hors du dépôt. N'efface jamais un dossier versionné pour ranger ; avant chaque push, `git diff --name-status origin/main...HEAD` ne doit montrer aucun « D » que la fiche ne prévoit pas.
NOTE DU PILOTE (décision 248) : le corpus `bench/generate_corpus_decision_ner.py` est réservé à la décision sur le NER. Ne l'utilise ni pour écrire ni pour régler un détecteur.
NOTE DU PILOTE (décision 247) : P2-891 est fusionnée ; la fiche que tu proposes devient P2-899, EN PREMIER.
NOTE DU PILOTE (décision 245) : P2-856 est fusionnée. P2-891 : `agent/specs/P2-890.md` § 1 montre déjà que la fuite est nulle sur les corpus flous ; vérifie-le, réponds à la question centrale, sans construire de nouveau corpus (c'est P2-892, agent D).
NOTE DU PILOTE (décision 244) : P2-846 est reportée après un second verdict bloquant, #1368 est fermée : ne la reprends pas. P2-891 ouvre le chantier du NER local, une mesure.
NOTE DU PILOTE (décision 242) : la reprise de #1368 (P2-846) reste la première tâche. P2-880 est une spec, prenable tout de suite.
NOTE DU PILOTE (décision 241) : REPRISE EN PREMIER de la PR #1368 (P2-846) sur sa branche, premier verdict bloquant de la sonde (58 régressions). Lis « P2-846, reprise » en bas de QUEUE.md : deux règles à retirer, trois à resserrer.
NOTE DU PILOTE (décision 237) : P2-826 et P2-837 sont fusionnées (#1327, #1342) ; plus aucune reprise en cours. Fais P2-846 : ne touche pas à `ecluse.dart` ni à `tableau_csv.dart` (agent E).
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
LOT : P2-1216, P2-1217, P2-1214, P2-1215, P2-484, P2-1169
NOTE DU PILOTE (décision 314) : P2-1195 est fusionnée : la seconde rétention que tu as trouvée était la vraie faille. La branche `claude/P2-484-type3-sans-ressources` est OBSOLÈTE : ne la compte pas.
NOTE DU PILOTE (décision 313) : P2-1181 est fusionnée. P2-1168 est reportée : ton constat après la sonde est honnête et juste.
NOTE DU PILOTE (décision 312) : P2-1180 est fusionnée : ton défaut de cache passe devant tout. Finis #1761 dans sa branche.
NOTE DU PILOTE (décision 310) : `ecluse.dart` est autorisé pour P2-1179. Ton arrêt sur #1745 était juste.
NOTE DU PILOTE (décision 308) : P2-1144 est fusionnée. La CI de #1745 est rouge sur le premier commit : finis-la dans sa branche.
NOTE DU PILOTE (décision 307) : P2-1158 est une vraie fuite, trouvée ce matin. #1733 n’est pas intégrée : elle ne contenait que le début du rapport ; finis-la dans sa branche.
NOTE DU PILOTE (décision 306) : P2-1129 et P2-1130 sont fusionnées depuis leurs branches : ouvre toujours la PR dès le premier commit, même en brouillon, sinon le pilote ne voit pas ton travail. Après P2-1144, propose jusqu’à trois fiches de coût ou de fiabilité.
NOTE DU PILOTE (décision 305) : P2-1111 est abandonnée : ton arrêt était le bon choix, et ton test de garde est fusionné.
NOTE DU PILOTE (décision 303) : P2-1110 est fusionnée, mesure très claire ; tes deux propositions sont P2-1129 et P2-1130.
NOTE DU PILOTE (décision 302) : rien ne change ; après P2-1111, propose jusqu’à trois fiches de coût.
NOTE DU PILOTE (décision 300) : P2-1083 est fusionnée, sortie identique. Les trois étapes de ta spec sont faites : mesure ce qui reste.
NOTE DU PILOTE (décision 297) : P2-1082 est fusionnée, sortie identique : le mode vérification est exemplaire. Même exigence pour P2-1083. Ensuite, propose jusqu’à trois fiches de coût, avec leur gain mesuré.
NOTE DU PILOTE (décision 294) : P2-1081 est fusionnée, sans aucun changement de sortie. P2-1082 est débloquée : c’est le gain que verra un utilisateur.
NOTE DU PILOTE (décision 291) : P2-1066 et P2-1067 sont fusionnées : 47 s → 34 s, sortie identique, et une spec exemplaire. Les trois étapes sont pour toi, une PR chacune, dans l’ordre.
NOTE DU PILOTE (décision 287) : P2-1061 et P2-1052 sont fusionnées. Ton profil de P2-1062 est très clair : tes propositions 1 et 2 sont pour toi.
NOTE DU PILOTE (décision 285) : P2-1062 EN PREMIER : la démo ne doit pas mettre une minute sur un long document. P2-1061 est le reste vu par la sonde de P2-1005.
NOTE DU PILOTE (décision 284) : P2-1058 et P2-1005 sont fusionnées : « ID patient » est masqué, et la règle des dates est la bonne. Propose jusqu’à trois fiches de sécurité ensuite.
NOTE DU PILOTE (décision 283) : P2-1051 et P2-1050 sont fusionnées. P2-1058 EN PREMIER : « ID patient » est au cœur du projet. P2-1005 : lis « P2-1005, troisième reprise », la solution y est.
NOTE DU PILOTE (décision 281) : P2-1016 et P2-1044 sont fusionnées : le plus gros gain de couverture de la semaine. P2-1005 : lis « P2-1005, seconde reprise ».
NOTE DU PILOTE (décision 278) : P2-1034 et P2-1031 sont fusionnées. P2-1005 : lis « P2-1005, seconde reprise ». P2-1016 : lis « P2-1016, complément ».
NOTE DU PILOTE (décision 277) : P2-1034 EN PREMIER : dernière régression ouverte. P2-1005 : lis « P2-1005, seconde reprise » en bas de QUEUE.md.
NOTE DU PILOTE (décision 276) : P2-1031 : lis sa « reprise » en bas de QUEUE.md. P2-1034 reste EN PREMIER.
NOTE DU PILOTE (décision 275) : P2-1002 et P2-1020 sont fusionnées. P2-1034 EN PREMIER : les restes de P2-1002.
NOTE DU PILOTE (décision 274) : P2-1004 est fusionnée. P2-1002 et P2-1005 : lis leurs « reprise » en bas de QUEUE.md.
NOTE DU PILOTE (décision 272) : P2-1020 ajoutée, retour de la sonde sur #1540.
NOTE DU PILOTE (décision 271) : P2-943 et P2-991 sont fusionnées. P2-1002 EN PREMIER. Le mainteneur veut une couverture bien plus large : ces fiches passent devant les fuites rares.
NOTE DU PILOTE (décision 269) : P2-1002 EN PREMIER, elle est courte ; finis d’abord ce que tu as commencé.
NOTE DU PILOTE (décision 268) : P2-974 est abandonnée, bon arrêt. P2-991 EN PREMIER si P2-943 n’est pas commencée. Le mainteneur suit désormais le nombre de mots masqués à tort : donne ce nombre et celui des noms en clair (`bench/generate_corpus_travail.py --compte`), avant et après, dans toute PR sur les noms.
NOTE DU PILOTE (décision 267) : P2-977 est fusionnée. Finis ce que tu as commencé, puis P2-991. Rejoue aussi `bench/generate_corpus_travail.py` pour toute règle sur les noms.
NOTE DU PILOTE (décision 263) : P2-968 est fusionnée. P2-977 EN PREMIER. `compare_aleatoire.sh --dossiers` est obligatoire pour toute PR de détection.
NOTE DU PILOTE (décision 262) : P2-974 ajoutée. Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 261) : P2-949, P2-945 et P2-903 sont fusionnées. Ne jamais écraser un fichier de test existant : ton test de P2-903 a été renommé. Tout nom masqué doit aussi être contrôlé en dossier de deux pièces (décision 261, point 2).
NOTE DU PILOTE (décision 260) : P2-945 a encore fait échouer une CI sans défaut (#1478) : fais-la juste après P2-949.
NOTE DU PILOTE (décision 257) : P2-941 est fusionnée. P2-949 EN PREMIER : tu as vu cette fuite, elle est réelle.
NOTE DU PILOTE (décision 256) : P2-911, P2-885, P2-916 et P2-867 sont fusionnées. #1459 (P2-941) attend sa description et une sonde. P2-945 : les fichiers de test de coût te sont autorisés, elle fait échouer la CI de tous.
NOTE DU PILOTE (décision 255) : P2-913 est fusionnée. P2-911 : rouvre #1415 sur sa branche, fusionne `main`, rejoue ses cas ; puis P2-885 (#1398) de même. Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 254) : pour toute PR de détection, lance `bench/compare_aleatoire.sh origin/main HEAD` et mets son résultat dans la PR ; chaque mot démasqué est nommé et justifié.
NOTE DU PILOTE (décision 252) : P2-913 est élargie et passe AVANT TOUT : lis sa fiche en entier. #1415 (P2-911) est en reprise après elle.
NOTE DU PILOTE (décision 251) : P2-897 est fusionnée. #1398 est fermée : P2-913 d'abord, EN PREMIER.
NOTE DU PILOTE (décision 250) : tes scripts temporaires vont hors du dépôt. N'efface jamais un dossier versionné pour ranger ; avant chaque push, `git diff --name-status origin/main...HEAD` ne doit montrer aucun « D » que la fiche ne prévoit pas.
NOTE DU PILOTE (décision 249) : REPRISE EN PREMIER de la PR #1398 (P2-885) sur sa branche, premier verdict bloquant. Lis « P2-885, reprise » en bas de QUEUE.md.
NOTE DU PILOTE (décision 248) : P2-911 ajoutée ; le détecteur d'adresses est autorisé.
NOTE DU PILOTE (décision 247) : #1398 (P2-885) attend la sonde. P2-903 : le détecteur de noms concerné est autorisé.
NOTE DU PILOTE (décision 246) : P2-866 est fusionnée (#1394) ; le défaut que tu as vu devient P2-897. #1389 est fermée, doublon de #1381.
NOTE DU PILOTE (décision 244) : P2-875 est fusionnée (#1381). P2-885 en premier.
NOTE DU PILOTE (décision 243) : P2-860 est fusionnée ; ta fiche devient P2-885, à faire juste après P2-875 (`casse.dart` et son test sont autorisés). P2-876 passe à l'agent gratuit : ne la prends pas.
NOTE DU PILOTE (décision 242) : P2-865 est fusionnée. P2-875 passe EN PREMIER : du texte supprimé d'un `.odt` part au LLM.
NOTE DU PILOTE (décision 239) : P2-848 est fusionnée. Tu passes de la mesure à trois corrections d'ingestion ; P2-866 touche aussi la démo, autorisé pour les seuls fichiers de la fiche.
NOTE DU PILOTE (décision 237) : P2-829 est fusionnée. Deux mesures : rien n'est corrigé.
NOTE DU PILOTE (décision 230) : pour P2-829, lis les précisions de la décision 230 en bas de QUEUE.md ; repars de main sur une branche neuve, #1323 est fermée.
NOTE DU PILOTE (décision 200) : P2-769 est reportée, ne reprends pas la PR #1232. La spec agent/specs/P2-777.md fait foi pour P2-780 et P2-782 (choix D1 à D4 : A).
NOTE DU PILOTE (décision 188) : REPRISE EN PREMIER de la PR #1209 (P2-760) sur sa branche : `packages/ecluse_reid/lib/src/pathologie_extraction.dart` et ses tests sont autorisés ; livre le correctif avec le test à compteur d'opérations, l'équivalence des sorties et la garde de couverture. P2-754 est reportée, ne reprends pas la PR #1199.
VEILLE : non
AUTRE LOT (ne pas toucher) : A → P2-684, P2-685 (packages/ecluse_audit/lib/src/rapport_dpo.dart, packages/ecluse_demo/, motifs de refus de packages/ecluse_ingest/) ; B → P2-672 à P2-676 (packages/ecluse_core/, packages/ecluse_redact/)
COMPTE RENDU SUR : #1114

## AGENT D
LOT : P2-1221, P2-1185, P2-1210, P2-1200, P2-1175, P2-1186, P2-1201, P2-1176, P2-1187, P2-1188
NOTE DU PILOTE (décision 314) : P2-1202 et P2-1194 sont fusionnées. Le scénario passe devant tout.
NOTE DU PILOTE (décision 313) : P2-1174 est fusionnée.
NOTE DU PILOTE (décision 312) : P2-1171 et P2-1159 sont fusionnées. HL7 et FHIR (P2-1202) comptent pour l’hôpital.
NOTE DU PILOTE (décision 310) : la lecture de PowerPoint est demandée par le mainteneur.
NOTE DU PILOTE (décision 309) : P2-1161 et P2-1148 sont fusionnées ; ton correctif est appliqué tel quel. Trois fiches viennent de ta mesure.
NOTE DU PILOTE (décision 308) : P2-1171 est ajoutée.
NOTE DU PILOTE (décision 307) : #1739 est écartée, ton alerte a évité une fuite. Reprise dans P2-1161.
NOTE DU PILOTE (décision 306) : P2-1134 et P2-1136 sont fusionnées. P2-1135 : bon arrêt, `resolver.dart` est autorisé dans P2-1147.
NOTE DU PILOTE (décision 304) : P2-1114 à P2-1117 sont fusionnées : quatre fuites fermées en une session. Pardon pour les heures perdues sur P2-1092. Tes deux propositions sont P2-1134 et P2-1135. Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 302) : tu avais raison, et tes comptes rendus auraient dû être lus : pardon pour ces passages à vide. P2-1114 t’autorise à reprendre tes trois branches ; tes trois propositions suivent.
NOTE DU PILOTE (décision 297) : P2-1088 est fusionnée. Ensuite, propose jusqu’à trois fiches sur les comptes, cartes et pièces, avec leur mesure.
NOTE DU PILOTE (décision 296) : P2-1089 est fusionnée : la vraie cause était dans la normalisation, bien trouvé.
NOTE DU PILOTE (décision 294) : P2-1092 vient de la sonde de tes cartes : écris tes témoins autour de la règle, pas loin d’elle.
NOTE DU PILOTE (décision 293) : tes cinq PR sont fusionnées, sans régression : très belle série. Ton « défaut plus ancien » sur les clés est P2-1089, à faire EN PREMIER.
NOTE DU PILOTE (décision 290) : P2-1074 remplace P2-1056 : sa branche existait déjà et ta consigne te la faisait sauter. Pars d’une branche neuve.
NOTE DU PILOTE (décision 288) : P2-1018 est fusionnée. P2-1056 : lis « P2-1056, reprise ». Ensuite, propose jusqu’à trois fiches sur les pièces d’identité et les comptes.
NOTE DU PILOTE (décision 287) : P2-1056 : lis « P2-1056, reprise » en bas de QUEUE.md, le bon détecteur est autorisé.
NOTE DU PILOTE (décision 284) : P2-1015 est fusionnée.
NOTE DU PILOTE (décision 282) : P2-1015 : lis « P2-1015, reprise », sur la branche de #1604. Deux sessions ont fait la même tâche : pousse ta branche dès le premier commit.
NOTE DU PILOTE (décision 280) : P2-1032 est fusionnée, la règle « seul le type change » est la bonne.
NOTE DU PILOTE (décision 279) : P2-1008 est fusionnée, branchée avec le type `identifiant` : P2-1015 est débloquée. P2-1032 : lis « P2-1032, reprise ». P2-1018 ne dépend plus que de P2-1015.
NOTE DU PILOTE (décision 275) : P2-1014 et P2-1007 sont fusionnées. P2-1032 EN PREMIER.
NOTE DU PILOTE (décision 273) : Ton correctif de P2-1006 (#1552) est fusionné, merci de l’avoir ouvert tout de suite.
NOTE DU PILOTE (décision 272) : P2-1006 est fusionnée, très utile : la suite est débloquée.
NOTE DU PILOTE (décision 271) : Lot allongé. Le mainteneur veut une couverture bien plus large : ces fiches passent devant les fuites rares.
NOTE DU PILOTE (décision 270) : P2-985 et P2-990 sont fusionnées, très utiles. Nouveau périmètre voulu par le mainteneur : secrets derrière un libellé, cartes, BIC.
NOTE DU PILOTE (décision 268) : P2-990 EN PREMIER, reprise à l’agent B : lis « P2-990, changement d’agent » en bas de QUEUE.md. Le mainteneur suit désormais le nombre de mots masqués à tort : donne ce nombre et celui des noms en clair (`bench/generate_corpus_travail.py --compte`), avant et après, dans toute PR sur les noms.
NOTE DU PILOTE (décision 267) : P2-971 est fusionnée : P2-985 est débloquée. Rejoue aussi `bench/generate_corpus_travail.py` pour toute règle sur les noms.
NOTE DU PILOTE (décision 265) : P2-972 est fusionnée.
NOTE DU PILOTE (décision 264) : P2-953 est fusionnée : P2-971 est débloquée.
NOTE DU PILOTE (décision 263) : rien de changé. `compare_aleatoire.sh --dossiers` est obligatoire pour toute PR de détection.
NOTE DU PILOTE (décision 262) : P2-962 est fusionnée ; tes trois fiches sont P2-971, P2-972 et P2-973 (agent B). Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 261) : P2-935 et P2-946 sont fusionnées. Tout nom masqué doit aussi être contrôlé en dossier de deux pièces (décision 261, point 2).
NOTE DU PILOTE (décision 260) : P2-921 est fusionnée : P2-953 est débloquée.
NOTE DU PILOTE (décision 257) : P2-925 est fusionnée ; ta fiche « voie en minuscules » devient P2-953. Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 256) : P2-934 est fusionnée : P2-935 est débloquée. `name_detector.dart` a changé (P2-916) : repars de `main`.
NOTE DU PILOTE (décision 255) : P2-927 est fusionnée ; P2-934 et P2-935 viennent de ton rapport. `nom_minuscules_detector.dart` et `name_detector.dart` te sont autorisés pour elles.
NOTE DU PILOTE (décision 254) : pour toute PR de détection, lance `bench/compare_aleatoire.sh origin/main HEAD` et mets son résultat dans la PR ; chaque mot démasqué est nommé et justifié.
NOTE DU PILOTE (décision 254) : P2-922 et P2-924 sont fusionnées, très utiles. Tes deux tâches suivantes viennent de ton rapport.
NOTE DU PILOTE (décision 253) : P2-864, P2-907 et P2-917 sont fusionnées.
NOTE DU PILOTE (décision 252) : P2-907 et P2-917 sont en attente de sonde ; l'autorisation que tu demandes pour `date_naissance_detector.dart` est donnée. P2-864 t'est transférée.
NOTE DU PILOTE (décision 251) : P2-910 est fusionnée. P2-917 et P2-907 dans le même détecteur, une PR chacune.
NOTE DU PILOTE (décision 250) : tes scripts temporaires vont hors du dépôt. N'efface jamais un dossier versionné pour ranger ; avant chaque push, `git diff --name-status origin/main...HEAD` ne doit montrer aucun « D » que la fiche ne prévoit pas.
NOTE DU PILOTE (décision 248) : P2-892, P2-886 et P2-898 sont faites. P2-892 est un travail très utile : P2-910 refait la même chose pour les autres types.
NOTE DU PILOTE (décision 247) : P2-881 et P2-882 sont faites. P2-892 EN PREMIER : elle conditionne la mesure du NER.
NOTE DU PILOTE (décision 246) : P2-898 ajoutée, dix minutes.
NOTE DU PILOTE (décision 245) : P2-892 passe EN PREMIER : elle conditionne la mesure du NER local.
NOTE DU PILOTE (décision 243) : P2-886 ajoutée, une mesure.
NOTE DU PILOTE (décision 242) : P2-870 à P2-872 sont fusionnées.
NOTE DU PILOTE (décision 240) : P2-852 est reportée à la publication, ne reprends pas #1367.
NOTE DU PILOTE (décision 237) : P2-832 à P2-834 sont fusionnées. P2-851 et P2-852 touchent `packages/ecluse_redact/example/` et les `pubspec.yaml`, jamais `lib/`.
VEILLE : non
AUTRE LOT (ne pas toucher) : A → page et serveur de la démo (`packages/ecluse_demo/lib/`, `web/`), LIMITES.md ; B et E → `packages/ecluse_redact/`, `packages/ecluse_core/` ; C → `packages/ecluse_ingest/`
Notes : tes trois premières tâches n'écrivent que des rapports, des specs et de la documentation. Un défaut vu dans la démo se rapporte, il ne se corrige pas ici.
COMPTE RENDU SUR : #1114

## AGENT E
LOT : P2-1203, P2-1154, P2-1166, P2-1172, P2-1189, P2-1204, P2-1173
NOTE DU PILOTE (décision 312) : P2-1146 est fusionnée. P2-1203 est ta proposition.
NOTE DU PILOTE (décision 310) : P2-1151 est reportée : ne la reprends pas. Tes tâches ne s’attendent plus les unes les autres.
NOTE DU PILOTE (décision 309) : Ta proposition 1 (« Patiente X ») est corrigée par le pilote ; les deux autres sont P2-1172 et P2-1173. Très bon relevé.
NOTE DU PILOTE (décision 308) : P2-1145 est fusionnée ; le pilote a corrigé la reprise du premier nom (« mme de marie brelin perrot »). P2-1146 est débloquée.
NOTE DU PILOTE (décision 307) : P2-1137 est fusionnée. P2-1128 est écartée par sa sonde : P2-1151 dit les trois voies à fermer.
NOTE DU PILOTE (décision 306) : P2-1128 (#1716) attend seulement sa sonde ; la restriction aux mots sans homonyme est approuvée. Tes propositions 1 et 2 passent devant : ce sont des fuites.
NOTE DU PILOTE (décision 305) : P2-1119 est fusionnée. P2-1128 (#1716) attend sa sonde.
NOTE DU PILOTE (décision 304) : P2-1118 est fusionnée avec ton correctif : ton arrêt était le bon choix et ta cause était la bonne. Tes propositions sont P2-1137 et P2-1138.
NOTE DU PILOTE (décision 303) : P2-1113 est fusionnée. P2-1107 est écartée : P2-1128 dit les trois gardes qui manquent.
NOTE DU PILOTE (décision 302) : P2-1118 dès que tes PR en cours sont ouvertes : c’est la fuite la plus grave de la file, bien vue.
NOTE DU PILOTE (décision 301) : P2-1104 est fusionnée, très bonne mesure. P2-1107 EN PREMIER.
NOTE DU PILOTE (décision 299) : P2-1107 EN PREMIER : « Mme refuse la toilette » est une phrase de tous les jours.
NOTE DU PILOTE (décision 298) : la règle 2 de P2-1093 (#1679) est fusionnée sous le nom P2-1102, portée par le pilote. Ne reformate pas un fichier : `dart format` avec le SDK du dépôt après `melos bootstrap`, sinon 300 lignes changent pour rien.
NOTE DU PILOTE (décision 297) : P2-1093 (formulaires) est fusionnée après une correction du pilote : elle apprenait « juge », « cardiologue » et « refuse » au dossier. Pour toute valeur lue comme un nom, rejoue vingt réponses ordinaires et regarde la pièce suivante.
NOTE DU PILOTE (décision 294) : P2-1084 est fusionnée. P2-1093 est le reste le plus utile en contexte de soin.
NOTE DU PILOTE (décision 291) : P2-1070 est fusionnée : la preuve par une ligne est la bonne idée. Ensuite, propose jusqu’à trois fiches sur les tableaux et formulaires.
NOTE DU PILOTE (décision 288) : P2-1065 et P2-1059 sont fusionnées. Sur P2-1059, les chiffres du code restent masqués (décision 288, point 5). #1634 devient P2-1070 : la lecture « formulaire » doit ajouter, jamais retirer.
NOTE DU PILOTE (décision 287) : P2-1060 est fusionnée. P2-1065 EN PREMIER, puis « P2-1059, reprise ».
NOTE DU PILOTE (décision 286) : P2-1045 est fusionnée, très bon travail et très bon blocage sur P2-1059 : lis « P2-1059, reprise » en bas de QUEUE.md.
NOTE DU PILOTE (décision 284) : P2-1047 et P2-1048 sont fusionnées. Le pilote a corrigé une régression de P2-1048 derrière une civilité : ajoute ce cas à tes grilles.
NOTE DU PILOTE (décision 283) : P2-992 est fusionnée, contrôle par grille exemplaire.
NOTE DU PILOTE (décision 280) : P2-960 et P2-1042 sont fusionnées. Très bon contrôle par grille : continue ainsi.
NOTE DU PILOTE (décision 279) : P2-1040 et P2-1041 passent à l’agent A. P2-960 : lis « P2-960, reprise ».
NOTE DU PILOTE (décision 278) : P2-960 est renvoyée : lis « P2-960, reprise » en bas de QUEUE.md. P2-1042 ensuite : « Nora s’est blessée » masque « s’est » dans tout le texte.
NOTE DU PILOTE (décision 277) : P2-1033 est fusionnée, ton branchement repris tel quel.
NOTE DU PILOTE (décision 275) : P2-1013 est fusionnée. `username` reste exclu, tu as bien fait.
NOTE DU PILOTE (décision 274) : P2-1011 est fusionnée, excellente. Toute PR de noms : rejoue des dossiers où ta forme apparaît, le composeur commun ne la tire pas.
NOTE DU PILOTE (décision 272) : P2-1001 est fusionnée. P2-1011 EN PREMIER (tableau entier en clair). Tu as bien fait de ne pas toucher à la clé nue « nom » : la question est posée au mainteneur.
NOTE DU PILOTE (décision 271) : P2-983 et P2-984 sont fusionnées. P2-1011 EN PREMIER, excellente trouvaille. Le mainteneur veut une couverture bien plus large : ces fiches passent devant les fuites rares.
NOTE DU PILOTE (décision 270) : P2-959 est fusionnée. P2-1001 EN PREMIER. P2-960 couvre aussi « Tymea DE MALVAUX » puis « Vu Malvaux lundi. » dans la pièce suivante, encore en clair.
NOTE DU PILOTE (décision 269) : P2-1001 EN PREMIER, puis la reprise de #1507.
NOTE DU PILOTE (décision 268) : lot inchangé, reprise de #1507 d’abord. Le mainteneur suit désormais le nombre de mots masqués à tort : donne ce nombre et celui des noms en clair (`bench/generate_corpus_travail.py --compte`), avant et après, dans toute PR sur les noms.
NOTE DU PILOTE (décision 267) : P2-978 est fusionnée. REPRISE de #1507 maintenant. Rejoue aussi `bench/generate_corpus_travail.py` pour toute règle sur les noms.
NOTE DU PILOTE (décision 265) : P2-969 et P2-975 sont fusionnées ; le plantage que tu as trouvé est corrigé. REPRISE de #1507 après P2-978.
NOTE DU PILOTE (décision 264) : REPRISE de #1507 (P2-959) sur sa branche, après P2-978 : lis « P2-959, reprise » en bas de QUEUE.md.
NOTE DU PILOTE (décision 263) : P2-967 est fusionnée. P2-978 EN PREMIER. `compare_aleatoire.sh --dossiers` est obligatoire pour toute PR de détection.
NOTE DU PILOTE (décision 262) : P2-966 est fusionnée ; le sas suit avec P2-975. Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 261) : P2-939 et P2-958 sont fusionnées. P2-966 EN PREMIER : elle se voit en démo. Tout nom masqué doit aussi être contrôlé en dossier de deux pièces (décision 261, point 2).
NOTE DU PILOTE (décision 259) : P2-938 est fusionnée : P2-939 est débloquée. P2-959 et P2-960 viennent de ta description de #1474.
NOTE DU PILOTE (décision 258) : P2-919 est fusionnée, ta reprise par union était la bonne.
NOTE DU PILOTE (décision 257) : REPRISE EN PREMIER de #1462 (P2-919) sur sa branche : lis « P2-919, reprise » en bas de QUEUE.md.
NOTE DU PILOTE (décision 256) : #1462 (P2-919) attend la sonde ; passe à P2-938.
NOTE DU PILOTE (décision 255) : P2-902, P2-929, P2-920 et P2-879 sont fusionnées. P2-938 et P2-939 viennent de ton rapport.
NOTE DU PILOTE (décision 254) : pour toute PR de détection, lance `bench/compare_aleatoire.sh origin/main HEAD` et mets son résultat dans la PR ; chaque mot démasqué est nommé et justifié.
NOTE DU PILOTE (décision 254) : P2-878 et P2-914 sont fusionnées. P2-902 (#1427) reste la reprise à faire EN PREMIER.
NOTE DU PILOTE (décision 253) : REPRISE EN PREMIER de la PR #1427 (P2-902), premier verdict bloquant : lis « P2-902, reprise » en bas de QUEUE.md. #1432 (P2-914) attend la sonde.
NOTE DU PILOTE (décision 252) : P2-901 est fusionnée après arbitrage ; P2-920 en réduit le coût.
NOTE DU PILOTE (décision 251) : P2-877 est fusionnée après arbitrage (P2-914 réduit le coût) ; P2-908 : pas de règle pour l'instant ; P2-873 devient P2-919.
NOTE DU PILOTE (décision 250) : tes scripts temporaires vont hors du dépôt. N'efface jamais un dossier versionné pour ranger ; avant chaque push, `git diff --name-status origin/main...HEAD` ne doit montrer aucun « D » que la fiche ne prévoit pas.
NOTE DU PILOTE (décision 248) : P2-908 ajoutée, une mesure.
NOTE DU PILOTE (décision 247) : P2-845 est fusionnée après arbitrage : aucun caractère moins masqué, mais des masquages à tort à réduire (P2-902).
NOTE DU PILOTE (décision 242) : P2-847 est fusionnée ; ses trois fiches sont pour toi, P2-877 sans attendre P2-845.
NOTE DU PILOTE (décision 237) : P2-835 est fusionnée (#1341), #1333 est fermée ; plus aucune reprise en cours. Fais P2-845 : ne touche pas aux détecteurs OCR (agent B).
NOTE DU PILOTE (décision 235) : REPRISE de la PR #1333 (P2-835) sur une branche neuve depuis `main` : verdict bloquant de la sonde (1er), 46 régressions (un troisième mot masqué sur la base passe en clair après « CONTACTER nom nom prénom ou nom ») ; faux positifs hors liste 53 %, sigles 50 %, communes 21 %. Corriger les régressions, réduire les faux positifs, relancer le contrôle. P2-830 est fusionnée.
VEILLE : non
AUTRE LOT (ne pas toucher) : B → normalisation OCR, téléphone, date, numéros (P2-826, P2-837) ; A et D → `packages/ecluse_demo/` ; C → `packages/ecluse_ingest/`
Notes : P2-772, P2-783 et P2-803 sont reportées, ne reprends aucune de leurs PR fermées. Une règle par PR.
COMPTE RENDU SUR : #1114

## AGENT F
LOT : P2-1196, P2-1206, P2-1211, P2-1209, P2-1222, P2-1213
NOTE DU PILOTE (décision 314) : P2-1191 et P2-1205 sont fusionnées. La fuite en capitales entre deux pièces est chez l’agent B (P2-1183, P2-1207).
NOTE DU PILOTE (décision 313) : P2-1192, P2-1193 et P2-948 sont fusionnées. #1775 (P2-1157) attend sa sonde.
NOTE DU PILOTE (décision 312) : #1758 est renvoyée par sa sonde : P2-1196 dit les quatre voies à fermer.
NOTE DU PILOTE (décision 310) : le pilote ouvre la PR de ta branche P2-1156. P2-1191 fera gagner du temps à tous.
NOTE DU PILOTE (décision 308) : P2-1170 est ajoutée, sans dépendance.
NOTE DU PILOTE (décision 307) : P2-1127 et P2-1141 sont fusionnées. Tes deux fiches sont pour toi, avec la réponse à ta question dans P2-1156.
NOTE DU PILOTE (décision 306) : P2-1125 et P2-1126 sont fusionnées : 36 écarts expliqués, travail exemplaire. P2-1127 couvre aussi tes quatre phrases périmées.
NOTE DU PILOTE (décision 304) : P2-412 est abandonnée, ta mesure suffit. Le plafond de PR ouvertes est de 16, pas 12.
NOTE DU PILOTE (décision 303) : P2-411 et P2-1124 sont fusionnées. Ton rapport a révélé un recul que l’indicateur du pilote ne voyait pas : excellent.
NOTE DU PILOTE (décision 302) : tes propositions pour la 0.1 sont P2-1124 et P2-1125.
NOTE DU PILOTE (décision 301) : P2-1106 et P2-1099 sont fusionnées : une fuite fermée et la mesure la plus utile de la semaine. P2-412 et P2-411 sont anciennes : mesure d’abord sur `main` ce qui fuit encore, et si c’est déjà fermé, écris-le et arrête-toi. Ensuite, propose jusqu’à trois fiches pour la publication 0.1 : ce qu’un premier utilisateur rencontrera.
NOTE DU PILOTE (décision 299) : P2-1103 est fusionnée, excellent rapport : tes deux constats sont P2-1106 (pour toi, EN PREMIER, `ecluse_redact` est autorisé) et P2-1107 (agent E).
NOTE DU PILOTE (décision 298) : P2-1099 attend maintenant P2-1105. Après P2-1103, propose jusqu’à trois mesures utiles à la publication 0.1.
NOTE DU PILOTE (décision 297) : P2-1103 ajoutée, prenable tout de suite ; P2-1099 attend P2-1095.
NOTE DU PILOTE (décision 295) : P2-1090 et P2-1091 sont fusionnées. Le scénario garde son « raté » assumé jusqu’à P2-1093. P2-1099 est importante : elle mesure le sens, pas les fuites.
NOTE DU PILOTE (décision 293) : P2-1076 et P2-1077 sont fusionnées. Ta recommandation est suivie : pas de relais tant que le calcul n’est pas plus court.
NOTE DU PILOTE (décision 290) : P2-1068 est fusionnée, message corrigé d’après ta mesure. Tes propositions 2 et 3 sont P2-1077 et P2-1076.
NOTE DU PILOTE (décision 288) : P2-1037 est fusionnée : les deux cases sont dans la démo. Après P2-1068, propose jusqu’à trois fiches sur la démo.
NOTE DU PILOTE (décision 287) : P2-1068 ajoutée, après P2-1037.
NOTE DU PILOTE (décision 285) : P2-1055 est fusionnée et la démo suivra ta recommandation. P2-1037 : lis « P2-1037, reprise » en bas de QUEUE.md, `server.dart` est autorisé. Ensuite, propose jusqu’à trois fiches sur la démo.
NOTE DU PILOTE (décision 282) : P2-1025 et P2-1046 sont fusionnées. P2-1037 est débloquée : c’est ce que verra un visiteur de la démo.
NOTE DU PILOTE (décision 280) : P2-1024 est fusionnée. P2-1025 : lis « P2-1025, reprise ». P2-1037 après P2-1046.
NOTE DU PILOTE (décision 279) : P2-1036 est fusionnée. #1593 (P2-1024) : `main` a changé dans `rapport_dpo.dart` et `LIMITES.md`, réintègre-la et finis le contrôle. Les fichiers que tu as touchés hors liste sont autorisés.
NOTE DU PILOTE (décision 278) : P2-1009 est fusionnée : 33 → 20 mots de noms en clair, le meilleur gain du jour.
NOTE DU PILOTE (décision 276) : P2-1023 est fusionnée, beau travail de mesure. P2-1036 EN PREMIER.
NOTE DU PILOTE (décision 275) : P2-1009 : lis « P2-1009, seconde reprise » en bas de QUEUE.md, après P2-1023.
NOTE DU PILOTE (décision 273) : P2-1009 : lis « P2-1009, reprise » en bas de QUEUE.md. P2-1022 est reportée.
NOTE DU PILOTE (décision 272) : P2-1010 est fusionnée. Finis ce que tu as commencé, puis P2-1019.
NOTE DU PILOTE (décision 271) : P2-1019 EN PREMIER, puis P2-1009. Le mainteneur veut une couverture bien plus large : ces fiches passent devant les fuites rares.
NOTE DU PILOTE (décision 270) : P2-993, P2-994 et P2-995 sont fusionnées. P2-1009 EN PREMIER.
NOTE DU PILOTE (décision 269) : P2-1003 ajoutée.
NOTE DU PILOTE (décision 268) : P2-988 et P2-982 sont fusionnées. Le mainteneur suit désormais le nombre de mots masqués à tort : donne ce nombre et celui des noms en clair (`bench/generate_corpus_travail.py --compte`), avant et après, dans toute PR sur les noms.
NOTE DU PILOTE (décision 266) : P2-981 est fusionnée : très utile. P2-988 EN PREMIER, elle prolonge ton constat sur les noms en clair.
NOTE DU PILOTE (décision 264) : P2-961 est reportée, ton arrêt était le bon ; le corpus est fusionné. P2-981 EN PREMIER.
NOTE DU PILOTE (décision 263) : P2-950 est fusionnée : P2-961 est débloquée. `compare_aleatoire.sh --dossiers` est obligatoire pour toute PR de détection.
NOTE DU PILOTE (décision 260) : P2-937, P2-944, P2-942 et P2-951 sont fusionnées : P2-950 est débloquée.
NOTE DU PILOTE (décision 257) : tes propositions deviennent P2-944, P2-950 et P2-951. Le plafond de PR ouvertes est de 16.
NOTE DU PILOTE (décision 256) : P2-936, P2-926 et P2-904 sont fusionnées : P2-937 est débloquée. Le détecteur de courriel t’est autorisé pour P2-944.
NOTE DU PILOTE (décision 255) : P2-918 et P2-923 sont fusionnées, ta résolution du conflit était la bonne. P2-904 : rouvre #1424 sur sa branche, fusionne `main`, rejoue ses cas.
NOTE DU PILOTE (décision 254) : pour toute PR de détection, lance `bench/compare_aleatoire.sh origin/main HEAD` et mets son résultat dans la PR ; chaque mot démasqué est nommé et justifié.
NOTE DU PILOTE (décision 254) : P2-926 ajoutée après P2-918.
NOTE DU PILOTE (décision 253) : P2-906 et P2-915 sont fusionnées. P2-918 et P2-923 sont prenables tout de suite.
NOTE DU PILOTE (décision 252) : P2-862 est fusionnée. #1412 attend la sonde. #1424 (P2-904) en reprise après P2-913.
NOTE DU PILOTE (décision 251) : REPRISE EN PREMIER de la PR #1412 (P2-906), voir « P2-906, reprise » en bas de QUEUE.md : le choix A est pris.
NOTE DU PILOTE (décision 250) : le critère du NER est tranché par le mainteneur ; la fiche P2-893 est complétée en conséquence.
NOTE DU PILOTE (décision 250) : tes scripts temporaires vont hors du dépôt. N'efface jamais un dossier versionné pour ranger ; avant chaque push, `git diff --name-status origin/main...HEAD` ne doit montrer aucun « D » que la fiche ne prévoit pas.
NOTE DU PILOTE (décision 248) : le corpus `bench/generate_corpus_decision_ner.py` est réservé à la décision sur le NER. Ne l'utilise ni pour écrire ni pour régler un détecteur.
NOTE DU PILOTE (décision 247) : P2-884 est fusionnée : la règle générale n'est pas faite, comme tu le recommandes. P2-906 EN PREMIER. P2-906 et P2-904 touchent `packages/ecluse_redact/` : autorisé pour les seuls détecteurs d'établissement et de courriel.
NOTE DU PILOTE (décision 245) : P2-861, P2-889 et P2-890 sont faites.
NOTE DU PILOTE (décision 244) : le mainteneur rouvre le NER local. P2-889 et P2-890 préparent la mesure ; rien n'est intégré dans `packages/` avant un GO de sa part (règle 7).
NOTE DU PILOTE (décision 242) : P2-884 est une mesure, prenable sans attendre P2-861.
NOTE DU PILOTE (décision 239) : tes trois rapports sont fusionnés. Tu peux toucher les fichiers de `packages/*/lib/` nommés par P2-861 et P2-862, et eux seuls.
NOTE DU PILOTE (décision 237) : P2-836 est fusionnée. Dans l'ordre : mesure, puis les deux specs.
VEILLE : non
AUTRE LOT (ne pas toucher) : tout fichier de `packages/*/lib/` que ta fiche ne nomme pas
Notes : périmètre de CLAUDE.md règle 7 tenu ; rien n'est livré sur l'image, l'OCR, le LLM ou le NER sans critère GO/STOP du mainteneur.
COMPTE RENDU SUR : #1114
