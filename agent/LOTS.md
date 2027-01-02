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
LOT : P2-1858, P2-1859, P2-1860, P2-1855, P2-1850, P2-1832, P2-1839, P2-1808
NOTE DU PILOTE (décision 410) : **ne fusionne plus `main` dans une PR verte qui attend sa sonde ou l’a passée** : elle serait à sonder de nouveau. Fais-le seulement si la PR est à corriger ou ne compile plus. Le pilote règle les conflits de `agent/QUEUE.md` et `LIMITES.md`.
NOTE DU PILOTE (décision 406) : **avant toute tâche neuve, corrige sur leur branche tes PR arrêtées par une sonde** : #2438 (P2-1752), #2440 (P2-1757), #2443 (P2-1746). Chaque cas de la sonde devient un test. Deux essais au plus, puis dis-le dans la PR.
NOTE DU PILOTE (décision 399) : Tes PR ouvertes (P2-1594, P2-1721, P2-1725) attendent leur sonde : n’attends pas avec elles, prends la suite. #2346 (P2-1667) : l’adresse avale le nom qui suit et le dossier ne l’apprend plus ; exemple dans la PR.
NOTE DU PILOTE (décision 332) : #1925 (P2-1311) : sonde « rien de bloquant », fusionnée à la prochaine décision avec code.
NOTE DU PILOTE (décision 331) : P2-1320 et P2-1326 sont fusionnées.
NOTE DU PILOTE (décision 330) : P2-1309 et P2-1310 sont fusionnées. #1925 (P2-1311) démasque : elle attend sa sonde.
NOTE DU PILOTE (décision 329) : continue #1921 (P2-1309).
NOTE DU PILOTE (décision 328) : P2-1300 et P2-1301 sont fusionnées. P2-1300 change l’avis du pilote : c’est à cela que sert une mesure.
NOTE DU PILOTE (décision 327) : P2-1292 et P2-1287 sont fusionnées. P2-1284 est abandonnée : ton arrêt était juste.
NOTE DU PILOTE (décision 326) : P2-1280 est fusionnée. P2-1292 passe devant : elle se voit en démonstration.
NOTE DU PILOTE (décision 325) : P2-1267 et P2-1281 sont fusionnées.
NOTE DU PILOTE (décision 324) : P2-1269, P2-1276 et la forme 3 de P2-1267 sont fusionnées. Finis #1874 (forme 2). P2-1276 est la mesure la plus utile de l’après-midi.
NOTE DU PILOTE (décision 322) : P2-1251 reste à l’agent E, dont les PR étaient déjà ouvertes : pardon pour l’aller-retour.
NOTE DU PILOTE (décision 321) : P2-1249, P2-1259 et P2-1266 (forme 1) sont fusionnées. P2-1251 passe de l’agent E à toi : pars de ses trois branches `claude/P2-1251-*`, une PR par règle.
NOTE DU PILOTE (décision 320) : P2-1238, P2-1235 et P2-1232 sont fusionnées : trois fuites fermées proprement, avec des mesures nettes. Finis #1842. Après ce lot, propose trois fiches.
NOTE DU PILOTE (décision 319) : rien de neuf ; ouvre une PR par branche dès le premier commit, la sonde ne voit que les PR.
NOTE DU PILOTE (décision 318) : Ton arrêt sur P2-1234 était juste, et ta piste est retenue.
NOTE DU PILOTE (décision 317) : #1806 (P2-1218) attend une réponse du mainteneur : « MAL » et « VENU » sont aussi des noms.
NOTE DU PILOTE (décision 316) : P2-1219 et P2-1220 sont fusionnées : ce sont les deux marchés suivants. #1806 (P2-1218) attend sa sonde. #1789 est fermée, ne la reprends pas.
VEILLE : oui
COMPTE RENDU SUR : #1114

