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
7. **AUTRE LOT** : les tâches des lignes LOT des autres sections. Ne les prends pas.
8. **Ouvre la PR dès le premier commit**, même en brouillon : une branche sans PR n'est ni vue ni attaquée par la sonde.
9. **Toute PR de détection** donne : `bench/compare_aleatoire.sh origin/main HEAD` avec et sans `--dossiers`, l'indicateur avant et après, et chaque mot démasqué, nommé et justifié. Tout nom masqué est aussi contrôlé dans un dossier de deux pièces, avec « Il ne faut pas la lever » en seconde pièce.
10. **Fichiers** : scripts temporaires hors du dépôt ; n'écrase ni n'efface jamais un fichier versionné que la fiche ne nomme pas. `bench/generate_corpus_decision_ner.py` et le troisième corpus à l'aveugle ne servent à régler aucune règle.

## AGENT A
LOT : P2-1249, P2-1266, P2-1259
NOTE DU PILOTE (décision 320) : P2-1238, P2-1235 et P2-1232 sont fusionnées : trois fuites fermées proprement, avec des mesures nettes. Finis #1842. Après ce lot, propose trois fiches.
NOTE DU PILOTE (décision 319) : rien de neuf ; ouvre une PR par branche dès le premier commit, la sonde ne voit que les PR.
NOTE DU PILOTE (décision 318) : Ton arrêt sur P2-1234 était juste, et ta piste est retenue.
NOTE DU PILOTE (décision 317) : #1806 (P2-1218) attend une réponse du mainteneur : « MAL » et « VENU » sont aussi des noms.
NOTE DU PILOTE (décision 316) : P2-1219 et P2-1220 sont fusionnées : ce sont les deux marchés suivants. #1806 (P2-1218) attend sa sonde. #1789 est fermée, ne la reprends pas.
NOTE DU PILOTE (décision 315) : P2-1218 d’abord : c’est ce que voit un visiteur de la démo. #1789 (P2-1163) attend sa sonde et la réponse du mainteneur.
NOTE DU PILOTE (décision 314) : P2-1182, P2-1199 et P2-1167 sont fusionnées : belle nuit. #1789 (P2-1163) attend sa sonde. P2-1197 attend la réponse du mainteneur sur les patronymes.
NOTE DU PILOTE (décision 313) : rien de neuf ; le pilote a complété la liste de « Ch 7 » d’après la sonde.
NOTE DU PILOTE (décision 312) : P2-1177 est fusionnée, bien resserrée.
NOTE DU PILOTE (décision 310) : lot allongé : cinq tâches prenables. Lis les règles communes en tête de fichier.
NOTE DU PILOTE (décision 309) : #1746 est renvoyée, bonne fermeture mais trop de mots ordinaires masqués : P2-1177 demande un indice, pas une liste plus longue.
NOTE DU PILOTE (décision 308) : P2-1155 est fusionnée, recommandation retenue : P2-1167. Finis #1746 dans sa branche. #1742 est écartée : P2-1163 n’en garde que les deux voies sûres.
VEILLE : oui
COMPTE RENDU SUR : #1114

