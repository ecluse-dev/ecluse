# Guide du DPO : ce que fait Écluse, ce qu'il ne fait pas

Page pour un référent RGPD qui n'est pas développeur (P2-825, décision 225).
Chaque affirmation renvoie à [`LIMITES.md`](../../LIMITES.md), à un test ou à
une mesure. En cas d'écart, `LIMITES.md` fait foi, sauf là où cette page dit
qu'il n'est pas encore à jour. Les chiffres viennent de textes **synthétiques**
produits par le projet : aucun n'a été mesuré sur vos documents.

**En une phrase : Écluse réduit le risque, il ne l'annule pas.** C'est de la
pseudonymisation, pas de l'anonymisation : ce qui n'est pas détecté part en
clair.

Cette page complète la section « Questions qu'un DPO posera » du
[README de la démo](README.md), qui détaille chaque réponse.

## 1. Ce qui part, ce qui reste

- Le fournisseur du modèle reçoit le **texte masqué** et la consigne, jamais le
  texte d'origine (test `redact_service_test.dart`). Avec un modèle distant, ce
  texte masqué quitte le poste ; le point vert « local » de la page ne repose que
  sur l'adresse et le nom du modèle (`LIMITES.md` § 6).
- Le masquage est fait par des règles : clés de contrôle (NIR, RPPS, IBAN) et
  heuristiques (noms, adresses). **Tout ce qui n'est pas détecté part en clair**
  (`LIMITES.md`, « Ce qu'Écluse ne détecte pas » et § 5).
- La table qui relie chaque jeton à la vraie valeur reste **en mémoire**, non
  chiffrée, et disparaît à l'arrêt. Elle ne protège pas d'une lecture de la
  mémoire du poste (`LIMITES.md` § 5.3).
- Le serveur n'a **aucune authentification** et suppose un utilisateur par poste ;
  il n'écoute que l'adresse locale de la machine (`LIMITES.md` § 6, « Poste
  partagé »).

## 2. Ce qui est lu, ce qui est refusé

| Fichier | Par défaut | Source |
|---|---|---|
| Texte (`.txt`, `.md`, `.csv`, `.tsv`, `.json`, `.html`, `.xml`) et PDF à texte natif | lu | `LIMITES.md` § 4 |
| Word (`.docx`), LibreOffice Writer (`.odt`) | **refusé** tant que l'installateur ne les active pas | `LIMITES.md` § 4 ; `formats_en_option_test.dart` |
| Tableurs (`.xlsx`, `.ods`) | **refusé** tant que l'installateur ne les active pas | voir ci-dessous |
| Images, scans, PDF-image, manuscrit | refusé avec un motif, jamais lu à moitié | `LIMITES.md`, résumé |

**Les formats en option ne se règlent que sur le serveur** (décision 218). Seul
celui qui installe Écluse peut les activer, au lancement. L'utilisateur final ne
voit pas ce réglage et aucune voie de la page ne le change (paramètre d'adresse,
en-tête, champ envoyé, écran Paramètres) : test `formats_reglage_serveur_test.dart`.
Ce test prouve l'absence de ces voies-là, pas de toutes les voies imaginables.

- **La démo active Word et LibreOffice Writer** et rien d'autre en option
  (`bin/serve.dart`, la ligne affichée au démarrage le dit). Une autre
  installation lit seulement le texte et le PDF, sauf demande de son installateur.
- **Tableurs : les lecteurs existent, la démo ne les active pas à ce jour.** Ils sont
  écrits dans `ecluse_ingest` (P2-810 `.xlsx`, P2-816 `.ods`) et désactivés par
  défaut. La démo les refuse donc encore (`unsupported_format` au journal) ; leur
  activation dans la démo est la tâche P2-817. `LIMITES.md` § 4 dit encore « jamais
  lus » : **c'est en retard sur le code**, à corriger avec P2-817.
- Un fichier non activé est refusé **avant la lecture de ses octets**. Son motif
  au journal est le même que pour un format inconnu : le rapport DPO ne distingue
  pas les deux cas (`LIMITES.md` § 4).
- Ce que le lecteur de tableur fait quand on l'active (spec `agent/specs/P2-809.md`,
  code `xlsx_extractor.dart`) : il rend ce que l'utilisateur **voit** (un `.xlsx`
  lu tel quel aurait laissé en clair 500 dates de naissance et 500 FINESS sur 500,
  mesure § 3 de la spec ; avec le texte affiché : 0). Feuilles, lignes et colonnes
  **masquées** ne sont pas lues et sont signalées ; un classeur protégé par mot de
  passe est refusé. **Non vérifié** : aucun classeur écrit par Excel n'a été examiné,
  seulement des fichiers fabriqués (spec § 9).
