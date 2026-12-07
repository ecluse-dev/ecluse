import 'dart:typed_data';

import 'package:ecluse_core/ecluse_core.dart';

import 'adresse_detector.dart';
import 'communes_grandes.dart';
import 'date_naissance_detector.dart';
import 'email_detector.dart';
import 'identifiant_detector.dart';
import 'minuscules_recapitalise_detector.dart';
import 'telephone_detector.dart';
import 'etablissement_detector.dart';
import 'etablissement_keywords.dart';
import 'homonymes_patronymes.dart';
import 'french_first_names.dart';
import 'initiale_libelle_detector.dart';
import 'mots_neutres.dart';
import 'nom_minuscules_detector.dart';
import 'prenom_insee_detector.dart';
import 'tableau_csv.dart';
import 'verbes_conjugues.dart';

/// Détecteur heuristique de noms de personnes — **v0 de démonstration**.
///
/// Contrairement aux détecteurs d'`ecluse_core`, il n'y a ici aucune clé
/// de contrôle possible : un nom propre n'a pas de structure vérifiable.
/// Ce détecteur combine deux indices :
///
/// 1. Une **civilité** (`M.`, `Mme`, `Mademoiselle`, `Monsieur`, `Madame`,
///    `Dr`, `Docteur`, `Pr`, `Professeur`, `Me`) suivie d'un prénom puis
///    d'un patronyme de 1 à 2 mots (particules `de`, `du`, `des`, `le`,
///    `la`, `van`, `von` admises devant un mot en casse de titre) →
///    confiance haute (0.9) : l'indice
///    est fort et rarement un faux positif.
/// 2. Un **prénom français connu** (voir [frenchFirstNames]) adjacent à un
///    mot capitalisé (nom de famille supposé) → confiance moyenne (0.6).
///    Règle **bidirectionnelle** : le mot capitalisé peut précéder le
///    prénom (ordre « Nom Prénom », ex. « Dubreuil Thomas », ou convention
///    administrative tout-majuscules « DANNER Laurent ») ou le suivre
///    (ordre « Prénom Nom », ex. « Sophie Lambert »), sans condition de
///    casse dans un sens comme dans l'autre. Un prénom **composé** avec
///    tiret (« Jean-Marc », « Anne-Sophie ») est reconnu dès qu'un de ses
///    segments est un prénom connu — le motif capitalisé gourmand avale
///    déjà le tiret comme un seul jeton, donc le comparer tel quel au
///    gazetteer échouerait toujours. Un prénom peut aussi être un nom
///    commun capitalisé par erreur, ou le mot adjacent n'être pas un nom de
///    famille : d'où la confiance moyenne plutôt que haute. Limite connue
///    de cette symétrie : un mot capitalisé par simple position de début
///    de phrase (salutation, connecteur) et adjacent à un prénom connu peut
///    être capturé à tort — voir `LIMITES.md`.
/// 3. Un **prénom français connu** utilisé seul, sans nom de famille qui
///    suit (ex. « Sophie rappelle que… » dans un compte rendu où l'on
///    ne mentionne plus qu'un prénom une fois la personne présentée) →
///    confiance plus faible (0.5), mais détecté quand même : dans cette
///    version, on ne filtre jamais par confiance (voir `Ecluse.redact`),
///    donc un prénom isolé est masqué plutôt que de fuiter.
///
/// Un mot capitalisé isolé, sans civilité ni prénom reconnu (ex. début de
/// phrase), n'est **jamais** masqué : ce serait trop de faux positifs pour
/// une démonstration crédible.
///
/// **Deuxième passe — mentions partielles rattrapées via un patronyme déjà
/// établi.** Une fois les mentions ci-dessus détectées avec certitude, leur
/// patronyme est extrait (voir [_extractSurname]) et recherché ailleurs
/// dans le **même document** — jamais dans une liste externe. Couvre :
/// nom de famille seul après une mention complète (« Dr Costa » après
/// « Dr Nadia Costa »), initiale + nom (« S. Reynaud » — seul le patronyme
/// est masqué, l'initiale reste visible comme une civilité), et patronyme
/// suivi d'un prénom non reconnu par le gazetteer (« Morel Hélène » après
/// « MOREL Antoine » — jeton **différent**, décidé par [Ecluse.redact] sur
/// la base du prénom distinct, pas par ce détecteur). Confiance 0.6, comme
/// l'appariement bidirectionnel dont cette passe réutilise la logique de
/// mot adjacent. Un patronyme qui coïncide avec un sigle exclu (voir
/// [_excludedAcronyms]) n'est jamais retenu pour cette recherche.
///
/// Sera remplacé en phase 2 par un modèle NER local (voir ROADMAP.md).
final class NameDetector implements EntityDetector {
  /// [knownSurnames] : patronymes (minuscules) établis **ailleurs** que dans le
  /// texte analysé, par exemple dans les documents précédents d'un dossier
  /// (P2-14). Ils amorcent la deuxième passe comme un patronyme extrait du
  /// texte : jamais de liste externe ni d'apprentissage, seulement ce que
  /// l'appelant a déjà établi par une mention certaine. Un mot courant égal à
  /// un de ces patronymes (« Petit déjeuner » avec un patient nommé Petit) est
  /// masqué : sur-masquage assumé, voir `LIMITES.md` § 5.4.
  const NameDetector({this.knownSurnames = const {}});

  final Set<String> knownSurnames;

  @override
  EntityType get type => EntityType.nom;

  /// Capture prénom + jusqu'à 2 unités de patronyme supplémentaires
  /// (`PATRONYME{1,2}` de la spec adresse multiligne, borne basse ramenée à
  /// 0 pour préserver le comportement existant « civilité + un seul mot »,
  /// ex. `Dr Martin` -> `Martin`, un patronyme seul sans prénom qui suit).
  /// Chaque unité peut être précédée d'une particule en minuscules (`de`,
  /// `du`, `des`, `le`, `la`, `van`, `von`) à condition d'être suivie d'un
  /// mot en casse de titre — sinon la particule n'est jamais absorbée seule.
  ///
  /// Tous les séparateurs sont `[ \t]+` (espace horizontal), jamais `\s+` :
  /// la spec (§ 3) exige que civilité, prénom et patronyme restent sur la
  /// **même ligne**. `\s` matche aussi `\n`/`\r`, ce qui laissait le
  /// patronyme absorber le premier mot capitalisé de la ligne suivante.
  /// Blanc horizontal : espace, tabulation, espace insécable (U+00A0), espace
  /// fine insécable (U+202F). Jamais un saut de ligne.
  static const String _h = r'[ \t\u00A0\u202F]';

  /// Mot de nom propre : majuscule initiale, apostrophes droite et
  /// typographique (« O’Connor »), tirets. La majuscule initiale couvre le
  /// Latin-1 (À-Ö, Ø-Þ : Á, Ñ, Ø, Æ…) et le Latin étendu A (Œ, Ł, Ş, Ž…) ; les
  /// lettres suivantes couvrent aussi le Latin étendu additionnel (vietnamien,
  /// P2-33).
  static const String _cap =
      r"[A-ZÀ-ÖØ-ÞĀĂĄĆĈĊČĎĐĒĔĖĘĚĜĞĠĢĤĦĨĪĬĮİĲĴĶĹĻĽĿŁŃŅŇŊŌŎŐŒŔŖŘŚŜŞŠŢŤŦŨŪŬŮŰŲŴŶŸŹŻŽ][\wÀ-ſḀ-ỿ'’-]*";

  /// Particules d'un nom (« de la Fontaine », « Van Der Berg », « Le Gall »,
  /// « d'Angelo »), en minuscules **ou** capitalisées, chaînables. Une
  /// particule n'est jamais absorbée seule : elle doit précéder un mot en
  /// casse de titre (voir [_unite]).
  static const String _particules =
      '(?:(?:[Dd]e|[Dd]u|[Dd]es|[Ll]e|[Ll]a|[Ll]es|[Vv]an|[Vv]on|[Dd]er|[Dd]en|'
      '[Ee]l|[Aa]l|[Dd]a|[Dd]as|[Dd]o|[Dd]os|[Dd]i|[Dd]el|[Dd]ella|[Bb]en|[Bb]in|'
      "[Bb]int|[Ii]bn|[Tt]er|[Tt]en|[Zz]u|[Aa]f)$_h+|[DdLl]['’])";

  /// Mots qui ouvrent ordinairement une phrase : jamais pris pour un nom quand
  /// ils suivent un saut de ligne (P2-73).
  static const String _debutsDePhrase =
      'Le|La|Les|Un|Une|Des|Du|De|Ce|Cette|Ces|Il|Elle|Ils|Elles|On|Nous|Vous|'
      'Je|Tu|Et|Ou|Mais|Donc|Or|Ni|Car|Si|Que|Qui|Dans|Avec|Pour|Sans|Sur|Sous|'
      'En|Au|Aux|Voir|Merci|Suite|Puis|Ensuite|Aussi|Cependant|Selon';

  /// Séparation entre une civilité (ou une étiquette) et le nom : des blancs, ou
  /// **un seul** saut de ligne (P2-73), jamais une ligne vide, et jamais devant un
  /// mot qui ouvre une phrase. Un texte extrait d'un PDF coupe les lignes
  /// n'importe où.
  static const String _blancOuSaut =
      '(?:$_h+|$_h*\\r?\\n$_h*(?!(?:$_debutsDePhrase)\\b))';

  /// Une unité de nom : particules éventuelles puis mot capitalisé.
  ///
  /// Au plus trois particules d'affilée (P2-79) : la répétition sans borne rendait
  /// les règles qui enchaînent des unités polynomiales (« Van Der » × 80 = 640
  /// octets : 15 s) ; « de la », « van der », « de la » + « Ben » tiennent en trois.
  static const String _unite = '(?:$_particules){0,3}$_cap';

  /// Mots de statut, d'état civil ou de situation familiale qui suivent une
  /// civilité, un mot de parenté ou une étiquette, ou qui valent un prénom une fois
  /// les accents ôtés (« Marié » est « Marie ») : jamais un nom (P2-77).
  static const List<String> _statuts = [
    'décédé', 'décédée', 'décédés', 'âgé', 'âgée', 'âgés', 'seul', 'seule',
    'isolé', 'isolée', 'aidant', 'aidante', 'retraité', 'retraitée',
    'autonome', 'hospitalisé', 'hospitalisée', 'bénéficiaire', 'usager',
    'usagère', 'patient', 'patiente', 'résident', 'résidente', 'marié',
    'mariée', 'mariés', 'célibataire', 'divorcé', 'divorcée', 'divorcés',
    'veuf', 'pacsé', 'pacsée', 'concubin', 'concubine', 'séparé', 'séparée',
    'monoparentale', 'recomposée', 'nombreuse', 'accueillante', 'gardienne',
    'aîné', 'aînée', 'cadet', 'cadette', 'généraliste', 'agrégé', 'agrégée',
    'handicapé', 'handicapée', 'dépendant', 'dépendante', 'malade', 'absent',
    'absente', 'hébergé', 'hébergée', //
  ];

  static final Set<String> _statutsSet = _statuts.toSet();

  /// Alternation à première lettre indifférente à la casse, pour un `(?!…)`.
  static final String _statutsAlt = _statuts
      .map((w) => '[${w[0].toUpperCase()}${w[0]}]${w.substring(1)}')
      .join('|');

  static bool _estStatut(String mot) => _statutsSet.contains(mot.toLowerCase());