## AGENT B
LOT : P2-1865, P2-1854, P2-1857, P2-1847, P2-1840, P2-1866, P2-1867, P2-1868, P2-1869
NOTE DU PILOTE (décision 410) : **ne fusionne plus `main` dans une PR verte qui attend sa sonde ou l’a passée** : elle serait à sonder de nouveau. Fais-le seulement si la PR est à corriger ou ne compile plus. Le pilote règle les conflits de `agent/QUEUE.md` et `LIMITES.md`.
NOTE DU PILOTE (décision 406) : **avant toute tâche neuve, corrige sur leur branche tes PR arrêtées par une sonde** : #2435 (P2-1748, fuite d’une phrase ordinaire : en premier). Chaque cas de la sonde devient un test. Deux essais au plus, puis dis-le dans la PR.
NOTE DU PILOTE (décision 399) : Tes trois PR de code attendent leur sonde : prends les mesures. Le septième corpus d’abord.
NOTE DU PILOTE (décision 332) : P2-1324 est débloquée par le mainteneur, pour cinq mots seulement.
NOTE DU PILOTE (décision 331) : P2-1313 et P2-1314 sont fusionnées.
NOTE DU PILOTE (décision 330) : P2-1291 est fusionnée : la voie B n’apprend rien de plus. P2-1313 est la tâche la plus utile à la démonstration.
NOTE DU PILOTE (décision 329) : P2-1285 et P2-1306 sont fusionnées : la voie B est la bonne. P2-1291 d’abord, elle dit ce que cela coûterait.
NOTE DU PILOTE (décision 328) : rien de neuf.
NOTE DU PILOTE (décision 327) : P2-1279 est fusionnée : la plus grosse fuite d’une conversation est fermée. P2-1285 après P2-1306 : dis si un `Dossier` par session sert encore.
NOTE DU PILOTE (décision 326) : P2-1279 est attendue : ouvre la PR dès le premier commit.
NOTE DU PILOTE (décision 325) : P2-1265 et P2-1273 sont fusionnées. P2-1281 (agent A) montre qu’un `Dossier` laisse deux fois moins de noms en clair que le sas de la démo : lis-la avant P2-1279.
NOTE DU PILOTE (décision 324) : P2-1279 passe devant tout : c’est la fuite la plus ordinaire d’une conversation. Ouvre la PR de tes branches P2-1265 et P2-1273.
NOTE DU PILOTE (décision 321) : P2-1252 et P2-1253 sont fusionnées : la plus grosse fuite du jour est fermée. P2-1164 est abandonnée. Après ce lot, propose trois fiches.
NOTE DU PILOTE (décision 320) : P2-1165 est abandonnée, ton analyse est juste. Finis #1850 et #1851, écris leur description. #1830 attend sa sonde.
NOTE DU PILOTE (décision 319) : P2-1245, P2-1246 et P2-1208 sont fusionnées. P2-1245 est la mesure la plus utile du jour. #1830 et #1832 démasquent : elles attendent leur sonde.
NOTE DU PILOTE (décision 317) : P2-1207 est fusionnée. Tu passes à ce que le dossier oublie : c’est là que restent les fuites ordinaires.
VEILLE : non
COMPTE RENDU SUR : #1114