- **Zéro de tête perdu** : un tableur qui a effacé le zéro d'un téléphone ne le
  rend plus identifiable. Le moteur le masque seulement **sous un en-tête**
  « Téléphone » (9 chiffres) ou « FINESS » (8 chiffres) : 448 → 0 téléphones et
  500 → 0 FINESS en clair sur 500, PR #1307 (P2-818), chemin `Ecluse.redact`.
  Hors de ces en-têtes, **non mesuré** : ne pas supposer qu'un tel numéro est masqué. Les en-têtes « Mobile »,
  « Portable », « GSM » masquent aussi des nombres qui n'en sont pas (accepté,
  décision 225).
- **Ce qui n'est pas lu même quand le format l'est** : en-têtes, pieds de page,
  notes et commentaires de Word et LibreOffice ; métadonnées, annotations et champs
  de formulaire d'un PDF. La page l'écrit (section 4 ci-dessous) ; **leur contenu
  n'est ni détecté ni masqué** (`LIMITES.md` § 4).
- **Un PDF abîmé peut perdre une page sans le dire** (6 cas sur 1 500 copies
  abîmées, mesure P2-28, `LIMITES.md` § 4).

## 3. Les bornes : ce qui est refusé en entier

Un texte refusé n'est **jamais masqué en partie** : rien n'est envoyé.

| Borne | Valeur | Où | Source |
|---|---|---|---|
| Texte ou consigne | 500 000 caractères | démo et sas | `borne_taille_texte_test.dart` (500 000 accepté, 500 001 refusé, message fixe) |
| Texte extrait d'un fichier déposé | 500 000 caractères, et 2 Mio une fois mis en forme pour l'envoi | démo | `ingest_plafond_texte_test.dart` |
| Fichier déposé (base64 compris) | 20 Mio | démo | `server.dart` (`_maxIngestBodyBytes`) |
| Nombres écrits en toutes lettres | budget de travail de 10 millions d'unités, **non réglable** | moteur, donc démo et sas | `LIMITES.md` § 8, « Budget des nombres dictés » ; `refus_budget_dictes_test.dart` |
| PDF | 50 Mo, 200 pages, 30 s, et plafonds de travail par page et par document | `ecluse_ingest` | `LIMITES.md` § 4 |

- Les refus portent un **message fixe** qui dit la borne et quoi faire (couper le
  document entre deux paragraphes, écrire les numéros en chiffres). Ils sont
  journalisés avec un motif, sans valeur (`refus_ingestion_journal_test.dart`).
- Mesure du budget des nombres dictés (PR #1269, textes synthétiques) : 0 refus sur
  les 8 250 textes courts de P2-768 ; les textes construits de 50 pages sont refusés.
  Un seul nom dans un long texte de numéros dictés peut suffire à dépasser le budget
  (`LIMITES.md` § 8).
- **Ce que les bornes ne couvrent pas** : un texte long sans nombre dicté (borné
  seulement par les 500 000 caractères), plusieurs requêtes à la fois, le pire texte
  possible du moteur. La démo ne sert qu'une personne et n'isole pas les requêtes
  (décision 208, D4). À revoir avant tout serveur partagé.
- `LIMITES.md` § 8 dit encore que le message de refus des nombres dictés « n'est pas
  encore affiché » : **c'est en retard**, la démo et le sas le renvoient (413,
  journalisé ; test `refus_budget_dictes_test.dart`).

## 4. Les avertissements de la démo

La page affiche des phrases **fixes**, une par type d'avertissement, jamais la
valeur ni la position. Deux listes fermées, un type inconnu donnant une phrase
générique plutôt que rien :