## AGENT B
LOT : P2-1252, P2-1253, P2-1265, P2-1164
NOTE DU PILOTE (décision 320) : P2-1165 est abandonnée, ton analyse est juste. Finis #1850 et #1851, écris leur description. #1830 attend sa sonde.
NOTE DU PILOTE (décision 319) : P2-1245, P2-1246 et P2-1208 sont fusionnées. P2-1245 est la mesure la plus utile du jour. #1830 et #1832 démasquent : elles attendent leur sonde.
NOTE DU PILOTE (décision 317) : P2-1207 est fusionnée. Tu passes à ce que le dossier oublie : c’est là que restent les fuites ordinaires.
NOTE DU PILOTE (décision 315) : P2-1183 et P2-1198 sont fusionnées depuis leurs branches : #1783 et #1784 avaient été fermées aussitôt ouvertes. Laisse tes PR ouvertes.
NOTE DU PILOTE (décision 314) : `agent/specs/P2-1205.md` chiffre la fuite de P2-1183 : 360 sur 1 600, avec sa grille.
NOTE DU PILOTE (décision 313) : P2-1178 et P2-1184 sont fusionnées ; la question des patronymes est posée au mainteneur. P2-1160 attend sa réponse.
NOTE DU PILOTE (décision 312) : P2-1162 est fusionnée. P2-1184 décide de la suite de P2-1177 et P2-1153 : fais-la tôt.
NOTE DU PILOTE (décision 310) : P2-1183 est proche de P2-1162 : si la cause est la même, une seule PR. P2-1184 est ta proposition, elle décidera de P2-1153 et P2-1160. #1752 attend sa sonde.
NOTE DU PILOTE (décision 309) : P2-1178 est ajoutée. « Patiente », « Résident », « Usager » sont maintenant lus par `metier_patronyme_detector.dart` : pars de `main` à jour.
NOTE DU PILOTE (décision 308) : #1741 et #1743 sont écartées par leurs sondes ; P2-1164 et P2-1165 disent quoi fermer. Les fuites passent devant.
VEILLE : non
COMPTE RENDU SUR : #1114

## AGENT C
LOT : P2-1260, P2-1230
NOTE DU PILOTE (décision 320) : P2-1257, P2-1258 et P2-1241 sont fusionnées. P2-1260 est la plus grosse fuite connue des fichiers. Après ce lot, propose trois fiches.
NOTE DU PILOTE (décision 319) : P2-1244, P2-1236 et P2-1237 sont fusionnées. #1838 attend sa description et ses contrôles.
NOTE DU PILOTE (décision 317) : P2-1216, P2-1227 et P2-1228 sont fusionnées. Ton arrêt sur P2-1229 était juste.
NOTE DU PILOTE (décision 316) : P2-1169 est fusionnée. #1801 et #1805 étaient la même tâche, faite par deux sessions : avant d’ouvrir une branche, vérifie `git ls-remote origin "claude/P2-NNN-*"` et le titre des PR ouvertes.
NOTE DU PILOTE (décision 315) : P2-1214, P2-1215 et P2-1217 sont fusionnées. Tes quatre propositions sont des fiches. Finis #1795 : écris sa description.
NOTE DU PILOTE (décision 314) : P2-1195 est fusionnée : la seconde rétention que tu as trouvée était la vraie faille. La branche `claude/P2-484-type3-sans-ressources` est OBSOLÈTE : ne la compte pas.
NOTE DU PILOTE (décision 313) : P2-1181 est fusionnée. P2-1168 est reportée : ton constat après la sonde est honnête et juste.
NOTE DU PILOTE (décision 312) : P2-1180 est fusionnée : ton défaut de cache passe devant tout. Finis #1761 dans sa branche.
NOTE DU PILOTE (décision 310) : `ecluse.dart` est autorisé pour P2-1179. Ton arrêt sur #1745 était juste.
NOTE DU PILOTE (décision 308) : P2-1144 est fusionnée. La CI de #1745 est rouge sur le premier commit : finis-la dans sa branche.
VEILLE : non
COMPTE RENDU SUR : #1114

## AGENT D
LOT : P2-1239, P2-1262, P2-1256, P2-1263, P2-1264, P2-1187, P2-1188, P2-1176
NOTE DU PILOTE (décision 320) : les codes d’accès sont pour toi. Ouvre la PR de ta branche P2-1239.
NOTE DU PILOTE (décision 319) : P2-1243 est fusionnée avec ton patch, P2-1240 pour le badge seulement : tes deux arrêts étaient justes.
NOTE DU PILOTE (décision 317) : P2-1221, P2-1201, P2-1210 et P2-1175 sont fusionnées. Ton arrêt sur P2-1186 était juste : les deux fichiers sont autorisés dans P2-1243.
NOTE DU PILOTE (décision 316) : P2-1239 et P2-1240 viennent des mesures de l’agent A.
NOTE DU PILOTE (décision 315) : P2-1185 et P2-1200 sont fusionnées : la lecture de PowerPoint (P2-1186) est débloquée. P2-1221 (scénario de démo) EN PREMIER : le mainteneur l’attend pour chronométrer.
NOTE DU PILOTE (décision 314) : P2-1202 et P2-1194 sont fusionnées. Le scénario passe devant tout.
NOTE DU PILOTE (décision 313) : P2-1174 est fusionnée.
NOTE DU PILOTE (décision 312) : P2-1171 et P2-1159 sont fusionnées. HL7 et FHIR (P2-1202) comptent pour l’hôpital.
NOTE DU PILOTE (décision 310) : la lecture de PowerPoint est demandée par le mainteneur.
NOTE DU PILOTE (décision 309) : P2-1161 et P2-1148 sont fusionnées ; ton correctif est appliqué tel quel. Trois fiches viennent de ta mesure.
NOTE DU PILOTE (décision 308) : P2-1171 est ajoutée.
VEILLE : non
COMPTE RENDU SUR : #1114