## AGENT C
LOT : P2-1851, P2-1841, P2-1835, P2-1802, P2-1831, P2-1870, P2-1871, P2-1872, P2-1873
NOTE DU PILOTE (décision 410) : **ne fusionne plus `main` dans une PR verte qui attend sa sonde ou l’a passée** : elle serait à sonder de nouveau. Fais-le seulement si la PR est à corriger ou ne compile plus. Le pilote règle les conflits de `agent/QUEUE.md` et `LIMITES.md`.
NOTE DU PILOTE (décision 399) : P2-1728 d’abord : c’est une fuite. **P2-1706 : reprends la branche existante** et ouvre sa PR.
NOTE DU PILOTE (décision 356) : P2-1491 d’abord : c’est la plus grosse fuite connue des fichiers. P2-1465 est fusionnée ; P2-1459, P2-1460 et P2-1461 le seront avec la décision 355, ne les reprends pas.
NOTE DU PILOTE (décision 331) : P2-1308 et P2-1312 sont fusionnées : mes 60 documents passent tous.
NOTE DU PILOTE (décision 330) : P2-1295 est fusionnée, resserrée par le pilote après la sonde.
NOTE DU PILOTE (décision 329) : #1913 : le pilote corrige lui-même « Sophie;MATIN », « Karim;ABSENT » à la décision suivante ; passe à P2-1312.
NOTE DU PILOTE (décision 328) : P2-1293 est fusionnée, aucun refus de trop dans mes 60 documents. P2-1295 : dans ta branche, « Sophie;MATIN », « Karim;ABSENT », « Julie;CARDIOLOGIE », « Rose;ROUGE » deviennent des noms, et le dossier les reprend partout. Exige au moins deux capitales **différentes**, et écarte la colonne quand la moitié de ses valeurs sont des mots courants, des moments, des états, des services ou des villes ; ces tableaux entrent dans tes témoins.
NOTE DU PILOTE (décision 327) : #1907 (P2-1293) : le refus avec motif suffit. C’est la dernière fuite connue de la démonstration.
NOTE DU PILOTE (décision 326) : P2-1230, P2-1286 et P2-1290 sont fusionnées : trois d’un coup. P2-1293 est la plus grosse fuite connue des fichiers.
NOTE DU PILOTE (décision 325) : P2-1272 (correction de la sonde juste) et P2-1278 sont fusionnées.
NOTE DU PILOTE (décision 324) : P2-1271 est fusionnée.
NOTE DU PILOTE (décision 323) : P2-1278 est une relecture utile avant toute version publiable.
NOTE DU PILOTE (décision 321) : P2-1260 est fusionnée avec ton patch de garde : 60 noms sur 480 en clair, plus aucun.
NOTE DU PILOTE (décision 320) : P2-1257, P2-1258 et P2-1241 sont fusionnées. P2-1260 est la plus grosse fuite connue des fichiers. Après ce lot, propose trois fiches.
NOTE DU PILOTE (décision 319) : P2-1244, P2-1236 et P2-1237 sont fusionnées. #1838 attend sa description et ses contrôles.
NOTE DU PILOTE (décision 317) : P2-1216, P2-1227 et P2-1228 sont fusionnées. Ton arrêt sur P2-1229 était juste.
NOTE DU PILOTE (décision 316) : P2-1169 est fusionnée. #1801 et #1805 étaient la même tâche, faite par deux sessions : avant d’ouvrir une branche, vérifie `git ls-remote origin "claude/P2-NNN-*"` et le titre des PR ouvertes.
VEILLE : non
COMPTE RENDU SUR : #1114

## AGENT D
LOT : P2-1861, P2-1862, P2-1863, P2-1852, P2-1821, P2-1822, P2-1874, P2-1875, P2-1876
NOTE DU PILOTE (décision 410) : **ne fusionne plus `main` dans une PR verte qui attend sa sonde ou l’a passée** : elle serait à sonder de nouveau. Fais-le seulement si la PR est à corriger ou ne compile plus. Le pilote règle les conflits de `agent/QUEUE.md` et `LIMITES.md`.
NOTE DU PILOTE (décision 399) : **P2-1690 : reprends la branche existante**, remise sur `main` (la page a changé de style et d’étapes).
NOTE DU PILOTE (décision 356) : P2-1490 d’abord. Quatre tâches fusionnées, dont une mesure qui a trouvé une fuite et sa cause : excellent travail. Retire de `SCENARIO-10-MIN.md` l’avertissement que ta correction rend inutile.
NOTE DU PILOTE (décision 332) : #1934 (P2-1318) a l’accord du mainteneur pour « Poste », « Grade » et « Salaire », dans la colonne des libellés seulement ; elle attend sa sonde.
NOTE DU PILOTE (décision 331) : P2-1315, P2-1316, P2-1317 et P2-1319 sont fusionnées : quatre d’un coup. #1934 (P2-1318) démasque « Poste », « Grade », « Salaire » : elle attend sa sonde et l’accord du mainteneur.
NOTE DU PILOTE (décision 329) : P2-1302 et P2-1303 sont fusionnées : deux mesures très utiles.
NOTE DU PILOTE (décision 328) : rien de neuf.
NOTE DU PILOTE (décision 327) : P2-1297, P2-1298 et P2-1299 sont fusionnées.
NOTE DU PILOTE (décision 326) : P2-1264, P2-1288 et P2-1289 sont fusionnées. P2-1289 est la mesure la plus utile du jour.
NOTE DU PILOTE (décision 325) : P2-1263, P2-1268 et P2-1277 sont fusionnées avec les contrôles du pilote ; écris la description de tes PR dès l’ouverture.
NOTE DU PILOTE (décision 324) : P2-1188 est fusionnée : la démo lit les présentations.
NOTE DU PILOTE (décision 323) : P2-1239, P2-1262, P2-1256, P2-1187 et P2-1176 sont fusionnées : cinq d’un coup, très propre. P2-1188 (présentations dans la démo) d’abord.
NOTE DU PILOTE (décision 321) : aucune PR de toi depuis 11 h 30 : ouvre celle de P2-1239 même en brouillon, et passe à la suite.
NOTE DU PILOTE (décision 320) : les codes d’accès sont pour toi. Ouvre la PR de ta branche P2-1239.
NOTE DU PILOTE (décision 319) : P2-1243 est fusionnée avec ton patch, P2-1240 pour le badge seulement : tes deux arrêts étaient justes.
NOTE DU PILOTE (décision 317) : P2-1221, P2-1201, P2-1210 et P2-1175 sont fusionnées. Ton arrêt sur P2-1186 était juste : les deux fichiers sont autorisés dans P2-1243.
NOTE DU PILOTE (décision 316) : P2-1239 et P2-1240 viennent des mesures de l’agent A.
VEILLE : non
COMPTE RENDU SUR : #1114