- **Fichier** (`avertissements_ingestion_test.dart`) : fichier sans texte lu ;
  en-têtes, pieds de page, notes ou commentaires non lus ; images non lues ;
  métadonnées, annotations, champs de formulaire, JavaScript d'un PDF ; pages
  blanches ; « une partie de ce fichier n'a pas été lue ».
- **Moteur** (`avertissements_moteur_test.dart`, P2-822) : secret masqué ; clé de
  contrôle fausse ; nombres dictés abîmés (masqués ou **non masqués, à relire**) ;
  SIRET ou TVA masqué sans libellé ; identifiant suivi d'une date, d'un IBAN ou d'un
  NIR en groupes inhabituels, non masqués ; texte sans majuscule ; jeton de masquage
  déjà présent dans le texte.

Limites : un avertissement signale, il ne corrige pas ; **les avertissements du moteur
ne sont pas comptés dans le rapport DPO** ; la phrase générique ne dit pas ce qui n'a
pas été lu. Les phrases ont été écrites pour un soignant ; **aucune relecture par une
référente RGPD n'est consignée dans le dépôt**.

## 5. Texte dicté (transcription)

Écluse ne reçoit pas d'audio. Un **texte déjà transcrit** est couvert en partie, sans
avertissement pour ce qui n'est pas couvert. Mesure P2-768 (chemin `Ecluse.redact`,
textes **fabriqués** pour imiter une transcription, 120 cas par famille, graine 42) :
NIR dicté 120 sur 120 masqués ; téléphone dicté 26 sur 120 ; date de naissance et
adresse dictées 0 sur 120. Un e-mail dicté est masqué si le point est gardé ou écrit
« point » (120 sur 120), pas s'il est perdu (0 sur 120). Aucune vraie transcription n'a
été essayée. Détail : `LIMITES.md`, « Texte dicté ».

## 6. Ce que le DPO vérifie à l'installation

Liste de contrôle, dans l'ordre. Chaque ligne se constate au lancement ou dans la page.

1. **Qui active les formats en option.** La ligne « formats lus » affichée au
   démarrage ne doit citer que ce que l'installateur a voulu (Word et LibreOffice
   pour la démo). Le sélecteur de fichiers de la page affiche les mêmes extensions.
2. **Quel modèle reçoit le texte.** Local (sur le poste) ou distant : un modèle distant
   reçoit le texte masqué. Ne pas se fier au seul point vert « local ».
3. **Où sont les clés.** Dans l'environnement du poste seulement, jamais dans un
   fichier du dépôt, une page, un export ou un journal.
4. **Le mode « répétition » est éteint** pour un usage réel : la ligne « mode LLM »
   doit dire « réel », pas « RÉPÉTITION (simulé) ». En répétition, la réponse n'est
   pas une IA.
5. **La référence est chargée** (prénoms INSEE, maladies rares, rapport de risque) :
   la ligne « référence chargée » doit dire « oui ». Sinon le démarrage affiche
   « ATTENTION » et plusieurs détections sont désactivées.
6. **Un utilisateur par poste.** Pas d'authentification : ne pas installer sur un poste
   ou un bureau à distance partagé (`LIMITES.md` § 6).
7. **Les bornes sont connues des utilisateurs** : la page affiche la borne de 500 000
   caractères et le refus des textes à trop de nombres dictés.
8. **Le journal.** Il est en mémoire, perdu à l'arrêt, sans valeur ni nom de fichier ;
   ce n'est pas une signature (une troncature en fin de journal n'est pas détectée).
   Le rapport DPO ne compte les refus que s'ils ont été journalisés : « 0 » ne veut pas
   dire « rien refusé ». Ses quantités sont des appels et des détections, pas des
   personnes (`LIMITES.md` § 8, « Rapport d'activité pour le DPO »).
9. **Ce que le projet ne fournit pas** : ni registre, ni attestation, ni analyse
   d'impact. L'export AIPD est de la matière première à relire. Le dépôt n'a jamais
   été éprouvé sur vos documents.

## 7. Ce qui n'est pas vérifié

- Aucun document réel n'a servi : le projet n'utilise que des données synthétiques.
- Aucun classeur Excel, aucune vraie transcription, aucune restauration avec un vrai
  modèle n'ont été mesurés.
- Cette page n'a pas été relue par un référent RGPD.
- Les chiffres changent à chaque fusion : ceux de cette page datent du 20 décembre 2026.
