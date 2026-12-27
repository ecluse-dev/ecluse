# File de travail des agents — Écluse

Fichier tenu par le mainteneur. Un agent ne modifie que la colonne
**Statut** de la tâche qu'il traite (règles complètes dans `CLAUDE.md`).

**Statuts** : `à faire` · `PR ouverte` · `fusionnée` · `bloquée` · `humain`
(réservée au mainteneur, un agent ne la prend jamais).

**Types** : `code` (implémentation + tests) · `spec` (conception seule,
dans `agent/specs/<id>.md`, aucun code de production) · `mesure` (exécuter
et rapporter, ne rien corriger).

L'ordre des lignes est l'ordre de priorité. L'agent prend la première
tâche `à faire` dont toutes les dépendances sont `fusionnée`.

## Phase 1 — Le sas minimal vendable

| Id | Type | Tâche | Dépend de | Statut |
|---|---|---|---|---|
| P1-00 | humain | Pousser les tests produits par l'essai d'agent du 10 août (branche locale `test-prime-agent`) | — | humain |
| P1-01 | mesure | Rejouer Presidio sur le corpus v3 et mettre à jour le tableau du benchmark | — | fusionnée |
| P1-02 | code | RPPS : couvrir les variantes de séparateurs (NBSP, espace fine, tabulation, espaces multiples, points, tirets) | — | fusionnée |
| P1-03 | mesure | FINESS : analyser les faux positifs (collision SIREN) et proposer des pistes chiffrées | P1-01 | fusionnée |
| P1-04 | code | Téléphone FR : durcir l'heuristique (formats +33, 0033, séparateurs) | — | fusionnée |
| P1-05 | code | Email : durcir l'heuristique (obfuscations courantes, bornes de span) | — | fusionnée |
| P1-06 | spec | Détecteur ADELI : structure officielle, validation possible, risque de faux positifs | — | fusionnée |
| P1-07 | spec | Secret scanning (clés d'API, jetons) : périmètre, motifs, place dans le pipeline | — | fusionnée |
| P1-08 | spec | `ecluse_audit` v0 : journal chaîné horodaté sans donnée personnelle | — | fusionnée |
| P1-09 | spec | Ingestion PDF texte + garde-fou PDF-image : choix de la bibliothèque, critères de refus | — | fusionnée |
| P1-10 | humain | Valider les specs P1-06 à P1-09 et créer les tâches `code` correspondantes | P1-06, P1-07, P1-08, P1-09 | fusionnée |
| P1-11 | code | Brouillon d'article de benchmark (`bench/ARTICLE.md`) à partir des résultats à jour | P1-01, P1-03 | fusionnée |
| P1-12 | humain | Relire et publier l'article de benchmark | P1-11 | à faire |
| P1-13 | code | Corpus : SIREN sans mot-clé, phrases FINESS + SIREN, ADELI avec/sans mot-clé (nouvelle version du générateur) | P1-03 | fusionnée |
| P1-14 | code | Détecteur ADELI contextuel + `EntityType.adeli` + priorité sur `finess` | P1-13 | fusionnée |
| P1-15 | code | Détecteur de secrets (`EntityType.secret`) | P1-13 | fusionnée |
| P1-16 | code | `ecluse_audit` v0 (entrée, chaîne, vérificateur, sink en mémoire) | P1-08 | fusionnée |
| P1-17 | code | Ingestion PDF : `PdfTextSource`, garde-fou et refus | P1-18 | fusionnée |
| P1-18 | code | Générateur de PDF synthétiques pour calibrer les seuils | P1-09 | fusionnée |
| P1-19 | code | Core : un identifiant suivi d'un nombre (`NIR … 91 12 ans`, `RPPS … 12`) n'est plus détecté (fuite) | — | fusionnée |
| P1-20 | code | Redact : une adresse, un nom ou un établissement en chevauchement partiel écrase l'entité voisine (email cassé, nom en clair) | — | fusionnée |
| P1-21 | code | Redact : collision avec des jetons littéraux du texte (`[NOM_1]`) | — | fusionnée |
| P1-22 | code | Ingest : contenus non lus en silence (préfixe XML autre que `w:`, en-têtes/pieds, UTF-16 sans BOM, exceptions non rattrapées) | — | fusionnée |
| P1-23 | code | Robustesse : ReDoS email et adresse ; démo (taille de corps, JSON non-objet, `Host`/`Origin`, masquage de la consigne) | — | fusionnée |
| P1-24 | code | Redact : noms (prénoms accentués, particules, `Mr`, `Maître`, apostrophe typographique) | — | fusionnée |
| P1-25 | code | Redact : variantes de dates, établissements, adresses et téléphones non détectées | — | fusionnée |
| P1-26 | code | Redact : fusion de deux personnes de même patronyme à la restauration ; carte vs `LIMITES.md` §5.3 | — | fusionnée |
| P1-27 | code | Reid/reference : paliers d'âge, population des départements, normalisation œ, homonymes, validations | — | fusionnée |
| P1-28 | code | Bench : `score.py` (types inconnus, mode souple), `ecluse_sim.py`, README, test d'équivalence | — | fusionnée |
| P1-29 | code | Docs : `LIMITES.md`, `ROADMAP.md`, README du benchmark, `NOTES_SECURITE.md` manquant | — | fusionnée |
| P1-30 | code | Core : NIR à mois fictifs, séparateurs U+2009 et `/`, saut de ligne dans un identifiant groupé | — | fusionnée |
| P1-31 | code | Reid : un nom de commune ambigu (homonymes) est signalé, jamais « faible » | — | fusionnée |
| P1-32 | code | Core : NIR à mois `00` et `21-29` (test d'abord, clé mod 97 exigée) | — | fusionnée |
| P1-33 | code | `DATA_SOURCES.md` : URL, date et licence (lue sur la page) de chaque jeu de données embarqué | — | fusionnée |
| P1-34 | code | README du benchmark : résultats des entités floues dans un tableau séparé | — | fusionnée |
| P1-35 | mesure | Presidio avec reconnaisseurs NIR/RPPS écrits à la main (objection prévisible à l'article) | P1-01 | fusionnée |
| P1-36 | mesure | Rejouer les chiffres Écluse de l'article ([C2], [C5]) avec les détecteurs actuels | — | fusionnée |
| P1-37 | code | `bench/ARTICLE.md` [C5] : écrire `\u00a0` au lieu d'une espace insécable littérale | P1-36 | fusionnée |

## Phase 2 — La profondeur qui rend seul

Découpage proposé dans `agent/specs/P2-decoupage-propose.md` ; seules les
tâches copiées ici sont prises par l'agent.

| Id | Type | Tâche | Dépend de | Statut |
|---|---|---|---|---|
| P2-01 | spec | Critère GO/STOP du NER local (métriques, corpus de décision, plafonds, conditions d'arrêt) | — | fusionnée |
| P2-02 | mesure | Référence chiffrée des heuristiques de noms et d'adresses sur les corpus flous (valeur à battre pour le GO/STOP du NER) | P2-01 | fusionnée |
| P2-03 | spec | Branchement de `ecluse_reid` dans `Ecluse.redact` : contrat public, généralisation irréversible distincte de la pseudonymisation, refus explicites | — | fusionnée |
| P2-03a | code | Profil de corpus de quasi-identifiants annotés (profession, lieu, âge) et son scoreur, dans `bench/` | P2-03 | fusionnée |
| P2-03b | code | `ecluse_reid` : extraction des QI avec positions et estimation totale (résultat typé, sans exception), en ajout et sans changer `estimate` | P2-03a | fusionnée |
| P2-04 | code | Branchement de `ecluse_reid` dans `Ecluse.redact` selon l'option retenue dans la spec P2-03 (test d'équivalence d'abord, mesure avant/après) | P2-03, P2-03a, P2-03b | fusionnée |
| P2-05 | spec | Pseudonymes cohérents entre les documents d'un dossier et cloisonnés entre dossiers : définition du dossier, état en mémoire, menace du recoupement | — | fusionnée |
| P2-05a | code | Profil de corpus multi-documents (dossiers, personnes, identités) et son scoreur, avec la mesure de l'état actuel sans dossier | P2-05 | fusionnée |
| P2-06 | code | État de dossier en mémoire dans `ecluse_redact` : pseudonymes cohérents entre les documents d'un dossier et cloisonnés entre dossiers, selon les décisions de la spec P2-05 (test d'équivalence d'abord, mesure avant/après) | P2-05, P2-05a | fusionnée |
| P2-07 | spec | Généralisation multi-dimensions (date de naissance vers tranche d'âge, âge vers palier, pathologie rare vers catégorie) : dimensions, table de catégories, honnêteté sur ce qui reste ré-identifiable | P2-03 | fusionnée |
| P2-08 | spec | Aperçu avec validation en un clic, option et non défaut (entretien #2) : contrat du composant, sans interface autonome | — | fusionnée |
| P2-09 | spec | Export AIPD : champs du registre pré-rempli, données d'`ecluse_audit` qui y entrent et qui n'y entrent pas | — | fusionnée |
| P2-10 | spec | Transcription vocale locale : choix Vosk ou whisper.cpp, preuve qu'aucun son ne sort de l'appareil, limite sur les chiffres, critère GO/STOP propre | — | fusionnée |
| P2-11 | code | `ecluse_bench` : retirer `pubspec_overrides.yaml` (chemin Windows) du suivi git | — | fusionnée |
| P2-12 | code | Script reproductible du décompte de la fuite des noms hors civilité, versionné dans `bench/` | P2-02 | fusionnée |
| P2-13 | code | `Dossier` : règle de noms entre documents activable (N3) : N1 par défaut, fusion par inclusion (N2) à la demande de l'application | P2-06 | fusionnée |
| P2-14 | code | Patronyme seul : mesurer ce qu'un rattrapage sans liste externe ni NER peut détecter, et ne l'implémenter que si le budget de faux positifs est tenu | P2-05a | fusionnée |
| P2-15 | code | `ecluse_audit` : agrégat d'export pour le registre et l'AIPD (période, comptes par type avec seuil, refus par code, versions, état de la chaîne), en lecture seule | P2-09 | fusionnée |
| P2-16 | code | `ecluse_redact` : scinder détection et application de `Ecluse.redact` (test d'équivalence d'abord), préalable de l'aperçu | P2-08 | fusionnée |
| P2-17 | code | `ecluse_reid` : échelle de dates de naissance et dérivation d'âge avec date de référence injectée, palier 85+, en ajout | P2-07 | fusionnée |
| P2-18 | code | `ecluse_redact` : composant d'aperçu avec validation (proposition, refus, ajouts manuels, application), sans interface | P2-16 | fusionnée |
| P2-19 | code | `ecluse_redact` : une proposition d'aperçu périmée (dossier modifié depuis) ou appliquée à un autre dossier est refusée | P2-18 | fusionnée |
| P2-20 | code | `ecluse_redact` : les blancs en bordure d'un ajout manuel d'aperçu ne sont pas masqués | P2-19 | fusionnée |
| P2-21 | code | `ecluse_redact` : un ajout manuel d'aperçu dont une borne coupe une paire de substituts UTF-16 est refusé | P2-20 | fusionnée |
| P2-22 | code | `ecluse_redact` : marquer la provenance « manuelle » des entités ajoutées dans un aperçu (`RedactResult.manuelles`) | P2-21 | fusionnée |
| P2-23 | code | `ecluse_redact` : rapport de risque de l'aperçu avant application (`Apercu.risque`, `Proposition.risque`), sans effet de bord | P2-22 | fusionnée |
| P2-24 | code | `ecluse_ingest` : test de composition fichier → aperçu sur le texte extrait (décision 10 de P2-08) | P2-23 | fusionnée |
| P2-25 | code | `ecluse_redact` : recherche des jetons littéraux sans compiler un motif par jeton et par appel (coût d'un gros dossier) | P2-24 | fusionnée |
| P2-26 | code | `ecluse_audit` : l'export ne laisse plus retrouver un compte masqué par soustraction ni par le nombre d'entrées de la chaîne | P2-25 | fusionnée |
| P2-27 | code | `ecluse_ingest` : refuser un .docx/.odt dont le contenu ne correspond plus au CRC-32 de l'archive | P2-26 | fusionnée |
| P2-28 | code | `ecluse_ingest` : refuser un PDF qui a plus d'objets page en clair que de pages atteignables (page perdue sans avertissement) | P2-27 | fusionnée |
| P2-29 | code | `ecluse_redact` : détecter les identifiants contenant des caractères invisibles ou des tirets et espaces typographiques, sans réécrire le texte | P2-28 | fusionnée |
| P2-30 | code | `ecluse_redact` : ramener les formes pleine chasse, chiffres arabes orientaux et barres de fraction à l'ASCII dans la vue des détecteurs | P2-29 | fusionnée |
| P2-31 | code | `ecluse_redact` : restaurer un jeton échappé en Markdown (`\\[NOM\\_1\\]`) sans jamais approcher le numéro | P2-30 | fusionnée |
| P2-32 | code | `ecluse_redact` : détecter en entier un nom aux accents décomposés (NFD), sans laisser le reste du nom en clair | P2-31 | fusionnée |
| P2-33 | code | `ecluse_redact` : masquer en entier un nom contenant des majuscules ou lettres hors du jeu français (Á, Ñ, Œ, Ł, Ş, Ž, vietnamien…) | P2-32 | fusionnée |
| P2-34 | code | `ecluse_redact` : détecter une date de naissance aux séparateurs espacés (« 12 / 03 / 1950 », « 12 03 1950 ») | P2-33 | fusionnée |
| P2-35 | code | `ecluse_redact` : reconnaître les civilités abrégées avec point (« Mme. », « Mlle. ») | P2-34 | fusionnée |
| P2-36 | code | `ecluse_redact` : masquer le patronyme derrière une étiquette de champ (« Nom de naissance : », « Nom : … Prénom : … ») | P2-35 | fusionnée |
| P2-37 | code | `ecluse_redact` : masquer en entier une adresse dont le numéro de voie porte une lettre (« 12 B rue des Lilas ») | P2-36 | fusionnée |
| P2-38 | code | `ecluse_redact` : détecter un identifiant à chiffres (NIR, IBAN, téléphone, date) coupé par une fin de ligne entre deux groupes | P2-37 | fusionnée |
| P2-39 | code | `ecluse_redact` : détecter une date de naissance séparée de son étiquette (`\|`, `;`, saut de ligne) | P2-38 | fusionnée |
| P2-40 | code | `ecluse_redact` : masquer le prénom derrière « Prénom : » et reconnaître la fiche « Prénom » avant « Nom » | P2-39 | fusionnée |
| P2-41 | code | `ecluse_redact` : masquer le nom derrière « Nom du patient : », « Nom de l'assuré : »… | P2-40 | fusionnée |
| P2-42 | code | `ecluse_redact` : détecter un NIR dont la clé est nommée à part (« 2550814168025 clé 38 ») | P2-41 | fusionnée |
| P2-43 | code | `ecluse_redact` : reconnaître les variantes de contexte et d'écriture d'une date de naissance (département, abréviations, jour de semaine, mois anglais) | P2-42 | fusionnée |
| P2-44 | code | `ecluse_redact` : détecter « (+33) » et les indicatifs d'outre-mer (+262, +590, +594, +596) ; documenter l'exclusion des numéros étrangers | P2-43 | fusionnée |
| P2-45 | code | `ecluse_redact` : masquer le nom de naissance ou d'épouse derrière « née », « épouse », « veuve », « nom de jeune fille » | P2-44 | fusionnée |
| P2-46 | code | `ecluse_redact` : reconnaître « Professeure », « Docteure », « Dre », « Ms », « Mgr », « Abbé » comme civilités | P2-45 | fusionnée |
| P2-47 | code | `ecluse_redact` : reconnaître les particules da, dos, di, del, ben, bin, bint, ibn, ter, ten, zu, af dans un nom | P2-46 | fusionnée |
| P2-48 | code | `ecluse_redact` : supprimer le coût quadratique de la détection de noms sur un texte à milliers de mentions | P2-47 | fusionnée |
| P2-49 | code | `ecluse_redact` : reconnaître les types de voie « sentier », « ruelle », « clos »… et les abréviations « R. », « pl. », « ch. » | P2-48 | fusionnée |
| P2-50 | code | `ecluse_redact` : borner la recherche de la fiche « Prénom » pour supprimer un coût quadratique sur « Nom : » répété | P2-49 | fusionnée |
| P2-51 | code | `ecluse_redact` : détecter les valeurs derrière des étiquettes décorées en Markdown ou HTML (« **Nom :** », « <b>Né le</b> ») | P2-50 | fusionnée |
| P2-52 | code | `ecluse_redact` : détecter une date de naissance derrière une clé de données (`date_naissance`, `dateNaissance`, `dob`, `ddn`…) | P2-51 | fusionnée |
| P2-53 | code | `ecluse_redact` : détecter le nom d'un correspondant dans un en-tête de courriel (`De :`, `From:`, `… a écrit`) | P2-52 | fusionnée |
| P2-54 | code | `ecluse_redact` : détecter le nom de signature sous une formule de clôture (`Cordialement,`) | P2-53 | fusionnée |
| P2-55 | code | `ecluse_redact` : détecter le nom derrière une étiquette de rôle (`Patient :`, `Résident :`, `Médecin traitant :`…) | P2-54 | fusionnée |
| P2-56 | code | `ecluse_redact` : détecter une adresse sans code postal (`12 rue des Lilas`) | P2-55 | fusionnée |
| P2-57 | code | `ecluse_core`/`ecluse_redact` : type `identifiant` (dossier, IPP, passeport, CNI, plaque, IP) | P2-56 | fusionnée |
| P2-58 | code | `ecluse_redact` : coût cubique d'un mot composé très long (régression de P2-53) | P2-56 | fusionnée |
| P2-59 | code | `ecluse_core`/`ecluse_redact` : scinder le type `identifiant` par catégorie (dossier, document d'identité, véhicule, réseau) | P2-58 | fusionnée |
| P2-60 | code | `ecluse_redact` : téléphones étrangers (pays voisins et Maghreb) | P2-59 | fusionnée |
| P2-61 | code | `ecluse_redact` : noms en clés de données explicites et CSV à en-tête | P2-60 | fusionnée |
| P2-62 | code | `ecluse_core` : IBAN de l'espace SEPA avec clé mod 97 | P2-61 | fusionnée |
| P2-63 | code | `ecluse_redact` : tableaux HTML et titres Markdown dans la vue de détection | P2-62 | fusionnée |
| P2-64 | code | `ecluse_redact` : coût linéaire de la résolution des pseudonymes au-delà de 50 000 mentions | P2-63 | fusionnée |
| P2-65 | code | `ecluse_ingest`/`ecluse_redact` : tableaux Word et ODT (cellules par tabulation, rangées par saut de ligne) | P2-64 | fusionnée |
| P2-66 | code | `ecluse_core` : résolveur de chevauchements linéaire (`resolveOverlaps`) | P2-65 | fusionnée |
| P2-67 | code | `ecluse_ingest` : formats texte structurés `.csv`, `.tsv`, `.json`, `.html`, `.xml` | P2-66 | fusionnée |
| P2-68 | code | `ecluse_redact` : prénoms d'origines variées au gazetteer (Maghreb, Afrique de l'Ouest, Europe, Asie) | P2-67 | fusionnée |
| P2-69 | code | `ecluse_redact` : civilités au pluriel et en majuscules, mots de parenté (`Mmes`, `la famille`, `le docteur`, `Sœur`) | P2-68 | fusionnée |
| P2-70 | code | `ecluse_redact` : prénom entre deux mots capitalisés, couvrir les deux voisins (`Appeler Pierre Dupont`) | P2-69 | fusionnée |
| P2-72 | code | `ecluse_redact` : la restauration ne consomme plus la barre oblique d'un chemin Windows devant un jeton | P2-70 | fusionnée |
| P2-71 | code | `ecluse_redact` : noms dans les noms de fichiers, URL, chemins et identifiants | P2-72 | fusionnée |
| P2-73 | code | `ecluse_redact` : nom coupé par un retour à la ligne (civilité, étiquette puis valeur) | P2-71 | fusionnée |
| P2-74 | code | `ecluse_redact` : forme « Nom, Prénom » (`Marchetti, Odette`) | P2-73 | fusionnée |
| P2-75 | code | `ecluse_redact` : initiales entre une civilité et un patronyme (`Dr A. Faure`) | P2-74 | fusionnée |
| P2-76 | code | `ecluse_redact` : variantes de contexte de naissance (`DN`, `D.N.`, `Date nais.`, `née 12/9/1938`) | P2-74 | fusionnée |
| P2-77 | code | `ecluse_redact` : sur-masquages fréquents (fonctions après civilité, statuts, jours voisins, Saint-…, éponymes, lots) | P2-75 | fusionnée |
| P2-78 | code | `ecluse_redact` : colonne « Date de naissance » d'un tableau à en-tête | P2-79 | fusionnée |
| P2-79 | code | `ecluse_redact`/`ecluse_ingest` : coût d'une chaîne de particules et de balises ouvertes (déni de service) | P2-76 | fusionnée |
| P2-80 | code | `ecluse_redact` : identifiants administratifs sans « n° » (`dossier 4900123456`, `N° résident`, `Plan d'aide n°`) | P2-79 | fusionnée |
| P2-81 | code | `ecluse_redact` : signature avec initiale (`N. Haddad`) et nom de naissance `(ex-Garnier)` | P2-79 | fusionnée |
| P2-82 | code | `Ecluse.restore` : un seul parcours des segments `[...]` au lieu d'un remplacement par jeton (reprise de la partie restauration de #201) | P2-64 | fusionnée |
| P2-84 | code | `ecluse_redact` : valeurs « vides » d'un champ étiqueté (`Prénom : Non renseigné`, `Néant`, `Idem`…) jamais prises pour un nom | P2-82 | fusionnée |
| P2-85 | code | Coûts superlinéaires trouvés par relecture : chiffre + blancs, minuscules + point, `sk-` répété, `restore` avec valeur `[at]` | P2-84 | fusionnée |
| P2-83 | code | `ecluse_redact` : date de naissance — mois abrégés (`janv.`, `déc.`…), libellés `Naiss.` / `Naissance le/du`, date compacte à 8 chiffres | P2-82 | fusionnée |
| P2-86 | spec | Fiche des modèles NER candidats (licence des poids et des données, taille, labels) | — | fusionnée |
| P2-87 | humain | Valider les seuils de P2-01 § 7 et nommer la machine de référence | — | fusionnée |
| P2-88 | code | `bench/ner_predictions.md` : format des prédictions attendu par `score_flou.py`, correspondance des labels, commande de mesure | P2-86 | fusionnée |
| P2-89 | humain | Produire et scorer les prédictions du modèle sur les trois corpus flous, sur le poste du mainteneur | P2-87, P2-88 | fusionnée |
| P2-90 | humain | Décision GO/STOP du NER dans `DECISIONS.md` | P2-89 | fusionnée |
| P2-91 | code | Rapport de risque : suggestions de généralisation positionnées (QI, offsets, niveau, F avant/après), texte inchangé | — | fusionnée |
| P2-92 | code | Application explicite des suggestions choisies par l'appelant (irréversible, refus si périmée) | P2-91 | fusionnée |
| P2-93 | mesure | Généralisation appliquée : avant/après sur le corpus de QI (`score_qi.py`) | P2-92 | fusionnée |
| P2-94 | humain | Source et licence de la table pathologie → catégorie | — | fusionnée |
| P2-95 | spec | Branchement d'`ecluse_audit` dans `Ecluse.redact` | — | fusionnée |
| P2-96 | code | Implémentation de P2-95 selon les décisions du mainteneur | P2-95, P2-96a | fusionnée |
| P2-96a | humain | Trancher les quatre décisions de P2-95 § 7 | P2-95 | fusionnée |
| P2-97 | humain | Lire le gabarit AIPD de la CNIL et solliciter l'avis d'un DPO | — | humain |
| P2-98 | mesure | Rappel des détecteurs sur un texte de style transcrit (sans audio) | — | fusionnée |
| P2-99 | humain | Accepter ou non une dépendance native (whisper.cpp) dans le monorepo | P2-98 | fusionnée |
| P2-100 | code | Tests de coût : rapport de temps entre deux tailles au lieu d'une borne en millisecondes | — | fusionnée |
| P2-101 | code | Migration vers Melos 7 et plus (configuration dans `pubspec.yaml`) | — | fusionnée |
| P2-102 | code | Relire au bon palier les tranches d'âge et les professions généralisées (défauts mesurés par P2-93) | P2-93 | fusionnée |
| P2-103 | mesure | Généralisation du lieu : effet de « département N » non relu sur F et sur l'évaluation | P2-102 | fusionnée |
| P2-104 | spec | Critère GO/STOP du vérificateur LLM local | — | fusionnée |
| P2-104a | humain | Trancher les décisions de P2-104 § 6 (seuils, signaler ou masquer, ordre) et de P2-106 § 4 (licence des données d'un LLM) | P2-104 | fusionnée |
| P2-105 | code | Générateur du corpus de fuites sémantiques (indices annotés, témoin, jeu injection), graine fixe | P2-104a | fusionnée |
| P2-106 | spec | Fiche des petits LLM locaux candidats (licences des poids et des données lues, taille, français, sortie JSON) | P2-104 | fusionnée |
| P2-107 | code | `bench/verificateur_predictions.md` : produire les prédictions du vérificateur (modèle local, prompt de `ecluse_llm`, format de `score_semantique.py`) | P2-105, P2-106 | fusionnée |
| P2-108 | humain | Lancer le vérificateur sur les trois corpus sémantiques sur le poste du mainteneur, scorer, décider GO/STOP | P2-90, P2-107 | humain |
| P2-109 | humain | Branche `feat/llm-scaffold` : statut explicite « non vérifié » dans `VerificationResult` (échec d'analyse, troncature) au lieu d'une liste vide | P2-104 | fusionnée |
| P2-110 | humain | Valider cliniquement la table maison des pathologies (`agent/specs/P2-94-table.md` § 4) | P2-94 | fusionnée |
| P2-111 | humain | Fournir la page de licence d'Orphadata et le fichier de nomenclature en français (site inaccessible à la session) | P2-94 | fusionnée |
| P2-112 | code | Générateur d'un corpus de pathologies annoté (mentions de la table maison, témoin avec faux amis), graine fixe | P2-110 | fusionnée |
| P2-113 | humain | Décider l'intégration d'Orphanet : traitement des sigles, priorité avec la table maison (`agent/specs/P2-113.md` § 6) | P2-94 | fusionnée |
| P2-114 | code | Script d'extraction Orphanet et asset `patho_orphanet.tsv.gz` (`tools/build_orphanet_asset.py`) | P2-113 | fusionnée |
| P2-115 | code | `ecluse_reference` : charger `patho_orphanet.tsv.gz` (ORPHAcode → catégorie, mentions) avec ses tests ; aucun appariement dans le texte | P2-114 | fusionnée |
| P2-116 | code | Relire « département N » après généralisation du lieu (défaut mesuré par P2-103) | P2-103 | fusionnée |
| P2-117 | mesure | Entités floues sur texte sans majuscules ni ponctuation (corpus flou réaliste) | P2-98 | fusionnée |
| P2-118 | code | Avertir dans `warnings` d'un texte sans aucune majuscule (défaut mesuré par P2-117) | P2-117 | fusionnée |
| P2-119 | code | Détecter les noms dans un texte sans aucune majuscule (`NomMinusculesDetector`, mesuré sur les corpus flous en minuscules) | P2-117 | fusionnée |
| P2-120 | code | Adresses et établissements dans un texte sans aucune majuscule (même principe que P2-119) | P2-119 | fusionnée |
| P2-121 | mesure | Entités floues sur texte entièrement en majuscules (corpus flous) | P2-117 | fusionnée |
| P2-122 | code | Adresses et établissements dans un texte sans aucune minuscule ; 0 faux positif sur le témoin en majuscules (`agent/specs/P2-121.md`) | P2-121 | fusionnée |
| P2-123 | code | Noms dans un texte entièrement en capitales (`NomMinusculesDetector` sur le texte mis en minuscules) | P2-121 | fusionnée |
| P2-124 | code | Faux amis prénoms en minuscules (« rose pâle ») : corpus témoin et correction mesurée | P2-119 | fusionnée |
| P2-125 | code | Repérer les pathologies (table maison provisoire + Orphanet, rattachement à une personne), mesuré sur le corpus P2-112, non branché | P2-112 | fusionnée |
| P2-126 | code | Pathologies : négations (« pas de diabète connu ») et formes adjectivales (« diabétique »), corpus `variantes` | P2-125 | fusionnée |
| P2-127 | code | Signaler les pathologies rattachées dans le rapport de risque (information, hors estimation) | P2-126 | fusionnée |
| P2-128 | code | Coût linéaire du repérage des pathologies (fenêtre bornée) et tests de coût des détecteurs de casse | P2-125 | fusionnée |
| P2-131 | code | Texte en minuscules : voie sans code postal après un indice d'adresse (« située », « demeurant ») | P2-120 | fusionnée |
| P2-132 | code | Généralisation en département : réécrire la préposition (« habite dans le département 70 ») | P2-116 | fusionnée |
| P2-133 | code | Message d'un texte sans majuscule ajusté après P2-119/120/131 (« moins sûre », plus « non détectés ») | P2-118 | fusionnée |
| P2-129 | mesure | Pathologies : formes non couvertes (« non diabétique », « DT2 », négation après la mention), corpus `formes_libres` | P2-128 | fusionnée |
| P2-130 | mesure | Tableau de bord des mesures : rejouer tous les corpus du dépôt sur `main` et consigner les chiffres dans `bench/ETAT.md` | P2-128 | fusionnée |
| P2-134 | code | Pathologies : « non » devant un adjectif, sigles DT1/DT2, « ATCD », négation après la mention (défauts mesurés par P2-129) | P2-129 | fusionnée |
| P2-135 | code | Généraliser une pathologie sur demande (catégorie → générique), sans F ; éponyme accolé absorbé | P2-127 | fusionnée |
| P2-136 | code | QI : durées (« pour 9 ans ») et communes-mots courants (« Tours de garde ») écartés ; témoin 412 → 57 | P2-130 | fusionnée |
| P2-137 | code | Démo : texte et consigne masqués séparément dans un `Dossier` (la consigne « Résume. » désactivait les détecteurs de casse), avertissements affichés | P2-133 | fusionnée |
| P2-138 | code | Texte en casse de phrase (majuscule en début de phrase seulement) : détecteurs de casse et avertissement ; fuite 64 % → 0,6 % | P2-120 | fusionnée |
| P2-139 | code | Noms en minuscules : initiale, ordre « nom prénom », particules ; adversarial 27 % → 5,9 % | P2-138 | fusionnée |
| P2-140 | mesure | Dossiers en minuscules et en casse de phrase : cohérence des jetons, collisions, fausses fusions (corpus dossiers × variantes de casse) | P2-139 | fusionnée |
| P2-141 | code | Démo : rapport de risque (bande, indices restés visibles, pathologies) avec la référence publique | P2-137 | fusionnée |
| P2-142 | code | QI : lieu d'un événement (« aura lieu à Brest ») écarté ; témoin 57 → 0 | P2-136 | fusionnée |
| P2-143 | code | Masquer les maladies rares (Orphanet, rattachées ou texte qui nomme une personne), réversible ; pathologies fréquentes en clair | P2-110 | fusionnée |
| P2-144 | code | Patronyme repris seul en minuscules ou capitales (même texte et dossier) ; 116 → 4 non détectés | P2-140 | fusionnée |
| P2-145 | code | Dossiers à casse mixte : corpus `_mixte`, même jeton pour une même personne, civilité de genre en clair en minuscules | P2-140 | fusionnée |
| P2-147 | code | Initiale + patronyme après un libellé de personne (« Présent : T. Lefèvre »), casse ordinaire ; adversarial 9,3 % → 7,2 % | P2-90 | fusionnée |
| P2-148 | spec | Liste de prénoms tirée du fichier des prénoms de l'INSEE (licence à lire), seuil d'effectif, garde-fous faux amis | P2-147 | fusionnée |
| P2-149 | code | Asset de prénoms INSEE (script `tools/`, `NOTICE`), mesure avant/après sur tous les corpus | P2-148 | fusionnée |
| P2-150 | code | Exclure les paires « France Travail » et « Ange Gardien » de l'option `prenomsInsee` (demande du mainteneur) | P2-149 | fusionnée |
| P2-151 | code | Activer l'option `prenomsInsee` dans `ecluse_demo` (choix délégué par le mainteneur) | P2-150 | fusionnée |
| P2-152 | code | Identifiant coupé par une fin de ligne après une lettre de groupe ou bordée d'espaces insécables (extension de P2-38) | P2-38 | fusionnée |
| P2-146 | spec | Lecture du gabarit AIPD de la CNIL (« PIA, les modèles », 2018) et correspondance case par case avec Écluse (`agent/specs/P2-97.md`) | — | fusionnée |
| P2-153 | code | Corpus « mise en page » : générateur qui remet les corpus flous et structurel en lignes d'une page (retours à la ligne seuls), et ligne au tableau de bord ; aucun détecteur modifié | P2-152 | fusionnée |
| P2-154 | mesure | Âge : analyser les 12,7 % d'âges non couverts du corpus QI adversarial (formes manquées, chiffrées) | — | fusionnée |
| P2-155 | spec | Nombres dictés en lettres : normalisation « mots → chiffres » dans la vue de détection (périmètre, ambiguïtés, faux positifs, plan de mesure) | P2-98 | fusionnée |
| P2-156 | mesure | Dépendances `pdf_cos`, `pdf_document`, `pdf_graphics` (10.0.0, dernière 15.0.0) : essayer la montée de version et rapporter ce qui casse | — | fusionnée |
| P2-157 | mesure | Adresses : analyser les 1,9 % de fuite du corpus flou adversarial (formes manquées, chiffrées) | — | fusionnée |
| P2-158 | code | IBAN coupé par une fin de ligne juste avant un groupe qui commence par une lettre (« …0270⏎D932… »), dernier identifiant manqué du corpus « mise en page » | P2-153 | fusionnée |
| P2-159 | code | Âges dans `ecluse_reid` : nombre en lettres suivi de « ans » (les 15 cas de P2-154) et tranche « de 80 à 85 ans » (regroupe P2-163) | P2-154 | fusionnée |
| P2-160 | code | Dictée, les deux corpus de mesure : témoin « mots-nombres » et variantes de dictée manquantes du corpus transcrit, avec mesure de départ ; aucun détecteur modifié (regroupe P2-161) | P2-155 | fusionnée |
| P2-161 | code | Corpus transcrit : variantes de dictée manquantes (« double zéro », « septante », « o six », séparateurs perdus) et mesure de départ ; aucun détecteur modifié | P2-155 | regroupée (P2-160) |
| P2-162 | spec | Fin de ligne dans un identifiant : faut-il descendre la neutralisation de `ecluse_redact` dans `ecluse_core` ? | P2-153 | fusionnée |
| P2-163 | code | Tranche d'âge « de 80 à 85 ans » : lire les deux bornes (aujourd'hui seule la seconde sort) | P2-154 | regroupée (P2-159) |
| P2-164 | code | Adresses : numéro de CEDEX (« CEDEX 9 », « Cedex 09 », virgule avant CEDEX) et boîte postale (« BP 12 ») laissés en clair (suite de P2-157) | P2-157 | fusionnée |
| P2-165 | code | Âges dans `ecluse_reid` : durées lues à tort comme un âge (« deux ans plus tard », « au bout de cinq ans », « un contrat de 3 ans »), en lettres comme en chiffres (suite de P2-159) | P2-159 | fusionnée |
| P2-166 | mesure | Mise en page : ligne « détecteur isolé » au tableau de bord et budget de faux positifs d'une fin de ligne neutralisée dans le cœur (plan de mesure de P2-162 § 5, points 1 et 3) ; aucun code de production | P2-162 | fusionnée |
| P2-167 | code | Adresses : « code postal + mot » hors adresse masqué à tort (« Commande de 70000 unités ») ; mesurer d'abord sur un témoin dédié, puis corriger sans perdre une adresse | P2-164 | fusionnée |
| P2-168 | code | Tableau de bord : `bench/etat.sh` ne doit ni taire une ligne attendue ni masquer un échec (filtres `grep`, `\|\| true`, sorties jetées) ; banc seulement, aucun fichier de `lib/` | P2-165 | fusionnée |
| P2-169 | mesure | Audit des voies de fuite après les changements de novembre (`ecluse_redact`, `ecluse_reid`, `ecluse_ingest`, `ecluse_demo`, `ecluse_audit`) : exceptions, `toString`, journaux, sérialisation ; rapporter, ne rien corriger | P2-165 | fusionnée |
| P2-170 | code | Voies de fuite de `ecluse_reid` et `ecluse_reference` : `toString` sans valeur tirée du texte (`Qi`, `BirthDate`, `Generalization`, `PathologieMention`) et messages d'`ArgumentError` à motif fixe (F1, F3, F4, F5 de P2-169) | P2-169 | fusionnée |
| P2-171 | code | Fin de ligne et moteur seul : documenter la limite (option B de P2-162) et faire les deux mesures qui manquent avant A1 (équivalence octet pour octet, coût en temps) ; aucun fichier de `lib/` | P2-166 | fusionnée |
| P2-172 | code | `ReidTrace.toAuditMap` : aucune valeur de quasi-identifiant dans la trace d'audit (voie F2 de P2-169) | P2-170 | fusionnée |
| P2-173 | code | Établissement et commune coupés par une fin de ligne (« Centre⏎Hospitalier de … », dernier mot de la commune) laissés en clair par `Ecluse.redact` | P2-171 | fusionnée |
| P2-174 | code | Identifiant suivi d'une date ou d'un nombre : FINESS suivi d'une date masqué comme RPPS en avalant le jour (témoin d'abord) | — | fusionnée |
| P2-175 | code | Extraction des QI : ligne « par `Ecluse.redact` » au tableau de bord, lieux à tort (patronyme homonyme d'une commune), professions abrégées (« pneumo », « gynéco », « pediatre ») | — | fusionnée |
| P2-176 | code | Effectif F hors des canaux de texte (`toString`, `toAuditMap`, note de plafonnement) : la tranche de risque à la place de l'effectif exact | P2-172 | fusionnée |
| P2-177 | code | Adresses : nombre de cinq chiffres en tête de phrase suivi d'un mot (« 58699 Alpha livrés ») masqué à tort comme adresse (témoin d'abord) | P2-167 | fusionnée |
| P2-178 | mesure | Adresses : CEDEX après une commune de plus de quatre mots ; mesurer, ne rien corriger | P2-164 | fusionnée |
| P2-179 | code | Tableau de bord : en-tête de `bench/ETAT.md` à jour et type `identifiant` reconnu par `run_redact_bench.dart` (avertissement de fin d'`etat.sh`) ; banc seulement | P2-168 | fusionnée |
| P2-180 | code | Commune masquée en entier : lettre « œ »/« Œ » et mot en « M », « Pr », « Dr »… suivi d'une lettre accentuée pris pour une civilité (« Annœullin », « Le Pré-Saint-Gervais ») ; balayage des communes au tableau de bord | P2-178 | fusionnée |
| P2-181 | code | Commune de cinq mots ou plus et mots de liaison absents (« et », « au », « à », « près ») : témoin de sur-masquage d'abord, puis correction ou arrêt chiffré | P2-180 | fusionnée |
| P2-182 | spec | Table des communes dans la détection d'adresses : gain (« 58699 Alpha » contre « 70000 Vesoul », noms longs), perte (faute d'orthographe, lieu-dit), dépendance `ecluse_reference` → `ecluse_redact` | P2-178 | fusionnée |
| P2-183 | mesure | Communes du balayage de P2-178 en texte tout en capitales et sans majuscule (autres détecteurs) ; mesurer, ne rien corriger | P2-178 | fusionnée |
| P2-184 | code | Nombre à cinq chiffres hors adresse : vérification en table des communes, en option explicite de `Ecluse.redact` (piste A et C de P2-182) | P2-182 | abandonnée (DECISIONS.md, 15 novembre) |
| P2-185 | code | Texte tout en capitales : commune composée qui commence par « LA », « LE », « LES », « L' » (« 01097 LA BOISSE ») écartée à tort comme mot neutre (tâche A de P2-183) ; balayage en capitales au tableau de bord | P2-183 | regroupée (P2-187) |
| P2-186 | code | Restauration fausse : dans un tableau relu sans séparateurs, le nom avale la fonction en capitales qui suit (« LEFÈVRE Olivier AS ») et deux homonymes reçoivent le même jeton ; `Ecluse.restore` réécrit l'autre ligne | — | fusionnée |
| P2-187 | code | Texte tout en capitales : livrer la correction d'essai de P2-185 (commune composée en « LA », « LE », « LES », « L' » masquée en entier), avec d'abord un témoin « cinq chiffres + LE/LA/LES » en capitales et en casse ordinaire | — | fusionnée |
| P2-188 | code | Identifiant à clé fausse annoncé par son libellé (« NIR », « sécurité sociale », « IBAN », « RPPS ») : aujourd'hui en clair ; le masquer quand même et avertir (témoin d'abord) | — | fusionnée |
| P2-189 | spec | Table de correspondance : un type dédié qui ne s'affiche jamais en clair et se vide sur demande, à la place de `Map<String, String>` (changement d'API à décider) | — | fusionnée |
| P2-190 | code | Restauration : signaler les jetons non restaurés (jeton sans crochets, inventé, traduit) et corriger la barre oblique laissée par `\[NOM_1]` | — | fusionnée |
| P2-191 | code | Identifiant annoncé par un libellé fort, lu par OCR : O pour 0, l ou I pour 1, ligne vide au milieu ; suite de P2-188, qui ne couvre que les chiffres | P2-188 | fusionnée |
| P2-192 | code | Démo et sas Claude Code : utiliser `restoreAvecRapport` et remonter les jetons non restaurés (type et numéro seulement) | P2-190 | fusionnée |
| P2-193 | code | Table de correspondance : type dédié `TableDeCorrespondance` à la place de `Map<String, String>`, selon les décisions du 15 novembre (`DECISIONS.md`), rupture nette en 0.2.0 | P2-189 | fusionnée |
| P2-194 | code | Tableau de bord : témoin « libellé fort » (NIR, IBAN, RPPS, ADELI, sécurité sociale derrière leur libellé, clé fausse et variantes OCR de P2-191), voie aujourd'hui couverte par les tests seulement | P2-191 | fusionnée |
| P2-195 | code | Texte tout en capitales : borner la « commune » qui suit un code postal et un déterminant, pour réduire le masquage en trop de P2-187 sans perdre de commune | P2-187 | abandonnée (#409 ; décision du 15 novembre, `DECISIONS.md`) |
| P2-196 | mesure | Balayage des communes en capitales : décrire les 95 adresses encore en partie en clair (causes « autre » 59, « ponctuation » 30, longueur) | P2-187 | fusionnée |
| P2-197 | code | Sas Claude Code (mod TypeScript) : lire le champ `nonRestaures` de `POST /v1/restore` et l'afficher en une ligne | P2-192 | fusionnée |
| P2-198 | spec | Journal d'audit : que faire quand la version du moteur change (0.2.0) entre deux entrées d'un même journal | P2-193 | fusionnée |
| P2-199 | code | ADELI derrière son libellé, lu par OCR (O pour 0, l ou I pour 1) ou coupé par une ligne vide : 200 identifiants sur 300 en clair au témoin P2-194 | P2-194 | fusionnée |
| P2-200 | code | Tableau de bord : balayage des communes en capitales **sans** « CEDEX » et témoin de faux positifs « cinq chiffres + mot neutre + CEDEX », avant toute correction devant CEDEX | P2-196 | fusionnée |
| P2-201 | code | Communes en capitales devant « CEDEX » : lever la règle du mot neutre, admettre parenthèse, tiret isolé et blancs multiples, numéro de CEDEX après un nom (classes 1 à 5 de `agent/specs/P2-196.md`) | P2-200 | fusionnée |
| P2-202 | code | Export AIPD : moteurs dans l'ordre de première apparition, nombre de changements de moteur et mention d'honnêteté (recommandations de `agent/specs/P2-198.md`) | P2-198 | fusionnée |
| P2-203 | mesure | Mesurer la confiance des masquages et l'avertissement « à vérifier » au tableau de bord (le banc ne lit pas la confiance aujourd'hui) | P2-194 | fusionnée |
| P2-204 | code | ADELI à clé fausse derrière son libellé : masqué à confiance 0,6 sans avertissement « à vérifier », alors que NIR, IBAN et RPPS à clé fausse en portent un | P2-199 | fusionnée |
| P2-205 | spec | Communes en capitales sans « CEDEX » : 338 adresses sur 139 500 en partie en clair, dont 216 par la longueur (commune de plus de quatre mots) ; options et risque de faux positifs avant toute correction | P2-200 | fusionnée |
| P2-206 | mesure | Communes en capitales sans « CEDEX » : rendre la ventilation en cinq formes reproductible et chiffrer le coût des options « nom exact du référentiel » et « fin de ligne » (aucun `lib/` modifié) | P2-205 | fusionnée |
| P2-207 | code | `EtablissementDetector` : frontière de mot pour les mots-clés (« CH » dans « BUËCH ») et masquage limité au nom (ne pas déborder sur la ligne suivante) ; 29 des 338 adresses en défaut | P2-205 | fusionnée |
| P2-208 | code | « SAINT M HERVE » : le « M » isolé après SAINT n'est pas une civilité ; seule adresse en défaut qui reste au balayage en capitales avec CEDEX | P2-201 | fusionnée |
| P2-209 | code | Une seule implémentation de la clé Luhn : exporter celle de `ecluse_core` et retirer la copie de `ecluse.dart` (P2-204), sans changer de comportement | P2-204 | fusionnée |
| P2-210 | mesure | Fréquence réaliste de « cinq chiffres + mot neutre + CEDEX » en capitales sur des courriers synthétiques, pour trancher le coût de P2-201 (113 / 200 au témoin pire cas) | P2-201 | fusionnée |
| P2-211 | mesure | Mots neutres de `mots_neutres.dart`, avec et sans accent, capitales et casse ordinaire : nombre de phrases où la liste ne protège pas le nombre (témoin de 400 phrases par mot) | P2-210 | fusionnée |
| P2-212 | code | Mots neutres sans accent en capitales (« 39314 NUMEROS EN ATTENTE » masqué en adresse) : 35 lignes sur 3 185 au témoin des courriers | P2-211 | fusionnée |
| P2-213 | code | Commune dont le nom contient un mot de voie (« 52417 GRAFFIGNY CHEMIN CEDEX 7 ») : code postal et nom restent en clair quand une ligne « code postal + mot » suit | P2-210 | fusionnée |
| P2-214 | code | Communes en capitales sans « CEDEX » : règle « nom exact du référentiel » pour les formes A, C et D de P2-206 (309 adresses en partie en clair) | P2-206, P2-207 | fusionnée |
| P2-215 | spec | Écritures de communes hors référentiel (« ST », « STE », fautes, apostrophe perdue) : ce que la règle « nom exact » ne couvre pas, options et recommandation | P2-206 | fusionnée |
| P2-216 | code | Découper `ecluse.dart` (1 378 lignes, cohésion la plus faible du graphe du 15 novembre) en fichiers par responsabilité, sans changer le comportement ni l'API publique | P2-214 | fusionnée |
| P2-217 | code | `LIMITES.md` : résumé de deux pages en tête, détail dessous (2 065 lignes dont plus de 1 000 pour les entités coupées), aucun contenu perdu | P2-212, P2-214 | fusionnée |
| P2-218 | mesure | Patronyme seul sans civilité hors session de dossier (« le dossier de Maillard ») : corpus et témoin versionnés, chiffre de départ (16 noms manqués sur 83 à la sonde du 17 novembre) | — | fusionnée |
| P2-219 | spec | Liste de personnes fournie par l'appelant (patients, salariés, planning) : ouvrir à l'API ce que la session de dossier fait déjà ; options, risques, recommandation | P2-218 | fusionnée |
| P2-220 | code | Patronyme seul derrière un contexte de personne (« le dossier de X », « l'entretien avec X », « X a confirmé ») : masquer, témoin sans nom tenu | P2-218 | fusionnée |
| P2-221 | spec | Référentiel de patronymes en option (sur le modèle de `prenomsInsee`) : source, licence, faux positifs sur les noms qui sont aussi des mots (« Marchand », « Petit ») | P2-218 | fusionnée |
| P2-222 | spec | Session de dossier dans `ecluse_demo` et dans le sas Claude Code : état des lieux, et proposition pour qu'elle serve dès que des textes se suivent | — | fusionnée |
| P2-223 | mesure | SIREN masqué comme FINESS : fréquence sur le corpus v3 entier et sur un témoin de SIREN, options chiffrées (3 sur 50 documents à la sonde du 17 novembre) | — | fusionnée |
| P2-224 | mesure | Comparatif versionné avec d'autres outils (Presidio en français, spaCy français, règles d'EDS-Pseudo) sur une centaine de documents, plus une moitié adresses et dates de naissance | P2-218 | fusionnée |
| P2-225 | humain | Mesurer GLiNER et le modèle complet d'EDS-Pseudo sur le poste du mainteneur (modèles inaccessibles en session cloud), avec le script de P2-224 | P2-224 | humain |
| P2-226 | mesure | Témoin élargi des tournures de personne (P2-220) : mots de rôle et de parenté, organismes, noms communs à majuscule, patronymes qui sont aussi des communes ou des noms communs | P2-220 | fusionnée |
| P2-227 | code | Tournures de personne : liste fermée des mots de rôle et de parenté (« Madame a confirmé », « entretien avec Famille ») jamais pris pour un patronyme | P2-226 | fusionnée |
| P2-228 | code | Tournures de personne : n'écarter les communes qu'après « à la demande de » (fuite « Gaillard a confirmé ») | P2-227 | fusionnée |
| P2-229 | code | Tournures de personne : liste fermée d'organismes nationaux (« le dossier de France Travail », « à la demande de Emmaüs ») | P2-228 | fusionnée |
| P2-230 | spec | Aperçu : signaler « à vérifier » les noms établis par une seule tournure de personne, sans changer ce qui est masqué | P2-229 | fusionnée |
| P2-231 | humain | Lire les licences : noms de famille de l'INSEE (P2-221), lexiques de formes fléchies du français (Lefff, LGPL-LR ; Morphalou, ATILF) et leur compatibilité avec Apache 2.0 ; puis décider du référentiel de patronymes et du lexique de verbes | P2-221 | fusionnée |
| P2-232 | code | Aperçu : signal « à vérifier » sur les noms dont la seule preuve est une tournure de personne (option A de P2-230), sans changer ce qui est masqué | P2-230 | fusionnée |
| P2-233 | mesure | Patronymes qui sont aussi une commune derrière « à la demande de » : 24 sur 96 en clair (P2-228) ; options pour les départager des lieux, chiffrées hors `lib/` | P2-228 | fusionnée |
| P2-234 | code | Tournures de personne : organismes encore masqués à tort (43 sur 96 au témoin de P2-226, après P2-229) | P2-229 | fusionnée |
| P2-235 | mesure | Bornes d'un nom « prénom + verbe » (« Sophie rappelle. » proposé en entier, confiance 0,5) : fréquence et cause | P2-230 | fusionnée |
| P2-236 | code | Test de coût linéaire de `adresse_cedex_test.dart` : remplacer le plafond fixe de 15 s par un rapport de croissance | — | fusionnée |
| P2-237 | mesure | Expliquer l'écart de 3 caractères du témoin « commune suivie » (5 379 → 5 376, depuis P2-212) | P2-212 | fusionnée |
| P2-238 | mesure | Témoin `lieu` élargi : communes de 10 000 à 100 000 habitants derrière les tournures de personne, avant le seuil de 100 000 (décision du 20 novembre) | P2-233 | fusionnée |
| P2-239 | code | Tournures de personne : n'écarter après « à la demande de » que les communes de 100 000 habitants et plus (option D de P2-233) | P2-238 | fusionnée |
| P2-240 | code | « Prénom + verbe » : ne plus étendre un nom sur un verbe conjugué (« Sophie rappelle. »), ni retenir ce verbe comme patronyme | P2-235 | fusionnée |
| P2-241 | code | « Prénom + mot » : dans un texte à casse normale, ne jamais étendre un prénom sur un mot en minuscule (aucun verbe masqué, hors liste comprise), coût mesuré d'abord | P2-240 | fusionnée |
| P2-242 | code | « Prénom + verbe » : étendre la liste fermée de P2-240 (formes et terminaisons sûres) sans aucune fuite ajoutée | P2-241 | fusionnée |
| P2-243 | code | Liste de personnes fournie par l'application, dans le `Dossier` (option B de la spec P2-219, décisions du 21 novembre) | P2-219 | fusionnée |
| P2-244 | code | Communes hors référentiel : « ST »/« STE » et séparateurs collés (option 1 de la spec P2-215, table réduite) | P2-215 | fusionnée |
| P2-245 | spec | Paquet optionnel `ecluse_lexique` sous sa propre licence (formes verbales du Lefff, LGPL-LR), hors du cœur Apache 2.0 | P2-242 | fusionnée |
| P2-246 | mesure | Témoin de documents réalistes sans aucune donnée personnelle (au moins 400) : masquages à tort des six configurations du comparatif | P2-224 | fusionnée |
| P2-247 | mesure | Comparatif : annoter les données personnelles non annotées de l'échantillon v3 (noms, téléphones, numéros de dossier) avant de compter les masquages à tort | P2-224 | fusionnée |
| P2-248 | code | SIREN et SIRET nommés : après « SIREN » ou « SIRET », étiquette `siren` au lieu de `finess`, toujours masqué | — | fusionnée |
| P2-249 | humain | Télécharger le fichier national des noms de l'INSEE (txt, fait le 21 novembre : `patronymes_effectifs.tsv.gz`) et Morphalou 3.1 (CSV « tout en un ») et les déposer pour génération des fichiers dérivés (le réseau des sessions ne joint ni insee.fr ni ortolang.fr) | P2-231 | fusionnée |
| P2-250 | code | Référentiel de patronymes de l'INSEE (Licence Ouverte 2.0) : confirmer un nom derrière une tournure, et règle de forme de P2-241 limitée aux mots absents du référentiel | P2-231 | abandonnée |
| P2-251 | code | Paquet optionnel `ecluse_lexique` (LGPL-LR) : formes verbales de Morphalou 3.1, chargées comme fichier remplaçable (spec P2-245) ; aucun verbe masqué derrière un prénom | P2-249 | fusionnée |
| P2-252 | code | IBAN à clé invalide masqué en entier : ne plus masquer 9 de ses chiffres comme FINESS en laissant le reste en clair (10 cas sur 200 000) | — | fusionnée |
| P2-253 | code | Liste de patronymes fournie (P2-243) : un nom écrit avec une majuscule initiale (« Eva ») n'est pas refusé parce que sa forme en capitales est un sigle exclu | P2-243 | fusionnée |
| P2-254 | code | IBAN FR à clé fausse sans libellé dont la clé porte une lettre « o » d'OCR (« FR8o52… ») : 4 sur 50 en clair au corpus libellé fort | — | fusionnée |
| P2-255 | mesure | Recensement des pièges de tous les générateurs de corpus : lesquels sont des données personnelles d'après DECISIONS.md, comment chacun est annoté et traité aujourd'hui | — | fusionnée |
| P2-256 | mesure | `bench/README.md` rejoué de bout en bout : chiffres périmés depuis P2-248 (SIREN typé) et l'annotation des IBAN à clé fausse (826 entités) | — | fusionnée |
| P2-257 | code | `bench/ETAT.md` : 18 sections en double (17 identiques, 1 divergente) fusionnées, sans changer aucun chiffre | — | fusionnée |
| P2-258 | code | NIR à clé fausse sans libellé : donnée personnelle (décision du 23 novembre) ; annoter les pièges des corpus et les masquer en entier à 0,3 « à vérifier », coût mesuré d'abord | — | fusionnée |
| P2-259 | code | SIRET nommé (14 chiffres après « SIRET ») masqué en entier, type `siren` : 30 / 30 en clair aujourd'hui | — | fusionnée |
| P2-260 | code | Numéro de TVA intracommunautaire masqué en entier (« FR » + clé + SIREN), type `siren` : 29 / 35 en clair aujourd'hui | — | fusionnée |
| P2-261 | code | SIREN, SIRET et TVA annotés `siren` au banc (texte inchangé) ; comparaison principale sur les types communs, ligne à part pour les identifiants d'entreprise | — | fusionnée |
| P2-262 | code | Reproduire le banc sur une machine neuve : séquence exacte (modèles, ordre, durées) validée et écrite dans `bench/README.md` ; aucun changement de code | — | fusionnée |
| P2-267 | code | Nombres dictés en lettres : seconde vue « lettres → chiffres » (décisions P2-155 du 23 novembre) ; GO si fuite ≤ 5 % par type et 0 masquage à tort sur les témoins | P2-155 | fusionnée |
| P2-263 | code | NIR à clé fausse coupé par une fin de ligne, en chiffres pleine chasse ou groupé 3 × 5 : masqué à 0,3 par la vue de détection | P2-258 | fusionnée |
| P2-264 | mesure | Fuite par OCR (« O » pour 0, « l » ou « I » pour 1) sans libellé, par type, avec le coût en masquages à tort ; rien corrigé | — | fusionnée |
| P2-265 | code | `bench/ETAT.md` contrôlé : un script compare chaque tableau courant à la sortie d'`etat.sh` et échoue au premier écart ; historique à part | — | fusionnée |
| P2-266 | code | Machine neuve : le test d'équivalence dit quelle commande génère `bench/corpus.jsonl` au lieu d'échouer seulement sur « introuvable » | — | fusionnée |
| P2-268 | code | Identifiants lus par OCR (« O » pour 0, « l »/« I » pour 1) : relus dans une suite candidate, gardés si la clé valide ; clé faible seulement derrière un libellé (décision du 23 novembre, nuit) | P2-264 | fusionnée |
| P2-269 | mesure | Presidio rejoué sur les 200 000 documents (au lieu d'être rescoré sur ses prédictions du 21 novembre) ; écarts rapportés, rien corrigé | — | fusionnée |
| P2-270 | mesure | Nombres dictés : témoin durci de phrases ordinaires denses en nombres (montants, horaires, adresses, consignes avec « code ») ; masquages et signalements à tort comptés, rien corrigé | P2-267 | fusionnée |
| P2-271 | code | Nombres dictés : FINESS non couvert en entier quand un nom d'établissement chevauche la lecture (6 à 9 sur 129) | P2-267 | fusionnée |
| P2-272 | mesure | Masquages à tort hérités sur suites denses (14 / 450 au témoin durci de P2-268, dont 10 IBAN « FR » à clé fausse) : coût par détecteur et perte de rappel de chaque garde possible ; rien corrigé | P2-268 | fusionnée |
| P2-273 | code | Nombres dictés : retirer « code » des mots-clés de validation faible (3 → 0 masquage à tort sur le témoin durci de P2-270, aucun effet mesuré sur les variantes dictées) | P2-270 | fusionnée |
| P2-274 | mesure | Nombres dictés : seuil du signalement « non reconnu » (9, 11, 13 mots) : signalements à tort sur le témoin durci contre identifiants dictés non validés signalés ; rien corrigé | P2-270 | fusionnée |
| P2-275 | code | OCR : trous restants de P2-268 (NIR corse « 2A »/« 2B » relu sans libellé, libellé + clé fausse + séparateurs multiples) et témoin durci des mots-nombres dans `etat.sh` | P2-268 | fusionnée |
| P2-276 | code | Gardes à coût nul de P2-272 : `nir_suitelettre`, `finess_suitelettre`, `adr_confusables` (pas `iban_g45`, qui attend le mainteneur) | P2-272 | fusionnée |
| P2-277 | code | IBAN à clé fausse écrit en paires (0 / 40 à la sonde) et adresse « code postal + commune avec arrondissement » (0 / 140) | P2-272 | fusionnée |
| P2-278 | code | Tableau de bord : sonde de P2-272 et identifiants dictés abîmés de P2-274 suivis par `etat.sh` | P2-272, P2-274 | fusionnée |
| P2-279 | mesure | Faux accords par détecteur sur un témoin durci élargi (≥ 5 000 documents) et sur 200 000 documents sans identifiant, avec intervalle ; rien corrigé | P2-272 | fusionnée |
| P2-280 | mesure | Signalement « nombre dicté non reconnu » : critères autres que le nombre de mots (mot voisin « code », « digicode »…) ; rien corrigé | P2-274 | fusionnée |
| P2-281 | code | Régression de P2-275 : 5 IBAN dictés abîmés, recouverts en partie par une entité, ne sont plus signalés « nombre dicté non reconnu » | P2-275 | fusionnée |
| P2-282 | code | Signalement de la dictée coupé par un mot voisin (« code », « digicode », « mot de passe ») à 100 caractères, levé par un libellé d'identifiant (mesure P2-280 : 49 → 0 à tort) | P2-281 | fusionnée |
| P2-283 | code | IBAN de clé juste écrit en paires après « FR » (`FR 24 30 00 …`) : mesure à la sonde puis correction d'`IbanFrDetector` | P2-277 | fusionnée |
| P2-284 | code | Tableau de bord : faux accords par détecteur de P2-279 (5 000 + 5 600 documents) suivis par `etat.sh` | P2-279 | fusionnée |
| P2-285 | mesure | Établissement masqué dans des phrases sans personne (3,98 % sur 200 000 : « SSIAD à Angers ») : décompte par forme, rien corrigé | P2-279 | fusionnée |
| P2-286 | code | Démo `ecluse_demo` : encart « ce que disent les mesures » (chiffres de l'article v2, avec leurs réserves) et troisième exemple « note de liaison » (NIR à clé fausse, IBAN aux espacements irréguliers, sigles sans personne) | — | fusionnée |
| P2-287 | mesure | Rapport de risque : un mot courant en tête de phrase lu comme commune (« Son numéro… » → lieu « Son », F = 89) ; décompte sur les corpus, rien corrigé | — | fusionnée |
| P2-288 | mesure | Faux accords IBAN à clé fausse 89 → 102 sur le témoin élargi de P2-279 : rejouer avant et après P2-277 et P2-283, cause par gabarit ; rien corrigé | P2-284 | fusionnée |
| P2-289 | code | Établissements : la classe `[A-ZÀ-Ÿ]` contient les minuscules accentuées, « à » est absorbé (« CHU à Lille ») ; majuscules seulement (mesure P2-285 : 5 902 → 0) | P2-285 | fusionnée |
| P2-290 | mesure | Détecteur d'établissements corrigé (P2-289) sur les variantes de casse et de mise en page du corpus flou ; rien corrigé | P2-289 | fusionnée |
| P2-291 | code | Tableau de bord : signalements « nombre dicté non reconnu » à tort suivis par `etat.sh` (durci 630, neuf graine 43, origine 300) | P2-282 | fusionnée |
| P2-292 | mesure | Coût réel de la garde du mot voisin (P2-282) : identifiants dictés abîmés précédés de « code » sans libellé ; rien corrigé | P2-282 | fusionnée |
| P2-293 | mesure | IBAN en paires : sonde élargie aux séparateurs point, tiret, barre et aux confusions d'OCR ; coût des gardes de P2-288 ; rien corrigé | P2-288 | fusionnée |
| P2-294 | code | Établissements en 60 colonnes : « IME La Source », « CH de Vesoul », « SSIAD de Gray » non couverts en entier sur le flou réaliste | P2-289 | bloquée |
| P2-295 | spec | « Type + mot générique » (« Résidence Autonomie », 2 063 / 200 000) : options chiffrées pour la décision du mainteneur | P2-289 | fusionnée |
| P2-296 | mesure | Faux tableau à 60 colonnes : 3 documents sur 400 du flou réaliste refusés (« ligne 7 : 3 colonnes au lieu de 2 ») ; cause, et coût d'une règle plus stricte sur les tableaux de noms ; rien corrigé | — | fusionnée |
| P2-297 | mesure | Établissements en majuscules : 69 / 400 (réaliste) et 98 / 114 (adversarial) couverts sans aucune entité `etablissement` ; par quoi ils sont couverts, et ce qui partirait si ce type-là manquait ; rien corrigé | P2-290 | fusionnée |
| P2-298 | code | Témoin de 480 documents : `bench/COMPARATIF.md` et `bench/ARTICLE.md` disent encore 16 / 480 pour Écluse ; remesurer et mettre à jour (9 / 480 attendu après P2-289) | P2-290 | fusionnée |
| P2-299 | code | Garde du mot voisin (P2-282) : la coupure du signalement devient un avertissement distinct (décision du 26 novembre, point 3) | P2-292 | fusionnée |
| P2-300 | code | Gardes de P2-272 : `nir_suitelettre`, `finess_suitelettre`, `adr_confusables`, et `iban_g45` avec avertissement (décision du 26 novembre, points 0 et 1) | P2-272 | fusionnée |
| P2-301 | code | Établissements : liste fermée « type + mot générique » non masqués (décision du 26 novembre, point 5) | P2-295 | fusionnée |
| P2-302 | code | Rapport de risque : liste d'exclusion des mots courants en tête de phrase lus comme commune (décision du 26 novembre, point 6) | P2-287 | fusionnée |
| P2-303 | mesure | Inventaire des gardes existantes qui retirent un masquage sans avertissement (principe du 26 novembre, point 0) ; rien corrigé | — | fusionnée |
| P2-304 | code | Gardes de P2-276 (`nir_suitelettre`, `finess_suitelettre`, `adr_confusables`) : signaler ce qu'elles écartent (principe du 26 novembre, point 0) | P2-300 | fusionnée |
| P2-305 | code | Garde `nir_coupures` : un NIR à clé fausse écarté pour coupures hors des groupes est signalé (principe du 26 novembre, point 0) | P2-303 | fusionnée |
| P2-306 | code | Garde `rpps_finess_date` : le RPPS suivi d'une date est masqué en entier (les deux derniers chiffres restaient en clair) | P2-303 | fusionnée |
| P2-307 | code | SIRET et TVA sans libellé : écartés et signalés (principe 0), avec mesure du coût d'un masquage pour une décision ultérieure | P2-303 | fusionnée |
| P2-308 | mesure | Listes d'exclusion des noms (`name_detector.dart` et voisins) : inventaire et coût de chacune ; rien corrigé | P2-303 | fusionnée |
| P2-309 | code | `DigitCompaction._finitDansUneDate` : un identifiant écarté parce qu'il touche une date complète est signalé (principe du 26 novembre, point 0) | P2-306 | fusionnée |
| P2-310 | code | Listes d'exclusion des noms coûteuses (`verbes_conjugues`, `statuts`, `mots_voisins_neutres`, `mots_de_role`) : un homonyme écarté est signalé (principe 0) | P2-308 | fusionnée |
| P2-311 | mesure | Références de quatorze chiffres dans des textes logistiques synthétiques : coût d'un masquage des SIRET et TVA sans libellé, pour la décision du mainteneur ; rien corrigé | P2-307 | fusionnée |
| P2-312 | code | Avertissement « suivi d'une date » (P2-309) : ne plus signaler un candidat dont l'identifiant réel est déjà masqué en entier par une lecture voisine (10 en trop sur 4 800) | P2-309 | fusionnée |
| P2-313 | code | Signalement SIRET sans libellé (P2-307) : écarter les horodatages valides (−17 % de signalements sur le corpus de P2-311) | P2-311 | abandonnée |
| P2-314 | mesure | Avertissement des homonymes (P2-310) en texte tout en minuscules : 18,75 % des documents de la sonde de P2-240 ; options pour réduire le bruit sans rendre de silence ; rien corrigé | P2-310 | fusionnée |
| P2-315 | code | Homonymes en texte sans majuscule : 243 des 607 homonymes en clair des quatre listes ne sont pas signalés (chemins civilité et « le dossier de » qui exigent une majuscule, P2-314) | P2-314 | fusionnée |
| P2-316 | code | Les neuf listes d'exclusion des noms encore silencieuses (P2-308) : signaler les homonymes écartés, dans les mêmes conditions que P2-310 | P2-310 | bloquée |
| P2-317 | spec | Article de benchmark : section « Reproduire » rejouée commande par commande d'après `bench/README.md`, et phrase « transcriptions orales » nuancée ; texte prêt à reporter | — | fusionnée |
| P2-318 | code | Reprise de P2-316 (branche de #581) : ne pas signaler derrière un prénom en minuscules qui est un faux ami connu, ni derrière un nom déjà masqué ; neuf listes signalées sans dépasser 5 % d'un témoin propre | P2-315 | fusionnée |
| P2-319 | code | Écarts relevés par P2-317 : `bench/README.md` (parties A, B, C), `LIMITES.md` (nombres dictés à 0,0 %), note de `bench/COMPARATIF.md`, chemins absolus de `bench/ETAT.md` | P2-317 | fusionnée |
| P2-320 | code | Tableau de bord : suivre le bruit des avertissements d'homonymes par groupe de témoins (`bench/mesure_temoins_homonymes.sh` dans `etat.sh`) | P2-318 | fusionnée |
| P2-321 | spec | Politique unique des avertissements « à vérifier » : types, seuils de bruit, corpus de référence, coût mesuré, règle commune « avertir ou taire » | P2-318 | fusionnée |
| P2-322 | mesure | Civilité capitalisée devant un mot en minuscules (« Madame fait un malaise ») : homonymes en clair signalés ou non, par liste ; rien corrigé | P2-318 | fusionnée |
| P2-323 | code | SIRET (clé juste) et TVA (clé fausse) sans libellé : masqués comme `siren`, avertissement « à vérifier » conservé (décision du 27 novembre) | P2-311 | fusionnée |
| P2-324 | code | SIRET groupé recouvert par une adresse : 13 / 40 de la sonde gardent leurs neuf premiers chiffres en clair (signalés) ; le SIRET de clé juste l'emporte sur l'adresse qui le recouvre (décision du 27 novembre) | P2-323 | fusionnée |
| P2-325 | code | Civilité capitalisée devant un mot en minuscules : signaler les 7 mots pleins de P2-322 (`doit, fait, va, vient, demain, matin, soir`) ; les 67 mots-outils restent une limite écrite | P2-322 | fusionnée |
| P2-326 | mesure | Témoin sans donnée personnelle (480 documents) relu comme par un OCR (O/0, l/I/1, ligne vide, coupure à 60 colonnes, barres de tableau perdues, accents perdus) : masquages à tort, avertissements et refus par dégradation ; rien corrigé | — | fusionnée |
| P2-327 | spec | Routage on-device / cloud selon la sensibilité : entrées de la décision, options, comportement par défaut, API proposée sans code, questions numérotées pour le mainteneur | — | fusionnée |
| P2-328 | code | Mots génériques des établissements (P2-301) comparés sans accents et avec la confusion 1/l : les 6 masquages à tort de P2-326 → 0, coût mesuré (décision du 29 novembre, point 4) | P2-326 | fusionnée |
| P2-329 | code | Export AIPD : rendu par case du gabarit CNIL (Markdown et texte brut) et textes types, chacun avec « à valider par le responsable de traitement » (décision du 29 novembre, points 1 et 2) | P2-202 | fusionnée |
| P2-330 | mesure | Témoin abîmé de P2-326 : défauts d'OCR cumulés (deux et trois conditions à la fois) ; masquages à tort, avertissements et refus ; rien corrigé | P2-328 | fusionnée |
| P2-331 | code | « 1' » lu comme élision de « l' » devant une majuscule ou un sigle, dans le traitement du texte en casse de phrase : le masquage à tort de P2-330 (« 1'EHPAD le mardi ») → 0, coût mesuré (décision du 29 novembre au soir, point 14) | P2-330 | bloquée |
| P2-332 | mesure | Fuite silencieuse « l' + capitale » (#609) : corpus synthétique en casse de phrase avec noms en minuscules et élisions devant un sigle ou une capitale (l', d', 1', qu', jusqu') ; part des noms en clair sur main, sans avertissement ; rien corrigé | — | fusionnée |
| P2-333 | code | `casseDuTexte` : une capitale collée à une élision (« l'EHPAD », « d'IME ») ne fait plus basculer le texte en casse ordinaire ; 0 nom en clair sur le corpus de P2-332 ; défaut de P2-330 rejoué (graines 42 à 46) | P2-332 | fusionnée |
| P2-334 | mesure | Nom en minuscules et autre mot à capitale dans la même phrase (« à Hôpital », lieux, jours, mois, établissements écrits normalement) : part des noms en clair sans avertissement sur main, par forme ; rien corrigé | P2-332 | fusionnée |
| P2-335 | code | Piste A de P2-334 : jours, mois et titres (« Dr », « Dr. », « Mme », « M. ») neutres pour `casseDuTexte` ; 5 formes sur 8 fermées (0 nom en clair sur 600 documents), coût mesuré nul sur le prototype | P2-334 | fusionnée |
| P2-338 | code | Titres « Me », « Mgr », « Prof. » neutres pour la casse (décision du 30 novembre, point 19) ; limite « Mars »/« Mai » prénom écrite dans `LIMITES.md` (point 20) | P2-335 | fusionnée |
| P2-339 | code | Export AIPD : « avis d'un DPO attendu » remplacé par « à valider par le responsable de traitement » (décision du 30 novembre, point 21) | P2-329 | fusionnée |
| P2-336 | code | Casse de phrase : borner l'étendue d'un masquage d'établissement (« l'EHPAD le mardi », « depuis mars ») ; tests mis de côté par P2-331 rejoués (décision du 30 novembre, point 17) | P2-338 | fusionnée |
| P2-337 | code | Piste B de P2-334 : détecteur des noms en minuscules actif aussi en casse ordinaire ; communes et établissements à 0 nom en clair ; coût remesuré et écrit (décision du 30 novembre, point 18) | P2-336 | fusionnée |
| P2-341 | mesure | Carte de la précision d'Écluse : par corpus et par type d'entité, F1 strict et souple, masquages à tort, bornes trop larges ou trop courtes ; les 10 causes qui coûtent le plus, chiffrées ; rien corrigé (décision du 30 novembre, point 22) | — | fusionnée |
| P2-340 | mesure | Après la piste B : d'où vient la baisse de précision des noms (F1 strict, pathologies masquées à tort, dossiers) ; causes classées et chiffrées, corrections proposées avec leur gain attendu ; rien corrigé (décision du 30 novembre, point 22) | P2-337 | fusionnée |
| P2-344 | code | N1 : bornes des adresses — `adresse_prolongee` (389) et `adresse_tronquee` (345, fuites partielles) à 0 sur les corpus de base (décision du 30 novembre, point 23 ; Q27 tranchée par délégation, point 26) | — | fusionnée |
| P2-352 | code | **Fuite silencieuse sur `main`** : un nom qui finit sur une liaison avale le début d'un nom voisin (« 12000 LA CHAPELLE SUR Sophie Verdier » → « [ADRESSE_1] Verdier »). Test d'abord, garde comme celle de P2-351 (décision du 3 décembre, point 29) | P2-351 | fusionnée |
| P2-345 | code | Civilités « me », « mgr », « prof » dans le détecteur des noms en minuscules ; masquages à tort mesurés (décision du 30 novembre, point 25) | P2-337 | fusionnée |
| P2-343 | code | Civilité masquée avec le nom (« M. Julien Chevrier ») ; restauration exacte de la civilité d'origine ; `civilite_hors_mention` à 0 (décision du 30 novembre, point 24) | P2-345 | fusionnée |
| P2-342 | code | N1 : bornes des noms — `nom_prolonge` (850 : le nom emporte un verbe ou un mot voisin) à 0, sans rendre un nom silencieux ; F1 strict ≥ 99 % `etat_realiste`, ≥ 98 % `etat_adversarial` (décision du 30 novembre, point 23) | P2-343 | fusionnée |
| P2-346 | code | N2 : confusions SIREN / FINESS / véhicule (`siren_confondu`, 150) divisées par deux par le libellé et le voisinage ; le nombre reste masqué (décision du 30 novembre, point 23) | P2-342 | fusionnée |
| P2-347 | code | Règle de la carte de précision : les titres professionnels (Dr, Pr, Me, Mgr, Prof.) ne comptent plus comme `civilite_hors_mention` (décision du 3 décembre, point 27) | P2-343 | fusionnée |
| P2-348 | spec | Restauration exacte de la civilité : marqueur dans le jeton (option c), robustesse mesurée face à un LLM (décision du 3 décembre, point 27) | P2-343 | fusionnée |
| P2-349 | mesure | Verbes en minuscules après un prénom : coût réel du lexique optionnel (`ecluse_lexique`, 810 → 0 mesuré) comme chemin par défaut : licence, taille, temps, dépendance, effet sur le F1 (décision du 3 décembre, point 28) | P2-342 | fusionnée |
| P2-350 | code | Corpus adversarial : annotation des civilités alignée sur la décision du 30 novembre (65 annotations excluent la civilité, 118 l'incluent) ; générateur et corpus régénérés (décision du 3 décembre, point 28) | P2-343 | fusionnée |
| P2-351 | code | N1 : adresses tronquées restantes (116, dont 85 où le plafond tombe sur un mot de commune coupé par une faute de frappe) : réduire sans rendre une adresse moins couverte (décision du 3 décembre, point 28) | P2-344 | fusionnée |
| P2-353 | mesure | Corpus de civilité synthétique et transformations déterministes (spec P2-348 § 5.1 et § 5.2), sans changer le moteur : mesure du repli et du bruit (décision du 3 décembre, point 29) | P2-348 | fusionnée |
| P2-354 | mesure | Réponses de LLM à des jetons à suffixe (spec P2-348 § 5.3 et § 5.4) : le suffixe survit-il, y a-t-il une fuite ? Nécessite des appels à un LLM réel avec des données synthétiques (décision du 3 décembre, point 29) | P2-353 | humain |
| P2-355 | code | Corpus réaliste : annotation des titres professionnels (Dr, Pr, Me, Mgr, Prof.) alignée sur la décision du 30 novembre, comme P2-350 l'a fait pour les civilités ; le F1 strict de `etat_realiste` (83,7 %) mesure aujourd'hui la divergence d'annotation (décision du 3 décembre, point 29) | P2-350 | fusionnée |
| P2-356 | code | Garde de couverture : `bench/garde_couverture.sh <avant> <après>` rejoue les corpus sur deux révisions et dit, document par document, si l'une masque moins que l'autre ; code de sortie non nul si un document est moins masqué ou si un rejeu échoue (décision du 4 décembre, point 30) | — | fusionnée |
| P2-357 | mesure | Chevauchements qui écrasent : caractères d'une entité écartée à la résolution des chevauchements que plus aucune autre ne couvre, par paire de types et par corpus ; rien corrigé (décision du 4 décembre, point 30) | — | fusionnée |
| P2-358 | code | Tests de coût robustes à la charge : `expectCroissanceLineaire` ne casse plus sur une machine chargée, et détecte toujours une croissance quadratique (décision du 4 décembre, point 30) | — | fusionnée |
| P2-359 | mesure | Noms en capitales bornés par un mot grammatical (« ENTRE NOËL ET », « SAINT MARTIN DE ») : fréquence, caractères en trop ou en moins, correction proposée avec son gain ; rien corrigé (décision du 4 décembre, point 30) | — | fusionnée |
| P2-360 | mesure | Code postal seul devant une civilité ou un nom (« 75001 M. JEAN DUPONT » → « 75001 [NOM_1] ») et nom masqué comme adresse (« 75001 Madame Durand » → un seul jeton d'adresse) : fréquence par forme ; rien corrigé (décision du 4 décembre, point 30) | — | fusionnée |
| P2-361 | code | Fuite : courriel voisin d'une adresse finissant sur un mot de liaison (« 02494 BHUYS ET MORIN EN Brie.Duprat@exemple.fr » → « [ADRESSE_1].Duprat@exemple.fr » sur `main`) ; même garde que P2-352 étendue à tout candidat voisin écarté (décision du 4 décembre, point 32) | — | fusionnée |
| P2-362 | code | Fuite : candidat structurel écarté au chevauchement dont un morceau reste non couvert (« N° FINESS : 12 785 847 0 1250 jours » → « 12 [RPPS_1] jours ») ; mesure P2-357 (décision du 4 décembre, point 32) | — | fusionnée |
| P2-363 | code | Fuite : « code postal ⏎ commune » sur deux lignes non masqué (« 75001⏎Paris ») et code postal seul en clair devant une civilité ou un nom (« 75001 [NOM_1] ») ; mesure P2-360 (décision du 4 décembre, point 32) | P2-361 | fusionnée |
| P2-364 | mesure | Coût du rattachement de CEDEX : « 70000 VESOUL CEDEX » répété croît en ≈ n^1,4 (rapport 7,4 pour 4× plus de lignes, seuil 8) ; trouver la cause, rien corrigé (constat de P2-358, #657) | — | fusionnée |
| P2-365 | code | Reprendre #659 (P2-361) : la liaison lue dans le premier mot (« Bourg-en Bresse », « Villeneuve-la Garenne ») fait passer en clair le 2e mot de commune quand un courriel suit ; régression trouvée par la sonde, vérifiée par le pilote (décision du 4 décembre, point 34) | — | fusionnée |
| P2-366 | code | Resserrer P2-362 : le morceau d'un candidat écarté ne doit pas masquer un nombre ordinaire (« RPPS : 3.82.11.67.34.21 829 euros » → « [RPPS_2] euros ») ; et FINESS sans libellé encore à moitié en clair (« 93 [RPPS_1] ») (décision du 4 décembre, point 34) | — | fusionnée |
| P2-367 | code | Fuite : un nom qui l'emporte sur un courriel au chevauchement laisse le domaine en clair (« Chapelle-sur Marie.Garnier@exemple.fr » → « [NOM_1]@exemple.fr ») (décision du 4 décembre, point 34) | P2-366 | fusionnée |
| P2-368 | code | Faux positifs de P2-363 : un nombre de cinq chiffres seul sur sa ligne puis un mot à majuscule est masqué comme adresse (« Résultat :⏎12345⏎Patient Stable » → « [ADRESSE_1] » ; 13 témoins sur 28 de la sonde) (décision du 4 décembre, point 35) | P2-365 | abandonnée |
| P2-369 | code | Fuite : courriel dont la partie avant @ contient une lettre accentuée, coupé à l'accent (« léa.morel@exemple.fr » → « lé[EMAIL_1] », « LEFÈVRE.anne@… » → « LEFÈ[EMAIL_1] ») ; 188 cas sur 600 fuites relevées par la sonde (décision du 4 décembre, point 36) | — | abandonnée |
| P2-370 | mesure | Restaurations fausses par jeton de nom partagé (limite 5.3) : « Madame Duprat, … DUPRAT, Jean » restauré avec la mauvaise forme ; fréquence par forme et options de correction ; rien corrigé (décision du 4 décembre, point 36) | — | fusionnée |
| P2-371 | code | Reprendre #664 (P2-366) : « tête seulement » rouvre une fuite (« Finess : 03/09/2026 66 625 276 2 » → « [TELEPHONE_1] 625 276 2 », 44/400 FINESS libellés précédés d'une date) ; garder la queue sauf si suivie d'une unité (décision du 4 décembre, point 37) | — | fusionnée |
| P2-372 | code | Exception au lieu d'un refus : `Ecluse.redact` lève une `RangeError` sur « Ch. 829 508 521 899 50960 noté. » (`AdresseDetector._debutDepuisCodePostal`, `lastIndexOf` à -1) ; règle 4 (décision du 4 décembre, point 37) | — | fusionnée |
| P2-373 | code | Coût quadratique de `AdresseDetector._communeAuPlafond` (mesure P2-364 : 40 000 lignes en 122 s, ≈ n^1,9) et des cinq autres `lastIndexOf('\n')` / `indexOf('\n')` non bornés du même fichier (décision du 4 décembre, point 37) | — | fusionnée |
| P2-374 | code | Reprendre #665 (P2-367) : le fragment de nom rogné autour d'un courriel prend le jeton d'un nom plus long et la restauration est fausse (« Paul Paul.Martin@exemple.fr ; Paul Martin viendra. » restauré « Paul Martin Paul.Martin@… ») ; « Mme » seul masqué comme nom (décision du 4 décembre, point 38) | P2-371 | fusionnée |
| P2-375 | code | Reprendre #669 (P2-368) : exiger une annonce d'adresse sur la ligne d'avant rouvre 17 fuites de commune (« Adresse :⏎⏎25290⏎Montfaucon », « Domicile :⏎25290⏎Montfaucon ») et crée 11 faux positifs ; inverser : masquer comme `main`, ne refuser que si la « commune » est un mot courant connu (décision du 4 décembre, point 39) | P2-386 | abandonnée |
| P2-376 | code | Reprendre #671 (P2-369) : la partie locale accentuée est juste, mais le chevauchement nom/courriel sacrifie l'un des deux (148 régressions, 14 restaurations fausses : « Pr LEFÈVRE Hélène@exemple.fr » → « Pr LEFÈVRE [EMAIL_1] ») (décision du 4 décembre, point 39) | P2-374 | abandonnée |
| P2-377 | code | Fuite : « NOM, Prénom » en capitales suivi d'une phrase qui continue laisse le patronyme en clair (« VERDIER, Sophie est suivie par… » → « VERDIER, [NOM_1] est suivie… » ; « Reçu DUPRAT, Marc ce matin. ») ; trouvé par B dans P2-370 et par la sonde sur #664 (nom seul en capitales) (décision du 4 décembre, point 40) | — | fusionnée |
| P2-378 | code | Patronyme écrit comme une civilité derrière « Monsieur » / « Madame » laissé en clair devant un courriel depuis #665 (« Monsieur Me Paul.Me@exemple.fr » → « Monsieur Me [EMAIL_1] » ; 17 cas de la sonde : Me, Mr, Pr, Dr, Mme, Mlle) (décision du 5 décembre, point 42) | — | fusionnée |
| P2-379 | code | Faux positifs de P2-377 : un mot en capitales devant « , Prénom » est masqué comme patronyme quand c'est un mot du soin, un sigle, un médicament ou un code à chiffres (« SAVS, Marc… », « Chambre B12, Marc… » → « Chambre [NOM_1], [NOM_2]… ») ; 40 témoins sur 68 au 3e rapport de la sonde sur #677 (décision du 5 décembre, point 44) | — | abandonnée |
| P2-380 | spec | Courriel à partie locale accentuée : concevoir une détection qui ne coupe plus à l'accent sans rien faire perdre aux voisins (adresse, établissement, IBAN, secret, date), après l'abandon de P2-376 (décision 45) ; aucun code de production | — | fusionnée |
| P2-381 | mesure | Identifiants groupés précédés d'un nombre ou d'une date : FINESS 3-3-3, RPPS 1-2-2-2-2-2 ou pointé, NIR, laissés en clair en tout ou partie (173 identifiants entièrement en clair sur 2 110 phrases au 2e rapport de la sonde sur #664) ; mesurer par famille sur `Ecluse.redact`, rien corriger (décision 46) | — | fusionnée |
| P2-382 | mesure | Code postal et commune en clair sous une ligne de nom ou d'établissement sans annonce (« Mme Durand⏎25290⏎Montfaucon », « EHPAD Les Tilleuls⏎25290⏎Montfaucon », « BP 42⏎… », « Né le …⏎… ») : 27 fuites anciennes relevées par la sonde sur #669 ; mesurer sur `Ecluse.redact`, rien corriger (décision 46) | — | fusionnée |
| P2-383 | code | FINESS groupé 3-3-3 précédé d'un nombre ou d'une date laissé en clair (92,6 % de fuite au corpus de P2-381, « FINESS 03/09/2026 031 051 832 ») ; et chiffres restants d'un FINESS 2-3-3-1 après une date (décision du 5 décembre, point 47) | P2-381 | fusionnée |
| P2-384 | code | RPPS groupé 1-2-2-2-2-2, espacé (37,9 %) ou pointé (47,6 %), précédé d'un nombre ou d'une date laissé en clair en tout ou partie (corpus de P2-381) ; et chiffres restants d'un RPPS 5-5-1 après une date (décision du 5 décembre, point 47) | P2-383 | fusionnée |
| P2-385 | code | Code postal et commune en clair sous une ligne de nom, d'établissement, de BP, de complément ou de date (261/640 au corpus de P2-382) : règle de forme sur les deux lignes, sans liste de libellés, témoin à 10 % au plus (décision du 5 décembre, point 47) | P2-382 | abandonnée |
| P2-386 | code | Reprendre P2-385 avec une table de toutes les communes par département (générée depuis `ecluse_reference`) : masquer « code postal seul⏎commune » quand la commune appartient au département du code postal, quelle que soit la ligne d'avant (décision du 5 décembre, point 48) | P2-385 | fusionnée |
| P2-387 | mesure | « BP 42⏎25000⏎Besançon » et « Né le …⏎25000⏎Besançon » : `AdresseDetector.detect` trouve l'adresse mais `Ecluse.redact` la laisse en clair (40/40 par famille, spec P2-385-bloque) ; localiser l'étape qui la perd, rien corriger (décision du 5 décembre, point 48) | — | fusionnée |
| P2-388 | mesure | Mise à jour Dependabot #633 (pdf_document, pdf_cos, pdf_graphics 10 → 16) : changelog, code natif ou téléchargement au build (règle FFI), texte extrait identique sur les PDF de test ; fusion seulement si tout est identique (décision du 5 décembre, point 50) | — | fusionnée |
| P2-389 | code | Test de coût instable `cout_helper_test.dart` (« un à-coup de charge isolé… ») : deux échecs isolés en CI sur des PR sans code (#678, `ecluse_ingest` ; #691, `ecluse_core`), verts à la relance ; le rendre robuste sans affaiblir la détection d'un coût non linéaire (décision du 5 décembre, point 50) | — | fusionnée |
| P2-390 | code | Faux positifs de P2-383 (#692) : un montant ou un numéro groupé pris pour un FINESS (« Facture : 1 234 567 890 124 euros. » → « 1 234 [FINESS_1] euros », « 0 800 850 547 ») ; rapport de la sonde sur #692 (décision du 5 décembre, point 51) | P2-383 | abandonnée |
| P2-391 | code | Faux positifs de P2-386 (#696) : commune homonyme d'un mot courant sous un nombre du bon département (« Total 3⏎37000⏎Tours », « ⏎84100⏎Orange », 62 cas) et grande commune après un nombre sans contrôle du département (« RIB 30006 00001⏎Paris ») ; 109 communes à « œ » absentes de la table (décision du 5 décembre, point 51) | P2-386 | fusionnée |
| P2-392 | code | Brancher dans `bench/etat.sh` et `bench/etat_attendu.py` les corpus de P2-381 (identifiants groupés) et P2-382 (code postal sous une ligne) : les gains de #692 et #696 ne sont suivis par aucune ligne du tableau de bord (décision du 5 décembre, point 52) | P2-386 | fusionnée |
| P2-393 | mesure | « NOM, Prénom » : variantes en clair sur `main` relevées par la sonde sur #684 (espace insécable avant la virgule, homoglyphe cyrillique, particules « DE LA » / « DU », nom à chiffre, mot de lieu + nom) (décision du 5 décembre, point 56) | — | fusionnée |
| P2-394 | mesure | Restauration fausse quand un même patronyme revient sous deux formes (« VERDIER, Sophie est suivie. Mme VERDIER sortira. ») : mesure sur `Ecluse.restore` (décision du 5 décembre, point 56) | — | fusionnée |
| P2-395 | mesure | FINESS groupé laissé en partie en clair après une date (2-3-3-1 : 21/840 ; 3-3-3 : 5/840, ligne de #706) : quels chiffres restent et pourquoi (décision du 5 décembre, point 56) | — | fusionnée |
| P2-396 | code | « Cedex » après une grande commune : « BP 42 75001⏎Paris Cedex » laisse la commune en clair (30/30 au rejeu de l'agent B sur #702, identique sur `main`) (décision du 5 décembre, point 57) | — | fusionnée |
| P2-397 | code | Reste d'un FINESS écarté par une lecture qui commence par une date (26/8 400 en partie en clair, mesure P2-395) : le rendre masqué au résolveur (décision du 5 décembre, point 58) | P2-395 | fusionnée |
| P2-398 | code | « NOM, Prénom » avec une espace (ordinaire, insécable, fine) avant la virgule laissé en clair (37/40, mesure P2-393) : normaliser les espaces avant lecture, positions d'origine gardées (décision du 5 décembre, point 58) | P2-393 | fusionnée |
| P2-399 | spec | Format de jeton « même numéro + variante » (`[NOM_1]` / `[NOM_1.2]`) pour restaurer exactement un patronyme écrit de plusieurs façons (mesure P2-394) : effets sur l'aperçu, le journal d'audit, l'export AIPD et la restauration d'une variante inconnue (décision du 5 décembre, point 59, arbitrage du mainteneur) | P2-394 | fusionnée |
| P2-400 | code | Mettre en œuvre le format de jeton de la spec P2-399 dans `identites_de_noms.dart` et la restauration (décision du 5 décembre, point 59) | P2-399 | fusionnée |
| P2-401 | code | « NOM, Prénom » suivi d'un verbe lu en une seule entité (tâche B de `agent/specs/P2-394.md`) : évite que « MAS » seul fusionne avec « Claire MAS » (décision du 5 décembre, point 59) | P2-398 | fusionnée |
| P2-402 | code | Reste d'un identifiant après une date écrite autrement : date séparée par des espaces (« 08 05 1995 »), année sur deux chiffres (« 08.11.94 ») ; et reste d'un vrai téléphone après une date (« Vu le 05/01/1999⏎04 54 56 28 41 ») — fuites anciennes, sonde sur #719 (décision du 5 décembre, point 61) | P2-397 | fusionnée |
| P2-403 | code | FINESS groupé 3-3-3 suivi d'un groupe de 3 ou 5 chiffres (« 137 535 563 25000 », « 400 206 793 150 euros ») : premier groupe ou FINESS entier en clair (≈ 29 cas) — fuite ancienne, sonde sur #719 (décision du 5 décembre, point 61) | P2-402 | fusionnée |
| P2-404 | code | Reste d'un vrai téléphone après une date (« Vu le 05/01/1999⏎04 54 56 28 41 150 euros » : seule la fenêtre « date + 04 » est lue, le reste du numéro part en clair) : produire la lecture du vrai numéro au détecteur de téléphone (partie bloquée de P2-402, décision du 5 décembre, point 62) | P2-402 | fusionnée |
| P2-405 | mesure | Variantes de « Cedex » encore en clair après P2-396 (« Cédex », minuscules, « Paris-Cedex », arrondissement écrit, ligne vide, nom ou téléphone sur la même ligne) : taux par variante (sonde sur #722, décision du 5 décembre, point 62) | P2-396 | fusionnée |
| P2-406 | mesure | Prénom laissé en clair devant un patronyme masqué (« Albane [NOM_1] », « QUERLIN, Albane » tout en clair) : taux par forme (sonde sur #725, décision du 5 décembre, point 62) | — | fusionnée |
| P2-407 | code | Code postal et commune en clair sous une ligne de nom ou d'établissement sans « : » ni chiffre (« Mme Durand⏎25290⏎Montfaucon », « Hospitalisé à la Clinique Les Acacias⏎25290⏎Montfaucon ») — fuite ancienne relevée par l'agent A sur #728 ; vérifier d'abord l'écart avec la mesure P2-382 (décision du 5 décembre, point 63) | — | fusionnée |
| P2-408 | mesure | Restaurations fausses résiduelles après P2-400 sur le corpus de voisins de #728 (62 / 6 000 sur `main` le 5 décembre ; « Hugo Roux » et « Famille Roux ») : chiffrer ce qui reste et localiser l'étape (décision du 5 décembre, point 63) | P2-400 | fusionnée |
| P2-409 | code | « Commune Cedex » et variantes d'écriture de « Cedex » en fin de bloc postal (tâches A et B de `agent/specs/P2-405.md` : 24/60 et 315 documents en clair) (décision du 6 décembre, point 64) | P2-407 | fusionnée |
| P2-410 | code | Numéro après « Cédex » / « Cedex 123 », ligne vide entre code postal et commune, « Cedex » après un arrondissement écrit (tâches C et D de `agent/specs/P2-405.md` : 120 + 159 documents) (décision du 6 décembre, point 64) | P2-409 | remplacée par P2-1232 |
| P2-411 | code | Prénoms d'une liste devant un patronyme masqué (« Albane, Joris et Maëlle Querlin », tâche A de `agent/specs/P2-406.md` : 51/144 et 32/96 prénoms en clair) (décision du 6 décembre, point 64) | P2-401 | fusionnée |
| P2-412 | code | Prénom en clair devant un patronyme masqué par répétition (« Albane Querlin … puis Mme Querlin », tâche B de `agent/specs/P2-406.md` : 16/48) (décision du 6 décembre, point 64) | P2-398 | abandonnée (décision 304) |
| P2-413 | mesure | Activer `prenomsInsee` par défaut : effet sur le tableau de bord complet (fuites, faux positifs, témoins) pour la décision C de `agent/specs/P2-406.md`, à trancher par le mainteneur (décision du 6 décembre, point 64) | — | fusionnée |
| P2-414 | code | Téléphone après une date encore en partie en clair : date à espaces insécables (« Vu le 08⍽03⍽2006⏎04 54 56 28 41 »), numéro à tirets (« 03-11-08-25-55 »), groupes 4-3-3 (« 0311 082 555 ») — note 2 de la sonde sur #733 (décision du 6 décembre, point 65) | P2-404 | fusionnée |
| P2-415 | code | Exclusions de paires pour `prenomsInsee` (« Paris Cedex », « Patient Stable » : 10 faux positifs sur 25 détections nouvelles en prose, mesure P2-413) et tableau de bord de prose, préalable à toute activation par défaut (décision du 6 décembre, point 66) | P2-398 | fusionnée |
| P2-416 | code | Coréférence : « MAS » seul (de « MAS, Pierre ») encore relié à « Claire MAS » comme une variante de la même personne (`[NOM_1]` / `[NOM_1.2]`) ; partie de P2-401 non traitée (décision du 6 décembre, point 68 ; reprise après P2-426 et P2-427, points 75 et 76) | P2-427 | à faire |
| P2-417 | spec | Démo pour rendez-vous : parcours de bout en bout montrable en 5 minutes dans `ecluse_demo` (aperçu en option, `prenomsInsee` actif, mode répétition sans clé d'API, documents d'exemple synthétiques, export de la session) (décision du 6 décembre, point 69) | — | fusionnée |
| P2-418 | code | Démo pour rendez-vous : mise en œuvre de la spec P2-417 (décision du 6 décembre, point 69) | P2-417 | fusionnée |
| P2-419 | humain | Déposer dans le dépôt le modèle public d'AIPD de la CNIL, après vérification de sa licence ; sinon, noter la référence (décision du 6 décembre, point 69 ; référence seule dans `agent/specs/P2-419-reference-cnil.md`, choix du mainteneur le 8 décembre) | — | fusionnée |
| P2-420 | spec | Export AIPD : aligner `aipd_rendu.dart` sur les rubriques du modèle CNIL déposé (P2-419), en gardant « matière première, pas un registre » et les mentions d'honnêteté (décision du 6 décembre, point 69) | P2-419 | fusionnée |
| P2-421 | spec | Rapport DPO : page HTML générée localement, sans réseau, à partir du journal d'audit (textes traités, types masqués et quantités, refus et motifs, limites connues), aucune valeur (décision du 6 décembre, point 69) | — | fusionnée |
| P2-422 | code | Rapport DPO : mise en œuvre de la spec P2-421 (décision du 6 décembre, point 69) | P2-421 | fusionnée |
| P2-423 | code | Journal d'audit : champs libres et numériques bornés dans l'export AIPD et le rapport DPO (moteur, types, horodatage, valeur des comptes) (décision du 6 décembre, point 72) | P2-422 | fusionnée |
| P2-424 | mesure | Prénom + patronyme sans civilité laissé en clair (« ref Prénom Nom », nom en capitales après un courriel, nom entre balises HTML), avec et sans `prenomsInsee` (décision du 6 décembre, point 72) | — | fusionnée |
| P2-425 | code | Secret : clé d'API au format `sk-ant-…` non reconnue (un téléphone détecté au milieu) ; tâche de détection, attend la fin de P2-416 (décision du 6 décembre, point 72 ; dépendance levée, point 74) | P2-422 | fusionnée |
| P2-426 | mesure | Corpus P2-394 étendu aux formes attaquées par la sonde sur #758 (énumérations de patronymes, « Mme NOM », mention coupée par un sigle, prénom sans accent, prénom composé ou en capitales), avec mesure de `main` et de la tête de #758 (décision du 7 décembre, point 75) | — | fusionnée |
| P2-427 | code | Patronyme en clair sur `main` : énumération de patronymes (« MAS, DUPONT sont venus »), mention coupée par un sigle ou une particule en capitales (« Mme Claire MAS », « Claire DE FABRE », « LE GALL »), prénom composé ; mesuré par P2-426 (décision du 7 décembre, point 76 ; #769 fermée et redécoupée en P2-438 à P2-440, points 77 et 78) | P2-426 | abandonnée |
| P2-428 | code | Secret collé à un caractère : un chiffre ou une lettre devant `sk-ant-`, un nom collé derrière `ghp_`, `AKIA`, `sk-`, `AIza` fait échouer la garde et la clé part en entier en clair (sonde, 2e passage sur #764) ; tâche de détection, après P2-427 (décision du 7 décembre, point 76) | P2-427 | à faire |
| P2-438 | code | Patronymes en clair, partie 1 : énumération derrière un patronyme établi (« MAS, DUPONT et COSTA sont venus ») ; une seule règle (décision du 7 décembre, point 77) | P2-426 | fusionnée |
| P2-439 | code | Patronymes en clair, partie 2 : sigle porté comme patronyme derrière un prénom (« Mme Claire MAS ») ; une seule règle, après P2-438 (point 77) | P2-438 | fusionnée |
| P2-440 | code | Patronymes en clair, partie 3 : particule en capitales (« Claire DE FABRE », « LE GALL Claire »), première et seconde mention ; une seule règle, après P2-439 (point 77) | P2-439 | fusionnée |
| P2-441 | code | Export AIPD : rubriques CNIL, mention de la décision 73 en constante unique, reformulations prudentes (mise en œuvre de la spec P2-420, décision du 8 décembre, point 80) | P2-420 | fusionnée |
| P2-442 | code | Sas : contrôle d'hôte contournable par `X-Forwarded-Host` (DNS rebinding) ; `/v1/restore` peut rendre en clair les valeurs d'une session (sonde sur #784, 8 décembre ; décision 81) | — | fusionnée |
| P2-443 | spec | Bilan des chantiers 🟡 et ⚪ des phases 2 et 3 de `ROADMAP.md` confronté au code de `main` : ce qui est livré, ce qui manque pour passer au vert, découpage en tâches d'une règle ou d'une brique chacune, et ce qui exige l'avis du mainteneur (dépendance native, nouveau langage, périmètre) (décision 82) | — | fusionnée |
| P2-444 | mesure | Ce que le rapport de risque voit et ne voit pas sur les exemples médico-sociaux de la démo (T1 de `agent/specs/P2-443.md`) (décision 83) | — | fusionnée |
| P2-445 | code | Date de naissance → année ou tranche d'âge, sur demande de l'application, date de référence injectée (T2 de `agent/specs/P2-443.md`) (décision 83) | — | fusionnée |
| P2-446 | code | Journal d'audit des généralisations appliquées : dimension et palier, jamais la valeur (T3 de `agent/specs/P2-443.md`) (décision 83) | P2-445 | fusionnée |
| P2-447 | code | Population d'une région : somme des départements pour les 14 régions complètes, refus motivé pour 06, 11, 84, 93 (T4 de `agent/specs/P2-443.md`) (décision 83) | — | fusionnée |
| P2-448 | code | Palier « région » dans l'échelle du lieu, relu au même palier, mesuré (T5 de `agent/specs/P2-443.md`) (décision 83) | P2-447 | fusionnée |
| P2-449 | code | Sas : deux en-têtes `Host` (l'étranger en premier) acceptés ; refuser tout `Host` multiple (sonde sur #788, cas 28, fuite ancienne) (décision 83) | P2-442 | bloquée |
| P2-450 | code | Civilité abrégée absorbée par une adresse ou un établissement : « 12 rue du M. Paul MAS » laisse « Paul MAS » en clair (proposition de B, compte rendu sur #777) ; une seule règle (décision 83) | P2-440 | fusionnée |
| P2-451 | code | Coût quadratique de `casse.dart` (ligne 123 : `hasMatch(text.substring(m.end))` à chaque titre ; « Mme et » répété : `Ecluse.redact` 83 s à 512 Kio) → `matchAsPrefix` ; mesure P2-435 (décision 84) | — | fusionnée |
| P2-452 | code | Coût superlinéaire de `NameDetector` sur le sigle porté comme patronyme introduit par P2-439 (« Mme Claire MAS » répété : 32 s à 1 Mio ; lignes 1894, 976, 1968) ; mesure P2-435 (décision 84) | P2-440 | fusionnée |
| P2-453 | code | `RangeError` dans `adresse_detector.dart` (ligne 1154, `codeUnitAt(cp - 2)`) sur un code postal précédé de `\r` seul en tête de texte ; la démo laisse passer l'exception jusqu'à `shelf_io` ; mesure P2-435 (décision 84) | — | fusionnée |
| P2-454 | code | Établissements du soin et du médico-social absents : ajouter les sigles sans sens courant (HAD, SAVS, SAMSAH, CMP, CMPP, CAMSP, USLD, SMR, SSR, CATTP, PASA, UHR, SPASAD, SAAD, CSAPA, CHRS, MECS, IEM, EEAP) avec témoins ; « Hôpital de jour <commune> » ; mesure P2-437 : 432/432 phrases en clair (décision 84) | P2-450 | fusionnée |
| P2-455 | code | PDF, suites de P2-430 (sonde sur #797) : `/Contents` qui répète le même flux compté une fois mais concaténé N fois ; `CCITTFaxDecode` non borné (taille décodée non estimée) ; seuil LZW de 8 Kio bruts qui refuse un PDF de texte ordinaire ; ressources partagées comptées pour chaque page (décision 84) | P2-430 | fusionnée |
| P2-456 | code | Mot capitalisé collé derrière un patronyme à particule laissé en clair (« Claire LE FORT Dupont », « VAN DER BERG Dubois »), identique sur main ; proposition de B (#793) ; une règle (décision 85) | P2-440 | fusionnée |
| P2-457 | code | Patronyme homonyme d'un mot de `_lieuxEtServicesApresParticule` laissé en clair sur main (« DES ROSIERS Julien », « DU VAL Sophie ») ; proposition de B (#793) ; une règle (décision 85) | P2-440 | fusionnée |
| P2-458 | code | Commune suivie de son code postal sans voie laissée en clair (« né le … à Dole (39100) ») ; constat de A sur #795 ; une règle (décision 85) | — | fusionnée |
| P2-459 | code | PDF : prédicteur TIFF dans un flux `/ToUnicode` qui boucle sans fin (cas P1 de la sonde sur #803, fuite ancienne hors de la mesure P2-455) (décision 86) | — | fusionnée |
| P2-460 | code | PDF : paramètre de filtre non pris en charge (11 prédicteurs hors norme, /Colors, /BitsPerComponent, /Columns) refusé sous le motif inexact `plafond_taille` ; motif fixe dédié (sonde sur #803) (décision 86) | — | fusionnée |
| P2-461 | code | Coût quadratique du contrôle des occurrences de jetons de date (P2-445) : 1 000 dates sur 1 Mio → 74 s pour proposer, 49 s pour appliquer (sonde sur #795, 3e passage) (décision 86) | — | fusionnée |
| P2-462 | code | Sigle d'établissement (P2-454) : fuites anciennes — guillemets français avec espaces insécables, espace insécable après le sigle, sigle derrière un mot capitalisé (« Au », « Le », « Rendez-vous ») ; sonde sur #813 ; une règle (décision 87) | P2-454 | fusionnée |
| P2-463 | code | Sigle d'établissement (P2-454) : 30 faux positifs nouveaux (qualificatif ou jour capitalisé après le sigle absorbé comme lieu) ; sonde sur #813 ; ne rien démasquer de ce que main masquait (décision 87) | P2-454 | fusionnée |
| P2-464 | code | PDF : au-delà de 4 096 tables /ToUnicode distinctes, une table partagée est de nouveau redécodée à chaque page (C4096, sonde sur #808 ; refus explicite d'un PDF valide) ; cache borné par octets plutôt que par nombre (décision 87) | P2-459 | fusionnée |
| P2-465 | code | PDF : prédicteur TIFF (P1) dans les flux de police décodés hors mesure : `/FontFile`, `/FontFile2`, `/FontFile3`, `/CIDToGIDMap` (cas H12 à H15, sonde sur #808) ; fiche de l'agent C acceptée par le mainteneur (décision 88) | P2-464 | fusionnée |
| P2-466 | code | PDF : P1 hors de la marche des ressources mesurées : motifs de pavage, `/CharProcs` Type3 ; refus avec motif au-delà de 8 niveaux de formulaires (cas H05b, H07, H09, H11, sonde sur #808) ; choix du mainteneur (décision 88) | P2-465 | fusionnée |
| P2-467 | code | Faux positifs de P2-456 : étiquettes de formulaire, mots d'usage et communes masqués comme NOM derrière un patronyme à particule en capitales (73 faux positifs, sonde sur #814) ; fiche S1 de la sonde acceptée par le mainteneur (décision 88) | P2-456, P2-468 | fusionnée |
| P2-468 | code | Corpus de la garde pour le mot derrière un patronyme à particule (générateur à graine fixe, `bench/` seulement) ; fiche S2 de la sonde acceptée par le mainteneur (décision 88) | P2-456 | fusionnée |
| P2-469 | code | Balayage des formes tolérées du jeton de date versionné (test seulement, sans `lib/`) ; fiche 1 de l'agent A acceptée par le mainteneur (décision 88) | P2-461 | fusionnée |
| P2-470 | mesure | Dates sans indice de naissance restées en clair : taux par type de contexte, chemin `Ecluse.redact` ; fiche 2 de l'agent A acceptée par le mainteneur (décision 88) | — | fusionnée |
| P2-471 | code | Rapport de risque : signaler les fonctions du médico-social (liste fermée : moniteur d'atelier, éducateur spécialisé, référent éducatif, AES/AMP, mandataire judiciaire, tuteur, curateur…) et la mention d'une mesure de protection comme indices identifiants, sans calcul de rareté ; constat P2-444, arbitrage du mainteneur (décision 89) | P2-469, P2-470 | fusionnée |
| P2-472 | code | `ROADMAP.md` aligné sur le code (écarts E1 à E10 de la spec P2-443), dont la promesse « aucun recoupement possible » entre dossiers ; vert = critère écrit rempli, limite restante documentée dans la puce ; arbitrage du mainteneur (décision 89) | P2-471 | fusionnée |
| P2-473 | code | `LIMITES.md` : la colonne « Date » nue d'un tableau reste en clair (dates d'événements, cohérent avec P2-07 n° 7), avec le risque des petites structures ; option de masquage seulement si un client la demande ; arbitrage du mainteneur (décision 90) | P2-472 | fusionnée |
| P2-474 | code | Date de naissance implicite « date + âge » sans mot de naissance (« Le 14/03/1958, 68 ans ») : 75 % en clair (mesure P2-470) ; masquer la date quand un âge cohérent avec elle la suit ou la précède dans la même phrase ; révise le choix de périmètre P2-34 (LIMITES § 5.2.5) ; arbitrage du mainteneur (décision 90) | P2-470 | fusionnée |
| P2-475 | code | `Ecluse.redact` reçoit une date de référence optionnelle (`dateDeReference`) transmise au détecteur de dates de naissance ; l'application (démo, sas) la fournit à sa frontière, le cœur n'appelle jamais l'horloge ; branche P2-474 sur le chemin par défaut des applications (question de l'agent C sur #832) (décision 91) | P2-474 | fusionnée |
| P2-476 | mesure | Rappel et faux signalements des indices médico-sociaux de P2-471 (corpus synthétique de 200 textes, fonctions de la liste, hors liste, « tuteur de stage »), chemin `Ecluse.redact(riskReference: …)` ; proposition de A (décision 91) | P2-471 | fusionnée |
| P2-477 | mesure | Fonction absorbée dans le jeton de nom (« L'AMP Sophie Brunet » → `[NOM_1]`) : le rapport de risque ne la voit plus ; part des documents concernés ; proposition de A (décision 91) | P2-471 | fusionnée |
| P2-478 | mesure | Établissements médico-sociaux nommés sans sigle (« foyer Les Tilleuls », « clinique des Cerisiers ») laissés en clair, par type de structure ; proposition de A (décision 91) | — | fusionnée |
| P2-479 | mesure | Colonne « Date » nue par le chemin tableau d'`ecluse_ingest` (CSV, DOCX à tableau), comparée au texte brut de P2-470 ; proposition de A (décision 91) | P2-473 | fusionnée |
| P2-480 | mesure | T6 de `agent/specs/P2-443.md` : part des documents à plusieurs personnes rendus « non évaluables » par le rapport de risque, deux pistes chiffrées ; proposition de A (décision 91) | — | fusionnée |
| P2-481 | code | Indices médico-sociaux : trait d'union (« moniteur-éducateur ») et exclusion des faux signalements (« tuteur de stage », « tutelle » d'une institution, sans toucher « sous tutelle ») ; mesure P2-476 (décision 92) | P2-476 | fusionnée |
| P2-482 | code | Établissements médico-sociaux nommés avec le type en minuscules (« le foyer Les Tilleuls ») et formes longues MAS / ESAT ; dédoublonner les listes copiées entre #824, #826 et #828 ; mesure P2-478 (décision 92) | P2-478, P2-462, P2-463, P2-467 | fusionnée |
| P2-483 | code | Sigle de fonction en capitales après « l' » absorbé dans le jeton de nom (« L'AMP Sophie Brunet ») : le sigle sort de l'empan du nom, le nom reste masqué ; mesure P2-477 (décision 92) | P2-477, P2-467 | fusionnée |
| P2-484 | code | PDF : sur-refus de P2-466 (police Type3 sans `/Resources`, 9 refus sur 22 ; page plate refusée dès 9 polices Type3) ; une Type3 sans ressources ne compte pas comme un niveau d'imbrication (décision 92) | P2-466 | remplacée par P2-1233 |
| P2-485 | code | Corpus de garde « sigle du soin + mot » (`bench/`) : la garde de couverture ne voit pas « CMP Mars », « CMP Lundi » ; proposition de B (décision 92) | P2-463 | fusionnée |
| P2-486 | code | Garde de couverture : option qui liste tous les identifiants de documents moins ou plus masqués (comptes et identifiants seulement, jamais le texte) ; proposition de B (décision 93) | — | fusionnée |
| P2-487 | code | Espace insécable après un mot-clé d'établissement hors voie (« Foyer⍽Les Tilleuls », « Clinique⍽Pasteur » en clair) ; garde `_commenceDansUneVoie` de #824 ; proposition de B (décision 93) | P2-462 | fusionnée |
| P2-488 | code | Règle « date + âge » SUR OPTION dans la démo et le sas (désactivée par défaut, case visible « masquer les dates de naissance déduites d'un âge »), ligne dans `LIMITES.md` ; s'applique à #846 (décision 94) | P2-475 | fusionnée |
| P2-489 | code | Nom à particule multiple coupé derrière une civilité ou un libellé (« Mme Anne VAN DER BERG » → `[NOM_1] BERG` sur main) ; proposition de B (décision 94) | P2-467 | fusionnée |
| P2-490 | mesure | Régénérer `bench/ETAT.md` sur `main` (7 écarts anciens relevés par A, B et la sonde : collisions 670 → 630 jetons, écritures hors référentiel…), sans aucun changement de `lib/` ; délégué par le pilote (décision 94) | — | fusionnée |
| P2-491 | doc | `LIMITES.md` à jour des fusions du 9 et 10 décembre (#823, #828, #832, #834, #824, #826, #846, mesures P2-476 à P2-480) : chaque limite mesurée, chemin `Ecluse.redact`, sans promesse nouvelle (décision 95) | P2-462, P2-467, P2-475 | fusionnée |
| P2-492 | mesure | Audit des voies de fuite (skill revue-fuites) sur le code fusionné les 9 et 10 décembre : `ecluse.dart` (union additive de #824), date de référence de la démo et du sas (#846), ingestion PDF (#834) ; aucune correction, fiches proposées (décision 95) | P2-475 | fusionnée |
| P2-493 | doc | `LIMITES.md` : une entrée du journal d'audit ne dit pas si l'option « date + âge » était active (`descriptionMoteur` identique) ; observation O1 de P2-492 (décision 96) | P2-475 | fusionnée |
| P2-494 | mesure | Naissances implicites en clair avec et sans l'option « date + âge », par le chemin de la démo et du sas (mesure P2-470 rejouée), et faux positifs par famille avec l'option (décision 96) | P2-475 | fusionnée |
| P2-495 | mesure | Faux positifs restants après #824 et #826, par famille (étiquettes de formulaire suivies de leur donnée, mots d'usage, qualificatifs, jours et saisons) sur un corpus synthétique fixe : liste ordonnée par fréquence pour les fiches suivantes (décision 96) | P2-462, P2-467 | fusionnée |
| P2-496 | doc | `ROADMAP.md` : statuts 🟢/🟡 réalignés sur les fusions du 9 et 10 décembre (rapport de risque médico-social, date de référence sur option, refus PDF) sans promesse nouvelle (décision 96) | P2-475, P2-481 | fusionnée |
| P2-497 | doc | `LIMITES.md` § 4 : perte ancienne de texte dans les PDF à polices Type3 sans `/Resources` qui citent d'autres ressources (constat des sondes de #834 et #845, PR fermée) (décision 96) | — | fusionnée |
| P2-498 | code | PDF : refus explicite de toute police Type3 dont un glyphe cite une autre ressource (police, formulaire, motif) ; règle qui ne fait qu'AJOUTER des refus, jamais en retirer ; témoins des sondes de #845 (décision 96) | — | fusionnée |
| P2-499 | mesure | Recherche de boucles sans fin, d'arrêts mémoire et de temps > 2 s dans l'ingestion PDF de `main` (PDF synthétiques générés, graine fixe, polices Type3 imbriquées, `Tf` dans un glyphe) ; aucune correction (décision 96) | — | fusionnée |
| P2-500 | mesure | Audit des voies de fuite du mod TypeScript `ecluse-sas` (messages, console, réseau, stockage), non relu par P2-492 ; aucune correction, une fiche par fuite (décision 96) | — | fusionnée |
| P2-501 | code | PDF : borner les flux de couleur, de dégradé et de masque souple dans la marche des ressources (32 PDF de 0,9 à 1,6 Ko bouclent sans fin sur `main`, P2-499) ; refus explicite avec motif (décision 97) | P2-499 | fusionnée |
| P2-502 | code | PDF : borner le nombre d'exécutions de formulaires par page (éventail : jusqu'à 46 s et 4,5 Go, P2-499) ; refus explicite (décision 97) | P2-499 | fusionnée |
| P2-503 | code | PDF : borner le nombre d'opérateurs d'une page (30 Ko → 4 Go, P2-499) ; refus explicite (décision 97) | P2-499 | fusionnée |
| P2-504 | code | Mod `ecluse-sas` : `SKIP_KEYS` limité au premier niveau ; un champ `type`, `mode`, `tool`… imbriqué est masqué (fuites V1, V2 de P2-500) (décision 97) | P2-500 | fusionnée |
| P2-505 | code | Mod `ecluse-sas` : toute chaîne non vide envoyée au moteur ; grands entiers masqués ou retenus (fuites V3, V4 de P2-500 : prénom court, NIR en nombre) (décision 97) | P2-500 | fusionnée |
| P2-506 | code | Mod `ecluse-sas` : retenir tout contenu binaire (`mimeType` non texte, `data`, `blob`) (fuite V5 de P2-500) (décision 97) | P2-500 | fusionnée |
| P2-507 | code | Mod `ecluse-sas` : `.catch` après `next` (V7) et adresse refusée réaffichée en entier (V9) ; ne réafficher que schéma et hôte (décision 97) | P2-500 | fusionnée |
| P2-508 | doc | README du mod `ecluse-sas` : retirer la promesse « aucune vraie valeur ne sort » pour Bash, décrire la sortie par fichier local (V10 de P2-500) (décision 97) | P2-500 | fusionnée |
| P2-509 | code | Règle « date + âge » (option) étendue aux gabarits sans nom propre (« (D) a A ans ») et à séparateur tiret (« Nom - D - A ans ») : 43/43 et 57/57 en clair avec l'option (P2-494, #855) ; n'ajoute que du masquage, option désactivée par défaut inchangée (décision 98) | P2-494 | fusionnée |
| P2-510 | code | Saisons (Été, Automne, Hiver, Printemps) masquées comme `nom` derrière un patronyme à particule : 53/200 (P2-495, #860) ; critère INSEE de #826 (jamais démasquer un prénom ou patronyme) et invariant additif hors ces mots (décision 98) | P2-495 | abandonnée |
| P2-511 | code | Étiquette de formulaire masquée avec sa donnée derrière un patronyme (« Mail », « Nir ») : 21/200 (P2-495) ; l'étiquette sort de l'empan, la donnée qui suit reste masquée ; critère INSEE et invariant additif sur la donnée (décision 98) | P2-495 | abandonnée |
| P2-512 | code | Faux positifs acceptés à la fusion de #862 (P2-491) : « clinique dentaire / privée », « Samedi Soir », fêtes (« Pâques », « Noël ») masqués comme établissement ou nom ; réduction additive par construction sur le résultat final (décision 94) | P2-491 | abandonnée |
| P2-513 | mesure | Corpus pathologies : 13 masquages hors annotation (mucoviscidose 12, drépanocytose 1) et « catégorie juste 96,7 % » sur 397 vrais positifs, à classer (voulu ou défaut) avec le chemin mesuré | — | fusionnée |
| P2-514 | mesure | Caractères de données personnelles restant en clair après `Ecluse.redact` sur des textes médico-sociaux synthétiques de plusieurs paragraphes, par catégorie | — | fusionnée |
| P2-515 | doc | Synthèse « premier client » de deux pages tirée de `LIMITES.md` (3 848 lignes pour un en-tête qui annonce deux pages) | — | fusionnée |
| P2-516 | code | PDF, polices Type3 : coût ×5,9 à ×6,5 (jusqu'à 8 s) pour une Type3 de 20 000 à 50 000 procédures citée par 2 000 à 5 000 formulaires (sonde de #859) ; ramener sous le critère de coût de la décision 100 sans affaiblir le refus avant décodage | P2-498 | fusionnée |
| P2-517 | code | PDF, profils ICC sains d'au moins 1 Mo : coût ×2,8 à ×27 (+25 à +230 ms) depuis P2-501 (sonde de #872) ; ne pas relire le profil à chaque usage | P2-501 | fusionnée |
| P2-518 | code | PDF : texte placé dans un groupe de masque souple ou dans un motif perdu sans refus, sur main comme sur #872 (« PERTE ANCIENNE ») ; règle 4 : lire ce texte ou refuser avec motif | P2-501 | fusionnée |
| P2-519 | code | Garde de couverture aveugle aux espaces insécables : 0/0/493 078 sur #854 alors que 40 phrases de la sonde changent ; corpus d'insécables (derrière mot-clé d'établissement, dans les noms, adresses, dates) ajouté à la garde | P2-487 | fusionnée |
| P2-520 | code | Libellé de champ de nom suivi d'une chaîne de particules et d'un patronyme en capitales (« Nom : VAN DER BERG ») entièrement en clair sur main ; règle qui AJOUTE du masquage | P2-489 | fusionnée |
| P2-521 | code | Voie en minuscules devant un type d'établissement (« 12 rue de la clinique Pasteur ») entièrement en clair sur main ; la masquer comme adresse ; règle qui AJOUTE du masquage | P2-487 | fusionnée |
| P2-522 | code | Type d'établissement seul (« le foyer », « au foyer après la sortie ») : jeton posé à tort 9/30 (P2-478, témoin `temoin_sans_nom`) et mot suivant avalé ; règle qui retire du masquage, additive par construction (décision 94) | P2-478 | abandonnée |
| P2-523 | code | Option « date + âge » : 64 faux positifs nouveaux sur 115 témoins de la sonde de #874 sur la forme « X - D - N ans » en tête de ligne (jours et mois 12/12, sigles 12/12, mots d'usage 12/15, communes 10/11) ; sur-masquage, rien ne fuit | P2-509 | fusionnée |
| P2-524 | code | Catégorie « maladie rare » pour les éponymes : 13/397 écarts de catégorie, tous « myopathie de Duchenne » (P2-513) ; étiquette seule, masquage inchangé | P2-513 | fusionnée |
| P2-525 | mesure | Forme « Nom - D - N ans » : nom laissé en clair sur main (« Quenelle Zorglub », « ZORGLUB », « Zorglub-Farfadet », « D'Arbois », « ZORGLUB, Quenelle »), date masquée seulement avec l'option | P2-509 | fusionnée |
| P2-526 | mesure | « Le résident (D) a N ans » quand l'âge ne concorde pas avec la date, date à deux chiffres d'année, âge en toutes lettres : en clair même avec l'option | P2-509 | fusionnée |
| P2-527 | mesure | Corpus de textes longs plus dur : P2-514 donne 0 caractère en clair sur 10 119, donc ne discrimine rien ; option `--difficile` (noms sans civilité ni contexte d'état civil) | P2-514 | fusionnée |
| P2-528 | code | Faux positifs acceptés à la fusion de #868 (P2-489) : étiquettes et mots d'usage en capitales absorbés après une particule (PORTABLE, CODE, PROFESSION, SECU, FAX, MOBILE, ABSENCE, SEANCE, RELEVE ; sigles CMU, AAH) ; réduction additive limitée aux mots absents des fichiers INSEE | P2-489 | fusionnée |
| P2-529 | code | PDF : profil ICC de `/OutputIntents` (`/DestOutputProfile`) en Flate à `/Predictor 2 /Colors 0` : délai dépassé à 15 s, sans motif, sur main (sonde de #872, compte rendu de C sur #882) | P2-501 | fusionnée |
| P2-530 | code | PDF : police Type3 choisie par un état graphique (`/G0 gs` avec `/Font [T3 12]`) dont un glyphe cite une ressource : document accepté, texte du glyphe perdu sans refus (sonde de #859) | P2-498 | fusionnée |
| P2-531 | code | Nom seul en tête de ligne suivi d'une date, en clair (P2-525, chemin Ecluse.redact) : nom courant 70/100, capitales 81/100, composé 56/100, particule 88/100 ; plus 39 documents où la date est masquée et le nom à particule reste en clair ; règle qui AJOUTE du masquage | P2-525 | fusionnée |
| P2-532 | code | Âge en toutes lettres : « Âgée de soixante-treize ans (D) » 27/27 en clair sans l'option contre 0/24 en chiffres (P2-526) ; règle qui AJOUTE du masquage | P2-526 | fusionnée |
| P2-533 | mesure | Sur-masquage accepté au titre du principe 0 depuis le 10 décembre (#824, #826, #862, #868, #885, #894, #900, #902) : taux par famille de témoins sur main, en un seul tableau, chemin Ecluse.redact | — | fusionnée |
| P2-534 | doc | LIMITES.md : refus motivés de PDF sains acceptés (décisions 100 et 105 : #859, #872, #896) et sur-masquages acceptés, listés pour un DPO, chacun renvoyant à sa PR | — | fusionnée |
| P2-535 | code | PDF : glyphe Type3 sain choisi par `gs` de 16 à 30 Mo décodés, +425 à +750 ms depuis #896 ; ramener sous le critère de la décision 100 | P2-530 | fusionnée |
| P2-536 | code | Noms d'établissement en clair sur main : « et Doubs » après « Entre Loue », « Nous Autres » après une espace insécable (« Foyer Entre Nous Autres ») ; règle qui AJOUTE du masquage | — | fusionnée |
| P2-537 | code | « RÉSIDENCE CHEZ NOUS », « AVEC VOUS », « CHEZ SOI » en capitales laissés en clair sur main alors que « Maison de retraite Chez Nous » est masquée ; règle qui AJOUTE du masquage | — | fusionnée |
| P2-538 | mesure | Nom de personne voisin d'un type d'établissement seul (« Retour au Foyer avec Ferrandou ») : chiffre de fuite sur Ecluse.redact, en minuscules et en casse normale, sur main | — | fusionnée |
| P2-429 | code | Ingest DOCX/ODT : expressions régulières superlinéaires dans le contrôle des parties ignorées (test chronométré d'abord, balayage linéaire ensuite) (audit de sécurité run-1, 7 décembre) | — | fusionnée |
| P2-430 | code | Ingest PDF : plafond des octets décodés par page et au total, minuteur dans `extras` (audit de sécurité run-1, 7 décembre) | — | fusionnée |
| P2-431 | code | Démo : réponse du fournisseur LLM bornée, redirections sans en-tête de clé, réglages chargés au démarrage validés comme ceux de la page (audit de sécurité run-1, 7 décembre) | — | fusionnée |
| P2-432 | code | Redact : rapport des jetons non restaurés calculé avant restauration ; ajout manuel recouvrant un secret refusé (audit de sécurité run-1, 7 décembre) | — | fusionnée |
| P2-433 | code | Démo et sas : durcissements des serveurs locaux (Host absent, corps du sas, en-têtes de page, chemin dans une erreur 500, tampon de corps, fichier temporaire) (audit de sécurité run-1, 7 décembre) | — | fusionnée |
| P2-434 | code | Ingest : messages de refus sans texte d'exception de bibliothèque (audit de sécurité run-1, 7 décembre) | — | fusionnée |
| P2-435 | mesure | Coût des expressions régulières des détecteurs `ecluse_redact` sur entrée hostile, et exceptions non interceptées des routes de traitement (audit de sécurité run-1, 7 décembre) | — | fusionnée |
| P2-436 | code | Démo : un modèle cloud d'Ollama (`…:cloud`, `…-cloud`) servi par l'adresse locale est affiché « local » alors que le texte masqué part chez Ollama ; marquer ces modèles comme distants et le documenter (essai de la molette, 7 décembre) | — | fusionnée |
| P2-437 | mesure | Établissements absents de la liste de mots-clés laissés en clair : « Antenne HAD Nantes Nord » dans l'exemple RCP/HAD de la démo ; inventaire des types du soin et du médico-social non couverts et mesure de leur fuite (essai de la molette, 7 décembre) | — | fusionnée |
| P2-539 | mesure | Sur-masquage accepté non rejoué (LIMITES.md B5 à B7 : adresses avec un type d'établissement, mots d'usage après un type, option « date + âge ») : taux sur main, chemin Ecluse.redact | — | fusionnée |
| P2-540 | mesure | Empan `etablissement` qui absorbe le récit (« foyer après la sortie », « SSIAD se coordonnent… ») : nombre moyen de mots absorbés par type et sigle, sur main | — | fusionnée |
| P2-541 | mesure | Brancher le corpus de témoins de P2-533 dans bench/etat.sh : une ligne par famille (mots masqués / mots) | — | fusionnée |
| P2-542 | mesure | CENTRE, HÔPITAL, LYCÉE… en capitales suivis d'un mot (« CENTRE VILLE ») : taux de faux positifs par type sur Ecluse.redact, avec et sans une extension de la règle de P2-537 | — | fusionnée |
| P2-543 | mesure | Nom de famille isolé après « avec » ou un mot du récit, hors type d'établissement : fuite et budget de faux positifs par forme sur Ecluse.redact | — | fusionnée |
| P2-544 | code | « foyer Entre Loue et Doubs » en minuscules laissé en partie en clair (limite écrite dans #906) ; règle qui AJOUTE du masquage | — | fusionnée |
| P2-545 | code | Nom de famille isolé après « avec » en clair sur main (#909 : 60/60 en casse normale) ; règle qui AJOUTE du masquage | P2-543 | fusionnée |
| P2-546 | code | PDF : trois contournements anciens du budget d'exécutions relevés par la sonde de #907 (`Do` coupé entre deux flux de page, motif de pavage réutilisé, formulaire qui se cite) | P2-502 | fusionnée |
| P2-547 | mesure | PDF : coût de lecture d'un corpus de PDF sains synthétiques sur main après P2-502, P2-503 et P2-535, comparé au critère de la décision 100 | P2-502, P2-503, P2-535 | fusionnée |
| P2-548 | mesure | Écart du flou dans ETAT.md (entités prédites, ligne `nom`, rappel 99,3 → 97,5 %) : valeur par PR fusionnée depuis la dernière régénération, arbre parent contre fusion | — | fusionnée |
| P2-549 | mesure | Coupure de l'empan `etablissement` (suite de P2-540 : 48 % des phrases perdent du récit) : caractères de nom en clair contre mots du récit épargnés si l'empan s'arrêtait à N mots | — | fusionnée |
| P2-550 | mesure | Types d'établissement de P2-542 en casse normale (« École primaire », « Lycée … ») : faux positifs sans nom et noms masqués en entier sur main | — | fusionnée |
| P2-551 | doc | LIMITES.md : renvoyer aux chiffres de P2-540, P2-541 et P2-542 (empan qui absorbe le récit, types en capitales) | — | fusionnée |
| P2-552 | mesure | Refaire le corpus de P2-538 avec des noms absents des référentiels (10 noms « inventés » sur 15 sont des patronymes INSEE) ; fuite par forme ventilée présent/absent | — | fusionnée |
| P2-553 | mesure | Nom de famille isolé après d'autres introducteurs que « avec » (« chez », « et », virgule, « de ») : fuite et budget de faux positifs par introducteur sur Ecluse.redact | — | fusionnée |
| P2-554 | code | PDF : un formulaire est compté une fois quel que soit son nombre d'exécutions (900 k × 30 : plantage mémoire, sur main), relevé par la sonde de #910 | P2-503 | abandonnée |
| P2-555 | code | PDF : glyphe Type3 non compté dans le budget de lexèmes (refus `malforme` après 13 s et 3 Go, sur main), relevé par la sonde de #910 | P2-503 | fusionnée |
| P2-556 | mesure | Nom d'établissement derrière un type en casse normale avec article (« au lycée X », « à l'hôpital X », « au foyer X »…) : caractères de nom en clair par type et par article, comparé à P2-550 (« Voir lycée X jeudi » : 7 noms sur 10 en clair) | — | fusionnée |
| P2-557 | code | Nom d'établissement en clair derrière un type en minuscules dans une phrase (P2-550 : 7 sur 10) ; règle qui AJOUTE du masquage | P2-556 | fusionnée |
| P2-558 | mesure | Règle de #902 (un à trois mots en tête de ligne + séparateur + date) : faux positifs et vrais noms gagnés par forme, sur les 13 corpus du flou et le témoin durci | — | fusionnée |
| P2-559 | mesure | Faux positifs de la règle de #902 par libellé de formulaire (« DATE DE … », « DDN », sigles) et par séparateur, sur les corpus d'étiquettes de P2-541 et de vrais noms | — | fusionnée |
| P2-560 | mesure | P2-556 rejouée avec l'apostrophe typographique et un second jeu de noms synthétiques (autre graine) | — | fusionnée |
| P2-561 | code | Règle de #902 étendue aux noms en minuscules et à trois mots, avec garde sur « : » (0/72 et 8/72 masqués sur main) ; règle qui AJOUTE du masquage | P2-559 | fusionnée |
| P2-562 | spec | PDF : modèle des ré-exécutions comptées (glyphes Type3 affichés en plusieurs tailles, formulaires exécutés N fois) : états qui forcent une ré-exécution | — | fusionnée |
| P2-563 | mesure | PDF : jeu de P2-547 élargi aux polices incorporées (TrueType, CFF, CIDToGIDMap), coût entre main avant P2-459 et main à jour | — | fusionnée |
| P2-564 | code | PDF : ré-exécutions comptées selon la spec P2-562 (glyphes Type3 affichés en plusieurs états, formulaires exécutés N fois) ; reprend le témoin de P2-554 | P2-562 | fusionnée |
| P2-565 | code | PDF : 7 contournements anciens relevés par la sonde de #921 (motif hérité par un formulaire ou par un glyphe Type3, lu en 3,4 à 6,8 s) | P2-546 | fusionnée |
| P2-566 | mesure | Sur-masquage accepté de #929 (texte tout en minuscules : mots d'usage, sigles, étiquettes « nom », « prénom », « patient »…) : taux par famille sur main | P2-544 | fusionnée |
| P2-567 | doc | LIMITES.md : sur-masquage accepté de #929 et refus motivés de #932 et #921 (forme, exemple synthétique, PR, décision) | P2-566 | fusionnée |
| P2-568 | code | Nom en clair derrière « nom », « prénom », « patient », « résident » en texte sans casse (80/80 en minuscules, 55/80 en capitales, #946) ; règle qui AJOUTE du masquage | — | fusionnée |
| P2-569 | code | « institut », « maison de retraite », « établissement » + « entre X et Y » en clair (16 cas sur 80, sonde de #929) ; règle qui AJOUTE du masquage | — | fusionnée |
| P2-570 | mesure | P2-566 rejouée avec `Dossier(regle: inclusion)` et un texte à trois établissements | — | fusionnée |
| P2-571 | mesure | PDF : coût par lexème exécuté (formulaire ré-exécuté, glyphe Type3, contenu de page, motif) | P2-564 | fusionnée |
| P2-572 | code | PDF : faux refus de la règle de #921 pour une taille de police nulle ou une chaîne vide (E11, E12 de la sonde) | P2-564 | fusionnée |
| P2-573 | doc | LIMITES.md : sur-masquage accepté de #945 (étiquettes, mots d'usage, catégories et sigles derrière un type d'établissement) et de #924 (étiquette de formulaire après un introducteur), avec les taux des sondes | — | fusionnée |
| P2-574 | code | PDF : un lexème de tracé de glyphe Type3 compté au prix d'un `q Q` fait refuser 10 témoins sains sur 16 (« Type3 en tracés », sonde de #943) ; pondérer par famille d'opérateurs | P2-564 | fusionnée |
| P2-575 | code | Nom après « et » en fin de liste (« avec Mme Brisemotte et Ferrandou » → « Ferrandou » en clair) ; règle qui AJOUTE du masquage | — | fusionnée |
| P2-576 | mesure | Type d'établissement + mot en minuscules masqué à tort sur main (« au centre jeudi ») : taux par type et par famille de mots | — | fusionnée |
| P2-577 | doc | LIMITES.md : sur-masquage accepté de #949 (prénoms en minuscules, fêtes, mots d'usage avant un nom) et de #956 (mots d'usage et sigles après « nom », « patient »…, étiquettes de formulaire), avec les taux des sondes | — | fusionnée |
| P2-578 | mesure | PDF : mémoire de pointe par remplissage ou trait exécuté (`f`, `S`, `B`, `W n`) dans un glyphe Type3 peint (pointe ~500 Mo juste sous le budget) | — | fusionnée |
| P2-579 | code | PDF : `0 Tz` fait encore refuser à tort un texte sous motif (faux refus résiduel de la règle de #921) | — | fusionnée |
| P2-580 | code | PDF : motif à texte sur un carreau, 900 000 lexèmes lus en 1,5 s et 802 Mo (#958) : refus avec motif ou lecture en moins de 1 s | — | fusionnée |
| P2-581 | doc | LIMITES.md : type d'établissement en minuscules + mot courant masqué à tort (« au centre jeudi », 98,8 % pour trois types, #959) | — | fusionnée |
| P2-582 | mesure | PDF : formulaires sains riches en tracés (100 000 à 2 M lexèmes, dessinés 1 à 30 fois) : verdict sur main et temps avec budget levé | — | fusionnée |
| P2-583 | mesure | PDF : coût d'affichages répétés d'un glyphe sous un même état (jusqu'à 10 millions de codes), mémoire et motif de refus | — | fusionnée |
| P2-584 | mesure | Deuxième mention d'un nom isolé (« Anouar Benali a demandé… » en clair après une liste masquée) : taux de reprise en clair sur Ecluse.redact | — | fusionnée |
| P2-585 | code | « établissement Les Tilleuls » (type en minuscules + nom) en clair sur main ; règle qui AJOUTE du masquage | — | fusionnée |
| P2-586 | doc | LIMITES.md : sur-masquage accepté de #953 (mots d'usage, étiquettes, « entre » verbe) et de #963 (mots courants capitalisés après « et » ou « ou », marques, pathologies) | — | fusionnée |
| P2-587 | code | PDF : texte affiché en taille 0 perdu sans motif (perte ancienne relevée par la sonde de #955) : refus explicite avec motif ou extraction | — | fusionnée |
| P2-588 | code | PDF : texte rempli par un motif à texte refusé à tort (boîte inconnue comptée 4 096 carreaux dans `_paint(s, null)` sur le chemin `_show`, refus dès ~245 chaînes par page ; familles S6 6/10 et S3 2/10 de la sonde de #966) et chaînes longues dans la cellule toujours lues en 1,8 à 2,9 s | P2-580 | fusionnée |
| P2-589 | code | PDF : affichages répétés d'un glyphe Type3 (10 000 000 de codes lus en 5 à 6 s, 1,2 Go, aucun refus ; mesure #971) : plafond avec refus motivé | — | fusionnée |
| P2-590 | code | PDF : dessins répétés d'un même formulaire comptés au prix plein (18 formulaires sains refusés en `plafond_operateurs` ; mesure #970) | P2-574 | fusionnée |
| P2-591 | mesure | PDF : affichages répétés au-delà de 10 000 000 de codes, en `Tj` littéral, `Tj` hexadécimal et `TJ` (verdict, temps, mémoire, motif) | — | fusionnée |
| P2-592 | code | PDF : un `Q` en trop dans un formulaire rétablit côté bibliothèque une taille de police ou une couleur que le compteur croit encore nulle ; texte sous motif lu en 4 à 10 s au lieu d'être refusé (cas S1 et S2 de la sonde de #965, défaut ancien) | P2-579 | fusionnée |
| P2-593 | code | PDF : texte en taille 0 encore perdu sans refus quand il passe par un formulaire partagé sans /Resources (mémo indexé sans les ressources ; sonde de #976, défaut ancien) | P2-587 | fusionnée |
| P2-594 | doc | LIMITES.md : motif de refus `texte_taille_nulle` (#976) et ce qu'il couvre ou non | P2-587 | fusionnée |
| P2-595 | mesure | Prénom absent des listes d'Écluse devant un nom (« Anouar Blanchard » en clair, mesure #975) : taux d'inconnus sur la liste INSEE des prénoms déjà présente dans `bench/`, taux en clair sur Ecluse.redact | P2-584 | fusionnée |
| P2-596 | doc | LIMITES.md : sur-masquage accepté de #973 (mot capitalisé juste après « établissement » : mots d'usage, sigles, débuts de phrase, étiquettes) | P2-585 | fusionnée |
| P2-597 | mesure | Nom de famille seul sans civilité (« Girard a demandé… », environ 95 % en clair selon #975) : taux par famille de noms et coût en faux positifs d'un masquage, avant toute décision du mainteneur | P2-584 | fusionnée |
| P2-598 | code | PDF : cellule de motif dont la police a une /ToUnicode qui associe un octet à 100 à 1 000 unités, rejouée sur ~4 000 carreaux, lue en 6,8 à 10,6 s (sonde de #980, défaut ancien) : compter les unités produites, pas les octets | P2-588 | fusionnée |
| P2-599 | code | PDF : pertes de texte anciennes sans refus (sonde de #983) : formulaire appelé depuis une cellule de motif sans /Resources jamais rendu ; texte sans `Tf` dans une CharProc Type3 | P2-593 | fusionnée |
| P2-600 | doc | LIMITES.md : refus `malforme` d'un `Q` orphelin dans un formulaire, un glyphe Type3 ou une cellule de motif (#986, 11/11 PDF sans piège de cette forme refusés) et plafond de 2 000 000 d'affichages Type3 par page (#978) | P2-592 | fusionnée |
| P2-601 | code | Test de coût instable : `pdf_reexecutions_test.dart`, contournements de la pondération Type3, seuil de 1 s dépassé une fois en CI (1,34 s et 1,03 s) puis vert au rejeu ; rendre le test déterministe (compte d'opérations ou horloge virtuelle) sans affaiblir ce qu'il garde | — | fusionnée |
| P2-602 | code | PDF : temps total d'un document multipage sans plafond (défaut ancien, amplifié d'environ 8 fois par page par les formulaires redessinés de #982) et tracé ouvert redessiné à 198 Mo sur une page (sonde de #982) : budget par document avec refus motivé | P2-590 | fusionnée |
| P2-603 | code | Tests de coût à l'horloge murale dans `ecluse_ingest` (seuil de 1 s) qui échouent au hasard en CI (1,03 à 1,34 s : `pdf_reexecutions_test`, `pdf_formulaires_redessines_test`) : les juger par compteur comme #988, et couvrir la réserve M1 de sa sonde (exécution par la bibliothèque avant la marche) | P2-601 | fusionnée |
| P2-604 | code | PDF : pertes de texte anciennes sans refus relevées par la sonde de #990 : motif imbriqué choisi depuis une cellule sans /Resources, police Type3 sans /Differences, motif de trait | P2-599 | fusionnée |
| P2-605 | code | PDF : la garde M1 de #993 ne couvre que l'entrée `PdfTextExtractor` ; une exécution anticipée par `PdfInterpreter` (M1e de sa sonde) passe sur une page légère | P2-603 | fusionnée |
| P2-606 | mesure | Nom collé derrière un nom masqué dans la même phrase (« Le Dr Haddad a dit que Moreau a refusé… » : second nom en clair, 1 phrase sur 5 de la table de voisins de #997) : taux par forme | P2-597 | fusionnée |
| P2-607 | doc | LIMITES.md : chiffrer le prénom absent des listes devant un nom (92,9 % en clair sans option, 0,4 % avec `prenomsInsee`, #994) et le nom de famille seul sans civilité (100 % hors « a confirmé », #997) ; corriger les renvois « non fusionnée » périmés (#983, #986) | P2-597 | fusionnée |
| P2-608 | mesure | Mots d'usage hors liste après « établissement » (30 mots de la sonde de #973) rejoués sur `main` avec `Ecluse.redact` : taux inscrit dans `bench/` et ligne EM1 de LIMITES.md | P2-596 | fusionnée |
| P2-609 | code | PDF : budget par document contourné par les polices Type3 (refus à 4,2 et 5,8 s, ou lecture en 4,0 s au plafond ; sonde de #999, 2e passage) | P2-602 | fusionnée |
| P2-610 | code | PDF : ombres `sh` à fonction PostScript lues en 26 s sur 60 pages et 9 s sur une page (défaut ancien, sonde de #999) | P2-602 | fusionnée |
| P2-611 | code | PDF : changements de police répétés lus en 20 s sur 20 pages (défaut ancien, sonde de #999) | P2-602 | fusionnée |
| P2-612 | code | `prenomsInsee` actif par défaut dans `Ecluse.redact` (décision 132 du mainteneur) : effectifs de l'INSEE chargés par la bibliothèque elle-même, seuil de 20 naissances, paires exclues (P2-150) conservées | P2-595 | remplacée par P2-615 |
| P2-613 | code | Masquer le nom de famille sans civilité placé devant un verbe, seul (« Girard a demandé… », #997) ou derrière un nom masqué (« …a dit que Moreau a refusé », « Le Dr Haddad, Moreau a… », #1004) (décision 132 du mainteneur) | P2-612 | fusionnée |
| P2-614 | doc | LIMITES.md et README : refléter P2-612 et P2-613 (taux avant/après, faux positifs acceptés, chemin `Ecluse.redact`) | P2-613 | fusionnée |
| P2-615 | code | `prenomsInsee` par défaut sans l'application (suite de P2-612, #1012) : table générée en Dart des prénoms d'effectif ≥ 20 dans `ecluse_reference`, `PrenomsInsee.integre()` utilisé par défaut, désactivation explicite, test de cohérence avec l'asset | P2-595 | fusionnée |
| P2-616 | code | PDF : coût d'un `sh` selon la taille de sa fonction ou de son maillage (6,5 s pour une page de 1 000 `sh` à fonction PostScript longue, 18 s pour 20 pages de maillage, 13 s pour un motif d'ombre `scn f` sans `sh` ; sonde de #1009, défaut ancien) | P2-610 | fusionnée |
| P2-617 | code | PDF : peser chaque `sh` et chaque peinture sous motif selon sa propre ombre, et non selon l'ombre la plus lourde de la page (6 pages mixtes lues en 6 à 195 ms sur la base, refusées depuis #1014 ; sonde de #1014) | P2-616 | fusionnée |
| P2-618 | code | Règle « nom seul devant a + participe » (P2-613) : ne plus masquer les noms communs, sigles et étiquettes de formulaire en début de phrase (Courrier, Bilan, Pharmacie, CNIL, Adresse… : 75 % des mots d'usage, 73 % des étiquettes de la sonde de #1016), sans aucune fuite nouvelle | P2-613 | fusionnée |
| P2-619 | code | Règle « nom seul devant un verbe » : étendre aux formes encore en clair (est/avait/aurait/va + verbe, présent, négation, adverbe ou pronom intercalé, participes irréguliers dû/lu/bu/tenu…, saut de ligne, minuscules ; 48 fuites anciennes de la sonde de #1016) | P2-618 | fusionnée |
| P2-620 | code | PDF : pavage dont la cellule est vide, peint 20 000 fois par page, lu en 2,3 à 7 s avec ou sans `/Shading` (défaut ancien, sonde de #1020) | P2-617 | fusionnée |
| P2-621 | code | PDF : tests sans horloge des opérandes non nommés devant un `sh` (`(x) /S0 sh`, `[ ] /S0 sh`, `<< >> /S0 sh`, `{ /S0 sh`, `1e12 /S0 sh`), jugés jusqu'ici par raisonnement (proposition de C, #1020) | P2-617 | fusionnée |
| P2-622 | mesure | Régénérer `bench/ETAT.md` depuis `main` : 25 écarts relevés par `controle_etat.py` (faux accords 59 → 60, « autre : nom 1/5000 », flou adversarial, section sur-masquage accepté…), chacun expliqué | P2-617 | fusionnée |
| P2-623 | mesure | Nom de famille seul après son verbe ou au milieu de la phrase (« …attendait Nom au guichet », 80/80 en clair, PN5 de LIMITES.md) : coût en faux positifs d'une règle candidate, sans la livrer | P2-614 | fusionnée |
| P2-624 | mesure | Versionner dans `bench/` le générateur des 6 pages PDF mixtes de la sonde de #1014 et des formes de #1009, pour rejouer les durées sans la sonde | P2-617 | fusionnée |
| P2-625 | mesure | Mesurer deux détecteurs ouverts (GLiNER2-PII, OpenAI Privacy Filter) sur le corpus français d'Écluse, surtout les noms, hors bibliothèque (décision 136 du mainteneur, veille P1) | P2-622 | fusionnée |
| P2-626 | doc | README : ce qu'Écluse fait que les détecteurs génériques gratuits ne font pas (identifiants FR validés, mesure publiée, restauration, traçabilité) ; corriger la ligne périmée de LIMITES.md sur l'établissement à type en minuscules après remesure (décision 136, veille P2) | P2-614 | fusionnée |
| P2-627 | spec | Correspondance entre les onze fiches du guide CNIL-HAS « IA en contexte de soins » (nov. 2026) et les fonctions d'Écluse : ce qui est couvert, en partie, pas du tout (décision 136, veille P3) | P2-614 | fusionnée |
| P2-628 | spec | `ecluse_mcp` : filtrer avant et après chaque appel d'outil MCP, et connecteur pour une passerelle LLM ; menaces et limites (décision 136, veille P5) | P2-614 | fusionnée |
| P2-629 | code | PDF : 2 refus nouveaux de #1027 sur des constructions bénignes (1 000 remplissages hachurés × 100 pages ; 8 000 `Tj` par page sous un remplissage de pavage × 30 pages) : peser le texte et les remplissages sous pavage selon la cellule réellement peinte (sonde de #1027) | P2-620 | fusionnée |
| P2-630 | code | PDF : 4 refus nouveaux de #1034 : texte sous pavage non coloré (PaintType 2, cellule pesée mais non parcourue) et texte sous pavage coloré à cellule de 200 rectangles (sonde de #1034) | P2-629 | fusionnée |
| P2-631 | mesure | Remesurer sur `main` le jeton d'établissement qui avale le mot suivant après un type seul (« dans l'IME jeudi »), dernière ligne de P2-478 non remesurée (proposition de A, #1033) | P2-626 | fusionnée |
| P2-632 | mesure | Rejouer le comparatif avec Presidio (`bench/COMPARATIF.md`) sur `main` et la dernière version de Presidio, avant toute publication de l'article comparatif | P2-626 | fusionnée |
| P2-633 | humain | Relire le PDF du guide CNIL-HAS contre `agent/specs/P2-627.md` (lecture partielle par l'agent : annexes et fiche 4) avant toute citation publique | P2-627 | à faire |
| P2-634 | code | Démo fil rouge pour un premier client : `ecluse_demo` enchaîne texte → aperçu → envoi (LLM simulé, sans réseau) → restauration → rapport DPO → export AIPD, chaque étape avec sa mesure et ses limites (décision 139) | P2-628 | fusionnée |
| P2-635 | mesure | Banc de restauration face aux déformations de jetons qu'un LLM produit (recopié, casse, espaces, ponctuation, traduit, déplacé, dupliqué, inventé, jeton d'un autre dossier), sans appel à un LLM (décision 139) | P2-628 | fusionnée |
| P2-636 | humain | Exécuter le protocole de la spec P2-399 (§ 5) avec un vrai LLM sur le poste du mainteneur, après P2-635 (décision 139) | P2-635 | à faire |
| P2-637 | code | Aperçu : journaliser chaque refus d'une détection, sans valeur (type, nombre, horodatage) ; remplace le point 5 de la décision P2-08 (décision 139) | P2-628 | fusionnée |
| P2-638 | code | Aperçu : avertissement explicite avant l'envoi d'une valeur refusée (type et nombre, jamais la valeur), dans l'API et rendu par la démo (décision 139) | P2-637 | fusionnée |
| P2-639 | code | Démo : aperçu cliquable (accepter, refuser, ajouter) utilisable par un humain, avec l'avertissement de P2-638 (décision 139) | P2-638 | fusionnée |
| P2-640 | code | Export AIPD : forme imprimable, exemple complet sur un scénario fictif de structure médico-sociale (cases remplies ou « à valider »), croisement avec les fiches 7 à 10 du guide CNIL-HAS (P2-627) (décision 139) | P2-628 | fusionnée |
| P2-641 | code | Rapport DPO lisible par un non-technicien : volumes, types masqués, refus de l'aperçu, jetons non restaurés, limites connues, en langage simple, sans aucune donnée personnelle, page locale sans réseau (décision 139) | P2-637 | fusionnée |
| P2-642 | humain | Test de lecture du rapport DPO par le mainteneur « comme un DPO » ; ce qui n'est pas compris devient une fiche (décision 139) | P2-641 | à faire |
| P2-643 | spec | Chiffrement de la table de correspondance : menaces, clé (origine, durée de vie, stockage), algorithme, dépendance éventuelle, effet sur la démo et `ecluse_mcp` (décision 139) | P2-630 | fusionnée |
| P2-644 | mesure | Audit de fuites (skill revue-fuites) du journal d'audit, de l'export AIPD, du rapport DPO et de la démo après P2-637 à P2-641 : aucune valeur détectée ne sort (décision 139) | P2-641 | fusionnée |
| P2-645 | doc | `LIMITES.md` : lister une à une les 6 formes de « nom seul devant un verbe » restées en clair après P2-619 (#1037) et la famille de faux positifs « rôle + mot capitalisé » (Sociale, Traitant…) (décision 140) | P2-619 | fusionnée |
| P2-646 | mesure | Témoin sans donnée personnelle du comparatif : trouver quel commit fait passer Écluse de 0/480 à 11/480 documents masqués à tort (rejeu par commit, `Ecluse.redact`), sans rien corriger (décision 140) | P2-632 | fusionnée |
| P2-647 | code | Démo : la table de correspondance de chaque session du serveur de démo est effacée après 60 min d'inactivité et à la fermeture de la session (option A de la spec P2-643) ; pas de chiffrement, pas de dépendance (décision 141) | P2-643 | fusionnée |
| P2-648 | code | Restauration : un jeton déformé par un séparateur (`[NOM-1]`, `[NOM:1]`, `[NOM#1]`) ou un crochet tronqué (`[NOM_1`, `NOM_1]`) est signalé dans le rapport de restauration au lieu de rester en clair sans signal (mesure P2-635 : 924 et 439 cas « fausse_laissee ») (décision 141) | P2-635 | fusionnée |
| P2-649 | spec | Restauration : un jeton recopié d'un autre dossier est restauré avec la valeur de ce dossier-ci sans aucun signal (mesure P2-635 : 658 cas sur 680). Options pour rendre les jetons propres à un dossier, coût, effet sur la lisibilité pour le LLM (décision 141) | P2-635 | fusionnée |
| P2-650 | code | Démo fil rouge : charger les catalogues de référence (maladies rares, `ecluse_reference`) pour que la pathologie soit masquée et que le score de ré-identification s'affiche à l'étape aperçu ; sinon, dire en tête de sortie ce qui n'est pas chargé ; recopier le chiffre du témoin (11/480, P2-646) à l'étape 3 (décision 142) | P2-634 | fusionnée |
| P2-651 | code | Journal d'audit : refuser à l'écriture un `moteur` qui n'a pas la forme construite par Écluse (noms de `detecteursConnus` ou `[N detecteurs]`), message d'erreur fixe sans valeur (constat 1 de P2-644) (décision 143) | P2-637 | fusionnée |
| P2-652 | code | Jetons propres à un dossier, option A de la spec P2-649 : numérotation décalée par dossier, option explicite de `Dossier`, activée par la démo ; désactivée par défaut ; ligne de `LIMITES.md` (décision 143) | P2-648 | fusionnée |
| P2-653 | code | Démo : l'autocontrôle du fil rouge cherche aussi dans `texte()`, l'export JSON et la sortie du fil rouge, valeurs courtes et fragments compris (constat 3 de P2-644) (décision 143) | P2-650 | fusionnée |
| P2-654 | code | `redact` neutralise aussi, dans le texte de l'utilisateur, les formes qui ressemblent à un jeton déformé (`[NOM-1]`, `[NOM:1]`, `[NOM#1]`, `[NOM_1` sans crochet fermant) comme il neutralise déjà `[NOM_1]`, pour que P2-648 ne les signale plus à tort (sonde de #1053 : 12 sur 12) (décision 144) | P2-648 | fusionnée |
| P2-655 | mesure | Audit de fuites du serveur de démo sous erreur : en-têtes, codes, corps de réponse HTTP, journaux console, avec entrées hostiles (corps tronqué, JSON invalide, très long texte, jeton forgé) ; aucune correction (décision 147) | P2-650 | fusionnée |
| P2-656 | code | Outil prêt à exécuter pour P2-636 : un script `bench/` qui rejoue le protocole de la spec P2-399 § 5 contre un LLM choisi par une variable d'environnement, sans réseau dans les tests, et produit le tableau exacte / signalée / fausse ; le mainteneur n'a plus qu'à fournir sa clé sur son poste (décision 147) | P2-652 | fusionnée |
| P2-657 | mesure | Banc de restauration P2-635 rejoué avec l'option « jetons propres au dossier » active : tableau complet par famille, comparé à l'option inactive (décision 147) | P2-652 | fusionnée |
| P2-658 | doc | Script parlé de la démo de 5 minutes pour un rendez-vous client (ce qu'on montre, ce qu'on dit, les limites à annoncer), dans `packages/ecluse_demo/README.md` ; aucun nom de prospect (décision 147) | P2-639 | fusionnée |
| P2-659 | code | Rapport DPO de la démo : rubrique « jetons non restaurés » alimentée par le rapport de restauration de la session (P2-648), sans valeur (décision 147) | P2-653 | fusionnée |
| P2-660 | mesure | Fuites de détection résiduelles : sur les corpus de `bench/etat.sh`, lister les familles de fuite qui touchent au moins 1 % des documents d'un corpus (seuil de la décision 139), avec leur taux ; aucune correction (décision 147) | P2-651 | fusionnée |
| P2-661 | code | Serveur de démo : toute exception (fournisseur LLM, réponse mal typée) est rattrapée ; réponse HTTP au message fixe, console sans message d'exception ni pile ni texte masqué ; JSON invalide → 400 (constats A, B, C de P2-655) (décision 149) | P2-655 | fusionnée |
| P2-662 | mesure | Serveur de démo : adresse d'écoute, en-têtes (CORS, CSP, cache), accès depuis une autre machine ou une autre origine ; aucune correction (décision 149) | P2-655 | fusionnée |
| P2-663 | mesure | Ingestion (PDF, DOCX, texte) : fichiers malformés générés (graine fixe) ; aucun message d'exception, refus ou journal ne contient une valeur du document ; aucune correction (décision 149) | P2-655 | fusionnée |
| P2-664 | code | Serveur de démo : `Host` de boucle avec un autre port refusé (écart G), `Origin` étranger refusé (constat H), CSP complète de la page (`default-src 'self'`, `connect-src 'self'`) (constat I) ; mesures de P2-662 (décision 150) | P2-661 | fusionnée |
| P2-665 | mesure | Régénérer `bench/ETAT.md` avec `bash bench/etat.sh` et expliquer un par un les 9 écarts relevés depuis #1049 (la fiche autorise la modification d'ETAT.md) (décision 150) | P2-651 | fusionnée |
| P2-666 | mesure | Démo dans un navigateur (Playwright), parcours complet avec l'aperçu cliquable : aucune valeur détectée dans le DOM après envoi, le stockage du navigateur, les requêtes réseau sortantes ni la console ; aucune correction (décision 150) | P2-662 | fusionnée |
| P2-667 | code | Démo : bouton « dossier de preuve » qui télécharge en une fois le rapport DPO, l'export AIPD imprimable et le journal d'audit de la session (fichier zip local, aucune valeur détectée) (décision 151) | P2-664 | fusionnée |
| P2-668 | doc | Démo : encart « Ce qu'Écluse ne fait pas » visible avant le premier envoi (fuite résiduelle, communes isolées, images, restauration avec un vrai LLM non mesurée), chaque ligne renvoyant à LIMITES.md (décision 151) | P2-664 | fusionnée |
| P2-669 | mesure | Audit de fuites des sorties du score de ré-identification affiché à l'aperçu de la démo (texte, JSON, journal) ; aucune correction (décision 151) | P2-666 | fusionnée |
| P2-670 | code | Ingestion DOCX : un `document.xml` tronqué ou mal formé dans un ZIP sain est refusé avec un motif explicite au lieu d'être lu sans signal (constat annexe de P2-663, règle 4) (décision 151) | P2-663 | fusionnée |
| P2-671 | code | Démo : vider `#apercu-texte` et `#apercu-liste` dès l'envoi ou l'annulation de l'aperçu, pour qu'aucune valeur ne reste dans le DOM caché (constat K de P2-666) (décision 152) | P2-664 | fusionnée |
| P2-672 | code | IBAN écrit en groupes de trois : masqué en entier au lieu d'être seulement signalé (famille F10 de P2-660 : 40 / 860 documents, 4,7 %) (décision 153) | P2-660 | reportée (décision 157) |
| P2-673 | code | Date de naissance en lettres coupée par une fin de ligne (« 17 avril⏎1973 ») : masquée (famille F6 de P2-660 : 4,0 % à largeur 60, cas typique d'un PDF) (décision 153) | P2-660 | fusionnée |
| P2-674 | code | Code postal seul sur la ligne sous un nom ou un établissement : masqué (famille F7 de P2-660 : 33,3 % du corpus `cp_sous_ligne`) (décision 153) | P2-660 | fusionnée |
| P2-675 | code | Nom seul derrière « de » / « avec », toutes casses (famille F5 de P2-660 : jusqu'à 5,3 %), dans le respect de la décision 136 (décision 153) | P2-660 | fusionnée |
| P2-676 | code | Nom d'un mot en minuscules ou capitales derrière le pronom « me » (famille F1 de P2-660 : 5,2 %) (décision 153) | P2-660 | fusionnée |
| P2-677 | mesure | Attaque du dossier de preuve de la démo (P2-667) : contenu du zip (aucune valeur détectée), noms d'entrées, tailles, téléchargement depuis une autre origine ; aucune correction (décision 153) | P2-667 | fusionnée |
| P2-678 | mesure | Audit de fuites du paquet `ecluse_ner` et de `ecluse_reference` (messages d'exception, toString, sorties console, journaux) avec la skill revue-fuites ; aucune correction (décision 153) | P2-669 | fusionnée |
| P2-679 | code | Démo : les refus de l'aperçu sont journalisés (passer `journal:` à `Apercu.applique` dans `redact_service.dart`) et comptés dans le dossier de preuve et le rapport DPO, sans valeur (constat A12 a de P2-677) (décision 154) | P2-677 | fusionnée |
| P2-680 | code | Démo : un fichier refusé à l'ingestion, un texte refusé pour NUL et un aperçu inconnu sont journalisés (`enregistrerRefusIngestion`) et comptés dans « Fichiers refusés (non lus) », sans nom de fichier ni contenu (constats A12 b et c de P2-677) (décision 154) | P2-679 | fusionnée |
| P2-681 | code | `ecluse_reference` : un asset absent lève une exception au message fixe qui nomme la clé d'asset, jamais le chemin (constat V14 de P2-678) (décision 154) | P2-678 | fusionnée |
| P2-682 | code | `ecluse_reference` : les `FormatException` des lecteurs d'asset donnent la clé et le numéro de ligne, jamais le contenu de la ligne (constats V9, V10 de P2-678) (décision 154) | P2-681 | fusionnée |
| P2-683 | code | `generalize` : un code inconnu est refusé par un `ArgumentError` au message fixe, sans le code (constat V7 de P2-678, règle 4) (décision 154) | P2-682 | fusionnée |
| P2-684 | code | Rapport DPO lisible : la rubrique « refus de l'aperçu » affiche le compte `refus_apercu` par type au lieu de « À venir » (« moins de N » sous le seuil), sans valeur (décision 156) | P2-679 | fusionnée |
| P2-685 | code | Motifs précis des refus d'ingestion dans la démo et le journal : `pdf_image`, `encrypted`, `unsupported_format`, `too_large` au lieu de `other`, sans valeur ni nom de fichier (décision 156) | P2-680 | fusionnée |
| P2-686 | code | Nom de deux mots en minuscules ou capitales derrière une préposition (« de ») (famille F2 de P2-660 : 4,5 %), dans le respect de la décision 136 (décision 158) | P2-660 | à faire |
| P2-687 | code | Nom de deux mots en minuscules ou capitales derrière un verbe (« contacter ») (famille F3 de P2-660 : 4,0 %), dans le respect de la décision 136 (décision 158) | P2-686 | à faire |
| P2-688 | code | Adresse dont la commune est écrite hors référentiel : la partie restée en clair est masquée (famille F8 de P2-660 : 3,3 %) (décision 158) | P2-660 | fusionnée |
| P2-689 | mesure | Audit de fuites (skill revue-fuites) de `packages/ecluse_redact/lib/` : messages d'exception, toString, sorties console, avec entrées hostiles ; aucune correction (décision 158) | P2-683 | fusionnée |
| P2-690 | code | Démo : `GET /api/dossier-preuve` et `/api/export` refusent une requête portant `Sec-Fetch-Site: cross-site` (403) ; `same-origin` et l'absence de l'en-tête restent servies (proposition 3 de P2-677) (décision 159) | P2-689 | fusionnée |
| P2-691 | mesure | Audit de fuites des motifs de refus d'ingestion après P2-685 (journal, dossier de preuve, réponses HTTP de la démo) avec des fichiers malformés générés ; aucune correction (décision 159) | P2-685 | fusionnée |
| P2-692 | code | Rapport DPO lisible, rubrique des fichiers refusés : un compte par motif (`pdf_image`, `encrypted`, `unsupported_format`, `too_large`…) au lieu d'un total, sans valeur ni nom de fichier (décision 160) | P2-685 | fusionnée |
| P2-693 | code | Motifs de refus d'ingestion restants : plafond de pages et archive trop dense en `too_large`, XML malformé et texte illisible en `unreadable`, au lieu de `other` (décision 160) | P2-685 | fusionnée |
| P2-694 | mesure | Retrouver quelle fusion a fait passer la ligne GLOBAL « mise en page (P2-153) » d'ETAT de 1 671 à 1 687, et dire si le changement est attendu ou un défaut ; aucune correction (décision 160) | P2-685 | fusionnée |
| P2-695 | code | Règle du nom derrière « me » (P2-676) : ne plus masquer les infinitifs courants (« me communiquer », « me fournir »), les fautes me/mes devant un nom commun ni « me » = mercredi, sans démasquer aucun patronyme INSEE (décision 136) ni rouvrir une fuite (faux positifs de la sonde de #1113) (décision 161) | P2-676 | reportée (décision 170) |
| P2-696 | code | Le refus « format non traité » ne cite l'extension que si elle figure dans une liste fermée d'extensions connues ; sinon message fixe, sans recopier le nom de fichier (constat 1 de l'audit P2-691) (décision 162) | P2-693 | fusionnée |
| P2-697 | code | Le refus de préfixe XML non standard (docx, odt) ne recopie plus le préfixe lu dans le document, seulement le préfixe attendu (constat 2 de l'audit P2-691) (décision 162) | P2-693 | fusionnée |
| P2-698 | mesure | Vérifier que la page de la démo affiche le motif de refus d'ingestion (`error`) en texte (`textContent`) et jamais en HTML ; rapporter, ne rien corriger (décision 162) | P2-693 | fusionnée |
| P2-699 | code | « PDF sans page » n'est plus journalisé `pdf_image` mais avec un motif qui dit vrai (illisible) ; les autres refus `pdf_image` inchangés (constat 3 de l'audit P2-691) (décision 162) | P2-693 | fusionnée |
| P2-700 | code | Test statique de la démo qui échoue si un message venu du serveur (`data.error` ou autre réponse d'API) est inséré par `innerHTML`, `outerHTML`, `insertAdjacentHTML` ou `document.write` dans `index.html` (suite de la mesure P2-698) (décision 164) | P2-698 | fusionnée |
| P2-701 | code | Après #1109 (P2-675) : ne plus masquer les « mots d'usage » derrière « dossier de », « à la demande de », « entretien avec » (orientation professionnelle, mutuelle obligatoire, bilan annuel, accueil temporaire, hébergement permanent, mesure judiciaire, placement familial…) sans démasquer aucun patronyme INSEE (décision 136) ni rouvrir une fuite (décision 165) | P2-675 | reportée (décision 168) |
| P2-702 | code | La démo refuse aussi `Sec-Fetch-Site: same-site` (403) sur les deux téléchargements ; `same-origin`, `none` et l'en-tête absent restent à 200 (suite de P2-690) (décision 165) | P2-690 | fusionnée |
| P2-703 | code | Test transversal : aucun motif de refus d'ingestion ne recopie l'entrée (nom, extension, noms d'entrées ZIP, contenu), pour chaque motif atteignable (suite de P2-696 et P2-697) (décision 165) | P2-697 | fusionnée |
| P2-704 | mesure | Régénérer la partie « Valeurs courantes contrôlées » de `bench/ETAT.md` (23 écarts signalés par `controle_etat.py`) ; cette fiche autorise expressément la modification de `bench/ETAT.md` (décision 165) | P2-699 | fusionnée |
| P2-705 | mesure | Mesurer la part laissée en clair derrière « dossier de » pour les noms à trois mots, « ep. » et les noms coordonnés ; un chiffre par forme, sans correction (décision 165) | P2-675 | fusionnée |
| P2-706 | mesure | Audit de fuites (skill revue-fuites) de `packages/ecluse_reid/` et `packages/ecluse_reference/` : messages d'exception, toString, sorties console, sérialisations ; rapporter, ne rien corriger (décision 166) | — | fusionnée |
| P2-707 | code | Généralisation d'un âge illisible refusée par un motif fixe, sans recopier la valeur (constat C1 de l'audit P2-706) (décision 167) | P2-706 | fusionnée |
| P2-708 | code | `RaritySource.load` et le code Orphanet en double ne recopient plus le contenu du fichier : clé d'asset seule, et numéro de ligne pour le doublon (constats C2 et C3 de l'audit P2-706) (décision 167) | P2-706 | fusionnée |
| P2-709 | mesure | Rejouer sur main le script de démo d'un premier client (P2-658) après les fusions du 17 décembre ; lister chaque écart entre le script et ce que montre la démo, sans rien corriger (décision 167) | — | fusionnée |
| P2-710 | code | Démo : la section « Ce que disent les mesures » cite exactement les chiffres de `bench/COMPARATIF.md` (11/480, 383 entités, 68/54/43 %) ; le 3,98 % sans source est rejoué avec sa source ou retiré (écart de la mesure P2-709) (décision 169) | P2-709 | fusionnée |
| P2-711 | code | Démo : libellés lisibles dans le compteur et l'aperçu (« maladie rare », « NIR », « INS »…), aucun type en camelCase affiché sur les 7 exemples (écart de la mesure P2-709) (décision 169) | P2-709 | fusionnée |
| P2-712 | doc | Script de démo (README de la démo) recalé sur les exemples : chaque étape nomme l'exemple qui montre ce qu'elle dit (« Contrat de travail » pour NIR, cases grisées et risque) et le scénario `jeton-altere` pour le jeton non restauré (écart de la mesure P2-709) (décision 169) | P2-709 | fusionnée |
| P2-713 | mesure | Audit de fuites (skill revue-fuites) de `packages/ecluse_lexique/` et `packages/ecluse_audit/` : messages d'exception, toString, sorties console, sérialisations ; rapporter, ne rien corriger (décision 169) | — | fusionnée |
| P2-714 | code | Fuite : derrière « dossier de », un nom de trois mots (prénom + deux noms, ou prénom + nom + « de » + nom) laisse le troisième mot en clair (98 % des cas, mesure P2-705) : masquer tout le nom (décision 170) | P2-705 | reportée (décision 174) |
| P2-715 | code | Fuite : « nom ep. nom » et « nom épouse nom » laissent le nom d'épouse en clair (100 % des cas, mesure P2-705) : masquer les deux noms (décision 170) | P2-705 | reportée (décision 178) |
| P2-716 | code | Fuite : deux noms coordonnés par « / » sans prénom (« dossier de vasseur / perrot ») restent en clair (100 %, mesure P2-705) : masquer les deux (décision 170) | P2-705 | reportée (décision 179) |
| P2-717 | code | Test transversal : aucune exception levée par `ecluse_reid` ni `ecluse_reference` ne recopie l'entrée (valeur, code, ligne de fichier), pour chaque entrée invalide atteignable (suite de P2-707 et P2-708) (décision 170) | P2-708 | fusionnée |
| P2-718 | mesure | Audit de fuites (skill revue-fuites) de `packages/ecluse_core/` : exceptions des détecteurs, toString des entités détectées, sorties console ; rapporter, ne rien corriger (décision 170) | — | fusionnée |
| P2-719 | code | Export d'audit : un compte de refus masqué (« moins de 5 ») ne se déduit plus du total ; `changements_de_moteur` est masqué sous le même seuil (constats C1 et C2 de l'audit P2-713) (décision 171) | P2-713 | fusionnée |
| P2-720 | code | `FormesVerbales.charger` refuse un fichier absent, un dossier, un UTF-8 invalide ou un gzip tronqué par un motif fixe, sans chemin ni contenu (constat C3 de l'audit P2-713) (décision 171) | P2-713 | fusionnée |
| P2-721 | mesure | Rejouer le script de démo sur main après P2-710 à P2-712 : chaque étape conforme ou écart, contrôle final avant toute présentation à un client ; ne rien corriger (décision 171) | P2-712 | fusionnée |
| P2-722 | doc | `packages/ecluse_core/README.md` et l'exemple en tête de `ecluse_core.dart` : tableau des détecteurs à jour (FINESS livré, ADELI, INS, secrets, IBAN) et exemple d'affichage actuel (écart relevé par l'audit P2-718) (décision 172) | P2-718 | fusionnée |
| P2-723 | doc | Démo : `DEROULE.md` recalé sur le script du README (« Contrat de travail » aux étapes 0:30, 3:15, 4:00 et à la vérification n° 6) ; étape 1:45 du README avec un faux jeton réellement détecté comme secret ; le faux nom « s'engage » ajouté aux écarts connus du README (écarts de la mesure P2-721) (décision 173) | P2-721 | fusionnée |
| P2-724 | mesure | Audit des dépendances (pubspec.lock de chaque paquet, bench/requirements.txt) : version, licence, compatibilité avec Apache 2.0, avis de sécurité publiés ; rapporter, ne rien changer (décision 173) | — | fusionnée |
| P2-725 | code | Versionner le `pubspec.lock` de la racine (retirer son exclusion de `.gitignore`) pour figer les versions des paquets exécutés (constat D1 de l'audit P2-724) (décision 175) | P2-724 | fusionnée |
| P2-726 | code | Fixer les versions Python du banc dans `bench/requirements.txt` (constat D2 de l'audit P2-724) (décision 175) | P2-724 | fusionnée |
| P2-727 | doc | LIMITES.md : décrire la fuite ouverte d'un nom de trois mots derrière « dossier de » (troisième mot en clair, mesure P2-705, correction P2-714 reportée), avec un exemple synthétique et le taux mesuré (décision 175) | P2-705 | fusionnée |
| P2-728 | mesure | Régénérer la partie « Valeurs courantes contrôlées » de `bench/ETAT.md` après les fusions du 18 décembre ; expliquer chaque valeur changée par la PR qui l'a causée ; cette fiche autorise expressément la modification de `bench/ETAT.md` (décision 176) | P2-727 | fusionnée |
| P2-729 | mesure | Audit de fuites (skill revue-fuites) de `packages/ecluse_demo/` après les fusions des 17 et 18 décembre : sortie console du serveur, en-têtes et corps des réponses, dossier de preuve, export, page ; rapporter, ne rien corriger (décision 177) | — | fusionnée |
| P2-730 | mesure | Robustesse de `POST /api/ingest` de la démo face à des dépôts hostiles générés (fuzz à graine fixe : tailles, archives imbriquées, XML profond, PDF malformés) : temps et mémoire par dépôt, refus avec motif ou non ; rapporter, ne rien corriger (décision 177) | — | fusionnée |
| P2-731 | doc | LIMITES.md : décrire la fuite ouverte du nom d'épouse derrière « ep. » ou « épouse » (nom d'épouse en clair, mesure P2-705, correction P2-715 reportée), avec un exemple inventé et le taux mesuré (décision 178) | P2-705 | fusionnée |
| P2-732 | code | Démo : `/api/ingest` renvoie les avertissements d'ingestion sous forme de codes fermés (en-têtes, pieds de page, notes ou commentaires non lus, fichier vide, images non lues, métadonnées ou annotations PDF) et la page affiche une phrase par code ; champ de texte et consigne en `autocomplete="off"` (constats 1 et 3 de l'audit P2-729) (décision 179) | P2-729 | fusionnée |
| P2-733 | code | Un docx ou un odt qui déclare une entité XML (`<!ENTITY`) est refusé avec le motif `xml_malforme`, par un message fixe (constat 2 de l'audit P2-729) (décision 179) | P2-729 | fusionnée |
| P2-734 | doc | LIMITES.md : décrire la fuite ouverte de deux noms coordonnés par « / » derrière « dossier de » (mesure P2-705, correction P2-716 reportée), avec un exemple inventé et le taux mesuré (décision 179) | P2-705 | fusionnée |
| P2-735 | spec | Spec des règles de noms en minuscules derrière un contexte (« dossier de », « épouse », « / », verbes) : liste fermée des contextes, bornes de l'étendue (jamais au-delà d'une ponctuation, d'une entité voisine détectée ou d'un mot de structure), protection des entités voisines, corpus témoins à ajouter à la garde de couverture ; tirer les leçons des PR #1153, #1154 et #1155 (décision 179) | — | fusionnée |
| P2-736 | code | Banc : générer les neuf jeux de témoins de la spec P2-735 (§ 6) et les ajouter à la garde de couverture (T1 de la spec) ; aucun code de production (décision 180) | P2-735 | fusionnée |
| P2-737 | code | Socle de l'extension de nom (N1, N5, N6, N7, N12 de la spec P2-735) dans `extension_nom.dart`, sans aucun contexte actif : la garde donne 0 moins masqué et 0 plus masqué (T2 de la spec) (décision 180) | P2-736 | fusionnée |
| P2-738 | code | Contexte K1 de la spec P2-735 (troisième mot d'un nom derrière « dossier de », « à la demande de », « entretien avec ») sur le socle P2-737 ; reprend la fuite de P2-714 (T3 de la spec) (décision 180) | P2-737 | fusionnée |
| P2-739 | code | Contexte K2 de la spec P2-735 (conjoint derrière « ep. » ou « épouse ») sur le socle P2-737 ; reprend la fuite de P2-715 (T4 de la spec) (décision 180) | P2-737 | fusionnée |
| P2-740 | code | Contexte K3 de la spec P2-735 (second terme après « / ») sur le socle P2-737 ; reprend la fuite de P2-716 (T5 de la spec) (décision 180) | P2-737 | fusionnée |
| P2-741 | code | DOCX : budget commun d'octets décompressés pour les parties non lues (en-têtes, pieds de page, notes) ; au-delà, signalées non lues sans être décompressées (constat 1 de la mesure P2-730) (décision 180) | P2-730 | fusionnée |
| P2-742 | code | Ingestion : plafond sur la longueur du texte extrait, refus `archive_trop_dense` au-delà (constat 2 de la mesure P2-730) (décision 180) | P2-730 | fusionnée |
| P2-743 | code | Ingestion : refus d'une archive dont l'entrée lue (`word/document.xml`, `content.xml`) figure en double (constat 3 de la mesure P2-730) (décision 180) | P2-730 | fusionnée |
| P2-744 | code | Journal d'audit : les refus d'ingestion pour préfixe XML non standard, CDATA et entité XML déclarée sont journalisés `unreadable` et non `other` (code posé dans les extracteurs docx et odt) (suite de P2-733) (décision 181) | P2-733 | fusionnée |
| P2-745 | mesure | Rejouer le script de démo sur main après P2-732 : chaque étape conforme ou écart, et chaque avertissement d'ingestion vérifié sur un docx avec en-tête, un odt avec en-tête, un docx vide et un PDF avec métadonnées ; ne rien corriger (décision 181) | P2-732 | fusionnée |
| P2-746 | mesure | Relire LIMITES.md contre main : pour chaque limite affirmée, dire si elle est toujours vraie, corrigée depuis, ou à reformuler, avec la PR ou le test qui le montre ; ne rien corriger (décision 181) | — | fusionnée |
| P2-747 | code | Démo : les avertissements d'ingestion et « Fichier chargé » s'effacent dès que le texte change (saisie ou exemple chargé) ; le sélecteur de fichier accepte aussi `.odt` et `.pdf` ; ligne 2:30 du README reformulée (écarts E1 à E3 de la mesure P2-745) (décision 182) | P2-745 | fusionnée |
| P2-748 | mesure | Rejouer `bench/sonde_depots_hostiles.py` (graine de P2-730) sur main après P2-741 à P2-743 : nombre de dépôts hors seuil avant et après, et tout dépôt encore hors seuil isolé ; ne rien corriger (décision 182) | P2-743 | fusionnée |
| P2-749 | doc | LIMITES.md : réécrire les sections qui décrivent la restauration d'avant P2-400 et `prenomsInsee` désactivé (proposition 1 de la mesure P2-746) (décision 183) | P2-746 | fusionnée |
| P2-750 | doc | LIMITES.md, résumé et formats (lignes 1 à 400) : chaque puce du résumé rendue vraie sur main, liens cassés réparés, exemples faux corrigés (proposition 2 de la mesure P2-746) (décision 183) | P2-749 | fusionnée |
| P2-751 | doc | LIMITES.md § 4 (PDF) et fin du § 8 (fuites ouvertes) à jour : table des motifs alignée sur `ecluse_ingest`, P2-741 à P2-743 et P2-735 à P2-740 cités (proposition 3 de la mesure P2-746) (décision 183) | P2-750 | fusionnée |
| P2-752 | code | Fuite : « Prof. » et « Prof » devant un nom laissent le nom en clair, alors que « Dr », « Pr », « Mgr », « Me », « Professeur » sont masqués ; ajouter ces titres (constat de la mesure P2-746) (décision 183) | — | reportée (décision 187) |
| P2-753 | code | Fuite partielle : les lettres vietnamiennes (ư, ơ et voisines) coupent un mot, « Nguyễn Thị Hương » laisse « ương » en clair ; traiter toutes les lettres Unicode comme des lettres dans les détecteurs de noms (constat de la mesure P2-746) (décision 183) | — | reportée (décision 191) |
| P2-754 | code | Règle 4 : un tableau dont la première ligne de données n'a pas la largeur de l'en-tête laisse nom et prénom en clair sans refus ; le refuser avec un motif comme les autres tableaux ambigus (constat de la mesure P2-746) (décision 183) | — | reportée (décision 188) |
| P2-755 | code | DOCX et ODT : plafond sur le nombre d'éléments XML du document lu, refus `archive_trop_dense` au-delà, avant tout parcours coûteux (cause A de la mesure P2-748 : 12 dépôts de 2 à 16 s) (décision 184) | P2-748 | fusionnée |
| P2-756 | code | Démo : un `.txt` dont la part de caractères de contrôle dépasse un seuil est refusé avec un motif fixe avant d'être renvoyé en JSON (cause C de la mesure P2-748 : 330 Mio) (décision 184) | P2-748 | fusionnée |
| P2-757 | doc | README de la démo : section « Questions qu'un DPO posera » (où vont les données, ce qui est gardé, ce qui n'est pas lu, ce qu'Écluse ne garantit pas), chaque réponse renvoyant à la section de LIMITES.md ou au test qui la prouve, sans aucune promesse au-delà (décision 184) | P2-751 | fusionnée |
| P2-758 | mesure | Latence de bout en bout de la démo (dépôt, aperçu, envoi simulé, restauration) sur des documents synthétiques de 1, 5, 20 et 50 pages en txt, docx et pdf ; médiane et pire cas sur 5 rejeux ; ne rien corriger (décision 185) | — | fusionnée |
| P2-759 | mesure | Rejouer `bench/sonde_depots_hostiles.py` (graine de P2-730) sur main après P2-755 et P2-756 : dépôts hors seuil avant (18, P2-748) et après, tout dépôt encore hors seuil isolé avec sa cause ; ne rien corriger (décision 186) | P2-756 | fusionnée |
| P2-760 | code | Performance : la détection par le catalogue de maladies rares coûte ≈ 4 s sur 50 pages (mesure P2-758) ; la réduire d'au moins moitié sans changer aucune détection (décision 187) | P2-758 | fusionnée |
| P2-761 | doc | LIMITES.md : décrire la fuite ouverte « Prof. Nom » / « Prof Nom » (nom laissé en clair, constat de P2-746, correction P2-752 reportée), avec un exemple inventé (décision 187) | P2-746 | fusionnée |
| P2-762 | doc | LIMITES.md : décrire la limite ouverte d'un tableau dont la première ligne de données n'a pas la largeur de l'en-tête (nom et prénom en clair sans refus, constat de P2-746, correction P2-754 reportée), avec un exemple inventé (décision 188) | P2-746 | fusionnée |
| P2-763 | code | DOCX et ODT : le refus « texte trop long » arrive pendant l'extraction, dès que le plafond de P2-742 est franchi, au lieu d'après cinq lectures complètes du XML (cause B de la mesure P2-759 : 4 dépôts à 2,5 s) (décision 190) | P2-759 | fusionnée |
| P2-764 | mesure | Rejouer `bench/mesure_latence_demo.sh` (graine 42, 1 à 50 pages) sur main après P2-760 : médiane et pire cas par étape avant (P2-758) et après ; ne rien corriger (décision 190) | P2-760 | fusionnée |
| P2-765 | doc | LIMITES.md : décrire la fuite partielle ouverte des noms à lettres vietnamiennes ou étendues (ư, ơ…, fragment laissé en clair, constat de P2-746, correction P2-753 reportée), avec un exemple inventé (décision 191) | P2-746 | fusionnée |
| P2-766 | code | PDF : une page dont le flux d'opérateurs est fait presque uniquement de blancs est refusée ou lue en moins de 2 s (cause D de la mesure P2-759 : 2,5 s) (décision 191) | P2-759 | fusionnée |
| P2-767 | spec | Spec de la dictée vocale 100 % locale : moteur candidat sous licence compatible Apache 2.0 (whisper.cpp ou Parakeet via sherpa-onnx, MIT ; jamais un outil GPL), aucun son ni texte hors de la machine, aucun repli vers un service distant, bibliothèque native compilée localement ou binaire versionné à empreinte SHA-256 (jamais de téléchargement non validé par le mainteneur), place dans le pipeline (texte transcrit → Ecluse.redact), refus explicite si le moteur manque, risques (noms mal transcrits, identifiants dictés en toutes lettres) ; aucun code de production (décision 192) | — | fusionnée |
| P2-768 | mesure | Détection sur du texte « dicté » synthétique : noms propres mal orthographiés comme le ferait une transcription, NIR, téléphone et dates dictés en toutes lettres (« un cinquante zéro cinq… »), ponctuation absente ; part laissée en clair par `Ecluse.redact` famille par famille ; ne rien corriger (décision 192) | — | fusionnée |
| P2-769 | code | Téléphone dicté en « plus trente-trois … » derrière le mot « téléphone » masqué (mesure P2-768 : 0 / 13 couverts) (décision 194) | P2-768 | reportée (décision 200) |
| P2-770 | doc | LIMITES.md : résultats de la mesure P2-768 sur le texte dicté (téléphone, dates et adresses en toutes lettres, noms en minuscules, e-mail sans point), avec chemin mesuré et réserves ; le résumé « Dictée vocale » y renvoie (décision 194) | P2-768 | fusionnée |
| P2-771 | mesure | E-mail dicté : part en clair pour les trois transcriptions plausibles du point (gardé, écrit « point », perdu) ; ne rien corriger (proposition 3 de P2-768) (décision 194) | P2-768 | fusionnée |
| P2-772 | code | Dates de naissance dictées en toutes lettres (« né le douze mars mille neuf cent trente-huit ») masquées comme les dates chiffrées (mesure P2-768 : 100 % en clair) (décision 194) | P2-768 | reportée (décision 208) |
| P2-773 | mesure | Revue de sécurité de la démo après les ajouts des 18 et 19 décembre (avertissements d'ingestion, refus nouveaux, sélecteur de fichiers) : en-têtes HTTP, CSP, insertion des messages dans la page, tailles maximales ; rapporter, ne rien corriger (décision 194) | — | fusionnée |
| P2-774 | code | Démo : un dépôt ou un exemple ferme l'aperçu ouvert ; un dépôt refusé vide le champ ou dit que le texte affiché est l'ancien ; un fichier lâché hors de la zone de dépôt n'ouvre rien (constats 2 à 4 de la revue P2-773) (décision 195) | P2-773 | fusionnée |
| P2-775 | code | Démo : un fichier dont le texte extrait dépasse ce que l'envoi accepte est refusé dès le dépôt, par un message fixe qui donne la limite (constat 5 de la revue P2-773) (décision 195) | P2-773 | fusionnée |
| P2-776 | code | E-mail dicté « prénom point nom arobase domaine point fr » : le nom de famille n'est plus laissé en clair (mesure P2-771 : 102 / 120 en clair) (décision 195) | P2-771 | fusionnée |
| P2-777 | spec | Formats en option : par défaut, Écluse ne lit que le texte (txt, md) et le PDF ; Word, Excel et LibreOffice (docx, xlsx, odt, ods) ne sont lus que si l'application les active explicitement ; la démo dit lesquels elle active. Décrire l'API (liste de formats activés, refus explicite et motif fixe pour un format non activé), l'effet sur la démo, les tests et la migration, sans code de production (décision 197) | — | fusionnée |
| P2-778 | code | Banc de mesure de la dictée prêt à lancer sur le poste du mainteneur : script qui prend des fichiers son synthétiques déposés à la main, les transcrit avec whisper.cpp et les deux modèles (large-v3-turbo, Parakeet v3) dont l'empreinte SHA-256 est vérifiée, passe le texte à `Ecluse.redact` et compte noms et identifiants laissés en clair ; testé sans réseau ni modèle par un faux transcripteur ; aucun téléchargement, aucune dépendance ajoutée au cœur (décision 197) | P2-767 | fusionnée |
| P2-779 | doc | Rejouer sur main la mesure de P2-705 (nom de trois mots derrière « dossier de », nom d'épouse après « ep. » / « épouse », noms séparés par « / ») après K1 à K3, puis mettre à jour les trois entrées de LIMITES.md (P2-727, P2-731, P2-734) : taux avant et après, faux positifs acceptés, ce qui reste ouvert (décision 199) | P2-740 | fusionnée |
| P2-780 | code | Formats en option, étape T1 de la spec P2-777 : `ecluse_ingest` ne lit par défaut que le texte et le PDF ; Word et LibreOffice (docx, odt) seulement si l'application les active ; la démo les active (décision 200) | P2-777 | fusionnée |
| P2-781 | code | Formats en option, étape T2 de la spec P2-777 : page de démo (sélecteur, phrase de dépôt, mention des formats activés) (décision 200) | P2-780 | PR ouverte |
| P2-782 | doc | Formats en option, étape T3 de la spec P2-777 : aucun document ne présente plus docx ou odt comme lus par défaut (décision 200) | P2-780 | fusionnée |
| P2-783 | code | Adresses dictées en toutes lettres (« douze rue des lilas soixante-dix mille vesoul ») masquées comme les adresses chiffrées (mesure P2-768 : 88 % en clair) (décision 200) | P2-768 | reportée (décision 206) |
| P2-784 | doc | LIMITES.md : chiffres de la dictée rejoués après P2-776 (e-mail dicté) et P2-780 (formats en option) ; sur-masquage connu de « point » dicté comme ponctuation (décision 201) | P2-776 | fusionnée |
| P2-785 | mesure | Audit de fuites de l'ingestion après P2-780 : message de refus d'un format non activé, journal d'audit, serveur de démo (nom de fichier, extrait, métadonnées) (décision 202) | P2-780 | PR ouverte |
| P2-786 | mesure | Temps de traitement après les règles dictées (P2-776, P2-783) : démo 50 pages et corpus de 1 000 documents (seed 42), comparé à P2-764 (décision 202) | P2-776 | PR ouverte |
| P2-787 | code | Ingestion : refuser un `.odt` au XML coupé ou mal emboîté, comme un `.docx` (règle 4 ; défaut mesuré par P2-785 : 171 fichiers sur 200 perdent du texte sans avertissement) (décision 203) | P2-785 | PR ouverte |
| P2-788 | code | Outil `packages/ecluse_demo/tool/mesure_latence.dart` : activer Word et LibreOffice comme la démo, pour qu'il mesure de nouveau les `.docx` (défaut relevé par P2-786, § 5 de son rapport) (décision 204) | P2-786 | PR ouverte |
| P2-789 | mesure | Profil des nombres dictés : 5,1 s sur 6,4 s pour 50 pages entièrement dictées (P2-786) ; localiser le coût par fonction et proposer des pistes chiffrées, sans rien corriger (décision 204) | P2-786 | PR ouverte |
| P2-790 | code | Nombres dictés : filtrer les lectures avant de relancer les détecteurs (piste A de P2-789 : 5,35 s → 2,01 s sur 50 pages dictées, 0 texte moins masqué sur 8 250) (décision 205) | P2-789 | fusionnée |
| P2-791 | spec | Texte construit qui occupe le moteur 110 s pour 50 pages (P2-789) : borne de temps ou de travail, refus avec motif (règle 4) plutôt que masquage partiel, effet sur la démo et sur l'API (décision 205) | P2-789 | fusionnée |
| P2-792 | doc | LIMITES.md : adresses dictées en toutes lettres (« douze rue des lilas… ») encore en clair dans la plupart des cas (P2-768), P2-783 reportée après deux verdicts « bloquant » ; conseil d'usage : dicter les numéros en chiffres ou relire avant envoi (décision 206) | P2-768 | PR ouverte |
| P2-793 | mesure | Classement des fuites résiduelles sur `main` : par famille, part des cas en clair sur les corpus de mesure existants (P2-660, P2-705, P2-768 et corpus seed 42), pour choisir la prochaine tâche de détection (décision 69 : fuites fréquentes et mesurées seulement) (décision 207) | P2-772 | fusionnée |
| P2-794 | code | Budget de travail des nombres dictés, étape T1 de `agent/specs/P2-791.md` : au-delà de 10 M d'unités, le texte entier est refusé avec un motif (décision 208) | P2-790 | fusionnée |
| P2-795 | code | Démo et sas : refus lisible du budget dépassé, étape T2 de `agent/specs/P2-791.md` (décision 208) | P2-794 | PR ouverte |
| P2-796 | doc | LIMITES.md : le budget des nombres dictés, ce qu'il refuse et ce qu'il ne couvre pas, étape T3 de `agent/specs/P2-791.md` (décision 208) | P2-794 | fusionnée |
| P2-797 | code | Démo et sas : borne de taille de 500 000 caractères pour tout texte, refus avec motif, la bibliothèque reste sans borne (choix D2 de `agent/specs/P2-791.md`) (décision 208) | P2-791 | fusionnée |
| P2-798 | doc | LIMITES.md : dates de naissance dictées en toutes lettres (« née le douze février mille neuf cent… ») encore en clair, P2-772 reportée après deux verdicts « bloquant » ; conseil : dicter la date en chiffres ou relire (décision 208) | P2-768 | PR ouverte |
| P2-799 | code | Nom d'un seul mot derrière « dossier de » (proposition 1 de `agent/specs/P2-793.md` : 5,3 % des dossiers en capitales, 60 / 60 phrases ciblées) (décision 209) | P2-793 | PR ouverte |
| P2-800 | code | Nom de trois mots à majuscule initiale derrière « dossier de » (proposition 2 de `agent/specs/P2-793.md` : le troisième mot reste en clair, 60 / 60) (décision 209) | P2-799 | PR ouverte |
| P2-801 | spec | NIR ou IBAN dicté abîmé (clé fausse, mot perdu), averti sans être masqué (796 / 2 420 NIR) : masquer en confiance basse, signaler seulement ou refuser le texte (proposition 3 de `agent/specs/P2-793.md`) (décision 209) | P2-793 | PR ouverte |
| P2-802 | mesure | Établissement de type « Esat du Val » laissé en clair après un nom derrière « dossier de » (§ 6 b de `agent/specs/P2-793.md`) : fréquence sur les corpus de dossiers, cause, fiche proposée (décision 209) | P2-793 | fusionnée |
| P2-803 | code | Sigle d'établissement à initiale capitale suivi d'un nom propre (« Esat du Val », « Ehpad les Tilleuls ») masqué comme en capitales (fiche du § 5 de `agent/specs/P2-802.md` : 619 / 660 en clair) (décision 210) | P2-800 | reportée (décision 223) |
| P2-804 | mesure | Audit de fuites des refus de la démo et du sas après P2-795 et P2-797 (budget des nombres dictés, taille) : message, journal, réponse HTTP, console (décision 210) | P2-795 | PR ouverte |
| P2-805 | doc | LIMITES.md : un sigle d'établissement écrit avec une seule capitale (« Esat du Val ») reste en clair (P2-802), en attendant P2-803 ; conseil : écrire le sigle en capitales ou relire (décision 210) | P2-802 | fusionnée |
| P2-806 | mesure | PDF : rejouer sur `main` le sur-refus de P2-484 (police Type3 sans `/Resources`, page plate à 9 polices Type3) et dire s'il existe une correction sans perte silencieuse (décision 94 : la tentative #845 bouclait et perdait du texte) (décision 211) | P2-466 | fusionnée |
| P2-807 | code | Sas : un refus de budget des nombres dictés n'ouvre plus de session et ne fait plus effacer la table de la plus ancienne (constat 1 de `agent/specs/P2-804.md`) (décision 212) | P2-804 | PR ouverte |
| P2-808 | code | Mod Claude Code : sur une réponse 413 du moteur local, afficher le motif du refus au lieu de « le moteur local n'a pas répondu » (constat 2 de `agent/specs/P2-804.md`) (décision 212) | P2-804 | fusionnée |
| P2-809 | spec | Lecteurs de tableurs `.xlsx` et `.ods`, en option comme Word et LibreOffice (demande du mainteneur, décision 213) : feuilles masquées, formules et valeurs en cache, dates stockées en nombres, cellules fusionnées, commentaires, noms définis, chaînes partagées, refus avec motif | P2-780 | PR ouverte |
| P2-810 | code | Lecteur `.xlsx`, étape T1 de `agent/specs/P2-809.md` (décision 217) | P2-809 | PR ouverte |
| P2-811 | code | NIR ou IBAN dicté abîmé (clé fausse, mot perdu) : masqué en confiance 0,3 avec un jeton « identifiant », l'avertissement reste ; aussi derrière « code », « digicode », « mot de passe » (choix D1 à D4 du mainteneur sur `agent/specs/P2-801.md`, décision 214) | P2-801 | fusionnée |
| P2-812 | doc | LIMITES.md : une suite dictée qui ressemble à un NIR ou un IBAN abîmé est masquée en « identifiant » ; des séries de nombres de soin (glycémies, tensions) peuvent l'être aussi, avec l'avertissement (décision 214) | P2-811 | PR ouverte |
| P2-813 | code | PDF : fiche de `agent/specs/P2-806.md` : ne plus parcourir les ressources d'une police Type3 dont aucun glyphe ne cite rien (sur-refus dès 9 polices), et refuser au lieu de perdre du texte sur les deux écritures relevées (`EI` collé aux données d'image, `/Fm 0Do` dans une Type3 sans `/Resources`) (décision 215) | P2-806 | PR ouverte |
| P2-814 | doc | README et guide de la démo à jour des changements du 19 et 20 décembre : formats en option (texte et PDF par défaut), bornes de taille et de nombres dictés, e-mail dicté masqué, renvoi vers LIMITES.md pour la dictée (décision 216) | P2-797 | fusionnée |
| P2-815 | code | Page de démo : afficher près de la zone de dépôt les bornes actives (500 000 caractères, budget des nombres dictés) et le motif d'un refus, sans extrait du texte (décision 216) | P2-795 | fusionnée |
| P2-816 | code | Lecteur `.ods`, étape T2 de `agent/specs/P2-809.md` (décision 217) | P2-810 | PR ouverte |
| P2-817 | code | Tableurs dans la démo et les documents, étape T3 de `agent/specs/P2-809.md` (démo : après P2-818, choix D4) (décision 217) | P2-816 | fusionnée |
| P2-818 | code | Zéro de tête perdu : sous un en-tête « Téléphone » ou « FINESS », un nombre de 9 ou 8 chiffres qui devient valide avec son zéro est masqué (étape T4 de `agent/specs/P2-809.md`, utile dès maintenant pour les `.csv`) (décision 217) | P2-809 | PR ouverte |
| P2-819 | code | Formats en option activables seulement côté serveur (décision 218) : aucune voie de l'utilisateur final (page, requête HTTP, en-tête, paramètre d'URL, champ de formulaire) ne doit activer Word, LibreOffice ni les tableurs ; seuls le code de l'application et le lancement du serveur (démo, sas) le peuvent | P2-780 | PR ouverte |
| P2-820 | code | `Ecluse.redact` lève une `RangeError` (`ecluse.dart`, `_appliquer`) sur « Foyer Les Tilleuls⍽Clinique M. Zeltner. » avec une espace insécable (U+00A0) : corriger, ou refuser avec un motif ; jamais d'exception brute (règle 4) (relevé par la sonde sur #1296) (décision 219) | P2-800 | fusionnée |
| P2-821 | doc | LIMITES.md : sur-masquage connu derrière un nom (P2-799, P2-800) : mots ordinaires à majuscule initiale et étiquettes de formulaire (Sexe, Mutuelle, Diagnostic, Allergies…) masqués avec leur donnée ; chiffres de la sonde (#1275, #1296) (décision 219) | P2-800 | fusionnée |
| P2-822 | code | Page de démo : les avertissements du moteur (suite dictée abîmée masquée en « identifiant », valeur dictée non validée) affichés en phrases lisibles à côté du texte masqué, sans extrait de la valeur (décision 221) | P2-811 | fusionnée |
| P2-823 | code | Code postal seul sur sa ligne sous une ligne de nom ou d'établissement (famille `cp_sous_ligne` de `agent/specs/P2-793.md` : 325 / 1 920, 16,9 %) masqué (décision 224) | P2-818 | fusionnée |
| P2-824 | spec | Numéro FINESS, RPPS ou SIREN valide (clé ou Luhn) lu sans libellé (famille `ocr` de P2-793 : 5,8 à 5,9 %) : masquer sans mot-clé, à quelles conditions, et à quel coût en faux positifs ; révise la règle « mot-clé obligatoire » écrite dans LIMITES.md (décision 224) | P2-793 | fusionnée |
| P2-825 | doc | Guide du DPO à jour : formats en option activés par l'installateur seul (décision 218), bornes de taille et de nombres dictés, tableurs, avertissements de la démo ; liste de ce que le DPO vérifie à l'installation (décision 225) | P2-818 | fusionnée |
| P2-826 | code | Téléphone et date de naissance lus avec une lettre d'OCR (« O6 39 98 … », « l2/O3/1950 ») masqués derrière leur libellé et dans « né le », « joindre … au » (§ 5 de `agent/specs/P2-824.md` : 500 / 500 en clair par forme) (décision 226) | P2-824 | fusionnée |
| P2-827 | doc | LIMITES.md : un téléphone, une date de naissance ou un numéro FINESS, RPPS ou SIREN écrit avec une lettre à la place d'un chiffre (« O » pour 0, « l » pour 1, fréquent après OCR) reste en clair, même derrière son libellé pour les deux premiers (P2-824) ; conseil : relire un texte issu d'OCR (décision 226) | P2-824 | fusionnée |
| P2-828 | mesure | Audit de fuites des lecteurs de tableurs `.xlsx` et `.ods` (P2-810, P2-816, P2-817) : nom de fichier, propriétés du classeur, feuilles et lignes masquées, commentaires, noms définis, messages de refus et d'avertissement, journal, réponse de la démo (décision 227) | P2-817 | fusionnée |
| P2-829 | code | Tableurs : le nom de feuille n'est plus envoyé tel quel ; la ligne `Feuille : <nom>` devient `Feuille 1`, `Feuille 2`… avec un avertissement « nom de feuille non transmis » (constat principal de `agent/specs/P2-828.md` : nom de famille en clair 170 à 200 fois sur 200) (décision 228) | P2-828 | fusionnée |
| P2-830 | mesure | Rattrapage d'un nom déjà masqué sous un en-tête « Nom » : le même nom plus loin dans le texte (« Vu Allard hier. ») reste-t-il en clair ? Mesure sur un corpus synthétique (graine explicite), en `.txt`, `.csv` et tableur ; comparer avec le rattrapage d'un nom masqué avec civilité (constat hors tableurs de `agent/specs/P2-828.md`) (décision 228) | P2-828 | fusionnée |
| P2-831 | code | Démo : un classeur d'exemple synthétique (`.xlsx` et `.ods`) prêt à déposer, qui montre une feuille masquée signalée, un zéro de tête rattrapé, une date de naissance et un NIR masqués ; généré par un script versionné à graine fixe (décision 229) | P2-829 | fusionnée |
| P2-832 | mesure | Essai de la démo de bout en bout, comme en rendez-vous : lancer `bin/serve.dart`, déposer un texte, un PDF, un `.docx`, un `.xlsx` et un `.ods` synthétiques, lire chaque écran et chaque message dans Chromium ; liste des défauts visibles classés par gravité, avec une fiche proposée par défaut (décision 231) | P2-817 | fusionnée |
| P2-833 | spec | Version publiable 0.1 : ce qui manque pour qu'un tiers installe et utilise Écluse (versions des paquets, CHANGELOG, README par paquet, `dart pub publish --dry-run` sur chaque paquet, exemple minimal exécuté, licence et NOTICE) ; liste des écarts et tâches découpées (décision 231) | P2-814 | fusionnée |
| P2-834 | doc | Scénario de démonstration de 10 minutes pour un rendez-vous : ordre des écrans, fichiers d'exemple synthétiques à déposer, ce qu'il faut dire des limites (LIMITES.md), questions probables d'un référent RGPD et où est la réponse (décision 231) | P2-832 | fusionnée |
| P2-835 | code | Nom de deux mots en minuscules ou capitales derrière un verbe (« contacter vasseur perrot », famille F3 : 16 / 400, 4,0 % sur `main`, `agent/specs/P2-793.md` § 2) masqué ; remplace P2-687, dont la dépendance P2-686 n'a plus d'objet (décision 231) | P2-793 | fusionnée |
| P2-836 | mesure | État de la feuille de route : pour chaque ligne des phases 1 et 2 de ROADMAP.md, dire fait / partiel / absent sur `main`, avec la preuve (fichier, test ou commande exécutée) ; proposer les cinq prochaines fiches, ordonnées, de type mesure ou spec d'abord (décision 231) | P2-793 | fusionnée |
| P2-837 | code | FINESS, RPPS ou SIREN à clé juste lu avec une lettre d'OCR et sans libellé : masqué avec l'avertissement « à vérifier » (option W de `agent/specs/P2-824.md`, choix D1 W, D2 A, D3 A pris par le pilote, décision 231) | P2-826 | fusionnée |
| P2-838 | doc | README de `packages/ecluse_core/` : ce que fait le paquet, comment l'installer (`dart pub add`), un exemple minimal d'utilisation de `Ecluse.redact` et `Ecluse.restore`, la liste des détecteurs livrés et un renvoi vers `LIMITES.md` (décision 234, essai agent gratuit) | — | fusionnée |
| P2-839 | doc | README de `packages/ecluse_ingest/` : ce que fait le paquet, formats acceptés (texte, PDF, docx, odt, xlsx, ods), comment l'appeler, un exemple avec `IngestResult`, les motifs de refus possibles et un renvoi vers `LIMITES.md` § 4 (décision 234, essai agent gratuit) | — | fusionnée |
| P2-840 | mesure | Vérifier que `dart pub publish --dry-run` passe sur chaque paquet de `packages/` ; lister chaque erreur ou avertissement, classer par paquet, et dire ce qui manque pour une publication réelle (décision 234, essai agent gratuit) | — | fusionnée |
| P2-841 | mesure | Lancer `dart doc` sur `packages/ecluse_core/` et `packages/ecluse_redact/` ; mesurer le nombre de symboles publics sans commentaire de doc (`///`), lister les 10 premiers par paquet, et dire le pourcentage couvert (décision 234, essai agent gratuit) | — | fusionnée |
| P2-842 | spec | Spec d'un CHANGELOG.md unifié pour le dépôt : convention de nommage des versions (semver), rubriques (Ajouté, Corrigé, Supprimé), entrées à rédiger pour les 10 dernières PR fusionnées à titre d'exemple, et emplacement du fichier (décision 234, essai agent gratuit) | — | fusionnée |
| P2-843 | code | Démo : pour un texte issu d'un tableur, colonnes alignées dans la zone de texte et les panneaux (police à chasse fixe, `tab-size`) ; une phrase sous le panneau 2 dit que le suffixe d'un jeton est un compteur par type, pas un numéro de personne (défauts 2 et 3 de `agent/specs/P2-832.md`) (décision 237) | — | fusionnée |
| P2-844 | doc | LIMITES.md : trois coûts acceptés à écrire. (1) un nom masqué sous un en-tête de tableau ne rattrape pas ses autres mentions, 94 % en clair (`agent/specs/P2-830.md` § 6, texte proposé) ; (2) « Il » et « l' » masqués en trop après un numéro étranger ou une date sans année (sonde de #1327) ; (3) séries de mesures de soin et listes de chambres lues avec une lettre d'OCR masquées en partie comme FINESS, et « Annexe III 988 440 » sans OCR (sonde de #1342) (décision 237) | — | fusionnée |
| P2-845 | code | Un nom masqué sous un en-tête de tableau (« Nom », « Nom Prénom ») établit son patronyme pour le rattrapage : « Vu Allard hier. » plus loin est masqué (188 / 200 en clair sur `main`, `agent/specs/P2-830.md`) (décision 237) | — | fusionnée |
| P2-846 | code | Sur-masquage après P2-826 et P2-837 : « Il » et « l' » (mots faits de lettres relues) ne prolongent plus un numéro ou une date ; une série de mesures ou de numéros de chambre (au moins quatre nombres de trois chiffres à la suite) n'est plus lue comme un identifiant sans libellé (sondes de #1327 et #1342) (décision 237) | — | reportée |
| P2-847 | mesure | Pourquoi « Solène Allard » et « Josiane Allard » n'établissent pas le patronyme (13 / 14 et 14 / 15 en clair) quand 14 autres prénoms donnent 0 / 150 (`agent/specs/P2-830.md` § 3) : cause dans le code, nombre de prénoms INSEE touchés, fiche `code` proposée (décision 237) | — | fusionnée |
| P2-848 | mesure | Fichier vide ou fait de blancs, dans chaque format (`.txt`, `.md`, `.pdf`, `.docx`, `.odt`, `.xlsx`, `.ods`) : résultat d'`ingestFile` et message de la démo ; recommandation garder, refuser ou avertir au regard de la règle 4 (`agent/specs/P2-836.md` § 6, fiche 2) (décision 237) | — | fusionnée |
| P2-849 | mesure | Audit de fuites des sorties de la démo non essayées par P2-832 : récapitulatif AIPD téléchargé, dossier de preuve, interrupteur « Vérifier avant d'envoyer », glisser-déposer, texte de 400 000 caractères ; aucune valeur d'origine dans un fichier téléchargé, un message ou le journal (décision 237) | — | fusionnée |
| P2-850 | doc | README des paquets `ecluse_audit`, `ecluse_reference` et `ecluse_reid` : à quoi sert le paquet, un exemple exécuté, renvoi à `LIMITES.md` (T2 de `agent/specs/P2-833.md`, sans `ecluse_ingest`, réservé à P2-839) (décision 237) | — | fusionnée |
| P2-851 | code | Dossier `example/` exécuté et testé pour `ecluse_redact` : un exemple `redact` puis `restore`, un test qui le lance et vérifie la sortie (T5 de `agent/specs/P2-833.md`, moitié `redact`) (décision 237) | — | fusionnée |
| P2-852 | code | Essai du remplacement des dépendances `path:` par des versions (`^0.1.0`) en gardant `melos bootstrap`, `format`, `analyze` et `test` verts ; si c'est impossible, PR « bloqué, voici pourquoi » (T4 de `agent/specs/P2-833.md`) ; aucune dépendance ajoutée, rien n'est publié (décision 237) | — | reportée |
| P2-853 | mesure | Sonde « date + âge » rejouée sur `main` : faux positifs par famille depuis #846, familles encore au-dessus de 10 % (`agent/specs/P2-836.md` § 6, fiche 1) (décision 237) | — | fusionnée |
| P2-854 | spec | Mode « explication » exposé par `Ecluse.redact` (`ReidTrace`) : forme de l'API, voies de fuite (message, `toString`, journal, export AIPD), découpage en tâches, décisions au mainteneur (`agent/specs/P2-836.md` § 6, fiche 3) (décision 237) | — | fusionnée |
| P2-855 | spec | Données d'effectifs pour les professions hors des quatre listées (infirmiers, kinésithérapeutes, éducateurs) : source publique, licence, millésime, format d'actif, ce qu'on ne peut pas estimer ; aucun téléchargement (`agent/specs/P2-836.md` § 6, fiche 4) (décision 237) | — | fusionnée |
| P2-856 | mesure | Inventaire des fuites rejoué sur `main` après P2-823, P2-826, P2-835 et P2-837 : `bench/inventaire_fuites.py` et les corpus de `agent/specs/P2-793.md`, même graine ; tableau avant / après par famille, classement des familles restantes, trois fiches `code` proposées (décision 237) | — | fusionnée |
| P2-857 | mesure | Coût du masquage « identifiant » des suites de nombres dictés (P2-811) sur des phrases de soin : taux de masquage à tort par famille (glycémie, tension, poids, dosage, numéro de chambre) ; aujourd'hui 49 phrases sur 630 et 337 documents sur 5 600 du témoin (décision 238) | — | fusionnée |
| P2-858 | mesure | Origine des faux positifs OCR du témoin négatif (21 / 450) et du témoin durci élargi (223 / 5 000) après P2-826, P2-837 et P2-846 : répartition par lettre relue (O, l, I) et par contexte ; aucune correction (décision 238) | P2-846 | fusionnée |
| P2-859 | doc | Une page « Document scanné ou photographié : ce qu'Écluse fait et ne fait pas », pour un référent RGPD : l'image est refusée ; un texte déjà passé par un OCR est lu, avec les limites mesurées (décision 238) | P2-844 | fusionnée |
| P2-860 | mesure | Voies de fuite des détecteurs ajoutés depuis P2-828 (P2-826, P2-829, P2-835, P2-837) : messages d'exception, `toString`, journal, export AIPD, réponse de la démo ; valeurs synthétiques repérables, aucune correction (décision 238) | — | fusionnée |
| P2-861 | code | `ecluse_reid` : le récit d'une évaluation vide n'annonce plus « risque FAIBLE » quand rien n'a été évalué (T2 de `agent/specs/P2-854.md`) (décision 239) | — | fusionnée |
| P2-862 | code | `RiskReport.expliquer` : explication du risque exposée par le rapport, sans voie de fuite nouvelle (T1 de `agent/specs/P2-854.md`) (décision 239) | P2-861 | fusionnée |
| P2-863 | code | Démo : bouton « Expliquer » dans le panneau de risque, à la demande (T3 de `agent/specs/P2-854.md`) (décision 239) | P2-862 | fusionnée |
| P2-864 | doc | Aligner `ROADMAP.md` (puces 4, 15 et 19) sur `agent/specs/P2-836.md` § 2 et `agent/specs/P2-854.md`, et `LIMITES.md` (règle « date + âge ») sur `agent/specs/P2-853.md` § 7 (décision 239) | P2-862 | fusionnée |
| P2-865 | code | Tableur sans valeur lue : texte vide et avertissement `empty`, au lieu d'envoyer « Feuille 1 » alors que la page dit « rien ne sera envoyé » (fiche 1 de `agent/specs/P2-848.md` § 5) (décision 239) | — | fusionnée |
| P2-866 | code | Image dans un `.docx` ou un `.odt` : signalée par un avertissement, dans l'ingestion et dans la démo (fiche 2 de `agent/specs/P2-848.md` § 5) (décision 239) | P2-865 | fusionnée |
| P2-867 | code | `.txt` et `.md` faits de blancs : avertissement `empty`, comme `.docx` et `.odt` (fiche 3 de `agent/specs/P2-848.md` § 5) (décision 239) | P2-866 | fusionnée |
| P2-868 | humain | Télécharger les classeurs d'effectifs par département des kinésithérapeutes et des infirmiers (adresses dans `agent/specs/P2-855.md`) et les joindre à une session, avec leur SHA-256 (décision 239) | — | humain |
| P2-869 | mesure | Âge en toutes lettres avec l'option « date + âge » : taux en clair par gabarit sur `main` et cause lue dans le détecteur (`agent/specs/P2-853.md` § 9, tâche 2) (décision 239) | — | fusionnée |
| P2-870 | code | Dossier `example/` exécuté et testé pour `ecluse_ingest` : lire un fichier texte synthétique, traiter le refus (T5 de `agent/specs/P2-833.md`, moitié `ingest`) (décision 240) | — | fusionnée |
| P2-871 | mesure | Fichiers enregistrés par LibreOffice (`.docx`, `.xlsx`, `.odt`, `.ods`, `.pdf`), non essayés par P2-832 § 4 : lecture, avertissements et masquage comparés aux mêmes contenus fabriqués par script (décision 240) | — | fusionnée |
| P2-872 | doc | Champ `repository:` dans les `pubspec.yaml` des paquets à publier qui ne l'ont pas (T3 de `agent/specs/P2-833.md`, moitié `repository` ; `agent/specs/P2-840.md`) (décision 240) | — | fusionnée |
| P2-873 | mesure | En-têtes de tableau voisins de « Nom » (« Patient », « Résident », « Agent », « Salarié », « Nom de naissance », « Nom usuel », « Bénéficiaire ») : nom masqué dans la colonne, puis rattrapé plus loin dans le texte ? (décision 240) | P2-845 | fusionnée |
| P2-874 | doc | LIMITES.md après P2-845 et P2-846 : retirer ou corriger les limites levées, chiffres de `main` rejoués (décision 240) | P2-845 | fusionnée |
| P2-875 | code | `.odt` : le texte supprimé en suivi des modifications et les commentaires ne sont plus lus, et leur présence est signalée ; aujourd'hui un paragraphe supprimé part au LLM sans avertissement (`agent/specs/P2-871.md` § 3.1 et 3.3) (décision 242) | — | fusionnée |
| P2-876 | code | Agent gratuit, essai sur du code : `.xlsx` : un `docProps/custom.xml` sans propriété, ajouté par LibreOffice, ne déclenche plus « parties non lues » (`agent/specs/P2-871.md` § 3.4) (décision 242) | — | fusionnée |
| P2-877 | code | Un patronyme finissant par « é », « és », « ée » ou « ées » après un prénom hors de la liste écrite est masqué : « Solène Dupré attend. » sort en clair (fiche C de `agent/specs/P2-847.md` § 5) (décision 242) | — | fusionnée |
| P2-878 | code | « ALLARD Solène » : nom en capitales suivi d'un prénom hors de la liste écrite, masqué (300 / 300 en clair ; fiche B de `agent/specs/P2-847.md` § 5) (décision 242) | P2-877 | fusionnée |
| P2-879 | code | Une paire « Prénom Nom » masquée grâce à l'INSEE établit son patronyme pour le rattrapage (299 / 300 en clair ; fiche A de `agent/specs/P2-847.md` § 5) (décision 242) | P2-845, P2-877 | fusionnée |
| P2-880 | spec | Adresse coupée par une fin de ligne à l'intérieur de la voie ou entre le code postal et la commune : options, règle proposée, sur-masquage mesuré de chacune (`agent/specs/P2-871.md` § 3.2) (décision 242) | — | fusionnée |
| P2-881 | doc | `CHANGELOG.md` des six paquets à publier qui n'en ont pas, sur le modèle de `packages/ecluse_redact/CHANGELOG.md` (T3 de `agent/specs/P2-833.md`, moitié CHANGELOG ; format de `agent/specs/P2-842.md`) (décision 242) | — | fusionnée |
| P2-882 | mesure | Donnée coupée par une fin de ligne dans un PDF (nom, NIR, téléphone, IBAN, courriel, date de naissance, établissement) : part restée en clair par type et par endroit de la coupure (décision 242) | — | fusionnée |
| P2-883 | doc | LIMITES.md : trois constats du 22 décembre (listes de nombres dictés masquées à tort, prénoms hors de la liste écrite, adresse coupée par une fin de ligne) (décision 242) | — | fusionnée |
| P2-884 | mesure | « Allard Solène » en casse de titre, prénom hors de la liste écrite (300 / 300 en clair) : coût en masquages à tort d'une règle qui le masquerait, avant toute fiche `code` (`agent/specs/P2-847.md` § 5, fiche B) (décision 242) | — | fusionnée |
| P2-885 | code | Une date ou un numéro lu avec « O » ou « I » majuscule ne fait plus passer le texte pour « à casse ordinaire » : le nom voisin écrit sans capitale part en clair 200 / 200 (`agent/specs/P2-860.md` § 3 et 4) (décision 243) | — | fusionnée |
| P2-886 | mesure | « vu par mme vasperlac brilmon » : le second mot du nom reste en clair (vu par P2-860 § 5) ; taux par civilité et par nombre de mots, dans un texte tout en minuscules (décision 243) | — | fusionnée |
| P2-887 | doc | Agent gratuit : commentaires `///` des membres publics sans documentation de `ecluse_core` (constructeurs, getters, méthodes ; `agent/specs/P2-841.md`), sans changer une ligne de code (décision 243) | — | fusionnée |
| P2-888 | mesure | Agent gratuit : liens relatifs et ancres cassés dans les fichiers `.md` du dépôt, liste avec fichier et ligne ; rien n'est corrigé (décision 243) | — | fusionnée |
| P2-889 | code | NER local, étape 1 : script de mesure prêt à lancer pour P2-625 (`bench/ner_ouverts/`, GLiNER2-PII et OpenAI Privacy Filter), testé sans réseau avec un faux modèle ; aucune intégration (décision 244) | — | fusionnée |
| P2-890 | spec | NER local, étape 1 : fiches des candidats de 2026 (licence des poids et des données, français, taille, ONNX) contre les conditions STOP de `agent/specs/P2-01.md` § 5, et voies d'exécution depuis Dart (décision 244) | — | fusionnée |
| P2-891 | mesure | NER local, étape 1 : référence à battre rejouée sur `main` (`Ecluse.redact`, trois corpus flous) et plafond du gain qu'un NER parfait pourrait apporter (décision 244) | — | fusionnée |
| P2-892 | mesure | NER local, étape 1 : corpus de décision indépendant, où `Ecluse.redact` laisse encore passer des noms et des adresses ; figé avant toute mesure d'un modèle (T1 de `agent/specs/P2-890.md`) (décision 245) | — | fusionnée |
| P2-893 | code | NER local, étape 1 : ajouter `E3-JSI/gliner-multi-pii-domains-v1` à `bench/ner_ouverts/`, et y brancher le corpus de P2-892 (T3 de `agent/specs/P2-890.md`) (décision 245) | P2-889, P2-892 | fusionnée |
| P2-894 | code | E-mail dicté sans ponctuation : 48,2 % des caractères en clair, 0 / 80 trouvé (fiche 1 du § 5 de `agent/specs/P2-856.md`) (décision 245) | — | fusionnée |
| P2-895 | mesure | Texte sorti d'un OCR : taux en clair des formes montrées par `packages/ecluse_demo/DOCUMENT-SCANNE.md` § 2 (téléphone sans libellé connu, code postal avec « O », SIRET coupé, NIR avec « S », « Mrne ») (décision 245) | — | fusionnée |
| P2-896 | code | Démo : le message des parties non lues cite aussi le suivi des modifications ; `LIMITES.md` dit ce qui n'est pas lu dans un `.odt` et un `.docx` depuis P2-875 (décision 245) | — | fusionnée |
| P2-897 | code | `.odt` : une image incluse en base64 (`office:binary-data`) est lue comme du texte et part au LLM ; ne plus la lire (vu par P2-866, #1394) (décision 246) | — | fusionnée |
| P2-898 | code | Tests des exemples `ecluse_ingest` et `ecluse_redact` : délai de 30 s dépassé une fois en CI ; délai de deux minutes pour ces deux tests seulement (décision 246) | — | fusionnée |
| P2-899 | code | « Nom : Marchetti » seul sur sa ligne, sans « Prénom : » à côté, sort en clair ; masquer le nom derrière « Nom : », « Nom de famille : », « Patronyme : » (`agent/specs/P2-891.md` § 6) (décision 247) | — | fusionnée |
| P2-900 | code | « Avis du Prof. Marchetti » et « transmis à J. Marchetti » : nom en clair derrière « Prof. » et derrière une initiale (10 / 10 chacun, `agent/specs/P2-891.md` § 4) (décision 247) | P2-899 | fusionnée |
| P2-901 | code | « L'infirmière Marchetti a fait le pansement. » : patronyme à capitale en clair derrière un métier (10 / 10, `agent/specs/P2-891.md` § 4) (décision 247) | — | fusionnée |
| P2-902 | code | Suite de P2-845 : « née », « épouse », « veuve », « dit », « alias », « Madame », « Monsieur » d'une cellule n'établissent plus un patronyme ; le mot d'une cellule n'est plus rattrapé en minuscules quand la colonne ne contient pas des personnes (décision 247) | P2-845 | fusionnée |
| P2-903 | code | Nom coupé par une fin de ligne entre le prénom et le patronyme, ou après le trait d'union : « [NOM_1]⏎Durand » (environ 160 / 200 en clair, `agent/specs/P2-882.md` § 2) (décision 247) | P2-877 | fusionnée |
| P2-904 | code | Courriel coupé par une fin de ligne, produit par de vrais PDF : 200 / 200 en clair selon l'endroit (`agent/specs/P2-882.md` § 2 et 3) (décision 247) | — | fusionnée |
| P2-905 | doc | LIMITES.md : formes de noms encore en clair (`agent/specs/P2-891.md` § 4), données coupées par une fin de ligne (`agent/specs/P2-882.md`), « Allard Solène » en casse de titre non corrigé et pourquoi (`agent/specs/P2-884.md`) (décision 247) | — | fusionnée |
| P2-906 | code | « Centre hospitalier de Vesoul » (C majuscule, h minuscule, graphie courante) et « Centre hospitalier universitaire de X » sortent en clair, 200 / 200 ; masquer (fiches A et B du § 6 de `agent/specs/P2-882.md`) (décision 247) | — | fusionnée |
| P2-907 | code | Date de naissance coupée entre « né » et « le » par une fin de ligne : 200 / 200 en clair (fiche E du § 6 de `agent/specs/P2-882.md`) (décision 247) | — | fusionnée |
| P2-908 | mesure | Texte tout en minuscules, civilité suivie d'un prénom inconnu ou de deux mots de nom : coût en masquages à tort d'un second mot masqué, avant toute fiche `code` (`agent/specs/P2-886.md` § 3) (décision 248) | — | fusionnée |
| P2-909 | doc | README et `bench/ARTICLE.md` : dire à côté des bons chiffres que, sur un corpus écrit sans connaître les détecteurs, un tiers des caractères de noms et d'adresses passe encore (`agent/specs/P2-892.md`) (décision 248) | P2-892 | fusionnée |
| P2-910 | mesure | Second corpus indépendant, pour les autres types : établissement, téléphone, courriel, date de naissance, NIR, IBAN ; même méthode que P2-892 (décision 248) | P2-892 | fusionnée |
| P2-911 | code | Adresses en clair : « 87, rue X à Ville », lieu-dit ou hameau, « résidence …, bât. C » (17,2 à 17,3 % des caractères d'adresse sur le corpus de P2-892) (décision 248) | P2-913 | fusionnée |
| P2-912 | doc | `bench/ETAT.md` remis à jour : rejeu complet de `bench/etat.sh` sur `main`, chaque chiffre périmé corrigé avec la tâche qui l'explique (décision 249) | — | fusionnée |
| P2-913 | code | Règle générale des chevauchements : un caractère couvert par une entité écartée reste couvert ; corrige « habite 12 rue des lilas 25000 besançon a.b@exemple.fr » (nom du courriel en clair, 200 / 200 sur `main`) et la cause commune des verdicts bloquants de #1398, #1412 et #1424 (décisions 251 et 252) | — | fusionnée |
| P2-914 | code | Suite de P2-877 : « Née », « Né », « Âgée », « Âgé » et les participes courants du soin et du dossier ne sont plus pris pour un patronyme derrière un prénom rare (« Solène Née le… », sonde de #1403) (décision 251) | P2-877 | fusionnée |
| P2-915 | code | Mesure des NER : choix du seuil selon la décision 250 (au plus 1 % des témoins touchés, puis fuite la plus basse), conditions « tenu / non tenu », fuite par forme de nom (décision 251) | P2-893 | fusionnée |
| P2-916 | code | Texte sorti d'un OCR : NIR lu avec « S » pour 5 (200 / 200 en clair) et « Mrne » pour « Mme » (200 / 200) (fiches A et B de `agent/specs/P2-895.md`) (décision 251) | — | fusionnée |
| P2-917 | code | « Sa date de naissance est le 12/03/1950 » sort en clair (10 / 10, `agent/specs/P2-910.md`) (décision 251) | — | fusionnée |
| P2-918 | code | Établissements ordinaires en clair : « maison de santé de X », « résidence autonomie X », « CCAS de X », puis « C.H. de X » et « Ehpad de X » (`agent/specs/P2-910.md`) (décision 251) | P2-906 | fusionnée |
| P2-919 | code | Colonnes « Patient », « Résident », « Agent », « Salarié », « Nom usuel », « Bénéficiaire » lues comme des colonnes de noms : 79 à 88 patronymes sur 100 en clair (`agent/specs/P2-873.md`) (décision 251) | P2-902 | fusionnée |
| P2-920 | code | Suite de P2-901 : derrière un métier, ne plus prendre pour un nom un mot de spécialité, de grade, de matériel, une étiquette (« Médecin Tél : ») ni une particule seule (« L'infirmière Des Quorvaux » laisse le patronyme en clair) (décision 252) | P2-901 | fusionnée |
| P2-921 | code | Adresse coupée par une fin de ligne dans la voie, ou entre le code postal et la commune : règle V1 + C1 de `agent/specs/P2-880.md` § 4 (décision 252) | P2-913 | fusionnée |
| P2-922 | mesure | Démo jouée de bout en bout sur dix textes de rendez-vous (note de transmission, courrier, planning, mail RH, compte rendu) après les fusions du 22 décembre : ce qui reste en clair, ce qui est masqué à tort, texte par texte (décision 253) | — | fusionnée |
| P2-923 | code | « Centre hospitalier » suivi d'une fin de ligne puis du nom, « … régional universitaire / intercommunal / spécialisé de X » et « Centre hospitalier Louis Pasteur » (sans « de ») : 200 / 200 en clair (suite de P2-906) (décision 253) | P2-906 | fusionnée |
| P2-924 | mesure | Test de propriété permanent : phrases composées au hasard, `main` contre une branche, aucun caractère démasqué ; outil versionné utilisable par les agents et les sondes (décision 253) | — | fusionnée |
| P2-925 | code | « 18 Grande Rue », « 4 petite rue » : voie précédée d'un adjectif, en clair 8 / 8 avec ou sans code postal (fiche 1 du § 7 de `agent/specs/P2-922.md`) (décision 254) | P2-913 | fusionnée |
| P2-926 | code | Nom d'établissement derrière « unité », « service », « Association », « SARL », « pharmacie », « Centre médico-psychologique » : 36 / 36 en clair (fiche 2 du § 7 de `agent/specs/P2-922.md`) (décision 254) | P2-918 | fusionnée |
| P2-927 | code | « c'est » en tête de ligne, « Coucou », « Hello », « Cher » masqués avec le nom (fiche 3 du § 7 de `agent/specs/P2-922.md`) (décision 254) | — | fusionnée |
| P2-928 | code | Démo : l'encart « Ce que disent les mesures » affiche à côté de « 100 % » les chiffres du corpus indépendant et ceux des dix textes de P2-922 (décision 254) | — | fusionnée |
| P2-929 | code | Suite de P2-878 : derrière « NOM Prénom », ne plus avaler une étiquette ou un sigle en capitales (« TEL Solène », « ALLERGIES Solène »), sans démasquer le prénom (décision 254) | P2-878 | fusionnée |
| P2-930 | code | Une commune écrite exactement (« Lure ») n’est plus calculée sur une autre (« Luré ») : le risque affiché peut être sous-estimé (décision 255) | — | fusionnée |
| P2-931 | code | Démo : l’explication et le panneau disent la même chose des généralisations possibles (décision 255) | P2-930 | fusionnée |
| P2-932 | mesure | Où passe le temps du contrôle de fin de tâche (suite de tests, garde de couverture) ; rien n’est corrigé (décision 255) | — | fusionnée |
| P2-933 | doc | `LIMITES.md` : masquages à tort acceptés par la décision 255, e-mail dicté au point perdu (décision 255) | — | fusionnée |
| P2-934 | code | Prénom seul après une salutation en minuscules (« bonjour julien, ») : 60 / 60 en clair (décision 255) | — | fusionnée |
| P2-935 | code | Salutation encore avalée avec le nom (« Oui, Cher X, », « Chers X, ») : 50 / 50 (décision 255) | P2-934 | fusionnée |
| P2-936 | code | Établissements avec article, sans « de » (« Ehpad Les X », « CCAS Les X ») : 200 / 200 en clair (décision 255) | — | fusionnée |
| P2-937 | code | Abréviations à points et usage familier (« C.H.U. de X », « E.H.P.A.D. X », « hosto de X ») : 200 / 200 en clair (décision 255) | P2-936 | fusionnée |
| P2-938 | code | « Prénom LE NOM » (« Tymea LE MALVAUX ») : patronyme en clair 200 / 200 (décision 255) | — | fusionnée |
| P2-939 | code | « NOM ÉTIQUETTE Prénom » (« ALLARD ALLERGIES Solène ») : patronyme en clair 200 / 200 (décision 255) | P2-938 | fusionnée |
| P2-940 | mesure | E-mail dicté : autres formes encore en clair (arobase dictée et point perdu, prénom hors liste devant la partie locale) (décision 255) | — | fusionnée |
| P2-941 | code | Date ou quantité après un NIR ou un IBAN masquée en téléphone : réduire sans rien découvrir (décision 255) | — | fusionnée |
| P2-942 | code | « Vandœuvre » coupé au « œ » : « EHPAD Les X de Vandœuvre-lès-Nancy » laisse « œuvre-lès-Nancy » en clair (décision 256) | — | fusionnée |
| P2-943 | code | Lieu-dit, hameau, « bât. C » d’une résidence : 200 / 200 en clair (reste de P2-911) (décision 256) | P2-911 | fusionnée |
| P2-944 | code | Courriel coupé avant le point de la partie locale (« camille⏎.martin@… ») : 200 / 200 en clair (décision 256) | P2-904 | fusionnée |
| P2-945 | code | Tests de coût instables : deux CI rouges le 23 décembre sans défaut du code (`cout_helper_test.dart`) (décision 256) | — | fusionnée |
| P2-946 | code | Prénom après une salutation et suivi d’un mot (« bonjour julien pour info ») : 20 / 20 en clair par forme (décision 256) | P2-934 | fusionnée |
| P2-947 | doc | `LIMITES.md` : masquages à tort acceptés par la décision 256 et formes restant en clair (décision 256) | P2-931 | fusionnée |
| P2-948 | doc | Index des rapports de `agent/specs/` : un titre et une phrase par fichier (agent gratuit) (décision 256) | — | fusionnée |
| P2-949 | code | Téléphone juste après un NIR à clé 01 à 09 : ses deux derniers chiffres restent en clair, 200 / 200 (décision 257) | P2-941 | fusionnée |
| P2-950 | code | Établissement entre guillemets (« Ehpad « Les X » ») : 200 / 200 en clair par type (décision 257) | P2-937 | fusionnée |
| P2-951 | mesure | Masquages à tort de « type d’établissement + article + nom commun » sur des textes de travail (décision 257) | — | fusionnée |
| P2-952 | code | Garde de couverture : compiler le banc une fois par arbre (environ 6 minutes de moins par garde, estimation) (décision 257) | P2-932 | fusionnée |
| P2-953 | code | Voie en minuscules sans code postal (« il habite 18 rue des lilas ») : 40 / 40 en clair (décision 257) | P2-921 | fusionnée |
| P2-954 | code | E-mail dicté, partie locale d’un seul mot ou collée (« zanmin arobase example point fr ») : 160 / 160 en clair (décision 258) | P2-940 | fusionnée |
| P2-955 | code | E-mail dicté, point perdu avec « arobase » dictée : nom en clair 160 / 160 (décision 258) | P2-954 | fusionnée |
| P2-956 | code | E-mail dicté : « arrobase », « a robase », « tiret », « tiret du bas » et virgules de transcription : 160 / 160 en clair (décision 258) | P2-955 | fusionnée |
| P2-957 | code | Initiale et patronyme sans mot introducteur (« J. X a rappelé ») : 113 / 200 en clair (décision 258) | P2-900 | fusionnée |
| P2-958 | mesure | Tableaux de personnes refusés comme ambigus depuis P2-919 : quelles formes, et le refus est-il lisible dans la démo (décision 258) | P2-919 | fusionnée |
| P2-959 | code | « Prénom DE / DU / DE LA / VAN NOM » (prénom hors des listes) : patronyme en clair 200 / 200 (décision 259) | P2-939 | fusionnée |
| P2-960 | code | Mention suivante d’un nom à article (« LE MALVAUX sort demain ») après « Tymea LE MALVAUX » : 200 / 200 en clair (décision 259) | P2-959 | fusionnée |
| P2-961 | code | « l’EHPAD la … », « résidence autonomie les … », « centre médico-psychologique le … » : article et nom commun en minuscules masqués à tort, 49 / 240 (décision 260) | P2-950 | reportée |
| P2-962 | mesure | « œ » et « Œ » absents des classes de lettres des autres détecteurs : noms et adresses coupés (décision 260) | P2-942 | fusionnée |
| P2-963 | mesure | `bench/ETAT.md` rejoué après les décisions 256 à 260 (décision 260) | P2-952 | fusionnée |
| P2-964 | code | « Prof X⇥Mme Y » : les deux noms pris en un seul empan, le dossier oublie Y et le laisse en clair dans la pièce suivante (décision 261) | P2-957 | fusionnée |
| P2-965 | code | `compare_aleatoire.sh` : comparer aussi des dossiers de deux pièces, avec les formes ajoutées depuis la décision 256 (décision 261) | P2-963 | fusionnée |
| P2-966 | code | Démo : afficher le motif quand un tableau est refusé, au lieu de « Erreur interne » (décision 261) | P2-958 | fusionnée |
| P2-967 | code | Étiquette de formulaire suivie d’un mois ou d’une commune masquée comme prénom (« DATE Mai 2026 », « CONTACT Valence ») (décision 261) | P2-939 | fusionnée |
| P2-968 | code | Téléphone à séparateurs mêlés derrière une clé (« 05 06 39.98.41 27 ») : ses derniers chiffres en clair, 9 / 9 (décision 261) | P2-949 | fusionnée |
| P2-969 | code | Tableau bien formé avec un guillemet seul (« 24" », « " » pour idem) refusé 400 / 400 (décision 261) | P2-966 | fusionnée |
| P2-970 | code | E-mail dicté : « point » perdu dans la partie locale, et « marie.durand arobase … » dont le prénom reste lisible (décision 261) | P2-964 | fusionnée |
| P2-971 | code | Voie à « œ » coupée (« 1 rue du Sacré-Cœur » → « [ADRESSE_1]œur ») : 200 / 200 (décision 262) | P2-953 | fusionnée |
| P2-972 | code | Métier suivi d’un patronyme à « œ » (« L’infirmière Lebœuf » → « [NOM_1]œuf ») : 200 / 200 (décision 262) | P2-962 | fusionnée |
| P2-973 | code | Patronyme à « Œ » initial derrière « le dossier de », « à la demande de », « entretien avec » : 200 / 200 en clair (décision 262) | P2-964 | fusionnée |
| P2-974 | code | Cinq caractères lus comme un code postal d’OCR devant un mot ordinaire (« … 70170 o noté ») : adresses masquées à tort 8 → 23 sur 5 000 (décision 262) | P2-968 | abandonnée (décision 268) |
| P2-975 | code | Sas local : dire pourquoi un tableau ambigu est refusé, comme la démo (décision 262) | P2-966 | fusionnée |
| P2-976 | code | Noms oubliés derrière un titre depuis P2-900, en texte seul et en dossier ; même coupure derrière « Dr », « Pr », « M. », « Mme » (décision 263) | P2-964 | fusionnée |
| P2-977 | code | Téléphone derrière une date sans année ou une heure (« Rappel le 03/05 06 39 98 41 27 ») : derniers chiffres en clair, 200 / 200 (décision 263) | P2-968 | fusionnée |
| P2-978 | code | « NOM ÉTIQUETTE Prénom » avec un prénom accentué (« ALLARD ALLERGIES Hélène ») : patronyme en clair 200 / 200 (décision 263) | P2-967 | fusionnée |
| P2-979 | doc | `LIMITES.md` : compléments des décisions 260 à 263 (décision 263) | P2-965 | fusionnée |
| P2-980 | mesure | Version 0.1 : ce qui bloque aujourd’hui une publication, paquet par paquet (décision 263) | — | fusionnée |
| P2-981 | mesure | Masquages à tort sur des textes de travail ordinaires, avant et après les décisions 256 à 264 (décision 264) | — | fusionnée |
| P2-982 | spec | Lecture des présentations .pptx et .odp par `ecluse_ingest` (décision 264) | P2-981 | fusionnée |
| P2-983 | code | Mod Claude Code : afficher le motif d’un tableau refusé (422), au lieu de « le moteur local n’a pas répondu » (décision 265) | P2-975 | fusionnée |
| P2-984 | code | Guillemet seul dans l’EN-TÊTE d’un tableau : tout le tableau est ignoré et les noms partent en clair (décision 265) | P2-969 | fusionnée |
| P2-985 | code | Nom lu derrière un métier seul (« L’infirmière Quorvaux ») : oublié dans la pièce suivante d’un dossier (« Vu Quorvaux lundi. » en clair) (décision 265) | P2-971 | fusionnée |
| P2-986 | doc | Installer Écluse aujourd’hui : mode d’emploi par `git:` et exemple de README qui compile (décision 265) | P2-980 | fusionnée |
| P2-987 | mesure | Mentions de licence à livrer par paquet : inventaire des sources de `ecluse_reference` et `ecluse_redact` (décision 265) | P2-986 | fusionnée |
| P2-988 | mesure | Noms laissés en clair dans des textes de travail (33 mots sur 467) : lesquels, et par quelle règle les fermer (décision 266) | P2-981 | fusionnée |
| P2-989 | code | Texte en capitales : la civilité avale les mots qui suivent le nom (« MME X REFUSE L’AIDE ») : 22 mots sur 63 masqués à tort (décision 266) | P2-976 | fusionnée |
| P2-990 | code | Mot voisin pris avec un prénom : « CONGÉS DE NOËL », « Toilette⇥Germaine », « Selon Didier » : 33 mots sur 63 masqués à tort (décision 266) | — | fusionnée |
| P2-991 | code | Téléphone derrière deux nombres quelconques (« Chambre 03 72 06 39 98 41 27 ») : derniers chiffres en clair, 200 / 200 (décision 267) | P2-977 | fusionnée |
| P2-992 | code | « À LA DEMANDE DE LORET ÉPOUSE MARC » : la préposition « DE » masquée avec le nom (décision 267) | P2-960 | fusionnée |
| P2-993 | mesure | Corpus de pièges écrit à l’aveugle pour deux règles simulées : patronyme après une préposition, prénom seul hors début de phrase (décision 268) | P2-988 | fusionnée |
| P2-994 | doc | Écrire dans `LIMITES.md` les trois limites relevées par P2-988 (décision 268) | P2-988 | fusionnée |
| P2-995 | mesure | Sur-masquage : second corpus, des documents entiers, pour que l’indicateur suivi par le mainteneur bouge vraiment (décision 268) | P2-988 | fusionnée |
| P2-996 | doc | Mentions de source : corriger `NOTICE`, `DATA_SOURCES.md` et le README de `ecluse_reference`, ajouter les mentions de `ecluse_redact` (décision 269) | P2-987 | fusionnée |
| P2-997 | doc | README et commentaires de `ecluse_redact` en retard sur le code : nombre de détecteurs, sorties d’exemple, fragments non compilés (décision 269) | P2-986 | fusionnée |
| P2-998 | mesure | Durée de `Ecluse.redact` depuis les lectures multiples : `a596cfe` contre `main`, par type de texte et par taille (décision 269) | P2-976 | fusionnée |
| P2-999 | code | « David B. Nilsson », « Mme Solène K. Quorvaux » : patronyme en clair derrière une initiale centrale, même avec une civilité (décision 269) | P2-976 | fusionnée |
| P2-1000 | code | « Jean Paul Quorvaux », « Brigitte Thomas Salmon » : patronyme en clair derrière deux prénoms sans civilité (décision 269) | P2-999 | fusionnée |
| P2-1001 | code | Nom derrière un libellé de champ : `{"nom": "Quorvaux"}`, `nom=Quorvaux;`, `<nom>…</nom>`, « Bénéficiaire : Quorvaux » (décision 269) | — | fusionnée |
| P2-1002 | code | Courriel à lettre accentuée coupé : « hélène.quorvaux@exemple.fr » → « hélè[EMAIL_1] » (décision 269) | — | fusionnée |
| P2-1003 | mesure | Prénom inconnu derrière un introducteur fort (« Je soussigné, Charlie T. Ward », « notre client, Susi Hörle ») : gain et coût (décision 269) | P2-993 | fusionnée |
| P2-1004 | code | Complément d’adresse entre la voie et le code postal : « 12 rue des Lilas, appartement 14, 70000 Vesoul » : « appartement 14 » en clair (décision 269) | P2-943 | fusionnée |
| P2-1005 | code | Téléphone étranger à indicatif : « +31(0)55-1120314 » en clair (décision 269) | P2-991 | fusionnée |
| P2-1006 | code | Mot de passe, code PIN et code d’accès derrière leur libellé masqués (« Mot de passe : Tulipe!2026 ») (décision 270, choix du mainteneur) | — | fusionnée |
| P2-1007 | code | Numéro de carte bancaire masqué, date d’expiration et CVV compris (décision 270, choix du mainteneur) | P2-1006 | fusionnée |
| P2-1008 | code | BIC masqué (décision 270, choix du mainteneur) | P2-1007 | fusionnée |
| P2-1009 | code | Prénom seul de la table INSEE, hors début de phrase, sans les mois, les jours ni les fêtes (décision 270) | P2-993 | fusionnée |
| P2-1010 | mesure | « J. Nom » en cellule de planning ou en liste : combien partent en clair, sur un corpus à l’aveugle (décision 270) | P2-995 | fusionnée |
| P2-1011 | code | Tableau dont les lignes finissent et commencent par un chiffre (`Chambre;Nom;GIR`) : entièrement en clair dès deux lignes, sans refus (décision 271) | P2-984 | fusionnée |
| P2-1012 | code | Adresses IP sans libellé et IPv6, coordonnées GPS (décision 271) | — | fusionnée |
| P2-1013 | code | Identifiant de client, de salarié ou d’utilisateur derrière son libellé, lettres comprises (« ID client : G4198U798 », « matricule EMP212968 ») (décision 271) | P2-1001 | fusionnée |
| P2-1014 | code | Jetons et clés d’accès sans préfixe connu, derrière un libellé ou dans un champ (décision 271) | P2-1006 | fusionnée |
| P2-1015 | code | Compte bancaire étranger ou numéro de routage derrière son libellé (« BBAN », « numéro de compte », « routage », « account ») (décision 271) | P2-1008 | fusionnée |
| P2-1016 | code | Adresse étrangère : « 445 Renskedreef, Apt. 938 », « Ringstigen 46, 59136 Karlskrona » (décision 271) | P2-1004 | fusionnée |
| P2-1017 | code | Date de naissance en libellés anglais ou techniques et au format AAAA-MM-JJ (décision 271) | — | fusionnée |
| P2-1018 | code | Pièces d’identité étrangères ou à libellé long : passeport, permis de conduire, numéro de sécurité sociale étranger (décision 271) | P2-1015 | fusionnée |
| P2-1019 | spec | Masquage étendu en option : dates, heures, organisations et lieux (décision 271) | — | fusionnée |
| P2-1020 | code | Lieu-dit, hameau, bâtiment d’une résidence : étiquettes et rubriques vides masquées à tort (sonde sur #1540) (décision 272) | P2-943 | fusionnée |
| P2-1022 | code | « J. Nom » répété dans une colonne de planning ou une liste (décision 272) | P2-1010 | reportée (décision 273) |
| P2-1023 | code | Masquage étendu en option, 1 : socle, dates et heures (décision 273) | P2-1019 | fusionnée |
| P2-1024 | code | Masquage étendu en option, 2 : communes et pays (décision 273) | P2-1023 | fusionnée |
| P2-1025 | code | Masquage étendu en option, 3 : organisations (décision 273) | P2-1023 | fusionnée |
| P2-1026 | mesure | « J. Nom » en liste : règle gardée par un en-tête de personnes, ou par le lexique de mots courants (décision 273) | P2-1010 | fusionnée |
| P2-1027 | code | Prénom inconnu suivi d’une initiale, ou nom derrière « représenté(e) par » (« Je soussigné, Charlie T. Ward ») (décision 273) | P2-999 | fusionnée |
| P2-1028 | code | Capitales : « À. » suivi d’un mot fait prendre ce mot pour un nom, repris dans tout le texte (décision 273) | P2-998 | fusionnée |
| P2-1029 | code | Mot ordinaire pris pour un patronyme derrière une initiale (« Claire L. Tél : … », planning, soins, fonction) (sonde sur #1553) (décision 273) | P2-999 | fusionnée |
| P2-1030 | code | Nombres pris pour une adresse IP ou des coordonnées : versions annoncées, taux, dosages, `a1::b2` (sonde sur #1561) (décision 274) | P2-1012 | fusionnée |
| P2-1031 | code | Complément d’adresse sur sa propre ligne : « 7 impasse des Charmilles⏎Bâtiment C⏎70160 Port-sur-Saône » (décision 274) | P2-1004 | fusionnée |
| P2-1032 | code | Donnée personnelle derrière « jeton », « token » ou « secret » : typée `secret`, elle n’est plus restaurée (sonde sur #1567) (décision 275) | P2-1014 | fusionnée |
| P2-1033 | code | Colonne « Matricule », « ID client », « customer_id » d’un tableau : 200 / 200 en clair (décision 275) | P2-1013 | fusionnée |
| P2-1034 | code | Courriel accentué, restes de #1557 : nom appris par le dossier oublié, deux adresses collées (décision 275) | P2-1002 | fusionnée |
| P2-1035 | code | Nom à « Œ », reste de #1530 : adresse dont la voie porte « œ » démasquée en partie (décision 275) | P2-973 | fusionnée |
| P2-1036 | code | Masquage étendu : temps quadratique sur les listes de nombres, formes collées, légendes du rapport DPO (sonde sur #1572) (décision 276) | P2-1023 | fusionnée |
| P2-1037 | code | Démo : une case par famille du masquage étendu, éteintes par défaut (décision 276) | P2-1036, P2-1046 | fusionnée |
| P2-1038 | mesure | Les 28 mots encore masqués à tort, et les mots de noms encore en clair : par quelle règle, et quoi faire (décision 277) | P2-989 | fusionnée |
| P2-1039 | code | Capitales : « MME X DEMANDE LE KINÉ », « DR SOLANGE PERD LE FIL » : verbe encore pris avec le nom (décision 277) | P2-1038 | fusionnée |
| P2-1040 | code | Nom à initiale centrale : « Vu Margit G. Åkesson lundi » en clair (décision 278) | P2-960 | fusionnée |
| P2-1041 | code | Nom inconnu derrière un rôle : « Partie emprunteuse : », « Émetteur : », « Titulaire de la police : », « Nous, X, déclarons », « notre client, X, dont » (décision 278) | P2-1040 | fusionnée |
| P2-1042 | code | Mot élidé ou « comme » pris avec un prénom seul : « Nora s’est blessée. Elle s’est endormie. » → « [NOM_1] blessée. Elle [NOM_1.2] endormie. » (décision 278) | P2-1009 | fusionnée |
| P2-1043 | code | Mot de métier, verbe ou préposition pris DEVANT le nom (décision 278) | P2-1039 | fusionnée |
| P2-1044 | code | Courriel accentué, derniers restes : mot ordinaire appris devant « Nom-andré@ », adresses collées dont l’accent est loin du « @ » (décision 278) | P2-1034 | fusionnée |
| P2-1045 | code | Colonnes « Nom_Abonné », « Prénom_Abonné », « nom_client » d’un tableau : le patronyme part en clair (décision 278) | P2-992 | fusionnée |
| P2-1046 | code | Masquage étendu, communes et pays : mots courants pris pour des lieux (« Passer à Table », « AIDE A LA MARCHE ») (décision 280) | P2-1024 | fusionnée |
| P2-1047 | code | Capitales : « NORA S’EST BLESSÉE. ELLE S’EST ENDORMIE. » masque encore « S’EST » (décision 280) | P2-1042 | fusionnée |
| P2-1048 | code | Dossier : « Kaïs VAN NOM » appris en deux morceaux, la mention suivante part en clair (33 / 200) (décision 280) | P2-960 | fusionnée |
| P2-1049 | code | Code de sécurité d’une carte et code PIN derrière leur libellé (« CVV : 993 », « code de sécurité de la carte : 764 », « accountPin ») (décision 281) | P2-1014 | fusionnée |
| P2-1050 | code | Identifiant de salarié derrière son libellé : « ID de l’employé : Ra-2757 », « employee_id : EMP632471 », « Employé(e)-ID » (décision 281) | P2-1013 | fusionnée |
| P2-1051 | code | Fin d’adresse encore en clair : « …, Apt. 48 », « Piso 9 », « Studio 84C », « Puerta 5 », et la ville derrière (décision 281) | P2-1016 | fusionnée |
| P2-1052 | code | Téléphone derrière « Téléphone : » à longueur inhabituelle : « 016352683 », « (05636) 12047 », « +33 123 456 789 » (décision 281) | P2-1005 | fusionnée |
| P2-1053 | mesure | Troisième corpus de travail à l’aveugle : les 655 et les 630 textes ont tous deux servi à régler des règles (décision 281) | P2-1043 | fusionnée |
| P2-1054 | code | Capitales : second nom en clair derrière « NÉE », « ÉPOUSE », « SON FILS », « SA SŒUR » : « MME VERDELLET ODILE NÉE LE GOFF » (décision 281) | P2-1039 | fusionnée |
| P2-1055 | mesure | Masquage étendu, toutes familles allumées ensemble : ce que perd et gagne un texte de travail (décision 282) | P2-1025, P2-1046 | fusionnée |
| P2-1056 | code | IBAN suivi d’un mot : la première lettre du nom est avalée (« … 7890 18 Maillard » → « [IBAN_1]aillard ») (décision 282) | P2-1015 | remplacée par P2-1074 |
| P2-1057 | code | Nom d’un seul mot derrière un rôle : « Titulaire : Quorvaux », « Émetteur : Ostrom » (décision 282) | P2-1041 | reportée |
| P2-1058 | code | « ID patient », « ID résident », « ID du bénéficiaire », « l’ID client est X12345 » en clair (décision 283) | P2-1050 | fusionnée |
| P2-1059 | code | Code postal lu au milieu d’un code : « N° X12345 fin » → « N° X[ADRESSE_1] » (décision 284) | P2-1058 | fusionnée |
| P2-1060 | code | Mot isolé pris pour une ville derrière un complément : « 12 rue des Lilas, Porte 3, Urgent. » (décision 284) | P2-1051 | fusionnée |
| P2-1061 | code | Téléphone étranger de 9 chiffres : les deux derniers en clair devant un nombre (« +48 605 786 14 62 12 mars » → « [TELEPHONE_1] 62 12 mars ») (décision 285) | P2-1005 | fusionnée |
| P2-1062 | code | Coût d’un long texte chargé en noms : 34 s à 48 000 caractères, 46 s à 64 000 (décision 285) | P2-1055 | fusionnée |
| P2-1063 | code | Restes du second nom en capitales : « VEUVE DROUVIER » en tête, seconde mention de « L’HERMITE », suite inconnue (« SON FILS ZAVRILLEC MENUISIER ») (décision 285) | P2-1054 | fusionnée |
| P2-1064 | code | Textes en capitales : les mots ordinaires y sont masqués bien plus souvent qu’en prose (2,7 % contre 0,1 %) (décision 285) | P2-1053, P2-1054 | remplacée par P2-1075 |
| P2-1065 | code | Tableaux : « Nom du client », « Nom de l’abonné », « Nom_Adhérent », « Nom_Élève », « Nom_Employé », « Nom_Bénéficiaire », « Nom_Aidant », « Nom_Locataire » en clair (décision 286) | P2-1045 | fusionnée |
| P2-1066 | code | Coût : le détecteur de courriel lit tout le texte à chaque relecture (décision 287) | P2-1062 | fusionnée |
| P2-1067 | spec | Coût : les lectures additives sans relire tout le texte (décision 287) | P2-1062 | fusionnée |
| P2-1068 | code | Démo : prévenir qu’un long texte prendra du temps (décision 287) | P2-1037 | fusionnée |
| P2-1069 | code | « Prénom I. Nom » : la seconde mention dans le même texte reste en clair (« Vu Margit G. Åkesson lundi. Åkesson rappelle. ») (décision 287) | P2-1040 | fusionnée |
| P2-1070 | code | Formulaire à deux colonnes : « Nom client;Quorvaux » puis « Ville;Besançon » (décision 288) | P2-1065 | fusionnée |
| P2-1071 | code | Code PIN d’une personne nommée : « Code PIN de Mme Quorvaux : 1234 » en clair ; « CVV2 », « PIN code », « security code » (décision 288) | P2-1049 | fusionnée |
| P2-1072 | code | Dossier, capitales : « MME X APPELLE. » n’apprend pas X, « X RAPPELLERA. » part en clair dans la pièce suivante (50 / 50) (décision 289) | P2-1063 | fusionnée |
| P2-1073 | code | Capitales : « SA FEMME X, VUE CE JOUR. X RAPPELLERA. » : la seconde mention d’un nom simple en clair (50 / 50) (décision 289) | P2-1063 | fusionnée |
| P2-1074 | code | IBAN français tronqué derrière « IBAN » : la première lettre du nom qui suit est avalée (décision 290, remplace P2-1056) | P2-1015 | fusionnée |
| P2-1075 | code | Capitales : les mots ordinaires autour d’un nom sont masqués avec lui (11,3 % et 8,2 % des mots dans les phrases avec une personne) (décision 290, remplace P2-1064) | P2-1063 | remplacée par P2-1165 |
| P2-1076 | code | Démo : montrer le temps écoulé pendant le traitement (décision 290) | P2-1068 | fusionnée |
| P2-1077 | spec | Démo : elle ne répond plus pendant un long traitement (décision 290) | P2-1068 | fusionnée |
| P2-1078 | code | Numéro séparé de son libellé par quelques mots : « le numéro de passeport associé à cette demande est le X12345678 », « sécurité sociale (123-45-6789) » (décision 290) | P2-1018 | fusionnée |
| P2-1079 | code | Clés d’API et mots de passe : préfixes connus et libellés longs (décision 290) | P2-1014 | fusionnée |
| P2-1080 | code | Carte bancaire derrière son libellé : 15 chiffres groupés autrement, clé de Luhn fausse (décision 290) | P2-1007 | fusionnée |
| P2-1081 | code | Coût, étape 1 : un seul point de passage pour les drapeaux de lecture, sans mémoire (décision 291) | P2-1067 | fusionnée |
| P2-1082 | code | Coût, étape 2 : mémoire des requêtes aux détecteurs voisins (décision 291) | P2-1081 | fusionnée |
| P2-1083 | code | Coût, étape 3 : mémoire du détecteur de noms (décision 291) | P2-1082 | fusionnée |
| P2-1084 | code | Formulaires : libellé de personne ailleurs qu’en première ligne, libellé inconnu dans le bloc (« Médecin traitant », « Tuteur », « Mutuelle ») (décision 291) | P2-1070 | fusionnée |
| P2-1085 | code | « Prénom I. Nom », restes : capitales (« VU MARGIT G. ÅKESSON LUNDI »), titre devant (« Dr Anna K. Wróbel »), particule française (« Margit G. Le Goff »), nom doublé repris (« Åkesson-Quorvaux rappelle ») (décision 292) | P2-1069 | fusionnée |
| P2-1086 | code | Restes du second nom en capitales : « VEUVE DROUVIER » en tête, « NÉE DOS SANTOS », « VEUVE QUORVAUX BRELARD », métier pris pour un nom (« SON FILS AGRICULTEUR ») (décision 292, règles 2 à 4 de P2-1063) | P2-1063 | remplacée par P2-1133 |
| P2-1087 | code | Libellé éloigné, restes : « Le numéro de client indiqué est CL-863940 », « le matricule du salarié est le MAT-75386 » en clair ; montants et quantités masqués à tort (décision 293) | P2-1078 | fusionnée |
| P2-1088 | code | IBAN tronqué suivi de « O », « I » ou « l » (« O. Vautrin », « Olivier ») : la lecture OCR prend encore le début du mot (20 cas sur 200) (décision 293) | P2-1074 | fusionnée |
| P2-1089 | code | Clé d’API qui finit par « _ » ou « - » : lue par le détecteur, perdue par `Ecluse.redact` (3 sur 50 pour `AIza`, 2 sur 50 pour Square) (décision 293) | P2-1079 | fusionnée |
| P2-1090 | code | Démo : le compteur de temps est hors de l’écran après « Envoyer à l’IA avec ces choix » (décision 293) | P2-1076 | fusionnée |
| P2-1091 | code | Scénario de démo de 10 minutes : le remettre à jour (décision 293) | P2-1037 | fusionnée |
| P2-1092 | code | Carte bancaire à distance, restes : saut de ligne franchi, téléphone, SIREN ou numéro de voie voisin amputé, « Visa de M. Paul Durand : » et « Carte bleue » en clair, années, IMEI et colis masqués (décision 294) | P2-1080 | remplacée par P2-1114 |
| P2-1093 | code | Formulaires : « Tuteur;Harz », « Médecin traitant;Drouvier », « Personne de confiance », « Référent », « Conjoint » : la valeur est un nom et reste en clair (décision 294) | P2-1084 | fusionnée |
| P2-1094 | code | « Prénom I. Nom », restes 2 à 4 : titre devant (« Dr Anna K. Wróbel »), particule française (« Margit G. Le Goff »), nom doublé repris (« Åkesson-Quorvaux ») (décision 294) | P2-1085 | fusionnée |
| P2-1095 | code | Dossier : aucun mot grammatical (« ne », « pas », « très », « toujours ») n’est jamais appris comme nom, quel que soit le chemin (décision 295) | P2-1072 | remplacée par P2-1105 |
| P2-1096 | code | « Prénom I. Nom », faux noms : « PRENDRE B. TER BESANÇON », « Prendre B. ter Besançon » masqués, puis « Besançon » appris (décision 295) | P2-1094 | remplacée par P2-1108 |
| P2-1097 | code | Libellé éloigné, règle 2 : montants et quantités masqués à tort ; seconde valeur en clair (« est CL-863940 et MAT-75386 ») (décision 295) | P2-1087 | remplacée par P2-1100 et P2-1101 |
| P2-1098 | code | « Prénom I. Nom », restes 3 et 4 : particule française (« Margit G. Le Goff »), nom doublé repris (« Åkesson-Quorvaux ») (décision 295) | P2-1094 | règle 3 fusionnée, reste P2-1109 |
| P2-1099 | mesure | Ce que le LLM comprend d’un texte masqué : les consignes de soin gardent-elles leur sens ? (décision 295) | P2-1105 | fusionnée |
| P2-1100 | code | Libellé éloigné : la seconde valeur jointe reste en clair (« est CL-863940 et MAT-75386 ») (décision 296) | - | fusionnée |
| P2-1101 | code | Montants et quantités lisibles derrière un libellé éloigné, version stricte (décision 296) | P2-1100 | abandonnée (décision 300) |
| P2-1102 | code | Tableaux : colonne de rôle « Nom;Tuteur;Ville », règle 2 de P2-1093 (décision 297) | P2-1093 | fusionnée |
| P2-1103 | mesure | Relecture : quels mots courants un dossier apprend-il comme des noms ? (décision 297) | - | fusionnée |
| P2-1104 | code | Formulaires et tableaux : quinze autres libellés et colonnes de personnes, mesure puis règle (décision 298) | P2-1102 | fusionnée |
| P2-1105 | code | Dossier : un mot grammatical appris comme nom n’est repris qu’avec sa capitale (décision 298, remplace P2-1095) | - | fusionnée |
| P2-1106 | code | Fuite : un nom masqué derrière « Nom : », « Sa fille », « née » ou une signature reste en clair dans la pièce suivante (décision 299) | P2-1103 | fusionnée |
| P2-1107 | code | Sur-masquage : « Mme refuse la toilette », « Le docteur absent ce matin » : le verbe ou l’état en minuscules est masqué comme un nom (décision 299) | P2-1103 | remplacée par P2-1128 |
| P2-1108 | code | « Prendre B. ter Besançon », seconde construction : retirer le premier mot, garder le nom (décision 299, remplace P2-1096) | - | fusionnée |
| P2-1109 | code | Restes de P2-1098 : ses deux autres formes, après la règle 3 (décision 300) | - | fusionnée |
| P2-1110 | mesure | Coût : d’où viennent les secondes restantes sur un long document, mesure (décision 300) | P2-1083 | fusionnée |
| P2-1111 | code | Coût : la seconde lecture de P2-1105 ne relit que les lignes concernées (décision 300) | P2-1110 | abandonnée (décision 305) |
| P2-1112 | code | En capitales, le nom avale les mots qui suivent : « MME X N’A AUCUNE RESTRICTION » devient « [NOM] RESTRICTION », sens inversé (décision 301) | P2-1099 | fusionnée |
| P2-1113 | code | Les vingt libellés suivants de la mesure de P2-1104 : « Responsable », « Demandeur », « Destinataire », « Famille », « Époux », « Infirmière »… (décision 301) | P2-1104 | fusionnée |
| P2-1114 | code | Cartes bancaires à distance, reprise des trois branches de P2-1092 (décision 302) | P2-1080 | fusionnée |
| P2-1115 | code | Numéros de droits et de comptes en clair : permis, mutuelle, AMC, CAF, AME, France Travail, CESU, URSSAF (décision 302) | - | fusionnée |
| P2-1116 | code | Carte d’identité à neuf signes qui compte moins de trois chiffres : en clair (décision 302) | - | fusionnée |
| P2-1117 | code | Ancienne plaque d’immatriculation « 1234 AB 56 » derrière son libellé (décision 302) | - | fusionnée |
| P2-1118 | code | Fuite : une ligne « Établissement » dans un formulaire fait partir le nom en clair, ou refuser tout le formulaire (décision 302) | - | fusionnée |
| P2-1119 | code | « Tuteur : Quorvaux » sous une ligne « Nom : Allard » : nom seul en clair avec deux-points (décision 302) | P2-1118 | fusionnée |
| P2-1120 | code | « Anne G. Da Brumel », « Vu Dr Margit G. Le Brumel » : particule à majuscule en clair (décision 302) | - | fusionnée |
| P2-1121 | code | « J. von Hartzen passe ce matin », « Nom Bilan J. von Hartzen » : initiale et particule étrangère sans prénom (décision 302) | - | fusionnée |
| P2-1122 | code | « Numéro de dossier », « ID patient » éloignés, « numéro de compte » à préfixe : en clair (décision 302) | - | fusionnée |
| P2-1123 | code | Capitales : « APPEL DE LA VEUVE QUORVAUX CE MATIN » laisse le nom en clair (décision 302) | P2-1112 | fusionnée |
| P2-1124 | mesure | Les chiffres publiés sont-ils encore vrais ? README, ROADMAP, article, page de démo (décision 302) | - | fusionnée |
| P2-1125 | mesure | Les phrases vérifiables de `LIMITES.md` sont-elles encore vraies ? (décision 302) | P2-1124 | fusionnée |
| P2-1126 | mesure | `bench/ETAT.md` régénéré, chaque écart daté et expliqué (décision 303) | - | fusionnée |
| P2-1127 | doc | Corriger les chiffres périmés de P2-1124 : README, ROADMAP, article, page de démo (décision 303) | P2-1126 | fusionnée |
| P2-1128 | code | « Mme refuse la toilette » reste lisible, reprise de P2-1107 (décision 303) | - | remplacée par P2-1151 |
| P2-1129 | code | Coût : mémoire des détecteurs du moteur, le temps d’un appel (décision 303) | P2-1110 | fusionnée |
| P2-1130 | code | Coût : e-mails dictés, ne rien chercher sans signe (décision 303) | P2-1110 | fusionnée |
| P2-1131 | code | Fuite : « Mme Drouvier-Quorvaux est là. Quorvaux rappelle. » : une partie seule d’un nom double reste en clair (décision 303) | - | fusionnée |
| P2-1132 | code | « Mme Brelard… Brelard-Quorvaux » : nom doublé français en clair après le nom simple (décision 303) | P2-1131 | fusionnée |
| P2-1133 | code | Règle des métiers et des états de P2-1086, reprise sous un identifiant neuf (décision 304) | - | fusionnée |
| P2-1134 | code | Fuite : la lecture éloignée d’un numéro s’arrête sur une parenthèse (décision 304) | - | fusionnée |
| P2-1135 | code | Date sans libellé derrière une carte bancaire : entamée (décision 304) | - | remplacée par P2-1147 |
| P2-1136 | code | Restes de P2-1116 et P2-1117 : carte d’identité et plaque en minuscules, en groupes, ou à une distance de quelques mots du libellé (décision 304) | - | fusionnée |
| P2-1137 | code | Sur-masquage : les libellés d’un formulaire masqués comme des noms (décision 304) | P2-1119 | fusionnée |
| P2-1138 | mesure | Réponses ordinaires sous les libellés de proches et de soignants (décision 304) | P2-1137 | fusionnée |
| P2-1139 | code | « QUORVAUX BRELARD » : nom double en capitales sans particule, seconde moitié en clair (décision 304) | P2-1132 | abandonnée (décision 306) |
| P2-1140 | code | Mention sans civilité en capitales qui avale le verbe : « QUORVAUX REFUSE LA TOILETTE », « QUORVAUX RAPPELLE » (décision 304) | - | remplacée par P2-1164 |
| P2-1141 | mesure | Ce qu’un dossier propage à tort d’une pièce à l’autre (décision 304) | P2-1125 | fusionnée |
| P2-1142 | code | « J. von Hartzen consulte. Hartzen part. » : le nom à particule étrangère n’est pas repris (décision 305) | - | fusionnée |
| P2-1143 | code | « VEUVE AGRICULTEUR ZAVRILLEC », « NÉE BANQUIER, ZAVRILLEC », « SA SŒUR FLEURISTE⏎NÉE ZAVRILLEC » : nom en clair (décision 305) | - | fusionnée |
| P2-1144 | mesure | Coût : après P2-1129 et P2-1130, où passent les secondes d’un document de 64 000 caractères ? (décision 305) | P2-1130 | fusionnée |
| P2-1145 | code | Fuite : « Mme le quorvaux », « M. de quorvaux », « Mme van quorvaux » en minuscules : nom en clair (décision 306) | - | fusionnée |
| P2-1146 | code | Fuite : « Vu Mr quorvaux », « Vu M.quorvaux », « Mme «quorvaux» » en minuscules : nom en clair (décision 306) | P2-1145 | fusionnée |
| P2-1147 | code | Chevauchements : une carte lue en entier ne laisse plus un téléphone ou un RPPS déborder sur la date voisine (décision 306) | - | remplacée par P2-1161 |
| P2-1148 | mesure | Quels autres numéros restent en clair ? (décision 306) | - | fusionnée |
| P2-1149 | code | « boulevard Pasteur », « réside à Nancy » : une voie ou une commune masquée comme une personne (décision 306) | P2-1142 | remplacée par P2-1163 |
| P2-1150 | mesure | Quels noms restent en clair dans une transmission ordinaire ? (décision 306) | P2-1149 | fusionnée |
| P2-1151 | code | « Mme refuse la toilette » reste lisible, seconde reprise après la sonde de #1716 (décision 307) | - | reportée (deux sondes bloquantes, décision 310) |
| P2-1152 | code | Fuite : « Ch 7 Chevalier : selles ce matin », nom écrit derrière un numéro de chambre (décision 307) | - | remplacée par P2-1177 |
| P2-1153 | code | Fuite : « IDE BENALI », « ide benali » : nom d’un soignant derrière sa fonction abrégée (décision 307) | - | fusionnée |
| P2-1154 | code | Fuite : « sa fille yvette », « son frère, simone » en minuscules (décision 307) | P2-1146 | fusionnée |
| P2-1155 | mesure | Prénom seul dans un texte tout en minuscules : « elle réclame colette depuis ce matin » (décision 307) | P2-1152 | fusionnée |
| P2-1156 | code | Sur-masquage : « M. Petit est arrivé. Il a eu un petit malaise. » : le mot courant en minuscules est masqué (décision 307) | - | remplacée par P2-1196 |
| P2-1157 | code | Ne pas apprendre le mot de métier d’une raison sociale : « Menuiserie Lambert » (décision 307) | P2-1156 | abandonnée (décision 333) |
| P2-1158 | code | Fuite : un rang plus large que son en-tête, « Nom;Poste⏎Quorvaux;Tuteur;Drouvier », laisse les noms en clair au lieu d’être refusé (décision 307) | - | remplacée par P2-1179 |
| P2-1159 | mesure | Noms en clair dans les formes « champ, valeur » d’un export (décision 307) | P2-1148 | fusionnée |
| P2-1160 | code | Fuite : « Référent Zavrillec contacté ce jour », « Structure et Brelard » : nom derrière un rôle en prose (décision 307) | P2-1153 | abandonnée (décision 332) |
| P2-1161 | code | Une date derrière une carte bancaire n’est plus entamée, reprise après la sonde de #1739 (décision 307) | - | fusionnée |
| P2-1162 | code | Fuite : en capitales, un nom en « -AUX » n’est pas repris (« MME QUORVAUX EST LÀ. QUORVAUX RAPPELLE. ») (décision 308) | - | fusionnée |
| P2-1163 | code | « boulevard Pasteur », « réside à Nancy » ne sont plus typés NOM, reprise stricte après la sonde de #1742 (décision 308) | - | reportée (sonde bloquante, 37 régressions) |
| P2-1164 | code | En capitales, le verbe derrière un nom établi reste lisible, reprise après la sonde de #1741 (décision 308) | P2-1162 | abandonnée (trois essais, 173 régressions) |
| P2-1165 | code | En capitales, les mots ordinaires qui finissent un nom sont rendus, reprise après la sonde de #1743 (décision 308) | P2-1164 | abandonnée (gain trop faible pour son risque) |
| P2-1166 | code | Fuite : « mme du quorvaux », « mme de la quorvaux », et le second nom de « mme de marie brelin perrot » en minuscules (décision 308) | - | fusionnée |
| P2-1167 | code | Fuite : prénom seul dans un texte tout en minuscules, « elle réclame colette depuis ce matin » (décision 308) | - | fusionnée |
| P2-1168 | code | Long document : relire la règle de P2-1119 sous le témoin des colonnes de personnes (décision 308) | - | reportée (sonde bloquante, décision 313) |
| P2-1169 | spec | Seconde lecture de P2-1105 : construction à sortie identique (décision 308) | - | fusionnée |
| P2-1170 | mesure | Numéro de personne perdu d’une pièce à l’autre : « M. QUORVAUX. » puis « QUORVAUX REFUSE TOUT. » (décision 308) | - | fusionnée |
| P2-1171 | mesure | Noms en clair dans les phrases en capitales (décision 308) | - | fusionnée |
| P2-1172 | code | Fuite : « née x », « épouse x », « veuve x » en minuscules (décision 309) | P2-1154 | fusionnée |
| P2-1173 | code | Fuite : « la famille x », « les époux x », « LA FAMILLE X » (décision 309) | P2-1172 | fusionnée |
| P2-1174 | code | Fuite : numéros d’une personne soignée (séjour, venue, prélèvement, ordonnance…) (décision 309) | - | fusionnée |
| P2-1175 | code | Fuite : numéros d’un salarié (agent, badge, candidature, arrêt de travail…) (décision 309) | P2-1174 | fusionnée |
| P2-1176 | code | Fuite : numéros d’un dossier judiciaire, social ou fiscal (décision 309) | P2-1175 | fusionnée |
| P2-1177 | code | Fuite : « Ch 7 Chevalier : selles ce matin », reprise resserrée après la sonde de #1746 (décision 309) | - | fusionnée |
| P2-1178 | code | Fuite : « Quorvaux J. : pansement fait. », nom suivi d’une initiale en tête de ligne (décision 309) | - | fusionnée |
| P2-1179 | code | Fuite : un rang plus large que son en-tête, reprise de P2-1158 avec `ecluse.dart` autorisé (décision 310) | - | remplacée par P2-1216 |
| P2-1180 | mesure | Relecture des voies de fuite depuis la décision 290 : exceptions, `toString`, journaux, sérialisation du dossier (décision 310) | - | fusionnée |
| P2-1181 | mesure | Coût sur textes hostiles des règles ajoutées depuis la décision 300 (décision 310) | - | fusionnée |
| P2-1182 | code | Fuite : prénom en minuscules devant un nom à capitale, « La toilette de josette Brelard » (décision 310) | - | fusionnée |
| P2-1183 | code | Fuite : en capitales, « M. X EST LÀ. » puis, à la pièce suivante, « X A BIEN DORMI. » (décision 310) | - | fusionnée |
| P2-1184 | spec | Les patronymes de l’Insee comme preuve de nom : gain, poids, licence (décision 310) | - | fusionnée |
| P2-1185 | code | Présentations : budget commun d’octets et de balises entre les parties d’une archive (décision 310) | - | fusionnée |
| P2-1186 | code | Lire les présentations `.pptx` (décision 310) | P2-1185 | remplacée par P2-1243 |
| P2-1187 | code | Lire les présentations `.odp` (décision 310) | P2-1243 | fusionnée |
| P2-1188 | code | Présentations dans la démo et dans `LIMITES.md` (décision 310) | P2-1187 | fusionnée |
| P2-1189 | code | Fuite : « Nom : Absent », « M. Absent est venu. » (décision 310) | - | fusionnée |
| P2-1190 | code | En capitales, le dossier reprend les mots courants d’un nom homonyme (décision 310) | - | remplacée par P2-1213 |
| P2-1191 | mesure | Durée des tests et des contrôles : où passent les heures des agents ? (décision 310) | - | fusionnée |
| P2-1192 | doc | Dire ce que coûte la règle de numéro N1, et compter le numéro au scoreur (décision 310) | - | fusionnée |
| P2-1193 | mesure | Sur-masquage : intitulés de poste derrière « Curateur » ou « Mandataire » (décision 310) | - | fusionnée |
| P2-1194 | mesure | La démo de dix minutes, rejouée à froid : chaque sortie est-elle celle du scénario ? (décision 310) | - | fusionnée |
| P2-1195 | code | Sécurité : un cache de mots du détecteur de noms survit à `Dossier.fermer()` (décision 312) | - | fusionnée |
| P2-1196 | code | « Il a eu un petit malaise » reste lisible après « M. Petit », reprise après la sonde de #1758 (décision 312) | - | abandonnée (décision 334) |
| P2-1197 | code | Fuite : en capitales, nom derrière « MAÎTRE », « LE DOSSIER », « C/ », « DIRECTRICE », « KINÉ » (décision 312) | - | abandonnée (décision 332) |
| P2-1198 | code | Fuite : en capitales, « J. X » et « X P. » (décision 312) | - | fusionnée |
| P2-1199 | code | Fuite : en capitales, prénom derrière une fonction, « L’IDE JOSIANE » (décision 312) | P2-1197 | fusionnée |
| P2-1200 | code | Fuite : `nom: X` en YAML et `nom => X` (décision 312) | - | fusionnée |
| P2-1201 | code | Fuite : paire champ et valeur, `<input name="nom" value="X">`, `{"champ": "nom", "valeur": "X"}` (décision 312) | P2-1200 | fusionnée |
| P2-1202 | code | Fuite : positions fixes, SQL `INSERT`, vCard `N:`, HL7 `PID-5`, FHIR `family` (décision 312) | - | fusionnée |
| P2-1203 | code | Fuite : « La salariée X », « Le stagiaire X », « L’élève X », « Le client X » (décision 312) | - | fusionnée |
| P2-1204 | code | Fuite : « La petite X », « La jeune X », « Le couple X », « LES CONSORTS X » (décision 312) | P2-1203 | fusionnée |
| P2-1205 | mesure | Couper un texte en deux pièces d’un dossier ne doit rien démasquer (décision 312) | - | fusionnée |
| P2-1206 | code | Sur-masquage : intitulés de poste derrière un métier, « Infirmière Coordinatrice » (décision 313) | - | remplacée par P2-1250 |
| P2-1207 | code | Fuite : en capitales, « M. JEAN X DORT. X RAPPELLE. » : le nom n’est pas repris (décision 313) | - | fusionnée |
| P2-1208 | code | Fuite : « Quorvaux J. : pansement fait. Quorvaux dort. » : la seconde mention reste en clair (décision 313) | - | fusionnée |
| P2-1209 | mesure | La vue de détection colle « Matin.⏎08h00 » : quelles règles ancrées en tête de ligne ne voient plus la ligne ? (décision 313) | - | fusionnée |
| P2-1210 | code | Fuite : « Numéro de dossier » en colonne de tableau et en clé JSON ; « 123 456 789 » groupé (décision 313) | - | fusionnée |
| P2-1211 | code | Fuite : « Nom client : Menuiserie Quorvaux » laisse « Quorvaux » en clair (décision 313) | - | fusionnée |
| P2-1212 | doc | Relire un seul fichier : `packages/ecluse_ingest/README.md` (agent gratuit) (décision 313) | - | à faire |
| P2-1213 | code | En capitales, le dossier reprend les mots courants d’un nom homonyme, reprise de P2-1190 (décision 313) | - | abandonnée (sa règle, P2-1196, l’est aussi) |
| P2-1214 | mesure | Restauration attaquée : une réponse de LLM qui invente, déforme ou déplace des jetons (décision 313) | - | fusionnée |
| P2-1215 | mesure | Dossier exporté puis altéré : refus avec motif ou perte silencieuse ? (décision 313) | - | fusionnée |
| P2-1216 | code | Fuite : rang plus large que son en-tête, dernière reprise (décision 314) | - | fusionnée |
| P2-1217 | code | Sécurité : vider `AdresseDetector._communesLues` en fin d’appel (décision 314) | - | fusionnée |
| P2-1218 | code | En capitales, « MME MARTIN A MAL DORMI » devient « [NOM] DORMI » : la phrase est avalée (décision 314) | - | remplacée par P2-1334 |
| P2-1219 | mesure | Noms et numéros en clair dans des écrits de cabinet d’avocat (décision 314) | - | fusionnée |
| P2-1220 | mesure | Noms et numéros en clair dans des écrits de ressources humaines (décision 314) | - | fusionnée |
| P2-1221 | doc | Scénario de démo à jour : « Drouvier » n’est plus en clair (décision 314) | - | fusionnée |
| P2-1222 | mesure | Plusieurs lignes de rôle font-elles un formulaire ? (décision 314) | - | fusionnée |
| P2-1223 | code | Fuite : « Secteur 2⏎08h00 Quorvaux J. : … », deux lignes recollées, 200 noms sur 200 en clair (décision 315) | - | fusionnée |
| P2-1224 | mesure | Une heure ou une date devant le nom : « 08h00 Quorvaux : » (décision 315) | P2-1223 | fusionnée |
| P2-1225 | code | Fuite : deux lignes de rôle qui se suivent valent un formulaire, 513 noms sur 513 en clair (décision 315) | - | fusionnée |
| P2-1226 | code | Sur-masquage : mots ordinaires derrière un rôle dans un formulaire (décision 315) | P2-1225 | remplacée par P2-1255 |
| P2-1227 | spec | Restauration : un jeton placé dans la destination d’un lien (décision 315) | - | fusionnée |
| P2-1228 | code | Restauration : signaler les jetons coupés ou encodés (décision 315) | - | fusionnée |
| P2-1229 | code | Dossier de preuve : lier les pièces par leur empreinte (décision 315) | - | remplacée par P2-1244 |
| P2-1230 | code | Dossier de preuve : une commande qui le vérifie (décision 315) | P2-1244 | fusionnée |
| P2-1231 | code | Fuite : « la salariée quorvaux », « LE CLIENT X », « l’élève x » hors casse ordinaire (décision 315) | - | fusionnée |
| P2-1232 | code | Numéro après « Cedex », ligne vide entre code postal et commune, reprise de P2-410 (décision 315) | - | fusionnée |
| P2-1233 | code | PDF : sur-refus d’une police Type3 sans `/Resources`, reprise de P2-484 (décision 315) | - | remplacée par P2-813 (déjà corrigé) |
| P2-1234 | code | Fuite à moitié : le patronyme qui suit un prénom masqué, « Marjorie de Montrévault », « MAC AULAY Loïc » (décision 316) | - | remplacée par P2-1249 |
| P2-1235 | code | Fuite : « Visa : A. du Plessac », « Signature : H. X », « À : S. X » (décision 316) | - | fusionnée |
| P2-1236 | code | Fuite : tableau à deux colonnes « / Nom / X / » (décision 316) | - | fusionnée |
| P2-1237 | code | Un texte en « libellé : valeur » n’est pas un tableau : refus à tort (décision 316) | P2-1216 | fusionnée |
| P2-1238 | code | Fuite : « Mme la Présidente X », « M. le Bâtonnier X » (décision 316) | - | fusionnée |
| P2-1239 | code | Fuite : numéros de procédure (RG, Portalis, toque, police, dossier), 125 numéros sur 272 en clair (décision 316) | - | fusionnée |
| P2-1240 | code | Fuite : badge et poste interne derrière leur libellé, 39 sur 39 en clair (décision 316) | P2-1175 | fusionnée |
| P2-1241 | code | Coût : reprendre les calculs identiques de la seconde lecture, 25,8 s → 20,8 s (décision 316) | - | fusionnée |
| P2-1242 | code | Fuite : un nom lu dans un tableau repart en clair dans la pièce suivante (décision 317) | - | fusionnée |
| P2-1243 | code | Lire les présentations `.pptx`, reprise de P2-1186 (décision 317) | - | fusionnée |
| P2-1244 | code | Dossier de preuve : lier les pièces par leur empreinte, reprise de P2-1229 (décision 317) | - | fusionnée |
| P2-1245 | mesure | Ce que le dossier oublie d’une pièce à la suivante (décision 317) | - | fusionnée |
| P2-1246 | code | Fuite : « M. JEAN X DORT À LA CHAMBRE. », X en clair à la pièce suivante, 200 sur 200 (décision 317) | - | fusionnée |
| P2-1247 | code | Fuite : « 12/03 Quorvaux J. : » et « 08 h 00 Quorvaux J. : », 200 sur 200 en clair (décision 318) | - | fusionnée |
| P2-1248 | mesure | Ce que coûterait de lire « Quorvaux : » en tête de ligne et « Patient : Quorvaux » (décision 318) | - | fusionnée |
| P2-1249 | code | Fuite à moitié : le patronyme qui suit un prénom masqué, derrière un libellé seulement (décision 318) | - | fusionnée |
| P2-1250 | code | Sur-masquage : intitulés de poste derrière un métier, reprise de P2-1206 (décision 318) | - | reportée (sonde bloquante, décision 335) |
| P2-1251 | code | Sur-masquage : le vocabulaire courant pour les autres règles qui masquent le mot suivant (décision 318) | - | PR ouverte |
| P2-1252 | code | Fuite : « Patient : X », « Résident : X » avec un nom inconnu, 100 sur 100 en clair (décision 319) | - | fusionnée |
| P2-1253 | code | Fuite : le dossier oublie un nom lu dans un JSON, un SQL, un HL7, un FHIR ou une adresse électronique (décision 319) | - | fusionnée |
| P2-1254 | code | Fuite : « sa fille x », « son fils x » en minuscules, nom inconnu, 100 sur 100 en clair (décision 319) | - | fusionnée |
| P2-1255 | code | Sur-masquage : mots ordinaires derrière un rôle dans un formulaire, reprise de P2-1226 (décision 319) | - | fusionnée |
| P2-1256 | code | Fuite : HL7 `PID-6`, `NK1`, `PV1` et FHIR en XML (décision 319) | - | fusionnée |
| P2-1257 | mesure | Le même texte en `.docx`, `.xlsx`, `.pptx`, `.pdf` et collé : quels noms fuient dans un format et pas dans l’autre ? (décision 319) | - | fusionnée |
| P2-1258 | mesure | Secrets dans un message ordinaire : mots de passe, clés, codes d’accès (décision 319) | - | fusionnée |
| P2-1259 | mesure | Noms et numéros en clair dans des écrits du médico-social (décision 319) | - | fusionnée |
| P2-1260 | code | Fuite : dans un PDF, les colonnes d’un tableau se perdent et 60 noms sur 480 partent en clair (décision 320) | - | fusionnée |
| P2-1261 | code | Fuite : prénom en fin de ligne, nom au début de la suivante (décision 320) | - | fusionnée |
| P2-1262 | code | Secret : codes d’accès d’un lieu, porte, portail, alarme, coffre, boîte à clés (décision 320) | - | fusionnée |
| P2-1263 | code | Secret : « le mot de passe c’est X », « MDP temporaire X », « Identifiants : u / X » (décision 320) | P2-1262 | fusionnée |
| P2-1264 | code | Secret : clé de sécurité, clé réseau, `psk=`, `value=` (décision 320) | P2-1263 | fusionnée |
| P2-1265 | code | Fuite : « On note que X refuse », le nom seul derrière « que », 78 sur 700 en clair (décision 320) | - | fusionnée |
| P2-1266 | code | Fuite : signatures et parties d’un écrit d’avocat, « Confraternellement, X », « X c/ Y », « L. X » seul (décision 320) | - | fusionnée |
| P2-1267 | code | Fuite : « X c/ Y », « X / Y » et « L. X » seul sur sa ligne dans un écrit d’avocat (décision 321) | - | fusionnée |
| P2-1268 | code | Fuite : numéros du médico-social, allocataire CAF, « Réf. MDPH », projet personnalisé (décision 321) | P2-1239 | fusionnée |
| P2-1269 | code | Fuite : « Déclarant : NOM Prénom », « Stagiaire : NOM Prénom », prénom rare (décision 321) | - | fusionnée |
| P2-1270 | code | Sur-masquage : une date et une heure sur deux lignes lues comme un téléphone (décision 321) | - | fusionnée |
| P2-1271 | code | PDF : colonnes centrées ou à droite, rangée unique ; avertir quand la frontière est douteuse (décision 321) | - | fusionnée |
| P2-1272 | code | Deux tableaux de largeurs différentes à la suite : lire chacun au lieu de refuser (décision 321) | - | fusionnée |
| P2-1273 | mesure | Noms en clair dans des messages courts, écrits vite, entre collègues (décision 321) | - | fusionnée |
| P2-1274 | code | Sur-masquage : jours, médicaments, logiciels et étiquettes masqués derrière « Salariée : Prénom Nom » (décision 322) | - | fusionnée |
| P2-1275 | mesure | « X : » en tête de ligne avec un second indice (décision 322) | - | fusionnée |
| P2-1276 | mesure | Noms en clair dans un échange complet : question, réponse de l’IA, relance (décision 322) | - | fusionnée |
| P2-1277 | code | Fuite : `PID-9`, `NK1-30`, `display` d’une référence FHIR, entités XML (décision 323) | - | fusionnée |
| P2-1278 | mesure | Les limites écrites dans `LIMITES.md` sont-elles encore vraies ? (décision 323) | - | fusionnée |
| P2-1279 | code | Fuite : un nom déjà masqué dans la session revient en clair écrit en minuscules, 200 sur 200 (décision 324) | - | fusionnée |
| P2-1280 | code | Fuite : « Son fils Priyan Aubvaux », prénom rare et nom inconnu derrière un lien de parenté (décision 324) | - | fusionnée |
| P2-1281 | mesure | Un seul numéro pour toutes les écritures d’une personne dans la démo (décision 324) | - | fusionnée |
| P2-1282 | code | Sur-masquage : « ok pr toi », « pr » en minuscules lu comme le titre « Pr » (décision 325) | - | remplacée par P2-1335 |
| P2-1283 | code | Sur-masquage : « gauthier veux sortir », le verbe écrit comme on parle entre dans le nom (décision 325) | - | remplacée par P2-1336 |
| P2-1284 | code | Fuite : « perrin sort demain », nom seul en minuscules en tête de message (décision 325) | - | abandonnée (décision 327) |
| P2-1285 | spec | Démo : un `Dossier` par session dans le sas (décision 325) | - | fusionnée |
| P2-1286 | doc | `LIMITES.md` : corriger les seize phrases devenues fausses (décision 325) | - | fusionnée |
| P2-1287 | mesure | « On note que X … » avec tout autre verbe : patronyme attesté ou mot inconnu (décision 325) | - | fusionnée |
| P2-1288 | mesure | Numéros qui désignent une personne et partent en clair : quarante formes (décision 325) | - | fusionnée |
| P2-1289 | mesure | Démo : trente documents ordinaires déposés l’un après l’autre (décision 325) | - | fusionnée |
| P2-1290 | mesure | Tableaux sans en-tête ou à en-têtes inconnus (décision 325) | - | fusionnée |
| P2-1291 | mesure | Ce qu’un `Dossier` apprend à tort (décision 325) | - | fusionnée |
| P2-1292 | code | Fuite : « QUORVAUX (Priyan) », « Priyan (Quorvaux) », 50 sur 50 en clair (décision 326) | - | fusionnée |
| P2-1293 | code | Fuite : nom coupé au milieu dans une colonne étroite de PDF, 63 sur 80 en clair (décision 326) | - | fusionnée |
| P2-1294 | code | Sur-masquage : « Me Martin⏎Avocat », « c/ Martin⏎Réf. », le mot de la ligne suivante pris pour un nom (décision 326) | - | abandonnée (décision du mainteneur, « Réf. » repris en P2-1375) |
| P2-1295 | code | Fuite : tableau à colonnes de noms sans en-tête reconnu, 50 % en clair (décision 326) | - | fusionnée |
| P2-1296 | code | Tableaux : en-têtes abrégés (« NOM_PAT ») ou coupés entre guillemets (décision 326) | P2-1295 | fusionnée |
| P2-1297 | code | Fuite : numéros fiscal, INE, étudiant, MSA, pension (décision 326) | - | fusionnée |
| P2-1298 | code | Fuite : numéros de NDA, ordonnance, accident du travail, « Carte Vitale n° » (décision 326) | - | fusionnée |
| P2-1299 | code | Fuite : numéros de contrat, bail, locataire, abonné, licence, casier, lecteur (décision 326) | - | fusionnée |
| P2-1300 | spec | Une option « patronymes de l’Insee » fournie par l’application : ce qu’elle ouvrirait et ce qu’elle coûterait (décision 327) | - | fusionnée |
| P2-1301 | mesure | Fils d’e-mails collés : « De : », « À : », « Le lun. 3 mars, X a écrit », réponses citées « > » (décision 327) | - | fusionnée |
| P2-1302 | mesure | Word : en-têtes, notes, commentaires, modifications suivies, zones de texte, propriétés du fichier (décision 327) | - | fusionnée |
| P2-1303 | mesure | Démo : trente documents de cabinet d’avocat et de ressources humaines (décision 327) | - | fusionnée |
| P2-1304 | mesure | Comptes rendus de réunion : présents, excusés, ordre du jour, relevé de décisions (décision 327) | - | fusionnée |
| P2-1305 | mesure | Noms d’autres langues : arabes, africains, turcs, portugais, vietnamiens, chinois, d’Europe de l’Est (décision 327) | - | fusionnée |
| P2-1306 | mesure | Conversation de dix tours dans la démo après P2-1279 (décision 327) | - | fusionnée |
| P2-1307 | mesure | Sur-masquage : quatrième corpus de travail à l’aveugle, 300 textes (décision 327) | - | fusionnée |
| P2-1308 | code | PDF : un tableau dont une cellule passe à la ligne est refusé, 6 sur 10 (décision 328) | - | fusionnée |
| P2-1309 | code | Fuite : « De : ZAVRILLEC Ouandrine », en-tête de courriel sans adresse (décision 328) | - | fusionnée |
| P2-1310 | code | Fuite : « Le 3 mars, Zavrillec, Ouandrine <…> a écrit » (décision 328) | - | fusionnée |
| P2-1311 | code | Sur-masquage : « Cc » lu comme un nom, « Tél » avalé par l’établissement de la ligne d’avant (décision 328) | - | fusionnée |
| P2-1312 | code | PDF : nom coupé en deux dans une colonne centrée, à droite, en dernière place ou sur une seule rangée ; faux refus de Chromium (décision 329) | - | fusionnée |
| P2-1313 | code | Démo : le sas détecte avec un `Dossier` par session, voie B (décision 329) | P2-1291 | fusionnée |
| P2-1314 | mesure | « Il dit que Soanig DURAND était là » : prénom absent des listes devant un NOM en capitales (décision 329) | - | fusionnée |
| P2-1315 | code | Fuite : dans un `.docx` ou un `.odt`, un nom collé au mot d’avant par une zone de texte ou `w:ptab`, 50 sur 50 (décision 329) | - | fusionnée |
| P2-1316 | code | Word : avertir du texte non lu dans SmartArt, graphique, `altChunk` et équation (décision 329) | P2-1315 | fusionnée |
| P2-1317 | mesure | `.pptx`, `.odt`, `.odp` : les mêmes emplacements que P2-1302 (décision 329) | - | fusionnée |
| P2-1318 | code | Sur-masquage : tableau « libellé | valeur », les libellés pris pour des noms, 20 sur 20 (décision 329) | - | reportée (sonde bloquante, reprise en P2-1385) |
| P2-1319 | code | Fuite : numéro de voie en fin de ligne, « 12⏎rue des Lilas » (décision 329) | - | fusionnée |
| P2-1320 | code | Fuite : deux signataires « X. Nom » sur une même ligne, 31 à 50 sur 50 (décision 329) | - | fusionnée |
| P2-1321 | code | Fuite : « J. Nom » dans un compte rendu de réunion, présents, excusés, « Responsable : », « → » (décision 329) | - | fusionnée |
| P2-1322 | code | Sur-masquage : « M. X⇥Infirmière », la fonction avalée par la tabulation (décision 329) | - | fusionnée |
| P2-1323 | spec | Prénoms d’autres langues absents des deux listes : chinois, vietnamiens, africains, d’Europe de l’Est (décision 329) | - | fusionnée |
| P2-1324 | code | Sur-masquage : « Voyez Julie Quorvaux », le mot de tête avalé par le nom (décision 330) | - | reportée (sonde bloquante, reprise en P2-1401) |
| P2-1325 | mesure | « Salle Victor Hugo », « Résidence Jean Moulin » : ce que le sas retient d’un mot de lieu (décision 330) | - | fusionnée |
| P2-1326 | mesure | Signatures de courriel et cartes de visite collées (décision 330) | - | fusionnée |
| P2-1327 | code | Fuite : « l’arrêt maladie de Prénom Nom », second nom en clair 98 sur 100 (décision 331) | - | fusionnée |
| P2-1328 | code | Fuite : « AYANT POUR AVOCAT ME X. », 100 sur 100 (décision 331) | - | remplacée par P2-1345 |
| P2-1329 | code | Fuite : « Il dit que Soanig DURAND était là », prénom inconnu devant un NOM en capitales, 166 sur 200 (décision 331) | - | remplacée par P2-1344 |
| P2-1330 | code | Signatures de courriel : fiches F1 à F3 de P2-1326, une PR par fiche (décision 331) | - | fusionnée |
| P2-1331 | code | `.odt` et `.pptx` : graphique et équation non lus, `text:s` (décision 331) | - | fusionnée |
| P2-1332 | mesure | La démo rejouée après la décision 331 : les soixante documents de P2-1289 et P2-1303 (décision 331) | - | fusionnée |
| P2-1333 | mesure | PDF : une seule colonne de noms coupés, coupure après un trait d’union ou une apostrophe (décision 331) | - | fusionnée |
| P2-1334 | code | En capitales, « MME MARTIN A MAL DORMI » : « A MAL » lisible devant un verbe, reprise de P2-1218 (décision 332) | - | fusionnée |
| P2-1335 | code | « ok pr toi » : « toi » et « moi » lisibles derrière « pr » en minuscules, reprise de P2-1282 (décision 332) | - | fusionnée |
| P2-1336 | code | « gauthier veux sortir » : « veux » et « peux » lisibles derrière un prénom, reprise de P2-1283 (décision 332) | - | reportée (sonde bloquante, reprise en P2-1431) |
| P2-1337 | code | Fuite : téléphone écrit avec des espaces doublées, 50 sur 50 (décision 333) | - | fusionnée |
| P2-1338 | code | Démo : de la prose à virgules refusée comme un tableau, 50 sur 50 (décision 333) | - | reportée (sonde bloquante, reprise en P2-1423) |
| P2-1339 | code | `.odt` : une image entre deux mots les colle (décision 333) | - | fusionnée |
| P2-1340 | code | Fuite : liste d’une seule colonne sous « Nom » ou « Patient », 100 sur 100 (décision 333) | - | reportée (trop de listes ordinaires masquées) |
| P2-1341 | code | Sur-masquage : « un petit pain » devient « un [NOM] pain » dans un `Dossier` qui connaît Mme Petit (décision 333) | - | abandonnée (seconde sonde bloquante, coût gardé dans `LIMITES.md`) |
| P2-1342 | mesure | CV, lettres de motivation, comptes rendus d’entretien : noms et numéros en clair (décision 333) | - | fusionnée |
| P2-1343 | mesure | Excel : commentaires, feuilles masquées, en-têtes d’impression, noms de feuilles, cellules fusionnées (décision 333) | - | fusionnée |
| P2-1344 | code | « Il dit que Soanig DURAND était là » : voie C de P2-1329, liste de mots générée (décision 333) | - | fusionnée |
| P2-1345 | code | Fuite : « AVOCAT ME NOM » en capitales, reprise de P2-1328 après sa sonde (décision 333) | - | fusionnée |
| P2-1346 | code | Fuite : signature en capitales sans courriel à son nom, fiche F2 de P2-1326 (décision 334) | - | fusionnée |
| P2-1347 | mesure | Mots de poste masqués sous un nom : lesquels sont aussi des noms de l’Insee, fiche F3 de P2-1326 (décision 334) | - | fusionnée |
| P2-1348 | code | Le nom prouvé par la signature est repris ailleurs dans le même texte (décision 334) | - | fusionnée |
| P2-1349 | mesure | PDF de courrier (en-tête, bloc adresse, pied de page, notes de bas de page) : noms et numéros en clair ou texte mélangé (décision 334) | - | fusionnée |
| P2-1350 | doc | Résumé en tête de `LIMITES.md` : le remettre d’accord avec le corps du fichier (décision 335) | - | fusionnée |
| P2-1351 | mesure | Couverture élargie (cartes bancaires, BIC, pièces d’identité, comptes, adresses IP) : taux de fuite d’ensemble (décision 335) | - | fusionnée |
| P2-1352 | mesure | Temps de traitement des longs textes après P2-1081 à P2-1083 (décision 335) | - | fusionnée |
| P2-1353 | mesure | Détecteur RPPS : variantes d’écriture (décision 335) | - | fusionnée |
| P2-1354 | mesure | Rejouer `bench/etat.sh` en entier et lister les écarts avec `bench/ETAT.md` (décision 335) | - | fusionnée |
| P2-1355 | mesure | Heures (masquage étendu) : 6,0 % de faux positifs pour un budget de 3 % (décision 335) | - | fusionnée |
| P2-1356 | code | Fuite : en-têtes « Patient Name », « Job Title », « Full Name » d’un tableau (décision 335) | - | fusionnée |
| P2-1357 | mesure | Conversation de dix tours : noms en clair au fil des tours, après P2-1313 (décision 335) | - | fusionnée |
| P2-1358 | mesure | Cinquième corpus à l’aveugle : 200 documents écrits sans voir le dépôt (décision 335) | - | fusionnée |
| P2-1359 | mesure | Titres en capitales de deux mots, en tête et au milieu d’un document : masqués à tort (décision 336) | - | fusionnée |
| P2-1360 | code | Fuite : initiales d’une personne nommée dans le même document (décision 336) | - | fusionnée |
| P2-1361 | code | Fuite : nom à particule ou à prénom absent des listes, seul sur sa ligne (décision 336) | - | fusionnée |
| P2-1362 | code | Fuite : date de naissance sans libellé sur la ligne de coordonnées d’un CV (décision 336) | - | fusionnée |
| P2-1363 | code | Fuite : deux adresses sur une même ligne, au-dessus de deux codes postaux (décision 336) | - | fusionnée |
| P2-1364 | spec | Un nom seul derrière « Dossier suivi par : », « Référent : », « Contact : » (décision 336) | - | fusionnée |
| P2-1366 | mesure | Démo : rejouer les soixante documents après les décisions 333 à 336 (décision 336) | - | fusionnée |
| P2-1367 | mesure | Démo : chaque refus dit-il à l’utilisateur quoi faire ? (décision 336) | - | fusionnée |
| P2-1368 | mesure | Voies de fuite hors texte masqué : relire ce qui a changé depuis la décision 320 (décision 336) | - | fusionnée |
| P2-1369 | mesure | Textes hostiles : temps de lecture qui croît plus vite que la longueur (décision 336) | - | fusionnée |
| P2-1370 | mesure | Export AIPD : ses limites et ses chiffres sont-ils encore ceux de `main` ? (décision 336) | - | fusionnée |
| P2-1371 | mesure | Les 16 mots ordinaires encore masqués à tort, un par un (décision 336) | - | fusionnée |
| P2-1372 | mesure | Noms en trois mots en capitales, seuls sur une ligne (décision 336) | - | fusionnée |
| P2-1373 | spec | Aperçu et validation : ce qu’il reste à faire pour fermer la ligne de la feuille de route (décision 336) | - | fusionnée |
| P2-1374 | mesure | Prénoms d’autres langues tirés de Wikidata (CC0) : gain et coût, avant toute liste livrée (décision 337) | - | fusionnée |
| P2-1375 | code | Sur-masquage : « c/ Nom⏎Réf. 24/0153 », l’étiquette avalée avec le nom (décision 337) | - | fusionnée |
| P2-1376 | code | Fuite : le troisième mot d’un nom en capitales déjà lu à moitié (décision 337) | - | fusionnée |
| P2-1377 | code | Sur-masquage : « CDLT, Prénom NOM » (décision 337) | - | reportée (sonde bloquante, reprise en P2-1479) |
| P2-1378 | code | Sur-masquage : « l’ESAT trois semaines », l’établissement avale la durée (décision 337) | - | reportée (cause dans un autre fichier, reprise en P2-1412) |
| P2-1379 | code | Fuite : RPPS à clé fausse derrière son libellé, blancs insécables ou doublés (décision 337) | - | fusionnée |
| P2-1380 | code | Fuite : RPPS à clé fausse sous une colonne « RPPS » (décision 337) | P2-1379 | fusionnée |
| P2-1381 | code | Sur-masquage : « RPPS : » pris pour un nom devant un numéro à tirets ou à points (décision 337) | - | fusionnée |
| P2-1382 | code | Fuite : prénom seul en minuscules, déjà masqué dans le même `Dossier` (décision 337) | - | fusionnée |
| P2-1383 | mesure | « Ajoute Julie Zorbavel », « Pour Julie, » : quels mots de tête sont avalés, et lesquels sont des noms (décision 337) | - | fusionnée |
| P2-1384 | code | Heures (masquage étendu) : « toutes les 4 à 6 heures » reste lisible (décision 337) | - | reportée (sonde bloquante, reprise en P2-1413) |
| P2-1385 | code | Fiche « libellé | valeur » : « Poste », « Grade », « Salaire » lisibles, reprise de P2-1318 (décision 337) | - | reportée (sonde bloquante, reprise en P2-1447) |
| P2-1386 | code | « DECT » et « AGENT » dans une signature, reprise de la fiche F3 de P2-1330 (décision 337) | - | abandonnée (décision 357) |
| P2-1387 | mesure | Signatures en bas de courriel, bout à bout : ce qui reste après P2-1346 et P2-1348 (décision 337) | - | fusionnée |
| P2-1388 | mesure | « Imprimante LEXMARK », « Gélule URGO » : mots ordinaires pris pour un prénom inconnu (décision 338) | - | fusionnée |
| P2-1389 | code | Démo : au-delà de 999 personnes, « Erreur interne » au lieu d’un refus (décision 339) | - | fusionnée |
| P2-1390 | code | Démo : l’aperçu montre aussi la consigne (décision 339) | - | fusionnée |
| P2-1391 | code | Fuite : date de naissance sous un en-tête coupé sur deux lignes (décision 339) | - | fusionnée |
| P2-1392 | code | Le téléphone avale la date de la colonne voisine, effet de P2-1337 (décision 339) | P2-1391 | fusionnée |
| P2-1393 | code | Export AIPD : textes types à jour et limites manquantes (décision 339) | - | fusionnée |
| P2-1394 | code | Longs textes : rendre à la prose son temps d’avant P2-1223 (décision 339) | - | reportée (sonde bloquante, reprise en P2-1416) |
| P2-1395 | code | Un garde de coût sans horloge : compter les lectures du moteur (décision 339) | - | à faire |
| P2-1396 | code | Démo et lecture de fichiers : chaque refus dit quoi faire (décision 339) | - | fusionnée |
| P2-1397 | code | Démo : après un ajout ou un refus, proposer les autres occurrences (décision 339) | P2-1390 | fusionnée |
| P2-1398 | code | Démo : l’aperçu au clavier, et la case « Vérifier » retenue (décision 339) | P2-1390 | fusionnée |
| P2-1399 | code | Fuite : la colonne de noms d’un tableau « Dossier | Juriste » (décision 339) | - | fusionnée |
| P2-1400 | code | Fuite : « J. Nom » en signature et derrière « Appelant : » (décision 339) | - | fusionnée |
| P2-1401 | code | « Voyez Julie Quorvaux » : le mot de tête lisible, reprise étroite de P2-1324 (décision 339) | - | abandonnée (décision 359) |
| P2-1402 | mesure | « Tél. : », « Portable : », « Mail : » prouvent-ils un formulaire ? (décision 339) | - | fusionnée |
| P2-1403 | code | Un nom seul derrière « Dossier suivi par : », « Contact : » : signalé « à vérifier » (décision 339) | - | fusionnée |
| P2-1404 | code | Sur-masquage : « Imprimante LEXMARK », mots ordinaires absents du vocabulaire (décision 340) | - | reportée (sonde bloquante, reprise en P2-1495) |
| P2-1405 | code | Texte hostile : « 12 rue » suivi de 2 000 espaces bloque 53 secondes (décision 340) | - | fusionnée |
| P2-1406 | code | Texte hostile : une longue suite d’initiales, temps quadratique (décision 340) | - | fusionnée |
| P2-1407 | code | Fuite : RIB français à clé juste (décision 340) | - | fusionnée |
| P2-1408 | code | Fuite : passeport écrit avec des espaces, carte bancaire écrite avec des points (décision 340) | - | fusionnée |
| P2-1409 | code | Fuite : titre et carte de séjour derrière leur étiquette (décision 340) | - | fusionnée |
| P2-1410 | code | Sur-masquage : 54 mots de tête absents des fichiers de noms, avalés devant un prénom (décision 340) | - | reportée (sonde bloquante, reprise en P2-1432) |
| P2-1411 | code | Sur-masquage : un titre de document après « Cordialement » (décision 340) | - | à faire |
| P2-1412 | code | Sur-masquage : « l’ESAT trois semaines », reprise de P2-1378 (décision 340) | - | abandonnée (décision 357) |
| P2-1413 | code | Heures (masquage étendu) : posologies lisibles, reprise de P2-1384 (décision 340) | - | abandonnée (décision 355) |
| P2-1414 | mesure | Signature sans téléphone, à prénom absent de la liste courte (décision 340) | - | fusionnée |
| P2-1415 | code | Fuite : « Référent : X » au-dessus de « Tél. : », « Portable : » ou « Mail : » (décision 343) | - | à faire |
| P2-1416 | code | Longs textes : rendre à la prose son temps d’avant P2-1223, reprise de P2-1394 (décision 343) | - | à faire |
| P2-1417 | code | Sur-masquage : « Contentieux », « Guichet Unique » sous un formulaire prouvé (décision 343) | - | à faire |
| P2-1418 | spec | Score de ré-identification : ce qu’il reste à faire pour fermer la ligne de la feuille de route (décision 343) | - | fusionnée |
| P2-1419 | spec | Date de naissance déduite d’un âge : ce qu’il reste à faire (décision 343) | - | fusionnée |
| P2-1420 | mesure | Trois formes de fuite du cinquième corpus : relève, prénom seul, liste derrière une semaine (décision 343) | - | fusionnée |
| P2-1421 | code | « MARIE DURAND REFUS » : mots d’une transmission pris pour un troisième nom (décision 343) | - | fusionnée |
| P2-1422 | mesure | Démo : combien de temps attend-on chaque document ? (décision 343) | - | fusionnée |
| P2-1423 | code | La prose à virgules n’est plus refusée comme un tableau, reprise étroite de P2-1338 (décision 344) | - | abandonnée (décision 347) |
| P2-1424 | mesure | Fichiers hostiles : temps et mémoire de lecture (décision 344) | - | fusionnée |
| P2-1425 | mesure | Cartes, comptes et pièces d’identité : ce qui reste en clair après P2-1407 à P2-1409 (décision 344) | - | fusionnée |
| P2-1426 | mesure | P2-1344 : ce que la règle apporte contre ce qu’elle coûte (décision 344) | - | fusionnée |
| P2-1427 | mesure | Mots de tête avalés, au milieu d’une phrase et en capitales (décision 344) | - | fusionnée |
| P2-1428 | mesure | « le dossier Zelgof », « la succession Zelgof » : un patronyme derrière un mot de dossier (décision 344) | - | fusionnée |
| P2-1429 | code | Fuite : « Élus présents : F. Zelgof, S. Quorvaux » (décision 344) | - | fusionnée |
| P2-1430 | mesure | Démo sur un écran de téléphone : ce qui déborde ou ne se touche pas (décision 344) | - | fusionnée |
| P2-1431 | code | « gauthier veux sortir », reprise étroite de P2-1336 (décision 345) | - | reportée (sonde bloquante, reprise en P2-1477) |
| P2-1432 | code | « Ajoute Julie » lisible, reprise de P2-1410 (décision 345) | - | à faire |
| P2-1433 | code | Fuite : permis de conduire et CNI derrière leur étiquette (décision 345) | - | fusionnée |
| P2-1434 | code | Fuite : BIC et numéro de compte derrière leur étiquette, « est le » compris (décision 345) | - | reportée (sonde bloquante, reprise en P2-1496) |
| P2-1435 | code | Fuite : signature à prénom rare entre une formule de clôture et un téléphone (décision 345) | - | reportée (coût sur les enseignes, reprise en P2-1466) |
| P2-1436 | code | Fuite : l’initiale collée au nom dans une signature (décision 345) | - | fusionnée |
| P2-1437 | code | Fuite : le prénom rare au-dessus ou au-dessous d’un nom déjà masqué (décision 345) | - | fusionnée |
| P2-1438 | code | Démo au téléphone : cases, boutons et liens à 44 points (décision 345) | - | fusionnée |
| P2-1439 | mesure | Démo : temps d’attente sur des documents longs et variés (décision 345) | - | fusionnée |
| P2-1440 | mesure | Démo : mémoire du serveur sous gros fichiers (décision 345) | - | fusionnée |
| P2-1441 | mesure | Réponses hostiles : ce que la restauration accepte (décision 345) | - | fusionnée |
| P2-1442 | code | Texte supprimé ou déplacé d’un `.docx` : le dire (décision 345) | - | fusionnée |
| P2-1443 | mesure | Démo : lecteur d’écran, contraste, ordre de lecture (décision 345) | - | fusionnée |
| P2-1444 | doc | Déroulé de démonstration de dix minutes, sur textes synthétiques (décision 345) | - | reportée (reprise en P2-1473) |
| P2-1445 | mesure | Secrets : quelles clés et quels mots de passe passent encore (décision 345) | - | fusionnée |
| P2-1446 | mesure | Signatures : le fichier des prénoms de l’Insee avec un seuil d’effectif (décision 345) | - | fusionnée |
| P2-1447 | code | Fiche « libellé | valeur » : la cellule entière, reprise de P2-1385 (décision 347) | - | reportée (fichiers à élargir, reprise en P2-1469) |
| P2-1448 | code | Fuite : le prénom connu seul sur la dernière ligne (décision 347) | - | à faire |
| P2-1449 | code | Vocabulaire courant : mots de soin, de planning et épithètes de dossier (décision 347) | - | reportée (bloquée, reprise en P2-1515) |
| P2-1450 | code | Fuite : patronyme seul après « relève … : » et « Transmission : » (décision 347) | P2-1515 | à faire |
| P2-1451 | code | Fuite : patronyme derrière « affaire », « succession », « divorce » (décision 347) | - | à faire |
| P2-1452 | code | Score : jamais « faible » quand un indice visible n’est pas compté (décision 347) | - | fusionnée |
| P2-1453 | code | Score : code postal et année de naissance comptés (décision 347) | P2-1452 | reportée (bloquée, reprise en P2-1514) |
| P2-1454 | code | Score : deux personnes dans le même texte, « non évaluable » (décision 347) | P2-1452 | à faire |
| P2-1455 | code | Fuite, avec l’option des dates : « fêtera ses 83 ans le 14/03/2027 » (décision 347) | - | fusionnée |
| P2-1456 | mesure | Dates : les sept familles de témoins de l’option, remesurées (décision 347) | - | fusionnée |
| P2-1457 | mesure | Un corpus où prénoms rares et marques en capitales se côtoient (décision 347) | - | fusionnée |
| P2-1458 | code | Restauration : un jeton écrit avec une espace insécable (décision 349) | - | reportée (fichiers à élargir, reprise en P2-1478) |
| P2-1459 | code | Restauration : signaler les jetons déformés passés sous silence (décision 349) | - | fusionnée |
| P2-1460 | code | Secrets : `glpat-`, `SG.` et jeton à trois parties nu (décision 349) | - | fusionnée |
| P2-1461 | code | Secrets : `DB_PASS=` et `Authorization: Basic` (décision 349) | - | fusionnée |
| P2-1462 | mesure | Des chiffres au milieu d’une empreinte pris pour une adresse, un RPPS ou un FINESS (décision 349) | - | fusionnée |
| P2-1463 | code | Démo : refuser un fichier trop gros avant de le lire (décision 349) | - | fusionnée |
| P2-1464 | mesure | Mots de tête : après deux-points, tiret, retour à la ligne, et devant un nom seul (décision 349) | - | fusionnée |
| P2-1465 | spec | Restauration : numéroter décalé par défaut dans la bibliothèque (décision 349) | - | fusionnée |
| P2-1466 | code | Fuite : prénoms d’effectif 5 à 19 de l’Insee dans une signature (décision 352) | - | fusionnée |
| P2-1467 | mesure | Fins de message ordinaires déjà masquées en casse de titre (décision 352) | - | fusionnée |
| P2-1468 | mesure | P2-1344 : ce que les fichiers de l’Insee disent du premier mot (décision 352) | - | fusionnée |
| P2-1469 | code | Fiche « libellé | valeur » : la cellule entière, fichiers élargis (décision 352) | - | à faire |
| P2-1470 | code | Vocabulaire courant : les mots français devant une marque (décision 352) | P2-1495 | PR ouverte |
| P2-1471 | mesure | Signatures : deux personnes, prénom et nom sur deux lignes, métier au bout, courriel seul (décision 352) | - | fusionnée |
| P2-1472 | code | Démo : le même nombre d’éléments à l’aperçu et après l’envoi (décision 352) | - | fusionnée |
| P2-1473 | doc | Un seul déroulé de démonstration (décision 352) | - | fusionnée |
| P2-1474 | mesure | « Vesoul, 12/03/2016. » : une commune ou un sigle devant une date, lus comme un nom (décision 353) | - | fusionnée |
| P2-1475 | mesure | Un nom seul, sans civilité ni prénom : ce qui part en clair (décision 353) | - | fusionnée |
| P2-1476 | mesure | Les cent mots de tête derrière une civilité (décision 353) | - | fusionnée |
| P2-1477 | code | « gauthier veux sortir » : le prénom en tout début de ligne (décision 353) | - | PR ouverte |
| P2-1478 | code | Restauration : un jeton à espace insécable, fichiers élargis (décision 354) | - | fusionnée |
| P2-1479 | code | « Cdlt, Julie » : la formule seule sur sa ligne (décision 354) | - | à faire |
| P2-1480 | code | Fuite : « Prénom Nom - Métier » à prénom rare (décision 354) | P2-1466 | PR ouverte |
| P2-1481 | code | Fuite : « Prénom Nom et Prénom Nom » à prénoms rares (décision 354) | P2-1466 | PR ouverte |
| P2-1482 | code | Fuite : signature à prénom rare au-dessus d’un courriel seul (décision 354) | P2-1466 | PR ouverte |
| P2-1483 | mesure | Fins de message ordinaires, en capitales et en minuscules (décision 354) | - | fusionnée |
| P2-1484 | code | Démo, thème sombre : compte, refus et survol lisibles (décision 354) | - | fusionnée |
| P2-1485 | code | Démo : annoncer le refus, l’attente et le résultat (décision 354) | - | fusionnée |
| P2-1486 | code | Démo : page déclarée en français, en mode standard (décision 354) | - | fusionnée |
| P2-1487 | mesure | P2-1344 : ce que l’Insee dit du second mot (décision 354) | - | fusionnée |
| P2-1488 | mesure | Restauration dans du JSON, du CSV et du HTML : la valeur casse-t-elle le format ? (décision 354) | - | fusionnée |
| P2-1489 | mesure | Voies de fuite : relecture de ce qui a changé depuis P2-1278 (décision 354) | - | fusionnée |
| P2-1490 | code | Aperçu : quatre minutes sur une longue prose, la même mémoire de lecture que l’envoi (décision 356) | - | fusionnée |
| P2-1491 | code | Fuite : dates de naissance d’un tableau PDF de plusieurs pages (décision 356) | - | fusionnée |
| P2-1492 | code | Exemples et README : la numérotation décalée activée (décision 356) | - | fusionnée |
| P2-1493 | mesure | La même prose passe en Word et est refusée en PDF (décision 356) | - | fusionnée |
| P2-1494 | spec | Démo : annuler une analyse longue sans bloquer le serveur (décision 356) | - | fusionnée |
| P2-1495 | code | Vocabulaire courant : des objets seulement, aucun mot de personne (décision 357) | - | à faire |
| P2-1496 | code | Fuite : BIC et numéro de compte, sans prendre un nom pour un BIC (décision 357) | - | à faire |
| P2-1497 | code | Fuite : « Mme appelle Zorbavel », le nom derrière un mot en minuscules (décision 357) | - | PR ouverte |
| P2-1498 | code | Un sigle d’une liste fermée reste lisible devant une date (décision 357) | - | à faire |
| P2-1499 | mesure | Un patronyme seul : ce que coûterait de le masquer (décision 357) | - | PR ouverte |
| P2-1500 | mesure | Le nom seul repris dans un dossier (décision 357) | - | PR ouverte |
| P2-1501 | code | Une longue empreinte hexadécimale n’est ni un RPPS ni un FINESS (décision 357) | - | à faire |
| P2-1502 | code | `ssh-ed25519` n’est pas suivi d’un code postal (décision 357) | - | à faire |
| P2-1503 | code | Fuite : un mot de passe cité qui porte un guillemet échappé (décision 357) | - | PR ouverte |
| P2-1504 | code | Restauration : signaler un JSON devenu invalide (décision 357) | - | reportée (bloquée, reprise en P2-1516) |
| P2-1505 | code | Démo : l’analyse hors du fil du serveur (décision 357) | - | à faire |
| P2-1506 | code | Démo : annuler une analyse longue (décision 357) | P2-1505 | à faire |
| P2-1507 | mesure | Démo : les soixante documents rejoués après les décisions 340 à 357 (décision 357) | - | à faire |
| P2-1508 | code | Fuite : signature en minuscules après « Cordialement, » (décision 357) | - | PR ouverte |
| P2-1509 | mesure | RPPS : toutes les écritures d’un numéro (décision 357) | - | fusionnée |
| P2-1510 | mesure | Cartes, comptes, pièces, adresses réseau : la couverture d’ensemble, remesurée (décision 357) | - | à faire |
| P2-1511 | code | Fuite, PRIORITAIRE : une liste à tabulations exportée en PDF laisse les noms en clair (décision 359) | - | à faire |
| P2-1512 | spec | PDF exporté avec un émoji : refus `type3_ressource_citee` (décision 359) | - | à faire |
| P2-1513 | code | Une courte liste écrite de prénoms d’autres langues (décision 359) | - | à faire |
| P2-1514 | code | Score : « né en 1944 » compte comme un âge (décision 359) | - | à faire |
| P2-1515 | code | Vocabulaire courant : quatorze mots écrits à la main, dans un fichier à part (décision 359) | - | à faire |
| P2-1516 | code | Restauration : signaler un JSON devenu invalide, fichiers élargis (décision 359) | - | à faire |
| P2-1517 | code | Fuite : un mot de passe entre accents inverses qui porte un blanc (décision 359) | P2-1503 | à faire |
| P2-1518 | code | RPPS à clé fausse : libellé à la ligne précédente, collé, ou numéro entre parenthèses (décision 359) | - | à faire |
| P2-1519 | code | RPPS écrit avec des barres, derrière un libellé (décision 359) | P2-1518 | à faire |
| P2-1520 | mesure | NIR : toutes les écritures d’un numéro (décision 359) | - | à faire |
| P2-1521 | mesure | FINESS, SIRET et SIREN, ADELI : toutes les écritures (décision 359) | - | à faire |
| P2-1522 | mesure | Signatures : la même mesure à graine neuve, après P2-1480 à P2-1482 et P2-1508 (décision 359) | P2-1508 | à faire |
| P2-1523 | mesure | Le même planning en Word, Excel, CSV et PDF (décision 359) | - | à faire |
| P2-1524 | mesure | Démo : dossier de cinq pièces en formats mêlés (décision 359) | - | à faire |
| P2-1525 | mesure | Dates de naissance : toutes les écritures (décision 359) | - | à faire |

La phase 3 sera découpée ici quand la phase 2 sera fusionnée.

---

## Fiches détaillées

Les fiches des tâches fusionnées sont dans `agent/QUEUE-archive.md` (historique, à ne lire que si une fiche ouverte y renvoie).

### P2-86 à P2-101 — Fin de la phase 2

Découpage : `agent/specs/P2-decoupage-fin.md` (fusionné le 2 novembre 2026).
Chaque tâche y a sa ligne, son bloc et ses bloquants ; les fiches ci-dessous
ne reprennent que ce qui manque pour la prendre.

- **P2-161** : regroupée dans P2-160 le 12 novembre (une seule PR pour les
  deux corpus de dictée).
- **P2-163** : regroupée dans P2-159 le 12 novembre (une seule PR pour les
  âges).

- **P2-184** : adresses, chemin `Ecluse.redact`. Spec `agent/specs/P2-182.md`
  § 1.1, § 5 pistes A et C : 71 des 74 faux positifs du témoin cinq chiffres
  (P2-167, P2-177) seraient écartés si le mot qui suit le nombre n'est pas une
  commune de `geo_communes.csv.gz`. La table est **chargée par l'appelant** et
  passée en option de `Ecluse.redact`, comme `prenomsInsee` ; jamais chargée
  par défaut ni à l'intérieur d'un détecteur. Sans l'option, aucun
  comportement ne change. La vérification **s'ajoute** aux règles existantes
  et ne fait que retirer un faux positif : une commune absente de la table
  (faute d'orthographe, lieu-dit, ancienne commune) garde sa détection
  actuelle. Test d'abord : ligne du témoin avec l'option au tableau de bord,
  chiffre de départ 74. **Fini quand** : témoin avec l'option 74 → 3 ou
  moins ; témoin sans l'option inchangé ; jeu de 432 adresses de P2-177 et
  corpus flous : 0 adresse perdue avec l'option ; coût de chargement et de
  recherche écrits dans la PR ; `LIMITES.md` et README d'`ecluse_redact`
  (l'option et ce qu'elle ne couvre pas) à jour. La démo n'active pas l'option
  dans cette tâche.
- **P2-185** : adresses, branche « tout en capitales » d'`AdresseDetector`.
  Rapport `agent/specs/P2-183.md` § 3.1 et § 4 tâche A : 2 222 communes
  (6,4 % du référentiel) sont écartées en entier en capitales parce que leur
  premier mot est un déterminant. Distinguer « 70000 LA » seul (rejet,
  comportement actuel correct) de « 01097 LA BOISSE » (un second mot de
  commune suit : accepter). Test d'abord : mettre le balayage « tout
  capitales » de P2-183 au tableau de bord, chiffre de départ. **Fini
  quand** : cause « déterminant initial » du balayage en capitales proche de
  0 (chiffre exact dans la PR) ; témoin en capitales de P2-122 toujours à 0 ;
  témoin cinq chiffres et reste du tableau de bord inchangés ; `LIMITES.md`
  à jour. Si « LE SERVICE DES ADMISSIONS », « LES 3 PREMIERS » ou une forme
  proche revient comme adresse, s'arrêter et rapporter les deux mesures.
- **P2-195** : `AdresseDetector`, branche « tout en capitales ». Constat de
  #403 : en capitales, après « 12345 LE SERVICE », la « commune » avale tous
  les mots qui suivent ; témoin P2-187 en capitales : 107 phrases sur 200
  masquées en trop. Règle commune de `DECISIONS.md` : dans le doute, le côté
  qui protège ; on ne retire un masquage que s'il ne coûte aucune commune.
  Test d'abord : cas de phrase longue en capitales où la commune s'arrête
  (fin de ligne, ponctuation, mot neutre, nombre). **Fini quand** : sur le
  balayage des communes en capitales, adresses en partie en clair ≤ 95 et
  cause « déterminant initial » ≤ 10 (aucune régression) ; témoin P2-187 en
  capitales sous 107 / 200, chiffré avant/après ; longueur moyenne du span
  masqué en trop chiffrée avant/après ; `LIMITES.md` à jour ; reste du
  tableau de bord inchangé.
- **P2-195** (décision du 15 novembre) : abandonnée. Le critère « témoin sous
  107 / 200 » n'est pas atteignable par une borne (#409) ; le masquage en trop
  des phrases « cinq chiffres + déterminant + mot » en capitales est le prix
  assumé de P2-187. La liste de deuxièmes mots n'est pas retenue : une commune
  mal lue repasserait en clair.
- **P2-212** : `mots_neutres.dart` (`ecluse_redact`). Constat de #427 : la
  liste n'a que les formes accentuées (« numéros », « salariés »,
  « résidents ») ; en capitales sans accent, « 39314 NUMEROS EN ATTENTE » est
  masqué en adresse (35 / 469 lignes de la famille « quantité »). Test
  d'abord, rouge sur `main`. Une forme sans accent n'est ajoutée que si elle
  n'est pas aussi un nom de commune du référentiel versionné ; sinon la
  laisser et le dire. **Fini quand** : témoin des courriers (P2-210) à 0
  ligne masquée en trop ; témoin de P2-211 chiffré avant/après ; balayages de
  communes (avec et sans CEDEX) et témoins P2-167, P2-187, P2-200 inchangés
  ou meilleurs : aucune commune perdue ; reste du tableau de bord inchangé.
- **P2-216** : refactor sans changement de comportement, `ecluse_redact`,
  `lib/src/ecluse.dart` (1 378 lignes : liste des détecteurs, `redact`,
  `detect`, appliquer les remplacements, `restore`, normalisation Unicode et
  coupures de ligne, identités de noms et genre, état d'une session). Le
  graphe du 15 novembre le donne comme le fichier le moins cohérent du
  paquet. Étape 0 : écrire dans la PR la liste des symboles publics exportés
  par `ecluse_redact.dart` avant le découpage. Découper par responsabilité
  (par exemple : normalisation du texte ; identités de noms ; restauration ;
  état de session ; le reste dans `ecluse.dart`), dans des fichiers de
  `lib/src/`. Les noms privés (`_x`) ne passent pas d'un fichier à l'autre :
  utiliser `part` / `part of`, ou rendre publics dans `src/` (non exportés) les
  seuls noms nécessaires ; dans les deux cas rien de nouveau dans
  `ecluse_redact.dart`. Un fichier à la fois, `test` entre chaque. Ne
  renommer ni reformater rien d'autre, ne changer aucune expression régulière
  ni aucun seuil. Dépend de P2-214 (dernier changement de ce paquet en cours).
  **Fini quand** : plus aucun fichier de `lib/src/` de ce découpage au-dessus
  de 600 lignes ; liste des symboles publics identique avant/après ; `format`,
  `analyze`, `test` verts ; `etat.sh` strictement inchangé par rapport à
  `main` ; aucun test modifié (sauf imports) ; `DECISIONS.md` ni `LIMITES.md`
  touchés.
- **P2-217** : documentation seulement, aucun `lib/` modifié. `LIMITES.md`
  fait 2 065 lignes, dont plus de 1 000 pour la seule section des entités
  coupées (§ 5.2) : un lecteur (DPO, client, agent) ne peut pas y trouver ce
  qu'Écluse ne fait pas. Mettre en tête un **résumé de deux pages au plus** :
  ce qu'Écluse ne fait pas, par grandes familles (formats hors périmètre,
  limites de détection, fuites résiduelles, restauration), chaque ligne
  renvoyant à son paragraphe détaillé, phrases courtes, sans jargon, même
  honnêteté que le détail (« réduit le risque, ne l'annule pas »). Le détail
  reste dessous, **sans suppression ni reformulation** ; seuls les titres et
  les ancres peuvent changer, et chaque lien interne du dépôt vers
  `LIMITES.md` (README, `DECISIONS.md`, specs) doit rester valide. Si la
  section 5.2 gagne à être découpée en sous-sections, le faire par titres
  seulement. Dépend de P2-212 et de P2-214 (elles modifient `LIMITES.md`).
  **Fini quand** : le résumé tient en deux pages ; tout paragraphe du détail
  a un renvoi depuis le résumé ou une raison écrite de ne pas en avoir ; un
  contrôle (script ou relecture, décrit dans la PR) montre que le texte du
  détail est identique à celui de `main` hors titres ; liens internes
  vérifiés ; `format`, `analyze`, `test` verts et tableau de bord inchangé.
- **P2-218** : mesure seulement, rien dans `lib/`. Sonde non versionnée du
  17 novembre : sur 54 documents du corpus de dossiers réaliste (11 dossiers
  entiers, graine 42), `Ecluse.redact` appelé **document par document** laisse
  en clair 16 noms sur 83, tous des patronymes seuls, sans civilité ni prénom,
  dans une pièce où la personne n'a pas encore été nommée (« le dossier de
  Maillard est transmis », « à la demande de Sabatier », « Rambaud a
  confirmé ») ; avec la session de dossier, 83 sur 83 ; l'option
  `prenomsInsee` n'y change rien. **Fini quand** : `etat.sh` donne, sur le
  corpus de dossiers réaliste entier, le nombre de noms manqués hors civilité
  en appel document par document et en session, ventilé par tournure qui
  précède ou suit le nom ; un témoin versionné, graine 42, d'au moins 400
  phrases sans nom de personne construites sur les mêmes tournures (« le
  dossier de presse », « à la demande de Paris », « l'entretien avec
  succès ») ; chiffres de départ dans `bench/ETAT.md` ; aucune correction.
- **P2-219** : spec seulement (`agent/specs/P2-219.md`), aucun code de
  production. Dans un dossier, les patronymes établis par les pièces
  précédentes amorcent le détecteur de noms (`_detecteursAvecPatronymes`,
  P2-14). Une application connaît souvent ces noms d'avance (liste de
  patients, de salariés, planning). Décrire : la forme d'une option publique
  qui reçoit cette liste ; ce qu'elle masque et ne masque pas (casse, noms
  composés, noms qui sont aussi des mots courants, homonymes de communes) ;
  ce que la liste devient (jamais journalisée, jamais dans un message
  d'erreur ni un `toString`, même règle que la table de correspondance) ;
  l'effet sur l'API publique et sur `descriptionMoteur` ; le coût en temps
  pour 10 000 noms. **Fini quand** : au moins deux options comparées, une
  recommandation, les décisions à prendre par le mainteneur listées, et le
  protocole de mesure (corpus et témoin de P2-218) écrit.
- **P2-220** : détecteur de noms (`ecluse_redact`), chemin `Ecluse.redact`.
  Test d'abord : un cas rouge par tournure retenue de P2-218. Ne retenir une
  tournure que si le témoin de P2-218 le permet ; le mot candidat doit
  commencer par une majuscule hors début de phrase et ne pas être une commune
  ni un mot de `mots_neutres.dart`. Dans le doute, masquer, mais dire le coût.
  **Fini quand** : noms manqués de P2-218 (document par document) divisés par
  quatre au moins ; témoin de P2-218 : au plus 1 % de phrases masquées à
  tort, chaque cas restant expliqué ; témoins de noms existants et reste du
  tableau de bord inchangés ou meilleurs ; `LIMITES.md` à jour. Si les deux
  seuils ne tiennent pas ensemble, s'arrêter et donner les chiffres dans la
  PR.
- **P2-221** : spec seulement (`agent/specs/P2-221.md`). Sur le modèle de
  l'option `prenomsInsee` (P2-149 à P2-151). Lire la licence de la source
  envisagée (fichier des noms de famille de l'INSEE) ; si la page n'est pas
  joignable, le dire et ne rien affirmer. Chiffrer sur le témoin de P2-218 et
  sur les témoins existants ce que coûterait une table seule (noms qui sont
  aussi des mots : « Marchand », « Petit », « Boulanger »), puis adossée à un
  contexte de personne (P2-220). Aucune donnée ajoutée au dépôt à ce stade.
  **Fini quand** : source, licence et taille écrites dans la spec (et le
  projet de ligne pour `DATA_SOURCES.md`) ; coût simulé hors `lib/` ;
  recommandation (faire, ne pas faire, à quelles conditions).
- **P2-222** : spec seulement (`agent/specs/P2-222.md`). Dire, code lu, si
  `ecluse_demo` (serveur du sas) et `integrations/claude-code/ecluse-sas`
  utilisent une session de dossier quand plusieurs textes se suivent, et
  sinon ce qu'il faudrait changer. Traiter : quand ouvrir et fermer un
  dossier, ce qui reste en mémoire et combien de temps, le risque de mêler
  deux personnes ou deux dossiers (collisions, fausses fusions de
  `score_dossiers.py`), l'effet sur `restore`. **Fini quand** : état des lieux
  avec fichiers et lignes ; une proposition et son plan de mesure ; les
  décisions à prendre par le mainteneur listées.
- **P2-223** : mesure seulement, rien dans `lib/`. P1-03 avait analysé la
  collision FINESS / SIREN ; la sonde du 17 novembre trouve encore 3 SIREN
  masqués comme FINESS sur 50 documents du corpus v3 (« Le SIREN de la société
  est … »). **Fini quand** : `etat.sh` donne le nombre de SIREN masqués en
  FINESS sur le corpus v3 entier et sur un témoin versionné de 400 phrases à
  SIREN (avec et sans le mot « SIREN » à proximité) ; les options sont
  chiffrées hors `lib/` (libellé « SIREN » ou « SIRET » avant le nombre, clé
  de Luhn du SIREN) avec, pour chacune, le nombre de vrais FINESS perdus ;
  chiffres de départ dans `bench/ETAT.md` ; aucune correction.
- **P2-224** : mesure seulement. Rendre reproductible la sonde du
  17 novembre : un script dans `bench/` tire, graine 42, 50 documents du
  corpus v3, des dossiers entiers du corpus réaliste jusqu'à 50 documents, et
  une moitié à adresses et dates de naissance annotées (corpus existants du
  banc), puis note chaque outil sur le texte qu'il laisse passer : `Ecluse.redact`
  document par document, en session de dossier, Presidio par défaut, Presidio
  configuré en français, spaCy `fr_core_news_lg` seul, règles d'EDS-Pseudo
  (`simple_rules`, `addresses`, `dates`). Dépendances autorisées pour cette
  tâche, dans un fichier séparé `bench/requirements-comparatif.txt` (jamais
  dans `requirements.txt`) : `edsnlp`, `eds-pseudo`, les modèles spaCy
  `fr_core_news_lg` et `en_core_web_lg`. Règle de score : entité entièrement
  couverte, quel que soit le type prédit ; civilité retirée des noms ;
  masquages à tort comptés sur les documents sans entité. Le script ne tourne
  pas dans `etat.sh`. **Fini quand** : tableau par outil et par type dans
  `bench/COMPARATIF.md`, avec la commande exacte, les versions, et un
  paragraphe « ce que ce comparatif ne dit pas » (corpus produits par le
  projet, petit échantillon, outils non mesurés) ; aucun chiffre repris dans
  le README ni dans l'article.
- **P2-225** : `humain`. Les modèles GLiNER et le modèle entraîné
  d'EDS-Pseudo ne sont pas téléchargeables en session cloud. À lancer sur le
  poste du mainteneur avec le script de P2-224, puis compléter
  `bench/COMPARATIF.md`.

### P2-226 à P2-231 — Faux masquages des tournures de personne (après P2-220)

Contexte : sonde à la main du 17 novembre (200 phrases, 50 mots, non
versionnée), `Ecluse.redact` document par document, après P2-220 : mots de
rôle et de parenté masqués comme nom dans 32 cas sur 40 (« Madame »,
« Monsieur », « Médecin », « Famille », « Fils », « Tuteur », « Maman »,
« Kiné » ; « Patient » et « Résident », statuts, épargnés) ; organismes 32 sur
40 (« France Travail », « Emmaüs », « Doctolib », « Croix-Rouge ») ; patronymes
qui sont aussi une commune de 10 000 habitants et plus encore en clair dans 16
cas sur 20 (« Gaillard », « Laval », « Fontaine »). Avant P2-220 : 0 sur 40
dans les deux premières familles. Le témoin de P2-218 (12 noms communs) ne
voit rien de cela. Pistes écartées par la même analyse : repérer les
intitulés (tous les faux masquages sont en pleine phrase) ; exiger un second
indice dans le document (ces noms n'en ont pas, sinon ils étaient déjà
rattrapés avant P2-220).

- **P2-226** : mesure seulement. Générateur versionné dans `bench/`, graine
  42, mêmes quatre tournures que P2-220 et mêmes gabarits que P2-218, cinq
  familles d'au moins 20 mots chacune, choisis par l'agent, **sans reprendre
  les 12 noms communs du témoin de P2-218** : mots de rôle et de parenté
  (civilités seules, parenté, fonctions soignantes et sociales, style
  télégraphique sans article) ; organismes et marques, d'un ou deux mots ;
  noms communs à majuscule ; patronymes qui sont aussi une commune de 10 000
  habitants et plus ; patronymes qui sont aussi un nom commun (« Berger »,
  « Boulanger »). Les deux dernières familles sont des noms de personne
  annotés (fuite si non masqués) ; les trois premières n'en contiennent pas.
  Valeurs synthétiques uniquement (règle 1). Scoreur, test Python, ligne dans
  `etat.sh`. **Fini quand** : `etat.sh` donne, par famille et par tournure, le
  nombre de mots masqués (`Ecluse.redact`, document par document) ; chiffres
  de départ dans `bench/ETAT.md` ; aucune correction.
- **P2-227** : détecteur de noms (`ecluse_redact`), même règle que les
  statuts déjà exclus. Liste fermée, écrite par le projet, justifiée par la
  langue (civilités, parenté, fonctions), **pas** calée mot à mot sur le
  témoin de P2-226 : le dire dans le commentaire de doc et vérifier qu'au
  moins un mot de rôle du témoin est hors de la liste pour mesurer la
  généralisation. Test d'abord. **Fini quand** : famille « rôles » de P2-226
  divisée par quatre au moins ; patronymes seuls manqués de P2-218 toujours au
  plus 4 sur 116 ; familles de patronymes de P2-226 et reste du tableau de bord
  inchangés ou meilleurs ; `LIMITES.md` à jour.
- **P2-228** : détecteur de noms. Derrière « l'entretien avec », « le
  dossier de » et devant « a confirmé », ne plus écarter un mot parce qu'il est
  une commune de 10 000 habitants et plus ; garder l'exclusion après « à la
  demande de ». Test d'abord. Dire le coût (« Paris a confirmé » masqué).
  **Fini quand** : famille « patronymes-communes » de P2-226 masquée en
  entier derrière ces trois tournures ; famille « lieu » du témoin de P2-218 :
  coût chiffré, chaque cas expliqué ; reste du tableau de bord inchangé ou
  meilleur ; `LIMITES.md` à jour.
- **P2-229** : détecteur de noms. Liste fermée d'organismes nationaux et de
  services publics ou associatifs courants dans le soin et le social, écrite
  par le projet (aucune donnée externe ajoutée). Même règle de
  généralisation que P2-227. **Fini quand** : famille « organismes » de P2-226
  divisée par quatre au moins ; patronymes de P2-218 et de P2-226 inchangés ;
  reste du tableau de bord inchangé ou meilleur ; `LIMITES.md` à jour.
- **P2-230** : spec seulement (`agent/specs/P2-230.md`), code lu
  (`apercu.dart`, confiance des entités de `NameDetector`). Décrire comment
  l'aperçu signalerait « à vérifier » un nom établi par une seule tournure,
  sans rien démasquer par défaut ; effet sur l'API publique et sur
  `descriptionMoteur` ; ce qui n'apparaît jamais (valeur du texte dans un
  message ou un `toString`). **Fini quand** : au moins deux options comparées,
  une recommandation, les décisions du mainteneur listées.
- **P2-231** : `humain`. Lecture des licences, mise à jour le 21 novembre
  après P2-242 (une liste de verbes écrite à la main généralise mal : 344
  verbes ajoutés, 180 sur 200 et 630 sur 680 verbes de réserve encore
  masqués). Trois ressources : (1) fichier des noms de famille de l'INSEE
  (P2-221) ; (2) Lefff, lexique des formes fléchies du français (Inria),
  distribué sous LGPL-LR ; (3) Morphalou (ATILF, CNRS), en accès libre « sous
  acceptation de la licence », licence non lue. Question à trancher pour (2)
  et (3) : un fichier dérivé (liste des formes verbales) peut-il vivre dans un
  dépôt Apache 2.0, dans un fichier séparé sous sa propre licence, déclaré dans
  `DATA_SOURCES.md` ? Un lexique seul de noms communs est écarté (9 patronymes
  sur 10 de la sonde du 17 novembre sont aussi des noms communs). Si les
  licences le permettent, une tâche de code : lexique de verbes (aucun verbe
  masqué derrière un prénom, quelle que soit la forme) et règle de forme de
  P2-241 limitée aux mots absents du référentiel de patronymes.

### P2-232 — Signal « à vérifier » dans l'aperçu (décisions du 19 novembre)

- **P2-232** : `ecluse_core` (champ de provenance) et `ecluse_redact`
  (`NameDetector`, `apercu.dart`), selon `agent/specs/P2-230.md` et les
  décisions de `DECISIONS.md` du 19 novembre : option A, sens strict (§ 4 de la
  spec), libellé « à vérifier », aucun compte dans le journal, version du
  moteur inchangée. Le champ est une énumération fermée, jamais une chaîne
  libre ; il est propagé par les copies d'entité du moteur et de `ecluse.dart`
  (spec § 5), avec un test qui échoue s'il est perdu. Test d'abord : une entité
  de tournure seule (`aVerifier` vrai), puis le même mot avec une civilité
  ailleurs dans le texte (faux), puis établi dans un document précédent du
  `Dossier` (faux). **Fini quand** : `aVerifier` exact sur les 4 cas de § 4 de
  la spec ; `maskedText` et `mapping` de `Ecluse.redact` identiques octet pour
  octet sur tous les corpus du tableau de bord ; `descriptionMoteur` et
  `versionMoteur` identiques ; aucun `toString`, message ou sortie console avec
  une valeur du texte (un test par voie, spec § 7) ; `LIMITES.md` § 6 à jour
  (« l'aperçu est un confort, pas une garantie ») ; décompte rejoué, chemin
  `Apercu.propose` : corpus de P2-226 (307 signalés au plus, vrais patronymes et
  autres mots rapportés séparément) et corpus v3 (nombre signalé sur les noms
  proposés).

### P2-233 à P2-237 — Suites des tournures de personne et dette (19 novembre)

- **P2-233** : mesure seulement. Après P2-228, derrière « à la demande de », les
  grandes communes sont encore écartées : 24 patronymes-communes sur 96 du
  témoin de P2-226 restent en clair (fuites), alors que l'exclusion protège les
  phrases `lieu` du témoin de P2-218 (« à la demande de Paris »). Chiffrer hors
  `lib/`, sur ces deux témoins et le corpus de dossiers, au moins trois options
  (par exemple : seuil d'habitants plus haut ; communes chefs-lieux seulement ;
  indice voisin de lieu ou de personne dans la phrase ; ne plus rien écarter),
  avec pour chacune les fuites restantes et les lieux masqués à tort.
  **Fini quand** : tableau des options dans `bench/ETAT.md`, une recommandation,
  aucune correction ; chemin `Ecluse.redact` document par document.
- **P2-234** : détecteur de noms. Les 43 organismes masqués à tort du témoin de
  P2-226 (11 / 10 / 11 / 11 par tournure) : classer d'abord les causes (mot
  absent de la liste de P2-229, organisme de deux mots dont un seul mot est
  reconnu, marque) dans la PR, puis corriger celles qui relèvent d'une règle,
  **sans** ajouter mot à mot les organismes du témoin (même règle de
  généralisation que P2-227 et P2-229 : au moins un organisme du témoin reste
  hors liste). Test d'abord. **Fini quand** : famille `organismes` divisée par
  deux au moins, chaque cas restant expliqué ; familles de patronymes, témoin de
  P2-218 et corpus de dossiers (1 manqué sur 116) inchangés ou meilleurs ; reste
  du tableau de bord inchangé ; `LIMITES.md` à jour.
- **P2-235** : mesure seulement. La spec P2-230 (§ 11) a vu « Sophie
  rappelle. » proposé comme un seul nom de 0 à 15 (confiance 0,5). Trouver la
  règle qui le produit, compter sur les corpus existants combien d'entités `nom`
  débordent sur un verbe ou un mot courant (chemin `Ecluse.redact`), et dire si
  c'est voulu (commentaire de doc, décision) ou un défaut. **Fini quand** :
  règle citée, compte dans `bench/ETAT.md`, verdict argumenté ; aucune
  correction.
- **P2-236** : test seulement (`packages/ecluse_redact/test/adresse_cedex_test.dart`,
  test « coût linéaire »). Le plafond fixe `lessThan(15000)` dépend de la
  machine. Le remplacer par un rapport : temps pour 2 N lignes au plus k fois le
  temps pour N lignes (k justifié dans le commentaire, médiane de plusieurs
  répétitions), sur le modèle d'un test de croissance déjà présent s'il en
  existe un ; chercher les autres plafonds fixes du même genre et les lister
  dans la PR. **Fini quand** : le test échoue sur une version quadratique
  simulée (à montrer dans la PR, sans la committer) et passe sur `main` ; aucun
  fichier de `lib/` modifié ; durée du test au plus égale à l'actuelle.
- **P2-237** : mesure seulement. Depuis P2-212 (#436), le témoin « commune
  suivie » (P2-181) donne 5 376 caractères masqués au lieu de 5 379, sans
  adresse en partie en clair. Trouver le ou les documents concernés et la règle
  responsable, dire si l'écart est une fuite, un masquage plus juste ou neutre.
  **Fini quand** : documents et règle cités dans `bench/ETAT.md`, verdict ;
  aucune correction.

### P2-238 à P2-240 — Suites de P2-233 et P2-235 (décisions du 20 novembre)

- **P2-238** : mesure seulement. Ajouter au témoin des tournures (même
  générateur que P2-218 ou P2-226, graine 42) une famille de lieux tirés du
  référentiel versionné, communes de 10 000 à 100 000 habitants, au moins 40
  noms répartis par tranche (10–30 000, 30–50 000, 50–100 000), derrière « à la
  demande de » et les trois autres tournures. Chiffrer hors `lib/` les seuils
  10 000 (`main`) et 100 000. **Fini quand** : par tranche et par seuil, lieux
  masqués à tort dans `bench/ETAT.md`, chemin `Ecluse.redact` document par
  document ; aucune correction.
- **P2-239** : détecteur de noms. Après « à la demande de », n'écarter que les
  communes de 100 000 habitants et plus (table dérivée du référentiel versionné,
  par le même script que `communes_grandes.dart`, test de parité). Test
  d'abord. **Fini quand** : famille `patronymes_communes` de P2-226 sans fuite
  derrière « à la demande de » ; lieux masqués à tort sur le témoin élargi de
  P2-238 rapportés par tranche et égaux à la simulation de P2-238 ; corpus de
  dossiers et reste du tableau de bord inchangés ou meilleurs ; `LIMITES.md` à
  jour. Le garde-fou de 50 % est **levé** (décision du 20 novembre, après
  P2-238 : 60 sur 60 villes de 10 000 à 100 000 habitants masquées à tort
  derrière « à la demande de » au seuil de 100 000) : ce coût est assumé et
  écrit dans `LIMITES.md`.
- **P2-240** : `NomMinusculesDetector`, branche « prénom connu suivi d'un mot »
  (P2-119, P2-124), et `patronymeEtabli`. Test d'abord, avec la sonde de P2-235
  rendue reproductible dans `bench/` (400 phrases « Prénom verbe. », graine
  42) et l'effet en chaîne (« Sophie rappelle. Elle rappelle demain. », et en
  dossier). Écarter un mot suivant qui est un verbe conjugué, par une règle de
  forme justifiée (terminaisons, liste fermée de verbes courants écrite par le
  projet), sans rendre en clair un patronyme qui ressemble à un verbe : le
  mesurer sur les témoins de noms existants. Exigence du mainteneur (20 novembre) : **aucun verbe ne
  doit être masqué**, le LLM en a besoin pour travailler sur le texte. Un
  patronyme qui a la forme d'un verbe conjugué (homographe) passe donc en clair
  derrière un prénom : en dresser la liste mesurée dans la PR et l'écrire dans
  `LIMITES.md` comme fuite connue. **Fini quand** : sonde 340 → **0** ; le verbe n'est plus masqué ailleurs ni dans le document suivant d'un
  dossier ; témoins de noms, familles de patronymes de P2-226 et corpus de
  dossiers inchangés ou meilleurs (aucune fuite ajoutée) ; `LIMITES.md` à jour.

### P2-241 — Aucun verbe masqué, règle de forme (décision du 20 novembre)

- **P2-241** : `NomMinusculesDetector`, branche « prénom connu suivi d'un mot »,
  et `patronymeEtabli`. P2-240 n'écarte que les 177 formes de sa liste
  (réserve hors liste : 200 sur 200 verbes encore masqués). Règle décidée :
  quand le texte est à casse normale (casse de phrase, `casse.dart`), un
  prénom n'est **jamais** étendu sur le mot suivant s'il est en minuscule ; la
  branche reste inchangée pour les textes entièrement en minuscules. **Mesure
  d'abord** (dans la PR, avant le code) : sur tous les corpus du tableau de
  bord, combien de noms annotés « Prénom nom-en-minuscule » dans un texte à
  casse normale passeraient en clair (coût : fuite d'un patronyme écrit en
  minuscule). Test d'abord. **Fini quand** : famille `reserve` de la sonde de
  P2-240 à 0 sur 200, famille `courants` toujours à 0 ; fuites ajoutées
  comptées et listées par corpus, écrites dans `LIMITES.md` ; textes tout en
  minuscules inchangés ; reste du tableau de bord inchangé ou expliqué ligne
  à ligne. Si la mesure préalable montre plus de 1 % des noms d'un corpus
  existant rendus en clair, s'arrêter et rendre les chiffres.

### P2-242 — Étendre la liste des verbes (décision du 21 novembre)

- **P2-242** : `verbes_conjugues.dart` et `NomMinusculesDetector`. Suite de
  P2-241 (règle de forme bloquée : +154 noms en partie en clair, 25,9 %, sur
  le corpus adversarial en casse de phrase). Décision : étendre la liste fermée
  de P2-240, **sans aucune fuite ajoutée** ; la règle de forme reviendra avec un
  référentiel de patronymes (après P2-231). Étendre aux verbes courants de
  l'écrit soignant et social (transmissions, comptes rendus) et à leurs formes
  conjuguées usuelles (présent, passé composé avec participe, imparfait,
  futur, 3e personne du singulier et du pluriel), plus les terminaisons qui ne
  rendent en clair **aucun** nom annoté d'aucun corpus (le mesurer, une
  terminaison à la fois). Généralisation : ne pas reprendre mot à mot les 20
  verbes de la réserve de P2-240 ; ajouter à la sonde une seconde réserve d'au
  moins 60 verbes, écrite avant la liste et contrôlée absente par un test.
  Test d'abord. **Fini quand** : famille `courants` à 0 ; réserve de P2-240
  au plus 100 sur 200 et seconde réserve mesurée, chiffres dans
  `bench/ETAT.md` ; noms en clair (entier ou en partie) inchangés sur tous les
  corpus flous et de dossiers, prénoms de la sonde à 0 ; reste du tableau de
  bord inchangé ou expliqué ligne à ligne ; `LIMITES.md` à jour (la liste ne
  couvre pas tout).

### P2-243 à P2-245 — Décisions du 21 novembre

- **P2-243** : `ecluse_redact`, selon `agent/specs/P2-219.md` et les
  décisions de `DECISIONS.md` du 21 novembre : option **B**
  (`Dossier(patronymesConnus: …)`), type opaque de la § 4.1 (`toString` qui ne
  donne que le nombre, pas d'`==`, `jsonEncode` refusé, `vider()` appelé par
  `fermer()`) ; une commune présente dans la liste est masquée ; aucun compte
  dans le journal d'audit, schéma inchangé, limite écrite dans `LIMITES.md`
  § 8 ; entrée invalide (vide, un seul mot de moins de deux lettres, sigle
  exclu, plus de N mots) **refusée à la construction avec un motif, sans la
  valeur** ; la liste n'amorce pas `NomMinusculesDetector` (casse de titre et
  capitales seulement) ; `ajouterPatronymes` sur le dossier pour une liste qui
  grandit ; noms à particule (« de La Fontaine ») et deux noms contigus écrits
  comme limites dans `LIMITES.md`. Test d'abord : sortie octet pour octet
  identique sans liste (corpus v3 et dossiers). **Fini quand** : protocole de
  la § 7 de la spec appliqué (liste exacte, large, sans la bonne personne ;
  noms manqués et masqués à tort au témoin), chiffres dans `bench/ETAT.md` ;
  un test par voie de fuite (exception, `toString`, journal) ; reste du
  tableau de bord inchangé.
- **P2-244** : `AdresseDetector`, table réduite seulement (spec P2-215,
  option 1) : « ST »/« STE » lus « SAINT »/« SAINTE », puis comparaison des
  noms collés (sans espaces) pour absorber apostrophe et tiret perdus. Pas de
  distance d'édition (option 2 reportée, après un témoin de noms longs). Test
  d'abord. **Fini quand** : sur le corpus de la spec, 388 → 280 au plus et les
  trois écritures « ST », apostrophe collée, tiret collé à 0 ; témoins cinq
  chiffres, déterminant, mot neutre devant CEDEX, courriers, noms de forme
  neutre inchangés ; reste du tableau de bord inchangé ; `LIMITES.md` à jour.
- **P2-245** : spec seulement (`agent/specs/P2-245.md`). Un paquet optionnel
  `ecluse_lexique`, sous sa propre licence, fournirait à
  `NomMinusculesDetector` les formes verbales du Lefff (LGPL-LR) ; le cœur et
  `ecluse_redact` restent Apache 2.0 et fonctionnent sans lui. Décrire :
  forme de l'injection (le détecteur reçoit un ensemble de formes, jamais
  d'import du paquet), génération du fichier de formes (script dans `tools/`,
  source et version citées, aucun téléchargement dans la CI), taille estimée,
  fichiers de licence et `DATA_SOURCES.md`, ce que la règle de forme de P2-241
  deviendrait avec ce lexique et avec le référentiel de patronymes (P2-231),
  et ce qu'il faut que le mainteneur vérifie sur la licence. **Aucune donnée
  ajoutée au dépôt.** **Fini quand** : au moins deux options d'architecture
  comparées, une recommandation, les décisions du mainteneur listées.

### P2-246 à P2-248 — Masquages à tort mesurés honnêtement (décisions du 21 novembre)

Contexte : le comparatif du 21 novembre (`f7a94bb`) compte 11 documents sur
24 « masqués à tort » par Écluse contre 2 pour les règles d'EDS-Pseudo. Relus un
par un, ces 11 cas sont : 3 noms de personnes non annotés (« Rappel : Nadia Roux
est attendu… », laissés en clair par EDS-Pseudo), 1 numéro de dossier, 1
téléphone, 3 IBAN à clé invalide, 3 SIREN lus comme FINESS. Le corpus v3
n'annote que les identifiants : la ligne compare donc mal.

- **P2-246** : mesure seulement. Générateur versionné (`bench/`, graine 42) d'au
  moins 400 documents réalistes du soin et du social **sans aucune donnée
  personnelle** : consignes de service, comptes rendus de réunion sans nom,
  protocoles, plannings de salles, notes logistiques, courriers types, avec la
  casse ordinaire, des majuscules de titre, des sigles, des numéros non
  personnels (salles, pages, articles de loi, codes de protocole), des marques,
  des villes et des verbes en tête de phrase. Ajouté à `bench/comparatif.py`
  (option ou second échantillon) sans changer l'échantillon existant.
  **Fini quand** : pour les six configurations, documents et caractères masqués
  à tort, par type prédit, dans `bench/COMPARATIF.md` ; pour Écluse, chaque
  famille de masquage à tort décrite (exemple synthétique) ; aucune correction.
- **P2-247** : mesure seulement. Dans l'échantillon du comparatif, annoter
  (annotation propre au comparatif, sans toucher `generate_corpus.py`) les
  données personnelles présentes mais non annotées par le corpus v3 : noms de
  personnes, téléphones, numéros de dossier. **Fini quand** : la ligne « masqués à
  tort » et la couverture recalculées pour les six configurations ; l'ancienne et
  la nouvelle ligne côte à côte dans `bench/COMPARATIF.md`, avec la règle
  d'annotation écrite ; aucune correction.
- **P2-248** : détecteur FINESS. Quand le nombre suit « SIREN » ou « SIRET »
  (mêmes fenêtres que le contexte FINESS existant), l'entité est de type
  `siren` et non `finess`, **toujours masquée** (le SIREN d'un entrepreneur
  individuel désigne une personne). Jeton, restauration et `LIMITES.md` à jour.
  Test d'abord. **Fini quand** : les 42 SIREN du corpus v3 typés `siren` ;
  précision FINESS du benchmark d'identifiants 75,4 % → 100 % sans perte de
  rappel ; aucune entité de moins masquée sur aucun corpus (même couverture au
  caractère) ; reste du tableau de bord inchangé ou expliqué.

### P2-249 à P2-251 — Référentiel de patronymes et lexique de verbes (licences lues le 21 novembre)

Licences (lues le 21 novembre, voir `DECISIONS.md`) : fichier des noms de
l'INSEE sous Licence Ouverte 2.0 (réutilisation libre, y compris commerciale,
mention « Source : Insee » et date de mise à jour) ; Morphalou 3.1 (ATILF, 2023,
159 271 lemmes, 976 570 formes fléchies) sous LGPL-LR.

- **P2-249** : `humain`. Le réseau des sessions refuse insee.fr et ortolang.fr.
  Le mainteneur télécharge (1) le fichier national des noms (page « Fichier des
  noms État civil » de l'INSEE, format txt) et (2) Morphalou 3.1 au format CSV
  « tout en un » (Ortolang), et les dépose dans la conversation de pilotage ;
  les fichiers dérivés, leurs empreintes SHA-256 et les scripts de génération
  (`tools/`) sont ajoutés par une PR distincte, avant P2-250 et P2-251.
- **P2-250** : **abandonnée le 22 novembre** (décision du mainteneur, voir
  `DECISIONS.md`) : le référentiel ne sert qu'à filtrer le lexique de verbes
  (P2-251) ; l'usage (a), sans effet défini, est abandonné. Mesure préalable dans
  `bench/mesure_patronymes_referentiel.py` (#487). Fiche d'origine : `ecluse_redact`. Table de patronymes dérivée de
  `packages/ecluse_reference/assets/patronymes_effectifs.tsv.gz` (versionné le 21
  novembre ; 218 111 noms normalisés avec effectif 1891-2000 ; attention : des
  mots courants y figurent, par exemple « PRESSE », 1 795 naissances : un seuil
  d'effectif est à mesurer, comme pour les prénoms en P2-149), du fichier de
  l'INSEE (noms seuls, sans effectifs, par le script de `tools/`, test de
  parité), mention dans `DATA_SOURCES.md`. Deux usages seulement (décision du
  21 novembre) : (a) confirmer un mot derrière une tournure de personne
  (P2-220) ; (b) règle de forme de P2-241 (« prénom + mot en minuscule » non
  étendu) appliquée seulement aux mots **absents** du référentiel. Jamais pour
  masquer un mot seul. Test d'abord. **Fini quand** : noms communs à majuscule et
  verbes de réserve des témoins de P2-226 et P2-240/P2-242 mesurés avant/après ;
  corpus adversarial en casse de phrase : noms en clair (entier ou en partie)
  inchangés ou en baisse ; patronymes seuls et dossiers inchangés ; reste du
  tableau de bord inchangé ou expliqué ; `LIMITES.md` à jour (noms nés après
  2000 ou attribués moins de 30 fois absents).
- **P2-251** : nouveau paquet `packages/ecluse_lexique`, sous LGPL-LR (fichier
  `LICENSE` complet, mention de modification datée, crédit ATILF), selon la
  recommandation de la spec P2-245 : un fichier de formes verbales dérivé de
  Morphalou 3.1 (script de `tools/`), chargé par l'application et
  **remplaçable** par l'utilisateur ; `ecluse_redact` reçoit un ensemble de
  formes et n'importe jamais le paquet ; le cœur reste Apache 2.0. Test d'abord.
  **Fini quand** : avec le lexique, verbes de réserve de P2-240 et P2-242 à 0
  masqué ; prénoms et noms des corpus : aucune fuite ajoutée ; sans le lexique,
  sortie octet pour octet identique ; taille du fichier et coût de chargement
  rapportés ; `DATA_SOURCES.md`, `LIMITES.md` et README du paquet à jour.

### P2-252 et P2-253 — Corrections (décisions du 22 novembre)

- **P2-252** : `ecluse_core` (IBAN, FINESS) ou résolution des chevauchements.
  Sur 200 000 documents du corpus d'identifiants (graine 42), 10 IBAN « pièges » à
  clé invalide (« L'IBAN … a été refusé par la banque (clé invalide). ») voient 9
  de leurs chiffres masqués comme FINESS et le reste laissé en clair : un numéro de
  compte partiellement exposé. Décision : un IBAN de forme française complète mais
  à clé invalide est masqué **en entier** (un IBAN mal recopié reste celui de
  quelqu'un), sous un type à choisir et à justifier (iban à confiance réduite, par
  exemple) ; le FINESS ne doit plus être cherché à l'intérieur. Test d'abord, à
  partir d'un cas synthétique qui reproduit le défaut. **Fini quand** : sur le corpus
  de 200 000 documents (`generate_corpus.py --n 200000 --seed 42`), 0 IBAN piège
  masqué en partie (chemin `Ecluse.redact` et moteur seul, chacun nommé) ; vrais
  IBAN et FINESS : rappel inchangé (100 %) ; aucune entité de moins masquée sur
  aucun corpus du tableau de bord ; `LIMITES.md` à jour.
- **P2-253** : `patronymes_connus.dart`. Aujourd'hui une entrée d'un seul mot
  dont la forme en capitales est un sigle exclu du détecteur de noms (« EVA »,
  échelle visuelle analogique) est refusée, et le refus porte sur toute la liste :
  une application qui a une patiente prénommée Eva ne peut pas fournir sa liste.
  Décision : une entrée écrite avec une majuscule initiale suivie de minuscules
  (« Eva ») est acceptée et masquée ; seule la forme tout en capitales reste
  refusée (ou acceptée seulement en casse de titre dans le texte : à justifier).
  Le sigle « EVA » en capitales dans le texte n'est jamais masqué à cause de la
  liste. Test d'abord. **Fini quand** : « Eva » accepté, masqué dans « Eva Martin
  est venue », « EVA 6/10 » non masqué ; refus de « EVA » ou comportement choisi
  documenté ; protocole de P2-243 rejoué sans régression ; `LIMITES.md` à jour.

### P2-254 — IBAN FR à clé fausse, lettre « o » dans la clé, sans libellé

Depuis le 22 novembre (décision du mainteneur, `DECISIONS.md`), le corpus
« libellé fort » (`bench/generate_corpus_libelle_fort.py`) annote comme donnée
personnelle les IBAN à clé fausse **sans libellé** (variante
`cle_fausse_sans_libelle`). Par `Ecluse.redact`, 46 sur 50 sont masqués en
entier ; **les 4 qui partent en clair ont tous une lettre `o` ou `O` à la place
d'un chiffre de la clé** (« FR8o52… », « FRo6… »). `IbanCleInvalideDetector`
(P2-252) exige deux chiffres après `FR` ; le libellé fort (P2-191) tolère cette
lettre, mais il n'y a pas de libellé ici. Le défaut est toléré au tableau de bord
par un plafond de 4 (`PLAFOND_LIBELLE_FORT` dans `bench/etat_attendu.py`).

Travail : admettre `O`/`o` à la place d'un chiffre **dans les deux caractères de
clé** d'un IBAN de forme française complète (`FR` + 2 + 23 caractères), sans
libellé, au même type `iban`, confiance 0,3, avertissement « à vérifier ». Test
d'abord, à partir d'un cas synthétique qui reproduit le défaut. Mesurer le coût :
une suite « FRo… » qui n'est pas un IBAN (référence, code) serait masquée ;
compter les nouveaux masquages sur tous les témoins du tableau de bord et sur le
témoin de 480 documents sans donnée personnelle (`comparatif.py --temoin`).
**Fini quand** : `sans libellé x cle_fausse_sans_libelle` à 0 / 50 en clair et le
plafond retiré ; aucun témoin négatif du tableau de bord ne gagne de masquage (ou
chaque nouveau masquage est listé et justifié dans la PR) ; vrais IBAN : rappel
inchangé ; `LIMITES.md` à jour.

### P2-255 — Recensement des pièges des corpus (mesure)

Le 22 novembre, deux corpus ont changé d'annotation : un IBAN à clé fausse est
désormais une donnée personnelle (`DECISIONS.md`, 22 novembre, points 7 et 8).
D'autres pièges restent « non annotés » sans qu'on ait vérifié s'ils relèvent de
la même logique (NIR à clé fausse, RPPS à Luhn cassé, ADELI à clé fausse,
numéros voisins, SIRET, téléphones, numéros de dossier…).

Travail : pour **chaque** générateur `bench/generate_corpus*.py`, lister chaque
forme de piège ou de témoin négatif qui ressemble à une donnée personnelle ; pour
chacune : exemple synthétique, annotée ou non, traitement actuel par
`Ecluse.redact` (masquée en entier, en partie, en clair, comptée sur le corpus
de graine 42) et la règle de `DECISIONS.md` ou `LIMITES.md` qui s'y applique.
Signaler les cas où l'annotation et la règle se contredisent, ou où une partie
seulement du numéro est masquée. **Ne rien corriger, ne changer aucune
annotation** : les choix reviennent au mainteneur. Rapport dans
`agent/specs/P2-255.md`, terminé par la liste des questions à trancher, chacune
avec ses conséquences mesurées (combien de masquages ou de fuites changeraient).
**Fini quand** : tous les générateurs sont couverts (le rapport liste ceux qui
n'ont aucun piège) ; chaque chiffre vient d'une commande citée.

### P2-256 — `bench/README.md` rejoué (mesure)

`bench/README.md` mêle des chiffres de dates différentes : le tableau principal
et la section « reconnaisseurs NIR et RPPS » ont été remis à jour le 22 novembre
(826 entités), mais d'autres sections citent encore l'état d'avant P2-248 (42
faux positifs FINESS, précision FINESS 75,4 %) ou d'avant l'annotation des IBAN
à clé fausse (778 entités, 214 IBAN, « 67 IBAN »), et le corpus étendu (P1-13)
n'a pas été rejoué depuis. Travail : rejouer chaque mesure citée par le fichier
avec la commande qu'il donne (Écluse ; Presidio seulement si l'environnement le
permet, sinon rescorer les prédictions existantes et le dire), corriger chaque
chiffre, dater chaque section, et garder les anciennes valeurs en note quand
elles ont été publiées. Aucun code ni corpus modifié. **Fini quand** : chaque
chiffre du fichier est relié à une commande rejouée au même commit (cité) ; la
PR liste chaque chiffre changé, avant/après.

### P2-257 — `bench/ETAT.md` dédoublonné (code, documentation seule)

`bench/ETAT.md` (≈ 3 050 lignes) contient 18 titres de section en double : 17
blocs strictement identiques, 1 divergent (des mises à jour successives ont
recopié une série de sections). Travail : ne garder qu'un exemplaire de chaque
section, à sa première place ; pour la section divergente, fusionner les deux
versions sans perdre une ligne d'information (signaler dans la PR ce qui
différait). Mettre à jour l'en-tête du fichier (date, commit). **Aucun chiffre ne
change** : un script dans la PR doit montrer que l'ensemble des lignes du
fichier après est inclus dans l'ensemble des lignes d'avant, plus les seules
lignes de fusion listées. **Fini quand** : aucun titre `## ` en double ;
`bash bench/etat.sh` inchangé (le fichier n'est pas lu par le script, à
vérifier) ; diff relu ligne à ligne pour la section divergente.

### P2-258 — NIR à clé fausse sans libellé (code)

Décision du 23 novembre (`DECISIONS.md`, point 1) : comme l'IBAN (P2-252), un NIR
mal recopié reste celui d'un patient. Aujourd'hui, par `Ecluse.redact`, les NIR
pièges de `bench/generate_corpus.py` (« saisie erronée hier : … a été rejeté »)
partent en clair : 45 / 45 en v3, 29 / 29 en extended (`agent/specs/P2-255.md`,
§ 3, script `bench/recensement_pieges.py`).

Travail, dans cet ordre :
1. **Mesurer le coût avant tout masquage.** Prototype de détection (même place et
   même schéma que `IbanCleInvalideDetector`, P2-252 : détecteur pur dans
   `ecluse_core`) : quinze chiffres (mêmes séparateurs que `NirDetector`), sexe
   1 ou 2, mois 01-12 ou plages admises par `NirDetector`, département plausible,
   **clé fausse**. Compter les nouveaux masquages sur tous les témoins négatifs
   du tableau de bord (`bash bench/etat.sh`) et sur `comparatif.py --temoin`.
   Si un témoin gagne plus de 5 masquages, s'arrêter et ouvrir une PR « bloqué »
   avec la liste.
2. Test d'abord (cas synthétique qui reproduit la fuite), puis le détecteur :
   type `nir`, masqué en entier, confiance 0,3, avertissement « identifiant à clé
   invalide masqué : à vérifier » sans la valeur. Activé dans
   `Ecluse.defaultDetectors` ; `NirDetector` strict inchangé.
3. Annoter `nir` les NIR pièges de `generate_corpus.py` (v3 et extended) et les
   NIR `nombre_sans_libelle` de `generate_corpus_libelle_fort.py` (tous les
   types qui sont un NIR, numéro de sécurité sociale compris ; une fois sur deux
   ils portent une lettre « O »/« o » d'OCR : la détection doit l'admettre à la
   place d'un zéro, comme P2-254 pour l'IBAN), **texte
   inchangé octet pour octet** (comme P2-252 et #493/#494 : test d'empreinte
   SHA-256 des textes, totaux d'entités mis à jour dans les tests).
4. Rejouer : tableau de bord, `bench/comparatif.py` (Presidio : rescorer les
   prédictions existantes si Presidio ne tourne pas, et le dire), mettre à jour
   `bench/COMPARATIF.md`, `bench/README.md`, `bench/etat_attendu.py`,
   `LIMITES.md` (§ 2, retirer le NIR de la ligne « corrections inscrites »).

**Fini quand** : NIR pièges 0 en clair (v3 et extended) ; libellé fort
`sans libellé` NIR 0 en clair ; rappel NIR des vrais NIR inchangé ; chaque
nouveau masquage d'un témoin listé et justifié dans la PR ; la PR donne les
chiffres avant / après du comparatif (entités v3 826 → 871 attendu, à vérifier),
car l'article de benchmark les cite.

### P2-259 — SIRET nommé (code)

Décision du 23 novembre (point 3). « Le SIRET de l'établissement est … » :
quatorze chiffres après le mot « SIRET », en clair 30 / 30 (v3) et 19 / 19
(extended) par `Ecluse.redact` (P2-255). `FinessDetector` type déjà `siren` un
nombre de **neuf** chiffres proche de « SIREN » ou « SIRET » (P2-248) ; le SIRET
de quatorze chiffres n'est pas vu.

Travail : test d'abord ; puis masquer en entier quatorze chiffres (groupés
3 3 3 5 ou collés) **dans la même fenêtre de 40 caractères** après ou avant le
mot « SIRET » (casse indifférente), type `siren`, confiance haute ; clé de Luhn
sur 14 chiffres vérifiée : clé fausse → confiance 0,3 avec avertissement « à
vérifier » (même règle que le libellé fort, P2-188). Sans le mot « SIRET »,
rien ne change. **Aucune annotation nouvelle au banc** (le SIRET n'est pas l'un
des quatre types, décision du 23 novembre point 5) : la mesure se fait par
`bench/recensement_pieges.py`. Coût : nouveaux masquages sur les témoins du
tableau de bord et `comparatif.py --temoin`, listés.
**Fini quand** : SIRET pièges 0 en clair (v3 et extended) ; aucun chiffre du
tableau principal ne change (sinon, expliquer) ; `LIMITES.md` à jour (§ 1 SIREN
et § 2).

### P2-260 — Numéro de TVA intracommunautaire (code)

Décision du 23 novembre (point 4). « N° de TVA intracommunautaire : FR… » :
29 / 35 en clair, 6 / 35 masqués en partie comme RPPS (onze chiffres valides
par hasard, « FR » en clair) par `Ecluse.redact`, corpus extended (P2-255).

Travail : test d'abord ; puis masquer en entier « FR » + deux caractères de clé
+ neuf chiffres (blancs admis comme dans le générateur et dans les formes
usuelles), type `siren`. Clé vérifiée par calcul (`(12 + 3 × (SIREN mod 97))
mod 97`) : clé juste → confiance haute ; clé fausse → seulement derrière un
libellé (« TVA », « n° TVA », « intracommunautaire » dans la fenêtre), confiance
0,3 et avertissement. Le résolveur doit préférer cette entité au RPPS partiel.
Pas de nouvelle annotation au banc ; mesure par `bench/recensement_pieges.py`.
Coût : nouveaux masquages des témoins, listés (« FR » + onze chiffres peut être
une référence).
**Fini quand** : TVA 0 en clair et 0 masqué en partie (extended) ; aucun RPPS du
corpus ne change de type ; `LIMITES.md` à jour.

### P2-261 — SIREN, SIRET et TVA annotés au banc (code)

Décision du 23 novembre, point 8 (`DECISIONS.md`). Depuis P2-259 et P2-260, Écluse
masque à dessein SIREN nommé, SIRET nommé et TVA, mais le banc ne les annote pas :
ils comptent comme faux positifs (v3, moteur seul : 92,4 % / 100 %, 72 FP `siren`,
871 entités ; extended : 185 FP `siren`, TOTAL 70,6 % / 91,7 %).

Travail :
1. **Annoter `siren`**, texte inchangé octet pour octet (test d'empreinte SHA-256
   comme #493/#494), chaque SIREN, SIRET et numéro de TVA que les générateurs
   écrivent **comme tels** : `trap_siret`, `trap_siren`, `tva` et `siren_plain`
   de `bench/generate_corpus.py` (v3 et extended), et toute autre occurrence que
   trouve `bench/recensement_pieges.py`. Le span couvre le numéro entier (« FR » et
   la clé compris pour la TVA). Les nombres de neuf chiffres que le texte ne
   présente pas comme un SIREN ne sont pas annotés. Les noms `trap_*` concernés
   sont renommés ou commentés : ce ne sont plus des pièges.
2. **Témoin flou** (`bench/generate_corpus_flou.py`, variante « identifiants
   d'entreprise ») : la ligne « SIRET … TVA … » n'est plus « rien à masquer ».
   L'annoter `siren` (positifs), ou la remplacer par une ligne sans donnée
   personnelle **sans changer les autres variantes** ; choisir et le justifier
   dans la PR. Après la tâche, le témoin « rien à masquer » doit redonner 0.
3. **Scoreur** : `score.py` et `comparatif.py` gardent un TOTAL tous types, et
   ajoutent la comparaison principale **sur les types communs** (NIR, RPPS, IBAN,
   FINESS, ADELI) : gold et prédictions `siren` retirés **pour tous les outils**,
   même règle. Ligne à part `siren` pour chaque outil (Presidio n'a pas de
   reconnaisseur français : le dire, ne pas l'interpréter).
4. Rejouer tout : `bash bench/etat.sh` (0 ÉCHEC), `comparatif.py` (Presidio :
   rescorer les prédictions existantes si Presidio ne tourne pas, et le dire),
   puis mettre à jour `bench/COMPARATIF.md`, `bench/README.md`, `bench/ETAT.md`,
   `bench/etat_attendu.py`, totaux des tests, `LIMITES.md` (§ 2 : les phrases
   « non annotés au banc » de P2-259 et P2-260). **Ne pas toucher
   `bench/ARTICLE.md`** : l'article est repris par le pilote.

**Fini quand** : textes des corpus identiques (empreintes) ; v3 et extended,
`siren` annoté ; le chemin de chaque chiffre est écrit ; la PR donne un tableau
avant / après pour Écluse et Presidio, tous types **et** types communs, plus la
ligne `siren` ; toute fuite `siren` révélée par l'annotation (SIREN non masqué par
`Ecluse.redact`) est listée par gabarit, **sans être corrigée** dans cette tâche ;
témoin « rien à masquer » à 0.

### P2-262 — Reproduire le banc sur une machine neuve (code, documentation seule)

L'article de benchmark invite à « rejouer ces mesures ». Personne n'a vérifié la
séquence sur une machine vierge : modèles spaCy (`en_core_web_lg`,
`fr_core_news_lg`), EDS-Pseudo installé depuis GitHub, `bench/corpus.jsonl`
préalable au test d'équivalence, durée de Presidio. Travail : partir d'une VM sans
rien d'installé hors Dart et Python, suivre `bench/README.md` à la lettre, noter
chaque écart (commande manquante, ordre faux, version différente, durée), puis
réécrire la section « Reproduire » de `bench/README.md` avec la séquence qui
marche. Rejouer : identifiants sur 1 000 documents (Écluse moteur seul,
`Ecluse.redact`, Presidio par défaut), `bench/comparatif.py --temoin` ; 200 000
documents seulement pour Écluse (Presidio : donner la durée mesurée sur 1 000 et
l'extrapolation, sans le lancer). **Aucun changement de code ni de chiffre** :
un chiffre rejoué qui diffère de `bench/COMPARATIF.md` ou de `bench/README.md`
est rapporté dans la PR, pas corrigé. `bench/ARTICLE.md` n'est pas touché.
**Fini quand** : la PR liste les écarts trouvés et les commandes exactes, avec
les versions installées et les durées ; `bench/README.md` § « Reproduire » à jour ;
les chiffres rejoués concordent ou chaque écart est expliqué.

### P2-267 — Nombres dictés en lettres (code)

Décisions du 23 novembre au soir (`DECISIONS.md`, six points) sur la spec
`agent/specs/P2-155.md`, à lire en entier (§ 3 à § 7). Défaut mesuré
(`Ecluse.redact`, graine 42) : fuite au caractère 97,4 à 98,0 % sur les cinq
variantes de `bench/generate_corpus_transcrit.py`.

Travail, dans l'ordre de la spec § 7 :
1. Test d'équivalence d'abord : tous les corpus existants donnent des prédictions
   identiques octet pour octet avant et après (seconde vue inactive sans
   mot-nombre, garde `identical` comme P2-29).
2. Compléter le générateur de transcrits (graine 42, offsets exacts) avec les
   variantes absentes : « double / triple », « septante / huitante / nonante »,
   « o » pour zéro, séparateurs perdus ; mesurer le défaut avant toute correction.
3. Seconde vue avec table début / fin par caractère ; span ramené aux bornes des
   mots ; lectures ambiguës bornées (64 au plus) et arbitrées par la clé du
   détecteur ; K et K après mot-clé fixés par la mesure (tableau dans la PR).
4. Signalement non bloquant « nombre dicté non reconnu, relire avant envoi »
   pour une suite d'au moins 9 mots-nombres qu'aucune lecture ne valide :
   positions et compte seulement, aucune valeur.
5. Test de coût : 400 000 caractères de mots-nombres, temps linéaire.
6. `LIMITES.md` mis à jour (ce qui est couvert, ce qui reste hors périmètre).

Hors lot : âge en lettres, lettres d'IBAN épelées, corrections du locuteur.
**Fini quand** (conditions de GO, décision point 6) : par type et par variante
dictée, fuite au caractère ≤ 5 % par `Ecluse.redact` (un type dont l'écriture
dépend d'un hors-lot, comme les lettres d'IBAN, est signalé et exclu, avec la
raison) ; 0 masquage à tort sur **tous** les témoins (v3, flou, QI, dossiers,
mots neutres, faux amis, mots-nombres 0 / 300) ; texte restauré identique ;
`bash bench/etat.sh` sans écart hors des lignes prévues. Une condition manquée :
PR « bloqué » avec la mesure complète, sans contournement.

### P2-263 — NIR à clé fausse : fin de ligne, pleine chasse, groupes de 3 (code)

Limites notées à la fusion de P2-258 (#502) : un NIR à clé fausse sans libellé
n'est pas masqué quand il est coupé par une fin de ligne, écrit en chiffres
pleine chasse, ou groupé 3 × 5. Travail : sonde synthétique qui montre la fuite
par `Ecluse.redact`, puis lecture sur la vue de détection (P2-29), sans toucher
au texte ni à `NirDetector` strict ; le NIR à clé nommée à part (P2-42) reste
identique. **Fini quand** : les trois formes masquées en entier à 0,3 avec
l'avertissement « à vérifier » ; 0 masquage nouveau sur les témoins (liste
fournie sinon) ; `etat.sh` inchangé hors lignes prévues.

### P2-264 — Fuite par OCR sans libellé (mesure)

Rien n'est corrigé. P2-191 couvre « O » pour 0 et « l » ou « I » pour 1 derrière
un libellé fort ; P2-254 l'IBAN à clé fausse avec « O ». Sans libellé, un NIR à
clé juste écrit avec un « O » part en clair (compte rendu du 23 novembre matin).
Travail : générateur synthétique (graine 42) qui substitue ces confusions dans
NIR, RPPS, IBAN, FINESS et `siren`, avec et sans libellé, plus un témoin négatif
(mots et références ordinaires contenant ces lettres) ; mesurer par
`Ecluse.redact` la fuite au caractère par type et le nombre de masquages à tort.
Rapport dans `agent/specs/P2-264.md`. **Fini quand** : tableau fuite / masquage à
tort par type et par confusion, avec le chemin mesuré ; proposition chiffrée de
correction (ce qu'elle coûterait sur le témoin), sans code de production.

### P2-265 — `bench/ETAT.md` contrôlé (code)

La session du 23 novembre après-midi a trouvé 3 lignes en retard sur 8 vérifiées
(tableau « Dictée », « v3 sans ponctuation », titre de section). Travail : un
script `bench/` (en s'appuyant sur `bench/verifie_etat.py` s'il convient) compare
chaque valeur courante d'`ETAT.md` à la sortie d'`etat.sh` et sort en erreur au
premier écart, avec la ligne fautive ; l'historique passe dans une section datée
que le script ignore ; tests Python. **Fini quand** : le script passe sur `main`
après mise à jour d'`ETAT.md`, échoue sur une valeur modifiée à la main (test),
et `bench/README.md` dit quand le lancer.

### P2-266 — Test d'équivalence sur machine neuve (code)

Sur une VM neuve, `melos run test` échoue tant que `bench/corpus.jsonl` (ignoré par
git) n'est pas généré (`packages/ecluse_bench/test/golden_equivalence_test.dart`).
Travail : le message d'échec donne la commande exacte
(`python3 bench/generate_corpus.py --n 1000 --seed 42 --out bench/corpus.jsonl`) ;
même phrase dans `bench/README.md`. Pas d'appel à Python depuis le test, pas de
saut silencieux (règle 4). **Fini quand** : sur une VM sans corpus, l'échec affiche
la commande ; avec le corpus, le test passe comme avant.

### P2-268 — Identifiants lus par OCR (code)

Décision du 23 novembre, nuit (`DECISIONS.md`, six points), sur le rapport
`agent/specs/P2-264.md` (à lire en entier) et son prototype
`bench/ocr_proposition.py`. Défaut mesuré par `Ecluse.redact` sur
`bench/flou/corpus_ocr.jsonl` : sans libellé, fuite au caractère NIR 97,6 %,
RPPS 98,8 %, IBAN 22,2 %, FINESS 100 %, SIREN 99,1 % ; avec libellé, FINESS
99,5 % et SIREN 96,3 % (non relus).

Travail :
1. **Durcir le témoin d'abord** : ajouter à `bench/generate_corpus_ocr.py`
   (graine 42) un témoin négatif de suites ordinaires denses en O/o/l/I et
   chiffres (références de commande, lots, codes produits, numéros de pièce,
   identifiants informatiques), au moins 400 documents ; mesurer le prototype
   dessus et donner le nombre de faux accords par type **avant** tout code.
   Plus de 0 faux accord pour une clé forte sans libellé : s'arrêter, PR
   « bloqué » avec la liste.
2. Test d'abord (cas synthétiques qui montrent la fuite), puis la règle dans
   `ecluse_redact` (ou un détecteur pur de `ecluse_core`, comme
   `IbanCleInvalideDetector`) : suite de l'alphabet `[0-9OolI]`, séparateurs de
   groupe tolérés, au moins une lettre d'OCR, identifiant valide une fois les
   lettres relues. NIR et IBAN avec ou sans libellé ; RPPS, FINESS, SIREN, ADELI
   seulement derrière un libellé ou un mot-clé (même liste que P2-267 si elle
   convient, sinon la justifier). Masqué en entier, type de l'identifiant,
   confiance 0,3, avertissement « à vérifier » sans la valeur.
3. Aucun changement sans lettre d'OCR : prédictions identiques octet pour octet
   sur tous les autres corpus (`bench/equivalence_predictions.sh`).
4. Rejouer `bash bench/etat.sh`, `python3 bench/controle_etat.py` (bloc régénéré
   avec `--propose` si les lignes OCR changent, et seulement elles), mettre à
   jour `LIMITES.md` et `agent/specs/P2-264.md` (§ résultat après correction).

**Fini quand** : par `Ecluse.redact`, sans libellé, fuite NIR et IBAN ≤ 5 % ;
avec libellé, fuite ≤ 5 % pour les cinq types ; sans libellé, RPPS, FINESS et
SIREN inchangés (et le dire) ; **0 masquage à tort** sur le témoin d'origine
(400), le témoin durci, `corpus_flou_realiste`, `corpus_courriers`, le corpus
principal et tous les témoins d'`etat.sh` ; tableau avant / après dans la PR.

### P2-269 — Presidio rejoué sur 200 000 documents (mesure)

L'article de benchmark cite Presidio sur 200 000 documents à partir de ses
prédictions du 21 novembre (commit `c3de6a8`), **rescorées** sur l'annotation du
23 novembre, pas rejouées. P2-262 a mesuré ≈ 30 minutes extrapolées. Travail :
générer le corpus de 200 000 documents (graine 42), lancer `bench/run_presidio.py`
tel que livré (seuil 0,35, `en_core_web_lg`), scorer avec `bench/score.py`
(tous types, types communs, ligne `siren`, fuite au caractère). Comparer au
rescorage : P 100 %, rappel types communs 16,7 %, tous types 15,2 %, IBAN
27 820 vrais positifs. Rapport dans `agent/specs/P2-269.md`, avec versions et
durée. **Rien n'est corrigé** ; `bench/ARTICLE.md` non touché. **Fini quand** :
chiffres rejoués donnés avec leur chemin, et chaque écart au rescorage expliqué
(ou « aucun écart »).

### P2-270 — Nombres dictés : témoin durci (mesure)

Le témoin « mots-nombres » (300 phrases) donne 0 prédiction après P2-267, mais
la PR #511 signale trois incertitudes : mots-clés de validation faible tirés des
corpus synthétiques (« code » est large), signalement « nombre dicté non
reconnu » possible sur une phrase ordinaire dense en nombres, K = 6 que le témoin
ne départage pas de 4. Travail : générateur synthétique (graine 42) d'au moins
600 phrases ordinaires dictées, sans identifiant : montants et prix, horaires et
durées, dates, adresses en lettres, posologies et quantités, consignes et
digicodes avec le mot « code », numéros de chambre ou de poste. Mesurer par
`Ecluse.redact` : masquages à tort par type, signalements à tort, et le même
tableau pour K = 4, 6 et 8. Rapport dans `agent/specs/P2-270.md`. **Rien n'est
corrigé.** **Fini quand** : tableau par famille de phrases et par type prédit,
exemples synthétiques des cas à tort, et proposition chiffrée (mot-clé à retirer,
K à changer) avec son effet sur les variantes dictées de P2-267.

### P2-271 — Nombres dictés : FINESS chevauché par un établissement (code)

Après P2-267, par `Ecluse.redact`, 6 à 9 FINESS dictés sur 129 ne sont pas
couverts en entier (1 à 17 caractères en clair) : un nom d'établissement détecté
avant (« ch de metz finess … ») l'emporte au tri des chevauchements (PR #511,
« ce qui reste incertain »). Travail : d'abord la mesure des cas exacts sur les
cinq variantes dictées (liste par gabarit) ; puis test qui montre la fuite ; puis
correction de la résolution des chevauchements pour qu'un identifiant validé
venu de la seconde vue soit couvert en entier (étendre l'établissement ou garder
les deux étendues), sans rien changer hors des passages dictés. **Fini quand** :
FINESS dicté 129 / 129 couverts en entier sur chaque variante ; prédictions
identiques octet pour octet sur tous les autres corpus
(`bench/equivalence_predictions.sh`) ; `python3 bench/controle_etat.py` conforme
(bloc régénéré pour les seules lignes dictées) ; témoins à 0.

### P2-272 — Masquages à tort hérités sur suites denses (mesure)

Le témoin durci de P2-268 (`bench/generate_corpus_ocr.py`, 450 documents de
références, lots et codes ordinaires) donne 14 masquages à tort **déjà présents
avant P2-268** (compte rendu du 24 novembre, nuit) : IBAN de forme française à clé
fausse sans libellé (P2-252) 10, NIR à clé fausse avec « o » (P2-258) 1, adresse
« cinq chiffres + mot » 2, FINESS neuf chiffres 1. Travail : par `Ecluse.redact`,
lister ces cas par détecteur et par gabarit ; pour chaque détecteur, simuler deux
ou trois gardes (par exemple : séparateurs de groupe de quatre exigés pour l'IBAN
à clé fausse sans libellé, deux chiffres de clé réels, mot-clé voisin) et mesurer
pour chacune les masquages à tort évités et le **rappel perdu** sur les corpus à
clé fausse (v3 : 48 IBAN et 45 NIR ; libellé fort ; 200 000 documents si le temps
le permet). Rapport dans `agent/specs/P2-272.md`. **Rien n'est corrigé.**
**Fini quand** : tableau détecteur × garde (masquages à tort évités, identifiants
perdus), chemin mesuré écrit, recommandation chiffrée pour le mainteneur.

### P2-273 — Nombres dictés : retirer « code » des mots-clés faibles (code)

P2-270 (`agent/specs/P2-270.md`) : avec « code » dans `_motCleFaible`, le témoin
durci donne 3 masquages à tort (FINESS 1, RPPS 2, famille « codes ») ; sans lui,
0, et aucun changement sur les six variantes dictées. Travail : test qui montre
un des 3 cas, retrait du mot, rejeu. **Fini quand** : témoin durci à 0 masquage à
tort ; six variantes dictées à 943 / 943 couverts comme après P2-271 ;
prédictions identiques octet pour octet ailleurs
(`bench/equivalence_predictions.sh`) ; `python3 bench/controle_etat.py`
conforme.

### P2-274 — Nombres dictés : seuil du signalement (mesure)

P2-270 : 46 signalements « nombre dicté non reconnu » à tort sur 630 phrases,
tous des codes dits de 9 chiffres ou plus ; le seuil est 9 mots-nombres. Travail :
mesurer, par `Ecluse.redact` (paramètre de seuil exposé à un script de banc
seulement, sans changer le produit), les seuils 9, 11 et 13 : signalements à tort
sur le témoin durci, et identifiants dictés **non validés** encore signalés sur
les corpus dictés (NIR à 15, IBAN à 27, avec clé fausse ou mot perdu).
Rapport dans `agent/specs/P2-274.md`. **Rien n'est corrigé.** **Fini quand** :
tableau seuil × (signalements à tort, identifiants non validés signalés), et
recommandation chiffrée.

### P2-275 — OCR : trous restants (code)

Après P2-268 (#518), par `Ecluse.redact` : 4 NIR corses (« 2A »/« 2B ») sur 120
lus avec une lettre d'OCR sans libellé restent en clair ; un identifiant derrière
un libellé, à clé fausse une fois relu et écrit avec des séparateurs multiples,
n'est pas couvert. Le témoin durci des mots-nombres (P2-270) n'est pas dans
`etat.sh`. Travail : sonde synthétique qui montre chaque trou, puis correction,
puis ajout du témoin durci au tableau de bord (`etat.sh`, `etat_attendu.py`,
bloc de `ETAT.md` régénéré par `controle_etat.py --propose`). Garder la règle
« sexe 1 ou 2 » pour un NIR relu sans libellé. **Fini quand** : les 4 NIR corses
masqués à 0,3 avec l'avertissement OCR ; le cas libellé + clé fausse + séparateurs
multiples masqué ; 0 masquage à tort nouveau sur tous les témoins (dont le témoin
durci de P2-268) ; prédictions identiques ailleurs ; `controle_etat.py` conforme.

### P2-276 — Gardes à coût nul contre les masquages à tort hérités (code)

Mesure de P2-272 (`agent/specs/P2-272.md`, chemin `Ecluse.redact`) : les gardes
`nir_suitelettre`, `finess_suitelettre` et `adr_confusables` (prototype
`bench/gardes_faux_accords_patch.py`) retirent des masquages à tort du témoin
durci sans perdre un seul identifiant sur v3, libellé fort, OCR, la sonde et les
200 000 documents. `iban_g45` est **hors de cette tâche** : il perd 40 / 520 IBAN
en groupes de trois à la sonde, le mainteneur doit trancher. Travail : test qui
montre chaque masquage à tort, puis les trois gardes dans le produit, puis rejeu.
**Fini quand** : masquages à tort du témoin durci réduits du nombre que la mesure
de P2-272 prévoit pour ces trois gardes seules (le donner) ; 0 identifiant perdu
sur v3, libellé fort, OCR, sonde et 200 000 documents ; prédictions identiques
ailleurs (`bench/equivalence_predictions.sh`) ; `python3 bench/controle_etat.py`
conforme (bloc régénéré pour les seules lignes prévues).

### P2-277 — IBAN à clé fausse en paires, adresse avec arrondissement (code)

Trous vus par la sonde de P2-272 (`bench/generate_sonde_gardes.py`), par
`Ecluse.redact` : IBAN de forme française à clé fausse écrit en paires de
chiffres, 0 / 40 couverts ; adresse « code postal + commune avec arrondissement »
(« … Lyon 3e »), 0 / 140 couverts en entier. Travail : test d'abord, puis
correction, sans toucher les autres formes. **Fini quand** : 40 / 40 et
140 / 140 couverts en entier ; 0 masquage à tort nouveau sur tous les témoins
(dont le témoin durci de P2-268) ; prédictions identiques ailleurs ;
`controle_etat.py` conforme.

### P2-278 — Sonde et dictée abîmée suivies par le tableau de bord (code)

La sonde de P2-272 et les corpus d'identifiants dictés abîmés de P2-274
(`bench/generate_corpus_dicte_non_valide.py`) ne sont pas dans `bench/etat.sh` :
leurs trous ne sont pas suivis. Travail : les ajouter à `etat.sh`,
`etat_attendu.py`, `etat_exemple.txt`, et régénérer le bloc d'`ETAT.md` par
`controle_etat.py --propose`. **Fini quand** : lignes ajoutées ; aucun chiffre
existant ne change ; `controle_etat.py` conforme ; tests Python verts.

### P2-279 — Faux accords par détecteur, avec intervalle (mesure)

14 / 450 au témoin durci de P2-268 est trop petit pour une barre d'erreur.
Travail : témoin durci élargi (au moins 5 000 documents, mêmes familles que
P2-268, graine 42) et 200 000 documents sans identifiant (gabarits de
`bench/generate_corpus_temoin.py` ou équivalent) ; par `Ecluse.redact`, taux de
masquages à tort par détecteur (IBAN à clé fausse P2-252, NIR à clé fausse P2-258,
OCR P2-268, adresse, FINESS, nombres dictés) avec un intervalle de confiance à
95 %. Rapport dans `agent/specs/P2-279.md`. **Rien n'est corrigé.** **Fini
quand** : tableau détecteur × (taux, intervalle, exemples synthétiques), chemin
mesuré écrit.

### P2-280 — Signalement de la dictée : autres critères (mesure)

P2-274 : en jouant seulement sur le nombre de mots, 46 / 24 / 0 signalements à
tort (seuils 9 / 11 / 13) contre 11 / 18 / 41 identifiants abîmés passés sans
avertissement. Travail : mesurer d'autres critères, seuls ou combinés au seuil
9 (mot voisin « code », « digicode », « mot de passe » qui coupe le signalement ;
forme d'un identifiant connu, comme 15 ou 27 positions ; présence d'un libellé
d'identifiant). Mêmes corpus que P2-274. Rapport dans `agent/specs/P2-280.md`.
**Rien n'est corrigé.** **Fini quand** : tableau critère × (signalements à tort,
identifiants abîmés sans avertissement) et recommandation chiffrée.

### P2-281 — Signalement perdu sur les IBAN dictés recouverts (code)

Régression trouvée par la session du 24 novembre (matin, 2), bissectée sur le
commit de P2-275 (`34f4ca8`) : par `Ecluse.redact`, sur les corpus d'identifiants
dictés abîmés de P2-274, 5 IBAN signalés « nombre dicté non reconnu » ne le sont
plus, parce qu'une entité `iban` les recouvre en partie. « Rien » (identifiant
abîmé passé sans masquage ni avertissement) : 8 / 3 au rapport de P2-274, 9 / 7
sur `main`. Travail : test d'abord sur ces 5 documents ; puis le signalement
porte aussi une suite dictée **recouverte en partie** par une entité. **Fini
quand** : « rien » ≤ 8 / 3 sur les deux corpus abîmés ; 0 masquage à tort de plus
sur les témoins mots-nombres (300) et durci (630) ; prédictions identiques
ailleurs ; `python3 bench/controle_etat.py` conforme (bloc régénéré pour les
seules lignes de dictée abîmée).

### P2-282 — Signalement coupé par un mot voisin (code)

Mesure de P2-280 (`agent/specs/P2-280.md`) : un mot voisin (« code »,
« digicode », « mot de passe ») à 100 caractères au plus, sauf libellé
d'identifiant dans la même fenêtre, ramène les signalements à tort de 49 à 0 sur
le témoin durci (630), sans silence de plus. Réserve de la mesure : critère choisi
après lecture du témoin. Travail : test d'abord, dont un « code IBAN … » qui doit
rester signalé ; puis la règle ; puis un **témoin neuf** (graine 43, mêmes
familles que P2-270, jamais lu avant) pour vérifier que le gain tient. **Fini
quand** : 0 signalement à tort sur le témoin durci ; sur le témoin neuf, résultat
donné avant / après ; silences ≤ base de P2-281 ; `controle_etat.py` conforme.

### P2-283 — IBAN de clé juste écrit en paires (code)

Après P2-277 (#529), un IBAN de clé **juste** écrit en paires avec séparateur après
« FR » n'est pas pris par `IbanFrDetector` : sonde manuelle, seul un morceau est
masqué comme téléphone. Travail : ajouter à la sonde de P2-272 40 cas par
écriture (paires, clé juste), mesurer par `Ecluse.redact`, puis corriger. Ne pas
couvrir les clés à lettre en paires (9 faux accords de plus au témoin, #529).
**Fini quand** : 40 / 40 couverts en entier ; 0 masquage à tort nouveau sur tous
les témoins (dont le témoin durci de P2-268) ; prédictions identiques ailleurs ;
`controle_etat.py` conforme.

### P2-284 — Faux accords suivis par le tableau de bord (code)

P2-279 (`agent/specs/P2-279.md`) mesure les faux accords par détecteur sur un
témoin durci de 5 000 documents et 5 600 phrases ordinaires (162 / 5 000 avant
P2-276, 129 après). Travail : ces deux jeux (pas les 200 000, trop longs) dans
`etat.sh`, `etat_attendu.py`, `etat_exemple.txt`, bloc d'`ETAT.md` régénéré.
**Fini quand** : lignes par détecteur ajoutées ; aucun chiffre existant ne
change ; `controle_etat.py` conforme ; tests Python verts.

### P2-285 — Établissement masqué sans personne (mesure)

P2-279 : sur 200 000 documents du soin sans donnée personnelle, 7 965 (3,98 %)
voient un établissement générique masqué (« SSIAD à Angers », « Résidence
Autonomie »). `DECISIONS.md` et `LIMITES.md` assument déjà « CHU à Lille ».
Travail : décompte par forme (sigle seul, sigle + ville, nom générique en
majuscules de titre, autre), avec exemples synthétiques, et comparaison avec ce
que les décisions assument. Rapport dans `agent/specs/P2-285.md`. **Rien n'est
corrigé.** **Fini quand** : tableau forme × taux ; pour chaque forme, garder,
restreindre ou signaler, avec ce que chaque choix coûterait en établissements
nommés manqués sur les corpus annotés.

### P2-286 — Démo : chiffres des mesures et exemple « pièges » (code)

La démo locale (`packages/ecluse_demo`) montre le trajet en quatre panneaux mais
aucun chiffre de mesure. Travail : (1) un encart statique sous les panneaux,
trois barres : identifiants entièrement masqués sur 200 000 documents (Écluse
100 %, Presidio 16,7 %), données personnelles couvertes sur 397 entités
(Écluse 100 %, Presidio fr 70 %, Presidio par défaut 53 %, EDS-Pseudo 52 %,
spaCy 47 %), documents sans donnée personnelle masqués à tort sur 480 (Écluse
3 %, EDS-Pseudo 54 %, Presidio par défaut 93 %, Presidio fr 95 %, spaCy
100 %), chacune avec sa réserve (corpus du projet, petits échantillons) et la
date de mesure ; les chiffres viennent de `bench/COMPARATIF.md` et de l'article,
pas d'une saisie libre. (2) Un exemple de plus dans
`ecluse_redact/lib/src/samples.dart`, entièrement fictif : note de liaison
avec un NIR à clé fausse (avertissement « à vérifier » attendu), un IBAN écrit
avec espaces multiples, insécable et tabulation, et des phrases sans personne
(salle, page, article de loi, sigles CHU, CPAM, HAD) ; bouton de chargement
dans `web/index.html`. (3) Les réponses de démonstration ne s'affichent pas en
markdown brut : `**gras**` du LLM rendu ou retiré à l'affichage.
**Fini quand** : encart et exemple visibles ; test du nouvel exemple (5 entités,
avertissement de clé, 0 masquage dans les deux dernières phrases) ; tests de la
démo verts ; aucun nom de structure réelle.

### P2-287 — Mot courant lu comme commune dans le rapport de risque (mesure)

Constaté le 24 novembre sur un texte fictif passé par la démo : « Son numéro de
sécurité sociale… » en tête de phrase donne un quasi-identifiant `lieu` « Son »
(commune homonyme), F = 89, et le rapport l'affiche. Travail : vérifier si
`LIMITES.md` ou P1-31 couvrent déjà ce cas ; compter, sur les corpus du dépôt et
le témoin sans donnée personnelle, les QI `lieu` qui sont des mots outils ou
courants en tête de phrase (« Son », « Sept », « Bourg »…), avec exemples
synthétiques. Rapport dans `agent/specs/P2-287.md`. **Rien n'est corrigé.**
**Fini quand** : tableau mot × occurrences × effet sur la bande de risque ;
recommandation chiffrée (liste d'exclusion, exigence d'une préposition « à »,
« de », ou statu quo).

### P2-288 — Faux accords IBAN : 89 → 102 (mesure)

Le témoin élargi de P2-279 (5 000 documents) donnait 89 documents à tort pour
l'IBAN à clé fausse (P2-252) à la mesure de P2-279 ; le tableau de bord de P2-284
en donne 102. Cause probable : P2-277 (IBAN en paires), peut-être P2-283 (paires à
clé juste) ; non rejoué. Travail : par `Ecluse.redact`, rejouer le témoin élargi
aux commits avant P2-277, après P2-277 et après P2-283 (`git worktree`, sans rien
changer sur `main`) ; lister par gabarit et par forme les documents qui changent,
avec exemples synthétiques. Rapport dans `agent/specs/P2-288.md`. **Rien n'est
corrigé.** **Fini quand** : la hausse est attribuée commit par commit et forme par
forme ; pour chaque forme, ce qu'une garde coûterait en IBAN perdus sur la sonde et
les corpus à clé fausse.

### P2-289 — Établissements : « à » absorbé dans le nom (code)

Mesure de P2-285 (`agent/specs/P2-285.md`, « Constat qui change la question ») :
dans `etablissement_detector.dart`, `_word = "[A-ZÀ-Ÿ]…"` ; l'intervalle `À-Ÿ`
(U+00C0–U+0178) contient les minuscules accentuées U+00E0–U+00FF, dont « à », qui
passe pour un mot en casse de titre : « CHU à Lille » est absorbé. Variante
mesurée `[A-ZÀ-ÖØ-ÞŒ]` : documents sans personne masqués à tort 7 965 → 2 063
(sigle + « à » + ville 5 902 → 0) ; réaliste, bornes exactes 317 → 400 / 400 ;
aucun établissement annoté manqué. Travail : test d'abord ; correction ; vérifier
et corriger de même les trois classes `[A-ZÀ-Ÿ]` de `coupures_de_nom.dart` (avec
la mesure de chacune) ; **ne pas toucher** « type + mot générique » (« Résidence
Autonomie », décision du mainteneur en attente). **Fini quand** : chiffres de la
variante retrouvés par `Ecluse.redact` ; 0 établissement ni nom annoté manqué sur
tous les corpus ; `controle_etat.py` conforme (bloc régénéré pour les seules
lignes prévues, chaque écart expliqué dans la PR) ; prédictions identiques sur les
corpus sans établissement.

### P2-290 — Établissements corrigés : casse et mise en page (mesure)

P2-285 n'a pas rejoué les variantes de casse et de mise en page. Après P2-289,
mesurer par `Ecluse.redact` les établissements annotés (couverts en entier, bornes
exactes) et les masquages à tort sur les variantes de `generate_corpus_flou.py`
(tout en majuscules, tout en minuscules, 60 et 90 colonnes, titres) et sur le
témoin de 480 documents de l'article (`comparatif.py --temoin`, ligne Écluse :
16 / 480 avant). Rapport dans `agent/specs/P2-290.md`. **Rien n'est corrigé.**
**Fini quand** : tableau variante × (couverts, bornes exactes, à tort) avant /
après P2-289, et le nouveau chiffre Écluse du témoin de 480 documents, pour
l'article.

### P2-291 — Signalements à tort suivis par le tableau de bord (code)

P2-282 (#543) a ramené les signalements « nombre dicté non reconnu » à tort de 49
à 0 (témoin durci, graine 42) et de 41 à 0 (témoin neuf, graine 43), mais
`bench/etat.sh` n'a pas bougé : ces signalements ne sont pas suivis. Travail :
lignes « signalements à tort » pour le témoin durci (630), le témoin neuf (630,
graine 43, générateur versionné) et le témoin d'origine (300), par
`Ecluse.redact`, dans `etat.sh`, `etat_attendu.py`, `etat_exemple.txt`, bloc
d'`ETAT.md` régénéré par `controle_etat.py --propose`. **Fini quand** : lignes
ajoutées, aucun chiffre existant ne change, `controle_etat.py` conforme, tests
Python verts.

### P2-292 — Coût réel de la garde du mot voisin (mesure)

Réserve de P2-282 : son coût n'est pas mesurable, parce qu'aucun corpus ne place
« code », « digicode », « mot de passe », « mdp » ou « pin » devant un
identifiant. Travail : corpus synthétique (graine 42) d'identifiants dictés
abîmés (mot perdu, clé fausse : mêmes familles que P2-274), précédés à 0 à 100
caractères d'un mot voisin, avec et sans libellé d'identifiant dans la fenêtre ;
mesurer par `Ecluse.redact` les identifiants passés sans masquage ni
avertissement. Rapport dans `agent/specs/P2-292.md`. **Rien n'est corrigé.**
**Fini quand** : tableau mot voisin × distance × (avec / sans libellé) des
identifiants passés sans avertissement, et recommandation chiffrée (garder,
raccourcir la fenêtre, retirer un mot).

### P2-293 — IBAN en paires : sonde élargie (mesure)

P2-288 (`agent/specs/P2-288.md`) a chiffré cinq gardes contre les 13 faux accords
« FR + séparateur + 11 paires + 1 », mais sur une sonde à espaces seuls. Travail :
élargir `bench/generate_sonde_gardes.py` (ou une sonde dédiée, graine 42) aux
séparateurs point, tiret et barre, et aux corps avec confusions d'OCR (O/o, l/I),
clé juste et clé fausse ; mesurer par `Ecluse.redact` le coût de chaque garde de
P2-288 (IBAN perdus) et son gain (faux accords évités au témoin élargi de
P2-279). Rapport dans `agent/specs/P2-293.md`. **Rien n'est corrigé.** **Fini
quand** : tableau garde × écriture (perdus, évités) et recommandation chiffrée.

### P2-294 — Établissements en 60 colonnes (code)

**Bloquée (PR #551, fermée sans fusion)** : la fiche est fausse. Les trois
documents ne sont pas couverts en partie : `Ecluse.redact` les refuse en entier
(tableau ambigu, aucune fuite). Remplacée par P2-296.

Après P2-289, trois établissements du corpus flou réaliste coupé à 60 colonnes
restent couverts en partie par `Ecluse.redact` (« IME La Source », « CH de
Vesoul », « SSIAD de Gray », identiques avant et après P2-289). Travail : test
qui montre chaque cas, puis correction (recollage de fin de ligne ou portée du
nom d'établissement), sans changer les prédictions ailleurs. **Fini quand** :
400 / 400 couverts en entier sur le réaliste à 60 colonnes ; prédictions
identiques sur les autres corpus (`bench/equivalence_predictions.sh`) ;
`controle_etat.py` conforme (bloc régénéré pour les seules lignes prévues).

### P2-295 — « Type + mot générique » (spec)

P2-285 et P2-289 : sur 200 000 documents sans personne, 2 063 voient masqué un
établissement générique (« Résidence Autonomie », « Foyer d'accueil »…). La
décision est au mainteneur. Travail : spec dans `agent/specs/P2-295.md`, avec au
moins trois options chiffrées par mesure (laisser ; liste fermée de mots
génériques ; exiger un nom propre après le type), chacune avec ses masquages à
tort évités et ses établissements annotés perdus sur les corpus flou réaliste,
adversarial et principal, et une recommandation. **Aucune ligne de code de
production.** **Fini quand** : tableau option × (évités, perdus) et questions
fermées pour le mainteneur.

### P2-296 — Faux tableau à 60 colonnes (mesure)

P2-294 (PR #551) : sur le flou réaliste coupé à 60 colonnes
(`generate_corpus_flou.py --n 400 --seed 42`, puis
`generate_corpus_mise_en_page.py --largeur 60`), les documents 27, 292 et 395
sont refusés par `Ecluse.redact` (`TableauAmbiguException`, « ligne 7 : 3
colonnes au lieu de 2 »). Le refus fait ce qu'il doit : rien ne part. Mais trois
documents sur 400 (0,75 %) ne sont pas traités du tout. Travail : trouver pourquoi
la coupure à 60 colonnes fabrique un tableau de noms (`tableau_csv.dart`) ;
simuler au plus trois règles plus strictes (le temps de la mesure, jamais
commitées) et mesurer pour chacune, par `Ecluse.redact` : documents refusés à tort
évités sur les largeurs 60 et 90, et vrais tableaux de noms **acceptés à tort**
(donc envoyés) sur les corpus de tableaux du dépôt. Rapport dans
`agent/specs/P2-296.md`. **Rien n'est corrigé.** **Fini quand** : cause écrite,
tableau règle × (refus évités, vrais tableaux acceptés à tort), recommandation
chiffrée. Si une règle accepte un seul vrai tableau à tort, elle est déconseillée
(règle 4 de `CLAUDE.md`).

### P2-297 — Établissements en majuscules sans type `etablissement` (mesure)

P2-290 et P2-295 : en majuscules, 69 établissements sur 400 du flou réaliste et
98 sur 114 de l'adversarial sont couverts en entier, mais par aucune entité de
type `etablissement`. Travail : par `Ecluse.redact`, dire par quel type chacun est
couvert (personne, lieu, autre), document par document, et ce que cela change
pour la restauration et pour le rapport de risque (type affiché, F). Vérifier si
`LIMITES.md` le dit déjà (mots-clés lus dans leur casse d'origine). Rapport dans
`agent/specs/P2-297.md`. **Rien n'est corrigé.** **Fini quand** : tableau type
couvrant × corpus, effet sur la restauration et sur le rapport, et
recommandation chiffrée (correction ou ligne de `LIMITES.md`).

### P2-298 — Témoin de 480 documents : mettre à jour le comparatif (code)

P2-290 : après P2-289, Écluse masque à tort 9 documents sur 480 du témoin sans
donnée personnelle (contre 16), tous « Résidence Autonomie » ou « Foyer D'accueil
Médicalisé ». `bench/COMPARATIF.md` (ligne « Documents masqués à tort ») et
`bench/ARTICLE.md` disent encore 16 / 480. Travail : rejouer
`python3 bench/comparatif.py --temoin` sur `main`, reporter les chiffres Écluse
(documents et caractères), dire en une phrase d'où viennent les 9 restants et
renvoyer à P2-295 ; ne toucher aucun chiffre des autres outils sans l'avoir
rejoué. **Fini quand** : les deux fichiers disent la valeur rejouée, la commande
pour la reproduire y figure, `controle_etat.py` conforme.

### P2-299 — Garde du mot voisin : avertissement au lieu du silence (code)

Décision du 26 novembre, point 3. Mesure P2-292 : quand « code », « digicode »,
« mot de passe », « mdp » ou « pin » précède à moins de 100 caractères un
identifiant dicté non reconnu sans libellé, la garde de P2-282 coupe le
signalement et 94 % de ces identifiants partent sans avertissement. Travail : test
d'abord (le corpus de `bench/generate_corpus_mot_voisin.py` montre le silence),
puis, dans ce cas seulement, émettre un avertissement distinct et moins pressant
(« suite de nombres dictés précédée d'un mot comme “code” : non masquée,
à vérifier »), jamais la valeur. Le signalement ordinaire reste coupé.
**Fini quand** : par `Ecluse.redact`, 0 identifiant du corpus mot voisin
(≤ 100 caractères, sans libellé) sans aucun avertissement (contre 6 214) ; les
témoins de P2-291 donnent toujours 0 signalement « nombre dicté non reconnu » à
tort, et le nombre d'avertissements distincts y est écrit dans `bench/ETAT.md`
(attendu : de l'ordre de 49 sur le témoin durci) ; aucun masquage changé ailleurs
(`bench/equivalence_predictions.sh`) ; `LIMITES.md` dit le nouvel avertissement.

### P2-300 — Gardes de P2-272 (code)

Décision du 26 novembre, points 0 et 1. Travail : brancher, dans le code produit,
les quatre gardes mesurées par `agent/specs/P2-272.md`
(`bench/gardes_faux_accords_patch.py`) : `nir_suitelettre`, `finess_suitelettre`,
`adr_confusables`, `iban_g45`. Pour `iban_g45`, un IBAN à clé fausse en groupes de
trois que la garde ne masque plus produit un avertissement « à vérifier » dans
`RedactResult.warnings` (sans la valeur). Test d'abord pour chaque garde.
**Fini quand** : témoin durci de P2-268 14 → 2 documents masqués à tort ; 0
identifiant perdu sur v3, libellé fort, OCR et 200 000 documents ; sonde de
`bench/generate_sonde_gardes.py` : les 40 IBAN en groupes de trois sont tous
signalés ; `controle_etat.py` conforme, bloc régénéré pour les seules lignes
prévues ; `LIMITES.md` à jour.

### P2-301 — « Type + mot générique » : liste fermée (code)

Décision du 26 novembre, point 5 (option 2 de `agent/specs/P2-295.md`). Travail :
un type d'établissement en toutes lettres suivi seulement de mots d'une liste
fermée de mots génériques (au départ : Autonomie, D'accueil, Médicalisé,
Médicalisée, Services, Social, Agricole) n'est pas masqué. La liste est une
constante documentée, extensible. Test d'abord. **Fini quand** : 200 000 documents
sans personne 2 063 → 0 pour les mots de la liste ; témoin de 480 documents
9 → 0 ; 0 établissement annoté perdu sur le flou réaliste et adversarial (7
présentations) ; `LIMITES.md` dit que la liste ne connaît que ce qu'elle contient
et qu'un établissement réellement nommé « Résidence Autonomie » ne serait pas
masqué ; si P2-298 est fusionnée, `bench/COMPARATIF.md` et `bench/ARTICLE.md`
mis à jour avec la valeur rejouée.

### P2-302 — Mots courants lus comme commune (code)

Décision du 26 novembre, point 6 (recommandation de `agent/specs/P2-287.md`).
Travail : liste d'exclusion des mots courants qui, en tête de phrase, ne sont pas
lus comme un lieu (« Son », « Aucun », « Mont », « Cours », « Salles », « Vers »,
« Contre »…, les 27 mots du rapport), extensible, avec
`bench/generate_sonde_mots_courants.py` comme jeu de test. Test d'abord. **Fini
quand** : 0 lieu légitime perdu sur les corpus de quasi-identifiants ; les 18 653
lieux de mots courants du rapport écartés ; la sonde combinée de P2-287 (§ 5)
rend un rapport évalué avec ou sans la phrase ; `LIMITES.md` dit que la liste ne
couvre que ce qu'elle contient.

### P2-303 — Gardes silencieuses : inventaire (mesure)

Principe du 26 novembre, point 0 : une garde ne rend jamais une donnée
silencieuse. Travail : lister, dans `packages/ecluse_core` et
`packages/ecluse_redact`, chaque test qui empêche d'émettre une entité ou un
signalement pour éviter un masquage à tort (gardes de contexte, listes
d'exclusion, seuils) ; pour chacun, dire s'il laisse un avertissement et mesurer
par `Ecluse.redact`, sur une sonde synthétique, combien de vrais identifiants il
laisse partir sans avertissement. Les listes d'exclusion de lieux et
d'établissements (mots qui ne sont pas des identifiants) sont à classer à part.
Rapport dans `agent/specs/P2-303.md`. **Rien n'est corrigé.** **Fini quand** :
tableau garde × (avertissement oui/non, identifiants silencieux sur la sonde),
et une proposition de tâche `code` par garde silencieuse coûteuse.

### P2-304 — Gardes de P2-276 : signaler ce qu'elles écartent (code)

Principe du 26 novembre, point 0. P2-300 (PR #559) : les trois gardes de P2-272
déjà sur `main` depuis P2-276 (`nir_suitelettre`, `finess_suitelettre`,
`adr_confusables`) écartent un candidat sans rien signaler. Travail : test d'abord
(une suite écartée par chaque garde ne produit aujourd'hui aucun avertissement),
puis, comme pour `iban_g45`, un avertissement « à vérifier » dans
`RedactResult.warnings` (type et positions, jamais la valeur) pour chaque
candidat écarté. Aucun masquage ne change. **Fini quand** : chaque garde signale
100 % de ce qu'elle écarte sur la sonde de `bench/generate_sonde_gardes.py` ;
nombre d'avertissements sur le témoin durci et le témoin élargi écrit dans
`bench/ETAT.md` ; prédictions identiques ailleurs
(`bench/equivalence_predictions.sh`) ; aucune valeur dans les messages (test) ;
`LIMITES.md` à jour. Si P2-303 est fusionnée avant, reprendre ses chiffres.

### P2-305 — Garde `nir_coupures` : signaler (code)

Inventaire P2-303 (`agent/specs/P2-303.md`) : `NirCleInvalideDetector._coupuresDeNir`
écarte un NIR à clé fausse écrit en groupes qui ne sont pas ceux d'un NIR (par
exemple par quatre) ; 40 vrais identifiants sur 40 de la sonde écartés sans
avertissement, 642 caractères sur 720 en clair. Travail : test d'abord, puis,
comme `iban_g45` (P2-300), un avertissement « à vérifier » dans
`RedactResult.warnings` (type, positions, jamais la valeur), sauf si une autre
entité couvre déjà le passage en entier. Aucun masquage ne change. **Fini
quand** : 40 / 40 signalés sur la sonde de P2-303 ; nombre d'avertissements sur
les témoins (durci élargi, mots-nombres, v3, libellé fort) écrit dans
`bench/ETAT.md` ; prédictions identiques ailleurs
(`bench/equivalence_predictions.sh`) ; `LIMITES.md` § 2 à jour.

### P2-306 — RPPS suivi d'une date : masquer en entier (code)

Inventaire P2-303 : la garde `rpps_finess_date` (P2-174) écarte un RPPS de onze
chiffres de Luhn juste suivi de deux chiffres et d'un mois ; ses neuf premiers
chiffres sont masqués comme FINESS et les deux derniers partent en clair (117
caractères sur 468 sur la sonde). Décision du pilote, selon la règle « dans le
doute, masquer » : le passage est masqué **en entier** (type `rpps`), sans
garde silencieuse. Test d'abord. **Fini quand** : 0 caractère en clair sur les
39 cas de la sonde de P2-303 ; aucun masquage à tort nouveau sur les témoins
(durci, élargi, 480 documents, 200 000 phrases sans personne) ou, s'il y en a, leur
nombre et leur forme écrits dans la PR et dans `LIMITES.md` ; prédictions
identiques ailleurs ; `controle_etat.py` conforme.

### P2-307 — SIRET et TVA sans libellé : signaler, mesurer le masquage (code)

Inventaire P2-303 : un SIRET de clé juste sans le mot « siret » (40 / 40, 576
caractères sur 680 en clair) et une TVA à clé fausse sans libellé (40 / 40, 476 sur
520) sont écartés sans avertissement. Un SIRET d'entrepreneur individuel
identifie une personne. Travail, en deux temps dans la même PR :
1. **code** : test d'abord, puis un avertissement « à vérifier » pour chaque SIRET
   et chaque TVA écartés (principe 0), sans changer aucun masquage ;
2. **mesure** (non commitée dans le code produit) : si ces deux familles étaient
   masquées au lieu d'être signalées, combien de masquages à tort sur le témoin de
   480 documents, le témoin élargi et les 200 000 phrases sans personne ?
**Fini quand** : 80 / 80 signalés sur la sonde ; avertissements sur les témoins
écrits dans `bench/ETAT.md` ; tableau « signaler / masquer » × témoins dans la
description de la PR, pour une décision du mainteneur ; prédictions identiques
ailleurs ; `LIMITES.md` à jour.

### P2-308 — Listes d'exclusion des noms : inventaire (mesure)

Inventaire P2-303, proposition 5 : les listes qui retirent un mot de ce qui serait
masqué comme nom (`name_detector.dart`, `verbes_conjugues.dart`,
`french_first_names.dart`, `prenom_insee_detector.dart`, `patronymes_connus.dart`,
`initiale_libelle_detector.dart`) ne sont pas inventoriées. Travail : pour chaque
liste, ce qu'elle retire, sa taille, d'où elle vient, et, par `Ecluse.redact` sur
une sonde synthétique de vrais noms homonymes de ses mots (« Monsieur Blanc »,
« Mme Pierre »…), combien partent en clair et si un avertissement les accompagne.
Rapport dans `agent/specs/P2-308.md`. **Rien n'est corrigé.** **Fini quand** :
tableau liste × (taille, homonymes en clair sur la sonde, avertissement oui/non),
et une proposition chiffrée par liste coûteuse.

### P2-309 — Candidat écarté devant une date : signaler (code)

P2-306 (PR #568) : `DigitCompaction._finitDansUneDate` écarte, pour tous les
détecteurs, un candidat dont les deux derniers chiffres ouvrent une date complète
en chiffres (« … 12/03/2024 ») ; un RPPS en deux groupes suivi d'une telle date
n'est pas masqué, sans avertissement (un test le documente, `LIMITES.md` le dit).
Travail : test d'abord (sonde : NIR, RPPS, IBAN, FINESS suivis d'une date
complète, au moins 40 cas par type), mesure de ce qui part en clair, puis un
avertissement « à vérifier » (type, positions, jamais la valeur) pour chaque
candidat écarté qu'aucune autre entité ne couvre en entier. Aucun masquage ne
change. **Fini quand** : 100 % des candidats écartés de la sonde signalés ;
avertissements sur les témoins (durci élargi, mots-nombres, v3, libellé fort,
identifiant suivi) écrits dans `bench/ETAT.md` ; prédictions identiques ailleurs ;
`LIMITES.md` à jour.

### P2-310 — Listes d'exclusion des noms : signaler les homonymes écartés (code)

Inventaire P2-308 (`agent/specs/P2-308.md`) : les quatre listes coûteuses laissent
partir en clair, sans avertissement, des patronymes homonymes de leurs mots :
`verbes_conjugues` (170 sur 170 en minuscules, 0,207 % des naissances INSEE),
`statuts` (« Madame Marié », « Madame Cadet » : 11 sur 11 derrière une civilité),
`mots_voisins_neutres` et `mots_de_role` (derrière « le dossier de »). Ce que
masque Écluse ne change pas (décision P2-240 : aucun verbe masqué). Travail :
test d'abord, puis un avertissement distinct et peu pressant (« mot pris pour un
nom commun derrière un prénom ou une civilité : à vérifier »), sans la valeur,
quand une de ces quatre listes écarte un mot placé là où un nom est attendu
(derrière une civilité, un prénom ou « le dossier de »). **Fini quand** : sur la
sonde de `bench/listes_exclusion.py`, 100 % des homonymes en clair des quatre
listes sont signalés ; nombre de documents avertis sur les témoins propres (témoin
de P2-308, 480 documents sans donnée personnelle, v3, réaliste, adversarial) écrit
dans la PR et dans `bench/ETAT.md` ; si l'avertissement touche plus de 5 % des
documents d'un témoin propre, s'arrêter et le dire dans la PR au lieu de livrer ;
aucun masquage changé (`bench/equivalence_predictions.sh`) ; `LIMITES.md` à jour.

### P2-311 — Références de quatorze chiffres : coût d'un masquage (mesure)

P2-307 (PR #569) : signaler ou masquer un SIRET de clé juste sans le mot
« siret », et une TVA à clé fausse sans libellé ? Les témoins du dépôt n'en
contiennent aucun hors libellé, donc le coût d'un masquage n'est pas mesuré.
Travail : générer un corpus synthétique de textes logistiques et administratifs
sans donnée personnelle (numéros de suivi, références de commande, de lot, de
facture, de quatorze chiffres et de formes de TVA, graine 42, au moins
2 000 documents), et mesurer par `Ecluse.redact`, en simulant le masquage hors
code produit : documents qui seraient masqués à tort, part des références de
quatorze chiffres qui passent Luhn. Rapport dans `agent/specs/P2-311.md`.
**Rien n'est corrigé.** **Fini quand** : tableau forme × (documents, masqués à
tort si on masquait, signalés aujourd'hui), recommandation chiffrée pour la
décision du mainteneur.

### P2-312 — Avertissement devant une date : retirer les doublons (code)

P2-309 (PR #572) : sur le témoin « identifiant suivi » (4 800 documents), 10
documents (3 NIR, 7 RPPS) portent l'avertissement « suivi d'une date » alors que
l'identifiant réel (RPPS ou FINESS) est déjà masqué en entier : le candidat signalé
est une lecture voisine du même nombre, élargie aux chiffres de la date. Travail :
test d'abord (ces 10 cas), puis ne pas signaler un candidat dont les chiffres
d'identifiant sont déjà couverts par une entité masquée, même si le candidat
déborde sur la date. **Fini quand** : 10 → 0 sur ce témoin ; sonde de P2-309
toujours 716 / 716 signalés ; aucun autre témoin ne change ; aucun masquage
changé.

### P2-313 — Signalement SIRET : écarter les horodatages (code)

**Abandonnée (PR #577, fermée sans fusion par le pilote)** : écarter les
horodatages rendait silencieux un SIRET sur 6 000 à 15 000 environ, ce que le
principe du 26 novembre (point 0) interdit. Le bruit visé (36 signalements sur
3 000 documents logistiques) est accepté.

P2-311 (`agent/specs/P2-311.md`) : sur 3 000 textes logistiques sans donnée
personnelle, les 36 horodatages de quatorze chiffres de Luhn juste
(« 20261127143005 ») sont tous des dates et heures valides et sont signalés comme
SIRET possibles ; aucun des 19 736 nombres uniformes de Luhn juste n'en a la
forme. Travail : test d'abord, puis ne pas signaler un quatorze chiffres qui se
lit comme un horodatage valide (AAAAMMJJhhmmss, année 1900 à 2099). **Fini
quand** : signalements du corpus de P2-311 réduits de l'ordre de 17 % ; sonde de
P2-303 toujours 40 / 40 SIRET signalés ; aucun masquage changé ; `LIMITES.md`
à jour (un SIRET qui aurait la forme d'un horodatage ne serait plus signalé :
le dire et le chiffrer).

### P2-314 — Homonymes en texte sans majuscule : réduire le bruit (mesure)

P2-310 (PR #573) : sur la sonde prénom + verbe de P2-240 mise entièrement en
minuscules (dictée, transcription), 240 documents sur 1 280 (18,75 %) portent
l'avertissement « mot pris pour un nom commun… », tous des verbes légitimes qui
sont aussi un patronyme ; en casse ordinaire, 0. Travail : mesurer par
`Ecluse.redact`, sans rien commiter dans `lib/`, au plus quatre options qui
réduiraient ce bruit **sans rendre un seul homonyme silencieux** sur la sonde de
P2-308 en casse ordinaire, par exemple : seuil de fréquence du patronyme, un seul
avertissement groupé par document, avertissement réservé au texte avec majuscules
plus un avertissement général « texte sans majuscule : noms moins bien repérés »,
ou exiger un prénom confirmé. Rapport dans `agent/specs/P2-314.md`. **Rien n'est
corrigé.** **Fini quand** : tableau option × (documents avertis en minuscules,
homonymes signalés en casse ordinaire et en minuscules), recommandation chiffrée.

### P2-315 — Homonymes en texte sans majuscule : signaler les chemins manquants (code)

P2-314 (`agent/specs/P2-314.md`, trouvaille hors fiche) : en texte tout en
minuscules, 243 des 607 homonymes laissés en clair par les quatre listes de P2-310
ne sont pas signalés, parce que les chemins « civilité » et « le dossier de » de
`NameDetector.homonymesEcartes` exigent une majuscule. Principe du 26 novembre,
point 0. Travail : test d'abord (sonde de P2-314 en minuscules), puis signaler
aussi ces chemins sans majuscule, avec le même avertissement. **Fini quand** : en
minuscules, 607 / 607 homonymes en clair signalés (contre 364) ; en casse
ordinaire, 77 / 77 inchangé ; documents avertis sur les témoins propres écrits
dans la PR et dans `bench/ETAT.md`, avec la même condition d'arrêt que P2-310
(plus de 5 % d'un témoin propre en casse ordinaire : s'arrêter et le dire) ; aucun
masquage changé (`bench/equivalence_predictions.sh`) ; `LIMITES.md` à jour.

### P2-316 — Les neuf autres listes d'exclusion des noms : signaler (code)

**Bloquée (PR #581, fermée sans fusion, branche conservée)** : la condition
d'arrêt a joué. Sur `corpus_flou_fauxamis`, 38 documents sur 400 (9,5 %) sont
avertis, tous pour « iris sans particularité ». Reprise : P2-318.

P2-308 : neuf listes (`non_noms`, `articles_capitalises`, `outils_initiale`,
`mots_contexte_non_noms`, `sigles_exclus`, `mots_structure`, `sigles_organismes`,
`prenoms_insee_exclus`, `mots_neutres`) laissent encore des patronymes homonymes
en clair sans avertissement (de 0,001 % à 0,015 % des naissances INSEE chacune).
Travail : étendre l'avertissement de P2-310 à ces listes, avec le même filtre
(patronyme d'au moins 30 naissances) et les mêmes positions (derrière une civilité,
un prénom ou « le dossier de »). Test d'abord. **Fini quand** : sur la sonde de
`bench/listes_exclusion.py`, 100 % des homonymes en clair de ces neuf listes
signalés ; même condition d'arrêt que P2-310 sur les témoins propres ; aucun
masquage changé ; `LIMITES.md` dit qu'aucune liste d'exclusion des noms n'est plus
silencieuse, ou nomme celles qui le restent et pourquoi.

### P2-317 — Article de benchmark : « Reproduire » et « transcriptions orales » (spec)

L'article de benchmark n'est pas versionné tant qu'il n'est pas publié (le pilote le
tient à part ; `bench/ARTICLE.md` porte l'avertissement « version dépassée » et ne
doit pas être modifié ici). Deux points restent ouverts. (1) Sa section
« Reproduire » ne suit plus `bench/README.md`, réécrit par P2-262 : rédiger une
section « Reproduire » neuve, **chaque commande rejouée sur `main`** depuis un
clone propre, pour les trois parties (200 000 documents d'identifiants, moteur
seul et `Ecluse.redact` ; Presidio ; comparatif à six configurations et témoin de
480 documents), avec la durée observée de chaque étape et tout prérequis manquant.
(2) « Hors mesure » cite les « transcriptions orales » : depuis P2-267, les nombres
dictés en lettres sont mesurés ; proposer une phrase qui donne le chiffre actuel
et sa ligne de `bench/ETAT.md`, et dit que le vrai son reste hors mesure. Livrable :
`agent/specs/P2-317.md`, en français et en anglais, prêt à reporter. Aucun autre
fichier modifié. **Fini quand** : la spec contient les deux textes en deux
langues, chaque commande porte la mention « rejouée le … sur … » et son résultat,
et toute commande qui n'a pas pu être rejouée (par exemple l'accès réseau aux
modèles) est dite comme telle, sans être présentée comme vérifiée.

### P2-318 — Reprise de P2-316 : neuf listes signalées, sans bruit sur les faux amis (code)

P2-316 (PR #581, fermée sans fusion, branche
`claude/P2-316-listes-exclusion-silencieuses` conservée) : le code signale bien
148 homonymes sur 148 des neuf listes, mais la condition d'arrêt a joué :
`corpus_flou_fauxamis`, 38 / 400 avertis en casse ordinaire, tous « iris sans
particularité » (« iris », prénom connu écrit en minuscules, est ici un nom
commun). Il y a aussi du bruit derrière un nom déjà masqué (« chloé martin est »).
Travail : partir de cette branche, rebasée sur `main`. Sur le chemin « prénom
connu en minuscules + mot », ne pas signaler : (1) quand le prénom est un faux ami
connu du dépôt (liste des faux amis de prénoms utilisée par
`generate_corpus_flou.py` ou par le détecteur, à citer), écrit en minuscules ;
(2) quand le mot suit un nom déjà couvert par une entité. Test d'abord pour chaque
règle. **Aucun homonyme de la sonde ne doit devenir silencieux** (principe 0) : si
une règle en rend un silencieux, la retirer et le dire. **Fini quand** : sonde des
neuf listes 148 / 148 et des quatre listes 259 / 259 ; en minuscules,
607 / 607 (P2-315) ; `corpus_flou_fauxamis` et tous les témoins propres en casse
ordinaire sous 5 %, chiffres écrits dans la PR et dans `bench/ETAT.md` ; aucun
masquage changé (`bench/equivalence_predictions.sh`) ; `LIMITES.md` à jour.

### P2-319 — Écarts relevés pendant le rejeu de P2-317 (code)

`agent/specs/P2-317.md`, section « Écarts constatés », points 2 à 7 :
- `bench/README.md` partie A : dire où écrire le corpus de 200 000 documents
  (`bench/corpus_200k.jsonl`, pour ne pas écraser celui des tests) et remplacer
  « environ 30 minutes extrapolées (non lancé) » par la durée mesurée (18 min 5 s
  sur 2 cœurs, majorant) ;
- partie B : « 8 min 35 s, 857 lignes, 0 échec » au lieu de « 7 min 18 s,
  780 lignes » ;
- partie C : rappeler que `comparatif.py` lance `dart`, qui doit être dans le
  `PATH` ;
- `LIMITES.md` : « au pire 1,1 % par type (FINESS) » pour les nombres dictés
  devient la valeur courante de `bench/ETAT.md` (0,0 %, depuis P2-271) ;
- `bench/COMPARATIF.md` : retirer la note « mise à jour partielle (P2-301) », les
  autres colonnes ayant été rejouées et confirmées ;
- `bench/ETAT.md` et `bench/controle_etat.py` : les chemins absolus
  (`/home/claude/ecluse/…`) font échouer le contrôle sur un clone placé ailleurs ;
  les rendre relatifs à la racine du dépôt.
Ne changer aucun chiffre sans l'avoir rejoué. **Fini quand** : chaque point est
traité ; `controle_etat.py` conforme sur un clone placé dans un autre répertoire
(test) ; `bash bench/etat.sh` en entier, 0 ÉCHEC.

### P2-320 — Tableau de bord : bruit des avertissements d'homonymes (code)

P2-310, P2-315 et P2-318 ont chacune dû mesurer à la main le bruit de
l'avertissement des homonymes sur environ 74 corpus ; rien dans `bench/etat.sh` ne
le surveille, donc une régression passerait inaperçue. Travail : intégrer
`bench/mesure_temoins_homonymes.sh` à `etat.sh`, `etat_attendu.py`,
`etat_exemple.txt` et au bloc contrôlé de `bench/ETAT.md`, une ligne par groupe de
témoins (casse ordinaire ; minuscules, mixte et « de phrase » ; corpus de
tournures), avec le seuil de 5 % comme `ÉCHEC`. Aucun chiffre existant ne change.
**Fini quand** : lignes attendues vérifiées, 0 ÉCHEC, temps ajouté à `etat.sh`
mesuré et écrit dans la PR, `controle_etat.py` conforme.

### P2-321 — Politique unique des avertissements « à vérifier » (spec)

Depuis le principe du 26 novembre, une dizaine d'avertissements existent (IBAN
et NIR à clé fausse, identifiant devant une date, NIR mal découpé, SIRET et TVA
sans libellé, nombre dicté non reconnu, mot voisin, homonymes des listes de noms,
texte sans majuscule…), chacun avec son seuil de bruit fixé au cas par cas. Un
pilote verra ces avertissements dans l'aperçu : leur nombre et leur clarté
décident si l'utilisateur les lit. Travail : `agent/specs/P2-321.md`, avec
(1) un tableau type × message × seuil de bruit retenu × corpus de référence × coût
mesuré (documents avertis sur les témoins propres), chiffres repris de
`bench/ETAT.md` et des specs, rien d'inventé ; (2) une règle commune proposée
« avertir ou taire », compatible avec le principe 0 ; (3) une proposition de
présentation dans l'aperçu (regroupement, niveaux de pression), sans code.
**Fini quand** : le tableau couvre tous les avertissements de `lib/`, chaque
chiffre cite sa source, et la règle commune est écrite avec ses exceptions.

### P2-322 — Civilité capitalisée devant un mot en minuscules (mesure)

`LIMITES.md` (P2-315) : une civilité capitalisée devant un mot en minuscules
(« Madame fait un malaise ») ne déclenche pas l'avertissement des homonymes ; la
limite n'a jamais été chiffrée. Travail : sonde synthétique (graine 42), pour
chacune des treize listes d'exclusion, homonymes patronymes placés derrière
« Monsieur », « Madame », « M. », « Mme » capitalisés et suivis du mot en
minuscules ; mesurer par `Ecluse.redact` combien sont masqués, signalés, ou en
clair sans avertissement, et le bruit qu'ajouterait un signalement sur les
témoins propres. Rapport dans `agent/specs/P2-322.md`. **Rien n'est corrigé.**
**Fini quand** : tableau liste × (masqués, signalés, silencieux) et coût estimé
d'un signalement, recommandation chiffrée.

### P2-323 — SIRET et TVA sans libellé : masquer (code)

Décision du 27 novembre (DECISIONS.md). Aujourd'hui, un SIRET de clé juste sans le
mot « siret » et une TVA à clé fausse sans libellé sont seulement signalés
(P2-307). Travail : test d'abord (sonde de P2-303, 40 SIRET et 40 TVA), puis les
masquer comme `siren`, en gardant l'avertissement « à vérifier » (sans la valeur).
Rien d'autre ne change. **Fini quand** : sonde 80 / 80 masqués et signalés, 0
caractère en clair ; masquages à tort nouveaux mesurés et écrits dans la PR, dans
`bench/ETAT.md` et dans `LIMITES.md` sur : le corpus de P2-311 (attendu de l'ordre
de 206 et 600), le témoin de 480 documents, le témoin durci élargi, les 200 000
phrases sans personne ; v3 et 200 000 documents rejoués par `Ecluse.redact`
(0 % de fuite tenu) ; si un chiffre de l'article de benchmark change (témoin de
480 documents, partie 3), le dire en tête de la PR ; `controle_etat.py`
conforme.

### P2-324 — SIRET groupé recouvert par une adresse (code)

P2-323 (PR #592) : sur la sonde de P2-303, 13 SIRET groupés de clé juste sur 40
ne sont pas masqués comme `siren` : le détecteur d'adresses lit les cinq derniers
chiffres suivis d'un mot (« 33565 puis ») comme code postal et commune,
l'adresse (20 caractères) est plus longue que le SIRET (17), et `resolveOverlaps`
garde la plus longue ; les neuf premiers chiffres (le SIREN) restent en clair,
signalés. Décision du 27 novembre : masquer. Travail : test d'abord (ces 13 cas),
puis, quand un SIRET de clé juste (collé ou 3-3-3-5) contient le code postal d'une
adresse candidate, garder le SIRET et ne pas lire ses chiffres comme un code
postal ; aucune autre règle de chevauchement ne change. **Fini quand** : sonde
40 / 40 SIRET groupés masqués et signalés, 0 caractère en clair ; aucune adresse
annotée perdue sur les corpus d'adresses (réaliste, adversarial, CEDEX, balayages
de communes : chiffres écrits dans la PR) ; `bash bench/etat.sh` en entier, aucune
ligne qui change hors celles prévues ; `controle_etat.py` conforme ;
`LIMITES.md` à jour.

### P2-325 — Civilité capitalisée : signaler les mots pleins (code)

P2-322 (`agent/specs/P2-322.md`) : derrière « Monsieur », « Madame », « M. »,
« Mme » capitalisés, 296 homonymes patronymes en minuscules sur 1 388 de la sonde
partent en clair sans avertissement (21,3 %). 67 des 74 mots en cause sont des
mots-outils (articles, prépositions, pronoms, « est ») dont le signalement
avertirait sur presque toute phrase naturelle ; 7 sont des mots pleins (`doit,
fait, va, vient` de `verbes_conjugues`, `demain, matin, soir` de
`mots_voisins_neutres`). Recommandation de la mesure, retenue par le pilote : signaler
ces 7 mots seulement, au niveau « à vérifier » le moins pressant de la politique
P2-321. Test d'abord. **Fini quand** : sur la sonde de P2-322, les 28 cas des 7 mots
pleins signalés (28 / 28), les 67 mots-outils inchangés et écrits dans
`LIMITES.md` comme limite assumée ; bruit sur les témoins propres suivi par le
tableau de bord de P2-320 sous 5 % ; aucun masquage changé
(`bench/equivalence_predictions.sh`).

### P2-326 — Témoin sans donnée personnelle relu comme par un OCR (mesure)

Le critère GO/STOP de l'OCR (planning, jalon du 18 janvier) demande « 100 %
rattrapés, 0 faux positif ». La partie « rattrapés » est mesurée (P2-264, témoin
durci de P2-268 pour les identifiants) ; les **masquages à tort sur un texte
naturel sans donnée personnelle, une fois abîmé par un OCR**, ne le sont pas. Le
témoin de 480 documents (`bench/generate_corpus_temoin_sans_pii.py`, graine 42)
donne 0 / 480 sur texte propre. Travail : un générateur versionné et testé
(`bench/`, graine fixe, aucune dépendance nouvelle) qui produit, à partir de ce
témoin, six conditions de 480 documents chacune : `ocr_zero` (0 lu « O » et
l'inverse dans les mots qui contiennent chiffres ou capitales), `ocr_un` (1 lu
« l » ou « I » et l'inverse), `ligne_vide` (ligne vide insérée entre deux lignes
d'un même paragraphe), `coupure_60` (texte recoupé à 60 colonnes),
`tableau_sans_barres` (barres et séparateurs de tableau remplacés par des
espaces), `sans_accents`. Puis `Ecluse.redact` sur chaque condition. Rien n'est
corrigé. **Fini quand** : `agent/specs/P2-326.md` donne, par condition, le
nombre de documents avec au moins un masquage, le détail par type, les
avertissements « à vérifier » par type et les refus avec leur motif ; chaque
masquage à tort est classé par cause probable (au plus 20 exemples, textes
synthétiques) ; le chemin mesuré est écrit (`Ecluse.redact`) ; le générateur a
ses tests Python ; aucune prédiction changée ailleurs
(`bench/equivalence_predictions.sh`) ; le générateur n'est pas ajouté à
`etat.sh` (décision du mainteneur ensuite). Image, scan et moteur d'OCR restent
hors périmètre (règle 7) : seul du texte abîmé est mesuré.

### P2-327 — Routage on-device / cloud selon la sensibilité (spec)

Dernier item de la phase 2 sans spec (`ROADMAP.md`, `DECISIONS.md` du
5 novembre : la phase 2 se termine avec le routage on-device / cloud). Travail :
`agent/specs/P2-327.md`, sans aucune ligne de code de production. Contenu
attendu : (1) les entrées dont dispose l'application après `Ecluse.redact`
(types masqués, avertissements « à vérifier » selon la politique P2-321, refus,
rapport de ré-identification d'`ecluse_reid` s'il est branché) ; (2) les sorties
possibles (envoyer au LLM tiers, traiter avec un modèle local, demander une
validation avant envoi en lien avec l'aperçu, refuser) ; (3) un comportement par
défaut prudent et la façon dont l'application hôte le règle ; (4) une API
proposée en pseudo-code, compatible avec la session de dossier et le journal
d'audit ; (5) ce que le routage ne promet pas, écrit pour `LIMITES.md` ;
(6) deux scénarios synthétiques (un compte rendu de soins, un planning).
**Fini quand** : chaque point s'appuie sur une décision de `DECISIONS.md` ou une
limite de `LIMITES.md` citée, ou est présenté comme une proposition ; aucune
décision déjà tranchée n'est rouverte ; les questions au mainteneur sont
numérotées, chacune avec l'avis argumenté de l'agent ; aucun chiffre sans le
chemin qui le mesure ; aucun nom réel.

### P2-328 — Mots génériques comparés sans accents et avec 1/l (code)

P2-326 (`agent/specs/P2-326.md`, chemin `Ecluse.redact`) : sur le témoin de 480
documents abîmé comme par un OCR, 6 masquages à tort sur 2 880, tous de type
`etablissement`, tous dus à la liste fermée des mots génériques de P2-301
(`etablissement_detector.dart`), qui compare des formes accentuées exactes
(« Medicalise », « Médica1isé » ne sont pas reconnus). Décision du 29 novembre
(`DECISIONS.md`, point 4) : comparer sans accents et avec la confusion 1/l,
sans élargir la liste. Test d'abord (les variantes minimales de P2-326 §
« Preuve de la cause »). **Fini quand** : sur les six conditions de P2-326,
0 masquage à tort ; les variantes minimales de P2-326 donnent toutes « non
masqué » ; coût mesuré : nombre d'établissements réels du corpus flou et des
corpus du tableau de bord qui cesseraient d'être masqués (attendu : 0), et s'il y
en a, la PR s'arrête et le dit ; prédictions identiques ailleurs
(`bench/equivalence_predictions.sh`) ; `controle_etat.py` conforme ; le principe
0 (une garde ne rend jamais une donnée silencieuse) est vérifié pour les formes
nouvellement reconnues.

### P2-329 — Export AIPD : rendu par case et textes types (code)

`agent/specs/P2-97.md` § 3 et § 4 ; décision du 29 novembre (`DECISIONS.md`,
points 1 et 2). Dans `ecluse_audit`, à partir d'`AuditExport` : un rendu par case
du gabarit (sections 1.2 données, 1.2 processus, 2.1 minimisation, 2.1 qualité,
2.1 conservation des traces, 3.1 pseudonymisation, 3.1 cloisonnement, 3.1
traçabilité, 3.1 intégrité, 3.2 accès illégitime, 3.2 modification, 4.1 plan
d'action), en Markdown et en texte brut ; les cases **T** reçoivent les textes
types du § 3, versionnés, chacun suivi de « à valider par le responsable de
traitement » ; les cases **R** sont rendues vides avec « au responsable de
traitement » ; la liste des limites est reprise de `LIMITES.md` (l'essentiel).
Aucune valeur tirée d'un texte, seulement des comptes, types et versions (comme
`AuditExport`). L'import JSON de l'outil PIA n'est pas visé. **Fini quand** :
tests sur un export synthétique fixe (rendu attendu figé, cases E, T et R) ; un
export vide (aucune entrée) est rendu avec ses cases E marquées « aucune donnée
sur la période » et non omises (règle 4) ; aucune valeur hors comptes
(test de non-fuite comme ceux d'`ecluse_audit`) ; `format`, `analyze`, `test`
verts ; prédictions inchangées.

### P2-330 — Témoin abîmé : défauts d'OCR cumulés (mesure)

P2-326 mesure chaque condition seule ; un vrai texte relu par OCR cumule les
défauts. Après P2-328, rejouer le témoin de 480 documents avec les combinaisons
de deux conditions (15) et trois combinaisons de trois choisies pour être
réalistes (dont `ocr_un` + `sans_accents` + `coupure_60`), même générateur, même
graine, chemin `Ecluse.redact`. Rien n'est corrigé. **Fini quand** :
`agent/specs/P2-330.md` donne pour chaque combinaison les documents avec au moins
un masquage, par type, les avertissements et les refus avec leur motif ; chaque
masquage à tort est classé par cause (au plus 20 exemples synthétiques) ; le
générateur de P2-326 gagne au besoin une option de cumul, avec ses tests ; rien
n'est ajouté à `etat.sh`.

### P2-331 — « 1' » lu comme élision (code)

Mesure de départ : `agent/specs/P2-330.md`. Sur le témoin abîmé (480 documents),
« Ikea » devient « 1kea » et « 14 h » devient « l4 h » : le texte n'a plus de
capitale hors début de phrase, `casseDuTexte` (`ecluse_redact`,
`lib/src/heuristics/casse.dart`) le classe en casse de phrase, et le détecteur
des textes sans majuscule lit « 1'EHPAD le mardi » comme un établissement, parce
que « 1' » n'est pas reconnu comme l'élision de « l' » (avec « l'EHPAD », le même
texte n'est pas masqué). L'avertissement de casse de phrase est émis : le
masquage n'est pas silencieux, mais c'est un masquage à tort (décision du
29 novembre au soir, point 13).

À faire, dans cet ordre (règle 5) :

1. **Test d'abord** : cas du document 313 de P2-330 (texte synthétique de la
   spec), plus les variantes minimales de la spec (« I4 h », « 14 h », « l4 h »,
   « l'EHPAD »). Il échoue sur `main`.
2. **Correction bornée** : « 1' » (chiffre un devant une apostrophe) est lu comme
   l'élision de « l' » **seulement devant une majuscule ou un sigle**, jamais
   devant un chiffre ni une minuscule (pour ne pas toucher aux nombres : « 1'000 »,
   « 1'500 euros »). Rien d'autre que cette lecture n'est ajouté ; la garde reste
   dans le chemin `Ecluse.redact`.
3. **Mesure avant/après**, chemin `Ecluse.redact`, témoin de 480 documents, graines
   42 à 46 : `ocr_un` seul et les combinaisons de P2-330 qui contiennent `ocr_un`
   (option `--cumul` du générateur), documents masqués avant et après.
4. **Coût** : tableau de bord complet rejoué (`bench/etat.sh`) ; toute ligne qui
   change est expliquée dans la PR (précision, rappel, budget de faux positifs et
   de fuites des corpus en minuscules et casse de phrase). Une fuite nouvelle sur
   un corpus de fuite est un défaut à corriger, pas un coût à accepter.
5. `LIMITES.md` : écrire ce qui reste non couvert (autres confusions d'OCR devant
   l'apostrophe, « l' » sans capitale derrière, etc.).

**Fini quand** : le test du point 1 échoue avant et passe après ; les graines 42 à
46 donnent 0 document masqué à tort sur `ocr_un` seul et sur les combinaisons
mesurées, ou la PR dit lesquelles restent et pourquoi ; `etat.sh` : aucun chiffre
ne change sans être prévu et expliqué ; aucune valeur tirée d'un texte dans un
message, un `toString` ou une sortie de `lib/` ; `ETAT.md` mis à jour pour les
lignes qui changent.

### P2-332 — Fuite « l' + capitale » en casse de phrase (mesure)

Trouvée par P2-331 (#609, `LIMITES.md` § 5.2.4) : sur `main`, dans un texte
en casse de phrase, un mot comme « l'EHPAD » contient une minuscule et une
capitale, `casseDuTexte` (`ecluse_redact`, `lib/src/heuristics/casse.dart`) rend
`ordinaire`, et les détecteurs des textes sans majuscule ne s'appliquent plus :
« Rdv avec m. julien chevrier à l'EHPAD lundi. » laisse le nom en clair, sans
avertissement (règle 4). Travail : un générateur synthétique versionné et testé
(graine fixe, aucune dépendance nouvelle) de textes en casse de phrase avec des
noms en minuscules (patronymes et prénoms des listes déjà utilisées par le banc)
et une élision devant un sigle ou un mot en capitale (`l'`, `d'`, `1'`, `qu'`,
`jusqu'`, avec et sans espace insécable, apostrophe droite et typographique),
plus un groupe témoin identique sans élision. Mesure sur `Ecluse.redact`. Rien
n'est corrigé. **Fini quand** : `agent/specs/P2-332.md` donne, par forme
d'élision, la part des noms entièrement en clair, la fuite au caractère, les
avertissements émis et la casse rendue par `casseDuTexte` ; le groupe témoin
sans élision est mesuré dans les mêmes conditions ; le générateur a ses tests ;
le chemin mesuré est écrit ; rien n'est ajouté à `etat.sh`.

### P2-333 — Élision devant une capitale : pas de bascule en casse ordinaire (code)

Après P2-332. Une capitale qui suit une élision (`l'`, `d'`, `1'` devant une
capitale ou un sigle, `qu'`, `jusqu'`) ne suffit plus à classer le texte en casse
ordinaire : le mot est jugé sans son élision, comme le fait déjà la règle des
sigles neutres. Test d'abord (les cas de #609 et de P2-332). **Fini quand** :
0 nom entièrement en clair sur le corpus de P2-332 ; les tests de
`elision_un_ocr_test.dart` mis de côté par #609 passent ou sont expliqués ; le
défaut de P2-330 (« 1'EHPAD le mardi ») est rejoué sur les graines 42 à 46 du
témoin abîmé, et s'il reste un masquage à tort, sa cause est écrite sans être
corrigée dans cette tâche ; tableau de bord complet rejoué, chaque chiffre qui
change est expliqué ; témoin de 480 documents toujours à 0 ; `LIMITES.md`
§ 5.2.4 mis à jour ; prédictions des autres corpus identiques ou écarts
expliqués (`bench/equivalence_predictions.sh`).

### P2-334 — Nom en minuscules à côté d'un mot à capitale (mesure)

P2-332 (`agent/specs/P2-332.md`, chemin `Ecluse.redact`) a montré, en plus du
défaut d'élision corrigé par P2-333, une limite plus générale : dans une phrase en
casse de phrase, un nom de personne écrit en minuscules reste **entièrement en
clair, sans avertissement**, dès qu'un autre mot porte une capitale hors début de
phrase (« à Hôpital » : 100 % en clair, élision ou non), parce que
`casseDuTexte` rend alors `ordinaire`. Travail : étendre le générateur de P2-332
(ou un générateur voisin, testé, graine fixe) à des phrases où le seul mot à
capitale est : un nom de commune, un jour ou un mois écrit avec capitale, un nom
d'établissement écrit normalement (« Centre hospitalier », « Résidence Les
Tilleuls »), un titre (« Dr », « Mme ») suivi du nom en minuscules, un sigle
seul ; plus un groupe témoin sans aucune capitale. Mesure sur `Ecluse.redact`.
Rien n'est corrigé. **Fini quand** : `agent/specs/P2-334.md` donne, par forme,
la part des noms entièrement en clair, la fuite au caractère, les avertissements
et la casse rendue ; il dit quelles formes relèvent du même mécanisme ; il propose
au plus trois pistes de correction avec leur risque (faux positifs attendus sur
le témoin de 480 documents), sans en choisir une ; le chemin mesuré est écrit ;
rien n'est ajouté à `etat.sh` ; aucun chiffre de `ETAT.md` ne change.

### P2-335 — Jours, mois et titres neutres pour la casse (code)

Piste A de `agent/specs/P2-334.md` (chemin `Ecluse.redact`). Dans un texte en
casse de phrase, un jour, un mois ou un titre écrit avec sa capitale (« lundi »
écrit « Lundi », « Dr », « Dr. », « Mme », « M. ») fait rendre `ordinaire` à
`casseDuTexte`, et un nom écrit en minuscules reste entièrement en clair, sans
avertissement (P2-334 : 120 sur 120 pour chacune de ces 5 formes). Ces mots ne
sont pas des noms propres : ils deviennent neutres, comme un sigle, pour le seul
calcul de la casse. Correction d'une fuite silencieuse (règle 4), sans choix
nouveau : les pistes B et C de P2-334 (communes et établissements) attendent la
décision du mainteneur et ne font pas partie de cette tâche. Test d'abord.
**Fini quand** : 0 nom entièrement en clair sur les 5 formes visées du corpus de
P2-334 (graines 42 à 44) ; les 3 autres formes (commune, type et nom
d'établissement) sont mesurées et inchangées ; témoin de 480 documents toujours
à 0 ; tableau de bord complet rejoué, identique à `main` ou chaque écart
expliqué ; 77 fichiers de prédictions identiques ou écarts expliqués ;
`LIMITES.md` § 5.2.4 mis à jour (ce qui est fermé, ce qui reste ouvert).

### P2-338 — Titres « Me », « Mgr », « Prof. » et limite « Mars »/« Mai » (code)

Décision du 30 novembre, points 19 et 20. Ajouter « me », « mgr » et « prof »
(point facultatif) à la liste des titres que P2-335 rend neutres pour
`casseDuTexte`, avec la même condition (neutres seulement si un mot en minuscules
suit). Attention à « me » : c'est aussi un pronom (« il me dit ») ; en minuscules
il n'a pas de capitale et ne joue donc pas sur la casse, mais un test le vérifie.
Écrire dans `LIMITES.md` § 5.2.4 que « Mars » ou « Mai » employé comme prénom ou
patronyme, seul mot à capitale, n'est plus lu comme nom propre pour la casse.
Test d'abord. **Fini quand** : les trois titres neutres sur le corpus de P2-334
(gabarit titre étendu, graines 42 à 44 : 0 nom en clair) ; « Me Dupont »,
« Mgr Durand » (capitale après le titre) restent en casse ordinaire comme
« M. Chevrier » ; témoin de 480 à 0 ; tableau de bord identique ou écarts
expliqués ; 77 prédictions identiques ou écarts expliqués.

### P2-339 — Export AIPD : mention « à valider par le responsable de traitement » (code)

Décision du 30 novembre, point 21. Dans `ecluse_audit` (export et rendu par case
de P2-329), remplacer toute mention « avis d'un DPO attendu » (ou équivalente)
par « à valider par le responsable de traitement ». **Fini quand** : plus
aucune occurrence de l'ancienne mention dans `lib/` et les fichiers attendus des
tests ; fichiers attendus (`test/golden/`) mis à jour ; tests de non-fuite
toujours verts ; aucun autre texte type modifié (le mainteneur les relit).

### P2-336 — Casse de phrase : borner l'étendue d'un masquage d'établissement (code)

Décision du 30 novembre, point 17. Mesures de départ : P2-330 (« 1'EHPAD le
mardi » masqué comme établissement), P2-331 (#609, trois tests mis de côté dans
`elision_un_ocr_test.dart`), P2-333 (#613 : « Suivi à l'EHPAD⏎BELLEVUE depuis
mars. » masque « depuis mars » ; « Ouvrir les consignes dans l'EHPAD le mardi. »
masqué). En casse de phrase, le détecteur d'établissement prolonge l'étendue
jusqu'à la fin de la phrase. Travail : arrêter l'étendue sur les mots qui ne
peuvent pas appartenir à un nom d'établissement (articles et prépositions suivis
d'un jour ou d'un mois, « depuis », « le » + jour…), sans rendre silencieux un nom
d'établissement réel (principe 0 : ce qui est écarté reste signalé). Test
d'abord. **Fini quand** : les trois tests mis de côté par #609 passent ou sont
expliqués ; « depuis mars » et « le mardi » ne sont plus masqués dans les
exemples ci-dessus ; « EHPAD BELLEVUE » reste masqué ; témoin abîmé de P2-330
(graines 42 à 46, `--cumul`) : 0 masquage à tort ou chaque cas restant expliqué ;
témoin de 480 à 0 ; tableau de bord rejoué, chaque chiffre qui change expliqué ;
corpus de P2-332 et P2-334 : aucun nom en clair de plus.

### P2-337 — Piste B : détecteur des noms en minuscules aussi en casse ordinaire (code)

Décision du 30 novembre, point 18 (piste B de `agent/specs/P2-334.md`, retenue
par le mainteneur). Le détecteur des noms écrits en minuscules s'applique aussi
quand `casseDuTexte` rend `ordinaire`. Test d'abord (formes commune, type et nom
d'établissement du corpus de P2-334). **Fini quand** : 0 nom entièrement en clair
sur les 3 formes restantes de P2-334 (graines 42 à 44) et sur le corpus de P2-332 ;
le coût est remesuré sur le code final et comparé à celui du prototype (F1 strict
des noms, pathologies masquées à tort, prédictions qui changent, dossiers),
chaque écart avec le prototype expliqué ; `bench/ETAT.md` régénéré
(`controle_etat.py --propose`) avec chaque chiffre qui change expliqué dans la
PR ; témoin de 480 documents mesuré (0 attendu ; sinon chaque cas listé) ;
`LIMITES.md` § 5.2.4 réécrit (ce qui est fermé, le coût accepté) ; si le coût
mesuré dépasse nettement celui du prototype (F1 strict sous 55 %, ou plus de
10 pathologies sur 300), la PR s'arrête et le dit.

### P2-341 — Carte de la précision d'Écluse (mesure)

Décision du 30 novembre, point 22 : améliorer drastiquement la précision ;
l'objectif chiffré sera fixé après cette mesure. Chemin mesuré :
`Ecluse.redact`. Sur tous les corpus du tableau de bord (`bench/etat.sh`) et les
témoins sans donnée personnelle (480 documents, témoins durcis), donner par
corpus et par type d'entité : précision, rappel et F1 en mode strict et en mode
souple, nombre de masquages à tort, nombre de bornes trop larges et trop courtes
(écart strict/souple). Classer les erreurs de précision par cause (au plus 10
causes, chacune chiffrée, avec au plus 3 exemples synthétiques) et estimer pour
chacune le gain possible en F1 strict. Rien n'est corrigé. **Fini quand** :
`agent/specs/P2-341.md` contient ces tableaux, la liste des 10 causes classées
par coût, et une proposition d'objectifs chiffrés (au plus trois niveaux, avec
ce que chacun demande) pour que le mainteneur en choisisse un ; le script qui
produit la carte est versionné et testé ; rien n'est ajouté à `etat.sh` ; aucun
chiffre d'`ETAT.md` ne change.

### P2-340 — D'où vient la baisse de précision après la piste B (mesure)

Après P2-337. Décision du 30 novembre, point 22. Le prototype de P2-334 prévoyait
une baisse du F1 strict des noms (corpus adversarial ordinaire 72,3 → 61,2 %),
3 pathologies sur 300 masquées à tort et 118 → 105 suggestions de dossier.
Mesurer, sur le code fusionné, chaque cas qui a changé avec P2-337 : bornes
(nom prolongé ou coupé), faux noms (mot courant pris pour un nom), pathologies,
dossiers. Classer les causes, chiffrer chacune, proposer une correction par
cause avec son gain attendu et son risque de fuite (aucune correction ne doit
rendre un nom silencieux, principe 0). Rien n'est corrigé. **Fini quand** :
`agent/specs/P2-340.md` donne la décomposition (somme des causes = baisse
mesurée), les corrections proposées classées par gain, et les intègre à la carte
de P2-341 si elle est fusionnée.

### P2-344 — N1 : bornes des adresses (code)

Décisions du 30 novembre (point 23) et du 3 décembre (point 26, Q27). Carte de
précision (`agent/specs/P2-341.md`, chemin `Ecluse.redact`) : 389 adresses trop
prolongées (« 84014 PORT SUR SAONE ACCUEIL DU PUBLIC », ligne suivante emportée)
et 345 trop courtes (« 02442 FLAVIBNY LE GRAND ET » sans « BEAURAIN » ; commune
après la voie restée hors masque).
**Adresses trop courtes (fuites partielles)** : prolonger le masquage sur une
liste courte de mots de liaison de communes (ET, EN, LE, LA, L, D, SAINT, MONT,
SUR, SOUS…) ; cela change le test épinglé « MORIN EN ATTENTE » (assumé : une
commune dont le nom se prolonge masquée de trop vaut mieux qu'une fuite) ;
chaque effet sur les masquages à tort est mesuré et listé.
**Adresses trop prolongées** : le référentiel des communes n'est pas disponible ;
ne pas tenter de les couper à l'aveugle (risque de fuite). Écrire la limite dans
`LIMITES.md` avec la mesure, et ne couper que les cas où une borne sûre existe
(retour à la ligne, ponctuation forte), sans jamais rendre une adresse moins
couverte.
Test d'abord (exemples de P2-341). **Fini quand** : `adresse_tronquee` à 0 sur les
corpus de base ou chaque cas restant expliqué ; `adresse_prolongee` réduite par
les bornes sûres, le reste expliqué et inscrit dans `LIMITES.md` ; aucune adresse
annotée moins couverte qu'avant (fuite au caractère des adresses ≤ `main` sur
chaque corpus) ; témoin de 480 inchangé ou expliqué ; tableau de bord rejoué et
`bench/ETAT.md` régénéré, chaque chiffre qui change expliqué ; carte de P2-341
rejouée avant / après.

### P2-345 — Civilités « me », « mgr », « prof » dans le détecteur des noms en minuscules (code)

Décision du 30 novembre, point 25. P2-338 (#620) : « Rdv avec Me julien chevrier
demain » laisse « chevrier » en clair (34 à 44 % des caractères du nom), parce
que `nom_minuscules_detector.dart` ne connaît ni « me », ni « mgr », ni « prof ».
Les ajouter à ses civilités. « me » est aussi un pronom (« il me dit ») : test
d'abord, dont des phrases avec le pronom « me » suivi d'un verbe. **Fini quand** :
formes `titre_me`, `titre_mgr`, `titre_prof` du corpus de P2-334 (graines 42 à
44) : fuite au caractère du nom 0 ; masquages à tort mesurés sur le témoin de 480
et sur un corpus synthétique de phrases avec le pronom « me » (au moins 300) :
0 attendu, sinon chaque cas listé et la PR s'arrête au-delà de 1 % ; tableau de
bord rejoué, chaque chiffre qui change expliqué.

### P2-343 — Civilité masquée avec le nom (code)

Décision du 30 novembre, point 24 (revient sur P2-145 du 7 novembre). « M. Julien
Chevrier » est masqué en entier, civilité comprise : « M. », « Mme », « Mlle », « Monsieur », « Madame »,
« Mademoiselle ». Les titres professionnels (« Dr », « Pr », « Me », « Mgr »,
« Prof. ») restent **en clair**, hors du masque (décision du 30 novembre,
point 24, précision de 12 h 33) ; un test le vérifie. `Ecluse.restore` redonne la
civilité d'origine à l'octet près. Test d'abord. **Fini quand** :
`civilite_hors_mention` à 0 sur les corpus de base (carte de P2-341 rejouée) ;
restauration exacte sur tous les corpus du tableau de bord (aller-retour
identique) ; F1 strict des noms de `etat_realiste` et `etat_adversarial` avant →
après ; tableau de bord et `bench/ETAT.md` régénérés, chaque chiffre expliqué ;
`LIMITES.md` et la documentation du jeton mis à jour (un jeton de nom porte
désormais la civilité).

### P2-342 — N1 : bornes des noms (code)

Décision du 30 novembre, point 23. Carte de précision : 850 noms trop prolongés
(« Thomas stérilise », « Contacter Mei-Ling Aubry », « EST »). Couper le masque à
la borne du nom, sans jamais rendre un nom silencieux (principe 0) : le nom
reste masqué, seul le mot voisin est rendu. Test d'abord. **Fini quand** :
`nom_prolonge` à 0 sur les corpus de base ou chaque cas restant expliqué ; F1
strict des noms ≥ 99 % sur `etat_realiste` et ≥ 98 % sur `etat_adversarial`
(objectif N1, après P2-343) ou l'écart expliqué ; aucun nom annoté moins couvert
qu'avant (fuite au caractère des noms ≤ `main`) ; témoin de 480 à 0 ; tableau de
bord et `ETAT.md` régénérés, chaque chiffre expliqué.

### P2-346 — N2 : confusions SIREN / FINESS / véhicule (code)

Décision du 30 novembre, point 23 (N2). Carte de précision : 150 confusions
(SIREN masqué comme FINESS, FINESS posé sur un nombre qui n'en est pas un, SIREN
lu comme véhicule). Départager par le libellé et le voisinage ; le nombre reste
toujours masqué, seul son type change. Test d'abord. **Fini quand** :
`siren_confondu` divisé par deux au moins sur les corpus de base ; aucun nombre
de 9 chiffres moins masqué qu'avant ; témoin SIREN et témoin de 480 inchangés ;
tableau de bord et `ETAT.md` régénérés, chaque chiffre expliqué.

### P2-347 — Règle de la carte : titres professionnels hors civilité (code)

Décision du 3 décembre, point 27. P2-343 (#635) : `civilite_hors_mention` reste à
78 parce que la carte (`bench/carte_precision.py`) compte « Pr », « Dr », « Me »
comme civilités alors que la décision du 30 novembre les laisse en clair. Corriger
la règle de la carte, pas le code d'Écluse. Test d'abord (cas « Dr Lefèvre » :
ni défaut ni civilité). **Fini quand** : `civilite_hors_mention` à 0 sur les corpus
de base, ou chaque cas restant listé (vraie civilité de genre hors masque) ; aucun
autre chiffre de la carte ne change sans explication ; tests du banc verts.

### P2-348 — Restauration exacte de la civilité (spec)

Décision du 3 décembre, point 27. P2-343 laisse 93 dossiers réalistes où la
seconde mention d'une personne (« Sophie Verdier ») est restaurée avec la civilité
de la première (« Mme »). Concevoir (option c) un marqueur de civilité porté par le
jeton, pour une restauration exacte à l'octet près, sans réintroduire le genre en
clair. Document dans `agent/specs/P2-348.md` : format du marqueur, effet sur la
cohérence d'identité et sur `Dossier`, protocole de mesure de robustesse (le
marqueur survit-il à la réponse d'un LLM ?) avec corpus synthétique, coût et
risque de fuite. Aucune ligne de code de production. **Fini quand** : la spec
contient la décision recommandée, le protocole chiffré et les cas d'échec connus.

### P2-349 — Lexique optionnel dans le chemin par défaut : coût réel (mesure)

Décision du 3 décembre, point 28. P2-342 (#638) : « Thomas stérilise » garde le
mot voisin masqué (810 cas du corpus `prenom_verbe`) parce que sans lexique un
prénom suivi d'un mot ne se distingue pas d'un prénom suivi d'un patronyme en
minuscules. Avec `ecluse_lexique` (Morphalou, LGPL-LR), `Ecluse.redact` donne
810 → 0, sans prénom en clair. Mesurer ce que coûterait d'en faire le chemin par
défaut : licence et obligations (Apache 2.0 du dépôt), taille du paquet, temps de
chargement et de traitement, mémoire, effet sur le F1 et sur les masquages à tort
de tout le tableau de bord, comportement hors lexique. Rien n'est changé dans le
chemin par défaut (règle 6 : aucune dépendance sans décision). **Fini quand** :
`agent/specs/P2-349.md` donne les chiffres, les risques et une recommandation.

### P2-350 — Corpus adversarial : annotation des civilités (code)

Décision du 3 décembre, point 28. P2-342 : 65 annotations `nom` du corpus
adversarial excluent la civilité (« M. », « Madame »…) alors que 118 l'incluent,
et que la décision du 30 novembre (point 24) la masque avec le nom. Aligner le
générateur (`bench/generate_corpus.py` ou le générateur de l'adversarial) sur la
règle : civilité de genre incluse, titres professionnels exclus. Test d'abord.
**Fini quand** : les 65 annotations corrigées, corpus régénérés à graine égale ;
F1 strict de `etat_adversarial` avant → après (attendu proche de 98 % selon la PR
de P2-342, à mesurer) ; aucun autre corpus ne change ; tableau de bord et
`ETAT.md` régénérés, chaque chiffre expliqué.

### P2-351 — N1 : adresses tronquées restantes (code)

Décision du 3 décembre, point 28. P2-344 (#637) laisse 116 `adresse_tronquee` :
85 où le plafond de mots tombe sur un mot de commune coupé par une faute de
frappe, 14 « DE/DU/DES/AU », 10 mots en minuscules (« Villeneuve au Chemin »),
7 titre devant CEDEX. Mesurer chaque classe, proposer et appliquer les bornes sûres
(jamais une adresse moins couverte, principe 0). Test d'abord. **Fini quand** :
`adresse_tronquee` réduite avec chaque classe restante chiffrée dans `LIMITES.md` ;
documents où une adresse est moins couverte : 0 (comparaison document par
document) ; sur-masquage mesuré ; tableau de bord et `ETAT.md` régénérés.

### P2-352 — Fuite silencieuse : nom finissant sur une liaison (code)

Décision du 3 décembre, point 29. Constat de P2-351 (#645) sur `main` : « 12000 LA
CHAPELLE SUR Sophie Verdier » → « [ADRESSE_1] Verdier » ; « 12000 SAINT ERME OUTRE
ET Jean Moulin » → « [ADRESSE_1] Moulin ». La prolongation d'un nom de commune qui
**finit** sur une liaison (P2-344, #637) emporte le début d'un nom voisin : le
nom perd son début et sa fin reste en clair. Aucun corpus ne le couvre. C'est
une fuite (règle 4, principe 0) : priorité sur toute autre tâche. Test d'abord
(les deux exemples, plus des variantes : prénom seul, civilité, établissement
voisin, saut de ligne). Appliquer la garde de P2-351 (refuser la prolongation si
un nom ou un établissement voisin est détecté sur les mots pris). Ajouter un
corpus ou un balayage au tableau de bord pour que la fuite ne puisse plus passer
inaperçue. **Fini quand** : les exemples masqués en entier ; balayage « liaison
finale suivie d'un nom » à 0 caractère en clair ; aucune adresse moins couverte
(comparaison document par document) ; tableau de bord et `ETAT.md` régénérés,
chaque chiffre expliqué ; `LIMITES.md` mis à jour.

### P2-353 — Corpus de civilité (mesure)

Décision du 3 décembre, point 29. Exécuter le § 5.1 et le § 5.2 de
`agent/specs/P2-348.md` : générateur `bench/generate_corpus_civilite.py` (graine
42, données synthétiques), transformations déterministes de la réponse (casse,
ponctuation, reformulation), mesure du repli et du bruit sans changer le moteur.
**Fini quand** : corpus et banc versionnés, chiffres du repli et du bruit dans
`bench/ETAT.md`, aucune ligne de code de production modifiée.

### P2-354 — Réponses de LLM aux jetons à suffixe (mesure, humain)

Décision du 3 décembre, point 29. Spec P2-348 § 5.3 et § 5.4 : appels à un LLM
réel avec des textes synthétiques, à faire par le mainteneur (clé d'API, coût).
Un agent autonome ne la prend pas. **Fini quand** : le taux de survie du suffixe
et la mesure de fuite sont dans `agent/specs/P2-348.md`, avec la décision GO ou
STOP pour le code (§ 7, tâche 3).

### P2-355 — Corpus réaliste : titres professionnels hors annotation (code)

Décision du 3 décembre, point 29. P2-347 a corrigé la carte, mais le F1 strict de
`etat_realiste` par `etat.sh` (`score.py`) reste à 83,7 % : le générateur annote
« Dr », « Pr », « Me » **dans** le nom alors que la décision du 30 novembre les
laisse en clair (78 cas, 32 « Pr », 25 « Dr », 21 « Me »). Aligner le générateur
comme P2-350 l'a fait pour les civilités ; test d'abord (empreinte des textes,
nombre d'annotations, aucun titre professionnel dans une annotation). **Fini
quand** : annotations corrigées à graine égale ; F1 strict de `etat_realiste`
avant → après (objectif N1 ≥ 99 %, sinon l'écart expliqué) ; aucun autre corpus
indépendant ne change ; tableau de bord et `ETAT.md` régénérés, chaque chiffre
expliqué.

### P2-356 — Garde de couverture (code)

Décision du 4 décembre, point 30 (garde « D » de l'étude du relecteur). Aujourd'hui la
comparaison document par document (`bench/comparaison_couverture.py`, P2-352) se fait à la
main, quand on y pense. Écrire `bench/garde_couverture.sh <révision avant> <révision après>` :
deux arbres de travail temporaires (`git worktree`), corpus générés à graine 42 s'ils
manquent, rejeu `Ecluse.redact` (`run_redact_bench.dart`) des corpus que lit
`comparaison_couverture.py --arbres` plus le balayage « liaison finale », puis la
comparaison. N'imprime que des comptes et des identifiants de document, jamais un texte.
Code de sortie : 0 si aucun document moins masqué, 1 sinon, 2 si un rejeu ou une génération
échoue (règle 4 : jamais 0 sur un échec). Test d'abord (`unittest`, arbres de prédictions
fabriqués) : codes de sortie, aucune sortie de texte.
**Fichiers prévus** : `bench/garde_couverture.sh` (nouveau), `bench/test_garde_couverture.py`
(nouveau), `bench/README.md` (une section). Ne pas modifier `bench/ETAT.md` ni `bench/etat.sh`.
**Fini quand** : rejouée entre `0e1a582` et `c394a54` (#647), 0 document moins masqué et les
documents plus masqués comparés à ceux publiés dans #647 (tout écart expliqué par la liste
des corpus) ; rejouée entre `7022a8b^` et `7022a8b` (#637), résultat rapporté tel quel et
limite écrite dans `bench/README.md` (la garde ne voit que ce que les corpus contiennent) ;
durée mesurée ; chiffres dans la PR.

### P2-357 — Chevauchements qui écrasent (mesure)

Décision du 4 décembre, point 30 ; proposition de l'agent du 3 décembre. P2-351 et P2-352 ont
été trouvées par hasard : une entité écartée à la résolution des chevauchements laissait des
caractères que plus rien ne couvrait. Compter, sur tous les corpus du tableau de bord, chemin
`Ecluse.redact`, les caractères d'une entité candidate écartée qui ne sont couverts par
aucune entité retenue, par paire (type retenu, type écarté) et par corpus. Si les candidates
avant résolution ne sont pas accessibles sans toucher à `lib/`, s'arrêter et ouvrir la PR
« bloqué » en décrivant le point d'accès qu'il faudrait (aucune ligne de `lib/` modifiée).
**Fichiers prévus** : un outil de mesure nouveau sous `packages/ecluse_bench/bin/` ou `bench/`,
`agent/specs/P2-357.md` (nouveau). Ne pas modifier `bench/ETAT.md` ni `bench/etat.sh`.
**Fini quand** : tableau par paire de types et par corpus (entités écartées, caractères
devenus non couverts) ; chaque case non nulle illustrée par une phrase synthétique exécutée ;
corrections proposées avec leur gain attendu ; rien corrigé.

### P2-358 — Tests de coût robustes à la charge (code)

Décision du 4 décembre, point 30 ; constat de l'agent du 3 décembre : trois tests de coût
ont échoué sur une machine chargée et passé rejoués seuls. Rendre `expectCroissanceLineaire`
robuste (par exemple plusieurs mesures et la médiane, ou un rapport de temps entre deux
tailles plutôt qu'un seuil absolu), sans masquer une vraie croissance quadratique. Test
d'abord : une fonction volontairement quadratique, dans les tests, doit rester détectée.
**Fichiers prévus** : `packages/ecluse_core/test/support/cout.dart`,
`packages/ecluse_redact/test/support/cout.dart`, `packages/ecluse_reid/test/support/cout.dart`,
`packages/ecluse_ingest/test/support/cout.dart`, un test nouveau par paquet si besoin. Aucune
ligne de `lib/` modifiée ; aucun test de coût supprimé ni affaibli sans le dire.
**Fini quand** : 10 rejeux de `melos run test` sous charge (processus parallèles qui occupent
tous les cœurs, commande décrite dans la PR) sans échec de coût ; la fonction quadratique de
test détectée à chaque rejeu ; durée totale des tests avant → après.

### P2-359 — Noms en capitales bornés par un mot grammatical (mesure)

Décision du 4 décembre, point 30 ; proposition de l'agent du 3 décembre (« ENTRE NOËL ET »
masqué comme nom par P2-352, « SAINT MARTIN DE »). Corpus synthétique (graine 42, au moins
400 documents et un témoin sans nom) où un nom en capitales est précédé ou suivi d'un mot
grammatical (et, de, du, des, en, sur, entre, saint). Mesure `Ecluse.redact` : caractères de
nom en clair, caractères de texte ordinaire masqués en trop, par forme.
**Fichiers prévus** : `bench/generate_corpus_capitales_grammaticales.py` (nouveau),
`bench/score_capitales_grammaticales.py` (nouveau), `agent/specs/P2-359.md` (nouveau). Ne pas
modifier `bench/ETAT.md` ni `bench/etat.sh`.
**Fini quand** : chiffres par forme, avec le témoin ; correction proposée avec son gain et son
coût attendus ; rien corrigé.

### P2-360 — Code postal seul devant une civilité ou un nom (mesure)

Décision du 4 décembre, point 30. Constat du pilote sur `main` (`1630dd9`), chemin
`Ecluse.redact` : « 75001 M. JEAN DUPONT » → « 75001 [NOM_1] » (le code postal reste en
clair) ; « 75001 Madame Durand » → « [ADRESSE_1] » (le nom est masqué comme une adresse :
pas de fuite, mais le jeton est faux). Corpus synthétique (graine 42, au moins 400 documents
et un témoin) : code postal suivi d'une civilité abrégée ou longue, d'un titre
professionnel, d'un prénom et nom, en capitales et en casse mixte, sur la même ligne et à la
ligne suivante. Mesurer par forme : code postal en clair, nom en clair, nom masqué comme
adresse.
**Fichiers prévus** : `bench/generate_corpus_cp_civilite.py` (nouveau),
`bench/score_cp_civilite.py` (nouveau), `agent/specs/P2-360.md` (nouveau). Ne pas modifier
`bench/ETAT.md` ni `bench/etat.sh`.
**Fini quand** : chiffres par forme, avec le témoin ; lien avec la décision 24 (civilité
masquée avec le nom) ; correction proposée avec son gain attendu ; rien corrigé.

### P2-361 — Courriel voisin d'une adresse à liaison (code)

Décision du 4 décembre, point 32. Trouvé par la sonde (calibrage sur #637) et vérifié par
le pilote sur `main` (`Ecluse.redact`) : « 02494 BHUYS ET MORIN EN Brie.Duprat@exemple.fr »
→ « [ADRESSE_1].Duprat@exemple.fr ». La garde de P2-352 arrête l'adresse devant un nom ou
un établissement voisin, pas devant un courriel (ni, à vérifier, un téléphone, un
identifiant). Généraliser : la prolongation sur un mot de liaison ne prend jamais un mot
qui appartient à un candidat d'un autre type qui la dépasse. Test d'abord : courriel,
téléphone, NIR, nom « NOM, Prénom » collés après une commune finissant sur ET, EN, LE, LA,
LES, L, D, SUR, SOUS, SAINT, MONT, en capitales et casse mixte.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`,
un test nouveau sous `packages/ecluse_redact/test/`, `bench/generate_corpus_liaison_finale.py`
(nouvelles formes de voisin, graine 42), `LIMITES.md` si une limite reste. Ne pas modifier
`bench/ETAT.md`.
**Fini quand** : 0 caractère de voisin en clair au balayage « liaison finale » étendu ;
témoin inchangé ; garde de couverture (`bench/garde_couverture.sh`) : 0 document moins
masqué ; chiffres dans la PR.

### P2-362 — Morceau d'un candidat écarté laissé en clair (code)

Décision du 4 décembre, point 32 ; mesure P2-357 (#651) : « N° FINESS : 12 785 847 0 1250
jours » → « N° FINESS : 12 [RPPS_1] jours », vérifié par le pilote sur `main`. Le FINESS
écarté au profit d'un RPPS laisse « 12 » non couvert. Correction proposée par P2-357 :
quand un candidat structurel est écarté, rogner sa partie couverte et garder sa partie
débordante (comme P2-271), à condition qu'elle reste une valeur à masquer. Test d'abord ;
corpus de témoins avant d'agir (risque de sur-masquage).
**Fichiers prévus** : `packages/ecluse_core/lib/src/resolver.dart`, un test nouveau sous
`packages/ecluse_core/test/`, `agent/specs/P2-357.md` (section « suite »). Ne pas modifier
`bench/ETAT.md`.
**Fini quand** : outil de P2-357 rejoué : les cases non nulles de la mesure tombent à 0
caractère de donnée en clair, ou chacune expliquée ; garde de couverture : 0 document moins
masqué ; faux positifs nouveaux comptés sur les témoins.

### P2-363 — Code postal et commune sur deux lignes, code postal seul (code)

Décision du 4 décembre, point 32 ; mesure P2-360 (#653), vérifiée par le pilote sur `main` :
« Adresse :⏎75001⏎Paris » n'est pas masqué ; « 75001 M. Jean Dupont » → « 75001 [NOM_1] »
(34/80 sur la même ligne, 320/320 à la ligne suivante). Corriger les deux : reconnaître
« code postal seul sur sa ligne » suivi d'une commune reconnue sur la ligne suivante, et
ne pas laisser un code postal en clair devant un nom masqué. Correction 1 de la spec P2-360
(refuser comme commune une civilité, un titre ou un prénom) à mesurer avec. Test d'abord ;
générateur de P2-360 rejoué avant / après.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`,
un test nouveau sous `packages/ecluse_redact/test/`, `agent/specs/P2-360.md` (section
« suite »), `LIMITES.md`. Dépend de P2-361 (même fichier). Ne pas modifier `bench/ETAT.md`.
**Fini quand** : scoreur de P2-360 : code postal en clair 354 → 0 ou chaque reste expliqué ;
« 75001⏎Paris » masqué ; témoins `temoin_sans_cp` et `temoin_adresse` sans faux positif
nouveau ; garde de couverture : 0 document moins masqué.

### P2-364 — Coût du rattachement de CEDEX (mesure)

Constat de P2-358 (#657) : le test de coût
`adresse_cedex_test.dart` (« 70000 VESOUL CEDEX » répété, 1 250 → 5 000 lignes) donne
un rapport de 6,3 à 7,7 sans aucune charge, pour un seuil de 8 (≈ n^1,4) : il échoue sous
charge, et un texte réel plus long pourrait coûter cher. Mesurer la croissance sur des tailles
plus grandes (jusqu'à 40 000 lignes), profiler le chemin `AdresseDetector` (rattachement du
CEDEX, numéro de CEDEX, recherche du code postal suivant), nommer la fonction responsable.
Ne pas relever le seuil du test.
**Fichiers prévus** : un outil de mesure nouveau sous `packages/ecluse_redact/tool/` ou
`bench/`, `agent/specs/P2-364.md` (nouveau). Aucune ligne de `lib/`. Ne pas modifier
`bench/ETAT.md`.
**Fini quand** : courbe temps / taille (5 tailles au moins, médiane de 3 essais), exposant
estimé, fonction responsable nommée avec la preuve (profil ou mesure isolée), correction
proposée avec son gain attendu ; rien corrigé.

### P2-365 — Reprendre #659 (P2-361) après la sonde (code)

Décision du 4 décembre, point 34. La sonde a trouvé une régression dans #659, vérifiée par
le pilote sur `c28dbba` / `4aa2cdf` : « 12000 Bourg-en Bresse, Marie.Garnier@exemple.fr » →
« [ADRESSE_1], [EMAIL_1] » sur la base, « [ADRESSE_1] Bresse, [EMAIL_1] » sur la tête ;
idem « Villeneuve-la Garenne », « BOURG-EN BRESSE », « Châlons-en Champagne ». Cause (rapport
de la sonde sur #659) : la règle « liaison lue dans le premier mot après un trait d'union »
coupe l'adresse devant un candidat nom qui perd ensuite contre le courriel. Travailler sur la
branche existante `claude/P2-361-courriel-voisin-liaison` (même PR #659, rebasée sur `main`) :
garder ce qui est bon (courriel, téléphone, NIR, IBAN après une liaison finale), corriger la
règle du premier mot. Test d'abord avec les cas du rapport de la sonde.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`,
`packages/ecluse_redact/test/adresse_liaison_voisin_non_nom_test.dart`, `LIMITES.md`.
**Fini quand** : les cas non OK du rapport de la sonde sur #659 ne sont plus des
régressions (exécutés sur `main` et sur la branche, tableau dans la PR) ; garde de
couverture : 0 moins masqué non justifié ; la sonde sera relancée par le pilote.

### P2-366 — Resserrer le morceau d'un candidat écarté (code)

Décision du 4 décembre, point 34 ; rapport de la sonde sur #661, vérifié par le pilote :
« RPPS : 3.82.11.67.34.21 829 euros. » → « RPPS : [RPPS_1] [RPPS_2] euros. » ;
« NIR : 2 59 11 75 951 680 18 463 euros » (clé fausse) → « [NIR_1] [RPPS_1] euros ».
Cause : le morceau est gardé quand le gagnant n'est pas *strictement* plus sûr (NIR à clé
fausse 0,3, SIRET sans libellé 0,5, RPPS contre RPPS 0,9). Resserrer sans rouvrir la fuite
de P2-362 (« N° FINESS : 12 785 847 0 1250 jours » doit rester entièrement masqué). Traiter
aussi le FINESS sans libellé (« DURAND, Paul⏎93 726 167 5 3645 jours » → « 93 » en clair) si
c'est possible sans faux positif ; sinon l'écrire dans `LIMITES.md`. Test d'abord, corpus de
témoins (identifiant suivi d'un montant, d'une durée, d'un âge, d'une quantité) d'au moins
500 documents.
**Fichiers prévus** : `packages/ecluse_core/lib/src/resolver.dart`,
`packages/ecluse_core/test/resolver_morceau_ecarte_test.dart`, un générateur de témoins sous
`bench/`, `agent/specs/P2-357.md` (section suite), `LIMITES.md`.
**Fini quand** : nombres ordinaires masqués à tort sur les témoins : chiffre avant / après,
cible 0 ; P2-362 tenue (document 4539) ; garde de couverture : 0 moins masqué.

### P2-367 — Domaine de courriel laissé en clair après un nom (code)

Décision du 4 décembre, point 34 ; constat de l'agent B (#659), reproduit sans adresse :
« Chapelle-sur Marie.Garnier@exemple.fr » → « [NOM_1]@exemple.fr ». Le détecteur de noms lit
« Chapelle-sur Marie » comme un nom qui chevauche le courriel ; le nom l'emporte et
« @exemple.fr » reste en clair. Un courriel (format sûr) ne doit jamais perdre une partie de
lui-même contre un nom. Test d'abord.
**Fichiers prévus** : `packages/ecluse_core/lib/src/resolver.dart` ou la règle de priorité
des types, un test nouveau. Dépend de P2-366 (même fichier).
**Fini quand** : 0 caractère de courriel en clair sur un balayage « nom collé à un courriel »
(au moins 400 documents, graine 42) ; garde de couverture : 0 moins masqué.

### P2-368 — Faux positifs du code postal seul sur sa ligne (code)

Décision du 4 décembre, point 35 ; rapport de la sonde sur #660, vérifié par le pilote :
« Score :⏎12345⏎Bon » → « Score :⏎[ADRESSE_1] » ; « Résultat :⏎12345⏎Patient Stable » →
« Résultat :⏎[ADRESSE_1] » (une information clinique disparaît pour le LLM). 13 témoins
sur 28 de la sonde. Cause : la règle « code postal seul sur sa ligne, puis forme de commune
(un à trois mots à majuscule) dans un contexte d'adresse » accepte une ligne finissant par
« : » ou contenant un chiffre comme contexte d'adresse. Resserrer : forme de commune
seulement si la ligne précédente annonce une adresse (« Adresse », « domicilié », une rue,
un nom avec civilité) ou si la commune est dans le référentiel embarqué ; garder
« Adresse :⏎75001⏎Paris » masqué. Test d'abord : les 14 cas « faux positif nouveau » du
rapport de la sonde sur #660 et un corpus de témoins (tableaux, scores, montants, numéros
de dossier sur leur ligne) d'au moins 400 documents, graine 42.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`,
`packages/ecluse_redact/test/adresse_code_postal_seul_test.dart`, un générateur de témoins
sous `bench/`, `LIMITES.md`. Dépend de P2-365 (même fichier).
**Fini quand** : témoins : faux positifs avant / après, cible 0 ; scoreur de P2-360 : code
postal en clair ne remonte pas au-dessus de 79 ; « 75001⏎Paris » toujours masqué ; garde de
couverture : 0 moins masqué non justifié.

### P2-369 — Courriel à partie locale accentuée (code)

Décision du 4 décembre, point 36 ; rapport de la sonde sur #659 (deuxième passage), vérifié
par le pilote sur `main` : « Contact : léa.morel@exemple.fr » → « Contact : lé[EMAIL_1] » ;
« Écrire à LEFÈVRE.anne@exemple.fr demain » → « LEFÈ[EMAIL_1] ». Le détecteur de courriel
s'arrête au caractère accentué : le début du prénom ou du nom part en clair. 188 des 600
fuites anciennes de la sonde. Accepter les lettres accentuées (et la ligature œ) dans la
partie locale, sans avaler la ponctuation ou le mot qui précède. Test d'abord : partie
locale accentuée en début, milieu, fin, en capitales, collée à un nom, à une adresse.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/email_detector.dart`, un
test nouveau sous `packages/ecluse_redact/test/`, `LIMITES.md` si une limite reste.
**Fini quand** : 0 caractère de courriel en clair sur un balayage de courriels accentués
(au moins 400 documents, graine 42, avec témoins sans courriel) ; garde de couverture :
0 moins masqué ; la sonde attaquera la PR.

### P2-370 — Restaurations fausses par jeton de nom partagé (mesure)

Décision du 4 décembre, point 36. Limite 5.3 de `LIMITES.md`, révélée deux fois par la
sonde le 4 décembre : deux formes différentes d'un même nom (« Madame Duprat » et
« DUPRAT, Jean ») reçoivent le même jeton `[NOM_1]` ; à la restauration, une forme remplace
l'autre (« Madame Duprat, 51000 Châlons-en-Champagne DUPRAT, Jean » restauré faux). Le
texte rendu à l'utilisateur est alors faux. Mesurer : fréquence par paire de formes
(civilité + nom, NOM Prénom, Prénom NOM, initiale, capitales) sur les corpus existants et
un corpus dédié (graine 42, au moins 400 documents) ; options de correction (jeton par
forme, table des formes par jeton, restauration à la forme d'origine par position) avec
leur coût pour le LLM (un jeton par personne reste-t-il compréhensible ?).
**Fichiers prévus** : un générateur et un scoreur sous `bench/`, `agent/specs/P2-370.md`.
Aucune ligne de `lib/`. Ne pas modifier `bench/ETAT.md`.
**Fini quand** : fréquence par forme, avant toute correction ; options chiffrées avec une
recommandation ; rien corrigé.

### P2-371 — Reprendre #664 (P2-366) après la sonde (code)

Décision du 4 décembre, point 37. La sonde a trouvé 51 régressions sur #664, vérifiées par le
pilote : « Finess : 03/09/2026 66 625 276 2 » → base « [TELEPHONE_1] [FINESS_1] », tête
« [TELEPHONE_1] 625 276 2 » ; « FINESS 07/06/2003⏎45 755 131 5 » idem ; RPPS groupé
1-2-2-2-2-2 précédé d'un nombre (2 derniers chiffres en clair) ; et 22 faux positifs nouveaux
(« Patient 9770 1 92 06 35 181 522 87 » → « [RPPS_1] [NIR_1] »). Cause : « tête seulement »
lâche la queue quand le gagnant est devant l'identifiant, et la condition sur la confiance du
gagnant a été retirée. Travailler sur la branche existante `claude/P2-366-resserrer-morceau-
ecarte` (même PR #664, rebasée sur `main`). Piste : garder le morceau des deux côtés comme
P2-362, sauf la partie qui précède immédiatement une unité (« euros », « € », « jours »,
« ans », « lits », « mg »…) ; rétablir « gagnant plus sûr → pas de morceau ». Test d'abord
avec les cas du rapport de la sonde sur #664.
**Fichiers prévus** : `packages/ecluse_core/lib/src/resolver.dart`,
`packages/ecluse_core/test/resolver_morceau_ecarte_test.dart`,
`bench/generate_corpus_morceau_ecarte.py` (ajouter la famille « date + identifiant
libellé »), `LIMITES.md`.
**Fini quand** : 0 régression sur les cas non OK de la sonde (exécutés sur `main` et la
branche, tableau dans la PR) ; témoin des nombres ordinaires masqués à tort ≤ 27 (valeur de
`main`) ; garde : 0 moins masqué ; la sonde sera relancée.

### P2-372 — Exception RangeError dans l'adresse (code)

Décision du 4 décembre, point 37 ; trouvée par la sonde (#664), vérifiée par le pilote sur
`main` : `Ecluse.redact("Ch. 829 508 521 899 50960 noté.")` lève une `RangeError`
(`AdresseDetector._debutDepuisCodePostal`, `lastIndexOf` appelé avec -1). Règle 4 : jamais un
échec non motivé. Corriger la borne ; chercher par un balayage aléatoire (au moins 20 000
textes synthétiques de chiffres, espaces, points, sauts de ligne et mots courts, graine 42)
toute autre exception levée par `Ecluse.redact` ; chacune devient un test.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`, un
test nouveau, un outil de balayage sous `packages/ecluse_redact/tool/`.
**Fini quand** : 0 exception sur le balayage ; le texte ci-dessus est masqué ou rendu
intact, sans exception ; garde : 0 moins masqué.

### P2-373 — Coût quadratique de l'adresse (code)

Décision du 4 décembre, point 37 ; mesure P2-364 (#667) : `_communeAuPlafond` remonte avec
`lastIndexOf('\n')` jusqu'au début du texte quand la vue de détection a recollé les lignes :
40 000 lignes en 122 s (≈ n^1,9). Correctif mesuré dans `agent/specs/P2-364.md` (borner la
remontée) : 8,5 s. Appliquer, puis traiter les cinq autres appels non bornés du même fichier
(`_debutDepuisCodePostal`, `_entitesVoisines`, `_finNomEn`, `_contexteAdresse`,
`_finCommuneLigneSuivante`), chacun avec un test de coût sur un texte d'une seule ligne.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`,
`packages/ecluse_redact/test/adresse_cedex_test.dart` (sans relever le seuil), tests de coût
nouveaux. Dépend de P2-368 (même fichier).
**Fini quand** : courbe de P2-364 rejouée : exposant ≤ 1,2 jusqu'à 40 000 lignes ; aucun test
de coût affaibli ; garde : 0 moins masqué, 0 plus masqué (une correction de coût ne doit rien
changer au masquage).

### P2-374 — Reprendre #665 (P2-367) après la sonde (code)

Décision du 4 décembre, point 38. La sonde a trouvé 10 restaurations fausses créées par #665,
vérifiées par le pilote : « Paul Paul.Martin@exemple.fr ; Paul Martin viendra. » →
« [NOM_1] [EMAIL_1] ; [NOM_1] viendra. », restauré « Paul Martin Paul.Martin@exemple.fr ;
… » (juste sur `main`) ; « Courriel Marie.Garnier@… ; Courriel Martin » idem ; « Mme
Contact.Rh@exemple.fr » → « [NOM_1] [EMAIL_1] » (civilité masquée comme nom). Cause : le
fragment rogné devient un nom à part entière et partage le jeton d'un nom plus long.
Travailler sur la branche existante de #665 (rebasée sur `main` après P2-371). Ne garder un
fragment que s'il a lui-même la forme d'un nom (jamais une civilité, un mot de liaison, une
lettre seule) et ne jamais lui donner le jeton d'une autre forme ; garder la correction du
cas de la fiche (« Chapelle-sur Marie.Garnier@exemple.fr » sans domaine en clair). Test
d'abord avec les cas du rapport de la sonde sur #665.
**Fichiers prévus** : `packages/ecluse_core/lib/src/resolver.dart`,
`packages/ecluse_core/test/resolver_courriel_nom_test.dart`,
`packages/ecluse_redact/test/courriel_nom_colle_test.dart`. Dépend de P2-371 (même fichier).
**Fini quand** : 0 restauration fausse nouvelle sur les cas de la sonde (exécutés sur `main`
et la branche) ; balayage de P2-367 : 0 courriel en partie en clair ; garde : 0 moins
masqué ; la sonde sera relancée.

### P2-375 — Reprendre #669 (P2-368) après la sonde (code)

Décision du 4 décembre, point 39. La sonde a trouvé 17 régressions sur #669, vérifiées par
le pilote : « Adresse :⏎⏎25290⏎Montfaucon » et « Domicile :⏎25290⏎Montfaucon » masqués sur
`main`, en clair avec la PR ; 11 faux positifs nouveaux (« Voie orale⏎12345⏎Stable »). Une
liste de contextes d'annonce (ligne vide, « Domicile », « Contact », « Coordonnées », voie
abrégée…) ne sera jamais complète. Travailler sur la branche existante de #669, rebasée sur
`main` après P2-372 (même fichier). Inverser la logique : garder le comportement de `main`
(masquer le code postal et la commune de forme) et ne refuser que si la « commune » est un
mot courant connu (mots neutres existants, plus ceux des témoins : Bon, Fin, Oui, Stable,
Total, Valide, Hausse, Reçu, Inconnu…). Test d'abord avec les cas du rapport de la sonde
sur #669 (régressions et témoins).
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`,
ses tests, le témoin de #669 sous `bench/`. Dépend de P2-372 (même fichier).
**Fini quand** : 0 régression sur les cas de la sonde (exécutés sur `main` et la branche) ;
témoins de la sonde : au plus les faux positifs de `main` ; garde : 0 moins masqué ; la
sonde sera relancée.

### P2-376 — Reprendre #671 (P2-369) après la sonde (code)

Décision du 4 décembre, point 39. L'élargissement de la partie locale aux lettres accentuées
est juste (« Contact : léa.morel@exemple.fr » → « [EMAIL_1] »), mais le courriel chevauche
alors le nom détecté juste avant et la résolution sacrifie l'un des deux en entier : 148
régressions et 14 restaurations fausses relevées par la sonde, vérifiées par le pilote
(« Pr LEFÈVRE Hélène@exemple.fr » → « Pr LEFÈVRE [EMAIL_1] » ; « Mme GÉRARD
Françoise Françoise.Gérard@exemple.fr » → « [NOM_1].[NOM_1]@exemple.fr », restauration
fausse). C'est le chantier de P2-374 : reprendre la branche de #671 une fois P2-374
fusionnée, rebasée sur `main`, et rejouer les cas du rapport de la sonde sur #671.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/email_detector.dart`, ses
tests ; aucun changement du résolveur hors de ce que P2-374 aura livré (s'il en faut un,
s'arrêter et le signaler). Dépend de P2-374.
**Fini quand** : 0 régression et 0 restauration fausse nouvelle sur les cas de la sonde ;
balayage de P2-369 : 0 partie locale accentuée coupée ; garde : 0 moins masqué ; la sonde
sera relancée.

### P2-377 — « NOM, Prénom » en capitales dans une phrase (code)

Décision du 4 décembre, point 40. Vérifié par le pilote sur `main` avec `Ecluse.redact` :
« VERDIER, Sophie est suivie par le Dr Lambert. » → « VERDIER, [NOM_1] est suivie par le Dr
[NOM_2]. » ; « Reçu DUPRAT, Marc ce matin. » → « Reçu DUPRAT, [NOM_1] ce matin. ». Le même
patronyme est masqué quand la phrase s'arrête (« VERDIER, Sophie. » → « [NOM_1]. ») ou sans
virgule (« Patiente : VERDIER Sophie, sortie lundi. »). Le prénom seul est pris, le patronyme
en capitales qui le précède avec une virgule est perdu. Forme fréquente dans les écrits de
soin. Test d'abord : « NOM, Prénom » (capitales, casse de titre, nom composé, particule) suivi
d'un mot en minuscules, d'un verbe, d'une date, d'un point-virgule ; en début de texte, après
« Reçu », « Patient : », une civilité, un saut de ligne. Témoins : sigle ou titre en capitales
suivi d'une virgule et d'un mot capitalisé qui n'est pas un prénom (« CHU, Service de… »,
« URGENT, Merci de… », « NB, Voir… »).
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test
sous `packages/ecluse_redact/test/`. Ni `resolver.dart`, ni `adresse_detector.dart`.
**Fini quand** : 0 patronyme en clair sur les cas du test (exécutés sur `main` et la
branche) ; témoins : 0 faux positif nouveau ; garde : 0 moins masqué ; la sonde sera relancée.

### P2-378 — Patronyme écrit comme une civilité derrière « Monsieur » (code)

Décision du 5 décembre, point 42. #665 fusionnée avec cette régression étroite, vérifiée par
le pilote : « Monsieur Me Paul.Me@exemple.fr » → `main` d'avant « [NOM_1]@exemple.fr »,
désormais « Monsieur Me [EMAIL_1] ». Même chose pour Mr, Pr, Dr, Mme, Mlle derrière « Monsieur »,
« Madame » ou « MONSIEUR » (17 cas au 3e rapport de la sonde sur #665). Une civilité longue
suivie d'un mot qui est lui-même une civilité ou un titre est un nom : le garder masqué comme
nom (ou l'absorber dans le courriel s'il est collé). Test d'abord avec les 17 cas.
**Fichiers prévus** : `packages/ecluse_core/lib/src/resolver.dart`, ses tests. Pas
`name_detector.dart` sans le signaler.
**Fini quand** : 17/17 cas masqués ; cas des trois rapports de la sonde sur #665 inchangés ;
garde : 0 moins masqué ; la sonde sera relancée.

### P2-379 — Faux positifs de « NOM, Prénom » en capitales (code)

Décision du 5 décembre, point 44. #677 fusionnée (« VERDIER, Sophie est suivie… » n'a plus
le patronyme en clair) avec 40 faux positifs sur 68 témoins de la sonde, vérifiés par le
pilote : « Chambre B12, Marc est admis. » → « Chambre [NOM_1], [NOM_2] est admis. ». Familles :
mots du soin (CONVOCATION, PLANNING, AGENDA, STAGIAIRE…), sigles (CAF, CPAM, ARS, HAS, SAVS, FAM,
MAS, IME…), médicaments (DOLIPRANE), codes contenant un chiffre (B12, A3, C204, COVID-19).
Corriger **sans réduire le masquage d'un vrai patronyme** : (1) un mot contenant un chiffre
n'est jamais un patronyme ; (2) étendre la liste des mots et sigles exclus avec les témoins de
la sonde. Ne pas toucher au mécanisme d'entité distincte (décision 41). Test d'abord avec les
40 témoins et les cas positifs des trois rapports de la sonde sur #677.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, ses tests.
**Fini quand** : 0/40 témoins masqués ; tous les cas positifs des rapports restent masqués ;
garde : 0 moins masqué ; la sonde sera relancée.

### P2-380 — Courriel à partie locale accentuée : spécification (spec)

Décision 45. Trois reprises de P2-369/P2-376 ont échoué : élargir la partie locale vers la
gauche fait perdre un voisin d'un autre type (adresse, établissement, IBAN pris pour un nom,
secret de chaîne de connexion, date). Écrire `agent/specs/P2-380.md` : où la coupure se
produit (classe de caractères du détecteur), quelles entités voisines peuvent se trouver collées
à gauche d'une partie locale (relevé à partir des rapports de la sonde sur #671), et au moins deux
conceptions possibles, chacune avec son comportement sur **tous** les cas non OK des trois
rapports (tableau). Critère imposé : aucune conception ne fait perdre un caractère masqué par
`main`. Aucun code de production.
**Fichiers prévus** : `agent/specs/P2-380.md`.
**Fini quand** : la spec existe, chaque conception est évaluée sur les cas des trois rapports,
et une recommandation est faite (ou « aucune conception sûre », avec la raison).

### P2-381 — Identifiants groupés précédés d'un nombre : mesure (mesure)

Décision 46. Au 2e passage de la sonde sur #664, 173 identifiants sont restés entièrement en
clair et 53 en partie, sur 2 110 phrases, de façon identique sur `main` : FINESS libellé groupé
3-3-3 précédé d'une date, RPPS précédé d'un nombre et d'un saut de ligne, RPPS pointé, « Ch. 7085
1.89.10.97.79.76 ». Générer un corpus synthétique (clés calculées, graine fixe) par famille
(identifiant × séparateur × ce qui précède) et mesurer sur `Ecluse.redact` : identifiants en
clair (en tout, en partie), par famille. Rien corriger ; proposer une tâche de code par famille
dans la spec, triée par fréquence attendue dans un écrit de soin.
**Fichiers prévus** : un générateur et un scoreur sous `bench/`, leurs tests, `agent/specs/P2-381.md`.
**Fini quand** : chiffres par famille sur `Ecluse.redact`, reproductibles (graine), et liste
de tâches de code proposées.

### P2-382 — Code postal et commune sous une ligne de nom ou d'établissement : mesure (mesure)

Décision 46. Fuites anciennes relevées par la sonde sur #669, en clair sur `main` : « Mme
Durand⏎25290⏎Montfaucon », « EHPAD Les Tilleuls⏎25290⏎Montfaucon », « BP 42⏎25290⏎Montfaucon »,
« Né le 12/03/1950⏎25290⏎Montfaucon », « Adresse :⏎Hugo Roux⏎25290⏎Montfaucon ». Mesurer sur
`Ecluse.redact` par famille de ligne précédente (nom, civilité + nom, établissement, BP,
complément d'adresse, date, libellé), avec et sans ligne vide, en distinguant code postal seul
et code postal + commune en clair. Rien corriger. Rappel : l'exception inverse (laisser en
clair) a été abandonnée (décision 43) ; ici on ne cherche qu'à masquer davantage.
**Fichiers prévus** : un générateur et un scoreur sous `bench/`, leurs tests, `agent/specs/P2-382.md`.
**Fini quand** : chiffres par famille sur `Ecluse.redact`, reproductibles, et une tâche de code
proposée dans le sens « masquer davantage », avec son témoin de faux positifs.

### P2-383 — FINESS groupé précédé d'un nombre ou d'une date (code)

Décision 47. Mesure P2-381 (`agent/specs/P2-381.md`, `Ecluse.redact`, graine 42) : FINESS 3-3-3
précédé d'un nombre ou d'une date entièrement en clair dans 769 documents sur 840 (92,6 %), quel
que soit le séparateur ; FINESS 2-3-3-1 après une date : 21 documents à chiffres restants. Suivre la
tâche 1 (et 3 pour le FINESS) de la spec. Test d'abord : les cellules du corpus de P2-381, rejouées
avant et après. **Témoin de faux positifs** : un nombre à 9 chiffres en trois groupes dont la clé ne
vérifie pas l'algorithme du FINESS (téléphone, montant) n'est pas masqué en FINESS. Décision 41 :
aucune entité voisine (date, nombre, nom, adresse) ne doit perdre de couverture ; aucun chiffre du
nombre qui précède n'est avalé si le résultat change la restauration.
**Fichiers prévus** : le détecteur FINESS de `packages/ecluse_core/lib/` et son test ; `bench/`
(rejeu du corpus de P2-381). Pas `resolver.dart` sans le signaler.
**Fini quand** : FINESS 3-3-3 sous 1 % de fuite (en clair et en partie) au corpus de P2-381 ;
témoin : 0 faux positif nouveau ; garde : 0 moins masqué ; la sonde sera relancée.

### P2-384 — RPPS groupé précédé d'un nombre ou d'une date (code)

Décision 47. Mesure P2-381 : RPPS 1-2-2-2-2-2 espacé (206 en clair, 112 en partie sur 840) et pointé
(297 et 103 sur 840), seulement avec espace ou saut de ligne ; RPPS 5-5-1 après une date : 26
documents. Suivre la tâche 2 (et 3 pour le RPPS) de la spec. Témoin : une date suivie d'un téléphone à
10 chiffres groupés par deux reste un téléphone ; aucun chiffre du nombre qui précède n'est avalé.
Décision 41 pour les voisins.
**Fichiers prévus** : le détecteur RPPS de `packages/ecluse_core/lib/` et son test ; `bench/`.
**Fini quand** : les deux formats groupés sous 1 % de fuite au corpus de P2-381 ; témoin téléphone
intact ; garde : 0 moins masqué ; la sonde sera relancée.

### P2-385 — Code postal et commune sous une ligne de nom ou d'établissement (code)

Décision 47. Mesure P2-382 (`agent/specs/P2-382.md`) : code postal + commune en clair 261/640 sans
ligne vide, sous une ligne de nom, civilité + nom, établissement, BP, complément d'adresse ou date.
Suivre la tâche proposée de la spec, **dans le sens « masquer davantage » seulement** : règle de forme
sur les deux lignes (code postal valide seul sur sa ligne + ligne suivante réduite à un nom propre),
quelle que soit la ligne précédente, sans aucune liste de libellés (décisions 42 et 43). Témoin fixé à
l'avance : `temoin_nombre` sans ligne vide hors libellé, au plus 28/280 ; au-delà, réduire au code
postal suivi d'une commune du référentiel embarqué. Le code postal seul (sans commune) est hors
périmètre.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`, ses tests ;
`bench/` (rejeu du corpus de P2-382).
**Fini quand** : code postal et commune en clair sous 64/640 au corpus de P2-382 ; témoin dans son
budget ; garde : 0 moins masqué ; la sonde sera relancée.

### P2-386 — Code postal et commune sous une ligne de nom, par la table des communes (code)

Décision 48. P2-385 a été arrêtée à bon droit (`agent/specs/P2-385-bloque.md`) : sans table des
communes, la règle de forme masque à tort 182 témoins sur 280 (« 12345⏎Bon »). Nouvelle approche,
dans le sens « masquer davantage » : une table **générée** de toutes les communes, regroupées par
département, tirée de `packages/ecluse_reference/assets/geo_communes.csv.gz` (34 875 communes, colonnes
`DEP` et `NORM`/`LIBELLE`) par un script de `tools/` versionné, produisant un fichier Dart `const`
dans `ecluse_redact` (le détecteur reste pur et synchrone, sans dépendance nouvelle). Règle : un code
postal valide seul sur sa ligne, suivi d'une ligne qui est **exactement** le nom d'une commune du
**département de ce code postal** (comparaison après normalisation : casse, accents, tirets, « St »/
« Saint », article), est masqué avec la commune, quelle que soit la ligne d'avant. Rien d'autre ne
change. Mesurer la taille du fichier généré et le temps de chargement (test de coût).
**Fichiers prévus** : `tools/` (script de génération, reproductible), le fichier Dart généré sous
`packages/ecluse_redact/lib/src/heuristics/`, `adresse_detector.dart`, ses tests (y compris
`adresse_cp_sous_ligne_test.dart` de #690) ; `bench/` (rejeu du corpus de P2-382).
**Fini quand** : code postal + commune en clair sous 64/640 au corpus de P2-382 ; témoin
`temoin_nombre` sans ligne vide hors libellé ≤ 28/280 ; voisins (décision 41) ; garde : 0 moins
masqué ; fichier généré reproductible (le script le régénère à l'identique) ; la sonde sera relancée.

### P2-387 — Adresse trouvée par le détecteur mais perdue par Ecluse.redact (mesure)

Décision 48. Spec P2-385-bloque : pour « BP 42⏎25000⏎Besançon » et « Né le 12/03/1950⏎25000⏎Besançon »,
`AdresseDetector.detect` rend une adresse, mais la sortie de `Ecluse.redact` la laisse en clair
(40/40 par famille). Localiser l'étape qui la perd (vue de détection, recollage des lignes,
résolution des chevauchements avec une date ou un numéro, filtre après détection) en traçant les
entités à chaque étape sur les cas de la spec. Rien corriger ; proposer une tâche de code.
**Fichiers prévus** : un script de traçage hors `lib/` (sous `tool/` ou `bench/`), `agent/specs/P2-387.md`.
**Fini quand** : l'étape fautive est nommée, preuve à l'appui (entités avant/après), et une tâche de
code est proposée avec son témoin.

### P2-375 et P2-376 — rouvertes par le mainteneur (décision 49)

**P2-375** (4 tentatives faites, plafond 5 : une reprise reste), après P2-386. Sens sûr, avec la
table des communes de P2-386 : un code postal seul sur sa ligne **reste toujours masqué**, comme
sur `main` ; seule la ligne suivante change de sort. Elle est absorbée dans l'adresse si elle est une
commune du département du code postal (table de P2-386) ; sinon elle reste en clair (« 12345⏎Bon »
→ « [ADRESSE_1]⏎Bon »). Aucune liste de libellés. Le faux positif sur le nombre lui-même demeure,
accepté (principe 0). Repartir de `main`, nouvelle branche ; les tests et le témoin de #669 sont
repris de son historique. **Fini quand** : 0 régression sur tous les cas des cinq rapports de la
sonde sur #669 ; mots courants sous un nombre seul : en clair ; garde : 0 moins masqué.

**P2-376** (3 tentatives faites, plafond 5 : deux reprises restent). Consigne : n'élargir la
partie locale accentuée vers la gauche que si l'élargissement ne chevauche **aucun candidat, de
quelque type qu'il soit**, y compris NOM, SECRET, IBAN, DATE et les candidats écartés plus tard
par la résolution (vérification sur la liste brute des candidats, avant `resolver.dart`). Sinon,
empan de `main`. Lire d'abord la spec P2-380 si elle existe. Branche de #671 (rouverte) ou nouvelle
branche. **Fini quand** : 0 régression sur tous les cas des trois rapports de la sonde sur #671 ;
balayage de P2-369 : parties locales accentuées sans voisin entièrement masquées ; garde : 0 moins
masqué.

### P2-388 — Mise à jour des bibliothèques PDF de #633 : mesure (mesure)

Décision 50 (demande du mainteneur). #633 (Dependabot) fait passer `pdf_document`, `pdf_cos` et
`pdf_graphics` de 10 à 16 dans `packages/ecluse_ingest/pubspec.yaml` ; la CI est verte, mais six
versions majeures sont sautées. Sans modifier `#633` ni `pubspec.yaml` sur `main` : (1) lire les
changelogs 10 → 16 et relever tout changement d'API ou de comportement d'extraction de texte ;
(2) vérifier qu'aucune des trois bibliothèques n'apporte de code natif, de hook de build ni de
téléchargement (règle de CLAUDE.md sur les bibliothèques natives) ; (3) extraire le texte de tous
les PDF de test du dépôt avec la version actuelle et avec la version de #633 (sur la branche de
#633, dans un arbre de travail), puis comparer octet par octet, y compris les refus.
**Fichiers prévus** : un script de comparaison hors `lib/` (sous `tool/` ou `bench/`),
`agent/specs/P2-388.md`.
**Fini quand** : la spec dit, preuves à l'appui, « identique, fusion possible » ou liste chaque
différence ; aucune fusion par l'agent.

### P2-389 — Test de coût instable (code)

Décision 50. `cout_helper_test.dart` (« un à-coup de charge isolé sur la grande taille ne fait pas
échouer un coût linéaire ») a échoué seul en CI deux fois sur des PR sans code (#678 dans
`ecluse_ingest`, #691 dans `ecluse_core`), vert à la relance. Rendre le test déterministe ou
robuste (par exemple médiane de plusieurs mesures, ou comptage d'opérations au lieu du temps)
**sans** qu'un coût réellement quadratique puisse passer : garder un test qui échoue sur un coût
n^2 simulé.
**Fichiers prévus** : les `cout_helper_test.dart` concernés et l'utilitaire de coût qu'ils
partagent (sous `test/`).
**Fini quand** : 50 exécutions locales du test sans échec, sous charge simulée ; le test du coût
n^2 simulé échoue toujours.

### P2-390 — Faux positifs FINESS de P2-383 (code)

Décision 51. Rapport de la sonde sur #692 : montants et numéros groupés pris pour un FINESS
(« Facture : 1 234 567 890 124 euros. », « Lot 11/08/2004 975 718 903 005 569 € », « Appelez le
0 800 850 547 (gratuit). »). Exiger que les neuf chiffres forment un FINESS **dont la clé est
valide** et qui n'est ni suivi d'une unité monétaire (€, euros, EUR) ni précédé de « 0 » isolé en
tête de numéro de téléphone. Sens sûr : aucun FINESS à clé valide ne doit cesser d'être masqué.
**Fichiers prévus** : le détecteur FINESS de `packages/ecluse_core/lib/` et son test.
**Fini quand** : témoins de la sonde lisibles ; corpus de P2-381 : FINESS 3-3-3 toujours sous
1 % de fuite ; garde : 0 moins masqué ; la sonde sera relancée.

### P2-391 — Faux positifs de la table des communes (code)

Décision 51. Rapport de la sonde sur #696 : 62 faux positifs quand une commune homonyme d'un mot
courant (Mer, Eu, Y, Bourg, Tours, Orange, Sens, Pont, Château, Hôpital, École…) suit un nombre
seul qui commence par le bon département ; 3 quand une grande commune suit un nombre en fin de
ligne sans contrôle du département (« RIB 30006 00001⏎Paris »). Sens sûr : (1) contrôler le
département aussi pour la forme « après un chiffre » ; (2) pour une commune homonyme d'un mot
courant (liste générée par croisement table des communes × lexique), n'accepter que si la ligne
d'avant ne se termine pas par un libellé chiffré (« Total 3 », « Score », « Lot n° ») — sinon
garder le comportement de `main` ; (3) ajouter les 109 communes à « œ » (clé `NORM` du référentiel).
Aucun code postal + commune réel ne doit repasser en clair.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`, la table
générée et son script, leurs tests.
**Fini quand** : faux positifs du rapport de la sonde divisés au moins par deux ; corpus de P2-382 :
code postal + commune en clair toujours 0/640 ; garde : 0 moins masqué ; la sonde sera relancée.

### P2-392 — Suivre au tableau de bord les fuites corrigées le 5 décembre (code)

Décision 52. Le tableau de bord rejoué sur `main` (`3f3eea8`) est conforme à `ETAT.md`, mais
il ne contient aucune ligne pour les deux plus grosses fuites corrigées ce jour : FINESS 3-3-3
précédé d'un nombre (769/840 → 0/840, #692) et code postal + commune sous une ligne (261/640 →
0/640, #696). Une régression future y passerait inaperçue, la garde de couverture ne voyant pas ces
schémas. Ajouter à `bench/etat.sh` les deux corpus (graine 42), leurs lignes de synthèse et leurs
témoins de faux positifs, et les lignes attendues dans `bench/etat_attendu.py`. `bench/ETAT.md` est
régénéré par le pilote.
**Fichiers prévus** : `bench/etat.sh`, `bench/etat_attendu.py`, leurs tests sous `bench/`.
**Fini quand** : `etat.sh` imprime les deux familles par type et format, 0 ÉCHEC ; les tests de
`bench/` sont verts ; le temps total de `etat.sh` n'augmente pas de plus de 10 %.

### P2-393 — Variantes de « NOM, Prénom » en clair : mesure (mesure)

Décision 56. Au 5e passage de la sonde sur #684, 74 fuites anciennes, identiques sur `main` et
sur la PR : un homonyme suivi d'une espace insécable avant la virgule (« GARDE⍽, Hélène… »), un
nom avec un homoglyphe cyrillique (« MАS, Pierre »), les particules « DE LA » et « DU » laissées
devant le jeton, un nom abîmé par un chiffre (« 0LIVIER », « DUPONT 2 », « LE B0N »), un nom
précédé de « Bâtiment », « Secteur » ou « Unité ». Générer un corpus synthétique (graine fixe)
par famille × séparateur × contexte et mesurer sur `Ecluse.redact` : patronymes en clair (en
tout, en partie), par famille, avec un témoin de faux positifs par famille. Rien corriger.
Proposer une tâche de code par famille dans le sens « masquer davantage » (piste prioritaire :
normalisation avant détection, espaces et homoglyphes), triée par fréquence attendue.
**Fichiers prévus** : un générateur et un scoreur sous `bench/`, leurs tests, `agent/specs/P2-393.md`.
**Fini quand** : chiffres par famille sur `Ecluse.redact`, reproductibles (graine), et liste de
tâches de code proposées, chacune avec son témoin.

### P2-394 — Restauration fausse d'un patronyme répété : mesure (mesure)

Décision 56. La sonde relève deux restaurations fausses identiques sur `main` : « VERDIER,
Sophie est suivie. Mme VERDIER sortira. » et « Fille : Claire MAS, 06 12 34 56 78.⏎MAS, Pierre
est suivi. ». `Ecluse.restore(r.maskedText, r.mapping)` ne rend pas le texte d'origine : c'est
une atteinte à l'invariant de traçabilité (règle 3), plus grave qu'un faux positif. Générer un
corpus synthétique (graine fixe) où un même patronyme revient sous plusieurs formes (« NOM,
Prénom », civilité + NOM, Prénom NOM, liste), et mesurer le taux de restauration fausse et la
forme de l'écart (jeton laissé, mot doublé, mot perdu). Rien corriger ; localiser l'étape en
cause (détection, résolution des chevauchements, pseudonymes cohérents, restauration) et
proposer une tâche de code.
**Fichiers prévus** : un générateur et un scoreur sous `bench/`, leurs tests, `agent/specs/P2-394.md`.
**Fini quand** : taux de restauration fausse par forme sur `Ecluse.redact` + `Ecluse.restore`,
reproductible, étape en cause identifiée et tâche de code proposée.

### P2-395 — FINESS groupé en partie en clair après une date : mesure (mesure)

Décision 56. Le tableau de bord (#706, `Ecluse.redact`, graine 42) compte 26 identifiants en
partie en clair sur 8 400 : FINESS 2-3-3-1 après une date (21/840) et 3-3-3 après une date
(5/840). Pour chacun, dire quels chiffres restent en clair, quelle entité l'emporte (date,
téléphone, autre) et pourquoi au résolveur. Rien corriger. Rappel : P2-390 a montré qu'une règle
qui libère un nombre groupé libère aussi un vrai FINESS ; la tâche de code proposée ne peut aller
que dans le sens « masquer davantage ».
**Fichiers prévus** : un script d'analyse sous `bench/`, son test, `agent/specs/P2-395.md`.
**Fini quand** : les 26 documents expliqués un par un (identifiant de document, jamais le
texte), et une tâche de code proposée avec son témoin de faux positifs.

### P2-396 — « Cedex » après une grande commune (code)

Décision 57. Fuite ancienne relevée par la sonde sur #702 et rejouée par l'agent B : quand une
grande commune est suivie de « Cedex » sur la ligne sous le code postal (« BP 42 75001⏎Paris
Cedex »), la commune reste en clair dans 30 cas sur 30, sur `main` comme sur la PR. Commencer par
un test qui montre la fuite (familles : BP, nom, établissement sur la ligne d'avant ; « Cedex »,
« CEDEX », « Cedex 01 » ; arrondissement ou non), puis masquer la commune **et** « Cedex ».
Sens « masquer davantage » seulement : aucune règle qui fasse repasser en clair ce que `main`
masque. Témoin de faux positifs : « Paris » seul dans une phrase sans code postal.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`, ses tests.
**Fini quand** : les 30 cas masqués sur `Ecluse.redact` ; garde de couverture 0 moins masqué ;
témoin de faux positifs inchangé ; voisins (décision 41) testés.

### P2-397 — Reste d'un FINESS écarté par une lecture qui commence par une date (code)

Décision 58. Mesure P2-395 (`agent/specs/P2-395.md`, `Ecluse.redact`, graine 42) : 26 FINESS
groupés sur 8 400 restent en partie en clair après une date en chiffres, parce que la date et le
début du FINESS se lisent comme un téléphone et que la garde de confiance de `_morceauxDebordants`
jette le reste du FINESS. Appliquer la tâche proposée au § « Tâche de code proposée » de la spec :
le reste du candidat structurel écarté est rendu masqué quand le gagnant recouvrant commence par
une date complète en chiffres. La règle ajoute un morceau masqué et n'en retire aucun. Écrire
d'abord le témoin de faux positifs (date + nombre de neuf chiffres à clé valide qui n'est pas un
FINESS) et le test qui montre la fuite.
**Fichiers prévus** : `packages/ecluse_core/lib/src/resolver.dart`, ses tests.
**Fini quand** : les 26 documents sans chiffre en clair sur `Ecluse.redact` ; garde de
couverture 0 moins masqué ; NIR suivi de « 150 euros » inchangé ; aucun chiffre du tableau de
bord ne bouge hors de la ligne visée ; faux positifs du témoin chiffrés avant et après.

### P2-398 — Espace avant la virgule dans « NOM, Prénom » (code)

Décision 58. Mesure P2-393 (`agent/specs/P2-393.md`, § 3, tâche 2) : « GARDE⍽, Hélène… » et
les mêmes formes avec une espace ordinaire, insécable (U+00A0) ou fine (U+202F, U+2009) devant
la virgule laissent le patronyme en clair dans 37 cas sur 40. Normaliser ces espaces pour la
lecture du motif « NOM, Prénom », sans toucher au texte : les positions rendues restent celles
du texte d'origine (règle 3). Sens « masquer davantage » seulement.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, ses tests.
**Fini quand** : 0 / 40 en clair sur cette famille de `bench/generate_corpus_nom_prenom_variantes.py` ;
U+200B inchangé ; témoins à 0 masqué à tort ; test d'offsets ; garde de couverture 0 moins masqué ;
voisins testés (décision 41).

### P2-399 — Format de jeton « même numéro + variante » (spec)

Décision 59 (arbitrage du mainteneur, 5 décembre). Mesure P2-394 : quand une même personne est
écrite de deux façons (« VERDIER, Sophie » puis « Mme VERDIER »), la restauration est fausse dans
301 documents sur 360, parce que `_resolveNomToken` (`identites_de_noms.dart`) donne un seul
jeton aux deux écritures et que le `mapping` ne garde qu'une valeur. Le mainteneur a choisi
l'option « même numéro + variante » : `[NOM_1]` pour la première écriture, `[NOM_1.2]` pour la
suivante. La restauration redevient exacte et le LLM garde l'indice qu'il s'agit de la même
personne. Concevoir, sans code de production :
- la syntaxe exacte du jeton et de la variante, et sa compatibilité avec les autres types
  (`[ADRESSE_1]`…) et avec le format de sortie actuel ;
- la structure du `mapping` (une valeur par variante) et sa sérialisation chiffrée ;
- la restauration d'une variante inconnue écrite par le LLM (`[NOM_1.3]`) : écriture principale
  et signalement, jamais d'échec silencieux (règle 4) ;
- les effets sur l'aperçu à trois états, le journal d'audit (`ecluse_audit`), l'export AIPD et
  `ecluse_demo` ;
- le protocole de mesure, à exécuter par le mainteneur s'il faut un vrai LLM : le LLM
  recopie-t-il fidèlement `[NOM_1.2]` ? Aucun appel réseau depuis le dépôt ;
- les tests de non-régression (corpus de P2-394 : 0 / 360 et 0 / 108 visés ; témoins à 0).
**Fichiers prévus** : `agent/specs/P2-399.md`.
**Fini quand** : la spec répond à chaque point ci-dessus et propose le « Fini quand » de P2-400.

### P2-400 — Format de jeton « même numéro + variante » (code)

Décision 59 et 60. Mettre en œuvre `agent/specs/P2-399.md` (fusionnée), avec les arbitrages de
la décision 60 : variante = surface exacte (§ 10, question 1) ; variante inconnue d'un nom
restaurée par l'écriture principale **et** signalée (§ 3.2) ; le hook TypeScript de
l'intégration Claude Code est corrigé dans la même PR (§ 4.5), pour qu'aucune version de `main`
n'écrive un jeton à variante sur le disque.
**Fichiers prévus** : ceux du § 9 de la spec, y compris
`integrations/claude-code/ecluse-sas/hooks/register.ts` et `tests/ecluse-sas.test.ts` ; aucun
détecteur (`heuristics/`) n'est touché.
**Fini quand** : les huit points du § 9 de la spec ; tests TypeScript de l'intégration verts
(commande du `package.json` de l'intégration) ; le nombre de documents dont la forme du
masquage change (§ 7) chiffré dans la PR.

### P2-401 — « NOM, Prénom » suivi d'un verbe lu en une seule entité (code)

Décision 59. Tâche B de `agent/specs/P2-394.md` : « MAS, Pierre est suivi. » est lu comme deux
entités (« MAS » puis « Pierre ») ; la mention « MAS » seule fusionne alors avec « Claire MAS »
et le prénom de l'une est rendu à l'autre. Lire « NOM, Prénom » suivi d'un verbe comme une seule
entité. Sens « masquer davantage » seulement. Écrire d'abord le test qui montre la fusion et le
témoin de faux positifs (« Merci, Marie », virgule + mot courant).
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, ses tests.
**Fini quand** : les 4 documents « homonymes virgule » à fusion fausse du corpus de P2-394 à 0 ;
les 12 « deux_noms virgule mixte verbe » en clair masqués ; témoin à 0 masqué à tort ; garde de
couverture 0 moins masqué ; voisins testés (décision 41).

### P2-402 — Reste d'un identifiant après une date écrite autrement (code)

Décision 61. Fuites anciennes relevées par la sonde sur #719, identiques sur `main` avant et
après P2-397 (`Ecluse.redact`) : la règle de P2-397 ne reconnaît une date en tête du gagnant
que sous la forme `jj/mm/aaaa` (ou `.` `-`). Restent en clair : le reste d'un FINESS ou d'un
RPPS après une date séparée par des espaces (« Patient Jean DUPONT 08 05 1995⏎40 352 056 2 »)
ou à année sur deux chiffres (« 08.11.94 34 333 776 2 ») ; et le reste d'un **vrai téléphone**
après une date (« Vu le 05/01/1999⏎04 54 56 28 41 150 euros », 10 cas ; « Vu le
08/03/2006⍽03 11 08 25 55, Jeanne Morel »). Commencer par les tests qui montrent ces fuites
(familles : séparateur de date espace, point, tiret ; année 2 ou 4 chiffres ; FINESS, RPPS,
téléphone ; voisins nom et montant). Sens « masquer davantage » seulement : la règle ajoute un
morceau masqué, elle n'en retire aucun. Les faux positifs de même nature que ceux acceptés pour
P2-397 (« Commande 03/11/2006 55 542 356 5 pièces ») sont chiffrés avant et après.
**Fichiers prévus** : `packages/ecluse_core/lib/src/resolver.dart`, ses tests.
**Fini quand** : les cas listés masqués entièrement ; garde de couverture 0 moins masqué ;
NIR suivi de « 150 euros » inchangé ; faux positifs chiffrés ; voisins testés (décision 41).

### P2-403 — FINESS groupé suivi d'un groupe de 3 ou 5 chiffres (code)

Décision 61. Fuite ancienne relevée par la sonde sur #719 (≈ 29 cas) : un FINESS 3-3-3 suivi
d'un code postal ou d'un nombre de trois chiffres (« ÉTABLISSEMENT 13/10/2005⍽137 535 563 25000
BESANÇON », « 01/02/2021⇥400 206 793 150 euros ») : la fenêtre de lecture glisse, le FINESS est
refusé ou son premier groupe part en clair. Commencer par le test qui le montre (avec et sans
date avant, code postal ou montant après). Sens « masquer davantage » seulement.
**Fichiers prévus** : détecteur FINESS de `ecluse_core` et/ou `resolver.dart`, leurs tests.
**Fini quand** : les cas masqués entièrement ; garde de couverture 0 moins masqué ; code postal
et commune qui suivent toujours masqués (adresse) ; faux positifs chiffrés.

### P2-404 — Reste d'un vrai téléphone après une date (code)

Décision 62. Partie de P2-402 bloquée par l'agent A (#726) : dans « Vu le 05/01/1999⏎04 54 56
28 41 150 euros » ou « Vu le 08/03/2006⍽03 11 08 25 55, Jeanne Morel », le détecteur de
téléphone ne produit que la fenêtre « date + 04 » ; aucune lecture du vrai numéro n'existe, et
le résolveur, qui ne voit pas le texte, ne peut pas la reconstruire. Produire au détecteur une
lecture du numéro qui commence après la date (en plus de la fenêtre actuelle, sans la retirer).
Sens « masquer davantage » seulement. Commencer par les tests qui montrent la fuite.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/telephone_detector.dart`, ses tests.
**Fini quand** : les deux formes et leurs variantes (séparateurs ⏎, espace, ⍽, tabulation ;
date à `/`, `.`, `-`, espaces) entièrement masquées ; garde de couverture 0 moins masqué ;
voisins testés (décision 41) ; faux positifs chiffrés (date suivie d'un nombre ordinaire).

### P2-405 — Variantes de « Cedex » encore en clair : mesure (mesure)

Décision 62. Fuites anciennes relevées par la sonde sur #722, identiques avant et après P2-396 :
« Cédex » accentué, commune et « cedex » en minuscules, « Paris-Cedex », « PARIS-CEDEX 08 »,
« Cedex 123 », ligne vide entre le code postal et la commune, arrondissement écrit (« Paris 1er
Cedex »), téléphone ou nom sur la même ligne, nom sur la ligne du code postal. Générer un corpus
synthétique (graine fixe) par variante × ligne d'avant (BP, CS, TSA, nom, établissement) et
mesurer sur `Ecluse.redact`. Rien corriger ; proposer des tâches de code dans le sens « masquer
davantage », chacune avec son témoin.
**Fichiers prévus** : un générateur et un scoreur sous `bench/`, leurs tests, `agent/specs/P2-405.md`.
**Fini quand** : taux par variante, reproductible ; tâches de code proposées.

### P2-406 — Prénom laissé en clair devant un patronyme masqué : mesure (mesure)

Décision 62. Fuites anciennes relevées par la sonde sur #725, identiques sur la base : « Albane
Querlin, NIR …, puis Mme Querlin » → « Albane [NOM_1] » ; « QUERLIN, Albane est arrivée. Albane
Querlin a dormi. » tout en clair ; listes de membres d'une même famille ; casse minuscule.
Générer un corpus synthétique (graine fixe) par forme (Prénom NOM, NOM Prénom, « NOM, Prénom »,
civilité, listes, casse, voisin identifiant) et mesurer sur `Ecluse.redact` : prénom en clair,
patronyme en clair, les deux. Rien corriger ; proposer des tâches de code, chacune avec son
témoin (prénoms courants employés comme mots : « Rose », « Pierre », « Olive »).
**Fichiers prévus** : un générateur et un scoreur sous `bench/`, leurs tests, `agent/specs/P2-406.md`.
**Fini quand** : taux par forme, reproductible ; tâches de code proposées.

### P2-407 — Code postal et commune en clair sous une ligne sans annonce (code)

Décision 63. Fuite ancienne relevée par l'agent A pendant P2-375 (#728), identique sur `main` :
« Mme Durand⏎25290⏎Montfaucon » et « Hospitalisé à la Clinique Les Acacias⏎25290⏎Montfaucon »
laissent le code postal et la commune en clair quand la ligne d'avant n'a ni « : » ni chiffre.
La mesure P2-382 donnait pourtant 0 / 640 pour la forme « code postal + commune » après #696 :
commencer par établir l'écart (quelles lignes d'avant ne sont pas dans le corpus de P2-382), écrire
le test qui montre la fuite, puis corriger dans le sens « masquer davantage » seulement.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`, ses tests ;
au besoin le générateur de P2-382 (nouvelles familles de ligne d'avant).
**Fini quand** : les formes relevées masquées ; garde de couverture 0 moins masqué ; témoin de
faux positifs de P2-382 chiffré avant et après ; voisins testés (décision 41).

### P2-408 — Restaurations fausses résiduelles après P2-400 : mesure (mesure)

Décision 63. Sur le corpus de voisins écrit pour P2-375 (#728, `tool/mesure_cp_seul_voisins.dart`,
champ `restore_ok`), `Ecluse.restore` ne rend pas le texte d'origine dans 62 documents sur 6 000
sur `main` (exemple de cause : « Hugo Roux » et « Famille Roux » partagent un jeton). Après la
fusion de P2-400, rejouer la mesure sur `main`, chiffrer ce qui reste par forme et localiser
l'étape en cause. Rien corriger ; proposer une tâche de code.
**Fichiers prévus** : le script de mesure (repris de l'historique de #728) sous `bench/`, son test,
`agent/specs/P2-408.md`.
**Fini quand** : restaurations fausses résiduelles chiffrées par forme, reproductibles ; étape
identifiée ; tâche de code proposée.

### P2-409 — « Commune Cedex » et variantes d'écriture de « Cedex » (code)

Décision 64. Tâches A et B de `agent/specs/P2-405.md` (mesure fusionnée) : reprendre telles quelles
leur mesure, leur « Fini quand » et leurs témoins. Sens « masquer davantage » seulement.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`, ses tests.
**Fini quand** : celui des tâches A et B de la spec ; garde de couverture 0 moins masqué ; voisins
testés (décision 41).

### P2-410 — Numéro après « Cédex », ligne vide, arrondissement écrit (code)

Décision 64. Tâches C et D de `agent/specs/P2-405.md`, même règle que P2-409.
**Fichiers prévus** : `adresse_detector.dart`, ses tests.
**Fini quand** : celui des tâches C et D de la spec ; garde 0 moins masqué ; voisins testés.

### P2-411 — Prénoms d'une liste devant un patronyme masqué (code)

Décision 64. Tâche A de `agent/specs/P2-406.md` : reprendre sa mesure, son « Fini quand » et ses
témoins (« Rose, Pierre et Olive » sans patronyme ; « Lundi, mardi et mercredi Martin » ; témoin de
8 phrases du corpus, 4/8 masquées avant, pas plus après). Sens « masquer davantage » seulement.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, ses tests.
**Fini quand** : celui de la tâche A de la spec ; garde 0 moins masqué ; voisins testés.

### P2-412 — Prénom en clair devant un patronyme masqué par répétition (code)

Décision 64. Tâche B de `agent/specs/P2-406.md`, après P2-400 (même zone : identités de noms).
**Fichiers prévus** : ceux que la tâche B désigne (détecteur de noms ou `identites_de_noms.dart`),
leurs tests.
**Fini quand** : `repetee` 0/48 ; témoins de la tâche B inchangés ; garde 0 moins masqué.

### P2-413 — Activer `prenomsInsee` par défaut : mesure (mesure)

Décision 64. La mesure P2-406 montre que, sans civilité, « Albane Querlin » reste entièrement en
clair dans 11 à 16 documents sur 48 selon la forme (`les_deux` 132 / 624) dans la configuration par
défaut ; avec l'option `prenomsInsee`, `les_deux` tombe à 79 et `prenom_seul` de 53 à 30, sans
masquage de plus sur le témoin de 8 phrases. Avant que le mainteneur décide de l'activer par
défaut, mesurer sur le **tableau de bord complet** (`bench/etat.sh` avec l'option activée, dans un
arbre de travail, sans changer la valeur par défaut sur `main`) : chaque chiffre qui bouge, fuites
et faux positifs, et le temps total. Rien corriger.
**Fichiers prévus** : un script ou une option de rejeu sous `bench/`, `agent/specs/P2-413.md`.
**Fini quand** : tableau avant/après de toutes les lignes qui changent, coût en temps, et une
recommandation argumentée pour le mainteneur.

### P2-414 — Téléphone après une date : formes encore en clair (code)

Décision 65. Note 2 du rapport de la sonde sur #733, identique avant et après P2-404 : la lecture du
vrai numéro après une date ne couvre pas une date à espaces insécables (« Vu le 08⍽03⍽2006⏎04 54 56
28 41 150 euros »), un numéro à tirets (« Vu le 08⍽03⍽2006 03-11-08-25-55 ») ni un numéro groupé
4-3-3 (« Vu le 08⍽03⍽2006 0311 082 555 »). Commencer par les tests qui montrent la fuite ; sens
« masquer davantage » seulement.
**Fichiers prévus** : `packages/ecluse_redact/lib/src/heuristics/telephone_detector.dart`, ses tests.
**Fini quand** : ces formes et leurs variantes masquées en entier ; garde 0 moins masqué ; témoins
de P2-404 (date suivie d'un nombre ordinaire, d'une heure) chiffrés avant et après.

### P2-415 — Exclusions de paires pour `prenomsInsee` (code)

Décision 66. Mesure P2-413 (`agent/specs/P2-413.md`) : avec `prenomsInsee` actif, le tableau de
bord gagne 15 noms (rappel des noms de l'adversarial 96,8 % → 100 %) sans rien perdre, mais la prose
du dépôt donne 25 détections nouvelles dont 10 faux positifs (« Paris Cedex » ×7, « Patient
Stable » ×3). Ajouter les exclusions de paires (sur le modèle de P2-150) et une ligne de tableau
de bord qui mesure les détections de `prenomsInsee` en prose, **sans changer la valeur par défaut**
(décision réservée au mainteneur). Sens : retirer ces faux positifs seulement quand `prenomsInsee`
est actif ; décision 59 : corpus de voisins écrit avant (un vrai « Prénom Nom » à côté de ces
paires reste masqué).
**Fichiers prévus** : le détecteur de noms et la liste d'exclusion de `prenomsInsee`, leurs tests,
`bench/etat.sh` et `bench/etat_attendu.py` pour la ligne de prose.
**Fini quand** : 0 des 10 faux positifs avec l'option ; aucun nom de l'adversarial perdu avec
l'option ; défaut inchangé octet pour octet ; garde 0 moins masqué.

### P2-412 — précision (décision 67)

L'agent B a établi (`agent/specs/P2-412-bloque.md`, #744 fermée) que la correction se situe dans la
deuxième passe de `packages/ecluse_redact/lib/src/heuristics/name_detector.dart` (mesure sur `main` :
`repetee` 16 / 48 documents avec prénom en clair). La tâche dépend donc de P2-398 (même fichier) et
revient à l'agent qui détient ce fichier.

### P2-416 — Coréférence de deux personnes au même patronyme (code)

Décision 68. P2-401 (#747) a corrigé le patronyme laissé en clair dans « Nom, Prénom » suivi
d'une phrase, mais pas son premier objectif : dans « Fille : Claire MAS, 06 … ⏎MAS, Pierre est
suivi. », « MAS » est encore relié à « Claire MAS » (`[NOM_1]` puis `[NOM_1.2]`, rejoué par le
pilote) ; le LLM croit qu'il s'agit d'une seule personne. La restauration reste exacte. Piste à
écrire d'abord en test : une mention suivie de « , Prénom » (prénom différent de celui déjà lié)
ouvre une nouvelle identité au lieu d'une variante. Sens « masquer au moins autant ».
**Fichiers prévus** : `packages/ecluse_redact/lib/src/identites_de_noms.dart` (ou le détecteur de
noms si la cause y est), leurs tests.
**Fini quand** : « homonymes » du corpus de P2-394 : 0 / 108 en limite de lecture pour cette forme ;
restauration exacte inchangée (0 / 648) ; garde 0 moins masqué ; voisins testés.


### P2-416 — dépendance levée (décision 71)

La dépendance à P2-412 (file dormante) est levée : les fichiers ne se recoupent pas
(`ecluse.dart`, `identites_de_noms.dart` contre `name_detector.dart`). Point de départ : le
correctif proposé par l'agent B dans son compte rendu sur #756 (patronyme seul suivi de
« , Prénom » porté dans les segments d'identité). À faire en plus de ce qui a été mesuré :
garde de couverture, table de voisins écrite avant la correction (décision 59), rejeu d'`etat.sh`,
restauration exacte sur le corpus P2-394. Les 48 homonymes restants en « Mme NOM » sont hors
périmètre et vont dans `LIMITES.md`.

### P2-417 — Démo pour rendez-vous (spec)

Décision 69 (arbitrage du mainteneur, 6 décembre). Priorité aux briques qu'un premier client
voit. `ecluse_demo` fait déjà redact → LLM → restore dans le navigateur (README). Concevoir, sans
code de production, ce qui manque pour une démonstration de 5 minutes devant une référente RGPD
du secteur médico-social :
- **aperçu en option** (composant `Apercu` déjà livré) : un interrupteur « Vérifier avant
  d'envoyer », désactivé par défaut (entretien #2 : le défaut reste invisible et automatique) ;
  ce que l'utilisateur voit, ce qu'il peut décocher, et ce qu'il ne peut **jamais** décocher ;
- **`prenomsInsee` actif dans la démo** (décision 69, point 7), avec la référence chargée ;
  vérifier ce que fait déjà `ECLUSE_REFERENCE` ;
- **mode répétition sans clé d'API** : un LLM simulé local, étiqueté comme tel à l'écran, qui
  renvoie une réponse plausible avec les jetons (pour répéter hors ligne) ; jamais présenté
  comme une vraie IA ;
- **documents d'exemple** synthétiques du médico-social (compte rendu d'atelier, note de
  transmission, courrier à une famille), sans aucune donnée réelle ni nom de structure ;
- **export de la session** : le récapitulatif AIPD (`aipd_rendu.dart`) et, plus tard, le rapport
  DPO (P2-421), téléchargeables depuis la démo, sans valeur ;
- un **déroulé de démonstration** (étapes, phrases clés, ce qu'il ne faut pas promettre : voir
  `LIMITES.md`) et une **liste de vérification** avant rendez-vous.
**Fichiers prévus** : `agent/specs/P2-417.md`.
**Fini quand** : chaque point a une proposition concrète (écrans, comportements, tests), les
risques de sur-promesse sont listés, et le « Fini quand » de P2-418 est proposé.

### P2-418 — Démo pour rendez-vous (code)

Décision 69. Mettre en œuvre la spec P2-417 telle que fusionnée.
**Fichiers prévus** : `packages/ecluse_demo/` (lib, web, test, README), sans toucher aux détecteurs.
**Fini quand** : celui que fixe la spec ; tests de la démo verts ; aucune valeur dans les journaux ;
la clé d'API reste lue dans l'environnement seulement.

### P2-420 — Export AIPD aligné sur le modèle CNIL (spec)

Décision 69. Après le dépôt du modèle par le mainteneur (P2-419) : faire correspondre chaque rubrique
du modèle à ce que l'export sait remplir (agrégat du journal d'audit), à ce qu'il ne sait pas
remplir (à la main du responsable de traitement), et à ce qu'il ne doit jamais prétendre. L'export
reste « matière première, pas un registre ». L'export sera relu par une référente RGPD en rendez-vous.
**Fichiers prévus** : `agent/specs/P2-420.md`.
**Fini quand** : table rubrique par rubrique et proposition de tâche de code.

### P2-421 — Rapport DPO (spec)

Décision 69. Une page HTML **générée localement, sans aucun appel réseau** (pas de police, script ni
image externes), à partir du journal d'audit : nombre de textes traités, types de données masquées
et quantités, refus et motifs, avertissements, limites connues (extraits de `LIMITES.md`). **Aucune
valeur**, aucun jeton relié à une valeur. Concevoir le contenu, le seuil d'agrégation (cohérent avec
« moins de 5 » de l'AIPD), la forme (une page imprimable) et les tests (aucune valeur, aucun appel
externe dans le HTML).
**Fichiers prévus** : `agent/specs/P2-421.md`.
**Fini quand** : maquette du contenu, règles de non-fuite testables, « Fini quand » de P2-422.

### P2-422 — Rapport DPO (code)

Décision 69. Mettre en œuvre la spec P2-421 (probablement dans `ecluse_audit`).
**Fini quand** : celui que fixe la spec ; test qui échoue si une valeur ou une ressource externe
apparaît dans le HTML.

### P2-418 et P2-422 — arbitrages des questions des specs (décision 70)

**P2-418 (démo, `agent/specs/P2-417.md` § 9)** : Q1 NIR, RPPS et IBAN valides **non décochables**
dans l'aperçu de la démo ; Q2 récapitulatif AIPD avec **seuil 1 étiqueté « démonstration »** en
tête du fichier (données synthétiques seulement) ; Q3 mode répétition **par variable explicite**
(`ECLUSE_DEMO_REPETITION=1`), jamais de bascule automatique quand la clé manque ; Q4 scénario
« jeton altéré » dans le simulé : **oui, hors défaut** (choisi explicitement) ; Q5 dépendance
`ecluse_audit` autorisée pour `packages/ecluse_demo/pubspec.yaml`. « Fini quand » : celui du § « Fini
quand proposé pour P2-418 » de la spec.

**P2-422 (rapport DPO, `agent/specs/P2-421.md` § 6)** : 1. pas d'ajout des avertissements au journal
(pas de schéma v3) ; la section le dit (« non journalisés ») ; 2. le rapport parle d'« appels »,
pas de documents ; 3. la mention sous « 0 refus » est obligatoire ; 4. la vérification d'impression
(Chrome, Firefox, A4) revient au mainteneur ; 5. relecture par une référente RGPD en rendez-vous.
« Fini quand » : celui du § 8 de la spec.

### P2-423 — Champs libres et numériques bornés dans le journal d'audit (code)

Constat : les deux passages de la sonde sur #756. Dans l'export AIPD de `main` (`AipdRendu`,
`AuditExport.toTexte()`), `engine`, les clés de `counts` et `ts` sont recopiés tels quels ; un nom ou
un NIR y passe par l'API publique avec une chaîne intacte. Dans le rapport DPO (fusionné), il reste
deux canaux numériques : la « version » du moteur (jusqu'à 12 chiffres) avec le nombre de
détecteurs, et la valeur d'un compte (entier positif quelconque admis par `AuditChain.next`) ; un
NIR complet y passe, alors que le pied de page dit « aucune valeur ».

À faire :
1. export AIPD (Markdown et texte) : même filtrage que le rapport DPO (types connus seulement, moteur
   de forme stricte sinon « moteur non standard », horodatage relu comme date ou refus à motif fixe) ;
2. forme stricte du moteur resserrée dans les deux sorties : segments de version de 1 à 3 chiffres,
   nombre de détecteurs borné (par exemple 1 à 999) ;
3. comptes : borne haute par entrée (proposer une valeur raisonnable, par exemple 1 000 000) refusée
   à l'écriture (`AuditChain.next`) et à la relecture (`fromJson`), avec motif fixe sans la valeur ;
4. horodatage malformé au milieu de la chaîne ou en mode « au jour » : refus à motif fixe, plus
   d'acceptation silencieuse.

Fichiers prévus : `packages/ecluse_audit/lib/src/` (`audit_export.dart`, `aipd_rendu.dart`,
`audit_chain.dart`, `audit_entry.dart`, `rapport_dpo.dart`), leurs tests et fichiers d'or.
Fini quand : chaque cas non OK des deux rapports de la sonde sur #756 ne laisse aucune valeur dans
`toTexte()`, `markdown()` et `RapportDpo.html()` ; un journal produit normalement par `JournalAudit`
donne exactement la même sortie qu'avant (octet pour octet, hors cas refusés) ; aucun message
d'erreur ne contient de valeur.

### P2-424 — Prénom + patronyme sans civilité laissé en clair (mesure)

Constat : tables de voisins de l'agent B (#756, #758) et de la sonde : « ref Basile Delmotte »,
« suivie par Basile Delmotte à Besançon 25000 », « Armelle LAMBALLE, née le … » sur la ligne qui suit
un courriel, « Basile <b>Delmotte</b> ». Mesurer seulement, ne rien corriger.

Fichiers prévus : un script `bench/mesure_prenom_nom_sans_cue.sh` (ou `.py`) et une note de résultats
dans la description de la PR. Fini quand : fréquence mesurée par forme sur les corpus existants,
chemin `Ecluse.redact`, avec et sans `prenomsInsee` ; chaque forme classée « fréquente » ou « rare »
avec son chiffre, pour décider de la prochaine tâche de détection (décision 69).

### P2-425 — Clé d'API `sk-ant-…` non reconnue comme secret (code)

Constat : sonde sur #756 : « Clé API sk-ant-api03-<46 caractères> pour … » sort avec un
`[TELEPHONE_1]` au milieu de la clé, le reste en clair. Tâche de détection : n'est lancée qu'après
P2-416 (une seule tâche de détection à la fois, décision 69). Clés de test fabriquées, jamais une
vraie clé. Fini quand : test qui échoue sur `main`, clé masquée en entier comme `secret`, aucun
téléphone détecté à l'intérieur, voisins (texte avant et après, clé tronquée, autre préfixe) sans
régression, garde de couverture à zéro.

### P2-426 — Corpus de coréférence étendu aux formes attaquées (mesure)

Décision du mainteneur (option B sur P2-416) : le corpus devient juge avant toute reprise de la
règle. Les deux rapports de la sonde sur #758 (18 h 54 et 21 h 03 UTC le 6 décembre) donnent les
formes qui ont régressé de façon invisible au corpus P2-394.

À faire, sans toucher à `packages/*/lib/` :
1. ajouter au générateur `bench/generate_corpus_patronyme_repete.py` des familles nouvelles,
   chacune étiquetée (même personne / deux personnes) : énumération de patronymes après un
   patronyme établi (« MAS, DUPONT sont venus »), énumération mixte (« MAS, Pierre, DUPONT,
   Paul »), « Mme NOM » face à « NOM, Prénom » d'une autre personne, même personne dont la
   première mention est coupée par la détection (patronyme-sigle, particule en capitales),
   prénom écrit sans accent (Élodie / Elodie), prénom composé à trait d'union, prénom en
   capitales, patronyme venant d'une forme « Prénom NOM » puis « NOM, Prénom » ;
2. étendre `bench/score_patronyme_repete.py` : par famille, liaisons à tort (deux personnes,
   même base de jeton), séparations à tort (même personne, bases différentes), restauration
   fausse, patronyme en clair ;
3. mesurer `main` et la tête de #758 (`claude/P2-416-patronyme-virgule`) sur ce corpus, graine 42.

Fichiers prévus : les deux scripts ci-dessus, leurs tests (`bench/test_patronyme_repete.py`), la
description de la PR. Fini quand : chaque cas « liaison dégradée » des deux rapports de la sonde
a un équivalent généré et compté ; tableau par famille pour `main` et pour #758 ; aucune
correction de détection ; sortie sans aucun texte (comptes et identifiants seulement).

### P2-427 — Patronymes en clair : énumérations, sigle, particule, prénom composé (code)

Mesure P2-426 (#766), corpus étendu `bench/generate_corpus_patronyme_repete.py --etendu`, graine 42,
chemin `Ecluse.redact`, sur `main` : patronyme en clair dans 18 documents sur 24 de la famille
`enum_patronymes`, 10 sur 36 de `mention_coupee`, 6 sur 30 de `prenom_compose`. Exemples de la sonde
sur #758 : « Claire MAS est venue. MAS, Durand et Leroy sont venus. » (Durand, Leroy en clair) ;
« Mme Claire MAS est venue. » (MAS en clair, confondu avec le sigle) ; « Claire DE FABRE » et
« Claire LE GALL » (FABRE, GALL en clair).

À faire : test et mesure d'abord (familles ci-dessus, rouges sur `main`), voisins écrits avant la
correction (décision 59, en particulier le sigle MAS d'un établissement, « la MAS, Pierre
angulaire », « ESAT, Foyer, MAS, SAVS », particules en minuscules dans une phrase ordinaire), puis
la correction. Fini quand : patronyme en clair à 0 sur ces trois familles du corpus étendu (ou
chaque reste justifié par identifiant de document) ; aucun faux positif nouveau sur les témoins
« établissement » ; garde de couverture à 0 document moins masqué ; liaisons sur le corpus étendu
au moins aussi bonnes que sur `main` (`score_patronyme_repete.py --comparer`) ; restauration exacte.

### P2-416 — critère de reprise (décision 76)

La règle de #758 est jugée sur le corpus étendu (P2-426) : sur `main` → d71c774, 36 documents
dégradés, 12 mixtes, 24 corrigés. Reprise après P2-427, sur une branche rebasée, avec ce « Fini
quand » : 0 document dégradé ou mixte sur le corpus étendu par rapport à `main`, au moins 24
corrigés, 0 restauration fausse, patronyme en clair inchangé ou meilleur.

### Audit de sécurité run-1 (7 décembre) — contexte de P2-429 à P2-435

Audit `security-audit` (profil `quick`, lecture seule, aucune exécution) sur `ecluse_demo`,
`ecluse_redact/lib` et `ecluse_ingest/lib`, avant la fusion de #767. La piste « clé liée à une
adresse saisie dans la page » est corrigée dans #767 ; les tâches ci-dessous couvrent le reste.
Le rapport complet reste hors dépôt. Les deux options ont été tranchées le
7 décembre : plages link-local refusées (P2-431, point 4) ; secret partagé du sas reporté, préalable
à tout déploiement sur un poste partagé (P2-433, `LIMITES.md` § 6).

### P2-429 — Ingest DOCX/ODT : expressions régulières superlinéaires (code)

Après l'extraction réussie du corps, `ingestDocx` et `ingestOdt` calculent l'avertissement
`ignored_parts` en appliquant des expressions régulières aux autres parties de l'archive (jusqu'à
50 MiB décompressés chacune). Deux motifs peuvent coûter un temps quadratique :
`_nonEmptyRun` (`docx_extractor.dart:129`, deux `[^<]*` autour de `[^<\s]`, sur un `<w:t>` non
fermé suivi d'un long texte) et `_headerFooterBlock` (`odt_extractor.dart:164-167`, `[\s\S]*?`
paresseux dans `allMatches`, sur des `<style:header>` non fermés répétés). La démo appelle
`ingestFile` de façon synchrone dans son unique isolate : toutes les routes seraient figées.

À faire : test chronométré d'abord, à côté de `contenus_non_lus_test.dart` (n = 2 000, 4 000,
8 000, 16 000 caractères ; témoin avec balise fermée ; jamais d'entrée de 50 MiB), pour observer si
la VM Dart montre bien la croissance quadratique. Si oui : remplacer les deux motifs par un
balayage linéaire des balises (même principe que l'analyse existante `<[^<>]*>`), ou plafonner le
préfixe examiné et signaler `ignored_parts` au-delà. Fini quand : test de non-régression à
n = 1 000 000 sous un budget de temps fixe ; l'avertissement `ignored_parts` reste levé sur les
fixtures existantes.

### P2-430 — Ingest PDF : plafond des octets décodés (code)

`ingestPdf` borne la taille compressée (50 MiB), le nombre de pages (200) et un minuteur vérifié
seulement entre les pages. Les flux de contenu FlateDecode sont décodés sans plafond
(`pdf_graphics_source.dart:79-89`), et `pdf_cos` 16.2.0 n'en pose pas non plus. Un flux de
quelques Mo peut gonfler à plusieurs Go ; le décodage est recopié en `String` jusqu'à trois fois ;
`extras` reparcourt toutes les pages après la boucle, sans minuteur (`pdf_graphics_source.dart:50-62`,
appelé depuis `pdf_guard.dart:207`).

À faire : test d'abord, avec un PDF synthétique généré dans le test (jamais versionné en binaire),
gonflant à 64 puis 256 MiB, sous une limite mémoire. Puis plafond des octets décodés par page et
au total (refus `plafond_taille`), et vérification du minuteur dans `extras`. Fini quand : refus
explicite sur la fixture de 256 MiB avant décodage complet ; aucune régression sur les PDF de
calibration existants.

### P2-431 — Démo : appels sortants vers le fournisseur LLM (code)

Quatre points restés ouverts après #767 :

1. `_postJson` (`llm_client.dart`) charge toute la réponse en mémoire sans plafond : borner la
   taille lue et refuser au-delà.
2. Comportement du `http.Client` par défaut sur une redirection : vérifier par test qu'aucun
   en-tête de clé (`authorization`, `x-api-key`, `x-goog-api-key`) ne suit une redirection vers un
   autre hôte ; à défaut, désactiver le suivi des redirections pour ces appels.
3. `LlmSettings.fromEnvironment` construit des définitions sans la validation de
   `LlmDefinition.fromJson` (schéma http/https, identifiant dans l'URL), et `LlmSettingsStore.load`
   n'intercepte que `FormatException`. Faire passer les deux chemins par la même validation.

4. Refuser les plages link-local et de métadonnées (169.254.0.0/16, fe80::/10) pour une
   adresse saisie, y compris écrite autrement (IPv4 abrégée, décimale, IPv6 qui contient une
   IPv4) ; message de refus explicite. Décidé par le mainteneur le 7 décembre (défense en
   profondeur, utile si la démo tourne un jour sur une machine virtuelle).

Fini quand : un test par point (MockClient, clés factices `sk-FACTICE-0000`, aucun réseau).

### P2-432 — Redact : rapport des jetons non restaurés et ajout recouvrant un secret (code)

1. `restauration.dart:146-160` et `ecluse.dart:1038-1046` calculent le rapport des jetons non
   restaurés sur le texte **déjà restauré**. Une sortie du modèle `[[NOM_1]_3]` produit un
   `JetonNonRestaure` dont le `type` contient la valeur réelle, ce qui contredit l'invariant écrit
   en `restauration.dart:5-8`. Calculer le rapport sur les segments avant restauration.
   Test : `[[NOM_1]_3]` avec une table `{[NOM_1]: 'Nom Factice'}` ne produit aucun `type` contenant
   `Nom Factice`.
2. `apercu.dart:328-346` : un ajout manuel non secret qui recouvre entièrement une détection
   `secret` la remplace. Le secret reste masqué vers le LLM mais il est restauré localement alors
   que `restoreSecrets` vaut `false`. Refuser cet ajout (même refus explicite que pour un ajout de
   type `secret`).

### P2-433 — Démo et sas : durcissements des serveurs locaux (code)

Aucun de ces points n'est atteignable par une page d'une autre origine ; ils alignent les deux
serveurs et ferment des voies pour un processus local.

1. `server.dart:100` accepte une requête sans en-tête `Host` : la refuser, comme `sas_server.dart`.
2. `sas_server.dart:163` lit le corps par `readAsString()` sans plafond : lecture bornée en flux,
   comme `_readJsonObject`.
3. `index.html` est servi sans `X-Frame-Options: DENY` ni CSP (`frame-ancestors 'none'`, et
   `script-src` si les gestionnaires en ligne sont retirés) : défense en profondeur contre une
   future régression d'échappement.
4. `server.dart:151-153` renvoie le chemin absolu du dossier web dans une erreur 500 : message
   générique.
5. `_readJsonObject` (`server.dart:124-130`) accumule le corps dans une `List<int>` extensible :
   `BytesBuilder`.
6. `LlmSettingsStore.save` écrit un `<fichier>.tmp` au nom prévisible : nom temporaire aléatoire
   ou création exclusive.

Hors de cette tâche, décidé par le mainteneur le 7 décembre : le secret partagé par lancement
entre le mod `ecluse-sas` et le serveur sas n'est pas fait maintenant. Les deux serveurs supposent
un seul utilisateur par poste ; le secret est un préalable à tout déploiement sur un poste partagé
ou un serveur de bureau à distance (`LIMITES.md` § 6).

### P2-434 — Ingest : messages de refus sans texte d'exception (code)

Les messages de refus interpolent l'exception de bibliothèque (`docx_extractor.dart:32,78` ;
`odt_extractor.dart:42,78,120`), contrairement à la règle de `ingest_file.dart:20-21`. Message
fixe par cas, et test : une exception dont le texte contient une valeur factice ne la fait pas
apparaître dans le refus.

### P2-435 — Mesure : détecteurs sur entrée hostile et exceptions non interceptées (mesure)

Unités reportées par le critique final de l'audit, à mesurer sans rien corriger :

1. Coût des quelque 130 expressions régulières des détecteurs (`name_detector.dart`,
   `adresse_detector.dart`, `identifiant_*`), appliquées en synchrone à des textes de 2 MiB (démo)
   ou non plafonnés (sas) : chercher une croissance superlinéaire, motif par motif.
2. Exceptions non interceptées des routes `api/process`, `api/apercu`, `api/apercu/risque` :
   `shelf_io` écrit `toString` et la pile sur stderr. Vérifier qu'aucune exception levée par un
   détecteur (notamment `int.parse` sur des fragments, `identifiant_ocr_detector.dart:197-204`,
   `identifiant_detector.dart:133`, `adresse_detector.dart:1462,1546`) ne cite de texte en clair.

Rapport : motifs à risque avec mesure, exceptions possibles avec leur message ; tickets `code` à
créer par le mainteneur.

### P2-436 — Démo : modèles cloud d'Ollama affichés « local » (code)

Constat (essai de la molette, 7 décembre) : le caractère « local » d'un modèle est déduit de
l'adresse seule (`isLoopback`, `llm_catalogue.dart`). Or Ollama sert aussi des modèles « cloud »
(nom en `:cloud` ou `-cloud`, par exemple `gpt-oss:120b-cloud`) par la même adresse locale
`http://localhost:11434/v1` : l'inférence se fait alors sur les serveurs d'Ollama. La molette
afficherait le point vert et « le texte masqué ne quitte pas cette machine », ce qui est faux.

À faire : test d'abord (définition Ollama sur `localhost` avec un modèle `…:cloud` et un modèle
`…-cloud` : `local` doit être faux ; un modèle ordinaire reste local). Puis : un modèle dont le
nom désigne un modèle cloud n'est jamais `local`, quelle que soit l'adresse ; la page l'affiche
comme fournisseur distant. Documenter dans le README de la démo et `LIMITES.md` que « local »
repose sur l'adresse et le nom du modèle, et qu'un serveur local peut relayer ailleurs ;
recommander de désactiver les fonctions cloud d'Ollama pour une démo. Fini quand : les tests
ci-dessus passent ; aucun changement pour les autres familles.

### P2-437 — Établissements absents de la liste de mots-clés : mesure (mesure)

Constat (essai de la molette, 7 décembre, exemple « Compte rendu de réunion de coordination
(RCP/HAD) » de la démo) : « Lieu : Antenne HAD Nantes Nord » part en clair ; le compteur annonce
0 établissement et le rapport de risque ne retient que « Nantes ». Ni « HAD » ni « Antenne » ne
figurent dans `etablissementKeywords` ; `LIMITES.md` § 5.1 dit déjà que la liste ne connaît que
ce qu'elle contient, sans ce cas.

À faire, sans rien corriger : inventaire des types de structures du soin et du médico-social
absents de la liste (par exemple HAD, antenne, pôle, plateforme, SAVS, SAMSAH, CMP, CMPP, CAMSP,
USLD), avec pour chacun le risque de faux positif d'un mot courant ; phrases synthétiques
(graine fixe) et mesure, chemin `Ecluse.redact`, de la part laissée en clair. Rapport : tableau
par type, témoins sans établissement, et proposition chiffrée de tâche `code` (une seule tâche
de détection à la fois, décision 69).

### P2-438 à P2-440 — redécoupage de P2-427 (décision 77 ; numéros corrigés, décision 78)

Une règle par PR. Chaque tâche part de `main` et reprend, en tests, les cas qui concernent sa règle
dans la branche `claude/P2-427-patronymes-en-clair` (fichiers `packages/ecluse_redact/test/patronymes_*`,
tests seulement, jamais le code) et dans les cinq rapports de la sonde sur #769. Règle d'or : aucune
sortie moins masquée que `main`, sur ces entrées et sur la garde de couverture. Leçons déjà acquises
(à respecter d'emblée) : ne jamais prolonger un nom au-delà d'un type de voie (liste
`AdresseDetector.typesDeVoie`, y compris les abréviations d'une ou deux lettres devant un nombre),
d'une commune, d'un établissement, d'un sigle de structure ou d'un mot d'usage ; ne pas retirer un
masquage de `main`, même fortuit (« DE x » après « PIERRE DE … ») ; un patronyme reconnu doit rester
retenu pour ses mentions suivantes.
- P2-438 (énumérations) — Fini quand : famille `enum_patronymes` du corpus étendu à 0 en clair ;
  sigles de structure et mots d'usage jamais avalés ; garde 0 moins masqué ; --comparer sans dégradé.
- P2-439 (sigle) — Fini quand : « Mme Claire MAS » masqué ; « Mme Claire DE MAS … Mme De Mas »,
  établissements derrière un prénom, « la MAS Les Tilleuls » comme `main` ou mieux.
- P2-440 (particule) — Fini quand : première ET seconde mention masquées, quelle que soit la place
  du prénom (« LE GALL Claire … GALL rappelle ») ; aucune régression sur les 638 entrées publiées par
  la sonde sur #769.
La prolongation du prénom composé sans trait d'union n'est pas reprise (LIMITES.md).

### P2-441 — Export AIPD aligné sur les rubriques CNIL (code)

Mise en œuvre de `agent/specs/P2-420.md` : fichiers prévus et « Fini quand » = § 7 de la spec, points
1 à 8, avec les arbitrages de la décision 80 :
- pas de millésime « (2018) » dans le rendu tant que le mainteneur n'a pas relu la couverture du PDF ;
- libellés courts des cases gardés comme « libellés de repérage », sans aucune description de case ;
- quatrième bloc titré « Compléments à la charge du responsable » (titre propre à Écluse) ;
- « appels » partout, avec « une entrée du journal = un appel » en légende ;
- mention de la décision 73 dans `mentionsAudit` (version de `toJson` incrémentée) ;
- `toTexte()` gardé court et aligné ;
- texte type au conditionnel sur ce que fait le sas ;
- limites en fin de document, mentions d'honnêteté en tête, sans répétition par rubrique.

### P2-442 — Sas : contrôle d'hôte contournable par `X-Forwarded-Host` (code)

Constat de la sonde sur #784 (8 décembre, cas 11 et 12, fuite ancienne) : le sas contrôle
`request.requestedUri.host`, que `dart:io` construit à partir de `X-Forwarded-Host` quand cet en-tête
est présent. Une page de « DNS rebinding » (même origine une fois rebindée) peut poser cet en-tête
sans requête CORS préalable, passer le contrôle, et obtenir de `POST /v1/restore` les valeurs en
clair d'une session dont elle connaît l'identifiant. La démo lit l'en-tête `Host` brut et refuse (403).

À faire : le sas lit l'en-tête `Host` brut (comme la démo) et ignore `X-Forwarded-Host`,
`Forwarded` et `X-Forwarded-*` pour toute décision ; refus explicite (403, motif fixe) si `Host`
est absent ou n'est pas une boucle locale avec le port attendu. Test d'abord (requête réelle sur
127.0.0.1 avec `Host: evil.example` et `X-Forwarded-Host: 127.0.0.1`, rouge sur `main`).
Fichiers prévus : `packages/ecluse_demo/lib/src/sas_server.dart` et ses tests.
Fini quand : les cas 11 et 12 du rapport de la sonde refusés (403) ; un appel légitime inchangé ;
aucune valeur ni identifiant de session dans la réponse d'erreur ; `LIMITES.md` mis à jour si la
limite y figurait.

### P2-443 — Bilan des phases 2 et 3 et découpage (spec)

Le mainteneur veut que l'agent A poursuive le développement des phases de `ROADMAP.md`
(8 décembre). Plusieurs puces 🟡 ont peut-être avancé sans que la feuille de route suive (par
exemple « régions non calculées » alors que `GeoHierarchy.regionOfDep` existe ; échelle de dates
« non branchée dans le pipeline »). Avant d'écrire du code, faire le point sur pièces.

À faire, dans `agent/specs/P2-443.md`, sans aucune ligne de code de production :
1. Pour chaque puce 🟡 et ⚪ des phases 2 et 3 : état réel sur `main` (fichiers, tests, API
   publique, branchement dans `Ecluse.redact` ou non), avec le chemin des fichiers lus.
2. Ce qui manque pour la passer au vert, découpé en tâches d'une seule brique chacune
   (type, fichiers prévus, critère « fini quand », mesure avant/après si détection).
3. Classer chaque tâche : **faisable par A** (Dart pur, sans dépendance nouvelle, hors
   `name_detector.dart` et hors périmètre de C) ou **avis du mainteneur requis** (dépendance pub ou
   pip, bibliothèque native, nouveau langage — SDK Python, JS/TS —, réseau, image/son, offre
   payante, chantier gelé comme le NER).
4. Proposer un ordre pour les tâches faisables par A, en commençant par ce qui sert un premier
   client (rapport de risque, généralisation sur demande, aperçu).
5. Lister les écarts entre `ROADMAP.md`/`LIMITES.md` et le code (sans les corriger).

Fini quand : la spec couvre toutes les puces non vertes des phases 2 et 3, chaque tâche proposée
a ses fichiers et son critère de fin, et la PR dit ce que le mainteneur doit trancher.

### P2-444 — Rapport de risque sur les exemples médico-sociaux (mesure)

Fiche complète : T1 de `agent/specs/P2-443.md` § 2. Aucune modification de `lib/`.

### P2-445 — Date de naissance généralisée sur demande (code)

Fiche complète : T2 de `agent/specs/P2-443.md` § 2. Question 4 de la spec tranchée par le pilote
(révisable) : `Ecluse.restore` rend la **forme généralisée**, comme `appliquerGeneralisations`.
Ne pas toucher `restauration.dart` (périmètre de l'agent C) : si c'est nécessaire, s'arrêter et le dire.

### P2-446 — Journal des généralisations appliquées (code)

Fiche complète : T3 de `agent/specs/P2-443.md` § 2. P2-441 est déjà fusionnée (#786). N'incrémenter
le schéma du journal qu'une fois (le routage P2-327 reste gelé).

### P2-447 — Population d'une région (code)

Fiche complète : T4 de `agent/specs/P2-443.md` § 2.

### P2-448 — Palier « région » (code)

Fiche complète : T5 de `agent/specs/P2-443.md` § 2. La « grande zone » reste hors tâche.

### P2-449 — Sas : `Host` multiple refusé (code)

Constat de la sonde sur #788 (cas 28) : `Host: evil.example` puis `Host: 127.0.0.1:<port>` obtient
200 et les valeurs en clair de `/v1/restore`, sur `main` avant et après P2-442 ; dans l'ordre inverse,
403. La documentation de `_hoteBoucleLocale` affirme le contraire. Un navigateur n'envoie pas deux
`Host`, mais le sas doit refuser explicitement (règle 4). À faire : test rouge d'abord (requête brute
sur socket avec deux `Host`, dans les deux ordres), puis refus 403 à motif fixe de toute requête
portant plus d'un `Host`, ou un `Host` contenant une virgule. Fichiers prévus :
`packages/ecluse_demo/lib/src/sas_server.dart` et ses tests. Fini quand : les deux ordres refusés,
appels légitimes inchangés (`127.0.0.1:port`, `localhost:port`, `[::1]:port`), aucune valeur ni
identifiant de session dans la réponse d'erreur, documentation de `_hoteBoucleLocale` exacte.

### P2-450 — Civilité abrégée absorbée par une adresse ou un établissement (code)

Proposition de l'agent B (compte rendu sur #777), confirmée par la sonde (3e passage, « fuite
ancienne ») : `12 rue du M. Paul MAS` → `[ADRESSE_1]. Paul MAS`, `Clinique M. Paul MAS` →
`[ETABLISSEMENT_1]. Paul MAS`, identiques sur `main`. Une seule règle (décision 77) : quand une
adresse ou un établissement s'arrête sur une civilité abrégée suivie d'un prénom, le nom derrière est
masqué (ou l'empan s'arrête avant la civilité), sans rien démasquer ailleurs. Fichiers prévus :
`packages/ecluse_redact/lib/src/heuristics/{adresse_detector,etablissement_detector}.dart` et tests.
Fini quand : la famille reconstruite par la sonde n'a plus de nom en clair ; garde de couverture à 0
document moins masqué ; filet sur l'empan complet (leçon #769, #777).

### P2-451 — Coût quadratique de `casse.dart` (code)

Mesure P2-435 (agent C, compte rendu sur #797) : `casse.dart:123` recopie tout le reste du texte à
chaque titre à capitale. Test chronométré déterministe d'abord (« Mme et » répété, 64 à 512 Kio :
le temps doit croître linéairement), puis `matchAsPrefix(text, m.end)` ou équivalent. Fichiers
prévus : `packages/ecluse_redact/lib/src/heuristics/casse.dart` et ses tests. Fini quand : sortie de
`Ecluse.redact` identique octet pour octet (garde de couverture : 0 document changé), croissance
linéaire mesurée avant/après.

### P2-452 — Coût du sigle porté comme patronyme (code)

Mesure P2-435 : « Mme Claire MAS » répété, `NameDetector` 8,3 s à 512 Kio, 32 s à 1 Mio, depuis P2-439.
Même méthode que P2-451 (test chronométré d'abord, lignes 1894, 976, 1968 de `name_detector.dart`).
Fini quand : linéaire, sortie identique (garde de couverture : 0 changé). Agent B, après P2-440.

### P2-453 — `RangeError` sur `\r` avant un code postal (code)

Mesure P2-435 : `"\r75001\nParis"` lève `RangeError` (`adresse_detector.dart:1154`). Le message ne
contient que des longueurs. Test rouge d'abord sur `\r`, U+2028, U+2029, U+0085, `\f`, `\v` en tête
et après un code postal ; correction de la borne. Fichiers prévus : `adresse_detector.dart` et tests
(une seule ligne de borne : coordination avec P2-450 de B, qui n'est pas commencée). Fini quand : aucune
exception sur le balayage des fins de ligne, garde de couverture à 0 document moins masqué.

### P2-454 — Sigles d'établissements absents (code)

Mesure P2-437 (agent C, compte rendu sur #797) : 36 types absents, 432 phrases sur 432 en clair,
commune comprise. Une seule règle (décision 77) : les 19 sigles sans sens courant ; les mots courants
(Antenne, Pôle, Service) et les homonymes (PMI, CMS, GEM, MDPH) sont hors tâche. Témoins d'emploi
générique (« le SSR », « un CMP »). Fichiers prévus : `etablissement_detector.dart` et tests. Fini
quand : 228/228 phrases des 19 sigles masquées, budget de faux positifs tenu, garde de couverture
sans document moins masqué. Agent B, après P2-450.

### P2-455 — PDF : contournements du plafond (code)

Sonde sur #797 (cas H08, H21 à H23, L10, L16), aucun n'étant une régression de P2-430 :
`/Contents [4 0 R 4 0 R …]` concatène 40 fois un flux compté une fois (2,7 Go) ; `CCITTFaxDecode`
passe par `default: return data.length` alors que `pdf_cos` décode jusqu'à `/Rows` (jusqu'à 3,9 Go,
ou allocation de 8 Gio) ; une page LZW de 28,9 Kio bruts est refusée (seuil effectif 8 Kio) ; des
XObjects déclarés mais non dessinés sont comptés pour chaque page. Test d'abord (fixtures de la sonde
reconstruites), puis : compter les octets effectivement concaténés, estimer CCITT par `/Columns` ×
`/Rows` (ou refuser CCITT dans un flux de contenu), relever le seuil LZW avec une estimation bornée,
ne compter que les ressources utilisées. Fichiers prévus : `packages/ecluse_ingest/lib/src/pdf*` et
tests. Fini quand : les six cas de la sonde sous le plafond annoncé ou refusés avec motif, les PDF
légitimes de la sonde lus, garde de couverture à 0.

### P2-456 — Mot capitalisé derrière un patronyme à particule (code)

Proposition de l'agent B (compte rendu sur #793) : « Claire LE FORT Dupont » laisse « Dupont » en clair,
sur `main` comme sur la tête. Une règle (décision 77), additive (leçon de #793 : ne jamais retirer un
masquage de `main`). Fichiers prévus : `name_detector.dart` et tests. Fini quand : 0 en clair sur la
famille, garde de couverture à 0 document moins masqué, coût ≤ 2 × `main` à 64 Kio.

### P2-457 — Patronyme homonyme d'un lieu ou d'un service après particule (code)

Proposition de l'agent B : « DES ROSIERS Julien », « DU VAL Sophie » en clair sur `main`. Une règle,
additive. Témoins : « Résidence DES ROSIERS », « EHPAD DU VAL ». Fichiers prévus : `name_detector.dart`
et tests. Fini quand : masqués quand un prénom suit, témoins inchangés, garde à 0 moins masqué.

### P2-458 — Commune et code postal sans voie (code)

Constat de l'agent A (compte rendu sur #795) : « né le … à Dole (39100), Marcel Dupré » laisse
« Dole (39100) » en clair sur `main`. Une règle : une commune du référentiel immédiatement suivie de son
code postal (entre parenthèses ou non) est masquée comme lieu, même sans voie. Témoins : code postal
seul dans un tableau de chiffres, commune seule. Fichiers prévus : `adresse_detector.dart` (ou le
détecteur de lieu existant) et tests. Fini quand : famille masquée, témoins inchangés, garde à 0.

### P2-459 — Boucle sans fin du prédicteur TIFF dans `/ToUnicode` (code)

Sonde sur #803 (2e passage), cas P1 : un prédicteur TIFF porté par un flux `/ToUnicode` fait boucler la
lecture sans fin, sur `main` avant et après P2-455. Test rouge d'abord, déterministe, avec délai borné
(le test échoue par dépassement, jamais en bloquant la CI) ; puis appliquer à `/ToUnicode` les mêmes
bornes et la même liste de paramètres acceptés que pour les flux de contenu. Fichiers prévus :
`packages/ecluse_ingest/lib/src/pdf*` et tests. Fini quand : P1 refusé avec motif en moins d'une
seconde, PDF légitimes des rapports de la sonde inchangés, garde de couverture à 0.

### P2-460 — Motif de refus exact pour un paramètre de filtre non pris en charge (code)

Sonde sur #803 : les paramètres non bornables sont refusés sous `plafond_taille`, ce qui est inexact.
Ajouter un motif fixe dédié (par exemple `filtre_non_pris_en_charge`), sans valeur ni nom de
paramètre lu dans le fichier, et le documenter dans `LIMITES.md`. Fichiers prévus : idem P2-459.
Fini quand : les 11 prédicteurs hors norme et les autres paramètres refusés portent le nouveau motif.

### P2-461 — Coût du contrôle des jetons de date (code)

Sonde sur #795 (3e passage) : `_occurrencesRestaurables` appelle `Ecluse.restore` une fois par jeton,
sur tout le texte. À 1 000 dates sur 1 Mio : 74 s (proposer), 49 s (appliquer). Test chronométré
déterministe d'abord (10, 100, 1 000 dates), puis un seul parcours de restauration qui compte toutes
les occurrences de tous les jetons de date, sans modifier `restauration.dart`. Fichiers prévus :
`packages/ecluse_redact/lib/src/generalisation*` et tests. Fini quand : croissance linéaire, le
balayage des 6 632 formes de la sonde donne le même résultat qu'avant.

### P2-462 — Sigles d'établissement : fuites anciennes (code)

Sonde sur #813 : un sigle de P2-454 entre guillemets français avec espaces insécables, suivi d'une
espace insécable, ou placé derrière un mot capitalisé (« Au », « Le », « Rendez-vous ») laisse le lieu
en clair. Une règle, additive (leçon de #793). Fichiers prévus : `etablissement_detector.dart` et
tests. Fini quand : familles de la sonde masquées, garde à 0 moins masqué, coût ≤ 2 × `main`.

### P2-463 — Sigles d'établissement : faux positifs (code)

Sonde sur #813 : 30 faux positifs nouveaux (qualificatif ou jour capitalisé après le sigle absorbé
comme lieu). Réduire sans démasquer quoi que ce soit que `main` masquait avant P2-454 (comparer à
`main` avant #813 et après). Fichiers prévus : `etablissement_detector.dart` et tests. Fini quand :
faux positifs de la sonde résorbés ou justifiés un par un, garde à 0 moins masqué.

### P2-464 — PDF : cache /ToUnicode borné par octets (code)

Sonde sur #808 (2e passage, C4096) : après 4 096 tables distinctes, une table partagée de 26 Mio est
redécodée à chaque page ; un PDF valide lu en 3,0 s sur la base est refusé en `plafond_duree`. Cas peu
réaliste mais refus d'un fichier valide. Borner le cache par octets décodés (plafond déjà connu) plutôt
que par nombre d'entrées, ou garder en priorité les tables partagées. Fichiers prévus :
`packages/ecluse_ingest/lib/src/pdf*` et tests. Fini quand : C4096 lu, H22 et P1 toujours corrigés,
mémoire de pointe sous le plafond.

### P2-465 et P2-466 — PDF : P1 dans les polices et hors de la marche mesurée (code)

Fiches complètes : `claude/fiches-proposees-agent-c-2026-12-09.md` dans les notes du mainteneur,
recopiées ici dans leur partie normative. P2-465 : faire passer `/FontFile`, `/FontFile2`,
`/FontFile3` et `/CIDToGIDMap` (polices descendantes comprises) par `decodeBounded`, mêmes filtres,
motifs, plafonds et cache que `/ToUnicode` ; H12 à H15 refusés avec motif en moins d'une seconde ; une
police légitime donne le même texte que sur `main` ; un flux de police partagé par 199 pages coûte au
plus 2 × `main`. P2-466 : étendre la mesure aux motifs de pavage et aux `/CharProcs` Type3 ; au-delà
de 8 niveaux de formulaires imbriqués, **refus avec un motif fixe** (décision du mainteneur), le motif
`imbrication_excessive`, documenté dans `LIMITES.md` ; H05b, H07, H09, H11 refusés en moins d'une
seconde ; un témoin à 8 niveaux lu comme sur `main`. Tests à délai borné, jamais bloquants pour la CI.
Fichiers prévus : `packages/ecluse_ingest/lib/src/pdf*`, tests, `LIMITES.md`. Un seul agent, l'une
après l'autre.

### P2-467 — Faux positifs du mot ajouté derrière un patronyme à particule (code)

Fiche S1 de la sonde. Le mot n'est pas ajouté s'il est une étiquette de formulaire (liste fermée :
Adresse, Tél, Téléphone, Courriel, Mail, Date, Né, Née, Nir, Rpps, Finess, Adeli, Ipp, Service, Lit,
Chambre), un mot d'usage ou une commune du référentiel, quelle que soit sa taille. L'entité du nom ne
change pas (additivité de P2-440). Fichiers prévus : `name_detector.dart` et tests. Fini quand : les
témoins masqués à tort par la sonde sur #814 sont en clair ; les gains de P2-456 restent masqués ;
toute famille de témoins sous 10 % de faux positifs nouveaux et aucune étiquette suivie de sa donnée
masquée par la règle ; garde à 0 moins masqué ; coût ≤ 2 × `main` à 64 Kio. Compromis accepté : un
patronyme homonyme d'une commune (« Claire LE FORT Lure ») redevient lisible.

### P2-468 — Corpus de la garde pour le mot derrière un patronyme à particule (code, `bench/`)

Fiche S2 de la sonde. Générateur à graine 42 de phrases « Prénom + NOM À PARTICULE + mot » : moitié
patronymes inventés, moitié témoins par famille (étiquettes suivies d'une donnée calculée, mots
d'usage, jours et mois, communes, établissements, sigles), même ligne, ligne suivante, ponctuation ;
déclaré dans la liste des jeux de la garde. Aucun fichier de `packages/*/lib/`. Fini quand : la garde
entre 4f4b09d et e5557cd voit les gains de P2-456 ; un compte de faux positifs par famille ; tests du
générateur verts ; génération déterministe. À faire avant P2-467.

### P2-469 — Balayage des formes tolérées du jeton de date versionné (code, tests)

Fiche 1 de l'agent A. Un test déterministe dans `packages/ecluse_redact/test/` compare, forme par forme,
la décision du contrôle de `appliquerGeneralisationsDates` à ce que `Ecluse.restore` fait de la forme.
Fini quand : jeu généré sans hasard, test vert sur `main` en moins de 10 s, aucune valeur dans les
messages. Aucune modification de `lib/`.

### P2-470 — Dates sans indice de naissance restées en clair (mesure)

Fiche 2 de l'agent A. Script dans `bench/`, rien dans `lib/`. Fini quand : taux chiffré, avec
intervalle de confiance, de dates plausibles laissées en clair par type de contexte, chemin
`Ecluse.redact` ; le compte rendu dit si le comportement est déjà tranché par une décision (lire
`DECISIONS.md` et `LIMITES.md`) et propose sinon une fiche de correction qui commence par un cas de
corpus.

### P2-471 — Fonctions du médico-social dans le rapport de risque (code)

Constat P2-444 : sur les trois exemples médico-sociaux de la démo, le rapport de risque rend « aucun
quasi-identifiant ». Arbitrage du mainteneur (9 décembre) : une liste fermée de fonctions du
médico-social et la mention d'une mesure de protection sont signalées par le rapport comme indices
identifiants, **sans calcul de rareté** (aucune donnée d'effectifs). Le rapport dit explicitement que
ces indices ne sont pas chiffrés. Aucune valeur tirée du texte dans le rapport (type d'indice seulement).
Fichiers prévus : `packages/ecluse_reid/lib/` (extraction des quasi-identifiants et rapport) et tests ;
`LIMITES.md` si la formulation du rapport change. Fini quand : les trois exemples de P2-444 rendent au
moins un indice chacun ; témoins sans fonction inchangés ; le texte envoyé au LLM (`Ecluse.redact`) est
identique octet pour octet (garde de couverture : 0 document changé) ; mesure P2-444 rejouée avant/après.

### P2-472 — `ROADMAP.md` aligné sur le code (code, documentation)

Arbitrages du mainteneur sur la spec P2-443 (9 décembre) : une puce passe au vert quand son critère écrit
est rempli, la limite restante étant documentée dans la puce ; corriger les écarts E1 à E10, dont la
promesse « aucun recoupement possible » entre dossiers (les jetons `[NOM_1]` se répètent d'un dossier à
l'autre) ; NISS/AVS/Steuer-ID en bas de liste ; routage on-device/cloud, transcription vocale et autres
langages gelés ; populations de Paris, Lyon, Marseille et Mayotte plus tard. Fichiers prévus :
`ROADMAP.md` seulement. Fini quand : chaque écart E1 à E10 est corrigé ou explicitement laissé avec sa
raison, aucune promesse au-delà de ce que le code fait.

### P2-473 — Colonne « Date » nue d'un tableau (documentation)

Arbitrage du mainteneur (9 décembre) : une colonne intitulée seulement « Date » reste en clair, comme
les autres dates d'événements (P2-07 n° 7). `LIMITES.md` le dit, avec la limite : dans une petite
structure, une date d'entrée ou de rendez-vous peut aider à ré-identifier une personne. Une option de
masquage des dates d'événements ne sera ajoutée que si un client la demande. Fichiers prévus :
`LIMITES.md` seulement. Fini quand : le paragraphe existe, cite la mesure P2-470 (100 % en clair,
chemin `Ecluse.redact`, texte brut) et ne promet rien de plus.

### P2-474 — Date de naissance implicite « date + âge » (code)

Mesure P2-470 : « Le 14/03/1958, 68 ans », « 68 ans (14/03/1958) » et formes voisines laissent la date
en clair dans 75 % des cas (IC95 % 69,5 à 79,3), alors que « Âgée de N ans (D) » est masqué. Le
mainteneur relève la priorité de ce cas (9 décembre) : il révise le choix de périmètre P2-34
(`LIMITES.md` § 5.2.5). Une règle : une date complète est masquée comme date de naissance quand un âge
en années, dans la même phrase et à au plus 40 caractères, est cohérent avec elle (écart d'au plus un an
avec l'âge calculé à la date de référence, injectée, jamais `DateTime.now`). Additive par construction
(aucun masquage de `main` retiré). Témoins : dates d'événements suivies d'une durée (« depuis 3 ans »),
âge sans date, date avec un âge incohérent. Fichiers prévus : le détecteur de dates de naissance de
`ecluse_redact` et tests ; `LIMITES.md` § 5.2.5. Fini quand : mesure P2-470 rejouée (naissance implicite
sous 10 % en clair), autres types inchangés, budget de faux positifs < 10 % par famille, garde à 0 moins
masqué, coût ≤ 2 × `main` à 64 Kio.

### P2-475 — Date de référence passée à `Ecluse.redact` (code)

Question de l'agent C sur #832 : P2-474 n'est active que si une date de référence est injectée dans le
détecteur ; `Ecluse.redact` n'a pas de paramètre pour la recevoir. Décision du pilote (91) : ajouter un
paramètre optionnel `dateDeReference` à `Ecluse.redact` (et au `Dossier`), transmis au détecteur de dates
de naissance ; sans lui, comportement inchangé. Le cœur n'appelle jamais `DateTime.now` (règle 6) : la
démo et le sas fournissent la date du jour à leur frontière. Fichiers prévus : `ecluse_redact/lib/src/ecluse.dart`,
`dossier.dart` si nécessaire, la démo et le sas (un appel chacun), tests. Fini quand : mesure P2-470 rejouée
par la démo (naissance implicite sous 10 % en clair), sortie de `Ecluse.redact` sans paramètre identique
octet pour octet à `main`, garde à 0 moins masqué.

### P2-476 à P2-480 — Mesures proposées par l'agent A (mesure)

Scripts dans `bench/` seulement, aucun fichier de `packages/*/lib/`, graine fixe, chemin mesuré écrit,
intervalles de confiance, aucune correction (une fiche de correction peut être proposée dans le compte
rendu). Détail de chaque mesure dans le compte rendu de l'agent A sur #829 et #831 :
- P2-476 : rappel et faux signalements des indices médico-sociaux, liste des fonctions courantes manquantes ;
- P2-477 : fonction de la liste absorbée dans le jeton de nom, part des documents concernés ;
- P2-478 : établissements nommés sans sigle laissés en clair, par type de structure (foyer, MAS, IME, ESAT,
  clinique, résidence), un cas de corpus par type ;
- P2-479 : colonne « Date » nue par le chemin tableau d'`ecluse_ingest`, comparée au texte brut ;
- P2-480 : T6 de la spec P2-443 (documents à plusieurs personnes « non évaluables »).

### P2-481 à P2-485 — Suites des mesures et des sondes (décision 92)

Chaque tâche commence par le corpus ou les témoins qui montrent le défaut (cas de corpus), garde de couverture
à 0 document moins masqué, budget de faux positifs < 10 % par famille (décision 88).
- P2-481 (`packages/ecluse_reid/lib/src/indices_medico_social.dart`, tests) : corpus P2-476 ; fini quand les faux
  signalements tombent sous 20 % des gabarits, rappel de la liste 60/60 gardé, texte envoyé au LLM inchangé.
  N'ajoute aucune fonction à la liste fermée (décision 89) : la liste des fonctions manquantes va au mainteneur.
- P2-482 (`etablissement_detector.dart`, après fusion de #824, #826 et #828) : corpus P2-478 (210 + 60 fuites) ;
  faux positifs mesurés d'abord sur « le foyer fiscal », « la résidence principale », « la clinique vétérinaire »,
  « une maison d'accueil » ; listes dédoublonnées.
- P2-483 (`name_detector.dart`, après fusion de #826) : corpus P2-477 (21 textes) ; le nom reste masqué.
- P2-484 (`packages/ecluse_ingest`, PDF) : témoins de la sonde de #834 ; refus explicite gardé au-delà de 8 vrais
  niveaux de formulaires ; aucune perte silencieuse.
- P2-485 (`bench/`, générateur et scoreur, déclaration dans `garde_couverture.sh`) : fini quand la garde entre
  la base et l'ancienne tête de #828 voit les témoins de la sonde en « moins masqués ».

### P2-486 et P2-487 — Propositions de B (décision 93)

- P2-486 (`bench/garde_couverture.sh`, `bench/comparaison_couverture.py`, tests) : une option imprime la liste
  complète des identifiants par jeu (jamais le texte) ; fini quand elle est testée et que la sortie par défaut
  est inchangée.
- P2-487 (`etablissement_detector.dart`, tests, après fusion de #824) : insécable admise après tout mot-clé
  d'établissement SEULEMENT hors voie ; fini quand Q1 à Q10 de la sonde de #824 restent à l'état de `main`,
  « Foyer⍽Les Tilleuls » est masqué, garde à 0 moins masqué, coût ≤ 2 × `main` à 64 Kio.

### P2-488 et P2-489 (décision 94)

- P2-488 (démo, sas, `LIMITES.md`, tests ; peut se faire en reprise de #846) : la date de référence n'est
  transmise à `Ecluse.redact` que si l'utilisateur coche l'option ; par défaut, sortie identique à `main`.
  Fini quand : option visible et testée, désactivée par défaut, ligne de `LIMITES.md` qui dit ce qui reste en
  clair sans l'option (mesure P2-470), activation par défaut renvoyée au jour où chaque famille de la sonde
  passe sous 10 % de faux positifs.
- P2-489 (`name_detector.dart`, tests, après fusion de #826) : cas de corpus d'abord ; fini quand un nom à
  particule multiple n'est plus coupé derrière une civilité ou un libellé, garde à 0 moins masqué.

### P2-490 — Régénérer `bench/ETAT.md` (mesure, déléguée par le pilote)

La fiche demande expressément la modification de `bench/ETAT.md` (seul fichier prévu, avec la ligne de
statut). Rejouer `bash bench/etat.sh` en entier sur `main`, puis `python3 bench/controle_etat.py` : chaque
écart est reporté dans `ETAT.md` avec, dans la PR, la PR fusionnée qui l'explique (ou « origine non
trouvée »). Fini quand `controle_etat.py` contre le nouveau `ETAT.md` donne 0 écart, et qu'aucun autre
fichier n'est modifié.

### P2-491 et P2-492 (décision 95)

- P2-491 (doc ; `LIMITES.md` seul) : pour chaque fusion citée, ce qui reste en clair, mesuré et sourcé (PR, mesure),
  en phrases courtes ; option « date + âge » désactivée par défaut et ce qu'elle laisse en clair ; aucun chiffre
  sans sa mesure. Fini quand chaque ajout cite sa PR ou sa mesure et qu'aucune promesse n'excède `LIMITES.md`.
- P2-492 (mesure ; scripts hors `lib/`, rapport dans la PR) : messages d'exception, `toString`, sorties console,
  journal d'audit, réponses HTTP de la démo et du sas ; aucune valeur tirée d'un texte ne doit y apparaître.
  Fini quand chaque voie est listée avec son verdict et une fiche de correction proposée pour chaque fuite.

### P2-493 à P2-500 — Réserve de tâches (décision 96, règle « minimum d'arrêt » du mainteneur)

Toutes : témoins synthétiques uniquement, graine fixe, chemin mesuré écrit (`Ecluse.redact`, démo, sas).
- P2-493, P2-497 (doc, `LIMITES.md` seul) : fini quand la limite est décrite avec sa mesure ou sa PR, sans promesse.
- P2-494, P2-495 (mesure, `bench/` seul) : fini quand les chiffres sont dans la PR avec intervalles de confiance et
  une liste de fiches proposées, aucune correction.
- P2-496 (doc, `ROADMAP.md` seul) : fini quand chaque statut changé cite sa PR.
- P2-498 (code, `packages/ecluse_ingest`, tests) : tests rouges sur les témoins de la sonde de #845 d'abord ;
  fini quand tout PDF refusé sur `main` le reste, que les nouveaux refus ont un motif, et que le coût reste
  ≤ 2 × `main` ; aucun PDF lu en entier sur `main` ne devient refusé sauf s'il contient une Type3 qui cite une
  ressource (écart à lister).
- P2-499 (mesure) : fini quand chaque cas trouvé a un témoin reproductible (fichier généré, graine) et une fiche.
- P2-500 (mesure, scripts hors du mod) : fini quand chaque voie est listée avec son verdict.

### P2-501 à P2-508 — Suites des audits P2-499 (PDF) et P2-500 (mod `ecluse-sas`) (décision 97)

Priorité : fuite > déni de service > reste. Chaque correction commence par les témoins de l'audit (rouges),
n'AJOUTE que des refus ou du masquage, et garde le comportement de `main` partout ailleurs.
- P2-501 à P2-503 (`packages/ecluse_ingest`, tests ; témoins `tool/sonde_p2_499.dart`) : fini quand chaque témoin
  est refusé avec un motif en moins de 1 s, qu'aucun PDF lu en entier sur `main` ne devient refusé (écarts
  listés sinon) et que le coût reste ≤ 2 × `main`.
- P2-504 à P2-507 (`integrations/claude-code/ecluse-sas`, ses tests ; sonde `agent/specs/P2-500/`) : fini quand la
  voie correspondante de la sonde P2-500 passe de « fuite » à « saine », sans réseau nouveau.
- P2-508 (doc) : fini quand le README ne promet rien que la sonde dément.

### P2-509 à P2-511 — Propositions de l'agent A (décision 98)

- P2-509 (`date_naissance_detector.dart`, tests) : fini quand les deux gabarits passent à 0 % en clair avec
  l'option, sans faux positif nouveau au-delà de 10 % par famille (corpus de P2-494), et que la sortie sans
  l'option reste identique à `main` octet pour octet.
- P2-510 et P2-511 (`name_detector.dart`, tests) : règle qui retire du masquage, donc additive par construction
  sur le résultat final hors des mots visés (décision 94) ; fini quand le corpus de P2-495 descend sous 10 % pour
  la famille visée, sans aucun caractère d'une donnée personnelle démasqué (test d'invariant sur tous les
  témoins des sondes de #826).

### P2-512 à P2-515 — Réserve des agents A et B (décision 99)

- P2-512 (agent B ; `name_detector.dart` ou le détecteur d'établissement qui produit l'entité, tests) : les
  mots visés sortent du masquage seulement quand aucun nom propre ne les suit ou ne les précède dans la même
  entité ; critère INSEE (un mot prénom ou patronyme INSEE n'est jamais démasqué) ; fini quand les témoins
  « clinique dentaire », « clinique privée », « Samedi Soir », « Pâques », « Noël » (au moins 10 par famille,
  synthétiques) ne sont plus masqués, et qu'un test d'invariant montre qu'aucun caractère d'une donnée
  personnelle masqué sur `main` ne passe en clair (témoins des sondes de #862, #826 et #824).
- P2-513 (agent A, mesure) : fichiers prévus `agent/specs/P2-513.md` et la PR, aucune correction ; fini quand
  chaque famille de masquage hors annotation est classée (voulu et documenté, ou défaut) avec son chemin
  (moteur seul ou `Ecluse.redact`), et l'écart de catégorie est décomposé par type attendu / obtenu.
- P2-514 (agent A, mesure) : un script dans `bench/` (aucune modification de `lib/`, aucune dépendance) ; au
  moins 50 textes synthétiques de 3 paragraphes ou plus, graine explicite ; fini quand le nombre de caractères
  de données personnelles en clair après `Ecluse.redact` est rapporté par catégorie, avec les identifiants des
  documents concernés (jamais le texte).
- P2-515 (agent A, doc) : `docs/premier-client.md` (nouveau fichier) ; deux pages au plus, aucune promesse
  au-delà de `LIMITES.md`, chaque affirmation renvoie à sa section de `LIMITES.md` ou à une ligne de
  `bench/ETAT.md` ; aucun nom de prospect ni d'établissement.

### P2-516 à P2-518 — Réserve de l'agent C (décision 100)

- P2-516 (`ecluse_ingest`, PDF Type3, tests) : fini quand le PDF de la sonde de #859 (Type3 de 20 000 procédures, 5 000 formulaires) respecte le critère de coût de la décision 100, mesuré par compteur d'opérations déterministe, et que le glyphe de 30 Mo reste refusé avant décodage.
- P2-517 (`ecluse_ingest`, espaces de couleur ICC, tests) : fini quand un profil ICC sain de 1 à 4 Mo, cité par une ou plusieurs pages, respecte le critère de coût de la décision 100 ; pièges de la sonde de #872 toujours refusés avec motif.
- P2-518 (`ecluse_ingest`, tests) : test qui montre la perte d'abord (texte dans un groupe de masque souple, dans un motif de remplissage) ; fini quand ce texte est extrait, ou le document refusé avec un motif, jamais perdu en silence.

### P2-519 à P2-522 — Réserve de l'agent B (décision 101)

- P2-519 (`bench/generate_*` nouveau, déclaration dans `bench/garde_couverture.sh`, test) : fini quand la garde rejouée entre `main` et la tête de #854 avant fusion (247c421 contre son parent sur main) voit des documents « plus masqués », et que la garde entre `main` et `main` reste à 0 écart.
- P2-520 (`name_detector.dart`, tests) : fini quand « Nom : VAN DER BERG », « NOM : DE LA TOUR », « Patient : VAN DEN BROECK » (au moins 20 témoins synthétiques) sont masqués en entier, faux positifs sous 10 % par famille (étiquettes suivies de mots d'usage en capitales), garde à 0 document moins masqué.
- P2-521 (`adresse_detector.dart`, tests) : fini quand « 12 rue de la clinique Pasteur », « 3 avenue de l'hôpital Nord » (au moins 20 témoins) sont masqués comme adresse, garde à 0 document moins masqué.
- P2-522 (`etablissement_detector.dart`, tests) : AVANT inscription de tout mot démasqué, vérification contre les fichiers INSEE (`patronymes_effectifs.tsv.gz`, `first_names_effectifs.tsv.gz`) : un mot présent reste masqué. Fini quand le jeton à tort passe sous 10 % sur `temoin_sans_nom`, que « au foyer après la sortie » garde « après la sortie » en clair, et qu'un test d'invariant montre qu'aucun caractère masqué sur `main` dans une phrase contenant une donnée personnelle ne passe en clair.

### P2-523 à P2-527 — Réserve de l'agent A (décision 102)

- P2-523 (fichier de la règle « date + âge » modifié par #874, ses tests, un corpus de témoins dans `bench/`) : AVANT de resserrer, mesurer le rappel sur des noms réels en tête de ligne qui sont aussi des communes ou des mots d'usage ; tout mot présent dans les fichiers INSEE (`patronymes_effectifs.tsv.gz`, `first_names_effectifs.tsv.gz`) reste traité comme un nom possible. Fini quand chaque famille de témoins de la sonde de #874 passe sous 10 % de faux positifs (graine explicite), que `naissance_implicite` (P2-494) reste à 0 % en clair, que la sortie sans l'option reste identique à `main` octet pour octet, et que la garde de couverture montre 0 document moins masqué.
- P2-524 (`packages/ecluse_reid/lib/src/pathologie_extraction.dart`, test) : fini quand « catégorie juste » passe de 384/397 à 397/397 sur le corpus indices, aucune autre catégorie ne bouge, et la garde ne montre aucun jeton changé sur `Ecluse.redact`.
- P2-525 et P2-526 (`agent/specs/<id>.md`, scripts dans `bench/` si besoin) : mesures sans correction ; tableau par famille (prénom + nom, nom seul, capitales, composé, particule ; gabarits d'âge) avec le chemin `Ecluse.redact`, avec et sans l'option, classé fuite ancienne ou nouvelle.
- P2-527 (`bench/mesure_textes_longs.py`, son test) : fini quand au moins 25 % des noms apparaissent sans civilité ni contexte d'état civil, et que le décompte par catégorie montre l'écart ou prouve sur au moins trois graines qu'il reste nul.

### P2-528 à P2-530 — Réserves des agents B et C (décision 103)

- P2-528 (agent B ; `name_detector.dart`, tests) : vérification INSEE faite par le pilote le 11 décembre. Peuvent sortir de la prolongation : PORTABLE, CODE, PROFESSION, SECU, FAX, MOBILE, ABSENCE, SEANCE, RELEVE, CMU, AAH (absents des deux fichiers). Restent masqués, car patronymes INSEE : DOMICILE, PRISE, MAISON, CRECHE, PAIX, ROSA, MOTTE, COSTA, FONTAINE, ROCHE, BERG. Fini quand les familles « étiquettes derrière une particule » et « sigles » de la sonde de #868 (4e passage) passent sous 10 %, et que l'union additive de #868 garantit toujours qu'aucun caractère masqué sur `main` ne passe en clair (test de propriété de #868 rejoué).
- P2-529 (agent C ; `packages/ecluse_ingest/lib/src/pdf/pdf_graphics_source.dart`, test) : fini quand le témoin est refusé avec un motif en moins de 1 s, qu'un `/OutputIntents` sain est lu à l'identique de `main`, et que le coût tient le critère de la décision 100.
- P2-530 (agent C ; `pdf_graphics_source.dart`, test) : fini quand le témoin est refusé `type3_ressource_citee`, et qu'une Type3 sans citation choisie par `gs` est lue comme sur `main`.

### P2-531 et P2-532 — Fuites mesurées par P2-525 et P2-526 (décision 104)

- P2-531 (agent B ; `name_detector.dart`, tests) : fini quand les quatre familles de P2-525 (nom courant, capitales, composé, particule) passent sous 10 % en clair (graine 42), que les 39 documents à particule masquent le nom, que les familles de faux positifs mesurées par #892 ne gagnent aucun masquage au-delà de 10 % par famille, et que la garde de couverture montre 0 document moins masqué.
- P2-532 (agent A ; `date_naissance_detector.dart`, règle par défaut « Âgée de N ans (D) », tests) : fini quand l'âge en lettres de 0 à 99 est lu comme un âge, que les durées en lettres (« garantie dix ans ») ne sont pas masquées à plus de 10 %, que la sortie sans l'option reste identique à `main` hors ces gabarits, et que la garde montre 0 document moins masqué.

### P2-533 à P2-535 — Réserves des agents A et C (décision 106)

- P2-533 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne, pour chaque famille de témoins des sondes des PR citées (mots d'usage, jours et mois, communes, établissements, sigles, étiquettes de formulaire, objets), le taux de mots masqués sur `main` sans donnée personnelle, avec la PR responsable, graine explicite, chemin `Ecluse.redact`.
- P2-534 (agent A ; `LIMITES.md`) : fini quand chaque refus motivé de PDF sain et chaque sur-masquage accepté depuis le 10 décembre a une ligne (forme, exemple synthétique, PR, décision), sans promesse nouvelle ni nom de prospect.
- P2-535 (agent C ; `pdf_graphics_source.dart`, test) : fini quand un glyphe Type3 sain choisi par `gs` de 16 à 30 Mo respecte le critère de la décision 100, mesuré par compteur déterministe, et que les pièges de #896 restent refusés.

### P2-536 à P2-538 — Réserve de l'agent B (décision 107)

- P2-536 et P2-537 (`etablissement_detector.dart`, tests) : règles qui ajoutent du masquage ; fini quand les phrases citées masquent le nom d'établissement entier (au moins 20 témoins synthétiques par forme), que `temoin_sans_nom` ne gagne pas de faux positif au-delà de 10 %, et que la garde de couverture montre 0 document moins masqué.
- P2-538 (`agent/specs/P2-538.md`, script dans `bench/`, aucune modification de `lib/`) : fini quand le nombre de caractères de nom en clair est rapporté par forme (type + mot du récit + nom, type + « avec » + nom, minuscules et casse normale), graine explicite, chemin `Ecluse.redact`.

### P2-539 à P2-547 — Réserves des agents A, B et C (décision 108)

- P2-539 (agent A ; script dans `bench/`, tests, puis renvois dans `LIMITES.md` B5 à B7) : fini quand un tableau donne pour chacune des trois familles le taux de mots masqués sans donnée personnelle sur `main`, graine 42, chemin `Ecluse.redact`, avec et sans l'option `dateDeReference`, avec la PR responsable, et que B5 à B7 renvoient à ces chiffres.
- P2-540 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne, par type et sigle, le nombre moyen de mots du récit absorbés derrière l'empan `etablissement`, et la part de phrases touchées, graine explicite, chemin `Ecluse.redact`.
- P2-541 (agent A ; `bench/etat.sh`, `bench/etat_attendu.py`, test ; `ETAT.md` régénéré par le pilote) : fini quand `etat.sh` imprime une ligne par famille du corpus de P2-533 et que `controle_etat.py` est conforme après régénération.
- P2-542 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne, par type en capitales, le taux de faux positifs sur des témoins sans nom (au moins 20 par type) et le taux de noms masqués, avec et sans l'extension, graine explicite.
- P2-543 (agent B ; `agent/specs/P2-543.md`, script dans `bench/`, aucune modification de `lib/`) : fini quand la fuite (caractères de nom en clair) et le budget de faux positifs (« avec Lundi », mots d'usage capitalisés après « avec ») sont rapportés par forme, avec la part de noms présents dans les référentiels, graine explicite, chemin `Ecluse.redact`.
- P2-544 (agent B ; `etablissement_detector.dart` ou `minuscules_recapitalise_detector.dart`, tests) : règle qui ajoute du masquage ; fini quand au moins 20 témoins par forme masquent le nom d'établissement entier, que `temoin_sans_nom` ne gagne pas de faux positif au-delà de 10 % et que la garde de couverture montre 0 document moins masqué.
- P2-545 (agent B ; `name_detector.dart`, tests) : règle qui ajoute du masquage, au niveau du résultat final ; fini quand la fuite mesurée par P2-543 passe sous 10 % en casse normale, qu'aucune famille de témoins de P2-543 ne dépasse 10 % de faux positif nouveau, et que la garde montre 0 document moins masqué.
- P2-546 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand les trois témoins de la sonde de #907 sont refusés avec un motif en moins de 1 s (compteur déterministe), qu'un PDF sain à plusieurs flux de page et à motif de pavage est lu comme sur `main`, et que le coût tient le critère de la décision 100.
- P2-547 (agent C ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne le temps et la mémoire de lecture de chaque PDF sain synthétique (au moins 30, graine explicite) sur `main` avant P2-502 et sur `main` à jour, et liste ceux qui dépassent le critère de la décision 100 ou passent en refus motivé.

### P2-548 à P2-551 — Réserve de l'agent A (décision 109)

- P2-548 (script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne, par PR fusionnée depuis la dernière régénération d'`ETAT.md`, la valeur des lignes du flou (entités prédites, `nom`, rappel), arbre parent contre fusion, chemin `Ecluse.redact`, graine 42.
- P2-549 (script dans `bench/`, aucune modification de `lib/`) : fini quand, pour chaque gabarit de P2-540 et pour des phrases avec un nom d'établissement synthétique, un tableau donne les caractères de nom restés en clair et les mots du récit épargnés si l'empan s'arrêtait à N mots (N = 1 à 4), graine explicite.
- P2-550 (script dans `bench/`, aucune modification de `lib/`) : fini quand, pour ÉCOLE, COLLÈGE, INSTITUT, CRÈCHE, CENTRE, HÔPITAL et LYCÉE en casse normale, au moins 20 témoins sans nom et 20 avec nom par type sont mesurés sur `Ecluse.redact`, graine explicite, comparés aux chiffres de P2-542.
- P2-551 (`LIMITES.md`) : fini quand les sections concernées renvoient aux chiffres de P2-540 à P2-542 (forme, exemple synthétique, PR), sans promesse nouvelle ni nom de prospect.

### P2-552 à P2-555 — Réserves des agents B et C (décision 110)

- Précision pour P2-545 : la fuite est « nom de famille entier visible » dans la sortie d'`Ecluse.redact` (définition de P2-543) ; le seuil de 10 % porte sur cette mesure, en casse normale.
- P2-552 (agent B ; `bench/generate_corpus_type_seul_voisin.py` et son test) : fini quand un test vérifie que chaque nom présenté comme absent l'est des fichiers de patronymes et de prénoms du dépôt, et que la fuite par forme de P2-538 est redonnée ventilée présent/absent, graine explicite, chemin `Ecluse.redact`.
- P2-553 (agent B ; `agent/specs/P2-553.md`, script dans `bench/`, aucune modification de `lib/`) : fini quand la fuite (nom entier visible) et le budget de faux positifs (jours et mois, mots d'usage capitalisés, témoin sans nom) sont rapportés par introducteur, avec la part des noms au référentiel, graine explicite.
- P2-554 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand le témoin de la sonde de #910 (formulaire exécuté de nombreuses fois) est refusé avec motif en moins de 1 s (compteur déterministe), qu'un formulaire sain exécuté plusieurs fois est lu comme sur `main`, et que le coût tient le critère de la décision 100.
- P2-555 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand le témoin Type3 de la sonde de #910 est refusé avec motif en moins de 1 s sans dépasser la mémoire de `main` sur un PDF sain, qu'une Type3 saine est lue comme sur `main`, et que les pièges de #896 restent refusés.

### P2-556 à P2-558 — Réserves des agents A et B (décision 111)

- P2-556 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand, pour chaque type de P2-550 et chaque article (« à l'hôpital », « au lycée », « à la crèche », « à l'école », « au foyer », « au centre »), au moins 20 témoins avec nom synthétique de 1 à 4 mots sont mesurés sur `Ecluse.redact`, graine 42, avec un tableau des caractères de nom en clair comparé à P2-550.
- P2-557 (agent B ; `etablissement_detector.dart`, tests) : règle qui ajoute du masquage ; fini quand au moins 20 témoins par type de P2-556 masquent le nom entier, que `temoin_sans_nom` ne gagne pas plus de 10 % de faux positifs, et que la garde de couverture montre 0 document moins masqué.
- P2-558 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau forme × (faux positifs, vrais noms gagnés) est donné sur `Ecluse.redact`, graine 42, sans rien corriger.

### P2-559 à P2-563 — Réserves des agents A, B et C (décision 112)

- P2-559 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau libellé × séparateur donne le taux de faux positifs de la règle de #902 sur `Ecluse.redact`, graine 42, avec au moins 20 témoins par libellé.
- P2-560 (agent A ; script dans `bench/`) : fini quand le tableau de P2-556 est rejoué avec l'apostrophe typographique et une seconde graine, et que tout écart est expliqué.
- P2-561 (agent B ; `name_detector.dart`, tests) : règle qui ajoute du masquage, union au niveau du résultat final ; fini quand au moins 20 témoins par forme masquent le nom entier, que les faux positifs mesurés par P2-559 n'augmentent pas de plus de 10 points par libellé, et que la garde de couverture montre 0 document moins masqué.
- P2-562 (agent C ; `agent/specs/P2-562.md`, aucune ligne de code de production) : fini quand la spec décrit les états qui forcent une ré-exécution (Tf, Tz, Tm, cm, couleurs, `gs`, `w`, motif, masque souple, plus de 1 024 glyphes), le compteur proposé, les cas « 20 tailles » et « formulaire 900 k × 30 », et l'effet attendu sur les 34 PDF sains de P2-547.
- P2-563 (agent C ; `bench/generate_pdfs_sains.py` et son test) : fini quand au moins 10 PDF sains à polices incorporées synthétiques sont mesurés par `cout_pdf_sains.sh` entre `main` avant P2-459 et `main` à jour, écarts listés.

### P2-564 à P2-567 — Réserves des agents A et C (décision 113)

- P2-554 est abandonnée : son témoin (formulaire exécuté de nombreuses fois) est repris par P2-564.
- P2-564 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand le compteur de la spec P2-562 est en place, que les cas « 20 tailles » et « formulaire 900 k × 30 » sont refusés avec motif en moins de 1 s, que les PDF sains refusés par #932 (familles F4 et C2 de sa sonde) sont relus comme sur `main` d'avant #932, et que les 34 + 12 PDF sains de P2-547 et P2-563 tiennent le critère de la décision 100.
- P2-565 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand les 7 témoins de la sonde de #921 sont refusés avec motif en moins de 1 s (compteur déterministe) et que les PDF sains de P2-547 et P2-563 sont lus comme sur `main`.
- P2-566 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne le taux de mots masqués sans donnée personnelle par famille de la sonde de #929 (2e passage), en minuscules et en capitales, sur `Ecluse.redact`, graine 42.
- P2-567 (agent A ; `LIMITES.md`) : fini quand chaque sur-masquage accepté de #929 et chaque refus motivé de #932 et #921 a une ligne (forme, exemple synthétique, PR, décision), sans promesse nouvelle ni nom de prospect.

### P2-545 — Critère révisé par le mainteneur (décision 114)

- Le seuil de faux positifs de P2-545 sur les mots courants avec majuscule après « avec » ou après un mot du récit est levé (principe 0). Fini quand : la fuite « nom entier visible » de P2-543 passe sous 10 % en casse normale ; les jours et mois et le témoin sans nom restent sous 10 % de faux positif nouveau ; la règle est additive au niveau du résultat final (test de propriété : aucun caractère masqué sur `main` en clair) ; la garde de couverture montre 0 document moins masqué ; `LIMITES.md` décrit le sur-masquage accepté (forme, exemple synthétique, PR, décision 114).

### P2-568 à P2-572 — Réserves des agents A, B et C (décision 115)

- P2-568 (agent B ; `name_detector.dart`, tests) : règle qui ajoute du masquage, union au niveau du résultat final ; fini quand au moins 20 témoins par étiquette masquent le nom en minuscules et en capitales, que les familles de témoins de #946 ne gagnent pas plus de 10 points de faux positifs, et que la garde de couverture montre 0 document moins masqué.
- P2-569 (agent B ; `etablissement_detector.dart`, tests) : règle qui ajoute du masquage ; fini quand au moins 20 témoins par forme masquent le nom entier, que les mots d'usage hors liste ne sont pas aggravés (tableau 2 de #946 comme référence), qu'aucun nom de personne voisin masqué sur `main` ne passe en clair (leçon de #929), et que la garde montre 0 document moins masqué.
- P2-570 (agent A ; script dans `bench/`) : fini quand le tableau 2 de #946 est rejoué avec `Dossier(regle: inclusion)` et un texte à trois établissements, écarts expliqués.
- P2-571 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne les µs par lexème exécuté pour chaque famille, sur au moins 5 tailles, graine explicite.
- P2-572 (agent C ; `pdf_graphics_source.dart`, tests) : fini quand E11 (`/F2 0 Tf`) et E12 (`<> Tj`) sont lus comme sur `main`, que les pièges de #921 restent refusés en moins de 1 s, et que le coût tient la décision 100.

### P2-573 — Réserve de l'agent A (décision 116)

- P2-573 (agent A ; `LIMITES.md`) : fini quand chaque famille sur-masquée relevée par les sondes de #945 et de #924 a une ligne (forme, exemple synthétique, taux de la sonde, PR, décision), sans promesse nouvelle ni nom de prospect.

### P2-574 à P2-576 — Réserves des agents A, B et C (décision 117)

- P2-574 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand les 16 témoins « Type3 en tracés » et S26 de la sonde de #943 sont lus comme sur `main` d'avant #943, que les cas refusés par #943 (B13a à B14b, « 20 tailles », 900 k × 30) restent refusés en moins de 1 s, et que le coût tient la décision 100 ; P2-571 (mesure du coût par lexème) peut servir d'étalon.
- P2-575 (agent B ; `name_detector.dart`, tests) : règle qui ajoute du masquage, union au niveau du résultat final ; fini quand au moins 20 témoins de listes masquent le dernier nom, que les jours et mois et le témoin sans nom restent sous 10 % de faux positif nouveau, et que la garde de couverture montre 0 document moins masqué.
- P2-576 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne le taux de faux positif par type (7 types) et par famille de mots en minuscules (jours, verbes, adverbes), graine explicite, chemin `Ecluse.redact`.

### P2-577 — Réserve de l'agent A (décision 118)

- P2-577 (agent A ; `LIMITES.md`) : fini quand chaque famille sur-masquée relevée par les sondes de #949 et de #956 a une ligne (forme, exemple synthétique, taux de la sonde, PR, décision), sans promesse nouvelle ni nom de prospect.

### P2-578 à P2-583 — Réserves des agents A et C (décision 119)

- P2-578 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne la mémoire de pointe par remplissage ou trait exécuté, sur au moins 5 tailles, graine explicite, avec un poids proposé qui borne la pointe sous 300 Mo.
- P2-579 (agent C ; `pdf_graphics_source.dart`, `pdf_executed_tokens.dart`, tests) : fini quand 50 `<0001> Tj` après `0 Tz` sous un motif de chaîne 5 × 8 sont lus comme sur `main` d'avant #921, que `1 Tz` et `-100 Tz` restent refusés en moins de 1 s, et que le coût tient la décision 100.
- P2-580 (agent C ; `pdf_executed_tokens.dart`, tests) : fini quand le témoin `motif_Tj_un_900000` de `bench/mesure_cout_par_lexeme.py` est refusé avec motif ou lu en moins de 1 s (graine 42), et que les 46 PDF sains de P2-547 et P2-563 sont lus comme sur `main`.
- P2-581 (agent A ; `LIMITES.md`) : fini quand une ligne donne forme, exemple synthétique, taux de #959 par type, PR et décision, sans promesse nouvelle ni nom de prospect.
- P2-582 et P2-583 (agent A ; scripts dans `bench/`, aucune modification de `lib/`) : fini quand chaque tableau est donné avec graine explicite, temps, mémoire et motif de refus.

### P2-584 à P2-587 — Réserves des agents A, B et C (décision 120)

- P2-584 (agent B ; script dans `bench/`, aucune modification de `lib/`) : fini quand au moins 20 textes où un nom masqué en tête est repris plus loin donnent le taux de reprise en clair, graine explicite, chemin `Ecluse.redact`.
- P2-585 (agent B ; `etablissement_detector.dart`, tests) : règle qui ajoute du masquage ; fini quand au moins 20 témoins masquent le nom entier, que les mots d'usage ne sont pas aggravés, qu'aucun nom de personne voisin masqué sur `main` ne passe en clair, et que la garde montre 0 document moins masqué.
- P2-586 (agent A ; `LIMITES.md`) : fini quand chaque famille sur-masquée des sondes de #953 et #963 a une ligne (forme, exemple synthétique, taux, PR, décision), sans promesse nouvelle ni nom de prospect.
- P2-587 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : règle 4 de CLAUDE.md (refus explicite plutôt qu'échec silencieux). Fini quand un texte affiché en taille 0 n'est plus perdu sans trace : soit il est extrait (et donc soumis au masquage), soit le PDF est refusé avec un motif listé dans LIMITES.md ; les PDF sains de P2-547 et P2-563 restent lus comme sur `main`.

### P2-588 — Faux refus du texte rempli par motif (décision 121)

- P2-588 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand les familles S3 et S6 de la sonde de #966 (texte en `Tj` ou `TJ` rempli par un motif dont la cellule affiche du texte) ont au plus 10 % de faux refus, que le témoin 900 000 lexèmes de P2-580 et les pièges de #921, #957 et #965 restent refusés en moins de 1 s, que les chaînes longues dans la cellule sont refusées avec motif ou lues sous le budget de la décision 100, et que les PDF sains de P2-547 et P2-563 gardent leur verdict de `main`. Décision 118 : en cas de conflit, garder les refus prime.

### P2-589 à P2-591 — Réserves des agents A et C (décision 122)

- P2-589 (agent C ; `packages/ecluse_ingest/lib/src/pdf/pdf_executed_tokens.dart` ou `pdf_graphics_source.dart`, tests, ligne de `LIMITES.md` pour le motif) : fini quand le témoin de 10 000 000 de codes de `bench/mesure_affichages_repetes.py` (graine 42) est refusé avec motif en moins de 1 s ou lu sous 300 Mo ; les documents de 1 000 000 de codes ou moins restent lus comme sur `main` ; les 46 PDF sains de P2-547 et P2-563 gardent leur verdict ; coût conforme à la décision 100.
- P2-590 (agent C ; `pdf_executed_tokens.dart`, tests) : fini quand les formulaires de 100 000 lexèmes × 10 dessins et de 300 000 × 3 de `bench/mesure_formulaires_traces.py` sont lus ; les témoins hostiles de #943, #957 et #965 restent refusés avec motif en moins de 1 s ; mémoire de pointe sous 300 Mo. Décision 118 : en cas de conflit, garder les refus prime.
- P2-591 (agent A ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne verdict, temps, mémoire et motif de refus pour 30 000 000 et 100 000 000 de codes en `Tj` littéral, `Tj` hexadécimal et `TJ`, graine explicite, chemin `ingestPdf`, `ulimit` noté.

### P2-592 à P2-594 — Réserves des agents A et C (décision 123)

- P2-592 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand S1 (taille 0 puis `q q`, formulaire `Q`) et S2 (couleur, même schéma) de la sonde de #965, et leurs variantes par CharProc Type3 et cellule de motif, sont refusés en moins de 1 s ; R01 à R04 de #965 restent refusés ; les 46 PDF sains de P2-547 et P2-563 gardent leur verdict ; coût conforme à la décision 100.
- P2-593 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : règle 4 de CLAUDE.md. Fini quand un texte affiché en taille 0 dans un formulaire partagé sans /Resources est extrait ou refusé avec le motif `texte_taille_nulle` ; les 46 PDF sains gardent leur verdict.
- P2-594 (agent A ; `LIMITES.md`) : fini quand le motif `texte_taille_nulle` a sa ligne (ce qui est refusé, exemple synthétique, PR #976, décision 123), sans promesse nouvelle ni nom de prospect.

### P2-595 à P2-597 — Réserves des agents A et B (décision 124)

- P2-595 (agent B ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne, pour une graine explicite, la part des prénoms de la liste INSEE déjà versionnée dans `bench/` qu'Écluse ne connaît pas, et le taux en clair de « Prénom inconnu + Nom » sur `Ecluse.redact` (au moins 20 textes par forme : même ligne, début de phrase, après virgule). Aucune donnée réelle de personne ; aucune dépendance nouvelle.
- P2-596 (agent A ; `LIMITES.md`) : fini quand chaque famille sur-masquée des deux passages de la sonde de #973 a une ligne (forme, exemple synthétique, taux, PR, décision 124), sans promesse nouvelle ni nom de prospect.
- P2-597 (agent B ; script dans `bench/`, aucune modification de `lib/`) : fini quand un tableau donne, graine explicite, le taux en clair d'un nom de famille seul sans civilité, par famille (nom rare, nom aussi mot courant, nom aussi commune), et le nombre de faux positifs qu'un masquage « mot capitalisé devant un verbe » coûterait sur le corpus de référence. Rien n'est corrigé : la décision revient au mainteneur (relire d'abord DECISIONS.md et LIMITES.md).

### P2-598 à P2-601 — Réserves des agents A et C (décision 125)

- P2-598 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand la cellule à /ToUnicode expansive de la sonde de #980 est refusée avec motif en moins de 1 s ou lue sous le budget de la décision 100 ; S3 et S6 de #966 restent lus ; 46 PDF sains inchangés.
- P2-599 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : règle 4. Fini quand les deux pertes de la sonde de #983 sont extraites ou refusées avec motif ; 46 PDF sains inchangés.
- P2-600 (agent A ; `LIMITES.md`) : fini quand chaque refus a sa ligne (forme, exemple synthétique, taux mesuré par la sonde, PR, décision 125), sans promesse nouvelle ni nom de prospect.
- P2-601 (agent C ; `packages/ecluse_ingest/test/pdf_reexecutions_test.dart`, et `lib/` seulement si un compteur doit être exposé aux tests) : fini quand le test ne dépend plus de l'heure murale, garde les mêmes PDF hostiles refusés, et passe 10 fois de suite.

### P2-602 — Budget par document PDF (décision 126)

- P2-602 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests, ligne de `LIMITES.md` pour le motif) : fini quand un document multipage hostile construit à partir de la page la plus lente de la sonde de #982 est refusé avec motif avant 2 s au total, que la mémoire de pointe reste sous 300 Mo pour le tracé ouvert redessiné, que les 46 PDF sains de P2-547 et P2-563 et les 26 formulaires du banc gardent leur verdict, et que le coût tient la décision 100.

### P2-603 — Tests de coût sans horloge (décision 127)

- P2-603 (agent C ; `packages/ecluse_ingest/test/`, et `lib/` seulement pour exposer un compteur) : fini quand aucun test d'`ecluse_ingest` ne compare une durée murale à un seuil de 1 s ou moins (les gardes de coût passent par un compteur d'opérations ou une horloge virtuelle), que les mêmes PDF hostiles restent refusés, que la réserve M1 de la sonde de #988 a son test, et que `melos run test` passe 10 fois de suite.

### P2-604 et P2-605 — Réserve de l'agent C (décision 128)

- P2-604 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : règle 4. Fini quand les trois pertes de la sonde de #990 sont extraites ou refusées avec motif ; les 46 PDF sains gardent leur verdict ; aucun refus nouveau sur les familles de témoins de cette sonde au-delà de 10 %.
- P2-605 (agent C ; `packages/ecluse_ingest/`, tests) : fini quand le mutant M1e de la sonde de #993 (exécution anticipée par `PdfInterpreter`) est détecté par un test sans horloge, en plus de M1 ; les mêmes PDF hostiles restent refusés.

### P2-606 à P2-608 — Réserves des agents A et B (décision 129)

- P2-606 (agent B ; script dans `bench/`, aucune modification de `lib/`) : fini quand le taux en clair du second nom est donné par forme (civilité + nom puis « que Nom a… », après « et », après virgule), au moins 20 textes par forme, graine explicite, chemin `Ecluse.redact`.
- P2-607 (agent A ; `LIMITES.md`) : fini quand chaque limite a sa ligne (forme, exemple synthétique, taux, PR, décision 129) et que les renvois périmés citent la PR fusionnée, sans promesse nouvelle ni nom de prospect.
- P2-608 (agent A ; `bench/`, `LIMITES.md`) : fini quand le taux et la liste des mots sont dans `bench/` (graine explicite) et que la ligne EM1 de LIMITES.md est à jour.

### P2-609 à P2-611 — Réserve de l'agent C (décision 131)

Pour les trois : `packages/ecluse_ingest/lib/src/pdf/`, tests sans horloge (compteurs, comme #993). Fini quand les PDF hostiles de la sonde de #999 (2e passage) pour la forme visée sont refusés avec motif en moins de 2 s ou lus sous le budget de la décision 100, que les 46 PDF sains, les 25 formulaires du banc et les 13 documents sains longs gardent leur verdict de `main`, et que le coût tient la décision 100. Décision 118 : en cas de conflit, garder les refus prime.

### P2-612 à P2-614 — Décisions du mainteneur sur les noms (décision 132)

- P2-612 (agent B ; `packages/ecluse_redact/lib/`, `packages/ecluse_reference/` si l'actif doit y être exposé, tests, `bench/`) : fini quand `Ecluse.redact` sans argument masque « Prénom INSEE + Nom » comme avec l'option aujourd'hui (taux de #994 : au plus 1 % en clair sur ses 240 textes, graine 42), que l'appelant peut toujours désactiver l'option, que les paires exclues de P2-150 restent en clair, que la garde de couverture montre 0 document moins masqué et que les faux positifs ajoutés sur les corpus de `etat.sh` sont comptés et listés dans la PR. Aucune dépendance nouvelle. Si la bibliothèque ne peut pas charger l'actif sans l'application (décision P2-151), s'arrêter et ouvrir la PR « bloqué » avec la solution proposée (par exemple une table générée en Dart).
- P2-613 (agent B ; `packages/ecluse_redact/lib/src/heuristics/`, tests, `bench/`) : règle qui AJOUTE du masquage. Fini quand les formes `a_demande` de #997 et `que_nom`, `apres_virgule` de #1004 sont masquées (au plus 5 % en clair, au moins 20 textes par forme, graine 42), que la garde de couverture montre 0 document moins masqué, et que les faux positifs ajoutés sont mesurés avant/après sur les quatre corpus de #997 (attendu : 2,2 à 2,6 % des documents, rôles en début de phrase), listés dans la PR et acceptés au titre du principe 0.
- P2-614 (agent A ; `LIMITES.md`, `README.md`) : fini quand les lignes « prénom absent des listes » et « nom seul sans civilité » donnent les taux après P2-612 et P2-613 et les faux positifs acceptés, sans promesse nouvelle ni nom de prospect.

### P2-615 et P2-616 (décision 133)

- P2-615 (agent B ; `tools/` ou script Dart de génération, `packages/ecluse_reference/lib/src/` (fichier généré), `packages/ecluse_redact/lib/`, tests, `bench/`) : reprend le « Fini quand » de P2-612. En plus : la table générée est égale à l'asset filtré à ≥ 20 (test qui échoue si l'un change sans l'autre) ; le coût de chargement du module et la mémoire sont mesurés et écrits dans la PR ; la désactivation est explicite et documentée ; aucune dépendance nouvelle ; aucun accès disque caché.
- P2-616 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests sans horloge) : fini quand les trois formes de la sonde de #1009 sont refusées avec motif en moins de 2 s ou lues sous le budget de la décision 100, et que les 46 PDF sains, 25 formulaires et 13 documents sains longs gardent leur verdict de `main`.

### P2-617 à P2-619 (décision 134)

- P2-617 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests sans horloge) : fini quand les 6 pages mixtes de la sonde de #1014 (une ombre lourde et des dégradés simples sur la même page) sont lues, que les trois formes de #1009 et les 30 gains de #1014 restent refusés avec motif en moins de 2 s, et que les 46 PDF sains et 25 formulaires gardent leur verdict. Aucun refus actuel ne doit devenir une lecture lente (décision 118).
- P2-618 (agent B ; `packages/ecluse_redact/lib/`, tests, `bench/`) : fini quand les familles de témoins de la sonde de #1016 (mots d'usage, établissements en nom commun, sigles, étiquettes de formulaire, rôles) passent sous 10 % de faux positifs, sans qu'aucun nom inventé masqué sur `main` repasse en clair (garde de couverture : 0 document moins masqué). Un patronyme qui est aussi un nom commun (Boulanger, Marchand…) doit rester masqué quand le contexte le désigne comme une personne ; à défaut, le sur-masquage prime (principe 0).
- P2-619 (agent B ; mêmes fichiers) : fini quand les 48 fuites anciennes de la sonde de #1016 sont masquées ou listées une à une dans LIMITES.md avec leur motif, avec le même budget de faux positifs que P2-618 et 0 document moins masqué.
- P2-614 (agent A) : ajouter aussi à LIMITES.md les faux positifs acceptés de P2-613 et P2-615 (décision 134) et le refus des pages PDF mixtes depuis P2-616.

### P2-620 à P2-624 (décision 135)

- P2-620 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests sans horloge) : fini quand un pavage à cellule vide peint 20 000 fois par page est lu sous le budget de la décision 100 ou refusé avec motif en moins de 2 s, et que les 46 PDF sains, 25 formulaires et les pages mixtes de #1014 gardent leur verdict de `main`.
- P2-621 (agent C ; `packages/ecluse_ingest/test/` seulement) : fini quand chacune des cinq formes a un test sans horloge où l'ombre peinte est la lourde et la page refusée ; aucune ligne de `lib/` (sinon PR « bloqué »).
- P2-622 (agent A ; `bench/ETAT.md` — demandé expressément par cette fiche) : fini quand `controle_etat.py` ne relève plus d'écart sur `main`, et que chaque chiffre changé est expliqué dans la PR (PR d'origine ou « ancien, non expliqué »).
- P2-623 (agent A ; `bench/`, aucune ligne de `lib/`) : fini quand une règle candidate pour PN5 est mesurée sur les quatre corpus de #997 et les familles de témoins de la sonde de #1016 (taux par document et par famille), sans être livrée ; la décision revient au mainteneur.
- P2-624 (agent A ; `bench/`, graine explicite, données synthétiques) : fini quand le générateur reproduit les 6 pages mixtes de #1014 et les trois formes de #1009, et qu'un script rejoue leurs verdicts sur `main`.

### P2-625 à P2-628 (décision 136)

- P2-625 (agent A ; `bench/ner_ouverts/` et `bench/requirements-ner.txt`, aucune ligne de `packages/`) : dépendances pip et modèles prévus par cette fiche, téléchargés seulement par le script de mesure, versions et révisions Hugging Face épinglées, empreinte SHA-256 vérifiée ; aucun appel réseau à l'exécution d'Écluse. Fini quand précision, rappel et F1 des deux modèles et d'`Ecluse.redact` sont publiés sur le même corpus synthétique (graine 42), par type (noms surtout), avec le temps par document et la mémoire, et quand les fuites de noms de `Ecluse.redact` que l'un des modèles rattrape sont comptées. Aucune intégration.
- P2-626 (agent A ; `README.md`, `LIMITES.md`) : fini quand le README dit, sans promesse nouvelle, ce qu'Écluse apporte par rapport à un filtre générique (chaque point renvoie à une mesure ou à une ligne de LIMITES.md), et que la ligne « Type en minuscules après un article… 210 sur 210 » (P2-478) est remplacée par une remesure sur `main` avec `Ecluse.redact`.
- P2-627 (agent A ; `agent/specs/P2-627.md`, aucun code) : fini quand chaque fiche du guide a une ligne « couvert / en partie / non couvert » avec la fonction ou la limite d'Écluse correspondante et la source (page du guide), sans nom de prospect.
- P2-628 (agent C ; `agent/specs/P2-628.md`, aucun code) : fini quand la spec décrit les points de filtrage (entrée et sortie du LLM, avant et après appel d'outil), où vit la table de correspondance, les menaces (injection dans un résultat d'outil, fuite par les arguments) et ce qui reste hors périmètre.

### P2-629 (décision 137)

- P2-629 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests sans horloge) : fini quand les cas S07 et T16 de la sonde de #1027 sont lus, que le pavage à cellule vide de P2-620 et les formes hostiles de #1009, #1014 et #1020 restent refusés avec motif en moins de 2 s, et que les 46 PDF sains et 25 formulaires gardent leur verdict (décision 118 : aucun refus actuel ne devient une lecture lente).

### P2-630 à P2-633 (décision 138)

- P2-630 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests sans horloge) : fini quand les 4 constructions bénignes de la sonde de #1034 sont lues, que S07, T16, le pavage à cellule vide et les formes hostiles connues gardent leur verdict de `main` (refus en moins de 2 s), et que les 46 sains et 25 formulaires sont inchangés. Une cellule de pavage non parcourue par la bibliothèque ne doit pas être pesée, mais aucune cellule parcourue ne doit être oubliée.
- P2-631 (agent A ; `bench/`, aucune ligne de `packages/`) : fini quand le compte est publié sur le corpus de P2-478 (graine 42, `Ecluse.redact`) dans la PR, et la ligne correspondante de LIMITES.md mise à jour.
- P2-632 (agent A ; `bench/`, `bench/COMPARATIF.md`) : fini quand le comparatif est rejoué sur `main` avec la version de Presidio installable par pip, versions notées, chiffres avant/après et écarts expliqués ; aucune publication.
- P2-633 (mainteneur) : relecture humaine.

### P2-634 à P2-644 (décision 139 : ce qu'un premier client verra)

- P2-634 (agent A ; `packages/ecluse_demo/`, tests) : fini quand un script de démo rejouable (graine fixe, texte fictif) enchaîne les six étapes sans réseau ; le LLM est simulé par une réponse qui recopie les jetons ; chaque étape affiche sa mesure de référence et renvoie à sa ligne de LIMITES.md ; la PR liste les faiblesses visibles, chacune proposée comme fiche.
- P2-635 (agent C ; `bench/`, aucune ligne de `packages/`) : fini quand au moins 10 familles de déformations sont générées (graine 42) et que la restauration est classée exacte / signalée / fausse par famille, avec `Ecluse.restore` et `restoreAvecRapport` ; toute restauration fausse silencieuse est listée.
- P2-637 (agent B ; `packages/ecluse_redact/lib/src/apercu.dart`, `packages/ecluse_audit/` si nécessaire, tests) : fini quand un refus laisse une entrée de journal sans valeur ni position exploitable, et qu'un test vérifie qu'aucune valeur ne figure dans le journal.
- P2-638 (agent B ; mêmes fichiers) : fini quand `Apercu` expose la liste des refus (type, nombre) avant envoi et qu'un test montre l'avertissement ; aucune valeur dans le message.
- P2-639 (agent A ; `packages/ecluse_demo/`) : fini quand un humain peut accepter, refuser et ajouter une détection dans la démo, et que l'avertissement s'affiche avant envoi d'une valeur refusée.
- P2-640 (agent A ; `packages/ecluse_audit/`, `bench/` ou `docs` versionnés hors `docs/`) : fini quand l'export s'imprime (Markdown et HTML local), qu'un exemple complet sur scénario fictif est versionné, et que chaque case porte « à valider par le responsable de traitement » quand Écluse ne peut pas la remplir ; aucun nom de prospect.
- P2-641 (agent A ; `packages/ecluse_audit/lib/src/rapport_dpo.dart`, tests) : fini quand la page tient sur un écran, sans jargon (glossaire en bas), avec les cinq rubriques de la fiche, et qu'un test vérifie l'absence de toute valeur détectée.
- P2-643 (agent C ; `agent/specs/P2-643.md`, aucun code) : la spec propose au plus deux options avec leur coût ; le mainteneur tranche avant tout code.
- P2-644 (agent C ; mesure seulement) : fini quand les voies de sortie listées sont auditées et le résultat écrit dans la PR.
- Fuites de détection rares (décision 139, point 6) : agent B seul, une tâche à la fois, seulement pour une fuite mesurée sur au moins 1 % des documents d'un corpus ; P2-619 se termine.

### P2-645 et P2-646 (décision 140)

- P2-645 (agent A ; `LIMITES.md` seulement) : fini quand chacune des 6 formes encore en clair a sa ligne (phrase synthétique type, sortie), et que la famille « rôle + mot capitalisé » est décrite avec son taux mesuré par la sonde de #1037 (6 sur 12 hors patronymes INSEE).
- P2-646 (agent B ; `bench/` seulement, aucune ligne de `packages/`) : fini quand le ou les commits responsables sont nommés avec, pour chacun, le nombre de documents du témoin masqués à tort avant et après ; aucune correction.

### P2-637 (précision) et P2-647 à P2-649 (décision 141)

- P2-637 (agent B) : fichiers autorisés en plus de `apercu.dart` : `packages/ecluse_audit/lib/src/audit_entry.dart`, `audit_chain.dart`, `journal_audit.dart`, `audit_export.dart` et leurs tests. Proposition de #1043 retenue : opération `apercu_refus` (schéma 4), comptes par type sans valeur, position ni longueur ; entrée écrite avant l'application ; bucket séparé `refusApercu` dans l'export. L'agent A ne modifie pas ces quatre fichiers tant que P2-637 n'est pas fusionnée.
- P2-647 (agent A, après P2-639 ; `packages/ecluse_demo/lib/src/sas_server.dart`, tests) : fini quand un test à horloge virtuelle montre qu'une session inactive depuis 60 min n'a plus de table, et qu'une session fermée est vidée tout de suite ; `lastUse` sert enfin.
- P2-648 (agent B ; code de restauration de `ecluse_redact`, tests) : fini quand les familles « separateur » et « crochet_tronque » du banc P2-635 passent à 0 « fausse_laissee » (toutes « signalée »), sans qu'aucune autre famille ne recule ; banc rejoué dans la PR.
- P2-649 (agent C ; `agent/specs/P2-649.md`, aucun code) : au plus deux options avec leur coût ; le pilote tranche.

### P2-650 (décision 142)

- P2-650 (agent A ; `packages/ecluse_demo/`, tests) : fini quand, dans la sortie du fil rouge, « syndrome de Rett » n'est plus en clair dans le texte envoyé, le score de ré-identification est affiché à l'aperçu, un test verrouille les deux, et l'étape 3 cite 11/480 avec sa source.

### P2-651 à P2-653 (décision 143)

- P2-651 (agent B, après P2-637 ; `audit_chain.dart`, `journal_audit.dart`, tests) : fini quand `enregistrerMasquage(moteur: 'ecluse_core 0.1.0 [nir,<NIR à clé calculée>]', …)` lève `ArgumentError` au message fixe, et que les moteurs construits par Écluse restent acceptés.
- P2-652 (agent B ; `packages/ecluse_redact/`, `packages/ecluse_demo/` pour l'activation seulement, tests) : fini quand le banc P2-635 rejoué avec l'option montre 0 « fausse_valeur » pour la famille « autre_dossier », sans recul des autres familles, et que la démo l'active.
- P2-653 (agent A ; `packages/ecluse_demo/lib/src/fil_rouge.dart`, tests) : fini quand un test montre qu'une valeur glissée dans `texte()` ou dans la sortie du fil rouge fait échouer l'autocontrôle.

### P2-654 (décision 144)

- P2-654 (agent B ; `packages/ecluse_redact/`, tests) : fini quand les 12 témoins « texte ressemblant à un jeton » de la sonde de #1053 font un aller-retour sans signal, et que le banc P2-635 ne recule sur aucune famille.

### P2-655 à P2-660 (décision 147)

- P2-655 (agent C ; mesure, rien de versionné hors description de PR) : fini quand chaque voie de sortie du serveur de démo est listée avec le résultat de l'attaque.
- P2-656 (agent C ; `bench/` seulement, aucune dépendance nouvelle sans accord) : fini quand un test sans réseau rejoue le protocole contre un LLM simulé, et qu'une ligne de commande documentée suffit au mainteneur.
- P2-657 (agent C ; `bench/`) : fini quand le tableau des deux modes est dans la PR.
- P2-658 (agent A ; README de la démo) : fini quand le script tient en 5 minutes de lecture à voix haute et cite chaque limite affichée par la démo.
- P2-659 (agent A ; `packages/ecluse_demo/`, tests) : fini quand un jeton abîmé renvoyé par le LLM simulé apparaît dans le rapport DPO comme « non restauré », sans valeur.
- P2-660 (agent B ; `bench/`) : fini quand le tableau famille × corpus × taux est dans la PR ; chaque famille ≥ 1 % devient une proposition de fiche.

### P2-661 à P2-663 (décision 149)

- P2-661 (agent A ; `packages/ecluse_demo/lib/`, tests) : fini quand les attaques 2, 14, 15 et 16 de P2-655 donnent un code d'erreur juste, un message fixe et une console sans texte de l'utilisateur ni pile, testés.
- P2-662 (agent C ; mesure) : fini quand chaque point est listé avec son résultat et une proposition de fiche pour tout écart.
- P2-663 (agent C ; mesure, générateur jetable ou dans `bench/`) : fini quand au moins 200 fichiers malformés par format ont été passés et que toute valeur sortie est listée (identifiant de cas, jamais la valeur).

### P2-664 à P2-666 (décision 150)

- P2-664 (agent A ; `packages/ecluse_demo/lib/`, tests) : fini quand les cas 7, 14 et 17 de P2-662 sont rejoués en test et donnent 403 / 403 / une CSP complète, sans casser la page de démo.
- P2-665 (agent B ; `bench/ETAT.md`) : fini quand `controle_etat.py` ne signale plus d'écart et que la PR explique chaque écart (cause, commit).
- P2-666 (agent C ; mesure, script jetable) : fini quand chaque surface est listée avec son résultat.

### P2-667 à P2-670 (décision 151)

- P2-667 (agent A ; `packages/ecluse_demo/`, tests) : fini quand le téléchargement contient les trois pièces et qu'un test vérifie qu'aucune valeur détectée de la session n'y figure.
- P2-668 (agent A ; page de la démo, README) : fini quand l'encart est affiché avant le premier envoi et testé.
- P2-669 (agent C ; mesure) : fini quand chaque sortie du score est listée avec son résultat.
- P2-670 (agent C ; `packages/ecluse_ingest/`, tests) : fini quand les variantes du constat de P2-663 sont refusées avec un motif fixe, sans valeur, et que les DOCX sains restent lus (garde de couverture et corpus DOCX existants inchangés).

### P2-671 (décision 152)

- P2-671 (agent A ; page de la démo, tests) : fini quand un test (navigateur ou DOM simulé) montre que les deux zones sont vides après envoi et après annulation.

### P2-672 à P2-678 (décision 153)

- P2-672 à P2-676 (agent B, une règle par PR, dans l'ordre de gravité ; `packages/ecluse_core/` ou `packages/ecluse_redact/`, tests) : fini quand la famille visée passe sous 1 % sur son corpus (`bench/inventaire_fuites.py` rejoué avant / après dans la PR), sans recul des autres familles (garde de couverture : 0 document moins masqué) ; faux positifs nouveaux acceptés au titre du principe 0, mais aucun mot existant comme patronyme INSEE n'est démasqué (décision 136). La famille F9 (OCR) reste hors périmètre sur main.
- P2-677 (agent C ; mesure) : fini quand chaque attaque est listée avec son résultat.
- P2-678 (agent C ; mesure) : fini quand chaque voie de sortie des deux paquets est listée.

### P2-679 à P2-683 (décision 154)

- P2-679, P2-680 (agent A ; `packages/ecluse_demo/`, tests) : fini selon les propositions 1 et 2 de #1094 ; aucune valeur, aucun nom de fichier dans le journal ni le dossier.
- P2-681 à P2-683 (agent C ; `packages/ecluse_reference/`, tests) : fini selon les propositions 1 à 3 de #1095, chacune avec un test qui échoue avant la correction.
- La proposition 3 de #1094 (`Sec-Fetch-Site`) n'est pas retenue pour l'instant : la page tierce ne lit rien.

### P2-684 et P2-685 (décision 156)

- P2-684 (agent A ; `packages/ecluse_audit/lib/src/rapport_dpo.dart`, tests) : fini quand la page affiche le compte par type et qu'un test vérifie l'absence de valeur et le cas sans refus.
- P2-685 (agent A ; `packages/ecluse_ingest/lib/src/` pour exposer le motif, `packages/ecluse_demo/lib/src/server.dart`, tests) : fini quand un PDF image, un fichier chiffré, un format inconnu et un fichier trop gros donnent chacun leur motif dans le journal, sans valeur.

### P2-686 à P2-689 (décision 158)

- P2-686 à P2-688 (agent B, une règle par PR) : même « fini quand » que P2-672 à P2-676 (décision 153) ; étendue bornée à la donnée visée, jamais d'extension aux mots ou chiffres voisins (leçon de #1097).
- P2-689 (agent C ; mesure) : fini quand chaque voie de sortie de `ecluse_redact` est listée avec son résultat.

### P2-690 et P2-691 (décision 159)

- P2-690 (agent C ; `packages/ecluse_demo/lib/src/server.dart`, tests ; l'agent A ne touche pas `server.dart` pendant ce temps) : fini quand un test montre 403 pour `cross-site` et 200 pour `same-origin` et sans en-tête.
- P2-691 (agent C ; mesure) : fini quand chaque motif et chaque voie de sortie sont listés avec leur résultat.

### P2-692 à P2-694 (décision 160)

- P2-692 (agent A ; `packages/ecluse_audit/lib/src/rapport_dpo.dart`, tests) : fini quand la rubrique affiche un compte par motif et qu'un test vérifie l'absence de valeur.
- P2-693 (agent A ; `packages/ecluse_ingest/lib/src/` : `motif_refus.dart` et extracteurs, tests) : fini quand chaque cas cité a son motif, testé, sans valeur.
- P2-694 (agent A ; mesure) : fini quand le commit est nommé, avec la valeur avant et après.

### P2-695 (décision 161)

- P2-695 (agent B ; `nom_minuscules_detector.dart`, tests) : fini quand les familles de témoins de la sonde de #1113 repassent sous 10 % de faux positifs nouveaux, sans aucune régression (garde de couverture : 0 document moins masqué) et sans démasquer de patronyme INSEE.

### P2-696 à P2-699 (décision 162)

- P2-696 (agent C ; `packages/ecluse_ingest/lib/src/ingest_file.dart`, tests) : test d'abord, un fichier `note.zorbalet_<NIR fabriqué à clé calculée>` donne un `reason` sans `zorbalet` ni le NIR (échoue sur main). Fini quand ce test passe et que les tests `unsupported_format` existants restent verts.
- P2-697 (agent C ; `packages/ecluse_ingest/lib/src/xml_guards.dart`, tests) : test d'abord, un docx et un odt dont le préfixe XML est un nom inventé donnent un `reason` qui ne contient pas ce nom (échoue sur main). Fini quand les deux passent.
- P2-698 (agent A ; mesure sur `packages/ecluse_demo/`) : fini quand chaque endroit où la page insère un message venant du serveur est listé avec sa méthode d'insertion.
- P2-699 (agent A ; `packages/ecluse_ingest/`, tests) : fini quand un PDF sans page est journalisé avec le motif illisible et que les PDF scannés restent `pdf_image`.

### P2-700 (décision 164)

- P2-700 (agent A ; `packages/ecluse_demo/test/`, un seul fichier de test nouveau) : fini quand le test passe sur main, échoue si l'on remplace dans une copie de `index.html` un `textContent` d'affichage de `data.error` par `innerHTML` (cas démontré dans le test lui-même), et ne dépend ni du réseau ni d'un navigateur.

### P2-701 à P2-705 (décision 165)

- P2-701 (agent B ; `packages/ecluse_redact/lib/src/heuristics/nom_minuscules_detector.dart`, tests) : fini quand la famille « mots d'usage » de la sonde de #1109 repasse sous 10 % de faux positifs nouveaux, garde de couverture à 0 document moins masqué, aucun patronyme INSEE démasqué, et un test « contexte + mot + prénom connu + patronyme » reste masqué en entier.
- P2-702 (agent C ; `packages/ecluse_demo/lib/src/server.dart`, `packages/ecluse_demo/test/sec_fetch_site_test.dart`) : fini quand `same-site` donne 403 sur les deux routes et que `same-origin`, `none` et l'absence d'en-tête donnent 200.
- P2-703 (agent C ; `packages/ecluse_ingest/test/motifs_sans_recopie_test.dart`, test seulement) : fini quand, pour chaque motif atteignable, un fichier portant un marqueur inventé dans le nom, l'extension, les entrées ZIP et le contenu donne un `reason` sans ce marqueur, vert sur main.
- P2-704 (agent A ; `bench/ETAT.md` seulement) : fini quand `python3 bench/controle_etat.py etat.log bench/ETAT.md` sort avec le code 0 ; chaque valeur changée est expliquée dans la PR.
- P2-705 (agent B ; mesure, aucun fichier versionné hors statut) : fini quand la PR donne un chiffre par forme (trois mots, « ep. », nom coordonné), avec le chemin mesuré (Ecluse.redact).

### P2-706 (décision 166)

- P2-706 (agent C ; mesure, aucun fichier versionné hors statut) : fini quand chaque voie de sortie des deux paquets est listée avec son résultat, avec des marqueurs synthétiques plantés, et que chaque constat porte une gravité et, s'il y a lieu, une proposition de tâche avec son « Fini quand ».

### P2-707 à P2-709 (décision 167)

- P2-707 (agent C ; `packages/ecluse_reid/lib/src/generalizer.dart`, `packages/ecluse_reid/lib/src/age_bands.dart`, `packages/ecluse_reid/test/non_fuite_test.dart`) : fini quand `ReidLoop.explain`, `suggest`, `simulateOneStep`, `nextRung` et `parseAgeRange` lèvent un `ArgumentError` sans la valeur pour un âge illisible (texte libre, tranche sans tiret, nombre trop grand), avec et sans profession, et que les résultats sur des quasi-identifiants valides sont inchangés.
- P2-708 (agent C ; `packages/ecluse_reference/lib/src/rarity_source.dart`, `packages/ecluse_reference/lib/src/rare_disease_catalog.dart`, `packages/ecluse_reference/test/format_asset_test.dart`) : fini quand un JSON illisible donne la clé d'asset seule, qu'un code en double donne la clé et le numéro de ligne, et que les deux tests échouent sur main avant la correction.
- P2-709 (agent A ; mesure) : fini quand chaque étape du script de démo est listée avec « conforme » ou l'écart constaté (capture texte, pas d'image), et qu'au plus trois propositions de tâches en découlent.

### P2-710 à P2-713 (décision 169)

- P2-710 (agent A ; `packages/ecluse_demo/web/index.html`, un test de la démo) : fini quand un test échoue si un chiffre de la section des mesures ne se retrouve pas dans `bench/COMPARATIF.md`, et passe.
- P2-711 (agent A ; `packages/ecluse_demo/web/index.html` ou la table de libellés de `packages/ecluse_demo/lib/`, test) : fini quand aucun identifiant de type brut n'est affiché dans le compteur ni dans l'aperçu des 7 exemples (test sur la table de libellés).
- P2-712 (agent A ; `packages/ecluse_demo/README.md`) : fini quand chaque étape du script nomme un exemple qui la montre réellement, vérifié en rejouant la démo sur main.
- P2-713 (agent C ; mesure) : fini quand chaque voie de sortie des deux paquets est listée avec son résultat, avec des marqueurs synthétiques, chaque constat avec une gravité et, s'il y a lieu, une proposition de tâche.

### P2-714 à P2-718 (décision 170)

- P2-714, P2-715, P2-716 (agent B ; `packages/ecluse_redact/lib/src/heuristics/nom_minuscules_detector.dart` et tests) : test d'abord, reprenant les cas de la mesure P2-705 (graine 42, minuscules, casse de phrase et capitales) ; fini quand la forme visée passe sous 1 % de cas avec un mot en clair sur `Ecluse.redact`, garde de couverture à 0 document moins masqué, et aucun mot suivant (verbe, date, numéro) avalé dans le jeton. Ces trois fiches masquent davantage, elles ne démasquent rien.
- P2-717 (agent C ; un fichier de test nouveau par paquet) : fini quand chaque entrée invalide atteignable porte un marqueur inventé et qu'aucun message d'exception ne le contient, vert sur main.
- P2-718 (agent C ; mesure) : fini quand chaque voie de sortie du paquet est listée avec son résultat, avec des marqueurs synthétiques, chaque constat avec une gravité et, s'il y a lieu, une proposition de tâche.

### P2-719 à P2-721 (décision 171)

- P2-719 (agent C ; `packages/ecluse_audit/lib/src/audit_export.dart`, `packages/ecluse_audit/test/audit_export_test.dart`, `LIMITES.md` § 8) : fini quand un test énumère les répartitions de trois codes de 0 à 12 et ne trouve aucun compte masqué dont la valeur se déduit (40 sur 378 aujourd'hui), que `changements_de_moteur` sous le seuil est masqué, et que les exports sans compte masqué restent identiques.
- P2-720 (agent C ; `packages/ecluse_lexique/lib/ecluse_lexique.dart`, son test, son `README.md`) : fini quand chacun des quatre cas donne un motif fixe sans chemin ni contenu, et que le fichier livré donne toujours 511 245 formes.
- P2-721 (agent A ; mesure) : fini quand chaque étape du script est listée « conforme » ou avec l'écart constaté (capture texte), sur les exemples nommés par le script.

### P2-722 (décision 172)

- P2-722 (agent A ; `packages/ecluse_core/README.md`, commentaire de doc de `packages/ecluse_core/lib/ecluse_core.dart`) : fini quand chaque détecteur exporté par le paquet figure dans le tableau, que l'exemple reproduit la sortie réelle d'un appel (rejoué), et qu'aucune ligne de code exécutable n'est modifiée.

### P2-723 et P2-724 (décision 173)

- P2-723 (agent A ; `packages/ecluse_demo/DEROULE.md`, `packages/ecluse_demo/README.md`) : fini quand chaque étape des deux documents nomme un exemple qui la montre réellement (rejoué sur main), que le texte de l'étape 1:45 produit « Un secret a été masqué (1 occurrence) », et que le faux nom « s'engage » est décrit dans les écarts connus. Aucune ligne de code modifiée.
- P2-724 (agent C ; mesure) : fini quand chaque dépendance directe et transitive est listée avec sa version, sa licence et les avis de sécurité trouvés (avec leur source), et que chaque incompatibilité ou avis porte une gravité et, s'il y a lieu, une proposition de tâche. Aucun fichier de dépendances modifié.

### P2-719 : fichier ajouté (décision 174)

- P2-719 : `packages/ecluse_audit/test/rapport_dpo_lisible_test.dart` est ajouté aux fichiers prévus, pour la seule assertion qui figeait le masquage complémentaire (celui qui se déduit).

### P2-725 à P2-727 (décision 175)

- P2-725 (agent C ; `.gitignore`, `pubspec.lock` à la racine) : fini quand `dart pub get --enforce-lockfile` réussit sur un clone neuf et que la CI reste verte. Aucune version n'est changée par rapport à la résolution actuelle.
- P2-726 (agent C ; `bench/requirements.txt`) : fini quand chaque paquet a une version exacte, que deux installations sous la même version de Python donnent la même liste, et que les tests du banc passent.
- P2-727 (agent A ; `LIMITES.md`) : fini quand la fuite est décrite en une entrée (forme, taux mesuré sur `Ecluse.redact`, exemple inventé, raison du report), sans promettre de date de correction.

### P2-728 (décision 176)

- P2-728 (agent A ; `bench/ETAT.md` seulement) : fini quand `python3 bench/controle_etat.py etat.log bench/ETAT.md` sort avec le code 0 et que chaque valeur changée est rattachée à une PR fusionnée ; tout chiffre de fuite qui monte est signalé en tête de la PR.

### P2-729 et P2-730 (décision 177)

- P2-729 (agent C ; mesure) : fini quand chaque voie de sortie de la démo est listée avec son résultat, avec des marqueurs synthétiques plantés dans les textes et les fichiers déposés, chaque constat avec une gravité et, s'il y a lieu, une proposition de tâche.
- P2-730 (agent C ; mesure, graine explicite, aucun réseau hors localhost) : fini quand au moins 500 dépôts générés sont joués, avec pour chacun la durée, le pic mémoire et le motif de refus, et que tout dépôt de plus de 2 s ou de plus de 256 Mio est isolé avec un générateur reproductible et une proposition de tâche.

### P2-731 (décision 178)

- P2-731 (agent A ; `LIMITES.md`) : fini quand la fuite est décrite en une entrée, à côté de celle de P2-727 (forme, taux mesuré sur `Ecluse.redact`, exemple inventé, raison du report), sans promettre de date de correction.

### P2-732 à P2-735 (décision 179)

- P2-732 (agent A ; `packages/ecluse_demo/lib/src/server.dart`, `packages/ecluse_demo/web/index.html`, tests) : fini quand un docx avec un en-tête, un odt avec un en-tête, un docx vide et `bench/pdf/metadonnees_annotation.pdf` donnent chacun leur avertissement dans la réponse et dans la page, qu'un docx simple n'en donne aucun, et qu'aucun contenu du fichier n'est recopié dans l'avertissement.
- P2-733 (agent C ; `packages/ecluse_ingest/lib/src/xml_guards.dart`, tests) : fini quand un docx et un odt qui déclarent une entité sont refusés par un message fixe et que tous les documents du banc restent lus.
- P2-734 (agent A ; `LIMITES.md`) : même forme que P2-727 et P2-731.
- P2-735 (agent B ; `agent/specs/P2-735.md` seulement) : fini quand la spec liste les contextes admis, les bornes, les entités voisines protégées, les familles de témoins à ajouter et, pour chaque PR bloquée citée, la règle de la spec qui l'aurait évitée. P2-686 et P2-687 attendent cette spec.

### P2-736 à P2-743 (décision 180)

- P2-736 à P2-740 (agent B) : fichiers prévus et « Fini quand » de T1 à T5 dans `agent/specs/P2-735.md` § 9, qui font foi. Pour P2-738 à P2-740, le choix D1 de la spec est A (masquer le mot sous les garde-fous, sur-masquage mesuré et déclaré famille par famille, principe 0) ; les phrases de la sonde des PR #1153, #1154 et #1155 deviennent des tests.
- P2-741 (agent C ; `packages/ecluse_ingest/lib/src/docx_extractor.dart`, tests) : fini quand les dépôts du générateur `bench/sonde_depots_hostiles.py` qui dépassaient les seuils par ce chemin restent sous 2 s, et qu'un docx dont les parties non lues dépassent le budget est accepté avec ces parties signalées non lues.
- P2-742 (agent C ; `packages/ecluse_ingest/lib/src/`, tests) : fini quand le document de 108 ko qui donnait 64 millions de caractères est refusé en moins de 2 s par un message fixe, et que tous les documents du banc restent lus.
- P2-743 (agent C ; `packages/ecluse_ingest/lib/src/`, tests) : fini quand un docx et un odt à entrée lue en double sont refusés par un message fixe.

### P2-744 (décision 181)

- P2-744 (agent C ; `packages/ecluse_ingest/lib/src/docx_extractor.dart`, `packages/ecluse_ingest/lib/src/odt_extractor.dart`, `packages/ecluse_ingest/lib/src/xml_guards.dart` si la fonction doit rendre un code, tests) : fini quand les trois refus donnent le code `unreadable` (docx et odt), que le message reste fixe, et que les autres codes de refus sont inchangés.

### P2-745 et P2-746 (décision 181)

- P2-745 (agent A ; mesure) : fini quand chaque étape du script est listée « conforme » ou avec l'écart (capture texte), et que les quatre fichiers d'essai donnent chacun l'avertissement attendu dans la page.
- P2-746 (agent A ; mesure) : fini quand chaque section de LIMITES.md a un verdict (toujours vrai, corrigé, à reformuler) avec sa preuve, et qu'au plus trois propositions de tâches de documentation en découlent.

### P2-747 et P2-748 (décision 182)

- P2-747 (agent A ; `packages/ecluse_demo/web/index.html`, `packages/ecluse_demo/README.md`, un test de la démo) : fini quand charger un docx avec en-tête puis un exemple, ou modifier le texte à la main, efface l'avertissement et la ligne « Fichier chargé », que le sélecteur propose `.odt` et `.pdf`, et que le README ne promet plus « 0 jeton non restauré ».
- P2-748 (agent C ; mesure) : fini quand les 558 dépôts de P2-730 sont rejoués avec la même graine, avec le tableau avant/après des dépôts hors seuil (2 s, 256 Mio).

### P2-749 à P2-754 (décision 183)

- P2-749 à P2-751 (agent A ; `LIMITES.md` seulement) : fini selon les propositions 1 à 3 de la mesure P2-746 (#1191), chaque phrase changée appuyée sur un test ou une PR de main.
- P2-752 (agent B ; liste des titres du détecteur de noms, tests) : test d'abord (« Le Prof. Dubois passe. », « le prof Dubois », en minuscules, casse de phrase et capitales) ; fini quand le nom est masqué dans ces formes, garde de couverture à 0 document moins masqué, et le sur-masquage de « prof » nom commun mesuré et déclaré.
- P2-753 (agent B ; classes de lettres des détecteurs de noms dans `packages/ecluse_redact/`, tests) : test d'abord sur des noms inventés portant ư, ơ, ă, đ et des lettres combinées ; fini quand aucun fragment de nom ne reste en clair sur ces tests, garde de couverture à 0 document moins masqué.
- P2-754 (agent C ; détection de tableaux dans `packages/ecluse_redact/`, tests) : test d'abord ; fini quand un tableau à première ligne irrégulière est refusé avec un motif fixe, sans valeur dans le message, et que les tableaux réguliers restent traités.

### P2-755 à P2-757 (décision 184)

- P2-755 (agent C ; `packages/ecluse_ingest/lib/src/docx_extractor.dart`, `odt_extractor.dart`, `docx_xml.dart` si besoin, tests) : fini quand les 12 dépôts de cause A de `agent/specs/P2-748.md` sont refusés en moins de 2 s par un message fixe, et que tous les documents du banc restent lus.
- P2-756 (agent C ; `packages/ecluse_demo/lib/src/server.dart` ou `packages/ecluse_ingest/lib/src/`, tests) : fini quand le dépôt de cause C reste sous 256 Mio de hausse, que le seuil est justifié dans le code, et que les `.txt` du banc restent lus.
- P2-757 (agent A ; `packages/ecluse_demo/README.md`) : fini quand chaque réponse cite sa source dans le dépôt (section de LIMITES.md, test, mesure), qu'aucune réponse n'affirme une garantie absente de LIMITES.md, et qu'aucun nom de prospect n'apparaît.

### P2-758 (décision 185)

- P2-758 (agent A ; mesure, graine explicite, réseau localhost seulement) : fini quand le tableau donne, pour chaque taille et chaque format, la médiane et le pire cas de chaque étape, et que toute étape au-delà de 5 s est isolée avec son générateur.

### P2-759 (décision 186)

- P2-759 (agent C ; mesure) : fini quand les 558 dépôts sont rejoués avec la même graine, chacun des dépôts hors seuil rejoué seul deux fois, et le tableau avant/après publié dans `agent/specs/P2-759.md`.

### P2-760 et P2-761 (décision 187)

- P2-760 (agent C ; le module du catalogue de maladies rares dans `packages/ecluse_reference/` ou `packages/ecluse_redact/`, tests) : test de durée déterministe d'abord (compteur d'opérations ou horloge virtuelle, pas de seuil en millisecondes) ; fini quand le coût mesuré par `bench/mesure_latence_demo.sh` sur 50 pages baisse d'au moins 50 % pour cette étape, que la garde de couverture donne 0 moins masqué et 0 plus masqué, et que les tests existants du catalogue passent tels quels.
- P2-761 (agent A ; `LIMITES.md`) : même forme que P2-727, P2-731 et P2-734.

### P2-760 : fichier ajouté, et P2-762 (décision 188)

- P2-760 : `packages/ecluse_reid/lib/src/pathologie_extraction.dart` et ses tests sont ajoutés aux fichiers prévus (la cause du coût est là, pas dans le catalogue). Le « Fini quand » est inchangé : test à compteur d'opérations, baisse d'au moins 50 %, sorties identiques, garde de couverture à 0 moins masqué et 0 plus masqué.
- P2-762 (agent A ; `LIMITES.md`) : même forme que P2-727, P2-731, P2-734 et P2-761.

### P2-763 et P2-764 (décision 190)

- P2-763 (agent C ; `packages/ecluse_ingest/lib/src/docx_extractor.dart`, `odt_extractor.dart`, `docx_xml.dart`, tests) : fini quand les quatre dépôts de cause B de `agent/specs/P2-759.md` sont refusés en moins de 2 s, avec le même motif qu'avant, et que tous les documents du banc restent lus.
- P2-764 (agent A ; mesure) : fini quand le tableau avant/après est publié dans `agent/specs/P2-764.md`, chemin `http` et chemin `moteur`.

### P2-765 et P2-766 (décision 191)

- P2-765 (agent A ; `LIMITES.md`) : même forme que P2-727, P2-731, P2-734, P2-761 et P2-762.
- P2-766 (agent C ; `packages/ecluse_ingest/lib/src/pdf/`, tests) : fini quand le dépôt `pdf/operateurs/blancs/31Mio` de `agent/specs/P2-759.md` passe sous 2 s (refus avec motif fixe ou lecture), et que les 46 PDF sains et 25 formulaires du banc restent lus.

### P2-767 et P2-768 (décision 192)

- P2-767 (agent C ; `agent/specs/P2-767.md` seulement) : fini quand la spec compare au moins deux moteurs (licence, taille du modèle, langue française, plateformes, exécution sur processeur seul), fixe le contrat « rien ne sort de la machine » et la façon de le tester, et liste les décisions à trancher par le mainteneur. Aucune dépendance ajoutée, aucun modèle téléchargé.
- P2-768 (agent A ; mesure, graine explicite) : fini quand chaque famille (noms mal transcrits, NIR, téléphone, dates et adresses en toutes lettres, texte sans ponctuation) a au moins 100 cas et un taux de caractères laissés en clair sur `Ecluse.redact`, avec 3 propositions de tâches au plus.

### P2-769 à P2-772 (décision 194)

- P2-769 (agent B ; `packages/ecluse_redact/lib/src/nombres_dictes.dart`, test) : « Fini quand » de la proposition 1 de `agent/specs/P2-768.md` ; si un détecteur d'`ecluse_core` doit changer, s'arrêter et le dire.
- P2-770 (agent A ; `LIMITES.md`) : proposition 2 de `agent/specs/P2-768.md`.
- P2-771 (agent A ; `bench/generate_corpus_dictee_p2768.py`, `agent/specs/P2-771.md`) : proposition 3 de `agent/specs/P2-768.md`.
- P2-772 (agent B ; `packages/ecluse_redact/lib/src/nombres_dictes.dart` ou le détecteur de date de naissance de `ecluse_redact`, tests) : test d'abord sur les 120 cas de la famille « dates et adresses » de P2-768 ; fini quand les dates dictées derrière « né le », « née le », « date de naissance » sont masquées à 99 % au moins, garde de couverture à 0 moins masqué, et le témoin `corpus_temoin_mots_nombres` garde 0 prédiction en trop.
- P2-773 (agent C ; mesure) : fini quand chaque route et chaque insertion dans la page ajoutées depuis le 18 décembre sont listées avec leur résultat, chaque constat avec une gravité et, s'il y a lieu, une proposition de tâche.
- P2-769 est confiée à l'agent C (et non à l'agent B), pour équilibrer les lots.

### P2-774 à P2-776 (décision 195)

- P2-774 et P2-775 (agent A ; `packages/ecluse_demo/web/index.html`, `packages/ecluse_demo/lib/src/server.dart`, tests) : « Fini quand » des propositions P-a et P-b de la revue P2-773 (#1231). Pour le constat 1, l'avertissement d'ingestion reste affiché jusqu'au remplacement ou à l'effacement complet du texte.
- P2-776 (agent C ; `packages/ecluse_redact/lib/src/nombres_dictes.dart` ou un module nouveau de `ecluse_redact`, tests) : « Fini quand » de la proposition 1 de `agent/specs/P2-771.md` ; si un détecteur d'`ecluse_core` doit changer, s'arrêter et le dire.

### P2-777 et P2-778 (décision 197)

- P2-777 (agent C ; `agent/specs/P2-777.md` seulement) : fini quand la spec donne l'API (nom de l'option, valeur par défaut : texte et PDF), le refus d'un format non activé (motif fixe, journalisé `unsupported_format`), ce que la démo active et comment elle le dit à l'utilisateur, la liste des tests à changer, et les décisions éventuelles au mainteneur. Aucun code.
- P2-778 (agent A ; `bench/` seulement, par exemple `bench/dictee/`, et son test) : fini quand le script refuse un modèle dont l'empreinte ne correspond pas, n'ouvre aucune connexion réseau, rend un tableau par modèle (noms en clair, identifiants en clair, durée par minute de son, mémoire) avec les seuils GO/STOP de la décision 197, et que son test passe en CI avec un faux transcripteur. Aucun fichier de `packages/*/lib/` modifié. Le mainteneur lance la mesure réelle sur son poste.

### P2-779 (décision 199)

- P2-779 (agent A ; `LIMITES.md` ; la mesure est rejouée avec la méthode de `agent/specs` de P2-705, sans nouveau fichier versionné hors LIMITES.md et statut) : fini quand chaque forme a son taux avant (P2-705) et après (main), sur `Ecluse.redact`, graine 42, et que le texte de LIMITES.md ne promet rien au-delà de ces chiffres.

### P2-780 à P2-783 (décision 200)

- P2-780 à P2-782 : fichiers prévus et « Fini quand » de T1, T2 et T3 dans `agent/specs/P2-777.md` § 6 et § 7, qui font foi. Choix D1 à D4 de la spec : A partout (décision 200). P2-780 et P2-782 à l'agent C, P2-781 à l'agent A.
- P2-783 (agent B ; `packages/ecluse_redact/lib/src/nombres_dictes.dart` ou le détecteur d'adresse de `ecluse_redact`, tests) : test d'abord sur la famille « adresses » de P2-768 ; fini quand ces adresses sont masquées à 99 % au moins, garde de couverture à 0 moins masqué, témoin `corpus_temoin_mots_nombres` à 0 prédiction en trop.

### P2-784 (décision 201)

- Agent A. Rejouer la mesure de P2-768 (familles dictées) sur `main` et mettre à jour la section dictée de `LIMITES.md` : e-mail dicté désormais masqué (P2-776), mots voisins masqués en trop quand « point » est une ponctuation dictée (étiquettes de formulaire, jours, sigles), formats Word et LibreOffice en option (P2-780). Fini quand chaque chiffre cité renvoie à une commande reproductible (seed explicite) et qu'aucun document ne présente plus docx ou odt comme lus par défaut dans cette section.

### P2-785 et P2-786 (décision 202)

- P2-785 (agent C, skill `revue-fuites`) : déposer des `.docx`, `.odt`, `.xlsx` et `.ods` synthétiques dont le nom de fichier et les métadonnées contiennent un nom et un NIR générés ; vérifier qu'aucun n'apparaît dans le message de refus, l'exception, le journal d'audit ni la réponse du serveur de démo, avec et sans les formats activés. Rapporter, ne rien corriger.
- P2-786 (agent C) : mêmes commandes et même machine de CI que P2-764 ; rapporter les temps avant/après par détecteur dicté ; signaler toute hausse de plus de 20 %. Ne rien corriger.

### P2-787 (décision 203)

- Agent C. Proposition du § 4 de `agent/specs/P2-785.md`, qui fait foi. Test d'abord : les 200 `.odt` coupés (graine 42) du rapport ; fini quand ils sont tous refusés avec un motif, comme les `.docx`, et que les `.odt` valides de la suite restent lus. Aucun changement de détection.

### P2-788 et P2-789 (décision 204)

- P2-788 (agent A) : proposition du § 5 de `agent/specs/P2-786.md`, qui fait foi. Fini quand l'outil mesure de nouveau les `.docx` de son jeu et échoue avec un motif (et non `refus_depot` silencieux) si un fichier est refusé.
- P2-789 (agent C) : même texte de 50 pages et même commande que P2-786 ; rapport dans `agent/specs/P2-789.md` ; chaque piste avec un gain estimé et le risque de fuite qu'elle ferait courir (principe 0).

### P2-790 et P2-791 (décision 205)

- P2-790 (agent C) : § 6 de `agent/specs/P2-789.md`, qui fait foi. Détection : la PR passe par la sonde. Fini quand les 50 pages dictées prennent au plus 2,5 s sur la machine de P2-789, garde de couverture à 0 moins masqué, et les 8 250 textes du rapport à 0 moins masqué.
- P2-791 (agent C) : spec seulement, dans `agent/specs/P2-791.md`. Après P2-790, remesurer le cas construit. Comparer au moins : borne de taille par type de contenu, budget de travail des nombres dictés, délai global. Exiger qu'un dépassement refuse le texte avec un motif et ne l'envoie jamais partiellement masqué (principe 0). Décisions au mainteneur en fin de spec.

### P2-792 (décision 206)

- Agent A. Chiffre repris de la mesure P2-768 (famille « adresses », commande et seed citées). Dire ce qui fuit (numéro, voie, code postal, commune dictés en lettres) et ce qui reste masqué (adresses chiffrées). Ne pas promettre de date de correction.

### P2-793 (décision 207)

- Agent B. Rejouer les mesures citées sur `main` (commandes et seeds de leurs rapports), sans rien corriger. Rapport dans `agent/specs/P2-793.md` : tableau famille, nombre de cas, part en clair, exemple synthétique, tâche existante ou reportée qui la couvre (P2-686, P2-687, P2-769, P2-783…). Proposer au plus trois fiches `code` pour les familles au-dessus de 2 %, avec leur « Fini quand ». Les variantes rares restent en file dormante (décision 69).

### P2-794 à P2-798 (décision 208)

- P2-794 à P2-796 : fichiers prévus et « Fini quand » de T1, T2 et T3 dans `agent/specs/P2-791.md` § 6, qui font foi. Choix D1 B, D3 10 M, D4 pas d'isolat pour l'instant, D5 budget non réglable (décision 208). P2-794 est de la détection : la PR passe par la sonde. P2-794 et P2-795 à l'agent C, P2-796 à l'agent A.
- P2-797 (agent C ; `server.dart`, `sas_server.dart`, tests) : fini quand un texte de 500 001 caractères est refusé avec un message fixe sans extrait, journalisé, et qu'un texte de 500 000 passe ; aucune borne ajoutée à `ecluse_redact`.
- P2-798 (agent A) : chiffre repris de P2-768 (famille dates dictées), commande et seed citées ; ne pas promettre de date de correction.

### P2-799 à P2-802 (décision 209)

- P2-799 et P2-800 (agent B, une détection à la fois, décision 69) : fichiers prévus et « Fini quand » au § 6 de `agent/specs/P2-793.md`, qui font foi. Chacune passe par la sonde. Aucun patronyme INSEE démasqué (décision 136).
- P2-801 (agent C) : spec d'une page dans `agent/specs/P2-801.md`, « Fini quand » de la proposition 3. Principe 0 : sur-masquer est accepté, une fuite jamais ; un refus du texte doit porter un motif (règle 4). Choix au mainteneur en fin de spec, avec recommandation.
- P2-802 (agent C) : rapporter, ne rien corriger. Dire si une règle existante devrait le couvrir et pourquoi elle ne le fait pas.
- P2-686 : la famille F2 n'apparaît plus sur `main` (P2-793) ; elle reste en file, à ne pas reprendre sans nouvelle mesure.

### P2-803 à P2-805 (décision 210)

- P2-803 (agent B, après P2-800, une détection à la fois) : fichiers prévus, règle additive et « Fini quand » au § 5 de `agent/specs/P2-802.md`, qui font foi. Passe par la sonde. Un prénom homonyme (« Esat Kaya ») reste typé `nom`.
- P2-804 (agent C, skill `revue-fuites`) : textes synthétiques qui dépassent le budget ou la taille, avec un nom et un NIR générés ; aucun ne doit apparaître dans une voie de sortie. Rapporter, ne rien corriger.
- P2-805 (agent A) : chiffres repris de P2-802 (graines 42 et 43). Retirer la mention quand P2-803 sera fusionnée.

### P2-806 (décision 211)

- Agent C. Fichiers synthétiques générés (seed explicite), aucun PDF réel. Rapport dans `agent/specs/P2-806.md` : combien de PDF valides sont encore refusés sur `main`, pourquoi, et une fiche `code` proposée seulement si elle garde « refus plutôt que perte » (règle 4) et ne peut pas boucler. Ne rien corriger.

### P2-807 et P2-808 (décision 212)

- P2-807 (agent C) : tâche proposée par `agent/specs/P2-804.md`, qui fait foi pour les fichiers. Test d'abord : 65 refus de budget à la suite ne font perdre aucune table existante ; un refus de taille et un refus de budget laissent le même nombre de sessions. Aucun contenu du texte refusé dans la session, le journal ou la réponse.
- P2-808 (agent A) : tâche proposée par `agent/specs/P2-804.md`. Fini quand un 413 affiche un message fixe qui dit pourquoi (taille ou nombres dictés), sans extrait du texte, testé sur une réponse 413 synthétique.

### P2-809 et P2-810 (décision 213)

- P2-809 (agent C) : spec dans `agent/specs/P2-809.md`. Partir des lecteurs `.docx` et `.odt` existants (archive, XML, garde de taille et de profondeur, refus d'un XML coupé : P2-787). Pour chaque piège d'un tableur, dire s'il est lu, refusé avec motif ou signalé ; règle 4 : jamais de contenu ignoré en silence (une feuille masquée, un commentaire ou une valeur de formule non lus sont refusés ou signalés). Format désactivé par défaut, activé par le même paramètre que Word et LibreOffice (décision 200, D4). Ordre de lecture rendu au moteur (feuille, ligne, colonne) et effet sur la restauration. Aucune dépendance nouvelle sans le dire en § « Décisions au mainteneur ». Tâches `code` découpées avec leur « Fini quand ».
- P2-810 (agent C) : selon la spec, une fois ses décisions tranchées. Tableurs synthétiques générés (seed explicite), aucun fichier réel.

### P2-811 et P2-812 (décision 214)

- P2-811 (agent C) : `agent/specs/P2-801.md` fait foi, avec les choix du mainteneur : D1 masquer et garder l'avertissement ; D2 tout ce qui est signalé aujourd'hui ; D3 masquer aussi derrière « code », « digicode », « mot de passe » (écart avec la recommandation de la spec) ; D4 jeton `identifiant`. Détection : la PR passe par la sonde. Fini quand, graine 42 : mot perdu ≤ 7 / 2 420 et clé fausse 0 / 2 420 documents en clair ; 0 masquage à tort sur les témoins mots-nombres (1 560 et 5 600 phrases) ; garde de couverture à 0 moins masqué ; 0 restauration fausse ; la PR chiffre les phrases touchées derrière « code », « digicode », « mot de passe » (D3) et sur le témoin de soin (232 / 420 attendu au pire).
- P2-812 (agent A) : chiffres repris de P2-801 et de la PR de P2-811, une fois fusionnée.

### P2-813 (décision 215)

- Agent C. La fiche du rapport `agent/specs/P2-806.md` fait foi (fichiers, « Fini quand »). Priorité dans le lot : deux pertes de texte sans refus existent sur `main` (règle 4). Test d'abord sur les écritures fabriquées du rapport ; aucune boucle possible (borne explicite) ; les refus existants de P2-498 restent.

### P2-814 et P2-815 (décision 216)

- P2-814 (agent A) : ne rien promettre que LIMITES.md ne dise ; chaque chiffre cité renvoie à sa mesure (P2-786, P2-789, P2-791, P2-768). Sous-promettre.
- P2-815 (agent A) : test de la page sur un refus de taille et un refus de budget synthétiques ; même message fixe que le serveur (P2-795, P2-797) ; essai dans Chromium.

### P2-810, P2-816 à P2-818 (décision 217)

- `agent/specs/P2-809.md` § 7 fait foi pour les fichiers et les « Fini quand ». Choix D1 à D5 pris par le pilote selon la recommandation de la spec, **en attente de confirmation du mainteneur** (demande personnelle, décision 213) : D1 A (contenu masqué non lu, signalé) ; D2 A (dates en `jj/mm/aaaa`) ; D3 B (lu, avertissement en attendant P2-818) ; D4 A (démo activée après P2-818) ; D5 A (formule sans valeur en cache : fichier refusé).
- P2-810, P2-816 et P2-817 : agent C. P2-818 : agent B, détection, passe par la sonde, après P2-803 (une détection à la fois).

### P2-819 (décision 218)

- Agent C. Commencer par un test qui tente d'activer un format en option depuis chaque voie de l'utilisateur final du serveur de démo et du sas (requête, en-tête, paramètre d'URL, champ de formulaire) ; fini quand toutes échouent avec le refus habituel du format, et que l'activation au lancement du serveur marche toujours. Si aucune voie n'existe aujourd'hui, la PR ne livre que les tests et le dit.

### P2-820 et P2-821 (décision 219)

- P2-820 (agent C, en tête de lot) : test d'abord avec le texte de la sonde et ses variantes (espace fine insécable U+202F, tabulation, retour chariot) ; trouver la cause (décalage d'offsets après normalisation des espaces ?) ; fini quand aucun de ces textes ne lève d'exception, que les offsets restent exacts (restauration identique au texte d'origine) et que la garde de couverture montre 0 document moins masqué. Si la cause touche la détection, la PR passe par la sonde.
- P2-821 (agent A) : dire honnêtement ce qui est masqué en trop et pourquoi c'est accepté (principe 0) ; chiffres repris des verdicts de la sonde, sans les noms de test.

### P2-822 (décision 221)

- Agent A. Une phrase fixe par type d'avertissement, rédigée pour un soignant, renvoyant à LIMITES.md ; aucun caractère de la valeur avertie dans la page, la console ni le journal ; test sur des textes synthétiques ; essai dans Chromium.

### P2-816, précisions (décision 222)

- Fichiers autorisés en plus de ceux de la spec : `ingest_result.dart` (ajouter `ods` à `IngestFormat`), `xlsx_xml.dart` et `xlsx_extractor.dart` (partager l'analyse XML, le rendu des lignes, le plafond, le budget et le relevé des parties non lues, sans changer le comportement `.xlsx` : ses tests restent verts sans modification), `lib/ecluse_ingest.dart` (documentation).
- Critère « même texte » de la spec § 7 restreint : égalité exigée pour les dates, booléens, textes, identifiants et nombres affichés en français ; pour les autres nombres, le lecteur rend le texte affiché du `.ods`, et un test le montre.
- `Thumbnails/thumbnail.png` est une partie connue (image de la première page, déjà lue en texte) : ni lue ni signalée. Toute autre partie inconnue reste signalée.
- Repartir de `main` sur une branche neuve ; la PR #1305 est fermée.

### P2-823 et P2-824 (décision 224)

- P2-823 (agent B, une détection à la fois, après P2-818) : test d'abord sur le corpus `cp_sous_ligne` (seed de P2-793). Fini quand la part en clair passe sous 2 % sur ce corpus ; témoins de nombres à cinq chiffres (`cinq chiffres`, `temoin_mots_nombres*`) sans faux positif nouveau au-delà de 10 % par famille ; garde de couverture à 0 moins masqué ; cinq phrases voisines avant / après dans la PR. Passe par la sonde.
- P2-824 (agent C) : spec dans `agent/specs/P2-824.md`. Mesurer le coût sur les témoins (numéros valides par hasard : 1 sur 10 pour Luhn) avant toute recommandation ; principe 0 (sur-masquer accepté) et décision 69 (fuites fréquentes et mesurées). Le choix revient au mainteneur, qui avait posé la règle du mot-clé : décisions en fin de spec, avec recommandation.

### P2-825 (décision 225)

- Agent A. Partir du README DPO existant (P2-757) ; une page lisible par un référent RGPD qui n'est pas développeur ; chaque affirmation renvoie à LIMITES.md ou à une mesure ; sous-promettre (« réduit le risque, ne l'annule pas »). Aucun nom de prospect ni d'établissement réel.

### P2-826 et P2-827 (décision 226)

- P2-826 (agent B, une détection à la fois, après P2-823) : test d'abord sur les quatre formes du § 5 de `agent/specs/P2-824.md` (500 phrases chacune, graine 42). Fini quand elles passent à 0 / 500 en clair ; lettres admises limitées à celles du § 3 de la spec (« O », « o », « l », « I ») ; témoins de mots courants à lettres (« Iode », « Oral », sigles) sans faux positif nouveau au-delà de 10 % par famille ; garde de couverture à 0 moins masqué. Passe par la sonde. Ne touche pas aux FINESS, RPPS et SIREN sans libellé : choix D1 à D3 de la spec en attente du mainteneur.
- P2-827 (agent A) : chiffres repris de P2-824 § 1 et § 5 ; retirer la phrase sur le téléphone et la date une fois P2-826 fusionnée.

### P2-828 (décision 227)

- Agent C, skill `revue-fuites`. Classeurs synthétiques générés (graine explicite) portant un nom et un NIR générés dans chaque partie listée ; vérifier qu'une partie non lue (masquée, commentaire, propriété) n'apparaît dans aucune voie de sortie, et qu'une partie lue n'en sort que masquée. Avec et sans les tableurs activés. Rapporter, ne rien corriger.

### P2-829 et P2-830 (décision 228)

- P2-829 (agent C, ingestion seulement, aucune détection touchée) : numérotation dans l'ordre des feuilles lues ; l'avertissement compte les feuilles renommées sans citer leur nom ; le nom de feuille n'apparaît dans aucune voie de sortie (rejouer la sonde de P2-828 sur cette ligne : 0 / 200) ; même comportement en `.xlsx` et `.ods`. Principe 0 : perdre le nom de feuille vaut mieux que l'envoyer en clair.
- P2-830 (agent B, après P2-826) : rapporter, ne rien corriger ; si la fuite est confirmée au-dessus de 2 %, proposer une fiche `code` et une ligne pour LIMITES.md § 5.4.

### P2-831 (décision 229)

- Agent A. Données inventées seulement (clés calculées), aucun nom de prospect ni d'établissement réel ; le script et les deux fichiers sont versionnés dans `packages/ecluse_demo/` ; un test vérifie que le dépôt de chaque fichier donne le texte masqué attendu et les avertissements attendus. Attendre P2-829 (nom de feuille) pour que l'exemple ne montre pas une fuite connue.

### P2-829, précisions (décision 230)

- Fichiers autorisés en plus pour P2-829 : `packages/ecluse_demo/lib/src/server.dart` (une entrée pour `noms_de_feuilles_non_transmis` dans `_codesAvertissementIngestion` et `codesAvertissementIngestionConnus`), la phrase fixe de la page pour ce code (rédigée pour un soignant, sans nom de feuille), et `packages/ecluse_demo/test/tableurs_demo_test.dart`. Rien d'autre de la démo.
- Repartir de `main` sur une branche neuve avec le correctif joint à #1323 ; #1323 est fermée. Garde de couverture à passer sur la PR.

### P2-832 à P2-837 (décision 231)

- P2-832 (agent D) : rapporter, ne rien corriger ; rapport dans `agent/specs/P2-832.md`. Dire ce qui n'a pas pu être essayé.
- P2-833 (agent D) : spec dans `agent/specs/P2-833.md`. Aucune publication réelle : `--dry-run` seulement. Les choix de nom, de numéro de version et de date de publication reviennent au mainteneur.
- P2-834 (agent D) : `packages/ecluse_demo/` (un fichier de documentation) ; aucun nom de prospect ni d'établissement réel ; sous-promettre.
- P2-835 (agent E ; `packages/ecluse_redact/lib/src/nom_minuscules_detector.dart` et son test, corpus témoin dans `bench/`) : test d'abord sur les corpus `flou_adversarial_minuscules`, `_majuscules` et `_phrase` ; fini quand la famille passe sous 1 % sur les trois ; aucun patronyme INSEE démasqué (décision 136) ; témoin « verbe + deux mots d'usage » sous 10 % de faux positifs nouveaux ; garde de couverture à 0 moins masqué. Passe par la sonde. Ne touche pas aux fichiers de l'agent B (normalisation OCR, téléphone, date).
- P2-836 (agent F) : rapport dans `agent/specs/P2-836.md`. N'écris jamais « fait » sans l'avoir exécuté. Rien n'est corrigé ni ajouté.
- P2-837 (agent B, après P2-826) : § 7 de `agent/specs/P2-824.md` fait foi. Fini quand : 0 / 720 en clair, 0 / 3 600 avec voisins ; masquages à tort mesurés sur les témoins de la spec et écrits dans la PR ; les numéros dictés sans libellé restent hors périmètre (D3 A). Passe par la sonde.


### Essai de l'agent gratuit, P2-838 à P2-842 (décisions 234 et 236)

Cinq tâches confiées à un agent OpenCode gratuit (GitHub Actions + modèle gratuit intégré). Critère GO : ≥ 3 sur 5 fusionnées sans retouche majeure. Critère STOP : < 3 sur 5. Premier passage sur P2-838 (#1349, fermée) : à retoucher, donc recommencé.

### P2-838 (agent G, essai agent gratuit)

Règles de l'essai (décisions 234 et 236) : une seule tâche ; ne toucher que les fichiers de la fiche et la ligne de statut de la tâche ; n'écrire que ce qui existe dans le code, après l'avoir lu ; aucune ligne « Co-authored-by » dans le message de commit ; relire son propre diff avant de pousser (rien en double, rien de retiré sans raison).

`packages/ecluse_core/README.md` **existe déjà : le compléter, ne pas le réécrire**. Branche neuve `claude/P2-838-readme-core-essai-2` partie de `main` ; ne pas reprendre la branche de #1349. Ajouter : une section « Installation » ; un exemple `redact` / `restore` qui renvoie au paquet `ecluse_redact` (ces fonctions ne sont pas dans `ecluse_core`) ; un renvoi vers `LIMITES.md`. Le tableau « Détecteurs disponibles » existe déjà : ne pas en ajouter un second, ne pas retirer la mention « chiffres rejoués à P2-722 ». Ne rien écrire qui contredise la liste des détecteurs (deux d'entre eux masquent un identifiant dont la clé est fausse). Fini quand : un seul tableau de détecteurs, l'exemple correspond à l'API réelle, `melos run format` et `melos run analyze` passent.

### P2-839 (agent G, essai agent gratuit)

Règles de l'essai (décisions 234 et 236) : une seule tâche ; ne toucher que les fichiers de la fiche et la ligne de statut de la tâche ; n'écrire que ce qui existe dans le code, après l'avoir lu ; aucune ligne « Co-authored-by » dans le message de commit ; relire son propre diff avant de pousser (rien en double, rien de retiré sans raison).

`packages/ecluse_ingest/README.md` (fichier à créer). Lire le code source de `packages/ecluse_ingest/lib/` pour comprendre les formats acceptés et l'API. Lister les formats (texte, PDF, docx, odt, xlsx, ods), les motifs de refus et un exemple. Fini quand : le fichier existe, il compile, les formats listés correspondent au code.

### P2-840 (agent G, essai agent gratuit)

Règles de l'essai (décisions 234 et 236) : une seule tâche ; ne toucher que les fichiers de la fiche et la ligne de statut de la tâche ; n'écrire que ce qui existe dans le code, après l'avoir lu ; aucune ligne « Co-authored-by » dans le message de commit ; relire son propre diff avant de pousser (rien en double, rien de retiré sans raison).

exécuter `dart pub publish --dry-run` dans chaque sous-répertoire de `packages/`. Collecter la sortie, lister les erreurs et avertissements par paquet. Rapport dans `agent/specs/P2-840.md`. Fini quand : le rapport existe, chaque erreur est classée, rien n'est corrigé.

### P2-841 (agent G, essai agent gratuit)

Règles de l'essai (décisions 234 et 236) : une seule tâche ; ne toucher que les fichiers de la fiche et la ligne de statut de la tâche ; n'écrire que ce qui existe dans le code, après l'avoir lu ; aucune ligne « Co-authored-by » dans le message de commit ; relire son propre diff avant de pousser (rien en double, rien de retiré sans raison).

exécuter `dart doc` sur `packages/ecluse_core/` et `packages/ecluse_redact/`. Compter les symboles publics (`class`, `void`, fonctions exportées) et ceux qui ont un commentaire `///`. Rapport dans `agent/specs/P2-841.md` avec le pourcentage couvert et les 10 premiers symboles sans doc par paquet. Fini quand : le rapport existe, les chiffres sont reproductibles.

### P2-842 (agent G, essai agent gratuit)

Règles de l'essai (décisions 234 et 236) : une seule tâche ; ne toucher que les fichiers de la fiche et la ligne de statut de la tâche ; n'écrire que ce qui existe dans le code, après l'avoir lu ; aucune ligne « Co-authored-by » dans le message de commit ; relire son propre diff avant de pousser (rien en double, rien de retiré sans raison).

spec dans `agent/specs/P2-842.md`. Proposer une convention de CHANGELOG pour le dépôt (semver, rubriques, format). Rédiger à titre d'exemple les entrées des 10 dernières PR fusionnées en lisant l'historique git. Fini quand : la spec est lisible, les exemples correspondent à des PR réelles, l'emplacement du fichier est proposé.

### P2-843 (décision 237)

Agent A. Fichiers prévus : `packages/ecluse_demo/web/index.html` et un test de page dans `packages/ecluse_demo/test/`. Aucun changement de masquage ni de numérotation des jetons (la numérotation par personne est une décision de conception, au mainteneur). Fini quand : un test de page vérifie la phrase et le style à chasse fixe ; les tests de la démo passent.

### P2-844 (décision 237)

Agent A, après P2-843. Fichier prévu : `LIMITES.md` (§ 5.4 et le résumé en tête). Reprendre les chiffres des trois rapports cités, sans en inventer ; écrire pour un soignant ou un DPO ; dire que ce sont des masquages en trop ou une limite connue, et que P2-845 et P2-846 les traitent.

### P2-845 (décision 237)

Agent E. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/tableau_csv.dart`, `packages/ecluse_redact/lib/src/ecluse.dart`, leurs tests, `bench/` (corpus de P2-830 rejoué, non modifié). Test d'abord. Fini quand : `tableau` passe de 188 / 200 à 0 / 200 en clair (txt, csv, xlsx), `civilite` reste à 0 / 200 ; garde de couverture à 0 document moins masqué ; un mot courant (« Suivi », « Bilan ») sous l'en-tête « Nom » n'établit pas de patronyme (au plus 10 % de masquages à tort nouveaux sur 200 phrases) ; restauration exacte. Passe par la sonde. Ne touche pas aux fichiers de l'agent B.

### P2-846 (décision 237)

Agent B. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/telephone_date_ocr_detector.dart`, le détecteur d'identifiant lu avec une lettre d'OCR livré par P2-837, leurs tests. Test d'abord avec les cas des deux rapports de sonde (#1327, troisième passage ; #1342). Fini quand : les 28 cas « Il » / « l' » ne sont plus masqués en trop ; les familles « glycémies », « chambres » et « Annexe III » passent sous 10 % ; les mesures des fiches P2-826 (0 / 500 en clair) et P2-837 (0 / 720) sont inchangées ; garde de couverture : tout document moins masqué est expliqué un par un (seuls des masquages à tort peuvent disparaître). Passe par la sonde. Ne touche pas à `ecluse.dart` ni à `tableau_csv.dart` (agent E).

### P2-847 (décision 237)

Agent E, après P2-845. Rapport dans `agent/specs/P2-847.md`. Rapporter, ne rien corriger.

### P2-848 (décision 237)

Agent C. Rapport dans `agent/specs/P2-848.md` : un tableau format × contenu (vide, blancs, balises sans texte) → résultat et message. Fichiers d'essai générés par script à graine fixe, non versionnés. Rien n'est corrigé.

### P2-849 (décision 237)

Agent C, après P2-848. Rapport dans `agent/specs/P2-849.md`, avec la méthode du skill de relecture des fuites si la session l'a. Données synthétiques ; rien n'est corrigé ; une fiche `code` proposée par défaut trouvé.

### P2-850 (décision 237)

Agent D. Fichiers prévus : `packages/ecluse_{audit,reference,reid}/README.md`. Chaque exemple est exécuté avant d'être écrit ; aucun « conforme » ni « anonyme » ; pour `ecluse_reference`, citer les sources de données telles que `NOTICE` les nomme, sans rédiger de mention de licence (au mainteneur).

### P2-851 (décision 237)

Agent D, après P2-850. Fichiers prévus : `packages/ecluse_redact/example/` et un test dans `packages/ecluse_redact/test/`. Rien dans `lib/`.

### P2-852 (décision 237)

Agent D, après P2-851. Fichiers prévus : `packages/*/pubspec.yaml`, `pubspec.lock`. Les fichiers `LICENSE` ne sont pas touchés (T1 reste au mainteneur). Si un seul des quatre contrôles échoue après deux tentatives, PR « bloqué, voici pourquoi ».

### P2-853 (décision 237)

Agent F. Rapport dans `agent/specs/P2-853.md` ; `bench/mesure_date_age_variantes.py` et `bench/mesure_date_age_temoins_tete.py` lus et lancés, non modifiés ; chemin mesuré, commande et graine pour chaque chiffre.

### P2-854 (décision 237)

Agent F, après P2-853. Spec dans `agent/specs/P2-854.md`. `ReidTrace.explainNarrative` cite des valeurs volontairement (`LIMITES.md` § 7) : la spec dit où ces valeurs peuvent et ne peuvent pas aller.

### P2-855 (décision 237)

Agent F, après P2-854. Spec dans `agent/specs/P2-855.md`. Aucun fichier de données ajouté.

### P2-856 (décision 237)

Agent B, après P2-846. Rapport dans `agent/specs/P2-856.md` ; scripts lancés, non modifiés ; chemin mesuré (`Ecluse.redact`), commande et graine pour chaque chiffre. Rien n'est corrigé.

### P2-857 (décision 238)

Agent A. Rapport dans `agent/specs/P2-857.md` ; script `bench/analyse_nombres_soin.py` et témoin synthétique à graine fixe, au moins 200 phrases par famille ; chemin mesuré : `Ecluse.redact`. Rien dans `packages/`. Fini quand : un taux par famille, et la liste des formes en cause.

### P2-858 (décision 238)

Agent B, après la fusion de P2-846. Rapport dans `agent/specs/P2-858.md` ; script `bench/analyse_faux_positifs_ocr.py`, corpus existants non modifiés. Rien dans `packages/`.

### P2-859 (décision 238)

Agent A, après P2-844. Fichier prévu : `packages/ecluse_demo/DOCUMENT-SCANNE.md`. Chaque chiffre dit quel chemin il mesure et renvoie à `LIMITES.md` ; aucune promesse sur l'image, qui reste hors périmètre (règle 7) ; aucun nom de prospect ni allusion à un entretien.

### P2-860 (décision 238)

Agent C, après P2-849. Rapport dans `agent/specs/P2-860.md`. Chaque voie est exécutée, pas seulement lue ; une fiche `code` proposée par défaut trouvé.

### P2-861 (décision 239)

Agent F. Fichiers prévus et « Fini quand » : T2 du § 4 de `agent/specs/P2-854.md`.

### P2-862 (décision 239)

Agent F, après P2-861. Fichiers prévus et « Fini quand » : T1 du § 4 de `agent/specs/P2-854.md`. Décisions prises : méthode sur le rapport (1), F gardé dans la valeur rendue et interdit dans les traces (2), pas de carte structurée (5). Passe par la sonde.

### P2-863 (décision 239)

Agent A, après P2-862. Fichiers prévus et « Fini quand » : T3 du § 4 de `agent/specs/P2-854.md`.

### P2-864 (décision 239)

Agent F, après P2-862. Fichiers prévus : `ROADMAP.md`, et dans `LIMITES.md` le seul paragraphe « Date de référence et règle « date + âge » ». Chaque chiffre porte son chemin, sa commande et sa graine.

### P2-865 (décision 239)

Agent C, avant P2-849. Fichiers prévus et « Fini quand » : fiche 1 du § 5 de `agent/specs/P2-848.md`.

### P2-866 (décision 239)

Agent C, après P2-865. Fichiers prévus et « Fini quand » : fiche 2 du § 5 de `agent/specs/P2-848.md` ; les fichiers de la démo qu'elle nomme sont autorisés. L'image reste hors périmètre : signalée, jamais lue.

### P2-867 (décision 239)

Agent C, après P2-866. Fichiers prévus et « Fini quand » : fiche 3 du § 5 de `agent/specs/P2-848.md`.

### P2-869 (décision 239)

Agent F. Rapport dans `agent/specs/P2-869.md` ; aucun détecteur modifié ; chemin, commande et graine pour chaque chiffre.

### P2-870 (décision 240)

Agent D. Fichiers prévus : `packages/ecluse_ingest/example/main.dart` et un test dans `packages/ecluse_ingest/test/`. Rien dans `lib/`, aucune dépendance ajoutée. Fini quand : le test lance l'exemple et compare la sortie, un cas lu et un cas refusé.

### P2-871 (décision 240)

Agent D. Rapport dans `agent/specs/P2-871.md`. LibreOffice en ligne de commande s'il est disponible dans la session ; sinon, PR « bloqué, voici pourquoi ». Données synthétiques, fichiers non versionnés, rien n'est corrigé. Dire que Word et Excel n'ont pas été essayés.

### P2-872 (décision 240)

Agent D. Fichiers prévus : `packages/ecluse_{audit,ingest,lexique,redact,reference,reid}/pubspec.yaml`, ligne `repository` seule, même forme que dans `ecluse_core`. `publish_to: none` reste.

### P2-873 (décision 240)

Agent E, après la fusion de P2-845. Rapport dans `agent/specs/P2-873.md` ; corpus à graine fixe, 200 documents par en-tête, en `.txt`, `.csv` et `.xlsx` ; chemin `Ecluse.redact`. Rien n'est corrigé ; une fiche `code` proposée si un en-tête dépasse 2 % en clair.

### P2-874 (décision 240)

Agent A, après la fusion de P2-845 et P2-846. Fichier prévu : `LIMITES.md` (paragraphes écrits par P2-844 et leur résumé). Une limite n'est retirée que si la mesure rejouée le montre.

### P2-846, reprise (décision 241)

Cette section remplace le « Fini quand » de la fiche P2-846. Principe : sur-masquer est accepté, une fuite jamais.

- **À retirer** : la règle du chiffre romain après un mot d'annonce (R1) et celle des séries de nombres (R2). « Annexe III 988 440 », les séries de glycémies et les listes de chambres restent masquées en trop : limite déjà écrite dans `LIMITES.md`.
- **À garder, plus étroit** : « l' » (R3, R4) n'est écarté que si l'apostrophe est suivie sans espace d'une lettre minuscule (« l'après-midi ») ; « Il » (R5) seulement s'il est suivi d'un mot en minuscules qui n'est pas un mois. Une lettre isolée dans un numéro ou une date (`+33 (O)6`, `l/O3/1952`, `l mars 1952`, `12/l/1950`) est toujours relue.
- **Fini quand** : les 58 régressions du rapport de sonde de #1368 sont en test et masquées comme sur la base ; 0 / 500 et 0 / 720 en clair conservés ; garde de couverture : aucun document où une donnée personnelle est moins masquée ; le gain restant est chiffré sur les 28 cas « Il » / « l' ». Si ce gain est nul, le dire et proposer d'abandonner la tâche.

### P2-875 (décision 242)

Agent C, **en premier, avant P2-866** : texte que l'utilisateur ne voit plus à l'écran et qui part au LLM. Fichiers prévus : `packages/ecluse_ingest/lib/src/odt_xml.dart`, `odt_extractor.dart`, un test ; la démo seulement si l'avertissement n'y est pas déjà affiché.

- `text:tracked-changes` et tout son contenu, ainsi que `office:annotation`, ne sont jamais lus. Le texte inséré et non encore accepté reste lu : il est visible.
- Leur présence lève l'avertissement déjà existant des parties non lues ; pas de nouveau code d'avertissement.
- **Fini quand** : le cas du § 3.1 ne rend que « Corps conservé. » avec l'avertissement ; un commentaire est absent du texte, avec l'avertissement ; un `.odt` sans suivi ni commentaire rend exactement le même texte qu'avant. Vérifier aussi, en test, le texte supprimé (`w:del`) et déplacé (`w:moveFrom`) d'un `.docx` ; si l'un d'eux est lu, le corriger dans la même PR et le dire.

### P2-876 (décisions 242 et 243)

Agent gratuit (G) : première tâche de code, comme essai. **Fichiers autorisés, et eux seuls** : `packages/ecluse_ingest/lib/src/xlsx_extractor.dart`, un nouveau fichier `packages/ecluse_ingest/test/xlsx_proprietes_vides_test.dart`, et la ligne de statut de P2-876 dans `agent/QUEUE.md` (« à faire » devient « PR ouverte »).

- Situation : LibreOffice ajoute au classeur un `docProps/custom.xml` vide (`<Properties …></Properties>`). Le getter `resteNonLu` le compte comme une partie non lue et l'avertissement `ignored_parts` sort à tort.
- À faire : ne plus compter ce fichier quand il ne contient aucune balise `property`. Dans tous les autres cas (au moins une propriété, fichier illisible, XML invalide, trop gros), l'avertissement reste. Garder les limites de lecture déjà en place ; ne jamais ajouter ce nom à la liste `_neutre`.
- Écrire le test AVANT la correction, avec les aides de `packages/ecluse_ingest/test/support/classeur.dart` et de `zip_test_utils.dart` (exemple : `tableur_sans_valeur_test.dart`). Au moins quatre cas : vide avec balise fermante, vide en balise auto-fermante, une propriété, contenu invalide.
- **Fini quand** : `melos run format`, `melos run analyze` et `melos run test` passent. Aucun autre fichier modifié, aucune dépendance ajoutée.

### P2-877 (décision 242)

Agent E, peut commencer sans attendre P2-845. Fichiers prévus et « Fini quand » : fiche C du § 5 de `agent/specs/P2-847.md`. Tirage au sort à graine fixe ; participes courants du soin (« Admise », « Hospitalisée », « Décédé ») dans le témoin. Si le témoin dépasse 10 %, livrer la variante la plus étroite qui tient et chiffrer ce qui reste en clair.

### P2-878 (décision 242)

Agent E, après P2-877. Fichiers prévus et « Fini quand » : fiche B du § 5 de `agent/specs/P2-847.md`. Seulement le nom en capitales ; la casse de titre est mesurée à part par P2-884.

### P2-879 (décision 242)

Agent E, après P2-845 et P2-877 (mêmes fichiers). Fichiers prévus et « Fini quand » : fiche A du § 5 de `agent/specs/P2-847.md`.

### P2-880 (décision 242)

Agent B. Rapport dans `agent/specs/P2-880.md`, aucun code. Partir de la règle actuelle (`LIMITES.md` § 5.2.1) et du tableau du § 3.2 de `agent/specs/P2-871.md`. Au moins deux options, chacune avec un sur-masquage mesuré par un prototype non versionné sur la prose du dépôt et les jeux de `bench/etat.sh`, et l'effet sur les listes où une ligne finit par un code postal. Principe : une fuite est pire qu'un masquage en trop. Finir par des fiches `code` prêtes à copier.

### P2-881 (décision 242)

Agent D. Fichiers prévus : `packages/ecluse_{core,audit,ingest,lexique,reference,reid}/CHANGELOG.md`, rien d'autre. Une section « Non publié » par paquet, entrées tirées de PR réellement fusionnées et vérifiées (numéro cité), les changements de comportement en premier ; pas d'exhaustivité, dix entrées au plus. Aucune date de version : elle appartient au mainteneur. **Fini quand** : `dart pub publish --dry-run` n'avertit plus sur le CHANGELOG dans les six paquets.

### P2-882 (décision 242)

Agent D. Rapport dans `agent/specs/P2-882.md` ; rien n'est corrigé. Valeurs synthétiques, graine fixe, 200 par type et par endroit de coupure ; `Ecluse.redact` d'abord, puis un échantillon de vrais PDF fabriqués (reportlab et LibreOffice) lus par `ingestFile`, pour dire quelles coupures un PDF produit réellement. L'adresse est déjà mesurée (`agent/specs/P2-871.md` § 3.2) : la citer, ne pas la refaire. Une fiche `code` proposée par type au-dessus de 2 % en clair.

### P2-883 (décision 242)

Agent A. Fichier prévu : `LIMITES.md`. Sources : `agent/specs/P2-857.md`, `agent/specs/P2-847.md`, `agent/specs/P2-871.md` § 3.2. Dire que les taux sont ceux de témoins synthétiques, pas des fréquences réelles. Les limites sur les prénoms seront corrigées après P2-877 à P2-879 : les écrire dans un paragraphe distinct, facile à retirer. Compléter un paragraphe existant plutôt que d'en créer un.

### P2-884 (décision 242)

Agent F. Rapport dans `agent/specs/P2-884.md` ; prototype non versionné, aucun code livré. Chiffrer, pour plusieurs seuils d'effectif INSEE, le gain (300 tirages, graine 42) et les masquages à tort sur la prose du dépôt, les jeux de `bench/etat.sh` et 200 phrases « mot capitalisé + mot qui est aussi un prénom ». Conclure par un seuil proposé ou par « ne pas faire ».

### P2-885 (décision 243)

Agent C, **après P2-875 et avant P2-866** : fuite de nom, tu l'as trouvée et mesurée. Fichiers autorisés : `packages/ecluse_redact/lib/src/heuristics/casse.dart` et son test, rien d'autre dans `ecluse_redact`. « Fini quand » : § 4 de `agent/specs/P2-860.md`. Ajouter au contrôle les autres règles qui dépendent de la casse (capitales, adresses, établissements) : aucun document moins masqué. Passe par la sonde.

### P2-886 (décision 243)

Agent D. Rapport dans `agent/specs/P2-886.md`, rien n'est corrigé. Chemin `Ecluse.redact` ; noms inventés par syllabes, graine fixe, 200 par cas ; civilités « mme », « m. », « mlle », « dr », « monsieur », « madame » ; un, deux et trois mots de nom ; prénom connu ou non. Dire d'abord si `LIMITES.md` décrit déjà le cas. Une fiche `code` proposée au-dessus de 2 % en clair, avec le coût en masquages à tort à mesurer.

### P2-887 (décisions 243 et 248)

Agent gratuit (G). Fiche réduite : le premier passage n'a rien produit. **Deux fichiers seulement** : `packages/ecluse_core/lib/src/detectors/adeli_detector.dart` et `packages/ecluse_core/lib/src/candidats_ecartes_devant_date.dart`, plus la ligne de statut de P2-887 dans `agent/QUEUE.md`.

- Ajouter un commentaire `///` d'une à deux lignes au-dessus de chaque membre public qui n'en a pas (constructeur, getter, champ, méthode). Dire à quoi il sert ; ne rien affirmer qui ne se lise dans le code.
- Aucune ligne de code modifiée.
- **Fini quand** : `git diff` ne montre que des lignes `///` ajoutées ; `melos run format`, `melos run analyze` et `melos run test` passent.

### P2-888 (décision 243)

Agent gratuit (G). Fichiers autorisés : `agent/specs/P2-888.md`, `bench/liens_md.py` (bibliothèque standard de Python seulement) et la ligne de statut de P2-888. Vérifier les liens relatifs et les ancres de titres ; ne tester aucune adresse web. Rapport : nombre de liens vérifiés, tableau des liens cassés (fichier, ligne, cible), limites du script. Aucun fichier `.md` existant n'est corrigé.

### P2-889 (décision 244)

Agent F. Fichiers autorisés : `bench/ner_ouverts/`, `bench/requirements-ner.txt`, un test `bench/test_ner_ouverts.py` ; aucune ligne de `packages/`. Reprend la fiche P2-625, écrite pour être lancée là où Hugging Face est accessible (poste Windows du mainteneur, ou session cloud si l'hôte est autorisé).

- Deux commandes : `telecharger` (révisions épinglées, empreinte SHA-256 vérifiée, refus si elle diffère ; modèles hors du dépôt et ignorés par git) et `mesurer` (aucun appel réseau, à forcer dans le script). Une révision ou une empreinte que tu ne peux pas lire se laisse vide, avec un refus explicite : jamais inventée.
- Mêmes corpus, même format et même scoreur que `bench/ner_predict.py` et `bench/ner_predictions.md` : réutiliser, ne pas recopier. Seuil de confiance choisi sur une graine différente de 42, puis mesuré une fois sur la graine 42.
- Sortie : un tableau par modèle, `Ecluse.redact` seul, et l'union des deux ; fuite au caractère, faux positifs sur le témoin, temps par document, mémoire, taille sur disque ; fuites de noms d'`Ecluse.redact` rattrapées.
- **Fini quand** : les tests passent sans réseau avec un faux modèle ; un mode d'emploi de dix lignes au plus pour Windows, commandes prêtes à copier, sans supposer un shell Unix.

### P2-890 (décision 244)

Agent F. Rapport dans `agent/specs/P2-890.md`, aucun code. Candidats au moins : `fastino/gliner2-privacy-filter-PII-multi`, OpenAI Privacy Filter, `E3-JSI/gliner-multi-pii-domains-v1`, plus tout candidat français trouvé. Chaque ligne est lue sur la page de l'éditeur, avec la date ; sinon « non vérifié ». Rappel : la licence des **données** d'entraînement compte autant que celle des poids. Voies d'exécution depuis Dart sans Flutter : `dart:ffi` avec onnxruntime compilé localement ou binaire versionné (section « Bibliothèques natives » de `CLAUDE.md`), processus local séparé, ou aucune. Finir par un classement et les décisions à prendre par le mainteneur.

### P2-891 (décision 244)

Agent B. Rapport dans `agent/specs/P2-891.md`, rien n'est corrigé. Corpus et scoreur de `bench/ner_predictions.md`, 400 documents par corpus, graine 42. Donner la fuite au caractère de `main` par type (nom, adresse, établissement), et la comparer à la référence de P2-02 et à celle de P2-89. **Question centrale** : le critère A demande 5 points de fuite en moins ; si la fuite restante est déjà proche de 5 points ou en dessous, même un NER parfait échouerait. Le dire, et proposer un critère de remplacement chiffré, sans le décider. Donner aussi la liste des formes de noms encore en clair : c'est elle qu'un NER doit rattraper.

### P2-892 (décision 245)

Agent D, **en premier**. Fichiers autorisés : `bench/generate_corpus_decision_ner.py`, son test, `agent/specs/P2-892.md`. Aucune ligne de `packages/`.

- Pourquoi : sur les corpus flous actuels, `Ecluse.redact` ne laisse plus rien en clair (0 / 1 677 et 0 / 1 082). Aucun modèle ne peut donc y montrer un gain.
- Écrire d'abord les situations, sans lire les détecteurs ni les listes de prénoms : transmissions, courriers, mails, comptes rendus de réunion, plannings, en santé, médico-social, juridique et RH. Noms et adresses synthétiques variés (prénoms rares ou étrangers, noms composés, nom seul, surnom, ordre inversé), au moins 30 gabarits qui ne reprennent aucun gabarit existant. Un témoin sans donnée personnelle, de même style et de même taille.
- 400 documents par corpus, graine 42 pour la décision, graine 7 pour le réglage ; format de `bench/ner_predictions.md`.
- **Ne pas trier** les documents pour ne garder que ceux où Écluse fuit : publier le taux tel qu'il sort. S'il est nul, le dire.
- **Fini quand** : fuite au caractère d'`Ecluse.redact` par type et par famille, faux positifs sur le témoin, dix exemples synthétiques en clair ; empreinte SHA-256 des corpus écrite dans le rapport. Le corpus ne change plus ensuite.

### P2-893 (décision 245)

Agent F, après P2-889 et P2-892. Fichiers autorisés : `bench/ner_ouverts/`, `bench/requirements-ner.txt`, `bench/test_ner_ouverts.py`. **Fini quand** : les trois modèles se lancent sur les corpus flous et sur celui de P2-892, testés avec un faux modèle sans réseau ; l'empreinte du corpus est vérifiée avant la mesure ; le mode d'emploi reste en dix lignes.

Ajout de la décision 250 : le seuil de confiance de chaque modèle se choisit sur la graine 7, comme celui qui **réduit le plus la fuite de l'union parmi les seuils qui touchent au plus 1 % des documents témoins** ; si aucun seuil n'y arrive, le dire et rendre le seuil le plus proche. Le rapport donne, sur la graine 42, une ligne par condition de la décision 250 avec « tenu » ou « non tenu », et la fuite par forme de nom, Écluse seule et union.

### P2-894 (décision 245)

Agent B. Fichiers prévus et « Fini quand » : fiche 1 du § 5 de `agent/specs/P2-856.md`. Témoins obligatoires : phrases contenant « arobase », « point », « tiret » sans adresse. Passe par la sonde.

### P2-895 (décision 245)

Agent A. Rapport dans `agent/specs/P2-895.md`, rien n'est corrigé. Chemin `Ecluse.redact`, 200 valeurs synthétiques par forme, graine 42, clés calculées ; pour chaque forme, le même texte sans erreur d'OCR comme témoin. Classer par gravité et par vraisemblance ; une fiche `code` proposée pour les deux premières, avec son risque de masquage à tort.

### P2-896 (décision 245)

Agent A. Fichiers prévus : le message de `ignored_parts` dans `packages/ecluse_demo/` et son test ; `LIMITES.md` § 4. **Fini quand** : le message cite notes, commentaires et suivi des modifications ; `LIMITES.md` dit que le texte supprimé, déplacé et les commentaires ne sont pas lus, que le texte inséré l'est, et que le `.docx` n'avertit pas pour le suivi des modifications.

### P2-897 (décision 246)

Agent C, après P2-885. Fichiers prévus : `packages/ecluse_ingest/lib/src/odt_xml.dart` et un test. Sauter `office:binary-data` où qu'il soit, avec la mécanique de P2-875. **Fini quand** : aucun caractère du base64 dans le texte rendu (image dans un paragraphe, dans une cellule, dans un en-tête) ; `images_non_traitees` reste levé ; texte identique pour un `.odt` sans image ; même vérification écrite en test pour `.ods`, corrigée dans la même PR si le défaut y est.

### P2-898 (décision 246)

Agent D. Fichiers prévus : `packages/ecluse_ingest/test/exemple_ingest_test.dart` et le test équivalent d'`ecluse_redact`. Délai propre à ces tests, qui lancent un second processus Dart ; aucun autre test modifié.

### P2-899 (décision 247)

Agent B, **en premier** : c'est la forme la plus ordinaire d'un formulaire. Chemin `Ecluse.redact`, 200 cas par forme, graine 42, noms qui ne figurent dans aucune liste d'Écluse pour la moitié. Restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon livrer la variante la plus étroite et chiffrer le reste. Passe par la sonde. Témoins propres à cette tâche : « Nom : » suivi d'un produit, d'un service, d'un établissement, d'un fichier, d'un champ vide ou de « voir ci-dessous ». Le nom de la ligne suivante n'est pas pris si l'étiquette est vide.

### P2-900 (décision 247)

Agent B, après P2-899. Chemin `Ecluse.redact`, 200 cas par forme, graine 42, noms qui ne figurent dans aucune liste d'Écluse pour la moitié. Restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon livrer la variante la plus étroite et chiffrer le reste. Passe par la sonde. Témoins : initiales d'unités et de listes (« A. Bilan », « B. Traitement », « T. Haute »), « Prof. » suivi d'un mot courant. Une PR par forme si l'une des deux bloque.

### P2-901 (décision 247)

Agent E, avant P2-878. Chemin `Ecluse.redact`, 200 cas par forme, graine 42, noms qui ne figurent dans aucune liste d'Écluse pour la moitié. Restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon livrer la variante la plus étroite et chiffrer le reste. Passe par la sonde. Liste fermée de métiers du soin, du social, du droit et des RH. Témoins : « L'infirmière Coordinatrice », « Médecin Traitant », métier suivi d'une commune, d'un établissement, d'un jour ou d'un mois.

### P2-902 (décision 247)

Agent E, **en premier**. Rapport de sonde de #1363. Chemin `Ecluse.redact`, 200 cas par forme, graine 42, noms qui ne figurent dans aucune liste d'Écluse pour la moitié. Restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon livrer la variante la plus étroite et chiffrer le reste. Passe par la sonde. Garder 0 / 200 en clair dans « Vu Allard hier. ». Dire comment la colonne est reconnue comme une colonne de personnes ; dans le doute, continuer à masquer.

### P2-903 (décision 247)

Agent C, après P2-897 et P2-877 (fichiers proches). Chemin `Ecluse.redact`, 200 cas par forme, graine 42, noms qui ne figurent dans aucune liste d'Écluse pour la moitié. Restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon livrer la variante la plus étroite et chiffrer le reste. Passe par la sonde. Fichiers : le détecteur de noms concerné et son test, rien d'autre dans `ecluse_redact`. Témoins : prénom en fin de ligne suivi d'une ligne qui commence par un titre, une étiquette, un jour, un verbe à capitale. Une liste de prénoms, un par ligne, ne doit pas fusionner deux personnes.

### P2-904 (décision 247)

Agent F, après P2-906. Chemin `Ecluse.redact`, 200 cas par forme, graine 42, noms qui ne figurent dans aucune liste d'Écluse pour la moitié. Restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon livrer la variante la plus étroite et chiffrer le reste. Passe par la sonde. Fichiers : le détecteur de courriel et son test. Commencer par les coupures que de vrais PDF produisent (`agent/specs/P2-882.md` § 3.1). Le retour à la ligne est dans l'entité et revient à la restauration. Témoins : « @ » isolé, identifiant de réseau social, fin de phrase suivie d'une adresse web.

### P2-905 (décision 247)

Agent A. Fichier prévu : `LIMITES.md`. Taux de phrases construites, à présenter comme tels. Un paragraphe facile à retirer par forme en cours de correction (P2-899 à P2-904).

### P2-906 (décision 247)

Agent F, **en premier, avant P2-904** : le nom de l'hôpital est la première chose qu'on lit dans une démonstration en santé. Fichiers prévus et « Fini quand » : fiches A et B du § 6 de `agent/specs/P2-882.md` ; une PR pour A, B seulement si elle ne retarde pas A. Témoins : « le centre hospitalier ferme », « un centre hospitalier de proximité », « Centre hospitalier de jour », « centre hospitalier de référence ». Restauration exacte ; garde de couverture à 0 document moins masqué. Passe par la sonde.

### P2-907 (décision 247)

Agent D. Fichiers prévus et « Fini quand » : fiche E du § 6 de `agent/specs/P2-882.md`. Une date sans rapport avec une naissance reste intacte. Passe par la sonde.

### P2-908 (décision 248)

Agent E. Rapport dans `agent/specs/P2-908.md`, prototype non versionné. Témoin « civilité + nom + mot ordinaire » (« mme durand présente », « dr martin absent », « m. roux demande »), au moins 400 phrases en familles, la prose du dépôt et les jeux de `bench/etat.sh`. Règle déjà posée par le mainteneur : aucun verbe masqué. Conclure par une règle étroite proposée, ou par « ne pas faire ».

### P2-909 (décision 248)

Agent D. Fichiers prévus : `README.md`, `bench/ARTICLE.md`. Une phrase et un renvoi près de chaque tableau de résultats, sans retirer les chiffres existants : ils portent sur des corpus que nos détecteurs connaissent. Donner la fuite par forme (0 % derrière une civilité, 76,8 % pour un nom seul) plutôt que le seul taux global, et dire que ce n'est pas une estimation en usage réel. Aucune promesse.

### P2-910 (décision 248)

Agent D, après P2-892. Fichiers autorisés : un générateur sous `bench/`, son test, `agent/specs/P2-910.md`. Mêmes règles que P2-892 : écrire les phrases avant d'ouvrir `packages/`, ne rien trier, figer par empreinte, témoin de même style. Écritures ordinaires d'abord (celles d'une secrétaire, d'un infirmier, d'un éducateur), rares ensuite, comptées à part.

### P2-911 (décision 248)

Agent C. Fichiers prévus : le détecteur d'adresses de `packages/ecluse_redact/lib/src/heuristics/` et son test. **Corpus réservé** : `generate_corpus_decision_ner.py` ne sert ni à écrire ni à régler un détecteur (décision 248) ; construire ses propres phrases. 200 cas par forme, graine 42 ; témoins : « rendez-vous rue Haute à 14 h », « de 87 à 90 », « bâtiment C » sans adresse ; restauration exacte ; garde de couverture à 0 document moins masqué ; au plus 10 % de masquages à tort nouveaux. Une PR par forme si l'une bloque. Passe par la sonde.

### P2-885, reprise (décision 249)

Agent C, sur la branche de #1398. Premier verdict bloquant de la sonde : `Signé : J.Martin1` était masqué sur la base et sort en clair (initiale collée au nom, chiffre collé au nom), parce que le texte passe en « minuscules » et que `InitialeLibelleDetector` ne tourne qu'en casse ordinaire.

- Correction conseillée, à vérifier : un jeton à chiffres n'est écarté du jugement de casse que si ses lettres sont toutes des lettres que l'OCR confond avec un chiffre (O, I, l, S, B…) ; « Martin1 » compte de nouveau comme un mot à capitale.
- **Fini quand** : les dix régressions du rapport sont en test et masquées comme sur la base ; les lignes à 0 / 200 de la PR le restent ; les quatre masquages à tort nouveaux du rapport (« l'hôpital de jour en R2 », « Le SSIAD passe pour la B12 »…) sont revus et chiffrés ; garde de couverture à 0 document moins masqué.

### P2-912 (décision 249)

Agent A. Fichier autorisé : `bench/ETAT.md` (exception à la règle « tenu par le pilote »). Lancer `bash bench/etat.sh > etat.log` une fois (environ 25 minutes), comparer section par section, corriger les chiffres et citer la tâche en cause quand elle se retrouve, sinon l'écrire. Ajouter une section courte pour le corpus de P2-892, avec sa réserve. Ne pas réécrire l'historique. **Fini quand** : aucun chiffre du fichier ne contredit le journal ; le nombre d'écarts trouvés et corrigés est dans la PR.

### P2-906, reprise (décision 251)

Agent F, sur la branche de #1412, **en premier**.

- **Décision demandée** : choix A. Retirer la ligne « Centre hospitalier de Saint-Malo. » de `packages/ecluse_redact/test/surmasquages_courants_test.dart`, et elle seule : c'est un établissement, à masquer comme « Centre Hospitalier de Saint-Malo ».
- **Verdict bloquant de la sonde** (1er) : 94 cas où un patronyme masqué sur la base sort en clair, tous avec une espace insécable à cheval sur la fin du nom lu. Cause désignée : `unionAdditive` abandonne un NOM quand les deux lectures diffèrent. Corriger là : **un caractère couvert par l'une des deux lectures reste couvert dans l'union**. Le tester comme une propriété, sur des phrases composées au hasard (graine fixe), pas seulement sur les 94 cas.
- La fiche B (mot-clé puis fin de ligne) devient une tâche à part si elle retarde celle-ci.

### P2-913 (décisions 251 et 252)

Agent C, **en premier, avant tout le reste** : quatre tâches attendent cette règle.

- **Le défaut** : quand deux détections se chevauchent, l'une est gardée et l'autre jetée entière. Les caractères que seule la seconde couvrait sortent en clair. C'est la cause des verdicts bloquants de #1398, #1412 et #1424, et `main` le fait déjà : « habite 12 rue des lilas 25000 besançon a.b@exemple.fr » laisse partir « .b@exemple.fr ».
- **La règle** : après résolution, tout caractère lettre ou chiffre couvert par une entité écartée reste couvert, par l'entité gardée ou par un morceau séparé du type de l'entité écartée. Un identifiant à clé validée garde son étendue exacte.
- **Où** : le dire avant de coder (`resolveOverlaps` dans `ecluse_core`, ou plus haut). #1412 a déjà corrigé `unionAdditive` dans ce sens : même principe, ne pas le dupliquer.
- Fichiers autorisés : `packages/ecluse_core/lib/src/` (résolution des chevauchements), `packages/ecluse_redact/lib/src/ecluse.dart` si nécessaire, leurs tests.
- **Fini quand** : test de propriété sur au moins 20 000 phrases composées au hasard (graine fixe) mêlant noms, adresses, courriels, téléphones, dates, NIR et IBAN collés ou voisins : aucun caractère couvert par une détection retenue avant résolution n'est en clair après ; restauration exacte ; les cas du rapport de sonde de #1398 en test ; garde de couverture à 0 document moins masqué ; coût en temps mesuré, au plus 10 % de plus.
- Un jeton découpé en deux est acceptable ; un caractère en clair ne l'est pas. Passe par la sonde.

### P2-914 (décision 251)

Agent E. Chemin `Ecluse.redact`, 200 cas par forme, graine 42 ; restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon la variante la plus étroite et le reste chiffré. Les corpus `generate_corpus_decision_*.py` sont réservés : ne pas s'en servir. Passe par la sonde. Une donnée ne redevient jamais visible : le mot écarté doit laisser « Solène » et le reste traités comme sur la base d'avant P2-877.

### P2-915 (décision 251)

Agent F, après P2-906. Fichiers autorisés : `bench/ner_ouverts/`, `bench/test_ner_ouverts.py`. Remplace le choix de seuil de P2-893 par celui de la décision 250. Les corpus de `agent/specs/P2-910.md` ne servent qu'à vérifier la condition 3 (aucun recul). **Fini quand** : testé avec un faux modèle ; le rapport se lit sans connaître le script.

### P2-916 (décision 251)

Agent C, après P2-913. Chemin `Ecluse.redact`, 200 cas par forme, graine 42 ; restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon la variante la plus étroite et le reste chiffré. Les corpus `generate_corpus_decision_*.py` sont réservés : ne pas s'en servir. Passe par la sonde. NIR : relire « S » comme 5 seulement si la clé est juste et la longueur exacte. Une PR par forme si l'une bloque.

### P2-917 (décision 251)

Agent D, avec P2-907 (même détecteur). Chemin `Ecluse.redact`, 200 cas par forme, graine 42 ; restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon la variante la plus étroite et le reste chiffré. Les corpus `generate_corpus_decision_*.py` sont réservés : ne pas s'en servir. Passe par la sonde. Essayer aussi « date de naissance » suivie de « : », « du », « le », « est fixée au ». Témoins : dates de rendez-vous, de naissance d'un projet, d'entrée.

### P2-918 (décision 251)

Agent F, après P2-906. Chemin `Ecluse.redact`, 200 cas par forme, graine 42 ; restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon la variante la plus étroite et le reste chiffré. Les corpus `generate_corpus_decision_*.py` sont réservés : ne pas s'en servir. Passe par la sonde. Témoins : « la maison de santé ferme », « une résidence autonomie de proximité », « le CCAS instruit la demande ».

### P2-919 (décision 251)

Agent E, après P2-902, **en priorité ensuite** : c'est le tableau que tout service tient. Chemin `Ecluse.redact`, 200 cas par forme, graine 42 ; restauration exacte ; garde de couverture à 0 document moins masqué ; témoins en familles d'au moins 40, au plus 10 % de masquages à tort nouveaux, sinon la variante la plus étroite et le reste chiffré. Les corpus `generate_corpus_decision_*.py` sont réservés : ne pas s'en servir. Passe par la sonde. Témoins propres : « Agent » chimique, « Patient » rempli par un numéro ou par oui / non. Mesurer les refus nouveaux de tableaux ambigus.

### P2-904, reprise (décision 252)

Agent F, après P2-913, sur la branche de #1424. Premier verdict bloquant : le courriel recollé chasse un téléphone, une adresse, une date ou un IBAN voisin. P2-913 traite la cause ; ensuite, ne recoller que si la ligne suivante ne commence pas par « . », et garder son type à une donnée structurée suivie d'un courriel. Les 44 régressions du rapport sont en test.

### P2-911, reprise (décision 252)

Agent C, après P2-913, sur la branche de #1415. Premier verdict bloquant : « à Vesoul 70000 » et « à Vesoul (70000) » laissent le code postal en clair (200 / 200), alors que `main` le masque. L'adresse doit prendre la commune **et** le code postal qui la suit, avec ou sans parenthèses, virgule ou tiret. Les cas du rapport sont en test.

### P2-920 (décision 252)

Agent E. Chemin `Ecluse.redact`, 200 cas par forme, graine 42 ; restauration exacte ; garde de couverture à 0 document moins masqué. Passe par la sonde. Témoins : les onze familles du rapport de sonde de #1428, 40 cas chacune, au plus 10 % de masquages à tort. Un mot écarté ne doit jamais démasquer un nom : « Des Quorvaux », « Da Silva », « El Amrani », « Van der Meulen » se masquent en entier.

### P2-921 (décision 252)

Agent B, après P2-913. Chemin `Ecluse.redact`, 200 cas par forme, graine 42 ; restauration exacte ; garde de couverture à 0 document moins masqué. Passe par la sonde. Fichiers et découpage : `agent/specs/P2-880.md`. Le coût sur les listes doit rester nul, comme dans la mesure.

### P2-902, reprise (décision 253)

Agent E, sur la branche de #1427, **en premier**. Premier verdict bloquant : des tableaux de personnes sont pris pour des tableaux d'objets (« Nom du patient ; Dosage », « Nom ; Traitement ; Dosage », « Nom ; N° chambre ; Quantité »), et des noms repassent en clair. Dans un service, un tableau « Nom ; Dosage » liste des patients.

- La colonne « Nom » reste une colonne de personnes, quelles que soient les autres colonnes. **Retirer la reconnaissance des tableaux d'objets** ; garder seulement les mots d'état civil et de civilité (« née », « épouse », « veuve », « dit », « alias », « Madame », « Monsieur ») qui n'établissent pas un patronyme.
- Pour les objets, la seule réduction permise : ne pas rattraper **en minuscules** un mot de la cellule qui est un nom commun d'une liste fermée (« gants », « insuline »).
- **Fini quand** : 0 régression sur les cas du rapport, mis en test ; 0 / 200 conservé sur « Vu Allard hier. ».

### P2-922 (décision 253)

Agent D. Rapport dans `agent/specs/P2-922.md`, rien n'est corrigé. Dix textes synthétiques de 100 à 250 mots, écrits comme on les écrit au travail, avant de regarder ce que fait Écluse. Pour chacun : le texte reçu par l'IA, la liste de ce qui reste en clair et de ce qui est masqué à tort. Dire lesquels sont montrables tels quels en rendez-vous. Au plus trois fiches `code` proposées, par gravité.

### P2-923 (décision 253)

Agent F, après P2-906. Chemin `Ecluse.redact`, 200 cas par forme, graine 42 ; témoins de P2-906 ; restauration exacte ; garde de couverture à 0 document moins masqué. Passe par la sonde.

### P2-924 (décision 253)

Agent D. Fichiers prévus : `bench/compare_aleatoire.sh`, `packages/ecluse_redact/tool/compare_aleatoire.dart`, un test Python du comparateur. Compose des phrases à partir de morceaux (noms, établissements, dates, adresses, courriels, téléphones, NIR et IBAN à clé calculée, mots ordinaires) et de séparateurs (espace, insécable, fin de ligne, tabulation, tiret), graine fixe, au moins 25 000 phrases en moins de dix minutes. Sortie : nombre de phrases avec un caractère démasqué, nombre avec plus de masquage, restaurations fausses, et les vingt premiers cas. Le pilote en a essayé une version jetable le 22 décembre : 0 démasqué sur 25 000 pour P2-906, P2-907 et P2-917.

### P2-925 (décision 254)

Agent D, après P2-913. Le détecteur d'adresses est autorisé. Fichiers et « Fini quand » : fiche 1. Chemin `Ecluse.redact` ; `bench/compare_aleatoire.sh origin/main HEAD` à 0 caractère démasqué ; restauration exacte ; garde de couverture à 0 document moins masqué. Passe par la sonde.

### P2-926 (décision 254)

Agent F, après P2-918. Fichiers et « Fini quand » : fiche 2. « Centre médico-psychologique » d'abord : c'est l'en-tête d'un courrier de psychiatrie. Chemin `Ecluse.redact` ; `bench/compare_aleatoire.sh origin/main HEAD` à 0 caractère démasqué ; restauration exacte ; garde de couverture à 0 document moins masqué. Passe par la sonde.

### P2-927 (décision 254)

Agent D. `nom_minuscules_detector.dart` et `name_detector.dart` autorisés pour cette tâche. Fichiers et « Fini quand » : fiche 3. Le nom reste masqué, seul le mot voisin redevient lisible. Chemin `Ecluse.redact` ; `bench/compare_aleatoire.sh origin/main HEAD` à 0 caractère démasqué ; restauration exacte ; garde de couverture à 0 document moins masqué. Passe par la sonde.

### P2-928 (décision 254)

Agent A. Fichiers prévus : `packages/ecluse_demo/web/index.html` et le test de la page. Trois lignes au plus, lisibles par un non-technicien : 100 % sur nos corpus connus ; 33,8 % des caractères de noms et d'adresses encore en clair sur un corpus écrit sans connaître Écluse (P2-892, avant les corrections du 22 décembre) ; 102 personnes et 19 identifiants masqués sur 102 et 19 dans dix textes de travail écrits par un agent (P2-922), 18 lieux sur 29 en clair. Dire que ce ne sont pas des taux en usage réel. Aucune promesse.

### P2-929 (décision 254)

Agent E. Familles du rapport de sonde de #1435, 40 cas chacune, au plus 10 % de masquages à tort. Chemin `Ecluse.redact` ; `bench/compare_aleatoire.sh origin/main HEAD` à 0 caractère démasqué ; restauration exacte ; garde de couverture à 0 document moins masqué. Passe par la sonde.

### P2-930 (décision 255)

Agent A. Fichiers prévus : la recherche de commune du score dans `packages/ecluse_reid/lib/src/` (ou `packages/ecluse_reference/lib/src/` si le défaut y est) et son test. Mesure de la sonde sur #1447 : 30 778 noms de commune essayés dans « Elle habite à X. », 113 calculés sur une autre commune, dont 8 avec un groupe plus grand que la commune écrite, donc un risque sous-estimé. Règle attendue : la graphie exacte (accents compris) l’emporte toujours ; sans elle seulement, la graphie sans accents, et si plusieurs communes répondent, la moins peuplée. **Fini quand** : 0 sur 113 pour les graphies exactes ; aucune sortie d’`Ecluse.redact` ne change ; un test sur Lure, Lemé et « Argences en Aubrac ».

### P2-931 (décision 255)

Agent A. Fichiers prévus : `packages/ecluse_demo/lib/src/server.dart`, `packages/ecluse_demo/web/index.html`, un test. La sonde sur #1447 : avec une pathologie, le panneau annonce « 2 généralisations possibles » et le récit « Rien à généraliser » (332 cas sur 3 000). **Fini quand** : 0 contradiction sur les mêmes 3 000 combinaisons ; aucun texte masqué ne change.

### P2-932 (décision 255)

Agent A. Rapport dans `agent/specs/P2-932.md`. Mesures de départ, sur 2 cœurs : garde de couverture 1 002 s à 1 325 s, `melos run test` environ 16 min. **Fini quand** : les dix fichiers de test et les étapes de la garde les plus lents sont listés avec leur durée, et deux ou trois pistes chiffrées sont proposées, sans perte de contrôle.

### P2-933 (décision 255)

Agent A. Fichier prévu : `LIMITES.md`. Écrire, avec les chiffres des sondes : « Nom : X » seul sur sa ligne masque aussi un produit ou un logiciel ; un mot à majuscule derrière « CCAS de » ou « Ehpad de » ; « mot@mot net » ; date ou quantité collée après un NIR ou un IBAN, masquée en téléphone. Corriger la phrase sur l’e-mail dicté, qui n’est plus juste avec « @ ». **Fini quand** : chaque phrase est vérifiée en l’exécutant avec `Ecluse.redact`.

### P2-934 (décision 255)

Agent D. Fichiers prévus : `nom_minuscules_detector.dart` et un test. **Fini quand** : 0 / 60 en clair (salut, bonjour, coucou, hello, cher, merci × 10 prénoms) ; « bonjour à tous, », « merci beaucoup, » inchangés ; prénoms qui sont aussi des mots courants comptés à part ; 0 document moins masqué ; comparaison aléatoire jointe.

### P2-935 (décision 255)

Agent D. Fichiers prévus : `name_detector.dart` et un test. **Fini quand** : 0 / 50 salutation masquée, tous les noms restant masqués ; « CHER » et « RE » suivis d’un prénom restent masqués ; aucun mot démasqué hors salutations.

### P2-936 (décision 255)

Agent F. Fichiers prévus : `etablissement_detector.dart` et un test. **Fini quand** : 0 / 200 par forme ; témoins (40 par famille) à 10 % au plus ; 0 document moins masqué ; comparaison aléatoire jointe.

### P2-937 (décision 255)

Agent F. Mêmes fichiers et même « Fini quand » que P2-936.

### P2-938 (décision 255)

Agent E. Fichiers prévus : `prenom_insee_detector.dart` et son test. **Fini quand** : 0 / 200 ; « Prénom LE/LA SIGLE » et « Prénom DE LA commune » en familles d’au moins 40, 10 % de masquages nouveaux au plus ; 0 document moins masqué.

### P2-939 (décision 255)

Agent E. Mêmes fichiers. **Fini quand** : 0 / 200 ; titres et sigles en capitales sans nom de personne en famille d’au moins 40, 10 % au plus ; aucun caractère moins masqué. Traiter dans la même PR l’ancienne liste d’étiquettes devant un prénom rare (« PATIENTE Solène ») : 157 / 200 prénoms en clair, l’étiquette restant lisible.

### P2-940 (décision 255)

Agent B. Rapport dans `agent/specs/P2-940.md`. **Fini quand** : au moins 120 cas synthétiques par forme, part en clair et témoins ; rien n’est corrigé.

### P2-941 (décision 255)

Agent C. Fichiers prévus : `packages/ecluse_core/lib/src/resolver.dart` et un test. Reste de P2-913 : 11 des 110 documents plus masqués, 12 / 12 après une clé 01 à 09. Une date de naissance reste masquée. **Fini quand** : ces dates et quantités redeviennent lisibles ; `compare_aleatoire.sh` ne montre aucun caractère démasqué hors de ces cas, chacun nommé. Si les deux ne tiennent pas ensemble, s’arrêter et le dire : le sur-masquage est accepté.

### P2-942 (décision 256)

Agent F. Fichiers prévus : `etablissement_detector.dart` et un test. Vu par #1460 : la classe de lettres du détecteur ignore « œ », « Œ », « æ », « Æ ». Chercher la même omission dans les autres détecteurs et la lister dans la PR, sans la corriger. **Fini quand** : 0 / 40 noms à « œ » ou « æ » coupés (établissement, puis ville) ; 0 document moins masqué ; `compare_aleatoire.sh` jointe.

### P2-943 (décision 256)

Agent C. Fichiers prévus : `adresse_detector.dart` et un test. La première version masquait à tort 63 témoins sur 99 (« Lieu-dit : Néant », « HAMEAU FERMÉ POUR TRAVAUX »). Exiger une ancre : une étiquette d’adresse, une voie, un code postal ou une commune connue sur la même ligne ou la suivante. **Fini quand** : la part fermée est chiffrée par forme (200 cas) ; témoins (40 par famille) à 10 % au plus, sinon s’en tenir à la variante la plus étroite et chiffrer le reste ; 0 caractère démasqué.

### P2-944 (décision 256)

Agent F. Fichiers prévus : `email_detector.dart` et un test. Retirer la règle « jamais si la ligne suivante commence par un point » devant « @ », comme #1424 le recommande : P2-913 couvre déjà les régressions qu’elle évitait. **Fini quand** : 0 / 200 ; les 44 cas de la sonde restent masqués ; témoins comptés avant et après ; 0 caractère démasqué.

### P2-945 (décision 256)

Agent C. Fichiers prévus : `cout_helper_test.dart` et `support/cout.dart` des paquets concernés, aucun fichier de `lib/`. Les essais « volontairement quadratique » et « cubique » mesurent un temps réel : les rejouer sur l’horloge simulée de P2-389. Le seuil de `expectCroissanceLineaire` ne bouge pas et aucun test n’est retiré ni ignoré. **Fini quand** : un coût quadratique simulé est refusé à coup sûr, un coût linéaire accepté ; 20 exécutions de suite vertes avec un processeur chargé ; les autres tests de coût, qui mesurent le vrai code, inchangés.

### P2-946 (décision 256)

Agent D. Fichiers prévus : `nom_minuscules_detector.dart` et un test. **Fini quand** : 0 / 60 sur trois formes ; prénoms qui sont aussi des mots courants comptés à part (« merci pierre », « cher client », « bonjour rose ») ; témoins à 10 % au plus, sinon la variante la plus étroite ; 0 document moins masqué ; comparaison aléatoire jointe.

### P2-947 (décision 256)

Agent A. Fichier prévu : `LIMITES.md`. Compléter la section de P2-933, exemples exécutés sur `main` : établissement à article (« Ehpad La Pharmacie », « pharmacie Les Vacances »), « cher » et « merci » devant un homonyme de prénom, fin de ligne avant un courriel coupé, établissement près d’une date mal lue. Écrire aussi ce qui reste en clair : « service des X » hors noms de nature, lieu-dit, courriel coupé avant le point. **Fini quand** : chaque exemple a été exécuté et sa sortie recopiée.

### P2-948 (décision 256)

Agent gratuit (G). Fichiers autorisés : `agent/specs/INDEX.md` et la ligne de statut de P2-948. Un tableau : fichier (lien relatif), titre exact de sa première ligne, une phrase tirée du rapport. Ne rien inventer : si le rapport ne donne pas de conclusion, écrire « sans conclusion ». Aucun autre fichier modifié. **Fini quand** : le nombre de lignes du tableau est égal au nombre de `.md` du dossier, hors l’index, et les deux nombres sont donnés.

### P2-949 (décision 257)

Agent C, EN PREMIER. Fichiers prévus : `packages/ecluse_core/lib/src/resolver.dart` et un test ; si la cause est dans le détecteur de téléphone, le dire et le corriger là. Vu par #1459 : « NIR … 05 06 39 98 41 27 » laisse « 27 » lisible, le numéro étant lu à partir de la clé. **Fini quand** : 0 / 200 (clés 01 à 09, trois écritures du téléphone, derrière un NIR et un IBAN) ; les dates rendues lisibles par P2-941 le restent ; aucun autre caractère démasqué.

### P2-950 (décision 257)

Agent F. Fichiers prévus : `etablissement_detector.dart` et un test. Types : Ehpad, CCAS, C.H., Association, unité, pharmacie ; guillemets français, droits et courbes. **Fini quand** : 0 / 200 par type ; témoins (40 par famille) à 10 % au plus ; 0 document moins masqué ; comparaison aléatoire jointe.

### P2-951 (décision 257)

Agent F. Fichiers prévus : un générateur sous `bench/`, son test, `agent/specs/P2-951.md`. Écrire les phrases SANS lire les détecteurs, comme P2-892. Départ : 47 à 60 sur 60 sur des phrases artificielles (#1453, #1454). **Fini quand** : au moins 200 phrases ordinaires de travail, taux par type, dix exemples ; rien n’est corrigé.

### P2-952 (décision 257)

Agent A. Fichiers prévus : `bench/garde_couverture.sh` et son test. Piste 1 de `agent/specs/P2-932.md`. Aucun jeu ni contrôle retiré ; une compilation qui échoue rend le code 2. Exécutables hors du dépôt. **Fini quand** : mêmes comptes sur les 75 jeux avant et après, durées des deux mesurées sans autre charge, et un moteur volontairement affaibli est toujours détecté.

### P2-953 (décision 257)

Agent D. Fichiers prévus : `adresse_detector.dart` et un test. Rue, chemin, impasse, avenue, boulevard, suivis d’une particule et d’un nom. **Fini quand** : 0 / 200 ; témoins numérotés (« 3 chemin de fer », « 2 rue à sens unique ») à 10 % au plus, sinon s’arrêter et garder la limite ; 0 document moins masqué ; comparaison aléatoire jointe.

### P2-919, reprise (décision 257)

Agent E, sur la branche de #1462. Contrôle du pilote, 15 000 textes composés (tableaux, graine 257) : aucune restauration fausse, 1 931 textes plus masqués, mais **9 où un nom masqué par `main` ressort en clair**. La cellule nouvellement lue découpe un empan qui débordait sur la cellule voisine : avec un en-tête « Service ; NIR ; patient ; NIR » en tabulations, la ligne « … ; CARRÉ Jean ; Le Goff » était masquée en entier, « Le Goff » redevient lisible. Un masquage dû au hasard reste un masquage : la passe ajoutée doit faire l'**union** avec les empans existants, jamais les raccourcir. Seconde question : 270 textes de plus sont refusés (`TableauAmbiguException`). Dire de quelles formes ils viennent et ne garder que les refus voulus par la règle 4. **Fini quand** : 0 caractère démasqué sur ces formes, mises en test ; refus nouveaux comptés et expliqués.

### P2-954 (décision 258)

Agent B. Fichiers prévus : `packages/ecluse_redact/lib/src/email_dicte.dart` et un test. Proposition 1 de `agent/specs/P2-940.md`. **Fini quand** : `local_un_seul_mot` et `local_colle` à 0 / 160 ; témoins de prose (« taper arobase puis … point fr ») en famille d’au moins 40 phrases différentes, 10 % au plus ; 0 caractère démasqué ; comparaison aléatoire jointe.

### P2-955 (décision 258)

Agent B. Mêmes fichiers, proposition 2 de `agent/specs/P2-940.md`. **Fini quand** : `point_domaine_perdu`, `point_local_perdu` et `tous_points_perdus` à 0 / 160, mêmes témoins.

### P2-956 (décision 258)

Agent B. Mêmes fichiers, proposition 3 de `agent/specs/P2-940.md`. **Fini quand** : les cinq formes à 0 / 160, mêmes témoins.

### P2-957 (décision 258)

Agent B. Fichiers prévus : `name_detector.dart` et un test. Ancre possible : un verbe conjugué ou une ponctuation de fin derrière le patronyme. **Fini quand** : la part fermée est chiffrée ; témoins (« A. Bilan », « hépatite B. Contrôle », listes numérotées par des lettres, 40 par famille, écrits avant la règle) à 10 % au plus, sinon la variante la plus étroite ; 0 caractère démasqué ; comparaison aléatoire jointe.

### P2-958 (décision 258)

Agent E. Rapport dans `agent/specs/P2-958.md`, rien n’est corrigé. Le pilote compte 348 refus nouveaux sur 20 000 textes composés. **Fini quand** : les formes refusées sont classées avec un exemple synthétique chacune, la part qui vient d’un vrai tableau bien formé est chiffrée, et le message affiché par la démo est recopié.

### P2-921, reprise (décision 258)

Agent B, sur la branche de #1471. L'arrêt était justifié : le contrôle du pilote retrouve le défaut, 2 textes sur 20 000 (« 70112⏎Saint⏎Malo vasseur » : « vasseur », masqué par `main`, ressort en clair). `packages/ecluse_redact/lib/src/ecluse.dart` et `normalisation_du_texte.dart` sont autorisés pour lire avec et sans recollement et garder l'**union**, comme P2-919 le fait avec `unionAdditive`. La seconde lecture ne se fait que si un recollement a eu lieu, pour ne pas doubler le coût ordinaire. **Fini quand** : 0 lettre ni chiffre démasqué (ce cas et « solène martin … place du⏎Marché » en test) ; les trois coupures restent à 0 / 200 ; coût mesuré avec et sans coupure.

### P2-959 (décision 259)

Agent E. Fichiers prévus : `prenom_insee_detector.dart` et son test. Reste de P2-938. **Fini quand** : la part fermée est chiffrée par particule et par casse ; « Prénom DE LA commune », « Prénom DU SERVICE » et « Prénom de Vesoul » en familles de 40, écrites avant la règle, à 10 % au plus, sinon la variante la plus étroite ; 0 caractère démasqué ; comparaison aléatoire jointe.

### P2-960 (décision 259)

Agent E. Fichiers prévus : `prenom_insee_detector.dart`, `name_detector.dart` et un test. **Fini quand** : 0 / 200 quand le nom complet est dans le même texte ; un nom qui est aussi un mot courant (« LE BUREAU ») compté à part ; 0 caractère démasqué ; comparaison aléatoire jointe.

### P2-961 (décision 260)

Agent F. Fichiers prévus : `etablissement_detector.dart` et un test ; corpus de P2-951. Règle qui RETIRE du masquage, donc prudente : écrire d’abord un corpus positif (vrais noms à article, en minuscules et en capitales, 40 par type) et le montrer inchangé. Le débordement après le nom (28 / 240) est compris. **Fini quand** : la baisse est chiffrée sur les 240 phrases ; 0 nom d’établissement démasqué sur le corpus positif, à la garde et à `compare_aleatoire.sh`. Sinon, s’arrêter : le sur-masquage est accepté.

### P2-962 (décision 260)

Agent D. Rapport dans `agent/specs/P2-962.md`, rien n’est corrigé. Liste de départ : description de #1480. Noms, voies, communes et prénoms à « œ » (« Mme Lebœuf », « rue du Sacré-Cœur », « Lœiz »). **Fini quand** : 200 cas synthétiques par forme et par détecteur, part en clair, et une fiche proposée par défaut réel.

### P2-963 (décision 260)

Agent A. Fichier autorisé : `bench/ETAT.md`. Même méthode que P2-912 : `etat.sh` en entier, sans autre charge, puis `controle_etat.py`. **Fini quand** : 0 écart ; chaque hausse d’un masquage à tort est rattachée à une tâche, ou dite « non retrouvée ».

### P2-964 (décision 261)

Agent B, EN PREMIER. Fichiers prévus : `name_detector.dart` et un test. Vient de P2-900 : le nom lu derrière « Prof » traverse une tabulation ou une espace et avale une civilité ou un titre (« Prof Vasseur Dr Quenelle »). S’arrêter devant toute civilité, tout titre et toute tabulation. **Fini quand** : 0 / 200 en dossier de deux pièces ; 0 caractère démasqué dans un texte seul ; mesures de P2-900 inchangées.

### P2-965 (décision 261)

Agent A. Fichiers prévus : `bench/compare_aleatoire.sh`, son composeur et leurs tests. Un nom masqué dans la pièce 1 et repris seul dans la pièce 2 : c’est la forme des défauts de P2-919 et P2-921, qu’aucun contrôle d’un texte seul ne voit. Ajouter tableaux, adresses et courriels coupés, e-mails dictés, salutations, titres. **Fini quand** : le mode dossier rejoué entre `a596cfe` et `0b79b94` retrouve le défaut de P2-919 ; graine et durée données.

### P2-966 (décision 261)

Agent E, EN PREMIER. Fichiers prévus : le serveur et la page d’`ecluse_demo`, et un test. Règle 4 : `/api/apercu` et `/api/process` répondent 500 sans motif sur `TableauAmbiguException`. Rendre un refus 4xx, un motif fixe en français courant et la marche à suivre, sans aucune valeur du texte. **Fini quand** : les deux routes et l’affichage sont testés, et aucun mot du tableau n’apparaît dans la réponse ni dans le journal.

### P2-967 (décision 261)

Agent E. Fichiers prévus : `prenom_insee_detector.dart` et un test. Relevé de la sonde sur #1492. Écarter seulement un mois suivi d’une année ou précédé d’un jour. Corriger aussi le prénom masqué à moitié (« Solène2 » : « Sol » pris, « ène2 » lisible). **Fini quand** : « DATE + mois + année » à 0 / 24 ; « PATIENTE Mai », « ALLARD DATE Avril » restent masqués ; 0 nom démasqué ; comparaison aléatoire jointe.

### P2-968 (décision 261)

Agent C. Fichiers prévus : `telephone_detector.dart` et un test. Reste de P2-949. **Fini quand** : 0 / 200 ; dates suivies de nombres (« 01/1999 04 54 ») en famille de 40 à 10 % au plus ; 0 caractère démasqué.

### P2-969 (décision 261)

Agent E. Fichiers prévus : le lecteur de tableaux d’`ecluse_redact` et un test. Mesure : `agent/specs/P2-958.md`. Un guillemet au milieu ou à la fin d’une cellule sans guillemet ouvrant est un caractère ordinaire ; tout autre cas ambigu reste refusé (règle 4). **Fini quand** : 0 / 400 refus, aucune donnée en clair dans ces tableaux, les refus voulus inchangés.

### P2-970 (décision 261)

Agent B. Fichiers prévus : `email_dicte.dart` et un test. Restes de P2-954 et P2-955 : `point_local_perdu` et `tous_points_perdus`, partie locale déjà ponctuée (« marie.durand », « O’Brinaquin »). Toute forme ajoutée est une expression SÉPARÉE, jamais une branche de plus. **Fini quand** : 0 / 160 par forme ou la part fermée chiffrée ; deux adresses dictées de suite testées ; 0 caractère démasqué.

### P2-971 (décision 262)

Agent D. Fichiers prévus : `adresse_detector.dart` et un test. Méthode : une seconde lecture avec « é » à la place de « œ », UNIE à la première, comme P2-942 ; ne pas élargir la classe de lettres. **Fini quand** : 0 / 200 avec et sans code postal ; 0 caractère démasqué, texte seul et dossier de deux pièces ; comparaison aléatoire jointe.

### P2-972 (décision 262)

Agent D. Fichiers prévus : `metier_patronyme_detector.dart` et un test. Méthode : une seconde lecture avec « é » à la place de « œ », UNIE à la première, comme P2-942 ; ne pas élargir la classe de lettres. **Fini quand** : 0 / 200 ; 0 caractère démasqué, texte seul et dossier de deux pièces.

### P2-973 (décision 262)

Agent B. Fichiers prévus : `name_detector.dart` et un test. Méthode : une seconde lecture avec « é » à la place de « œ », UNIE à la première, comme P2-942 ; ne pas élargir la classe de lettres. **Fini quand** : 0 / 200 ; 0 caractère démasqué, texte seul et dossier de deux pièces ; comparaison aléatoire jointe.

### P2-974 (décision 262)

Agent C. Fichiers prévus : le détecteur touché par P2-885 et un test. Relevé dans `bench/ETAT.md` (P2-963). Règle qui RETIRE du masquage : exiger derrière le code une commune connue ou un mot à majuscule. **Fini quand** : la baisse est chiffrée sur les 5 000 documents ; les cas gagnés par P2-885 restent masqués ; 0 caractère d’adresse démasqué, sinon s’arrêter et garder la limite.

### P2-975 (décision 262)

Agent E. Fichiers prévus : `sas_server.dart` et un test. Il répond encore « Échec du masquage. » (500). Même motif fixe et même code 422 que P2-966, sans aucune valeur du texte. **Fini quand** : la route est testée, et aucun mot du tableau n’est dans la réponse ni dans le journal.

### P2-976 (décision 263)

Agent B, EN PREMIER. Fichiers prévus : `name_detector.dart` et un test. `compare_aleatoire.sh --dossiers --n 12000 --graine 263 a596cfe HEAD` montre encore une vingtaine de pièces où un patronyme masqué avant P2-900 est lisible : « Prof. Lucie Durand Matin » puis « Le traitement de Durand est prêt. » ; « Prof Pierre Le Goff Pierre Allard » ; « Prof. Nadia Vuillemot la Lucie N’Diaye ». Et « Dr X⇥Mme Y », « Prof N’Diaye Mme Roussel-Tissot Mme Durand » : la civilité suivante est avalée. **Fini quand** : 0 patronyme démasqué contre `a596cfe` à cette commande (graines 263 et 976 ; les titres et salutations peuvent l’être) ; 0 contre `main` ; mesures de P2-900 et P2-964 inchangées.

### P2-977 (décision 263)

Agent C. Fichiers prévus : `telephone_detector.dart` et un test. Relevé dans #1499 : « 27 » reste lisible après « 03/05 », « 41 27 » après « 09 30 ». Forme courante dans une note. Additif : une lecture de plus qui commence au 0 du vrai numéro. **Fini quand** : 0 / 200 par forme (« / », « . », espace, « h ») ; dates suivies de nombres sans téléphone en famille de 40 à 10 % au plus ; 0 caractère démasqué, texte seul et dossiers.

### P2-978 (décision 263)

Agent E, EN PREMIER. Fichiers prévus : `prenom_insee_detector.dart` et un test. Reste de P2-939, relevé dans #1498. **Fini quand** : 0 / 200 sur prénoms à é, è, ë, ï, ç, en casse de titre et en capitales ; témoins de P2-939 inchangés ; 0 caractère démasqué, texte seul et dossiers.

### P2-979 (décision 263)

Agent A. Fichier prévu : `LIMITES.md`. Même méthode que P2-947, exemples exécutés. Masquages à tort : établissement entre guillemets sur un mot inconnu (120 / 180), nom fini par un trait d’union en bout de ligne, « mot arobase domaine point fr », date courte suivie d’une heure. En clair : « Camille⏎Durand », guillemets simples, « Prénom DE NOM ». Retirer toute ligne devenue fausse. **Fini quand** : chaque exemple a été exécuté et sa sortie recopiée.

### P2-980 (décision 263)

Agent A. Rapport dans `agent/specs/P2-980.md`, rien n’est corrigé ni publié. `dart pub publish --dry-run` par paquet sur une copie hors du dépôt où `publish_to` est retiré : erreurs et avertissements recopiés, ordre de publication selon les dépendances, licences manquantes, exemple minimal exécuté depuis un projet vide. Lire d’abord les tâches et specs déjà faites sur ce sujet. **Fini quand** : un tableau par paquet et la liste ordonnée des corrections, celles réservées au mainteneur à part.

### P2-981 (décision 264)

Agent F, EN PREMIER. Fichiers prévus : un générateur sous `bench/`, son test, `agent/specs/P2-981.md`. Chaque règle de la nuit accepte un petit sur-masquage (principe 0) ; personne n’a mesuré leur somme. Écrire au moins 400 phrases de travail SANS lire les détecteurs ni les fiches (transmissions, courriers, plannings, courriels, consignes ; un quart en capitales, un quart en listes ou tableaux), sans donnée personnelle, et 200 autres où une personne est nommée. **Fini quand** : part de phrases et de mots ordinaires masqués à `a596cfe` et sur `main`, par type d’entité et par famille ; les dix règles qui coûtent le plus, avec trois exemples chacune ; rien n’est corrigé.

### P2-982 (décision 264)

Agent F. `agent/specs/P2-982.md` seulement, aucun code. Demande du mainteneur du 2 décembre 2026 (pack Office et LibreOffice) ; `LIMITES.md` les dit refusés, décision révocable. Contenu : ce qui porte du texte (diapositives, notes, commentaires, tableaux, masques, propriétés), ordre de lecture, ce qui doit être refusé avec motif (image de texte, objet incorporé, graphique), gardes contre les archives hostiles déjà écrites et réutilisables, option désactivée par défaut comme les tableurs, aucune dépendance nouvelle. Finir par « Décisions au mainteneur » et un découpage en tâches.

### P2-959, reprise (décision 264)

Agent E, sur la branche de #1507. Aucune régression, mais le sur-masquage touche des mots de tous les jours, sans aucun prénom : « Salle de BAIN à nettoyer. », « Santé DU RESIDENT : stable », « Devis DE TRAVAUX reçu. » deviennent `[NOM_1]` (sonde : 16 / 18 et 10 / 14). « Salle », « Santé » et « Devis » figurent dans le fichier des prénoms de l'INSEE. À écarter : 1. un « prénom » qui est aussi un mot courant (listes déjà présentes dans le paquet) ; 2. devant la particule, un mot qui ouvre une étiquette (suivie plus loin de « : ») ; 3. derrière elle, un nom de service, de lieu, de planning ou une commune du référentiel. **Fini quand** : les familles « mot d'usage » et « étiquette » de la sonde à 10 % au plus ; « Tymea DE MALVAUX », « Kaïs VAN QUORVEL » à 0 / 200 ; la perte sur les vrais patronymes homographes d'une commune chiffrée ; 0 caractère démasqué contre `main`, texte seul et dossiers.

### P2-983 (décision 265)

Agent E. Fichiers prévus : `integrations/claude-code/ecluse-sas/hooks/register.ts` et son test. Le prompt reste bloqué ; seule la phrase change, reprise du motif fixe du sas, sans aucune valeur du texte. Traiter de même tout refus 4xx qui porte un motif fixe. **Fini quand** : 413 et 422 testés, une panne réelle garde sa phrase, rien n’est envoyé dans les trois cas.

### P2-984 (décision 265)

Agent E. Fichiers prévus : `tableau_csv.dart` et un test. Reste de P2-969. Même lecture que pour les cellules (« Taille (") », « Nom " »). **Fini quand** : 0 nom en clair sur 200 textes par forme et 4 séparateurs ; les refus voulus inchangés ; 0 caractère démasqué, texte seul et dossiers.

### P2-985 (décision 265)

Agent D. Fichiers prévus : `metier_patronyme_detector.dart`, `ecluse.dart` (la seule fonction qui établit un patronyme) et un test. Reste ancien, relevé dans #1510. Un mot courant derrière un métier (« L’infirmière Coordinatrice ») ne doit pas être appris. **Fini quand** : 0 / 200 en dossier et dans le même texte ; 40 mots courants derrière un métier, aucun appris ; 0 caractère démasqué ; comparaison `--dossiers` jointe.

### P2-986 (décision 265)

Agent A. Fichiers prévus : `README.md` et le README de `ecluse_redact`. Correction 6 de `agent/specs/P2-980.md`. Exemple exécuté depuis un projet vide, sortie recopiée. Retirer aussi `melos_ecluse_core.iml` du suivi git (correction 7, suppression prévue par cette fiche). **Fini quand** : les commandes sont rejouées telles quelles et l’exemple s’exécute.

### P2-987 (décision 265)

Agent A. Rapport dans `agent/specs/P2-987.md`, aucun fichier de licence modifié. Chaque fichier de données ou liste embarquée : source, licence, mention exigée, où elle figure aujourd’hui, « provenance non retrouvée » si c’est le cas. Un brouillon de texte par paquet, à valider par le mainteneur. **Fini quand** : aucune liste de plus de 50 entrées n’est absente du tableau.

### P2-988 (décision 266)

Agent F, EN PREMIER. Rapport dans `agent/specs/P2-988.md`, rien n’est corrigé. Reprendre les 29 noms en clair du corpus de P2-981 et en faire écrire 300 autres par un agent neuf (prénom seul, nom seul, nom complet en capitales, liste de prénoms), sans lire les détecteurs. Séparer : limite déjà écrite, limite non écrite, défaut. Mesurer avec et sans l’option des prénoms de l’INSEE, et avec les réglages de la démo. **Fini quand** : un tableau par forme et par réglage, et au plus cinq fiches proposées, chacune avec le nombre de noms qu’elle fermerait et son coût sur les 655 phrases.

### P2-989 (décision 266)

Agent B. Fichiers prévus : `name_detector.dart` et un test. Première cause de perte de sens mesurée par P2-981. Règle qui RETIRE du masquage, donc prudente : arrêter le nom devant un verbe conjugué, « D’ » ou « DE » + infinitif, une préposition ou un déterminant des listes fermées, seulement après au moins un mot de nom ; un mot qui est aussi un patronyme fréquent reste masqué. **Fini quand** : la baisse est chiffrée sur le corpus de P2-981 ; 0 lettre de nom démasquée sur ce corpus, à la garde, à `compare_aleatoire.sh` (texte et dossiers) et sur 200 noms de deux ou trois mots en capitales. Sinon, s’arrêter.

### P2-990 (décision 266)

Agent B. Fichiers prévus : `name_detector.dart` et un test. Mesure : P2-981, règle 1. Trois formes seulement : fête ou mois (« NOËL ») sans autre indice de personne ; cellule d’étiquette séparée par une tabulation ; préposition en tête (« Selon », « Pour », « Avec »). Règle qui RETIRE du masquage. **Fini quand** : la baisse est chiffrée ; une personne prénommée Noël avec un patronyme reste masquée ; 0 lettre de nom démasquée aux mêmes contrôles que P2-989. Sinon, s’arrêter.

### P2-991 (décision 267)

Agent C. Fichiers prévus : `telephone_detector.dart` et un test. Relevé dans #1520 pour « Chambre », « Lit », « Poste », « Box ». Quatrième lecture d’affilée sur ce défaut (P2-949, 968, 977) : chercher d’abord UNE règle générale (tout numéro complet qui commence dans une fenêtre et va plus loin qu’elle) et dire si elle remplace les précédentes sans rien démasquer. **Fini quand** : 0 / 200 par étiquette, avec un, deux ou trois nombres devant ; suites de nombres sans téléphone (tableaux de constantes, horaires, 40 par famille) : aucun masquage nouveau au-delà de 10 % ; 0 caractère démasqué, texte seul et dossiers.

### P2-992 (décision 267)

Agent E. Fichiers prévus : `prenom_insee_detector.dart` et un test. Coût de P2-978 : 18 documents de la garde. Une particule en capitales en tête du nom n’est prise que si le mot d’avant n’appelle pas un complément (« DEMANDE DE », « DOSSIER DE », « FILLE DE »). **Fini quand** : ces 18 documents ne masquent plus « DE » ; « DE LORET » derrière une civilité ou un prénom reste masqué ; 0 lettre de nom démasquée.

### P2-993 (décision 268)

Agent F, EN PREMIER. Rapport dans `agent/specs/P2-993.md`, corpus sous `bench/`, aucun détecteur modifié. Faire écrire par un agent neuf, sans lire le dépôt ni `agent/specs/P2-988.md`, au moins 600 phrases de travail SANS personne, à mots à majuscule : communes, produits, fêtes, salles, services, titres, logiciels, jours et mois. Rejouer P2 et P5 de `bench/simule_regles_noms.dart`. **Fini quand** : part de phrases masquées à tort en plus, par règle et par famille, avec vingt exemples exécutés ; et une recommandation « code » (10 % au plus) ou « non » pour chacune.

### P2-994 (décision 268)

Agent F. Fichier prévu : `LIMITES.md`. Prénom rare et patronyme en capitales sans civilité (« Vu SOIZIC LEFLOCH ce matin. ») ; adverbe entre le nom et le verbe (« Moreau a de nouveau refusé ») ; prénom seul absent de la liste écrite à la main, à remonter du détail à la liste des limites. **Fini quand** : chaque exemple cité est exécuté sur `main` et sa sortie recopiée.

### P2-995 (décision 268)

Agent F, après P2-993. Fichiers prévus : un générateur et son test sous `bench/`, rapport dans `agent/specs/P2-995.md`. Le mainteneur suit le nombre de mots ordinaires masqués à tort ; les 655 phrases actuelles n’en comptent que 63, et leurs défauts connus servent déjà de fiches. Faire écrire à l’aveugle au moins 60 documents complets d’une demi-page à une page (transmissions, comptes rendus de réunion, courriels, plannings, courriers), noms et mots de noms marqués. Même compte que `generate_corpus_travail.py --compte`, réutilisé et non recopié. **Fini quand** : les deux nombres (mots masqués à tort, mots de noms en clair) sont donnés par genre, en texte seul et avec les réglages de la démo, et une seule commande les redonne.

### P2-990, changement d’agent (décision 268)

Agent D, et non plus B, sans attendre P2-989. Les deux touchent `name_detector.dart` : rester dans les trois formes de la fiche, ne pas toucher à la fin du nom derrière une civilité.

### P2-996 (décision 269)

Agent A, EN PREMIER. Fichiers prévus : `NOTICE`, `DATA_SOURCES.md`, `packages/ecluse_reference/README.md`, `packages/ecluse_reference/NOTICE` et `packages/ecluse_redact/NOTICE` (nouveaux). `LICENSE` n’est pas modifié. Reprendre les brouillons de `agent/specs/P2-987.md` § 6, corriger l’écart de `communes_grandes.dart` (58 noms, 100 000 habitants). Pour `frenchFirstNames`, écrire « provenance non retrouvée » : ne rien inventer. **Fini quand** : chaque fichier de données du tableau de P2-987 a sa source et sa date dans le paquet qui le livre ; la PR liste ce que le mainteneur doit relire.

### P2-997 (décision 269)

Agent A. Fichiers prévus : `packages/ecluse_redact/README.md`, les commentaires de `lib/ecluse_redact.dart` (aucune ligne de code) et un test qui exécute les exemples. **Fini quand** : chaque exemple du README est exécuté par le test et sa sortie est celle écrite ; aucun nombre de détecteurs écrit à la main s’il peut devenir faux.

### P2-998 (décision 269)

Agent A. Rapport dans `agent/specs/P2-998.md`, rien n’est corrigé. Plusieurs décisions ont ajouté des lectures réunies (établissements, téléphone, « Prof », civilités). Textes ordinaires, listes de personnes, tableaux, capitales, « Prof » et civilités à répétition ; 1, 10 et 100 pages ; médiane de cinq passages, machine au repos, avec et sans dossier. **Fini quand** : un tableau de durées avec le rapport entre les deux versions, la croissance avec la taille, et les trois lectures les plus coûteuses nommées par profil.

### P2-999 (décision 269)

Agent B, EN PREMIER. Fichiers prévus : `name_detector.dart` et un test. Reproduit par le pilote, avec et sans civilité. Le mot (ou deux) à majuscule ou en capitales qui suit « Prénom I. » est le même nom. Phrase qui se termine par une initiale (« Vu Claire L. Rendez-vous lundi ») : mesurer le coût. **Fini quand** : corpus de 200 noms inventés par forme (une ou deux initiales, avec ou sans point, avec ou sans civilité, capitales), 0 en clair ; témoins de fin de phrase masqués à tort 10 % au plus ; le patronyme est appris par le dossier. Le chiffre de l’indicateur (`bench/generate_corpus_travail.py --compte`, mots masqués à tort et noms en clair) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1000 (décision 269)

Agent B, juste après P2-999. Fichiers prévus : `name_detector.dart`, `prenom_insee_detector.dart` et un test. Forme courante : prénom composé écrit sans trait d’union, second prénom. Aujourd’hui les deux prénoms sont pris pour « prénom + nom » et la lecture s’arrête. **Fini quand** : 200 noms inventés, patronyme hors des listes, casse ordinaire et capitales, 0 en clair ; témoins « Prénom Nom Mot à majuscule » (service, commune, jour, 40 par famille) masqués à tort 10 % au plus en nouveaux, sinon la variante la plus étroite. Le chiffre de l’indicateur (`bench/generate_corpus_travail.py --compte`, mots masqués à tort et noms en clair) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1001 (décision 269)

Agent E, EN PREMIER. Fichiers prévus : un détecteur sous `heuristics/`, son inscription, un test. « Nom : Quorvaux » est déjà masqué ; les autres formes ne le sont pas. Libellés fermés : nom, nom de famille, nom d’usage, nom de naissance, patronyme, name, last_name, lastname, bénéficiaire, titulaire, destinataire, selon JSON, XML, `clé=valeur` et « libellé : ». Un « nom » d’objet (`{"nom": "Salle de réunion"}`, « Nom : rapport_2026.pdf », nom de produit) ne doit pas coûter plus de 10 % de 200 témoins. **Fini quand** : 0 / 200 en clair par forme, clés et ponctuation intactes, restauration exacte. Le chiffre de l’indicateur (`bench/generate_corpus_travail.py --compte`, mots masqués à tort et noms en clair) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1002 (décision 269)

Agent C, EN PREMIER (courte). Fichiers prévus : `email_detector.dart` et un test. La partie locale s’étend à toute lettre Unicode, sans avaler le mot précédent. **Fini quand** : 0 / 200 lettre en clair, avec accents composés et décomposés ; « mailto: » et ponctuation collée inchangés. Le chiffre de l’indicateur (`bench/generate_corpus_travail.py --compte`, mots masqués à tort et noms en clair) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1003 (décision 269)

Agent F. Rapport dans `agent/specs/P2-1003.md`, corpus sous `bench/`, aucun détecteur modifié. Introducteurs : « je soussigné(e) », « notre client(e) », « en présence de », « représenté(e) par », « à l’attention de », « signé ». **Fini quand** : noms en clair et masquages à tort par introducteur, sur 100 noms inventés rares ou étrangers et 100 témoins chacun, et une recommandation par introducteur.

### P2-1004 (décision 269)

Agent C. Fichiers prévus : `adresse_detector.dart` et un test. « Appartement », « appt », « apt. », « étage », « escalier », « porte », « bât. », avec un numéro ou une lettre, entre deux morceaux d’adresse déjà masqués. **Fini quand** : 0 / 200 en clair par mot ; « Appartement 14 : fuite d’eau » sans adresse reste lisible. Le chiffre de l’indicateur (`bench/generate_corpus_travail.py --compte`, mots masqués à tort et noms en clair) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1005 (décision 269)

Agent C. Fichiers prévus : `telephone_detector.dart` et un test. Seulement avec « + » ou « 00 » et un indicatif réel ; « (0118)4960534 », sans indicatif, reste hors de cette fiche. **Fini quand** : 0 / 200 en clair, parenthèses, tirets et points compris ; témoins (références, dimensions, calculs) à 10 % au plus. Le chiffre de l’indicateur (`bench/generate_corpus_travail.py --compte`, mots masqués à tort et noms en clair) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1006 (décision 270)

Agent D, EN PREMIER. Fichiers prévus : `secret_detector.dart` (ou un détecteur voisin sous `heuristics/`), son test, la partie « Secrets » de `LIMITES.md`. Type `secret` : donc avertissement, pas de restauration par défaut, refus en mode strict, comme les autres secrets. Libellés fermés : mot de passe, mdp, password, pwd, passphrase, code PIN, PIN, code wifi, clé wifi, digicode, code d’accès, CVV ; derrière « : », « = », « est » ou un blanc. Sans deux-points ni « = », la valeur doit porter un chiffre ou un signe. Restent lisibles : « Mot de passe oublié », « Mot de passe à renouveler », « le mot de passe est expiré », « PIN » d’un arbre. **Fini quand** : 0 / 200 en clair par libellé et par séparateur ; 200 phrases sur les mots de passe sans valeur, écrites à l’aveugle, masquées à tort 5 % au plus ; aucune valeur dans un message, un `toString` ou un journal. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1007 (décision 270)

Agent D. Fichiers prévus : un détecteur sous `packages/ecluse_core/lib/src/detectors/`, le type d’entité nécessaire et ses libellés (audit, démo), les tests, `LIMITES.md`. Clé de Luhn et préfixe d’un réseau connu, 13 à 19 chiffres, espaces, tirets ou collés. Clé fausse derrière « carte », « CB » ou « carte bancaire » : masqué, avertissement « à vérifier », comme l’IBAN. Date d’expiration et CVV seulement à côté d’une carte masquée. Numéros de test calculés, jamais copiés d’une carte réelle. Ne doit pas prendre un SIRET, un NIR, un IBAN ni un numéro de dossier : priorités du résolveur testées. **Fini quand** : 0 / 200 en clair par écriture ; 0 changement sur les corpus d’identifiants existants ; témoins de longs numéros (commande, colis, compteur) masqués à tort 5 % au plus sans libellé. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1008 (décision 270)

Agent D. Fichiers prévus : un détecteur sous `packages/ecluse_core/lib/src/detectors/`, le type d’entité, les tests, `LIMITES.md` (« BIC : non détecté »). 8 ou 11 caractères, code pays réel en positions 5 et 6. Un mot de huit lettres en capitales a souvent cette forme (« BONJOURS ») : donc seulement derrière « BIC », « SWIFT », « code banque international », ou voisin d’un IBAN. **Fini quand** : 0 / 200 en clair derrière un libellé ou à côté d’un IBAN ; 0 masquage sur 500 mots de huit ou onze lettres en capitales sans ce contexte. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1009 (décision 270)

Agent F. Fichiers prévus : `prenom_insee_detector.dart` ou un détecteur voisin sous `heuristics/`, et un test. Règle P2 de `agent/specs/P2-993.md` : 42 noms de plus fermés sur 113, contre 49 phrases-pièges sur 732 (31 sans les mois et les jours). Écarter mois, jours, fêtes, et les mots courants déjà listés dans le paquet ; le reste du coût est accepté. **Fini quand** : au moins 35 noms fermés sur les 383 ; pièges à 5 % au plus sur un NOUVEAU corpus écrit à l’aveugle (celui de P2-993 a servi à choisir) ; « rendez-vous en Mai », « la Toussaint » restent lisibles. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1010 (décision 270)

Agent F. Rapport dans `agent/specs/P2-1010.md`. Relevé par P2-995 : un seul planning d’astreinte en porte 25. Plannings, listes d’émargement et tableaux d’astreinte, initiale devant ou derrière le nom, avec et sans point, tabulation, point-virgule et colonnes à espaces. **Fini quand** : taux par forme, témoins (« T. 2 », « B. Salle », abréviations) et une fiche `code` proposée.

### P2-973, reprise (décision 270)

Agent B, sur la branche de #1530, `main` intégrée. La seconde sonde a trouvé une adresse qui redevient lisible quand le patronyme à « Œ » est collé au numéro de voie (« Le dossier de Œuvrard-3 bis avenue Œhmichen. » : 66 cas sur 2 304). Un nom relu par l'équivalence « Œ » → « É » ne prend jamais un chiffre et ne raccourcit jamais une autre entité. Mots courants à ajouter en capitales et dérivés : SŒUR, ŒIL, ŒDÈME, œillères, œstrogènes, œnologie, œsophagite. **Fini quand** : la grille de la sonde à 0 démasqué, le « Fini quand » de la fiche tenu, garde et comparaisons rejouées.

### P2-1011 (décision 271)

Agent E, EN PREMIER : fuite la plus grave de la file. Relevé dans #1541. Fichiers prévus : `normalisation_du_texte.dart` (`_coupuresDeLigne`), `tableau_csv.dart`, un test. La vue recolle « 2⏎14 » et les lignes fusionnent. Reconnaître le tableau sur le texte d’origine avant tout recollage, ou ne pas recoller quand la même séparation revient de ligne en ligne. **Fini quand** : 0 / 200 nom en clair, 2 à 30 lignes, quatre séparateurs, chiffre en première ou dernière colonne ou les deux ; les numéros coupés par une fin de ligne restent réunis hors tableau. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1012 (décision 271)

Agent A, après P2-996. Fichiers prévus : le détecteur du type `reseau`, un test, `LIMITES.md`. IPv4 à quatre octets valides même sans « IP » devant ; IPv6 complète ou abrégée (« :: ») ; couple latitude, longitude à quatre décimales ou plus. Un numéro de version (« 4.19.0.27 » derrière « version », « v »), un numéro d’article ou de chapitre reste lisible. **Fini quand** : 0 / 200 en clair par forme, collée à « / », « : », « " » ou une parenthèse ; témoins (versions, chapitres, heures, empreintes) à 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1013 (décision 271)

Agent E. Fichiers prévus : le détecteur du type `identifiant`, un test. « N° client 00458213 » est déjà masqué, pas les formes à lettres, à tirets, ni les libellés « ID client », « customer_id », « employee_id », « matricule », « identifiant », « login », « nom d’utilisateur », « user ». Aussi `clé=valeur`, JSON et XML. La valeur porte un chiffre, sauf derrière « login » et « nom d’utilisateur ». **Fini quand** : 0 / 200 en clair par libellé ; « identifiant oublié », « login impossible » restent lisibles ; témoins (référence de produit, numéro de lot) à 10 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1014 (décision 271)

Agent D, à la suite de P2-1006. Libellés : « api_key », « clé API », « token », « jeton », « secret », « bearer ». Valeur d’au moins 16 caractères mêlant lettres et chiffres. Toujours pas de détection par entropie seule. **Fini quand** : 0 / 200 en clair par libellé ; un UUID ou une empreinte de commit sans ces libellés reste lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1015 (décision 271)

Agent D. Fichiers prévus : un détecteur sous `heuristics/`, un test. Seulement derrière un libellé fermé, 6 à 30 caractères dont au moins cinq chiffres ; « compte n° 3 » et « compte rendu 2026 » restent lisibles. IBAN français à longueur fausse derrière « IBAN » : masqué, « à vérifier ». **Fini quand** : 0 / 200 en clair par libellé ; témoins comptables à 10 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1016 (décision 271)

Agent C. Fichiers prévus : `adresse_detector.dart` et un test. D’abord derrière une étiquette ou un verbe d’adresse (« Adresse : », « demeurant », « domicilié », « address »), jusqu’à la fin de la ligne ou de la cellule ; ensuite, sans étiquette, seulement avec un mot de voie étranger courant (street, road, avenue, via, calle, straat, strasse, gatan…) et un numéro. Le pays derrière une adresse masquée l’est aussi (« 75001 Paris, France »). **Fini quand** : 0 / 200 en clair avec étiquette ; 20 / 200 au plus sans étiquette ; « Adresse : à compléter », « adresse postale » restent lisibles. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1017 (décision 271)

Agent A, après P2-1012. Fichiers prévus : le détecteur de date de naissance et un test. « date_of_birth », « DateOfBirth », « birth », « né(e) le », « DDN », JSON et XML ; « date de naissance de l’employé : », « du propriétaire : » (mots entre le libellé et la date). **Fini quand** : 0 / 200 en clair par forme ; une date de facture dans le même champ XML reste lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1018 (décision 271)

Agent D. Fichiers prévus : le détecteur du type `pieceIdentite` et un test. « Numéro de permis de conduire, N23-5053-953-61 », « SSN », « passport number », « numéro de sécurité sociale : ZZ 30 04 51 T ». Libellé obligatoire. **Fini quand** : 0 / 200 en clair par libellé ; témoins à 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1019 (décision 271)

Agent F, EN PREMIER. Rapport dans `agent/specs/P2-1019.md`. Le mainteneur veut couvrir aussi ces familles, qui sont des quasi-identifiants : les masquer par défaut rendrait une transmission illisible et ferait monter le sur-masquage. Proposer une option éteinte par défaut, famille par famille, ses noms publics, ce que voit la démo, la restauration, la place de `ecluse_reid`, et la règle de détection de chaque famille (formes de dates ; raisons sociales par forme juridique et introducteur ; communes et pays du référentiel), avec un coût mesuré par simulation sur les corpus existants. **Fini quand** : une fiche `code` par famille, dans l’ordre du gain, avec budget de faux positifs.

### P2-1020 (décision 272)

Agent C, après P2-1002. Fichiers prévus : `adresse_detector.dart` et un test. Écarter derrière ces mots : une rubrique vide (« Sans objet », « Idem », « Voir ci-dessus », « À préciser », « Ne sait pas », « Pas renseigné »), une étiquette de formulaire (« Commune », « Code postal », « Tél », « Nom », « Née »), un jour ou un mois ; et ne plus prendre « 1 place », « 2 cours », « 1 passage » pour une voie qui sert d’ancre. **Fini quand** : ces familles de la sonde à 10 % au plus ; les 8 formes de P2-943 toujours à 0 / 200 en clair. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1022 (décision 272)

Agent F. Fiche de `agent/specs/P2-1010.md`, recommandations suivies (seuil de trois lignes, forme « Nom J » mesurée à part et retirée si ses témoins montent). 80 % des patronymes de cette forme partent en clair aujourd’hui. **Fini quand** : critères du rapport, et un second corpus de témoins écrit à l’aveugle. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1023 (décision 273)

Agent F, après la reprise de P2-1009. Tâches A et B de `agent/specs/P2-1019.md`, dates d’abord ; une case par famille, toutes éteintes par défaut. **Fini quand** : critères de la spec ; option éteinte, sortie identique à `main` à la garde et à `compare_aleatoire.sh` ; restauration exacte option allumée. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1024 (décision 273)

Agent F. Tâches C et E de `agent/specs/P2-1019.md`. **Fini quand** : critères de la spec ; rappel partiel écrit dans `LIMITES.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1025 (décision 273)

Agent F. Tâche D de `agent/specs/P2-1019.md`, précédée d’un corpus d’organisations écrit à l’aveugle, puisque les corpus actuels n’en contiennent presque pas. **Fini quand** : critères de la spec, gain et coût mesurés sur ce corpus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1026 (décision 273)

Agent A. Rapport dans `agent/specs/P2-1026.md`, rien n’est livré. La règle de P2-1022 ferme la fuite (80 % → 8 %) mais masque 37 % des cellules témoins. Rejouer le code gardé au commit f1e05a68 avec : 1. un en-tête, un titre ou une ligne d’annonce de personnes (« astreinte », « présents », « équipe », « agents ») ; 2. `ecluse_lexique` fourni par l’appelant ; 3. les deux. **Fini quand** : rappel et témoins des trois variantes, sur le corpus existant et sur un second écrit à l’aveugle, et une recommandation.

### P2-1027 (décision 273)

Agent B. Rapport : `agent/specs/P2-1003.md`. Deux règles seulement, derrière les six introducteurs du rapport : « Mot I. Mot » (223 noms sur 420 fermés, coût inconnu : aucun témoin n’a cette forme) et tout nom derrière « représenté(e) par » (74 noms, 7 témoins sur 100). **Fini quand** : 200 témoins de la forme « Mot I. Mot » écrits à l’aveugle (« Salle B. Étage », « Lot A. Peinture ») à 10 % au plus ; au moins 250 des 420 noms fermés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1028 (décision 273)

Agent A. Fichiers prévus : le détecteur fautif sous `heuristics/` et un test. Relevé par P2-998, § 4 : 4 719 entités « nom » contre 1 326 sur 100 pages en capitales. Règle qui RETIRE du masquage : « À » accentué n’est pas une initiale. **Fini quand** : la phrase du rapport ne masque plus ce mot ; « A. DUPONT » et « À M. DUPONT » restent masqués. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-973, seconde reprise (décision 273)

Agent B, sur la branche de #1530. Le nom à « Œ » appris est repris jusque dans une adresse et la casse : « Entretien avec Œhlinger.⏎8 rue Œhlinger 39100 Dole » laisse « 8 rue » lisible. Un nom repris ne se pose jamais dans une adresse que la première lecture masque. **Fini quand** : tous les cas du second rapport de la sonde à 0 démasqué, texte seul et dossiers, et une grille avec un nom à « Œ » cité avant, après et dans la voie.

### P2-1009, reprise (décision 273)

Agent F. Code au commit 4baf9e3d. Les 5 tests qui affirment « jamais un prénom seul » changent avec la règle : `prenoms_insee_test.dart` et `prenom_insee_nom_prenom_test.dart` entrent dans les « Fichiers prévus », ainsi que les lignes de `LIMITES.md` sur le prénom seul. Les 16 autres tests restent tels quels : appliquer les exclusions a à d de #1548, et garder « Gilles de la Tourette » et `{"nom_projet": "Alpha"}` lisibles. **Fini quand** : aucun de ces 16 tests modifié ; au moins 35 noms fermés sur les 383 ; pièges à 5 % au plus en plus sur un corpus neuf écrit à l'aveugle ; mêmes contrôles que la fiche.

### P2-1029 (décision 273)

Agent B, EN PREMIER. Fichiers prévus : `name_detector.dart` et un test. Rapport de la sonde dans #1553 : aucune régression, mais « Tél », des mots de planning, de soins et de fonction sont pris derrière « Prénom I. », puis repris dans tout le dossier. Écarter les étiquettes et les mots de temps, de soin et de fonction déjà listés dans le paquet ; un mot pris derrière une initiale sans autre indice n’est pas appris par le dossier. **Fini quand** : chaque famille de témoins de la sonde à 10 % au plus ; « Tél » jamais masqué ; les 16 formes de P2-999 toujours à 0 / 200 en clair ; indicateur avant et après ; 0 lettre de vrai nom démasquée, texte seul et dossiers.

### P2-1030 (décision 274)

Agent A, EN PREMIER. Fichiers prévus : `identifiant_detector.dart`, son test, `LIMITES.md`. « Dosages : 2.5000, 5.0000 », « Taux 1.0856, 1.2745 » ne sont pas des coordonnées : sans libellé (GPS, coordonnées, latitude, position, lieu, carte), exiger au moins cinq décimales aux deux nombres et une latitude et une longitude plausibles, jamais suivies d’une unité. « La version du logiciel est 4.19.0.27 », `version=…`, « Version : « … » », « Chrome », « rubrique », « critère », « exigence » devant : lisible. IPv6 abrégée : au moins trois groupes, ou le mot « IP » devant. **Fini quand** : chaque famille de la sonde à 10 % au plus, celles de la fiche à 5 % ; les formes de P2-1012 toujours à 0 / 200 en clair (coordonnées sans libellé à moins de cinq décimales exceptées, et dites). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1031 (décision 274)

Agent C. Fichiers prévus : `adresse_detector.dart`, `adresse_multiligne_test.dart` (le « cas 6 » change), `LIMITES.md` (la limite « complément intercalé »), un test. Forme courante d’un courrier. La ligne du complément est seule entre deux morceaux d’adresse déjà masqués. **Fini quand** : 0 / 200 en clair par mot ; une ligne « Bâtiment C : chauffage en panne » entre deux adresses reste lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1002, reprise (décision 274)

Agent C, EN PREMIER, sur la branche de #1557, `main` intégrée. La correction est bonne, mais elle fait oublier un nom : « Mme Dupré.martin@exemple.fr » puis « Vu Dupré lundi. » dans la pièce suivante laisse « Dupré » en clair, alors que `main` l'apprenait (172 pièces sur 12 000 au composeur du pilote, graine 274). Garder l'adresse entière masquée ET tout patronyme que l'ancienne lecture apprenait, comme pour P2-976 : réunion des deux lectures. **Fini quand** : 0 pièce démasquée sur 12 000 dossiers qui contiennent « civilité ou prénom + partie locale accentuée » ; les mesures de #1557 tenues.

### P2-1005, reprise (décision 274)

Agent C. Option B de #1558 : tout indicatif réel, un pays déjà listé gardant sa longueur. Les deux tests « États-Unis » changent (`telephone_etranger_test.dart`, `heuristics/telephone_detector_test.dart`), ainsi que la phrase de `LIMITES.md` sur les pays non couverts. « Référence 0045 821345678 » doit rester lisible. **Fini quand** : critères de la fiche, garde et comparaisons rejouées.

### P2-1032 (décision 275)

Agent D, EN PREMIER. Fichiers prévus : `secret_detector.dart`, son test, un test dans `packages/ecluse_redact/test/`. « jeton : jean.martin@exemple.fr » : la valeur qu’un détecteur structurel ou de motif reconnaît en entier (courriel, IBAN, NIR, RPPS, SIREN, téléphone) garde son type et revient à la restauration. Écarter aussi une valeur faite de mots séparés par des tirets et d’un nombre (« REF-2026-000123-ABC », « EHPAD-bâtiment-B2 »). **Fini quand** : cas « mal typé » de la sonde à 0 ; ses familles de témoins à 10 % au plus, ou dites ; les mesures de #1567 tenues. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1033 (décision 275)

Agent E. Relevé dans #1566. Fichiers prévus : `tableau_csv.dart` ou le lecteur d’en-têtes, et un test. Mêmes libellés que P2-1013, en en-tête. **Fini quand** : 0 / 200 en clair, quatre séparateurs ; colonnes « Référence produit », « Lot » intactes. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1034 (décision 275)

Agent C, EN PREMIER. Fichiers prévus : `email_detector.dart`, `ecluse.dart` (réunion des lectures) et un test. Voir « P2-1002, reprise » : « Mme Dupré.martin@exemple.fr » puis « Vu Dupré lundi. » laisse « Dupré » en clair ; `andré@exemple.fr.jean@quorvaux.fr` laisse `@quorvaux.fr`. **Fini quand** : 0 pièce démasquée contre la décision 274 (`e79ba07`) sur 12 000 dossiers à « civilité ou prénom + partie locale accentuée » ; les cas de la sonde à 0 ; adresse accentuée toujours masquée en entier. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1035 (décision 275)

Agent B, EN PREMIER. Fichiers prévus : `name_detector.dart`, `ecluse.dart` et un test. Voir « P2-973, seconde reprise » : « Entretien avec Œhlinger.⏎8 rue Œhlinger 39100 Dole » laisse « 8 rue » en clair. **Fini quand** : tous les cas du second rapport de la sonde à 0 contre la décision 274 (`e79ba07`), texte seul et dossiers ; 0 / 200 nom à « Œ » en clair. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1009, seconde reprise (décision 275)

Agent F, après P2-1023, code au commit f5a15b69. Les tests qui affirment qu'un prénom seul reste lisible au milieu d'une phrase changent avec la règle : `prenom_insee_article_nom_test.dart` (« Vu Tymea LE CMP hier. ») entre dans les « Fichiers prévus », en plus des deux fichiers déjà permis. Les autres restent tels quels et sont tenus par la règle : « Nom du projet : Phoenix », « Adresse : Lyon Cedex 03 », « Da Silva », « Relevé : Aube 57100. », « habite Saint-Martin ». Le budget de `nombres_dictes_budget_test.dart` n'est pas relevé : la règle ne relit pas le texte quand rien ne l'exige. **Fini quand** : tous les tests hors de ces trois fichiers inchangés et verts ; au moins 35 noms fermés sur 383 ; 5 % au plus de pièges en plus sur un corpus neuf écrit à l'aveugle.

### P2-1036 (décision 276)

Agent F, EN PREMIER. Fichiers prévus : les deux détecteurs de P2-1023, `packages/ecluse_audit/lib/src/rapport_dpo.dart` (deux légendes), leurs tests, `LIMITES.md`. 1. « 1, 2, 3, … » : 16 000 nombres prennent 50 s contre 1 s sans option ; le temps doit croître comme la taille. 2. « Heure:14:30 », « Arrivée:14h. », « 12/03/2026,14h30 », dates à espaces insécables ou tirets longs : masquées. 3. Heures : 3 % de faux positifs au plus, sur un corpus neuf écrit à l’aveugle. **Fini quand** : les trois points mesurés avant et après ; rappel des dates et des heures au moins égal à #1572. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; option éteinte, sortie identique à `main`.

### P2-1037 (décision 276)

Agent F. Fichiers prévus : `packages/ecluse_redact/lib/src/apercu.dart`, `packages/ecluse_demo/lib/src/redact_service.dart`, `packages/ecluse_demo/web/index.html`, leurs tests. Conception : `agent/specs/P2-1019.md`, « Démo ». Aucune valeur dans une réponse d’erreur ni un journal. **Fini quand** : cocher « dates » change l’aperçu et l’envoi, décocher rend la sortie d’avant ; restauration exacte ; les cases sont utilisables au clavier et sur un téléphone. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; option éteinte, sortie identique à `main`.

### P2-1031, reprise (décision 276)

Agent C. `adresse_complement_test.dart`, « complément sur sa propre ligne : hors périmètre, inchangé », entre dans les « Fichiers prévus » : ce test change de sens avec la fiche. Reprendre le commit 56f7d8e1, puis tous les contrôles de la fiche.

### P2-1038 (décision 277)

Agent B. Rapport dans `agent/specs/P2-1038.md`, rien n’est corrigé. Reprendre `bench/generate_corpus_travail.py --cas` et `bench/generate_corpus_documents.py --mesure --cas` : une ligne par mot masqué à tort et par nom en clair, la règle en cause, le coût d’une correction. **Fini quand** : au plus cinq fiches proposées, triées par gain, et la part que l’on doit accepter, dite pourquoi. Un second corpus de phrases de travail, écrit à l’aveugle, redonne les deux nombres : les 655 phrases ont servi à régler P2-989 et P2-990.

### P2-1039 (décision 277)

Agent B. Fichiers prévus : `name_detector.dart` et `nom_suite_de_civilite_test.dart`. Restes de P2-989, relevés par le pilote. Verbes de soin courants devant un déterminant, sans toucher aux verbes qui sont aussi des patronymes fréquents. **Fini quand** : 200 phrases en capitales écrites à l’aveugle, verbe masqué à tort 20 % au plus ; 0 lettre de nom démasquée sur 200 noms de deux ou trois mots. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1005, seconde reprise (décision 277)

Agent C, sur la branche de #1575, `main` intégrée. La sonde montre qu'avec l'option « dates et heures » (P2-1023), un numéro étranger avale le début de la date ou de l'heure qui le suit : « … 12 mars 2026 » → « mars 2026 » en clair, « 2026-03-12 » → « -03-12 », « 14h30 » → « h30 ». Un numéro étranger ne prend pas un nombre qui ouvre une date ou une heure. **Fini quand** : les cas de la sonde à 0, option éteinte et allumée ; les références et les montants de la sonde à 10 % au plus, ou dits ; le reste de la fiche tenu.

### P2-1040 (décision 278)

Agent E. Fichiers prévus : `name_detector.dart` ou `prenom_insee_detector.dart`, un test. Trois mots, le deuxième une seule capitale suivie d’un point, les deux autres à majuscule : c’est un nom, même si aucun n’est dans une liste. Accents et trait d’union compris, particules (« van der Sloot ») comprises. **Fini quand** : 200 noms étrangers inventés, 20 en clair au plus, texte seul et pièce suivante du dossier ; 200 témoins écrits à l’aveugle (« Annexe B. Protocole », « Salle A. Bâtiment ») : 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1041 (décision 278)

Agent E. Fichiers prévus : ceux de P2-1027, un test. Suite de P2-1027. Le rôle seul (« le Prêteur », « Partie demanderesse ») n’est pas un nom et reste lisible. Horodatage de conversation compris : « [14:42:01] Kalevi Ostrom : ». **Fini quand** : ces formes × 50 noms inventés, 10 % en clair au plus ; 200 témoins de contrat (« Émetteur : Banque postale », « Nous, soussignés, ») : 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1042 (décision 278)

Agent E, EN PREMIER. Défaut trouvé par P2-1038 (`agent/specs/P2-1038.md`, « Un défaut trouvé »). « s’est », « n’a », « l’a », « d’abord », « comme » ne sont ni pris avec le prénom ni repris ailleurs dans le texte. « d’Arcy », « l’Hermite » restent des noms : un mot à majuscule après l’élision reste masqué. **Fini quand** : 20 prénoms × 12 suites élidées, les deux apostrophes, 0 mot ordinaire masqué ; 200 noms à élision, 0 lettre démasquée. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1043 (décision 278)

Agent B. Fiche n° 2 de `agent/specs/P2-1038.md`. « DE » et « LE » sont aussi des particules. **Fini quand** : la moitié au moins des 44 mots relevés redevient lisible ; 0 lettre démasquée sur 200 noms à particule (« LE FLOCH », « DE VILLEMEUR ») ; mesure sur le second corpus de P2-1038, pas seulement sur les 655 phrases. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1044 (décision 278)

Agent C. Sonde de #1580. « Service Dupré-andré@exemple.fr » puis « Le Service est fermé. » → « Le [NOM_1] est fermé. » : un mot du lexique courant, une civilité ou une commune n’est pas appris. « hélène@exemple.fr.jean@quorvaux.fr » laisse « @quorvaux.fr ». **Fini quand** : les cas de la sonde à 0 ; comparaison de 12 000 dossiers contre `e79ba07` : 0 nom de personne démasqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1045 (décision 278)

Agent E. Fichiers prévus : le lecteur d’en-têtes de `ecluse_redact`, un test. Constaté : `"ID_Abonné","Nom_Abonné","Prénom_Abonné"` laisse « Quorvaux ». Un en-tête « nom » ou « prénom » suivi ou précédé d’un mot de personne (abonné, client, salarié, patient, résident, usager, titulaire, contact), soudé par « _ », une espace, un tiret ou une majuscule. « Nom_Produit », « Nom_Fichier », « Nom_Service » restent lisibles. **Fini quand** : ces en-têtes × 4 séparateurs × 50 noms, 0 en clair ; les en-têtes de choses, 0 masqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1016, complément (décision 278)

Derrière un libellé d'adresse (« Adresse : », « ADRESSE : », « street_address », « situé au », « domicile situé à »), un numéro et une voie étrangère sont masqués même sans type de voie connu : « Adresse : 75 Grangatan », « Adresse : 26 Juliandreef », « Maudlaan 194 », « 271 Contrada Verdi, Pavese ». Le libellé fait la preuve, pas une liste de voies. « Adresse : voir annexe 3 » reste lisible.

### P2-960, reprise (décision 278)

Agent E, sur la branche de #1585, `main` intégrée. Sonde : dossier où « Vu Tymea LE MALVAUX. » est lu, puis « Solène J. Malvaux », « Solène M Malvaux », « Solène M.de MALVAUX », « Solène J.-P.MALVAUX », « Paul M.La MALVAUX » : le prénom ou la particule, masqués sur `main`, repartent en clair. La mention apprise complète la lecture de `main`, elle ne la remplace jamais (réunion des lectures). **Fini quand** : ces formes × 20 prénoms × 20 patronymes, 0 caractère démasqué contre `main` ; le reste de la fiche tenu.

### P2-1039, reprise (décision 278)

Agent B. L'agent a eu raison de s'arrêter (#1588) : la fuite signalée est fermée à la décision 278, point 5. Nouveau périmètre : `name_detector.dart`, `prolongation_particule.dart` et `prenom_insee_detector.dart`. La garde `_queueSansNom` s'applique à tout verbe ajouté. **Fini quand** : sur les 200 phrases écrites à l'aveugle, verbe masqué à tort 40 % au plus ; grille « verbe × second nom » (« LE GOFF », « LA FONTAINE », « L'HERMITE », « SOLVEIG ») contre `main`, 0 lettre démasquée.

### P2-1032, reprise (décision 279)

Agent D, sur la branche de #1587, `main` intégrée. Le changement de type est bon, le démasquage non : `secret: Soleil-Jardin-2026-Maison` et `jeton Zorvanec-Ilda-1957`, masqués sur `main`, repartaient en clair. Règle : la valeur derrière « jeton », « token », « secret » ou « clé API » ne change que de TYPE. Si un autre détecteur la couvre en entier (courriel, IBAN, nom, identifiant), son type gagne ; sinon elle reste `[SECRET]`, même faite de mots. **Fini quand** : les cas « mal typé » de la sonde de #1567 à 5 au plus sur 62 ; contre `main`, 0 caractère démasqué sur 200 valeurs × ces libellés, valeurs faites de mots comprises ; `LIMITES.md`, section « Secrets », à jour.

### P2-1028, reprise (décision 279)

Agent A, sur la branche de #1589, `main` intégrée. Prendre la variante étroite que tu proposes : « À. » n'est écarté que devant un mot courant (« SEMAINE », « BILAN ») ; « Transmis à À. Quorvaux ce matin. » reste masqué. **Fini quand** : 200 patronymes inventés derrière « à À. », casse de titre et capitales, 0 démasqué contre `main` ; « CONSIGNES À À. SEMAINE » reste lisible.

### P2-1046 (décision 280)

Agent F. Fichiers prévus : le détecteur de communes de P2-1024, son test. Sonde de #1593 : Table, Change, Plan, Chambre, Grand, Signes, Marche, Corps, Bonne, Sens, Angoisse, Port, Charge sont des communes et des mots courants. Une commune homographe d’un mot courant n’est lue que derrière un code postal, « commune de » ou « mairie de ». L’étiquette d’un formulaire (« Type de Table : ») n’est jamais un lieu. Pays en capitales sans accent compris. **Fini quand** : les familles de témoins de la sonde à 5 % au plus ; rappel après préposition 80 % au moins sur le corpus de P2-1024 ; option éteinte, 0 changement.

### P2-1047 (décision 280)

Agent E. Reste de P2-1042, dit dans #1596 : même défaut en capitales, par `NameDetector`. « N’DIAYE », « M’BAREK », « D’ARCY », « L’HERMITE » restent masqués. **Fini quand** : 20 prénoms × 12 suites élidées en capitales, deux apostrophes, 0 mot ordinaire masqué ; grille « suite × second nom » contre `main`, 0 lettre de nom démasquée. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1048 (décision 280)

Agent E. Reste de P2-960, dit dans #1585. **Fini quand** : 200 noms × « VAN », « VAN DER », « VON », « DI », « EL », casse de titre et capitales, mention suivante 5 % en clair au plus, même texte et pièce suivante. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1025, reprise (décision 280)

Agent F, sur la branche de #1595. Fusion acceptée avec la seule règle des formes juridiques : éteinte par défaut, 2,0 % de faux positifs. P2-1024 est fusionnée et touche les mêmes listes : intégrer `main`, garder les deux ajouts, rejouer la garde.

### P2-1049 (décision 281)

Agent B. Fichiers prévus : `secret_detector.dart`, son test, `LIMITES.md`. Trois ou quatre chiffres (jusqu’à huit pour un PIN) derrière « CVV », « CVC », « cryptogramme », « code de sécurité de la carte », « code PIN », « PIN », clés `cvv`, `account_pin`, `accountPin`, `credit_card_security_code`. Type `secret`. « Code de sécurité : porte 3 », « protocole de sécurité 12 » restent lisibles. **Fini quand** : ces libellés × 4 écritures × 50 valeurs, 0 en clair ; 200 témoins écrits à l’aveugle, 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1050 (décision 281)

Agent C. Fichiers prévus : `identifiant_detector.dart`, son test, `LIMITES.md`. Suite de P2-1013. Mêmes mots avec « salarié », « collaborateur », « agent », « utilisateur », « client », en français et en anglais, clés en `_`, `-` ou casse mixte. La valeur contient au moins un chiffre. « ID de l’article », « ID de transaction » restent lisibles. **Fini quand** : ces libellés × 50 valeurs, 0 en clair ; 200 témoins, 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1051 (décision 281)

Agent C, EN PREMIER. Fichiers prévus : `adresse_detector.dart`, un test. Derrière une adresse déjà masquée et une virgule ou une espace : un complément (Apt., Apartment, Suite, Studio, Piso, Puerta, Porte, Flat, Unit) et son numéro, puis un code postal et une ville. Un nombre collé qui finit la voie (« Ronda Verdi 7 ») est pris. **Fini quand** : 10 compléments × 50 adresses, 0 chiffre en clair ; « Mme Quorvaux » derrière l’adresse garde son type NOM ; 200 témoins, 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1052 (décision 281)

Agent C. Fichiers prévus : `telephone_detector.dart`, son test. Derrière « Téléphone », « Tél », « Phone », « Mobile », « Portable », « Fax », 7 à 15 chiffres avec séparateurs usuels sont un numéro, même si leur forme n’est celle d’aucun pays. **Fini quand** : ces libellés × 200 numéros, 0 en clair ; une date ou une heure derrière « Tél : rappeler le 12/03/2026 » reste intacte. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1053 (décision 281)

Agent B. Fichiers prévus : un générateur `bench/generate_corpus_travail_neuf_2.py`, son test, `agent/specs/P2-1053.md`. 600 textes au moins, écrits par un agent qui n’a ouvert aucun fichier du dépôt, un tiers avec personne, transmissions, courriels, comptes rendus, notes RH, capitales comprises. Donner mots masqués à tort et mots de noms en clair ; **ne pas lister les phrases ratées** : ce corpus ne sert qu’à mesurer. **Fini quand** : les deux nombres sur `main`, et la règle « ne jamais régler dessus » écrite dans le fichier.

### P2-1054 (décision 281)

Agent B, EN PREMIER. Fuite ancienne, vue par le pilote et la sonde de #1597. En capitales, « MME VERDELLET ODILE NÉE LE GOFF », « … ÉPOUSE LE GOFF », « DEMANDE SON FILS QUORVAUX », « APPELLE SA SŒUR ZAVRILLEC » laissent le second nom en clair. **Fini quand** : « NÉE », « NÉ », « ÉPOUSE », « VEUVE », « SON FILS », « SA FILLE », « SA SŒUR », « SON FRÈRE », « SON MARI », « SA FEMME » × 200 noms, dont 100 à particule ou à élision, 5 % en clair au plus ; 200 témoins sans second nom (« NÉE LE 12 MARS », « SON FILS PASSE »), 5 % au plus. L’indicateur est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1055 (décision 282)

Agent F. Rapport dans `agent/specs/P2-1055.md`, rien n’est corrigé. Sur les corpus de travail (655, 630 et, s’il est fusionné, P2-1053) et sur `bench/generate_corpus_documents.py` : mots masqués à tort par famille et ensemble, rappel, temps, lisibilité de dix phrases avant et après. **Fini quand** : un tableau par famille, une recommandation « à montrer dans la démo » ou « non » pour chacune, et au plus trois fiches proposées.

### P2-1056 (décision 282)

Agent D. Sonde de #1604, déjà sur `main`. Fichiers prévus : `iban_detector.dart`, son test. L’empan s’arrête à la longueur du pays, jamais dans un mot. Un IBAN dont la clé porte sur une lettre légitime reste entier. **Fini quand** : 200 IBAN français et 200 étrangers suivis d’un nom ou d’un mot, 0 lettre du mot prise, 0 chiffre d’IBAN en clair. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1057 (décision 282)

Agent A. Reste dit dans #1605. Un seul mot à majuscule, seul jusqu’à la fin de la ligne, derrière un rôle de PERSONNE (titulaire, assuré, locataire, salarié, patient, emprunteur) ; jamais derrière « Émetteur », « Vendeur », « Fournisseur », où c’est souvent une société. Un mot du lexique courant ou une commune n’est pas pris. **Fini quand** : ces rôles × 50 noms, 5 % en clair au plus ; 200 témoins, 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1015, reprise (décision 282)

Agent D, sur la branche de #1604, `main` intégrée ; #1606 (doublon) est fermée. Sonde de #1604 : (1) un numéro suivi de « € », « EUR », « USD », « euros », d'une virgule et de décimales, d'une année ou de « users » est un montant ou un compte de choses, pas un numéro de compte ; (2) mois et devises ont une frontière de mot : les quatre derniers chiffres ne restent plus en clair devant « Maillard », « Novak » ou « Eurin » ; (3) « Numéro de compte client : », « N° de compte courant : », guillemets et retour à la ligne après le libellé. Le signalement « à vérifier » de #1606 peut être repris dans `identifiant_cle_invalide_detector.dart`, autorisé pour cette tâche. Un numéro de plan comptable (six chiffres derrière « numéro de compte ») reste masqué : accepté. **Fini quand** : les cas de la sonde, 0 chiffre en clair ; familles de témoins à 10 % au plus, plan comptable à part.

### P2-1040, reprise (décision 282)

Agent A, sur la branche de #1607, `main` intégrée. Tu as eu raison de bloquer. `ecluse.dart` est autorisé pour cette tâche : un patronyme lu par `main` (« R. Allard » à 0,9) reste appris par le dossier même si une entité plus longue le recouvre. Réunion des apprentissages, jamais remplacement. **Fini quand** : `compare_aleatoire.sh --dossiers`, 0 caractère démasqué sur 25 000 ; le reste de la fiche tenu ; « même si aucun n'est dans une liste » est assoupli : un indice (prénom connu, lettre étrangère, mot qui annonce une personne) est accepté.

### P2-1058 (décision 283)

Agent C, EN PREMIER. Restes dits dans #1612, les plus utiles en contexte de soin. Fichiers prévus : `identifiant_detector.dart`, son test, `LIMITES.md`. Mots de soin et du médico-social ajoutés à la règle de P2-1050 : patient, résident, bénéficiaire, usager, assuré, adhérent, personne accompagnée, séjour, dossier patient ; mêmes écritures (`patient_id`, « ID-résident », casse mixte). « est », « : », « n° » admis entre le libellé et la valeur. La valeur contient un chiffre. **Fini quand** : ces libellés × 50 valeurs, 0 en clair ; « ID du séjour » suivi d'une date, d'une heure ou d'un nom garde le type de la donnée ; 200 témoins, 5 % au plus ; l’indicateur est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1005, troisième reprise (décision 283)

Agent C, sur la branche de #1575, `main` intégrée. Ne règle plus la frontière chiffre par chiffre : prends la solution de P2-1025 (#1595). Quand les dates et heures étendues sont allumées, elles passent d'abord ; un téléphone étranger qui les chevauche est rogné à leur bord, jamais l'inverse. `ecluse.dart` est autorisé pour cela. Option éteinte, rien ne change. **Fini quand** : tous les cas des deux sondes de #1575, 0 caractère de date ou d'heure démasqué contre `main`, 0 chiffre de téléphone en clair hors du chevauchement ; familles de témoins à 10 % au plus, ou dites.

### P2-1059 (décision 284)

Agent E. Fichiers prévus : `adresse_detector.dart`, un test. Cinq chiffres collés à une lettre ou à un tiret devant ne sont pas un code postal. « F-70000 Vesoul », « F70000 », « B-1000 Bruxelles », « CH-1200 » restent lus. **Fini quand** : 200 codes à lettre suivis d’un mot, 0 `[ADRESSE_n]` ; 200 adresses à préfixe de pays, 0 en clair. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1060 (décision 284)

Agent E. Coût accepté à la décision 283. Un adjectif, un verbe, un jour, un mois ou un mot du lexique courant n’est pas une ville ; un mot à majuscule inconnu le reste. **Fini quand** : 100 mots d’usage derrière un complément, 5 % masqués au plus ; 200 villes étrangères inventées, 0 en clair de plus que sur `main`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1040, seconde reprise (décision 284)

Agent A, sur la branche de #1607, `main` intégrée. Les 9 dossiers démasqués sont réglés, bien. Reste la sonde : « Compte », « Rendu », « Kit », « Pansements », « Scanner », « Thoracique », « Radio », « Stade », « Permis », « Norme », « Fontaine », « Menu » suivis d'une lettre et d'un point sont pris pour un prénom et une initiale. Règle : le premier mot n'est lu que s'il est un prénom connu (liste écrite ou INSEE) ou porte une lettre étrangère, et n'est pas un nom commun ; le mot qui annonce une personne ne suffit plus seul. **Fini quand** : chaque famille de témoins de la sonde à 10 % au plus, 5 % en tout ; « Vu X lundi. » sur les 200 noms aveugles, 40 en clair au plus ; `compare_aleatoire.sh --dossiers`, 0 démasqué. Mets la description de la PR à jour.

### P2-1061 (décision 285)

Agent C. Mesuré par la sonde de #1575 : 170 à 200 cas sur 200. Fichiers prévus : `telephone_detector.dart`, un test. Cause probable, à vérifier d’abord : dans `_international`, « 62 12 mars » passe pour une date en tête. Une date commence à son propre jour, pas au groupe d’avant. **Fini quand** : numéros de 7 à 12 chiffres × 14 suites de la sonde × 200, 0 chiffre du numéro en clair et 0 date ou heure démasquée, option éteinte et allumée. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1062 (décision 285)

Agent C, EN PREMIER. Mesuré dans `agent/specs/P2-1055.md`, « Temps ». Un document long bloque la démo. D’abord un profil : nommer la passe responsable, chiffres à quatre tailles sur un texte dense en noms (générateur avec graine). Puis corriger cette passe et elle seule, sans changer une seule sortie. Fichiers prévus : le fichier de `packages/ecluse_redact/lib/` que le profil désigne, un test de croissance. **Fini quand** : 64 000 caractères en 10 s au plus sur la même machine, croissance proche de linéaire ; `garde_couverture.sh` : 0 document changé, dans un sens ou dans l’autre ; `compare_aleatoire.sh` et `--dossiers` : sorties identiques. Si la cause demande une refonte, arrête-toi au profil et propose.

### P2-1063 (décision 285)

Agent B. Fichiers prévus : `name_detector.dart`, un test. Une règle par PR, dans l’ordre : la seconde mention d’un nom à élision déjà masqué (texte et pièce suivante), puis « VEUVE NOM » en tête de texte, puis les noms en deux mots (« NÉE DOS SANTOS », « BEN HADJ SALEM », « VEUVE QUORVAUX BRELARD » : le second mot reste en clair), puis les métiers et les états pris pour un nom (« SON FILS AGRICULTEUR », « SA SŒUR NOTAIRE », sonde de #1620). Rejoue toujours avec le nom déjà connu ailleurs dans le texte ou le dossier. **Fini quand** : 200 noms à particule ou élision, 0 seconde mention en clair ; 200 témoins en capitales écrits à l’aveugle, 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1064 (décision 285)

Agent B. Mesuré sur le troisième corpus (P2-1053), qui ne doit servir à régler aucune règle : n’en lis pas les phrases ratées. Écris ton propre jeu : 300 phrases en capitales sans personne, à l’aveugle, coupées en deux moitiés, la première pour régler, la seconde pour mesurer. Corriger par règle générale, pas mot à mot. **Fini quand** : la seconde moitié baisse d’un tiers au moins ; les trois corpus donnés avant et après, aucun nom de plus en clair ; toute règle qui retire du masquage est essayée avec un second nom juste derrière. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1037, reprise (décision 285)

Agent F. Ton travail de #1618 est fusionné ; tu as eu raison de t'arrêter plutôt que d'afficher des cases sans effet. `packages/ecluse_demo/lib/src/server.dart` et ses tests sont autorisés. Fais les deux points de ta description, avec **deux cases seulement, dates et communes**, décochées (ta mesure P2-1055) ; le serveur refuse les autres familles en 400, sans recopier la valeur reçue. Sous chaque case, sa limite : les mois et les jours seuls restent lisibles ; une commune n'est lue que derrière une préposition ou un code postal. **Fini quand** : le « Fini quand » de la fiche, plus un test HTTP par refus (nom inconnu, type faux, champ envoyé avec `apercuId`).

### P2-1065 (décision 286)

Agent E, EN PREMIER. Restes mesurés dans #1623 : 50 noms sur 50 en clair pour chacun. Fichiers prévus : `tableau_csv.dart`, son test. Mots de personne ajoutés à ta liste fermée, avec « du », « de l’ », « de la » entre « nom » et le mot ; mêmes soudures. « Nom du produit », « Nom du service », « Nom du fichier » restent lus comme sur `main`. **Fini quand** : ces en-têtes × 4 soudures × 50 noms, 0 en clair, colonne et mention suivante ; 20 en-têtes de choses, 0 cellule masquée de plus. Seconde règle, seconde PR, vue par la sonde de #1623 : un formulaire à deux colonnes (« Nom client;Quorvaux » puis « Ville;Besançon ») n'est pas un tableau ; les libellés de gauche restent lisibles et « Quorvaux » est masqué ; les cellules « En attente », « Non renseigné », « À préciser » n'apprennent aucun nom. Essaie toujours l'en-tête à côté de « Patient », « Agent », « Résident », « Bénéficiaire ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1059, reprise (décision 286)

Agent E, sur la branche de #1624, `main` intégrée. Tu as eu raison de bloquer : la fiche aurait démasqué 150 noms sur 150. **Voie 1 retenue** : la lecture « code postal » d'un code (« N° X12345 ») n'est écartée que si le mot suivant est un mot courant, par les listes qui existent déjà ; un mot inconnu reste masqué comme aujourd'hui, même si son type est faux. **Fini quand** : tes trois tournures × 50 patronymes inventés, 0 en clair, nom déjà connu ailleurs compris ; 100 mots courants derrière un code, 10 masqués au plus ; « F70000 », « FR-25000 », « CS », « BP », « CP », « TSA », « ZA », « ZI », « ZAC » inchangés ; 0 caractère démasqué, texte seul et dossiers.

### P2-1066 (décision 287)

Agent C, EN PREMIER. Proposition 1 de `agent/specs/P2-1062.md`. Fichiers prévus : `email_detector.dart`, un test. Ne chercher qu’autour des « @ », « [at] » et des autres formes déjà lues. **Fini quand** : 64 000 caractères 25 % plus vite sur la même machine ; sorties du détecteur identiques, empans et confiances, sur les corpus, les courriels coupés, accentués et dictés ; `garde_couverture.sh`, `compare_aleatoire.sh` et `--dossiers` : sorties identiques.

### P2-1067 (décision 287)

Agent C. Proposition 2 de `agent/specs/P2-1062.md`. Un document, aucune ligne de production. Fichier prévu : `agent/specs/P2-1067.md`. **Fini quand** : tableau drapeau × détecteur ; un prototype hors dépôt mesuré à 64 000 caractères ; la preuve d’équivalence proposée ; le découpage en fiches.

### P2-1068 (décision 287)

Agent F. La démo accepte 500 000 caractères, alors que 64 000 prennent plus de 30 s. Fichiers prévus : `packages/ecluse_demo/web/index.html`, `server.dart` si nécessaire, leurs tests. Au-delà de 40 000 caractères, un message avant l’envoi : « texte long, compter une minute ou plus ». Aucun refus nouveau. **Fini quand** : le message paraît à 40 001 caractères et pas à 40 000, au clavier et sur un téléphone.

### P2-1069 (décision 287)

Agent A. La pièce suivante du dossier la masque déjà ; le même texte, non. Fichiers prévus : `ecluse.dart`, un test. Même règle additive. **Fini quand** : 200 noms étrangers inventés, 0 seconde mention en clair dans le texte et dans la pièce suivante ; 100 témoins, 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1056, reprise (décision 287)

Agent D. Ta cause est la bonne : `identifiant_cle_invalide_detector.dart` et son test sont autorisés. Ta garde de fin, plus un chiffre exigé en dernière position : la clé d'un IBAN français est numérique, la lettre légitime d'un compte est avant elle. L'IBAN reste masqué en entier, le type peut devenir `identifiant` ; dis ce que devient l'avertissement « à vérifier ». Seconde règle, seconde PR : un IBAN tronqué **sans** libellé, en partie en clair dans 200 cas sur 200, français comme étranger. **Fini quand** : 200 IBAN tronqués suivis d'un nom, 0 lettre du nom avalée, 0 chiffre de l'IBAN en clair, 0 nom démasqué ; 0 caractère démasqué, texte seul et dossiers.

### P2-1057, reprise (décision 287)

Agent A. Pas de lexique nouveau. Prends l'inverse : ne masque derrière le rôle que ce qui est **reconnu** comme une personne, avec les listes déjà dans le dépôt : patronyme ou prénom des fichiers INSEE, ou mot à lettre ou particule étrangère, et qui n'est pas un mot d'usage. Un nom inventé absent des listes reste en clair : écris-le dans `LIMITES.md`. **Fini quand** : 200 patronymes INSEE tirés avec graine × 9 rôles, 10 % en clair au plus ; tes 200 témoins, 5 % de plus que `main` au plus ; 0 caractère démasqué, texte seul et dossiers.

### P2-1070 (décision 288)

Agent E, EN PREMIER, sur la branche de #1634, `main` intégrée. La sonde y voit 50 régressions : un vrai tableau « Nom;Poste » dont tous les noms sont des mots de ta liste (« Ville », « Chambre ») repart en clair. Remède : la lecture « formulaire » AJOUTE la valeur de droite, elle ne retire rien de ce que `main` masque tant qu’un doute existe ; les libellés de gauche ne redeviennent lisibles que si l’en-tête n’est suivi d’aucun en-tête de colonne connu et si deux libellés au moins sont dans la liste. « À définir », « Voir dossier », « Sans objet », « Aucun », « En cours », « Confidentiel », « Obligatoire » n’apprennent aucun nom. **Fini quand** : tous les cas de la sonde de #1634 ; 200 formulaires inventés, 0 valeur en clair ; 200 tableaux « Nom;X », 0 nom en clair de plus que sur `main`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1071 (décision 288)

Agent B. Restes dits dans #1636. Fichiers prévus : `secret_detector.dart`, un test. « de », « du », « pour » et un nom de quatre mots au plus sont admis entre le libellé et un deux-points ou un signe égal. **Fini quand** : ces libellés × 50 valeurs, 0 code en clair, 0 nom démasqué ; 200 témoins, 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1072 (décision 289)

Agent B. Fichiers prévus : `name_detector.dart`, un test. Le verbe est avalé par le nom : le nom reste masqué comme aujourd’hui, mais le dossier apprend le patronyme sans le verbe. Ajouter à ce qui est appris, ne rien retirer. **Fini quand** : 200 noms × 20 verbes, 0 en clair en pièce 2 ; aucun mot de plus masqué sur les trois corpus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1073 (décision 289)

Agent B. Mêmes fichiers. **Fini quand** : 200 noms × 6 annonces, 0 seconde mention en clair, texte et pièce suivante ; 200 témoins en capitales sans hausse ; rejoué avec un second nom juste derrière et un nom déjà connu ailleurs. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1063, reprise (décision 289)

Agent B, sur la branche de #1639, `main` intégrée. **Issue A retenue** : un nom à particule que l'utilisateur a lui-même fourni doit être masqué ; `patronymes_connus_test.dart` et `LIMITES.md` § 8 sont autorisés. D'abord la régression que tu as trouvée toi-même : pièce 1 « N'DIAYE Paul Ousmane-Solène N'Diaye … », pièce 2 « Le traitement de N'Diaye est prêt. » : le dossier apprend tout ce que `main` apprenait, plus les noms composés ; réunion, jamais remplacement. La sonde de #1639 en donne 37 cas, dont la particule « VAN » en clair devant un courriel : rejoue-les tous. Seule la règle 1 est attendue dans cette PR. **Fini quand** : `compare_aleatoire.sh --dossiers`, 0 démasqué sur 25 000 ; tes mesures de seconde mention tenues.

### P2-1064, précision (décision 289)

Agent B. Tu as raison, 300 phrases ne mesurent rien à 0,2 %. Les phrases en capitales de `generate_corpus_travail_neuf.py` (deuxième corpus) sont autorisées pour régler ; le troisième corpus (`neuf_2`) reste interdit au réglage et sert de mesure. **Fini quand** : les capitales du troisième corpus passent de 2,7 % à 1,8 % de mots masqués à tort au plus, aucun nom de plus en clair sur les trois.

### P2-1074 (décision 290)

Agent D. Branche neuve. Lis « P2-1056, reprise (décision 287) » plus haut : la cause, le fichier autorisé (`identifiant_cle_invalide_detector.dart`), les deux règles et le « Fini quand » valent ici tels quels.

### P2-1075 (décision 290)

Agent B, d’après ta mesure de #1642. Jeu à l’aveugle de 600 phrases en capitales **avec** une personne, le nom entouré de mots ordinaires (verbe après, état, métier, lieu de soin), en deux moitiés ; `travail` et `travail_neuf` peuvent orienter, jamais le troisième corpus. C’est la correction la plus risquée pour les fuites : toute règle qui raccourcit un nom est rejouée avec un second nom juste derrière, un nom déjà connu ailleurs dans le texte et dans le dossier, et une particule. Un mot n’est rendu lisible que s’il est dans une liste de mots courants sans patronyme INSEE. **Fini quand** : la seconde moitié perd un tiers de ses mots masqués à tort ; aucun nom de plus en clair, sur ce jeu et sur les trois corpus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1076 (décision 290)

Agent F. Ta proposition 3. Fichiers prévus : `packages/ecluse_demo/web/index.html`, un test. **Fini quand** : les secondes s’affichent à l’envoi et à l’aperçu, le compteur s’arrête au résultat comme à l’erreur ; un lecteur d’écran n’est pas interrompu à chaque seconde ; aucune valeur du texte n’apparaît.

### P2-1077 (décision 290)

Agent F. Ta proposition 2. Fichier prévu : `agent/specs/P2-1077.md`. **Fini quand** : routes bloquées listées avec leur temps, options (isolate, autre) avec coût, effet sur l’aperçu à usage unique et l’audit de session, découpage en fiches.

### P2-1078 (décision 290)

Agent A. Fichiers prévus : `identifiant_detector.dart`, un test, `LIMITES.md`. Libellés déjà lus (pièce d’identité, compte, routage, client, salarié) ; entre eux et la valeur, huit mots au plus sans fin de phrase, finis par « est », « est le », « : » ou une parenthèse ouvrante. La valeur garde la forme que chaque règle exige déjà ; une date, un montant, un téléphone gardent leur type. **Fini quand** : 5 libellés × 6 tournures inventées × 50 valeurs, 5 % en clair au plus ; un nom, une adresse ou un nombre d’usage dans l’intervalle garde son sort de `main` ; 200 témoins (« le numéro de dossier suivi par le service est le 4 »), 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1079 (décision 290)

Agent D, après P2-1074. Fichiers prévus : `packages/ecluse_core/lib/src/detectors/secret_detector.dart`, un test. (1) Préfixes publics de clés documentés par leurs éditeurs (AWS, Square, Slack, Twilio, Stripe, GitHub, Google) : dis lesquels sont déjà lus, ajoute les autres, longueur et alphabet exacts. (2) Libellés : « API Key utilisée : », « « API Key » désigne », « mot de passe de connexion : », « la clé de chiffrement est la suivante : ». Valeurs fabriquées seulement, jamais une vraie clé. Une règle par PR. **Fini quand** : 50 valeurs par forme, 0 en clair ; 200 témoins (hachages de commit, références, noms de fichier), 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1080 (décision 290)

Agent D. Fichiers prévus : le détecteur de cartes de P2-1007, un test. Seulement derrière « carte de crédit », « carte bancaire », « credit card », « Visa », « Mastercard », « Amex » (six mots au plus avant la valeur) : 13 à 19 chiffres, groupes quelconques, même si la clé est fausse ; ailleurs, rien ne change. **Fini quand** : 200 valeurs × 5 libellés, 0 chiffre en clair ; un montant, un téléphone ou un IBAN derrière ces mots garde son type ; 200 témoins, 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1081 (décision 291)

Agent C, EN PREMIER. Fiche 1 de `agent/specs/P2-1067.md`, fichiers prévus compris. Aucun changement de sortie ni de vitesse attendu. **Fini quand** : le test de garde échoue si l’on ajoute une lecture directe d’un drapeau ; `garde_couverture.sh`, `compare_aleatoire.sh` et `--dossiers` : sorties identiques.

### P2-1082 (décision 291)

Agent C. Fiche 2 de la spec. Sécurité (spec, « Exigences de sécurité ») : rien en global, rien qui survive à un appel de `redact`, aucune valeur dans un message. **Fini quand** : 64 000 caractères 40 % plus vite sur la même machine ; mode vérification (chaque résultat repris est recalculé et comparé) à 0 divergence sur toute la suite ; sorties identiques, texte seul et dossiers ; test de cloisonnement entre deux appels et deux dossiers ; mémoire consommée mesurée.

### P2-1083 (décision 291)

Agent C. Fiche 3 de la spec. Sécurité (spec, « Exigences de sécurité ») : rien en global, rien qui survive à un appel de `redact`, aucune valeur dans un message. **Fini quand** : 64 000 caractères en 12 s au plus sur la machine de la spec ; mêmes contrôles que P2-1082.

### P2-1084 (décision 291)

Agent E. Fuites anciennes de la sonde de #1634 : un seul libellé inconnu et tout le bloc est relu comme un tableau, la valeur de « Nom client » reste en clair. Fichiers prévus : `tableau_csv.dart`, son test. La lecture ajoute seulement : une ligne « libellé de personne ; valeur » dans un bloc à deux colonnes est lue même si un autre libellé est inconnu, dès qu’une ligne prouve le formulaire. **Fini quand** : 200 formulaires inventés avec un à trois libellés inconnus, 0 nom en clair ; 200 tableaux « Nom;X », 0 nom de moins que sur `main` ; témoins de la sonde sans hausse. L’indicateur est donné avant et après.

### P2-1085 (décision 292)

Agent A. Fuites anciennes listées par la sonde de #1643. Fichiers prévus : `prenom_insee_detector.dart`, `name_detector.dart`, un test. Une règle par PR, capitales d’abord. Mêmes indices que P2-1040 (prénom connu, lettre ou particule étrangère), même ajout en dernière couche. **Fini quand** : 200 noms inventés par forme, 20 en clair au plus, texte seul et pièce suivante ; 200 témoins écrits à l’aveugle (« PERMIS B. VALABLE »), 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1086 (décision 292)

Agent B. Une règle par PR, dans cet ordre. Fichiers prévus : `name_detector.dart`, un test. Les noms en deux mots s’ajoutent après la lecture, comme `_ajouteNomsComposes`. **Fini quand** : 200 noms par forme, 0 second mot en clair ; tes témoins en capitales ne montent pas, et baissent avec la règle des métiers ; rejoué avec un nom déjà connu ailleurs, dans le texte et le dossier. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1087 (décision 293)

Agent A, EN PREMIER, avant P2-1085. Mesuré par la sonde de #1650 : 240 / 1 500 en clair, tous sur « client » et « matricule du salarié ». Fichiers prévus : `identifiant_detector.dart`, le test de P2-1078. (1) La valeur admise à distance est celle de la lecture directe : préfixe de lettres, trait d’union, « _ », point. (2) Un nombre suivi d’une unité, d’une devise ou d’un nom de chose (« 12 000 dossiers », « 3 500 euros »), ou derrière « solde », « total », « montant », reste lisible. Une règle par PR. **Fini quand** : 5 libellés × 6 tournures × 50 valeurs à préfixe, 5 % en clair au plus ; famille « montants et quantités » de la sonde, 2 sur 12 au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1088 (décision 293)

Agent D. Fichiers prévus : `identifiant_ocr_detector.dart`, un test. Même règle que `_finIban` : les deux derniers signes d’un IBAN français sont des chiffres, ou des lettres d’OCR collées à un chiffre, jamais le début d’un mot. **Fini quand** : 200 IBAN tronqués × ces suites, 0 mot entamé, 0 chiffre en clair ; les IBAN lus par OCR des tests existants inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1089 (décision 293)

Agent D, EN PREMIER : c’est une fuite de secret, ancienne. Trouve d’abord l’étape qui la perd (résolution, rognage de fin, normalisation), écris-la dans la PR ; le fichier désigné est autorisé. **Fini quand** : 500 clés par préfixe finissant par « _ », « - », « _- », 0 en clair par `Ecluse.redact`, texte seul et dossier ; restauration refusée comme pour tout secret ; aucune ponctuation de fin de phrase avalée. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1090 (décision 293)

Agent F. Dit dans #1657. Fichiers prévus : `packages/ecluse_demo/web/index.html`, un test. Le message d’attente et le compteur sont visibles à l’endroit où se trouve le bouton pressé. **Fini quand** : sur 1100 × 800 et sur un téléphone émulé, message et compteur dans la fenêtre après chacun des boutons d’envoi, sans saut de page ; lecteur d’écran non interrompu.

### P2-1091 (décision 293)

Agent F. Documentation seulement : `packages/ecluse_demo/SCENARIO-10-MIN.md`. Rejoue chaque étape sur la démo d’aujourd’hui et corrige ce qui a changé : cases « dates » et « communes », formulaires, noms composés, codes PIN, message de texte long. Exemples inventés, aucun nom de prospect. Chaque phrase dite pendant la démo est vraie de ce que montre l’écran ; ce qu’Écluse ne fait pas est dit aussi. **Fini quand** : le scénario joué de bout en bout en 10 minutes au plus, sortie de chaque étape vérifiée.

### P2-1092 (décision 294)

Agent D. Sonde de #1656 : aucun de ses 57 témoins n’était couvert par les tests. Fichiers prévus : `carte_bancaire_detector.dart`, un test. Une règle par PR : (1) la valeur ne franchit pas une fin de ligne au-delà du premier groupe et ne prend pas une donnée voisine qu’un détecteur plus précis lit seule ; (2) « M. », « Mme » dans l’intervalle, « carte bleue », « CB » ; (3) une suite d’années, un nombre derrière « IMEI », « colis », « suivi », « référence », « plafond » reste comme sur la version d’avant P2-1080. **Fini quand** : tous les cas de la sonde ; 200 cartes × 6 libellés, 0 chiffre en clair ; témoins de la sonde, 6 sur 57 au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1093 (décision 294)

Agent E. Vu par le pilote en contrôlant P2-1084. Fichiers prévus : `tableau_csv.dart`, son test. Libellés de personne ajoutés à une liste fermée : tuteur, curateur, mandataire, médecin traitant, référent, infirmier référent, personne de confiance, personne à prévenir, conjoint, père, mère, employeur excepté. Seulement dans un formulaire prouvé, seulement en ajout. En tableau à en-tête (« Nom;Tuteur;Ville »), mesurer d’abord, puis même règle en seconde PR. **Fini quand** : 200 formulaires inventés, 0 nom en clair ; « Tuteur;Oui », « Référent;à définir » n’apprennent rien ; témoins de la sonde sans hausse. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1094 (décision 294)

Agent A. Suite de P2-1085, une règle par PR, dans cet ordre. Mêmes fichiers, même « Fini quand ».

### P2-1095 (décision 295)

Agent B, EN PREMIER. Le pilote a corrigé le chemin de P2-1072 ; « DR TOUJOURS APPELLE » apprend encore « TOUJOURS ». Une consigne de soin qui perd sa négation change de sens : c’est plus grave qu’un sur-masquage. Fichiers prévus : `ecluse.dart` ou `name_detector.dart`, là où le dossier apprend, un test. Une garde unique au moment d’apprendre, sur la liste `_grammaticauxAvantVerbe` (déplace-la, complète-la : mots grammaticaux seulement, jamais un patronyme INSEE porté couramment). **Fini quand** : 60 mots grammaticaux × 20 amorces, 0 mot de « Il ne faut pas la lever, jamais seule, toujours avec l’aide de deux personnes » masqué dans la pièce suivante ; 200 patronymes INSEE, aucun de moins appris que sur `main` ; un test de la même phrase dans un texte seul. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1096 (décision 295)

Agent A. Sonde de #1663 : la particule ou la lettre étrangère suffit, quel que soit le mot de devant ; 23 propagations sur 24. Fichiers prévus : `prenom_insee_detector.dart`, un test. Quand le seul indice est la particule, le premier mot ne doit pas être un mot courant, un verbe ni un mot de trajet, dans les deux casses. **Fini quand** : témoins de la sonde, 10 % au plus par famille ; 200 noms étrangers inventés, 0 en clair de plus que sur `main`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1097 (décision 295)

Agent A. Règle 2 de P2-1087, plus un reste vu par le pilote : deux valeurs jointes par « et », « ou », une virgule ou « / ». Mêmes fichiers. **Fini quand** : le « Fini quand » de P2-1087 pour les montants ; 200 paires de valeurs, 0 en clair. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1098 (décision 295)

Agent A. Suite de P2-1094, une règle par PR. Mêmes fichiers, même « Fini quand ».

### P2-1099 (décision 295)

Agent F. Rapport `agent/specs/P2-1099.md`, aucune ligne de production. Écris 150 consignes de soin inventées, à l’aveugle, avec négation, quantité, horaire, latéralité ou exception, en prose et en capitales, dans des dossiers de trois pièces. Compte celles où un mot qui porte le sens (négation, nombre, côté, « sauf ») est masqué. **Fini quand** : le tableau par type et par écriture, la cause de chaque cas, et trois fiches au plus.

### P2-1100 (décision 296)

Agent A, EN PREMIER. Reste de P2-1097. Fichiers prévus : `identifiant_detector.dart`, un test. Deux à quatre valeurs jointes par « et », « ou », une virgule ou « / », de la même forme que la première. **Fini quand** : 200 paires et 100 triplets, 0 en clair, lecture directe et éloignée ; « CL-863940 et 12 dossiers », « CL-863940, 70000 Vesoul » gardent le sort de `main`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1101 (décision 296)

Agent A. Reprise de P2-1097 : #1669 a été écartée, sa sonde a trouvé 127 numéros masqués par `main` et rendus lisibles (« Le numéro de client est le 4458123 Patients : », « de Mme Total est : », « 4458123 100 patients suivis », « 30001000000 »). Fichiers prévus : `identifiant_detector.dart`, un test, `LIMITES.md`. Un nombre ne redevient lisible que si TOUTES ces conditions tiennent : la valeur n'est pas annoncée par « est », « est le », « est la » ou « n° » dont le sujet est le libellé ; le nom de chose, en minuscules, au pluriel, finit la proposition et n'est pas suivi de « : » ; un seul nombre ; aucun mot de montant à majuscule ou derrière un titre ; pas d'exception « million rond ». Si ces conditions laissent moins de 6 des 12 témoins de P2-1097 lisibles, s'arrêter et le dire : le masquage actuel est alors le bon choix. **Fini quand** : les cas de la sonde de #1669 (commentaire de la PR), écrits en test, restent tous masqués. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers, hors les témoins de la fiche.

### P2-1102 (décision 297)

Agent E, EN PREMIER. Fichiers prévus : `tableau_csv.dart`, un test. La colonne « Tuteur », « Médecin traitant », « Personne de confiance »… d’un tableau prouvé est lue par `_nomsDeRole`, tel que `main` l’a après la décision 297. **Fini quand** : 200 tableaux, 0 nom en clair ; les réponses du test « métier, état ou locution » (juge, cardiologue, refuse, absent…) placées en cellule ne changent ni le tableau ni les pièces suivantes du dossier. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1103 (décision 297)

Agent F. Type `mesure` : ne rien corriger. Pour chaque voie d’apprentissage du dossier (civilité, parenté, « NÉE », formulaire, tableau, en-tête de courriel, signature, « Le docteur »), 60 mots courants du soin et du bureau (états, métiers, repas, verbes) placés à la place du nom ; compter ceux qui sont masqués dans la pièce suivante « Il ne faut pas la lever, très bien… » et dans une phrase qui les contient. Rendre un tableau voie × nombre, dix exemples par voie, et la voie la plus coûteuse. **Fini quand** : tableau dans `agent/specs/P2-1103.md`, commande et graine écrites.

### P2-1104 (décision 298)

Agent E, EN PREMIER. Fichiers prévus : `tableau_csv.dart`, un test. D’abord mesurer, sur 40 libellés courants (« Assistante sociale », « Visiteur », « Interlocuteur », « Représentant légal », « Contact », « Rédacteur », « Demandeur », « Signataire », « Responsable », « Chauffeur », « Accompagnant »…), lesquels laissent un nom en clair en formulaire et en colonne. Puis ajouter à `_libellesDeRole` les quinze plus utiles. **Fini quand** : le tableau de mesure est dans la PR, 0 nom en clair pour les libellés ajoutés, et vingt réponses ordinaires par libellé (« Oui », « En vacances », « Accueil », « Service technique »…) ne changent ni le texte ni la pièce suivante. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1105 (décision 298)

Agent B. Reprise de P2-1095 : #1677 est écartée, sa sonde montre que « Sans » (3 548 naissances), « Celle », « Deux », « Bien », « Tard », « Car » sont des patronymes attestés, dont la seconde mention partait en clair. Fichiers prévus : `ecluse.dart`, `name_detector.dart`, un test. Construction : le mot reste appris, mais marqué, comme `_marqueMetier` le fait déjà : (1) en minuscules (« ne », « pas », « sans », « trois »), il n’est jamais repris ; (2) avec sa capitale (« Sans refuse », « Voir Deux demain »), il l’est, y compris en tête de phrase ; (3) dans une phrase toute en capitales, il l’est sauf devant ou derrière un autre mot grammatical ou un infinitif (« NE PAS LEVER », « SANS SEL »). Même règle dans un texte seul. **Fini quand** : les cas en régression de la sonde de #1677 restent masqués comme sur `main`, et « Il ne faut pas la lever, très bien, toujours elle. NE PAS LEVER. » est intact après chacun des mots de la liste et chacune des vingt amorces du test de #1677. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; tout caractère démasqué est un mot grammatical en minuscules, nommé dans la PR.

### P2-1106 (décision 299)

Agent F, EN PREMIER. Fichiers prévus : `ecluse.dart`, `name_detector.dart` (`patronymeEtabli`), un test. `agent/specs/P2-1103.md` montre 5 témoins sur 5 en clair par voie. Apprendre ces noms par la voie marquée qui existe (`_marqueMetier` : repris tel quel, avec sa capitale seulement), jamais par la voie forte. Un mot courant (`nomsCommunsSujet`, métiers, états, verbes conjugués, mots grammaticaux) n’est pas appris par ces voies. **Fini quand** : 200 noms inventés par voie, pièce courte et longue, 0 en clair dans la seconde pièce ; les 60 mots courants de P2-1103 n’y sont pas plus masqués que sur `main` ; « Il ne faut pas la lever » reste intact. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1107 (décision 299)

Agent E, EN PREMIER. Fichiers prévus : `name_detector.dart`, `nom_minuscules_detector.dart`, un test, `LIMITES.md`. 58 mots courants sur 60 sont masqués derrière une civilité, même en note longue (`agent/specs/P2-1103.md`). Un verbe conjugué, un état ou un métier **en minuscules**, dans un texte de casse ordinaire, n’est pas un nom. Un mot inconnu en minuscules reste masqué (« Mme quorvaux »). **Fini quand** : les 60 mots restent lisibles dans les quatre tournures du rapport ; 200 noms inventés en minuscules et les patronymes INSEE qui sont aussi un verbe ou un état : aucun en clair de plus que sur `main`, sauf ceux de la liste des mots courants, comptés et nommés dans la PR. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1108 (décision 299)

Agent A. #1681 est écartée : sa sonde montre « Bilan J. von Hartzen » et « Résident J. van Holubek » en clair (176 cas). Fichiers prévus : `prenom_insee_detector.dart`, un test, `LIMITES.md`. Quand le premier mot est courant, il sort de l’intervalle et « J. von Hartzen » reste masqué (« Bilan [NOM_1] ») ; il n’y a rien à démasquer d’autre, et une commune qui suit « TER » n’est pas apprise. **Fini quand** : les 176 cas de la sonde gardent l’initiale et le patronyme masqués, texte seul et dossiers ; les cinq familles de P2-1096 gardent leur premier mot lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1109 (décision 300)

Agent A. Lis la fiche P2-1098 : sa règle 3 (« Anne G. Le Goff ») est fusionnée par #1685. Fais les formes restantes, une PR par forme, sur une branche neuve. Fichiers prévus : ceux de P2-1098. **Fini quand** : ceux de P2-1098, forme par forme. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1110 (décision 300)

Agent C. Type `mesure` : ne rien corriger. Document de 64 000 caractères du rapport P2-1062, après P2-1082 et P2-1083. Rendre la part de chaque étage de `redact`, le nombre de lectures du détecteur de noms, reprises comprises, et le temps à 8 000, 16 000, 32 000 et 64 000 caractères, pour dire si le coût reste plus que linéaire. Jusqu’à trois propositions avec leur gain attendu. **Fini quand** : rapport `agent/specs/P2-1110.md`, commandes écrites.

### P2-1111 (décision 300)

Agent C. Fichiers prévus : `ecluse.dart`, un test. P2-1105 relit tout le texte dès qu’une entité écartée porte un mot grammatical : le document de mesure de 64 000 caractères passe de 16 à 22 secondes. Ne relire que ce qui peut changer (le paragraphe, ou l’étage des noms seul), ou décider sans relire quand l’empan ne porte que des mots grammaticaux (« ET NE », « POUR TROIS » ; attention à « DE SA », vrai patronyme). Un essai du pilote qui limitait la relecture aux mots appris a été abandonné : il remasquait « POUR TROIS ANS » dans les textes en capitales. **Fini quand** : au plus 5 % de temps en plus par rapport à la lecture sans P2-1105, et sortie identique à `main` sur les trois corpus de travail bout à bout, 25 000 textes et 12 000 dossiers aléatoires.

### P2-1112 (décision 301)

Agent B, EN PREMIER. Fichiers prévus : `name_detector.dart`, un test, `LIMITES.md`. `agent/specs/P2-1099.md` donne les 24 cas. Derrière un patronyme déjà lu, tout en capitales, le nom s’arrête devant une négation (`NE`, `N’`, `PAS`, `PLUS`, `JAMAIS`, `AUCUN`, `SANS`), puis, dans une seconde règle de la même PR, devant une préposition, un moment ou un verbe conjugué (`AVANT`, `APRÈS`, `AU`, `PAR`, `SUR`, `EN`, `TOUTES`, `DOIT`, `MANGE`, `RESTE`…). Le premier mot derrière la civilité, ou derrière un prénom, reste toujours masqué (« MME SANS », « MME CLAIRE MARCHE »). Un second nom homonyme (« MME QUORVAUX MARCHE ») n’est rendu que si un autre mot de phrase le suit. **Fini quand** : les 24 cas gardent tous leurs mots ; 200 patronymes simples, composés et à particule, avec et sans prénom : aucun mot de nom en clair ; les patronymes INSEE homonymes sont comptés et nommés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, sur les trois corpus ; 0 nom démasqué, texte seul et dossiers.

### P2-1113 (décision 301)

Agent E, après P2-1107. Fichiers prévus : `tableau_csv.dart`, un test. La mesure de #1689 montre 10 noms sur 10 en clair, en formulaire et en colonne, pour une trentaine d’autres libellés. Ajouter ceux dont la valeur est d’ordinaire une personne ; les laisser de côté, avec la raison, quand la valeur est d’ordinaire un service. **Fini quand** : 0 nom en clair pour les libellés ajoutés ; trente réponses ordinaires par libellé ne changent ni le texte ni la pièce suivante. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, sur les trois corpus ; 0 nom démasqué, texte seul et dossiers.

### P2-1114 (décision 302)

Agent D, EN PREMIER. Branche neuve `claude/P2-1114-cartes`, partie de `main` : reporte dessus les commits de `claude/P2-1092-carte-lignes-voisins`, `-carte-civilite-cb` et `-carte-annees-references` (autorisé pour cette fiche seulement), une seule PR. Règles et « Fini quand » : ceux de la fiche P2-1092, plus les deux restes que tu as mesurés (« Carte de Mme Claire Martin : », « Sa carte, à débiter : », 200 sur 200 en clair). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1115 (décision 302)

Agent D. Mesure de l’agent D : 200 sur 200 en clair pour chaque libellé. Fichiers prévus : `identifiant_detector.dart`, un test. **Fini quand** : 200 valeurs par libellé, 0 en clair, lecture directe et éloignée ; « Permis de visite n° 14 », « Mutuelle : MGEN », « Allocataire CAF n° 2 du foyer », « La CAF a versé 1408 euros » et « Permis de construire n° PC0751162600 » ne sont pas plus masqués. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1116 (décision 302)

Agent D. 531 numéros tirés sur 1 000 restent en clair derrière « CNI : » ; « sa carte d’identité porte le numéro » : 200 sur 200. Fichiers prévus : `identifiant_detector.dart`, un test. **Fini quand** : 1 000 numéros de neuf signes en capitales et chiffres, dont au moins un chiffre, 0 en clair ; « Carte d’identité n° à demander » inchangé. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1117 (décision 302)

Agent D. 200 sur 200 en clair, écrit « Non traité » dans `LIMITES.md`. Fichiers prévus : `identifiant_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 200 plaques × 3 libellés, 0 en clair ; « Plaque : 1200 mm 75 » et « Les 2500 AB 12 lots » inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1118 (décision 302)

Agent E, EN PREMIER après la PR en cours. Mesures de l’agent E : `Nom;X⏎Établissement;EHPAD Les Tilleuls⏎Statut;actif`, 200 noms sur 200 en clair, 0 sans cette ligne ; avec « Date de naissance », le formulaire est refusé. Cause vue : la lecture d’établissement franchit le saut de ligne et avale le libellé suivant. Fichiers prévus : `etablissement_detector.dart`, `ecluse.dart`, `tableau_csv.dart`, un test neuf. **Fini quand** : 200 formulaires en « ; », tabulation et « | », ligne « Établissement » avant, après et au milieu, 0 nom en clair, 0 refus ; les tableaux vraiment irréguliers toujours refusés ; un nom d’établissement coupé par une vraie fin de ligne n’est pas moins masqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1119 (décision 302)

Agent E. 50 sur 50 en clair pour chacun des 8 rôles essayés ; 0 avec civilité ou prénom. C’est aussi l’étape 8:15 du scénario de démonstration (« Tuteur : Drouvier »). Fichiers prévus : `tableau_csv.dart`, `libelle_champ_detector.dart`, un test neuf ; réutiliser `_nomsDeRole`. **Fini quand** : 200 formulaires de cette forme, 0 nom en clair ; les réponses ordinaires des tests de P2-1093 et P2-1104 intactes, pièce suivante comprise. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1120 (décision 302)

Agent A. 200 sur 200 en clair pour chacune des deux formes. Une règle par PR. Fichiers prévus : `prenom_insee_detector.dart`, `name_detector.dart`, un test par règle. **Fini quand** : 200 noms par forme, 20 en clair au plus ; témoins à l’aveugle, 5 % au plus ; rien de nouveau appris au dossier pour « Prénom I. La Poste ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1121 (décision 302)

Agent A. 200 sur 200 en clair. Fichiers prévus : `prenom_insee_detector.dart`, un test. **Fini quand** : 20 en clair au plus, texte et dossier ; 200 témoins « lettre + particule » sans personne (« B. ter », « Salle B. »), 10 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1122 (décision 302)

Agent A. 10 sur 10 et 12 sur 12 en clair. Fichiers prévus : `identifiant_detector.dart`, un test ; prévenir dans la PR si `identifiant_detector.dart` a changé par l’agent D. **Fini quand** : ces familles × 50 valeurs, 5 % en clair au plus ; témoins de montants et de quantités de P2-1100 sans hausse. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1123 (décision 302)

Agent B. 200 sur 200 en clair. Fichiers prévus : `name_detector.dart`, un test. **Fini quand** : 0 sur 200 ; témoins écrits à l’aveugle, 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 caractère démasqué, texte seul et dossiers.

### P2-1124 (décision 302)

Agent F. Rapport `agent/specs/P2-1124.md`, rien à corriger. **Fini quand** : chaque chiffre a sa commande, sa graine, son commit et sa valeur rejouée ; les lignes fausses sont listées pour une tâche `doc`. Aucun chiffre d’un corpus tiers n’est cité.

### P2-1125 (décision 302)

Agent F. Rapport `agent/specs/P2-1125.md`, rien à corriger. P2-1103 en a trouvé une fausse. **Fini quand** : 60 affirmations au moins rejouées par `Ecluse.redact`, chacune « tient », « périmée » ou « non rejouable », avec son exemple.

### P2-1126 (décision 303)

Agent F. `bench/ETAT.md` est autorisé pour cette fiche. Trois agents signalent 36 écarts. Le pilote en a expliqué trois (décision 303, point 3) : « leurres » (« Lecture du Petit Prince »), IBAN dictés abîmés (une espace finale), témoin de 480 textes (« Excel », corrigé). **Fini quand** : chaque autre écart a le commit qui l’a introduit, avant et après, et un verdict « voulu », « sans effet » ou « recul » ; un recul devient une proposition de fiche ; `bench/controle_etat.py` sans écart.

### P2-1127 (décision 303)

Agent F. Lignes F1 à F5 de `agent/specs/P2-1124.md`, rejouées sur `main` du jour. Pour F1 (« masqués à tort »), la page annonçait 2 % quand `main` en était à 6 % ; la décision 303 le ramène à 0 sur 480. Chaque chiffre porte sa date et son commit. Aucun chiffre d’un corpus tiers.

### P2-1128 (décision 303)

Agent E, après P2-1118. #1700 est écartée : sa sonde montre un patronyme déjà connu qui repart en clair (« Paul Serre est arrivé. Mme serre de Vesoul… », « Nom : SERRE » puis « M. serre »). Repars de sa branche (autorisé), branche neuve. Ajoute trois gardes : (1) le mot n’est rendu que s’il n’est pas porté, toutes casses confondues, par un autre nom masqué du texte ni par le dossier, y compris appris derrière « Nom : », en signature ou avec un prénom ; (2) suivi de « de », « du », « le », « la » puis d’un mot, il reste masqué, sauf un verbe suivi d’un article (« refuse la toilette ») ; (3) même règle et même avertissement derrière « M », « m. », « MME », « dr », « LE DOCTEUR ». Mêmes fichiers. **Fini quand** : tous les cas en régression de la sonde de #1700, hors coût annoncé, restent masqués ; le « Fini quand » de P2-1107 tient. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1129 (décision 303)

Agent C. Proposition 1 de `agent/specs/P2-1110.md`, avec ses « Fichiers prévus » et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1130 (décision 303)

Agent C. Proposition 2 de `agent/specs/P2-1110.md`, avec ses « Fichiers prévus » et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1131 (décision 303)

Agent A, EN PREMIER. 100 sur 100 en clair, dans le texte et dans la pièce suivante. Fichiers prévus : `name_detector.dart`, `ecluse.dart`, un test. **Fini quand** : 200 noms inventés, 20 en clair au plus ; 200 témoins (« Grand-Mère » puis « Mère », « Petit-Déjeuner »), 5 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1132 (décision 303)

Agent A. 200 sur 200 en clair ; #1696 n’a traité que les noms à lettre étrangère. Fichiers prévus : `name_detector.dart`, un test. **Fini quand** : 20 en clair au plus ; les 200 témoins de `nom_double_repris_test.dart` intacts. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1133 (décision 304)

Agent B. La fiche P2-1086 garde sa règle 2, fusionnée ; il reste sa règle des métiers et des états. Ses branches existent déjà, d’où cet identifiant neuf : branche neuve partie de `main`. Mêmes « Fichiers prévus » et même « Fini quand » que P2-1086 pour cette règle. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1134 (décision 304)

Agent D. « N° demandeur d’emploi (à rappeler) : … » : 197 valeurs sur 200 en clair. Fichiers prévus : `identifiant_detector.dart`, un test. **Fini quand** : 200 valeurs fabriquées, 4 libellés à parenthèse, 0 en clair ; « (voir page 12) » reste lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1135 (décision 304)

Agent D. « Visa : <carte> 12 03 1985 » : 17 à 21 dates sur 200 sont mangées en partie. Fichiers prévus : `carte_bancaire_detector.dart`, un test. **Fini quand** : 200 cartes fabriquées, 3 groupements, date intacte et carte masquée en entier. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1136 (décision 304)

Agent D. Mesure d’abord, 200 valeurs fabriquées par forme ; règle seulement pour les formes en clair à plus de 10 %. Fichiers prévus : `identifiant_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % en clair au plus pour les formes traitées ; les témoins de `identifiant_ancienne_plaque_test.dart` et `identifiant_cni_courte_test.dart` intacts. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1137 (décision 304)

Agent E. « Nom;Quorvaux⏎Statut;actif » donne « Nom;[NOM_1]⏎[NOM_2];actif » ; « Établissement », « Ville », « Tuteur », « Structure », « Code postal » sont masqués de même dès que « Nom » ouvre la première colonne ; « Tél » avec une tabulation, 10 sur 10. Fichiers prévus : `tableau_csv.dart`, un test. **Fini quand** : sur 200 formulaires et tableaux inventés, aucun libellé d’une liste fermée n’est masqué ; un libellé qui est aussi un patronyme (« Ville ») reste masqué sans preuve que le bloc est un formulaire ; 0 nom démasqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1138 (décision 304)

Agent E. Sur 780 réponses jamais vues, 229 modifient le texte et 206 la pièce suivante. Compare trois voies sur un jeu neuf écrit avant toute lecture de la liste : reprise avec majuscule seulement, lexique de formes, liste actuelle. **Fini quand** : `agent/specs/P2-1138.md` donne voie, réponses modifiées, noms en clair. Aucune ligne de production.

### P2-1139 (décision 304)

Agent A. 140 sur 200 en clair selon la mesure de l’agent B : la rejouer d’abord. Fichiers prévus : `name_detector.dart`, un test. **Fini quand** : 20 en clair au plus sur 200 ; `nom_capitales_consigne_test.dart` intact (« MME QUORVAUX NE DORT PAS » garde sa consigne). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1140 (décision 304)

Agent B. Suite de P2-1112 : le verbe est masqué avec le nom quand le nom est déjà établi. Fichiers prévus : `name_detector.dart`, un test, `LIMITES.md`. Un mot qui est aussi un patronyme fréquent reste masqué. **Fini quand** : 200 consignes inventées, 10 % entamées au plus ; aucun nom démasqué, y compris en second nom et dans la pièce suivante. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1141 (décision 304)

Agent F. 300 dossiers inventés de trois pièces : quels mots courants sont masqués dans la deuxième ou la troisième pièce seulement parce que la première les a appris ? **Fini quand** : `agent/specs/P2-1141.md` donne les causes classées par fréquence, avec un exemple et le fichier fautif pour chacune ; trois fiches proposées au plus.

### P2-1142 (décision 305)

Agent A, EN PREMIER. Sonde de #1705 : « J. van Quorvaux revient. Quorvaux part. » laisse la seconde mention en clair, dans le texte et dans la pièce suivante. Fichiers prévus : `name_detector.dart`, `prenom_insee_detector.dart`, `ecluse.dart`, un test. **Fini quand** : 200 noms inventés, 10 % en clair au plus, texte seul et pièce suivante ; « Côté G. DOS Calé » et `initiale_particule_cote_du_corps_test.dart` intacts. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1143 (décision 305)

Agent B, EN PREMIER. Fuites anciennes trouvées par la sonde de #1717. Fichiers prévus : `name_detector.dart`, un test. **Fini quand** : 200 textes inventés par tournure, 10 % en clair au plus ; `metier_apres_parente_test.dart` intact. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1144 (décision 305)

Agent C. Même méthode que P2-1110. Dis si la seconde lecture de P2-1105 vaut une spec : #1719 montre qu’elle ne peut pas être limitée à la ligne. **Fini quand** : `agent/specs/P2-1144.md` donne le temps par étage avant et après, et deux propositions au plus.

### P2-1145 (décision 306)

Agent E, EN PREMIER. 10 sur 10 en clair par tournure. Fichiers prévus : `nom_minuscules_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 200 noms inventés et ces particules, 5 % en clair au plus ; « Mme de la chambre 12 » et vingt tournures ordinaires inchangées. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1146 (décision 306)

Agent E. 10 sur 10 en clair par tournure. Mêmes fichiers que P2-1145. **Fini quand** : 200 noms inventés, 5 % en clair au plus ; « 3M », « 5m », « Mr » sans nom inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1147 (décision 306)

Agent D, EN PREMIER. Correctif proposé dans `agent/specs/P2-1135.md`. Fichiers prévus : `ecluse_core/lib/src/resolver.dart`, un test dans `ecluse_core` et un dans `ecluse_redact`. **Fini quand** : 200 cartes fabriquées, 3 groupements, date intacte et carte masquée en entier ; `bench/garde_couverture.sh` : 0 document moins masqué hors de ces dates ; aucune restauration fausse. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1148 (décision 306)

Agent D. Cent libellés de numéros d’un établissement de santé, d’un cabinet et d’un service RH que les fiches précédentes ne citent pas (contrats, dossiers, badges, comptes, matériels nominatifs), 20 valeurs fabriquées chacun, en ligne, en tableau et en JSON. **Fini quand** : `agent/specs/P2-1148.md` classe les libellés par taux en clair et dit lesquels désignent une personne ; trois fiches proposées au plus.

### P2-1149 (décision 306)

Agent A. Causes A et D de `agent/specs/P2-1126.md` : depuis la décision 278, un prénom rare de l’INSEE, seul, est masqué. La voie sans numéro et la commune de résidence peuvent rester masquées, mais jamais typées NOM, et le lieu doit redevenir lisible pour l’estimation du risque. Fichiers prévus : `prenom_insee_detector.dart`, un test. **Fini quand** : 200 phrases « type de voie + nom » et « à + commune », 0 typée NOM ; aucun prénom des 200 noms de `nom_double_partie_test.dart` ni des témoins de P2-1009 démasqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1127, ajout (décision 306)

Corriger aussi les quatre phrases périmées de `LIMITES.md` listées dans `agent/specs/P2-1125.md` : `LIMITES.md` est autorisé pour cette fiche.

### P2-1150 (décision 306)

Agent A. 200 transmissions inventées de trois lignes, écrites avant tout essai, avec un nom de patient, un proche et un soignant : casse ordinaire, tout en minuscules, tout en capitales. **Fini quand** : `agent/specs/P2-1150.md` classe les noms en clair par cause et par fréquence, avec un exemple chacun ; trois fiches proposées au plus.

### P2-1151 (décision 307)

Agent E. Repars de la branche de #1716 (autorisé), branche neuve. Sa sonde montre trois voies à fermer : (1) « Mme agité est venue. M. agité ce matin. » : si le mot est masqué une fois dans le texte ou connu du dossier, il l’est partout ; (2) « Chez les Triste… Vu Mme triste » : une capitale derrière un déterminant compte comme un nom, sauf en tête de phrase ; (3) « Nom : ABSENT » dans une pièce puis « M. absent » dans la suivante : `ecluse.dart` est autorisé pour que le dossier transmette ce qu’il a masqué. **Fini quand** : les régressions du tableau de la sonde de #1716 restent masquées, sauf « Vu M absent de Dole » (coût accepté et écrit dans `LIMITES.md`) ; « Mme refuse la toilette » et « Le docteur absent ce matin » lisibles. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1152 (décision 307)

Agent A, EN PREMIER. Proposition 1 de `agent/specs/P2-1150.md` : 42 sur 48 en clair, dans les trois casses. C’est la forme la plus courante d’une transmission. Fichiers prévus : `introducteur_nom_detector.dart`, un test, `LIMITES.md`. Variantes : « Ch. 7 », « Chambre 7 », « ch7 », « lit 4 », « 112 : Chevalier ». **Fini quand** : 200 lignes, trois casses, 5 % en clair au plus ; 200 lignes « Ch 7 + mot du soin » (« Ch 7 douche », « Ch 12 calme », « Ch 3 libre »), 5 % masquées au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1153 (décision 307)

Agent B, EN PREMIER. Proposition 2 de `agent/specs/P2-1150.md` : 48 sur 48 en clair en minuscules et en capitales. Fichiers prévus : `metier_patronyme_detector.dart`, un test. Étends à AS, ASH, AMP, AES, IDEC, « kiné », « psy ». **Fini quand** : 200 lignes, 5 % en clair au plus ; « IDE de nuit », « ide absente », « AS du matin » et 200 témoins, 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1154 (décision 307)

Agent E. Proposition 3 de `agent/specs/P2-1150.md`. Fichiers prévus : `nom_minuscules_detector.dart`, un test. **Fini quand** : 200 phrases, 5 % en clair au plus ; « sa fille aînée », « son frère, absent, » et 200 témoins, 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1155 (décision 307)

Agent A. 172 sur 172 en clair. Avant toute règle : combien de prénoms de la table INSEE ne sont ni un mot courant, ni une commune, ni un médicament ? Compare deux voies (prénom fréquent sans homographe ; prénom fréquent derrière un verbe ou une préposition) sur 300 lignes et 300 témoins écrits à l’aveugle. **Fini quand** : `agent/specs/P2-1155.md` donne noms en clair et témoins masqués pour chaque voie, et une recommandation.

### P2-1156 (décision 307)

Agent F, EN PREMIER. Fiche F1 de `agent/specs/P2-1141.md` : 18 sur 20 dans la même pièce, 20 sur 20 dans la suivante. Réponse du pilote à ta question : dans un texte à casse ordinaire, un homonyme de mot courant écrit en minuscules reste lisible s’il suit un déterminant, un pronom ou un auxiliaire (« un petit », « il porte », « sera court »), jamais derrière une civilité, un rôle ou un prénom. Fichiers prévus : `nom_minuscules_detector.dart`, `ecluse.dart`, un test. **Fini quand** : le « Fini quand » de F1 ; un texte tout en minuscules reprend toujours le nom. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1157 (décision 307)

Agent F. Fiche F2 de `agent/specs/P2-1141.md`, avec ses « Fichiers prévus » et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1158 (décision 307)

Agent C, EN PREMIER. `LIMITES.md` § 5.2.10 promet un refus (`TableauAmbiguException`) quand un rang n’a pas le nombre de colonnes de l’en-tête. Trouvé par la grille du pilote. Mesure d’abord quelles largeurs passent. Fichiers prévus : `tableau_csv.dart`, un test. **Fini quand** : 200 tableaux à rang trop large ou trop court, 3 séparateurs : refusés ou masqués, jamais en clair ; aucun texte des corpus de `bench/` nouvellement refusé. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1159 (décision 307)

Agent D. `<input name="nom" value="X">`, `{"champ": "nom", "valeur": "X"}`, `nom => X`, `nom: X` en YAML, SQL (`INSERT INTO … (nom) VALUES ('X')`), vCard, HL7 (`PID|…|X^Paul`), FHIR (`"family": "X"`). **Fini quand** : `agent/specs/P2-1159.md` donne le taux en clair par forme sur 20 noms, et trois fiches au plus.

### P2-1160 (décision 307)

Reprise (décision 310) après l’arrêt de #1753 : seulement avec la preuve étudiée en P2-1184. Ferme #1753, branche neuve.

Ajout (décision 308) : le rôle « Aidant » laisse aussi le nom en clair (20 sur 20) ; couvre-le.

Agent B. Sonde de #1734 : le nom écrit derrière « Référent(e) », « Curateur », « Mandataire », sans deux-points ni civilité, part en clair ; « Tuteur Zavrillec » est déjà masqué : même règle. Fichiers prévus : `introducteur_nom_detector.dart`, un test. **Fini quand** : 200 phrases, 5 % en clair au plus ; « Référent qualité », « Référente hygiène », « Mandataire judiciaire » et 200 témoins, 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après ; 0 nom démasqué, texte seul et dossiers.

### P2-1161 (décision 307)

Agent D. Repars de la branche de #1739 (autorisé), branche neuve. Sa sonde montre des chiffres de téléphone, masqués sur `main`, qui repartent en clair derrière une carte. Mêmes fichiers prévus et même « Fini quand » que P2-1147, plus : tous les cas du tableau de la sonde de #1739 restent aussi masqués que sur `main`. Dans le doute, la date reste entamée : masquer deux chiffres de trop est accepté, en rendre un ne l’est pas.

### P2-1162 (décision 308)

Agent B. Proposition 1 de ton compte rendu sur #1741 : 40 sur 40 en clair pour -VAUX, -NAUX, -DAUX, -EAUX ; 0 sur 60 pour les autres terminaisons. Cherche la cause d’abord. Fichiers prévus : `name_detector.dart`, un test. **Fini quand** : 200 noms inventés en -AUX, 0 en clair dans le texte et dans la pièce suivante ; « TRAVAUX », « JOURNAUX » et 50 mots courants en -AUX ne sont pas masqués en plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1163 (décision 308)

Agent A. Repars de la branche de #1742 (autorisé), branche neuve. Ne garde que deux voies : verbe de résidence + « à » + commune, quand la commune est suivie d’une ponctuation, d’une fin de ligne ou d’une date ; numéro + type de voie + nom. Abandonne la voie du métier (« infirmière à Lucy ») et la voie sans numéro ni verbe (« en pleine rue Yaroslav »). **Fini quand** : aucune des 43 régressions de la sonde de #1742 ; la généralisation réaliste ne recule pas. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1164 (décision 308)

Agent B. Repars de la branche de #1741 (autorisé), branche neuve. La sonde montre trois voies à fermer : (1) un mot masqué dans une pièce précédente ne redevient jamais lisible ; (2) rien n’est rendu derrière un libellé (« Nom : »), un titre ou une fonction ; (3) un prénom seul n’est pas un nom établi. Le verbe n’est rendu que si un mot de phrase le suit ou s’il termine la phrase. Réponse à ta question : non, les verbes qui sont aussi des patronymes de l’Insee restent masqués. **Fini quand** : aucun des 158 cas de la sonde ne redevient lisible, sauf « M. QUORVAUX. QUORVAUX TOUSSE. » (coût déjà écrit) ; consignes entamées en baisse d’un tiers au moins sur tes 200. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1165 (décision 308)

Agent B. Repars de la branche de #1743 (autorisé), branche neuve. Rien n’est rendu quand le mot est suivi de « / », avec ou sans espace, puis d’un autre mot que la base masquait ; ni derrière un nom de quatre lettres au plus (« M. BA HIER »). **Fini quand** : aucune des 22 régressions de la sonde ; le gain de #1743 (9 %) est gardé aux deux tiers. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1166 (décision 308)

Agent E. Ta proposition : 200 sur 200 en clair. Fichiers prévus : `nom_minuscules_detector.dart`, un test, `LIMITES.md`. Un mot du soin, un lieu ou un service derrière « du, des, de la » reste lisible (« mme de la chambre 4 », « m. du premier étage »). Le second nom doit être masqué sans que le premier cesse d’être repris seul plus loin (sonde de #1744). **Fini quand** : 200 lignes, 5 % en clair au plus ; 200 témoins, 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1167 (décision 308)

Agent A. Voie A+B à 1 000 naissances de `agent/specs/P2-1155.md` § 4, avec ses deux conditions : la liste d’homographes (mois, jours, fêtes, fleurs, fruits, couleurs, adjectifs, pays) est écrite avant tout essai ; les communes homographes passent par la voie B. Le prénom pris ainsi n’est jamais appris par le dossier. Seulement dans un texte sans majuscule. Fichiers prévus : `nom_minuscules_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 300 phrases neuves, 5 % en clair au plus ; le témoin de 480 textes, mis en minuscules, à 1 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1168 (décision 308)

Agent C. Proposition 1 de `agent/specs/P2-1144.md`, avec ses « Fichiers prévus » et son « Fini quand ». Aucun nom ne redevient lisible : ajoute au dépôt un test qui voit la règle P2-1119, puisque les corpus ne la voient pas. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1169 (décision 308)

Ajout (décision 313) : #1766 a montré que la lecture « colonnes de personnes lues, règle P2-1119 coupée » coûte, mais protège « Mère : Malmir Bureau » sous un tableau « Patient;Chambre ». La construction proposée garde cette lecture, ou prouve par ses cas qu’elle est inutile.

Agent C. Proposition 2 de `agent/specs/P2-1144.md`. **Fini quand** : celui de la proposition.

### P2-1170 (décision 308)

Agent F. La pièce suivante donne `[NOM_2]` au lieu de `[NOM_1.2]` : le modèle peut lire deux personnes. Relevé deux fois par l’agent B. **Fini quand** : `agent/specs/P2-1170.md` chiffre la fréquence sur 200 dossiers inventés, dans les trois casses, avec la cause et une fiche au plus.

### P2-1171 (décision 308)

Agent D. Sur `main`, 135 / 385 et 146 / 380 mots de noms en clair sur le jeu à l’aveugle de P2-1075 (particules comprises, non analysé). **Fini quand** : `agent/specs/P2-1171.md` donne la répartition par forme sur un second jeu écrit sans lire le code, et trois fiches au plus.

### P2-1172 (décision 309)

Agent E. Ta proposition 2 du 25 décembre : 200 sur 200 en clair. Fichiers prévus : `nom_minuscules_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 200 noms, 5 % en clair au plus ; 200 témoins (« veuve depuis 2019 », « épouse inquiète », « née à domicile »), 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1173 (décision 309)

Agent E. Ta proposition 3 du 25 décembre. Minuscules d’abord, capitales dans une seconde PR. **Fini quand** : 200 noms par casse, 5 % en clair au plus ; 200 témoins (« la famille appelle », « les enfants dorment »), 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1174 (décision 309)

Agent D, EN PREMIER. Fiche 1 de `agent/specs/P2-1148.md`, avec sa liste de libellés, ses « Fichiers prévus » et son « Fini quand ». Témoins : les libellés de chose (facture, devis, commande, lit, lot de vaccin) restent lisibles. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1175 (décision 309)

Agent D. Fiche 2 de `agent/specs/P2-1148.md`, avec sa liste de libellés, ses « Fichiers prévus » et son « Fini quand ». Témoins : les libellés de chose (facture, devis, commande, lit, lot de vaccin) restent lisibles. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1176 (décision 309)

Agent D. Fiche 3 de `agent/specs/P2-1148.md`, avec sa liste de libellés, ses « Fichiers prévus » et son « Fini quand ». Témoins : les libellés de chose (facture, devis, commande, lit, lot de vaccin) restent lisibles. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1177 (décision 309)

Agent A, EN PREMIER. Repars de la branche de #1746 (autorisé), branche neuve. La fuite est bien fermée, mais un mot ordinaire sur deux derrière un numéro est masqué (« Ch 34 siphon bouché », « Ch 7 BMR isolement »). N’allonge plus la liste : demande un indice. Le mot est un nom s’il porte une capitale en casse ordinaire **et** qu’il est suivi de « : », d’une virgule, d’un verbe conjugué, d’un état ou de la fin de ligne ; en minuscules ou en capitales, s’il est en plus un patronyme du fichier de l’Insee. Écarte les sigles, les étiquettes suivies de leur donnée (« Tél », « DDN », « IPP ») et les communes. « Petit Mottet » reste masqué : limite de mot à droite du garde « adjectif + mot ». **Fini quand** : 200 lignes en casse ordinaire, 5 % en clair au plus ; minuscules et capitales, 25 % au plus ; aucune famille de témoins de la sonde au-dessus de 10 %. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1178 (décision 309)

Agent B. Relevé de l’agent E : 200 noms inventés sur 200 en clair. Fichiers prévus : `introducteur_nom_detector.dart` ou `name_detector.dart` (à dire dans la PR), un test. **Fini quand** : 200 lignes, 5 % en clair au plus ; 200 témoins (« Vitamine C : prise », « Annexe B : jointe »), 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1179 (décision 310)

Agent C, EN PREMIER. Repars de la branche de #1745 (autorisé), branche neuve, et applique ton correctif de 12 lignes : `ecluse.dart` est autorisé. La sonde montre deux choses à fermer : (1) NIR, téléphone, IBAN, RPPS, SIRET et date coupés sur deux lignes repartent en clair dès qu’un tableau `Date;Nom;Chambre` est dans le texte ; (2) une ligne ordinaire sous un tableau (« Merci », « Cordialement », « Mardi », « --- », « RAS ») provoque un refus : elle finit le tableau, elle ne le rend pas ambigu. **Fini quand** : les cas des deux sondes de #1745 ; 200 tableaux à rang trop large ou trop court, jamais en clair ; aucun texte des corpus de `bench/` nouvellement refusé. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1180 (décision 310)

Agent C. Skill `revue-fuites` si disponible. Couvre ce que les décisions 290 à 309 ont ajouté dans `ecluse_redact`, `ecluse_audit`, `ecluse_ingest` et `ecluse_demo`, dont les mots marqués du dossier. Chaque voie est exécutée avec une valeur inventée. **Fini quand** : `agent/specs/P2-1180.md` donne la liste des voies, le résultat de chacune, et trois fiches au plus.

### P2-1181 (décision 310)

Agent C. Une ligne répétée 2 000 à 20 000 fois par règle (« Patiente », « Ch 7 », « Nom; », « mme de », particules enchaînées, capitales sans fin) : temps à taille doublée. **Fini quand** : `agent/specs/P2-1181.md` donne le rapport des temps par règle ; tout rapport au-dessus de 3 est nommé avec son motif et une fiche.

### P2-1182 (décision 310)

Agent A. Relevé de l’agent B : sur 200 phrases, prénom en clair 180, nom en clair 125. Fichiers prévus : `prenom_insee_detector.dart` (à confirmer, la règle n’est pas localisée), un test, `LIMITES.md`. **Fini quand** : 200 phrases, 10 en clair au plus ; 200 témoins « prénom homonyme + nom propre » (« une rose Baccarat », « en mai Besançon »), 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1183 (décision 310)

Agent B, EN PREMIER. Relevé de l’agent F (`agent/specs/P2-1170.md` § 5) : 60 sur 200 en clair ; 20 sur 20 derrière « EST LÀ », « EST VENU CE MATIN », « A BIEN DORMI ». Peut avoir la même cause que P2-1162 : si oui, une seule PR qui porte les deux identifiants. Fichiers prévus : `name_detector.dart`, `ecluse.dart`, un test. **Fini quand** : 200 noms inventés, dix phrases, 0 en clair à la pièce suivante. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1184 (décision 310)

Agent B. Demande suivie par le mainteneur. `patronymes_effectifs.tsv.gz` est déjà dans `ecluse_reference` mais n’est pas lu par le masquage. Mesure par un prototype jetable, non livré : règle « patronyme connu et pas un mot courant », à trois seuils (30, 100, 500 naissances), sur les jeux de P2-1153, P2-1177 et P2-1160 et sur 200 noms et 200 témoins neufs. **Fini quand** : `agent/specs/P2-1184.md` donne, par seuil, noms en clair, témoins masqués, poids ajouté au paquet, temps de chargement et mémoire, et ce que voit un utilisateur dont le nom n’est pas dans la liste ; une recommandation et une question unique au mainteneur.

### P2-1185 (décision 310)

Agent D. Tâche 1 de `agent/specs/P2-982.md`, avec ses fichiers et son « Fini quand ». Le mainteneur a demandé la lecture de PowerPoint le 26 décembre ; ses choix D1 à D4 sont ceux de la spec.

### P2-1186 (décision 310)

Agent D. Tâche 2 de `agent/specs/P2-982.md`. Sans fichier écrit par PowerPoint, dis-le dans la PR : le mainteneur en fournira un, inventé.

### P2-1187 (décision 310)

Agent D. Tâche 3 de `agent/specs/P2-982.md`.

### P2-1188 (décision 310)

Agent D. Tâche 4 de `agent/specs/P2-982.md`.

### P2-1189 (décision 310)

Agent E. Ta proposition : 10 textes sur 156 en clair. Fichiers prévus : `libelle_champ_detector.dart`, `name_detector.dart`, un test. **Fini quand** : ces 156 textes, 0 en clair ; « M. absent ce matin » garde sa sortie de `main`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1190 (décision 310)

Agent F. Ta proposition 1 de P2-1156 : 2 sur 20 sans dossier, 20 sur 20 après « Mme X est arrivée. ». Mesure d’abord quel détecteur reprend. Fichiers prévus : `ecluse.dart`, `name_detector.dart`, un test. **Fini quand** : 6 sur 20 au plus ; `compare_aleatoire.sh --dossiers` : 0 caractère démasqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1191 (décision 310)

Agent F, EN PREMIER. `ecluse_redact` prend 28 à 40 minutes par passage, la garde 25. Les 20 fichiers de test les plus longs, avec leur durée ; ce que chacun protège ; l’effet de `-j`, d’un seul fichier d’entrée compilé, d’un découpage en deux lots. **Fini quand** : `agent/specs/P2-1191.md` donne les durées, et un chemin vers moins de 12 minutes sans perdre un seul cas ; tout ce qui touche `.github/` est laissé au mainteneur, à part.

### P2-1192 (décision 310)

Agent F. Fiche F1 de `agent/specs/P2-1170.md` § 8, avec ses fichiers et son « Fini quand ». N1 reste la règle par défaut.

### P2-1193 (décision 310)

Agent F. Relevé de l’agent B : 47 et 28 phrases sans personne masquées sur 200 (« Mandataire Logement »). **Fini quand** : `agent/specs/P2-1193.md` donne le taux par métier de la liste sur 200 témoins écrits à l’aveugle, et ce que chaque mot écarté démasquerait.

### P2-1194 (décision 310)

Agent D. Rejoue `packages/ecluse_demo/SCENARIO-10-MIN.md` sur `main`, étape par étape, et vingt variantes qu’un visiteur taperait. **Fini quand** : `agent/specs/P2-1194.md` liste tout nom resté en clair, tout mot ordinaire masqué, tout écart au scénario, et trois fiches au plus.

### P2-1195 (décision 312)

Agent C, EN PREMIER. Fiche de `agent/specs/P2-1180.md`, avec ses « Fichiers prévus » et son « Fini quand ». Regarde aussi les autres caches statiques qui reçoivent un mot du texte. `ecluse.dart` est autorisé pour l’appel de vidage. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1196 (décision 312)

Agent F. Repars de la branche de #1758 (autorisé), branche neuve. À fermer : (1) « Vu le petit » après « Mme Marie Le Petit » ou « Patient : Marie Le Petit » : l’article vu une fois dans le nom garde le mot masqué partout, texte et dossier ; (2) déterminant qui ne s’accorde pas (« la petit est agitée », « chez les berger ») : le mot reste masqué ; (3) « le », « la », « ce », « son » + mot en fin de proposition ou devant un verbe (« vu le petit. », « son berger est venu ») : masqué, car cela peut être la personne ; (4) derrière « lui » et derrière « est », masqué. Il reste « un petit malaise », « le petit déjeuner », « une porte fermée » : un nom commun suit. **Fini quand** : aucun cas de la sonde de #1758 ; « Fini quand » de P2-1156 ramené à 10 sur 20 au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1197 (décision 312)

Agent A. Fiche 1 de `agent/specs/P2-1171.md`, sans « LA FAMILLE » (P2-1173, agent E). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1198 (décision 312)

Agent B. Fiche 2 de `agent/specs/P2-1171.md`. À faire avec P2-1178, même forme en casse ordinaire : une seule PR si la règle est la même. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1199 (décision 312)

Agent A. Fiche 3 de `agent/specs/P2-1171.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1200 (décision 312)

Agent D. Fiche 1 de `agent/specs/P2-1159.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1201 (décision 312)

Agent D. Fiche 2 de `agent/specs/P2-1159.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1202 (décision 312)

Agent D. Fiche 3 de `agent/specs/P2-1159.md`. HL7 et FHIR sont les formats d’échange de l’hôpital : fais-les d’abord. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1203 (décision 312)

Agent E, EN PREMIER. Ta proposition 1 du 26 décembre : 200 sur 200 en clair. Même construction que `_personnesSuivies` dans `metier_patronyme_detector.dart` (décision 309). Fichiers prévus : ce détecteur, un test, `LIMITES.md`. **Fini quand** : 200 noms, 5 % en clair au plus ; 200 témoins (« Le salarié Intérimaire », « Le client Régulier »), 10 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1204 (décision 312)

Agent E. Tes propositions 2 et 3 du 26 décembre, avec leurs « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1205 (décision 312)

Agent F. Ta proposition 2 du 26 décembre : `agent/specs/P2-1205.md`, trois casses, textes comparés entiers puis en deux pièces, deux fiches au plus.

### P2-1206 (décision 313)

Agent F. Fiche F1 de `agent/specs/P2-1193.md`. N’écarte que des mots **absents** du fichier des noms de l’Insee ; « Long », « Court », « Placé » restent masqués. **Fini quand** : masquages à tort divisés par deux au moins sur les 12 400 phrases de la spec ; 200 noms derrière un métier : aucun de plus en clair. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1207 (décision 313)

Agent B, EN PREMIER. Ta proposition 1 du 26 décembre : 200 sur 200 en clair. Fichiers prévus : `name_detector.dart`, un test. **Fini quand** : 200 noms, 0 en clair dans le texte et la pièce suivante ; « IL NE FAUT PAS LA LEVER » intact. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1208 (décision 313)

Agent B. Ta proposition 2 du 26 décembre, avec ses fichiers et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1209 (décision 313)

Agent F. Relevé de l’agent B. **Fini quand** : `agent/specs/P2-1209.md` donne la liste des règles touchées, 200 lignes par règle, noms en clair dus au collage, et deux fiches au plus.

### P2-1210 (décision 313)

Agent D. Relevé dans #1776. Même lecture que P2-1174 pour les libellés de dossier, patient, adhérent, matricule. Fichiers prévus : `identifiant_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 20 valeurs par libellé et par forme, 0 en clair ; les 200 témoins « chose » inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1211 (décision 313)

Agent F. Relevé dans #1775 : 44 sur 45. « Nom : » et la forme en tableau le masquent déjà. Fichiers prévus : `libelle_champ_detector.dart`, un test. **Fini quand** : 45 mots de métier et 20 noms, 0 en clair. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1212 (décision 313)

Agent gratuit (G). Ne lis AUCUN autre fichier que `packages/ecluse_ingest/README.md` : ni CLAUDE.md, ni LIMITES.md, ni DECISIONS.md, ni ROADMAP.md, ni agent/QUEUE.md. Crée tout de suite le fichier `agent/specs/P2-1212.md`. Il contient un tableau : chaque chemin de fichier, chaque lien relatif et chaque nom de classe ou de fonction cité dans ce README, et « existe » ou « introuvable » (vérifié par `ls` ou `grep -rn` dans `packages/ecluse_ingest/lib`). Ne modifie aucun autre fichier. Dix minutes suffisent.

### P2-1213 (décision 313)

Agent F. Ton arrêt sur #1777 était juste : même règle que P2-1196, appliquée aux capitales. **Fini quand** : aucun des cas interdits de P2-1196 ; 12 sur 20 au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1214 (décision 313)

Agent C. Jetons inventés (`[NOM_99]`), déformés (casse, espaces, gras, lien, code, traduction, coupure de ligne), répétés dans une URL, mélange de deux dossiers. Pour chacun : ce que rend `Ecluse.restore`, ce qui est signalé, et si une valeur va là où elle ne doit pas. **Fini quand** : `agent/specs/P2-1214.md` donne 200 cas par famille et trois fiches au plus.

### P2-1215 (décision 313)

Agent C. Octet changé, fichier tronqué, version inconnue, clé fausse, deux dossiers mêlés, champ ajouté. **Fini quand** : `agent/specs/P2-1215.md` dit pour chaque cas ce qui se passe et si un message porte une valeur ; trois fiches au plus.

### P2-1216 (décision 314)

Agent C, EN PREMIER. Repars de la branche de #1761 (autorisé), branche neuve. Deux choses à fermer. (1) Contrôle du pilote (`compare_aleatoire.sh --dossiers`, graine 314) : 5 dossiers sur 12 000 perdent un nom à la pièce suivante. « Nom⇥Note⏎Allard⇥24⏎Paul Malvaux » : la ligne seule est maintenant lue comme une cellule de tableau, qui remplace la lecture « Paul Malvaux » par laquelle le dossier apprenait « Malvaux ». Le dossier doit l’apprendre encore, sans apprendre « Gants » seul sur sa ligne. (2) Sonde : un rang tronqué « J. Quorvaux », « Quorvaux (nuit) », « Quorvaux 12 » laisse en clair **tous les rangs qui suivent** ; une étiquette seule (« Sexe féminin », « Ville Dole ») est masquée. Un séparateur final en trop sur un rang (`Quorvaux;IDE;`, courant dans un export) ne doit pas être refusé si la dernière cellule est vide. **Fini quand** : ces cas, et le « Fini quand » de P2-1179. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1217 (décision 314)

Agent C. Ta proposition 2 du 26 décembre, avec ses fichiers et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1218 (décision 314)

Agent A, EN PREMIER : c’est ce que verrait un visiteur de la démo. Relevé dans `agent/specs/P2-1194.md`. Fichiers prévus : `name_detector.dart`, un test. Les mots « A », « N’A », « EST », « A MAL », « A BIEN » + participe derrière un nom établi redeviennent lisibles, sauf si l’un d’eux figure au fichier des noms de l’Insee **et** n’est pas un auxiliaire. **Fini quand** : 200 phrases, moitié moins de mots avalés ; 200 noms de deux mots en capitales (« MARTIN DROUVIER ») entièrement masqués ; 0 nom démasqué à la pièce suivante. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1219 (décision 314)

Agent A. Le juridique est le second marché de la feuille de route. 200 textes inventés par un sous-agent sans accès au dépôt : conclusions, courrier au confrère, note d’audience, convention d’honoraires, bordereau de pièces. **Fini quand** : `agent/specs/P2-1219.md` donne, par forme, noms et numéros restés en clair et mots masqués à tort, et trois fiches au plus.

### P2-1220 (décision 314)

Agent A. Même méthode que P2-1219 : entretien annuel, avertissement, fiche de poste nominative, mail de planning, compte rendu disciplinaire. **Fini quand** : `agent/specs/P2-1220.md`, trois fiches au plus.

### P2-1221 (décision 314)

Agent D, EN PREMIER. Fiche 1 de `agent/specs/P2-1194.md`, avec ses fichiers et son « Fini quand ». Le mainteneur va chronométrer ce scénario : chaque phrase « ce qu’on voit » doit être vraie sur `main`. Évite dans le scénario « IDE X » et un texte tout en capitales.

### P2-1222 (décision 314)

Agent F. Fiche 2 de `agent/specs/P2-1194.md`.

### P2-1223 (décision 315)

Agent F, EN PREMIER. Fiche F1 de `agent/specs/P2-1209.md`, avec ses fichiers et son « Fini quand ». Réponse à la question 2 : un identifiant coupé devant « 14h » ou « 3. » n’est pas recollé, à condition que tous les tests d’identifiants coupés restent verts. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1224 (décision 315)

Agent F. Fiche F2 de `agent/specs/P2-1209.md`.

### P2-1225 (décision 315)

Agent F. Fiche F1 de `agent/specs/P2-1222.md`, avec ses fichiers et son « Fini quand ». Une seule ligne de rôle : non. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1226 (décision 315)

Agent F. Fiche F2 de `agent/specs/P2-1222.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1227 (décision 315)

Agent C. Fiche 1 de `agent/specs/P2-1214.md` : une réponse malveillante range toute la table dans une adresse d’image, sans aucun signal, 200 fois sur 200. Compare les trois options, recommandation comprise ; le choix revient au mainteneur.

### P2-1228 (décision 315)

Agent C. Fiche 2 de `agent/specs/P2-1214.md`, avec ses fichiers et son « Fini quand ».

### P2-1229 (décision 315)

Agent C, `packages/ecluse_demo/` autorisé pour les seuls fichiers de la fiche. Fiche 1 de `agent/specs/P2-1215.md`.

### P2-1230 (décision 315)

Agent C. Fiche 2 de `agent/specs/P2-1215.md`. Aucune dépendance nouvelle.

### P2-1231 (décision 315)

Agent E. P2-1203 ne lit que la casse ordinaire. Fichiers prévus : `nom_minuscules_detector.dart`, `metier_patronyme_detector.dart`, `LIMITES.md`, un test. En minuscules, un mot ordinaire derrière le rôle (« le client régulier », « la salariée absente ») reste lisible. **Fini quand** : 200 noms par casse, 5 % en clair au plus ; 200 témoins écrits avant la règle, 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1232 (décision 315)

Agent A. Même « Fini quand » que P2-410. La branche `claude/P2-410-cedex-numero-ligne-vide-arrondissement` date du 6 décembre : relis-la, repars de `main` à jour sur une branche neuve. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1233 (décision 315)

Agent C. Même « Fini quand » que P2-484, branche neuve.

### P2-1234 (décision 316)

Agent A, EN PREMIER : la sortie paraît traitée et la personne reste nommée. Fiche 1 de `agent/specs/P2-1220.md`, avec ses fichiers et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1235 (décision 316)

Agent A. Fiche 2 de `agent/specs/P2-1220.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1236 (décision 316)

Agent C. Fiche 3 de `agent/specs/P2-1220.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1237 (décision 316)

Agent C. Fiche 1 de `agent/specs/P2-1219.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1238 (décision 316)

Agent A. Fiche 2 de `agent/specs/P2-1219.md`. Un titre suivi de « de la », « du » ou d’un mot absent des noms reste lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1239 (décision 316)

Agent D. Fiche 3 de `agent/specs/P2-1219.md`. Vois d’abord ce que P2-1210 couvre déjà. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1240 (décision 316)

Agent D. Relevé dans `agent/specs/P2-1220.md`. Si P2-1175 les ferme déjà, écris-le et passe. **Fini quand** : 0 en clair sur 100 valeurs inventées ; « poste de soins », « poste à 8 h » inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1241 (décision 316)

Agent C. Fiche de `agent/specs/P2-1169.md`, avec ses quatre points à tenir. Sortie identique exigée.

### P2-1242 (décision 317)

Trouvée et corrigée par le pilote. « Nom;Poste⏎Malvaux;IDE », puis « Vu Malvaux ce matin. » : le dossier apprend maintenant le nom.

### P2-1243 (décision 317)

Agent D. Tâche 2 de `agent/specs/P2-982.md`. **Fichiers ajoutés** : `parties_archive.dart` et `xlsx_xml.dart`, comme tu le proposes dans #1809 : un paramètre facultatif « préfixe attendu ». Un préfixe redéfini plus bas est refusé. **Fini quand**, en plus : les tests des tableurs passent sans être modifiés.

### P2-1244 (décision 317)

Agent C. Ta proposition 1 de #1813 est retenue : `packages/ecluse_audit/lib/ecluse_audit.dart` et un petit fichier du même paquet exportent une empreinte SHA-256 d’octets. Aucune dépendance nouvelle nulle part.

### P2-1245 (décision 317)

Agent B, EN PREMIER. P2-1242 était une fuite très ordinaire, restée cachée parce que nos grilles relisent surtout un seul texte. Mesure la même chose pour chaque voie qui masque un nom : formulaire « Nom : X », colonne de rôle, tableau HTML, JSON, YAML, SQL, vCard, HL7, FHIR, courriel, adresse, « La salariée X », « mme du x », « sa fille x », deux lignes de rôle. 100 noms inventés par voie, pièce suivante « Vu X ce matin. », « X DORT. », « x a bien dormi ». Fichier : `agent/specs/P2-1245.md`. **Fini quand** : un tableau voie × reprise, et trois fiches au plus, la plus grosse fuite d’abord.

### P2-1246 (décision 317)

Agent B. Reste de P2-1207 ; `ecluse.dart` est autorisé. Préfère la forme de P2-1183 (`patronymeDevantSuite`) au caractère de marque écrit dans `patronymeEtabli`. **Fini quand** : 200 noms, 0 en clair, « NE », « SE », « À » jamais avalés dans la pièce suivante. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1247 (décision 318)

Agent F, EN PREMIER. Fiche F1 de `agent/specs/P2-1224.md`, avec ses fichiers et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1248 (décision 318)

Agent F. Fiche F2 de `agent/specs/P2-1224.md`, étendue à « Patient : <un mot> ». Mesure aussi la variante qui écarte les mots de `vocabulaire_courant.dart`.

### P2-1249 (décision 318)

Agent A, EN PREMIER. Reprise de P2-1234 (#1823), branche neuve. Suis ta piste : étends seulement derrière un libellé de personne (« Salarié : », « Signalée par », « Visa : ») ou avant « , Prénom », jamais en prose. Un mot de `vocabulaire_courant.dart`, une rubrique ou un sigle n’est jamais absorbé. **Fini quand** : les exemples de `agent/specs/P2-1220.md` derrière un libellé masqués en entier, 200 noms ; la suite de `ecluse_redact` verte sans modifier un test. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1250 (décision 318)

Agent F. La sonde de #1824 donne 160 régressions : les 143 mots ajoutés à `motsNonPatronymes` retiraient aussi des noms derrière un numéro de chambre ou de lit. N’ajoute rien à cette liste partagée : écarte le mot **seulement** derrière un métier, s’il est dans `vocabulaire_courant.dart` ou dans ta liste, et absent des fichiers de l’Insee. **Fini quand** : les cas de la sonde identiques à `main` ; les deux jeux de témoins de #1824 rejoués, avant et après. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1251 (décision 318)

Agent E, EN PREMIER. `vocabulaire_courant.dart` (6 900 mots absents des trois fichiers de l’Insee) ne sert encore qu’aux règles de la décision 318. Relève les règles qui masquent un mot parce qu’il en suit un autre (« mme du x », « Le client X », colonne ou formulaire, « Ch 7 X », « IDE X ») et, pour chacune, le nombre de témoins masqués à tort avant et après ce filtre. Une règle par PR. Cette règle démasque : attends-toi à une sonde. **Fini quand** : un tableau par règle ; 200 noms inventés par règle aussi masqués qu’avant ; aucun mot des fichiers de l’Insee ne redevient lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1252 (décision 319)

Agent B, EN PREMIER. Fiche 1 de `agent/specs/P2-1245.md`. Elle revient sur P2-36 et P2-55, écrites avant `vocabulaire_courant.dart` : le vocabulaire courant et ta liste d’états écartent maintenant les valeurs ordinaires. Une seule valeur d’un ou deux mots, à capitale en casse ordinaire. **Fini quand** : 200 noms, 5 % en clair au plus ; 200 témoins écrits avant tout essai (« Patient : oui », « Résident : sorti », « Patient : diabétique »), 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1253 (décision 319)

Agent B. Fiche 2 de `agent/specs/P2-1245.md`, avec ses fichiers et son « Fini quand ». Reprends la forme de P2-1242 dans `ecluse.dart` : repris seul, tel quel, s’il est masqué ici. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1254 (décision 319)

Agent E. Fiche 3 de `agent/specs/P2-1245.md`. Sers-toi de `vocabulaire_courant.dart`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1255 (décision 319)

Agent F, EN PREMIER. Ton patch de #1826 est bon, mais sa liste vient de ses témoins : remplace-la par `vocabulaire_courant.dart`. `tableau_csv.dart` est autorisé. Cette règle démasque : attends-toi à une sonde. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1256 (décision 319)

Agent D. Reste de P2-1202. Fichiers prévus : `positions_fixes_detector.dart`, son test, `LIMITES.md`. **Fini quand** : nom de jeune fille de la mère, proche, médecin traitant et adressant masqués, 100 noms par champ ; le même contenu FHIR en XML et en JSON donne les mêmes masques ; un code (« 185349003 ») reste lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1257 (décision 319)

Agent C. 100 textes inventés (transmission, tableau, formulaire, courrier), mêmes contenus dans chaque format. Fichier : `agent/specs/P2-1257.md`. **Fini quand** : un tableau format × forme, la cause de chaque écart, trois fiches au plus.

### P2-1258 (décision 319)

Agent C. 200 messages inventés (courriel au support, note de service, capture de configuration) : mot de passe en toutes lettres, code de porte, clé Wi-Fi, clé d’API, chaîne de connexion. Tous inventés. Fichier : `agent/specs/P2-1258.md`. **Fini quand** : par forme, refusé, masqué ou en clair ; 200 témoins ; trois fiches au plus.

### P2-1259 (décision 319)

Agent A. Méthode de P2-1219 : projet personnalisé, compte rendu d’atelier, courrier à la MDPH, note d’incident, bilan de stage. **Fini quand** : `agent/specs/P2-1259.md`, trois fiches au plus.

### P2-1260 (décision 320)

Agent C, EN PREMIER. Fiche 1 de `agent/specs/P2-1257.md`, avec ses fichiers, son risque et son « Fini quand ». Si la frontière reste douteuse sur une page, le document est signalé (règle 4 : jamais d’échec silencieux). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1261 (décision 320)

Agent E. Fiche 2 de `agent/specs/P2-1257.md`. Fichiers prévus : `name_detector.dart`, un test, `LIMITES.md`. Sers-toi de `vocabulaire_courant.dart`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1262 (décision 320)

Agent D. Fiche 1 de `agent/specs/P2-1258.md`, avec ses fichiers et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1263 (décision 320)

Agent D. Fiche 2 de `agent/specs/P2-1258.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1264 (décision 320)

Agent D. Fiche 3 de `agent/specs/P2-1258.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1265 (décision 320)

Agent B. Relevé dans `agent/specs/P2-1257.md`, § 4. Un mot à capitale, absent de `vocabulaire_courant.dart`, entre « que / qu’ » ou une virgule et un verbe conjugué de personne (« refuse », « dort », « mange »). **Fini quand** : 200 noms inventés, 5 % en clair au plus ; 200 témoins (« On note que Doliprane suffit », « que Besançon finance »), 5 % masqués au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1266 (décision 320)

Agent A. Reste de `agent/specs/P2-1219.md`, tableau des reproductions. Une forme par PR si les règles diffèrent. **Fini quand** : 200 lignes inventées, 5 % en clair au plus ; « Cordialement, Le secrétariat » et « Besançon c/ Dijon » inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1267 (décision 321)

Agent A. Formes 2 et 3 de P2-1266, même « Fini quand », une PR par forme. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1268 (décision 321)

Agent D. Fiche 1 de `agent/specs/P2-1259.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1269 (décision 321)

Agent A. Fiche 2 de `agent/specs/P2-1259.md`. P2-1249 lit déjà ces libellés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1270 (décision 321)

Agent E. Fiche 3 de `agent/specs/P2-1259.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1271 (décision 321)

Agent C, EN PREMIER. Restes de P2-1260 : 116 noms sur 160 et 29 sur 40 en clair. `pdf_text_source.dart`, `pdf_guard.dart` et la liste des codes d’avertissement de la démo sont autorisés. **Fini quand** : ces deux formes à 5 % au plus, ou un avertissement sur chacune ; 300 textes justifiés sans tabulation ni avertissement. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1272 (décision 321)

Agent C. Un PDF, un `.docx` ou un texte collé avec deux tableaux qui se suivent est refusé (60 sur 60). Fichier prévu : `tableau_csv.dart`, un test. Le second tableau s’ouvre sur une ligne dont **chaque** cellule est un en-tête connu, ou après une ligne vide. **Fini quand** : 100 paires de tableaux lues, tous les noms masqués ; tout rang tronqué refusé sur `main` l’est encore ; 0 nom démasqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1273 (décision 321)

Agent B. 200 messages inventés par un sous-agent sans accès au dépôt : sans majuscules, abréviations (« tt », « pr », « rdv »), fautes, prénom seul, nom seul, surnoms, sans ponctuation. C’est ce qu’on colle vraiment dans une IA. **Fini quand** : `agent/specs/P2-1273.md`, par forme, noms en clair et mots masqués à tort, trois fiches au plus.

### P2-1274 (décision 322)

Agent E. Sonde de #1842 (P2-1249) : « Lovenox », « Netsoins », « Urgent », « Matr » sont pris pour un second nom. Fichier prévu : `name_detector.dart` (`_patronymePossibleDeLibelle`), un test. Les mots absents des trois fichiers de l’Insee redeviennent lisibles ; ceux qui y figurent (« Lundi ») restent masqués et sont listés dans la PR. **Fini quand** : les témoins de la sonde rejoués, avant et après ; 200 noms de P2-1249 inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1275 (décision 322)

Agent F. Fiche F2 de `agent/specs/P2-1248.md`.

### P2-1276 (décision 322)

Agent A. La réponse d’un modèle revient avec des jetons, puis l’utilisateur la cite et ajoute des noms. 100 échanges inventés de quatre tours, dans une même session de `ecluse_demo`. Un modèle factice répond : il accorde, coupe, traduit ou répète les jetons. Aucun appel réseau. **Fini quand** : `agent/specs/P2-1276.md` donne, par tour, les noms en clair, les jetons mal restaurés et les noms qui changent de jeton ; trois fiches au plus.

### P2-1277 (décision 323)

Agent D. Restes de P2-1256, mêmes fichiers. **Fini quand** : 100 noms par champ, 0 en clair ; « Consultation de suivi » dans un `display` reste lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1278 (décision 323)

Agent C. Une quarantaine de décisions en trois jours : des phrases « reste en clair » sont périmées. Relève chaque phrase « reste(nt) en clair » ou « masqué à tort » qui cite un exemple, rejoue l’exemple avec `Ecluse.redact` sur `main`. **Fini quand** : `agent/specs/P2-1278.md` donne la liste des phrases fausses, avec la ligne, l’exemple et la sortie d’aujourd’hui ; aucune correction de `LIMITES.md` dans cette tâche.

### P2-1279 (décision 324)

Agent B, EN PREMIER. Fiche 2 de `agent/specs/P2-1276.md` : « quorvaux va mieux » après « Mme Julie Quorvaux ». C’est la façon d’écrire dans une conversation. Fichiers prévus : `ecluse.dart`, `session.dart`, `sas_server.dart`, un test, `LIMITES.md`. Un nom appris est repris en minuscules s’il n’est **ni** dans `vocabulaire_courant.dart` (accords compris), **ni** un mot du français par une autre liste ; s’il l’est (« petit », « blanc »), il n’est repris que devant un verbe de personne ou derrière une civilité. **Fini quand** : 200 noms inventés et 200 noms de l’Insee, reprises en minuscules, avant et après, texte seul, `Dossier` et session de la démo ; mots courants masqués à tort comptés à part ; « il ne faut pas la lever » et « un petit pain blanc » jamais touchés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1280 (décision 324)

Agent A. Fiche 1 de `agent/specs/P2-1276.md`, avec ses fichiers et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1281 (décision 324)

Agent A. Fiche 3 de `agent/specs/P2-1276.md`.

### P2-1282 (décision 325)

Agent F. Fiche 1 de `agent/specs/P2-1273.md`, avec ses fichiers et son « Fini quand ». Aucun mot présent dans les fichiers de l’Insee ne redevient lisible. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1283 (décision 325)

Agent F. Fiche 2 de `agent/specs/P2-1273.md`. Un verbe présent dans les fichiers de l’Insee (« Bosse ») reste masqué. Le verbe appris par un `Dossier` est mesuré aussi. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1284 (décision 325)

Agent A. Fiche 3 de `agent/specs/P2-1273.md`, avec la liste de verbes de `nom_derriere_que_detector.dart` (fusionnée). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1285 (décision 325)

Agent B, juste après P2-1279 ou avec elle si c’est la voie choisie. Fiche 1 de `agent/specs/P2-1281.md` : numérotation, expiration, effacement de la table, jetons de variante, temps sur une session de 200 messages. Le choix « inclusion » ou « identiteComplete » reste au mainteneur.

### P2-1286 (décision 325)

Agent C. § 1 et § 2 de `agent/specs/P2-1278.md`. **Fini quand** : chaque exemple cité est rejoué par `Ecluse.redact` et la phrase dit ce qui sort, avec la date. Les phrases qui n’ont qu’un exemple d’un mot sont relues ensuite, dans la même PR si le temps le permet.

### P2-1287 (décision 325)

Agent A. P2-1265 laisse 57 % des noms en clair à l’aveugle. Mesurer trois preuves derrière « que » et la virgule, devant un verbe hors liste : patronyme de `patronymes_effectifs`, mot absent de tout vocabulaire, les deux. **Fini quand** : noms en clair et témoins masqués à tort pour chacune, sur 300 phrases et 300 témoins (organismes, médicaments, logiciels, communes) ; une fiche au plus.

### P2-1288 (décision 325)

Agent D. Adhérent de mutuelle, contrat, carte Vitale, permis, plaque, passeport, dossier d’assurance, compte client, badge, casier, licence sportive, numéro étudiant, allocataire France Travail, etc. Dix écritures par forme, numéros inventés. **Fini quand** : par forme, part en clair avec et sans libellé, 200 témoins (références de produits, lots, articles), trois fiches au plus.

### P2-1289 (décision 325)

Agent D. Fichiers synthétiques fabriqués par script (Word, Excel, CSV, PDF, `.pptx`, texte) : courrier, planning, compte rendu, liste, facture. Par `/api/ingest` de la démo, une session. **Fini quand** : noms en clair, mots courants masqués à tort, refus et temps par document ; les trois documents à ne pas montrer en démonstration ; trois fiches au plus.

### P2-1290 (décision 325)

Agent C. Exports de logiciels : en-têtes abrégés (« NOM_PAT », « lib_ag »), anglais, absents, sur deux lignes. **Fini quand** : sur 200 tableaux, noms en clair, refus et mots masqués à tort par forme ; trois fiches au plus.

### P2-1291 (décision 325)

Agent B. Un mot pris pour un nom est ensuite masqué partout. 300 dossiers de cinq pièces, textes de travail ordinaires. **Fini quand** : mots courants appris, règle qui les a appris, nombre de reprises ; trois fiches au plus.

### P2-1292 (décision 326)

Agent A, EN PREMIER. Fiche 1 du § 5 de `agent/specs/P2-1289.md`, avec ses fichiers et son « Fini quand ». L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1293 (décision 326)

Agent C, EN PREMIER : c’est un planning ordinaire. Fiche 2 du § 5 de `agent/specs/P2-1289.md`. Mesurer d’abord si les morceaux se recollent à coup sûr d’après leur position ; sinon refuser le PDF avec un motif (règle 4). Joindre la mesure à la PR. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1294 (décision 326)

Agent E. Fiche 3 du § 5 de `agent/specs/P2-1289.md`. Un mot présent dans les fichiers de l’Insee ne redevient lisible que s’il était lisible avant la décision 325. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1295 (décision 326)

Agent C. Fiche 1 de `agent/specs/P2-1290.md`. Dans le doute, refuser. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1296 (décision 326)

Agent C. Fiche 2 de `agent/specs/P2-1290.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1297 (décision 326)

Agent D. Fiche 1 du § 5 de `agent/specs/P2-1288.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1298 (décision 326)

Agent D. Fiche 2 du § 5 de `agent/specs/P2-1288.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1299 (décision 326)

Agent D. Fiche 3 du § 5 de `agent/specs/P2-1288.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1300 (décision 327)

Agent A. P2-1275, P2-1284 et P2-1287 concluent pareil : sans patronyme attesté, rien à gagner. Réunir leurs mesures et celles de P2-1160 et P2-1197 : pour chaque voie (« IDE X », « Ch 7 X », « X : », « que X », X en tête de message), noms gagnés, témoins masqués à tort, sur les mêmes 300 noms et 300 témoins. Dire comment l’application la charge (`ecluse_reference` porte déjà le fichier), le poids, le temps, le réglage de la démo. **Fini quand** : une page, un tableau, une recommandation par voie, et les tâches `code` découpées.

### P2-1301 (décision 327)

Agent A. 100 fils inventés de trois messages. Lire d’abord ce que les mesures passées couvrent déjà et le dire. **Fini quand** : noms en clair et mots masqués à tort par emplacement (en-tête, citation, signature) ; trois fiches au plus.

### P2-1302 (décision 327)

Agent D. Fichiers `.docx` fabriqués par script, un nom inventé à chaque emplacement. **Fini quand** : par emplacement, le nom est lu et masqué, ignoré avec un avertissement, ou perdu en silence (règle 4) ; trois fiches au plus.

### P2-1303 (décision 327)

Agent D. Même méthode que P2-1289, autres métiers : assignation, conclusions, contrat de travail, avenant, entretien annuel, solde de tout compte. **Fini quand** : noms et numéros en clair, mots courants masqués à tort, refus et temps ; les documents à ne pas montrer ; trois fiches au plus.

### P2-1304 (décision 327)

Agent F. 100 comptes rendus inventés, tous secteurs. **Fini quand** : noms en clair et mots masqués à tort par partie du document ; trois fiches au plus.

### P2-1305 (décision 327)

Agent F. 30 noms inventés ou très courants par famille, dans dix phrases de travail (civilité, tableau, signature, minuscules). **Fini quand** : par famille et par phrase, noms en clair en tout ou en partie, comparés à 30 noms français ; trois fiches au plus.

### P2-1306 (décision 327)

Agent B. Même méthode que P2-1276, dix messages, réponses qui déforment les jetons. **Fini quand** : noms en clair par tour, numéros par personne, erreurs de restauration, temps par message ; trois fiches au plus.

### P2-1307 (décision 327)

Agent E. L’indicateur (16 mots sur 6 570) vient de corpus qui ont servi à régler des règles. 300 textes de travail écrits sans lecture du dépôt, cinq métiers. **Fini quand** : mots masqués à tort et mots de noms en clair, les vingt règles en cause, trois fiches au plus.

### P2-1308 (décision 328)

Agent C, après P2-1295. Contrôle du pilote : tableaux Word de quatre colonnes (Nom, Prénom, Service, Observation) convertis en PDF, observation de deux lignes : 6 documents sur 10 refusés par `TableauAmbiguException`. C’est le tableau le plus ordinaire. Mesurer d’abord sur 60 documents, puis lire la ligne de suite comme la fin de la cellule quand la position le prouve. **Fini quand** : 10 % de refus au plus, 0 nom en clair, les grilles à mots coupés de P2-1293 toujours refusées. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1309 (décision 328)

Agent A. Fiche F1 de `agent/specs/P2-1301.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1310 (décision 328)

Agent A. Fiche F2 de `agent/specs/P2-1301.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1311 (décision 328)

Agent A. Fiche F3 de `agent/specs/P2-1301.md`. Aucun mot présent aux fichiers de l’Insee ne redevient lisible sans l’accord du mainteneur : dis lesquels. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1312 (décision 329)

Agent C. Sonde de #1907 (à lire en entier) : sur 234 PDF piégés, 89 sont lus avec un nom coupé en clair ; et des PDF sans coupure sont refusés (texte justifié et tableaux de Chromium, tableaux de reportlab). Rejouer ces familles. Piste à vérifier : les traits du tableau dans le PDF donnent le vrai bord des cellules. **Fini quand** : 10 PDF piégés au plus sur 234 avec un nom en clair, 5 % de faux refus au plus par famille de témoins, les 30 grilles à gauche toujours refusées. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1313 (décision 329)

Agent B. `agent/specs/P2-1285.md`, « Tâche de code proposée » : de 332 à 84 noms en clair sur 3 635 dans le prototype. P2-1291 dit d’abord quels mots ordinaires seraient repris. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1314 (décision 329)

Agent B. Fiche 2 de `agent/specs/P2-1306.md`.

### P2-1315 (décision 329)

Agent D, EN PREMIER. Fiche 1 du § 4 de `agent/specs/P2-1302.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1316 (décision 329)

Agent D. Fiche 2 du § 4 de `agent/specs/P2-1302.md` (règle 4 : pas de perte silencieuse). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1317 (décision 329)

Agent D. Fiche 3 du § 4 de `agent/specs/P2-1302.md`.

### P2-1318 (décision 329)

Agent D. Fiche 2 du § 4 de `agent/specs/P2-1303.md`. Elle démasque : sonde attendue. Nommer les libellés présents aux fichiers de l’Insee. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1319 (décision 329)

Agent D. Fiche 3 du § 4 de `agent/specs/P2-1303.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1320 (décision 329)

Agent A. Fiche 1 du § 4 de `agent/specs/P2-1303.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1321 (décision 329)

Agent F, EN PREMIER. Fiche 1 du § 6 de `agent/specs/P2-1304.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1322 (décision 329)

Agent F. Fiche 2 du § 6 de `agent/specs/P2-1304.md`. Elle démasque : sonde attendue. Nommer les fonctions présentes aux fichiers de l’Insee : elles attendent l’accord du mainteneur. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1323 (décision 329)

Agent F. Fiche du § 5 de `agent/specs/P2-1305.md`. Aucun fichier téléchargé sans l’accord du mainteneur : proposer la source et la licence.

### P2-1324 (décision 330)

Agent B. Fiche 1 de `agent/specs/P2-1291.md`. « Voir », « Voyez », « Bilan », « Copie » et « Dossier » sont aux fichiers de l’Insee : accord du mainteneur donné le 27 décembre (décision 332) pour ces cinq mots seulement, « Voyez », « Voir », « Bilan », « Dossier », « Copie », devant un prénom et un nom, qui restent masqués. Les autres mots de tête ne redeviennent lisibles que s’ils sont absents des fichiers de l’Insee. Sonde attendue.

### P2-1325 (décision 330)

Agent B. Fiche 2 de `agent/specs/P2-1291.md`.

### P2-1326 (décision 330)

Agent A. 200 signatures inventées : prénom et nom, fonction, service, établissement, adresse, téléphones, logo en texte, mention de confidentialité. **Fini quand** : par ligne, noms, numéros et adresses en clair, mots masqués à tort ; trois fiches au plus.

### P2-1327 (décision 331)

Agent E, EN PREMIER. `agent/specs/P2-1307.md`, première fuite. « maladie de Crohn », « maladie de Charcot » et quarante éponymes restent lisibles. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1328 (décision 331)

Agent E. `agent/specs/P2-1307.md`, seconde fuite. « ME » pronom (« IL ME DIT ») ne masque rien de plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1329 (décision 331)

Agent B. Règle R5 de `agent/specs/P2-1314.md`, avec « Unité », « Pôle », « Résidence », « Bâtiment » et les mots de lieu écartés. **Fini quand** : 5 % en clair au plus sur 200, 5 % de témoins masqués en plus au plus sur 200 témoins écrits avant la règle. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1330 (décision 331)

Agent A. `agent/specs/P2-1326.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1331 (décision 331)

Agent D. Les trois fiches du § 4 de `agent/specs/P2-1317.md`, une seule PR si les fichiers ne se touchent pas. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1332 (décision 331)

Agent D. Mêmes générateurs si tu les as gardés, sinon les décrire et refaire. **Fini quand** : noms et numéros en clair, mots masqués à tort, refus, avant et après ; la liste des documents à ne pas montrer, à jour ; trois fiches au plus.

### P2-1333 (décision 331)

Agent C. Restes de P2-1312, sur 60 documents ; dire si un refus de plus se justifie. Une fiche au plus.

### P2-1334 (décision 332)

Agent A, EN PREMIER. Accord du mainteneur (27 décembre). Pars du diff de #1806 (branche neuve). « A », « N’A », « EST », avec « MAL » ou « BIEN » entre deux, redeviennent lisibles devant un participe **absent** des fichiers de l’Insee (« DORMI », « APPELÉ »). Un participe qui y figure (« VENU », « VU », « MANGE ») reste masqué, et l’auxiliaire devant lui aussi : c’est ce que la sonde de #1806 reprochait. **Fini quand** : tous les cas de cette sonde restent aussi masqués que sur `main` ; 200 phrases, au moins la moitié des mots avalés rendus ; 200 noms de deux mots en capitales entièrement masqués. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; aucun autre mot démasqué que ceux de cette fiche, listés, texte seul et dossiers. Elle démasque : sonde attendue.

### P2-1335 (décision 332)

Agent F. Accord du mainteneur (27 décembre). Fichier prévu : `nom_minuscules_detector.dart`, un test. Redeviennent lisibles derrière « pr » tout en minuscules : « toi », « moi », et les mots relevés dans #1901 qui sont absents des fichiers de l’Insee. Rien d’autre : « pr martin », « Pr Moi » et « pr lundi » restent masqués. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; aucun autre mot démasqué que ceux de cette fiche, listés, texte seul et dossiers. Elle démasque : sonde attendue.

### P2-1336 (décision 332)

Agent F. Accord du mainteneur (27 décembre). « veux » et « peux » en minuscules derrière un prénom, et « sest » (absent de l’Insee) ; « bosse » reste masqué. Le prénom reste masqué, et un `Dossier` n’apprend plus ces mots (« je veux partir » donnait « je [NOM_2] partir »). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; aucun autre mot démasqué que ceux de cette fiche, listés, texte seul et dossiers. Elle démasque : sonde attendue.

### P2-1337 (décision 333)

Agent E, EN PREMIER. Fiche 2 du § 4 de `agent/specs/P2-1332.md`. Voir aussi si NIR, IBAN, RPPS et carte bancaire ont le même défaut, et le dire. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1338 (décision 333)

Agent C, EN PREMIER : un solde de tout compte ou une assignation ne passe pas. Fiche 1 du § 4 de `agent/specs/P2-1332.md`. Un refus levé peut laisser partir un nom : 200 textes à noms, 0 en clair de plus qu’en une seule ligne. Sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1339 (décision 333)

Agent D. Fiche 3 du § 4 de `agent/specs/P2-1332.md`. Même contrôle en `.docx`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1340 (décision 333)

Agent C. Fiche de `agent/specs/P2-1333.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1341 (décision 333)

Agent B. Relevé par le pilote ; le sas de la démo n’a pas ce défaut (P2-1313). En minuscules, un nom qui est aussi un mot n’est repris que derrière une civilité ou devant un verbe de personne (règle de P2-1279). **Fini quand** : « un petit pain blanc » intact après « Mme Petit », « M. Blanc » ; les reprises de P2-1279 et P2-1245 toujours masquées ; chaque mot redevenu lisible est listé. Elle démasque : sonde attendue. Si un mot peut être un nom dans sa phrase, il reste masqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1342 (décision 333)

Agent E. 200 documents inventés par un sous-agent sans accès au dépôt. **Fini quand** : par type et par emplacement (en-tête, références, signature), noms, numéros, dates de naissance en clair ; mots masqués à tort ; trois fiches au plus.

### P2-1343 (décision 333)

Agent D. Fichiers `.xlsx` par script, même méthode que P2-1302. **Fini quand** : par emplacement, lu et masqué, averti, ou perdu en silence ; trois fiches au plus.

### P2-1344 (décision 333)

Agent B. `agent/specs/P2-1329.md`, voie C : le générateur `tools/generer_vocabulaire_courant.py` écrit un second fichier, les mots du dépôt qui sont aussi des noms. Fichiers prévus : le générateur, le fichier généré, `name_detector.dart`, un test, `LIMITES.md`. Réponse du pilote à la question 3 : un logiciel inconnu devant des capitales peut être masqué, à écrire dans `LIMITES.md`. **Fini quand** : 5 % en clair au plus sur 200 ; 5 % au plus des témoins faits de mots français masqués en plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1345 (décision 333)

Agent E. Partir du code de #1945 (branche conservée) et lire la sonde de cette PR. Trois défauts : (1) « AVOCAT ME BEN TOLVAZ DURAND (Claire Tolvaz) » laissait DURAND en clair, car la règle réserve deux mots avant la lecture du nom entier ; (2) « L’AVOCAT ME JOINT CE SOIR », « CONSEIL : ME REPOSER » : « ME » est un pronom ; (3) le mot pris à tort était appris, puis masqué ailleurs et dans le dossier. **Fini quand** : la grille de 36 noms de trois mots ne laisse rien en clair de plus que `main` ; 5 % au plus des 200 phrases à « ME » pronom de la sonde masquées en plus ; aucun mot appris depuis cette règle quand il est au vocabulaire courant ; les 200 noms de P2-1328 toujours masqués. Contrôle avec la garde de couverture et des noms répétés dans le texte. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42`. Sonde attendue.

### P2-1346 (décision 334)

Agent A. § F2 de `agent/specs/P2-1326.md` : « NOM⏎Prénom », « PRÉNOM NOM », « MAÎTRE PRÉNOM NOM » au-dessus d’un téléphone ou d’une adresse. **Fini quand** : 5 % de noms en clair au plus sur 200 blocs ; 5 % de mots masqués à tort au plus sur 200 blocs d’enseigne (« SARL … »). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1347 (décision 334)

Agent A. « DECT », « AGENT », « GÉRANT » et les autres mots de poste et de téléphonie des gabarits de P2-1326 : lister les absents des fichiers de l’Insee (corrigeables sans accord) et les présents (à soumettre au mainteneur), avec leur effectif. Ne rien corriger. Une fiche au plus.

### P2-1348 (décision 334)

Agent A, après P2-1346. Suite de P2-1330 : « Merci à Zavrillec. » reste en clair alors que « zorwan.zavrillec@… » et la signature le prouvent. Masquer la reprise à majuscule, sauf mot du vocabulaire courant. Rien n’est appris au dossier. **Fini quand** : 200 courriels avec reprise, 5 % en clair au plus ; 200 témoins à adresses de service, 0 mot masqué en plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1349 (décision 334)

Agent C. Fichiers `.pdf` synthétiques, même méthode que P2-1333. **Fini quand** : par emplacement, lu et masqué, en clair, refusé avec motif, ou mélangé ; trois fiches au plus.

### P2-1350 (décision 335)

Agent D. Réserve du mainteneur, point 1. Le résumé dit encore « un seul candidat mesuré » pour le NER local. Relire chaque phrase du résumé contre le corps de `LIMITES.md` et les décisions citées ; corriger seulement le résumé. Fichier prévu : `LIMITES.md` (résumé seul). **Fini quand** : la PR liste chaque phrase changée avec la section ou la décision qui la justifie ; aucune limite du corps n’est modifiée ni adoucie ; aucune promesse nouvelle.

### P2-1351 (décision 335)

Agent C. Réserve du mainteneur, point 2. 200 textes inventés par type d’identifiant, clés calculées, formes d’écriture variées (espaces, tirets, étiquette devant ou non). **Fini quand** : par type et par forme, masqué, mal typé ou en clair ; un taux d’ensemble ; 200 témoins de nombres ordinaires, masqués à tort. Ne rien corriger. Chaque chiffre dit quel chemin il mesure (`Ecluse.redact` pour ce que reçoit le LLM), avec la commande et la graine. Trois fiches proposées au plus.

### P2-1352 (décision 335)

Agent D. Réserve du mainteneur, point 3. Dernier chiffre connu, antérieur : 34 s pour 48 000 caractères. Mesurer `Ecluse.redact` à 5 000, 20 000, 48 000 et 200 000 caractères sur prose, tableau et texte dicté, trois passages chacun, machine décrite. **Fini quand** : le tableau des temps, la part du détecteur de noms, et toute croissance plus que linéaire nommée avec la fonction en cause. Ne rien corriger. Chaque chiffre dit quel chemin il mesure (`Ecluse.redact` pour ce que reçoit le LLM), avec la commande et la graine. Trois fiches proposées au plus.

### P2-1353 (décision 335)

Agent E. Réserve du mainteneur, point 4, non revérifié depuis le 1er décembre. 200 numéros à clé calculée par forme : collé, par blocs de 2, 3 ou 4, espaces insécables, tirets, points, étiquette « RPPS », « N° RPPS », « ADELI/RPPS », dans un tableau, coupé en fin de ligne. **Fini quand** : par forme, masqué, mal typé ou en clair ; 200 témoins de nombres de 11 chiffres sans clé valide. Ne rien corriger. Chaque chiffre dit quel chemin il mesure (`Ecluse.redact` pour ce que reçoit le LLM), avec la commande et la graine. Trois fiches proposées au plus.

### P2-1354 (décision 335)

Agent B. Réserve du mainteneur, point 5. `bench/ETAT.md` date du 25 décembre et reste tenu par le pilote : ne pas le modifier. **Fini quand** : `agent/specs/P2-1354.md` donne chaque ligne qui a changé, l’ancien et le nouveau chiffre, et la décision qui l’explique quand elle est trouvée ; les écarts sans explication sont listés à part.

### P2-1355 (décision 335)

Agent B. Réserve du mainteneur, point 6. L’option reste éteinte par défaut. Rejouer la mesure, puis ranger les faux positifs par famille (durées, posologies, horaires de service, numéros de chambre, versions). **Fini quand** : le taux rejoué, la part de chaque famille, et pour chacune ce que coûterait une garde en heures vraies perdues. Ne rien corriger. Chaque chiffre dit quel chemin il mesure (`Ecluse.redact` pour ce que reçoit le LLM), avec la commande et la graine. Trois fiches proposées au plus.

### P2-1356 (décision 335)

Agent B. Relevé par le pilote à la décision 331. Un export en anglais porte ces en-têtes : la colonne de noms n’est pas lue comme telle. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart` ou `tableau_csv.dart`, un test, `LIMITES.md`. **Fini quand** : 200 tableaux à en-têtes anglais, 5 % de noms en clair au plus ; 200 tableaux témoins (« Product Name », « File Name », « Job Number »), 5 % de cellules masquées en plus au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1357 (décision 335)

Agent E. La mesure d’avant P2-1313 donnait environ 9 % de noms en clair. Rejouer 100 conversations de dix tours avec un `Dossier` par session, noms repris en minuscules, en capitales, par le prénom seul, par le nom seul. **Fini quand** : le taux par tour et par forme de reprise ; les mots courants masqués à tort par tour. Ne rien corriger. Chaque chiffre dit quel chemin il mesure (`Ecluse.redact` pour ce que reçoit le LLM), avec la commande et la graine. Trois fiches proposées au plus.

### P2-1358 (décision 335)

Agent E. Même méthode que P2-1307 : un sous-agent sans accès au dépôt écrit 200 documents inventés (soin, juridique, ressources humaines, médico-social), l’agent les passe par `Ecluse.redact` sans rien régler dessus. **Fini quand** : mots de noms en clair et mots masqués à tort, par type de document ; les dix formes de fuite les plus fréquentes, chacune avec un exemple inventé. Ne rien corriger. Chaque chiffre dit quel chemin il mesure (`Ecluse.redact` pour ce que reçoit le LLM), avec la commande et la graine. Trois fiches proposées au plus.

### P2-1359 (décision 336)

Agent B. « COMPTE RENDU » devenait un nom avec P2-1346 (corrigé avant fusion) ; « DEVIS SANGUIN » l’est encore. 300 titres de deux mots (soin, juridique, ressources humaines), en tête de document, sous un paragraphe, et au-dessus d’un téléphone ou d’une adresse. **Fini quand** : par place, les titres masqués à tort et la règle en cause ; sur 200 vraies signatures aux mêmes places, ce qu’une garde ferait perdre. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1360 (décision 336)

Agent A. Fiche 1 de P2-1342 (§ 4) : « O.L.G. = salariée », 52 en clair. Masquer « X.Y. » ou « X.Y.Z. » seulement si ses lettres sont, dans l’ordre, les initiales d’un nom déjà lu dans le texte ou le dossier. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart` ou un détecteur à part, un test, `LIMITES.md`. **Fini quand** : 5 % au plus en clair sur 200 cas ; 0 sigle masqué en plus sur 200 témoins (« R.H. », « C.V. », « A.M. ») sans nom correspondant. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1361 (décision 336)

Agent A. Fiche 2 de P2-1342 (§ 4) : « Arjun DE LA ROCHE-AUBERT », « JOSIANE VAN DEN BERGHE » au-dessus de « née le ». S’appuyer sur la lecture de P2-1346, avec ses preuves (coordonnées ou naissance dans les lignes qui suivent). Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % au plus en clair sur 200 blocs ; 0 titre de CV masqué en plus sur 200. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1362 (décision 336)

Agent E. Fiche 3 de P2-1342 (§ 4) : « … @… – +33 … – 24/06/1999 – Bât. B ». Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/date_naissance_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 en clair sur 200 lignes de ces formes ; 0 date de document ou de diplôme masquée en plus sur 200 témoins. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1363 (décision 336)

Agent C. Fiche 1 de P2-1349 : un PDF à deux colonnes écrites rang par rang laisse l’adresse de gauche en clair (162 sur 200 en texte). Fichiers prévus : le détecteur d’adresse de `ecluse_redact`, un test, `LIMITES.md`. **Fini quand** : 0 sur 200 à la première adresse ; 200 témoins sans adresse inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1364 (décision 336)

Agent F. Fiche 2 de P2-1349 : 80 noms seuls sur 80 en clair. Dire quels libellés, et ce que coûte la règle quand la valeur est un service ou une fonction (« Contact : Accueil »). **Fini quand** : `agent/specs/P2-1364.md` donne, par libellé, les noms gagnés sur 200 et les valeurs ordinaires masquées à tort sur 200, avec une recommandation.

### P2-1366 (décision 336)

Agent D. Même méthode que P2-1332, mêmes documents. **Fini quand** : noms en clair, documents refusés et motifs, comparés à P2-1332 ; chaque écart rattaché à une décision. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1367 (décision 336)

Agent D. Provoquer chaque motif de refus de `ecluse_ingest` et de `Ecluse.redact` dans la page de la démo. **Fini quand** : un tableau motif, message affiché, ce que l’utilisateur peut faire ; les messages muets ou trop techniques sont nommés ; aucun message ne contient une valeur du document. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1368 (décision 336)

Agent C. Messages d’exception, `toString`, journal d’audit, export, serveur de la démo : relire le diff de `packages/` depuis la décision 320 et provoquer chaque erreur avec un nom inventé. **Fini quand** : la liste des voies essayées, avec le texte sorti ; toute valeur du document retrouvée est une fuite nommée. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1369 (décision 336)

Agent C. Pour chaque détecteur, dix formes répétitives (lignes en capitales, suites de blancs, d’initiales, de chiffres, d’arobases, de guillemets) à 10 000, 20 000 et 40 000 caractères. **Fini quand** : le rapport des temps par doublement, et toute forme au-dessus de 2,5 nommée avec la fonction en cause. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1370 (décision 336)

Agent F. Produire l’export sur dix documents inventés et comparer chaque phrase à `LIMITES.md` et à `bench/ETAT.md`. **Fini quand** : chaque phrase périmée ou plus rassurante que `LIMITES.md` est citée avec la phrase juste. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1371 (décision 336)

Agent A. Corpus de travail, 16 mots sur 6 570. **Fini quand** : pour chacun, la phrase, la règle qui le masque, sa présence aux fichiers de l’Insee, et le nombre de vrais noms que la règle attrape sur le corpus à l’aveugle P2-1307. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1372 (décision 336)

Agent A. Limite écrite par P2-1346. 200 blocs « PRÉNOM NOM NOM », « PRÉNOM PRÉNOM NOM », « PRÉNOM LE NOM », avec et sans coordonnées dessous, et 200 enseignes ou titres de trois mots. **Fini quand** : par forme, masqué, coupé ou en clair ; les témoins masqués à tort. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1373 (décision 336)

Agent F. La ligne « aperçu + validation » est en cours depuis novembre. **Fini quand** : `agent/specs/P2-1373.md` liste ce que la démo fait déjà (essayé, pas supposé), ce qui manque, et trois tâches de code au plus, chacune avec ses fichiers et son critère.

### P2-1374 (décision 337)

Agent F. Tâche P2-1323a de `agent/specs/P2-1323.md` (§ 6), accordée par le mainteneur le 27 décembre. Une requête, résultat gardé hors de `packages/`. Fichiers prévus : `tools/build_prenoms_autres_langues.py`, `agent/specs/P2-1374.md`. **Fini quand** : requête, date, volume et empreinte SHA-256 écrits ; rappel sur `P2-1323-aveugles.json.txt` ; indicateur et témoin ; homonymes de mots courants et de mots outils comptés ; poids compressé. Si Wikidata est injoignable depuis ta session, arrête-toi et écris-le : ne passe par aucun miroir, le mainteneur fournira le fichier. **27 décembre, 14 h 45** : le mainteneur a ouvert l’accès à `query.wikidata.org` ; le pilote l’a vérifié (réponse 200). Garder la requête et son résultat brut hors du dépôt.

### P2-1375 (décision 337)

Agent E. Accord du mainteneur du 27 décembre, bien que « REF » soit au fichier des prénoms (5 naissances). « Réf. » redevient lisible seulement avec son accent et son point, seulement au début de la ligne qui suit « c/ Nom », seulement si un numéro vient juste après. « Avocat » reste masqué : ne reprends rien d’autre de #1915. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 200 cas sur 200 lisibles à cet endroit ; « Réf » sans point, « Ref. », « RÉF. », sans numéro, ou ailleurs : inchangés sur 200. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1376 (décision 337)

Agent A. Fiche 1 de P2-1372 (§ 4) : ligne de trois mots en capitales, les deux premiers masqués, le troisième en clair (47 cas sur 200). Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % au plus de noms coupés sur ces 200 blocs ; 0 témoin masqué en plus sur 200 (« PAUL MARTIN ABSENT », « MARIE DURAND SORTIE »). L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1377 (décision 337)

Agent A. Fiche 2 de P2-1371 (§ 4). « CDLT » est absent des trois fichiers de noms. Relever aussi les autres abréviations de politesse (« CORDLT », « BAV », « BCDT ») et n’ajouter que celles absentes des fichiers. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test. **Fini quand** : lisibles sur 50 phrases, noms masqués comme avant. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1378 (décision 337)

Agent B. Fiche 3 de P2-1371 (§ 4) : 3 des 16 mots encore masqués à tort. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/etablissement_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 sur 100 phrases « type + nombre + unité de temps » ; aucun nom d’établissement démasqué (« Résidence Les Trois Semaines » reste masquée). Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1379 (décision 337)

Agent E. Fiche 1 de P2-1353 : 200 sur 200 en clair. Localiser d’abord la cause. Fichiers prévus : le détecteur d’identifiant à libellé, son test, `LIMITES.md`. **Fini quand** : 0 en clair sur 200 pour U+00A0, U+202F, espaces doublées et U+2011 derrière les quatre libellés ; essayer aussi ADELI, FINESS et NIR et dire s’ils ont le même défaut ; témoins inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1380 (décision 337)

Agent E. Fiche 2 de P2-1353. **Dépend de P2-1379 pour le fichier.** Fichiers prévus : le détecteur d’identifiant à libellé ou `tableau_csv.dart`, un test, `LIMITES.md`. **Fini quand** : masqué sous « RPPS » et « N° RPPS » en tableau à barres, à tabulations et à points-virgules ; 200 colonnes de nombres sous un autre en-tête inchangées. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1381 (décision 337)

Agent E. Fiche 3 de P2-1353. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart` ou la règle de libellé en cause, un test. **Fini quand** : « RPPS » lisible 200 fois sur 200 ; un patronyme suivi de deux-points et d’un numéro reste masqué. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1382 (décision 337)

Agent B. Fiche 2 de P2-1357 : environ trois sur quatre en clair avec un `Dossier` seul ; le sas de la démo, lui, le reprend. Fichiers prévus : `packages/ecluse_redact/lib/src/dossier.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % au plus en clair sur 200 reprises ; les prénoms qui sont aussi des mots (« rose », « claire », « marc », « pierre ») lisibles dans 200 phrases témoins. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1383 (décision 337)

Agent B. Fiche 1 de P2-1357. 100 mots de tête (verbes à l’impératif, prépositions, adverbes) devant un prénom, puis devant un prénom et un nom. **Fini quand** : par mot, avalé ou non, avec sa présence et son effectif dans les trois fichiers de l’Insee ; deux listes séparées, mots absents des fichiers et mots à soumettre au mainteneur. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1384 (décision 337)

Agent B. Garde G2 de P2-1355. L’option reste éteinte par défaut. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/heure_detector.dart`, un test, `LIMITES.md`. **Fini quand** : la posologie lisible sur 50 phrases, « de 14 à 16 heures » masqué, rappel des trois corpus inchangé, taux de faux positifs avant et après. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1385 (décision 337)

Agent D. Accord du mainteneur : dans la colonne des libellés seulement. La sonde de #1934 montre que la personne nommée Poste, Grade ou Salaire repart en clair ailleurs. Partir de sa branche et resserrer : le mot n’est rendu lisible que dans la première cellule d’une ligne à deux cellules, sous au moins un autre libellé connu de la même colonne ; il n’est jamais retiré de ce que le dossier a appris, ni d’une autre place du texte. Si la fiche porte ce mot comme nom (« Nom | Poste »), rien n’est rendu. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/tableau_csv.dart`, son test, `LIMITES.md`. **Fini quand** : tous les cas de la sonde de #1934 aussi masqués que sur `main` ; le libellé lisible sur 200 fiches. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1386 (décision 337)

Agent A. La sonde de #1953 montre un « M. Agent » reparti en clair. Resserrer : le mot n’est lisible que seul sur sa ligne, juste sous une ligne « Prénom » ou « Prénom NOM », et jamais si une civilité, une étiquette de nom ou une autre mention du texte le donne comme personne. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, son test, `LIMITES.md`. **Fini quand** : tous les cas de la sonde de #1953 aussi masqués que sur `main` ; les deux mots lisibles sur 100 signatures. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1387 (décision 337)

Agent A. Rejouer les 400 signatures de P2-1326 et les 400 blocs de P2-1346 sur `main`. **Fini quand** : noms de famille et prénoms en clair, avant (`1dffbcde`) et maintenant ; les dix formes restantes les plus fréquentes, avec un exemple inventé ; les mots ordinaires masqués à tort. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1388 (décision 338)

Agent B. Coût de P2-1344, relevé par le pilote : 3 mots ordinaires sur 42 (gélule, imprimante, transporteur), devant une marque en capitales, sont pris pour un prénom. 500 noms communs écrits sans regarder le vocabulaire du dépôt (matériel, soin, bureau, transport, droit), chacun devant 5 marques ou lieux inventés en capitales. **Fini quand** : la part de mots pris à tort, leur liste, leur présence aux fichiers de l’Insee, et ce que coûterait leur ajout au vocabulaire en noms perdus sur 200 personnes à prénom inconnu. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1389 (décision 339)

Agent D. Fiche 1 de P2-1367. Fichiers prévus : `packages/ecluse_demo/lib/src/server.dart`, son test ; vérifier `sas_server.dart` et le dire s’il a le même défaut. **Fini quand** : 1 000 personnes rendent un refus 413 ou 422 à message fixe, qui dit d’envoyer le document en plusieurs parties, journalisé, sans aucune valeur du document ; 999 personnes restent acceptées.

### P2-1390 (décision 339)

Agent D. Fuite d’usage : un nom manqué dans la consigne part sans avoir été vu. Tâche T1 de `agent/specs/P2-1373.md`, décision A retenue par le pilote. Fichiers prévus : `packages/ecluse_demo/lib/src/redact_service.dart`, `server.dart`, `apercu_store.dart`, `web/index.html`, un test ; `ROADMAP.md` pour la phrase périmée sur le journal. **Fini quand** : le « Fini quand » de T1, les essais A et B montrent la consigne ; un ajout dans la consigne est absent de `maskedInstruction`.

### P2-1391 (décision 339)

Agent C. Fiche 1 de P2-1366 : 200 dates sur 200 en clair. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/tableau_csv.dart` ou `date_naissance_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 sur 200 aux deux lignes « coupé » du § 3 ; une colonne « Date » nue reste en clair. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1392 (décision 339)

Agent C. Fiche 2 de P2-1366. **Dépend de P2-1391** : dans l’autre ordre, des dates couvertes repartiraient en clair. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/telephone_detector.dart`, un test. **Fini quand** : la ligne « entier, oui » du § 3 donne 200 jetons de date ; « 03  81  22  33  44 » reste masqué ; aucun chiffre démasqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1393 (décision 339)

Agent F. Fiches 1 et 2 de P2-1370. L’export peut être remis à un DPO : aucune phrase plus rassurante que `LIMITES.md`. Fichiers prévus : `aipd_rendu.dart`, `rapport_dpo.dart`, les rendus figés, `example/`. **Fini quand** : plus aucune des six lignes des deux tableaux ; les cinq limites y figurent ; `versionTextesAipd` vaut 3 ; un test échoue si « IBAN non français » revient. Le texte reste « à valider par le responsable de traitement ».

### P2-1394 (décision 339)

Agent F. Fiche 1 de P2-1352 : 48 000 caractères passent de 12,6 à 31,2 s. Fichiers prévus : `normalisation_du_texte.dart`, `ecluse.dart`, un test. **Fini quand** : 18 s au plus sur la machine qui en mesurait 31 ; les cas de P2-1223 restent masqués ; sortie identique à `main` sur la garde de couverture et `compare_aleatoire.sh`, dossiers compris.

### P2-1395 (décision 339)

Agent F. Fiche 2 de P2-1352 : le recul est passé inaperçu. Fichiers prévus : un test d’`ecluse_redact`. **Fini quand** : sur un texte inventé fixe, le test compte les lectures et échoue si leur nombre augmente ; il aurait échoué sur la PR de P2-1223 (à montrer).

### P2-1396 (décision 339)

Agent D. Fiche 2 de P2-1367 : 7 messages sur 90 disent quoi faire. Fichiers prévus : `pdf_guard.dart`, `server.dart`, tests des messages. **Fini quand** : PDF chiffré, malformé, sans texte, texte illisible et « Requête trop volumineuse » finissent par une phrase d’action ; `motifs_sans_recopie_test.dart` reste vert ; codes inchangés.

### P2-1397 (décision 339)

Agent D. Tâche T2 de P2-1373, décision B : proposer, jamais d’office. Fichiers prévus : `packages/ecluse_demo/web/index.html`, un test de la page. **Fini quand** : le « Fini quand » de T2 ; aucune occurrence ne change sans un clic.

### P2-1398 (décision 339)

Agent D. Tâche T3 de P2-1373, décision C. Fichiers prévus : `packages/ecluse_demo/web/index.html`, un test de la page. **Fini quand** : le « Fini quand » de T3 ; seul un booléen est retenu ; la case reste décochée par défaut.

### P2-1399 (décision 339)

Agent E. Fiche 3 de P2-1358, première forme de fuite du cinquième corpus à l’aveugle. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart` ou `tableau_csv.dart`, un test, `LIMITES.md`. **Fini quand** : la cellule voisine d’une cellule « X. Nom » est masquée sous un en-tête connu, 5 % au plus en clair sur 200 tableaux inventés ; 200 tableaux sans personne inchangés. Le cinquième corpus ne sert à régler aucune règle. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1400 (décision 339)

Agent A. Fiche 2 de P2-1358. Vérifier d’abord ce que P2-1321 couvre déjà. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 en clair sur 100 patronymes inventés dans les deux formes ; « E. Coli », « S. Aureus » et 50 sigles inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1401 (décision 339)

Agent B. Accord du mainteneur : « Voyez », « Voir », « Bilan », « Dossier » et « Copie » devant un prénom **et un nom**. La sonde de #1954 trouve 50 régressions hors de cette forme. Resserrer : jamais en capitales ; le mot qui suit le prénom n’est ni un prénom, ni une commune, ni un mois ou un jour, ni une étiquette, ni un sigle, et n’est pas suivi d’un nombre ; « Me. » et « St. » ne finissent pas une phrase. Dans le doute, le mot reste masqué. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, son test, `LIMITES.md`. **Fini quand** : les 50 régressions du tableau A aussi masquées que sur `main` ; lisible sur 100 phrases de la forme accordée. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1402 (décision 339)

Agent F. Tâche T2 de P2-1364, partie mesure. « Référent : X » est masqué au-dessus de « Téléphone : », pas de « Tél. : ». **Fini quand** : noms gagnés sur 200, valeurs ordinaires masquées en plus sur 200, et tableaux « Nom ; … » où « Tél » est un patronyme inchangés. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1403 (décision 339)

Agent F. Tâche T4 de P2-1364, décision A : signaler, pas masquer. Fichiers prévus : `ecluse.dart`, un test, `LIMITES.md`. **Fini quand** : un avertissement (compte et positions, jamais la valeur) sur 180 noms seuls sur 200 au moins ; texte masqué identique à `main` ; avertissements sur les 200 valeurs ordinaires comptés.

### P2-1404 (décision 340)

Agent B. Fiche 1 de P2-1388 : un mot ordinaire sur deux devant des capitales est pris pour un prénom inconnu, effet de P2-1344. Verser au vocabulaire courant des noms communs **absents des trois fichiers de l’Insee**. Fichiers prévus : `tools/generer_vocabulaire_courant.py`, son fichier produit, un test, `LIMITES.md`. **Fini quand** : 10 % au plus sur 300 noms communs **neufs**, écrits avant la correction et sans les relire ; 0 mot des fichiers de l’Insee ajouté ; 200 personnes à prénom inconnu aussi masquées que sur `main`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1405 (décision 340)

Agent C. Urgent, fiche 1 de P2-1369 : une ligne suffit à bloquer un serveur. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart`, un test, `LIMITES.md`. **Fini quand** : ce texte lu en moins d’une seconde ; 4 000 espaces en moins de deux fois et demie le temps de 2 000 ; essayer aussi tabulations, insécables et retours à la ligne ; sortie identique à `main` sur la garde de couverture et `compare_aleatoire.sh`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1406 (décision 340)

Agent C. Fiche 2 de P2-1369. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/nom_minuscules_detector.dart`, un test. **Fini quand** : rapport par doublement inférieur à 2,5 de 40 000 à 160 000 caractères ; sortie identique à `main`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1407 (décision 340)

Agent C. Fiche 1 de P2-1351 : 131 sur 200 en clair. Fichiers prévus : `ecluse_core` (détecteur d’IBAN ou nouveau détecteur pur), un test, `LIMITES.md`. **Fini quand** : 0 sur 200 à clé juste, collé, à espaces et à tirets ; 200 suites de 23 chiffres à clé fausse sans libellé inchangées. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1408 (décision 340)

Agent E. Fiche 2 de P2-1351. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/identifiant_detector.dart`, le détecteur de cartes, un test, `LIMITES.md`. **Fini quand** : 0 en clair sur ces deux formes derrière leur étiquette ; 200 témoins de nombres ordinaires inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1409 (décision 340)

Agent E. Fiche 3 de P2-1351 : 97 sur 100 en clair. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/identifiant_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 sur 100 avec étiquette ; « Titre de séjour : à renouveler en mars 2027 » et 200 témoins inchangés. Le format est supposé : l’écrire dans `LIMITES.md`. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1410 (décision 340)

Agent B. Fiche 1 de P2-1383 : « Ajoute Julie », « Prévenir Julie ». Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : les 54 mots lisibles dans le gabarit, prénom et nom toujours masqués ; aucun mot présent dans un des trois fichiers de l’Insee n’est ajouté. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1411 (décision 340)

Agent B. Fiche 1 de P2-1359. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : sur 200 titres neufs après une formule de politesse, 10 % au plus masqués ; 0 des 200 signatures perdue. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1412 (décision 340)

Agent B. Ton arrêt était juste, et ton correctif est retenu. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/minuscules_recapitalise_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 sur 100 phrases ; « La Résidence Les Trois Semaines », « l’ESAT Les Trois Semaines » et « ESAT Trois Semaines » restent masqués. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1413 (décision 340)

Agent B. La sonde de #2006 montre une heure repartie en clair derrière un nombre nu (quantième, chambre, fin de date ou de téléphone). Exiger « toutes les », « tous les » ou « chaque » devant. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/heure_detector.dart`, son test, `LIMITES.md`. **Fini quand** : tous les cas de la sonde aussi masqués que sur `main` ; la posologie lisible sur 50 phrases. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1414 (décision 340)

Agent A. Fiche 3 de P2-1359 : 50 sur 200 en clair. **Fini quand** : par place (après une formule, après un tiret, en fin de texte) et par source du prénom (liste, Insee, inconnu), la part en clair ; ce que coûterait chaque règle sur 200 titres. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1415 (décision 343)

Agent F. Fiche 1 de P2-1402, décision C retenue par le pilote : 164 noms gagnés sur 200, pour le coût déjà accepté derrière « Téléphone : ». Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/tableau_csv.dart`, un test, `LIMITES.md`. **Fini quand** : 200 noms sur 200 masqués derrière « Référent » et « Contact » ; 600 tableaux où « Tél » est un patronyme inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1416 (décision 343)

Agent F. La sonde de #2018 montre des dates, des téléphones et des identifiants coupés après deux chiffres repartis en clair. Ne plus renoncer à la relecture : la **restreindre** aux paragraphes touchés, ou reprendre de la mémoire ce qui n’a pas changé. Fichiers prévus : `normalisation_du_texte.dart`, `ecluse.dart`, un test. **Fini quand** : tous les cas de la sonde aussi masqués que sur `main` ; temps divisé par 1,7 au moins sur le texte de P2-1352, même machine, même heure ; sortie identique à `main` sur la garde de couverture et `compare_aleatoire.sh`, dossiers compris. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1417 (décision 343)

Agent F. Fiche 2 de P2-1402 : 34 valeurs de service sur 200. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/tableau_csv.dart`, un test. **Fini quand** : 15 sur 200 au plus ; les 200 noms toujours masqués ; aucun mot présent dans un des trois fichiers de l’Insee n’est ajouté. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1418 (décision 343)

Agent F. Même méthode que P2-1373. **Fini quand** : `agent/specs/P2-1418.md` liste ce que `ecluse_reid` fait déjà (essayé, pas supposé), ce qui manque par rapport à `RECHERCHE.md` et à `ROADMAP.md`, et trois tâches de code au plus, chacune avec ses fichiers et son critère.

### P2-1419 (décision 343)

Agent F. Ligne en cours de la feuille de route. **Fini quand** : `agent/specs/P2-1419.md` donne, sur 200 phrases par forme (« 82 ans », « âgée de », « fêtera ses 80 ans le »), ce qui est lu, généralisé ou en clair, avec l’option et sans, et trois tâches de code au plus.

### P2-1420 (décision 343)

Agent E. Formes 2, 3 et 4 de P2-1358, sur des textes **neufs** : 200 par forme, 200 témoins par forme. **Fini quand** : part en clair, et pour chaque règle envisagée, les noms gagnés et les mots ordinaires masqués à tort, texte seul et dossier. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1421 (décision 343)

Agent A. Coût de P2-1376, relevé par le pilote : « REFUS », « DECES », « TELETRAVAIL » sont masqués. 150 mots de transmission et de planning écrits sans relire la liste. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test. **Fini quand** : 5 % au plus de ces mots masqués en troisième place ; les 200 blocs de P2-1372 aussi masqués que sur `main` ; aucun mot présent dans un des trois fichiers de l’Insee n’est ajouté. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1422 (décision 343)

Agent D. Les soixante documents de P2-1366, par `/api/ingest`, l’aperçu puis l’envoi, trois passages chacun. **Fini quand** : médiane et pire temps par type et par étape ; tout document au-dessus de 5 secondes nommé, avec l’étape en cause ; ce que la page montre pendant l’attente. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1423 (décision 344)

Agent C. La sonde de #1965 montre 19 listes sans en-tête parties avec leurs noms là où `main` refuse. Ne lever le refus que si le texte se lit comme de la prose : « Je soussigné », « demeurant », « reconnais » ou un verbe conjugué dans les trois premières lignes, et **aucun** autre rang avec une date, une naissance ou deux mots à majuscule de suite. Dans le doute, le refus reste. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/tableau_csv.dart`, son test, `LIMITES.md`. **Fini quand** : les 19 cas refusés comme sur `main` ; 100 proses sur 200 acceptées au moins. Elle lève un refus : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1424 (décision 344)

Agent C. Même méthode que P2-1369, sur `ecluse_ingest` : PDF, Word, Excel, LibreOffice et PowerPoint fabriqués (milliers de balises vides, cellules répétées, longues suites de blancs, tableaux imbriqués, polices et pages répétées), à trois tailles. **Fini quand** : le rapport des temps par doublement et le pic de mémoire par format ; toute forme au-dessus de 2,5 ou de 30 secondes nommée, avec la fonction en cause. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1425 (décision 344)

Agent C. Rejouer P2-1351, puis 200 numéros **neufs** par type, dans leurs trois écritures les plus ordinaires seulement. **Fini quand** : part en clair par type, avant (`2b820c19`) et maintenant ; pour chaque type encore au-dessus de 20 %, la règle possible et son coût sur 200 nombres ordinaires. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1426 (décision 344)

Agent B. Fiche 3 de P2-1388. Sur les corpus versionnés, le corpus à l’aveugle P2-1307 et 200 phrases neuves : noms qu’elle est **seule** à masquer, mots ordinaires qu’elle est **seule** à masquer. **Fini quand** : les deux comptes par corpus, avant et après P2-1404, pour que le mainteneur puisse décider de la garder, de la restreindre au milieu d’une phrase ou de la retirer. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1427 (décision 344)

Agent B. Fiche 3 de P2-1383 : les mêmes cent mots. **Fini quand** : par mot et par casse, avalé ou non, avec sa présence aux trois fichiers de l’Insee. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1428 (décision 344)

Agent E. Forme 5 de P2-1358. 20 mots de dossier (dossier, succession, assignation, appel, affaire, famille, consorts…), 200 patronymes neufs, et 200 suites ordinaires (« le dossier médical », « la succession vacante »). **Fini quand** : par mot, la part en clair et ce qu’une règle masquerait à tort. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1429 (décision 344)

Agent E. Forme 6 de P2-1358. Une liste d’« initiale, nom » derrière « présents », « excusés », « absents », « participants », « destinataires » et deux-points. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart` ou `initiale_libelle_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % au plus en clair sur 200 listes neuves ; « E. coli, S. aureus » et 200 listes sans personne inchangées. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1430 (décision 344)

Agent D. La page, l’aperçu avec sa consigne et les refus, à 360 et 412 points de large, dans Chromium. **Fini quand** : captures décrites, tout débordement horizontal et tout bouton de moins de 44 points nommés, avec le parcours complet essayé (coller, aperçu, ajout, envoi). Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1431 (décision 345)

Agent B. Accord du mainteneur : « veux » et « peux » derrière un prénom. La sonde de #1973 montre que le nom qui suit repart en clair (« mme sophie veux martin »). Resserrer : jamais derrière une civilité, et seulement si le mot suivant est un infinitif connu, une négation ou la fin de la phrase. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/nom_minuscules_detector.dart`, son test, `LIMITES.md`. **Fini quand** : les 21 régressions hors limite aussi masquées que sur `main` ; lisible sur 100 phrases de la forme accordée. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1432 (décision 345)

Agent B. La sonde de #2035 montre « SI AHMED » et « DE METS » coupés. Écarter tout mot qui est une **partie** d’une clé des trois fichiers de l’Insee, pas seulement une clé entière (« si », « mets », « et »). Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, son test, `LIMITES.md`. La mesure P2-1427 montre que la place ne change rien : tenir la tête de texte, le milieu de phrase et les capitales. **Fini quand** : aucun mot de la liste n’est une partie d’une clé (test) ; tous les cas de la sonde aussi masqués que sur `main` ; les mots restants lisibles devant un prénom. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1433 (décision 345)

Agent E. Fiche 1 de P2-1425 : 39 et 19 sur 200 en clair. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/identifiant_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 sur 200 de chaque type derrière « : », « n° », « est le » et sans rien ; 200 témoins neufs avec un nombre après « permis » et « CNI » inchangés ; aucun complément de numéro reparti en clair. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1434 (décision 345)

Agent E. Fiche 2 de P2-1425 : 26 et 18 en clair. Fichiers prévus : le détecteur d’identifiants ou de BIC, un test, `LIMITES.md`. **Fini quand** : 0 sur 200 étiquetés ; « Compte 12 personnes », « Compte rendu n° 4512 » et 200 témoins neufs inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1435 (décision 345)

Agent A. Fiche 1 de P2-1387, forme la plus fréquente. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 10 % au plus en clair sur 200 blocs neufs ; 200 blocs d’enseigne, 0 mot masqué en plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1436 (décision 345)

Agent A. Fiche 2 de P2-1387. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % au plus en clair sur 200 ; 200 marques à deux capitales initiales sous une formule, 0 masquée. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1437 (décision 345)

Agent A. Fiche 3 de P2-1387. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % au plus en clair sur 200 blocs ; 200 « SERVICE⏎Accueil », 0 mot masqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1438 (décision 345)

Agent D. Les deux fiches de P2-1430. Fichiers prévus : `packages/ecluse_demo/web/index.html`, un test de la page. **Fini quand** : le script de P2-1430 ne liste plus aucun contrôle sous 44 points à 360 et 412 points de large, sans débordement ; rien ne change au-dessus de 900 points de large, captures à l’appui.

### P2-1439 (décision 345)

Agent D. Fiche de P2-1422, dont les documents étaient courts. **Fini quand** : dépôt, aperçu et envoi mesurés pour des `.docx`, `.pdf` et `.xlsx` de 20 000 et 48 000 caractères, dont le texte de P2-1352 ; tout ce qui dépasse 5 secondes nommé avec l’étape ; ce que la page montre pendant l’attente. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1440 (décision 345)

Agent C. Fiche de P2-1424. **Fini quand** : pic du processus pour un envoi de chaque format au plafond accepté par la page, puis pour deux envois simultanés ; la taille que le serveur accepte est dite. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1441 (décision 345)

Agent C. 300 réponses inventées d’un LLM : jetons déformés, coupés, traduits, répétés dix mille fois, inventés, d’un autre dossier, dans du code, du Markdown ou du JSON. **Fini quand** : par forme, restauré juste, laissé tel quel, signalé ou restauré avec la valeur d’une **autre** personne ; le temps de la plus longue. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1442 (décision 345)

Agent C. `LIMITES.md` : le texte supprimé en suivi des modifications est écarté **sans avertissement**. Il n’est pas envoyé, mais l’utilisateur doit le savoir. Fichiers prévus : `packages/ecluse_ingest/lib/src/docx_xml.dart`, le lecteur `.docx`, un test, `LIMITES.md`. **Fini quand** : l’avertissement `ignored_parts` le nomme, sans aucune valeur ; un document sans suivi des modifications n’en reçoit pas ; le texte lu ne change pas.

### P2-1443 (décision 345)

Agent D. La page, l’aperçu et les refus, en thème clair et sombre. **Fini quand** : chaque contrôle sans nom accessible, chaque contraste sous 4,5 et chaque message non annoncé est nommé, avec la mesure ; l’outil employé est dit, sans dépendance ajoutée au dépôt. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1444 (décision 345)

Agent D. Fichier prévu : `docs/deroule-demo.md`. Cinq moments : coller un courrier, voir l’aperçu, corriger, envoyer, lire la réponse restaurée ; puis un refus et ce qu’il dit. **Fini quand** : chaque étape a été jouée dans la page, avec le texte exact à coller et ce qui s’affiche ; ce qu’il ne faut pas montrer est dit ; aucune promesse absente de `LIMITES.md` ; aucun nom de prospect.

### P2-1445 (décision 345)

Agent C. 200 secrets inventés de 20 formes courantes (préfixes connus, jetons à trois parties, chaînes de connexion, `.env`, YAML, en-têtes HTTP, mot de passe en prose). **Fini quand** : par forme, masqué, coupé ou en clair ; 200 témoins (empreintes, identifiants de version, chemins) masqués à tort. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1446 (décision 345)

Agent A. Fiche 2 de P2-1414. **Fini quand** : part rattrapée et coût par seuil (5, 20, 100, 500), sur les jeux de P2-1414 et 200 fins de message écrites sans les relire. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1447 (décision 347)

Agent B. La sonde de #1998 montre que la comparaison se fait sur une cellule **normalisée**, qui perd les lettres hors du français : « Poste 王伟 », « Service Đỗ », « P. Oste » repartent en clair. Comparer la cellule **brute**, blancs de bord ôtés, à la liste fermée. Accord du mainteneur : la colonne des libellés seulement ; « Signature : Poste » dans la pièce suivante d’un dossier reste donc masqué comme sur `main`. Le tableau de personnes sous « Nom⇥Julie Martin » garde ses noms. Partir de la branche de #1998. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, son test, `LIMITES.md`. **Fini quand** : les 42 cas de la sonde sont aussi masqués que sur `main` ; libellés lisibles sur 200 fiches (graine 1998), chiffre donné. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1448 (décision 347)

Agent E. Fiche 1 de P2-1420 : 69 prénoms seuls sur 249 en clair. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 en clair sur 200 signatures à prénom de la table intégrée ; « Bisous », « Demain », « Merci » et 200 dernières lignes ordinaires d’un seul mot inchangées. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1449 (décision 347)

Agent E. Fiches 2 de P2-1420 et de P2-1428, réunies ; préalable à P2-1450. Fichiers prévus : `vocabulaire_courant.dart`, un test, `LIMITES.md`. **Fini quand** : les mots ordinaires des deux mesures y sont ; aucun n’est une clé, ni une **partie** d’une clé, des trois fichiers de l’Insee (test) ; ceux qui le sont restent dehors et sont listés. Elle peut démasquer : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1450 (décision 347)

Agent E. Fiche 3 de P2-1420 : 120 patronymes sur 200 en clair. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 en clair sur 100 ; coût mesuré sur 200 témoins neufs ; 10 % au plus, sinon s’arrêter et le dire. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1451 (décision 347)

Agent E. Fiche 1 de P2-1428. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 en clair sur 100 ; suites en minuscules inchangées ; coût donné sur 100 témoins neufs (« affaire Classée », « succession Ouverte »), 10 % au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1452 (décision 347)

Agent F. T1 de P2-1418. Le rapport annonce « risque faible » alors qu’un code postal, un lieu-dit, une année de naissance, un métier hors liste ou une maladie rare restent en clair sans être comptés : c’est une promesse trop forte. Choix du pilote, révisable : rendre « au mieux moyen » avec le motif, sans forcer « élevé » pour une maladie rare. Fichiers prévus : `packages/ecluse_redact/lib/src/risque.dart`, `packages/ecluse_reid/lib/src/evaluation.dart`, un test, `LIMITES.md`. **Fini quand** : les phrases M1 à M5 de la spec ne rendent plus « faible » ; le motif nomme le type de l’indice, jamais sa valeur ; cent phrases sans indice oublié gardent leur bande ; `maskedText` identique.

### P2-1453 (décision 347)

Agent F. T2 de P2-1418. Fichiers prévus : `packages/ecluse_reid/lib/src/qi_extraction.dart`, `birth_dates.dart`, `lieu_population.dart`, un test. **Fini quand** : « 39600 » compte comme un lieu ; « né en 1944 » donne un âge avec une date de référence, et un refus motivé sans elle ; 0 nombre ordinaire à cinq chiffres pris pour un code postal sur 200 témoins.

### P2-1454 (décision 347)

Agent F. T3 de P2-1418. Fichiers prévus : `packages/ecluse_reid/lib/src/evaluation.dart`, un test. **Fini quand** : « La patiente a 92 ans. Son fils habite Besançon. » rend « non évaluable » avec son motif ; le taux de « non évaluable » est donné avant et après sur `generate_corpus_qi.py` (graine 42).

### P2-1455 (décision 347)

Agent F. T1 de P2-1419 : l’âge et le jour d’anniversaire donnent la date de naissance entière, 0 masquée sur 200 même avec l’option. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/date_naissance_detector.dart`, un test, `LIMITES.md`. **Fini quand** : avec l’option, les formes C et D de la spec à 200 sur 200 ; cent anniversaires d’association, d’établissement ou de contrat masqués à dix au plus ; sans l’option, sortie identique.

### P2-1456 (décision 347)

Agent F. T3 de P2-1419. Fichiers prévus : `agent/specs/P2-1456.md` et son script. **Fini quand** : le taux actuel de chaque famille sur `main`. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1457 (décision 347)

Agent B. Fiche 1 de P2-1426 : aucun corpus versionné n’exerce la règle de P2-1344. À écrire **sans lire le code des règles**. **Fini quand** : au moins cent personnes et cent mots ordinaires devant des capitales ; noms gagnés et mots masqués à tort par la règle ; les deux mêmes comptes si elle ne lisait que le milieu d’une phrase. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1458 (décision 349)

Agent C. Fiche 1 de P2-1441 : un modèle qui écrit en français peut poser « [NOM 1] », laissé tel quel 5 fois sur 5 alors que l’espace ordinaire est lue. Fichiers prévus : le lecteur de jetons de `packages/ecluse_core` ou `ecluse_redact` (`tokenizer.dart`), un test. **Fini quand** : U+00A0, U+202F et U+2009 sont tolérées là où l’espace l’est ; aucune valeur n’est restaurée en plus sur les autres formes du banc de P2-1441.

### P2-1459 (décision 349)

Agent C. Fiche 2 de P2-1441 : `[X.1]`, `[X n°1]`, `[X/1]`, `[X` et cinq autres formes restent dans la réponse sans que l’utilisateur soit averti. Signaler, ne jamais restaurer. Fichiers prévus : `restauration.dart`, un test, `LIMITES.md`. **Fini quand** : les 27 cas sont signalés ; 0 signalement sur 200 crochets ordinaires (renvois, notes, cases à cocher).

### P2-1460 (décision 349)

Agent C. Fiche 1 de P2-1445, élargie par le pilote : 30 secrets sur 30 partent en clair, sans avertissement. Le jeton à trois parties se reconnaît à ses deux premières parties, qui se décodent en objet JSON : le vérifier, pas seulement le préfixe. Fichiers prévus : `secret_detector.dart`, un test, `LIMITES.md`. **Fini quand** : les 30 cas masqués ; les 200 témoins de P2-1445 et 200 autres inchangés ; tout format non confirmé chez l’éditeur est dit.

### P2-1461 (décision 349)

Agent C. Fiche 2 de P2-1445 : 20 sur 20 en clair. Fichiers prévus : `secret_detector.dart`, un test, `LIMITES.md`. **Fini quand** : les 20 cas masqués ; « pass sanitaire », « Pass : 12 » et 200 témoins neufs inchangés.

### P2-1462 (décision 349)

Agent C. Fiche 3 de P2-1445. **Fini quand** : ce qu’une garde « collé à une lettre latine » retirerait sur les corpus, vrais identifiants compris, et ce qu’elle épargnerait sur 200 empreintes. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1463 (décision 349)

Agent D. Fiche de P2-1440 : le serveur n’accepte qu’un fichier de 15 Mio environ, la page ne le dit pas. Fichiers prévus : `packages/ecluse_demo/web/index.html`, un test de la page. **Fini quand** : la taille maximale est écrite près du dépôt ; un fichier plus gros est refusé avec son motif, sans être lu ni envoyé.

### P2-1464 (décision 349)

Agent B. Fiches 2 et 3 de P2-1427, réunies. **Fini quand** : par mot, par casse et par place, avalé ou non, nom en clair ou non. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1465 (décision 349)

Agent C. P2-1441 : avec le réglage par défaut (numérotation à partir de 1), une réponse venue d’un **autre dossier** est restaurée 30 fois sur 30 avec la valeur d’une autre personne, sans aucun signal. La démo décale déjà (P2-652). Fichier prévu : `agent/specs/P2-1465.md`. **Fini quand** : ce que casse un décalage par défaut (tests, exemples, export AIPD, intégrateurs), les autres voies (marque de dossier dans le jeton, avertissement), une recommandation, deux tâches au plus. Aucun code.

### P2-1466 (décision 352)

Agent A. Reprise de P2-1435 et fiche 1 de P2-1446 : le fichier compilé s’arrête à 20 porteurs, et « Prénom Nom » en casse de titre fuit en dessous. Compiler les effectifs 5 à 19, puis masquer « Prénom Nom » seul sur sa ligne quand le premier mot y est : au-dessus d’un téléphone, après un tiret, ou en fin de texte. Fichiers prévus : le générateur et l’actif de `packages/ecluse_reference`, `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. Partir de la branche de #2071. **Fini quand** : 5 % au plus en clair sur 200 signatures « Insee hors liste » ; 10 % au plus de mots masqués en plus sur 200 fins de message et 200 enseignes neuves ; poids de l’actif donné. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1467 (décision 352)

Agent A. Fiche 2 de P2-1446 : 63 sur 200 (« Bonne Journée » et voisines). **Fini quand** : par règle et par place, ce qui est masqué, et la part de ces mots absents des trois fichiers de l’Insee. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1468 (décision 352)

Agent A. Fiche 1 de P2-1457 : la règle gagne 101 noms sur 120 et masque à tort 73 mots sur 120. **Fini quand** : le tableau croisé des 101 et des 73 selon que le premier mot est un prénom, un patronyme ou absent de l’Insee ; ce que garderait une restriction par les fichiers. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1469 (décision 352)

Agent B. Reprise de P2-1447, arrêtée à raison : la règle est dans `tableau_csv.dart`, et le dossier n’apprend que les entités finales. La proposition de #2072 est retenue. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/tableau_csv.dart`, `packages/ecluse_redact/lib/src/ecluse.dart`, un test, `LIMITES.md`. Comparer la cellule **brute** ; exiger au moins un libellé qui n’est pas un patronyme ; « Signature : Poste » dans la pièce suivante reste masqué. **Fini quand** : les 42 cas de la sonde de #1998 aussi masqués que sur `main` ; libellés lisibles sur 200 fiches (graine 1998), chiffre donné. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1470 (décision 352)

Agent B. Fiche 2 de P2-1457 : 53 mots français sur 100 masqués devant une marque. Fichiers prévus : `vocabulaire_courant.dart`, un test, `LIMITES.md`. **Fini quand** : ceux qui ne sont ni une clé ni une **partie** d’une clé des trois fichiers de l’Insee sont lisibles ; les 101 noms toujours gagnés. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1471 (décision 352)

Agent A. Les quatre formes encore en clair relevées dans #2071. **Fini quand** : par forme et par place, part en clair sur 200, prénoms connus et rares séparés, et ce que coûterait une règle sur 200 blocs sans personne. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1472 (décision 352)

Agent D. Relevé dans #2077 : « 9 éléments protégés » à l’aperçu, « 8 » après l’envoi, parce que l’aperçu compte le nom de la consigne. La question viendra en rendez-vous. Fichiers prévus : `packages/ecluse_demo/web/index.html`, `packages/ecluse_demo/lib/`, un test. **Fini quand** : les deux nombres comptent la même chose, ou la page dit ce que chacun compte ; aucun masquage ne change.

### P2-1473 (décision 352)

Agent D. Reprise de P2-1444 : le chemin `docs/` demandé par le pilote est dans le `.gitignore`, et `packages/ecluse_demo/SCENARIO-10-MIN.md` existe déjà. Reprendre le contenu de #2077 dans ce fichier-là, en un seul déroulé de dix minutes. **Fini quand** : chaque étape rejouée dans la page de `main` ; le texte exact à coller ; ce qu’il ne faut pas montrer ; aucune promesse absente de `LIMITES.md` ; aucun nom de prospect.

### P2-1474 (décision 353)

Agent B. Trouvé par P2-1456 : 11 communes sur 12 et 3 sigles sur 12 sont masqués devant une date, même sans l’option ; rien de tel au temps de #846. **Fini quand** : la fusion qui l’a introduit ; la part masquée sur 200 communes de Haute-Saône et du Doubs et 100 sigles ; combien sont aussi des patronymes de l’Insee ; ce que perdrait une règle qui les rendrait lisibles. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1475 (décision 353)

Agent B. Fiche 1 de P2-1464 : 285 noms inventés sur 300 en clair. **Fini quand** : la part en clair par tranche d’effectif de l’Insee et pour des noms absents, avec et sans mot devant, par place et par casse. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1476 (décision 353)

Agent B. Fiche 2 de P2-1464. **Fini quand** : par mot et par casse, « Mme Mot Nom » : nom en clair ou non, mot avalé ou non. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1477 (décision 353)

Agent B. Reprise de P2-1431. La sonde de #2075 montre qu’une garde sur le mot d’avant ne suffit pas (« mme quorvaux sophie veux », « melle sophie veux »). Exiger que le prénom soit le **premier mot de sa ligne** : rien ne peut alors le précéder. Partir de la branche de #2075. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/nom_minuscules_detector.dart`, son test, `LIMITES.md`. **Fini quand** : les 149 cas hors limite de la sonde aussi masqués que sur `main` ; lisible sur 100 phrases en début de ligne. Si une seconde sonde la bloque, elle est abandonnée. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1478 (décision 354)

Agent C. Reprise de P2-1458, arrêtée à raison : corrigé dans `tokenizer.dart` seul, un « [NOM 1] » **écrit par l’utilisateur** reviendrait remplacé par la valeur d’une personne. Le correctif de #2094 est autorisé. Fichiers prévus : `tokenizer.dart`, `litteraux_de_jeton.dart`, `identites_de_noms.dart`, `restauration.dart`, leurs tests, dont les deux attentes de `restauration_jeton_coupe_ou_encode_test.dart`. **Fini quand** : U+00A0, U+202F et U+2009 lues comme l’espace ; aller-retour fidèle d’un littéral écrit par l’utilisateur dans les quatre écritures ; toutes les autres lignes du banc de P2-1441 identiques.

### P2-1479 (décision 354)

Agent A. Reprise de P2-1377. La sonde de #2022 montre que « Merci. Cdlt DURAND » laisse partir DURAND. Ne lire la formule abrégée que **seule sur sa ligne**, virgule comprise ; suivie d’un mot sur la même ligne, elle garde la lecture de `main`. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, son test, `LIMITES.md`. **Fini quand** : les cas de la sonde aussi masqués que sur `main` ; lisible sur 100 fins de message. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1480 (décision 354)

Agent A. Fiche 1 de P2-1471. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % au plus en clair sur 200 ; 1 enseigne en plus au plus sur 200. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1481 (décision 354)

Agent A. Fiche 2 de P2-1471. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % au plus en clair sur 200 couples ; 5 % de fins de message en plus au plus. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1482 (décision 354)

Agent A. Fiche 3 de P2-1471. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 5 % au plus en clair sur 200 ; 1 enseigne en plus au plus sur 200. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1483 (décision 354)

Agent A. Fiche 3 de P2-1467, avec sa fiche 2 : après une formule, 197 fins sur 200 sont masquées (« Bonne Journée »). **Fini quand** : le même tableau dans les deux casses ; fins libérées et signataires perdus si la règle exigeait un mot des fichiers de l’Insee. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1484 (décision 354)

Agent D. P2-1443 : trois textes presque illisibles en sombre (contraste 1,25 et 1,67). Fichiers prévus : `packages/ecluse_demo/web/index.html`, un test de la page. **Fini quand** : `#counter`, `#depot-refus` et tout bouton survolé à 4,5 au moins, en clair et en sombre, mesurés par le script de P2-1443 ; captures avant et après.

### P2-1485 (décision 354)

Agent D. P2-1443. Fichiers prévus : `packages/ecluse_demo/web/index.html`, un test de la page. **Fini quand** : l’état et le compte sont des régions annoncées dès le chargement ; après l’envoi, le focus est sur le titre du résultat.

### P2-1486 (décision 354)

Agent D. P2-1443 : ni `<!doctype html>` ni `lang="fr"`. Fichiers prévus : `packages/ecluse_demo/web/index.html`, un test de la page. **Fini quand** : les deux y sont ; mise en page inchangée à 360, 901 et 1280 points, captures comparées ; aucun texte actif sous 4,5 dans les deux thèmes.

### P2-1487 (décision 354)

Agent A. Fiche 3 de P2-1468. **Fini quand** : le croisement pour le mot en capitales (marque ou nom de famille), et ce que garderait « second mot au fichier des patronymes ». Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1488 (décision 354)

Agent C. Laissé de côté par P2-1441. 200 réponses structurées où la valeur restaurée porte un guillemet, une barre oblique inverse, un retour à la ligne, un point-virgule ou « < ». **Fini quand** : par format et par signe, valide ou cassé après restauration ; dans la démo, ce que la page affiche, et si un « < » restauré devient une balise. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1489 (décision 354)

Agent C. Exceptions, `toString`, journaux, réponses HTTP, export AIPD et journal d’audit de tous les paquets modifiés depuis cette relecture. **Fini quand** : chaque chemin nouveau est exécuté avec une valeur inventée ; ce qui sort est cité, fichier et ligne. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1490 (décision 356)

Agent D. P2-1439 : l’aperçu de 48 000 caractères de prose prend 242 secondes, contre 39 pour l’envoi, parce que `Apercu.propose` détecte sans `avecMemoire` (P2-1082). Mesuré sur une copie : 251 → 39 secondes. Fichiers prévus : `packages/ecluse_redact/lib/src/apercu.dart`, un test sans horloge. **Fini quand** : l’aperçu prend au plus 1,2 fois l’envoi direct ; mêmes entités (type, début, fin) avant et après sur les corpus de non-régression et 200 textes aléatoires.

### P2-1491 (décision 356)

Agent C. P2-1439 : 67 dates de naissance sur 357 en clair, 0 pour le même tableau en Word ou Excel. La ligne vide d’un changement de page ferme le tableau ; les pages suivantes n’ont plus d’en-tête. Fichiers prévus : le lecteur PDF de `packages/ecluse_ingest`, ses tests, `LIMITES.md`. Ne pas écrire de ligne vide quand la dernière rangée d’une page et la première de la suivante ont la même forme de colonnes ; dans le doute, garder la ligne vide. **Fini quand** : 0 date en clair sur ce tableau ; un en-tête répété à chaque page est lu ; deux tableaux différents sur deux pages ne sont pas réunis ; texte extrait identique sur les PDF de test sans tableau.

### P2-1492 (décision 356)

Agent C. Tâche 1 de P2-1465. Fichiers prévus : `packages/ecluse_redact/example/main.dart`, `packages/ecluse_redact/README.md`, la documentation de `Dossier` (`dossier.dart`). **Fini quand** : chaque exemple à `Dossier` passe `numerotationDecalee: Random.secure()` et dit pourquoi ; la limite de 999 et l’exception sont dites ; les exemples s’exécutent.

### P2-1493 (décision 356)

Agent C. P2-1439 : 48 000 caractères de prose refusés « tableau ambigu » en PDF seulement. **Fini quand** : les lignes en cause et la règle qui refuse, sur 40 PDF de prose inventés de 1 à 20 pages ; la part refusée ; ce que coûterait une règle plus juste. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1494 (décision 356)

Agent D. P2-1439 : pendant une analyse longue, le serveur ne répond plus à personne. Fichier prévu : `agent/specs/P2-1494.md`. **Fini quand** : comment l’analyse sort du fil du serveur, ce que la page propose pendant l’attente, le coût, deux tâches au plus. Aucun code, aucune dépendance.

### P2-1495 (décision 357)

Agent B. Reprise de P2-1404. La sonde de #2027 montre que « Victime DUPONT », « Accusé DUPONT », « Héritiers QUORVAUX » repartent en clair. Partir de la branche de #2027 et retirer **tout** mot qui peut désigner une personne, un rôle, un métier ou un groupe de personnes ; dans le doute, retirer. Fichiers prévus : `vocabulaire_courant.dart`, son test, `LIMITES.md`. **Fini quand** : la liste des mots retirés est dans la PR ; les cas de personne de la sonde aussi masqués que sur `main` ; aucun mot n’est une clé ni une partie d’une clé de l’Insee ; « Imprimante LEXMARK » lisible. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1496 (décision 357)

Agent E. Reprise de P2-1434. La sonde de #2100 : « Le BIC est le PAUL ROUX. » est lu comme un BIC, et le dossier n’apprend plus ROUX. Partir de la branche de #2100 ; derrière « est le » ou « est la », n’accepter qu’un BIC **sans blanc**, ou dont un groupe porte un chiffre. Ne pas lire « compte » quand c’est le verbe (« Il compte 1500000000 habitants »). Fichiers prévus : `bic_detector.dart`, `identifiant_detector.dart`, un test, `LIMITES.md`. **Fini quand** : les 88 cas de la sonde aussi masqués que sur `main`, dossiers compris ; 0 étiqueté en clair sur les 200 de P2-1425 ; les deux faux positifs de la sonde inchangés.

### P2-1497 (décision 357)

Agent B. Fiche 1 de P2-1476 : 95 mots sur 100 laissent le nom en clair, et c’est le mot qui est masqué à sa place. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 nom en clair sur les 95 mots ; rien n’est démasqué, le mot compris ; « Mme la directrice Durand » et 200 témoins inchangés. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1498 (décision 357)

Agent B. Fiche 1 de P2-1474 : « UNESCO, 12/03/2016 » est masqué comme un nom, 68 sigles sur 100. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/name_detector.dart`, un test, `LIMITES.md`. **Fini quand** : lisibles seulement les sigles qui ne sont ni une clé ni une partie d’une clé de l’Insee (test) ; aucun nom rendu en clair. Les communes restent masquées. Elle démasque : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1499 (décision 357)

Agent B. Fiches 1 et 2 de P2-1475 : un nom seul, sans civilité ni prénom, n’est jamais masqué (303 noms de l’Insee, 0). C’est la plus grande fuite connue des textes. **Fini quand** : pour un patronyme de l’Insee absent du vocabulaire courant, en CAPITALES puis à capitale initiale en milieu de phrase, par seuil d’effectif (30, 100, 1000) : noms gagnés sur le tirage de P2-1475, mots masqués à tort sur le témoin de 480 textes, le corpus de travail et 200 phrases neuves. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1500 (décision 357)

Agent B. Fiche 3 de P2-1475 : vu d’abord avec « M. » ou un prénom, puis seul dans la pièce suivante. **Fini quand** : la part en clair par casse, par place et par tranche d’effectif, sur 300 noms. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1501 (décision 357)

Agent C. Fiche 1 de P2-1462. Fichiers prévus : `rpps_detector.dart`, `finess_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 0 RPPS ou FINESS dans 2 000 empreintes d’au moins 32 chiffres hexadécimaux **portant une lettre** ; tout numéro collé à son libellé aussi masqué que sur `main`. Elle démasque : sonde attendue.

### P2-1502 (décision 357)

Agent C. Fiche 2 de P2-1462. Fichiers prévus : le détecteur d’adresse, un test. **Fini quand** : 0 adresse dans 200 clés publiques, par une liste fermée d’algorithmes ; « F25000 Besançon » toujours masqué. Elle démasque : sonde attendue.

### P2-1503 (décision 357)

Agent C. P2-1488 : `Mot de passe : "Ab\"<1;x"` laisse la fin du mot de passe en clair. Fichiers prévus : `packages/ecluse_core/lib/src/detectors/secret_detector.dart`, un test, `LIMITES.md`. **Fini quand** : rien en clair derrière un libellé pour les guillemets droits, simples et inverses échappés ; témoins de P2-1445 et P2-1461 inchangés ; coût linéaire.

### P2-1504 (décision 357)

Agent C. Fiches 2 et 3 de P2-1488 : une valeur portant un guillemet casse la réponse sans que rien ne le dise. Fichiers prévus : `restauration.dart`, un test, `LIMITES.md`, `packages/ecluse_redact/README.md`. **Fini quand** : une réponse JSON valide avant et invalide après est signalée, sans aucune valeur ; 0 signalement sur 200 réponses saines ; le texte rendu ne change pas ; le README dit que l’échappement revient à l’intégrateur.

### P2-1505 (décision 357)

Agent D. Première tâche de `agent/specs/P2-1494.md`. Fichiers prévus : ceux de la spec. **Fini quand** : pendant l’analyse de 48 000 caractères, `/api/etat` répond en moins d’une seconde ; les tests du journal, des refus et de l’aperçu passent sans que leurs attentes changent ; rien ne part vers le LLM avant l’entrée du journal ; aucune valeur dans un message d’erreur.

### P2-1506 (décision 357)

Agent D. Seconde tâche de `agent/specs/P2-1494.md`. **Fini quand** : une analyse annulée ne laisse ni appel au LLM ni dossier ; une entrée de journal au motif fixe ; le bouton disparaît dès que l’envoi commence.

### P2-1507 (décision 357)

Agent D. Rejouer P2-1366 (0 nom en clair sur 591, 11 refus sur 60) sur `main`, avec dix documents neufs dont trois PDF de plusieurs pages. **Fini quand** : noms, dates et numéros en clair par document, mots ordinaires masqués à tort, refus et leur motif ; la liste à jour de ce qu’il ne faut pas montrer. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1508 (décision 357)

Agent A. Fiche 1 de P2-1483 : un prénom et un nom absents des fichiers, en minuscules, partent en clair 200 fois sur 200. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/nom_minuscules_detector.dart`, un test, `LIMITES.md`. **Fini quand** : 10 % au plus en clair sur ces 200 ; fins ordinaires en minuscules masquées : 20 au plus sur 200. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1509 (décision 357)

Agent A. Point 4 de la réserve, non revu depuis le 1er décembre. 200 numéros à clé juste et 200 à clé fausse, vingt écritures (groupes, points, tirets, blancs, collés au libellé, en colonne, à la ligne), avec et sans libellé. **Fini quand** : la part en clair par écriture. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1510 (décision 357)

Agent E. P2-1351 donnait 42 % de 2 200 numéros en clair, avant dix corrections. Même script, même graine, puis une graine neuve. **Fini quand** : la part en clair par type, avec et sans étiquette, avant et aujourd’hui. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1511 (décision 359)

Agent C. P2-1493 : une liste « Nom, tabulation, Heures » laisse 224 noms sur 240 en clair en PDF, 0 en Word. Prouver la colonne par l’**alignement du début des valeurs sur au moins trois lignes voisines**, en-tête comprise, et non par la seule largeur du blanc : la spec montre qu’abaisser le seuil ne suffit pas. Fichiers prévus : `packages/ecluse_ingest/lib/src/pdf/pdf_graphics_source.dart`, `pdf_guard.dart`, des tests, `LIMITES.md`. **Fini quand** : 0 nom en clair sur les 40 documents de `tables.py`, puis sur 40 autres à graine neuve ; texte inchangé sur les 35 proses de P2-1493 et sur 600 textes justifiés ; aucun nouveau refus. Si l’alignement ne suffit pas, le document porte **toujours** l’avertissement `colonnes_douteuses` (14 sur 40 ne l’ont pas) : livrer au moins cela, et le dire. Montrer que rien n’est démasqué sur les PDF des tests. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1512 (décision 359)

Agent C. Fiche 3 de P2-1493 : 5 proses sur 40 refusées à cause d’un « ⚠ » ou d’un « ✔ ». Fichier prévu : `agent/specs/P2-1512.md`. **Fini quand** : la spec dit si une police d’émojis peut être lue sans perdre de texte en silence, sinon le message qui nomme la cause probable ; une tâche proposée, avec ses fichiers.

### P2-1513 (décision 359)

Agent F. Tâche P2-1323b de `agent/specs/P2-1323.md` ; P2-1374 montre qu’elle fait mieux que Wikidata filtrée (187 textes en clair contre 226, sur 412 aujourd’hui) pour 0,7 Ko. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/prenoms_autres_langues.dart` (nouveau), `prenom_insee_detector.dart`, un test, `DATA_SOURCES.md`, `LIMITES.md`. **Fini quand** : au plus 250 textes en clair sur les 1 440 ; indicateur au plus 16 / 6 570 ; aucun texte moins masqué (`bench/garde_couverture.sh`) ; un second tirage de prénoms, pris dans la liste Wikidata et non dans la liste écrite, donne le gain hors de la liste.

### P2-1514 (décision 359)

Agent F. Tâche proposée par P2-1453. Le code postal attend : aucune table n’est au dépôt. Fichiers prévus : `packages/ecluse_reid/lib/src/qi_extraction.dart`, `birth_dates.dart`, `evaluation.dart`, `packages/ecluse_redact/lib/src/risque.dart`, `ecluse.dart`, un test. **Fini quand** : avec une date de référence, l’année seule donne la tranche des deux âges possibles, jamais un âge exact ; sans elle, le motif le dit et la bande reste au mieux moyenne ; `maskedText` identique ; 0 année qui n’est pas une naissance comptée sur 200 témoins.

### P2-1515 (décision 359)

Agent E. Reprise de P2-1449, choix 2 du compte rendu : **ne pas relancer** `tools/generer_vocabulaire_courant.py`. Les quatorze mots listés dans #2133, et eux seuls. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/vocabulaire_ecrit.dart` (nouveau), `vocabulaire_courant.dart` pour le seul point de lecture, un test, `LIMITES.md`. **Fini quand** : le test montre qu’aucun mot n’est une clé ni une partie d’une clé des trois fichiers de l’Insee ; les quatorze sont lus comme courants. Elle peut démasquer : sonde attendue. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1516 (décision 359)

Agent C. Reprise de P2-1504 : partir du correctif donné dans #2138. Fichiers prévus : `packages/ecluse_redact/lib/src/ecluse.dart` (la ligne d’import et l’export), `restauration.dart`, `packages/ecluse_demo/lib/src/server.dart`, `packages/ecluse_demo/web/index.html`, `packages/ecluse_demo/lib/src/redact_service.dart` et `sas_server.dart`, des tests, `LIMITES.md`, `packages/ecluse_redact/README.md`. Le signal ne compte **pas** comme un jeton non restauré : la démo et le sas l’écrivent avec leurs propres mots. **Fini quand** : les 30 cas de P2-1488 rejoués ; 0 signalement sur 200 réponses saines ; aucune valeur dans le signal ; texte rendu inchangé.

### P2-1517 (décision 359)

Agent C. Reste de P2-1503 : `redact` retire les accents inverses avant la détection. Fichiers prévus : `packages/ecluse_redact/lib/src/heuristics/normalisation_du_texte.dart`, `packages/ecluse_redact/lib/src/ecluse.dart`, un test, `LIMITES.md`. **Fini quand** : rien en clair derrière un libellé de mot de passe, avec et sans guillemet échappé ; un code Markdown sans libellé inchangé sur 200 exemples ; rien n’est démasqué. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1518 (décision 359)

Agent A. Fiches 1 et 2 de P2-1509 : un numéro mal recopié part en clair 200 fois sur 200 dans ces trois écritures. Fichiers prévus : le détecteur d’identifiants à clé invalide, un test, `LIMITES.md`. **Fini quand** : 0 sur 200 en clair dans les trois, et derrière « RPPS : » quand le numéro est coupé à la ligne ; un nombre d’un autre objet sous un libellé inchangé sur 200 témoins. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1519 (décision 359)

Agent A. Fiche 3 de P2-1509. Mêmes fichiers que P2-1518. **Fini quand** : 0 sur 200 en clair avec libellé, clé juste ou fausse ; 200 dates, fractions et références à barres inchangées. L’indicateur (`bench/generate_corpus_travail.py --compte`) est donné avant et après, avec `bench/generate_corpus_temoin_sans_pii.py --n 480 --seed 42` (0 texte masqué à tort sur `main`) ; 0 nom démasqué, texte seul et dossiers.

### P2-1520 (décision 359)

Agent A. Même méthode que P2-1509 : 200 numéros à clé juste, 200 à clé fausse, Corse et sans clé compris, vingt écritures, avec et sans libellé, à la ligne, collé, en colonne. **Fini quand** : la part en clair par écriture. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1521 (décision 359)

Agent A. Même méthode que P2-1509. **Fini quand** : la part en clair par écriture et par type. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1522 (décision 359)

Agent A. Rejouer P2-1471 et P2-1483 avec une graine jamais utilisée et des enseignes, métiers et fins de message neufs : les règles ont été réglées sur les jeux d’avant. **Fini quand** : noms en clair et blocs touchés à tort, par place. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1523 (décision 359)

Agent D. Trente plannings inventés (cellules, liste à tabulations, codes horaires, plusieurs pages, paysage), chacun dans les quatre formats, par le chemin de la démo. **Fini quand** : noms, matricules et dates en clair par format ; codes horaires et jours masqués à tort ; refus et avertissements. C’est l’usage visé : dire en tête ce qui peut être montré. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1524 (décision 359)

Agent D. Vingt dossiers inventés de cinq pièces (Word, PDF, Excel, texte collé, courriel), la même personne dans toutes. **Fini quand** : la part de personnes qui changent de numéro entre deux pièces, et des noms en clair dans une pièce alors qu’une autre les a appris. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.

### P2-1525 (décision 359)

Agent E. Méthode de P2-1509 : 200 dates, vingt écritures (mois en lettres, abrégé, année à deux chiffres, points, tirets, coupées à la ligne), avec « né le », « DDN », « Naissance » en colonne, et sans libellé. **Fini quand** : la part en clair par écriture ; ce qui est un choix écrit dans `LIMITES.md` est dit comme tel. Ne rien corriger. Chaque chiffre dit quel chemin il mesure, avec la commande et la graine. Trois fiches proposées au plus.