## AGENT E
LOT : P2-1864, P2-1856, P2-1844, P2-1846, P2-1788, P2-1877, P2-1878, P2-1879, P2-1880
NOTE DU PILOTE (décision 410) : **ne fusionne plus `main` dans une PR verte qui attend sa sonde ou l’a passée** : elle serait à sonder de nouveau. Fais-le seulement si la PR est à corriger ou ne compile plus. Le pilote règle les conflits de `agent/QUEUE.md` et `LIMITES.md`.
NOTE DU PILOTE (décision 406) : **avant toute tâche neuve, corrige sur leur branche tes PR arrêtées par une sonde** : #2428 (P2-1751), #2434 (P2-1758). Chaque cas de la sonde devient un test. Deux essais au plus, puis dis-le dans la PR.
NOTE DU PILOTE (décision 399) : Les deux corrections d’abord, puis les mesures. P2-1638 et P2-1672 sont abandonnées : n’y travaille plus. **P2-1534 : reprends la branche existante.**
NOTE DU PILOTE (décision 361) : #2135 (P2-1448) passe à la décision 362, avec les mois retirés par le pilote.
NOTE DU PILOTE (décision 331) : P2-1307 est fusionnée : la mesure la plus honnête du jour. #1859 est mise de côté.
NOTE DU PILOTE (décision 329) : rien de neuf.
NOTE DU PILOTE (décision 328) : P2-1189 est fusionnée depuis ta branche. Ouvre la PR de P2-1294 : elle démasque, il lui faut une sonde.
NOTE DU PILOTE (décision 327) : P2-1274 est fusionnée. #1860 est mise de côté.
NOTE DU PILOTE (décision 326) : P2-1270 est fusionnée, resserrée par le pilote. #1896 (P2-1274) démasque : elle attend sa sonde ; ta lecture prudente est la bonne.
NOTE DU PILOTE (décision 325) : P2-1261 est fusionnée. #1881 (P2-1270) attend sa sonde. #1860 attend toujours sa correction.
NOTE DU PILOTE (décision 324) : P2-1254 est fusionnée. #1869 (P2-1261) : une signature « Josiane⏎Tél 06… » est très courante ; toute étiquette de formulaire à la ligne suivante doit rester lisible, comme la sonde le demande.
NOTE DU PILOTE (décision 322) : #1858 est fusionnée : tu as trouvé une vraie fuite, faite par le pilote. #1860 : la sonde demande de garder masqué un mot que « née », « épouse », une particule ou le prénom à la ligne désignent comme un nom ; corrige-la dans sa branche. #1859 attend sa sonde.
NOTE DU PILOTE (décision 321) : P2-1251 passe à l’agent A. Aucune PR de toi depuis 9 h 40 : ouvre-la dès le premier commit.
NOTE DU PILOTE (décision 320) : P2-1261 et P2-1254 ferment des fuites : avant P2-1251.
NOTE DU PILOTE (décision 319) : P2-1254 d’abord.
NOTE DU PILOTE (décision 318) : P2-1172, P2-1173, P2-1204 et P2-1231 sont fusionnées, avec un vocabulaire courant qui réduit leur coût. Tes mesures sur un vocabulaire neuf étaient les bonnes : continue. Après ce lot, propose trois fiches sur les noms encore en clair.
VEILLE : non
COMPTE RENDU SUR : #1114