  /// Jours, mois, adverbes de temps et formules de politesse : jamais
  /// absorbés comme patronyme voisin d'un prénom (« Lundi Marie viendra »).
  static const Set<String> _motsVoisinsNeutres = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
    'septembre', 'octobre', 'novembre', 'décembre', 'hier', 'demain',
    "aujourd'hui", 'ensuite', 'puis', 'enfin', 'merci', 'bonjour', 'bonsoir',
    'salut', 'cordialement', 'matin', 'soir', 'après-midi', //
  };

  /// Un toponyme « Saint-… » (« Saint-Denis », « Seine-Saint-Denis ») n'est pas un
  /// prénom.
  /// « SAINT M HERVE » : le « M » isolé derrière un mot Saint est le début de
  /// la commune « Saint-M'Hervé » (apostrophe perdue), pas un nom ni une
  /// civilité devant le prénom connu qui suit (P2-208). Seul « M » est traité :
  /// c'est la seule commune de cette forme dans le référentiel.
  static final RegExp _saintDevantM = RegExp(
    '(?:Saint|SAINT|Sainte|SAINTE|St|ST|Ste|STE)[ \\t\u00A0\u202F-]+\$',
  );

  static bool _mApresSaint(String text, _WordSpan mot) {
    if (text.substring(mot.start, mot.end) != 'M') return false;
    final debut = mot.start > 12 ? mot.start - 12 : 0;
    return _saintDevantM.hasMatch(text.substring(debut, mot.start));
  }

  static bool _estToponymeSaint(String mot) =>
      RegExp(r'^Sainte?s?-').hasMatch(mot) || mot.contains('-Saint-');

  /// Éponyme médical : le mot suit « maladie de », « syndrome de », « score de »…
  static final RegExp _devantEponyme = RegExp(
    r'(?:[Ss]yndrome|[Mm]aladie|[Mm]al|[Tt]roubles?|[ÉéEe]chelle|[Tt]est|'
    r'[Ss]core|[Ll]oi|[Cc]lassification|[Ii]ndice|[Ss]ignes?)'
    "[ \\t]+(?:de[ \\t]+(?:la[ \\t]+)?|d['\u2019])\$",
  );

  static bool _precedeParEponyme(String text, int debut) {
    final fenetre = text.substring(debut > 40 ? debut - 40 : 0, debut);
    return _devantEponyme.hasMatch(fenetre);
  }

  /// Une ou plusieurs initiales de prénom avant un patronyme (P2-75) : « A. »,
  /// « J.-P. », « A. B. ». Après une civilité, elles font partie du nom : sans
  /// elles, « Dr A. Faure » masquait l'initiale et laissait « Faure ».
  static const String _initiales = '[A-ZÀ-Þ]\\.(?:-?[A-ZÀ-Þ]\\.)*$_h+';

  static final RegExp _civility = RegExp(
    r'\b(?:M\.|Mrs\.?|Mr\.?|Ms\.?|Mme\.?|Mlle\.?|Mademoiselle|Monsieur|Madame|Mgr|'
    r'[Aa]bbé|Dre\.?|Dr\.?|Docteure|Docteur|Pr\.?|Professeure|Professeur|Maître|'
    r'Maitre|Me|'
    // P2-69 : formes abrégées et en majuscules, minuscules du dialogue.
    r'Mdme\.?|Melle\.?|MME|MLLE|MR|MONSIEUR|MADAME|MADEMOISELLE|DOCTEUR|PROFESSEUR|'
    r'[mM]onsieur|[mM]adame|[mM]ademoiselle|docteur|docteure|doctoresse|'
    r'professeur|professeure)'
    '$_blancOuSaut'
    // Une fonction (« Madame la Directrice ») ou un statut (« Mme Décédée ») n'est
    // pas un nom (P2-77) ; « de la Fontaine » reste un nom.
    '(?!(?:le|la|les)[ \\t]|(?:$_statutsAlt)(?![\\wÀ-ÿ]))'
    '((?:$_initiales){0,3}$_unite'
    '(?:$_h+'
    // Un mot-clé d'établissement n'est jamais un patronyme (voir
    // `etablissementKeywords`).
    '(?!(?:${etablissementKeywords.join('|')})\\b)'
    '$_unite){0,2})',
  );

  /// Patronyme derrière une étiquette de champ (P2-36). Les étiquettes précises
  /// (« Nom de naissance », « Nom d'usage », « Nom de famille », « Nom
  /// patronymique », « Nom marital ») désignent toujours une personne. « Nom »
  /// seul est ambigu (« Nom : Aspirine ») : il n'est retenu que si « Prénom »
  /// suit sur la même ligne ou la suivante, signe d'une fiche d'identité.
  /// Qualifications d'une personne derrière « Nom » (P2-41) : « Nom du patient »,
  /// « Nom de l'assurée »… Chaque forme existe en minuscules et en majuscules.
  static final String _nomQualifie = [
    'du$_h+(?:patient|bénéficiaire|demandeur|salarié|résident)',
    'de$_h+la$_h+patiente',
    "de$_h+l['\u2019](?:assuré|assurée|employé|employée)",
  ].map((f) => '(?:$f|${f.toUpperCase()})').join('|');

  /// Séparateur entre une étiquette et sa valeur : `:`, U+001F (cellules d'un
  /// tableau HTML, P2-63) ou une vraie tabulation (cellules d'un tableau Word ou
  /// ODT, P2-65). Des espaces seuls ne suffisent jamais.
  static const String _separateurEtiquette =
      '(?:$_h*[:\u001F](?:$_h*\\r?\\n$_h*(?!(?:$_debutsDePhrase)\\b)|$_h*)|'
      '[ \\t\u00A0\u202F]*\\t$_h*)';

  /// Civilités au pluriel (P2-69) : « Mmes Quenelle et Dupont », « MM. Quenelle et
  /// Dupont », « Mesdames… », « Messieurs… ». Une personne par nom : chaque unité
  /// est une entité séparée, jamais un seul jeton pour deux personnes.
  static final RegExp _civilitePlurielle = RegExp(
    r'(?<![\wÀ-ÿ])(?:Mmes|Mlles|MM\.|Mesdames|Messieurs)'
    '$_h+'
    '($_unite(?:(?:$_h*,$_h*|$_h+(?:et|ou)$_h+)$_unite){0,3})',
  );

  /// Mots de parenté et de religion qui annoncent un nom (P2-69) : « la famille
  /// Quenelle », « les époux Quenelle », « Sœur Marie-Pierre Quenelle », « Père
  /// Quenelle ». Un mot-clé d'établissement n'est jamais un patronyme.
  static final RegExp _cueParente = RegExp(
    r'(?<![\wÀ-ÿ])(?:[Ff]amille|[EeÉé]poux|[Cc]onsorts|[SsŒœ]œur|[Ss]oeur|'
    r'[Ff]rère|Père)'
    '$_h+'
    '(?!(?:${etablissementKeywords.join('|')})\\b)'
    '(?!(?:$_statutsAlt)(?![\\wÀ-ÿ]))'
    '($_cap(?:$_h+$_unite)?)',
  );

  /// Étiquette et valeur séparées par une tabulation (cellules d'un tableau Word
  /// ou ODT) : seulement si la ligne n'a que ces deux champs. Dans une rangée
  /// d'en-tête (« Nom⇥Prénom⇥Service »), « Prénom⇥Service » n'est pas une
  /// étiquette suivie de sa valeur. Lignes bornées à 300 caractères de part et
  /// d'autre : une ligne plus longue n'est pas un tableau de deux champs.
  static bool _deuxChamps(String text, int debut, int fin) {
    final min = debut > 300 ? debut - 300 : 0;
    final avant = text.substring(min, debut);
    final nl = avant.lastIndexOf('\n');
    if (nl == -1 && min > 0) return false;
    final max = fin + 300 < text.length ? fin + 300 : text.length;
    final apres = text.substring(fin, max);
    var nl2 = apres.indexOf('\n');
    if (nl2 == -1 && max < text.length) return false;
    if (nl2 == -1) nl2 = apres.length;
    // Une seule tabulation sur la ligne, celle du séparateur : la valeur ne
    // chevauche pas une autre cellule.
    return '\t'.allMatches(text.substring(debut, fin)).length == 1 &&
        !avant.substring(nl + 1).contains('\t') &&
        !apres.substring(0, nl2).contains('\t');
  }

  static final RegExp _champNom = RegExp(
    r'\b(?:Nom|NOM)(?:'
    '$_h+(de$_h+naissance|d[\u0027\u2019]usage|de$_h+famille|patronymique|'
    'marital|$_nomQualifie))?'
    '$_separateurEtiquette'
    '$_valeurVide'
    '(?!(?:Pr[ée]noms?|PR[ÉE]NOMS?|Nom|NOM)\\b)'
    '($_unite(?:$_h+(?!(?:Pr[ée]noms?|PR[ÉE]NOMS?)\\b)$_unite)?)',
  );

  /// Mois et jours : jamais un nom de naissance (« née Lundi »), sous leurs trois
  /// écritures (minuscules, initiale, majuscules).
  static final String _moisEtJours = [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
    'septembre', 'octobre', 'novembre', 'décembre', 'lundi', 'mardi',
    'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
  ]
      .map(
          (w) => '$w|${w[0].toUpperCase()}${w.substring(1)}|${w.toUpperCase()}')
      .join('|');

  /// Nom de naissance ou d'épouse (P2-45) : « née Dupont », « épouse Dupont »,
  /// « ép. », « veuve », « divorcée », « nom de jeune fille (:) Dupont ». Le
  /// marqueur peut ouvrir une phrase et le nom doit commencer par une majuscule : « née le », « née à Lyon » ne sont pas touchés.
  static final RegExp _nomDeNaissance = RegExp(
    r'(?<![\wÀ-ÿ])(?:[Nn]ée|[ÉéEe]pouse|[ÉéEe]p\.|[Vv]euve|[Dd]ivorcée|'
    '[Nn]om$_h+de$_h+jeune$_h+fille)'
    '(?:$_h*:)?$_blancOuSaut'
    '(?!(?:$_moisEtJours)\\b)'
    '($_unite(?:$_h+$_unite)?)',
  );

  /// Prénom(s) derrière l'étiquette « Prénom » (P2-40) : toujours une personne
  /// (« Prénom usuel », « Prénom de naissance »…), de 1 à 3 mots, sans jamais
  /// absorber l'étiquette suivante (« Nom », « Prénom »). « Prénom du chat : »
  /// n'est pas reconnu : seules les qualifications d'état civil le sont.
  static final RegExp _champPrenom = RegExp(
    r'\b(?:Pr[ée]noms?|PR[ÉE]NOMS?)(?:'
    '$_h+(?:usuels?|de$_h+naissance|d[\u0027\u2019]usage|[àa]$_h+l[\u0027\u2019]'
    r'[ée]tat$_h+civil))?'
    '$_separateurEtiquette'
    '$_valeurVide'
    '(?!(?:Nom|NOM|Pr[ée]noms?|PR[ÉE]NOMS?)\\b)'
    '($_unite(?:$_h+(?!(?:Nom|NOM|Pr[ée]noms?|PR[ÉE]NOMS?)\\b)$_unite){0,2})',
  );

  /// Nom d'un correspondant dans un en-tête de courriel (P2-53), prénom connu
  /// ou non du gazetteer. Deux structures : une étiquette d'en-tête en début de
  /// ligne (« De : », « From: », « À : », « Cc : »…, éventuellement citée par
  /// `>`) suivie du nom puis de `<adresse`, avec « Nom, Prénom » et guillemets
  /// tolérés ; ou un nom devant `<adresse>` suivi de « a écrit » / « wrote ».
  /// Un mot-clé d'établissement n'est jamais un patronyme.
  static final String _nomMail = '(?!(?:${etablissementKeywords.join('|')})\\b)'
      '($_unite(?:,?$_h+$_unite){0,2})';

  static final RegExp _enteteMail = RegExp(
    '^[ \\t>]*(?:De|DE|From|FROM|[ÀA]|To|TO|Cc|CC|Cci|Bcc|BCC|Exp[ée]diteur|'
    'Destinataire|Reply-To)$_h*:$_h*["\u0027\u201C]?$_nomMail["\u0027\u201D]?$_h*<',
    multiLine: true,
  );

  static final RegExp _aEcrit = RegExp(
    // Début de mot strict (tiret et apostrophe compris) : sinon le motif
    // repart de chaque segment d'un mot composé très long, en temps cubique.
    "(?<![\\wÀ-ÿ'’-])($_unite(?:$_h+$_unite){0,2})$_h*<[^<>\\s]+@[^<>\\s]+>:?$_h*"
    r'(?:a[ \t]+[ée]crit|wrote|ha[ \t]+scritto|schrieb)',
  );

  /// Formules de clôture d'un courrier (P2-54). Le nom de signature est la
  /// ligne qui suit : la structure, non le prénom, désigne la personne.
  static const List<String> _formulesCloture = [
    'cordialement', 'bien cordialement', 'très cordialement',
    'cordialement vôtre', 'bien à vous', 'bien à toi', 'bonne journée',
    'bonne soirée', 'bonne continuation', 'respectueusement',
    'respectueuses salutations', 'salutations distinguées',
    'sincères salutations', 'amicalement', 'bien amicalement', 'cdt',
    'best regards', 'kind regards', 'regards', 'sincerely', //
  ];

  /// Début de ligne de signature qui désigne une structure, non une personne.
  static const List<String> _motsStructure = [
    'Service', 'SERVICE', 'Pôle', 'Direction', 'DIRECTION', 'Équipe',
    'Équipes', 'Secrétariat', 'Cabinet', 'Unité', 'Département', 'Association',
    'Société', 'Mairie', 'Pour', 'POUR', 'Mon', 'Ma', //
  ];

  /// Nom seul sur la ligne qui suit une formule de clôture (1 à 3 mots en
  /// majuscule initiale, jamais un article élidé ni un mot-clé
  /// d'établissement), une ligne vide tolérée entre les deux.
  static final RegExp _signature = RegExp(
    '^[ \\t>]*(?:${_formulesCloture.map((f) => '[${f[0].toUpperCase()}${f[0]}]${f.substring(1)}').join('|')})'
    '$_h*[,.!]?$_h*\\r?\\n(?:$_h*\\r?\\n)?$_h*'
    "(?![Ll]['\u2019])"
    '(?!(?:${[...etablissementKeywords, ..._motsStructure].join('|')})\\b)'
    // Initiale(s) devant le nom (« N. Haddad ») ou derrière (« Haddad N. ») : P2-81.
    '((?:$_initiales){0,2}$_unite(?:$_h+$_unite){0,2}'
    '|$_unite$_h+[A-ZÀ-Þ]\\.)$_h*\\r?\$',
    multiLine: true,
  );

  /// Nom de naissance entre parenthèses, précédé de « ex- » (P2-81) :
  /// « Mme Roux (ex-Garnier) ». Seulement entre parenthèses : « ex-patient »,
  /// « ex-fumeur » et « l'ex-Yougoslavie » ne sont pas des noms.
  static final RegExp _exNomNaissance = RegExp(
    '\\([Ee]x-($_unite)\\)',
  );

  /// Étiquettes de rôle qui désignent sans ambiguïté une personne (P2-55). Les
  /// étiquettes qui précèdent aussi des organismes (« Contact », « Tuteur »,
  /// « Représentant légal », « Destinataire ») en sont volontairement absentes.
  static const String _etiquettesRole =
      r'(?:[Pp]atient(?:e|\(e\))?|PATIENT(?:E)?|[Rr]ésident(?:e|\(e\))?|RÉSIDENT(?:E)?|'
      r'[Bb]énéficiaire|BÉNÉFICIAIRE|[Uu]sager|[Uu]sagère|USAGER|'
      r'[Pp]ersonne[ \t]+accompagnée|[Pp]ersonne[ \t]+de[ \t]+confiance|'
      r'[Pp]ersonne[ \t]+à[ \t]+prévenir|[Mm]édecin[ \t]+traitant)';

  /// Valeurs qui ne sont pas un nom (états, structures) en tête de valeur.
  static const List<String> _nonNoms = [
    'Non', 'NON', 'Oui', 'OUI', 'Aucun', 'Aucune', 'AUCUN', 'AUCUNE', 'Sans',
    'SANS', 'Pas', 'PAS', 'Inconnu', 'Inconnue', 'INCONNU', 'INCONNUE', 'Voir',
    'VOIR', 'Cabinet', 'Association', 'Service', 'Pôle', 'Direction', 'Unité',
    'Département', 'Société', 'Mairie', 'Équipe', //
  ];

  static final RegExp _etiquetteRole = RegExp(
    '(?<![\\wÀ-ÿ])$_etiquettesRole$_separateurEtiquette'
    "(?![DdLl]['\u2019])"
    '(?!(?:${[...etablissementKeywords, ..._nonNoms].join('|')})\\b)'
    '($_unite$_h+$_unite(?:$_h+$_unite)?)',
  );

  /// Clés de données explicites qui désignent une personne (P2-61), en
  /// snake_case, kebab-case ou camelCase : `nom_patient`, `nom_famille`,
  /// `nom_naissance`, `nom_usage`, `lastname`, `family_name`, `surname`,
  /// `firstname`, `given_name`, `prenom(s)`. La clé nue « nom » est exclue : elle
  /// désigne aussi un fichier, un projet, un médicament (arbitrage du 27 octobre).
  static const String _cleNom = '(?:nom[_-]?(?:de[_-]?|d[_-]?)?'
      '(?:patient|patiente|famille|naissance|usage|jeune[_-]?fille)'
      '|(?:last|family|sur)[_-]?name|first[_-]?name|given[_-]?name'
      '|pr[ée]noms?)';

  /// Valeurs qui ne sont pas un nom : absence de valeur ou booléen.
  static final String _valeurVide = '(?!(?:${[
    'null', 'none', 'nan', 'undefined', 'unknown', 'inconnue?', 'vide', //
    'true', 'false', 'oui', 'non', 'n/?a', 'nc', 'nr', //
    // Valeurs « vides » d'un formulaire (P2-84) : liste fermée, mot entier.
    'néant', 'sans', 'idem', 'identique', 'anonyme', 'anonymis[ée]e?', //
    'confidentiel(?:le)?', 'exemple', 'test', //
  ].map((m) => '[${m[0].toUpperCase()}${m[0]}]${m.substring(1)}|${m.toUpperCase()}').join('|')}'
      '|[AÀ]$_h+compl[ée]ter)(?![A-Za-zÀ-ÿ0-9_]))';

  static const String _motLax = "[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ'’.-]*";

  /// Valeur d'une clé en JSON, XML ou paramètre (`"cle": "v"`, `<cle>v</cle>`,
  /// `cle=v`) : 1 à 4 mots, casse libre, la clé étant l'indice.
  static final RegExp _cleDonneeLax = RegExp(
    '(?:["\u0027]$_cleNom["\u0027]$_h*:$_h*["\u0027]?'
    '|<$_cleNom(?:$_h[^>\\n]{0,200})?>$_h*'
    '|(?<![\\w"\u0027.-])$_cleNom$_h*=$_h*["\u0027]?)'
    '$_valeurVide($_motLax(?:$_h+$_motLax){0,3})(?![A-Za-zÀ-ÿ0-9_])',
    caseSensitive: false,
  );

  /// Même clé, sensible à la casse du mot de valeur : seule la première lettre de
  /// chaque mot de la clé varie (`nom_patient`, `Nom_patient`, `lastName`).
  static const String _cleNomCs = '(?:[Nn]om[_-]?(?:[Dd]e[_-]?|[Dd][_-]?)?'
      '(?:[Pp]atiente?|[Ff]amille|[Nn]aissance|[Uu]sage|[Jj]eune[_-]?[Ff]ille)'
      '|(?:[Ll]ast|[Ff]amily|[Ss]ur)[_-]?[Nn]ame|[Ff]irst[_-]?[Nn]ame'
      '|[Gg]iven[_-]?[Nn]ame|[Pp]r[ée]noms?)';

  /// Forme `cle: Valeur` (YAML, texte brut) : valeur en majuscule initiale,
  /// 1 à 3 unités, pour ne pas absorber la fin d'une phrase.
  static final RegExp _cleDonneePlain = RegExp(
    '(?<![\\w"\u0027.-])$_cleNomCs$_h*:$_h*$_valeurVide'
    '($_unite(?:$_h+$_unite){0,2})',
  );

  static final RegExp _prenomChamp = RegExp(r'\b(?:Pr[ée]nom|PR[ÉE]NOM)\b');

  /// Fenêtre de recherche de « Prénom » après un « Nom : » seul : fin de la
  /// ligne suivante, bornée. Un contrôle en code sur une fenêtre bornée plutôt
  /// qu'une anticipation dans l'expression : deux `[^\n]*` imbriqués y étaient
  /// cubiques sur une longue ligne de « Nom » répétés (1000 répétitions : 40 s).
  static const int _fenetrePrenom = 300;

  static bool _fichePrenomSuit(String text, int from) {
    // Fenêtre bornée d'abord (P2-50) : chercher le saut de ligne dans tout le
    // reste du texte parcourait un texte sans saut de ligne en entier à chaque
    // occurrence (1 Mo de « Nom : » : 43 s).
    final fin = from + _fenetrePrenom < text.length
        ? from + _fenetrePrenom
        : text.length;
    final fenetre = text.substring(from, fin);
    // Trois lignes : « Nom : » puis sa valeur sur la ligne suivante, puis
    // « Prénom : » (P2-73).
    var coupe = fenetre.indexOf('\n');
    for (var i = 0; i < 2 && coupe != -1; i++) {
      coupe = fenetre.indexOf('\n', coupe + 1);
    }
    return _prenomChamp
        .hasMatch(coupe == -1 ? fenetre : fenetre.substring(0, coupe));
  }

  /// « Prénom » dans la ligne courante ou la précédente, avant [to], dans la
  /// même fenêtre bornée (fiche dont le prénom précède le nom).
  static bool _fichePrenomPrecede(String text, int to) {
    if (to <= 0) return false;
    // Fenêtre bornée d'abord : remonter jusqu'au début de ligne serait
    // quadratique sur une longue ligne de « Nom » répétés.
    final fenetre =
        text.substring(to < _fenetrePrenom ? 0 : to - _fenetrePrenom, to);
    var debut = fenetre.lastIndexOf('\n');
    for (var i = 0; i < 2 && debut > 0; i++) {
      debut = fenetre.lastIndexOf('\n', debut - 1);
    }
    return _prenomChamp.hasMatch(fenetre.substring(debut < 0 ? 0 : debut));
  }

  /// Patronyme seul derrière une tournure qui désigne une personne (P2-220) :
  /// « le dossier de X », « à la demande de X », « l'entretien avec X ». Sans
  /// civilité ni prénom connu, ces noms restaient en clair tant qu'une pièce
  /// précédente ne les avait pas établis (mesure P2-218 : 112 sur 116 manqués
  /// document par document). La tournure est l'indice ; le mot doit commencer
  /// par une majuscule (« dossier de presse », « de la Mairie » ne sont pas
  /// lus) et passer [_motDeContexteEstUnNom]. Après la tournure, un couple de
  /// deux mots capitalisés est un nom complet (« dossier de Zorglub Quenelle »).
  static final RegExp _contexteAvant = RegExp(
    '(?<![\\wÀ-ÿ-])'
    '(?:[Dd]ossier$_h+de|[Àà]$_h+la$_h+demande$_h+de|[Ee]ntretien$_h+avec)$_h+'
    '(?=[A-ZÀ-ÖØ-Þ])($_unite(?:$_h+$_unite)?)',
  );

  /// Organismes nationaux et services publics ou associatifs courants dans le
  /// soin et le social (P2-229) : « le dossier de France Travail », « à la
  /// demande de Emmaüs », « Assurance Maladie a confirmé » désignent une
  /// structure, pas une personne. Depuis P2-220 ils étaient lus comme un
  /// patronyme (témoin de P2-226 : 83 phrases sur 96).
  ///
  /// Liste fermée écrite par le projet d'après le secteur, **pas** à partir du
  /// témoin de P2-226, sans donnée externe. Les marques commerciales (énergie,
  /// transport, numérique) n'en font pas partie : certaines sont aussi des
  /// noms de commune ou de famille, et dans le doute on masque. Aucun mot
  /// d'une entrée n'est un patronyme courant seul. Les sigles d'organismes sont
  /// dans [_siglesOrganismes], comparés en capitales seulement.
  static const List<String> _organismes = [
    'France Travail',
    'Pôle emploi',
    'Assurance Maladie',
    'Sécurité sociale',
    'Croix-Rouge',
    'Emmaüs',
    'Secours populaire',
    'Secours catholique',
    'Mutualité française',
    'Restos du Cœur',
    'Banque alimentaire',
    'Protection judiciaire de la jeunesse',
    'Aide sociale à l\'enfance',
    'Protection maternelle et infantile',
    'Maison départementale',
    'Conseil départemental',
    'Agence régionale de santé',
    'Éducation nationale',
    'Médecine du travail',
    'Mission locale',
    'Cap emploi',
    'Samu social',
    'Petits Frères des Pauvres',
    'Fondation Abbé Pierre',
    'Armée du Salut',
    'Ordre des médecins',
    'Haute Autorité de santé',
    'Défenseur des droits',
    'Ameli',
    'Service de santé au travail',
    'Pôle santé',
    'Centre communal d\'action sociale',
  ];

  /// Sigles d'organismes sociaux et sanitaires, en capitales seulement
  /// (« Ars » ou « Caf » restent des mots ordinaires). Ceux déjà couverts par
  /// [_isExcludedAcronym] (« MDPH », « CCAS », « UDAF »…) n'y figurent pas.
  static const Set<String> _siglesOrganismes = {
    'CAF',
    'CPAM',
    'CNAM',
    'CNAV',
    'CRAM',
    'MSA',
    'URSSAF',
    'ARS',
    'DDETS',
    'DREETS',
    'DDCS',
    'OFII',
    'ASE',
    'PJJ',
    'PMI',
    'CMP',
    'CMPP',
    'CAMSP',
  };

  /// [_organismes] en un motif : mots séparés par des espaces horizontales,
  /// casse ignorée, borné par un caractère non lettre.
  static final RegExp _organismesRe = RegExp(
    '(?:${_organismes.map((o) => RegExp.escape(o).replaceAll(' ', '$_h+')).join('|')})'
    '(?![\\wÀ-ÿ])',
    caseSensitive: false,
  );

  /// Vrai si un organisme de la liste commence en [debut] et couvre au moins
  /// jusqu'à [fin] : « Sécurité sociale » (candidat « Sécurité ») est écarté,
  /// « Emmaüs Quenelle » ne l'est pas, le nom qui suit doit rester masqué.
  static bool _estOrganisme(String text, int debut, int fin) {
    if (_siglesOrganismes.contains(text.substring(debut, fin))) return true;
    final m = _organismesRe.matchAsPrefix(text, debut);
    return m != null && m.end >= fin;
  }

  /// Début de « à la demande de », pour [_motDeContexteEstUnNom] (P2-228).
  static final RegExp _demandeDe = RegExp('^[Àà]$_h+la$_h+demande$_h+de');

  /// Patronyme seul sujet de « a confirmé » (P2-220). Un seul mot : devant un
  /// verbe, un mot capitalisé précédé d'un autre mot capitalisé est trop souvent
  /// une structure (« Service Qualité a confirmé »).
  static final RegExp _contexteApres = RegExp(
    "(?<![\\wÀ-ÿ'’-])($_unite)$_h+a$_h+confirm[ée](?![\\wÀ-ÿ])",
  );

  /// Mots que ces tournures n'introduisent jamais comme nom de personne :
  /// pronoms, quantificateurs et débuts de phrase (P2-220).
  static const Set<String> _motsDeContexteNonNoms = {
    'tous', 'toutes', 'tout', 'toute', 'chacun', 'chacune', 'nous', 'vous',
    'eux', 'lui', 'elle', 'elles', 'ils', 'il', 'on', 'je', 'tu', 'ceci',
    'cela', 'ça', 'personne', 'quelqu', 'aucun', 'aucune', 'autre', 'autres',
    'plusieurs', 'certains', 'certaines', //
  };

  /// Mots de rôle et de parenté (P2-227) : une tournure de personne les
  /// introduit sans nommer personne (« Madame a confirmé », « l'entretien avec
  /// Mère », « le dossier de Tuteur »). Depuis P2-220 ils étaient lus comme un
  /// patronyme et masqués (témoin de P2-226 : 96 phrases sur 96).
  ///
  /// Liste fermée écrite par le projet d'après la langue, **pas** à partir du
  /// témoin de P2-226 : civilités et leurs abréviations, parenté (y compris
  /// les formes familières et par alliance), fonctions soignantes, sociales et
  /// de protection juridique courantes dans le soin et le médico-social. Les
  /// métiers à terminaison savante sont reconnus par [_suffixesDeMetier] plutôt
  /// qu'énumérés : deux mots de rôle du témoin (« Psychologue »,
  /// « Ergothérapeute ») ne sont pas dans la liste et mesurent cette
  /// généralisation ; les 22 autres y sont. Aucun mot du témoin n'échappe à la
  /// fois à la liste et aux terminaisons : un rôle hors des deux (« Aidant »,
  /// « Veuve », « Concierge ») reste masqué, voir `LIMITES.md`. Formes sans accent et en minuscules ; la comparaison
  /// ôte les accents (« Soeur », « MERE »).
  ///
  /// Un patronyme identique à un de ces mots n'est plus rattrapé par la
  /// tournure seule (il l'est toujours avec une civilité, un prénom connu ou un
  /// dossier). Pour cette raison, « Parent », « Cousin » et « Neveu », noms de
  /// famille répandus et rarement employés seuls comme rôle, ne sont **pas**
  /// dans la liste : dans le doute, on masque.
  static const Set<String> _motsDeRole = {
    // Civilités et abréviations.
    'madame', 'monsieur', 'mademoiselle', 'mesdames', 'messieurs',
    'mesdemoiselles', 'maitre', 'docteur', 'professeur', 'mme', 'mmes',
    'mlle', 'mlles', 'mr', 'dr', 'pr', 'me', //
    // Parenté et alliance.
    'mere', 'pere', 'frere', 'soeur', 'fils', 'fille', 'filles', 'enfant',
    'enfants', 'parents', 'famille', 'grand-mere', 'grand-pere',
    'grands-parents', 'grand-parent', 'petit-fils', 'petite-fille',
    'petits-enfants', 'oncle', 'tante', 'niece', 'cousine',
    'epoux', 'epouse', 'conjoint', 'conjointe', 'mari', 'femme', 'compagnon',
    'compagne', 'beau-pere', 'belle-mere', 'beau-frere', 'belle-soeur',
    'beau-fils', 'belle-fille', 'gendre', 'maman', 'papa', 'mamie', 'mamy',
    'papi', 'papy', 'proche', 'proches', //
    // Fonctions soignantes, sociales et de protection juridique.
    'medecin', 'medecins', 'infirmier', 'infirmiere', 'infirmiers',
    'infirmieres', 'aide-soignant', 'aide-soignante', 'soignant', 'soignante',
    'soignants', 'auxiliaire', 'kine', 'psychomotricien', 'psychomotricienne',
    'dieteticien', 'dieteticienne', 'pharmacien', 'pharmacienne', 'interne',
    'cadre', 'educateur', 'educatrice', 'educateurs', 'moniteur', 'monitrice',
    'accompagnant', 'accompagnante', 'assistant', 'assistante', 'tuteur',
    'tutrice', 'curateur', 'curatrice', 'mandataire', 'referent', 'referente',
    'coordinateur', 'coordinatrice', 'directeur', 'directrice', 'secretaire',
    'chef', 'cheffe', 'benevole', 'benevoles', 'animateur', 'animatrice',
    'travailleur', 'travailleuse', //
  };

  /// Terminaisons de métiers du soin (« Kinésithérapeute », « Psychologue »,
  /// « Psychiatre », « Orthophoniste », « Podologue », « Pédicure-podologue »)
  /// : aucune n'est une terminaison de patronyme courante en français.
  static final RegExp _suffixesDeMetier =
      RegExp(r'(?:therapeute|logue|iatre|phoniste|pediste)$');

  /// Vrai si [mot] est un mot de rôle ou de parenté (P2-227).
  static bool _estMotDeRole(String mot) {
    final cle = _foldAccents(mot.toLowerCase()).replaceAll('’', "'");
    return _motsDeRole.contains(cle) || _suffixesDeMetier.hasMatch(cle);
  }

  /// Articles capitalisés : au sujet, « La Mairie a confirmé », « Le Service a
  /// confirmé » sont bien plus fréquents que « Le Gall a confirmé ».
  static const Set<String> _articlesCapitalises = {
    'Le', 'La', 'Les', 'Un', 'Une', 'Ce', 'Cette', 'Ces', 'Mon', 'Ma', 'Son',
    'Sa', 'Notre', 'Votre', 'Leur', //
  };

  /// Vrai si [unite] (un ou deux mots, particules comprises) peut être un nom
  /// de personne introduit par une tournure de contexte : aucun de ses mots
  /// n'est un mot neutre, un statut, un sigle exclu, un mot d'établissement ni
  /// un des mots de [_motsDeContexteNonNoms]. Les particules en tête sont
  /// ignorées (« de la Fontaine »).
  ///
  /// [exclureCommunes] : une commune de 100 000 habitants et plus n'est écartée
  /// qu'après « à la demande de » (P2-228, seuil relevé par P2-239). Derrière
  /// « le dossier de », « l'entretien avec » et devant « a confirmé »,
  /// l'exclusion laissait en clair tout patronyme qui est aussi une telle
  /// commune (« Laval », « Thiers », « Gaillard » : 96 mentions sur 96 au témoin
  /// de P2-226, 4 sur 4 des patronymes seuls encore manqués du corpus de
  /// dossiers). Ces trois tournures désignent bien plus souvent une personne
  /// qu'une ville ; « à la demande de » introduit couramment une collectivité
  /// (« à la demande de Paris »).
  ///
  /// Le seuil était de 10 000 habitants : 24 patronymes-communes sur 96 restaient
  /// en clair derrière « à la demande de » (P2-233). À 100 000 habitants la fuite
  /// tombe à 0 ; le prix est qu'une ville de 10 000 à 100 000 habitants y est
  /// masquée comme un nom (« à la demande de Vesoul » : 60 sur 60 au témoin de
  /// P2-238). Coût de lisibilité assumé par le mainteneur (20 novembre) : dans le
  /// doute on masque, un patronyme laissé en clair est une fuite (`LIMITES.md`).
  static bool _motDeContexteEstUnNom(String unite,
      {required bool exclureCommunes}) {
    final mots = unite.split(_ecart);
    var i = 0;
    while (i < mots.length - 1 &&
        RegExp('^(?:$_particules)\$').hasMatch('${mots[i]} ')) {
      i++;
    }
    if (exclureCommunes &&
        (communesGrandes.contains(_cleCommune(unite)) ||
            communesGrandes.contains(_cleCommune(mots.sublist(i).join(' '))))) {
      return false;
    }
    for (final mot in mots.sublist(i)) {
      final bas = mot.toLowerCase();
      if (_isExcludedAcronym(mot) ||
          _estStatut(mot) ||
          estMotNeutre(bas) ||
          _motsDeContexteNonNoms.contains(bas) ||
          _estMotDeRole(mot) ||
          _motsVoisinsNeutres.contains(bas) ||
          _estMotDEtablissement(mot)) {
        return false;
      }
    }
    return true;
  }

  /// Civilité ou mot de parenté, puis un mot écrit avec une majuscule (« Madame
  /// Marié », « Famille Cadet ») : si ce mot est de [_statuts], le lookahead de
  /// [_civility] et de [_cueParente] l'écarte (P2-77), il n'est donc jamais
  /// masqué ; [homonymesEcartes] ne retient que les mots d'une liste
  /// d'exclusion (P2-316 : tous les mots, pas seulement les statuts). Sert au
  /// seul signalement de [homonymesEcartes].
  static final RegExp _civiliteDevantStatut = RegExp(
    r'(?<![\wÀ-ÿ])(?:M\.|Mrs\.?|Mr\.?|Ms\.?|Mme\.?|Mlle\.?|Mademoiselle|'
    r'Monsieur|Madame|Dre\.?|Dr\.?|Docteure|Docteur|Pr\.?|Professeure|'
    r'Professeur|Maître|Maitre|Me|Mdme\.?|Melle\.?|MME|MLLE|MR|MONSIEUR|'
    r'MADAME|MADEMOISELLE|DOCTEUR|PROFESSEUR|'
    r'[Ff]amille|[EeÉé]poux|[Cc]onsorts|[SsŒœ]œur|[Ss]oeur|[Ff]rère|Père)'
    '$_h+'
    "([A-ZÀ-ÖØ-Þ][\\wÀ-ÿ'’-]*)(?![\\wÀ-ÿ])",
  );

  /// Le mot est-il aussi un patronyme du fichier INSEE (P2-310) ? Sans cela, un
  /// mot de statut ou un verbe qui n'est pas un nom de personne (« Bénéficiaire »,
  /// « rappelle ») serait signalé à chaque occurrence.
  static bool _estHomonymeDePatronyme(String mot) =>
      motsHomonymesDePatronymes.contains(_foldAccents(mot.toLowerCase()));

  /// Deux mots en minuscules de suite, pour [homonymesEcartes] : un prénom
  /// connu puis un mot que les listes écartent (« sophie porte a rappelé »).
  static final RegExp _deuxMinuscules = RegExp(
    r"(?<![\wÀ-ÿ'’-])(\p{Ll}[\p{Ll}'’-]*)[ \t\u00A0\u202F]+(\p{Ll}[\p{Ll}'’-]*)"
    r'(?![\wÀ-ÿ])',
    unicode: true,
  );

  /// Civilité écrite **en minuscules** puis un mot en minuscules, pour
  /// [homonymesEcartes] (P2-315) : « madame fait est venue » (dictée, courriel
  /// pressé). [_civiliteDevantStatut] et [_contexteAvant] exigent une majuscule,
  /// si bien qu'en texte sans majuscule un patronyme homonyme restait en clair
  /// sans un mot (243 des 607 homonymes de la sonde de P2-308, mesure P2-314).
  /// Seule la civilité **elle aussi en minuscules** déclenche ce chemin : une
  /// civilité capitalisée devant un mot en minuscules est de la prose ordinaire
  /// (« Madame fait un malaise »), qui n'est pas l'objet de cette tâche.
  static final RegExp _civiliteMinusculeDevantMot = RegExp(
    r'(?<![\wÀ-ÿ])(?:monsieur|madame|mademoiselle|docteure|docteur|doctoresse|'
    r'professeure|professeur|mme|mlle|mdme|melle|maître|maitre)'
    '$_h+'
    r"(\p{Ll}[\p{Ll}'’-]*)(?![\wÀ-ÿ])",
    unicode: true,
  );

  /// Civilité **capitalisée** (« Monsieur », « Madame », « M. », « Mme ») puis
  /// un mot en minuscules (P2-325, mesure P2-322) : « Madame fait un malaise ».
  /// Prose ordinaire dans l'immense majorité des cas ; seuls les sept mots de
  /// [_motsPleinsDevantCivilite] sont relevés, car un mot-outil (« est », « de »,
  /// « le »…) avertirait sur presque toute phrase (limite assumée, `LIMITES.md`).
  static final RegExp _civiliteCapitaliseeDevantMinuscule = RegExp(
    r'(?<![\wÀ-ÿ])(?:Monsieur|Madame|M\.|Mme)'
    '$_h+'
    r"(\p{Ll}[\p{Ll}'’-]*)(?![\wÀ-ÿ])",
    unicode: true,
  );

  /// Les sept mots pleins de la mesure P2-322 qu'une civilité capitalisée laisse
  /// en clair : quatre verbes de `verbes_conjugues`, trois mots de
  /// `mots_voisins_neutres`. Les 67 autres mots en clair derrière une civilité
  /// capitalisée sont des mots-outils (articles, prépositions, pronoms, « est »).
  static const Set<String> _motsPleinsDevantCivilite = {
    'doit', 'fait', 'va', 'vient', 'demain', 'matin', 'soir', //
  };

  /// « dossier de », « à la demande de », « entretien avec » puis un mot en
  /// minuscules, pour [homonymesEcartes] (P2-315) : « le dossier de avril ».
  /// [_contexteAvant] exige une majuscule (« dossier de presse » n'est pas un
  /// nom) ; ici le mot n'est signalé que s'il est un homonyme de patronyme **et**
  /// écarté par une des quatre listes, ce qui laisse « dossier de presse » muet.
  static final RegExp _contexteAvantMinuscule = RegExp(
    r'(?<![\wÀ-ÿ-])(?:dossier[ \t\u00A0\u202F]+de|'
    r'à[ \t\u00A0\u202F]+la[ \t\u00A0\u202F]+demande[ \t\u00A0\u202F]+de|'
    r'entretien[ \t\u00A0\u202F]+avec)'
    '$_h+'
    r"(\p{Ll}[\p{Ll}'’-]*)(?![\wÀ-ÿ])",
    unicode: true,
  );

  /// Articles et déterminants courts, pour la règle 3 de [homonymesEcartes].
  static const Set<String> _articles = {
    'le', 'la', 'les', 'un', 'une', 'du', 'des', //
  };

  /// Un mot à majuscule juste derrière (même ligne), pour la règle 3.
  static final RegExp _motCapitaliseSuit =
      RegExp(r'^[ \t\u00A0\u202F]+[A-ZÀ-ÖØ-Þ]');

  /// Entrées d'un mot des neuf listes d'exclusion des noms que P2-310 ne
  /// signalait pas (P2-316, inventaire `agent/specs/P2-308.md`) : `non_noms`,
  /// `mots_structure`, `sigles_organismes`, `mots_contexte_non_noms`,
  /// `articles_capitalises`, `sigles_exclus`, `prenoms_insee_exclus`,
  /// `mots_neutres` et `outils_initiale`. En minuscules sans accent : seul le
  /// signalement les lit, aucun masquage ne change.
  static final Set<String> _motsDesNeufAutresListes = {
    for (final liste in [
      _nonNoms,
      _motsStructure,
      _siglesOrganismes,
      _motsDeContexteNonNoms,
      _articlesCapitalises,
      _excludedAcronyms,
      PrenomInseeDetector.exclus,
      motsNeutres,
      InitialeLibelleDetector.outilsEcartes,
    ])
      for (final mot in liste)
        if (!mot.contains(RegExp(r'\s'))) _foldAccents(mot.toLowerCase()),
  };

  /// Le mot est-il retiré de la détection des noms par une des treize listes
  /// d'exclusion qui ont des homonymes de patronymes : les quatre de P2-310
  /// (`verbes_conjugues`, `statuts`, `mots_voisins_neutres`, `mots_de_role`) et
  /// les neuf de P2-316 ? Comparaison sans casse : un mot qui est masqué malgré
  /// la liste est couvert par une entité, et l'appelant le retire.
  static bool _estMotEcarte(String mot) {
    final bas = mot.toLowerCase();
    return estVerbeConjugue(mot) ||
        _estStatut(mot) ||
        _motsVoisinsNeutres.contains(bas) ||
        _estMotDeRole(mot) ||
        _motsDesNeufAutresListes.contains(_foldAccents(bas));
  }

  /// Mots que [text] laisse en clair parce qu'une des quatre listes coûteuses
  /// d'exclusion des noms (`verbes_conjugues`, `statuts`,
  /// `mots_voisins_neutres`, `mots_de_role`) les retire, **là où un nom était
  /// attendu** : derrière une civilité ou un mot de parenté (« Madame Marié »),
  /// derrière « le dossier de », « l'entretien avec », « à la demande de »
  /// (« le dossier de Maître »), ou derrière un prénom connu en minuscules
  /// (« sophie porte a rappelé »). Bornes seulement, **jamais la valeur** ; aucun
  /// masquage ne change (P2-310, principe du 26 novembre, point 0 : un patronyme
  /// homonyme d'un mot courant part en clair, et rien ne le dit). Inventaire :
  /// `agent/specs/P2-308.md`.
  ///
  /// L'appelant retire les mots qu'une entité couvre déjà. `sansMajuscule` marque
  /// les mots trouvés par les chemins en minuscules (P2-315) : l'appelant en
  /// retire aussi ceux qu'une entité suit immédiatement (« le dossier de monsieur
  /// pelletan » : « monsieur » est un titre, le nom est masqué), ce que la
  /// majuscule faisait déjà pour les chemins capitalisés (« Monsieur Pelletan »
  /// est une unité de deux mots, jamais lue comme un mot seul).
  static List<
      ({
        int start,
        int end,
        bool sansMajuscule,
        int? avantDebut,
        int? avantFin
      })> homonymesEcartes(String text) {
    final sorties = <({
      int start,
      int end,
      bool sansMajuscule,
      int? avantDebut,
      int? avantFin
    })>[];
    final vus = <int>{};
    void ajoute(int start, int end,
        {bool sansMajuscule = false, int? avantDebut, int? avantFin}) {
      if (vus.add(start)) {
        sorties.add((
          start: start,
          end: end,
          sansMajuscule: sansMajuscule,
          avantDebut: avantDebut,
          avantFin: avantFin
        ));
      }
    }

    for (final m in _civiliteDevantStatut.allMatches(text)) {
      final mot = m.group(1)!;
      if (!_estHomonymeDePatronyme(mot) || !_estMotEcarte(mot)) continue;
      ajoute(m.end - mot.length, m.end);
    }
    for (final m in _contexteAvant.allMatches(text)) {
      final unite = m.group(1)!;
      if (unite.contains(_ecart) || !_estHomonymeDePatronyme(unite)) continue;
      if (_estMotEcarte(unite)) ajoute(m.end - unite.length, m.end);
    }
    for (final m in _deuxMinuscules.allMatches(text)) {
      final premier = m.group(1)!;
      final mot = m.group(2)!;
      if (!_looksLikeKnownFirstName(premier) || !_estHomonymeDePatronyme(mot)) {
        continue;
      }
      // Un faux ami de prénom connu (« iris », « rose », « claire »…) écrit en
      // minuscules est un nom commun : « iris sans particularité » n'est pas
      // une personne (P2-318, 38 documents sur 400 avertis à tort sur
      // `corpus_flou_fauxamis`). Même liste que `NomMinusculesDetector`.
      if (NomMinusculesDetector.fauxAmisDePrenoms
          .contains(_foldAccents(premier))) {
        continue;
      }
      // Le prénom connu est repéré par la position du premier mot : si une
      // entité le couvre (« rappel chloé martin est » : « martin » fait partie
      // du nom masqué), le mot qui suit n'est pas un nom, l'appelant l'écarte
      // (P2-318, règle 2).
      if (_estMotEcarte(mot)) {
        ajoute(m.end - mot.length, m.end,
            avantDebut: m.start, avantFin: m.start + premier.length);
      }
    }
    // Texte sans majuscule (P2-315) : les deux chemins ci-dessus exigent une
    // majuscule ; sans elle, le mot homonyme d'un patronyme part en clair sans
    // avertissement. Mêmes mots, mêmes listes, même avertissement.
    for (final m in _civiliteMinusculeDevantMot.allMatches(text)) {
      final mot = m.group(1)!;
      if (_estHomonymeDePatronyme(mot) && _estMotEcarte(mot)) {
        ajoute(m.end - mot.length, m.end, sansMajuscule: true);
      }
    }
    for (final m in _contexteAvantMinuscule.allMatches(text)) {
      final mot = m.group(1)!;
      // Un article suivi d'un mot à majuscule ouvre un groupe nominal (« à la
      // demande de la Préfecture ») : « la » et « le » sont aussi des
      // patronymes, mais ici pas un nom (P2-318, règle 3, hors fiche).
      if (_articles.contains(mot) &&
          _motCapitaliseSuit.hasMatch(text.substring(m.end))) {
        continue;
      }
      if (_estHomonymeDePatronyme(mot) && _estMotEcarte(mot)) {
        ajoute(m.end - mot.length, m.end, sansMajuscule: true);
      }
    }
    // P2-325 : civilité capitalisée puis un des sept mots pleins en minuscules.
    // Marqué `sansMajuscule` : un nom masqué juste derrière le mot (« Madame va
    // Pelletan ») en fait un titre, pas un patronyme laissé en clair.
    for (final m in _civiliteCapitaliseeDevantMinuscule.allMatches(text)) {
      final mot = m.group(1)!;
      if (_motsPleinsDevantCivilite.contains(mot) &&
          _estHomonymeDePatronyme(mot) &&
          _estMotEcarte(mot)) {
        ajoute(m.end - mot.length, m.end, sansMajuscule: true);
      }
    }
    sorties.sort((a, b) => a.start - b.start);
    return sorties;
  }

  /// Vrai si un mot capitalisé précède [debut] sur la même ligne : le sujet de
  /// « a confirmé » n'est alors pas lu comme un nom (P2-220).
  static bool _precedeParMotCapitalise(String text, int debut) {
    final avant = text.substring(debut > 40 ? debut - 40 : 0, debut);
    final m = RegExp("([A-ZÀ-ÖØ-Þ][\\wÀ-ÿ'’-]*)$_h+\$").firstMatch(avant);
    // Un mot capitalisé juste devant : « Service Qualité », « France Travail »,
    // mais aussi « Zorglub Quenelle » (prénom inconnu). Rien n'est masqué : le
    // cas était déjà en clair avant P2-220, et le sur-masquage d'un organisme
    // est le plus fréquent (`LIMITES.md`).
    return m != null;
  }

  /// Forme du référentiel des communes : sans accent, en capitales, ponctuation
  /// remplacée par une espace (voir `tools/build_communes_grandes.py`).
  static String _cleCommune(String mot) => _foldAccents(mot.toLowerCase())
      .toUpperCase()
      .replaceAll(RegExp('[^A-Z0-9]+'), ' ')
      .trim();

  static bool _estMotDEtablissement(String mot) =>
      etablissementKeywords.any((k) => k.toLowerCase() == mot.toLowerCase());

  static final RegExp _capitalizedWord = RegExp(_cap);

  /// Unité de nom suivie uniquement d'espaces jusqu'à la fin de la chaîne
  /// passée : sert à trouver le mot juste avant une position [before] dans
  /// le texte complet, en appelant ce motif sur `text.substring(0, before)`
  /// — les indices du groupe capturé restent alors valides dans `text`.
  static final RegExp _wordBeforeEnd = RegExp('($_cap)$_h+\$');

  /// Unité de nom (avec particules) à une position donnée : sert à étendre
  /// le patronyme qui suit un prénom reconnu (« Pierre de la Fontaine »).
  static final RegExp _uniteAt = RegExp(_unite);

  /// Sigles métier — administratifs et cliniques — qui ne doivent jamais
  /// être traités comme un nom, **même écrits tout en majuscules et même
  /// s'ils coïncident avec un prénom du gazetteer** (ex. « EVA », Échelle
  /// Visuelle Analogique, qui est aussi un prénom français courant).
  ///
  /// La plupart des sigles métier sont déjà à l'abri par simple absence du
  /// gazetteer (voir le test de non-régression sur SSIAD, CARSAT, etc.) :
  /// cette liste protège spécifiquement les cas **ambigus**, où le sigle
  /// coïncide avec une entrée du gazetteer, plus une couverture générale
  /// des sigles cliniques/échelles courants du secteur médico-social —
  /// domaine cœur d'Écluse — pour éviter d'effacer une donnée clinique.
  /// Comparaison volontairement **sensible à la casse** : un prénom réel
  /// écrit normalement (« Eva ») reste détecté, seule la forme MAJUSCULE
  /// conventionnelle du sigle est exclue.
  static const _excludedAcronyms = {
    // Sigles administratifs et structures (secteur médico-social).
    'SSIAD', 'CARSAT', 'SAMSAH', 'EHPAD', 'MSP', 'PCH', 'PRADO', 'ALD',
    'CPTS', 'IDEL', 'UDAF', 'MDPH', 'CCAS', 'HAD', 'RCP', 'IPS', 'APA',
    'IDE', 'IDEC', 'ESAT', 'CSE', //
    // Échelles et sigles cliniques courants.
    'EVA', 'EVS', 'EN', 'ADL', 'IADL', 'MMS', 'MMSE', 'GIR', 'AGGIR',
    'ECPA', 'GCS', 'ECG', 'EEG', 'IRM', 'TDM', 'VNI', 'AVC', 'IDM', 'HTA',
    'BPCO', 'IRC', 'IRA', 'AVK', 'INR', 'TSH', 'NFS', 'CRP', 'IMC', 'ETP',
    'ASH', 'AMP', 'PTH', //
    // Fonctions courtes d'une ligne de planning (P2-186) : abréviation de
    // poste en capitales, collée au prénom sans séparateur (« Olivier AS
    // 02 61 91 76 57 »). Sans cette exclusion, la fonction était avalée
    // dans l'étendue du nom, et deux mentions de la même personne avec une
    // fonction différente d'une ligne à l'autre fusionnaient par inclusion
    // de segments — la restauration réinjectait alors la forme la plus
    // longue sur la mention qui n'avait jamais perdu sa fonction (voir
    // `LIMITES.md`).
    'AS', 'ASD', //
  };

  static bool _isExcludedAcronym(String word) =>
      _excludedAcronyms.contains(word);

  /// Vrai si [mot], écrit en capitales, est un sigle exclu (« eva », « Eva » et
  /// « EVA » donnent vrai). Sert, avec un test de casse de l'appelant (P2-253 :
  /// seule l'entrée **écrite en capitales** est refusée), à refuser à la
  /// construction d'une liste de patronymes fournie (P2-243) un nom que la
  /// deuxième passe ignorerait sans message.
  static bool estSigleExclu(String mot) =>
      _isExcludedAcronym(mot.toUpperCase());

  /// Civilités de genre, telles que `_civility` les reconnaît (P2-343) : seules
  /// elles sont masquées avec le nom. Les titres professionnels (« Dr », « Pr »,
  /// « Me », « Mgr », « Prof. », « abbé »…) restent en clair, hors du masque
  /// (décision du 30 novembre, point 24, précision de 12 h 33). Comparaison sur
  /// le texte de civilité déjà reconnu (sans blanc final), pas sur une nouvelle
  /// expression : la liste doit rester synchronisée avec l'alternation de
  /// [_civility].
  static const _civilitesDeGenre = {
    'M.', 'Mrs', 'Mrs.', 'Mr', 'Mr.', 'Ms', 'Ms.', 'Mme', 'Mme.', 'Mlle', //
    'Mlle.', 'Mademoiselle', 'Monsieur', 'Madame', 'Mdme', 'Mdme.', 'Melle', //
    'Melle.', 'MME', 'MLLE', 'MR', 'MONSIEUR', 'MADAME', 'MADEMOISELLE', //
    'monsieur', 'madame', 'mademoiselle', //
  };

  /// Titres professionnels, laissés en clair (P2-343). Ils ne figurent plus
  /// dans une valeur détectée ; [patronymeEtabli] les écarte encore d'une
  /// valeur reçue d'un appelant (une carte ou un dossier écrits avant P2-343).
  static const _titresProfessionnels = {
    'Dr', 'Dr.', 'Dre', 'Dre.', 'Docteur', 'Docteure', 'Pr', 'Pr.', //
    'Professeur', 'Professeure', 'Me', 'Maître', 'Maitre', 'DOCTEUR', //
    'PROFESSEUR', 'docteur', 'docteure', 'doctoresse', 'professeur', //
    'professeure', //
  };

  /// [civilite] (avec ou sans blanc final) est-elle une civilité de genre,
  /// masquée avec le nom, et non un titre professionnel (P2-343) ?
  static bool estCiviliteDeGenre(String civilite) =>
      _civilitesDeGenre.contains(civilite.trim());

  static bool _motDeLiaison(String s) => s == 'et' || s == 'ou';

  /// Séparateurs de mots d'un nom de fichier ou d'un identifiant (P2-71) :
  /// `_` entre deux caractères alphanumériques, et `.` entre deux mots à initiale
  /// majuscule (`Bilan_Pierre_Dupont_2024.pdf`, `Pierre.Dupont.pdf`). Remplacés
  /// par une espace sur une copie de travail de **même longueur** : les
  /// positions restent celles du texte d'origine, dont les valeurs sont relues.
  static final RegExp _soulignes =
      RegExp(r'(?<=[A-Za-zÀ-ÿ0-9])_(?=[A-Za-zÀ-ÿ0-9])');
  // Le regard arrière « majuscule + minuscules » n'est plus dans le motif :
  // non borné, il était évalué à chaque position et remontait toute la suite
  // de minuscules (`'a' * 32000 + '.'` : 10 s, P2-85). Il est vérifié à part,
  // en remontant une seule suite de minuscules par point.
  static final RegExp _pointsEntreMajuscules =
      RegExp(r'\.(?=[A-ZÀ-Þ][a-zà-ÿ])');

  static bool _minuscule(int c) =>
      (c >= 0x61 && c <= 0x7A) || (c >= 0xE0 && c <= 0xFF);

  static bool _majuscule(int c) =>
      (c >= 0x41 && c <= 0x5A) || (c >= 0xC0 && c <= 0xDE);

  static String _pointsEntreMots(String text) {
    final unites = text.codeUnits;
    final tampon = StringBuffer();
    var dernier = 0;
    for (final m in _pointsEntreMajuscules.allMatches(text)) {
      var i = m.start - 1;
      while (i >= 0 && _minuscule(unites[i])) {
        i--;
      }
      if (i < 0 || i == m.start - 1 || !_majuscule(unites[i])) continue;
      tampon
        ..write(text.substring(dernier, m.start))
        ..write(' ');
      dernier = m.end;
    }
    if (dernier == 0) return text;
    return (tampon..write(text.substring(dernier))).toString();
  }

  static String _separateursDeMots(String text) {
    if (!text.contains('_') && !text.contains('.')) return text;
    var travail = text;
    if (text.contains('_')) travail = travail.replaceAll(_soulignes, ' ');
    if (text.contains('.')) {
      travail = _pointsEntreMots(travail);
    }
    return travail;
  }

  /// Extensions de fichier courantes : la dernière partie d'un nom de fichier
  /// n'est pas un nom.
  static const _extensions = {
    'pdf', 'doc', 'docx', 'odt', 'txt', 'md', 'xls', 'xlsx', 'csv', 'ods',
    'ppt', 'pptx', 'png', 'jpg', 'jpeg', 'gif', 'html', 'htm', 'json', 'xml',
    'zip', 'rtf', 'tif', 'tiff', //
  };

  /// Mots qui ne sont pas des noms et qui côtoient un prénom dans un nom de
  /// fichier ou une adresse (documents, articles, prépositions, mots courants).
  static const _motsCourants = {
    'bilan', 'dossier', 'fiche', 'rapport', 'compte', 'rendu', 'courrier',
    'ordonnance', 'certificat', 'scan', 'copie', 'final', 'version', 'projet',
    'note', 'notes', 'liste', 'plan', 'planning', 'cr', 'pour', 'avec', 'sans',
    'sous', 'sur', 'dans', 'chez', 'les', 'des', 'une', 'the', 'and', 'papier',
    'ciseaux', 'pere', 'mere', 'grand', 'grande', 'petit', 'petite', 'chef',
    'lieu', 'rue', 'avenue', 'index', 'home', 'user', 'users', 'admin',
    'profil',
    'patient', 'patiente', 'resident', 'residente', 'suivi', 'visite', 'test',
    'www', 'com', 'org', 'net', 'fr', 'html', 'php', 'asp', //
    'et', 'ou', 'de', 'du', 'la', 'le', 'en', 'au', 'aux', 'un', 'sa', 'son', //
  };

  static final RegExp _slug =
      RegExp(r'(?<![\w.\-])([a-zà-ÿ]{2,}(?:[._-][a-zà-ÿ]{2,}){1,3})(?![\w@])');

  static final RegExp _etiquetteIdentifiant = RegExp(
    r'(?:identifiant|login|utilisateur|username|pseudo|compte|user)[ \t]*[:=][ \t]*$',
    caseSensitive: false,
  );

  /// Nom en minuscules dans un nom de fichier, une adresse web, un chemin ou un
  /// identifiant (P2-71) : `pierre-dupont`, `pierre.dupont`, `@pierre_dupont`,
  /// `ordonnance_pierre_dupont.pdf`. Le contexte est exigé (après `/`, `\`, `@`
  /// ou `=`, devant une extension de fichier, ou derrière « identifiant : »), et
  /// l'une des parties doit être un prénom du gazetteer ; le prénom et ses deux
  /// voisines alphabétiques, hors mots courants, sont couverts.
  List<DetectedEntity> _slugs(String text, List<DetectedEntity> deja) {
    final reserve = _Reserve(text.length);
    for (final e in deja) {
      reserve.add(e.start, e.end);
    }
    final ajouts = <DetectedEntity>[];
    for (final m in _slug.allMatches(text)) {
      var parties = [
        for (final p in RegExp(r'[a-zà-ÿ]+').allMatches(m.group(1)!)) p
      ];
      final base = m.start;
      var extension = false;
      final jeton = m.group(1)!;
      final dernierPoint = jeton.lastIndexOf('.');
      if (dernierPoint > 0 &&
          _extensions.contains(jeton.substring(dernierPoint + 1))) {
        parties = parties.sublist(0, parties.length - 1);
        extension = true;
      }
      if (parties.length < 2) continue;
      final avant = m.start > 0 ? text[m.start - 1] : '';
      final debutLigne =
          text.substring(m.start > 40 ? m.start - 40 : 0, m.start);
      final contexte = extension ||
          '/\\@='.contains(avant) && avant.isNotEmpty ||
          _etiquetteIdentifiant.hasMatch(debutLigne);
      if (!contexte) continue;
      var premier = -1;
      var dernier = -1;
      for (var i = 0; i < parties.length; i++) {
        if (!_isKnownFirstName(parties[i].group(0)!)) continue;
        final voisines = [
          for (final j in [i - 1, i, i + 1])
            if (j >= 0 &&
                j < parties.length &&
                (j == i || !_motsCourants.contains(parties[j].group(0)!)))
              j
        ];
        for (final j in voisines) {
          if (premier == -1 || j < premier) premier = j;
          if (j > dernier) dernier = j;
        }
      }
      if (premier == -1 || dernier - premier < 1) continue;
      final start = base + parties[premier].start;
      final end = base + parties[dernier].end;
      if (reserve.overlaps(start, end)) continue;
      ajouts.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: 0.55,
        ),
      );
      reserve.add(start, end);
    }
    return ajouts;
  }

  @override
  List<DetectedEntity> detect(String text) {
    final base = _detecter(text);
    var resultats = base;
    // Deuxième lecture sur la copie où `_` et `.` séparent des mots (P2-71) : ses
    // entités ne comptent que si elles ne chevauchent pas celles de la première
    // lecture, qui garde seule les clés de données (`nom_patient`) intactes.
    final travail = _separateursDeMots(text);
    if (!identical(travail, text)) {
      // `proprietaire[p]` : index de l'entité de la première lecture qui couvre la
      // position p (-1 sinon) ; coût linéaire en la taille du texte.
      final proprietaire = Int32List(text.length)
        ..fillRange(0, text.length, -1);
      for (var i = 0; i < base.length; i++) {
        proprietaire.fillRange(base[i].start, base[i].end, i);
      }
      final retirees = <int>{};
      final supplements = <DetectedEntity>[];
      for (final e in _detecter(travail)) {
        final touchees = <int>{};
        var deborde = false;
        for (var p = e.start; p < e.end; p++) {
          final o = proprietaire[p];
          if (o != -1) touchees.add(o);
        }
        // Une entité de la seconde lecture qui en recouvre entièrement d'autres
        // les remplace (« Pierre Dupont » pour « Pierre » seul) ; qui les déborde
        // seulement, ou qui chevauche une entité déjà remplacée, elle est écartée.
        for (final o in touchees) {
          if (base[o].start < e.start ||
              base[o].end > e.end ||
              retirees.contains(o)) {
            deborde = true;
          }
        }
        if (deborde) continue;
        retirees.addAll(touchees);
        supplements.add(
          DetectedEntity(
            type: e.type,
            start: e.start,
            end: e.end,
            value: text.substring(e.start, e.end),
            confidence: e.confidence,
            tier: e.tier,
            provenance: e.provenance,
          ),
        );
      }
      if (supplements.isNotEmpty) {
        resultats = [
          for (var i = 0; i < base.length; i++)
            if (!retirees.contains(i)) base[i],
          ...supplements,
        ]..sort((a, b) => a.start - b.start);
      }
    }
    if (!text.contains(RegExp(r'[._-]'))) return resultats;
    final slugs = _slugs(text, resultats);
    if (slugs.isEmpty) return resultats;
    return [...resultats, ...slugs]..sort((a, b) => a.start - b.start);
  }

  List<DetectedEntity> _detecter(String text) {
    final results = <DetectedEntity>[];
    // Parallèle à `results` (même index) : le nom seul, sans le titre
    // professionnel éventuel, pour la deuxième passe (voir
    // [_extractSurname]). Nécessaire parce que `results[i].value` inclut
    // désormais le titre pour une entité issue d'un titre professionnel,
    // ce qui casserait l'extraction du patronyme si on la lisait dessus.
    final surnameSources = <String>[];
    // Patronymes que `main` établissait et que l'extension de P2-427 ne laisse
    // plus établis tels quels (voir plus bas).
    final patronymesDeMain = <String>{};
    final claimed = _Reserve(text.length);

    for (final match in _civility.allMatches(text)) {
      var name = match.group(1)!;
      final nameStart =
          match.end - name.length; // groupe 1 ancré en fin de match
      // P2-427 : « Mme Claire MAS » — le sigle d'établissement qui est ici le
      // patronyme n'est pas absorbé par l'expression (un mot-clé n'est jamais
      // un patronyme) ; il l'est quand un prénom connu le précède.
      final finSigle = _finSigleApresPrenom(text, match.end, name);
      final finMatch = finSigle ?? match.end;
      if (finSigle != null) name = text.substring(nameStart, finSigle);
      final civility = text.substring(match.start, nameStart);
      // P2-343 (décision du 30 novembre, point 24) : la civilité de genre est
      // masquée avec le nom (le genre est un indice de ré-identification) ; un
      // titre professionnel (« Dr », « Pr », « Me »…) reste en clair, hors du
      // masque. Avant : l'inverse (P2-145).
      // Une civilité collée par un trait d'union à ce qui précède fait partie
      // d'un mot composé (« BOURG-MADAME », commune des Pyrénées-Orientales) :
      // l'absorber dans le masque ferait perdre l'adresse voisine (balayage des
      // communes du tableau de bord, P2-343). Le nom qui suit reste masqué.
      final includeCivility = estCiviliteDeGenre(civility) &&
          (match.start == 0 || text[match.start - 1] != '-');
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: includeCivility ? match.start : nameStart,
          end: finMatch,
          value: includeCivility ? text.substring(match.start, finMatch) : name,
          confidence: 0.9,
        ),
      );
      surnameSources.add(name.replaceFirst(RegExp('^(?:$_initiales)+'), ''));
      claimed.add(match.start, finMatch); // réserve civilité + nom
    }

    for (final match in _champNom.allMatches(text)) {
      if (match.group(0)!.contains('\t') &&
          !_deuxChamps(text, match.start, match.end)) {
        continue;
      }
      final name = match.group(2)!;
      final start = match.end - name.length;
      // Groupe 1 : étiquette précise ; absent pour « Nom » seul.
      if (match.group(1) == null &&
          !_fichePrenomSuit(text, match.start) &&
          !_fichePrenomPrecede(text, match.start)) {
        continue;
      }
      if (claimed.overlaps(start, match.end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: match.end,
          value: name,
          confidence: 0.6,
        ),
      );
      surnameSources.add(name);
      claimed.add(start, match.end);
    }

    // Civilités au pluriel : une entité par nom (P2-69).
    for (final match in _civilitePlurielle.allMatches(text)) {
      final groupe = match.group(1)!;
      final debutGroupe = match.end - groupe.length;
      for (final u in _uniteAt.allMatches(groupe)) {
        final start = debutGroupe + u.start;
        final end = debutGroupe + u.end;
        final name = text.substring(start, end);
        if (_motDeLiaison(name) || claimed.overlaps(start, end)) continue;
        results.add(
          DetectedEntity(
            type: EntityType.nom,
            start: start,
            end: end,
            value: name,
            confidence: 0.9,
          ),
        );
        surnameSources.add(name);
        claimed.add(start, end);
      }
    }

    // Mots de parenté : « la famille Quenelle » (P2-69).
    for (final match in _cueParente.allMatches(text)) {
      final name = match.group(1)!;
      final start = match.end - name.length;
      if (claimed.overlaps(start, match.end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: match.end,
          value: name,
          confidence: 0.7,
        ),
      );
      surnameSources.add(name);
      claimed.add(start, match.end);
    }

    // « (ex-Garnier) » : nom de naissance entre parenthèses (P2-81).
    for (final match in _exNomNaissance.allMatches(text)) {
      final name = match.group(1)!;
      final start = match.end - 1 - name.length;
      if (claimed.overlaps(start, start + name.length)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: start + name.length,
          value: name,
          confidence: 0.7,
        ),
      );
      surnameSources.add(name);
      claimed.add(start, start + name.length);
    }

    // Nom de naissance ou d'épouse (P2-45).
    for (final match in _nomDeNaissance.allMatches(text)) {
      final name = match.group(1)!;
      final start = match.end - name.length;
      if (claimed.overlaps(start, match.end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: match.end,
          value: name,
          confidence: 0.7,
        ),
      );
      surnameSources.add(name);
      claimed.add(start, match.end);
    }

    // Nom d'un correspondant dans un en-tête de courriel (P2-53).
    for (final (re, enTete) in [
      (_enteteMail, true),
      (_aEcrit, false),
      (_signature, true),
      (_etiquetteRole, true),
      (_cleDonneeLax, true),
      (_cleDonneePlain, true)
    ]) {
      for (final match in re.allMatches(text)) {
        if (identical(re, _etiquetteRole) &&
            match.group(0)!.contains('\t') &&
            !_deuxChamps(text, match.start, match.end)) {
          continue;
        }
        final name = match.group(1)!;
        // Signature : trois mots tout en majuscules (« POUR LE SERVICE »)
        // sont une mention, non un nom.
        if (identical(re, _signature) &&
            name == name.toUpperCase() &&
            name.split(RegExp(r'\s+')).length > 2) {
          continue;
        }
        // L'étiquette précède le nom (dernière occurrence : « De : D ») ; la
        // forme « a écrit » commence par le nom.
        final start = enTete
            ? match.start + match.group(0)!.lastIndexOf(name)
            : match.start;
        final end = start + name.length;
        if (claimed.overlaps(start, end)) continue;
        results.add(
          DetectedEntity(
            type: EntityType.nom,
            start: start,
            end: end,
            value: name,
            confidence: 0.6,
          ),
        );
        surnameSources.add(name);
        claimed.add(start, end);
      }
    }

    // Cellules de noms d'un tableau CSV à en-tête (P2-61).
    for (final c in cellulesDeNoms(text)) {
      if (claimed.overlaps(c.start, c.end)) continue;
      final name = text.substring(c.start, c.end);
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: c.start,
          end: c.end,
          value: name,
          confidence: 0.7,
        ),
      );
      surnameSources.add(name);
      claimed.add(c.start, c.end);
    }

    // Prénom(s) derrière l'étiquette « Prénom » (P2-40), connus ou non du
    // gazetteer.
    for (final match in _champPrenom.allMatches(text)) {
      if (match.group(0)!.contains('\t') &&
          !_deuxChamps(text, match.start, match.end)) {
        continue;
      }
      final name = match.group(1)!;
      final start = match.end - name.length;
      if (claimed.overlaps(start, match.end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: match.end,
          value: name,
          confidence: 0.6,
        ),
      );
      surnameSources.add(name);
      claimed.add(start, match.end);
    }

    List<(int, int)>? voisins;
    for (final match in _capitalizedWord.allMatches(text)) {
      final word = match.group(0)!;
      if (_isExcludedAcronym(word)) continue;
      if (!_looksLikeKnownFirstName(word)) continue;
      // Statut (« Marié »), toponyme (« Saint-Denis ») ou éponyme médical
      // (« maladie de Charcot-Marie-Tooth ») : pas un prénom (P2-77).
      if (_estStatut(word) ||
          _estToponymeSaint(word) ||
          _precedeParEponyme(text, match.start)) {
        continue;
      }
      if (claimed.overlaps(match.start, match.end)) continue;

      // Règle bidirectionnelle : un nom de famille supposé peut précéder
      // ou suivre le prénom reconnu, sans condition de casse dans un sens
      // comme dans l'autre (voir le commentaire de classe).
      final before = _matchPrevCapitalizedWord(text, match.start) ??
          _matchPrevVirgule(text, match.start, match.end);
      final hasFreeLastNameBefore = before != null &&
          !claimed.overlaps(before.start, before.end) &&
          !_mApresSaint(text, before) &&
          // Verbe de consigne en tête de ligne (P2-342) : « Contacter Mei-Ling
          // Aubry ». Le prénom garde son voisin de droite : rien ne devient
          // silencieux, seul le verbe est rendu.
          !verbesDeConsigne
              .contains(text.substring(before.start, before.end).toLowerCase());

      final after = _matchNextCapitalizedWord(text, match.end);
      final hasFreeLastNameAfter =
          after != null && !claimed.overlaps(after.start, after.end);
      // P2-427 : particule en capitales et prénom composé prolongent le nom.
      // Pas après « SAINT » : « 45311 SAINT JEAN DE LA RUELLE » est une
      // commune, le nom ne doit pas déborder sur son adresse.
      var finApres = !hasFreeLastNameAfter
          ? 0
          : _precedeParSaint(text, match.start)
              ? after.end
              : _finApresPrenom(text, after, claimed);
      // Filet (reprise 3) : une prolongation qui touche un autre candidat
      // (adresse, commune, établissement) rend au nom la fin de `main`.
      if (hasFreeLastNameAfter && finApres > after.end && !_enVerification) {
        finApres = finSansEmpietement(
          after.end,
          finApres,
          voisins ??= _candidatsVoisins(text),
        );
      }

      final int start;
      final int end;
      final double confidence;
      // P2-427 : « LE GALL, Pierre » — la particule en capitales fait partie du
      // patronyme qui précède le prénom.
      final debutAvant =
          before == null ? 0 : _debutAvecParticule(text, before.start);
      if (hasFreeLastNameBefore && hasFreeLastNameAfter) {
        // Un mot capitalisé de chaque côté (« Appeler Pierre Dupont », « Patient
        // Pierre Dupont ») : on ne sait pas lequel est le patronyme. Les deux sont
        // couverts (P2-70) ; en prendre un seul laissait l'autre en clair.
        start = debutAvant;
        end = finApres;
        confidence = 0.6;
      } else if (hasFreeLastNameBefore) {
        start = debutAvant;
        end = match.end;
        confidence = 0.6;
      } else if (hasFreeLastNameAfter) {
        start = match.start;
        end = finApres;
        confidence = 0.6;
      } else {
        start = match.start;
        end = match.end;
        confidence = 0.5;
      }
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: confidence,
        ),
      );
      surnameSources.add(text.substring(start, end));
      // P2-427, reprise 2 : ce que `main` retenait (jusqu'au premier mot libre,
      // « PIERRE DE » devant « BRESSE ») reste une source de patronyme. `main`
      // masquait alors « DE FABRE » plus loin par coïncidence ; on ne libère pas
      // un masquage de `main` (décision 59). Le faux positif qui en résulte
      // (« DE VOTRE » après une telle commune) est dans LIMITES.md.
      if (hasFreeLastNameAfter && end > after.end && after.end > start) {
        final deMain = _extractSurname(
          confidence,
          text.substring(start, after.end),
        );
        if (deMain != null && !_isExcludedAcronym(deMain)) {
          patronymesDeMain.add(deMain.toLowerCase());
        }
      }
      claimed.add(start, end);

      // « VERDIER, Sophie est suivie… » (P2-377) : le prénom vient d'être
      // posé comme sur `main` ; le patronyme en capitales qui le précède est
      // un candidat distinct, jamais un élargissement.
      if (before == null && !_enVerification) {
        final patro =
            _matchPrevVirguleEnCapitales(text, match.start, match.end) ??
                _matchPrevVirguleEspacee(text, match.start, match.end) ??
                _matchPrevVirguleMixte(text, match.start, match.end);
        if (patro != null &&
            !claimed.overlaps(patro.start, patro.end) &&
            !_touche(voisins ??= _candidatsVoisins(text), patro)) {
          final debutPatro = _debutAvecParticule(text, patro.start);
          final valeur = text.substring(debutPatro, patro.end);
          results.add(
            DetectedEntity(
              type: EntityType.nom,
              start: debutPatro,
              end: patro.end,
              value: valeur,
              confidence: 0.5,
            ),
          );
          surnameSources.add(valeur);
          claimed.add(debutPatro, patro.end);
        }
      }
    }

    // Patronyme seul derrière une tournure de personne (P2-220). Après les
    // règles à indice fort et le gazetteer : une entité déjà posée garde la
    // main (`claimed`). Le patronyme est ensuite recherché ailleurs dans le
    // texte, comme pour une civilité.
    final contexteEtablis = <String>{};
    // Mots (minuscules) dont la seule preuve est une tournure (P2-232, spec
    // P2-230 § 4) : ni civilité, ni couple prénom + nom, ni champ étiqueté ni
    // patronyme établi ailleurs, y compris dans un document précédent du
    // dossier. Sert au seul signal « à vérifier » de l'aperçu : le texte masqué
    // n'en dépend pas. `autres` est calculé AVANT la passe des tournures, donc
    // sans leurs propres entités.
    final autres = <String>{...this.knownSurnames};
    for (var i = 0; i < results.length; i++) {
      final surname = _extractSurname(results[i].confidence, surnameSources[i]);
      if (surname == null || _isExcludedAcronym(surname)) continue;
      autres.add(surname.toLowerCase());
    }
    final tournureSeule = <String>{};
    for (final (re, avant) in [
      (_contexteAvant, true),
      (_contexteApres, false)
    ]) {
      for (final match in re.allMatches(text)) {
        var unite = match.group(1)!;
        var start = match.start + match.group(0)!.indexOf(unite);
        // Mot de rôle suivi d'un nom (« l'entretien avec Tante Quenelle ») :
        // seul le nom est candidat, le rôle reste lisible (P2-227).
        final premier = _ecart.firstMatch(unite);
        if (premier != null &&
            _estMotDeRole(unite.substring(0, premier.start))) {
          start += premier.end;
          unite = unite.substring(premier.end);
        }
        final end = start + unite.length;
        if (claimed.overlaps(start, end)) continue;
        if (_estOrganisme(text, start, end)) continue;
        // Seule la tournure « à la demande de » écarte une grande commune
        // (P2-228) : le texte reconnu commence par la tournure.
        final demande = avant && _demandeDe.hasMatch(match.group(0)!);
        if (!_motDeContexteEstUnNom(unite, exclureCommunes: demande)) continue;
        // Sujet : « La Mairie a confirmé » (article capitalisé en tête) et
        // « Service Qualité a confirmé » (mot capitalisé devant) ne sont pas lus.
        if (!avant &&
            (_articlesCapitalises.contains(unite.split(_ecart).first) ||
                RegExp("^[Ll]['’]").hasMatch(unite) ||
                _precedeParMotCapitalise(text, start))) {
          continue;
        }
        final dernier = unite.split(_ecart).last.toLowerCase();
        // Un prénom connu dans l'unité (« dossier de Jean Verdier ») est une
        // preuve de plus que la tournure : pas de signal.
        final seule = !autres.contains(dernier) &&
            (!unite.contains(_ecart) ||
                !unite.split(_ecart).any(_looksLikeKnownFirstName));
        if (seule) tournureSeule.add(dernier);
        results.add(
          DetectedEntity(
            type: EntityType.nom,
            start: start,
            end: end,
            value: unite,
            confidence: 0.6,
            provenance: seule ? Provenance.tournure : null,
          ),
        );
        surnameSources.add(unite);
        claimed.add(start, end);
        contexteEtablis.add(dernier);
      }
    }

    // --- Deuxième passe : rattrapage des mentions partielles via un
    // patronyme déjà établi par la première passe (voir le commentaire de
    // classe). Ne s'exécute que si au moins un patronyme fiable a été
    // extrait — sur un document sans mention complète, rien ne change.
    //
    // Lit `surnameSources`, pas `results[i].value` : pour une entité issue
    // d'un titre professionnel, `value` inclut le titre (« Pr Nadia
    // Costa »), ce qui ferait échouer `_extractSurname` (borné à 1 ou 2
    // mots). `surnameSources[i]` reste le nom seul dans tous les cas.
    final knownSurnames = <String>{
      ...this.knownSurnames,
      ...contexteEtablis,
      ...patronymesDeMain,
    };
    for (var i = 0; i < results.length; i++) {
      final surname = _extractSurname(results[i].confidence, surnameSources[i]);
      if (surname == null || _isExcludedAcronym(surname)) continue;
      knownSurnames.add(surname.toLowerCase());
    }

    if (knownSurnames.isNotEmpty) {
      for (final match in _capitalizedWord.allMatches(text)) {
        final word = match.group(0)!;
        if (_isExcludedAcronym(word)) continue;
        if (!knownSurnames.contains(word.toLowerCase())) continue;
        if (claimed.overlaps(match.start, match.end)) continue;

        // Uniquement la direction « après » (pas « avant ») : sans
        // vérification gazetteer sur le mot adjacent — le principe même de
        // cette passe est de couvrir des prénoms absents du gazetteer —
        // apparier vers l'avant est nettement moins exposé aux faux
        // positifs qu'apparier vers l'arrière, où un mot capitalisé de
        // début de phrase précède très souvent un patronyme sans aucun
        // rapport (voir la limite déjà documentée sur la règle
        // bidirectionnelle).
        final after = _matchNextCapitalizedWord(text, match.end);
        final hasFreeWordAfter =
            after != null && !claimed.overlaps(after.start, after.end);

        final int start;
        final int end;
        final debutNom = _debutAvecParticule(text, match.start);
        if (hasFreeWordAfter) {
          start = debutNom;
          final fin = _finDeNom(text, after);
          end = fin > after.end && !_enVerification
              ? finSansEmpietement(
                  after.end,
                  fin,
                  voisins ??= _candidatsVoisins(text),
                )
              : fin;
        } else {
          start = debutNom;
          end = match.end;
        }
        results.add(
          DetectedEntity(
            type: EntityType.nom,
            start: start,
            end: end,
            value: text.substring(start, end),
            confidence: 0.6,
            provenance: tournureSeule.contains(word.toLowerCase())
                ? Provenance.tournure
                : null,
          ),
        );
        claimed.add(start, end);
        // P2-427 : « MAS, BRUNET et VERDIER sont venus » — un patronyme établi
        // seul (sans mot capitalisé libre après lui) ouvre une énumération.
        if (!hasFreeWordAfter &&
            !_enTeteDeListeDEtablissements(text, start, word)) {
          _enumeration(text, end, claimed, results, surnameSources);
        }
      }
    }

    results.sort((a, b) => a.start - b.start);
    return results;
  }

  /// Patronyme (casse d'origine) qu'une entité `nom` déjà détectée établit
  /// sans ambiguïté, ou `null` (P2-14). Sert à amorcer les documents suivants
  /// d'un dossier. [value] peut commencer par une civilité de genre
  /// (« Mme Nadia Costa », P2-343), qui est écartée. Retient : un mot après une civilité
  /// (confiance 0.9) et un couple de deux mots dont **un seul** est un prénom
  /// connu (confiance 0.6). Un prénom seul, un mot isolé ou un couple dont
  /// aucun ou les deux mots sont des prénoms n'établissent rien.
  static String? patronymeEtabli(String value, double confidence) {
    var words = value.trim().split(RegExp(r'\s+'));
    if (words.length > 1 &&
        (estCiviliteDeGenre(words.first) ||
            _titresProfessionnels.contains(words.first))) {
      words = words.sublist(1);
    }
    final name = words.join(' ');
    if (confidence == 0.9) return _extractSurname(confidence, name);
    if (confidence == 0.6 && words.length == 2) {
      final firstIsFirstName = _looksLikeKnownFirstName(words[0]);
      final secondIsFirstName = _looksLikeKnownFirstName(words[1]);
      if (firstIsFirstName == secondIsFirstName) return null;
      return firstIsFirstName ? words[1] : words[0];
    }
    return null;
  }

  /// Patronyme extrait d'une mention **certaine** (civilité, ou couple
  /// prénom+nom bidirectionnel), utilisé pour amorcer la deuxième passe.
  /// Retourne `null` quand aucun patronyme fiable ne peut être isolé — un
  /// prénom isolé (confiance 0.5, sans nom de famille adjacent) n'établit
  /// aucun patronyme.
  ///
  /// [value] est le **nom seul**, jamais le titre professionnel éventuel
  /// (voir `surnameSources` dans [detect]) : un titre inclus ferait
  /// gonfler le nombre de mots et empêcherait toute extraction.
  static String? _extractSurname(double confidence, String value) {
    final words = value.trim().split(RegExp(r'\s+'));
    if (words.length == 1) {
      // Un seul mot : fiable uniquement depuis la civilité (confiance
      // 0.9), où le mot qui suit « Dr »/« Mme »/etc. est conventionnellement
      // un nom de famille en usage professionnel français.
      return confidence == 0.9 ? words.first : null;
    }
    if (words.length == 2) {
      final first = words[0];
      final second = words[1];
      final firstIsFirstName = _looksLikeKnownFirstName(first);
      final secondIsFirstName = _looksLikeKnownFirstName(second);
      if (firstIsFirstName && !secondIsFirstName) return second;
      if (secondIsFirstName && !firstIsFirstName) return first;
      // Ambigu (aucun des deux mots reconnu comme prénom, ou les deux) :
      // convention la plus fréquente en français courant, « Prénom Nom »
      // -> le second mot est retenu comme patronyme.
      return second;
    }
    // Nom à particule en capitales (« Claire LE GALL », « Marie VAN DER BERG »,
    // P2-427) : le patronyme est le dernier mot ; la particule qui le précède
    // est rattachée à la seconde mention (voir [_debutAvecParticule]).
    if (words.length >= 3 &&
        words.length <= 4 &&
        _looksLikeKnownFirstName(words[0]) &&
        _particulesCapitales.contains(words[1]) &&
        words
            .sublist(1, words.length - 1)
            .every(_particulesCapitales.contains) &&
        !_particulesCapitales.contains(words.last)) {
      return words.last;
    }
    // Prénom composé sans trait d'union (« Pierre Yves Aubry », P2-427) : deux
    // prénoms connus puis un mot qui n'en est pas un.
    if (words.length == 3 &&
        _looksLikeKnownFirstName(words[0]) &&
        _looksLikeKnownFirstName(words[1]) &&
        !_looksLikeKnownFirstName(words[2])) {
      return words[2];
    }
    return null;
  }

  /// [word] est-il un prénom français connu, tel quel ou via l'un de ses
  /// segments s'il s'agit d'un prénom composé (« Jean-Marc », « Anne-
  /// Sophie ») ? Le motif capitalisé englobe déjà le tiret dans un seul
  /// jeton (voir [_capitalizedWord]), donc un prénom composé n'apparaît
  /// jamais tel quel dans [frenchFirstNames] : il faut regarder ses
  /// segments plutôt que le jeton entier.
  static bool _looksLikeKnownFirstName(String word) {
    if (_isKnownFirstName(word)) return true;
    if (!word.contains('-')) return false;
    return word.split('-').any(_isKnownFirstName);
  }

  /// Le gazetteer est en minuscules **sans accents** (sauf rares entrées) :
  /// on compare la forme brute et la forme dépouillée de ses accents, sinon
  /// « Stéphane » ou « Hélène » ne seraient jamais reconnus.
  static bool _isKnownFirstName(String word) {
    final lower = word.toLowerCase();
    return frenchFirstNames.contains(lower) ||
        frenchFirstNames.contains(_foldAccents(lower));
  }

  static const Map<String, String> _accentMap = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
    'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', //
    'ÿ': 'y', 'ç': 'c', 'œ': 'oe', 'æ': 'ae', 'ñ': 'n', //
  };

  static String _foldAccents(String lower) =>
      lower.split('').map((c) => _accentMap[c] ?? c).join();

  /// Cherche le mot capitalisé suivant immédiatement (séparé uniquement par
  /// des espaces) la position [from]. Retourne `null` s'il n'y en a pas.
  ///
  /// `matchAsPrefix` ancre déjà la recherche à [from] : il ne faut pas de
  /// `^` dans le motif, qui référence le tout début de la chaîne et non la
  /// position de départ passée en argument.
  static Match? _matchNextCapitalizedWord(String text, int from) {
    final gapMatch = _ecart.matchAsPrefix(text, from);
    if (gapMatch == null) return null;
    final wordMatch = _uniteAt.matchAsPrefix(text, gapMatch.end);
    if (wordMatch == null || _isExcludedAcronym(wordMatch.group(0)!)) {
      return null;
    }
    return wordMatch;
  }

  /// Le patronyme [mot], en [debut], est un mot-clé d'établissement posé au
  /// milieu d'une liste (« ESAT, Foyer, MAS, SAVS ») : la liste est une liste
  /// de structures, pas de personnes (P2-427, décision 59).
  static bool _enTeteDeListeDEtablissements(
      String text, int debut, String mot) {
    if (!_estMotDEtablissement(mot)) return false;
    final avant = text.substring(debut > 12 ? debut - 12 : 0, debut);
    return RegExp('(?:,|\\bet|\\bou)$_h*\$').hasMatch(avant);
  }

  static final RegExp _virguleDeListe = RegExp('$_h*,$_h*');
  static final RegExp _liaisonDeListe = RegExp('$_h+(?:et|ou)$_h+');

  /// Énumération derrière un patronyme établi (P2-427) : « MAS, BRUNET sont
  /// venus », « MAS, LEFÈVRE et LEROUX sont cités ». Le premier séparateur est
  /// une virgule (« Martin et Associés » n'est pas une liste de personnes) ;
  /// ensuite virgule, « et » ou « ou ». Chaque élément doit être un mot
  /// capitalisé que ni un prénom, ni un établissement, ni un mot de rôle ou de
  /// statut, ni une grande commune, ni un mot neutre n'écarte, et qu'un autre
  /// mot capitalisé ne suit pas (nom d'établissement, titre). La liste
  /// s'arrête au premier élément refusé : « MAS, SAVS » ou « Martin, Paris et
  /// Lyon » ne masquent rien de plus.
  static void _enumeration(
    String text,
    int fin,
    _Reserve claimed,
    List<DetectedEntity> results,
    List<String> surnameSources,
  ) {
    var premier = true;
    for (var i = 0; i < 6; i++) {
      final sep = _virguleDeListe.matchAsPrefix(text, fin) ??
          (premier ? null : _liaisonDeListe.matchAsPrefix(text, fin));
      if (sep == null) return;
      final mot = _uniteAt.matchAsPrefix(text, sep.end);
      if (mot == null) return;
      final valeur = mot.group(0)!;
      if (claimed.overlaps(mot.start, mot.end) ||
          valeur.runes.length < 2 ||
          _isExcludedAcronym(valeur) ||
          _looksLikeKnownFirstName(valeur) ||
          RegExp('^(?:$_debutsDePhrase|$_avantVirgule)\$').hasMatch(valeur) ||
          !_motProlongeable(valeur) ||
          _ouvreUneAdresse(text, valeur, mot.end) ||
          !_motDeContexteEstUnNom(valeur, exclureCommunes: true)) {
        return;
      }
      final apres = _ecart.matchAsPrefix(text, mot.end);
      if (apres != null && _uniteAt.matchAsPrefix(text, apres.end) != null) {
        return;
      }
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: mot.start,
          end: mot.end,
          value: valeur,
          confidence: 0.5,
        ),
      );
      surnameSources.add(valeur);
      claimed.add(mot.start, mot.end);
      fin = mot.end;
      premier = false;
    }
  }

  /// Sigles d'établissement écrits en capitales (« MAS », « ESAT »…) : seuls
  /// mots-clés qu'un patronyme peut copier (P2-427).
  static final RegExp _sigleEtablissement = RegExp(
    '(?:${etablissementKeywords.where((k) => k.length >= 2 && k == k.toUpperCase()).join('|')})'
    "(?![\\wÀ-ÿ'’-])",
  );

  static final RegExp _finParSaint = RegExp(
      '(?:^|[^\\wÀ-ÿ])(?:saint|sainte|st|ste)\\.?[ \\t-]*\$',
      caseSensitive: false);

  /// Le mot en [debut] suit « Saint », « Ste »… : un toponyme, pas un prénom.
  static bool _precedeParSaint(String text, int debut) {
    final avant = text.substring(debut > 8 ? debut - 8 : 0, debut);
    return _finParSaint.hasMatch(avant);
  }

  /// [mot], quelle que soit sa casse (« MAS », « Mas »), est un sigle
  /// d'établissement de la liste.
  static bool _estSigleEtablissement(String mot) => etablissementKeywords.any(
        (k) =>
            k.length >= 2 &&
            k == k.toUpperCase() &&
            k.toLowerCase() == mot.toLowerCase(),
      );

  /// Ce qui, après un sigle, en fait le début d'un nom d'établissement
  /// (« MAS Pierre angulaire », « MAS des Tilleuls ») : un mot capitalisé ou un
  /// mot de liaison en minuscules.
  static final RegExp _suiteDEtablissement = RegExp(
    '$_h+(?:[A-ZÀ-Þ]|(?:de|du|des|la|le|les|au|aux|à|pour|sur)(?![\\wÀ-ÿ])|d[\'’])',
  );

  /// Fin du sigle d'établissement qui suit [fin] et qui est, derrière un prénom
  /// connu ([name] se termine par un prénom), le patronyme (« Mme Claire MAS
  /// est venue », P2-427) ; `null` sinon. Jamais quand le sigle ouvre un nom
  /// d'établissement : un mot capitalisé ou une liaison le suit (décision 59).
  static int? _finSigleApresPrenom(String text, int fin, String name) {
    if (!_looksLikeKnownFirstName(name.split(_ecart).last)) return null;
    return _finSigleDeNomApres(text, fin);
  }

  static int? _finSigleDeNomApres(String text, int fin) {
    final gap = _ecart.matchAsPrefix(text, fin);
    if (gap == null) return null;
    final sigle = _sigleEtablissement.matchAsPrefix(text, gap.end);
    if (sigle == null) return null;
    if (_suiteDEtablissement.matchAsPrefix(text, sigle.end) != null) {
      return null;
    }
    return sigle.end;
  }

  /// Particules écrites en capitales (« DE FABRE », « LE GALL »), que la
  /// particule de [_unite] (minuscules ou titre) ne reconnaît pas (P2-427).
  static const Set<String> _particulesCapitales = {
    'DE', 'DU', 'DES', 'LE', 'LA', 'LES', 'VAN', 'VON', 'DER', 'DEN', 'DA', //
    'DO', 'DI', 'DEL', 'DELLA', 'BEN', 'BIN', 'TER', 'TEN', 'EL', 'AL', //
  };

  /// Début d'une seconde mention : les particules en capitales qui précèdent le
  /// patronyme en [debut] en font partie (« LE GALL est revenue », P2-427).
  static int _debutAvecParticule(String text, int debut) {
    var d = debut;
    for (var i = 0; i < 3; i++) {
      final base = d > 12 ? d - 12 : 0;
      final m = _particuleAvant.firstMatch(text.substring(base, d));
      if (m == null ||
          !_particulesCapitales.contains(m.group(1)!.toUpperCase())) {
        break;
      }
      final p = base + m.start + m.group(0)!.indexOf(m.group(1)!);
      // Le mot doit commencer au début de la tranche lue ou après un non-mot.
      if (p > 0 && RegExp('[\\wÀ-ÿ]').hasMatch(text[p - 1])) break;
      d = p;
    }
    return d;
  }

  static final RegExp _particuleAvant =
      RegExp('(?:^|[^\\wÀ-ÿ])([A-ZÀ-Þ][A-ZÀ-Þa-zà-ÿ]{1,4})$_h+\$');

  /// Fin du nom commençant par [unite] : si [unite] est une particule en
  /// capitales, le mot capitalisé qui la suit en fait partie (P2-427 :
  /// « Claire DE FABRE » laissait « FABRE » en clair). Le mot qui suit la ou
  /// les particules doit être prolongeable ([_motProlongeable]) : « DE GARDE »,
  /// « DU SERVICE », « DE LA PHARMACIE » ne sont pas des noms, et « DE RUE
  /// Haute » ouvre une adresse. Sinon le nom s'arrête à [unite], comme sur
  /// `main` (la sonde de #769 : jamais perdre ce que `main` masquait).
  static int _finDeNom(String text, Match unite) {
    var fin = unite.end;
    var mot = unite.group(0)!;
    for (var i = 0; i < 3 && _particulesCapitales.contains(mot); i++) {
      final suivant = _matchNextCapitalizedWord(text, fin);
      if (suivant == null) break;
      final precedente = mot;
      mot = suivant.group(0)!;
      if (_particulesCapitales.contains(mot)) {
        fin = suivant.end;
        continue;
      }
      // Sigle d'établissement qui est aussi un patronyme (« Camille DE MAS ») :
      // accepté derrière « DE », « LE », « VAN »… ; jamais derrière « DU »,
      // « DES », « LA » (« DU CMP », « DE LA MAS » : la structure).
      final sigleNom = _estSigleEtablissement(mot) &&
          !_particulesDeStructure.contains(precedente) &&
          !_motsDUsage.contains(_foldAccents(mot.toLowerCase())) &&
          _suiteDEtablissement.matchAsPrefix(text, suivant.end) == null;
      if (_ouvreUneAdresse(text, mot, suivant.end)) return unite.end;
      return _motProlongeable(mot) || sigleNom ? suivant.end : unite.end;
    }
    return unite.end;
  }

  /// Types de voie (sans accent, en minuscules) et mots qui ouvrent une adresse
  /// ou une ligne d'adresse : une prolongation de nom ne les franchit jamais
  /// (P2-427, sonde de #769 : « Jean Pierre Chemin des Vignes 70000 Vesoul »).
  static final Set<String> _motsOuvrantUneAdresse = {
    // Les types de voie du détecteur d'adresses (P2-427, reprise 2 : une liste
    // à la main oubliait « Imp. », « All. », « Crs »), sauf les abréviations de
    // une ou deux lettres (« R », « Pl », « Bd »), qui sont aussi des initiales
    // et ne bornent qu'avec un code postal ou un numéro derrière
    // ([_voiesCourtes]).
    for (final v in AdresseDetector.typesDeVoie)
      if (v.length >= 3) _foldAccents(v),
    'chaussee', 'cite', 'chez', 'bp', 'residence', 'batiment', 'bat', //
    'appartement', 'appt', 'cedex', 'chem', 'fg', 'lieu', 'lieu-dit', //
    'lieudit', 'ld', 'zone', 'za', 'zi', 'zac', 'lot', 'res', //
  };

  /// Abréviations de voie d'une ou deux lettres (« R », « Pl », « Av », « Bd »,
  /// « Ch », « Sq »), prises du détecteur d'adresses. Reprise 3 : elles
  /// manquaient à la borne, et « Jean Pierre Bd Carnot 70000 Vesoul » perdait
  /// son prénom (202 régressions de la sonde). Une initiale s'écrit pareil
  /// (« Jean Pierre R Dupont ») : elles ne bornent que si un nombre suit sur la
  /// ligne ou sur la suivante ([_chiffresSurLaLigne]).
  static final Set<String> _voiesCourtes = {
    for (final v in AdresseDetector.typesDeVoie)
      if (v.length < 3) _foldAccents(v),
  };

  /// Un nombre (numéro de voie, code postal) sur la fin de la ligne ou sur la
  /// suivante, après l'éventuel point de l'abréviation.
  static final RegExp _chiffresSurLaLigne =
      RegExp(r'\.?[^\n\r]*(?:\r?\n[^\n\r]*)?(?<!\d)\d{1,5}(?!\d)');

  /// [mot], qui finit en [fin], ouvre une adresse : un type de voie en toutes
  /// lettres ou abrégé, ou une abréviation courte devant un nombre. Borne de
  /// toute prolongation de nom (P2-427). Pas de règle « mot suivi d'un point
  /// et d'un code postal » : elle coupait « Jean Pierre Delorme. 70000 Vesoul »
  /// (reprise 3, section 3 du rapport) ; le filet [finSansEmpietement] couvre
  /// les abréviations qu'aucune liste ne connaît.
  static bool _ouvreUneAdresse(String text, String mot, int fin) {
    final f = _foldAccents(mot.toLowerCase());
    if (_motsOuvrantUneAdresse.contains(f)) return true;
    return _voiesCourtes.contains(f) &&
        _chiffresSurLaLigne.matchAsPrefix(text, fin) != null;
  }

  /// Filet de sécurité de la prolongation du nom (P2-427, reprise 3). Le même
  /// mécanisme était revenu trois fois sous une autre forme : le nom prolongé
  /// chevauche une adresse, la résolution des chevauchements garde l'adresse et
  /// le prénom part en clair. Une liste de mots ne le ferme pas. Ici : si
  /// l'extension `[finMain, fin)` touche un autre candidat ([voisins] :
  /// adresse, commune, établissement…), le nom reprend la fin que `main` lui
  /// donnait, [finMain]. Le pire cas est « comme `main` » ; jamais moins.
  static int finSansEmpietement(
    int finMain,
    int fin,
    List<(int, int)> voisins,
  ) {
    if (fin <= finMain) return fin;
    for (final (a, b) in voisins) {
      if (a < fin && finMain < b) return finMain;
    }
    return fin;
  }

  /// Particules devant lesquelles un sigle est une structure (« DU CMP »).
  static const Set<String> _particulesDeStructure = {'DU', 'DES', 'LA', 'LES'};

  /// Mots de service ou d'usage (sans accent, en minuscules) qu'un nom ne
  /// prolonge jamais : en tête de ligne ou après un prénom, ils sont des mots
  /// du document (P2-427, 44 faux positifs de la sonde de #769).
  static const Set<String> _motsDUsage = {
    'urgent', 'urgente', 'urgents', 'rappeler', 'rappel', 'vu', 'vue',
    'confidentiel', 'confidentielle', 'important', 'importante', 'mutuelle',
    'entree', 'sortie', 'ras', 'nb', 'pdf', 'todo', 'objet', 'note', 'notes',
    'compagnie', 'psychiatrie', 'geriatrie', 'cardiologie', 'pharmacie',
    'accueil', 'urgences', 'service', 'services', 'diabete', 'ref',
    'reference', 'presente', 'present', 'lit', 'chambre', 'secretariat',
    'direction', 'garde', 'nuit', 'permanence', 'retour', 'astreinte', //
  };

  /// [mot] peut prolonger un nom (après un prénom ou une particule en
  /// capitales) : ni mot de voie ou d'adresse, ni grande commune, ni mot
  /// d'usage, ni sigle de structure, ni mot que les listes de contexte
  /// écartent déjà (neutre, statut, rôle, établissement).
  static bool _motProlongeable(String mot) {
    final bas = _foldAccents(mot.toLowerCase());
    if (_motsOuvrantUneAdresse.contains(bas) ||
        _motsDUsage.contains(bas) ||
        _sigleDeStructure(mot) ||
        communesGrandes.contains(_cleCommune(mot))) {
      return false;
    }
    return _motDeContexteEstUnNom(mot, exclureCommunes: false);
  }

  /// Sigles de structure et d'organisme en capitales, que [_isExcludedAcronym]
  /// ne connaît pas toujours (P2-427 : « MAS, SAVS, SESSAD », « CMP », « ARS »).
  static const Set<String> _siglesDeStructure = {
    'CMP', 'CATTP', 'SAVS', 'SAMSAH', 'SESSAD', 'ARS', 'CPAM', 'SAMU', 'SMUR',
    'ESAT', 'MAS', 'FAM', 'EHPAD', 'IME', 'ITEP', 'MDPH', 'CAF', 'CHU', 'CH',
    'HDJ', 'UMD', 'USIC', 'SSR', 'SSIAD', 'CMPP', 'CAMSP', 'CRP', 'UHCD', //
  };

  static bool _sigleDeStructure(String mot) =>
      _siglesDeStructure.contains(mot.toUpperCase());

  /// Fin du patronyme qui suit un prénom connu, dont [after] est le premier
  /// mot capitalisé libre. Prolonge sur une particule en capitales
  /// ([_finDeNom]) et sur un prénom composé sans trait d'union (« Anne Marie
  /// MAS », « Jean Pierre Delorme ») : quand le mot est lui-même un prénom
  /// connu, le mot capitalisé libre qui suit est le patronyme (P2-427).
  static int _finApresPrenom(String text, Match after, _Reserve claimed) {
    var courant = after;
    var fin = _finDeNom(text, courant);
    for (var i = 0; i < 2; i++) {
      final mot = courant.group(0)!;
      if (!_looksLikeKnownFirstName(mot) || _estStatut(mot)) break;
      final suivant = _matchNextCapitalizedWord(text, fin);
      if (suivant == null || claimed.overlaps(suivant.start, suivant.end)) {
        break;
      }
      final s = suivant.group(0)!;
      final bas = s.toLowerCase();
      final sigle = _estSigleEtablissement(s) &&
          _suiteDEtablissement.matchAsPrefix(text, suivant.end) == null;
      // Une prolongation ne franchit ni mot de voie, ni grande commune, ni
      // mot d'usage (sonde de #769) : le nom reste celui de `main`.
      final f = _foldAccents(bas);
      if (_ouvreUneAdresse(text, s, suivant.end) ||
          _motsDUsage.contains(f) ||
          communesGrandes.contains(_cleCommune(s))) {
        break;
      }
      if (!sigle &&
          (_estMotDEtablissement(s) ||
              _estStatut(s) ||
              _estMotDeRole(s) ||
              estMotNeutre(bas) ||
              _motsDeContexteNonNoms.contains(bas) ||
              _motsVoisinsNeutres.contains(bas))) {
        break;
      }
      courant = suivant;
      fin = _finDeNom(text, courant);
    }
    return fin;
  }

  /// Cherche un mot capitalisé (majuscules ou casse normale) séparé
  /// uniquement par des espaces de la position [before]. Retourne `null`
  /// s'il n'y en a pas, ou si ce mot est un sigle exclu (voir
  /// [_excludedAcronyms]) — un sigle ne doit jamais être avalé comme s'il
  /// s'agissait d'un nom de famille adjacent à un prénom reconnu.
  static _WordSpan? _matchPrevCapitalizedWord(String text, int before) {
    // Fenêtre bornée (P2-48) : copier et parcourir tout le texte qui précède
    // rendait la détection quadratique (4 000 mentions : 11 s). Un mot de plus de
    // [_fenetreMotPrecedent] caractères n'est plus reconnu en entier.
    final debut =
        before > _fenetreMotPrecedent ? before - _fenetreMotPrecedent : 0;
    final head = text.substring(debut, before);
    final match = _wordBeforeEnd.firstMatch(head);
    if (match == null) return null;
    final word = match.group(1)!;
    if (_isExcludedAcronym(word) ||
        _motsVoisinsNeutres.contains(word.toLowerCase())) {
      return null;
    }
    // Le groupe capturé est en tête du motif : son début coïncide avec
    // celui du match entier.
    return _WordSpan(debut + match.start, debut + match.start + word.length);
  }

  /// Mots d'adresse ou de liaison qui précèdent une virgule puis un prénom
  /// sans être un patronyme (« Bonjour, Odette »).
  static const String _avantVirgule =
      'Bonjour|Bonsoir|Salut|Merci|Cordialement|Bien|Cher|Chère|Chers|Alors|Donc|'
      'Oui|Non|Voilà|Voila|Allô|Allo|Hello|Hi|Dear|Madame|Monsieur|Docteur|Dr|'
      'Mme|Mlle|Ensuite|Puis|Enfin|Aussi|Ainsi|Pourtant|Pardon|Désolé|Bravo|Ok|OK';

  /// Le patronyme, puis une virgule, puis le prénom, sans espace avant la
  /// virgule : la forme lue depuis toujours, inchangée (P2-398).
  static final RegExp _nomVirgule = RegExp(
    '($_cap),$_h+\$',
  );

  /// Même forme avec au moins une espace avant la virgule (ordinaire,
  /// insécable, fine : « GARDE , Hélène » d'un traitement de texte ou d'un
  /// PDF ; P2-398, mesure P2-393 : 37 cas sur 40 en clair). Lue à part de
  /// [_nomVirgule] et jamais comme un élargissement de l'entité du prénom :
  /// voir [_matchPrevVirguleEspacee].
  static final RegExp _nomVirguleEspace = RegExp(
    '($_cap)$_h+,$_h+\$',
  );

  static final RegExp _apresPrenomVirgule = RegExp(
    r'^[ \t\u00A0\u202F]*(?:[(,;:\n\r\-\u2013\u2014.]|\d|$)',
  );

  /// Forme « Nom, Prénom » (P2-74) : le mot capitalisé avant « , » qui précède le
  /// prénom commençant en [prenomDebut] et finissant en [prenomFin]. Seulement si
  /// le prénom est suivi d'une ponctuation, d'une parenthèse, d'un chiffre ou de
  /// la fin de ligne (jamais d'une phrase qui continue en minuscules), et si ce
  /// mot n'est pas une formule d'adresse.
  static _WordSpan? _matchPrevVirgule(
      String text, int prenomDebut, int prenomFin) {
    final fin = prenomFin + 40 < text.length ? prenomFin + 40 : text.length;
    if (!_apresPrenomVirgule.hasMatch(text.substring(prenomFin, fin))) {
      return null;
    }
    final debut = prenomDebut > _fenetreMotPrecedent
        ? prenomDebut - _fenetreMotPrecedent
        : 0;
    final head = text.substring(debut, prenomDebut);
    final match = _nomVirgule.firstMatch(head);
    if (match == null) return null;
    final word = match.group(1)!;
    if (_isExcludedAcronym(word) ||
        RegExp('^(?:$_avantVirgule)\$').hasMatch(word)) {
      return null;
    }
    return _WordSpan(debut + match.start, debut + match.start + word.length);
  }

  /// Patronyme en capitales avant « , Prénom » quand la phrase **continue**
  /// après le prénom (« VERDIER, Sophie est suivie… », P2-377), ou `null`.
  ///
  /// Pourquoi une entité à part et non un élargissement de celle du prénom :
  /// un nom élargi chevauche le courriel, l'adresse ou le code postal voisin,
  /// et la résolution des chevauchements sacrifie l'un des deux en entier
  /// (sonde sur #677, deux passages : 17 puis 27 régressions). Ici l'entité du
  /// prénom reste exactement celle de `main` ; le mot en capitales est un
  /// candidat de plus, retenu seulement s'il ne touche aucun autre candidat
  /// (voir [detect]). Le pire cas est donc « comme `main` ».
  static _WordSpan? _matchPrevVirguleEnCapitales(
      String text, int prenomDebut, int prenomFin) {
    final fin = prenomFin + 40 < text.length ? prenomFin + 40 : text.length;
    // Phrase qui se termine : cas de [_matchPrevVirgule], inchangé.
    if (_apresPrenomVirgule.hasMatch(text.substring(prenomFin, fin))) {
      return null;
    }
    final debut = prenomDebut > _fenetreMotPrecedent
        ? prenomDebut - _fenetreMotPrecedent
        : 0;
    final head = text.substring(debut, prenomDebut);
    final match = _nomVirgule.firstMatch(head);
    if (match == null) return null;
    final word = match.group(1)!;
    if (_isExcludedAcronym(word) ||
        RegExp('^(?:$_avantVirgule)\$').hasMatch(word)) {
      return null;
    }
    // Le mot doit commencer un mot : ni la fin d'un courriel ou d'un domaine
    // (« …@EXEMPLE.FR, Sophie »), ni la suite d'une élision ou d'un nom collé
    // (« rue d'ALSACE », « CP25290 »).
    if (match.start > 0) {
      final avantMot = head[match.start - 1];
      if (!RegExp(r'[ \t\n\r  (\[:;"«]').hasMatch(avantMot)) {
        return null;
      }
    }
    if (!_patronymeEnCapitalesAdmis(word, head.substring(0, match.start))) {
      return null;
    }
    return _WordSpan(debut + match.start, debut + match.start + word.length);
  }

  /// Mots en casse de titre qui ouvrent une phrase devant « , Prénom » sans être
  /// un patronyme (« Demain, Paul arrive », « Lundi, Marie sort ») : refusés par
  /// [_matchPrevVirguleMixte]. Formes comparées sans accent, en minuscules.
  /// Liste fermée : un mot courant absent d'ici est masqué en trop (sens
  /// « masquer davantage »), jamais un nom laissé en clair (P2-401).
  static const Set<String> _motsDePhraseMixtes = {
    'demain', 'hier', 'aujourdhui', 'ensuite', 'alors', 'puis', 'enfin', //
    'finalement', 'malheureusement', 'heureusement', 'normalement', //
    'apparemment', 'evidemment', 'ici', 'la', 'voici', 'voila', 'bref', //
    'sinon', 'cependant', 'toutefois', 'neanmoins', 'pourtant', 'ainsi', //
    'donc', 'or', 'car', 'mais', 'bien', 'sur', 'bonjour', 'bonsoir', //
    'merci', 'cordialement', 'attention', 'urgent', 'note', 'rappel', //
    'info', 'ps', 'nb', 'oui', 'non', 'peutetre', 'avant', 'apres', //
    'matin', 'soir', 'midi', 'minuit', 'cette', 'ce', 'cet', 'tout', //
    'tous', 'toutes', 'chaque', 'comme', 'quand', 'lorsque', 'pendant', //
    'depuis', 'selon', 'suite', 'vu', 'recu', 'lundi', 'mardi', //
    'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', 'janvier', //
    'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout', //
    'septembre', 'octobre', 'novembre', 'decembre', 'printemps', 'ete', //
    'automne', 'hiver', 'noel', 'pacques', 'madame', 'monsieur', //
    'mademoiselle', 'docteur', 'professeur', 'maitre', 'soeur', //
    'frere', 'pere', 'mere', 'fille', 'fils', 'epoux', 'epouse', 'mari', //
    'femme', 'patient', 'patiente', 'residents', 'resident', 'residente', //
  };

  /// Patronyme en **casse de titre** avant « , Prénom » quand la phrase
  /// **continue** après le prénom (« Costa, Thomas arrive demain »), ou `null`
  /// (P2-401).
  ///
  /// Pourquoi : [_matchPrevVirguleEnCapitales] ne lit que les capitales (un mot
  /// en casse de titre en tête de phrase est trop souvent un mot courant), si
  /// bien que « Costa, Thomas arrive » masquait le prénom et laissait le
  /// patronyme en clair (mesure P2-394 § 5 : 10 / 108 documents « deux noms »).
  /// Garde-fous, qui rendent le comportement de `main` quand ils refusent : le
  /// prénom est suivi d'un mot **en minuscules** (la phrase continue vraiment) ;
  /// le mot n'est pas une formule d'adresse, un mot-cadre, un mot de liaison,
  /// un jour, un mois ou un terme de parenté ([_motsDePhraseMixtes]) ; ni une
  /// grande commune, ni la fin d'une adresse ou d'un établissement. Entité à
  /// part, comme [_matchPrevVirguleEnCapitales] : l'entité du prénom reste celle
  /// de `main`, le patronyme n'est retenu que s'il ne touche aucun candidat.
  static _WordSpan? _matchPrevVirguleMixte(
      String text, int prenomDebut, int prenomFin) {
    final fin = prenomFin + 40 < text.length ? prenomFin + 40 : text.length;
    final suite = text.substring(prenomFin, fin);
    if (_apresPrenomVirgule.hasMatch(suite)) return null;
    if (!RegExp(r'^[ \t  ]+\p{Ll}', unicode: true).hasMatch(suite)) {
      return null;
    }
    final debut = prenomDebut > _fenetreMotPrecedent
        ? prenomDebut - _fenetreMotPrecedent
        : 0;
    final head = text.substring(debut, prenomDebut);
    final match = _nomVirgule.firstMatch(head);
    if (match == null) return null;
    final word = match.group(1)!;
    if (word.length < 3 ||
        _estEnCapitales(word) ||
        _isExcludedAcronym(word) ||
        RegExp('^(?:$_avantVirgule)\$').hasMatch(word)) {
      return null;
    }
    final cle =
        _foldAccents(word.toLowerCase()).replaceAll(RegExp("['’\\-]"), '');
    if (_motsDePhraseMixtes.contains(cle) ||
        _motsCadreNormalises.contains(_cleCadre(word)) ||
        estMotNeutre(word.toLowerCase()) ||
        _estStatut(word) ||
        _estToponymeSaint(word) ||
        verbesDeConsigne.contains(word.toLowerCase()) ||
        communesGrandes.contains(_cleCommune(word))) {
      return null;
    }
    if (match.start > 0) {
      final avantMot = head[match.start - 1];
      if (!RegExp(r'[ \t\n\r  (\[:;"«]').hasMatch(avantMot)) {
        return null;
      }
    }
    final avant = head.substring(0, match.start);
    final finAvant = avant.length > _fenetreFinAdresse
        ? avant.substring(avant.length - _fenetreFinAdresse)
        : avant;
    if (_finDAdresseOuDEtablissement.hasMatch(finAvant)) return null;
    return _WordSpan(debut + match.start, debut + match.start + word.length);
  }

  /// Patronyme avant « NOM , Prénom » (espace avant la virgule), ou `null`
  /// (P2-398).
  ///
  /// Pourquoi une entité à part : la sonde sur #720 (140 régressions) a montré
  /// qu'un nom élargi jusqu'au prénom chevauche l'établissement ou l'adresse
  /// voisine (« Clinique des Lilas⏎GARDE , Hélène »), et la résolution des
  /// chevauchements écarte l'ensemble, prénom compris. Ici l'entité du prénom
  /// reste celle de `main` ; le patronyme est un candidat de plus, retenu
  /// seulement s'il ne touche aucun autre candidat (voir [detect]). Le pire cas
  /// est « comme `main` » : le prénom n'est jamais retiré.
  static _WordSpan? _matchPrevVirguleEspacee(
      String text, int prenomDebut, int prenomFin) {
    final fin = prenomFin + 40 < text.length ? prenomFin + 40 : text.length;
    final phraseContinue =
        !_apresPrenomVirgule.hasMatch(text.substring(prenomFin, fin));
    final debut = prenomDebut > _fenetreMotPrecedent
        ? prenomDebut - _fenetreMotPrecedent
        : 0;
    final head = text.substring(debut, prenomDebut);
    final match = _nomVirguleEspace.firstMatch(head);
    if (match == null) return null;
    final word = match.group(1)!;
    if (_isExcludedAcronym(word) ||
        RegExp('^(?:$_avantVirgule)\$').hasMatch(word)) {
      return null;
    }
    if (match.start > 0) {
      final avantMot = head[match.start - 1];
      if (!RegExp(r'[ \t\n\r\u00A0\u202F(\[:;"«]').hasMatch(avantMot)) {
        return null;
      }
    }
    if (phraseContinue &&
        !_patronymeEnCapitalesAdmis(word, head.substring(0, match.start))) {
      return null;
    }
    return _WordSpan(debut + match.start, debut + match.start + word.length);
  }

  /// Vrai pendant que [_candidatsVoisins] interroge d'autres détecteurs : le
  /// détecteur d'adresses rappelle [NameDetector] sur des fenêtres du texte, et
  /// ce rappel ne doit ni boucler ni voir le patronyme de P2-377 (il garde la
  /// vue de `main`). Drapeau de réentrance, sans effet hors de l'appel :
  /// la détection est synchrone.
  static bool _enVerification = false;

  /// Plages que les autres détecteurs de texte retiendraient sur [text] :
  /// adresse, établissement, courriel, téléphone, identifiants, date de
  /// naissance, numéros à clé. Sert à ne jamais poser le patronyme de P2-377
  /// sur un autre candidat, quel que soit son type.
  static List<(int, int)> _candidatsVoisins(String text) {
    const detecteurs = <EntityDetector>[
      AdresseDetector(),
      EtablissementDetector(),
      EmailDetector(),
      TelephoneDetector(),
      IdentifiantDetector(),
      DateNaissanceDetector(),
      MinusculesRecapitaliseDetector(AdresseDetector(), communesSeules: true),
      MinusculesRecapitaliseDetector(EtablissementDetector(), bornerFin: true),
      NirDetector(),
      RppsDetector(),
      IbanDetector(),
      InsDetector(),
    ];
    final plages = <(int, int)>[];
    _enVerification = true;
    try {
      for (final d in detecteurs) {
        for (final e in d.detect(text)) {
          plages.add((e.start, e.end));
        }
      }
    } finally {
      _enVerification = false;
    }
    return plages;
  }

  static bool _touche(List<(int, int)> plages, _WordSpan mot) {
    for (final (a, b) in plages) {
      if (a < mot.end && mot.start < b) return true;
    }
    return false;
  }

  /// Vrai si [word], en capitales et suivi d'une phrase qui continue, se lit
  /// comme un patronyme (P2-377). [avant] est le texte qui précède [word].
  ///
  /// Trois refus, qui rendent le comportement de `main` : un mot courant, un
  /// sigle ou une commune de grande ville (« SAMU, Marc doit… »,
  /// « BESANÇON, Marc est arrivé ») ; la fin d'une adresse (« 12 RUE DES
  /// LILAS, Marc… », « 25000 BESANÇON, Marc… ») ; la fin d'un établissement ou
  /// d'un service (« EHPAD LES TILLEULS, Marie… », « Service GÉRIATRIE, … »).
  /// Pourquoi : le détecteur d'adresses ou d'établissements couvre déjà ces
  /// mots ; un nom qui les chevauche fait perdre l'une des deux entités à la
  /// résolution des chevauchements, et c'est le prénom ou le début de
  /// l'adresse qui reste en clair (sonde sur #677).
  static bool _patronymeEnCapitalesAdmis(String word, String avant) {
    if (!_estEnCapitales(word)) return false;
    if (_motsCadreNormalises.contains(_cleCadre(word)) ||
        estMotNeutre(word.toLowerCase()) ||
        communesGrandes.contains(_cleCommune(word))) {
      return false;
    }
    final fin = avant.length > _fenetreFinAdresse
        ? avant.substring(avant.length - _fenetreFinAdresse)
        : avant;
    return !_finDAdresseOuDEtablissement.hasMatch(fin);
  }

  /// Forme de comparaison des mots-cadres : sans accent, en capitales, sans
  /// apostrophe ni tiret (« AUJOURD'HUI », « APRÈS-MIDI », « WEEK-END »).
  static String _cleCadre(String mot) => _foldAccents(mot.toLowerCase())
      .toUpperCase()
      .replaceAll(RegExp("['’\\-]"), '');

  static final Set<String> _motsCadreNormalises = {
    for (final m in _motsCadreCapitales) _cleCadre(m),
    for (final m in _motsVoisinsNeutres) _cleCadre(m),
  };

  /// Fenêtre (en caractères) examinée avant le mot pour y chercher le début
  /// d'une adresse ou d'un établissement.
  static const int _fenetreFinAdresse = 120;

  static String _variantesDeCasse(Iterable<String> mots) {
    final vus = <String>{};
    for (final m in mots) {
      vus
        ..add(m)
        ..add(m.toUpperCase())
        ..add(m[0].toUpperCase() + m.substring(1));
    }
    return vus.map(RegExp.escape).join('|');
  }

  static const List<String> _typesDeVoie = [
    'rue', 'avenue', 'boulevard', 'chemin', 'impasse', 'allée', 'allee', //
    'place', 'route', 'quai', 'square', 'passage', 'cours', 'lotissement', //
    'chaussée', 'chaussee', 'faubourg', 'esplanade', 'villa', 'hameau', //
    'cité', 'cite', 'av', 'ave', 'bd', 'bvd', 'rte', 'fbg', 'imp', //
    'sentier', 'ruelle', 'traverse', 'venelle', 'parvis', 'promenade', //
    'montée', 'montee', 'clos', 'lieu-dit', 'lieudit', //
  ];

  /// Mots qui ouvrent un établissement ou un service (« Service GÉRIATRIE »)
  /// en plus de [etablissementKeywords].
  static const List<String> _motsDeStructure = [
    'service', 'pôle', 'pole', 'unité', 'unite', 'secteur', 'département', //
    'departement', 'bâtiment', 'batiment', 'cabinet', 'pharmacie', //
    'collège', 'college', 'école', 'ecole', 'mairie', 'association', //
    'hôtel', 'hotel', 'ville', 'commune', //
  ];

  /// Mot, particule ou mot en casse de titre qui peut continuer un nom de rue,
  /// de commune ou d'établissement.
  static final String _suiteDeNomDeLieu =
      "(?:(?:de|du|des|la|le|les|sur|sous|en|aux|au|et|l['’]|d['’])|$_cap)";

  /// Fin d'une adresse ou d'un établissement juste avant le mot examiné :
  /// - un code postal puis, au plus, quelques mots (« 25000 LE HAVRE ») ;
  /// - un numéro puis un type de voie, ou un type de voie en capitales ou en
  ///   casse de titre (« Rue », « AVENUE »), puis le nom de la voie ;
  /// - un mot d'établissement ou de structure, puis son nom. Un mot en
  ///   minuscules seul (« au cours de ») ne suffit pas pour une voie.
  static final RegExp _finDAdresseOuDEtablissement = RegExp(
    '(?:'
    '(?:^|[^\\w])\\d{5}$_h+(?:$_suiteDeNomDeLieu$_h+){0,4}'
    '|'
    '(?:^|[^\\w])(?:\\d{1,4}(?:bis|ter|quater|[a-dA-D])?$_h+'
    '(?:${_variantesDeCasse(_typesDeVoie)})'
    '|(?:${_variantesDeCasse(_typesDeVoie).split('|').where((v) => v[0] != v[0].toLowerCase()).join('|')}))'
    '\\.?$_h+(?:$_suiteDeNomDeLieu$_h+){0,5}'
    '|'
    '(?:^|[^\\w])(?:${_variantesDeCasse([
          ...etablissementKeywords,
          ..._motsDeStructure
        ])})$_h+(?:$_suiteDeNomDeLieu$_h+){0,5}'
    ')\$',
  );

  /// Mot de 2 lettres ou plus entièrement en capitales (tirets admis).
  static bool _estEnCapitales(String word) =>
      word.length >= 2 &&
      word == word.toUpperCase() &&
      word != word.toLowerCase();

  /// Mots en capitales qui ouvrent une phrase sans être un patronyme
  /// (« URGENT, Marc doit rappeler ») : refusés quand la phrase continue.
  static const Set<String> _motsCadreCapitales = {
    'URGENT',
    'URGENCE',
    'ATTENTION',
    'IMPORTANT',
    'RAPPEL',
    'NB',
    'PS',
    'INFO',
    'INFORMATION',
    'NOTE',
    'ALERTE',
    'AVIS',
    'MERCI',
    'BONJOUR',
    'BONSOIR',
    'OK',
    'OUI',
    'NON',
    'DONC',
    'ENSUITE',
    'PUIS',
    'ENFIN',
    'AUJOURD',
    'HIER',
    'DEMAIN',
    'LUNDI',
    'MARDI',
    'MERCREDI',
    'JEUDI',
    'VENDREDI',
    'SAMEDI',
    'DIMANCHE',
    'MATIN',
    'SOIR',
    'CONFIDENTIEL',
    // Mots du soin et mots courants (sonde sur #677) : sigles, moments,
    // documents, services. Refusés quand la phrase continue.
    'SAMU', 'SMUR', 'RAS', 'VU', 'FAIT', 'RDV', 'TEL', 'CR', 'TODO', 'RV', //
    'AUJOURDHUI', 'APRES-MIDI', 'MIDI', 'NUIT', 'MATINEE', 'SOIREE', //
    'WEEK-END', 'WEEKEND', 'JOUR', 'SEMAINE', 'MOIS', 'ANNEE', //
    'JANVIER', 'FEVRIER', 'MARS', 'AVRIL', 'MAI', 'JUIN', 'JUILLET', //
    'AOUT', 'SEPTEMBRE', 'OCTOBRE', 'NOVEMBRE', 'DECEMBRE', //
    'SORTIE', 'ENTREE', 'ADMISSION', 'ACCUEIL', 'TRANSFERT', 'RETOUR', //
    'OBJET', 'CONSIGNE', 'CONSIGNES', 'TRANSMISSION', 'TRANSMISSIONS', //
    'SUITE', 'BILAN', 'VISITE', 'REPAS', 'TRAITEMENT', 'SOINS', 'SOIN', //
    'MEDECIN', 'EQUIPE', 'BLOC', 'FAMILLE', 'CHUTE', 'PRIORITE', //
    'DOSSIER', 'COMPTE', 'RENDU', 'OBSERVATION', 'EVOLUTION', 'SYNTHESE', //
    'ORDONNANCE', 'COURRIER', 'MESSAGE', 'REMARQUE', 'RESUME', 'MOTIF', //
    'GERIATRIE', 'PSYCHIATRIE', 'CARDIOLOGIE', 'PEDIATRIE', 'NEUROLOGIE', //
    'URGENCES', 'REANIMATION', 'CHIRURGIE', 'MEDECINE', 'RADIOLOGIE', //
    'ONCOLOGIE', 'SERVICE', 'POLE', 'UNITE', 'SECTEUR', //
    // Titres de rubrique, sigles de structure et communes proches (2e rapport
    // de la sonde sur #677) : un mot du texte de soin devant « , Prénom » reste
    // lisible, comme sur `main`.
    'DIAGNOSTIC', 'CONCLUSION', 'ANTECEDENTS', 'EXAMEN', 'PLAN', 'CADRE', //
    'INTERNE', 'PATIENT', 'RESIDENT', 'USAGER', 'CONTEXTE', 'DEMANDE', //
    'PROJET', 'COMPORTEMENT', 'SOMMEIL', 'DOULEUR', 'TOILETTE', //
    'DESTINATAIRE', 'COPIE', 'PJ', 'CMP', 'CATTP', 'HDJ', 'SSR', 'USLD', //
    'EMG', 'DOLE', 'VESOUL', 'PONTARLIER', 'FRANCE', 'HUMEUR', //
    'ALIMENTATION', 'HYGIENE', 'PRESENTS', 'ORDRE', 'DATE', 'LIEU', //
    'HEURE', 'NOTA', 'REF', 'APPEL', 'REUNION', 'STAFF', 'PSY', 'KINE', //
    'AIDE', 'PROTOCOLE', 'CONTROLE', //
  };

  static const int _fenetreMotPrecedent = 400;

  static final RegExp _ecart = RegExp('$_h+');
}

final class _WordSpan {
  const _WordSpan(this.start, this.end);
  final int start;
  final int end;
}

/// Plages du texte déjà réservées par une entité (P2-48). Un masque par caractère
/// plutôt qu'une liste de plages parcourue à chaque mot candidat, qui rendait la
/// détection quadratique avec des milliers de mentions. Même sémantique : deux
/// plages se recouvrent si elles partagent au moins un caractère.
final class _Reserve {
  _Reserve(int length) : _pris = Uint8List(length);

  final Uint8List _pris;

  void add(int start, int end) {
    for (var i = start; i < end; i++) {
      _pris[i] = 1;
    }
  }

  bool overlaps(int start, int end) {
    for (var i = start; i < end; i++) {
      if (_pris[i] != 0) return true;
    }
    return false;
  }
}
