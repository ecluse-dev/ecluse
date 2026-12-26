# Index des rapports de `agent/specs/` (P2-948)

Établi sur `main` à `07af3327` : **235 fichiers `.md`** (cet index non compris),
**235 lignes** dans le tableau. Les rapports ajoutés depuis n'y sont pas.

La phrase est recopiée par script : la première phrase de la section « En bref », « Réponse courte », « Résultat »,
« Conclusion », « Synthèse », « Résumé », « Verdict » ou « Recommandation », à défaut d'une
ligne introduite par un de ces mots. « sans conclusion » veut dire que le script n'en a pas
trouvé sous ces intitulés (127 cas), non que le rapport ne conclut rien. Une phrase isolée
peut être dépassée par la suite du rapport ou par une décision postérieure : ouvrir le fichier
avant de s'y fier.

| Fichier | Titre | Phrase tirée du rapport |
|---|---|---|
| [P1-03-finess.md](P1-03-finess.md) | P1-03 — FINESS et collision SIREN : faux positifs et pistes chiffrées | Ne pas adopter A : perte de rappel de 33 points pour un gain de précision qu'on obtient autrement. |
| [P1-06-adeli.md](P1-06-adeli.md) | P1-06 — Détecteur ADELI : structure, validation, risque de faux positifs | sans conclusion |
| [P1-07-secrets.md](P1-07-secrets.md) | P1-07 — Secret scanning (clés d'API, jetons, clés privées) | masquer par défaut, avec un avertissement visible (« un secret a été masqué : pensez à le révoquer »), et un mode strict optionnel qui refuse. |
| [P1-08-audit.md](P1-08-audit.md) | P1-08 — `ecluse_audit` v0 : journal chaîné horodaté sans donnée personnelle | sans conclusion |
| [P1-09-pdf.md](P1-09-pdf.md) | P1-09 — Ingestion PDF texte et garde-fou PDF-image | , derrière une interface interne mince (`PdfTextSource`) pour pouvoir le remplacer. |
| [P1-10-taches-proposees.md](P1-10-taches-proposees.md) | Tâches `code` proposées après les specs de phase 1 | sans conclusion |
| [P1-12-relecture.md](P1-12-relecture.md) | P1-12 — Relecture préparatoire de l'article de benchmark | sans conclusion |
| [P1-36.md](P1-36.md) | P1-36 — Chiffres Écluse de l'article rejoués sur `main` | Les chiffres Écluse de l'article sont reproduits à l'identique avec les détecteurs actuels. |
| [P2-01.md](P2-01.md) | P2-01 — Critère GO/STOP du NER local | sans conclusion |
| [P2-02-reference.md](P2-02-reference.md) | P2-02 — Référence des heuristiques de noms et d'adresses | sans conclusion |
| [P2-03.md](P2-03.md) | P2-03 — Branchement de `ecluse_reid` dans `Ecluse.redact` | sans conclusion |
| [P2-05.md](P2-05.md) | P2-05 — Pseudonymes cohérents par dossier et cloisonnés entre dossiers | décider C0 / C1 / C2 après avoir confirmé la menace T1. |
| [P2-07.md](P2-07.md) | P2-07 — Généralisation multi-dimensions : dimensions, table de catégories, ce qui reste ré-identifiable | sans conclusion |
| [P2-08.md](P2-08.md) | P2-08 — Aperçu avec validation en un clic : contrat du composant | , et un condensat du texte d'origine. |
| [P2-09.md](P2-09.md) | P2-09 — Export AIPD : ce que le journal d'audit peut alimenter, et ce qu'il ne peut pas | sans conclusion |
| [P2-10.md](P2-10.md) | P2-10 — Transcription vocale locale : Vosk ou whisper.cpp | sans conclusion |
| [P2-1003.md](P2-1003.md) | P2-1003 — Nom inconnu derrière un introducteur fort | oui, sous réserve des témoins à initiale de la fiche. |
| [P2-101.md](P2-101.md) | P2-101 — Passer à Melos 7 et plus : ce que la migration implique | Option A maintenant, option C plus tard. |
| [P2-1010.md](P2-1010.md) | P2-1010 — « J. Nom » dans les plannings et les listes | sans conclusion |
| [P2-1019.md](P2-1019.md) | P2-1019 — Masquage étendu en option : dates, heures, organisations, lieux | Une option éteinte par défaut, famille par famille. |
| [P2-1026.md](P2-1026.md) | P2-1026 — « J. Nom » en liste : la règle gardée par une annonce ou un lexique | Aucune des trois variantes ne tient le budget de témoins (+3 points au plus, fiche de P2-1010). |
| [P2-103.md](P2-103.md) | P2-103 — Généralisation du lieu : effet de « département N » non relu (mesure) | sans conclusion |
| [P2-1038.md](P2-1038.md) | P2-1038 — Les mots encore masqués à tort, et les noms encore en clair | sans conclusion |
| [P2-104.md](P2-104.md) | P2-104 — Critère GO/STOP du vérificateur LLM local | le signaler, puisque le LLM se trompe et que le mode par défaut d'Écluse est automatique. |
| [P2-1053.md](P2-1053.md) | P2-1053 — Troisième corpus de travail à l'aveugle | sans conclusion |
| [P2-1055.md](P2-1055.md) | P2-1055 — Masquage étendu, toutes familles allumées : ce que perd et gagne un texte de travail | Allumer les cinq familles masque 131 mots de plus sur 7 125 (`travail`, 1,8 %), 135 sur 7 299 (`neuf`, 1,8 %) et 338 sur 11 948 (`documents`, 2,8 %). |
| [P2-1057.md](P2-1057.md) | P2-1057 : bloqué, le seuil des témoins demande un lexique de noms communs | sans conclusion |
| [P2-106.md](P2-106.md) | P2-106 — Fiche des petits LLM locaux candidats au vérificateur | sans conclusion |
| [P2-1062.md](P2-1062.md) | P2-1062 — Coût d'un long texte chargé en noms : profil et arrêt | Passe responsable : le détecteur de noms (`name_detector.dart`) : 21,8 s des 24,6 s passées dans les détecteurs à 48 000 caractères. |
| [P2-1067.md](P2-1067.md) | P2-1067 — Les lectures additives sans relire tout le texte | Ne pas réécrire les lectures additives. |
| [P2-1077.md](P2-1077.md) | P2-1077 — La démo ne répond plus pendant un long traitement | Le serveur de démo tourne dans un seul isolate et la détection est synchrone : pendant un traitement, rien d'autre n'est servi. |
| [P2-1099.md](P2-1099.md) | P2-1099 — Ce qu’un texte masqué garde du sens d’une consigne de soin | En prose : 0 consigne sur 150 perd un mot, en dehors de la personne. |
| [P2-1103.md](P2-1103.md) | P2-1103 — Quels mots courants un dossier apprend-il comme des noms ? | Mot avec majuscule à la place du nom. |
| [P2-1110.md](P2-1110.md) | P2-1110 — D’où viennent les secondes d’un long document | 64 000 caractères : environ 19 à 21 s selon la série. |
| [P2-112.md](P2-112.md) | P2-112 — Corpus de pathologies annoté (provisoire) | sans conclusion |
| [P2-1124.md](P2-1124.md) | P2-1124 — Les chiffres publiés sont-ils encore vrais ? | sans conclusion |
| [P2-1125.md](P2-1125.md) | P2-1125 — Les phrases vérifiables de `LIMITES.md` sont-elles encore vraies ? | 70 affirmations rejouées une à une (§ 4), plus quatre comptées en série (§ 2). |
| [P2-1126.md](P2-1126.md) | P2-1126 — `bench/ETAT.md` régénéré, chaque écart daté et expliqué | `bash bench/etat.sh` rejoué en entier sur `main` au commit `4b9dab55` (graine 42 ; rc = 0, 3 830 s sur 2 cœurs chargés), comparé au bloc contrôlé de `ETAT.md` : 36 lignes en écart, 48 sections comparées sur 48. |
| [P2-113.md](P2-113.md) | P2-113 — Intégrer la nomenclature Orphanet : ce que le fichier impose | sans conclusion |
| [P2-1135.md](P2-1135.md) | P2-1135 — bloquée : la cause est hors des « Fichiers prévus » | sans conclusion |
| [P2-1138.md](P2-1138.md) | P2-1138 : réponses ordinaires sous les libellés de proches et de soignants (mesure) | Lexique de formes privé des patronymes INSEE (voie D ci-dessous) : les réponses modifiées passent de 874 à 377 sur 4 800 (−57 %), sans un nom en clair de plus sur les 2 400 textes de noms essayés. |
| [P2-1139.md](P2-1139.md) | P2-1139 : noms doubles en capitales sans particule — arrêt, arbitrage demandé | C tant que B n'est pas mesurée. |
| [P2-1141.md](P2-1141.md) | P2-1141 — Ce qu'un dossier propage à tort d'une pièce à l'autre | sans conclusion |
| [P2-1144.md](P2-1144.md) | P2-1144 — Après P2-1129 et P2-1130, où passent les secondes ? | 64 000 caractères : 30,8 s avant, 19,5 s après (-37 %), sorties identiques sur 4 722 sorties. |
| [P2-1148.md](P2-1148.md) | P2-1148 — Quels autres numéros restent en clair ? (mesure) | sans conclusion |
| [P2-1150.md](P2-1150.md) | P2-1150 — Quels noms restent en clair dans une transmission ordinaire ? | sans conclusion |
| [P2-1155.md](P2-1155.md) | P2-1155 — Prénom seul dans un texte tout en minuscules | sans conclusion |
| [P2-1161.md](P2-1161.md) | P2-1161 — bloquée : il faut une ligne hors des « Fichiers prévus » | sans conclusion |
| [P2-117.md](P2-117.md) | P2-117 — Entités floues sur un texte sans majuscules ni ponctuation | sans conclusion |
| [P2-1170.md](P2-1170.md) | P2-1170 : le numéro de personne perdu d'une pièce à l'autre (mesure) | Avec la règle par défaut (N1), un nom écrit seul ou avec sa seule civilité change toujours de numéro à la pièce suivante, même écrit à l'identique : « M. QUORVAUX. » puis « M. QUORVAUX. » donne `[NOM_1]` puis `[NOM_2]`. |
| [P2-121.md](P2-121.md) | P2-121 — Entités floues sur un texte entièrement en MAJUSCULES | sans conclusion |
| [P2-124.md](P2-124.md) | P2-124 — Faux amis prénoms dans un texte sans majuscule | sans conclusion |
| [P2-125.md](P2-125.md) | P2-125 — Repérer les pathologies (mesure, non branché) | sans conclusion |
| [P2-129.md](P2-129.md) | P2-129 — Pathologies : formes libres (mesure, rien de corrigé) | sans conclusion |
| [P2-135.md](P2-135.md) | P2-135 — Généraliser une pathologie, sur demande (dernier recours) | sans conclusion |
| [P2-136.md](P2-136.md) | P2-136 — Faux quasi-identifiants du corpus témoin : durées et communes-mots | sans conclusion |
| [P2-138.md](P2-138.md) | P2-138 — Texte en casse de phrase (« Rdv avec m. julien chevrier ») | sans conclusion |
| [P2-139.md](P2-139.md) | P2-139 — Noms en minuscules : initiale, ordre « nom prénom », particules | sans conclusion |
| [P2-140.md](P2-140.md) | P2-140 — Dossiers en variantes de casse (mesure) | Cohérence « nom » = identités nommées ≥ 2 fois dans un dossier qui reçoivent un seul jeton. |
| [P2-143.md](P2-143.md) | P2-143 — Masquer les maladies rares | sans conclusion |
| [P2-144.md](P2-144.md) | P2-144 et P2-145 — Patronymes repris seuls en minuscules, casse mixte en dossier | sans conclusion |
| [P2-148.md](P2-148.md) | P2-148 — Liste de prénoms : source INSEE (proposition) | sans conclusion |
| [P2-154.md](P2-154.md) | P2-154 — Âge : les 12,7 % non couverts du corpus QI adversarial | sans conclusion |
| [P2-155.md](P2-155.md) | P2-155 — Nombres dictés en lettres : normalisation « mots → chiffres » dans la vue de détection | sans conclusion |
| [P2-156.md](P2-156.md) | P2-156 — Montée de `pdf_cos`, `pdf_document`, `pdf_graphics` (10.0.0 → 15.0.0) | sans conclusion |
| [P2-157.md](P2-157.md) | P2-157 — Adresses : les 1,9 % de fuite du corpus flou adversarial | sans conclusion |
| [P2-162.md](P2-162.md) | P2-162 — Fin de ligne dans un identifiant : faut-il descendre la neutralisation dans `ecluse_core` ? | sans conclusion |
| [P2-166.md](P2-166.md) | P2-166 — Détecteur isolé et coût d'une fin de ligne neutralisée dans le cœur | sans conclusion |
| [P2-169.md](P2-169.md) | P2-169 — Audit des voies de fuite (novembre 2026) | sans conclusion |
| [P2-171.md](P2-171.md) | P2-171 — Fin de ligne et moteur seul : limite documentée, équivalence et coût du recollage | sans conclusion |
| [P2-178.md](P2-178.md) | P2-178 — Adresses : CEDEX après une commune de plus de quatre mots | La limite notée dans `LIMITES.md` est confirmée et chiffrée : en écriture postale (capitales, espaces), une commune de cinq mots ou plus laisse sa fin en clair, et avec elle « CEDEX » et son numéro : 20,8 % des caractères de l'adresse à cinq mots, 27,6 % à six, 34,9 % à sept, 37,2 % à huit ; 0 % jusqu'à quatre mots. |
| [P2-182.md](P2-182.md) | P2-182 — Table des communes dans la détection d'adresses | `ecluse_reference` est déjà une dépendance d'`ecluse_redact` : la question « est-ce que ça le devient » posée par la fiche a une réponse plus précise que prévu — ce n'est pas une nouvelle dépendance de paquet, c'est un nouveau consommateur d'une dépendance qui existe déjà. |
| [P2-183.md](P2-183.md) | P2-183 — Communes du balayage de P2-178 en texte tout en capitales et sans majuscule | Le texte tout en capitales et le texte sans majuscule passent par d'autres détecteurs que la casse ordinaire (`capitales` dans `AdresseDetector`, `MinusculesRecapitaliseDetector`), avec une fiabilité bien moindre sur ce corpus : la fuite au caractère passe de 0,2–1,7 % en casse ordinaire à 6,5–8,7 % dans les deux autres casses — un ordre de grandeur au-dessus, sur les quatre écritures. |
| [P2-185.md](P2-185.md) | P2-185 — Communes qui commencent par « LA », « LE », « LES », « L' » en texte tout en capitales | 1 si la règle « un nombre à cinq chiffres suivi d'un mot est une adresse » est assumée en casse ordinaire (LIMITES.md, P2-167/P2-177), car la cohérence entre casses l'emporte ; sinon 2. |
| [P2-189.md](P2-189.md) | P2-189 — Table de correspondance : un type dédié à la place de `Map<String, String>` | Le constat est confirmé, et plus précis qu'énoncé. |
| [P2-196.md](P2-196.md) | P2-196 — Balayage des communes en capitales : les 95 adresses encore en partie en clair | Le total est celui du tableau de bord (95 sur 139 500). |
| [P2-198.md](P2-198.md) | P2-198 — Journal d'audit : que faire quand la version du moteur change | Garder `engine` dans le hash. |
| [P2-205.md](P2-205.md) | P2-205 — Communes en capitales sans « CEDEX » : les 338 adresses en partie en clair | Le total est celui du tableau de bord (338 sur 139 500). |
| [P2-215.md](P2-215.md) | P2-215 — Écritures de communes hors référentiel : ce que le « nom exact » ne couvre pas | Adresses en partie en clair. |
| [P2-219.md](P2-219.md) | P2-219 — Une liste de personnes fournie par l'appelant | B, avec le type de la § 4.1, et A seulement si le sas prend un jour un dossier (P2-222 propose de le faire) : une liste de personnes est l'état d'un dossier avant d'être une option d'appel. |
| [P2-221.md](P2-221.md) | P2-221 — Un référentiel de patronymes en option | Ne pas faire une table de patronymes seule. |
| [P2-222.md](P2-222.md) | P2-222 — La session de dossier dans `ecluse_demo` et dans le sas Claude Code | Non, ni l'un ni l'autre n'utilise un `Dossier` pour faire se suivre plusieurs textes. |
| [P2-230.md](P2-230.md) | P2-230 — L'aperçu signale « à vérifier » un nom établi par une seule tournure | Aujourd'hui, l'aperçu ne peut pas dire qu'un nom ne repose que sur une tournure : `EntiteProposee` ne porte que `confiance` et `tier`, et ces deux champs ne distinguent pas ce cas (§ 2.3, § 3). |
| [P2-245.md](P2-245.md) | P2-245 — Un paquet optionnel `ecluse_lexique` (formes verbales du Lefff) | Fournir les formes verbales comme une donnée chargée par l'application et passée au détecteur sous forme d'un `Set<String>`, dans un paquet à part sous sa propre licence ; jamais d'`import` du paquet par `ecluse_redact`. |
| [P2-255.md](P2-255.md) | P2-255 — Recensement des pièges des corpus (mesure) | sans conclusion |
| [P2-264.md](P2-264.md) | P2-264 — Fuite par OCR (« O » pour 0, « l » ou « I » pour 1) sans libellé | Chemin mesuré : `Ecluse.redact` (`run_redact_bench.dart`), même corpus (`bench/flou/corpus_ocr.jsonl`, graine 42), rejoué par `bench/etat.sh` (section « fuite par OCR »). |
| [P2-269.md](P2-269.md) | P2-269 — Presidio rejoué sur 200 000 documents (mesure) | sans conclusion |
| [P2-270.md](P2-270.md) | P2-270 — Nombres dictés : témoin durci (mesure) | sans conclusion |
| [P2-272.md](P2-272.md) | P2-272 — Masquages à tort hérités sur suites denses (mesure) | sans conclusion |
| [P2-274.md](P2-274.md) | P2-274 — Nombres dictés : seuil du signalement « non reconnu » (mesure) | Seuils 9 (actuel), 11, 13 ; « masqués » = identifiant couvert en entier ; « signalés seulement » = non masqué mais le document porte l'avertissement ; « rien » = en clair sans avertissement. |
| [P2-279.md](P2-279.md) | P2-279 — Faux accords par détecteur, avec intervalle (mesure) | Taux = documents avec au moins une entité du détecteur / documents ; intervalle de Wilson à 95 %. |
| [P2-280.md](P2-280.md) | P2-280 — Signalement de la dictée : autres critères que le nombre de mots (mesure) | « À tort » : documents signalés sur des phrases sans identifiant. |
| [P2-285.md](P2-285.md) | P2-285 — Établissement masqué dans des phrases sans personne (mesure) | Corriger la classe de caractères (`[A-ZÀ-ÖØ-ÞŒ]` ou équivalent), tâche de type `code` : 5 902 → 0 documents sans personne masqués à tort, 317 → 400 établissements à bornes exactes, 0 établissement annoté manqué. |
| [P2-287.md](P2-287.md) | P2-287 — Mot courant lu comme commune dans le rapport de risque (mesure) | sans conclusion |
| [P2-288.md](P2-288.md) | P2-288 — Faux accords IBAN à clé fausse : 89 → 102 (mesure) | sans conclusion |
| [P2-290.md](P2-290.md) | P2-290 — Établissements corrigés : casse et mise en page (mesure) | sans conclusion |
| [P2-292.md](P2-292.md) | P2-292 — Coût réel de la garde du mot voisin (mesure) | Ne pas raccourcir la fenêtre ni retirer un mot sur la seule foi de cette mesure : le coût est plat jusqu'à 100 caractères et identique d'un mot à l'autre. |
| [P2-293.md](P2-293.md) | P2-293 — IBAN en paires : sonde élargie (mesure) | Gardes (le masquage n'a lieu que si…) : A libellé bancaire dans les 60 caractères avant ; B séparateur unique = espace ; C corps sans aucune lettre ; D A ou C ; E A ou B. |
| [P2-295.md](P2-295.md) | P2-295 — « Type + mot générique » : options chiffrées pour le mainteneur (spec) | Option 2 si le mainteneur veut un chiffre d'article propre (0 / 480, 0 / 200 000, 0 établissement annoté perdu), en assumant qu'une liste de quatre mots est écrite d'après le corpus et que « Résidence Services » ou « Centre Social » restent masqués. |
| [P2-296.md](P2-296.md) | P2-296 — Faux tableau à 60 colonnes (mesure) | Ne retenir aucune des trois règles telle quelle. |
| [P2-297.md](P2-297.md) | P2-297 — Établissements en capitales sans type `etablissement` (mesure) | Écrire une ligne dans `LIMITES.md` (sans code) : « En capitales, 69 / 400 (réaliste) et 98 / 114 (adversarial) établissements sont masqués par un jeton de personne (`[NOM_k]`) au lieu de `[ETABLISSEMENT_k]` ; rien ne part en clair, la restauration est exacte, le rapport de risque n'en dépend pas. » |
| [P2-303.md](P2-303.md) | P2-303 — Gardes silencieuses : inventaire (mesure) | sans conclusion |
| [P2-308.md](P2-308.md) | P2-308 — Listes d'exclusion des noms : inventaire (mesure) | sans conclusion |
| [P2-311.md](P2-311.md) | P2-311 — Références de quatorze chiffres : coût d'un masquage (mesure) | Sortie de `bash bench/mesure_references_14.sh` (3 000 documents). |
| [P2-314.md](P2-314.md) | P2-314 — Homonymes en texte sans majuscule : réduire le bruit (mesure) | Sortie de `bash bench/mesure_homonymes_minuscules.sh`. |
| [P2-317.md](P2-317.md) | P2-317 — Article de benchmark : « Reproduire » et « transcriptions orales » (spec) | sans conclusion |
| [P2-321.md](P2-321.md) | P2-321 — Politique unique des avertissements « à vérifier » (spec) | sans conclusion |
| [P2-322.md](P2-322.md) | P2-322 — Civilité capitalisée devant un mot en minuscules (mesure) | Ne pas signaler les 74 mots d'un bloc. |
| [P2-326.md](P2-326.md) | P2-326 — Témoin sans donnée personnelle relu comme par un OCR (mesure) | sans conclusion |
| [P2-327.md](P2-327.md) | P2-327 — Routage on-device / cloud selon la sensibilité (spec) | sans conclusion |
| [P2-330.md](P2-330.md) | P2-330 — Témoin abîmé : défauts d'OCR cumulés (mesure) | sans conclusion |
| [P2-332.md](P2-332.md) | P2-332 — Fuite « l' + capitale » en casse de phrase (mesure) | sans conclusion |
| [P2-334.md](P2-334.md) | P2-334 — Nom en minuscules à côté d'un mot à capitale (mesure) | sans conclusion |
| [P2-340.md](P2-340.md) | P2-340 — D'où vient la baisse de précision après la piste B (mesure) | Sur le code fusionné (P2-337, #628), la baisse de précision que le prototype de P2-334 annonçait n'existe pas. |
| [P2-341.md](P2-341.md) | P2-341 — Carte de la précision d'Écluse (mesure) | sans conclusion |
| [P2-348.md](P2-348.md) | P2-348 — Restauration exacte de la civilité : marqueur porté par le jeton | sans conclusion |
| [P2-349.md](P2-349.md) | P2-349 — Le lexique de formes verbales dans le chemin par défaut : coût réel (mesure) | Ne pas faire du lexique complet le chemin par défaut. |
| [P2-357.md](P2-357.md) | P2-357 — Chevauchements qui écrasent (mesure) | Sur 103 corpus, 6 paires de types laissent du texte non couvert, dans 7 corpus (familles) ; partout ailleurs le total est 0. |
| [P2-359.md](P2-359.md) | P2-359 — Noms en capitales bornés par un mot grammatical (mesure) | sans conclusion |
| [P2-360.md](P2-360.md) | P2-360 — Code postal seul devant une civilité ou un nom (mesure) | sans conclusion |
| [P2-364.md](P2-364.md) | P2-364 — Coût du rattachement de CEDEX (mesure) | sans conclusion |
| [P2-370.md](P2-370.md) | P2-370 — Restaurations fausses par jeton de nom partagé (mesure) | Option C, mais en un seul chantier avec P2-348 (pas un second mécanisme) : le suffixe de P2-348 porte l'écriture entière au lieu de la seule civilité. |
| [P2-380.md](P2-380.md) | P2-380 — Courriel à partie locale accentuée : spécification | Retenir B, avec les réserves du paragraphe 7. |
| [P2-381.md](P2-381.md) | P2-381 — Identifiants groupés précédés d'un nombre ou d'une date : mesure | Identifiants entièrement en clair : 1 294 ; en partie : 249 ; refus : 0. |
| [P2-382.md](P2-382.md) | P2-382 — Code postal et commune sous une ligne de nom ou d'établissement (mesure) | Global (1 280 documents d'adresse) : code postal en clair 901/1 280 (70 %) ; commune en clair 261/640 des documents qui en ont une (41 %) ; chaque fois que la commune est en clair, le code postal l'est aussi (261/640 pour « les deux »). |
| [P2-385-bloque.md](P2-385-bloque.md) | P2-385 — bloquée : le budget de faux positifs et deux fuites hors des fichiers prévus | sans conclusion |
| [P2-387.md](P2-387.md) | P2-387 — Adresse trouvée par le détecteur, perdue par `Ecluse.redact` : l'étape fautive | sans conclusion |
| [P2-388.md](P2-388.md) | P2-388 — Mise à jour des bibliothèques PDF de #633 : mesure | Identique, fusion possible, sous trois réserves écrites plus bas (tout se lit en 4. et 5.) : sur 310 fichiers de sortie (259 PDF), le texte extrait, les avertissements et les refus sont identiques octet pour octet entre `pdf_* 10.0.0` et `pdf_* 16.2.0` ; aucun code natif, hook de build ni téléchargement ; un seul paquet transitif de plus (`characters`). |
| [P2-393.md](P2-393.md) | P2-393 — Variantes de « NOM, Prénom » en clair (mesure) | Sur les 384 documents `variante` : 108 en clair (28,1 %), 113 en partie en clair (29,4 %), 163 masqués en entier. |
| [P2-394.md](P2-394.md) | P2-394 — Restauration fausse d'un patronyme répété (mesure) | sans conclusion |
| [P2-395.md](P2-395.md) | P2-395 — FINESS groupé laissé en partie en clair après une date : mesure | sans conclusion |
| [P2-399.md](P2-399.md) | P2-399 — Format de jeton « même numéro + variante » (spec) | sans conclusion |
| [P2-405.md](P2-405.md) | P2-405 — Variantes de « Cedex » encore en clair : mesure | Cellule = parties en clair / parties présentes. |
| [P2-406.md](P2-406.md) | P2-406 — Prénom laissé en clair devant un patronyme masqué : mesure | Cellules « prénoms » et « patros » : mentions en clair / mentions. |
| [P2-408.md](P2-408.md) | P2-408 — Restaurations fausses résiduelles après P2-400 : mesure | sans conclusion |
| [P2-413.md](P2-413.md) | P2-413 — Activer `prenomsInsee` par défaut : effet sur le tableau de bord complet | Une seule famille de lignes bouge : le corpus adversarial (`# adversarial`, largeurs 60 et 90 comprises), chemin `Ecluse.redact`. |
| [P2-417.md](P2-417.md) | P2-417 — Démo pour rendez-vous : parcours de 5 minutes dans `ecluse_demo` | B, car un récapitulatif sans chiffre ne montre rien ; le test vérifie que le seuil utilisé figure dans le fichier. |
| [P2-419-reference-cnil.md](P2-419-reference-cnil.md) | Référence : modèle d'AIPD de la CNIL (P2-419) | sans conclusion |
| [P2-420.md](P2-420.md) | P2-420 — Export AIPD aligné sur les rubriques du modèle de la CNIL | sans conclusion |
| [P2-421.md](P2-421.md) | P2-421 — Rapport DPO : page HTML locale tirée du journal d'audit | sans conclusion |
| [P2-443.md](P2-443.md) | P2-443 — Bilan des phases 2 et 3 de `ROADMAP.md` confronté au code de `main`, et découpage | sans conclusion |
| [P2-492.md](P2-492.md) | P2-492 — Audit des voies de fuite sur le code fusionné les 9 et 10 décembre 2026 | Aucune fuite trouvée : aucune fiche de correction proposée. |
| [P2-499.md](P2-499.md) | P2-499 — Boucles sans fin, arrêts mémoire et lectures de plus de 2 s dans l'ingestion PDF de `main` | sans conclusion |
| [P2-500.md](P2-500.md) | P2-500 — Voies de fuite du mod TypeScript `ecluse-sas` | sans conclusion |
| [P2-513.md](P2-513.md) | P2-513 — Pathologies : masquages hors annotation et « catégorie juste 96,7 % » (mesure) | sans conclusion |
| [P2-525.md](P2-525.md) | P2-525 — Forme « Nom - D - N ans » : noms laissés en clair (mesure) | sans conclusion |
| [P2-526.md](P2-526.md) | P2-526 — « Le résident (D) a N ans » hors du champ de la règle « date + âge » (mesure) | sans conclusion |
| [P2-538.md](P2-538.md) | P2-538 — Nom de personne voisin d'un type d'établissement seul (mesure) | Voir la description de la PR : chiffres par forme et par casse. |
| [P2-543.md](P2-543.md) | P2-543 — Nom de famille isolé après « avec » ou un mot du récit (mesure) | Voir la description de la PR : chiffres par forme, casse et source du nom. |
| [P2-545.md](P2-545.md) | P2-545 — Nom de famille isolé après « avec » : tâche bloquée (critères contradictoires) | sans conclusion |
| [P2-553.md](P2-553.md) | P2-553 — Nom de famille isolé derrière un introducteur (mesure) | Voir la description de la PR : chiffres par introducteur, casse et source. |
| [P2-562.md](P2-562.md) | P2-562 — Ré-exécutions comptées : glyphes Type3 et formulaires (spec) | sans conclusion |
| [P2-625.md](P2-625.md) | P2-625 — Mesure de GLiNER2-PII contre `Ecluse.redact` (mesure, rien n'est intégré) | Les masquages à tort sont tenus, et la taille aussi pour les poids compressés, mais aucune variante n'approche les 50 % de gain. |
| [P2-627.md](P2-627.md) | P2-627 — Guide CNIL-HAS « IA en contexte de soins » : ce qu'Écluse couvre | sans conclusion |
| [P2-628.md](P2-628.md) | P2-628 — `ecluse_mcp` : filtrer avant et après chaque appel d'outil, connecteur pour une passerelle LLM (spec) | sans conclusion |
| [P2-643.md](P2-643.md) | P2-643 — Chiffrement de la table de correspondance (spec) | Aujourd'hui, la table n'est écrite nulle part : ni sur disque, ni dans un journal, ni sur le réseau (§ 1). |
| [P2-649.md](P2-649.md) | P2-649 — Jetons propres à un dossier (spec) | Défaut mesuré (P2-635, #1044) : un jeton recopié d'un autre dossier est restauré avec la valeur d'une autre personne, sans signal, dans 658 cas sur 680 (famille `autre_dossier`). |
| [P2-694.md](P2-694.md) | P2-694 : ligne GLOBAL « mise en page », de 1 671 à 1 687 | sans conclusion |
| [P2-730.md](P2-730.md) | P2-730 — Robustesse de `POST /api/ingest` de la démo face à des dépôts hostiles | Aucun dépôt n'arrête le serveur : 558 sur 558, le processus est resté vivant. |
| [P2-735.md](P2-735.md) | P2-735 — Spec : règles de noms en minuscules derrière un contexte | sans conclusion |
| [P2-748.md](P2-748.md) | P2-748 — Rejeu des dépôts hostiles après P2-741, P2-742 et P2-743 | 27 dépôts hors seuil avant, 18 après (seuils de P2-730 : 2 s, ou 256 Mio de plus que le repos). |
| [P2-758.md](P2-758.md) | P2-758 — Latence de bout en bout de la démo (mesure, décision 185) | sans conclusion |
| [P2-759.md](P2-759.md) | P2-759 — Rejeu des dépôts hostiles après P2-755 et P2-756 | 18 dépôts hors seuil avant (P2-748), 5 après (seuils : 2 s, ou 256 Mio de plus que le repos). |
| [P2-760.md](P2-760.md) | P2-760 — Coût du repérage des maladies rares | sans conclusion |
| [P2-764.md](P2-764.md) | P2-764 — Latence de la démo après P2-760 (mesure, décision 190) | sans conclusion |
| [P2-767.md](P2-767.md) | P2-767 — Dictée vocale 100 % locale : moteur, contrat, décisions | Recommandation : garder whisper.cpp comme moteur, changer de modèle. |
| [P2-768.md](P2-768.md) | P2-768 — Détection sur du texte « dicté » synthétique (mesure, décision 192) | sans conclusion |
| [P2-771.md](P2-771.md) | P2-771 — E-mail dicté : part en clair selon la façon de transcrire le point (mesure, décision 194) | sans conclusion |
| [P2-777.md](P2-777.md) | P2-777 — Formats de fichier en option : API, refus, démo, migration | API : un paramètre `formats` sur `ingestFile`. |
| [P2-785.md](P2-785.md) | P2-785 — Audit de fuites de l'ingestion après les formats en option (mesure, décision 202) | sans conclusion |
| [P2-786.md](P2-786.md) | P2-786 — Temps de traitement après les règles dictées (mesure, décision 202) | E-mail dicté (P2-776) : coût négligeable. |
| [P2-789.md](P2-789.md) | P2-789 — Profil des nombres dictés (mesure, décision 204) | sans conclusion |
| [P2-791.md](P2-791.md) | P2-791 — Borner le travail d'un texte construit pour occuper le moteur | P2-790 ne ferme pas le problème. |
| [P2-793.md](P2-793.md) | P2-793 — Classement des fuites résiduelles sur `main` (mesure, décision 207) | sans conclusion |
| [P2-801.md](P2-801.md) | P2-801 — NIR ou IBAN dicté abîmé : masquer, signaler ou refuser (spec, décision 209) | Aujourd'hui, un NIR ou un IBAN dicté auquel il manque un mot, ou dont la clé est fausse, part en clair avec un avertissement : 983 documents sur 2 420 (mot perdu) et 386 sur 2 420 (clé fausse). |
| [P2-802.md](P2-802.md) | P2-802 — « Esat du Val » en clair : fréquence, cause, fiche proposée (mesure, décision 209) | « Dossier de » n'y est pour rien. |
| [P2-804.md](P2-804.md) | P2-804 — Audit de fuites des refus de la démo et du sas (mesure, décision 210) | sans conclusion |
| [P2-806.md](P2-806.md) | P2-806 — PDF : sur-refus des polices Type3, remesuré sur `main` (mesure, décision 211) | Le sur-refus est entier sur `main`. |
| [P2-809.md](P2-809.md) | P2-809 — Lecteurs de tableurs `.xlsx` et `.ods`, en option | Lire un `.xlsx` « tel quel » ferait fuir. |
| [P2-824.md](P2-824.md) | P2-824 — Numéro FINESS, RPPS ou SIREN valide lu sans libellé (spec, décision 224) | La fuite ne touche que les numéros écrits avec des lettres : « O » ou « o » pour 0, « l » ou « I » pour 1, comme après une mauvaise lecture par OCR. Écrits en chiffres, sans aucun libellé, les trois types sont déjà masqués : 0 en clair sur 2 400. |
| [P2-828.md](P2-828.md) | P2-828 — Audit de fuites des lecteurs de tableurs `.xlsx` et `.ods` (mesure, décision 227) | Aucune fuite par une voie de sortie. |
| [P2-830.md](P2-830.md) | P2-830 — Un nom masqué sous un en-tête « Nom » rattrape-t-il ses autres mentions ? (mesure, décision 228) | Oui, la fuite est confirmée, très au-dessus de 2 %. |
| [P2-832.md](P2-832.md) | P2-832 — Essai de la démo de bout en bout (mesure, décision 231) | sans conclusion |
| [P2-833.md](P2-833.md) | P2-833 — Version publiable 0.1 : ce qui manque pour qu'un tiers installe Écluse (spec, décision 231) | Aujourd'hui, aucun paquet ne passe `dart pub publish --dry-run`. |
| [P2-836.md](P2-836.md) | P2-836 — État de la feuille de route sur `main` (mesure, décision 231) | sans conclusion |
| [P2-840.md](P2-840.md) | P2-840 — Vérification `dart pub publish --dry-run` (mesure) | sans conclusion |
| [P2-841.md](P2-841.md) | P2-841 — Couverture de la documentation API (`dart doc`) (mesure) | sans conclusion |
| [P2-842.md](P2-842.md) | P2-842 — Convention de CHANGELOG pour le dépôt | sans conclusion |
| [P2-847.md](P2-847.md) | P2-847 — Pourquoi « Solène Allard » n'établit pas le patronyme (mesure, décision 237) | Cause, lue dans le code puis vérifiée à l'exécution : « Solène » et « Josiane » ne sont pas dans la liste de prénoms écrite à la main (`heuristics/french_first_names.dart`, 605 formes). |
| [P2-848.md](P2-848.md) | P2-848 — Fichier vide ou fait de blancs, dans chaque format (mesure, décision 237) | Tableurs : la page dit « rien ne sera envoyé », puis envoie « Feuille 1 ». |
| [P2-849.md](P2-849.md) | P2-849 — Audit de fuites des sorties de la démo non essayées par P2-832 (mesure, décision 237) | sans conclusion |
| [P2-853.md](P2-853.md) | P2-853 — Sonde « date + âge » rejouée sur `main` (mesure ; rien n'est corrigé) | 12 familles sur 13 du corpus complet restent au-dessus de 10 % de dates masquées à tort avec l'option (seule « point-virgule » est à 0 %). |
| [P2-854.md](P2-854.md) | P2-854 — Spec : mode « explication » exposé par `Ecluse.redact` | sans conclusion |
| [P2-855.md](P2-855.md) | P2-855 — Spec : effectifs pour les professions hors des quatre listées | sans conclusion |
| [P2-856.md](P2-856.md) | P2-856 : inventaire des fuites après P2-823, P2-826, P2-835 et P2-837 (mesure) | sans conclusion |
| [P2-857.md](P2-857.md) | P2-857 : coût du masquage des suites de nombres dictés sur des phrases de soin | sans conclusion |
| [P2-858.md](P2-858.md) | P2-858 : origine des faux positifs OCR sur les témoins (mesure) | sans conclusion |
| [P2-86.md](P2-86.md) | P2-86 — Fiche des modèles NER candidats | aucun candidat ne passe aujourd'hui la condition STOP n° 2 de P2-01 (« licence des poids non permissive ou illisible : pas de GO sur une licence supposée ») sans une vérification de plus. |
| [P2-860.md](P2-860.md) | P2-860 — Voies de fuite des détecteurs ajoutés depuis P2-828 (mesure, décision 238) | Voies de sortie annexes : aucune valeur trouvée (messages d'exception et de refus, avertissements, `toString`, journal, export AIPD, dossier de preuve, sortie du serveur). |
| [P2-869.md](P2-869.md) | P2-869 — Âge en toutes lettres avec l'option « date + âge » (mesure ; rien n'est corrigé) | Avec l'option, sur les trois gabarits sans « âgé(e) de », la date reste en clair 300 / 300 quand l'âge est écrit en lettres, et 0 / 300 quand le même âge est écrit en chiffres (mêmes dates, mêmes âges, chemins démo et sas). |
| [P2-871.md](P2-871.md) | P2-871 — Fichiers enregistrés par LibreOffice : lecture, avertissements, masquage (mesure, décision 240) | Aucune valeur cherchée dans le corps ne reste en clair dans les `.docx`, `.odt`, `.xlsx` et `.ods` réenregistrés par LibreOffice (50 documents par variante), ni en entier ni en partie. |
| [P2-873.md](P2-873.md) | P2-873 — En-têtes de tableau voisins de « Nom » | Six en-têtes sur sept dépassent de loin le seuil de 2 % : sous « Patient », « Résident », « Agent », « Salarié », « Nom usuel » et « Bénéficiaire », un patronyme seul reste en clair dans la colonne (79 à 88 sur 100), donc aussi plus loin. |
| [P2-880.md](P2-880.md) | P2-880 : adresse coupée par une fin de ligne (spec) | sans conclusion |
| [P2-882.md](P2-882.md) | P2-882 — Donnée coupée par une fin de ligne dans un PDF | NIR et IBAN : aucune coupure n'a rien laissé en clair, ni entre deux groupes ni au milieu d'un groupe. |
| [P2-884.md](P2-884.md) | P2-884 — « Allard Solène » en casse de titre : ce que coûterait une règle (mesure ; rien n'est corrigé) | Aucun seuil essayé ne donne à la fois un gain large et moins de 10 % de masquages à tort sur les phrases-pièges (le plafond des fiches A à C de P2-847). |
| [P2-886.md](P2-886.md) | P2-886 — Nom en minuscules après une civilité : le second mot reste en clair | sans conclusion |
| [P2-888.md](P2-888.md) | P2-888 — Liens relatifs et ancres des fichiers Markdown | Liens relatifs vérifiés : 215 (présence du fichier cible et, quand la cible porte `#`, présence de l'ancre de titre dans le fichier visé). |
| [P2-89.md](P2-89.md) | P2-89 — Mesure du NER candidat 1 sur les corpus flous | la version FP32 ne passe déjà pas A ni C. |
| [P2-890.md](P2-890.md) | P2-890 — NER local : fiches des candidats de 2026 et voies d'exécution (spec, aucun code) | sans conclusion |
| [P2-891.md](P2-891.md) | P2-891 : NER local, étape 1. Référence à battre et plafond du gain (mesure) | sans conclusion |
| [P2-892.md](P2-892.md) | P2-892 — Corpus de décision du NER local : mesure d'`Ecluse.redact` | sans conclusion |
| [P2-895.md](P2-895.md) | P2-895 : texte sorti d'un OCR, taux en clair des formes de `DOCUMENT-SCANNE.md` § 2 | « En entier » : tous les fragments de la valeur restent ; « en partie » : un fragment reste. |
| [P2-908.md](P2-908.md) | P2-908 — Masquer un second mot après « civilité + nom » en minuscules : quel coût ? | Une règle étroite existe, mais elle ne ferme qu'environ la moitié des cas : masquer le second mot seulement s'il est un patronyme INSEE d'au moins 1 000 naissances, et ni mot outil, ni verbe, ni nom commun des listes. |
| [P2-910.md](P2-910.md) | P2-910 — Second corpus indépendant : les autres types de données | sans conclusion |
| [P2-922.md](P2-922.md) | P2-922 — Démo jouée de bout en bout sur dix textes de rendez-vous | sans conclusion |
| [P2-932.md](P2-932.md) | P2-932 : où passe le temps du contrôle de fin de tâche | sans conclusion |
| [P2-94-table.md](P2-94-table.md) | P2-94 — Table maison des pathologies fréquentes (proposition à valider) | sans conclusion |
| [P2-94.md](P2-94.md) | P2-94 — Sources de la table pathologie → catégorie : licences lues | sans conclusion |
| [P2-940.md](P2-940.md) | P2-940 : e-mail dicté, autres formes encore en clair (mesure) | « En clair » : au moins un caractère du champ reste lisible. |
| [P2-95.md](P2-95.md) | P2-95 — Brancher `ecluse_audit` dans `Ecluse.redact` | Option A, avec une écriture *après* le masquage et *avant* le retour du résultat : l'application ne peut pas envoyer au LLM un texte dont la trace n'existe pas. |
| [P2-951.md](P2-951.md) | P2-951 : masquages à tort de « type d'établissement + article + nom commun » | sans conclusion |
| [P2-958.md](P2-958.md) | P2-958 : refus de tableaux de personnes depuis P2-919 | Un refus nouveau vient d'un tableau dont l'en-tête a une colonne « Patient », « Résident », « Agent », « Salarié », « Nom usuel » ou « Bénéficiaire » sans colonne « Nom ». |
| [P2-962.md](P2-962.md) | P2-962 — « œ » et « Œ » dans les autres détecteurs (mesure, rien n'est corrigé) | sans conclusion |
| [P2-97.md](P2-97.md) | P2-97 — Lecture du gabarit AIPD de la CNIL et correspondance avec Écluse | sans conclusion |
| [P2-98.md](P2-98.md) | P2-98 — Rappel des détecteurs sur un texte de style transcrit (sans audio) | sans conclusion |
| [P2-980.md](P2-980.md) | P2-980 — Version 0.1 : ce qui bloque aujourd'hui une publication (mesure, décision 263) | Aujourd'hui : un seul paquet passe le `--dry-run` (`ecluse_lexique`), une fois `publish_to: none` retiré. |
| [P2-981.md](P2-981.md) | P2-981 — Masquages à tort sur des textes de travail ordinaires | La somme des décisions 256 à 264 ne coûte rien sur ces textes : les empans masqués sont identiques à `a596cfe` et sur `main` (`be825dc`), et à chacune des onze révisions intermédiaires. |
| [P2-982.md](P2-982.md) | P2-982 — Lire les présentations `.pptx` et `.odp` dans `ecluse_ingest` | sans conclusion |
| [P2-987.md](P2-987.md) | P2-987 — Mentions de licence à livrer par paquet (mesure, décision 265) | `NOTICE` n'attribue pas le fichier des noms de l'Insee (`patronymes_effectifs.tsv.gz`, paru le 22/05/2018), pourtant livré dans `ecluse_reference` et recensé dans `DATA_SOURCES.md`. |
| [P2-988.md](P2-988.md) | P2-988 — Noms laissés en clair dans des textes de travail | Nouveau corpus de 383 noms : 113 restent en clair (30 %), tous en entier. |
| [P2-993.md](P2-993.md) | P2-993 — Deux règles de noms éprouvées sur des pièges sans personne | sans conclusion |
| [P2-995.md](P2-995.md) | P2-995 — Sur-masquage sur des documents entiers | sans conclusion |
| [P2-998.md](P2-998.md) | P2-998 — Durée de `Ecluse.redact` depuis les lectures multiples (mesure, décision 269) | sans conclusion |
| [P2-decoupage-fin.md](P2-decoupage-fin.md) | Phase 2 : découpage de ce qui reste | sans conclusion |
| [P2-decoupage-propose.md](P2-decoupage-propose.md) | Phase 2 : découpage proposé en tâches | sans conclusion |