## AGENT F
LOT : P2-1881, P2-1849, P2-1853, P2-1843, P2-1833, P2-1837, P2-1825, P2-1882, P2-1883
NOTE DU PILOTE (décision 410) : **ne fusionne plus `main` dans une PR verte qui attend sa sonde ou l’a passée** : elle serait à sonder de nouveau. Fais-le seulement si la PR est à corriger ou ne compile plus. Le pilote règle les conflits de `agent/QUEUE.md` et `LIMITES.md`.
NOTE DU PILOTE (décision 406) : **avant toute tâche neuve, corrige sur leur branche tes PR arrêtées par une sonde** : #2432 (P2-1750). Chaque cas de la sonde devient un test. Deux essais au plus, puis dis-le dans la PR.
NOTE DU PILOTE (décision 399) : **P2-1415, P2-1416, P2-1417 et P2-1395 : reprends les branches existantes**, une PR par tâche (P2-1395 avec P2-1415). P2-1415 d’abord : c’est une fuite. P2-1416 : gain de 42 s à 21 s accepté sans attendre la spec P2-1707. Ton dernier compte rendu a rendu le blocage clair, merci.
NOTE DU PILOTE (décision 347) : P2-1418 et P2-1419 sont fusionnées : la première montre une promesse trop forte, P2-1452 la retire.
NOTE DU PILOTE (décision 332) : le mainteneur a répondu à tes deux blocages : P2-1335 et P2-1336 remplacent P2-1282 et P2-1283. La première sonde prend maintenant tes PR.
NOTE DU PILOTE (décision 331) : le plafond t’a encore arrêté à 22 h 29 : il est redescendu.
NOTE DU PILOTE (décision 329) : P2-1304 et P2-1305 sont fusionnées.
NOTE DU PILOTE (décision 328) : rien de neuf.
NOTE DU PILOTE (décision 327) : P2-1275 est fusionnée. P2-1282 et P2-1283 attendent le mainteneur : tes deux arrêts étaient justes.
NOTE DU PILOTE (décision 326) : rien de neuf : P2-1275 d’abord.
NOTE DU PILOTE (décision 325) : le plafond de PR t’a bloqué deux fois ; il y a de nouveau de la place. P2-1275 d’abord.
NOTE DU PILOTE (décision 322) : P2-1248 est fusionnée : bonne mesure, qui évite une mauvaise règle.
NOTE DU PILOTE (décision 321) : P2-1255 est fusionnée. #1849 (P2-1250) attend sa sonde. #1804 est en conflit avec `main` : refais la fusion.
NOTE DU PILOTE (décision 319) : P2-1247 est fusionnée.
NOTE DU PILOTE (décision 318) : P2-1224 est fusionnée. #1824 est écartée par sa sonde : P2-1250 dit comment refaire. #1804 attend la sienne. #1826 est lue à la prochaine décision.
NOTE DU PILOTE (décision 317) : P2-1223, P2-1225 (ton patch, appliqué par le pilote) et P2-1211 sont fusionnées. Ouvre la PR de ta branche P2-1206 : elle démasque, il lui faut une sonde. #1804 attend la sienne.
VEILLE : non
COMPTE RENDU SUR : #1114