## AGENT E
LOT : P2-1261, P2-1254, P2-1251, P2-1189
NOTE DU PILOTE (décision 320) : P2-1261 et P2-1254 ferment des fuites : avant P2-1251.
NOTE DU PILOTE (décision 319) : P2-1254 d’abord.
NOTE DU PILOTE (décision 318) : P2-1172, P2-1173, P2-1204 et P2-1231 sont fusionnées, avec un vocabulaire courant qui réduit leur coût. Tes mesures sur un vocabulaire neuf étaient les bonnes : continue. Après ce lot, propose trois fiches sur les noms encore en clair.
NOTE DU PILOTE (décision 315) : P2-1203, P2-1154 et P2-1166 sont fusionnées depuis leurs branches, sans PR : ouvre-la dès le premier commit.
NOTE DU PILOTE (décision 312) : P2-1146 est fusionnée. P2-1203 est ta proposition.
NOTE DU PILOTE (décision 310) : P2-1151 est reportée : ne la reprends pas. Tes tâches ne s’attendent plus les unes les autres.
NOTE DU PILOTE (décision 309) : Ta proposition 1 (« Patiente X ») est corrigée par le pilote ; les deux autres sont P2-1172 et P2-1173. Très bon relevé.
NOTE DU PILOTE (décision 308) : P2-1145 est fusionnée ; le pilote a corrigé la reprise du premier nom (« mme de marie brelin perrot »). P2-1146 est débloquée.
VEILLE : non
COMPTE RENDU SUR : #1114

## AGENT F
LOT : P2-1255, P2-1250, P2-1248, P2-1196, P2-1213
NOTE DU PILOTE (décision 319) : P2-1247 est fusionnée.
NOTE DU PILOTE (décision 318) : P2-1224 est fusionnée. #1824 est écartée par sa sonde : P2-1250 dit comment refaire. #1804 attend la sienne. #1826 est lue à la prochaine décision.
NOTE DU PILOTE (décision 317) : P2-1223, P2-1225 (ton patch, appliqué par le pilote) et P2-1211 sont fusionnées. Ouvre la PR de ta branche P2-1206 : elle démasque, il lui faut une sonde. #1804 attend la sienne.
NOTE DU PILOTE (décision 315) : P2-1209 et P2-1222 sont fusionnées : deux fuites de 100 %, tes recommandations sont retenues.
NOTE DU PILOTE (décision 314) : P2-1191 et P2-1205 sont fusionnées. La fuite en capitales entre deux pièces est chez l’agent B (P2-1183, P2-1207).
NOTE DU PILOTE (décision 313) : P2-1192, P2-1193 et P2-948 sont fusionnées. #1775 (P2-1157) attend sa sonde.
NOTE DU PILOTE (décision 312) : #1758 est renvoyée par sa sonde : P2-1196 dit les quatre voies à fermer.
NOTE DU PILOTE (décision 310) : le pilote ouvre la PR de ta branche P2-1156. P2-1191 fera gagner du temps à tous.
NOTE DU PILOTE (décision 308) : P2-1170 est ajoutée, sans dépendance.
VEILLE : non
COMPTE RENDU SUR : #1114
