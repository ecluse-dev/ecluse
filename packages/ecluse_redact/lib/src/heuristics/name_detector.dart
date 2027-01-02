import 'dart:async';
import 'dart:math' show max, min;
import 'dart:typed_data';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;
// P2-1466 : la table des prénoms rares, lue en src faute d'accès public.
// ignore: implementation_imports
import 'package:ecluse_reference/src/prenoms_effectifs_integres.dart'
    show prenomsRaresIntegres;

import 'adresse_detector.dart';
import 'casse.dart';
import 'communes_grandes.dart';
import 'communes_par_departement.dart';
import 'date_naissance_detector.dart';
import 'email_detector.dart';
import 'identifiant_detector.dart';
import 'minuscules_recapitalise_detector.dart';
import 'telephone_detector.dart';
import 'etablissement_detector.dart';
import 'etablissement_keywords.dart';
import 'homonymes_patronymes.dart';
import 'fonction_apres_tabulation.dart';
import 'french_first_names.dart';
import 'initiale_libelle_detector.dart';
import 'metier_patronyme_detector.dart';
import 'mot_courant.dart';
import 'mots_neutres.dart';
import 'nom_minuscules_detector.dart';
import 'noms_communs_sujet.dart';
import 'prenom_insee_detector.dart';
import 'tableau_csv.dart';
import 'verbes_conjugues.dart';
import 'vocabulaire_ambigu.dart';
import '../drapeaux.dart';
import '../prolongation_particule.dart';
import 'vocabulaire_courant.dart';

/// Clé de zone : la relecture « Œ » → « É » (P2-973) est éteinte dans cette
/// zone (lecture « sans ma règle »).
final Object _cleSansOe = Object();

/// Clé de zone du témoin de la relecture « Œ ».
final Object _cleTemoinOe = Object();

/// Témoin : mis à vrai quand la relecture « Œ » a ajouté au moins un nom.
class TemoinOe {
  bool appliquee = false;
}

/// Vrai dans une lecture qui ne relit pas les noms à « Œ » (P2-1035).
bool get relectureOeEteinte => drapeau(_cleSansOe) == true;

/// [lecture], en notant dans [temoin] si la relecture « Œ » a ajouté un nom.
Future<T> avecTemoinOe<T>(TemoinOe temoin, Future<T> Function() lecture) =>
    runZoned(lecture, zoneValues: {_cleTemoinOe: temoin});

/// [lecture] sans la relecture « Œ ».
Future<T> sansRelectureOe<T>(Future<T> Function() lecture) =>
    runZoned(lecture, zoneValues: {_cleSansOe: true});

/// Clé de zone : aucun mot grammatical n'est repris comme nom (P2-1105).
final Object _cleSansReprise = Object();

/// Vrai dans la lecture « sans reprise des mots grammaticaux » (P2-1105).
bool get repriseGrammaticaleEteinte => drapeau(_cleSansReprise) == true;

/// [lecture] sans reprise d'un mot grammatical appris comme nom.
Future<T> sansRepriseGrammaticale<T>(Future<T> Function() lecture) =>
    runZoned(lecture, zoneValues: {_cleSansReprise: true});

/// P2-1105 : vrai si [mot] ne doit pas être repris dans la lecture courante.
/// Les marques d'un patronyme d'état (caractères de contrôle) sont ignorées.
bool repriseEcartee(String mot) {
  var i = 0;
  while (i < mot.length && mot.codeUnitAt(i) < 0x20) {
    i++;
  }
  return NameDetector.estGrammatical(mot.substring(i)) &&
      repriseGrammaticaleEteinte;
}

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
  const NameDetector({this.knownSurnames = const {}}) : _sansVveFratrie = false;

  const NameDetector._(this.knownSurnames, this._sansVveFratrie);

  final Set<String> knownSurnames;

  /// Vrai pour la lecture sans la règle « Vve » et « fratrie » : un champ, pas
  /// une variable modifiable, pour que la mémoire des lectures ne confonde pas
  /// les deux (P2-1081).
  final bool _sansVveFratrie;

  /// Un détecteur de relecture, qui lit avec les mêmes règles que celui-ci.
  NameDetector _relecteur(Set<String> patronymes) =>
      NameDetector._(patronymes, _sansVveFratrie);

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
  static const String _cap = "[$_majuscules][\\wÀ-ſḀ-ỿ'’-]*";

  /// Contenu d'une classe de majuscules initiales (Latin-1 et Latin étendu A),
  /// partagé avec les gardes de [_contexteApres] : « Łukoszewin » et
  /// « Şahinoğlu » étaient vus par [_cap] mais pas par ces gardes (P2-619).
  static const String _majuscules =
      'A-ZÀ-ÖØ-ÞĀĂĄĆĈĊČĎĐĒĔĖĘĚĜĞĠĢĤĦĨĪĬĮİĲĴĶĹĻĽĿŁŃŅŇŊŌŎŐŒŔŖŘŚŜŞŠŢŤŦŨŪŬŮŰŲŴŶŸŹŻŽ';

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

  /// Prépositions qui, devant un prénom, ne font pas partie du nom (P2-990) :
  /// « Avec Germaine », « D'après Youssef ». Aucune n'est un patronyme du
  /// fichier de l'INSEE (un test le contrôle).
  static const Set<String> _prepositionsDeTete = {
    'avec', 'chez', 'par', 'après', "d'après", 'à', //
  };

  /// Celles qui sont aussi un patronyme : écartées seulement si un mot reste
  /// derrière le prénom pour porter le patronyme (« Selon Didier Poulmarch »).
  static const Set<String> _prepositionsHomonymes = {'selon', 'pour'};

  /// Mots de tête qui ne sont ni une clé ni une **partie** d'une clé des trois
  /// fichiers de l'INSEE (un test le contrôle) : « Ajoute Julie », « Aussi
  /// Julie » ne les prennent pas pour un patronyme (P2-1410, reprise en
  /// P2-1432 : « si », « mets » et « et » composent « SI AHMED » ou « DE
  /// METS » et restent masqués). Liste fermée, en minuscules.
  static const Set<String> motsDeTeteHorsNom = {
    'ajoute', 'contacte', 'préviens', 'vois', 'informe', 'relance', //
    'inscris', 'retire', 'invite', 'rappelle', 'prévois', 'envoie', //
    'transmets', 'joins', 'accompagne', 'reçois', 'signale', 'vérifie', //
    'ajoutez', 'notez', 'confirme', 'planifie', 'convoque', 'entre', //
    'envers', 'malgré', 'parmi', 'donc', 'quand', 'lorsque', //
    'aussi', "aujourd'hui", 'ainsi', 'alors', 'encore', 'bientôt', //
    'toujours', 'parfois', 'surtout', 'seulement', 'ici', 'peut-être', //
    'vraiment', 'également', 'notamment', 'exceptionnellement', //
    'autrement', 'cependant', 'pourtant', 'finalement', 'voici', //
  };

  static final RegExp _capitaleInitiale = RegExp('^[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ]');

  /// Étiquettes de cellule (actes et rôles) qu'une tabulation sépare d'un nom
  /// (P2-990). Liste fermée, **aucune n'est un patronyme** de l'INSEE : une
  /// colonne « Nom » devant une colonne « Prénom » n'est donc pas touchée.
  static const Set<String> _etiquettesDeCellule = {
    'toilette', 'pansement', 'pesée', 'stagiaire', 'remplaçant', //
    'remplaçante', 'kinésithérapie', 'ergothérapie', 'orthophonie', //
    'psychomotricité', 'astreinte', 'consultation', 'hospitalisation', //
  };

  /// Le mot [avant] le prénom [prenom] est un mot de la phrase ou une
  /// étiquette, pas un morceau du nom (P2-990).
  static bool _voisinHorsDuNom(String text, _WordSpan avant, Match prenom) {
    final mot = text
        .substring(avant.start, avant.end)
        .toLowerCase()
        .replaceAll('’', "'");
    if (_prepositionsDeTete.contains(mot)) return true;
    final suite = _matchNextCapitalizedWord(text, prenom.end);
    if (suite == null) return false;
    if (_prepositionsHomonymes.contains(mot)) {
      // Le mot de derrière doit s'écrire comme un patronyme à capitale
      // initiale : « POUR MARIE EST LÀ » garde « POUR », qui peut être un nom.
      return _capitaleInitiale.hasMatch(text.substring(suite.start, suite.end));
    }
    return _etiquettesDeCellule.contains(mot) &&
        text.substring(avant.end, prenom.start).contains('\t');
  }

  /// Ce qui, devant « Noël », dit la fête et non la personne.
  static final RegExp _devantUneFete = RegExp(
    r'(?<![\wÀ-ÿ])(?:(?:[Mm]arché|MARCHÉ|[Ff]êtes?|FÊTES?|[Cc]ongés?|CONGÉS?|'
    r'[Vv]acances|VACANCES|[Rr]epas|REPAS|[Vv]eille|VEILLE|[Rr]éveillon|'
    r'RÉVEILLON|[Ss]apin|SAPIN|[Gg]oûter|GOÛTER|[Dd]écorations|DÉCORATIONS)'
    r'[ \t\u00A0\u202F]+(?:de|DE|à|À)|[Ee]ntre|ENTRE)[ \t\u00A0\u202F]+$',
  );

  /// Derrière « entre », seule la suite « et le… » dit la fête : « entre Noël
  /// et Marie » nomme deux personnes.
  static final RegExp _etArticle = RegExp(
    r"[ \t\u00A0\u202F]+(?:et|ET)[ \t\u00A0\u202F]+(?:le|la|LE|LA|l['’]|L['’])",
  );

  /// « Noël » écrit comme une fête, sans autre indice de personne : ni
  /// civilité (déjà prise), ni patronyme derrière (P2-990).
  static bool _estUneFete(String text, Match mot) {
    final ecrit = mot.group(0)!;
    if (ecrit != 'Noël' && ecrit != 'NOËL') return false;
    if (_matchNextCapitalizedWord(text, mot.end) != null) return false;
    final debut = mot.start > 40 ? mot.start - 40 : 0;
    final devant =
        _devantUneFete.firstMatch(text.substring(debut, mot.start))?.group(0);
    if (devant == null) return false;
    return !devant.toLowerCase().startsWith('entre') ||
        _etArticle.matchAsPrefix(text, mot.end) != null;
  }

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

  /// Particule en minuscules puis capitale : « Julie de Fabre », « Julie
  /// d'Orval », « Julie van der Zelgof ».
  static final RegExp _suiteAParticule = RegExp(
    r'[ \t\u00A0\u202F]+(?:(?:de|du|des|van|von|del|della|di|da|ben|el)'
    r'(?:[ \t\u00A0\u202F]+(?:la|der|den))?[ \t\u00A0\u202F]+|'
    r"d['’])"
    r'(?=[A-ZÀ-Þ])',
  );

  /// Un prénom connu suivi d'un nom est une personne, même derrière « maladie
  /// de » (P2-1327) : « l'arrêt maladie de Julie Quorvaux » laissait le
  /// patronyme en clair. Un éponyme d'un seul mot (« Crohn », « Charcot-Marie »)
  /// n'est suivi d'aucun nom et reste lisible.
  static bool _suiviDUnNom(String text, Match prenom) {
    if (_gillesDeLaTourette.matchAsPrefix(text, prenom.start) != null) {
      return false;
    }
    if (_suiteAParticule.matchAsPrefix(text, prenom.end) != null) return true;
    final suite = _matchNextCapitalizedWord(text, prenom.end);
    // « maladie de Marie Actuellement » : un mot ordinaire n'est pas un nom.
    return suite != null &&
        !estMotCourant(_foldAccents(
            suite.group(0)!.split(_blancDansNom).last.toLowerCase()));
  }

  /// Le seul éponyme courant écrit « Prénom de Nom ».
  static final RegExp _gillesDeLaTourette = RegExp(
    r'gilles\s+de\s+la\s+tourette(?![\wÀ-ÿ])',
    caseSensitive: false,
  );

  /// Une ou plusieurs initiales de prénom avant un patronyme (P2-75) : « A. »,
  /// « J.-P. », « A. B. ». Après une civilité, elles font partie du nom : sans
  /// elles, « Dr A. Faure » masquait l'initiale et laissait « Faure ».
  static const String _initiales = '[A-ZÀ-Þ]\\.(?:-?[A-ZÀ-Þ]\\.)*$_h+';

  /// Mots qui suivent « Prof » sans nommer personne (P2-900) : qualités,
  /// fonctions et matières d'enseignement.
  static const String _apresProf =
      'Principale?|Titulaire|Rempla[cç]ante?|R[ée]f[ée]rente?|Certifi[ée]e?|'
      'Associ[ée]e?|Adjointe?|Stagiaire|Coordonnat(?:eur|rice)|Sp[ée]cialis[ée]e?|'
      '[ÉE]m[ée]rite|Documentaliste|Sport|EPS|SVT|Anglais|Fran[cç]ais|Espagnol|'
      'Allemand|Math[ée]matiques|Maths|Physique|Histoire|Musique|Philosophie|'
      'Technologie|Lettres';

  /// Autre titre juste derrière « Prof. » : la règle de ce titre s'applique, il
  /// n'est jamais lu comme le nom.
  static const String _titresApresProf =
      '(?:Dre?|Pr|M|Mme|Mlle)\\.|Docteure?|Monsieur|Madame';

  /// « Prof » abrégé, seule civilité derrière laquelle le nom est recoupé
  /// (P2-964) ; « Professeur » n'est pas concerné.
  static final RegExp _profAbrege = RegExp(r'^(?:Prof|PROF)(?![A-Za-z])');

  static final RegExp _blancDansNom = RegExp('$_h+');

  static final RegExp _finitParInitiales = RegExp('(?:$_initiales){0,3}');

  static final RegExp _particuleSeule = RegExp('^(?:$_particules)\$');

  /// Recoupe le nom lu derrière une civilité ou un titre (P2-964, P2-976).
  /// « Prof X⇥Mme Y » ne faisait
  /// qu'un empan : le dossier n'en apprenait aucun patronyme et laissait X et Y
  /// en clair dans la pièce suivante. Même défaut derrière « Dr », « M. »,
  /// « Mme » (« Dr X⇥Mme Y »).
  ///
  /// Rend les empans à masquer. Une civilité ou un titre suivi d'un nom arrête
  /// la lecture : sa position est rendue dans `reprise`, et [_civility] la relit.
  /// Si [auxTabulations] (« Prof » seul), une tabulation sépare aussi deux
  /// empans, tous deux masqués : la cellule suivante ne doit pas repasser en
  /// clair.
  static (List<(int, int)>, int?) _coupeNomDeTitre(
      String text, int debut, int fin,
      {required bool auxTabulations}) {
    final empans = <(int, int)>[];
    var ouvert = debut;
    final finInitiales =
        _finitParInitiales.matchAsPrefix(text, debut)?.end ?? debut;
    for (final blanc in _blancDansNom.allMatches(text.substring(debut, fin))) {
      final avant = debut + blanc.start;
      final apres = debut + blanc.end;
      if (apres <= finInitiales) continue;
      final suivante = _civility.matchAsPrefix(text, apres);
      // « Dr Jean M. Dupont » : derrière un prénom, « M. » est une initiale.
      if (suivante != null &&
          (auxTabulations ||
              Interrupteurs.coupeTitre &&
                  (!text.startsWith('M.', apres) ||
                      !_estPrenomDeCellule(text
                          .substring(ouvert, avant)
                          .split(_blancDansNom)
                          .last)))) {
        if (!auxTabulations) Interrupteurs.coupeTitreAppliquee = true;
        return (empans..add((ouvert, avant)), apres);
      }
      if (!auxTabulations || !blanc.group(0)!.contains('\t')) continue;
      final dernierMot =
          text.substring(ouvert, avant).split(_blancDansNom).last;
      // « Prénom⇥Nom » est une seule personne : couper ferait perdre au
      // dossier le patronyme qu'il apprend aujourd'hui.
      if (_particuleSeule.hasMatch('$dernierMot ') ||
          _estPrenomDeCellule(dernierMot)) {
        continue;
      }
      empans.add((ouvert, avant));
      ouvert = apres;
    }
    return (empans..add((ouvert, fin)), null);
  }

  static final PrenomInseeDetector _prenomsDeReference =
      PrenomInseeDetector(PrenomsInsee.integre());

  static bool _estPrenomDeCellule(String mot) =>
      _looksLikeKnownFirstName(mot) ||
      _prenomsDeReference.estPrenom(normName(mot));

  static final RegExp _civility = RegExp(
    r'\b(?:M\.|Mrs\.?|Mr\.?|Ms\.?|Mme\.?|Mlle\.?|Mademoiselle|Monsieur|Madame|Mgr|'
    r'[Aa]bbé|Dre\.?|Dr\.?|Docteure|Docteur|Pr\.?|Professeure|Professeur|Maître|'
    r'Maitre|Me|'
    // P2-900 : « Prof. » (point facultatif). Devant un mot d'usage du métier
    // (« Prof. Principal », « Prof de Sport »), ce n'est pas une civilité.
    '(?:Prof|PROF)(?!\\.?$_h+(?:(?:de$_h+|d[\'’])?(?:$_apresProf)|'
    '$_titresApresProf)(?![\\wÀ-ÿ]))\\.?|'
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

  /// Listes « Mmes Prénom Nom, Prénom Nom » (P2-1832) : les mots que la liste
  /// de [_civilitePlurielle] laisse derrière le premier de chaque élément.
  /// Lecture **à part**, faite après toutes les autres par la façade : elle
  /// n'ajoute que sur les passages encore en clair et ne change rien à ce qui
  /// est lu ou appris sans elle. `apprendre` : le prénom est connu, le mot peut
  /// être repris et appris comme un patronyme.
  static List<({int start, int end, bool apprendre})> motsDeListe(String text) {
    final trouves = <({int start, int end, bool apprendre})>[];
    for (final match in _listeAPrenoms.allMatches(text)) {
      final groupe = match.group(1)!;
      final debutGroupe = match.end - groupe.length;
      var debutElement = 0;
      var apresPrenomNom = false;
      for (final separateur in [
        ..._entreElements.allMatches(groupe),
        null,
      ]) {
        final element =
            groupe.substring(debutElement, separateur?.start ?? groupe.length);
        final base = debutGroupe + debutElement;
        debutElement = separateur?.end ?? groupe.length;
        final mots = _uniteAt.allMatches(element).toList();
        if (mots.isEmpty) break;
        final prenomConnu = _looksLikeKnownFirstName(mots.first.group(0)!);
        bool peutEtreUnNom(String unite) {
          final mot = unite.split(_blancDansNom).last;
          final cle = _foldAccents(mot.toLowerCase());
          return _nomDerriereTitre(mot) &&
              !_joursEtMois.contains(cle) &&
              (prenomConnu ||
                  (!unite.startsWith('de ') &&
                      !estMotCourant(cle, aussiEs: true)));
        }

        // Après un élément « Prénom Nom », la liste d'origine s'est arrêtée :
        // le premier mot des éléments suivants est à lire aussi.
        if (apresPrenomNom && peutEtreUnNom(mots.first.group(0)!)) {
          trouves.add((
            start: base + mots.first.start,
            end: base + mots.first.end,
            apprendre: false,
          ));
        }
        var i = 1;
        for (; i < mots.length; i++) {
          if (!peutEtreUnNom(mots[i].group(0)!)) break;
          trouves.add((
            start: base + mots[i].start,
            end: base + mots[i].end,
            apprendre: prenomConnu,
          ));
        }
        if (mots.length > 1) apresPrenomNom = true;
        // Un mot qui n'est pas un nom ferme la liste.
        if (i < mots.length) break;
      }
    }
    return trouves;
  }

  static const String _blanc = r'[ \u00A0\u202F]';
  static const String _nomDeListe = '$_unite(?:$_blanc+$_unite){0,3}';
  static const String _separateurDeListe = '(?:$_h*,$_h*|$_h+(?:et|ou)$_h+)';
  static final RegExp _entreElements = RegExp(_separateurDeListe);
  static final RegExp _listeAPrenoms = RegExp(
    r'(?<![\wÀ-ÿ])(?:Mmes|Mlles|MM\.|Mesdames|Messieurs)'
    '$_h+'
    '($_nomDeListe(?:$_separateurDeListe$_nomDeListe){0,3})'
    // Une étiquette (« Tél : ») n'est pas un mot de la liste.
    '(?![\\wÀ-ÿ])(?!$_h*:)',
  );
  static const Set<String> _joursEtMois = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
    'septembre', 'octobre', 'novembre', 'decembre',
  };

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

  /// Indices fermés (P2-1774) : « Vve Pochet », « la fratrie Delorgue ». « Vve »
  /// désigne une personne ; derrière « fratrie » peut venir un participe
  /// (« fratrie Placée »), écarté à la lecture. « chez les » n'est pas lu :
  /// trop souvent un groupe (« chez les Aînés »).
  static final RegExp _cueVveFratrie = RegExp(
    '(?<![\\wÀ-ÿ])(Vve\\.?|VVE|[Ff]ratrie)'
    '$_h+'
    '(?!(?:${etablissementKeywords.join('|')})\\b)'
    '(?!(?:$_statutsAlt)(?![\\wÀ-ÿ]))'
    '($_cap(?:$_h+$_unite)?)',
  );

  static const Set<String> _joursSemaine = {
    'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche', //
  };

  /// Premier mot qui n'est jamais pris derrière « Vve » ou « fratrie » : jours,
  /// mois, pronoms et mots de réponse. Aucune particule : « Vve Le Goff ».
  static const Set<String> _jamaisApresVveFratrie = {
    ..._joursSemaine,
    'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', //
    'Septembre', 'Octobre', 'Novembre', 'Décembre',
    'Il', 'Ils', 'Elle', 'Elles', 'Merci', 'Oui', 'Non', 'Ce', 'Cette',
  };

  /// Réponses de formulaire et qualificatifs d'une fratrie ou d'un veuvage que
  /// le vocabulaire courant ignore (pilote sur #2480), sans accent.
  static const Set<String> _reponsesApresVveFratrie = {
    'au', 'aux', 'en', 'et', 'avec', 'sans', 'depuis', 'unique', 'deux',
    'trois', 'quatre', 'cinq', 'six', 'sept', 'huit', 'maternelle',
    'paternelle', 'complexe', 'jumeaux', 'jumelles', 'soudee', 'unie', 'neant',
    'inconnu', 'inconnue', 'veuve', 'aide', 'pension', 'fils', 'fille', //
    // Qualificatifs, moments et lieux d'une fratrie (sonde de #2480).
    'solidaire', 'fusionnelle', 'conflictuelle', 'adoptive', 'uterine',
    'consanguine', 'dysfonctionnelle', 'harmonieuse', 'tres', 'peu',
    'presente', 'vue', 'demain', 'paques', 'pouponniere', 'creche',
    'lieu-dit', 'maison', 'place',
    // Étiquettes de formulaire qui suivent, avec leur donnée.
    'tel', 'portable', 'port', 'nee', 'nir', 'nom', 'prenom', 'domicile',
    'domiciliation', 'tuteur', 'tutrice', 'chambre', 'dossier', 'age', //
  };

  /// Sigles du social et du soin, quand ils sont écrits en capitales. Un sigle
  /// sans voyelle (« NC », « MDPH ») est reconnu sans liste.
  static const Set<String> _siglesApresVveFratrie = {
    'RAS', 'APA', 'GIR', 'ASE', 'AAH', 'PCH', 'CAF', 'CHU', 'CCAS', 'UDAF',
    'SSIAD', 'EHPAD', 'AEMO', 'ITEP', 'IME', 'ESAT', 'MECS', 'OK', 'AED', //
    'PMI', 'PPE', 'GAP', 'OPP', 'JAF', //
  };

  /// Petits mots et étiquettes suivies de leur valeur (pilote sur #2480),
  /// sans accent. Les particules n'y sont pas : « Vve Le Gall ».
  static const Set<String> _motsEtEtiquettesApresVveFratrie = {
    'rien', 'non', 'a', 'qui', 'dont', 'mais', 'car', 'pour', 'avant',
    'chacun', 'tous', 'leur', 'selon', 'debut', 'bonne', 'autorite', //
    'mail', 'mob', 'fax', 'ipp', 'ins', 'ville', 'lieu', 'accueil', 'mesure',
    'bilan', 'orientation', //
  };

  /// Seuls, une civilité ou une abréviation ne nomment personne.
  static const Set<String> _abreviationsApresVveFratrie = {
    'mr', 'mme', 'mlle', 'dr', 'pr', 'me', 'st', 'ste', 'bd', 'av', 'ref', //
    'cie',
  };

  static final RegExp _voyelleDeSigle = RegExp('[AEIOUYÀÂÉÈÊËÎÏÔÙÛ]');

  /// [mot], derrière « Vve » ou « fratrie », est-il un mot d'usage, une réponse
  /// ou un sigle plutôt qu'un patronyme ? La particule (« Vve Le Goff ») n'est
  /// jamais écartée.
  static bool _motSansNomApresVveFratrie(String mot) {
    // « RPPS10004582135 », « Port06-12-… » : un numéro, pas un nom.
    if (mot.contains(RegExp(r'\d'))) return true;
    if (mot == mot.toUpperCase() &&
        mot.length > 1 &&
        (!_voyelleDeSigle.hasMatch(mot) ||
            _siglesApresVveFratrie.contains(mot))) {
      return true;
    }
    final cle = normName(mot).toLowerCase();
    if (_particulesCapitales.contains(cle.toUpperCase())) return false;
    return _reponsesApresVveFratrie.contains(cle) ||
        _motsEtEtiquettesApresVveFratrie.contains(cle) ||
        estMotCourant(cle);
  }

  /// Lien de parenté, puis deux mots à majuscule : « Son fils Priyan Aubvaux »
  /// (P2-1280). Un prénom absent des listes devant un patronyme inconnu partait
  /// en entier en clair. Le déterminant est exigé, et chacun des deux mots doit
  /// pouvoir être un nom ([_peutNommerUnProche]) : « Son fils Très Agité »
  /// reste lisible. Même ligne seulement.
  static final RegExp _parentePuisDeuxMots = RegExp(
    r'(?<![\wÀ-ÿ])(?:[Ss]on|[Ss]a|[Mm]on|[Mm]a|[Tt]on|[Tt]a|[Ll]eur|'
    r'[Vv]otre|[Nn]otre|[Ll]e|[Ll]a|[Uu]n|[Uu]ne)'
    '$_h+'
    r'(?:(?:petite?s?|grande?s?|arrière|beau|belle|demi)[- ])*'
    r'(?:fils|fille|frère|sœur|soeur|mari|époux|épouse|femme|compagne|'
    r'compagnon|concubine?|conjointe?|mère|père|neveu|nièce|oncle|tante|'
    r'cousine?|gendre|bru|maman|papa|filleule?|voisine?|amie?)'
    '(?:$_h+(?:aînée?|cadette?|jumeau|jumelle))?'
    '(?:$_h*,)?$_h+'
    '($_cap)$_h+((?:$_particules){0,3}$_cap)'
    r'(?![\wÀ-ÿ])',
  );

  static final RegExp _nomSuivantDeProche =
      RegExp('$_h+((?:$_particules){0,3}$_cap)(?![\\wÀ-ÿ])');

  static final RegExp _deuxPointsDerriere = RegExp('$_h*:');

  static bool _peutNommerUnProche(String unite) {
    final mot = unite.split(_blancDansNom).last;
    // « Son père Alzheimer sévère » : une maladie, pas un prénom.
    return _nomDerriereTitre(mot) &&
        !const {'alzheimer', 'parkinson'}.contains(mot.toLowerCase()) &&
        !estMotCourant(_foldAccents(mot.toLowerCase()), aussiEs: true);
  }

  /// Titre de fonction entre la civilité et le nom (P2-1238) : « Mme la
  /// Présidente Quorvaux », « M. le Bâtonnier Stelmont ». [_civility] écarte
  /// « le » et « la » (P2-77) : le nom partait en clair (187 sur 200 phrases
  /// inventées). La civilité est exigée ; le titre reste lisible. Même ligne
  /// seulement : après un saut de ligne vient souvent un intitulé.
  static final RegExp _civiliteTitreDeFonction = RegExp(
    r'(?<![\wÀ-ÿ])(?:M\.|Mme\.?|Mlle\.?|Monsieur|Madame|Me|Maître)'
    '$_h+(?:(?:le|la)$_h+|l[\'’])'
    r'(?:(?:[Pp]remier|[Pp]remière|[Vv]ice)(?:-|[ \t\u00A0\u202F]+))?'
    r'(?:[Pp]résidente?|[Bb]âtonni(?:er|ère)|[Pp]rocureure?|[Ss]ubstitut|'
    r'[Aa]vocate?(?:[ \t\u00A0\u202F]+générale?)?|[Jj]uge|[Cc]onseill(?:er|ère)|'
    r'[Gg]reffi(?:er|ère)|[Dd]oyen(?:ne)?|[Mm]aire|(?:[Ss]ous-[Pp]|[Pp])réf(?:et|ète)|'
    r'[Ss]énat(?:eur|rice)|[Dd]éputée?|[Mm]inistre|[Dd]irect(?:eur|rice)|'
    r'[Cc]ommissaire|[Ee]xperte?|[Mm]édiat(?:eur|rice)|[Cc]onciliat(?:eur|rice)|'
    r'[Rr]apporteure?|[Ii]nspect(?:eur|rice)|[Pp]roviseure?|[Rr]ect(?:eur|rice)|'
    r'[Nn]otaire|[Mm]agistrate?)'
    r'(?:[ \t\u00A0\u202F]+(?:[Rr]apporteure?|[Gg]énérale?))?'
    '$_h+'
    '($_unite(?:$_h+$_unite)?)',
  );

  /// « ME » en capitales puis un ou deux mots (P2-1328, reprise P2-1345) :
  /// « AYANT POUR AVOCAT ME QUORVAUX » partait en entier en clair, [_civility]
  /// ne lisant que « Me ». « ME » est aussi le pronom : [_meEstMaitre] exige un
  /// contexte.
  static final RegExp _meEnCapitales = RegExp(
    '(?<![\\wÀ-ÿ])ME$_h+'
    // Particule en capitales (« ME DE LA QUORVAUX ») ; « LE » et « LA » seuls
    // n'en sont pas : « ME LE TRANSMETTRE ».
    '((?:(?:DE|DU|VAN|VON|DI|DA)$_h+(?:(?:LA|DER|DEN)$_h+)?)?$_unite)'
    '(?:$_h+(?!(?:AU|AUX|ET|CONTRE|AVOCATE?S?|NOTAIRES?|BARREAU|'
    'CONSEIL|DU$_h+BARREAU)(?![\\wÀ-ÿ]))($_unite))?',
  );

  /// Ce qui, devant « ME », annonce un avocat ou un notaire.
  static final RegExp _avantMeProbable = RegExp(
    '(?<![\\wÀ-ÿ])(?:(?:par|avec|chez)$_h+|'
    '(?:avocate?s?|notaires?|bâtonnier|conseils?)(?:$_h*[:,])?$_h*|'
    '(?:assistée?s?|cabinet|étude)$_h+de$_h+)\$',
    caseSensitive: false,
  );

  static final RegExp _apresMeProbable = RegExp(
    '$_h*,?$_h*(?:avocate?|notaire|(?:au|du)$_h+barreau)(?![\\wÀ-ÿ])',
    caseSensitive: false,
  );

  /// « L’AVOCAT ME… », « SON NOTAIRE ME… » : un sujet, « me » est le pronom.
  /// Derrière « par », « avec », « chez » ou « pour » (« par son avocat Me X »),
  /// ce n'en est pas un.
  static final RegExp _sujetDevantMe = RegExp(
    '(?<![\\wÀ-ÿ])(?<!(?:par|avec|chez|pour)$_h{1,3})'
    '(?:l[’\']|(?:le|la|son|sa|mon|ma|notre|votre|leur|un|une|ce|cet)$_h+)'
    '(?:avocate?|notaire|bâtonnier|conseil)$_h+\$',
    caseSensitive: false,
  );

  /// « il finit par me… », « elle commence par me… ».
  static final RegExp _finirParMe = RegExp(
    '(?<![\\wÀ-ÿ])(?:fini[a-z]*|commenc[a-zé]*)$_h+par$_h+\$',
    caseSensitive: false,
  );

  static final RegExp _conseilDevantMe = RegExp(
    '(?<![\\wÀ-ÿ])conseils?$_h*:$_h*\$',
    caseSensitive: false,
  );

  /// Ce qui suit « ME » et qui est aussi un nom de l'Insee, donc absent de
  /// [vocabulaireCourant]. Sans accent.
  static const Set<String> _apresPronomMe = {
    'a', 'appelle', 'rappelle', 'dit', 'fait', 'demande', 'conseille', //
    'confirme', 'explique', 'indique', 'informe', 'annonce', 'assure',
    'signale', 'precise', 'propose', 'repond', 'ecrit', 'envoie', 'parle',
    'donne', 'remet', 'laisse', 'semble', 'parait', 'plait', 'convient',
    'reste', 'faut', 'manque', 'suffit', 'revient', 'tient', 'rend', 'voit',
    'doit', 'veut', 'peut', 'va', 'vient', 'dira', 'fera', 'le', 'la', 'les',
    'l', 'en', 'y', 'et', 'mr', 'mme', 'un', 'une', 'des', 'ce', 'ces', //
    // Infinitifs : « merci de me dire ».
    'dire', 'faire', 'communiquer', 'adresser', 'fournir', 'indiquer',
    'preciser',
    // « avec Me Demain » n'est pas un notaire.
    'demain', 'hier', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi',
    'samedi', 'dimanche', 'voici', 'revoila',
    // Champ vide (« Avocat : ME NÉANT ») : appris, il serait masqué partout.
    'neant', 'inconnu', 'nc', 'xxx', 'oui', 'non',
  };

  /// Second mot qui n'est pas la suite du nom : étiquette ou mot d'usage.
  static const Set<String> _jamaisSecondMot = {
    'demain', 'hier', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', //
    'samedi', 'dimanche', 'janvier', 'fevrier', 'mars', 'avril', 'juin',
    'juillet', 'aout', 'septembre', 'octobre', 'novembre', 'decembre',
    'depuis', 'tel', 'fax', 'merci', 'cedex', 'signe', 'present', 'ville',
    'me', 'madame', 'scp', 'selarl', 'selas', 'aarpi', 'huissier', //
    'tribunal', 'pour', 'rg', 'cs', 'bp', 'tj', 'cph',
    // Étiquette d'une donnée ou d'une adresse (sonde de #1960).
    'siret', 'rpps', 'nir', 'iban', 'finess', 'mail', 'ne', 'bat', 'quai',
    'bd', 'av', 'zac', 'zi', 'hlm', 'ld', 'res', 'fbg', 'imm',
  };

  /// Vrai si le « ME » de [m] est « Maître ». [apresUnMaitre] : la position qui
  /// suit le « ME Nom » précédent, pour « PAR ME X ET ME Y ».
  static bool _meEstMaitre(String text, Match m, int apresUnMaitre) {
    final cle =
        _foldAccents(m.group(1)!.split(_blancDansNom).last.toLowerCase());
    // Le pronom (« PAR ME RAPPELER », « AVOCAT ME DIT ») d'abord.
    if (_apresPronomMe.contains(cle) || estMotCourant(cle, aussiEs: true)) {
      return false;
    }
    if (apresUnMaitre >= 0 &&
        apresUnMaitre < m.start &&
        const {'et', 'ET'}
            .contains(text.substring(apresUnMaitre, m.start).trim())) {
      return true;
    }
    if (_apresMeProbable.matchAsPrefix(text, m.end) != null) return true;
    final devant = text.substring(m.start > 40 ? m.start - 40 : 0, m.start);
    if (!_avantMeProbable.hasMatch(devant) ||
        _sujetDevantMe.hasMatch(devant) ||
        _finirParMe.hasMatch(devant)) {
      return false;
    }
    // « CONSEIL : ME HYDRATER » : une consigne à l'infinitif.
    return !(_conseilDevantMe.hasMatch(devant) && _estInfinitif(cle));
  }

  /// [cle] sans accent : « reposer », « hydrater », d'un mot connu en « -e ».
  static bool _estInfinitif(String cle) {
    if (cle.length < 5 || !cle.endsWith('er')) return false;
    final base = cle.substring(0, cle.length - 1);
    return estMotCourant(base) || estVerbeConjugue(base);
  }

  /// « PAR ME QUORVAUX » (P2-1345). La lecture **complète** [lues] sans rien
  /// leur prendre : ce qu'elles masquent reste masqué à l'identique, et seuls
  /// les passages encore libres sont ajoutés.
  static List<DetectedEntity> _nomsDeMaitre(
      String text, List<DetectedEntity> lues) {
    if (!text.contains('ME')) return const [];
    final ajouts = <DetectedEntity>[];
    final appris = <String>{};
    List<bool>? pris;
    void ajoute(int debut, int fin) {
      final p = pris ??= () {
        final libre = List<bool>.filled(text.length, false);
        for (final e in lues) {
          libre.fillRange(e.start, e.end, true);
        }
        return libre;
      }();
      for (var i = debut; i < fin; i++) {
        if (p[i]) return;
      }
      p.fillRange(debut, fin, true);
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.9,
      ));
    }

    var apresUnMaitre = -1;
    for (final match in _meEnCapitales.allMatches(text)) {
      if (!_meEstMaitre(text, match, apresUnMaitre)) continue;
      final premier = match.group(1)!;
      final start = match.start + match.group(0)!.indexOf(premier, 2);
      // « ME QUORVAUX DEMAIN » : un mot ordinaire ne suit pas dans le nom.
      final second = match.group(2);
      final dernier = second == null
          ? null
          : _foldAccents(second.split(_blancDansNom).last.toLowerCase());
      final prendSecond = dernier != null &&
          !_jamaisSecondMot.contains(dernier) &&
          !estMotCourant(dernier);
      final end = prendSecond ? match.end : start + premier.length;
      apresUnMaitre = end;
      ajoute(start, end);
      // Seul le nom certain est repris ailleurs : le premier mot, et le second
      // derrière un prénom connu.
      appris.add(premier);
      if (prendSecond && frenchFirstNames.contains(premier.toLowerCase())) {
        appris.add(second!);
      }
    }
    for (final nom in appris) {
      final reprise = RegExp(
          '(?<![\\p{L}\\p{N}])${RegExp.escape(nom)}(?![\\p{L}\\p{N}])',
          caseSensitive: false,
          unicode: true);
      for (final m in reprise.allMatches(text)) {
        if (m.group(0)![0] != m.group(0)![0].toLowerCase()) {
          ajoute(m.start, m.end);
        }
      }
    }
    return ajouts;
  }

  /// Civilité ou titre en minuscules, ou « DR » (P2-1721) : une transmission
  /// tapée vite écrit « mme Zelgof », que [_civility] ne lit pas (199 sur 200
  /// patronymes inventés en clair, mesure P2-1714). La civilité reste lisible,
  /// comme dans « mme Sophie ». « 200 m. Ensuite » est une distance. Même
  /// ligne seulement.
  static final RegExp _civiliteBasDeCasse = RegExp(
    r'(?<![\wÀ-ÿ.’/'
    r"'"
    r'-])(?:dr\.?|DR|pr|mlle|mme|mr|(?<!\d[ \u00A0\u202F]?)m\.)'
    '$_h+(?:$_initiales){0,3}($_unite)(?:$_h+($_unite))?(?![\\wÀ-ÿ])',
  );

  /// Capitale puis minuscule ou apostrophe : un sigle (« IDE ») n'en est pas.
  static final RegExp _formeDeNom =
      RegExp('(?:^|[ \u00A0\u202F\'’])[$_majuscules](?:[a-zà-öø-ÿ]|[\'’])');

  /// Vrai si [unite], derrière [_civiliteBasDeCasse], peut être un nom. Plus
  /// strict que derrière « Mme » : « pr » veut aussi dire « pour » et « dr de
  /// Garde » ne nomme personne. Un patronyme homonyme d'un de ces mots ou
  /// d'une commune reste en clair, comme avant (`LIMITES.md`).
  static bool _nomDerriereBasDeCasse(String unite) {
    final mot = unite.split(_blancDansNom).last;
    final cle = _foldAccents(mot.toLowerCase());
    if (!_formeDeNom.hasMatch(mot)) return false;
    // Très portés, et pourtant aussi un mot (« blanc ») ou une commune.
    if (cle == 'roux' || cle == 'blanc') return true;
    return _nomDerriereTitre(mot) &&
        !estMotCourant(cle) &&
        !motsOrdinairesAussiNoms.contains(cle) &&
        !nomsCommunsSujet.contains(cle) &&
        !motsHomonymesDePatronymes.contains(cle) &&
        !_motsDesNeufAutresListes.contains(cle) &&
        !_apresCiviliteEcartes.contains(cle) &&
        !_communesDuReferentiel.contains(_cleCommune(unite));
  }

  /// Mots d'une transmission, d'un formulaire ou d'une institution qu'aucune
  /// des autres listes n'écarte. Sans accent.
  static const Set<String> _apresCiviliteEcartes = {
    'coordinateur', 'coordonnateur', 'liberal', 'present', 'repos', 'conge', //
    'urgent', 'interim', 'nouveau', 'nouvelle', 'bilan', 'traitant', //
    'remplacant', 'prescripteur', 'referent', 'astreinte', //
    'nom', 'prenom', 'date', 'naissance', 'age', 'sexe', 'taille', 'poids', //
    'adresse', 'chambre', 'lit', 'objet', 'motif', 'service', 'visite', //
    'prefecture', 'tribunal', 'caisse', 'mairie', 'agence', 'direction', //
    'region', 'departement', 'association', 'grade', //
    'paques', 'toussaint', 'ascension', 'printemps', 'ete', 'automne', //
    'hiver', 'ferie', //
  };

  /// Comme [_nomsDeMaitre] : ce que [lues] masque reste masqué à l'identique,
  /// seuls les mots encore libres s'ajoutent. Confiance 0,6 : un mot pris à
  /// tort derrière « pr » ou « dr » n'est pas appris par le dossier.
  static List<DetectedEntity> _nomsDerriereBasDeCasse(
      String text, List<DetectedEntity> lues) {
    final ajouts = <DetectedEntity>[];
    List<bool>? pris;
    void ajoute(int debut, int fin) {
      final p = pris ??= () {
        final occupe = List<bool>.filled(text.length, false);
        for (final e in lues) {
          occupe.fillRange(e.start, e.end, true);
        }
        return occupe;
      }();
      for (var i = debut; i < fin; i++) {
        if (p[i]) return;
      }
      p.fillRange(debut, fin, true);
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.6,
      ));
    }

    final appris = <String>{};
    for (final match in _civiliteBasDeCasse.allMatches(text)) {
      final premier = match.group(1)!;
      if (!_nomDerriereBasDeCasse(premier)) continue;
      final second = match.group(2);
      final debut = match.start + match.group(0)!.indexOf(premier, 1);
      ajoute(debut, debut + premier.length);
      appris.add(premier);
      if (second != null && _nomDerriereBasDeCasse(second)) {
        ajoute(match.end - second.length, match.end);
        appris.add(second);
      }
    }
    for (final nom in appris) {
      final reprise = RegExp(
          '(?<![\\p{L}\\p{N}])${RegExp.escape(nom)}(?![\\p{L}\\p{N}])',
          unicode: true);
      for (final m in reprise.allMatches(text)) {
        ajoute(m.start, m.end);
      }
    }
    return ajouts;
  }

  static final RegExp _complementDeTitre =
      RegExp('^(?:d[eu]s?[ \\t\\u00A0\\u202F]|d[\'’])');

  /// Mots qui qualifient un titre (« Député Européen ») sans être un nom, en
  /// plus de ceux que les autres listes écartent. Sans accent.
  static const Set<String> _suitesDeTitre = {
    'europeen', 'europeenne', 'delegue', 'deleguee', 'honoraire', 'national',
    'nationale', 'maritime', 'financier', 'financiere', 'antiterroriste',
    'referendaire', 'instructeur', 'enqueteur', 'auditeur', 'assesseur',
    'sortant', 'sortante', 'elu', 'elue', 'actuel', 'actuelle', 'ancien',
    'ancienne', 'municipal', 'municipale', 'presidente', 'president',
    'rapporteur', 'rapporteure', 'general', 'generale', 'soins', //
  };

  /// Vrai si [mot], derrière un titre de fonction, peut être un nom. Les
  /// communes sont admises : la civilité et le titre désignent une personne.
  static bool _nomDerriereTitre(String mot) {
    final cle = _foldAccents(mot.toLowerCase()).replaceAll('’', "'");
    return !_suitesDeTitre.contains(cle) &&
        !vocabulaireCourant.contains(cle) &&
        !MetierPatronymeDetector.pasUnNom.contains(cle) &&
        !MetierPatronymeDetector.motsNonPatronymes.contains(cle) &&
        !_motsGrammaticaux.contains(cle) &&
        !_civilitesEtTitres.contains(cle) &&
        _motDeContexteEstUnNom(mot, exclureCommunes: false);
  }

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

  /// Noms communs d'un libellé de formulaire (« Nom : DE LA SOCIÉTÉ », « Nom :
  /// DU PROJET »), sans accent et en minuscules (P2-520). **Invariant** : aucun
  /// n'est un nom ni un prénom des fichiers INSEE du dépôt
  /// (`patronymes_effectifs.tsv.gz`, `first_names_effectifs.tsv.gz`) ; un nom
  /// commun qui y figure (« domicile », « équipe », « commune », « patient »…)
  /// reste donc masqué derrière une chaîne de particules, comme un patronyme
  /// possible. `name_detector_chaine_particules_test.dart` le vérifie. Exposé
  /// pour ce seul test.
  static const Set<String> _nomsCommunsDeLibelle = {
    'societe', 'projet', 'contrat', 'entreprise', 'etablissement', 'soins',
    'famille', 'structure', 'association', 'organisme', 'residence',
    'administration', 'mutuelle', 'assurance', 'banque', 'employeur',
    'naissance', 'direction', 'gestion', 'protection', 'aide', 'tutelle',
    'curatelle', 'securite', 'sociale', 'emploi', 'logement', 'ressources',
    'facture', 'commande', 'livraison', 'cabinet', 'clinique', 'pharmacie',
    // Reprise de P2-520 (sonde de #894) : mots d'usage de formulaire et sigles
    // médico-sociaux, absents des fichiers INSEE (même invariant, même test).
    'piece', 'fichier', 'rubrique', 'document', 'liste', 'groupe', 'parents',
    'referent', 'beneficiaire', 'prestation', 'repas', 'mois', 'polyclinique',
    'tuteur', 'portable', 'nir', 'conjoint', 'produit', 'molecule',
    'medicament', 'code', 'enfants', 'protocole', 'rsa', 'dmp', 'pch', 'samu',
    'cmu', 'ccas', 'cnil', //
  };

  /// Voir [_nomsCommunsDeLibelle].
  static Set<String> get nomsCommunsDeLibellePourTest => _nomsCommunsDeLibelle;

  /// « Nom : » seul suivi d'un patronyme à particules en capitales (« VAN DER
  /// BERG », « DE LA TOUR »), P2-520. « Nom » seul est ambigu (« Nom :
  /// Aspirine ») et n'était retenu qu'au voisinage d'un « Prénom ». Une chaîne
  /// de particules suivie d'un mot en capitales est une forme de nom de famille,
  /// pas d'étiquette : elle est retenue sans « Prénom ».
  ///
  /// [debut, fin) est la valeur lue par [_champNom] (deux unités au plus) ;
  /// rend la fin de la valeur prolongée jusqu'au patronyme, ou `null` si la
  /// forme n'est pas celle-là. Tous les mots sont en capitales sur la même
  /// ligne ; le premier est une particule ; le dernier n'est ni une particule, ni
  /// un article élidé (« DE L'ÉTABLISSEMENT »), ni une étiquette ou un mot
  /// d'usage ([_motDeFormulaireOuDUsage], [_motsDUsage]). Règle qui n'AJOUTE que
  /// des entités. Ne lit que la forme, n'imprime aucune valeur.
  static int? _prolongeChaineDeParticules(String text, int debut, int fin) {
    final forme = RegExp("^[A-ZÀ-ÖØ-Þ][A-ZÀ-ÖØ-Þ'’-]*\$");
    final blancs = RegExp('[ \\t\u00A0\u202F]+');
    final mots = text.substring(debut, fin).split(blancs);
    if (mots.isEmpty || !_particulesCapitales.contains(mots.first)) {
      return null;
    }
    var fe = fin;
    // Jusqu'à trois mots de plus, tant que le dernier est une particule : « DE
    // LA » + « TOUR », « VAN DER » + « BERG ».
    for (var n = 0; n < 3 && _particulesCapitales.contains(mots.last); n++) {
      final m = _motEnCapitalesSuivant.firstMatch(text.substring(fe));
      if (m == null) return null;
      final mot = m.group(1)!;
      if (_debutDAdresseElectronique.hasMatch(text.substring(fe + m.start))) {
        return null;
      }
      mots.add(mot);
      fe += m.end;
    }
    if (mots.length < 2) return null;
    for (final m in mots) {
      if (!forme.hasMatch(m)) return null;
    }
    final dernier = mots.last;
    if (_particulesCapitales.contains(dernier) || dernier.length < 2) {
      return null;
    }
    if (RegExp("^[DL]['’]").hasMatch(dernier)) return null;
    final cle = _foldAccents(dernier.toLowerCase());
    if (_motDeFormulaireOuDUsage(dernier) ||
        _motsDUsage.contains(cle) ||
        _nomsCommunsDeLibelle.contains(cle)) {
      return null;
    }
    // Le mot suivant ne prolonge pas le nom : « Prénom », un autre libellé.
    return fe;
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

  /// Mot qui annonce une personne devant une initiale (P2-900) : « transmis à
  /// J. Marchetti », « avec A. Marchetti ». Sans lui, rien n'est lu : « A.
  /// Bilan » en tête de ligne, « salle B. Prévoir », « hépatite B. Contrôle »
  /// restent intacts.
  static final RegExp _initialeIntroduite = RegExp(
    '(?<![\\wÀ-ÿ\'’-])(?:[àÀ]|[Aa]vec|[Pp]ar|[Cc]hez|[Pp]our|[Dd]e|[Vv]u|[Rr]eçue?|'
    '[Rr]encontrée?|[Cc]ontacter|[Aa]ppeler|[Pp]révenir|[Ii]nformer|[Ee]nvers)'
    '$_h+$_initiale($_unite)(?![\\wÀ-ÿ])',
  );

  /// Ce qu'on lit derrière « envers A. » sans que ce soit quelqu'un (P2-1810).
  /// Liste fermée ; au pluriel là où le singulier est un patronyme (« Voisin »).
  static const Set<String> _groupesApresEnvers = {
    'personnel', 'soignants', 'soignantes', 'aidants', 'collègues', //
    'voisins', 'résidents', 'résidentes',
  };

  /// Initiale et patronyme sans mot introducteur, **sujet d'un verbe de
  /// personne** (P2-957) : « J. Marchetti a rappelé », « A. Marchetti est
  /// venue ». Liste fermée et étroite : une ponctuation de fin ne suffit pas
  /// (« vitamine D. Injection. »).
  static final RegExp _initialeSujet = RegExp(
    '(?<![\\wÀ-ÿ\'’-])$_initiale($_unite)(?=$_h+(?:'
    'a$_h+(?:rappelé|appelé|téléphoné|signalé|demandé|confirmé|indiqué|'
    'précisé|écrit|refusé|accepté|prévenu|laissé)|'
    'est$_h+(?:venu|passé|arrivé|parti|absent)e?|'
    'rappelle|appelle|demande|téléphone|viendra|passera|souhaite'
    ')(?![\\wÀ-ÿ]))',
  );

  /// « … et A. Durand » ou « …, A. Durand » derrière un nom ainsi reconnu.
  static final RegExp _initialeSuivante = RegExp(
    '(?:$_h*,$_h*|$_h+(?:et|ou)$_h+)$_initiale($_unite)(?![\\wÀ-ÿ])',
  );

  /// Mots courants des textes en capitales qui suivent la préposition « À »
  /// écrite avec un point. Liste **fermée** et courte : tout mot qui n'y est pas
  /// peut être un patronyme, et reste masqué (P2-1028, décision 279).
  static const String _motsApresAAccentue =
      'SEMAINE|Semaine|BILAN|Bilan|TRAITEMENT|Traitement|'
      'SURVEILLANCE|Surveillance|CONCLUSION|Conclusion|'
      'INTRODUCTION|Introduction|R[ÉE]UNION|R[ée]union|'
      'CONSULTATION|Consultation|CONSIGNES|Consignes|'
      'TRANSMISSIONS|Transmissions|PLANNING|Planning';

  /// Une initiale de prénom : « J. », « M.-L. ». « À. » n'en est pas une devant
  /// un mot de [_motsApresAAccentue] : « À À. SEMAINE » faisait prendre
  /// « SEMAINE » pour un patronyme, repris dans tout le texte (P2-1028). Devant
  /// tout autre mot elle le reste : « à À. Quorvaux » est masqué.
  static const String _initiale =
      '(?!À\\.$_h*(?:$_motsApresAAccentue)(?![\\wÀ-ÿ\'’-]))'
      '[A-ZÀ-Þ]\\.(?:-?[A-ZÀ-Þ]\\.)*$_h*';

  /// Mots courants qu'on lit derrière une lettre suivie d'un point sans qu'ils
  /// nomment personne (fin de phrase sur une lettre, section numérotée). Sans
  /// accent, en minuscules.
  static const Set<String> _apresInitialeNonNoms = {
    'bilan', 'traitement', 'surveillance', 'conclusion', 'introduction', //
    'alimentation', 'suivi', 'haute', 'basse', 'prevoir', 'controle', //
    'resultat', 'resultats', 'patient', 'patiente', 'resident', 'residente', //
    'reprise', 'retour', 'visite', 'transfusion', 'code', 'liste', 'puis', //
    'attendu', 'repos', 'soins', 'sortie', 'entree', 'rappel', 'merci', //
  };

  /// Terminaisons de noms communs (« Amélioration », « Pansement »).
  static final RegExp _finDeNomCommun =
      RegExp(r'(?:tion|sion|ment|ance|ence)$');

  /// [mot], lu derrière une initiale, peut-il être un patronyme ?
  static bool _patronymeApresInitiale(String mot) {
    final cle = _foldAccents(mot.toLowerCase());
    return mot.length >= 3 &&
        _estNomDePersonne(mot) &&
        !_apresInitialeNonNoms.contains(cle) &&
        !_finDeNomCommun.hasMatch(cle) &&
        !_estMotDeRole(mot) &&
        !estMotNeutre(mot.toLowerCase()) &&
        !_motsDeContexteNonNoms.contains(mot.toLowerCase()) &&
        !RegExp('^(?:$_debutsDePhrase)\$').hasMatch(mot);
  }

  /// [mot] peut-il être le patronyme d'un « Prénom I. Nom » (P2-1040) ? Un
  /// mot d'usage, de planning, de soin ou un jour ne l'est pas.
  static bool peutSuivreInitialeCentrale(String mot) {
    final cle = _foldAccents(mot.toLowerCase());
    return _patronymeApresInitiale(mot) &&
        !_estMotOrdinaire(cle) &&
        !_jamaisApresInitiale.contains(cle) &&
        !_moisPourTete.contains(cle) &&
        !_joursPourIntroducteur.contains(cle);
  }

  /// Patronyme d'un « Prénom I. Nom », ou `null` (P2-1040) : sans lui, la
  /// pièce suivante du dossier rendait le nom seul en clair. Un prénom de la
  /// liste écrite garde la prudence de P2-1029 : rien n'est appris derrière sa
  /// seule initiale, sans lettre ni particule étrangère.
  static String? _patronymeApresInitialeCentrale(List<String> mots,
      {required bool sousCivilite}) {
    if (mots.length < 3 || !_initialeSeule.hasMatch(mots[1])) return null;
    if (!sousCivilite &&
        _looksLikeKnownFirstName(mots.first) &&
        !PrenomInseeDetector.porteUnSigneEtranger(mots.join(' '))) {
      return null;
    }
    final dernier = mots.last;
    return peutSuivreInitialeCentrale(dernier) ? dernier : null;
  }

  static final RegExp _initialeCollee =
      RegExp(r'(?<!\p{L})\p{Lu}\.(?=\p{L})', unicode: true);

  static final RegExp _initialeSeule = RegExp(r'^\p{Lu}\.$', unicode: true);

  /// P2-1189 : derrière « Nom : » seul sur sa ligne, un mot d'état ou « Repas »
  /// écrit avec une majuscule est un patronyme : le champ le dit.
  static bool _motDeChampNom(String valeur) {
    final cle = valeur.toLowerCase();
    return (_estStatut(cle) || cle == 'repas') && valeur[0] != cle[0];
  }

  /// Civilité, puis « Absent » ou « Absente » à capitale, puis un verbe dont il
  /// est le sujet. Sans ce verbe, « Mme Absente ce jour » reste lisible. Les
  /// autres mots de [_statuts] restent signalés sans être masqués (P2-310).
  static final RegExp _civiliteStatutSujet = RegExp(
    '(?<![\\wÀ-ÿ-])(M\\.|Mme\\.?|Mlle\\.?|Monsieur|Madame|Mademoiselle|MME|MLLE|'
    'MONSIEUR|MADAME)$_h+'
    '(Absente?|ABSENTE?)'
    '(?=$_h+(?:a|est|était|sera|avait|vient|va|rappelle|appelle|demande|'
    'souhaite|refuse|se|s[\'’]|n[\'’])(?![\\wÀ-ÿ]))',
  );

  /// « Nom : » ou « Patronyme : » **seul sur sa ligne**, sans « Prénom » voisin
  /// (P2-899, décision 247) : la forme la plus ordinaire d'un formulaire
  /// sortait en clair. Variante étroite : l'étiquette ouvre la ligne (puce ou
  /// numéro admis), la valeur est sur la même ligne, à majuscule initiale, et
  /// rien d'autre ne la suit qu'une ponctuation de champ ou « né(e) ». Une
  /// étiquette vide ne prend jamais la ligne suivante. « nom: » en minuscules
  /// reste une clé de données (arbitrage du 27 octobre), jamais lue ici.
  static final RegExp _nomSeulSurSaLigne = RegExp(
    '^[ \\t>]*(?:(?:[-•*·–]|\\d{1,2}[.)])[ \\t]+)?'
    '(?:\\*\\*|__)?(?:Nom|NOM|Patronyme|PATRONYME)$_h*(?:\\*\\*|__)?:'
    '(?:\\*\\*|__)?$_h*$_valeurVide'
    '($_unite(?:$_h+(?!(?:Pr[ée]noms?|PR[ÉE]NOMS?)\\b)$_unite){0,2})'
    '(?=$_h*(?:\\.?\\r?\$|[,;|(]|[-–]$_h)|$_h+(?:(?:[Nn]ée|[Nn]é)(?![\\wÀ-ÿ])|\\t)|\t)',
    multiLine: true,
  );

  /// Titre sans « : » qui annonce une chose, sur la ligne qui précède
  /// « Nom : » : « Fiche produit », « Médicament ».
  static final RegExp _titreDeChose = RegExp(
    r'(?:^|\n)[ \t>#*]*(?:(?:[Ff]iche|[Rr]éférence)[ \t]+)?'
    r'(?:[Pp]roduit|[Mm]édicament|[Mm]atériel|[Ll]ogiciel|[Ff]ichier|'
    r'[Aa]rticle|[Éé]quipement|[Aa]pplication)[ \t*]*\r?\n$',
  );

  /// Choses qu'on range derrière « Nom : » (produits, logiciels, fichiers),
  /// sans accent et en minuscules. Liste fermée écrite d'après la langue : un
  /// nom de produit qui n'y est pas est masqué, c'est le coût connu (dans le
  /// doute on masque).
  static const Set<String> _chosesNommees = {
    'aspirine',
    'paracetamol',
    'doliprane',
    'efferalgan',
    'dafalgan',
    'ibuprofene',
    'amoxicilline',
    'metformine',
    'insuline',
    'morphine',
    'tramadol',
    'levothyrox',
    'kardegic',
    'lasilix',
    'previscan',
    'xarelto',
    'eliquis',
    'seresta',
    'xanax',
    'lexomil',
    'stilnox',
    'imovane',
    'risperdal',
    'haldol',
    'tercian',
    'loxapac',
    'depakote',
    'spasfon',
    'smecta',
    'forlax',
    'movicol',
    'gaviscon',
    'inexium',
    'mopral',
    'tahor',
    'crestor',
    'word',
    'outlook',
    'windows',
    'chrome',
    'firefox',
    'teams',
    'zoom',
    'doctolib',
    'planning',
    'classeur',
    'formulaire',
    'modele',
    'export',
    'sauvegarde',
    'annexe',
    'fauteuil',
    'deambulateur',
    'matelas',
    'thermometre',
    'tensiometre',
    'glucometre',
    // Services.
    'lingerie', 'restauration', 'animation', 'maternite', 'reanimation',
    'reeducation', 'logistique', 'maintenance', 'informatique', 'facturation',
    'admissions', 'hygiene', 'direction', 'secretariat', 'pharmacie',
    // Mots de formulaire : « Prenom » et « Demande » sont aussi des noms rares
    // de l'INSEE, laissés en clair ici comme avant P2-899.
    'prenom', 'demande',
  };

  /// Voir [_chosesNommees] ; pour son test seulement.
  static Set<String> get chosesNommeesPourTest => _chosesNommees;

  /// Spécialités et services (« Cardiologie », « Kinésithérapie ») : aucun nom
  /// de personne ne finit ainsi.
  static final RegExp _specialite =
      RegExp(r'(?:logie|iatrie|therapie|chirurgie)$');

  /// La valeur d'un « Nom : » seul désigne-t-elle une personne ? Un mot d'une
  /// liste de noms communs (dont aucun n'est un patronyme, invariant testé de
  /// ces listes) l'écarte où qu'il soit ; un mot de structure, de service ou
  /// d'établissement, seulement en tête : « Julie Maison » reste un nom.
  static bool _estNomDePersonne(String valeur) {
    if (RegExp(r'[\d_]').hasMatch(valeur)) return false;
    final mots = valeur
        .split(RegExp(r'[ \t\u00A0\u202F]+'))
        .where((m) => !_motDeLiaison(m))
        .toList();
    // Une particule seule (« NOM : DE ») n'est pas un nom.
    if (mots.isEmpty ||
        mots.last.length < 2 ||
        (mots.length == 1 &&
            _particulesCapitales.contains(mots.first.toUpperCase()))) {
      return false;
    }
    for (final brut in mots) {
      // « L'ÉTABLISSEMENT » se juge sans son article élidé.
      final mot = brut.replaceFirst(RegExp("^[DdLl]['’]"), '');
      final cle = _foldAccents(mot.toLowerCase());
      if (_chosesNommees.contains(cle) ||
          _specialite.hasMatch(cle) ||
          nomsCommunsSujet.contains(cle) ||
          _nomsCommunsDeLibelle.contains(cle) ||
          _motDeFormulaireOuDUsage(mot) ||
          _motsDUsage.contains(cle) ||
          _motsVoisinsNeutres.contains(mot.toLowerCase()) ||
          _estStatut(mot) ||
          (mot == mot.toUpperCase() && _isExcludedAcronym(mot))) {
        return false;
      }
    }
    final tete = mots.first.replaceFirst(RegExp("^[DdLl]['’]"), '');
    return !_estMotDEtablissement(tete) &&
        !_nonNoms.contains(tete) &&
        !_motsStructure.contains(tete) &&
        !MetierPatronymeDetector.pasUnNom
            .contains(_foldAccents(tete.toLowerCase()));
  }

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

  /// P2-1054 : second nom en capitales derrière « NÉE », « ÉPOUSE », « SON
  /// FILS », « SA SŒUR »… Ces tournures ne lisaient que les minuscules, ou rien :
  /// « MME VERDELLET ODILE NÉE LE GOFF » envoyait « LE GOFF » au LLM. Marqueur
  /// et nom en capitales seulement ; une particule ou une élision fait partie du
  /// nom. Le mot lu est écarté par [_estSecondNomEnCapitales].
  ///
  /// « NE » sans accent n'est pas lu : c'est la négation (« NE DÉMARRE PLUS »).
  ///
  /// Le mot derrière ces tournures est le plus souvent un mot courant (« SON
  /// MARI MÉCONTENT DU MENU »), d'où une seconde preuve : derrière une
  /// naissance ou une alliance, un nom déjà lu juste avant ou un « : » ;
  /// derrière une parenté, un nom qui finit la proposition ou que suit un verbe
  /// connu ([_suiteDeNom]).
  static final RegExp _secondNomCapitales = RegExp(
    r'(?<![\wÀ-ÿ])(?:(NÉE?|NEE|[ÉE]POUSE|[ÉE]P\.|VEUVE)|'
    '(?:SON|SA)$_h+(?:FILS|FILLE|S(?:Œ|OE)UR|FR[ÈE]RE|MARI|FEMME))'
    '(?![\\wÀ-ÿ\'’-])($_h*:)?$_h+'
    '((?!(?:NÉE?|NEE|ÉPOUSE|VEUVE)$_h)(?:(?:DE$_h+LA|VAN$_h+DER|LE|LA|DE|DU|DES|VAN|VON|DEL|DI|DA|EL|BEN)$_h+'
    "|[DL]['’])?"
    '([A-ZÀ-ÖØ-ÞŒ]{2,}(?:-[A-ZÀ-ÖØ-ÞŒ]{2,}){0,3}))'
    '(?![\\wÀ-ÿŒœ\'’-])',
  );

  /// Derrière « M’ » et « N’ », une consonne : « N’DIAYE », « M’BAREK ». Devant
  /// une voyelle ou un h, c'est un pronom (« SA FILLE M’APPELLE »).
  static const String _consonne = '[BCDFGJKLMNPQRSTVWXZ]';

  /// P2-1063 : les tournures de [_secondNomCapitales], devant un nom en « M’ »
  /// ou « N’ » qu'elle ne lit pas. Motif à part : ses entités ne sont posées
  /// qu'après toute la lecture (voir [_ajouteNomsComposes]).
  static final RegExp _secondNomEnMN = RegExp(
    r'(?<![\wÀ-ÿ])(?:(NÉE?|NEE|[ÉE]POUSE|[ÉE]P\.|VEUVE)|'
    '(?:SON|SA)$_h+(?:FILS|FILLE|S(?:Œ|OE)UR|FR[ÈE]RE|MARI|FEMME))'
    '(?![\\wÀ-ÿ\'’-])($_h*:)?$_h+'
    "([MN]['’](?=$_consonne)"
    '([A-ZÀ-ÖØ-ÞŒ]{2,}(?:-[A-ZÀ-ÖØ-ÞŒ]{2,}){0,3}))'
    '(?![\\wÀ-ÿŒœ\'’-])',
  );

  /// P2-1086 : « VEUVE DROUVIER » en tête de texte ou de ligne. Sans nom devant
  /// ni « : », [_secondNomCapitales] ne le lit pas, et le patronyme partait en
  /// clair. « DE », « DU » et « DES » ne sont pas lus ici : « VEUVE DE GUERRE »,
  /// « VEUVE DU MAIRE » nomment un état, pas une personne.
  static final RegExp _veuveEnTete = RegExp(
    '^$_h*(?:[-•*>]$_h*)?VEUVE$_h+'
    '((?:(?:VAN$_h+DER|LE|LA|VAN|VON|DEL|DI|DA|EL|BEN)$_h+'
    "|[DL]['’]|[MN]['’](?=$_consonne))?"
    '([A-ZÀ-ÖØ-ÞŒ]{2,}(?:-[A-ZÀ-ÖØ-ÞŒ]{2,}){0,3}))'
    '(?![\\wÀ-ÿŒœ\'’-])',
    multiLine: true,
  );

  /// P2-1123 : « APPEL DE LA VEUVE X CE MATIN ». L'article annonce une
  /// personne : la suite de la phrase n'a pas à le prouver, contrairement à
  /// [_veuveEnTete]. « DE », « DU » et « DES » restent non lus. Seule la
  /// tournure est consommée, le nom est lu en avant.
  static final RegExp _articleDevantVeuve = RegExp(
    '(?<![\\wÀ-ÿ\'’-])(?:LA|LE|AU|DU|CETTE|CE)'
    '$_h+(?:VEUVE|VEUF)$_h+'
    '(?=((?:(?:VAN$_h+DER|LE|LA|VAN|VON|DEL|DI|DA|EL|BEN)$_h+'
    "|[DL]['’]|[MN]['’](?=$_consonne))?"
    '$_motDeNomDouble(?:$_h+$_motDeNomDouble)?))',
  );

  static final RegExp _deDuDes = RegExp('(?:DE|DU|DES)$_h');

  /// Négation ou pronom réfléchi : le mot d'avant en est le sujet (« VEUVE
  /// DROUVIER NE DORT PAS »).
  static final RegExp _suiteDeSujet =
      RegExp(r"^[ \t]+(?:(?:NE|SE)(?![\wÀ-ÿ'’-])|[NS]['’])");

  /// Terminaisons d'adjectifs et d'états qui suivent « VEUVE » (« NONAGÉNAIRE »,
  /// « PARKINSONIENNE », « FRAGILE »). Coût : « LEMAIRE » reste en clair ici,
  /// comme avant P2-1086.
  /// Un participe (« RETRAITÉE », « HOSPITALISEE ») compte six lettres au moins :
  /// « LEE » est un nom.
  static final RegExp _finDEtatDeVeuve =
      RegExp(r'(?:AIRE|IENNE|ILE|TRICE|[A-ZÀ-Þ]{4}[EÉ]E)$');

  /// Adjectifs et états d'un écrit de soin derrière « VEUVE », sans accents.
  /// Liste fermée : un mot absent est tenu pour un nom.
  static final Set<String> _etatsDeVeuve = ('agee agitee aigrie aimante '
          'alerte alitee alerte amaigrie angoissee apathique apaisee aphasique '
          'asthmatique aveugle bavarde bretonne catholique centenaire civile '
          'confuse constipee contente coquette courtoise croyante curieuse '
          'delirante demente denutrie deprimee desorientee diabetique digne '
          'discrete douce dure elegante emue epileptique eploree epuisee '
          'faible fatiguee fatigable fiere fine fiable forte fortunee fragile '
          'frele froide gaie gourmande grabataire grande grasse grosse '
          'heureuse hypertendue immobile impotente inquiete invalide isolee '
          'jeune joviale joyeuse juive lasse lente libre lucide maigre malade '
          'marine mariee mefiante mere grand-mere arriere-grand-mere mince '
          'modeste morose muette musulmane mutique native naive nerveuse '
          'obese opposante paisible pale paralysee passive pauvre petite '
          'pieuse placide polie prudente ralentie recente remariee reservee '
          'riche robuste rurale sage sensible sereine serviable severe '
          'soignee sombre souriante sourde stoique tetue timide tranquille '
          'triste vaillante valide vegetarienne veuve vieille vigoureuse vive '
          'volontaire vulnerable pacs guerre caissiere couturiere cuisiniere '
          'fermiere infirmiere ouvriere suivie '
          'bordelaise lyonnaise bisontine francaise portugaise '
          'espagnole polonaise marocaine comtoise doloise belfortaine '
          'corse antillaise belge turque italienne algerienne '
          'tunisienne allemande anglaise marseillaise bmr dnid did '
          'dmla toc aeg sep mna aah cmu msa avc hta bpco irc apa gir '
          'aubergiste fleuriste concierge boulangere epiciere '
          'professeure lingere horlogere cremiere artisane nourrice '
          'commercante institutrice secretaire coiffeuse vendeuse '
          'cardiaque schizophrene alzheimer bougonne mignonne '
          'parkinson mapa nir iban rpps poids regime allergie '
          'allergies adresse telephone age date traitement diagnostic '
          'motif mutuelle medecin tuteur enfant enfants dialysee '
          'sportive')
      .split(' ')
      .toSet();

  /// P2-1086 (règle 2) : nom en deux mots derrière ces tournures, ou derrière
  /// « VEUVE » en tête de ligne. Les lectures précédentes s'arrêtaient au
  /// premier mot (« BEN HADJ SALEM » laissait « SALEM ») ou ne lisaient rien
  /// (« SA FEMME DOS SANTOS »). Seule la tournure est consommée : la suite est
  /// lue en avant, au plus quatre mots.
  static final RegExp _tournureDeNomDouble = RegExp(
    '(?:^$_h*(?:[-•*>]$_h*)?(VEUVE)'
    r'|(?<![\wÀ-ÿ])(?:(NÉE?|NEE|[ÉE]POUSE|[ÉE]P\.|VEUVE)|'
    '(?:SON|SA)$_h+(?:FILS|FILLE|S(?:Œ|OE)UR|FR[ÈE]RE|MARI|FEMME)))'
    '(?![\\wÀ-ÿ\'’-])(?:$_h*:)?$_h+'
    '(?=((?:$_motDeNomDouble)(?:$_h+$_motDeNomDouble){1,3}))',
    multiLine: true,
  );

  static const String _motDeNomDouble =
      '[A-ZÀ-ÖØ-ÞŒ]{2,}(?:-[A-ZÀ-ÖØ-ÞŒ]{2,}){0,3}(?![\\wÀ-ÿŒœ\'’@-])';

  /// Particules qui ouvrent un nom en deux ou trois mots. Elles sont masquées
  /// avec lui, mais jamais apprises seules : « DOS » est aussi le dos.
  static const Set<String> _ouvrentUnNomDouble = {
    'ABOU', 'AIT', 'AL', 'BEN', 'BOU', 'DA', 'DEL', 'DOS', 'EL', //
    'HADJ', 'HAJ', 'SAN',
  };

  /// Métiers et états qui suivent souvent un nom en capitales (« NÉE X
  /// MENUISIER »), sans accents. Ne sert qu'à ne PAS étendre un nom double :
  /// la sortie reste alors celle de la lecture précédente. Un patronyme de la
  /// liste en second mot reste en clair, comme avant.
  static final Set<String> _neProlongePasUnNom = ('agriculteur ambulancier '
          'animateur artisan assistant auxiliaire avocat boucher boulanger '
          'bucheron caissier cantonnier carreleur carrossier charpentier '
          'chauffeur chomeur cheminot coiffeur commercant comptable cuisinier '
          'dentiste docteur ebeniste educateur electricien eleveur employe '
          'enseignant etudiant facteur fleuriste fonctionnaire gardien '
          'gendarme infirmier ingenieur instituteur interimaire jardinier '
          'kine livreur macon magasinier manutentionnaire maraicher '
          'mecanicien medecin menuisier militaire musicien notaire ouvrier '
          'patissier paysan peintre pharmacien plombier policier pompier '
          'postier professeur retraite routier secretaire serrurier serveur '
          'soignant soudeur tailleur technicien vendeur veilleur veterinaire '
          'vigneron viticulteur '
          'agite alite allergique angoisse anxieux appareille autonome '
          'chauve chuteur confus curatelle dement denutri deprime enerve '
          'fragile fugueur fumeur gaucher gueri grincheux hemiplegique '
          'insuline invalide jovial lucide marcheur mutique nocturne opere '
          'parti perdu present rassure somnolent souriant stresse tremblant '
          'vegetarien volubile dormeur '
          'courbe droit plat raide rond saint sainte')
      .split(' ')
      .toSet();

  /// P2-1143 : qualificatifs d'un métier, sans accents. La règle ne fait
  /// qu'ajouter un masque : un mot de cette liste reste comme avant elle.
  static final Set<String> _qualificatifsDeMetier = ('adjoint agricole '
          'ambulant apprenti benevole bio communal diplome diplomee '
          'independant independante interimaire liberal liberale municipal '
          'municipale principal principale saisonnier saisonniere salarie '
          'stagiaire titulaire cerealier forestier frigoriste frontalier '
          'hospitalier laitier polyvalent territorial')
      .split(' ')
      .toSet();

  /// P2-1143 : tournure, métier, puis le patronyme (« VEUVE AGRICULTEUR X »,
  /// « NÉE BANQUIER, X », « SA SŒUR FLEURISTE⏎NÉE X »). Le métier prenait la
  /// place du nom, qui partait en clair. Un saut de ligne n'est franchi que
  /// vers un second marqueur : sans lui, la ligne suivante est un autre champ.
  /// Seule la tournure est consommée, le nom est lu en avant.
  static final RegExp _metierAvantLeNom = RegExp(
    r'(?<![\wÀ-ÿ])(?:(NÉE?|NEE|[ÉE]POUSE|[ÉE]P\.|VEUVE)|'
    '(?:SON|SA)$_h+(?:FILS|FILLE|S(?:Œ|OE)UR|FR[ÈE]RE|MARI|FEMME))'
    '(?![\\wÀ-ÿ\'’-])(?:$_h*:)?$_h+'
    '([A-ZÀ-ÖØ-Þ]{4,})(?![\\wÀ-ÿ\'’-])'
    '(?:$_h*,?$_h*\r?\n$_h*(?=(?:NÉE|NEE|ÉPOUSE|VEUVE)$_h)|$_h*,$_h*|$_h+)'
    '(?:(NÉE|NEE|ÉPOUSE|VEUVE)$_h+)?'
    '(?=((?:(?:DE$_h+LA|VAN$_h+DER|LE|LA|DE|DU|DES|VAN|VON|DEL|DI|DA|EL|BEN)'
    "$_h+|[DL]['’])?$_motDeNomDouble(?:$_h+$_motDeNomDouble){0,2}))",
  );

  static final RegExp _motColle = RegExp('$_h+($_motDeNomDouble)');

  /// Un autre mot du nom double suit la position [fin].
  static bool _precedeUnNom(String text, int fin) {
    final mot = _motColle.matchAsPrefix(text, fin)?.group(1);
    return mot != null &&
        (_ouvrentUnNomDouble.contains(mot) || _peutContinuerUnNom(mot));
  }

  static final RegExp _motsSepares = RegExp(_motDeNomDouble);

  /// Un mot qui peut continuer un nom : ni courant, ni un état.
  static bool _peutContinuerUnNom(String mot) =>
      _estSecondNomEnCapitales(mot) &&
      !_finDEtatDeVeuve.hasMatch(mot) &&
      !_etatsDeVeuve.contains(_foldAccents(mot.toLowerCase())) &&
      !_neProlongePasUnNom.contains(_foldAccents(mot.toLowerCase())) &&
      !_etiquettesEtSigles.contains(_foldAccents(mot.toLowerCase()));

  /// Décision 307, sondes de #1732 et #1735 : étiquettes de formulaire, sigles
  /// et mots d'usage qui suivent un métier ou « LA VEUVE » en capitales. Absents
  /// du fichier INSEE des patronymes ou, pour les sigles, jamais un nom de trois
  /// ou quatre lettres seul derrière ces tournures.
  static final Set<
      String> _etiquettesEtSigles = ('ddn dob nir ipp ins nda rpps '
          'insee matricule contact fax tel port portable mail code postal '
          'etage bat appt appartement batiment mdt pap ss bmi imc gir '
          'sncf edf ratp rsa urssaf cdi cdd tgv ptt asg uhr pasa unaf orl admr '
          'asv aspa dnr avs tisf caf cpam mdph ehpad ssiad had chu chs '
          'francilien urbain urbaine rural rurale maritime national nationale '
          'public publique cantonal fluvial international provisoire debutant '
          'debutante surde perseverant perseverante prevenue revenue recue '
          'endormie deambule partie arrivee sortie rentree')
      .split(' ')
      .toSet();

  /// Le nom lu derrière le métier, dans [suite] (position [debut] dans
  /// [text]) : un à trois mots qui ne sont ni courants, ni des états, et qui
  /// finissent la proposition. `null` sans cette preuve.
  static ({int debut, int fin, String dernier, bool simple})? _nomApresMetier(
      String text, int debut, String suite) {
    final compose = _nomComposeCapitales.matchAsPrefix(suite);
    final depuis = compose == null ? 0 : compose.end - compose.group(1)!.length;
    final mots = _motsSepares.allMatches(suite, depuis).toList();
    var n = 0;
    while (n < mots.length &&
        _peutContinuerUnNom(mots[n].group(0)!) &&
        !_qualificatifsDeMetier
            .contains(_foldAccents(mots[n].group(0)!.toLowerCase()))) {
      n++;
    }
    if (n == 0) return null;
    final fin = debut + mots[n - 1].end;
    if (!_suiteDeNom(text, fin) &&
        !_suiteDeSujet
            .hasMatch(text.substring(fin, min(fin + 8, text.length)))) {
      return null;
    }
    return (
      debut: debut,
      fin: fin,
      dernier: mots[n - 1].group(0)!,
      simple: compose == null && n == 1,
    );
  }

  /// Les mots d'un nom double lu dans [suite] (position [debut] dans [text]),
  /// vide sans preuve. Derrière une particule, un ou deux mots ; le second doit
  /// finir la proposition. Sans particule, deux ou trois mots qui finissent la
  /// proposition ; l'appelant exige en plus que le premier soit déjà lu comme
  /// un nom : « AGENT IMMOBILIER » a la même forme qu'un patronyme double.
  static List<({int debut, int fin, bool particule})> _nomDouble(
      String text, int debut, String suite) {
    final mots = _motsSepares.allMatches(suite).toList();
    bool finit(Match m) {
      final fin = debut + m.end;
      return _suiteDeNom(text, fin) ||
          _suiteDeSujet
              .hasMatch(text.substring(fin, min(fin + 8, text.length)));
    }

    var tete = 0;
    while (tete < 2 &&
        tete < mots.length &&
        _ouvrentUnNomDouble.contains(mots[tete].group(0))) {
      tete++;
    }
    var fin = tete;
    while (fin < mots.length &&
        fin - tete < (tete == 0 ? 3 : 2) &&
        _peutContinuerUnNom(mots[fin].group(0)!) &&
        (tete == 0 || fin == tete || finit(mots[fin]))) {
      fin++;
    }
    if (tete == 0
        ? fin < 2 ||
            mots.take(fin).any((m) => m.group(0)!.length < 3) ||
            !finit(mots[fin - 1])
        : fin == tete) {
      return const [];
    }
    return [
      for (var i = 0; i < fin; i++)
        (
          debut: debut + mots[i].start,
          fin: debut + mots[i].end,
          particule: i < tete
        ),
    ];
  }

  /// P2-1063 : nom en capitales qui commence par une élision ou une particule.
  /// Sa seconde mention se cherche en entier : le patronyme seul ne le
  /// retrouve pas (« L’HERMITE », « VAN DER X »).
  static final RegExp _nomComposeCapitales = RegExp(
    '(?:(?:(?:DE$_h+LA|VAN$_h+DER|LE|LA|DE|DU|DES|VAN|VON|DEL|DI|DA|EL|BEN)$_h+'
    "|[DL]['’]|[MN]['’](?=$_consonne))"
    '([A-ZÀ-ÖØ-ÞŒ]{2,}(?:-[A-ZÀ-ÖØ-ÞŒ]{2,}){0,3}))'
    '(?![\\wÀ-ÿŒœ\'’-])',
  );

  /// Le nom composé en tête de [value] (civilité ou titre écarté), ou `null` :
  /// un mot courant derrière la particule (« DE LA DIRECTION ») n'en fait pas
  /// un nom.
  static String? _nomComposeEnTete(String value) {
    var nom = value.trim();
    final blanc = nom.indexOf(RegExp(r'\s'));
    if (blanc > 0) {
      final premier = nom.substring(0, blanc);
      if (estCiviliteDeGenre(premier) ||
          _titresProfessionnels.contains(premier)) {
        nom = nom.substring(blanc).trimLeft();
      }
    }
    final lu = _nomComposeCapitales.matchAsPrefix(nom.toUpperCase());
    if (lu == null || !_estSecondNomEnCapitales(lu.group(1)!)) return null;
    return nom.substring(0, lu.end);
  }

  /// Toutes les positions où commence un nom composé, chevauchements compris :
  /// un seul parcours du texte, quel que soit le nombre de noms connus.
  static final RegExp _mentionComposee = RegExp(
    '(?<![\\wÀ-ÿŒœ\'’-])(?=(${_nomComposeCapitales.pattern}))',
    caseSensitive: false,
  );

  /// Forme de comparaison d'un nom composé : casse, apostrophe et blancs égaux.
  static String _cleCompose(String nom) =>
      nom.toLowerCase().replaceAll('’', "'").replaceAll(RegExp(r'\s+'), ' ');

  /// P2-1073 : un mot entier en capitales initiale, candidat à la mention d'un
  /// nom simple appris ailleurs.
  static final RegExp _motCandidat = RegExp(
    '(?<![\\wÀ-ÿŒœ\'’-])[A-ZÀ-ÖØ-ÞŒ][A-Za-zÀ-ÖØ-öø-ÿŒœ]+'
    '(?:-[A-ZÀ-ÖØ-ÞŒ][A-Za-zÀ-ÖØ-öø-ÿŒœ]+){0,3}'
    '(?![\\wÀ-ÿŒœ\'’-])',
  );

  /// P2-1073 : un seul mot, tout en capitales, qui peut être un second nom.
  static final RegExp _nomSimpleCapitales =
      RegExp(r'^[A-ZÀ-ÖØ-ÞŒ]{2,}(?:-[A-ZÀ-ÖØ-ÞŒ]{2,}){0,3}$');

  static bool _estNomSimpleAppris(String nom) =>
      _nomSimpleCapitales.hasMatch(nom) && _estSecondNomEnCapitales(nom);

  /// Marque d'une clé d'état qui ne sert qu'à [_ajouteNomsComposes] : elle
  /// n'égale aucun mot, les lectures ordinaires l'ignorent.
  static const String _marqueCompose = '\u0002';

  /// P2-1063 : les noms composés et leurs autres mentions, et ceux des seconds
  /// noms simples en capitales (P2-1073), ajoutés APRÈS toute la lecture. Aucune entité de [base] n'est retirée, élargie ni fusionnée :
  /// un dossier en apprend les mêmes noms. Seuls les caractères restés en clair
  /// d'une mention sont ajoutés, à confiance 0,5 (elle n'établit rien).
  List<DetectedEntity> _ajouteNomsComposes(
    String text,
    List<DetectedEntity> base,
  ) {
    final results = [...base];
    final connus = <String>{
      for (final nom in knownSurnames)
        if (_nomComposeEnTete(
                nom.startsWith(_marqueCompose) ? nom.substring(1) : nom)
            case final compose?)
          _cleCompose(compose),
      for (final e in base)
        if (e.type == EntityType.nom)
          if (_nomComposeEnTete(e.value) case final compose?)
            // En prose, « de la Plaine » n'est pas un nom en capitales.
            if (compose[0] == compose[0].toUpperCase()) _cleCompose(compose),
    };
    // P2-1073 : les noms simples établis, par le dossier ou par ce texte. En
    // minuscules.
    final simples = <String>{
      for (final nom in knownSurnames)
        if (nom.startsWith(_marqueCompose) &&
            _estNomSimpleAppris(nom.substring(1).toUpperCase()))
          nom.substring(1).toLowerCase(),
    };
    Set<int>? apresUnNom;
    // P2-1073 : le second nom simple que la lecture a masqué, avec la même
    // preuve qu'elle (suite de nom, ou nom lu devant « NÉE »). Calculé une fois.
    List<DetectedEntity>? tries;
    var courant = 0;
    var finLue = 0;
    for (final m in _secondNomCapitales.allMatches(text)) {
      final name = m.group(3)!;
      if (name != m.group(4) || !_estSecondNomEnCapitales(name)) continue;
      if (m.group(1) == null) {
        if (!_suiteDeNom(text, m.end)) continue;
      } else if (m.group(2) == null &&
          !(apresUnNom ??= _positionsApresUnNom(text, base))
              .contains(m.start)) {
        continue;
      }
      // Les correspondances vont croissant : un seul parcours des entités.
      tries ??= [
        for (final e in base)
          if (e.type == EntityType.nom) e
      ]..sort((a, b) => a.start - b.start);
      final start = m.end - name.length;
      while (courant < tries.length && tries[courant].start <= start) {
        finLue = max(finLue, tries[courant++].end);
      }
      if (finLue >= m.end) simples.add(name.toLowerCase());
    }
    for (final m in _secondNomEnMN.allMatches(text)) {
      final name = m.group(3)!;
      final start = m.end - name.length;
      if (!_estSecondNomEnCapitales(m.group(4)!) ||
          base.any((e) => e.start < m.end && e.end > start)) {
        continue;
      }
      if (m.group(1) == null) {
        if (!_suiteDeNom(text, m.end)) continue;
      } else if (m.group(2) == null &&
          !(apresUnNom ??= _positionsApresUnNom(text, base))
              .contains(m.start)) {
        continue;
      }
      results.add(DetectedEntity(
        type: EntityType.nom,
        start: start,
        end: m.end,
        value: name,
        confidence: 0.7,
      ));
      connus.add(_cleCompose(name));
    }
    // P2-1086 : confiance 0,5, elle masque ce texte et n'apprend rien au
    // dossier. Les correspondances et les entités vont croissant.
    List<DetectedEntity>? lues;
    var lue = 0;
    var finDesLues = 0;
    for (final m in _veuveEnTete.allMatches(text)) {
      final name = m.group(1)!;
      final mot = m.group(2)!;
      final start = m.end - name.length;
      if (!_estSecondNomEnCapitales(mot) ||
          _finDEtatDeVeuve.hasMatch(mot) ||
          _etatsDeVeuve.contains(_foldAccents(mot.toLowerCase())) ||
          !(_suiteDeNom(text, m.end) ||
              _suiteDeSujet.hasMatch(
                  text.substring(m.end, min(m.end + 8, text.length))))) {
        continue;
      }
      lues ??= [...base]..sort((a, b) => a.start - b.start);
      while (lue < lues.length && lues[lue].start < m.end) {
        finDesLues = max(finDesLues, lues[lue++].end);
      }
      if (finDesLues > start) continue;
      results.add(DetectedEntity(
        type: EntityType.nom,
        start: start,
        end: m.end,
        value: name,
        confidence: 0.5,
      ));
      if (name == mot) {
        simples.add(mot.toLowerCase());
      } else {
        connus.add(_cleCompose(name));
      }
    }
    // P2-1123 : confiance 0,7, le dossier apprend le nom ; sinon la pièce
    // suivante l'enverrait en clair.
    List<DetectedEntity>? annonces;
    var annonce = 0;
    var finAnnonce = 0;
    for (final m in _articleDevantVeuve.allMatches(text)) {
      final suite = m.group(1)!;
      // « LA VEUVE DU VOISIN » : « DE », « DU » et « DES » ne sont pas lus.
      final compose = suite.startsWith(_deDuDes)
          ? null
          : _nomComposeCapitales.matchAsPrefix(suite);
      final depuis =
          compose == null ? 0 : compose.end - compose.group(1)!.length;
      final mots = _motsSepares.allMatches(suite, depuis).toList();
      if (mots.isEmpty || !_peutContinuerUnNom(mots.first.group(0)!)) continue;
      // Un second mot (prénom, nom double) exige de finir la proposition.
      var dernier = mots.first;
      if (mots.length > 1 &&
          _peutContinuerUnNom(mots[1].group(0)!) &&
          _suiteDeNom(text, m.end + mots[1].end)) {
        dernier = mots[1];
      }
      final fin = m.end + dernier.end;
      annonces ??= [
        for (final e in results)
          if (e.type == EntityType.nom) e
      ]..sort((a, b) => a.start - b.start);
      while (annonce < annonces.length && annonces[annonce].start < fin) {
        finAnnonce = max(finAnnonce, annonces[annonce++].end);
      }
      if (compose == null && dernier == mots.first) {
        simples.add(dernier.group(0)!.toLowerCase());
      }
      // Déjà couvert en partie : seul le reste du nom est ajouté.
      var debut = max(m.end, finAnnonce);
      while (debut < fin && text[debut].trim().isEmpty) {
        debut++;
      }
      if (debut >= fin) continue;
      results.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.7,
      ));
      if (compose != null || dernier != mots.first) {
        simples.add(dernier.group(0)!.toLowerCase());
      }
    }
    // P2-1086 (règle 2) : une entité par mot resté en clair. Le mot du nom
    // (0,7) est appris par un dossier, la particule (0,5) ne l'est pas.
    List<DetectedEntity>? couvertes;
    var prochaine = 0;
    var finCouverte = 0;
    for (final m in _tournureDeNomDouble.allMatches(text)) {
      final mots = _nomDouble(text, m.end, m.group(3)!);
      for (var i = 0; i < mots.length; i++) {
        final mot = mots[i];
        couvertes ??= [
          for (final e in results)
            if (e.type == EntityType.nom) e
        ]..sort((a, b) => a.start - b.start);
        while (prochaine < couvertes.length &&
            couvertes[prochaine].start < mot.fin) {
          finCouverte = max(finCouverte, couvertes[prochaine++].end);
        }
        final couvert = finCouverte > mot.debut;
        // Sans particule, la preuve est le premier mot, déjà lu comme un nom.
        if (i == 0 && !mot.particule && !couvert) break;
        final valeur = text.substring(mot.debut, mot.fin);
        if (!mot.particule) simples.add(valeur.toLowerCase());
        if (couvert) continue;
        results.add(DetectedEntity(
          type: EntityType.nom,
          start: mot.debut,
          end: mot.fin,
          value: valeur,
          confidence: mot.particule ? 0.5 : 0.7,
        ));
      }
    }
    // P2-1143 : le nom écrit derrière un métier. Confiance 0,7 : le dossier
    // l'apprend, sinon la pièce suivante l'enverrait en clair.
    List<DetectedEntity>? avant;
    var suivante = 0;
    var finAvant = 0;
    for (final m in _metierAvantLeNom.allMatches(text)) {
      if (m.group(1) == null && m.group(3) == null) continue;
      final metier = _foldAccents(m.group(2)!.toLowerCase());
      if (!_metiersSansPatronyme.contains(metier) &&
          !_neProlongePasUnNom.contains(metier)) {
        continue;
      }
      final nom = _nomApresMetier(text, m.end, m.group(4)!);
      if (nom == null) continue;
      avant ??= [
        for (final e in results)
          if (e.type == EntityType.nom) e
      ]..sort((a, b) => a.start - b.start);
      while (suivante < avant.length && avant[suivante].start < nom.fin) {
        finAvant = max(finAvant, avant[suivante++].end);
      }
      // Déjà couvert en partie : seul le reste du nom est ajouté.
      var d = max(nom.debut, finAvant);
      while (d < nom.fin && text[d].trim().isEmpty) {
        d++;
      }
      if (nom.simple) simples.add(nom.dernier.toLowerCase());
      if (d >= nom.fin) continue;
      final valeur = text.substring(d, nom.fin);
      results.add(DetectedEntity(
        type: EntityType.nom,
        start: d,
        end: nom.fin,
        value: valeur,
        confidence: 0.7,
      ));
      if (!nom.simple) simples.add(nom.dernier.toLowerCase());
    }
    final doubles = [
      ..._mentionsDoublees(text, base),
      ..._mentionsDeParties(text, base),
    ];
    if (connus.isEmpty && simples.isEmpty && doubles.isEmpty) return base;
    results.sort((a, b) => a.start - b.start);
    final mentions = <({int debut, int fin})>[
      ...doubles,
      if (connus.isNotEmpty)
        for (final m in _mentionComposee.allMatches(text))
          if (m.group(2)![0] == m.group(2)![0].toUpperCase() &&
              connus.contains(_cleCompose(m.group(1)!)))
            (debut: m.start, fin: m.start + m.group(1)!.length),
      if (simples.isNotEmpty)
        for (final m in _motCandidat.allMatches(text))
          if (simples.contains(m.group(0)!.toLowerCase()))
            (debut: m.start, fin: m.end),
    ]..sort((a, b) => a.debut - b.debut);
    final ajouts = <DetectedEntity>[];
    var i = 0;
    // Fin de la couverture des entités qui commencent avant la position lue.
    var couvert = 0;
    for (final mention in mentions) {
      final fin = mention.fin;
      var debut = mention.debut;
      while (i < results.length && results[i].start <= debut) {
        couvert = max(couvert, results[i++].end);
      }
      debut = max(debut, couvert);
      var j = i;
      while (debut < fin) {
        final suivante =
            j < results.length && results[j].start < fin ? results[j] : null;
        final finTrou = suivante?.start ?? fin;
        if (finTrou > debut) {
          final trou = text.substring(debut, finTrou);
          final valeur = trou.trim();
          if (valeur.isNotEmpty) {
            final d = debut + trou.indexOf(valeur);
            ajouts.add(DetectedEntity(
              type: EntityType.nom,
              start: d,
              end: d + valeur.length,
              value: valeur,
              confidence: 0.5,
            ));
          }
        }
        if (suivante == null) break;
        debut = max(debut, suivante.end);
        j++;
      }
      couvert = max(couvert, fin);
    }
    if (ajouts.isEmpty) return [...results];
    // Une mention qui touche une adresse électronique n'est pas ajoutée : la
    // résolution des chevauchements l'écarterait avec ce qu'elle recouvre, et
    // « VAN » repartirait en clair devant « DER X@… » (sonde de #1639).
    final courriels = const EmailDetector().detect(text);
    return [
      ...results,
      for (final a in ajouts)
        if (!courriels.any((c) => c.start < a.end && c.end > a.start)) a,
    ]..sort((a, b) => a.start - b.start);
  }

  /// Deux noms ou plus liés par un trait d'union, chacun à majuscule, sans
  /// autre trait d'union autour (« La Roche-sur-Yon » n'en est pas).
  static final RegExp _nomATraitDUnion = RegExp(
    r"(?<![\p{L}\p{M}\p{N}_@./-])\p{Lu}[\p{L}\p{M}'’]*"
    r"(?:-\p{Lu}[\p{L}\p{M}'’]*)+(?![\p{L}\p{M}\p{N}_@-]|\.[\p{L}\p{N}])",
    unicode: true,
  );

  /// P2-1109 : « Åkesson » établi (ici ou dans une pièce précédente), puis
  /// « Åkesson-Quorvaux » : le nom doublé sortait en clair. Un morceau établi à
  /// **lettre étrangère** suffit. Sinon (P2-1132, « Mme Brelard… » puis
  /// « Brelard-Quorvaux »), le composé doit avoir deux morceaux, dont l'autre a
  /// la forme d'un patronyme ([_secondPatronyme]) : « Petit », « Grand » ou
  /// « Pont » ouvrent aussi des mots composés (« Petit-Déjeuner »).
  List<({int debut, int fin})> _mentionsDoublees(
    String text,
    List<DetectedEntity> base,
  ) {
    // Le composé d'abord : presque aucun texte ne va plus loin.
    final doubles = _nomATraitDUnion.allMatches(text).toList();
    if (doubles.isEmpty) return const [];
    // Les clés marquées (nom composé) n'égalent aucun morceau.
    final etablis = <String>{
      for (final nom in knownSurnames) nom.toLowerCase(),
      for (final e in base)
        if (e.type == EntityType.nom)
          if (_lisPatronymeEtabli(e.value, e.confidence) ??
                  patronymeCentral(e.value, e.confidence)
              case final nom?)
            nom.toLowerCase(),
    };
    if (etablis.isEmpty) return const [];
    bool retenu(String compose) {
      final morceaux = compose.split('-');
      if (morceaux.any((n) =>
          PrenomInseeDetector.porteUnSigneEtranger(n) &&
          etablis.contains(n.toLowerCase()))) {
        return true;
      }
      // « Dubois-Colombes », « Roche-Posay » : une commune n'est pas un nom.
      if (morceaux.length != 2 ||
          communesGrandes.contains(compose.toUpperCase()) ||
          _communesComposees.contains(_foldAccents(compose.toLowerCase())
              .toUpperCase()
              .replaceAll('-', ' '))) {
        return false;
      }
      final [a, b] = morceaux;
      return etablis.contains(a.toLowerCase()) && _secondPatronyme(b, a) ||
          etablis.contains(b.toLowerCase()) && _secondPatronyme(a, b);
    }

    return [
      for (final m in doubles)
        if (retenu(m[0]!)) (debut: m.start, fin: m.end),
    ];
  }

  /// Morceaux de lieux composés (« Mont-Blanc », « Port-Royal », « X-Nord »).
  static const Set<String> _morceauxDeLieu = {
    'mont', 'pont', 'val', 'port', 'puy', 'nord', 'sud', 'est', 'ouest', //
  };

  /// [autre], lié par un trait d'union au patronyme établi [etabli], a-t-il la
  /// forme d'un second patronyme ? Ni mot courant, ni jour, ni étiquette, ni
  /// sigle (« Brelard-EHPAD »), ni morceau de lieu.
  static bool _secondPatronyme(String autre, String etabli) {
    if (autre == autre.toUpperCase() && etabli != etabli.toUpperCase()) {
      return false;
    }
    final bas = autre.toLowerCase();
    return !_morceauxDeLieu.contains(bas) &&
        // « Ferrandou-Prof. Ferrandou » : un titre, une civilité.
        !_titresProfessionnels.contains(autre) &&
        !estCiviliteDeGenre(autre) &&
        _peutEtreReprise(autre) &&
        peutSuivreInitialeCentrale(
            '${autre[0].toUpperCase()}${bas.substring(1)}');
  }

  /// Mot à capitale seul, hors d'un mot composé, d'un identifiant ou d'une
  /// adresse : candidat à la reprise d'une partie de nom double (P2-1131).
  static final RegExp _partieCandidate = RegExp(
    r'(?<![\p{L}\p{M}\p{N}_@/-])\p{Lu}[\p{L}\p{M}]+(?![\p{L}\p{M}\p{N}_@-])',
    unicode: true,
  );

  /// Ce qui ouvre ou ferme un mot composé sans désigner la personne
  /// (« Grand-Mère », « Petit-Déjeuner », « Saint-X », « Sous-X »), sans
  /// accents. S'ajoute aux listes de mots courants déjà tenues.
  static final Set<String> _motsDeCompose = ('saint sainte sous demi mi beau '
          'bel belle vieux nouveau nouvel arriere apres avant porte garde '
          'aide court long bas haut fort air temps sejour midi soir nuit jour '
          'matin chef fils fille oncle tante frere soeur sœur pere mere')
      .split(' ')
      .toSet();

  /// Les moitiés de [compose] à reprendre seules. Un composé de prénoms seuls
  /// n'en a pas (« Jean-Claude » ferait masquer « Claude » partout), mais
  /// « Martin » de « Drouvier-Martin » est repris.
  static List<String> _moitiesReprenables(String compose) {
    final parties = compose.split('-');
    return parties.every(_isKnownFirstName)
        ? const []
        : [
            for (final partie in parties)
              if (_peutEtreReprise(partie)) partie,
          ];
  }

  /// « Mère » ou « Déjeuner » ne se reprennent pas seuls.
  static bool _peutEtreReprise(String partie) {
    final bas = partie.toLowerCase();
    final cle = _foldAccents(bas);
    return partie.length > 2 &&
        !_motsDeCompose.contains(cle) &&
        !_motsCourants.contains(cle) &&
        !_courantsSurUneVoie.contains(cle) &&
        !_motsApresParente.contains(cle) &&
        !_motsDeRole.contains(cle) &&
        !MetierPatronymeDetector.motsNonPatronymes.contains(cle) &&
        !_particulesDeVoie.contains(bas) &&
        !_annoncentUnNom.contains(bas) &&
        !const {
          'aït',
          'bint',
          'ibn',
          'ze',
          'zu',
          'lo',
          'do',
          'af',
          'dal',
          'delle'
        }.contains(bas) &&
        !estMotNeutre(bas) &&
        !estGrammatical(partie) &&
        !verbesDeConsigne.contains(bas) &&
        !estVerbeConjugue(bas);
  }

  /// P2-1131 : les moitiés reprenables des noms doubles que [value], une entité
  /// `nom` de confiance [confidence], contient, telles qu'écrites. La valeur
  /// peut porter un prénom ou un mot de tête (« Vu Camille X-Y ») : seuls ses
  /// mots à trait d'union sont lus. Un ajout prudent (0,5) n'établit rien.
  static List<String> partiesDeNomDouble(String value, double confidence) => [
        if (confidence > 0.5 && value.contains('-'))
          for (final m in _nomATraitDUnion.allMatches(value))
            ..._moitiesReprenables(m[0]!),
      ];

  /// P2-1131 : « Mme Drouvier-Quorvaux est là. Quorvaux rappelle. » — chaque
  /// moitié d'un nom double établi (ici ou donné par l'appelant) est reprise
  /// seule, avec sa capitale.
  List<({int debut, int fin})> _mentionsDeParties(
    String text,
    List<DetectedEntity> base,
  ) {
    final parties = <String>{
      for (final nom in knownSurnames)
        if (!nom.startsWith(_marqueCompose) && !nom.contains(_sepEtat))
          if (nom.contains('-'))
            for (final partie in _moitiesReprenables(nom)) partie.toLowerCase(),
      for (final e in base)
        if (e.type == EntityType.nom)
          for (final partie in partiesDeNomDouble(e.value, e.confidence))
            partie.toLowerCase(),
    };
    // Un seul parcours du texte, quel que soit le nombre de noms.
    if (parties.isEmpty) return const [];
    return [
      for (final m in _partieCandidate.allMatches(text))
        if (parties.contains(m[0]!.toLowerCase()) && !repriseEcartee(m[0]!))
          (debut: m.start, fin: m.end),
    ];
  }

  /// Terminaisons d'adjectifs, de participes et de noms communs : « SON FILS
  /// HOSPITALISÉ », « SA FILLE PRÉSENTE ». Coût : un patronyme de cette forme
  /// (« LABBÉ ») reste en clair derrière ces tournures, comme avant P2-1054.
  static final RegExp _finDeMotCourant = RegExp(
    r'(?:É|ÉE|ÉS|ÉES|MENT|TION|SION|IQUE|ABLE|IBLE|EUX|EUSE|ENTE|ANTE|IF|IVE|AIT)$',
  );

  /// Mots courants derrière ces tournures dans un écrit de soin ou de bureau,
  /// sans accents. Liste fermée : un mot absent est tenu pour un nom.
  static final Set<String> _motsApresParente = ('a absent accord aide aine '
          'aussi autour avant avec bien bientot bon bonne cadet calme car ce '
          'ces cet cette chaque chez comme contre dans de depuis des deja '
          'demain dernier derniere deux dit donc doit du elle en encore enfin '
          'ensemble ensuite entre envers est et etait hier hors ici il ils '
          'inquiet jamais jeune la le les leur lors lui ma mais mal malade '
          'mardi me mes mieux mon ne neveu ni niece non nos notre nous ou oui '
          'par pas passe peu peut plus pour pourra pres presque prete puis '
          'quand que qui sa sans sauf se ses seul seule si soit son sont sous '
          'souvent suite sur ta te tel tard tot toujours tous tout toute tres '
          'trois trop un une unique va vers veut via vient vit voici voit '
          'votre vous y actuellement aujourd hui apres midi matin soir nuit '
          'semaine mois annee lundi mercredi jeudi vendredi samedi dimanche '
          'janvier fevrier mars avril mai juin juillet aout septembre octobre '
          'novembre decembre noel paques printemps ete automne hiver premier '
          'premiere second seconde domicile hopital clinique ehpad foyer '
          'institution etablissement bureau travail vacances retraite couches '
          'jumeau jumeaux jumelle handicap trisomie urgence urgences visite '
          'retour repos repas route passage menage chambre charge confiance '
          'garde service conge sortie entree deuil instance colere pleurs '
          'larmes detresse difficulte sante forme soins soin traitement '
          'nouveau nouvelle aimant aidant aidante gentil gentille present '
          'absente disponible proche loin autre meme propre aussitot puisque '
          'parce lorsque pendant selon malgre afin ainsi alors assez beaucoup '
          'combien comment pourquoi rien personne quelque quelques certains '
          'plusieurs accompagne accompagnant seulement toutefois pourtant '
          'gsm fixe portable tel neant inconnu inconnue dcd sdf svp linge '
          'document documents tutelle fumeur fumeuse enceinte souffrant '
          'souffrante autiste sourd sourde')
      .split(' ')
      .toSet();

  /// Ce qui suit un nom derrière « SON FILS » : la fin de la proposition, un
  /// nombre ou un mot de liaison. Un verbe connu est accepté à part.
  static final RegExp _finDeProposition = RegExp(
    r'^[ \t]*(?:$|[\r\n.,;:!?()/«»"]|[-–—][ \t]|\d|'
    r"(?:À|AU|ET|OU|QUI|CE|CET|CETTE|DEMAIN|HIER|EST|A|VA|VIENT)(?![\wÀ-ÿ'’-]))",
  );

  static final RegExp _motSuivant = RegExp(r'^[ \t]+([A-ZÀ-ÖØ-ÞŒ]+)');

  static bool _suiteDeNom(String text, int fin) {
    // Une fenêtre courte : jamais la fin de la ligne (coût).
    final suite =
        text.substring(fin, fin + 40 < text.length ? fin + 40 : text.length);
    if (_finDeProposition.hasMatch(suite)) return true;
    final mot = _motSuivant.firstMatch(suite)?.group(1)?.toLowerCase();
    return mot != null &&
        (_verbesDeSoin.contains(mot) || estVerbeConjugue(mot));
  }

  /// Entre un nom déjà lu et « NÉE » : des blancs, une virgule ou une parenthèse.
  /// Un premier marqueur peut s'intercaler : « MR X, ÉPOUSE NÉE Y ».
  static final RegExp _lienAvantNaissance = RegExp(
    r'^[ \t,(\-–]*(?:(?:ÉPOUSE|VEUVE)[ \t,]+)?$',
  );

  static const int _portee = 12;

  /// Positions de marqueur « NÉE » devant lesquelles un nom est déjà lu : de la
  /// fin du nom (douze caractères de liaison au plus) ou à l'intérieur, la lecture
  /// d'une civilité pouvant avoir pris « NÉE » avec lui. Calculé une fois par
  /// texte : parcourir les entités à chaque marqueur serait quadratique.
  static Set<int> _positionsApresUnNom(
      String text, List<DetectedEntity> resultats) {
    final positions = <int>{};
    for (final e in resultats) {
      if (e.type != EntityType.nom) continue;
      for (var i = e.start + 1; i <= e.end + _portee && i <= text.length; i++) {
        if (i <= e.end ||
            _lienAvantNaissance.hasMatch(text.substring(e.end, i))) {
          positions.add(i);
        }
      }
    }
    return positions;
  }

  static bool _estSecondNomEnCapitales(String mot) {
    final bas = mot.toLowerCase();
    return !_motsApresParente.contains(_foldAccents(bas)) &&
        !_finDeMotCourant.hasMatch(mot) &&
        !_particulesCapitales.contains(mot) &&
        !_verbesDeSoin.contains(bas) &&
        !_motsDUsage.contains(_foldAccents(bas)) &&
        !_motsDeStructure.contains(bas) &&
        !_siglesDeStructure.contains(mot) &&
        !_motsCadreCapitales.contains(mot) &&
        !_isExcludedAcronym(mot) &&
        !_estMotDEtablissement(mot) &&
        !_estStatut(mot) &&
        !_estMotDeRole(mot) &&
        !_motsVoisinsNeutres.contains(bas) &&
        !_motsDeContexteNonNoms.contains(bas) &&
        !estMotNeutre(bas) &&
        !estVerbeConjugue(bas);
  }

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

  /// P2-1309 : en-tête sans adresse (« De : ZAVRILLEC Ouandrine »). Le groupe 1
  /// est le reste de la ligne, découpé ensuite aux « ; ». La ligne doit
  /// commencer par l'étiquette (« Sortie de : » n'en est pas une).
  static final RegExp _enteteSansAdresse = RegExp(
    '^[ \\t>]*(?:De|DE|From|FROM|[ÀA]|To|TO|Cc|CC|Cci|CCI|Bcc|BCC|'
    'Exp[ée]diteur|Destinataire)$_h*:([^\\r\\n]*)',
    multiLine: true,
  );

  /// Un correspondant sans adresse : deux ou trois mots à majuscule, rien
  /// d'autre entre deux « ; ». Une adresse, des chevrons ou une ponctuation
  /// écartent le morceau (les formes à adresse ont leurs règles).
  static final RegExp _correspondantSeul = RegExp(
    '^$_h*(?:["\u0027\u201C]$_h*)?($_unite(?:$_h+$_unite){1,2})'
    '(?:$_h*["\u0027\u201D])?$_h*\$',
  );

  /// Mots de destinataire collectif que les listes générales n'ont pas : ce
  /// sont aussi, pour certains, des patronymes, d'où leur usage ici seulement.
  static const Set<String> _motsDeService = {
    'accueil', 'admissions', 'astreinte', 'bureau', 'cadre', 'cellule', //
    'comite', 'conseil', 'direction', 'equipe', 'ergos', 'groupe', 'hopital',
    'infirmerie', 'info', 'kines', 'lingerie', 'liste', 'medecin', 'mission',
    'nuit', 'pharmacie', 'planning', 'pole', 'restauration', 'secretariat',
    'service', 'tous', 'toutes', 'unite', 'veilleurs', 'lundi', 'mardi', //
    'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', 'matin', 'midi',
    'soir', 'boite', 'compte', 'gestion', 'maison', 'plan', 'rendu', //
    'residence',
  };

  /// Marques, produits et services absents des fichiers de l'Insee (sonde de
  /// #1921). Le correspondant n'est écarté que s'il n'est fait que d'eux :
  /// « Microsoft Teams », mais pas « Support Quorvaux » ni « Doctolib Santé ».
  static const Set<String> _marquesEtServices = {
    'microsoft', 'teams', 'outlook', 'google', 'agenda', 'doctolib', //
    'word', 'powerpoint', 'sharepoint', 'onedrive', 'gmail', 'doliprane', //
    'biogaran', 'sanofi', 'funebres', 'pompes', 'education', 'assurance', //
    'telephone', 'portable', 'fax', 'nom', 'chorus', 'netsoins', 'ikea', //
    'amazon', 'sfr', 'kangoo', 'support', 'newsletter', 'noreply', //
    'notification', 'notifications', 'facturation', 'comptabilite', //
    'logistique', 'communication', 'informatique', 'maintenance', //
    'urgences', //
  };

  /// Les noms lus derrière un en-tête sans adresse, avec leur position. Un seul
  /// mot de service, de métier, de rôle ou du vocabulaire courant (absent des
  /// fichiers des noms et des prénoms de l'Insee) écarte le morceau entier.
  /// Tout en capitales, rien ne distingue « NOTE SERVICE » d'un nom : écarté.
  static Iterable<(int, String)> _correspondantsSansAdresse(String text) sync* {
    for (final ligne in _enteteSansAdresse.allMatches(text)) {
      final reste = ligne.group(1)!;
      var position = ligne.end - reste.length;
      for (final morceau in reste.split(';')) {
        final debut = position;
        position += morceau.length + 1;
        final lu = _correspondantSeul.firstMatch(morceau);
        if (lu == null) continue;
        final name = lu.group(1)!;
        final mots = name.split(_ecart);
        if (mots.every((m) => m == m.toUpperCase())) continue;
        final sansCapitales = mots.every((m) => m != m.toUpperCase());
        if (_horsCorrespondant(mots, sansCapitales)) continue;
        yield (debut + morceau.indexOf(name), name);
      }
    }
  }

  static bool _horsCorrespondant(List<String> mots, bool sansCapitales) =>
      mots.any((mot) {
        final bas = mot.toLowerCase();
        final plat = _foldAccents(bas);
        return _motsDeService.contains(plat) ||
            estMotCourant(plat, aussiEs: true) ||
            _isExcludedAcronym(mot) ||
            _siglesDeStructure.contains(mot) ||
            _motsStructure.any((s) => s.toLowerCase() == bas) ||
            _estStatut(mot) ||
            estMotNeutre(bas) ||
            _motsDeContexteNonNoms.contains(bas) ||
            _estMotDeRole(mot) ||
            _estMotDEtablissement(mot) ||
            (sansCapitales && communesGrandes.contains(_cleCommune(mot)));
      }) ||
      mots.every((mot) =>
          _marquesEtServices.contains(_foldAccents(mot.toLowerCase())));

  /// P2-1775 : un seul mot (« De : Zelgof »). Reprise étroite de P2-1732 : un
  /// mot seul n'est un nom que si la même ligne porte une adresse de courriel,
  /// ou si les deux lignes suivantes sont « Objet : » et « Date : » ou
  /// « Envoyé : ». Le groupe 1 est le mot.
  static final RegExp _correspondantEtAdresse = RegExp(
    '^$_h*($_unite)$_h+[(\\[]?(?:mailto:)?[^\\s<>;@]+@[^\\s<>;@]+\\.\\p{L}{2,}[)\\]]?'
    '$_h*\$',
    unicode: true,
  );

  /// Ce qu'on écrit seul derrière « De : » ou « À : » sans nommer personne
  /// (sonde de #2410) : transmissions, lieux, moments, logiciels. Sans accent.
  static const Set<String> _motsSeulsDEnTete = {
    'oui', 'non', 'ok', 'demain', 'hier', 'domicile', 'dialyse', 'lit', //
    'fauteuil', 'brancard', 'douche', 'hydratation', 'repos', 'lever', //
    'reassurance', 'isolement', 'bandage', 'agitation', 'transfert', //
    'toilette', 'repas', 'sieste', 'gouter', 'chambre', 'salon', 'jardin', //
    'atelier', 'sortie', 'admission', 'animation', 'taxi', 'ambulance', //
    'labo', 'radio', 'scanner', 'psy', 'ergo', 'ehpad', 'esat', 'clin', //
    'cvs', 'geronto', 'paques', 'noel', 'toussaint', 'mars', 'octobre', //
    'minjoz', 'titan', 'orbis',
  };

  /// « Cardiologie », « Pédiatrie », « Kinésithérapie » : un service.
  static final RegExp _disciplineDeSoin =
      RegExp(r'(?:logie|iatrie|therapie|mation)$');

  static final RegExp _motSeulEnEntete = RegExp('^$_h*($_unite)$_h*\$');

  static final RegExp _objetEtDate = RegExp(
    r'\r?\n[ \t>]*(?:Objet[ \t\u00A0\u202F]*:[^\r\n]*\r?\n[ \t>]*'
    r'(?:Date|Envoyé)|(?:Date|Envoyé)[ \t\u00A0\u202F]*:[^\r\n]*\r?\n[ \t>]*Objet)'
    r'[ \t\u00A0\u202F]*:',
  );

  static Iterable<(int, String)> _correspondantsDUnMot(String text) sync* {
    for (final ligne in _enteteSansAdresse.allMatches(text)) {
      final reste = ligne.group(1)!;
      var lu = _correspondantEtAdresse.firstMatch(reste);
      if (lu == null) {
        if (_objetEtDate.matchAsPrefix(text, ligne.end) == null) continue;
        lu = _motSeulEnEntete.firstMatch(reste);
        if (lu == null) continue;
      }
      final name = lu.group(1)!;
      if (name == name.toUpperCase()) continue;
      // Une commune ne correspond pas avec nous, quelle que soit sa casse.
      if (_horsCorrespondant([name], true)) continue;
      final plat = _foldAccents(name.toLowerCase());
      if (_motsSeulsDEnTete.contains(plat) ||
          _disciplineDeSoin.hasMatch(plat)) {
        continue;
      }
      yield (ligne.end - reste.length + reste.indexOf(name), name);
    }
  }

  static final RegExp _aEcrit = RegExp(
    // Début de mot strict (tiret et apostrophe compris) : sinon le motif
    // repart de chaque segment d'un mot composé très long, en temps cubique.
    "(?<![\\wÀ-ÿ'’-])($_unite(?:$_h+$_unite){0,2})$_h*<[^<>\\s]+@[^<>\\s]+>:?$_h*"
    r'(?:a[ \t]+[ée]crit|wrote|ha[ \t]+scritto|schrieb)',
  );

  /// P2-1310 : « Nom, Prénom `<adresse>` a écrit ». [_aEcrit] ne franchit pas la
  /// virgule et laissait le nom de famille en clair. Le nom ouvre la ligne
  /// (citée ou non) ou suit une virgule : « Le 3 mars à Vesoul, Paul » n'est
  /// pas pris.
  static final RegExp _aEcritNomVirgule = RegExp(
    '(?:^[ \\t>]*|(?<=,)$_h*)(?<nom>$_unite(?:$_h+$_unite)?),$_h*'
    '(?<prenom>$_unite(?:$_h+$_unite)?)$_h*<[^<>\\s]+@[^<>\\s]+>:?$_h*'
    r'(?:a[ \t]+[ée]crit|wrote|ha[ \t]+scritto|schrieb)',
    multiLine: true,
  );

  /// Ce qui précède une virgule dans une ligne « a écrit » sans être un nom :
  /// salutations, jours, mois, services.
  static const Set<String> _avantVirguleNonNom = {
    'bonjour', 'bonsoir', 'salut', 'merci', 'cordialement', 'service', //
    'secretariat', 'direction', 'equipe', 'lundi', 'mardi', 'mercredi',
    'jeudi', 'vendredi', 'samedi', 'dimanche', 'monday', 'tuesday',
    'wednesday', 'thursday', 'friday', 'saturday', 'sunday', 'janvier',
    'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
    'septembre', 'octobre', 'novembre', 'decembre', 'january', 'february',
    'march', 'april', 'may', 'june', 'july', 'august', 'september',
    'october', 'november', 'december', 'soir', 'matin',
  };

  static bool _nomDevantVirgule(String nom) => nom.split(_ecart).every((mot) {
        final plat = _foldAccents(mot.toLowerCase());
        return !_avantVirguleNonNom.contains(plat) &&
            !estMotCourant(plat, aussiEs: true) &&
            !_estStatut(mot) &&
            !_estMotDeRole(mot) &&
            !_estMotDEtablissement(mot);
      });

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

  /// Formules d'un écrit d'avocat (P2-1266), absentes de [_formulesCloture].
  static const String _formulesAvocat =
      '(?:(?:[Bb]ien )?[Cc]onfraternellement|[Vv]otre (?:bien )?dévouée?)';

  /// P2-1266 : la signature derrière une formule d'avocat (ligne suivante), ou
  /// sur la même ligne derrière la virgule d'une formule. À part de
  /// [_signature], pour pouvoir écarter ce qui n'est pas un nom (« Le
  /// Bâtonnier », « Votre Conseil », « RH ») sans rien démasquer.
  static final RegExp _signatureSuite = RegExp(
    '^[ \\t>]*(?:$_formulesAvocat$_h*[,.!]?$_h*\\r?\\n(?:$_h*\\r?\\n)?'
    '|(?:$_formulesAvocat|${_formulesCloture.map((f) => '[${f[0].toUpperCase()}${f[0]}]${f.substring(1)}').join('|')})$_h*,)$_h*'
    "(?![Ll]['\u2019])"
    '(?!(?:Votre|Notre|Merci|Maître|[A-Z]{2,3}$_h*\\r?\$)\\b)'
    '(?!(?:(?:Le|La|Les)$_h+)?(?:${[
      ...etablissementKeywords,
      ..._motsStructure,
      'Bâtonnier',
      'Président',
      'Présidente',
      'Directeur',
      'Directrice',
      'Greffier',
      'Conseil'
    ].join('|')})\\b)'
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

  /// Participes passés qui suivent l'auxiliaire (P2-613, étendus par P2-619) :
  /// toute forme en « -é » (« demandé », « refusé », « été », aussi accordée
  /// « demandée », en capitales « DEMANDÉ ») et une
  /// liste fermée de participes irréguliers courants, accordés ou non. Écrite
  /// par le projet d'après la langue, **pas** à partir des corpus. Un participe
  /// hors de ces formes (« a lieu », « a besoin ») n'arme pas la règle :
  /// « Réunion a lieu » n'est pas lu.
  static const String _participe = '(?:(?:(?:[a-zà-ÿ]{2,}|[A-ZÀ-Þ]{2,})(?:é|É)|'
      'dit|fait|pris|mis|vu|eu|écrit|appris|reçu|voulu|pu|su|rendu|entendu|'
      'perdu|attendu|répondu|promis|permis|repris|remis|ouvert|offert|'
      'découvert|couvert|souffert|conclu|suivi|choisi|fini|parti|sorti|reparti|'
      // P2-619 : participes irréguliers du deuxième et du troisième groupe.
      'dû|lu|bu|cru|vécu|survécu|couru|ri|souri|dormi|vomi|tenu|retenu|'
      'maintenu|soutenu|contenu|obtenu|venu|revenu|devenu|parvenu|intervenu|'
      'survenu|convenu|prévenu|appartenu|craint|plaint|peint|atteint|éteint|'
      'joint|rejoint|feint|teint|connu|reconnu|paru|apparu|disparu|plu|déplu|'
      'valu|mordu|vendu|tendu|étendu|descendu|défendu|répandu|prétendu|'
      'confondu|cuit|conduit|produit|réduit|traduit|construit|détruit|'
      'instruit|inclus|exclu|résolu|aperçu|conçu|déçu|perçu|admis|commis|'
      'omis|soumis|transmis|compris|surpris|entrepris|suffi|nui|menti|senti|'
      'servi|fui|enfui|haï|accueilli|cueilli|recueilli|saisi|établi|rempli|'
      'mort|né)(?:e|s|es)?)';

  /// Auxiliaire « avoir » (« Garmondin a refusé », « avait demandé », « ont
  /// refusé » pour des noms coordonnés). « A » en capitale compte (« Garmondin A
  /// demandé »).
  static const String _auxiliaireAvoir =
      '(?:[Aa]|avait|aurait|aura|eut|ont|avaient|auront|auraient)';

  /// Auxiliaire « être » : lu seulement devant un verbe qui se conjugue avec
  /// lui ([_participeEtre], « est venu », « est tombé »). Le passif (« est
  /// transmis », « est hospitalisé ») n'est pas lu : « Le Tri est fermé », « La
  /// Mairie est informée » en seraient des faux positifs en nombre (`LIMITES.md`,
  /// PN6).
  static const String _auxiliaireEtre =
      '(?:est|était|sera|serait|sont|étaient|seront|seraient)';

  /// Verbes qui se conjuguent avec « être » au passé composé, accordés ou non.
  static const String _participeEtre =
      '(?:(?:venu|revenu|devenu|intervenu|parvenu|survenu|tombé|arrivé|entré|'
      'rentré|retourné|resté|décédé|allé|monté|descendu|passé|parti|reparti|'
      'sorti|ressorti|apparu|disparu|né|mort)(?:e|s|es)?)';

  /// Pronoms et particules devant l'auxiliaire : « lui a demandé », « nous a
  /// appelé », « n'a pas », « ne l'a pas dit ».
  static const String _cliticsAvant =
      "(?:(?:ne|lui|leur|nous|vous|me|te|le|la|les|y|en)$_h+|[nmtlNMTL]['’])*";

  /// Adverbes et mots de négation que la langue place entre l'auxiliaire et le
  /// participe (« a bien reçu », « n'a pas demandé », « a déjà refusé »).
  static const String _adverbes =
      '(?:$_h+(?:pas|plus|jamais|rien|point|guère|bien|déjà|encore|toujours|'
      'aussi|enfin|vraiment|souvent|trop|tout|même|ensuite|finalement|'
      'seulement|simplement|longtemps|depuis|immédiatement))*';

  /// Verbes qui portent un infinitif : « Garmondin va demander », « doit
  /// partir », « vient de refuser ». L'infinitif est lu par sa terminaison.
  static const String _modalEtInfinitif =
      '(?:va|vont|allait|doit|doivent|devait|peut|peuvent|pouvait|veut|'
      'voulait|vient|venait)$_h+(?:de$_h+)?'
      '[a-zà-ÿ]{2,}(?:er|ir|re|oir)';

  /// Patronyme seul sujet de « a » + participe passé : « a confirmé » (P2-220),
  /// puis « a demandé », « a refusé », « a été »… (P2-613, décision 132 du
  /// mainteneur : « Nom a demandé » et « …a dit que Nom a refusé » restaient
  /// en clair à 100 %, mesures #997 et #1004), enfin les formes restées en
  /// clair d'après la sonde de #1016 (P2-619) : autres auxiliaires (« est
  /// venu », « avait demandé », « s'est plaint »), négation et adverbe
  /// intercalés, pronom devant l'auxiliaire, un saut de ligne, « va » +
  /// infinitif, noms coordonnés (« Garmondin et Pruvostel ont refusé »,
  /// « Garmondin – Pruvostel a refusé »), nom entre guillemets ou parenthèses,
  /// « qu'Garmondin a refusé ». Un seul mot : devant un verbe, un mot
  /// capitalisé précédé d'un autre mot capitalisé est trop souvent une
  /// structure (« Service Qualité a confirmé »). Le verbe n'est jamais masqué. Si
  /// l'unité commence par une particule en minuscule (« de ARS a été »), la
  /// particule est retirée **après** les gardes (« Restos du Cœur a demandé »,
  /// « Madame le Maire a été » restent en clair) et sauf pour « a confirmé »,
  /// dont le comportement est celui de P2-220 (défaut vu pendant P2-613).
  ///
  /// Groupes nommés : `sujet` (le nom devant le verbe) et `premier` (un nom
  /// coordonné avant lui, facultatif). Le présent (« Garmondin demande ») n'est
  /// pas lu : aucun verbe n'est reconnu sans lexique (`LIMITES.md`, PN6).
  ///
  /// Coût assumé au titre du principe 0 : un mot capitalisé en début de phrase
  /// qui n'est pas un nom de personne et que les listes de mots outils et de
  /// rôles ne connaissent pas est masqué (mesuré sur quatre corpus, voir la PR).
  static final RegExp _contexteApres = RegExp(
    "(?:(?<![\\wÀ-ÿ'’-])|(?<=[Qq]u['’]))"
    '(?:(?<premier>$_unite)(?:$_h*[&/]$_h*|$_h+(?:et|ou|[–—-])$_h+))?'
    "(?<sujet>$_unite)[)»\"”]?(?:(?<=[\\wÀ-ÿ'’-]{3})\\.)?"
    '(?:$_h*,$_h*(?:lui|elle|eux|elles)$_h*,)?'
    '$_blancOuSaut'
    '(?:$_cliticsAvant$_auxiliaireAvoir$_adverbes$_blancOuSaut$_participe|'
    '$_cliticsAvant$_auxiliaireEtre$_adverbes$_blancOuSaut$_participeEtre|'
    "(?:ne$_h+)?(?:s['’]|se$_h+)$_auxiliaireEtre$_adverbes$_blancOuSaut"
    '$_participe|'
    '$_cliticsAvant$_modalEtInfinitif)(?![\\wÀ-ÿ])',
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

  /// [_estMotDeRole], pour la lecture des établissements (P2-1859).
  static bool estMotDeRole(String mot) => _estMotDeRole(mot);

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
    r'Professeur|Prof\.?|PROF\.?|Maître|Maitre|Me|Mdme\.?|Melle\.?|MME|MLLE|MR|MONSIEUR|'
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
  ///
  /// Sans `^` : lu avec `matchAsPrefix(text, fin)`, jamais sur une copie de la
  /// fin du texte (P2-452 : `text.substring(fin)` à chaque occurrence coûtait
  /// un temps quadratique).
  static final RegExp _motCapitaliseSuit =
      RegExp(r'[ \t\u00A0\u202F]+[A-ZÀ-ÖØ-Þ]');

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
          _motCapitaliseSuit.matchAsPrefix(text, m.end) != null) {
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

  /// Verbe conjugué au pluriel, pour [_candidatsContexte].
  static final RegExp _verbePluriel = RegExp(
    '(?<![\\wÀ-ÿ])(?:ont|avaient|auront|auraient|sont|étaient|seront|'
    'seraient|vont|doivent|peuvent)(?![\\wÀ-ÿ])',
  );

  /// Second mot d'une raison sociale (« FABRE et Associés ») : jamais un nom de
  /// personne.
  static const Set<String> _suffixesDeRaisonSociale = {
    'associés', 'associées', 'fils', 'frères', 'cie', 'compagnie',
    'partenaires', //
  };

  /// Candidats d'une tournure de contexte : pour chaque correspondance de [re],
  /// l'unité lue et sa position. Pour [_contexteApres], un nom coordonné devant
  /// le sujet (« Garmondin et Pruvostel ont refusé ») est un second candidat,
  /// soumis aux mêmes gardes que le sujet (P2-619).
  static Iterable<(RegExpMatch, String, int)> _candidatsContexte(
    RegExp re,
    bool avant,
    String text,
  ) sync* {
    for (final match in re.allMatches(text)) {
      final groupe = match.group(0)!;
      if (avant) {
        final unite = match.group(1)!;
        yield (match, unite, match.start + groupe.indexOf(unite));
        continue;
      }
      final premier = match.namedGroup('premier');
      final sujet = match.namedGroup('sujet')!;
      final debut = groupe.indexOf(sujet, premier?.length ?? 0);
      // Un verbe au pluriel exige deux noms (« Garmondin et Pruvostel ont
      // refusé ») : « Associés ont écrit » n'est pas lu. Et « FABRE et Associés »
      // est une raison sociale, pas deux personnes.
      if (premier == null &&
          _verbePluriel.hasMatch(groupe.substring(debut + sujet.length))) {
        continue;
      }
      if (premier != null) yield (match, premier, match.start);
      if (premier != null &&
          _suffixesDeRaisonSociale.contains(sujet.toLowerCase())) {
        continue;
      }
      yield (match, sujet, match.start + debut);
    }
  }

  /// Civilités et titres : « Madame le Maire a été informée » reste une
  /// structure, pas un nom précédé d'un rôle.
  static const Set<String> _civilitesEtTitres = {
    'madame', 'monsieur', 'mademoiselle', 'mesdames', 'messieurs',
    'mesdemoiselles', 'maitre', 'docteur', 'professeur', 'mme', 'mmes',
    'mlle', 'mlles', 'mr', 'dr', 'pr', 'me', //
  };

  /// Vrai si le mot capitalisé qui précède [debut] est un mot de rôle
  /// (« Infirmière Garmondin a refusé ») ou « Chez » (« Chez Garmondin a été
  /// constaté… ») : ce n'est pas une structure à deux mots (P2-619).
  static bool _precedeParRoleOuChez(String text, int debut) {
    final avant = text.substring(debut > 40 ? debut - 40 : 0, debut);
    final m = RegExp("([$_majuscules][\\wÀ-ÿ'’-]*)$_h+\$").firstMatch(avant);
    if (m == null) return false;
    final mot = m.group(1)!;
    return mot == 'Chez' ||
        (_estMotDeRole(mot) &&
            !_civilitesEtTitres.contains(_foldAccents(mot.toLowerCase())));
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
    // Fonction de la liste fermée d'`ecluse_reid` (P2-483, mesure P2-477) :
    // « AES Camille Fauvel » absorbait le sigle dans le nom, le rapport de
    // risque ne voyait plus la fonction.
    'AES', //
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
    'monsieur', 'madame', 'mademoiselle', 'Mrne', //
  };

  /// Titres professionnels, laissés en clair (P2-343). Ils ne figurent plus
  /// dans une valeur détectée ; [patronymeEtabli] les écarte encore d'une
  /// valeur reçue d'un appelant (une carte ou un dossier écrits avant P2-343).
  static const _titresProfessionnels = {
    'Dr', 'Dr.', 'Dre', 'Dre.', 'Docteur', 'Docteure', 'Pr', 'Pr.', //
    'Professeur', 'Professeure', 'Me', 'Maître', 'Maitre', 'DOCTEUR', //
    'PROFESSEUR', 'docteur', 'docteure', 'doctoresse', 'professeur', //
    'professeure', 'Prof', 'Prof.', 'PROF', 'PROF.', //
    'Mgr', 'Abbé', 'abbé', //
  };

  /// [civilite] (avec ou sans blanc final) est-elle une civilité de genre,
  /// masquée avec le nom, et non un titre professionnel (P2-343) ?
  static bool estCiviliteDeGenre(String civilite) =>
      _civilitesDeGenre.contains(civilite.trim());

  /// [titre] (avec ou sans blanc final) est-il un titre professionnel, laissé
  /// en clair hors du masque (P2-343) ? Même liste que celle que la détection
  /// écarte d'une valeur ; exposée pour qu'un appelant (le sas Claude Code)
  /// n'en tienne pas une copie.
  static bool estTitreProfessionnel(String titre) =>
      _titresProfessionnels.contains(titre.trim());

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

  /// [mot] est-il un mot de document ou un mot courant qui côtoie un nom dans
  /// un nom de fichier (« Bilan_Pierre_Dupont.pdf ») ? Exposé pour qu'un
  /// appelant (le sas Claude Code) n'en tienne pas une copie.
  static bool estMotDeFichier(String mot) =>
      _motsCourants.contains(_foldAccents(mot.toLowerCase()));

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

  /// P2-1682 (mesure `agent/specs/P2-1646.md`) : « petit » et « grand », mots
  /// courants, sont aussi des patronymes fréquents. Collés à un prénom dans un
  /// nom de fichier (« petit-julie-bilan.pdf »), ils font partie du nom. Devant
  /// une extension seulement : une adresse web reste lue comme avant.
  static const _motsAussiPatronymes = {'petit', 'grand'};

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
                (j == i ||
                    !_motsCourants.contains(parties[j].group(0)!) ||
                    extension &&
                        _motsAussiPatronymes.contains(parties[j].group(0)!)))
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

  /// Une particule en capitales, mot entier : sans elle, la règle de P2-440
  /// n'a aucune prise et sa lecture est identique à celle de `main`.
  static final RegExp _uneParticuleCapitales = RegExp(
    '(?<![\\wÀ-ÿ\'’-])(?:DE|DU|DES|LE|LA|LES|VAN|VON|DER|DEN|DEL|DELLA|DI|DA|TER|TEN|EL|AL|BEN|BIN)'
    '(?![\\wÀ-ÿ\'’-])',
  );

  /// Additif par construction (3e reprise de #793, consigne du pilote) : la
  /// lecture de `main` (règle éteinte) est le plancher, la lecture avec la règle
  /// ne fait qu'ajouter. Aucun caractère masqué par `main` ne redevient lisible,
  /// quelles que soient les coïncidences avec une commune ou un lieu : le
  /// garde-fou des communes ne sert qu'à ne pas AJOUTER un masquage.
  /// Séparateur des clés composées de l'état d'un dossier (voir
  /// [patronymeEtabli]) : un caractère qu'aucun nom ne contient.
  static const String _sepEtat = '\u0000';

  /// Décompose [connus] (patronymes établis, dont les clés composées de
  /// [patronymeEtabli]) en deux états : celui de la lecture avec la règle
  /// (`tete`, tous les patronymes) et celui qu'aurait produit `main`
  /// (`plancher`, sans la règle). Sans clé composée, les deux sont [connus].
  static ({Set<String> tete, Set<String> plancher, bool compose})
      etatsDePatronymes(
    Set<String> connus,
  ) {
    if (!connus.any((k) => k.contains(_sepEtat))) {
      return (tete: connus, plancher: connus, compose: false);
    }
    final tete = <String>{};
    final plancher = <String>{};
    for (final k in connus) {
      if (!k.contains(_sepEtat)) {
        tete.add(k);
        plancher.add(k);
        continue;
      }
      final parties = k.split(_sepEtat);
      tete.add(parties.first);
      tete.addAll(parties.skip(1));
      plancher.addAll(parties.skip(1));
    }
    return (tete: tete, plancher: plancher, compose: true);
  }

  /// P2-1598 : les sept lettres d'une semaine, entières et dans l'ordre (« L Ma
  /// Me J V S D » en tête d'un planning). « Me » y est mercredi, pas « Maître »
  /// devant des initiales. Rien de plus court n'est écarté : « Me J. Vordu » et
  /// « L Ma Me J V S Dupont » restent lus.
  static final RegExp _enTeteDeJours = RegExp(
      r'(?<![\p{L}\p{N}.])L[ \t\u00A0\u202F]+Ma[ \t\u00A0\u202F]+Me'
      r'[ \t\u00A0\u202F]+J[ \t\u00A0\u202F]+V[ \t\u00A0\u202F]+S'
      r'[ \t\u00A0\u202F]+D(?![\p{L}\p{N}.])',
      unicode: true);

  /// P2-973 : « œ » et « Œ » sont hors de la classe de lettres des motifs :
  /// « le dossier de Œstreval » laissait le patronyme en clair. Le texte est
  /// RELU avec « é » et « É » à leur place (mêmes positions), comme pour les
  /// établissements (P2-942) : élargir la classe changerait le verdict des
  /// filtres et pourrait démasquer. La relecture ne fait qu'ajouter des noms là
  /// où la première lecture ne lit rien.
  @override
  List<DetectedEntity> detect(String text) {
    // P2-1083 : la lecture de réunion remet à faux le témoin de coupure avant
    // de lire ; la reprise doit le laisser comme la lecture le laisserait.
    final reunion = Interrupteurs.regleProf && Interrupteurs.coupeTitre;
    // P2-1083 : la façade relit le même texte sous plusieurs réglages ; la
    // lecture est reprise, le temps d'un appel à `redact`, tant que les
    // réglages qu'elle a lus n'ont pas changé.
    final lus = memoire<List<DetectedEntity>>(
        _natureDeLecture(), text, () => _lisNoms(text),
        empreinte: (entites) =>
            [for (final e in entites) '$e ${e.value}'].join(';'),
        remplaceCoupe: reunion);
    // Une lecture vide ces caches en finissant : une reprise aussi.
    _videCachesDeLecture();
    // Des entités neuves à chaque fois : la façade pose des notes dessus, par
    // identité, qui ne doivent pas passer d'une lecture à la suivante.
    final neuves = [
      for (final e in lus)
        DetectedEntity(
          type: e.type,
          start: e.start,
          end: e.end,
          value: e.value,
          confidence: e.confidence,
          tier: e.tier,
          provenance: e.provenance,
        ),
    ];
    final initiales = _initialesEnCapitales(text, neuves);
    // P2-1322 : la fonction d'un tableau tabulé ne fait pas partie du nom.
    final rendues = [for (final e in neuves) sansFonctionApresTabulation(e)];
    final lues = initiales.isEmpty
        ? rendues
        : ([...rendues, ...initiales]..sort((a, b) => a.start - b.start));
    final prouves = _nomsProuvesParCourriel(text, lues);
    final avecProuves = prouves.isEmpty
        ? lues
        : ([...lues, ...prouves]..sort((a, b) => a.start - b.start));
    final signes = _nomsDeSignatureEnCapitales(text, avecProuves);
    final avecSignes = signes.isEmpty
        ? avecProuves
        : ([...avecProuves, ...signes]..sort((a, b) => a.start - b.start));
    final seuls = _nomsSeulsSurLeurLigne(text, avecSignes);
    final avecSeuls = seuls.isEmpty
        ? avecSignes
        : ([...avecSignes, ...seuls]..sort((a, b) => a.start - b.start));
    final inconnus = _prenomsInconnusDevantCapitales(text, avecSeuls);
    final avecInconnus = inconnus.isEmpty
        ? avecSeuls
        : ([...avecSeuls, ...inconnus]..sort((a, b) => a.start - b.start));
    final collees = _initialesColleesAuNom(text, avecInconnus);
    final avecCollees = collees.isEmpty
        ? avecInconnus
        : ([...avecInconnus, ...collees]..sort((a, b) => a.start - b.start));
    final maitres = _nomsDeMaitre(text, avecCollees);
    final avecMaitres = maitres.isEmpty
        ? avecCollees
        : ([...avecCollees, ...maitres]..sort((a, b) => a.start - b.start));
    final bas = _nomsDerriereBasDeCasse(text, avecMaitres);
    final avecBas = bas.isEmpty
        ? avecMaitres
        : ([...avecMaitres, ...bas]..sort((a, b) => a.start - b.start));
    final troisiemes = _troisiemesMotsEnCapitales(text, avecBas);
    final avecTroisiemes = troisiemes.isEmpty
        ? avecBas
        : ([...avecBas, ...troisiemes]..sort((a, b) => a.start - b.start));
    final derriere = _nomsDerriereMotDeTete(text, avecTroisiemes);
    final tout = derriere.isEmpty
        ? avecTroisiemes
        : ([...avecTroisiemes, ...derriere]..sort((a, b) => a.start - b.start));
    final deux = _nomsSurDeuxLignes(text, tout);
    final avecDeux = deux.isEmpty
        ? tout
        : ([...tout, ...deux]..sort((a, b) => a.start - b.start));
    final signature = _prenomSeulEnDerniereLigne(text, avecDeux);
    final avecSignature = signature == null
        ? avecDeux
        : ([...avecDeux, signature]..sort((a, b) => a.start - b.start));
    final interpelles = _nomsInterpelles(text, avecSignature);
    final avecInterpelles = interpelles.isEmpty
        ? avecSignature
        : ([...avecSignature, ...interpelles]
          ..sort((a, b) => a.start - b.start));
    // P2-1598 : seul un empan entièrement dans les lettres de jours est écarté.
    final jours = _enTeteDeJours.allMatches(text).toList();
    return [
      for (final e in avecInterpelles)
        if (!_etiquetteRefSousUnePartie(text, e) &&
            !jours.any((m) => m.start <= e.start && e.end <= m.end))
          e,
    ];
  }

  /// Un mot à majuscule au début d'une phrase, d'une ligne ou après une
  /// virgule, suivi d'une adresse à la deuxième personne.
  /// La majuscule est exigée avant de regarder en arrière : sans cette garde,
  /// une longue suite de blancs serait relue à chaque position.
  static final RegExp _interpelle = RegExp(
    '(?=[$_majuscules])(?<=(?:^|[.!?…,\\n])$_h*)($_cap)(?='
    // « X, tu … », « X, peux-tu … », « X, c'est bon », « X, je te … ».
    '(?:$_h*,$_h*tu|$_h+tu$_h+(?:peux|pourras|pourrais|veux|voudrais|sais|as|'
    'es|vas|dois|devrais)|$_h*,?$_h*(?:peux|pourrais|pourras|veux|sais|as|es)'
    "-tu|$_h*,?$_h*c['’]est$_h+(?:bon|ok|noté|fait)|$_h*,?$_h*je$_h+te)"
    r'(?![\wÀ-ÿ]))',
    unicode: true,
  );

  /// Mots qui ouvrent un message et que ni le vocabulaire courant ni les mots
  /// écartés ne portent. Liste fermée, donc incomplète : un mot d'ouverture
  /// absent est masqué à tort devant « tu » (`LIMITES.md`).
  static const Set<String> _jamaisInterpelles = {
    'absolument', 'accueil', 'agenda', 'agent', 'allez', 'allo', 'allô', //
    'ami', 'amie', 'apparemment', 'appel', 'assez', 'attention', 'avant', //
    'aïe', 'bah', 'beaucoup', 'beh', 'beurk', 'bien', 'bienvenue', 'bilan', //
    'bises', 'bisous', 'bof', 'bon', 'bonne', 'bordel', 'bravo', 'bref', //
    'bureau', 'cahier', 'calme', 'car', 'carrément', 'certain', 'certes', //
    'chut', 'chéri', 'chérie', 'clairement', 'clé', 'comme', 'comment', //
    'compte', 'congé', 'contre', 'cool', 'copine', 'coucou', 'courage', //
    'courrier', 'cuisine', 'côté', 'dehors', 'depuis', 'dernier', 'dis', //
    'docteur', 'dommage', 'dont', 'doucement', 'déjà', 'désolé', 'désolée', //
    'ergo', 'euh', 'fait', 'feu', 'feuille', 'fiche', 'fini', 'flûte', //
    'franchement', 'félicitations', 'garde', 'globalement', 'grand', 'grave', //
    'gros', 'génial', 'hello', 'heureusement', 'hop', 'hourra', 'hum', 'ici', //
    'idéalement', 'impec', 'jamais', 'juré', 'juste', 'labo', 'logiquement', //
    'lol', 'madame', 'mail', 'maintenant', 'mais', 'mal', 'malheureusement', //
    'mdr', 'merde', 'message', 'miam', 'midi', 'mieux', 'moi', 'monsieur', //
    'mouais', 'même', 'nan', 'navré', 'nickel', 'niveau', 'nope', 'note', //
    'noté', 'nouvelle', 'noël', 'ok', 'okay', 'ouais', 'ouf', 'parce', //
    'pardon', 'parfait', 'partout', 'patience', 'pause', 'pendant', //
    'personnellement', 'petit', 'peu', 'pire', 'pis', 'plus', 'poste', //
    'pourquoi', 'premier', 'promis', 'prêt', 'psy', 'punaise', 'putain', //
    'pâques', 'quoi', 'rappel', 'repos', 'rien', 'salut', 'second', 'selon', //
    'semaine', 'sincèrement', 'sinon', 'sms', 'souvent', 'stop', 'stp', //
    'super', 'svp', 'sérieux', 'tableau', 'tantôt', 'techniquement', //
    'théoriquement', 'tiens', 'toi', 'ton', 'top', 'toutefois', 'tranquille', //
    'très', 'tél', 'urgent', 'veilleur', 'vite', 'vivement', 'voici', //
    'vraisemblablement', 'waouh', 'weekend', 'wow', 'yes', 'youpi', 'zut', //
    'évaluation', 'évidemment', //
    // P2-1818 : approbations, réactions et saluts absents des noms et des
    // prénoms de l'Insee, accents ôtés (un test le tient). Un mot qui y figure
    // reste masqué.
    'accepté', 'accordé', 'adjugé', 'adieu', 'affirmatif', 'approuvé', //
    'bisette', 'bizz', 'ciao', 'compris', 'confirmé', 'convenu', //
    'correct', 'enchanté', 'entendu', 'exact', 'fantastique', //
    'formidable', 'impeccable', 'négatif', 'reçu', 'sensationnel', //
    'superbe', 'sympa', 'tope', 'tranquillou', 'validée', 'volontiers', //
  };

  /// P2-1797 : « Durand, tu peux venir ? » restait en clair quand « Julie, … »
  /// était masqué (mesure P2-1781). La seule preuve est l'adresse directe : le
  /// mot ne doit être ni courant, ni écarté ailleurs. La confiance 0.6 le
  /// garde hors des noms qu'un `Dossier` reprend : un mot pris à tort ne se
  /// propage pas aux autres pièces.
  List<DetectedEntity> _nomsInterpelles(
      String text, List<DetectedEntity> base) {
    final ajouts = <DetectedEntity>[];
    for (final m in _interpelle.allMatches(text)) {
      final mot = m.group(1)!;
      final bas = mot.toLowerCase();
      if (mot.length < 3 ||
          _jamaisInterpelles.contains(bas) ||
          bas.endsWith('ment') ||
          _estMotEcarte(mot) ||
          estMotNeutre(bas) ||
          estMotCourant(_foldAccents(bas)) ||
          _isExcludedAcronym(mot.toUpperCase()) ||
          _estMotDEtablissement(mot) ||
          base.any((e) => e.start < m.end && e.end > m.start)) {
        continue;
      }
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: m.start,
        end: m.end,
        value: mot,
        confidence: 0.6,
      ));
    }
    return ajouts;
  }

  /// Une ligne réduite à un mot à majuscule initiale (ou en capitales).
  static final RegExp _ligneDUnMot = RegExp(
      r"^[ \t>\u00A0\u202F]*(\p{Lu}[\p{L}\p{M}'’-]+)[ \t\u00A0\u202F]*\r?$",
      unicode: true);

  static final RegExp _ligneDeCloture = RegExp(
      '^[ \\t>]*(?:${_formulesCloture.join('|')})$_h*[,.!]?$_h*\\r?\$',
      caseSensitive: false);

  /// P2-1549 : « Prénom⏎Nom » en signature, à prénom rare, partait en clair
  /// (190 à 200 sur 200, mesure P2-1522). La table intégrée de l'Insee ne porte
  /// pas ces prénoms : la seule preuve est la place. Juste sous une formule de
  /// clôture, deux lignes d'un mot chacune, aucune des deux un mot courant, un
  /// sigle, un statut ou un mot de structure. Pas sous « -- » : la règle y
  /// masquait 42 fins de message sans personne de plus sur 200 (borne : 5).
  /// La confiance 0,5 n'apprend rien au dossier.
  static List<DetectedEntity> _nomsSurDeuxLignes(
      String text, List<DetectedEntity> lus) {
    if (!text.contains('\n')) return const [];
    final lignes = text.split('\n');

    /// Le mot de la ligne [i] s'il peut être une moitié de nom.
    String? mot(int i) {
      final m = _ligneDUnMot.firstMatch(lignes[i]);
      if (m == null) return null;
      final mot = m.group(1)!;
      final plat = _plat(mot);
      if (estMotCourant(mot.toLowerCase(), aussiEs: true) ||
          estMotCourant(plat, aussiEs: true) ||
          (mot == mot.toUpperCase() && _isExcludedAcronym(mot)) ||
          _estStatut(mot) ||
          _joursEtMoisPlats.contains(plat) ||
          _motsStructure.any((s) => _plat(s) == plat) ||
          etablissementKeywords.any((s) => _plat(s) == plat)) {
        return null;
      }
      return mot;
    }

    final trouves = <DetectedEntity>[];
    var debut = 0;
    var apresCloture = false;
    for (var i = 0; i + 1 < lignes.length; i++) {
      final ligne = lignes[i];
      if (apresCloture && ligne.trim().isNotEmpty) {
        final prenom = mot(i);
        final nom = prenom == null ? null : mot(i + 1);
        if (nom != null) {
          for (final (d, valeur) in [
            (debut + ligne.indexOf(prenom!), prenom),
            (debut + ligne.length + 1 + lignes[i + 1].indexOf(nom), nom),
          ]) {
            final fin = d + valeur.length;
            if (lus.any((e) => e.start < fin && e.end > d)) continue;
            trouves.add(DetectedEntity(
              type: EntityType.nom,
              start: d,
              end: fin,
              value: valeur,
              confidence: 0.5,
            ));
          }
        }
      }
      if (ligne.trim().isNotEmpty) {
        apresCloture = _ligneDeCloture.hasMatch(ligne);
      }
      debut += ligne.length + 1;
    }
    return trouves;
  }

  /// P2-1448 : « Merci.⏎Timéo » signe un message ; la liste écrite à la main
  /// ignore ce prénom, et un mot seul en tête de ligne n'est lu par aucune
  /// autre règle. La dernière ligne écrite, réduite à un prénom de la table
  /// intégrée de l'Insee, est masquée. Elle doit suivre une autre ligne. Les
  /// prénoms qui sont aussi des mots (« Santé », « Parfait ») le sont aussi, sauf
  /// les mois : un mot de trop vaut mieux qu'une signature en clair. La confiance
  /// 0,5 n'apprend rien au dossier.
  static DetectedEntity? _prenomSeulEnDerniereLigne(
      String text, List<DetectedEntity> lus) {
    final ecrit = text.trimRight();
    final saut = ecrit.lastIndexOf('\n');
    if (saut < 0 || ecrit.substring(0, saut).trim().isEmpty) return null;
    final m = _signatureDUnMot.firstMatch(ecrit.substring(saut + 1));
    if (m == null) return null;
    final mot = m.group(2)!;
    final debut = saut + 1 + m.group(1)!.length;
    final fin = debut + mot.length;
    final avant = ecrit.substring(0, saut).trimRight();
    // « ALLARD⏎Solène » : un nom puis un prénom coupés en deux lignes, forme
    // que la règle ne lit pas. « IDE », « EHPAD » : un sigle, pas un prénom.
    if (_motEnCapitales
            .hasMatch(avant.substring(avant.lastIndexOf('\n') + 1).trim()) ||
        (mot == mot.toUpperCase() && _isExcludedAcronym(mot)) ||
        _estStatut(mot) ||
        // « 39100 Dole⏎France » : le pays qui finit une adresse.
        (_plat(mot) == 'france' &&
            _codePostalDansLaLigne
                .hasMatch(avant.substring(avant.lastIndexOf('\n') + 1))) ||
        // « Avril », « Mars » : un titre de planning plus souvent qu'un nom.
        _joursEtMoisPlats.contains(_plat(mot)) ||
        !_prenomsDeReference.estPrenom(normName(mot)) ||
        lus.any((e) => e.start < fin && e.end > debut)) {
      return null;
    }
    return DetectedEntity(
      type: EntityType.nom,
      start: debut,
      end: fin,
      value: mot,
      confidence: 0.5,
    );
  }

  static final RegExp _codePostalDansLaLigne =
      RegExp(r'(?<![0-9])[0-9]{5}(?![0-9])');

  static final RegExp _signatureDUnMot = RegExp(
      r'^([ \t\u00A0\u202F]*(?:[—–-][ \t\u00A0\u202F]*)?)'
      r"(\p{Lu}[\p{L}\p{M}'’-]+)[ \t\u00A0\u202F]*[.!]?$",
      unicode: true);

  /// Les mots de tête de la mesure P2-1476 (impératifs, prépositions,
  /// conjonctions, adverbes). Liste **fermée** : derrière une civilité, un mot
  /// en minuscules quelconque (« Madame la Directrice ») n'ouvre rien.
  static const String _motsDeTete =
      'ajoute|appelle|contacte|préviens|vois|informe|relance|note|inscris|'
      'retire|invite|rappelle|prévois|envoie|transmets|demande|joins|'
      'accompagne|reçois|oriente|signale|vérifie|ajoutez|appelez|contactez|'
      'prévenez|voyez|notez|merci|confirme|planifie|convoque|raye|mets|cite|'
      'pour|avec|sans|chez|vers|selon|après|avant|depuis|pendant|entre|contre|'
      'sous|sur|par|envers|malgré|parmi|devant|derrière|comme|puis|et|ou|mais|'
      'car|donc|si|quand|lorsque|aussi|ensuite|enfin|demain|hier|'
      'aujourd[\'’]hui|ainsi|alors|encore|déjà|bientôt|toujours|jamais|'
      'souvent|parfois|surtout|seulement|seul|même|ici|là|peut-être|vraiment|'
      'également|notamment|exceptionnellement|désormais|maintenant|autrement|'
      'cependant|pourtant|finalement|vite|bien|voici';

  /// « Mme appelle Zorbavel » (P2-1497) : civilité, mot de tête en minuscules,
  /// puis le nom à majuscule. La civilité a sa majuscule, le mot non ; tout sur
  /// la même ligne. Le second mot du nom est facultatif.
  static final RegExp _civilitePuisMotDeTete = RegExp(
    r'(?<![\wÀ-ÿ-])(?:M\.|Mr\.?|Mme\.?|Mlle\.?|Madame|Monsieur|Mademoiselle|'
    r'Dre?\.?|Docteure?|Pr\.?|Professeure?)'
    '$_h+(?:$_motsDeTete)$_h+'
    '($_unite)(?:$_h+($_unite))?'
    r"(?![\wÀ-ÿ'’-])",
  );

  /// Vrai si [unite], derrière un mot de tête, peut être un nom : ni jour, ni
  /// mois, ni civilité, ni mot grammatical ou courant, ni sigle, ni
  /// établissement.
  static bool _nomDerriereMotDeTete(String unite) {
    final mot = unite.split(_blancDansNom).last;
    final cle = _foldAccents(mot.toLowerCase()).replaceAll('’', "'");
    return !_joursEtMoisPlats.contains(cle) &&
        !_civilitesEtTitres.contains(cle) &&
        !_motsGrammaticaux.contains(cle) &&
        !vocabulaireCourant.contains(cle) &&
        !_excludedAcronyms.contains(mot) &&
        !_siglesOrganismes.contains(mot) &&
        !_appelsDeService.contains(cle) &&
        !_estMotDEtablissement(mot);
  }

  /// Ce qu'on « appelle » sans que ce soit une personne.
  static const Set<String> _appelsDeService = {
    'merci', 'samu', 'smur', 'sdis', 'chu', 'chs', 'cmp', 'ssiad', 'esat', //
  };

  static const Set<String> _joursEtMoisPlats = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
    'septembre', 'octobre', 'novembre', 'decembre', //
  };

  /// P2-1497 : le mot de tête était lu comme le nom et masqué à sa place, le
  /// nom partait en clair. Cette lecture **ajoute** le nom ; elle ne retire rien.
  static List<DetectedEntity> _nomsDerriereMotDeTete(
      String text, List<DetectedEntity> lus) {
    final ajouts = <DetectedEntity>[];
    var suivante = 0;
    var finPrise = 0;
    for (final m in _civilitePuisMotDeTete.allMatches(text)) {
      final premier = m.group(1)!;
      if (!_nomDerriereMotDeTete(premier)) continue;
      final second = m.group(2);
      final debut = second == null
          ? m.end - premier.length
          : text.lastIndexOf(premier, m.end - second.length - 1);
      final fin = second != null && _nomDerriereMotDeTete(second)
          ? m.end
          : debut + premier.length;
      // Entités et lectures viennent dans l'ordre du texte : un seul passage.
      while (suivante < lus.length && lus[suivante].start <= debut) {
        if (lus[suivante].type == EntityType.nom) {
          finPrise = max(finPrise, lus[suivante].end);
        }
        suivante++;
      }
      final debutNom = max(debut, finPrise);
      if (debutNom >= fin) continue;
      final valeur = text.substring(debutNom, fin).trimLeft();
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: fin - valeur.length,
        end: fin,
        value: valeur,
        confidence: 0.6,
      ));
    }
    return ajouts;
  }

  /// P2-1376 (F1 de P2-1372) : « PRÉNOM NOM NOM » seul sur sa ligne, dont les
  /// deux premiers mots sont déjà masqués, laissait le troisième en clair. Le
  /// troisième n'est ajouté que s'il n'est ni un mot courant, ni un verbe, ni
  /// un mot de document ou de structure : « PAUL MARTIN ABSENT » reste lisible.
  /// Aucune ligne n'est ouverte par cette règle : sans les deux mots déjà lus,
  /// elle ne masque rien.
  static List<DetectedEntity> _troisiemesMotsEnCapitales(
      String text, List<DetectedEntity> lus) {
    final ajouts = <DetectedEntity>[];
    var suivante = 0;
    var finPrise = 0;
    // Lignes et entités viennent dans l'ordre du texte : un seul passage.
    bool couvert(int debut, int fin) {
      while (suivante < lus.length && lus[suivante].start <= debut) {
        if (lus[suivante].type == EntityType.nom) {
          finPrise = max(finPrise, lus[suivante].end);
        }
        suivante++;
      }
      return finPrise >= fin;
    }

    for (final l in _ligne.allMatches(text)) {
      final brute = l.group(0)!;
      final ligne = brute.trim();
      if (ligne.isEmpty || ligne.length > 60) continue;
      final m = _troisMotsEnCapitales.firstMatch(ligne);
      if (m == null) continue;
      final debut = l.start + brute.indexOf(ligne);
      final troisieme = m.group(3)!;
      final debutTroisieme = debut + ligne.length - troisieme.length;
      final premier = m.group(1)!;
      final second = m.group(2)!;
      if (!couvert(debut, debut + premier.length)) continue;
      final debutSecond = debut + ligne.indexOf(second, premier.length);
      if (!couvert(debutSecond, debutSecond + second.length)) continue;
      // Couvert en partie ou en entier par une autre lecture : rien à ajouter.
      if (couvert(debutTroisieme, debutTroisieme + 1)) continue;
      if (suivante < lus.length &&
          lus[suivante].start < debutTroisieme + troisieme.length) {
        continue;
      }
      if (_motDEnseigne.hasMatch(premier) ||
          _motDEnseigne.hasMatch(second) ||
          !_patronymePossibleEnTroisieme(troisieme)) {
        continue;
      }
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debutTroisieme,
        end: debutTroisieme + troisieme.length,
        value: troisieme,
        confidence: 0.5,
      ));
    }
    return ajouts;
  }

  static bool _patronymePossibleEnTroisieme(String mot) {
    final plat = _plat(mot);
    // Trois lettres ou moins (« RDV », « ASH ») et finale en « É »
    // (« SIGNÉ », « HOSPITALISÉE ») : sigles et participes. « ANDRÉ » en
    // troisième mot reste alors lisible, comme avant cette règle.
    return plat.length > 3 &&
        !_finEnEAigu.hasMatch(mot) &&
        !_jamaisEnTroisieme.contains(plat) &&
        !estMotCourant(mot.toLowerCase(), aussiEs: true) &&
        !estMotCourant(plat, aussiEs: true) &&
        !estMotNeutre(mot.toLowerCase()) &&
        !_estStatut(mot) &&
        !estVerbeConjugue(mot.toLowerCase()) &&
        !nomsCommunsSujet.contains(plat) &&
        !motsDeDocument.contains(plat) &&
        !_etatsDeVeuve.contains(plat) &&
        !_motsApresParente.contains(plat) &&
        !_neProlongePasUnNom.contains(plat) &&
        !_metiersSansPatronyme.contains(plat) &&
        _patronymeDeSignature(mot);
  }

  static final RegExp _finEnEAigu = RegExp(r'(?:É|é)(?:E|e)?(?:S|s)?$');

  /// Ce qui se note après un nom dans une transmission, un planning ou une
  /// liste et que les autres vocabulaires ne portent pas. Liste fermée, écrite
  /// d'après la langue ; un mot absent d'ici est masqué avec le nom (perte de
  /// lisibilité, pas une fuite). Sans accent, minuscules.
  static final Set<String> _jamaisEnTroisieme =
      ('admis admise aile apres arrivee avant conge conges chambre depart '
              'devis entree entrant etage fille fils fini finie frere jour '
              'isolement niveau nuit ortho parti partie pasa present presente '
              'rappel retour sortant sortante sortie soeur ssiad urgent urgente '
              'usld ehpad fait faite absent absente malade matin soir repos '
              'garde astreinte secteur unite mecs esat savs sessad camsp cmpp '
              'ergo kine kinesitherapie podologue coiffeur permission hospice '
              'urgences bloc reveil anniversaire transport ambulance taxi '
              'lunettes chaussures appareil dentier linge argent tabac '
              'promenade activite atelier gouter diner dejeuner petitdejeuner '
              'coucher lever change mobilisation prevention escarre pansement '
              'pansements prelevement analyse vaccin grippe covid fievre '
              'douleur diarrhee constipation hydratation perfusion sonde '
              'oxygene aerosol insuline morphine surveillance prescription '
              'commander prevenir rappeler contacter attendre revoir faire '
              'venir partir demain hier moins stable aggravation amelioration '
              'normal correct difficile opposant confus anxieux deambule '
              'somnolent debout assis autonome dependant marche fauteuil '
              'deambulateur canne barrieres '
              // P2-1421 : relevés sur 150 mots écrits sans relire la liste ;
              // aucun n'est aux fichiers de l'Insee.
              'teletravail rire soif constipe errance objectif rendezvous '
              'soutien neuroleptique cauchemar humide continent pastille '
              'picotement mouchoir')
          .split(' ')
          .toSet();

  static final RegExp _troisMotsEnCapitales = RegExp(
      r"^(\p{Lu}[\p{Lu}'’-]+)[ \t\u00A0]+(\p{Lu}[\p{Lu}'’-]+)[ \t\u00A0]+"
      r"(\p{Lu}[\p{Lu}'’-]+)$",
      unicode: true);

  /// P2-1375 : « Réf. » au début de la ligne qui suit « c/ Nom » est
  /// l'étiquette du numéro de dossier, pas un nom, bien que « REF » soit au
  /// fichier des prénoms (accord du mainteneur, décision 337). Exigés tous
  /// ensemble : l'accent et le point, le début de ligne, un chiffre juste
  /// après, et « c/ Nom » à la fin de la ligne précédente. Tout le reste
  /// (« Ref. », « RÉF. », « Réf » sans point, ailleurs) est inchangé.
  static bool _etiquetteRefSousUnePartie(String text, DetectedEntity e) {
    if (e.type != EntityType.nom || e.value != 'Réf') return false;
    if (_numeroApresRef.matchAsPrefix(text, e.end) == null) return false;
    var i = e.start - 1;
    if (i < 0 || text[i] != '\n') return false;
    if (i > 0 && text[i - 1] == '\r') i--;
    final debut = i == 0 ? 0 : text.lastIndexOf('\n', i - 1) + 1;
    return _finContrePartie.hasMatch(text.substring(debut, i));
  }

  static final RegExp _numeroApresRef = RegExp('\\.$_h*[0-9]');

  static final RegExp _finContrePartie = RegExp(
      '(?<![\\p{L}\\p{N}_])[cC]/$_h*(?:(?:Me|Dr)$_h+)?$_partie$_h*\$',
      unicode: true);

  /// Un mot à capitale initiale, puis un NOM en capitales (particules et second
  /// nom compris). Quatre lettres au moins pour chacun : le vocabulaire
  /// courant n'en a pas de plus court (« Réf », « Lit »), et les sigles de trois
  /// lettres suivent souvent un nom ou un logiciel (« CDI », « CLI », « HAS »).
  static final RegExp _motPuisCapitales = RegExp(
    r'(?<![\p{L}\p{M}\p{N}_@])'
    r'(\p{Lu}[\p{Ll}\p{M}]{3,}(?:-\p{Lu}[\p{Ll}\p{M}]+)*)'
    r'[ \u00A0\u202F]+'
    r'((?:(?:DE|DU|DES|LE|LA|VAN|VON|BEN|EL|AL)[ \u00A0\u202F]+){0,2}'
    r"(?:[DL]['’])?\p{Lu}[\p{Lu}\p{M}]{3,}(?:-\p{Lu}[\p{Lu}\p{M}]+)*)"
    r"(?![\p{L}\p{M}\p{N}_@]|['’-]\p{L})",
    unicode: true,
  );

  /// Les lieux et services qui s'écrivent devant un nom en capitales
  /// (« Unité TILLEUL ») : jamais un prénom (P2-1329, P2-1325).
  static const Set<String> _motsDeLieuDevantCapitales = {
    'unite', 'pole', 'residence', 'batiment', 'salle', 'aile', 'zone', //
    'foyer', 'pavillon', 'place', 'espace', 'centre', 'villa', 'service',
    'secteur',
  };

  /// [mot], écrit à capitale devant un NOM en capitales, peut-il être un prénom
  /// que les listes ne connaissent pas ?
  static bool _peutEtrePrenomInconnu(String mot) {
    final bas = mot.toLowerCase();
    final plat = _plat(mot);
    if (_motsDeLieuDevantCapitales.contains(plat) ||
        motsOrdinairesAussiNoms.contains(plat) ||
        _motsGrammaticaux.contains(plat) ||
        _civilitesEtTitres.contains(plat) ||
        _motsVoisinsNeutres.contains(bas) ||
        _salutations.contains(mot) ||
        _prepositionsDeTete.contains(bas) ||
        _prepositionsHomonymes.contains(bas) ||
        verbesDeConsigne.contains(bas) ||
        estMotNeutre(bas) ||
        _debutsDePhraseSansCasse.hasMatch(mot)) {
      return false;
    }
    // « Sous-Directeur » : chaque partie est un mot ordinaire.
    // Un prénom des listes a ses propres règles (« Claire MAS sous Bois »).
    return !_estPrenomDeCellule(mot) &&
        !estPrenomConnu(mot) &&
        !plat.split('-').every(estMotCourant);
  }

  static bool _peutEtrePatronymeEnCapitales(String nom) {
    final dernier = nom.split(_blancDansNom).last;
    return !_isExcludedAcronym(dernier) && !estMotCourant(_plat(dernier));
  }

  /// P2-1344 (voie C de P2-1329) : « Il dit que Soanig DURAND était là ». Le
  /// prénom est absent des listes, donc aucune règle ne lisait la paire. Elle
  /// est masquée quand aucun des deux mots n'est un mot ordinaire ; un mot qui
  /// est à la fois ordinaire et un nom ([motsOrdinairesAussiNoms]) ne tient pas
  /// lieu de prénom.
  ///
  /// Lecture ajoutée après les autres : elle ne retire ni ne déplace rien, et la
  /// confiance 0,5 n'apprend rien au dossier (un logiciel pris à tort ne doit
  /// pas être masqué ailleurs).
  static List<DetectedEntity> _prenomsInconnusDevantCapitales(
      String text, List<DetectedEntity> lus) {
    final paires = _motPuisCapitales.allMatches(text).toList();
    if (paires.isEmpty) return const [];
    final courriels = const EmailDetector().detect(text);
    // Les places prises, triées : un seul passage sur elles.
    final pris = [
      for (final e in [...lus, ...courriels]) (e.start, e.end)
    ]..sort((a, b) => a.$1 - b.$1);
    var suivante = 0;
    var finPrise = 0;
    bool libre(int debut, int fin) {
      while (suivante < pris.length && pris[suivante].$1 <= debut) {
        finPrise = max(finPrise, pris[suivante].$2);
        suivante++;
      }
      return debut >= finPrise &&
          (suivante == pris.length || pris[suivante].$1 >= fin);
    }

    final ajouts = <DetectedEntity>[];
    void ajoute(int debut, int fin) => ajouts.add(DetectedEntity(
          type: EntityType.nom,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.5,
        ));
    for (final m in paires) {
      final prenom = m.group(1)!;
      final nom = m.group(2)!;
      // « Pierre L. Petit ALLARD » : derrière une initiale, le mot est déjà un
      // patronyme, et le prendre pour un prénom découpait le nom déjà lu.
      if (!_peutEtrePrenomInconnu(prenom) ||
          !_peutEtrePatronymeEnCapitales(nom) ||
          _initialeDevant
              .hasMatch(text.substring(max(0, m.start - 5), m.start))) {
        continue;
      }
      final finPrenom = m.start + prenom.length;
      final debutNom = m.end - nom.length;
      final prenomLibre = libre(m.start, finPrenom);
      final nomLibre = libre(debutNom, m.end);
      if (prenomLibre && nomLibre) {
        ajoute(m.start, m.end);
      } else if (prenomLibre) {
        ajoute(m.start, finPrenom);
      } else if (nomLibre) {
        ajoute(debutNom, m.end);
      }
    }
    return ajouts;
  }

  /// P2-1466 ajoute « Prénom Nom » en casse de titre quand le prénom est rare
  /// (5 à 19 naissances à l'Insee, sous le seuil des listes), seul sur sa
  /// ligne : au-dessus d'un téléphone ou d'un courriel (P2-1482), derrière un
  /// tiret, ou en fin de texte.
  /// Le fichier est la preuve : sans lui, deux mots inconnus font aussi bien
  /// une enseigne (P2-1435, fermée pour ce coût).
  ///
  /// P2-1361 : « Arjun DE LA ROCHE-AUBERT », « JOSIANE VAN DEN BERGHE » ou
  /// « Soanig DIALLO » seuls sur leur ligne, au-dessus de coordonnées ou d'une
  /// date de naissance. Même exigence que la signature en capitales (P2-1346) :
  /// la ligne ouvre un bloc et la preuve suit dans les quatre lignes. Le prénom
  /// doit être reconnu, avec une particule ou la casse « Prénom NOM » : sans
  /// cela « OUVRIER DU BÂTIMENT » ou « TABLEAU NUTRITION » passeraient pour
  /// des noms. Seuls les caractères encore en clair sont ajoutés.
  static List<DetectedEntity> _nomsSeulsSurLeurLigne(
      String text, List<DetectedEntity> lus) {
    if (!text.contains('\n')) return const [];
    final lignes = _ligne.allMatches(text).toList();
    // La quatrième valeur marque un prénom rare (P2-1466) ; la cinquième, une
    // ligne que sa place suffit à désigner (tiret, fin de texte).
    final noms = <(int, int, int, bool, bool)>[];
    var derniere = lignes.length - 1;
    while (derniere > 0 && lignes[derniere].group(0)!.trim().isEmpty) {
      derniere--;
    }
    for (var i = 0; i < lignes.length; i++) {
      final brute = lignes[i].group(0)!;
      var ligne = brute.trim();
      if (ligne.isEmpty) continue;
      final tiret = _tiretDeSignature.firstMatch(ligne);
      if (tiret != null) ligne = ligne.substring(tiret.end);
      // P2-1480 : « Prénom Nom - Métier », le métier reste hors du nom.
      final metier = _metierAuBout.firstMatch(ligne);
      if (metier != null) ligne = ligne.substring(0, metier.start);
      if (ligne.length > 60) continue;
      // P2-1481 : « A B et C D », deux personnes sur une ligne.
      final deux = _deuxPersonnes.firstMatch(ligne);
      final segments = <(RegExpMatch, int)>[];
      if (deux != null) {
        final a = _prenomParticuleNom.firstMatch(deux.group(1)!);
        final b = _prenomParticuleNom.firstMatch(deux.group(2)!);
        // Les deux prénoms doivent être au fichier : sinon la ligne n'est pas
        // lue.
        if (a != null && b != null) {
          segments
            ..add((a, 0))
            ..add((b, ligne.length - deux.group(2)!.length));
        }
      } else {
        final m = _prenomParticuleNom.firstMatch(ligne);
        if (m != null) segments.add((m, 0));
      }
      if (segments.isEmpty) continue;
      final avant = i == 0 ? '' : lignes[i - 1].group(0)!.trim();
      if (avant.isNotEmpty && !_finDeBloc.hasMatch(avant)) continue;
      final debutLigne = lignes[i].start + brute.indexOf(ligne);
      final lus2 = <(int, int, int, bool, bool)>[];
      for (final (m, decalage) in segments) {
        final prenom = m.group(1)!;
        final particule = m.group(2);
        final nom = m.group(3)!;
        if (!_patronymeDeSignature(nom) ||
            motsDeDocument.contains(_plat(nom)) ||
            motsDeDocument.contains(_plat(prenom))) {
          break;
        }
        final forme =
            particule != null || (!_enCapitales(prenom) && _enCapitales(nom));
        // Derrière un tiret ou devant un métier, seule la règle du prénom rare
        // lit la ligne.
        final connu = tiret == null &&
            metier == null &&
            forme &&
            _prenomDeSignature(prenom);
        final rare = particule == null &&
            !_enCapitales(prenom) &&
            !_enCapitales(nom) &&
            _prenomRare(prenom) &&
            _motInconnu(prenom) &&
            !_motDEnseignePossible(prenom);
        // Dans une paire, un prénom courant compte aussi : l'autre est rare
        // ou la ligne est déjà lue.
        final courant = deux != null &&
            particule == null &&
            !_enCapitales(prenom) &&
            !_enCapitales(nom) &&
            _prenomDeSignature(prenom);
        if (!connu && !rare && !courant) break;
        final debut = debutLigne + decalage;
        lus2.add((
          debut,
          debut + m.group(0)!.length,
          i,
          !connu,
          !connu && (tiret != null || i == derniere),
        ));
      }
      if (lus2.length == segments.length) noms.addAll(lus2);
    }
    if (noms.isEmpty) return const [];

    final telephones = [
      for (final e in const TelephoneDetector().detect(text)) e.start,
    ];
    final courriels = [
      for (final e in const EmailDetector().detect(text)) e.start,
    ];
    // P2-1482 : un courriel seul prouve un prénom rare comme un téléphone.
    final preuvesDeRare = [...telephones, ...courriels]..sort();
    var telephone = 0;
    final preuves = [
      ...telephones,
      for (final e in const AdresseDetector().detect(text)) e.start,
      ...courriels,
      for (final m in _codePostalEtVille.allMatches(text)) m.start,
      for (final m in _ligneDeNaissance.allMatches(text)) m.start,
    ]..sort();
    final ajouts = <DetectedEntity>[];
    var preuve = 0;
    var suivante = 0;
    for (final (debut, fin, i, rare, placeSuffit) in noms) {
      var borne = lignes[i].end;
      for (var j = i + 1; j < lignes.length && j <= i + 4; j++) {
        if (lignes[j].group(0)!.trim().isEmpty) break;
        borne = lignes[j].end;
      }
      while (suivante < lus.length && lus[suivante].end <= debut) {
        suivante++;
      }
      if (!placeSuffit) {
        if (rare) {
          while (telephone < preuvesDeRare.length &&
              preuvesDeRare[telephone] < lignes[i].end) {
            telephone++;
          }
          if (telephone == preuvesDeRare.length ||
              preuvesDeRare[telephone] >= borne) {
            continue;
          }
        } else {
          while (preuve < preuves.length && preuves[preuve] < lignes[i].end) {
            preuve++;
          }
          if (preuve == preuves.length || preuves[preuve] >= borne) continue;
        }
      }
      var curseur = debut;
      void ajoute(int jusqua) {
        final morceau = text.substring(curseur, jusqua).trim();
        if (morceau.isEmpty || _quesDesParticules.hasMatch(morceau)) return;
        final a = text.indexOf(morceau, curseur);
        ajouts.add(DetectedEntity(
          type: EntityType.nom,
          start: a,
          end: a + morceau.length,
          value: morceau,
          confidence: 0.5,
        ));
      }

      for (var k = suivante; k < lus.length && lus[k].start < fin; k++) {
        if (lus[k].start > curseur) ajoute(lus[k].start);
        curseur = max(curseur, lus[k].end);
      }
      if (curseur < fin) ajoute(fin);
    }
    return ajouts;
  }

  /// P2-1436 (fiche 2 de P2-1387) : « SZorbel » seul sur sa ligne, initiale
  /// collée au nom. Deux capitales ne prouvent rien (« EBay », « DMax ») : le
  /// nom doit reparaître dans le texte derrière un mot à la même initiale, ou
  /// dans une adresse « s.zorbel@ » ou « szorbel@ ». Lecture ajoutée après les
  /// autres : elle ne retire ni ne déplace rien.
  static List<DetectedEntity> _initialesColleesAuNom(
      String text, List<DetectedEntity> lus) {
    final candidats = _ligneInitialeCollee.allMatches(text).toList();
    if (candidats.isEmpty) return const [];
    final preuves = <String>{
      for (final m in _motPuisMot.allMatches(text))
        if (!estMotCourant(m.group(1)!.toLowerCase()))
          '${_plat(m.group(1)![0])}${_plat(m.group(2)!)}',
      for (final e in const EmailDetector().detect(text))
        _plat(e.value.split('@').first).replaceAll('.', ''),
    };
    final ajouts = <DetectedEntity>[];
    // Les candidats viennent dans l'ordre du texte : un seul passage sur `lus`.
    var lu = 0;
    var finPrise = 0;
    for (final m in candidats) {
      final mot = m.group(1)!;
      final debut = m.start + m.group(0)!.indexOf(mot);
      while (lu < lus.length && lus[lu].start <= debut) {
        finPrise = max(finPrise, lus[lu].end);
        lu++;
      }
      if (debut < finPrise ||
          (lu < lus.length && lus[lu].start < debut + mot.length) ||
          !preuves.contains(_plat(mot))) {
        continue;
      }
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: debut + mot.length,
        value: mot,
        confidence: 0.5,
      ));
    }
    return ajouts;
  }

  static final RegExp _ligneInitialeCollee = RegExp(
      r"^[ \t]*(\p{Lu}\p{Lu}\p{Ll}+(?:['’-]\p{Lu}\p{Ll}+)*)[ \t\r]*$",
      multiLine: true,
      unicode: true);

  /// Deux mots à majuscule côte à côte, les paires qui se chevauchent comprises.
  static final RegExp _motPuisMot = RegExp(
      r"(?<![\p{L}'’-])(?=(\p{Lu}[\p{L}'’-]+)[ \t\u00A0]+"
      r"(\p{Lu}[\p{L}'’-]+))",
      unicode: true);

  static bool _enCapitales(String mot) => mot == mot.toUpperCase();

  /// Prénoms d'effectif 5 à 19, lus au premier appel (P2-1466).
  static final Set<String> _prenomsRares =
      prenomsRaresIntegres.split('\n').toSet()..remove('');

  static bool _prenomRare(String mot) => _prenomsRares.contains(normName(mot));

  static final RegExp _tiretDeSignature = RegExp('^[—–-][ \t\u00A0]+');

  /// P2-1480 : un tiret puis un métier au bout de la ligne de signature. Liste
  /// fermée : « Verte Rive - Prêt-à-porter » reste une enseigne.
  static final RegExp _metierAuBout = RegExp(
      '[ \t\u00A0]+[—–-][ \t\u00A0]+'
      '(?:infirmi(?:er|ère)|aide-soignante?|auxiliaire|médecin|psychologue|'
      'psychiatre|gériatre|neuropsychologue|kinésithérapeute|ergothérapeute|'
      'orthophoniste|psychomotricien(?:ne)?|diététicien(?:ne)?|'
      'pharmacien(?:ne)?|sage-femme|cadre|chef(?:fe)?|direct(?:eur|rice)|'
      'secrétaire|comptable|éducat(?:eur|rice)|monit(?:eur|rice)|'
      'animat(?:eur|rice)|assistante?|coordinat(?:eur|rice)|gestionnaire|'
      'responsable|stagiaire|IDEC?|ASH)s?'
      r'(?![\p{L}-]).*$',
      caseSensitive: false,
      unicode: true);

  static final RegExp _deuxPersonnes =
      RegExp('^(.+?)[ \t\u00A0]+et[ \t\u00A0]+(.+)\$');

  /// Mot que les textes écrivent aussi comme un mot ordinaire (« Côte »,
  /// « Alliance ») ou qui désigne une structure : seul, il ne prouve pas une
  /// personne (P2-1435).
  static bool _motDEnseignePossible(String mot) {
    final plat = _plat(mot);
    return motsOrdinairesAussiNoms.contains(plat) || motsNeutres.contains(plat);
  }

  static const String _particulesDeNom =
      r'(?:[Dd]e[ \t\u00A0]+[Ll]a|DE[ \t\u00A0]+LA|[Vv]an(?:[ \t\u00A0]+de[nr])?|'
      r'VAN(?:[ \t\u00A0]+DE[NR])?|[Vv]on|VON|[Dd]e|DE|[Dd]u|DU|[Dd]es|DES|'
      r"[Ll]e|LE|[Ll]a|LA|[Ee]l|EL)[ \t\u00A0]+|[dD]['’]";

  static final RegExp _prenomParticuleNom = RegExp(
      "^(\\p{Lu}[\\p{L}'’-]+)[ \\t\u00A0]+($_particulesDeNom)?"
      r"(\p{Lu}[\p{L}'’-]+)$",
      unicode: true);

  static final RegExp _quesDesParticules =
      RegExp('^(?:(?:$_particulesDeNom) *)+\$', caseSensitive: false);

  static final RegExp _ligneDeNaissance = RegExp(
      r'^[ \t]*(?:n[ée](?:\(e\)|e)?[ \t\u00A0]+le\b|date de naissance)',
      caseSensitive: false,
      multiLine: true,
      unicode: true);

  /// P2-1346 (F2 de P2-1326) : la ligne de nom d'une signature sans courriel à
  /// son nom, au-dessus d'un téléphone ou d'une adresse. Trois formes, chacune
  /// seule sur sa ligne : « NOM⏎Prénom », « PRÉNOM NOM » et « MAÎTRE PRÉNOM
  /// NOM » en capitales. Le prénom doit être reconnu et la ligne doit ouvrir
  /// un bloc (début, ligne vide, « -- » ou fin de phrase) : sans cela un titre
  /// de rubrique passerait pour un nom. Lecture ajoutée après les autres : elle
  /// ne retire ni ne déplace rien.
  static List<DetectedEntity> _nomsDeSignatureEnCapitales(
      String text, List<DetectedEntity> lus) {
    if (!text.contains('\n')) return const [];
    final lignes = _ligne.allMatches(text).toList();
    final noms = <(int, int)>[];
    final premierTexte = text.indexOf(RegExp(r'\S'));
    final ouvertures = <int>[];
    // Les lignes viennent dans l'ordre du texte : un seul passage sur `lus`.
    var lu = 0;
    bool dejaLu(int debut, int longueur) {
      while (lu < lus.length && lus[lu].end <= debut) {
        lu++;
      }
      return lu < lus.length &&
          lus[lu].type == EntityType.nom &&
          lus[lu].start <= debut &&
          lus[lu].end >= debut + longueur;
    }

    final telephones = <int>{
      for (final e in const TelephoneDetector().detect(text)) e.start,
    }.toList()
      ..sort();
    var telephone = 0;
    bool telephoneDessous(int ligne) {
      if (ligne + 1 >= lignes.length) return false;
      final dessous = lignes[ligne + 1];
      while (telephone < telephones.length &&
          telephones[telephone] < dessous.start) {
        telephone++;
      }
      return telephone < telephones.length &&
          telephones[telephone] < dessous.end;
    }

    for (var i = 0; i < lignes.length; i++) {
      final brute = lignes[i].group(0)!;
      final ligne = brute.trim();
      if (ligne.isEmpty || ligne.length > 60) continue;
      final avant = i == 0 ? '' : lignes[i - 1].group(0)!.trim();
      if (avant.isNotEmpty && !_finDeBloc.hasMatch(avant)) continue;
      final debut = lignes[i].start + brute.indexOf(ligne);

      final entiere = _prenomNomEnCapitales.firstMatch(ligne);
      if (entiere != null) {
        final maitre = entiere.group(1) != null;
        final prenom = entiere.group(2)!;
        final nom = entiere.group(3)!;
        if (!_patronymeDeSignature(nom)) continue;
        if (_prenomDeSignature(prenom)) {
          // Sans « MAÎTRE », deux mots du vocabulaire font une enseigne.
          if (!maitre &&
              estMotCourant(nom.toLowerCase()) &&
              !_looksLikeKnownFirstName(_plat(prenom))) {
            continue;
          }
        } else if (
            // « COMPTE RENDU », « TABLEAU NUTRITION » : le titre d'un document
            // l'ouvre, une signature suit un texte.
            (!maitre &&
                    (motsDeDocument.contains(_plat(prenom)) ||
                        debut == premierTexte)) ||
                !_motInconnu(prenom) ||
                !_motInconnu(nom) ||
                (!maitre && !_fonctionDessous(lignes, i))) {
          continue;
        }
        final finPrenom = debut + ligne.lastIndexOf(nom);
        final debutPrenom = debut + ligne.indexOf(prenom, maitre ? 6 : 0);
        noms
          ..add((debutPrenom, debutPrenom + prenom.length))
          ..add((finPrenom, finPrenom + nom.length));
        ouvertures.add(i);
        continue;
      }

      if (i + 1 >= lignes.length) continue;
      final dessous = lignes[i + 1].group(0)!;
      final suivante = dessous.trim();
      final debutSuivante = lignes[i + 1].start + dessous.indexOf(suivante);
      // « NOM⏎Prénom », ou « Prénom⏎NOM » (P2-1437).
      final nomDessus =
          _motEnCapitales.hasMatch(ligne) && _motSeul.hasMatch(suivante);
      if (!nomDessus &&
          !(_motEnCapitales.hasMatch(suivante) &&
              _motSeul.hasMatch(ligne) &&
              !_enCapitales(ligne))) {
        continue;
      }
      final nom = nomDessus ? ligne : suivante;
      final prenom = nomDessus ? suivante : ligne;
      if (!_patronymeDeSignature(nom) ||
          estMotCourant(nom.toLowerCase()) ||
          motsDeDocument.contains(_plat(nom))) {
        continue;
      }
      // Lecture d'avant P2-1437, inchangée : prénom reconnu, ou les deux mots
      // inconnus au-dessus d'une fonction.
      var admis = nomDessus &&
          (_prenomDeSignature(prenom) ||
              (_motInconnu(nom) &&
                  _motInconnu(prenom) &&
                  _fonctionDessous(lignes, i + 1)));
      // P2-1437 : un prénom hors des listes restait en clair près de son nom.
      // Il suffit qu'il ne soit ni courant ni de service quand le nom est déjà
      // masqué ; sinon il faut un téléphone aussitôt après : un en-tête
      // d'entreprise enchaîne sur l'adresse.
      admis = admis ||
          (!_enCapitales(prenom) &&
              !motsDeDocument.contains(_plat(prenom)) &&
              _motInconnu(prenom) &&
              !_estMotDeService(prenom) &&
              (dejaLu(nomDessus ? debut : debutSuivante, nom.length) ||
                  (_motInconnu(nom) &&
                      !_estMotDeService(nom) &&
                      telephoneDessous(i + 1))));
      if (!admis) continue;
      noms
        ..add((debut, debut + ligne.length))
        ..add((debutSuivante, debutSuivante + suivante.length));
      ouvertures.add(i + 1);
    }
    if (noms.isEmpty) return const [];

    // Un téléphone ou une adresse dans les quatre lignes qui suivent, sans
    // ligne vide entre elles : c'est ce qui fait de la ligne une signature.
    final coordonnees = [
      ...telephones,
      for (final e in const AdresseDetector().detect(text)) e.start,
      for (final m in _codePostalEtVille.allMatches(text)) m.start,
    ]..sort();
    // Les noms viennent dans l'ordre du texte : un seul passage sur les
    // coordonnées et sur les entités déjà lues, triées elles aussi.
    var coordonnee = 0;
    bool signe(int ligne) {
      final debut = lignes[ligne].end;
      var fin = debut;
      for (var j = ligne + 1; j < lignes.length && j <= ligne + 4; j++) {
        if (lignes[j].group(0)!.trim().isEmpty) break;
        fin = lignes[j].end;
      }
      while (
          coordonnee < coordonnees.length && coordonnees[coordonnee] < debut) {
        coordonnee++;
      }
      return coordonnee < coordonnees.length && coordonnees[coordonnee] < fin;
    }

    var suivante = 0;
    var finPrise = 0;
    bool libre(int debut, int fin) {
      while (suivante < lus.length && lus[suivante].start <= debut) {
        finPrise = max(finPrise, lus[suivante].end);
        suivante++;
      }
      return debut >= finPrise &&
          (suivante == lus.length || lus[suivante].start >= fin);
    }

    return [
      for (var k = 0; k < noms.length; k++)
        if (signe(ouvertures[k ~/ 2]) && libre(noms[k].$1, noms[k].$2))
          DetectedEntity(
            type: EntityType.nom,
            start: noms[k].$1,
            end: noms[k].$2,
            value: text.substring(noms[k].$1, noms[k].$2),
            confidence: 0.5,
          ),
    ];
  }

  /// « Nord » ou « Orientation » près d'un mot en capitales ne sont pas des
  /// prénoms, même absents du vocabulaire (P2-1437).
  static bool _estMotDeService(String mot) {
    final plat = _plat(mot);
    return _partiesDeService.contains(plat) ||
        _estOrdinaire(plat) ||
        _estMotOrdinaire(plat) ||
        // « Réservations » : un pluriel dont le singulier est courant.
        (plat.endsWith('s') &&
            !_motInconnu(mot.substring(0, mot.length - 1))) ||
        _motsDeVitrine.contains(plat);
  }

  /// Absents du vocabulaire courant, et jamais une signature au-dessus d'un
  /// numéro. Lus par la seule règle P2-1437 : rien d'autre ne change.
  static const Set<String> _motsDeVitrine = {
    'nord', 'sud', 'est', 'ouest', 'reservation', 'reservations', 'menu', //
    'menus', 'horaires', 'boutique', 'drive', 'billetterie', 'livraisons',
  };

  static bool _prenomDeSignature(String mot) {
    final plat = _plat(mot);
    return plat.length > 2 &&
        !_jamaisPrenom.contains(plat) &&
        !_partiesDeService.contains(plat) &&
        !estMotCourant(mot.toLowerCase()) &&
        _estPrenomDeCellule(plat);
  }

  static bool _patronymeDeSignature(String mot) {
    final plat = _plat(mot);
    return !_partiesDeService.contains(plat) &&
        !_jamaisPrenom.contains(plat) &&
        !_motDEnseigne.hasMatch(mot);
  }

  /// Un prénom absent des listes n'est accepté que si ni l'un ni l'autre mot
  /// n'est un mot courant, une grande commune ou un mot de structure : sinon
  /// « PLEIN CIEL » passerait pour un nom.
  static bool _motInconnu(String mot) {
    final plat = _plat(mot);
    return plat.length > 2 &&
        !estMotCourant(mot.toLowerCase()) &&
        !communesGrandes.contains(plat) &&
        _patronymeDeSignature(mot);
  }

  /// Une ligne de texte sans chiffre sous le nom : la fonction du signataire.
  /// Un en-tête d'entreprise enchaîne directement sur l'adresse.
  static bool _fonctionDessous(List<RegExpMatch> lignes, int i) {
    if (i + 1 >= lignes.length) return false;
    final suite = lignes[i + 1].group(0)!.trim();
    return suite.isNotEmpty && !_chiffre.hasMatch(suite);
  }

  static final RegExp _chiffre = RegExp(r'\d');

  static final RegExp _ligne = RegExp(r'[^\r\n]*(?:\r?\n|$)');

  static final RegExp _finDeBloc = RegExp(r'(?:^--|[.,!:])$');

  static final RegExp _prenomNomEnCapitales = RegExp(
      r"^(MA[ÎI]TRE[ \t\u00A0]+)?(\p{Lu}[\p{Lu}'’-]+)[ \t\u00A0]+"
      r"(\p{Lu}[\p{Lu}'’-]+)$",
      unicode: true);

  static final RegExp _motEnCapitales =
      RegExp(r"^\p{Lu}[\p{Lu}'’-]{2,}$", unicode: true);

  static final RegExp _motSeul = RegExp(r"^\p{Lu}[\p{L}'’-]+$", unicode: true);

  static final RegExp _motDEnseigne = RegExp(
      '^(?:${[...etablissementKeywords, ..._motsStructure].join('|')}'
      '|SARL|SAS|SASU|EURL|SCI|SCM|SCP|SELARL|SELAS|GAEC|EARL|ETS)\$',
      caseSensitive: false);

  static final RegExp _codePostalEtVille =
      RegExp(r'(?<!\d)\d{5}[ \t\u00A0]+\p{Lu}[\p{L}-]+', unicode: true);

  /// P2-1330 (F1 de P2-1326) : dans une signature, « a.b@… » écrit le nom que
  /// la ligne du dessus porte (« ZAVRILLEC, Ouandrine »). Les deux parties de
  /// l'adresse doivent se retrouver côte à côte, chacune à majuscule : une
  /// seule, ou deux mots éloignés, ne prouvent rien (« Contact » … « Mairie »).
  /// Aucune ne doit être un mot de service, pour que « accueil.secretariat@ »
  /// ne masque pas « Accueil Secrétariat », et il faut un prénom reconnu ou la
  /// casse « Prénom NOM » : sans cela « Carte Grise » passerait pour un nom.
  /// Lecture
  /// ajoutée après les autres : elle ne retire ni ne déplace rien.
  static List<DetectedEntity> _nomsProuvesParCourriel(
      String text, List<DetectedEntity> lus) {
    if (!text.contains('@')) return const [];
    final courriels = const EmailDetector().detect(text);
    final paires = <String, Set<String>>{};
    for (final courriel in courriels) {
      final adresse = courriel.value;
      final arobase = adresse.indexOf('@');
      if (arobase < 0) continue;
      final parties = adresse
          .substring(0, arobase)
          .split(RegExp(r'[._]'))
          .map((p) => _plat(p.replaceAll(RegExp(r'\d+$'), '')))
          .toList();
      if (parties.length != 2) continue;
      final [a, b] = parties;
      if (a.length < 2 || b.length < 2 || a == b) continue;
      if (_partiesDeService.contains(a) || _partiesDeService.contains(b)) {
        continue;
      }
      (paires[a] ??= {}).add(b);
      (paires[b] ??= {}).add(a);
    }
    if (paires.isEmpty) return const [];

    // « J. ZAVRILLEC » : l'initiale de l'une devant l'autre suffit.
    final initiales = <String, Set<String>>{
      for (final e in paires.entries) e.key: {for (final v in e.value) v[0]},
    };

    // Les places prises, fusionnées et triées : un seul passage sur elles.
    final pris = [
      for (final e in [...lus, ...courriels]) (e.start, e.end)
    ]..sort((a, b) => a.$1 - b.$1);
    var suivante = 0;
    var finPrise = 0;
    bool libre(int debut, int fin) {
      while (suivante < pris.length && pris[suivante].$1 <= debut) {
        finPrise = max(finPrise, pris[suivante].$2);
        suivante++;
      }
      return debut >= finPrise &&
          (suivante == pris.length || pris[suivante].$1 >= fin);
    }

    final mots = _motAMajuscule.allMatches(text).toList();
    final plats = [for (final m in mots) _plat(m.group(0)!)];
    final prouves = List<bool>.filled(mots.length, false);
    for (var i = 0; i < mots.length; i++) {
      if (i + 1 < mots.length &&
          (paires[plats[i]]?.contains(plats[i + 1]) ?? false) &&
          _entreDeuxParties
              .hasMatch(text.substring(mots[i].end, mots[i + 1].start)) &&
          (_estPrenomDeCellule(plats[i]) ||
              _estPrenomDeCellule(plats[i + 1]) ||
              _prenomPuisNomEnCapitales(
                  mots[i].group(0)!, mots[i + 1].group(0)!))) {
        prouves[i] = prouves[i + 1] = true;
      }
      final devant = initiales[plats[i]];
      if (devant == null) continue;
      final initiale = _initialeDevant
          .firstMatch(text.substring(max(0, mots[i].start - 5), mots[i].start));
      if (initiale != null &&
          devant.contains(_plat(initiale.group(1)!)) &&
          paires[plats[i]]!.any(_estPrenomDeCellule)) {
        prouves[i] = true;
      }
    }

    // P2-1348 : le nom ainsi prouvé, repris ailleurs avec sa majuscule
    // (« Merci à Zavrillec. »), désigne la même personne. Un mot courant reste
    // lisible : « la claire fontaine » ne se masque pas parce qu'une Claire
    // signe.
    final reprises = {
      for (var i = 0; i < mots.length; i++)
        if (prouves[i]) plats[i],
    };
    for (var i = 0; i < mots.length; i++) {
      if (prouves[i] || !reprises.contains(plats[i])) continue;
      final mot = mots[i].group(0)!.toLowerCase();
      if (!estMotCourant(mot) && !_jamaisPrenom.contains(plats[i])) {
        prouves[i] = true;
      }
    }

    // Les reprises viennent avant la signature comme après : le passage sur les
    // places prises reprend au début.
    suivante = 0;
    finPrise = 0;
    return [
      for (var i = 0; i < mots.length; i++)
        if (prouves[i] && libre(mots[i].start, mots[i].end))
          DetectedEntity(
            type: EntityType.nom,
            start: mots[i].start,
            end: mots[i].end,
            value: mots[i].group(0)!,
            confidence: 0.5,
          ),
    ];
  }

  static String _plat(String mot) => _foldAccents(mot.toLowerCase());

  /// « Dorlan ZANNIER » ou « ZANNIER, Dorlan » : un mot en capitales à côté
  /// d'un mot à simple majuscule. Un nom de service s'écrit d'une seule casse.
  ///
  /// Le mot à simple majuscule tient la place du prénom : un mot courant
  /// (« Carte SCOLAIRE », « La BRESSE », « Octobre ROSE ») n'en est pas un.
  static bool _prenomPuisNomEnCapitales(String a, String b) {
    final aEnCapitales = a == a.toUpperCase();
    if (aEnCapitales == (b == b.toUpperCase())) return false;
    final prenom = _plat(aEnCapitales ? b : a);
    return prenom.length > 2 &&
        !_jamaisPrenom.contains(prenom) &&
        !estMotCourant(prenom) &&
        !estMotCourant((aEnCapitales ? b : a).toLowerCase());
  }

  /// Mots absents du vocabulaire courant parce qu'ils sont aussi des noms de
  /// famille, mais qui ne sont pas des prénoms (sonde de #1950).
  static final Set<String> _jamaisPrenom =
      ('les aux des petite petites petits grande grandes carte cartes marches '
              'loisirs bourse bourses semaine mois journee fete fetes taxe '
              'taxes eaux aire aires ruban val vals mont ile janvier fevrier '
              'mars avril mai juin juillet aout septembre octobre novembre '
              'decembre lundi mardi mercredi jeudi vendredi samedi dimanche')
          .split(' ')
          .toSet();

  static final RegExp _motAMajuscule = RegExp(
    r'(?<![\p{L}\p{M}\p{N}_@])\p{Lu}[\p{L}\p{M}]+(?:-[\p{L}\p{M}]+)*'
    r'(?![\p{L}\p{M}\p{N}_@])',
    unicode: true,
  );

  /// Entre le prénom et le nom : des blancs, une virgule ou un seul saut de
  /// ligne.
  static final RegExp _entreDeuxParties =
      RegExp(r'^(?:[ \t\u00A0\u202F]*,[ \t\u00A0\u202F]*|'
          r'[ \t\u00A0\u202F]*\r?\n[ \t]*|[ \t\u00A0\u202F]+)$');

  static final RegExp _initialeDevant = RegExp(
      r'(?:^|[^\p{L}\p{N}])(\p{Lu})\.[ \t\u00A0\u202F]*$',
      unicode: true);

  /// Parties d'adresses de service, sans accents. Une adresse qui en porte une
  /// ne prouve aucun nom.
  static final Set<
      String> _partiesDeService = ('accueil achat achats adjoint admin administration admission '
          'admissions agence agent aide alerte allocations amicale '
          'animation annuaire appel archives artisanale assistance '
          'assistant association astreinte atelier avis banque '
          'bibliotheque billetterie bloc boite boutique bureau cabinet caf '
          'cadre caisse camping cantine centrale centre chambre chef chu '
          'cimetiere cite clinique club collectif college comite '
          'commercial commune communication compta comptabilite cpam '
          'conciergerie conseil contact coordination cour courrier creche '
          'crise croix cse dg dgs domaine dir direction do drh dsi ecole ehpad '
          'entreprise epicerie equipe equipes espace etablissement etat '
          'etude etudes facturation federation finance foot formation '
          'foyer france garderie gestion gite greffe groupe guichet '
          'gymnase habitat hopital hotel hotline ide infirmerie info '
          'informatique infos inscription institut intendance internat jardin '
          'juridique laboratoire lettre librairie livraison logistique login '
          'lycee mail mailing maintenance mairie maison marche mdph medecin '
          'mediatheque mediation medical mission musee ne nom news newsletter '
          'no noreply not office paie parking paroisse patient patients '
          'permanence pharmacie piscine planning point pole police '
          'portail poste prenom presidence president qualite ramassage reception '
          'recrutement referent regie relais reply residence responsable '
          'ressources restaurant restos rh salle sante scolarite sec '
          'secretariat securite service services siege social soins '
          'solidarite sport standard station suivi support syndicat '
          'technique tennis theatre tourisme transport travail union '
          'unite urgences urssaf usagers vente ventes vie village ville web zone')
      .split(' ')
      .toSet();

  /// P2-1198 : « J. X » et « X P. » en capitales partaient en clair. Le mot et
  /// une lettre suivie d'un point ne prouvent rien (« VITAMINE D. », « A. ORDRE
  /// DU JOUR ») : il faut en plus une tournure de personne, devant ou derrière.
  /// Lecture ajoutée après les autres : elle ne retire ni ne déplace rien.
  static List<DetectedEntity> _initialesEnCapitales(
      String text, List<DetectedEntity> lus) {
    final ajouts = <DetectedEntity>[];
    // Coût : places prises et casse de ligne lues une seule fois.
    final pris = _Reserve(text.length);
    for (final e in lus) {
      pris.add(e.start, e.end);
    }
    var debutLigne = 0;
    var finLigne = -1;
    var enCapitales = false;
    bool ligneEnCapitales(int position) {
      if (position < debutLigne || position > finLigne) {
        debutLigne =
            position == 0 ? 0 : text.lastIndexOf('\n', position - 1) + 1;
        final f = text.indexOf('\n', position);
        finLigne = f < 0 ? text.length : f;
        final ligne = text.substring(debutLigne, finLigne);
        enCapitales = ligne == ligne.toUpperCase();
      }
      return enCapitales;
    }

    void ajoute(int debut, int fin) {
      if (pris.overlaps(debut, fin)) return;
      pris.add(debut, fin);
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.5,
      ));
    }

    for (final m in _initialePuisNom.allMatches(text)) {
      final mot = m.group(1)!;
      if (!ligneEnCapitales(m.start) || !_nomPresInitiale(mot)) {
        continue;
      }
      final avant = text.substring(m.start > 32 ? m.start - 32 : 0, m.start);
      if (_personneDevantInitiale.hasMatch(avant) ||
          _deDevant.hasMatch(avant) ||
          _predicatSansDeuxPoints(text, m.end) ||
          _verbeDerriere(text, m.end)) {
        ajoute(m.start, m.end);
      }
    }
    for (final m in _nomPuisInitiale.allMatches(text)) {
      final mot = m.group(1)!;
      if (!ligneEnCapitales(m.start) || !_nomPresInitiale(mot)) {
        continue;
      }
      if (_chosesLettrees.contains(_foldAccents(mot.toLowerCase()))) continue;
      final avant = text.substring(m.start > 32 ? m.start - 32 : 0, m.start);
      // « LA CLASSE B. », « EN ZONE P. » : un nom commun a son déterminant.
      if (_determinantDevant.hasMatch(avant)) continue;
      // La forme la plus trompeuse : « CARTE B. », « FICHE A. » s'écrivent
      // derrière « VOIR », « PAR » ou devant « : ». Seuls comptent une
      // tournure qui nomme quelqu'un et ce qui ne se dit que d'une personne.
      if (_tournureNommante.hasMatch(avant) ||
          _predicatSansDeuxPoints(text, m.end)) {
        ajoute(m.start, m.start + mot.length);
      }
    }
    return ajouts;
  }

  static final RegExp _deDevant = RegExp("(?<![\\wÀ-ÿ])(?:DE$_h+|D[’'])\$");
  static final RegExp _motDerriere = RegExp('$_h+([A-ZÀ-ÖØ-Þ]{3,})');

  static bool _verbeDerriere(String text, int fin) {
    final suite = _motDerriere.matchAsPrefix(text, fin);
    return suite != null && estVerbeConjugue(suite.group(1)!.toLowerCase());
  }

  static bool _predicatSansDeuxPoints(String text, int fin) {
    final m = _personneDerriereNom.matchAsPrefix(text, fin);
    return m != null && !m.group(0)!.trim().endsWith(':');
  }

  static bool _nomPresInitiale(String mot) {
    final titre = mot[0] + mot.substring(1).toLowerCase();
    return peutSuivreInitialeCentrale(titre) &&
        !estGrammatical(mot) &&
        !estVerbeConjugue(mot.toLowerCase()) &&
        !_isExcludedAcronym(mot);
  }

  static const String _motCapitales =
      "([A-ZÀ-ÖØ-ÞŒ]{3,}(?:[-'’][A-ZÀ-ÖØ-ÞŒ]+)*)(?![\\wÀ-ÿŒœ'’-])";

  static final RegExp _initialePuisNom = RegExp(
      '(?<![\\wÀ-ÿ\'’.-])[A-ZÀ-Þ]\\.(?:-?[A-ZÀ-Þ]\\.)*$_h*$_motCapitales');

  static final RegExp _nomPuisInitiale =
      RegExp('(?<![\\wÀ-ÿ\'’.-])$_motCapitales$_h+[A-ZÀ-Þ]\\.(?![\\wÀ-ÿ])');

  /// Tournure qui, devant, désigne une personne.
  static final RegExp _personneDevantInitiale = RegExp(
    '(?<![\\wÀ-ÿ])(?:AVEC|CHEZ|PAR|POUR|(?:M[ÈE]RE|P[ÈE]RE|S[ŒO]EUR|FR[ÈE]RE|'
    'FILS|FILLE|FAMILLE|DOSSIER|VISITE|APPEL|DEMANDE|TRANSPORT|SYNTH[ÈE]SE|'
    'AGITATION|CHUTE|GLYC[ÉE]MIE|ORDONNANCE|SITUATION|ACCOMPAGNEMENT)'
    '$_h+(?:DE|POUR)|RAPPELER|CONTACTER|APPELER|PR[ÉE]VENIR|INFORMER|REÇU|'
    'MOBILIS[ÉE]|R[ÉE]DIG[ÉE]$_h+PAR)$_h+\$',
  );

  /// Devant « X P. » : une tournure qui ne s'écrit que d'une personne.
  static final RegExp _tournureNommante = RegExp(
    '(?<![\\wÀ-ÿ])(?:(?:M[ÈE]RE|P[ÈE]RE|S[ŒO]EUR|FR[ÈE]RE|FILS|FILLE|'
    'FAMILLE|DOSSIER|VISITE|APPEL|TRANSPORT|AGITATION|CHUTE|GLYC[ÉE]MIE|'
    'REPAS|PANSEMENT|LINGE|CHAMBRE|LIT)$_h+DE|RAPPELER|CONTACTER|APPELER|'
    'PR[ÉE]VENIR)$_h+\$',
  );

  /// Ce qui, derrière, ne s'écrit que d'une personne.
  static final RegExp _personneDerriereNom = RegExp(
    "$_h*(?::|(?:(?:A|N[’']A)$_h+(?:PAS$_h+)?(?!ÉT[ÉE])(?:[A-ZÀ-Þ]{2,}(?:É|ÉE|I|IS|U)|EU|FAIT|PRIS|REFUS[ÉE]|"
    'RE[ÇC]U|DEMAND[ÉE]|SIGNAL[ÉE]|BESOIN|MAL|BIEN|MANG[ÉE]|DORMI|CHUT[ÉE]|'
    'APPEL[ÉE]|RETIR[ÉE]|SOLLICIT[ÉE]|PARTICIP[ÉE]|UNE?)|A$_h+RIEN|'
    "S[’']EST|SE$_h+(?:PLAINT|SENT|L[ÈE]VE)|NE$_h+[A-ZÀ-Þ]{4,}|"
    'EST$_h+(?:(?:ARRIV|RETOURN|RENTR|TOMB)[ÉE]E?|'
    '(?:SORTI|PARTI|VENU|REVENU|ABSENT)E?)|'
    'SERA$_h+(?:ABSENT|VU|PR[ÉE]SENT)E?|SOUHAITE|DEMANDE|REFUSE|DORT|TOUSSE|'
    'PLEURE|MARCHE$_h+SEULE?|PARTICIPE|RENTRE|PR[ÉE]SENTE$_h+UNE?|VIENDRA|'
    r'RE[ÇC]UE?$_h+PAR)(?![\wÀ-ÿ]))',
  );

  static final RegExp _determinantDevant = RegExp(
      "(?<![\\wÀ-ÿ])(?:LE|LA|LES|L[’']|UN|UNE|DU|DES|AU|AUX|EN|CE|CET|CETTE|"
      'SON|SA|SES|LEUR)$_h*\$');

  /// Ce qu'on désigne par une lettre. Sans accent.
  static const Set<String> _chosesLettrees = {
    'aile', 'annexe', 'atelier', 'ascenseur', 'batiment', 'bat', 'bloc', //
    'bureau', 'cadre', 'categorie', 'chambre', 'classe', 'couloir', 'cour', //
    'entree', 'escalier', 'etage', 'equipe', 'groupe', 'hall', 'hepatite', //
    'lettre', 'lot', 'module', 'niveau', 'paragraphe', 'parking', //
    'pavillon', 'plan', 'porte', 'poste', 'salle', 'secteur', 'section', //
    'service', 'site', 'sortie', 'tableau', 'tranche', 'type', 'unite', //
    'vitamine', 'zone', 'classeur', 'dossier', 'document', 'article', //
    'point', 'partie', 'phase', 'volet', 'option', 'formulaire', 'grille', //
    'centre', 'foyer', 'residence', 'refectoire', 'toxine', 'grippe', //
    'permis', 'maison', 'atrium', 'aire', 'armoire', 'casier', 'placard', //
    'tiroir',
  };

  /// Ce qui, hors du texte et des réglages, change la lecture : les patronymes
  /// connus, dans leur ordre et préfixés de leur longueur (deux ensembles
  /// différents n'ont pas la même clé). Contient des noms : ne va que dans la
  /// mémoire de l'appel, jamais dans un message.
  String _natureDeLecture() {
    // Une sous-lecture faite sans « Vve » ne vaut pas pour l'autre.
    final cle = StringBuffer(_sansVveFratrie ? 'nom-sans-vve:' : 'nom:');
    for (final patronyme in knownSurnames) {
      cle
        ..write(patronyme.length)
        ..write(':')
        ..write(patronyme);
    }
    return cle.toString();
  }

  /// « Vve » et « fratrie » ne font qu'ajouter (sonde de #2480) : le texte est
  /// lu sans la règle, et ces entités-là sont gardées telles quelles. La
  /// lecture avec la règle n'apporte que ce qu'elles ne couvrent pas : réservés
  /// d'avance, « Zelgof Zorvor » empêchaient le patronyme déjà connu de prendre
  /// « Zorvor Dupré ».
  List<DetectedEntity> _lisNoms(String text) {
    final avec = _lisNomsEntiers(text);
    if (!_cueVveFratrie.hasMatch(text)) return avec;
    final sans = NameDetector._(knownSurnames, true)._lisNomsEntiers(text);
    final ajouts = <DetectedEntity>[];
    for (final e in avec) {
      var curseur = e.start;
      for (final s in sans) {
        if (s.end <= curseur || s.start >= e.end) continue;
        if (s.start > curseur) {
          final reste = _entiteReduite(text, e, curseur, s.start);
          if (reste != null) ajouts.add(reste);
        }
        curseur = s.end;
      }
      if (curseur == e.start) {
        ajouts.add(e);
      } else if (curseur < e.end) {
        final reste = _entiteReduite(text, e, curseur, e.end);
        if (reste != null) ajouts.add(reste);
      }
    }
    return [...sans, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  List<DetectedEntity> _lisNomsEntiers(String text) => _retireMetiersSeuls(
      text,
      _ajouteNomsComposes(
          text,
          _retireMotsElides(
              text, _rogneSuiteDeCivilite(text, _detectAvecOe(text)))));

  /// P2-1133 : métiers et états qu'un écrit de soin met derrière « SON FILS »,
  /// « VEUVE » ou « ÉPOUSE », sans accents. Ils étaient masqués, puis appris par
  /// le dossier. Liste fermée, et seulement des mots absents du fichier INSEE
  /// des patronymes (moins de 30 naissances) : « NOTAIRE », « MENUISIER » ou
  /// « GARDIEN », portés, restent masqués.
  static final Set<String> _metiersSansPatronyme = ('agriculteur agricultrice '
          'ambulancier architecte artisan aveugle banquier bijoutier bipolaire '
          'caissier cantonnier carreleur chauffeur chomeur coiffeur commercant '
          'concierge cooperant dentiste electricien eleveur enseignant '
          'envahissant etudiant facteur fleuriste fonctionnaire fraiseur '
          'fugueur horloger informaticien ingenieur instituteur interimaire '
          'invalide livreur magasinier magistrat malentendant malvoyant '
          'manutentionnaire mecanicien militaire opposant paysagiste plombier '
          'policier postier protecteur schizophrene serveur soudeur '
          'veterinaire viticulteur')
      .split(' ')
      .toSet();

  /// Ce qui précède immédiatement un métier à rendre lisible.
  static final RegExp _tournureAvantMetier = RegExp(
    r'(?<![\wÀ-ÿ])(?:NÉE?|NEE|[ÉE]POUSE|[ÉE]P\.|VEUVE|'
    '(?:SON|SA)$_h+(?:FILS|FILLE|S(?:Œ|OE)UR|FR[ÈE]RE|MARI|FEMME))'
    '(?:$_h*:)?$_h+\$',
  );

  /// Fin de ligne ou de texte, ou ponctuation suivie d'un blanc : « / » ou
  /// « ( » collés annoncent souvent un nom.
  static final RegExp _finNette =
      RegExp(r'^[ \t]*(?:$|[\r\n]|[.,;:!?)](?=\s|$))');

  /// Le métier ou l'état [mot] n'est rendu lisible que si CHACUNE de ses
  /// occurrences suit une de ces tournures et clôt la proposition ou précède un
  /// verbe. Écrit ailleurs (« Nom : BANQUIER »), il est peut-être un nom : il
  /// reste lu comme avant.
  static bool _neSertQueDeMetier(String text, String mot) {
    final occurrences = RegExp(
      '(?<![\\wÀ-ÿ])${RegExp.escape(mot)}(?![\\wÀ-ÿ])',
      caseSensitive: false,
    );
    for (final m in occurrences.allMatches(text)) {
      if (!_tournureAvantMetier
          .hasMatch(text.substring(max(0, m.start - 30), m.start))) {
        return false;
      }
      final suite = text.substring(m.end, min(m.end + 40, text.length));
      if (_finNette.hasMatch(suite)) continue;
      final verbe = _motSuivant.firstMatch(suite)?.group(1)?.toLowerCase();
      if (verbe == null ||
          !(_verbesDeSoin.contains(verbe) || estVerbeConjugue(verbe))) {
        return false;
      }
    }
    return true;
  }

  /// P2-1133 : retiré APRÈS toute la lecture. Le métier lu comme un nom sert
  /// d'appui aux lectures voisines (« SA SŒUR FLEURISTE, NÉE X ») : l'écarter
  /// plus tôt laissait « X » en clair. Seule l'entité faite du métier seul sort.
  List<DetectedEntity> _retireMetiersSeuls(
    String text,
    List<DetectedEntity> lus,
  ) {
    final rendus = <String, bool>{};
    bool rendu(DetectedEntity e) {
      final mot = e.value;
      if (e.type != EntityType.nom ||
          !_metiersSansPatronyme.contains(_foldAccents(mot.toLowerCase()))) {
        return false;
      }
      return rendus[mot] ??= !knownSurnames
              .any((nom) => nom.toLowerCase().contains(mot.toLowerCase())) &&
          _neSertQueDeMetier(text, mot);
    }

    return [
      for (final e in lus)
        if (!rendu(e)) e,
    ];
  }

  static void _videCachesDeLecture() {
    _debutsVoisins = null;
    _finsMaxVoisins = null;
    _empansVoisinsTexte = null;
    _communeTexte = null;
    _communeMemo.clear();
    // P2-1195 : les clés sont des mots du texte, des noms compris ; aucun ne
    // reste après la lecture.
    _motsPatronymes.clear();
  }

  /// Mots qui, derrière un mot élidé repris avec eux, ne nomment personne.
  static const Set<String> _ordinairesApresElide = {
    'rien', 'tot', 'tard', 'vu', 'venu', 'venue', 'pas', 'bien', 'toujours', //
    'plus', 'tres', 'au',
  };

  static final RegExp _motDEntite = RegExp(r'[^ \t\n\r\u00A0\u202F]+');

  /// « S’EST », « N’A », « J’AI » : derrière eux, un mot en « -é » qui n'est
  /// pas un prénom connu est un participe (« S’ÉTAIT LEVÉ »).
  static final RegExp _finitParUnAuxiliaire = RegExp(
      '[\'’](?:a|ai|as|est|était|avait|avaient|aura|auront|aurait|ont)\$',
      caseSensitive: false,
      unicode: true);

  static final RegExp _finEnE = RegExp(r'é(?:e?s?)[.,;:!?]*$');

  /// Participes courants qui ne finissent pas en « -é », lus derrière un
  /// auxiliaire seulement. Liste fermée, sans accent.
  static const Set<String> _participesApresAuxiliaire = {
    'assis', 'assise', 'endormi', 'endormie', 'rendormi', 'rendormie', //
    'mis', 'mise', 'remis', 'remise', 'pris', 'prise', 'parti', 'partie', //
    'sorti', 'sortie', 'senti', 'sentie', 'plaint', 'plainte', //
    'perdu', 'perdue', 'rendu', 'rendue', 'revenu', 'revenue', //
    'descendu', 'descendue', 'mordu', 'mordue', 'fait', 'faite', //
  };

  static bool _ordinaireApresElide(String elide, String mot) {
    final bas = mot.toLowerCase();
    if (_finitParUnAuxiliaire.hasMatch(elide) &&
        (_finEnE.hasMatch(bas) && !_looksLikeKnownFirstName(mot) ||
            _participesApresAuxiliaire.contains(_foldAccents(bas)))) {
      return true;
    }
    return _ordinairesApresElide.contains(_foldAccents(bas)) ||
        // « PORTE » est aussi un patronyme : il reste masqué.
        (estVerbeConjugue(bas) && !_estHomonymeDePatronyme(mot)) ||
        PrenomInseeDetector.formesEnE.contains(bas) ||
        PrenomInseeDetector.motsEnE
            .contains(bas.replaceFirst(RegExp(r'(?<=é)e?s?$'), ''));
  }

  /// P2-1047 : « NORA S’EST » était lu comme un prénom et son patronyme, et
  /// « S’EST » repris partout. Le mot élidé sort des entités, avec le mot
  /// ordinaire repris derrière lui (« S’EST ENDORMIE »). Tout autre mot de
  /// l'entité reste masqué. Une civilité en tête arrête la règle : derrière
  /// elle, le mot peut être le nom.
  static List<DetectedEntity> _retireMotsElides(
      String text, List<DetectedEntity> lus) {
    final sortie = <DetectedEntity>[];
    for (final e in lus) {
      if (e.type != EntityType.nom ||
          !(e.value.contains('\'') || e.value.contains('’')) ||
          _civility.matchAsPrefix(text, e.start) != null) {
        sortie.add(e);
        continue;
      }
      // En tête d'entité, le mot élidé n'est retiré que si un mot ordinaire
      // le suit (« S’EST ENDORMIE ») : « D’EN Marc » reste entier.
      final mots = [
        for (final m in _motDEntite.allMatches(e.value)) m.group(0)!
      ];
      if (mots.length > 1 &&
          NomMinusculesDetector.estMotElide(mots.first) &&
          !_ordinaireApresElide(mots.first, mots[1])) {
        sortie.add(e);
        continue;
      }
      final restes = <({int debut, int fin})>[];
      String? elide;
      var retire = false;
      int? debut;
      var fin = e.start;
      for (final m in _motDEntite.allMatches(e.value)) {
        final mot = m.group(0)!;
        final estElide = NomMinusculesDetector.estMotElide(mot);
        if (estElide || (elide != null && _ordinaireApresElide(elide, mot))) {
          elide = estElide ? mot : null;
          retire = true;
          if (debut != null) restes.add((debut: debut, fin: fin));
          debut = null;
        } else {
          elide = null;
          debut ??= e.start + m.start;
          fin = e.start + m.end;
        }
      }
      if (!retire) {
        sortie.add(e);
        continue;
      }
      if (debut != null) restes.add((debut: debut, fin: fin));
      for (final r in restes) {
        sortie.add(DetectedEntity(
          type: e.type,
          start: r.debut,
          end: r.fin,
          value: text.substring(r.debut, r.fin),
          confidence: e.confidence,
          tier: e.tier,
          provenance: e.provenance,
        ));
      }
    }
    return sortie;
  }

  List<DetectedEntity> _detectAvecOe(String text) {
    final lus = _detectSansOe(text);
    if (relectureOeEteinte || (!text.contains('œ') && !text.contains('Œ'))) {
      return lus;
    }
    // Les patronymes connus du dossier doivent être relus sous la même forme.
    final relu = _relecteur({for (final nom in knownSurnames) _sansOe(nom)});
    return _ajouteRelusOe(text, lus, relu._detectSansOe(_sansOe(text)));
  }

  /// Ajoute à [lus] les noms de [relus] (positions de [text]). Un nom relu ne
  /// prend jamais un chiffre (il s'arrête au mot qui le précède : « Œuvrard-3 »
  /// rend « Œuvrard », le numéro reste à l'adresse) et ne touche à aucune
  /// entité de la première lecture, qu'il ne fait que compléter.
  static List<DetectedEntity> _ajouteRelusOe(
      String text, List<DetectedEntity> lus, List<DetectedEntity> relus) {
    final ajouts = <DetectedEntity>[];
    for (final e in relus) {
      final chiffre = _chiffre.firstMatch(text.substring(e.start, e.end));
      final fin = chiffre == null ? e.end : e.start + chiffre.start;
      var curseur = e.start;
      // Les parties que la première lecture ne couvre pas encore.
      final couvrants = [
        for (final r in lus)
          if (r.start < fin && r.end > e.start) r
      ]..sort((x, y) => x.start - y.start);
      for (final r in [...couvrants, null]) {
        final borne = r == null || r.start > fin ? fin : r.start;
        var debut = curseur;
        var bout = borne;
        while (debut < bout && !_lettreNom.hasMatch(text[debut])) {
          debut++;
        }
        while (bout > debut && !_lettreNom.hasMatch(text[bout - 1])) {
          bout--;
        }
        if (bout - debut > 1) {
          final entier = debut == e.start && bout == e.end;
          ajouts.add(DetectedEntity(
            type: e.type,
            start: debut,
            end: bout,
            value: text.substring(debut, bout),
            confidence: entier ? e.confidence : 0.6,
            tier: e.tier,
            provenance: e.provenance,
          ));
        }
        if (r != null && r.end > curseur) curseur = r.end;
      }
    }
    if (ajouts.isEmpty) return lus;
    signale<TemoinOe>(_cleTemoinOe, (t) => t.appliquee = true);
    return [...lus, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  /// P2-989 : en capitales, la casse ne sépare plus le nom de la suite, et la
  /// civilité avalait « REFUSE L'AIDE » ou « D'ASSURER LE REMPLACEMENT » : le
  /// LLM perdait le verbe, donc le sens du soin. Un nom en capitales derrière
  /// une civilité s'arrête, après au moins un mot, devant une tournure qui ne
  /// peut pas être un patronyme (voir [_finDeNom]). La règle RETIRE du
  /// masquage : au moindre doute, rien n'est rogné.
  static List<DetectedEntity> _rogneSuiteDeCivilite(
      String text, List<DetectedEntity> lus) {
    final sortie = <DetectedEntity>[];
    var rognee = false;
    for (final e in lus) {
      final coupe = e.type == EntityType.nom ? _coupe(text, e) : null;
      if (coupe == null) {
        sortie.add(e);
        continue;
      }
      rognee = true;
      final (fin, reprise) = coupe;
      DetectedEntity morceau(int debut, int bout, double confiance) =>
          DetectedEntity(
            type: e.type,
            start: debut,
            end: bout,
            value: text.substring(debut, bout),
            confidence: confiance,
            tier: e.tier,
            provenance: e.provenance,
          );
      sortie.add(morceau(e.start, fin, e.confidence));
      // Ce qui reste masqué par prudence n'établit aucun patronyme : appris,
      // « LE TROUSSEAU » ferait masquer « trousseau » dans tout le dossier.
      if (reprise != null) {
        sortie.add(morceau(reprise, e.end, _confianceReste));
      }
    }
    return rognee ? sortie : lus;
  }

  /// Sous les confiances qu'un patronyme établi exige (0,5 à 0,9).
  static const double _confianceReste = 0.4;

  /// Ce que [e] garde masqué : sa nouvelle fin et, si la suite peut porter un
  /// second nom, la position où le masquage reprend. `null` : rien ne change.
  static (int, int?)? _coupe(String text, DetectedEntity e) {
    final valeur = text.substring(e.start, e.end);
    if (valeur != valeur.toUpperCase()) return null;
    final mots = _motSepare.allMatches(valeur).toList();
    if (mots.length < 2) return null;
    final civiliteMasquee = _civiliteEntiere.hasMatch(mots.first.group(0)!);
    if (!civiliteMasquee &&
        !_civiliteAvant.hasMatch(
            text.substring(e.start < 16 ? 0 : e.start - 16, e.start))) {
      return null;
    }
    // Le premier mot derrière la civilité est toujours gardé.
    final premier = civiliteMasquee ? 1 : 0;
    var prenomsSeuls = true;
    for (var i = premier + 1; i < mots.length; i++) {
      prenomsSeuls =
          prenomsSeuls && _looksLikeKnownFirstName(mots[i - 1].group(0)!);
      final debut = e.start + mots[i].start;
      final fin = e.start + mots[i - 1].end;
      // P2-1112 : la consigne qui suit un patronyme. « DEMANDE LE GOFF » reste
      // protégé par [_queueSansNom].
      if ((!prenomsSeuls || _negationSure(text, debut)) &&
          _peutFinirUnPatronyme(mots[i - 1].group(0)!) &&
          _ouvreConsigne(text, debut) &&
          _queueSansNom(text, debut, e.end, _complementsDeConsigne)) {
        // « AUJOURD'HUI BRELARD » : un mot inconnu derrière la consigne reste
        // masqué, c'est peut-être un nom.
        return (fin, _premierMotInconnu(text, debut, e.end));
      }
      // P2-1334 : « A MAL DORMI », « EST SORTIE » derrière le nom.
      final apresParticipe = _peutFinirUnPatronyme(mots[i - 1].group(0)!)
          ? _finDeTempsCompose(text, debut)
          : null;
      if (apresParticipe != null) {
        // Seuls l'auxiliaire et le participe sont rendus : tout mot qui les
        // suit dans l'empan reste masqué, c'est peut-être un nom.
        return (fin, _motSuivantDansEmpan(text, apresParticipe, e.end));
      }
      if (!_finDeNom(text, debut, prenomsSeuls)) continue;
      if (_queueSansNom(text, debut, e.end)) return (fin, null);
      // P2-1039 : « DEMANDE LE GOFF » a la forme de « DEMANDE LE KINÉ ». Le
      // verbe seul redevient lisible, ce qui le suit reste masqué.
      if (!prenomsSeuls &&
          i + 1 < mots.length &&
          _verbeAComplement(_motNu(mots[i].group(0)!)) &&
          _ouvreComplement(_motNu(mots[i + 1].group(0)!))) {
        return (fin, e.start + mots[i + 1].start);
      }
      return null;
    }
    return null;
  }

  /// Le premier mot écrit entre [debut] et [fin], ponctuation seule exclue.
  static int? _motSuivantDansEmpan(String text, int debut, int fin) {
    if (debut >= fin) return null;
    for (final m in _motSepare.allMatches(text.substring(debut, fin))) {
      if (_motNu(m.group(0)!).isNotEmpty) return debut + m.start;
    }
    return null;
  }

  /// P2-1334 : la position qui suit le participe quand le mot à [debut] ouvre
  /// « A », « N'A » ou « EST » + participe (« MAL » ou « BIEN » entre les
  /// deux), sinon `null`. L'auxiliaire est écrit nu : « A. » est une initiale.
  /// Vrai même derrière un prénom seul : « A » n'est pas le patronyme de
  /// « MME ROSE A CHUTÉ ».
  static int? _finDeTempsCompose(String text, int debut) {
    final borne = debut + 60 > text.length ? text.length : debut + 60;
    final mots = _motSepare
        .allMatches(text.substring(debut, borne).split('\n').first)
        .take(3)
        .toList();
    String bas(int i) => mots[i].group(0)!.toLowerCase().replaceAll('’', "'");
    if (mots.length < 2 || !const {'a', "n'a", 'est'}.contains(bas(0))) {
      return null;
    }
    var i = 1;
    if (mots.length > 2 && (bas(1) == 'mal' || bas(1) == 'bien')) i = 2;
    if (!_estParticipeRendu(_sansPonctuation(bas(i)))) return null;
    return debut + mots[i].end;
  }

  /// Un participe (irrégulier, ou forme en « -é » d'un verbe connu) **absent**
  /// des fichiers INSEE des noms et des prénoms. « VENU », « VU », « MANGÉ »
  /// sont aussi des noms de famille : « NOM A VENU » peut être une personne,
  /// ils restent masqués avec ce qui les précède (sonde de #1806).
  static bool _estParticipeRendu(String mot) {
    if (!_participeEntier.hasMatch(mot) ||
        _participesAuFichierInsee.contains(_foldAccents(mot)) ||
        _looksLikeKnownFirstName(mot)) {
      return false;
    }
    final base = mot.replaceFirst(RegExp(r'(?<=é)e?s?$'), '');
    if (!base.endsWith('é')) return true;
    final present = '${base.substring(0, base.length - 1)}e';
    return base == 'été' ||
        _participes.contains(base) ||
        _participeEtreEntier.hasMatch(mot) ||
        verbesConjuguesCourants.contains(present) ||
        _verbesDeSoin.contains(present);
  }

  static final RegExp _participeEntier = RegExp('^$_participe\$');
  static final RegExp _participeEtreEntier = RegExp('^$_participeEtre\$');

  /// Participes écrits, sans accent, comme un nom ou un prénom des fichiers
  /// INSEE (ou comme un mot d'un nom composé). `ecluse_redact` ne lit pas ces
  /// fichiers : la liste est fermée, et un test la confronte à eux.
  static const Set<String> _participesAuFichierInsee = {
    'abime',
    'aidee',
    'aime',
    'aimes',
    'ajuste',
    'alle',
    'allee',
    'alles',
    'allonge',
    'apparu',
    'appelle',
    'arrache',
    'arrive',
    'attache',
    'baigne',
    'baisse',
    'bloque',
    'bouge',
    'bouges',
    'branche',
    'brode',
    'brosse',
    'brosses',
    'brule',
    'bu',
    'bue',
    'bues',
    'bus',
    'cache',
    'calme',
    'calmes',
    'casse',
    'casses',
    'cesse',
    'cesses',
    'chante',
    'choisi',
    'choisie',
    'choisis',
    'choque',
    'cite',
    'citee',
    'clame',
    'cloue',
    'commis',
    'compare',
    'compte',
    'concu',
    'conseille',
    'controle',
    'couche',
    'coupe',
    'coupee',
    'coute',
    'couvert',
    'cramponne',
    'creve',
    'crie',
    'cru',
    'crue',
    'crus',
    'cuisine',
    'cuit',
    'danse',
    'decolle',
    'degage',
    'dejeune',
    'demande',
    'demandes',
    'demeure',
    'depasse',
    'deplace',
    'deplus',
    'depose',
    'desarmes',
    'designe',
    'dessine',
    'detaille',
    'detruit',
    'devance',
    'devine',
    'devines',
    'devore',
    'dine',
    'dinee',
    'dit',
    'dite',
    'donne',
    'donnee',
    'donnes',
    'douche',
    'doute',
    'dresse',
    'du',
    'due',
    'dus',
    'echappe',
    'equipe',
    'espere',
    'esquive',
    'estime',
    'etale',
    'etame',
    'ete',
    'etes',
    'exauce',
    'exaucee',
    'exile',
    'expedie',
    'fabrique',
    'fache',
    'faches',
    'fait',
    'fatigue',
    'fausse',
    'feint',
    'feinte',
    'ferme',
    'fete',
    'fini',
    'flatte',
    'forme',
    'fouille',
    'fouillee',
    'freine',
    'gagne',
    'gagnes',
    'garde',
    'gardes',
    'gene',
    'genee',
    'genes',
    'gere',
    'goute',
    'goutes',
    'gratte',
    'hai',
    'haie',
    'haies',
    'hais',
    'heurte',
    'hurle',
    'inquiete',
    'jette',
    'joint',
    'joue',
    'juge',
    'juges',
    'jure',
    'laisse',
    'lave',
    'laves',
    'leche',
    'leches',
    'leve',
    'levee',
    'loge',
    'loges',
    'lu',
    'mange',
    'manges',
    'manifeste',
    'manque',
    'maquille',
    'marche',
    'marches',
    'marque',
    'marques',
    'melange',
    'mendie',
    'mene',
    'menes',
    'merite',
    'miaule',
    'mis',
    'miss',
    'mixe',
    'monte',
    'montee',
    'montes',
    'montre',
    'mort',
    'morte',
    'mortes',
    'mouille',
    'nages',
    'ne',
    'nee',
    'nees',
    'nes',
    'nie',
    'nies',
    'nomme',
    'note',
    'offre',
    'oublie',
    'ouvre',
    'paries',
    'parle',
    'partage',
    'partie',
    'parus',
    'parvenu',
    'passe',
    'passee',
    'patiente',
    'paye',
    'peigne',
    'peinte',
    'penche',
    'pense',
    'pensee',
    'perce',
    'perdu',
    'pese',
    'picore',
    'plu',
    'plus',
    'pompe',
    'pompee',
    'porte',
    'portes',
    'pose',
    'pousse',
    'pratique',
    'prie',
    'pris',
    'prise',
    'priss',
    'procedes',
    'promis',
    'promise',
    'prononce',
    'propose',
    'prouve',
    'prouvee',
    'pue',
    'pus',
    'quitte',
    'rale',
    'range',
    'rangee',
    'ranime',
    'rate',
    'redoute',
    'regle',
    'remache',
    'remis',
    'remise',
    'remonte',
    'rendu',
    'renoue',
    'reste',
    'restes',
    'retourne',
    'retrouve',
    'reve',
    'reveille',
    'revenu',
    'rie',
    'ries',
    'rigole',
    'ris',
    'saigne',
    'saignes',
    'saisi',
    'sauve',
    'sauvee',
    'secoue',
    'seme',
    'senti',
    'sentis',
    'serre',
    'serree',
    'serres',
    'servie',
    'servies',
    'signe',
    'signes',
    'souffre',
    'souhaite',
    'soulage',
    'soulages',
    'souri',
    'sourie',
    'souris',
    'su',
    'sue',
    'surprise',
    'surveille',
    'sus',
    'tarde',
    'tenu',
    'termine',
    'tire',
    'tires',
    'tombe',
    'touche',
    'touches',
    'tourne',
    'tournes',
    'tranche',
    'travaille',
    'tremble',
    'trompe',
    'trouble',
    'trouve',
    'valide',
    'veille',
    'venu',
    'venus',
    'vole',
    'voulu',
    'vu',
    'vue',
  };

  /// Pour le seul test qui confronte la règle aux fichiers INSEE.
  static bool participeRenduPourTest(String mot) => _estParticipeRendu(mot);

  /// Toutes les formes que la règle pourrait rendre, pour le même test.
  static Iterable<String> get participesCandidatsPourTest sync* {
    final racines = <String>{
      ..._participes,
      'été',
      for (final verbe in {...verbesConjuguesCourants, ..._verbesDeSoin})
        if (verbe.endsWith('e')) '${verbe.substring(0, verbe.length - 1)}é',
      for (final m
          in RegExp(r'[a-zà-ÿ]{2,}').allMatches('$_participe $_participeEtre'))
        m.group(0)!,
    };
    for (final racine in racines) {
      for (final accord in const ['', 'e', 's', 'es']) {
        yield '$racine$accord';
      }
    }
  }

  /// « M. MARTIN NE DOIT PAS SORTIR », « MME ROSE N'A RIEN MANGÉ » : beaucoup de
  /// patronymes courants sont aussi des prénoms. Derrière eux, seuls ne
  /// comptent que « N' » et « NE » suivi d'un verbe : « MME CLAIRE SANS » reste
  /// masqué en entier.
  static bool _negationSure(String text, int debut) {
    final borne = debut + 60 > text.length ? text.length : debut + 60;
    final mots = [
      for (final m in _motSepare
          .allMatches(text.substring(debut, borne).split('\n').first)
          .take(3))
        _sansPonctuation(m.group(0)!.toLowerCase().replaceAll('’', "'"))
    ];
    if (mots.isEmpty) return false;
    if (mots[0].startsWith("n'") && _consigneSansSuite.contains(mots[0])) {
      return true;
    }
    return mots[0] == 'ne' &&
        mots.length > 1 &&
        (_suitesDeConsigne.contains(mots[1]) ||
            verbesConjuguesCourants.contains(mots[1]) ||
            _verbesDeSoin.contains(mots[1]) ||
            _motsDeConsigne.contains(mots[1]) ||
            mots.length > 2 &&
                const {'pas', 'plus', 'jamais', 'rien', 'que'}
                    .contains(mots[2]));
  }

  /// P2-1112 : [mot] peut-il être le dernier mot d'un nom ? Derrière une
  /// particule, « NÉE », « DIT », une initiale, une virgule ou un trait
  /// d'union, le mot suivant est encore le nom (« NÉE SANS », « LE PLUS »).
  static bool _peutFinirUnPatronyme(String mot) {
    if (mot.endsWith('.') || mot.endsWith(',') || mot.endsWith('-')) {
      return false;
    }
    final bas = _motNu(mot);
    return !_annoncentUnNom.contains(bas) && !_elide(bas);
  }

  static const Set<String> _annoncentUnNom = {
    'de', 'du', 'des', 'le', 'la', 'les', 'van', 'von', 'der', 'den', 'del', //
    'della', 'di', 'da', 'dos', 'das', 'ter', 'ten', 'el', 'al', 'ben', 'bin',
    'ait', 'abou', 'san', 'saint', 'sainte', 'st', 'ste', 'mac', 'né', 'née',
    'épouse', 'ép', 'veuve', 'vve', 'dit', 'dite', 'et', 'ou', 'y', //
    'nee', 'epouse', 'ep', 'eps', 'épse', 'epse', 'veuf', 'alias', //
    'divorcée', 'divorcee', 'ould', 'lo', 'bou', 'af', 'zu', 'o', 'aït', //
    'usage', "d'usage", 'nom',
  };

  /// P2-1112 : le mot qui commence à [debut] ouvre-t-il la consigne écrite
  /// derrière le nom (« NE DOIT PAS », « AVANT LA VISITE ») ? En capitales, le
  /// nom l'avalait et le LLM recevait la consigne inversée. Plusieurs de ces
  /// mots sont des patronymes (« SANS », « MARCHE », « PLUS ») : ils ne sont
  /// rendus que si un autre mot de phrase les suit, sur la même ligne et sans
  /// ponctuation entre eux. Seuls ceux que l'INSEE ne connaît pas comme
  /// patronymes ([_consigneSansSuite]) se passent de suite.
  static bool _ouvreConsigne(String text, int debut) {
    final borne = debut + 60 > text.length ? text.length : debut + 60;
    var passage = text.substring(debut, borne);
    final saut = passage.indexOf('\n');
    if (saut >= 0) passage = passage.substring(0, saut);
    final mots = [
      for (final m in _motSepare.allMatches(passage).take(2))
        m.group(0)!.toLowerCase().replaceAll('’', "'")
    ];
    if (mots.isEmpty) return false;
    final mot = mots[0];
    if (_consigneSansSuite.contains(_sansPonctuation(mot))) return true;
    if (mots.length < 2) return false;
    final suite = _sansPonctuation(mots[1]);
    // « DE » ouvre surtout des noms : deux compléments seulement.
    if (mot == 'de') return suite == 'position' || suite == 'tout';
    if (mot == 'a') {
      return suite == 'droit' ||
          suite == 'perdu' ||
          _participes.contains(suite);
    }
    if (!_motsDeConsigne.contains(mot)) return false;
    // « MARCHE 12/03/1950 », « BOIT LE 12/03/1950 », « SANS 25000 BESANÇON » :
    // une donnée derrière le second nom, pas une consigne. Seule une quantité
    // compte (« BOIT 1500 ML »).
    final nombre = _premierChiffre.firstMatch(passage);
    if (nombre != null &&
        !_quantite.hasMatch(passage.substring(nombre.start)) &&
        _motSepare.allMatches(passage.substring(0, nombre.start)).length <= 2) {
      return false;
    }
    return _determinants.contains(suite) ||
        _liaisonsDeConsigne.contains(suite) ||
        verbesConjuguesCourants.contains(suite) ||
        _verbesDeSoin.contains(suite) ||
        _suitesDeConsigne.contains(suite) ||
        _complementsDeConsigne.contains(suite) ||
        _complementsSurs.contains(suite) ||
        _elide(suite) ||
        suite.startsWith(_chiffre);
  }

  static final _premierChiffre = RegExp('[0-9]');
  static final _quantite = RegExp(
      r'^[0-9]{1,4}(?:[.,][0-9]+)?[ \u00A0\u202F]*'
      r'(?:ml|cl|l|g|kg|mg|h|heures?|min|minutes?|jours?|semaines?|mois|fois'
      r'|verres?|repas|comprimés?|cp|gouttes?|oreillers?|personnes?|soignants?)'
      r'(?![A-Za-zÀ-ÿ])',
      caseSensitive: false);

  /// La position du premier mot de [debut] à [fin] qu'aucune liste de mots
  /// courants ne connaît, `null` s'ils sont tous connus.
  static int? _premierMotInconnu(String text, int debut, int fin) {
    for (final m in _motSepare.allMatches(text.substring(debut, fin))) {
      final mot = _motNu(m.group(0)!);
      final connu = _motsDeConsigne.contains(mot) ||
          _consigneSansSuite.contains(mot) ||
          _determinants.contains(mot) ||
          _liaisonsDeConsigne.contains(mot) ||
          _suitesDeConsigne.contains(mot) ||
          _complementsDeConsigne.contains(mot) ||
          _complementsSurs.contains(mot) ||
          _participes.contains(mot) ||
          verbesConjuguesCourants.contains(mot) ||
          _verbesDeSoin.contains(mot) ||
          mot.isEmpty ||
          mot.startsWith(_chiffre) ||
          (_elide(mot) && _complementsSurs.contains(mot.substring(2)));
      if (!connu) return debut + m.start;
    }
    return null;
  }

  /// Négations, prépositions, moments et verbes qui ouvrent une consigne et
  /// sont (ou pourraient être) des patronymes : une suite est exigée. « PORTE »
  /// n'y est pas : « MME VASSEUR PORTE LE DOSSIER » reste masqué en entier.
  static const Set<String> _motsDeConsigne = {
    'ne', 'pas', 'plus', 'jamais', 'sans', //
    'avant', 'après', 'au', 'par', 'sur', 'en', 'toutes', 'tous',
    'doit', 'mange', 'reste', 'marche', 'boit', 'dort', 'prend',
    'voit', 'peut', 'veut', 'est',
  };

  /// Absents du fichier des patronymes, donc rendus même en fin de phrase.
  static const Set<String> _consigneSansSuite = {
    'aucun', 'aucune', "aujourd'hui", //
    "n'a", "n'est", "n'ont", "n'avait", "n'aura", "n'en", "n'y",
    "qu'à", "qu'au", "qu'avec", "qu'en",
  };

  /// La liste, pour le test qui la confronte au fichier INSEE.
  static Set<String> get consigneSansSuitePourTest => _consigneSansSuite;

  static const Set<String> _liaisonsDeConsigne = {
    'à', 'au', 'aux', 'de', 'des', 'en', 'sur', 'sous', 'dans', 'avec', //
    'sans', 'par', 'pour', 'pas', 'plus', 'jamais', 'rien', 'aucun', 'aucune',
    'se', 'me', 'lui', 'y',
  };

  /// Verbes, infinitifs et états qui suivent ces mots dans un écrit de soin.
  static const Set<String> _suitesDeConsigne = {
    'doit', 'mange', 'prend', 'porte', 'voit', 'peut', 'veut', 'boit',
    'dort', //
    'sait', 'fait', 'va', 'vient', 'sort', 'est', 'a', 'être', 'manger',
    'boire', 'marcher', 'lever', 'coucher', 'seul', 'seule', 'hémiplégique',
    'perdu',
  };

  /// Compléments d'une consigne que [_queueSansNom] ne connaît pas.
  static const Set<String> _complementsDeConsigne = {
    'côté', 'droit', 'droite', 'gauche', 'prise', 'position', 'tout', 'jeun', //
    'lever', 'coucher', 'cas', 'fin', 'jour', 'sang', 'poisson', 'porc',
    'sucre', 'fièvre', 'deux',
  };

  static bool _ouvreComplement(String mot) =>
      _determinants.contains(mot) || _elide(mot);

  static bool _verbeAComplement(String mot) =>
      // « ÉPOUSE L'HERMITE » : le nom marital, pas un verbe.
      mot != 'dit' &&
      mot != 'épouse' &&
      (_verbesDeSoin.contains(mot) ||
          (verbesConjuguesCourants.contains(mot) &&
              !motsHomonymesDePatronymes.contains(_foldAccents(mot))));

  /// Décision 278 : le passage rendu lisible, de [debut] à [fin], peut-il
  /// porter un second nom ? « REFUSE LE GOFF » et « VOIT L'HERMITE » ont la
  /// forme de « REFUSE LE REPAS » et « VOIT L'INFIRMIÈRE » : derrière un
  /// article, « de » ou « à », seul un complément de la liste fermée
  /// [_complementsSurs] ou un nombre est tenu pour un mot courant.
  static bool _queueSansNom(String text, int debut, int fin,
      [Set<String> aussiSurs = const {}]) {
    // Le passage et le mot qui le suit, jamais la fin de la ligne : la relire
    // pour chaque nom rendait le coût quadratique. Un mot coupé à la borne
    // n'est dans aucune liste : le masquage reste entier.
    final borne = fin + 80 < text.length ? fin + 80 : text.length;
    var passage = text.substring(debut, borne);
    final saut = passage.indexOf('\n');
    if (saut >= 0) passage = passage.substring(0, saut);
    final mots = _motSepare.allMatches(passage).toList();
    for (var i = 0; i < mots.length && debut + mots[i].start < fin; i++) {
      final mot = _motNu(mots[i].group(0)!);
      if (_elide(mot)) {
        final reste = mot.substring(2);
        final infinitif = i == 0 && mot.startsWith("d'");
        if (!infinitif &&
            !_complementsSurs.contains(reste) &&
            !aussiSurs.contains(reste)) {
          return false;
        }
        continue;
      }
      if (!_articlesDeNom.contains(mot) || i + 1 >= mots.length) continue;
      final suivant = _motNu(mots[i + 1].group(0)!);
      if (_articlesDeNom.contains(suivant) || _elide(suivant)) continue;
      if (_determinants.contains(suivant) ||
          _complementsSurs.contains(suivant) ||
          aussiSurs.contains(suivant) ||
          suivant.startsWith(_chiffre)) {
        continue;
      }
      return false;
    }
    return true;
  }

  static String _motNu(String mot) =>
      _sansPonctuation(mot.toLowerCase().replaceAll('’', "'"));

  /// Mots qui ouvrent aussi un patronyme (« LE GOFF », « DES ROSIERS »).
  static const Set<String> _articlesDeNom = {
    'le', 'la', 'les', 'du', 'des', 'de', 'à', 'au', 'aux', //
  };

  /// Compléments courants dans un écrit de soin ou de bureau. Liste fermée :
  /// un mot absent laisse le masquage entier.
  static const Set<String> _complementsSurs = {
    'agent', 'aide', 'aide-soignante', 'alimentation', 'ambulance', //
    'appel', 'après-midi', 'atelier', 'attestation', 'bilan', 'bulletin',
    'changement', 'chute', 'congé', 'consultation', 'contrat', 'courrier',
    'dimanche', 'direction', 'dossier', 'douche', 'douleur', 'douleurs',
    'dîner', 'déjeuner', 'entretien', 'examen', 'famille', 'formation',
    'genou', 'goûter', 'hospitalisation', 'infirmier', 'infirmière',
    'injection',
    'jeudi', 'kiné', 'lit', 'lundi', 'mardi', 'matin', 'mercredi', 'midi',
    'médecin', 'médicament', 'médicaments', 'nuit', 'ordonnance', 'pansement',
    'pansements', 'perfusion', 'petit-déjeuner', 'planning', 'prise', 'rapport',
    'remplacement', 'rendez-vous', 'repas', 'réunion', 'réveil', 'réévaluer',
    'samedi', 'signature', 'soin', 'soins', 'soir', 'surveillance', 'séance',
    'toilette', 'traitement', 'traitements', 'transfert', 'transmission',
    'vendredi', 'visite',
  };

  /// Le mot qui commence à [debut] ouvre-t-il la suite de la phrase ?
  /// [prenomsSeuls] : seuls des prénoms le précèdent, il peut donc être le
  /// patronyme (« MME CLAIRE MARCHE »).
  static bool _finDeNom(String text, int debut, bool prenomsSeuls) {
    var fin = text.indexOf('\n', debut);
    if (fin < 0 || fin - debut > 60) {
      fin = debut + 60 > text.length ? text.length : debut + 60;
    }
    final mots = [
      for (final m in _motSepare.allMatches(text.substring(debut, fin)).take(3))
        m.group(0)!.toLowerCase().replaceAll('’', "'")
    ];
    if (mots.isEmpty) return false;
    final mot = mots[0];
    final suite = mots.length > 1 ? _sansPonctuation(mots[1]) : '';
    final apres = mots.length > 2 ? _sansPonctuation(mots[2]) : '';
    bool determinant(String m) => _determinants.contains(m) || _elide(m);
    // « À » accentué n'est ni un nom ni une initiale.
    if (mot == 'à') return true;
    if ((mot == 'pour' || mot == 'après') && _determinants.contains(suite)) {
      return true;
    }
    if (mot == 'en' && suite == 'qualité') return true;
    if (_negations.contains(mot)) return suite == 'pas';
    if (mot == 'se') return _pronominaux.contains(suite);
    if (mot == 'a') {
      return _participes.contains(suite) && determinant(apres);
    }
    // « D'ASSURER LE… » : un infinitif et son complément. « D'ANGER » reste.
    if (mot.startsWith("d'")) {
      final infinitif = mot.substring(2);
      return infinitif.endsWith('er') &&
          verbesConjuguesCourants
              .contains('${infinitif.substring(0, infinitif.length - 2)}e') &&
          determinant(suite);
    }
    // Verbe conjugué et son complément ; jamais un verbe qui est aussi un
    // patronyme (« PORTE », « MARCHE »), ni un mot derrière des prénoms seuls.
    // « DIT » fait partie de noms (« MARTIN DIT LE ROUX »).
    if (prenomsSeuls || !_verbeAComplement(mot)) return false;
    return determinant(suite) || (mot == 'prend' && suite == 'fin');
  }

  /// P2-1039 : verbes de soin et de bureau, 3e personne, que
  /// [verbesConjuguesCourants] ne coupait pas. Écrits par champ lexical, puis
  /// confrontés au fichier INSEE des patronymes : aucun n'y compte 100
  /// naissances ou plus (un test le vérifie). Ils ne servent qu'ici, derrière
  /// un nom en capitales et devant un déterminant.
  static const Set<String> _verbesDeSoin = {
    'abaisse',
    'abandonne',
    'absorbe',
    'abîme',
    'accentue',
    'accumule',
    'accuse',
    'achète',
    'actualise',
    'additionne',
    'administre',
    'adresse',
    'affectionne',
    'affiche',
    'agresse',
    'agrippe',
    'allaite',
    'altère',
    'amorce',
    'annule',
    'anticipe',
    'apaise',
    'aperçoit',
    'appelle',
    'applaudit',
    'approuve',
    'appuie',
    'archive',
    'arrache',
    'articule',
    'assemble',
    'assimile',
    'assume',
    'attache',
    'atteste',
    'autorise',
    'avale',
    'bafouille',
    'baigne',
    'balbutie',
    'balise',
    'barbouille',
    'bascule',
    'bave',
    'bifurque',
    'bondit',
    'boycotte',
    'brandit',
    'bredouille',
    'bricole',
    'brode',
    'bénéficie',
    'cajole',
    'calfeutre',
    'camoufle',
    'cantine',
    'capitule',
    'capte',
    'caractérise',
    'caresse',
    'certifie',
    'chahute',
    'chantonne',
    'chatouille',
    'chemine',
    'chiffonne',
    'chipote',
    'chope',
    'chuchote',
    'chute',
    'chérit',
    'circule',
    'clame',
    'clarifie',
    'claudique',
    'clignote',
    'cloisonne',
    'cohabite',
    'collabore',
    'collectionne',
    'colorie',
    'colporte',
    'commande',
    'commente',
    'commémore',
    'compare',
    'compatit',
    'complimente',
    'complète',
    'compose',
    'concentre',
    'conclut',
    'concourt',
    'conditionne',
    'confectionne',
    'confesse',
    'confond',
    'conforte',
    'confronte',
    'congédie',
    'conjugue',
    'conquiert',
    'consacre',
    'conseille',
    'consigne',
    'conspire',
    'constate',
    'consume',
    'contemple',
    'conteste',
    'contracte',
    'contraint',
    'contrarie',
    'contredit',
    'contribue',
    'converse',
    'convertit',
    'convoque',
    'conçoit',
    'coopère',
    'coordonne',
    'corrige',
    'coud',
    'couine',
    'coulisse',
    'couvre',
    'crache',
    'cramponne',
    'crapahute',
    'crayonne',
    'crispe',
    'critique',
    'croque',
    'crève',
    'cuisine',
    'cumule',
    'côtoie',
    'demande',
    'dessine',
    'devance',
    'diagnostique',
    'digère',
    'dilue',
    'discerne',
    'disconvient',
    'disculpe',
    'disjoncte',
    'disloque',
    'dispense',
    'dissipe',
    'dissocie',
    'dissout',
    'dissuade',
    'distend',
    'divague',
    'diverge',
    'divertit',
    'divorce',
    'domicilie',
    'dorlote',
    'doublonne',
    'dramatise',
    'dresse',
    'débarrasse',
    'débite',
    'débloque',
    'déboutonne',
    'déboîte',
    'décachette',
    'décale',
    'déchausse',
    'déchiffre',
    'déchire',
    'déclare',
    'déclenche',
    'décolle',
    'déconnecte',
    'déconseille',
    'décontracte',
    'décortique',
    'découpe',
    'découvre',
    'décrète',
    'décède',
    'dédramatise',
    'défaille',
    'défend',
    'défigure',
    'défile',
    'défonce',
    'déforme',
    'défèque',
    'dégouline',
    'dégrafe',
    'dégringole',
    'déguerpit',
    'déguste',
    'dégèle',
    'déjeune',
    'délibère',
    'délimite',
    'démaquille',
    'démasque',
    'démissionne',
    'démolit',
    'démontre',
    'démunit',
    'démêle',
    'dénonce',
    'dénude',
    'dépanne',
    'dépayse',
    'dépense',
    'dépeuple',
    'déplie',
    'déploie',
    'déplore',
    'déprime',
    'dépérit',
    'déracine',
    'déraille',
    'déraisonne',
    'dérange',
    'déroule',
    'déréglemente',
    'désaltère',
    'désapprend',
    'désarme',
    'désavoue',
    'désempare',
    'désespère',
    'déshabille',
    'déshydrate',
    'désinfecte',
    'désobéit',
    'désoriente',
    'détache',
    'détend',
    'détermine',
    'déteste',
    'détériore',
    'dévale',
    'dévalorise',
    'dévoile',
    'dévore',
    'efface',
    'effarouche',
    'effeuille',
    'effiloche',
    'effleure',
    'efforce',
    'effraie',
    'effrite',
    'emballe',
    'embarque',
    'embauche',
    'embobine',
    'embouteille',
    'emboutit',
    'emboîte',
    'embrase',
    'embrasse',
    'embrouille',
    'embête',
    'emmaillote',
    'emmitoufle',
    'emménage',
    'emmêle',
    'empaquette',
    'empare',
    'empeste',
    'empiffre',
    'empire',
    'empiète',
    'empoigne',
    'empoisonne',
    'empourpre',
    'emprisonne',
    'emprunte',
    'encense',
    'encercle',
    'enchante',
    'enchérit',
    'enclenche',
    'encombre',
    'encourage',
    'encourt',
    'endoctrine',
    'endolorit',
    'endommage',
    'enfante',
    'enferme',
    'enfile',
    'enfièvre',
    'enflamme',
    'enfonce',
    'enfuit',
    'engage',
    'engendre',
    'englobe',
    'engloutit',
    'engonce',
    'engorge',
    'engourdit',
    'engraisse',
    'engueule',
    'enhardit',
    'enivre',
    'enjambe',
    'enjolive',
    'enlace',
    'enlaidit',
    'ennoblit',
    'enorgueillit',
    'enraye',
    'enrhume',
    'enrichit',
    'enrobe',
    'enroue',
    'enroule',
    'enrôle',
    'ensoleille',
    'ensorcelle',
    'entache',
    'entaille',
    'entartre',
    'entasse',
    'enterre',
    'enthousiasme',
    'entiche',
    'entonne',
    'entortille',
    'entoure',
    'entraperçoit',
    'entraîne',
    'entrecoupe',
    'entrelace',
    'entrepose',
    'entreprend',
    'entrevoit',
    'entrouvre',
    'entérine',
    'entête',
    'enveloppe',
    'envenime',
    'envie',
    'envole',
    'envoûte',
    'ergote',
    'esclaffe',
    'escompte',
    'escorte',
    'escrime',
    'espionne',
    'espère',
    'esquisse',
    'esquive',
    'essaime',
    'essouffle',
    'estampille',
    'estime',
    'estomaque',
    'estropie',
    'exacerbe',
    'exalte',
    'exaspère',
    'exauce',
    'excelle',
    'excentre',
    'excepte',
    'excise',
    'excite',
    'exclame',
    'excommunie',
    'excrète',
    'excède',
    'exempte',
    'exfolie',
    'exhale',
    'exhausse',
    'exhibe',
    'exhorte',
    'exhume',
    'exile',
    'exonère',
    'exorcise',
    'expatrie',
    'expectore',
    'expertise',
    'expie',
    'expire',
    'explicite',
    'exploite',
    'explose',
    'exporte',
    'expulse',
    'expurge',
    'expédie',
    'expérimente',
    'exsude',
    'extasie',
    'extermine',
    'extirpe',
    'extorque',
    'extrade',
    'extrapole',
    'exulte',
    'exècre',
    'fabrique',
    'fatigue',
    'fausse',
    'fige',
    'file',
    'filme',
    'flatte',
    'fracasse',
    'fredonne',
    'freine',
    'frictionne',
    'frissonne',
    'froisse',
    'frôle',
    'gaspille',
    'gazouille',
    'geint',
    'gesticule',
    'gifle',
    'gonfle',
    'goûte',
    'grelotte',
    'griffonne',
    'grignote',
    'grimace',
    'grimpe',
    'grince',
    'grogne',
    'grommelle',
    'gémit',
    'halète',
    'harcèle',
    'heurte',
    'humecte',
    'humidifie',
    'humilie',
    'hurle',
    'identifie',
    'imite',
    'immerge',
    'imprime',
    'inaugure',
    'incline',
    'incommode',
    'inflige',
    'ingurgite',
    'ingère',
    'inhale',
    'injecte',
    'injurie',
    'inonde',
    'inquiète',
    'inscrit',
    'inspecte',
    'insulte',
    'interpelle',
    'interroge',
    'intimide',
    'invente',
    'invoque',
    'jaunit',
    'liste',
    'livre',
    'lorgne',
    'lèche',
    'maigrit',
    'malaxe',
    'malmène',
    'maltraite',
    'manifeste',
    'manque',
    'maquille',
    'marmonne',
    'martèle',
    'mastique',
    'maudit',
    'menace',
    'mendie',
    'mentionne',
    'meuble',
    'miaule',
    'mijote',
    'mime',
    'mitonne',
    'mixe',
    'mobilise',
    'modifie',
    'moisit',
    'monopolise',
    'mordille',
    'multiplie',
    'murmure',
    'mutile',
    'mâchonne',
    'médit',
    'mélange',
    'mémorise',
    'méprise',
    'narre',
    'nasille',
    'nettoie',
    'nie',
    'noircit',
    'nomme',
    'numérote',
    'observe',
    'obstrue',
    'obsède',
    'offense',
    'panique',
    'pardonne',
    'parfume',
    'parie',
    'parle',
    'partage',
    'patauge',
    'patiente',
    'peint',
    'perce',
    'perfore',
    'perfuse',
    'persiste',
    'personnalise',
    'persécute',
    'perturbe',
    'photocopie',
    'photographie',
    'picore',
    'pisse',
    'piste',
    'pivote',
    'piétine',
    'placarde',
    'plaide',
    'plaisante',
    'planifie',
    'pleurniche',
    'plisse',
    'poireaute',
    'pommade',
    'pompe',
    'ponctionne',
    'poursuit',
    'pratique',
    'privilégie',
    'proclame',
    'procure',
    'prodigue',
    'profère',
    'projette',
    'promène',
    'prononce',
    'propose',
    'proteste',
    'prélève',
    'préserve',
    'prétend',
    'punaise',
    'purge',
    'pèse',
    'pédale',
    'pénètre',
    'pétrit',
    'questionne',
    'quémande',
    'raccommode',
    'raccorde',
    'raccroche',
    'raffole',
    'rafraîchit',
    'rajoute',
    'rajuste',
    'rallume',
    'ranime',
    'rapproche',
    'rassemble',
    'rassure',
    'rate',
    'rature',
    'ravale',
    'recharge',
    'recherche',
    'rechigne',
    'recolle',
    'reconnaît',
    'reconstitue',
    'recopie',
    'recouche',
    'recoud',
    'recouvre',
    'recrache',
    'rectifie',
    'recycle',
    'redemande',
    'redit',
    'redonne',
    'redresse',
    'redémarre',
    'referme',
    'reformule',
    'refoule',
    'regrette',
    'rehausse',
    'rejoue',
    'relate',
    'relie',
    'reluque',
    'relâche',
    'relève',
    'remballe',
    'rembourre',
    'remonte',
    'remplace',
    'remplit',
    'remporte',
    'rempote',
    'remue',
    'remâche',
    'renferme',
    'renifle',
    'renoue',
    'renouvelle',
    'renseigne',
    'renâcle',
    'reparle',
    'repart',
    'repasse',
    'repeint',
    'repense',
    'repique',
    'replace',
    'reporte',
    'repositionne',
    'repousse',
    'représente',
    'repêche',
    'requiert',
    'ressasse',
    'ressent',
    'resserre',
    'ressert',
    'restaure',
    'reste',
    'retape',
    'retombe',
    'retouche',
    'retrace',
    'retrousse',
    'retrouve',
    'revendique',
    'revisite',
    'revit',
    'riposte',
    'risque',
    'ruine',
    'rumine',
    'râle',
    'râpe',
    'règle',
    'réactive',
    'récapitule',
    'réceptionne',
    'réchauffe',
    'récite',
    'récolte',
    'réconforte',
    'récrimine',
    'récure',
    'réfute',
    'réinstalle',
    'répand',
    'répercute',
    'répertorie',
    'réplique',
    'répond',
    'réprimande',
    'réserve',
    'résume',
    'rétablit',
    'rétorque',
    'rétracte',
    'ébauche',
    'éblouit',
    'ébouillante',
    'ébranle',
    'ébroue',
    'écaille',
    'échafaude',
    'échantillonne',
    'échauffe',
    'échelonne',
    'échoit',
    'éclabousse',
    'éclate',
    'éclipse',
    'éconduit',
    'écope',
    'écorche',
    'écoule',
    'écourte',
    'écrase',
    'écroule',
    'écrème',
    'écœure',
    'édifie',
    'éduque',
    'égare',
    'égaye',
    'égoutte',
    'égratigne',
    'élance',
    'élargit',
    'élucubre',
    'émarge',
    'émerge',
    'émerveille',
    'émeut',
    'émousse',
    'émoustille',
    'émulsionne',
    'énerve',
    'énuclée',
    'éparpille',
    'épate',
    'épelle',
    'éperonne',
    'épeure',
    'épingle',
    'épluche',
    'éponge',
    'époumone',
    'épouvante',
    'éprend',
    'éprouve',
    'épure',
    'équeute',
    'équilibre',
    'équipe',
    'équivaut',
    'éradique',
    'érafle',
    'éraille',
    'éreinte',
    'érige',
    'érode',
    'érotise',
    'établit',
    'étaie',
    'étame',
    'étanche',
    'étançonne',
    'étaye',
    'éteint',
    'éternise',
    'étincelle',
    'étiole',
    'étiquette',
    'étire',
    'étoffe',
    'étouffe',
    'étourdit',
    'étrangle',
    'étreint',
    'étrenne',
    'étrille',
    'étripe',
    'évacue',
    'évade',
    'évalue',
    'évanouit',
    'évapore',
    'évase',
    'évente',
    'éventre',
    'évertue',
    'évide',
    'évince',
    'évoque',
  };

  /// La liste, pour le test qui la confronte au fichier INSEE.
  static Set<String> get verbesDeSoinPourTest => _verbesDeSoin;

  static String _sansPonctuation(String mot) =>
      mot.replaceFirst(RegExp(r'[.,;:!?]+$'), '');

  static bool _elide(String mot) =>
      mot.startsWith("l'") || mot.startsWith("d'");

  static final RegExp _motSepare = RegExp(r'[^ \t\u00A0\u202F]+');
  static final RegExp _civiliteEntiere =
      RegExp(r'^(?:M\.|MR\.?|MME\.?|MLLE\.?|MONSIEUR|MADAME|MADEMOISELLE)$');
  static final RegExp _civiliteAvant = RegExp(
      r'(?<![\wÀ-ÿ])(?:M\.|MR\.?|MME\.?|MLLE\.?|MONSIEUR|MADAME|MADEMOISELLE|'
      r'DR\.?|PR\.?|DOCTEUR|PROFESSEUR)[ \t\u00A0\u202F]+$');
  static const Set<String> _determinants = {
    'le', 'la', 'les', 'un', 'une', 'des', 'du', 'au', 'aux', 'son', 'sa', //
    'ses', 'leur', 'leurs', 'ce', 'cette', 'ces',
  };
  static const Set<String> _negations = {"n'a", "n'est", "n'avait", "n'ont"};
  static const Set<String> _pronominaux = {
    'plaint', 'plaignait', 'lève', 'sent', 'présente', //
  };
  static const Set<String> _participes = {
    'arraché', 'refusé', 'demandé', 'chuté', 'signalé', 'oublié', 'appelé', //
    'reçu', 'pris', 'perdu', 'déclaré', 'présenté', 'accepté', 'confirmé',
  };

  static final RegExp _lettreNom = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿĀ-ſḀ-ỿ]');

  static String _sansOe(String texte) => texte.replaceAllMapped(
      _oe,
      (m) =>
          m.group(1) != null ? m.group(0)! : (m.group(0) == 'œ' ? 'é' : 'É'));

  /// « œ » à relire, sauf dans les mots courants qu'aucun patronyme ne porte
  /// seuls (groupe 1) : relus « Séur » ou « Édème », ils passaient pour des
  /// noms.
  static final RegExp _oe =
      RegExp('(?<![\\wÀ-ÿŒœ])([Ss]œurs?|SŒURS?|[Œœ]dèmes?|ŒDÈMES?|[Œœ]il|ŒIL|'
          '[Œœ]illères?|ŒILLÈRES?|[Œœ]ufs?|ŒUFS?|[Œœ]sophages?|ŒSOPHAGES?|'
          '[Œœ]sophagites?|ŒSOPHAGITES?|[Œœ]strogènes?|ŒSTROGÈNES?|'
          '[Œœ]nolog(?:ie|ue)s?|ŒNOLOG(?:IE|UE)S?|[Cc]h?œurs?|CH?ŒURS?|'
          '[Œœ]uvres?|ŒUVRES?)(?![\\wÀ-ÿŒœ])|[Œœ]');

  /// 3e reprise de #793 : la règle de P2-440 est **additive par construction**.
  /// Deux lectures : le plancher (règle éteinte, état de dossier tel que `main`
  /// l'aurait produit) et la lecture avec la règle (état de dossier complet).
  /// Aucun caractère masqué par le plancher ne redevient lisible ; la règle ne
  /// fait qu'ajouter des caractères et ne remplace un empan du plancher que par
  /// un empan qui le recouvre. Le coût reste linéaire : voir [_sigleTouchePar].
  ///
  /// P2-976 : derrière « Prof », le nom lu peut absorber le mot suivant
  /// (« Prof. Lucie Durand Matin ») et le dossier n'en apprend plus le
  /// patronyme ; couper devant la civilité suivante (« M. X Mme Y ») déplace
  /// aussi ce que le dossier apprend. Le texte est donc aussi lu sans la règle
  /// « Prof » et sans la coupure, et les lectures sont réunies par
  /// [_reunitNoms].
  List<DetectedEntity> _detectSansOe(String text) {
    // Déjà dans une lecture de réunion : une seule lecture.
    if (!Interrupteurs.regleProf || !Interrupteurs.coupeTitre) {
      return _detectUneLecture(text);
    }
    final (avec, appris) = _ajouteApresInitiale(text, _detectReunion(text));
    final nouveaux = appris.difference(knownSurnames);
    if (nouveaux.isEmpty) return avec;
    // Un patronyme lu derrière une initiale vaut aussi pour ses autres mentions
    // du même texte : seconde lecture, unie à la première.
    final relu =
        _relecteur({...knownSurnames, ...nouveaux})._detectReunion(text);
    return _unit(text, avec, relu);
  }

  List<DetectedEntity> _detectReunion(String text) {
    Interrupteurs.coupeTitreAppliquee = false;
    final tete = _detectUneLecture(text);
    final coupe = Interrupteurs.coupeTitreAppliquee;
    final prof = text.contains(_profDansLeTexte);
    if (!coupe && !prof) return tete;
    try {
      Interrupteurs.coupeTitre = false;
      var anciennes = coupe ? _detectUneLecture(text) : null;
      if (prof) {
        Interrupteurs.regleProf = false;
        final sansProf = _sansTitreProf(text, _detectUneLecture(text));
        Interrupteurs.regleProf = true;
        anciennes =
            _reunitNoms(text, sansProf, anciennes ?? _detectUneLecture(text));
      }
      return _reunitNoms(text, anciennes!, tete);
    } finally {
      Interrupteurs.regleProf = true;
      Interrupteurs.coupeTitre = true;
    }
  }

  static final RegExp _profDansLeTexte = RegExp(r'\b(?:Prof|PROF)(?![A-Za-z])');

  /// Une à trois initiales, avec ou sans point : « B. », « B », « J. B. ».
  static final RegExp _chaineDInitiales = RegExp(
    '(?<![\\wÀ-ÿ\'’.-])(?:[A-ZÀ-Þ](?:\\.(?:-?[A-ZÀ-Þ]\\.)*|(?![\\wÀ-ÿ\'’-]))'
    '$_espace*){1,3}',
  );

  /// Blanc sans la tabulation : une initiale et son nom tiennent dans une même
  /// cellule de tableau.
  static const String _espace = r'[ \u00A0\u202F]';

  /// Mot (particules comprises) qui peut suivre une initiale : des lettres
  /// seulement, jamais un chiffre (un numéro de voie collé resterait à
  /// l'adresse).
  static final RegExp _motApresInitiales = RegExp(
    '((?:$_particules){0,3})'
    '([$_majuscules][A-Za-zÀ-ÖØ-öø-ÿĀ-ſḀ-ỿ\'’-]*[A-Za-zÀ-ÖØ-öø-ÿĀ-ſḀ-ỿ])'
    r'(?![\wÀ-ÿ])',
  );

  static final RegExp _elisionPossible = RegExp('[AEIOUYHÉÈÊÀÂÎÔŒ]');

  static final RegExp _motFinal = RegExp(
    '([A-Za-zÀ-ÖØ-öø-ÿĀ-ſḀ-ỿ\'’-]+\\.?)$_espace+\$',
  );

  /// Mots qui suivent souvent une initiale de fin de phrase ou de section.
  static const Set<String> _jamaisApresInitiale = {
    'rendez-vous', 'rdv', 'service', 'chambre', 'bureau', 'salle', 'unite', //
    'pole', 'batiment', 'etage', 'rue', 'avenue', 'boulevard', 'chemin', //
    'allee', 'impasse', 'place', 'route', 'lotissement', 'residence', //
    'demain', 'hier', 'matin', 'soir', 'apres-midi', 'aujourd\'hui', //
  };

  /// Mots de planning, de soin, de fonction et étiquettes qui suivent souvent
  /// « Prénom I. » (« Claire L. RTT », « Claire L. Tél. ») sans nommer personne
  /// (P2-1029, sonde sur #1553). Sans accent, en minuscules. Plusieurs sont
  /// aussi des patronymes (« Marche », « Coupé ») : ils restent masqués devant
  /// un verbe de personne ou un autre mot de nom, voir [_motOrdinaireRetenu].
  static const Set<String> _motsOrdinairesApresInitiale = {
    // Étiquettes.
    'tel', 'telephone', 'portable', 'mobile', 'fax', 'mail', 'courriel', //
    'email', //
    // Planning et temps.
    'rtt', 'conge', 'conges', 'astreinte', 'maladie', 'recup', //
    'recuperation', 'coupe', 'journee', 'matinee', 'soiree', 'nuit', //
    'vacances', 'formation', 'reunion', 'permanence', //
    // Soins et transmissions.
    'lever', 'coucher', 'repas', 'toilette', 'douche', 'change', 'sieste', //
    'pansement', 'kine', 'selles', 'glycemie', 'perfusion', 'fievre', //
    'marche', 'refus', 'ras', 'appetit', 'tension', 'constipation', //
    'orientation', 'bilan', 'sortie', 'soins', 'consultation', //
    'hospitalisation', 'sommeil', 'douleur', 'hydratation', 'famille', //
    // Fonctions.
    'asg', 'mk', 'asv', 'ipa', 'avs', 'ide', 'ash', 'aes', 'amp', //
    // Sigles de structure (ceux de [_siglesApresParticule] s'y ajoutent).
    'samu', //
  };

  /// Seuls verbes devant lesquels un mot ordinaire reste lu comme un nom :
  /// ceux dont le sujet est une personne.
  static final RegExp _verbeDePersonne = RegExp(
    '$_h+(?:a$_h+(?:appelé|téléphoné|demandé|rappelé|signalé)|'
    'est$_h+(?:venue?|passée?)|demande|rappelle|appelle|téléphone|viendra|'
    'passera|souhaite)(?![\\wÀ-ÿ])',
  );

  static bool _estMotOrdinaire(String cle) =>
      _motsOrdinairesApresInitiale.contains(cle) ||
      _siglesApresParticule.contains(cle);

  /// Un mot de [_motsOrdinairesApresInitiale], en [debut, fin), n'est gardé
  /// comme patronyme que devant un verbe de personne (« Marche a appelé ») ou
  /// un autre mot de nom (« Marche Kelbrun »).
  static bool _motOrdinaireRetenu(String text, int fin) {
    if (_verbeDePersonne.matchAsPrefix(text, fin) != null) return true;
    final espace = _blancDansNom.matchAsPrefix(text, fin);
    if (espace == null) return false;
    final suivant = _motApresInitiales.matchAsPrefix(text, espace.end);
    if (suivant == null) return false;
    final mot = suivant.group(2)!;
    final cle = _foldAccents(mot.toLowerCase());
    return !_estMotOrdinaire(cle) &&
        !_jamaisApresInitiale.contains(cle) &&
        !_moisPourTete.contains(cle) &&
        !_joursPourIntroducteur.contains(cle) &&
        !_apresInitialeNonNoms.contains(cle) &&
        !_debutsDePhraseSansCasse.hasMatch(mot) &&
        !_estMotEcarte(mot);
  }

  /// [mot] peut-il être le patronyme ? Jamais un mot d'ouverture de phrase, un
  /// jour, un mois ni une civilité. Sans civilité devant, l'initiale peut
  /// finir une phrase : les mots d'usage sont écartés aussi.
  bool _patronymeDerriereInitiale(
      String text, int debut, int fin, bool sousCivilite) {
    final mot = text.substring(debut, fin);
    final cle = _foldAccents(mot.toLowerCase());
    if (_jamaisApresInitiale.contains(cle) ||
        _moisPourTete.contains(cle) ||
        _joursPourIntroducteur.contains(cle) ||
        _debutsDePhraseSansCasse.hasMatch(mot) ||
        _civility.matchAsPrefix(text, debut) != null) {
      return false;
    }
    if (_estMotOrdinaire(cle) && !_motOrdinaireRetenu(text, fin)) return false;
    return sousCivilite ||
        (_motDeNomApresIntroducteur(text, debut, fin) &&
            !_finDeNomCommun.hasMatch(cle) &&
            !_apresInitialeNonNoms.contains(cle));
  }

  static final RegExp _verbeApres = RegExp(
    '$_h+(?:(?:ne|se)$_h+|[ns][\'’])?([a-zà-ÿ]+)(?![\\wÀ-ÿ\'’-])',
  );

  /// Derrière une civilité, la personne est annoncée : la suite admise est
  /// plus large (« Mme Claire L. Nom en fauteuil »).
  static final RegExp _suiteSousCivilite = RegExp(
    '$_h*[(]|$_h+(?:en|pour|avec|chez|et|ou|né|née|à$_h+la|au$_h+service|'
    'le$_h+\\d|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)'
    '(?![\\wÀ-ÿ])',
  );

  /// Le mot qui suit [fin] est-il un verbe conjugué, une ponctuation ou un
  /// repère de temps ?
  static bool _suivieCommeUnNom(String text, int fin, bool sousCivilite) {
    if (_suiteDUnPatronyme.matchAsPrefix(text, fin) != null) return true;
    if (sousCivilite && _suiteSousCivilite.matchAsPrefix(text, fin) != null) {
      return true;
    }
    final m = _verbeApres.matchAsPrefix(text, fin);
    return m != null && estVerbeConjugue(m.group(1)!);
  }

  /// Ce qui peut suivre le patronyme quand l'initiale à point peut aussi finir
  /// une phrase (« Vu Claire L. Toilette faite ») : une ponctuation ou la fin
  /// de ligne, un verbe de personne ou un repère de temps. Devant tout autre
  /// mot, ou devant « : », c'est le début d'une phrase ou d'une rubrique.
  static final RegExp _suiteDUnPatronyme = RegExp(
    '$_h*(?:\$|[,;.!?()\\r\\n])|$_h+et$_h+(?=[A-ZÀ-Þ])|$_h+(?:a|est|était|avait|sera|vient|rappelle|'
    'appelle|demande|téléphone|viendra|passera|souhaite|depuis|hier|demain|'
    'aujourd[\'’]hui|ce$_h+(?:matin|soir)|cet$_h+après-midi|de$_h+retour|'
    'à$_h+\\d{1,2}$_h*h)(?![\\wÀ-ÿ])',
  );

  static final RegExp _debutsDePhraseSansCasse =
      RegExp('^(?:$_debutsDePhrase)\$', caseSensitive: false);

  /// Le ou les deux mots lus à [debut] ont-ils l'allure d'un patronyme plutôt
  /// que d'un début de phrase ? Vrai pour un nom à particule, un nom en
  /// capitales dans une ligne qui ne l'est pas, ou des mots suivis de
  /// [_suiteDUnPatronyme].
  static bool _patronymeConfirme(String text, int debut, bool sousCivilite) {
    var m = _motApresInitiales.matchAsPrefix(text, debut);
    if (m == null) return false;
    // « de Nilsson », « van der Berg » : la particule en minuscule signe le nom ;
    // « Les Protections » ouvre une phrase.
    final particule = m.group(1)!;
    if (particule.isNotEmpty && particule == particule.toLowerCase()) {
      return true;
    }
    final mot = m.group(2)!;
    if (mot == mot.toUpperCase()) return true;
    if (_suivieCommeUnNom(text, m.end, sousCivilite)) return true;
    final espace = _blancDansNom.matchAsPrefix(text, m.end);
    if (espace == null) return false;
    m = _motApresInitiales.matchAsPrefix(text, espace.end);
    return m != null && _suivieCommeUnNom(text, m.end, sousCivilite);
  }

  /// « David B. Nilsson », « Mme Solène K. Quorvaux » (P2-999) : le mot (ou
  /// deux) à majuscule qui suit « Prénom I. » est le patronyme. Il faut, devant
  /// l'initiale, un prénom connu, une civilité ou un nom déjà lu. Additive :
  /// seul le patronyme s'ajoute, l'initiale reste lisible. Rend aussi les
  /// patronymes ajoutés.
  (List<DetectedEntity>, Set<String>) _ajouteApresInitiale(
      String text, List<DetectedEntity> base) {
    final ajouts = <DetectedEntity>[];
    final appris = <String>{};
    // Positions couvertes, remplies une fois : le coût reste linéaire.
    // `nomDe[p]` : entité de nom de [base] qui couvre p (-1 sinon).
    final nomDe = Int32List(text.length)..fillRange(0, text.length, -1);
    final pris = Uint8List(text.length);
    for (var i = 0; i < base.length; i++) {
      pris.fillRange(base[i].start, base[i].end, 1);
      if (base[i].type == EntityType.nom) {
        nomDe.fillRange(base[i].start, base[i].end, i);
      }
    }
    bool libre(int debut, int fin) {
      for (var p = debut; p < fin; p++) {
        if (pris[p] != 0) return false;
      }
      return true;
    }

    void ajoute(int debut, int fin, double confiance) {
      pris.fillRange(debut, fin, 1);
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: confiance,
      ));
    }

    for (final chaine in _chaineDInitiales.allMatches(text)) {
      // « A » ou « Y » sans point : une initiale seulement devant un mot en
      // casse de titre (« MARIE A REFUSÉ » est un verbe).
      final initiales = chaine.group(0)!.trimRight();
      final ambigue = initiales == 'A' || initiales == 'Y';
      final fenetre = chaine.start > 80 ? chaine.start - 80 : 0;
      // « À » sans point est la préposition des textes en capitales.
      if (initiales == 'À') continue;
      final devant =
          _motFinal.firstMatch(text.substring(fenetre, chaine.start));
      if (devant == null) continue;
      final avant = devant.group(1)!;
      final debutAvant = fenetre + devant.start;
      // « ET L ILEX » : un mot outil n'est pas un prénom, même listé comme tel.
      if (estMotNeutre(avant.toLowerCase())) continue;
      // « L ILEX », « D ABORD » : l'apostrophe perdue d'une élision.
      if ((initiales == 'L' || initiales == 'D') &&
          _elisionPossible.matchAsPrefix(text, chaine.end) != null) {
        continue;
      }
      final civilite = _civility.matchAsPrefix('$avant Xx', 0) != null;
      final couvrant = nomDe[debutAvant];
      if (!civilite &&
          !_estPrenomDeCellule(avant) &&
          !(couvrant >= 0 && debutAvant + avant.length <= base[couvrant].end)) {
        continue;
      }
      final sousCivilite = civilite ||
          couvrant >= 0 &&
              _civility.matchAsPrefix(text, base[couvrant].start) != null;
      if (chaine.group(0)!.contains('\t')) continue;
      var curseur = chaine.end;
      final ajoutesAvant = ajouts.length;
      // Une initiale à point peut finir une phrase.
      if (initiales.endsWith('.') &&
          !_patronymeConfirme(text, curseur, sousCivilite)) {
        continue;
      }
      bool? capitales;
      for (var k = 0; k < 2; k++) {
        final m = _motApresInitiales.matchAsPrefix(text, curseur);
        if (m == null) break;
        final mot = m.group(2)!;
        final debut = m.end - mot.length;
        final enCapitales = mot == mot.toUpperCase();
        if (ambigue && enCapitales) break;
        // Le second mot est facultatif : même casse, filtre complet.
        if (k == 1 && enCapitales != capitales) break;
        if (!_patronymeDerriereInitiale(
            text, debut, m.end, sousCivilite && k == 0)) {
          break;
        }
        capitales = enCapitales;
        if (libre(m.start, m.end)) {
          // Un mot ordinaire sans civilité n'est qu'un indice faible : masqué
          // ici, jamais appris (ni relu dans le texte, ni au dossier).
          final cle = _foldAccents(mot.toLowerCase());
          final faible = !sousCivilite &&
              (_estMotOrdinaire(cle) ||
                  motsHomonymesDePatronymes.contains(cle));
          ajoute(m.start, m.end, faible ? 0.5 : 0.9);
          if (!faible && !repriseEcartee(mot)) appris.add(mot.toLowerCase());
        }
        final espace = _blancDansNom.matchAsPrefix(text, m.end);
        if (espace == null) break;
        curseur = espace.end;
      }
      // « SOLÈNE K. QUORVAUX » : le prénom resté lisible part avec le nom.
      final finAvant = debutAvant + avant.length;
      if (ajouts.length > ajoutesAvant &&
          !civilite &&
          libre(debutAvant, finAvant)) {
        ajoute(debutAvant, finAvant, 0.5);
      }
    }
    if (ajouts.isEmpty) return (base, appris);
    return ([...base, ...ajouts]..sort((a, b) => a.start - b.start), appris);
  }

  static final RegExp _profEnTete =
      RegExp('(?:Prof|PROF)(?![A-Za-z])\\.?(?:$_h+|\$)');

  /// Sans la règle, « Prof Lucie » se lit comme un couple prénom + nom : le
  /// titre est ôté de l'empan, pour qu'il reste lisible et que le dossier ne
  /// l'apprenne pas comme un patronyme.
  static List<DetectedEntity> _sansTitreProf(
      String text, List<DetectedEntity> entites) {
    final resultat = <DetectedEntity>[];
    for (final e in entites) {
      final titre = _profEnTete.matchAsPrefix(text, e.start);
      if (titre == null) {
        resultat.add(e);
      } else if (titre.end < e.end) {
        resultat.add(_entiteReduite(text, e, titre.end, e.end) ?? e);
      }
    }
    return resultat;
  }

  /// Patronymes qu'un dossier apprend de [entites], en minuscules. Une lettre
  /// seule (le « M » de « Mme X M. Y ») n'en est pas un à préserver.
  static Set<String> _appris(Iterable<DetectedEntity> entites) => {
        for (final e in entites)
          ...?_lisPatronymeEtabli(e.value, e.confidence)
              ?.toLowerCase()
              .split(_sepEtat)
              .where((p) => p.length > 1),
      };

  /// Réunion des deux lectures d'un texte à « Prof » : aucun caractère couvert
  /// par l'une ne reste lisible, et aucun patronyme que l'une apprend au dossier
  /// n'est perdu. Là où les empans se chevauchent, ceux du plancher restent
  /// intacts et la lecture avec la règle n'ajoute que ce qui dépasse ; l'inverse
  /// si un patronyme s'y perdait ; et, en dernier recours, chaque patronyme
  /// devient une entité d'un seul mot.
  static List<DetectedEntity> _reunitNoms(String text,
      List<DetectedEntity> plancher, List<DetectedEntity> avecRegle) {
    final tous = [
      for (final e in plancher) (e: e, plancher: true),
      for (final e in avecRegle) (e: e, plancher: false),
    ]..sort((a, b) => a.e.start - b.e.start);
    final resultat = <DetectedEntity>[];
    for (var i = 0; i < tous.length;) {
      var fin = tous[i].e.end;
      var j = i + 1;
      for (; j < tous.length && tous[j].e.start < fin; j++) {
        if (tous[j].e.end > fin) fin = tous[j].e.end;
      }
      final groupe = tous.sublist(i, j);
      i = j;
      final a = [
        for (final g in groupe)
          if (g.plancher) g.e
      ];
      final b = [
        for (final g in groupe)
          if (!g.plancher) g.e
      ];
      final attendus = _appris([...a, ...b]);
      // La lecture avec la règle suffit quand elle couvre et apprend tout.
      if (a.every((x) => b.any((y) => y.start <= x.start && x.end <= y.end)) &&
          _appris(b).containsAll(attendus)) {
        resultat.addAll(b);
        continue;
      }
      var choix = _complete(text, a, b);
      if (!_appris(choix).containsAll(attendus)) {
        choix = _complete(text, b, a);
      }
      if (!_appris(choix).containsAll(attendus)) {
        choix = _unMotParPatronyme(text, choix, attendus);
      }
      resultat.addAll(choix);
    }
    return resultat..sort((x, y) => x.start - y.start);
  }

  /// [gardes] intacts, plus les parties de [autres] qu'ils ne couvrent pas, à
  /// confiance 0.6 (un reste de nom n'établit pas de patronyme à lui seul).
  static List<DetectedEntity> _complete(
      String text, List<DetectedEntity> gardes, List<DetectedEntity> autres) {
    final resultat = [...gardes];
    for (final e in autres) {
      final couvrants = [
        for (final r in resultat)
          if (r.start < e.end && r.end > e.start) r
      ]..sort((x, y) => x.start - y.start);
      if (couvrants.isEmpty) {
        resultat.add(e);
        continue;
      }
      var curseur = e.start;
      for (final r in [...couvrants, null]) {
        final borne = r?.start ?? e.end;
        if (borne > curseur) {
          final reste = _entiteReduite(text, e, curseur, borne);
          if (reste != null) resultat.add(_aConfiance(reste, 0.6));
        }
        if (r != null && r.end > curseur) curseur = r.end;
      }
    }
    return resultat;
  }

  /// Recoupe [entites] pour que chaque patronyme d'[attendus] soit une entité
  /// d'un seul mot, apprise par le dossier.
  static List<DetectedEntity> _unMotParPatronyme(
      String text, List<DetectedEntity> entites, Set<String> attendus) {
    final manquants = attendus.difference(_appris(entites));
    final resultat = <DetectedEntity>[];
    for (final e in entites) {
      var curseur = e.start;
      for (final m
          in _capitalizedWord.allMatches(text.substring(0, e.end), e.start)) {
        if (!manquants.contains(m.group(0)!.toLowerCase())) continue;
        final avant = _entiteReduite(text, e, curseur, m.start);
        if (avant != null) resultat.add(_aConfiance(avant, 0.6));
        resultat
            .add(_aConfiance(_entiteReduite(text, e, m.start, m.end)!, 0.9));
        curseur = m.end;
      }
      if (curseur == e.start) {
        resultat.add(e);
      } else {
        final apres = _entiteReduite(text, e, curseur, e.end);
        if (apres != null) resultat.add(_aConfiance(apres, 0.6));
      }
    }
    return resultat;
  }

  static DetectedEntity _aConfiance(DetectedEntity e, double confiance) =>
      DetectedEntity(
        type: e.type,
        start: e.start,
        end: e.end,
        value: e.value,
        confidence: confiance,
        tier: e.tier,
        provenance: e.provenance,
      );

  List<DetectedEntity> _detectUneLecture(String text) {
    final lus = _detectTelQuel(text);
    if (!_mmeMalLu.hasMatch(text)) return lus;
    // P2-916 : seconde lecture où « Mrne » vaut « Mme » (même longueur, donc
    // mêmes positions). Elle n'**ajoute** que de la couverture : traiter
    // « Mrne » comme une civilité dans la seule première lecture déplaçait les
    // bornes des noms voisins et en découvrait.
    return _unit(text, lus, _detectTelQuel(text.replaceAll(_mmeMalLu, 'Mme ')));
  }

  static final RegExp _mmeMalLu = RegExp(r'(?<![\wÀ-ÿ])Mrne(?![\wÀ-ÿ])');

  /// Réunion de deux lectures de [text] : les empans de [ajouts] que [lus] ne
  /// couvre pas entièrement s'ajoutent, fondus avec ceux qu'ils touchent. Aucun
  /// caractère couvert par [lus] ne redevient visible.
  static List<DetectedEntity> _unit(
      String text, List<DetectedEntity> lus, List<DetectedEntity> ajouts) {
    // Une seule passe sur les empans triés, groupés quand ils se chevauchent.
    final tous = [
      for (final e in lus) (entite: e, ajout: false),
      for (final e in ajouts) (entite: e, ajout: true),
    ]..sort((x, y) => x.entite.start - y.entite.start);
    final resultat = <DetectedEntity>[];
    for (var i = 0; i < tous.length;) {
      final debut = tous[i].entite.start;
      var fin = tous[i].entite.end;
      var j = i + 1;
      for (; j < tous.length && tous[j].entite.start < fin; j++) {
        if (tous[j].entite.end > fin) fin = tous[j].entite.end;
      }
      final groupe = tous.sublist(i, j);
      i = j;
      final anciens = [
        for (final g in groupe)
          if (!g.ajout) g.entite
      ];
      final couvert = groupe.every((g) =>
          !g.ajout ||
          anciens
              .any((e) => e.start <= g.entite.start && e.end >= g.entite.end));
      if (couvert) {
        resultat.addAll(anciens);
        continue;
      }
      final modele = groupe.firstWhere((g) => g.ajout).entite;
      resultat.add(DetectedEntity(
        type: modele.type,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: modele.confidence,
        tier: modele.tier,
        provenance: modele.provenance,
      ));
    }
    return resultat;
  }

  List<DetectedEntity> _detectTelQuel(String text) {
    final base = _detectSansTete(text);
    final avecTete = _ajouteNomsEnTete(text, base);
    final apresIntroducteur = regleIntroducteurActive
        ? _ajouteNomsApresIntroducteur(text, avecTete)
        : avecTete;
    final apresEtiquette = regleEtiquetteActive
        ? _ajouteNomsApresEtiquette(text, apresIntroducteur)
        : apresIntroducteur;
    final apresListe = regleListeActive
        ? _ajouteNomApresListe(text, apresEtiquette)
        : apresEtiquette;
    return _ajouteNomLigneSuivante(
        text,
        _ajouteNomCoupe(
            text,
            _ajouteNomApresDeuxPrenoms(
                text, _ajoutePrenomsEnTeteDeListe(text, apresListe))));
  }

  /// Un mot à capitale qui finit sa ligne : le prénom possible.
  static final RegExp _motFinDeLigne = RegExp(
    '(?<![\\wÀ-ÿ\'’-])'
    '([$_majuscules](?:[a-zà-öø-ÿ]+|[$_majuscules]+)'
    '(?:-[$_majuscules](?:[a-zà-öø-ÿ]+|[$_majuscules]+))*)'
    '(?=$_h*\\r?\\n)',
  );

  /// Le mot qui ouvre la ligne suivante : **un seul** saut de ligne, des
  /// blancs, une particule éventuelle, un mot à capitale (composé compris).
  /// Toute lettre compte : « Nguyễn » n'est pas coupé à son accent.
  static final RegExp _motLigneSuivante = RegExp(
    r'[ \t\u00A0\u202F]*\r?\n[ \t\u00A0\u202F]*'
    r'((?:(?:de[ \t\u00A0\u202F]+(?:la[ \t\u00A0\u202F]+)?|'
    r'du[ \t\u00A0\u202F]+|des[ \t\u00A0\u202F]+|van[ \t\u00A0\u202F]+|'
    r"von[ \t\u00A0\u202F]+|d['’])?)"
    r'(\p{Lu}(?:[\p{Ll}\p{M}]+|[\p{Lu}\p{M}]+)'
    r"(?:[-'’](?:\p{Lu}?[\p{Ll}\p{M}]+|[\p{Lu}\p{M}]+))*"
    r"|[DLOM]['’]\p{Lu}(?:[\p{Ll}\p{M}]+|[\p{Lu}\p{M}]+)))"
    r'(?![\p{L}\p{M}\p{N}])',
    unicode: true,
  );

  /// Ce qui, derrière un de ces mots, en fait une étiquette et sa donnée
  /// (« Tél : 03… », « IBAN FR76… ») et non un patronyme.
  static const Set<String> _etiquettesDeDonnee = {
    'rpps', 'iban', 'nir', 'ins', 'siret', 'finess', 'bic', 'ipp', 'tel', //
    'port', 'mob', 'gsm', 'fax', 'mail', 'poste', 'bip',
  };

  static final RegExp _donneeDerriere = RegExp(
    r'\.?[ \t\u00A0\u202F]*(?::|\+|n°|\d|[A-Z]{2}\d)',
  );

  static final RegExp _debutDePhraseSeul =
      RegExp('^(?:$_debutsDePhrase)\$', caseSensitive: false);

  static final RegExp _blancsDeNom = RegExp('$_h+');

  static final RegExp _etiquetteCopie =
      RegExp('(?:Cc|CC|Cci|CCI|Bcc|BCC)$_h*:');

  /// Règle additive de P2-1261 : un prénom finit sa ligne, le patronyme ouvre
  /// la suivante (« Vu Josiane⏎Fontaine »), et partait en clair.
  ///
  /// P2-903 avait écarté cette règle : rien dans la structure ne distingue un
  /// patronyme d'une rubrique de soin. Le vocabulaire courant (décision 318),
  /// qui ne contient aucun nom de l'Insee, le permet : un mot qui n'y est pas
  /// est lu comme le patronyme. Une grande commune n'est pas écartée
  /// (« Fontaine » en est une) : le doute profite au masquage.
  ///
  /// Le prénom seul est masqué plus loin, par la façade : la règle le relit au
  /// lieu de partir des entités. Si le nom déjà lu à cette place porte autre
  /// chose qu'un prénom, le patronyme est là et rien n'est ajouté.
  ///
  /// Additive : ne retire rien, ne prolonge aucune entité.
  List<DetectedEntity> _ajouteNomLigneSuivante(
      String text, List<DetectedEntity> base) {
    if (!text.contains('\n')) return base;
    final noms = [
      for (final e in base)
        if (e.type == EntityType.nom) e
    ]..sort((a, b) => a.start - b.start);
    final ajouts = <DetectedEntity>[];
    // Les prénoms vont dans l'ordre du texte : un seul parcours des noms.
    var rang = 0;
    DetectedEntity? dernier; // le nom lu qui finit le plus loin
    for (final prenom in _motFinDeLigne.allMatches(text)) {
      final m = _motLigneSuivante.matchAsPrefix(text, prenom.end);
      if (m == null || !prenom[1]!.split('-').any(_estUnPrenom)) continue;
      // « IDE » est aussi un prénom : c'est ici le sigle. Et un rang de
      // tableau (« ;Anne⏎Bonne journée ») ne continue pas sur la ligne
      // suivante.
      if (_isExcludedAcronym(prenom[1]!) || _dansUnRang(text, prenom.start)) {
        continue;
      }
      final fin = m.end;
      final debut = fin - m[1]!.length;
      while (rang < noms.length && noms[rang].start < prenom.end) {
        if (dernier == null || noms[rang].end > dernier.end) {
          dernier = noms[rang];
        }
        rang++;
      }
      if (dernier != null &&
          dernier.end > prenom.start &&
          !_prenomsSeuls(dernier.value)) {
        continue;
      }
      if (rang < noms.length && noms[rang].start < fin) continue;
      final mot = m[2]!;
      if (dernier != null && dernier.end > debut) continue;
      // P2-1311 : « Cc : » est une étiquette d'en-tête, jamais un patronyme.
      if (_etiquetteCopie.matchAsPrefix(text, debut) != null) continue;
      // P2-1666 : « Julie⏎DDN : … », « DDN » n'est pas son patronyme.
      if (_estSigleJamaisNom(mot)) continue;
      if (!_peutOuvrirLaLigne(text, mot, fin - mot.length)) continue;
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.5,
      ));
    }
    if (ajouts.isEmpty) return base;
    return [...base, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  static bool _estUnPrenom(String mot) =>
      _isKnownFirstName(mot) || _prenomsDeReference.estPrenom(normName(mot));

  /// Hors civilité, [valeur] ne porte que des prénoms et des mots ordinaires
  /// (« Vu Jean-Marc ») : le patronyme manque encore.
  static bool _prenomsSeuls(String valeur) =>
      sansCivilite(valeur).split(_blancsDeNom).every((mot) =>
          mot.split('-').any(_estUnPrenom) ||
          // « Vu » est aussi un nom : il n'est pas dans le vocabulaire.
          mot == 'Vu' ||
          _estMotEcarte(mot) ||
          _estOrdinaire(_foldAccents(mot.toLowerCase())));

  /// [mot] peut-il être un patronyme passé à la ligne ?
  bool _peutOuvrirLaLigne(String text, String mot, int debut) {
    final fin = debut + mot.length;
    final bas = mot.toLowerCase();
    // « Aide-soignante » : tous ses morceaux sont ordinaires. Les mots du soin
    // qui sont aussi des noms (« Sommeil », « Marche ») sont des rubriques.
    final nu = _foldAccents(bas);
    // « Pensez-vous », « Dis-moi » : un verbe et son pronom.
    if (_ouvreUneAutreLigne.contains(nu) ||
        _pronomPostpose.hasMatch(nu) ||
        _rubriquesDeSoin.contains(nu) ||
        _motsDuSoinApresPrenom.contains(nu) ||
        nu.split(_separateurDeMorceaux).every(_estOrdinaire)) {
      return false;
    }
    // « ⏎Doliprane 1 g » : un médicament et sa dose.
    if (_dose.matchAsPrefix(text, fin) != null) return false;
    if (_debutDePhraseSeul.hasMatch(mot) ||
        _estStatut(mot) ||
        _moisPourTete.contains(bas) ||
        _joursPourIntroducteur.contains(_foldAccents(bas)) ||
        _estMotEcarte(mot) ||
        estMotNeutre(bas) ||
        _isExcludedAcronym(mot.toUpperCase()) ||
        _estMotDEtablissement(mot)) {
      return false;
    }
    if (_etiquettesDeDonnee.contains(nu) &&
        _donneeDerriere.matchAsPrefix(text, fin) != null) {
      return false;
    }
    final civilite = _civility.matchAsPrefix(text, debut);
    if (civilite != null && civilite.end >= fin) return false;
    return !_estOrganisme(text, debut, fin);
  }

  /// « ⏎CEDEX 8 », « ⏎Vu le 12/03 » : la suite d'une adresse ou d'un visa.
  static const Set<String> _ouvreUneAutreLigne = {
    'cedex', 'vu', 'vue', 'ras', 'ok', //
    // Étiquettes et lignes de formulaire sous une signature (sonde de #1869,
    // décision 325) : elles étaient lisibles avant P2-1261.
    'tel', 'telephone', 'portable', 'port', 'mobile', 'mob', 'gsm', 'fax', //
    'mail', 'email', 'courriel', 'ne', 'nee', 'date', 'heure', 'visa', //
    'copie', 'pj', 'ta', 'fc', 'spo', 'imc', 'evs', 'eva', 'hgt', 'valide', //
    'validee', 'present', 'presente', 'signe', 'signee', 'oncologie', //
    'cardiologie', 'neurologie', 'pneumologie', 'urologie', 'nephrologie', //
    'dermatologie', 'radiologie', 'rhumatologie', 'gynecologie', //
    'ophtalmologie', 'hematologie', 'chirurgie', 'pediatrie', 'geriatrie', //
    'psychiatrie', 'reanimation',
  };

  /// La ligne qui porte [position] est-elle un rang de tableau, avant elle ?
  static bool _dansUnRang(String text, int position) {
    for (var i = position - 1; i >= 0 && text[i] != '\n'; i--) {
      final c = text[i];
      if (c == ';' || c == '|' || c == '\t') return true;
    }
    return false;
  }

  static final RegExp _dose = RegExp(
    r'[ \t\u00A0\u202F]+\d+(?:[.,]\d+)?[ \t\u00A0\u202F]?'
    r'(?:mg|g|µg|mcg|ml|ui|cp|gel|gtt?es?)(?![\wÀ-ÿ])',
    caseSensitive: false,
  );

  static final RegExp _pronomPostpose =
      RegExp(r'-(?:je|tu|il|elle|on|nous|vous|ils|elles|moi|toi)$');

  static const Set<String> _rubriquesDeSoin = {'autonomie', 'mobilite'};

  static final RegExp _separateurDeMorceaux = RegExp("[-'’]");

  static bool _estOrdinaire(String sansAccent) =>
      vocabulaireCourant.contains(sansAccent) ||
      sansAccent.endsWith('s') &&
          vocabulaireCourant
              .contains(sansAccent.substring(0, sansAccent.length - 1));

  /// Ce qui précède un prénom en tête de liste : début de texte, de ligne ou
  /// de phrase, puce éventuelle. Ailleurs, les règles d'avant le lisent déjà.
  static final RegExp _ouvertureDeListe =
      RegExp(r'(?:^|[\n.!?])[ \t\u00A0\u202F]*(?:[-–—•*·][ \t\u00A0\u202F]*)?'
          r'(?=[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ-]*[a-zà-öø-ÿ][ \t\u00A0\u202F]*,)');

  /// Un élément de la liste.
  static final RegExp _elementDeListe = RegExp(
      r'[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ]+(?:-[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ]+)*(?![\wÀ-ÿ])');

  /// Entre deux éléments : une virgule, « et » ou « ou ».
  static final RegExp _suiteDeListe = RegExp(r'(?:[ \t\u00A0\u202F]*(,)|'
      r'[ \t\u00A0\u202F]+(?:et|ou)(?![\wÀ-ÿ]))[ \t\u00A0\u202F]*');

  /// P2-411 : « Nolwenn, Joris et Maëlle Querlin » en tête de ligne laissait
  /// « Nolwenn » en clair. Le mot capitalisé qui ouvre une phrase peut être
  /// n'importe quoi ; il n'est lu que si trois signaux se cumulent : chaque
  /// élément est un prénom (liste écrite ou fichier INSEE), séparé du suivant
  /// par une virgule, et la liste se ferme par « et » ou « ou » sur un prénom
  /// suivi d'un patronyme déjà masqué. Additive : ne retire rien.
  List<DetectedEntity> _ajoutePrenomsEnTeteDeListe(
      String text, List<DetectedEntity> base) {
    final composes = <int>{
      for (final e in base)
        if (e.type == EntityType.nom && _blancDansNom.hasMatch(e.value)) e.start
    };
    if (composes.isEmpty) return base;
    final ajouts = <DetectedEntity>[];
    for (final ouverture in _ouvertureDeListe.allMatches(text)) {
      var position = ouverture.end;
      final elements = <(int, int)>[];
      var ferme = false;
      for (var i = 0; i < 6 && !ferme; i++) {
        final mot = _elementDeListe.matchAsPrefix(text, position);
        if (mot == null || !_estPrenomDeListe(text, mot.start, mot.end)) break;
        final lien = _suiteDeListe.matchAsPrefix(text, mot.end);
        if (lien == null) break;
        elements.add((mot.start, mot.end));
        position = lien.end;
        // Seul « et » ou « ou » ferme la liste.
        ferme = lien.group(1) == null && composes.contains(position);
        if (lien.group(1) == null) break;
      }
      if (!ferme) continue;
      for (final (debut, fin) in elements) {
        if (base.any((e) => e.start < fin && e.end > debut)) continue;
        ajouts.add(DetectedEntity(
          type: EntityType.nom,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.5,
        ));
      }
    }
    if (ajouts.isEmpty) return base;
    return [...base, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  bool _estPrenomDeListe(String text, int debut, int fin) {
    final mot = text.substring(debut, fin);
    final plie = _foldAccents(mot.toLowerCase());
    return _estPrenomDeCellule(mot) &&
        !PrenomInseeDetector.exclus.contains(plie) &&
        !_motsDUsage.contains(plie) &&
        !_fetesPourListe.contains(plie) &&
        _motDeNomApresIntroducteur(text, debut, fin);
  }

  static final RegExp _lettreOuChiffre = RegExp(r'[\wÀ-ÿ]');

  /// Deux prénoms sans trait d'union, puis un mot à majuscule de la même
  /// casse, sur la même ligne et dans la même cellule. Le mot est lu en avance :
  /// les trois mots suivants peuvent aussi former un tel trio.
  static final RegExp _apresDeuxPrenoms = RegExp(
    '(?<![\\wÀ-ÿ\'’-])([$_majuscules][A-Za-zÀ-ÖØ-öø-ÿĀ-ſḀ-ỿ\'’-]+)'
    '(?=[ \\u00A0\\u202F]+([$_majuscules][A-Za-zÀ-ÖØ-öø-ÿĀ-ſḀ-ỿ\'’-]+)'
    '([ \\u00A0\\u202F]+(?:$_particules){0,3})'
    '([$_majuscules][A-Za-zÀ-ÖØ-öø-ÿĀ-ſḀ-ỿ\'’-]*[A-Za-zÀ-ÖØ-öø-ÿĀ-ſḀ-ỿ])'
    r"(?![\wÀ-ÿ'’-]))",
  );

  /// Prénoms qui sont aussi des patronymes très portés : « Jean Martin
  /// Cuisine » est alors un prénom, un nom et un mot, et rien ne le distingue de
  /// trois mots d'un nom. La règle n'y lit le mot suivant que s'il est en
  /// capitales dans une mention qui ne l'est pas. Sans accent.
  static const Set<String> _prenomsPatronymes = {
    'martin', 'bernard', 'thomas', 'robert', 'richard', 'laurent', 'simon', //
    'michel', 'david', 'bertrand', 'vincent', 'andre', 'francois', 'nicolas', //
    'henry', 'mathieu', 'robin', 'clement', 'denis', 'roger', 'lucas', //
    'guillaume', 'julien', 'colin', 'arnaud', 'benoit', 'olivier', 'remy', //
    'gerard', 'etienne',
  };

  /// Services, fonctions et rubriques qui suivent un nom sans en faire partie.
  static final RegExp _service = RegExp(
    r'(?:logie|iatrie|urgie|therapie|scopie|graphie)$|^(?:urgences|accueil|'
    r'direction|comptabilite|administration|secretariat|pharmacie|maternite|'
    r'reanimation|rhumato|neuro|cardio|psy|ssr|usld|ehpad|service|unite|pole|'
    r'bureau|chambre|salle|batiment|etage|rue|avenue|boulevard|chemin|allee|'
    r'impasse|place|route|residence|lotissement|matin|soir|demain|hier|bilan|'
    r'consultation|admission|sortie|entree|transmissions|planning|conge|garde|ep|epse|epouse|nee|veuve|vve|dit)$',
  );

  /// « Jean Paul Quorvaux », « Brigitte Thomas Salmon » (P2-1000) : sans trait
  /// d'union ni civilité, les deux prénoms étaient lus comme « prénom + nom » et
  /// le patronyme restait lisible. Additive : il faut que les deux premiers mots
  /// soient des prénoms connus et déjà masqués ensemble.
  List<DetectedEntity> _ajouteNomApresDeuxPrenoms(
      String text, List<DetectedEntity> base) {
    final ajouts = <DetectedEntity>[];
    final appris = <String>{};
    // Positions couvertes et fins des noms, remplies une fois : le coût reste
    // linéaire. `debutDe[f]` : début le plus à gauche d'un nom finissant en f.
    final pris = Uint8List(text.length);
    final debutDe = <int, int>{};
    for (final e in base) {
      pris.fillRange(e.start, e.end, 1);
      if (e.type != EntityType.nom) continue;
      final connu = debutDe[e.end];
      if (connu == null || e.start < connu) debutDe[e.end] = e.start;
    }
    bool libre(int debut, int fin) {
      for (var p = debut; p < fin; p++) {
        if (pris[p] != 0) return false;
      }
      return true;
    }

    void ajoute(int debut, int fin) {
      pris.fillRange(debut, fin, 1);
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.9,
      ));
    }

    for (final m in _apresDeuxPrenoms.allMatches(text)) {
      final premier = m.group(1)!;
      final second = m.group(2)!;
      if (!_looksLikeKnownFirstName(premier) ||
          !_looksLikeKnownFirstName(second)) {
        continue;
      }
      // La fin du second prénom, puis celle du patronyme : la lecture en avance
      // ne les consomme pas.
      final debutSecond = text.indexOf(second, m.end);
      final finSecond = debutSecond + second.length;
      final debutLu = debutDe[finSecond];
      if (debutLu == null || debutLu > m.start) {
        continue;
      }
      final debut = finSecond + m.group(3)!.length;
      final mot = m.group(4)!;
      final fin = debut + mot.length;
      final enCapitales = second == second.toUpperCase();
      final cle = _foldAccents(mot.toLowerCase());
      // « Jean Paul QUORVAUX » : les capitales désignent le patronyme.
      final patronymeEnCapitales = !enCapitales && mot == mot.toUpperCase();
      if (!patronymeEnCapitales &&
              _prenomsPatronymes.contains(_foldAccents(second.toLowerCase())) ||
          enCapitales && mot != mot.toUpperCase() ||
          !_motDeNomApresIntroducteur(text, debut, fin) ||
          _service.hasMatch(cle) ||
          _finDeNomCommun.hasMatch(cle) ||
          RegExp('^(?:$_debutsDePhrase)\$', caseSensitive: false)
              .hasMatch(mot)) {
        continue;
      }
      // La particule part avec le nom.
      final debutNom =
          finSecond + m.group(3)!.length - m.group(3)!.trimLeft().length;
      if (!libre(debutNom, fin)) continue;
      ajoute(debutNom, fin);
      if (!repriseEcartee(mot)) appris.add(mot);
    }
    // Les autres mentions du patronyme dans le même texte.
    if (appris.isNotEmpty) {
      for (final m in _capitalizedWord.allMatches(text)) {
        final entier =
            m.start == 0 || !_lettreOuChiffre.hasMatch(text[m.start - 1]);
        if (entier && appris.contains(m.group(0)) && libre(m.start, m.end)) {
          ajoute(m.start, m.end);
        }
      }
    }
    if (ajouts.isEmpty) return base;
    return [...base, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  /// Fin de ligne derrière un nom coupé au trait d'union (« Aubert-⏎Lamy »),
  /// puis la suite. Le trait d'union peut être dans le nom ou juste derrière.
  static final RegExp _suiteApresTrait = RegExp(
    '-?$_h*\\r?\\n$_h*(?!(?:$_debutsDePhrase)(?![\\wÀ-ÿ]))'
    '([$_majuscules](?:[a-zà-öø-ÿ]+|[$_majuscules]+)'
    "(?:[-'’](?:[$_majuscules]?[a-zà-öø-ÿ]+|[$_majuscules]+))*)"
    '(?![\\wÀ-ÿ])',
  );

  /// Règle additive de P2-903 : la seconde moitié d'un nom coupé **au trait
  /// d'union** par une fin de ligne (« Jeanne Aubert-⏎Lamy »). La coupure dit
  /// elle-même que le nom continue ; un mot qui ouvre une phrase est écarté.
  ///
  /// La coupure **entre le prénom et le patronyme** (« suivi par Camille⏎
  /// Durand ») n'est pas traitée : rien dans la structure ne distingue le
  /// patronyme d'une rubrique de soin. Mesuré : la règle large masquait 40
  /// rubriques sur 40 (« Humeur stable »), la règle étroite (suivi d'une
  /// ponctuation ou d'un mot de liaison) 100 lignes sur 100 (« Sommeil et
  /// appétit »).
  ///
  /// Le patronyme reçoit sa propre entité : aucune entité existante ne change,
  /// rien n'est découvert.
  List<DetectedEntity> _ajouteNomCoupe(String text, List<DetectedEntity> base) {
    if (!text.contains('\n')) return base;
    final ajouts = <DetectedEntity>[];
    final couverts = [
      for (final e in base)
        if (e.type == EntityType.nom) e
    ]..sort((a, b) => a.start - b.start);
    // Plus grande fin parmi les noms commencés avant chaque rang.
    final finMax = <int>[];
    for (final e in couverts) {
      finMax.add(finMax.isEmpty || e.end > finMax.last ? e.end : finMax.last);
    }
    bool pris(int debut, int fin) {
      var bas = 0, haut = couverts.length;
      while (bas < haut) {
        final milieu = (bas + haut) >> 1;
        if (couverts[milieu].start < fin) {
          bas = milieu + 1;
        } else {
          haut = milieu;
        }
      }
      return bas > 0 && finMax[bas - 1] > debut;
    }

    final vus = <int>{};
    for (final nom in couverts) {
      if (nom.end == 0 || !vus.add(nom.end)) continue;
      if (text[nom.end - 1] != '-' && !text.startsWith('-', nom.end)) continue;
      final m = _suiteApresTrait.matchAsPrefix(text, nom.end) as RegExpMatch?;
      if (m == null) continue;
      final mot = m.group(1)!;
      final fin = m.end;
      final debut = fin - mot.length;
      if (pris(debut, fin)) continue;
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: mot,
        confidence: 0.5,
      ));
    }
    if (ajouts.isEmpty) return base;
    return [...base, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  /// Interrupteur de la règle de P2-575, **réservé aux tests** (même usage que
  /// [regleIntroducteurActive]). Toujours allumé en production.
  static bool get regleListeActive => Interrupteurs.regleListe;
  static set regleListeActive(bool v) => Interrupteurs.regleListe = v;

  /// Mots jamais lus comme dernier nom d'une liste : fêtes du calendrier et
  /// mots de raison sociale. Mesuré
  /// par la garde de couverture de P2-575 : « ENTRE NOËL ET PÂQUES » (adresse
  /// en capitales) voyait son adresse raccourcie quand la vue en casse de titre
  /// lisait « Pâques » comme un nom ; quatre documents du témoin « commune
  /// suivie, capitales » masquaient moins qu'avant.
  static const Set<String> _fetesPourListe = {
    'paques', 'noel', 'toussaint', 'pentecote', 'ascension', 'assomption', //
    'epiphanie', 'chandeleur', 'carnaval', 'ramadan', 'hanouka', //
    // Raison sociale (« FABRE et Associés », « Durand et Fils ») : un mot de
    // structure, pas un nom (témoin de `patronymes_enumeration_test.dart`).
    'associe', 'associes', 'associee', 'associees', 'fils', 'freres', 'cie', //
    'compagnie', 'consorts', 'partenaires', 'filles', //
  };

  /// Blancs, « et » ou « ou », blancs : le lien d'une liste de noms.
  static final RegExp _lienDeListe =
      RegExp(r'[ \t\u00A0\u202F]+(?:et|ou)[ \t\u00A0\u202F]+');

  /// Règle additive de P2-575 : le mot capitalisé après « et » ou « ou » qui
  /// suit un nom déjà masqué est le dernier nom d'une liste et est masqué.
  ///
  /// Pourquoi : « avec Mme Brisemotte et Ferrandou » laissait « Ferrandou » en
  /// clair sur `main` (le contexte de personne ne couvrait que le premier nom
  /// de la liste). Le signal est la structure, pas le mot : un nom suit un nom.
  /// On exige un nom DÉJÀ masqué juste avant le lien, pour ne pas lire en nom
  /// tout mot capitalisé qui suit « et » (« la prise en charge et Lundi »).
  ///
  /// Additive : ne retire rien, n'ajoute que des empans que [base] ne touche
  /// pas. Mêmes mots écartés que [_ajouteNomsApresIntroducteur] (jours, mois,
  /// sigles, communes, civilités, types d'établissement, organismes, mots
  /// neutres). Une liste « A, B et C » se lit de proche en proche : l'ajout est
  /// lui-même un nom masqué, donc « A et B et C » est couvert en entier.
  List<DetectedEntity> _ajouteNomApresListe(
      String text, List<DetectedEntity> base) {
    final noms = [
      for (final e in base)
        if (e.type == EntityType.nom) e
    ]..sort((a, b) => a.end - b.end);
    if (noms.isEmpty) return base;
    final ajouts = <DetectedEntity>[];
    final vus = <int>{};
    final file = [...noms];
    for (var i = 0; i < file.length; i++) {
      final nom = file[i];
      if (!vus.add(nom.end)) continue;
      final lien = _lienDeListe.matchAsPrefix(text, nom.end);
      if (lien == null) continue;
      final mot = _motSuivantCapitalise.matchAsPrefix(
          text, lien.end - 1); // le motif commence par un blanc
      if (mot == null) continue;
      final debut = mot.end - mot.group(1)!.length;
      if (debut != lien.end) continue;
      if (!_motDeNomApresIntroducteur(text, debut, mot.end) ||
          _fetesPourListe.contains(_foldAccents(mot.group(1)!.toLowerCase()))) {
        continue;
      }
      var fin = mot.end;
      for (var k = 0; k < 2; k++) {
        final suite = _motSuivantCapitalise.matchAsPrefix(text, fin);
        if (suite == null) break;
        final m2 = suite.group(1)!;
        final d = suite.end - m2.length;
        if (!_motDeNomApresIntroducteur(text, d, suite.end) ||
            base.any((e) => e.start < suite.end && e.end > d)) {
          break;
        }
        fin = suite.end;
      }
      if (base.any((e) => e.start < fin && e.end > debut) ||
          ajouts.any((e) => e.start < fin && e.end > debut)) {
        continue;
      }
      final ajout = DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.5,
      );
      ajouts.add(ajout);
      file.add(ajout);
    }
    if (ajouts.isEmpty) return base;
    return [...base, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  /// Interrupteur de la règle de P2-545, **réservé aux tests** : il permet de
  /// rejouer `main` (règle éteinte) et la tête (règle allumée) dans le même
  /// processus pour vérifier l'additivité du résultat final. Toujours allumé en
  /// production.
  static bool get regleIntroducteurActive => Interrupteurs.regleIntroducteur;
  static set regleIntroducteurActive(bool v) =>
      Interrupteurs.regleIntroducteur = v;

  /// Interrupteur de la règle de P2-568, **réservé aux tests** (même usage que
  /// [regleIntroducteurActive]). Toujours allumé en production.
  static bool get regleEtiquetteActive => Interrupteurs.regleEtiquette;
  static set regleEtiquetteActive(bool v) => Interrupteurs.regleEtiquette = v;

  /// Introducteurs après lesquels un mot capitalisé seul est lu comme un nom
  /// (« Elle est venue avec Ferrandou », « Le groupe est parti, puis
  /// Ferrandou »). Un mot de plus que la liste, et il faut le mesurer (P2-543).
  static final RegExp _apresIntroducteur = RegExp(
    r'(?<![\wÀ-ÿ])(?:[Aa]vec|[Pp]uis|[Ee]nsuite|[Aa]ussi|[Ee]nfin)'
    r'[ \t\u00A0\u202F]+'
    r"([A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ]+(?:[-'’][A-ZÀ-ÖØ-Þa-zà-öø-ÿ]+)*)"
    r'(?![\wÀ-ÿ])',
  );

  /// Règle additive de P2-545 (décision 114) : un mot capitalisé après « avec »
  /// ou un mot du récit est masqué comme nom, quel que soit son sens courant.
  ///
  /// Pourquoi : rien ne distingue « avec Tendresse » de « avec Ferrandou » (même
  /// gabarit, même casse) ; sans cette règle, 79/80 noms isolés restaient en
  /// clair (P2-543). Principe 0 : une fuite de nom est pire qu'un sur-masquage ;
  /// le sur-masquage des mots courants est accepté et écrit dans `LIMITES.md`.
  ///
  /// Additive : ne retire rien, n'ajoute que les empans qu'aucune entité de
  /// [base] ne touche. Écartés : jours et mois, mots des listes d'exclusion,
  /// mots neutres, sigles, types d'établissement, grandes communes, particules.
  List<DetectedEntity> _ajouteNomsApresIntroducteur(
      String text, List<DetectedEntity> base) {
    final ajouts = <DetectedEntity>[];
    for (final m in _apresIntroducteur.allMatches(text)) {
      // Le groupe 1 finit le motif (la fin est une assertion) : m.end.
      final debut = m.end - m.group(1)!.length;
      if (!_motDeNomApresIntroducteur(text, debut, m.end)) continue;
      // Un nom a souvent deux mots (« avec Zorglub Quenelle ») : sans la
      // prolongation, le second restait en clair (leçon de P2-344 → P2-352).
      // Au plus deux mots de plus, capitalisés, séparés par un seul blanc.
      var fin = m.end;
      for (var k = 0; k < 2; k++) {
        final suite = _motSuivantCapitalise.matchAsPrefix(text, fin);
        if (suite == null) break;
        final mot = suite.group(1)!;
        final d = suite.end - mot.length;
        if (!_motDeNomApresIntroducteur(text, d, suite.end) ||
            base.any((e) => e.start < suite.end && e.end > d)) {
          break;
        }
        fin = suite.end;
      }
      if (base.any((e) => e.start < fin && e.end > debut)) continue;
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.5,
      ));
    }
    if (ajouts.isEmpty) return base;
    return [...base, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  /// Étiquette d'une personne suivie de sa valeur (P2-568) : « nom »,
  /// « prénom », « patient(e) », « résident(e) », avec ou sans accent, puis des
  /// deux-points ou un blanc, puis un mot de lettres (3 au moins).
  static final RegExp _apresEtiquette = RegExp(
    r'(?<![\p{L}\p{N}_])(?:nom|pr[ée]nom|patient|patiente|r[ée]sident|'
    r'r[ée]sidente)'
    r'(?:[ \t\u00A0\u202F]*:[ \t\u00A0\u202F]*|[ \t\u00A0\u202F]+)'
    r"(\p{L}[\p{L}'’\-]{2,})(?![\p{L}\p{N}_])",
    caseSensitive: false,
    unicode: true,
  );

  /// Mots (sans accent, en minuscules) qui, derrière une de ces étiquettes, ne
  /// sont pas un nom : autre étiquette d'un en-tête de formulaire (« nom prénom
  /// date de naissance »), état ou qualificatif courant d'une personne suivie
  /// (« patient agité », « résident anxieux »). Liste FERMÉE, sans nom propre :
  /// y ajouter un mot revient à parier qu'aucune personne ne le porte comme
  /// nom, et en cas de doute on masque (principe 0).
  static const Set<String> _motsApresEtiquetteEcartes = {
    'nom', 'prenom', 'prenoms', 'patient', 'patiente', 'resident', 'residente',
    'date', 'naissance', 'adresse', 'age', 'sexe', 'telephone', 'tel', //
    'agite', 'agitee', 'anxieux', 'anxieuse', 'calme', 'stable', 'confus',
    'confuse', 'fatigue', 'fatiguee', 'suivi', 'suivie', 'admis', 'admise',
    'connu', 'connue', 'sorti', 'sortie', 'present', 'presente', 'mineur',
    'mineure', 'majeur', 'majeure', 'oriente', 'orientee', 'agee',
    'autonome', 'dependant', 'dependante', 'ancien', 'ancienne', 'nouveau',
    'nouvelle', 'meme', 'seul', 'seule', 'unique', 'principal', 'principale',
    'concerne', 'concernee', 'identifie', 'identifiee', 'inconnu', 'inconnue',
    'anonyme', 'fictif', 'fictive', 'complet', 'complete', 'usuel', 'usuelle',
    'oui', 'non', 'neant', 'nul', 'vide', 'sans', 'masque', 'masquee', //
    // Auxiliaires et participes courants (« le patient sera… », « venu… »).
    'sera', 'serait', 'seront', 'serons', 'aura', 'aurait', 'auront', 'fut',
    'soit', 'venu', 'venue', 'parti', 'partie', 'entre', 'entree', 'revenu',
    'depuis', 'hier', 'demain', 'avant', 'apres', 'pendant', 'toujours',
    'encore', 'deja', 'puis', 'ensuite', 'aussi', 'tres', 'trop', 'plus',
    'moins', 'bien', 'mal', 'ici', 'la', 'donc', 'alors', 'comme', 'mais',
    'lors', 'vers', 'chez', 'selon', 'jusqu', 'dont', 'ou', 'si',
    'revenue', 'devenu', 'reste', 'restee', 'arrive', 'arrivee', 'passe',
    'passee', 'vu', 'vue', 'pris', 'prise', 'mis', 'mise', 'ne', 'nee',
  };

  /// Règle additive de P2-568 : le mot qui suit « nom », « prénom », « patient »
  /// ou « résident » dans un texte SANS CASSE est masqué comme nom.
  ///
  /// Pourquoi : sans majuscule, rien ne distingue « patient marcelin » de
  /// « patient agité » ; sur `main`, 80 / 80 de ces noms restaient en clair en
  /// minuscules et 55 / 80 en capitales (mesure #946). Une fuite de nom est
  /// pire qu'un sur-masquage (principe 0). La règle n'agit que sur un texte
  /// sans casse ordinaire (en casse ordinaire, la majuscule fait le travail des
  /// autres règles). Additive : n'ajoute que les empans qu'aucune entité de
  /// [base] ne touche. Écartés : mots outils, verbes conjugués, jours et mois,
  /// états et étiquettes de [_motsApresEtiquetteEcartes], mots écartés,
  /// sigles, types d'établissement, grandes communes. Ne lit que la forme,
  /// jamais n'imprime la valeur.
  List<DetectedEntity> _ajouteNomsApresEtiquette(
      String text, List<DetectedEntity> base) {
    final casse = casseDuTexte(text);
    if (casse == CasseTexte.ordinaire) return base;
    final ajouts = <DetectedEntity>[];
    for (final m in _apresEtiquette.allMatches(text)) {
      final mot = m.group(1)!;
      // En casse de phrase, un mot qui porte une majuscule derrière l'étiquette
      // (« Nom : Aspirine », « Prénom : TEST ») est une valeur écrite comme
      // telle : les règles d'étiquette de `main` en jugent (tests `intact`).
      if (casse == CasseTexte.minuscules && mot != mot.toLowerCase()) continue;
      // « Nom d'usage », « nom l'épouse » : l'élision ouvre une qualification.
      if (RegExp(r"^[dlsnmtj][’']", caseSensitive: false).hasMatch(mot)) {
        continue;
      }
      final fin = m.end;
      final debut = fin - mot.length;
      final bas = mot.toLowerCase();
      final cle = _foldAccents(bas);
      if (_motsApresEtiquetteEcartes.contains(cle) ||
          estVerbeConjugue(bas) ||
          _estStatut(bas) ||
          !_motDeNomApresIntroducteur(text, debut, fin)) {
        continue;
      }
      if (base.any((e) => e.start < fin && e.end > debut)) continue;
      if (ajouts.any((e) => e.start < fin && e.end > debut)) continue;
      // Un nom a souvent deux mots (« patient marcelin ferrandou ») : sans la
      // prolongation, le second restait en clair (leçon de P2-344 → P2-352,
      // sonde de voisinage de P2-568). Un mot de plus, mêmes écarts.
      var finNom = fin;
      final suite = _motApresEtiquetteSuivant.matchAsPrefix(text, fin);
      if (suite != null) {
        final mot2 = suite.group(1)!;
        final d2 = suite.end - mot2.length;
        final bas2 = mot2.toLowerCase();
        final ok2 = !(casse == CasseTexte.minuscules &&
                mot2 != mot2.toLowerCase()) &&
            !RegExp(r"^[dlsnmtj][’']", caseSensitive: false).hasMatch(mot2) &&
            !_motsApresEtiquetteEcartes.contains(_foldAccents(bas2)) &&
            !estVerbeConjugue(bas2) &&
            !_estStatut(bas2) &&
            _motDeNomApresIntroducteur(text, d2, suite.end) &&
            !base.any((e) => e.start < suite.end && e.end > d2);
        if (ok2) finNom = suite.end;
      }
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: finNom,
        value: text.substring(debut, finNom),
        confidence: 0.5,
      ));
    }
    if (ajouts.isEmpty) return base;
    return [...base, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  static final RegExp _motApresEtiquetteSuivant = RegExp(
    r"[ \t\u00A0\u202F]+(\p{L}[\p{L}'’\-]{2,})(?![\p{L}\p{N}_])",
    unicode: true,
  );

  static final RegExp _motSuivantCapitalise = RegExp(
    r'[ \t\u00A0\u202F]([A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ]+(?:[-\x27’][A-ZÀ-ÖØ-Þa-zà-öø-ÿ]+)*)'
    r'(?![\wÀ-ÿ])',
  );

  /// Le mot de [text] entre [debut] et [fin] peut-il être masqué comme nom par
  /// [_ajouteNomsApresIntroducteur] ? Faux pour les mots écartés listés là-bas.
  bool _motDeNomApresIntroducteur(String text, int debut, int fin) {
    final mot = text.substring(debut, fin);
    final bas = mot.toLowerCase();
    if (_particulesDeTete.contains(bas) ||
        _moisPourTete.contains(bas) ||
        _joursPourIntroducteur.contains(_foldAccents(bas))) {
      return false;
    }
    if (_estMotEcarte(mot) ||
        estMotNeutre(bas) ||
        _isExcludedAcronym(mot.toUpperCase()) ||
        _estMotDEtablissement(mot) ||
        communesGrandes.contains(_cleCommune(mot))) {
      return false;
    }
    // Une civilité ou un titre (« avec Mgr Ferrandou ») reste en clair comme
    // sur `main` : le nom qui suit est masqué par la règle des civilités.
    final civ = _civility.matchAsPrefix(text, debut);
    if (civ != null && civ.end >= fin) return false;
    // Un organisme nommé (« avec France Travail ») ne désigne pas une
    // personne (P2-229) : la liste fermée l'emporte.
    return !_estOrganisme(text, debut, fin);
  }

  static const Set<String> _joursPourIntroducteur = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
  };

  static const Set<String> _particulesDeTete = {
    'de', 'du', 'des', 'le', 'la', 'les', 'van', 'von', 'der', 'den', 'el', //
    'al', 'da', 'das', 'do', 'dos', 'di', 'del', 'della', 'ben', 'bin', //
    'bint', 'ibn', 'ter', 'ten', 'zu', 'af', //
  };

  static const List<String> _moisPourTete = [
    'janvier', 'février', 'fevrier', 'mars', 'avril', 'mai', 'juin', //
    'juillet', 'août', 'aout', 'septembre', 'octobre', 'novembre', //
    'décembre', 'decembre', //
  ];

  static final RegExp _teteAvantDate = RegExp(
    '(?:^|\\n)$_h*((?:$_unite)(?:$_h+(?:$_unite)){0,2})$_h*[-–—:;,|/]$_h*'
    r'(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}-\d{2}-\d{2}|'
    '\\d{1,2}(?:er)?$_h+(?:'
    '${_moisPourTete.map((m) => "[${m[0].toUpperCase()}${m[0]}]${m.substring(1)}").join("|")}'
    ')$_h+\\d{4})',
  );

  /// Même forme en MINUSCULES (P2-561) : « dupont marie - 12/03/1950 ». Un à
  /// trois mots, particules comprises. Le séparateur « : » est exclu : en
  /// minuscules, « date de sortie : 12/03/2026 » est un libellé, pas un nom
  /// (garde sur « : » de la fiche). Mêmes filtres de mots que la forme en
  /// casse de titre, appliqués à chaque mot.
  static const String _motMinuscule = r"[a-zà-öø-ÿœ][\wÀ-ÿœŒ'’-]*";
  static final RegExp _teteMinusculesAvantDate = RegExp(
    '(?:^|\\n)$_h*((?:$_motMinuscule)(?:$_h+(?:$_motMinuscule)){0,2})$_h*'
    '[-–—;,|/]$_h*'
    r'(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}-\d{2}-\d{2}|'
    '\\d{1,2}(?:er)?$_h+(?:'
    '${_moisPourTete.map((m) => "[${m[0].toUpperCase()}${m[0]}]${m.substring(1)}").join("|")}'
    ')$_h+\\d{4})',
  );

  List<DetectedEntity> _ajouteNomsEnTete(
      String text, List<DetectedEntity> base) {
    final ajouts = <DetectedEntity>[];
    final retires = <DetectedEntity>{};
    for (final m in [
      ..._teteAvantDate.allMatches(text),
      ..._teteMinusculesAvantDate.allMatches(text),
    ]) {
      final nom = m.group(1)!;
      final debut = m.end - (m.end - m.start) + m.group(0)!.indexOf(nom);
      final fin = debut + nom.length;
      final mots = nom.split(RegExp(r'[ \t\u00A0\u202F]+'));
      final noyau = [
        for (final w in mots)
          if (!_particulesDeTete.contains(w.toLowerCase()))
            w.replaceFirst(RegExp(r"^[DdLl]['’]"), ''),
      ];
      if (noyau.isEmpty) continue;
      // P2-1381 : « RPPS : 1-00-00-00-00-08 », dont les trois premiers groupes
      // ont la forme d'une date, faisait du sigle un nom. Seul « RPPS » seul
      // est écarté : à côté d'un autre mot, particule comprise (« Ben RPPS »),
      // l'ensemble garde sa lecture.
      // P2-1666 : de même « DDN : 28/08/1972 », où « DDN » passait pour le nom
      // suivi de sa date de naissance.
      if (mots.every(_estSigleJamaisNom)) continue;
      // P2-1881 : « 06-39-98-12-34 » commence comme une date. Seule une
      // étiquette de téléphone devant le numéro entier est écartée.
      if (mots.every((w) => _etiquettesDeNumero.contains(w.toLowerCase())) &&
          _numeroASeparateurs.matchAsPrefix(
                  text, text.indexOf(_unChiffre, debut + nom.length)) !=
              null) {
        continue;
      }
      // Un nom ne contient pas de chiffre : « Compte FR58… , 11.12.2026 » est
      // un identifiant suivi d'une date, pas un nom (sans cette garde, l'IBAN
      // était lu « nom » : 49 documents du corpus « identifiant suivi »).
      if (RegExp(r'\d').hasMatch(nom)) continue;
      if (noyau.any((w) =>
          _estMotEcarte(w) ||
          estMotNeutre(w.toLowerCase()) ||
          _isExcludedAcronym(w.toUpperCase()) ||
          _estMotDEtablissement(w) ||
          communesGrandes.contains(_cleCommune(w)))) {
        continue;
      }
      // Forme en minuscules (P2-561) : au moins un mot est un prénom connu.
      // En minuscules, rien d'autre ne distingue « dupont marie » de « date de
      // sortie » ; les libellés de P2-559 en minuscules restent en clair
      // (mesure dans la PR). Un nom sans prénom connu garde la lecture de main.
      if (m.pattern == _teteMinusculesAvantDate &&
          !noyau.any(_looksLikeKnownFirstName)) {
        continue;
      }
      final touches = [
        for (final e in base)
          if (e.start < fin && e.end > debut) e,
      ];
      var d = debut, f = fin, conf = 0.5;
      if (touches.isNotEmpty) {
        // P2-561 : un nom de trois mots que la lecture de base coupe (« Jean
        // Malorvin » + « Tarvenic ») est prolongé jusqu'à la fin de la ligne
        // de tête, jamais raccourci : seulement si tout ce que la tête touche
        // est déjà un NOM, et l'empan remplace alors ceux de la base.
        if (touches.any((e) => e.type != EntityType.nom)) continue;
        if (touches.every((e) => e.start <= debut && e.end >= fin)) continue;
        for (final e in touches) {
          if (e.start < d) d = e.start;
          if (e.end > f) f = e.end;
          if (e.confidence > conf) conf = e.confidence;
        }
        retires.addAll(touches);
      }
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: d,
        end: f,
        value: text.substring(d, f),
        confidence: conf,
      ));
    }
    if (ajouts.isEmpty) return base;
    return [
      for (final e in base)
        if (!retires.contains(e)) e,
      ...ajouts,
    ]..sort((a, b) => a.start - b.start);
  }

  static const Set<String> _etiquettesDeNumero = {
    'tél', 'tel', 'port', 'portable', 'mob', 'mobile', 'gsm', 'fax', //
  };

  static final RegExp _unChiffre = RegExp(r'\d');

  /// Vrai numéro français : dix chiffres en cinq paires, le même séparateur
  /// partout. Une date de naissance suivie d'un âge, d'une autre date ou d'une
  /// heure (« 05/03/1933 88 ans ») n'en est pas un : le mot devant reste masqué.
  static final RegExp _numeroASeparateurs =
      RegExp(r'0[1-9]([./-])\d{2}\1\d{2}\1\d{2}\1\d{2}(?!\d)');

  /// Sigles de formulaire qui, seuls devant une date, ne sont pas un nom.
  static bool _estSigleJamaisNom(String mot) =>
      const {'RPPS', 'DDN'}.contains(mot.toUpperCase());

  List<DetectedEntity> _detectSansTete(String text) {
    try {
      final etats = etatsDePatronymes(knownSurnames);
      if (!etats.compose && !_uneParticuleCapitales.hasMatch(text)) {
        return _patronymeDerriereLibelle(
            text, _prolongeParticulesCapitales(text, _detectLecture(text)));
      }
      final principale = _relecteur(etats.tete)._detectLecture(text);
      final avant = Interrupteurs.regleParticule;
      List<DetectedEntity> plancher;
      // Les voisins relisent les noms avec la règle : leurs empans ne valent pas
      // pour la lecture sans règle.
      _debutsVoisins = null;
      _finsMaxVoisins = null;
      _empansVoisinsTexte = null;
      try {
        Interrupteurs.regleParticule = false;
        plancher = _relecteur(etats.plancher)._detectLecture(text);
      } finally {
        Interrupteurs.regleParticule = avant;
      }
      return _patronymeDerriereLibelle(
          text,
          _prolongeParticulesCapitales(
              text, _unionAdditive(text, plancher, principale)));
    } finally {
      _videCachesDeLecture();
    }
  }

  /// Dernier mot en capitales d'une entité (lettres, apostrophe et trait
  /// d'union), pour [_prolongeParticulesCapitales].
  static final RegExp _dernierMotEnCapitales =
      RegExp(r"(?<![\wÀ-ÿ'’-])([A-ZÀ-ÖØ-Þ][A-ZÀ-ÖØ-Þ'’-]*)$");

  static final RegExp _chaineDeParticulesFinale =
      RegExp("(?<![\\wÀ-ÿ'’-])(?:(?:${_particulesCapitales.join('|')})$_h+)*"
          "(?:${_particulesCapitales.join('|')})\$");

  /// Début d'une adresse électronique à partir du mot qui suivrait la
  /// particule (« BERG.A@exemple.fr ») : le mot est alors un début de partie
  /// locale, pas un patronyme. Reprise de #868 : prolonger fusionnait le nom
  /// dans l'entité EMAIL et la civilité passait en clair.
  static final RegExp _debutDAdresseElectronique =
      RegExp(r"^[\wÀ-ÿ.+%'’-]*@[\wÀ-ÿ-]");

  /// Étiquettes de formulaire et mots d'usage que la prolongation de P2-489
  /// n'absorbe pas derrière une particule (« M. Paul VAN DER NIR … », « Dr Paul
  /// DE LA NEE ») : sans accent, en minuscules. Refuser n'enlève rien à `main`.
  static const Set<String> _motsNonAbsorbesParProlongation = {
    'nir', 'nee', 'ne', 'prenom', 'prenoms', 'nom', 'date', 'tel', 'mail',
    'email', 'conge', 'conges', 'institut', 'sexe', 'age', 'groupe', //
  };

  /// P2-528 (décision 103, réserve de #868) : étiquettes, mots d'usage et
  /// sigles que la prolongation absorbait derrière « Mme Anne VAN DER » ou
  /// « Dr Paul DE LA » (« PORTABLE », « SEANCE », « CMU »…) et dont la
  /// disparition ôtait son libellé à la donnée voisine. Vérifiés absents des
  /// trois fichiers INSEE du dépôt (patronymes, prénoms avec effectifs, liste
  /// des prénoms) par `mot_apres_particule_reserves_test.dart` ; `DOMICILE`,
  /// `PRISE`, `MAISON`, `CRECHE`, `PAIX`, `ROSA`, `MOTTE`, `COSTA`,
  /// `FONTAINE`, `ROCHE` et `BERG` en sont (patronymes) : ils restent absorbés
  /// comme avant. Refuser d'absorber n'enlève rien à `main` : l'entité est
  /// alors celle de la lecture sans prolongation.
  ///
  /// 1re reprise de #901 : la règle est additive sur le résultat final (voir
  /// `Ecluse._detecter`, `sansRegle528`) : derrière trois particules, ce que
  /// main masquait reste masqué.
  static const Set<String> _motsRetiresP2528 = {
    'portable', 'code', 'profession', 'secu', 'fax', 'mobile', 'absence', //
    'seance', 'releve', 'cmu', 'aah', //
  };

  /// Marge de texte lue de part et d'autre de l'empan prolongé, dans la limite
  /// de la ligne : borne le coût d'une prolongation sur un texte sans saut de
  /// ligne.
  static const int _margeDesVoisins = 160;

  /// 2e reprise de #868 (règle additive par construction, décision 94) : vrai
  /// si une entité d'un AUTRE détecteur (adresse électronique, y compris sous
  /// ses formes masquées « (at) » « [AT] » « (arobase) », téléphone, adresse,
  /// date de naissance, identifiant, établissement) recouvre ou touche l'empan
  /// `[debut, fin)` que la prolongation voudrait couvrir.
  ///
  /// Pourquoi : `resolveOverlaps` départage les chevauchements par la longueur.
  /// Un nom allongé jusqu'à « BERG » recouvrait l'entité EMAIL qui commence à
  /// « BERG.A(at)exemple.fr », les deux fusionnaient et la civilité repassait en
  /// clair. Dès qu'un voisin touche l'empan, la prolongation est abandonnée : le
  /// détecteur rend alors exactement ce que rend `main`. Les détecteurs sont
  /// ceux de l'adresse électronique elle-même, pas une liste de formes écrites
  /// ici : toute forme que `EmailDetector` accepte est vue. Ne lit que des
  /// positions ; n'imprime rien.
  static bool _prolongationTouche(String text, int debut, int fin) {
    if (Interrupteurs.lectureDesVoisins) return false;
    var a = debut - _margeDesVoisins;
    if (a < 0) a = 0;
    var b = fin + _margeDesVoisins;
    if (b > text.length) b = text.length;
    final saut = text.lastIndexOf('\n', debut > 0 ? debut - 1 : 0);
    if (saut >= a) a = saut + 1;
    final suivant = text.indexOf('\n', fin);
    if (suivant != -1 && suivant < b) b = suivant;
    if (a >= b) return false;
    final fenetre = text.substring(a, b);
    Interrupteurs.lectureDesVoisins = true;
    try {
      for (final detecteur in const <EntityDetector>[
        EmailDetector(),
        TelephoneDetector(),
        AdresseDetector(),
        DateNaissanceDetector(),
        IdentifiantDetector(),
        EtablissementDetector(),
      ]) {
        for (final o in detecteur.detect(fenetre)) {
          if (a + o.start <= fin && a + o.end > debut) return true;
        }
      }
    } finally {
      Interrupteurs.lectureDesVoisins = false;
    }
    return false;
  }

  static final RegExp _motEnCapitalesSuivant =
      RegExp("^$_h+([A-ZÀ-ÖØ-Þ][A-ZÀ-ÖØ-Þ'’-]*)(?![\\wÀ-ÿ'’-])");

  /// P2-489 : un nom dont le dernier mot est une particule en capitales (« Anne
  /// VAN DER », « Anne DE LA ») est prolongé jusqu'au patronyme qui la suit
  /// (« Anne VAN DER BERG »). Derrière une civilité ou un libellé, la lecture
  /// s'arrêtait à deux mots et laissait le patronyme en clair (« Mme Anne VAN
  /// DER BERG » → `[NOM_1] BERG`). Règle **additive** : elle ne fait qu'allonger
  /// un empan, jamais le raccourcir ni en supprimer ; elle n'allonge pas si le
  /// mot suivant n'est pas un patronyme possible ([_motCapitalesPatronyme]) ou
  /// si l'empan allongé en recouvre un autre. Ne franchit jamais un saut de
  /// ligne ([_h] : blancs horizontaux). Ne lit que la forme, n'imprime rien.
  static List<DetectedEntity> _prolongeParticulesCapitales(
      String text, List<DetectedEntity> entites) {
    if (!Interrupteurs.regleParticule ||
        Interrupteurs.lectureDesVoisins ||
        prolongationEteinte() ||
        entites.isEmpty) {
      return entites;
    }
    var change = false;
    final resultat = <DetectedEntity>[];
    for (final e in entites) {
      final dernier = _dernierMotEnCapitales.firstMatch(e.value);
      if (dernier == null ||
          !_particulesCapitales.contains(dernier.group(1)) ||
          e.end > text.length) {
        resultat.add(e);
        continue;
      }
      // Début de la chaîne de particules qui termine l'entité : une commune
      // (« LE PUY EN VELAY », « LA ROCHE SUR YON ») n'est pas un nom.
      final chaine = _chaineDeParticulesFinale.firstMatch(e.value);
      if (chaine != null &&
          _commenceParUneCommune(text, e.start + chaine.start)) {
        resultat.add(e);
        continue;
      }
      var fin = e.end;
      var derniereParticule = dernier.group(1)!;
      int? finPatronyme;
      for (var n = 0; n < 3; n++) {
        final m = _motEnCapitalesSuivant.firstMatch(text.substring(fin));
        if (m == null) break;
        final mot = m.group(1)!;
        final avantMot = fin;
        final debutMot = fin + m.start + (m.group(0)!.length - mot.length);
        fin += m.end;
        if (_debutDAdresseElectronique.hasMatch(text.substring(debutMot))) {
          break;
        }
        if (_particulesCapitales.contains(mot)) {
          derniereParticule = mot;
          continue;
        }
        final bas = _foldAccents(mot.toLowerCase());
        final retireP2528 = _motsRetiresP2528.contains(bas);
        if (retireP2528) signaleRegle528(avantMot, fin);
        if (!_motsNonAbsorbesParProlongation.contains(bas) &&
            !(retireP2528 && !regle528Eteinte()) &&
            !_etiquettesDeFormulaire.contains(bas) &&
            !_motsDUsageApresParticule.contains(bas) &&
            _motCapitalesPatronyme(mot,
                tolereHomonyme: _particuleOuvreHomonyme(derniereParticule))) {
          finPatronyme = fin;
        }
        break;
      }
      if (finPatronyme == null ||
          entites.any((o) =>
              !identical(o, e) && o.start < finPatronyme! && e.start < o.end) ||
          _prolongationTouche(text, e.start, finPatronyme)) {
        resultat.add(e);
        continue;
      }
      change = true;
      resultat.add(DetectedEntity(
        type: e.type,
        start: e.start,
        end: finPatronyme,
        value: text.substring(e.start, finPatronyme),
        confidence: e.confidence,
        tier: e.tier,
        provenance: e.provenance,
      ));
    }
    if (change) signaleProlongation();
    return change ? resultat : entites;
  }

  /// P2-1249 : blancs, puis civilité facultative, derrière un libellé qui
  /// annonce une personne (liste fermée). Seul endroit où la règle lit : en
  /// prose, rien ne dit où finit un nom.
  static final RegExp _libelleDePersonne = RegExp(
      '(?<![\\p{L}\\p{N}_])(?:'
      '(?:(?:salarié|employé|agent|intéressé|patient|résident|référent)e?'
      '|collaborat(?:eur|rice)|stagiaire|bénéficiaire|déclarante?)'
      '(?:$_h+concernée?)?$_h*:'
      '|(?:signalée?|rédigée?|validée?|vu)$_h+par$_h*:?'
      '|(?:visa|signature(?:$_h+(?:salariée?|employeur))?)$_h*:'
      ')$_h*(?:(?:M\\.|Mme|Mlle)$_h+)?',
      caseSensitive: false,
      unicode: true);

  /// P2-1274 : ce qui suit souvent « Prénom Nom » sans être un second nom
  /// (médicament, logiciel, étiquette). Liste fermée de mots absents des trois
  /// fichiers de l'Insee : « absent de l'Insee » ne suffit pas, un nom rare
  /// l'est aussi. « Adr » et « Mél » y étaient déjà.
  static const Set<String> _horsInseeApresNom = {
    'adr', 'mel', 'matr', 'gsm', 'ddn', 'affectation', //
    'urgent', 'cordialement', 'accueil', 'cardiologie', //
    'efferalgan', 'kardegic', 'lovenox', 'tercian', 'loxapac', 'seresta', //
    'xanax', 'forlax', 'skenan', 'risperdal', 'lasilix', //
    'octime', 'chorus', 'netsoins', 'teams', 'outlook', 'doctolib', //
    'pronote', //
  };

  /// Mot écrit avec sa capitale, ou tout en capitales.
  static const String _motCapital =
      r"(?:\p{Lu}\p{Ll}+(?:[-'’]\p{Lu}?\p{Ll}+)*|\p{Lu}{2,}(?:[-'’]\p{Lu}+)*)";

  /// Le nom s'arrête là : ni mot collé, ni adresse électronique, ni autre mot
  /// à capitale derrière un seul blanc (« … Kervadec Mail », « … Des RH »).
  static const String _finDeNomDeLibelle =
      r'(?![\p{L}\p{N}_@\x27’-])(?!\.[\p{L}\p{N}])'
      r'(?![ \u00A0\u202F][\p{Lu}\p{N}])';

  /// « Prénom [particule] Patronyme [Second] ».
  static final RegExp _prenomPuisPatronyme = RegExp(
      '($_motCapital)$_h+'
      '((?:(?:de$_h+la|de|du|des|le|la|van|von|mac|DE$_h+LA|DE|DU|DES|LE|LA|'
      "VAN|VON|MAC|Des|De|Le|La|Van|Von|Mac)$_h+|d['’])?)"
      '($_motCapital)(?:$_h($_motCapital))?$_finDeNomDeLibelle',
      unicode: true);

  /// Plus strict que [_finDeNomDeLibelle] : un second nom n'est pris que
  /// devant une ponctuation, une fin de ligne ou une colonne.
  static final RegExp _finDeSecondNom =
      RegExp(r'$|[.,;)(|\]\r\n]|[ \t\u00A0]{2}|[ \t]+[—–-][ \t]');

  /// « MAC PATRONYME Prénom » : la particule en capitales restait dehors.
  static final RegExp _particulePuisNomPuisPrenom = RegExp(
      '((?:MAC|MC|AÏT|BEN|DE|DU|LE|LA|VAN|VON)$_h+)'
      "(\\p{Lu}{3,}(?:[-'’]\\p{Lu}+)*)$_h+($_motCapital)$_finDeNomDeLibelle",
      unicode: true);

  /// « NOM Prénom » sans particule (P2-1269) : le patronyme en capitales
  /// suffit à dire l'ordre, même si le prénom est absent des listes.
  static final RegExp _nomPuisPrenomRare = RegExp(
      "(\\p{Lu}{3,}(?:[-'’]\\p{Lu}+)*)$_h+"
      "(\\p{Lu}\\p{Ll}+(?:[-'’]\\p{Lu}?\\p{Ll}+)*)$_finDeNomDeLibelle",
      unicode: true);

  /// Sigles qui ouvrent un intitulé de stage (« Stagiaire : CAPA
  /// Horticulture »), pas un patronyme.
  static const Set<String> _siglesDeFormation = {
    'AFPA', 'BAFA', 'BAFD', 'BEPA', 'CAPA', 'CERFA', 'DEUST', 'LEGTA', //
    'SEGPA', 'UNIFAF',
  };

  /// « Stagiaire : CUISINE Collective », « Agent : LUNDI Matin » : un intitulé
  /// ou un moment, pas « NOM Prénom » (sonde de #1870). Ces lignes étaient
  /// lisibles avant P2-1269.
  static bool _intituleOuMoment(String premier, String second) {
    final a = _foldAccents(premier.toLowerCase());
    final b = _foldAccents(second.toLowerCase());
    return _ouvreUnIntitule.contains(a) ||
        RegExp(r'(?:erie|tion|iture|isme|logie|ment)$').hasMatch(a) ||
        estMotCourant(b) ||
        RegExp(r'(?:ive|if|ique|elle|iel|ielle|agere|ale|aux|euse|able|ible)$')
                .hasMatch(b) &&
            !_estPrenomDeLibelle(second);
  }

  static const Set<String> _ouvreUnIntitule = {
    'cuisine', 'vente', 'horticulture', 'soudure', 'couture', 'coiffure', //
    'electricite', 'commerce', 'accueil', 'entretien', 'secretariat', //
    'compta', 'comptabilite', 'logistique', 'mecanique', 'peinture', //
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout', //
    'septembre', 'octobre', 'novembre', 'decembre', 'matin', 'midi', 'soir', //
    'nuit', 'neant', 'refus', 'rappel', 'urgent', 'absent', 'absente', //
    'aucun', 'aucune', 'merci', 'voir', 'idem', 'inconnu', 'inconnue', //
  };

  /// Le mot qui suit un sigle ou un nom d'enseigne est souvent le lieu
  /// (« LIDL Morteau ») : une commune n'est pas prise pour un prénom rare.
  static final Set<String> _communesDuReferentiel = {
    for (final liste in communesParDepartement.values) ...liste.split('\n'),
  };

  /// « PATRONYME, Prénom » en tête de ligne, derrière un deux-points ou un
  /// tiret long.
  static final RegExp _nomVirgulePrenom = RegExp(
      '(?:^|[:—–])$_h*'
      '(?<nom>(?:(?:LE|LA|DE|DU|DES|VAN|VON|MAC)$_h+){0,2}$_motCapital)'
      '$_h*,$_h*(?<prenom>$_motCapital)'
      r'(?![\p{L}\p{N}_@])(?!\.[\p{L}\p{N}])'
      '(?=$_h*(?:[.,;)|(\\]]|[\\r\\n]|\$)|[ \\t\\u00A0]{2})',
      multiLine: true,
      unicode: true);

  /// Un mot d'une partie à une affaire : civilité, puis mots à capitale.
  static const String _partie =
      '(?:(?:M\\.|Mme|Mlle)$_h+)?$_motCapital(?:$_h+$_motCapital){0,3}';

  /// P2-1267 : « X c/ Y » (toute ligne) et « X / Y » (derrière « Affaire » ou
  /// « Dossier » seulement : « Nord / Sud » n'oppose personne). Derrière
  /// « Dossier », il faut en plus une civilité ou un prénom d'un côté
  /// (« Dossier : Santé / Travail » est un classement).
  static final RegExp _contre = RegExp(
      // Jamais au milieu d'un mot composé : repartir de chaque segment de
      // « Aa-Aa-Aa… » coûtait un temps quadratique. « d’Artigues » reste lu.
      '(?<![\\p{L}\\p{N}_]|\\p{L}-|\\p{L}\\p{L}[\'’])'
      '(?<a>$_partie)$_h+[cC]/$_h*(?<b>$_partie)'
      r'(?![\p{L}\p{N}_@])', unicode: true);
  static final RegExp _affaireBarre = RegExp(
      '(?<libelle>[Aa]ffaire|AFFAIRE|[Dd]ossier|DOSSIER)$_h*:$_h*'
      '(?<a>$_partie)$_h+/$_h+(?<b>$_partie)'
      r'(?![\p{L}\p{N}_@])',
      unicode: true);

  /// Ce qui est partie à une affaire sans être une personne.
  static const Set<String> _partiesSansPersonne = {
    'affaire', 'dossier', 'jugement', 'arret', 'appel', 'recours', 'plainte',
    'ministere', 'prefet', 'prefecture', 'procureur', 'etat', 'commune',
    'departement', 'region', 'syndicat', 'caisse', 'societe', 'sci', 'sarl',
    'consorts', 'epoux', 'maitre', 'conseil', 'tribunal', 'cour',
    'coproprietaires', 'heritiers', 'banque', 'credit', 'mutuelle', 'office',
    'compagnie', 'association', 'fondation', 'groupe', 'assurance',
    'assurances', 'courrier', 'decision', 'arrete', 'employeur', //
    'garde', 'dommages', 'divorce', 'pension', 'succession', 'tutelle', //
    // Sonde de #1874 (décision 326) : aucun de ces mots n'est aux fichiers de
    // l'Insee. « Mars », « Toux » ou « Partage » y sont : ils restent masqués.
    'lutte', 'prevention', 'isolement', 'collyre', 'pommade', 'garage', //
    'riverains', 'loyers', 'indemnites', 'licenciement', 'malfacons', //
    'servitude', 'penale', 'civile', 'penal', 'maif', 'macif', 'ratp', //
    'sncf', 'axa', 'oniam', 'gmf', 'mma', 'matmut', 'intime', 'intimee', //
    'defendeur', 'demandeur', 'adversaire', 'appelant', 'appelante', //
    'requerant', 'requerante', 'prevenu', 'avenue', 'dr', 'me', //
    'reference', 'avocate', 'patientele', 'carrosserie', 'voisinage', //
    'construction', 'responsabilite', 'chute', 'chutes', 'fugue', //
    'canicule', 'grippe', 'vaccin', 'vaccination', 'covid', 'traitement', //
    'antalgique', 'antibiotique', 'protection', 'impayes', 'charges', //
    'expulsion', 'filiation', 'contentieux', 'consommation', //
    'surendettement', 'prudhommes', 'urssaf', 'cpam', 'caf', 'mdph', //
    'ehpad', 'residence', 'copropriete', 'syndic', 'douleur', 'nausees', //
    'constipation', 'escarres', 'infection', 'risque', 'risques', //
    'dopage', 'harcelement', 'discrimination', 'violence', 'violences', //
    'agression', 'vols', 'incendie', 'degats', 'eaux', 'sinistre', //
    'accident', //
  };

  static bool _designeUnePersonne(String partie) {
    final mots = partie.split(RegExp(r'[ \t\u00A0\u202F]+'));
    return const {'M.', 'Mme', 'Mlle'}.contains(mots.first) ||
        (mots.length > 1 && _estPrenomDeLibelle(mots.first));
  }

  /// Les mots de [partie] qui peuvent nommer une personne : la plus longue
  /// suite du côté qui touche le séparateur ([aGauche] : les derniers mots).
  static (int, int)? _nomDePartie(String partie, {required bool aGauche}) {
    final mots = RegExp(_motCapital, unicode: true).allMatches(partie).toList();
    // « Société Générale » : la partie entière est une raison sociale.
    if (mots.any((m) =>
        const {'Société', 'SOCIÉTÉ', 'SCI', 'SARL'}.contains(m.group(0)))) {
      return null;
    }
    final ordre = aGauche ? mots.reversed : mots;
    (int, int)? portee;
    for (final mot in ordre) {
      final valeur = mot.group(0)!;
      if (const {'Mme', 'Mlle'}.contains(valeur) ||
          _partiesSansPersonne.contains(_foldAccents(valeur.toLowerCase())) ||
          !(_estPrenomDeLibelle(valeur) ||
              _patronymePossibleDeLibelle(valeur))) {
        break;
      }
      portee = portee == null
          ? (mot.start, mot.end)
          : (aGauche ? (mot.start, portee.$2) : (portee.$1, mot.end));
    }
    if (portee == null) return null;
    final nom = partie.substring(portee.$1, portee.$2);
    return communesGrandes.contains(_cleCommune(nom)) ? null : portee;
  }

  /// Intertitres d'un plan lettré (« A. Faits », « V. Discussion »).
  static const Set<String> _intertitres = {
    'accueil', 'analyse', 'annexe', 'annexes', 'article', 'attente',
    'autonomie', 'bilan', 'conclusion', 'conclusions',
    'contexte', 'demandes',
    'depens', 'discussion', 'dispositif', 'evaluation', 'faits', 'fond',
    'frais', 'introduction', 'jurisprudence', 'matin', 'motifs', 'moyens',
    'neant', 'objectifs', 'oui', 'pieces', 'presentation', 'pretentions',
    'procedure',
    'projet', 'rappel', 'recevabilite', 'repas', 'sante', 'signature', 'soir',
    'synthese', 'titre', 'toilette', 'total', 'travail', //
  };

  /// P2-1267 : « L. Patronyme » seul sur sa ligne (signature d'avocat), avec
  /// ou sans « De : ». La ligne entière est l'indice.
  static final RegExp _signatureInitiale = RegExp(
      '^$_h*(?:(?:De|DE)$_h*:$_h*)?'
      '(?<nom>[A-Z]\\.$_h*(?<patronyme>$_motCapital))$_h*(?=\\r?\$)',
      multiLine: true,
      unicode: true);

  /// P2-1400 : la même signature suivie du métier (« J. Patronyme, MKDE »),
  /// avec ou sans tiret devant. Le métier, pris dans une liste fermée, est ce
  /// qui distingue un signataire d'un germe (« E. Coli, sensible »).
  static final RegExp _signatureInitialeMetier = RegExp(
      '^$_h*(?:[—–-]$_h*)?'
      '(?<nom>[A-ZÀ-Þ]\\.$_h*(?<patronyme>$_motCapital))'
      '(?:$_h*[,—–]$_h*|$_h+(?:-$_h+)?)'
      '(?:MKDE|IDEC|IDEL|IDE|AS|ASH|ASG|AES|AMP|AVS|ASV|IPA|MK|'
      '[Ii]nfirmi(?:er|ère)(?:$_h+coordina(?:teur|trice))?|'
      '[Kk]inésithérapeute|[Ee]rgothérapeute|[Oo]rthophoniste|[Pp]sychologue|'
      '[Pp]sychomotricien(?:ne)?|[Dd]iététicien(?:ne)?|[Aa]ide[- ]soignante?|'
      '[Mm]édecin(?:$_h+coordonnateur)?|[Ss]ecrétaire(?:$_h+médicale?)?|'
      '[Éé]ducat(?:eur|rice)(?:$_h+spécialisée?)?|'
      '[Aa]ssistante?$_h+sociale?|[Cc]adre(?:$_h+de$_h+santé)?)'
      '$_h*\\.?$_h*(?=\\r?\$)',
      multiLine: true,
      unicode: true);

  /// « S. Aureus », « E. Coli » : une espèce, jamais un signataire (P2-1400).
  static const Set<String> _especesDeGermes = {
    'aeruginosa', 'albicans', 'aureus', 'baumannii', 'cloacae', 'coli',
    'difficile', 'epidermidis', 'faecalis', 'faecium', 'influenzae',
    'mirabilis', 'oxytoca', 'pneumoniae', 'pylori', 'pyogenes',
    // Sigles que les autres listes n'ont pas, relevés par le test.
    'cada', 'duerp', 'ecbu', //
  };

  /// P2-1400 : « Appelant : J. Patronyme ». L'étiquette désigne une personne.
  static final RegExp _appelantInitiale = RegExp(
      '(?<![\\p{L}\\p{M}])(?:Appelante?|APPELANTE?|Rédigée?$_h+par)$_h*:$_h*'
      '(?<nom>[A-ZÀ-Þ]\\.$_h*(?<patronyme>$_motCapital))',
      unicode: true);

  /// P2-1320 : deux signataires « X. Patronyme » ou plus sur une même ligne,
  /// séparés par un tiret entouré de blancs, « / », « , » ou « ; ». La ligne ne
  /// porte rien d'autre qu'eux et un libellé de signature facultatif.
  static const String _initialeEtNom =
      '[A-ZÀ-Þ]\\.(?:-?[A-ZÀ-Þ]\\.)?$_h*$_motCapital';

  static final RegExp _ligneDeSignataires = RegExp(
      '^$_h*(?:(?:Signatures?|SIGNATURES?|Signé|De|DE)$_h*:$_h*)?'
      '(?<liste>$_initialeEtNom'
      '(?:(?:$_h+[—–-]$_h+|$_h*[/,;—–]$_h*)$_initialeEtNom)+)'
      '$_h*(?=\\r?\$)',
      multiLine: true,
      unicode: true);

  /// Des initiales dans l'ordre de l'alphabet (« A. … B. … ») : une
  /// énumération, pas des signataires (sonde de #1929).
  static bool _lettresQuiSeSuivent(String liste) {
    final lettres = [
      for (final m in _unSignataire.allMatches(liste)) m.group(0)!.codeUnitAt(0)
    ];
    for (var i = 1; i < lettres.length; i++) {
      if (lettres[i] != lettres[i - 1] + 1) return false;
    }
    return lettres.length > 1;
  }

  static final RegExp _unSignataire = RegExp(
      '[A-ZÀ-Þ]\\.(?:-?[A-ZÀ-Þ]\\.)?$_h*(?<patronyme>$_motCapital)',
      unicode: true);

  /// Vrai si [mot] peut finir un nom derrière un libellé : ni mot ordinaire,
  /// ni rubrique, ni sigle, ni établissement.
  static bool _patronymePossibleDeLibelle(String mot) {
    final bas = _foldAccents(mot.toLowerCase());
    final capitales = mot == mot.toUpperCase();
    if (capitales && (mot.length < 4 || !_voyelle.hasMatch(bas))) return false;
    return !vocabulaireCourant.contains(bas) &&
        !MetierPatronymeDetector.motsNonPatronymes.contains(bas) &&
        !_etiquettesDeFormulaire.contains(bas) &&
        !_motsNonAbsorbesParProlongation.contains(bas) &&
        !_motsDUsageApresParticule.contains(bas) &&
        !_siglesApresParticule.contains(bas) &&
        !_siglesDeStructure.contains(mot.toUpperCase()) &&
        !_siglesOrganismes.contains(mot.toUpperCase()) &&
        !_isExcludedAcronym(mot.toUpperCase()) &&
        !_estMotDEtablissement(mot) &&
        !estMotNeutre(mot.toLowerCase());
  }

  static final RegExp _voyelle = RegExp('[aeiouy]');

  static bool _estPrenomDeLibelle(String mot) =>
      !vocabulaireCourant.contains(_foldAccents(mot.toLowerCase())) &&
      (_looksLikeKnownFirstName(mot) ||
          _prenomsDeReference.estPrenom(normName(mot)));

  /// P2-1249 : le patronyme qui accompagne un prénom, là où la structure dit
  /// qu'il s'agit d'une personne (libellé, ou « NOM, Prénom »). Additive : la
  /// façade relit sans elle et garde tout ce qui était masqué. Un second nom
  /// reste une entité à part, pour que le dossier apprenne toujours le premier.
  static List<DetectedEntity> _patronymeDerriereLibelle(
      String text, List<DetectedEntity> entites) {
    if (Interrupteurs.lectureDesVoisins || prolongationEteinte()) {
      return entites;
    }
    final ajouts = <(int, int)>[];
    for (final libelle in _libelleDePersonne.allMatches(text)) {
      final m = _particulePuisNomPuisPrenom.matchAsPrefix(text, libelle.end);
      if (m != null &&
          _patronymePossibleDeLibelle(m.group(2)!) &&
          _estPrenomDeLibelle(m.group(3)!)) {
        ajouts.add((m.start, m.end));
        continue;
      }
      final r = _nomPuisPrenomRare.matchAsPrefix(text, libelle.end);
      if (r != null &&
          _patronymePossibleDeLibelle(r.group(1)!) &&
          !_siglesDeFormation.contains(r.group(1)!) &&
          !_intituleOuMoment(r.group(1)!, r.group(2)!) &&
          _patronymePossibleDeLibelle(r.group(2)!) &&
          !_communesDuReferentiel.contains(_cleCommune(r.group(2)!))) {
        ajouts.add((r.start, r.end));
        continue;
      }
      final p = _prenomPuisPatronyme.matchAsPrefix(text, libelle.end);
      if (p == null || !_estPrenomDeLibelle(p.group(1)!)) continue;
      final particule = p.group(2)!;
      final premier = p.group(3)!;
      final second = p.group(4);
      // Un seul blanc sépare les deux patronymes (voir le motif).
      final finDuPremier = second == null ? p.end : p.end - second.length - 1;
      if (particule.isEmpty && second == null) continue;
      if (!_patronymePossibleDeLibelle(premier)) continue;
      ajouts.add((p.start, finDuPremier));
      if (second != null &&
          _patronymePossibleDeLibelle(second) &&
          !_horsInseeApresNom.contains(_foldAccents(second.toLowerCase())) &&
          _finDeSecondNom.matchAsPrefix(text, p.end) != null &&
          !communesGrandes.contains(_cleCommune(second))) {
        ajouts.add((p.end - second.length, p.end));
      }
    }
    for (final m in [
      ..._contre.allMatches(text),
      ..._affaireBarre.allMatches(text),
    ]) {
      final a = m.namedGroup('a')!;
      final b = m.namedGroup('b')!;
      if (m.groupNames.contains('libelle') &&
          m.namedGroup('libelle')!.toLowerCase() == 'dossier' &&
          !_designeUnePersonne(a) &&
          !_designeUnePersonne(b)) {
        continue;
      }
      final debutA = m.start + m.group(0)!.indexOf(a);
      final debutB = m.end - b.length;
      final gauche = _nomDePartie(a, aGauche: true);
      if (gauche != null) {
        ajouts.add((debutA + gauche.$1, debutA + gauche.$2));
      }
      // Derrière « M. » ou « Mme », la civilité désigne déjà la personne.
      final droite = _nomDePartie(b, aGauche: false);
      if (droite != null) {
        ajouts.add((debutB + droite.$1, debutB + droite.$2));
      }
    }
    bool signataire(String patronyme) =>
        _patronymePossibleDeLibelle(patronyme) &&
        !_intertitres.contains(_foldAccents(patronyme.toLowerCase())) &&
        !patronyme.startsWith('Ci-') &&
        !communesGrandes.contains(_cleCommune(patronyme));
    for (final m in _signatureInitiale.allMatches(text)) {
      if (!signataire(m.namedGroup('patronyme')!)) continue;
      final nom = m.namedGroup('nom')!;
      final debut = m.start + m.group(0)!.indexOf(nom);
      ajouts.add((debut, debut + nom.length));
    }
    for (final m in [
      ..._signatureInitialeMetier.allMatches(text),
      ..._appelantInitiale.allMatches(text),
    ]) {
      final patronyme = m.namedGroup('patronyme')!;
      if (!signataire(patronyme) ||
          _especesDeGermes.contains(_foldAccents(patronyme.toLowerCase()))) {
        continue;
      }
      final nom = m.namedGroup('nom')!;
      final debut = m.start + m.group(0)!.indexOf(nom);
      ajouts.add((debut, debut + nom.length));
    }
    for (final ligne in _ligneDeSignataires.allMatches(text)) {
      final liste = ligne.namedGroup('liste')!;
      // « A. Lundi, B. Mardi » énumère. Un libellé de signature lève le doute.
      if (!ligne.group(0)!.contains(':') && _lettresQuiSeSuivent(liste)) {
        continue;
      }
      final base = ligne.start + ligne.group(0)!.indexOf(liste);
      for (final m in _unSignataire.allMatches(liste)) {
        if (!signataire(m.namedGroup('patronyme')!)) continue;
        ajouts.add((base + m.start, base + m.end));
      }
    }
    for (final m in _nomVirgulePrenom.allMatches(text)) {
      final nom = m.namedGroup('nom')!;
      final prenom = m.namedGroup('prenom')!;
      final dernier = nom.split(RegExp(r'\s+')).last;
      if (!_estPrenomDeLibelle(prenom) ||
          !_patronymePossibleDeLibelle(dernier)) {
        continue;
      }
      final debutNom = m.start + m.group(0)!.indexOf(nom);
      final debutLigne = text.lastIndexOf('\n', debutNom) + 1;
      final sousLibelle = _libelleDePersonne
          .allMatches(text.substring(debutLigne, debutNom))
          .any((l) => l.end == debutNom - debutLigne);
      // Sans libellé, il faut une particule en capitales (« LA X, Paul ») :
      // « MERCI, Julie » et « URGENT, Julie » restent lisibles.
      if (!sousLibelle &&
          (nom == dernier ||
              nom != nom.toUpperCase() ||
              !_motCapitalesPatronyme(dernier) ||
              communesGrandes.contains(_cleCommune(nom)))) {
        continue;
      }
      ajouts.add((debutNom, debutNom + nom.length));
      final finPrenom = m.start + m.group(0)!.length;
      ajouts.add((finPrenom - prenom.length, finPrenom));
    }
    if (ajouts.isEmpty) return entites;
    final resultat = [...entites];
    var change = false;
    for (var (debut, fin) in ajouts) {
      if (resultat.any((e) => e.start <= debut && e.end >= fin)) continue;
      final touches = [
        for (final e in resultat)
          if (e.start < fin && e.end > debut) e,
      ];
      if (touches.any((e) => e.type != EntityType.nom)) continue;
      for (final e in touches) {
        if (e.start < debut) debut = e.start;
        if (e.end > fin) fin = e.end;
        resultat.remove(e);
      }
      change = true;
      resultat.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.6,
      ));
    }
    if (!change) return entites;
    signaleProlongation();
    return resultat..sort((a, b) => a.start - b.start);
  }

  /// Union de [plancher] (sortie de `main`) et [ajouts] (sortie avec la règle),
  /// en O((n + m) log n). Un empan de la règle contenu dans un empan du plancher
  /// est écarté. Un empan de la règle retenu **remplace** les parties du
  /// plancher qu'il recouvre : un empan du plancher qui le dépasse n'est pas
  /// fusionné avec lui (deux personnes voisines ne forment jamais une seule
  /// entité) mais réduit à ce qui dépasse, de sorte que chaque caractère masqué
  /// par le plancher le reste. Seuls des empans qui se chevauchent (un
  /// caractère commun au moins) interagissent : deux empans contigus ou séparés
  /// d'un blanc restent deux entités.
  static List<DetectedEntity> _unionAdditive(
    String text,
    List<DetectedEntity> plancher,
    List<DetectedEntity> ajouts,
  ) {
    final p = [...plancher]..sort((a, b) => a.start - b.start);
    // Fin maximale des empans du plancher jusqu'à l'indice i (arrêt du balayage
    // arrière sans supposer les empans disjoints).
    final finMax = List<int>.filled(p.length, 0);
    for (var i = 0; i < p.length; i++) {
      finMax[i] = i == 0
          ? p[i].end
          : (p[i].end > finMax[i - 1] ? p[i].end : finMax[i - 1]);
    }
    // Premier indice dont l'empan commence à [pos] ou après.
    int premierDebutApres(int pos) {
      var lo = 0;
      var hi = p.length;
      while (lo < hi) {
        final mid = (lo + hi) >> 1;
        if (p[mid].start < pos) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }
      return lo;
    }

    bool contenuDansPlancher(DetectedEntity t) {
      for (var i = premierDebutApres(t.end) - 1; i >= 0; i--) {
        if (finMax[i] <= t.start) break;
        if (p[i].start <= t.start && t.end <= p[i].end) return true;
      }
      return false;
    }

    final retenus = <DetectedEntity>[];
    var finRetenus = 0;
    final tries = [...ajouts]..sort((a, b) => a.start - b.start);
    for (final t in tries) {
      if (contenuDansPlancher(t)) continue;
      if (t.start >= finRetenus) {
        retenus.add(t);
        finRetenus = t.end;
      } else if (t.end > finRetenus) {
        // Deux empans de la règle qui se chevauchent : le second est réduit à ce
        // qui dépasse (jamais fusionné).
        final reste = _entiteReduite(text, t, finRetenus, t.end);
        if (reste != null) {
          retenus.add(reste);
          finRetenus = t.end;
        }
      }
    }

    final res = [...retenus];
    var k = 0; // premier retenu qui finit après le début de l'empan courant
    for (final e in p) {
      while (k < retenus.length && retenus[k].end <= e.start) {
        k++;
      }
      var curseur = e.start;
      var touche = false;
      for (var j = k; j < retenus.length && retenus[j].start < e.end; j++) {
        touche = true;
        final r = retenus[j];
        if (r.start > curseur) {
          final reste = _entiteReduite(text, e, curseur, r.start);
          if (reste != null) res.add(reste);
        }
        if (r.end > curseur) curseur = r.end;
      }
      if (!touche) {
        res.add(e);
      } else if (curseur < e.end) {
        final reste = _entiteReduite(text, e, curseur, e.end);
        if (reste != null) res.add(reste);
      }
    }
    return res..sort((a, b) => a.start - b.start);
  }

  /// [e] réduite à `[debut, fin)` (blancs de bord retirés), ou `null` si rien
  /// de lisible ne reste (aucune lettre ni chiffre).
  static DetectedEntity? _entiteReduite(
    String text,
    DetectedEntity e,
    int debut,
    int fin,
  ) {
    while (debut < fin && text.codeUnitAt(debut) <= 0x20) {
      debut++;
    }
    while (fin > debut && text.codeUnitAt(fin - 1) <= 0x20) {
      fin--;
    }
    final v = text.substring(debut, fin);
    if (!RegExp(r'[\wÀ-ÿ]').hasMatch(v)) return null;
    return DetectedEntity(
      type: e.type,
      start: debut,
      end: fin,
      value: v,
      confidence: e.confidence,
      tier: e.tier,
      provenance: e.provenance,
    );
  }

  List<DetectedEntity> _detectLecture(String text) {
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

  /// Des mots à majuscule, puis d'autres entre parenthèses : « Quorvaux
  /// (Karim) », « Karim (Quorvaux) ».
  static final RegExp _motsPuisParentheses = RegExp(
    '(?<![\\wÀ-ÿ\'’-])'
    '((?:(?:$_particules){0,3}$_cap$_h+){0,2}(?:$_particules){0,3}$_cap)'
    '$_h*\\($_h*'
    '((?:$_particules){0,3}$_cap(?:$_h+(?:$_particules){0,3}$_cap){0,2})'
    '$_h*\\)',
  );

  /// Ce qui fait d'une grande commune devant « (Prénom) » un lieu : « Site de
  /// Besançon (Karim) ».
  static final RegExp _prepositionDeLieu =
      RegExp('(?<![\\wÀ-ÿ])(?:[àÀ]|[Dd]e|[Ss]ur|[Ee]n|[Vv]ers)$_h+\$');

  /// [mot], à côté d'un prénom entre parenthèses ou devant elles, peut-il être
  /// son patronyme ? Un mot du vocabulaire courant, un sigle, une chose nommée
  /// ou un mot de métier reste lisible : « Atelier (Rose) », « Karim (RDC) ».
  static bool _patronymeDeParenthese(String mot) {
    final majuscules = mot == mot.toUpperCase();
    // Trois capitales au plus font un sigle.
    if (mot.length < 2 || majuscules && mot.length < 4) return false;
    if (majuscules && _isExcludedAcronym(mot)) return false;
    final nu = _foldAccents(mot.toLowerCase());
    return !_ouvreUneAutreLigne.contains(nu) &&
        !_joursPourIntroducteur.contains(nu) &&
        !_moisPourTete.contains(mot.toLowerCase()) &&
        !nu.split(_separateurDeMorceaux).every(_estOrdinaire) &&
        _estNomDePersonne(mot) &&
        _peutNommerUnProche(mot);
  }

  static void _nomsEntreParentheses(String text, List<DetectedEntity> results,
      List<String> surnameSources, _Reserve claimed) {
    void ajoute(int debut, int fin, {bool appris = true}) {
      final valeur = text.substring(debut, fin);
      results.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: valeur,
        // Le patronyme est appris et repris, comme derrière une civilité.
        confidence: appris ? 0.9 : 0.5,
      ));
      surnameSources.add(appris ? valeur : '');
      claimed.add(debut, fin);
    }

    bool estPrenom(String mot) =>
        _estUnPrenom(mot) && !_estMotEcarte(mot) && !_estStatut(mot);

    for (final m in _motsPuisParentheses.allMatches(text)) {
      final avant = m.group(1)!;
      final dedans = m.group(2)!;
      final debutDedans = m.start + m.group(0)!.lastIndexOf(dedans);
      final finDedans = debutDedans + dedans.length;
      final mots = _uniteAt.allMatches(avant).toList();
      if (mots.isEmpty) continue;
      final finAvant = m.start + mots.last.end;
      final dernier = mots.last.group(0)!.split(_blancDansNom).last;
      final debutDernier = finAvant - dernier.length;

      // « NOM (Prénom) ».
      if (!dedans.contains(_blancDansNom) && estPrenom(dedans)) {
        if (claimed.overlaps(m.start + mots.last.start, finAvant) ||
            !_patronymeDeParenthese(dernier) ||
            communesGrandes.contains(_cleCommune(dernier)) &&
                _prepositionDeLieu.hasMatch(text.substring(
                    debutDernier > 12 ? debutDernier - 12 : 0, debutDernier))) {
          continue;
        }
        var premier = mots.length - 1;
        // « Stelmont Quorvaux (Karim) » : deux patronymes.
        while (premier > 0) {
          final precedent = mots[premier - 1];
          final mot = precedent.group(0)!.split(_blancDansNom).last;
          if (!_patronymeDeParenthese(mot) ||
              claimed.overlaps(
                  m.start + precedent.start, m.start + precedent.end)) {
            break;
          }
          premier--;
        }
        final debut = m.start + mots[premier].start;
        if (_estOrganisme(text, debut, finAvant)) continue;
        ajoute(debut, finAvant);
        if (!claimed.overlaps(debutDedans, finDedans)) {
          ajoute(debutDedans, finDedans, appris: false);
        }
        continue;
      }

      // « Prénom (NOM) » : le prénom seul. « Sophie Martin (Cuisine) » et
      // « Quorvaux Karim (Cuisine) » portent déjà leur patronyme.
      if (!estPrenom(dernier) || claimed.overlaps(debutDedans, finDedans)) {
        continue;
      }
      if (mots.length > 1) {
        final precedent =
            mots[mots.length - 2].group(0)!.split(_blancDansNom).last;
        if (estPrenom(precedent) || _patronymeDeParenthese(precedent)) {
          continue;
        }
      }
      final noms = dedans
          .split(_blancDansNom)
          .where((mot) => !RegExp('^(?:$_particules)\$').hasMatch('$mot '));
      if (noms.isEmpty ||
          !noms.every(_patronymeDeParenthese) ||
          communesGrandes.contains(_cleCommune(dedans)) ||
          _estOrganisme(text, debutDedans, finDedans)) {
        continue;
      }
      ajoute(debutDedans, finDedans);
      if (!claimed.overlaps(debutDernier, finAvant)) {
        ajoute(debutDernier, finAvant, appris: false);
      }
    }
  }

  List<DetectedEntity> _detecter(String text) {
    final results = <DetectedEntity>[];
    // Parallèle à `results` (même index) : le nom seul, sans le titre
    // professionnel éventuel, pour la deuxième passe (voir
    // [_extractSurname]). Nécessaire parce que `results[i].value` inclut
    // désormais le titre pour une entité issue d'un titre professionnel,
    // ce qui casserait l'extraction du patronyme si on la lisait dessus.
    final surnameSources = <String>[];
    final claimed = _Reserve(text.length);

    // Boucle à position explicite : un nom coupé par une civilité (P2-964) doit
    // être relu à partir d'elle.
    var depuis = 0;
    while (true) {
      final suivants = _civility.allMatches(text, depuis).iterator;
      if (!suivants.moveNext()) break;
      final match = suivants.current;
      depuis = match.end;
      final name = match.group(1)!;
      final nameStart =
          match.end - name.length; // groupe 1 ancré en fin de match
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
      final estProf = _profAbrege.hasMatch(civility);
      if (estProf && !Interrupteurs.regleProf) {
        depuis = match.start + 1; // les civilités qu'il couvre sont relues
        continue;
      }
      {
        final (empans, reprise) = _coupeNomDeTitre(text, nameStart, match.end,
            auxTabulations: estProf);
        if (empans.length > 1 || reprise != null) {
          for (var i = 0; i < empans.length; i++) {
            final (start, end) = empans[i];
            final morceau = text.substring(start, end);
            final mots = morceau.split(_blancDansNom);
            // Une cellule suivante de plusieurs mots (« Service
            // Cardiologie ») est masquée sans que le dossier en retienne
            // rien, comme avant la coupure : la confiance 0.6 l'écarte de
            // [patronymeEtabli].
            final apprise =
                i == 0 || mots.length == 1 || _estPrenomDeCellule(mots.first);
            final debutMasque = i == 0 && includeCivility ? match.start : start;
            results.add(
              DetectedEntity(
                type: EntityType.nom,
                start: debutMasque,
                end: end,
                value: text.substring(debutMasque, end),
                confidence: apprise ? 0.9 : 0.6,
              ),
            );
            surnameSources.add(
              apprise
                  ? morceau.replaceFirst(RegExp('^(?:$_initiales)+'), '')
                  : '',
            );
            claimed.add(i == 0 ? match.start : start, end);
          }
          depuis = reprise ?? depuis;
          continue;
        }
      }
      // P2-439 : « Mme Claire MAS » — le sigle de structure derrière le prénom
      // est le patronyme, non un établissement.
      final finSigle =
          _finSigleCommePatronyme(text, name, match.start, match.end);
      // P2-440 : « Dr Pierre DUBOIS Claire DE FABRE » — le nom reconnu finit sur
      // un prénom suivi d'une particule en capitales : le patronyme en fait
      // partie.
      var finParticule = match.end;
      if (finSigle == null &&
          _looksLikeKnownFirstName(name.split(_ecart).last)) {
        final ecart = _ecart.matchAsPrefix(text, match.end);
        final f =
            ecart == null ? null : _finParticuleCapitales(text, ecart.end);
        if (f != null &&
            !claimed.overlaps(match.end, f) &&
            !_sigleTouchePar(text, match.start, f)) {
          finParticule = f;
        }
      }
      final fin = finSigle ?? finParticule;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: includeCivility ? match.start : nameStart,
          end: fin,
          value: includeCivility
              ? text.substring(match.start, fin)
              : text.substring(nameStart, fin),
          confidence: 0.9,
        ),
      );
      surnameSources.add(
        text
            .substring(nameStart, fin)
            .replaceFirst(RegExp('^(?:$_initiales)+'), ''),
      );
      claimed.add(match.start, fin); // réserve civilité + nom
    }

    for (final match in _champNom.allMatches(text)) {
      if (match.group(0)!.contains('\t') &&
          !_deuxChamps(text, match.start, match.end)) {
        continue;
      }
      var name = match.group(2)!;
      final start = match.end - name.length;
      var fin = match.end;
      // Groupe 1 : étiquette précise ; absent pour « Nom » seul.
      if (match.group(1) == null &&
          !_fichePrenomSuit(text, match.start) &&
          !_fichePrenomPrecede(text, match.start)) {
        // P2-520 : « Nom : VAN DER BERG », sans « Prénom » voisin. Le motif ne
        // prend que deux unités (« VAN DER ») : la chaîne est prolongée
        // jusqu'au patronyme avant de juger la forme.
        final prolonge = _prolongeChaineDeParticules(text, start, fin);
        if (prolonge == null) continue;
        fin = prolonge;
        name = text.substring(start, fin);
      }
      if (claimed.overlaps(start, fin)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: fin,
          value: name,
          confidence: 0.6,
        ),
      );
      surnameSources.add(name);
      claimed.add(start, fin);
    }

    // « Nom : Marchetti » seul sur sa ligne (P2-899).
    for (final match in _nomSeulSurSaLigne.allMatches(text)) {
      final name = match.group(1)!;
      final debut = match.start + match.group(0)!.lastIndexOf(name);
      final fin = debut + name.length;
      final avant =
          text.substring(match.start > 80 ? match.start - 80 : 0, match.start);
      if (claimed.overlaps(debut, fin) ||
          _titreDeChose.hasMatch(avant) ||
          !(_estNomDePersonne(name) || _motDeChampNom(name))) {
        continue;
      }
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: debut,
          end: fin,
          value: name,
          confidence: 0.6,
        ),
      );
      surnameSources.add(name);
      claimed.add(debut, fin);
    }

    // « M. Absent est venu. » (P2-1189) : un mot d'état écrit comme un nom et
    // sujet d'un verbe est un nom.
    for (final match in _civiliteStatutSujet.allMatches(text)) {
      final name = match.group(2)!;
      final debutNom = match.start + match.group(0)!.length - name.length;
      final debut =
          estCiviliteDeGenre(match.group(1)!) ? match.start : debutNom;
      if (claimed.overlaps(debut, match.end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: debut,
          end: match.end,
          value: text.substring(debut, match.end),
          confidence: 0.9,
        ),
      );
      surnameSources.add(name);
      claimed.add(debut, match.end);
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

    // Titre de fonction derrière la civilité (P2-1238).
    for (final match in _civiliteTitreDeFonction.allMatches(text)) {
      final groupe = match.group(1)!;
      final debut = match.end - groupe.length;
      // « M. le Président Paul Drouvier » est déjà masqué, titre compris : la
      // lecture d'avant reste, pour ne rien rendre lisible.
      if (_looksLikeKnownFirstName(groupe.split(_blancDansNom).first)) continue;
      var fin = debut;
      // « Président Drouvier Vaurelec » : deux mots ; « Président Drouvier
      // Adjoint » : le second reste lisible.
      for (final u in _uniteAt.allMatches(groupe)) {
        // « Président de la Commission » : « de », « du », « des » en
        // minuscules ouvrent un complément, pas un nom. Un nom à particule
        // écrit ainsi reste en clair, comme avant.
        if (_complementDeTitre.hasMatch(u.group(0)!) ||
            !_nomDerriereTitre(u.group(0)!.split(_blancDansNom).last)) {
          break;
        }
        fin = debut + u.end;
      }
      if (fin == debut || claimed.overlaps(debut, fin)) continue;
      final name = text.substring(debut, fin);
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: debut,
          end: fin,
          value: name,
          // Comme derrière une civilité : le patronyme est appris et repris.
          confidence: 0.9,
        ),
      );
      surnameSources.add(name);
      claimed.add(debut, fin);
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

    // « Nom, Prénom <adresse> a écrit » (P2-1310), avant la forme sans virgule.
    for (final match in _aEcritNomVirgule.allMatches(text)) {
      final nom = match.namedGroup('nom')!;
      final prenom = match.namedGroup('prenom')!;
      if (!_nomDevantVirgule(nom)) continue;
      final start = match.start + match.group(0)!.indexOf(nom);
      final end = match.start +
          match.group(0)!.indexOf(prenom, start - match.start + nom.length) +
          prenom.length;
      if (claimed.overlaps(start, end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: 0.6,
        ),
      );
      // Le patronyme en dernier, où `_extractSurname` le lit.
      surnameSources.add('$prenom $nom');
      claimed.add(start, end);
    }

    // Nom d'un correspondant dans un en-tête de courriel (P2-53).
    for (final (re, enTete) in [
      (_enteteMail, true),
      (_aEcrit, false),
      (_signature, true),
      (_signatureSuite, true),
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
        if ((identical(re, _signature) || identical(re, _signatureSuite)) &&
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

    // Correspondant sans adresse derrière un en-tête de courriel (P2-1309).
    for (final (start, name) in [
      ..._correspondantsSansAdresse(text),
      ..._correspondantsDUnMot(text),
    ]) {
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
      // « ZAVRILLEC Ouandrine » : le patronyme est le mot en capitales. La
      // source le place en dernier, où `_extractSurname` le lit.
      final mots = name.split(_ecart);
      surnameSources.add(
        mots.length == 2 && mots[0] == mots[0].toUpperCase()
            ? '${mots[1]} ${mots[0]}'
            : name,
      );
      claimed.add(start, end);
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

    // P2-440 (reprise de #793) : patronymes établis par une première mention à
    // particule en capitales (« Claire DE FABRE » : fabre → [de]), lus au fil
    // des noms déjà retenus, pour que leurs mentions suivantes en casse de
    // titre (« De Fabre Pierre ») gardent leur particule.
    final particulesEtablies = <String, List<String>>{};
    var sourcesVues = 0;
    List<String>? particulesDe(String mot) {
      for (; sourcesVues < surnameSources.length; sourcesVues++) {
        final n = _nomAParticuleCapitales(
          surnameSources[sourcesVues].trim().split(RegExp(r'\s+')),
        );
        if (n != null) {
          particulesEtablies.putIfAbsent(n.$1.toLowerCase(), () => n.$2);
        }
      }
      return particulesEtablies[mot.toLowerCase()];
    }

    List<(int, int)>? voisins;
    for (final match in _capitalizedWord.allMatches(text)) {
      final word = match.group(0)!;
      if (_isExcludedAcronym(word)) continue;
      if (!_looksLikeKnownFirstName(word)) continue;
      // Statut (« Marié »), toponyme (« Saint-Denis ») ou éponyme médical
      // (« maladie de Charcot-Marie-Tooth ») : pas un prénom (P2-77), sauf suivi
      // d'un nom (P2-1327).
      if (_estStatut(word) ||
          _estToponymeSaint(word) ||
          (_precedeParEponyme(text, match.start) &&
              !_suiviDUnNom(text, match))) {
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
          !verbesDeConsigne.contains(
              text.substring(before.start, before.end).toLowerCase()) &&
          !_voisinHorsDuNom(text, before, match);
      // « marché de Noël » : la fête seule n'est pas une personne (P2-990).
      if (_estUneFete(text, match)) continue;

      final after = _matchNextCapitalizedWord(text, match.end);
      final hasFreeLastNameAfter =
          after != null && !claimed.overlaps(after.start, after.end);

      int start;
      int end;
      final double confidence;
      if (hasFreeLastNameBefore && hasFreeLastNameAfter) {
        // Un mot capitalisé de chaque côté (« Appeler Pierre Dupont », « Patient
        // Pierre Dupont ») : on ne sait pas lequel est le patronyme. Les deux sont
        // couverts (P2-70) ; en prendre un seul laissait l'autre en clair.
        start = before.start;
        end = after.end;
        confidence = 0.6;
      } else if (hasFreeLastNameBefore) {
        start = before.start;
        end = match.end;
        confidence = 0.6;
      } else if (hasFreeLastNameAfter) {
        start = match.start;
        end = after.end;
        confidence = 0.6;
      } else {
        start = match.start;
        end = match.end;
        confidence = 0.5;
      }
      // P2-440 : « Claire DE FABRE », « LE GALL Claire » — la particule en
      // capitales rattache le patronyme au prénom (décision 77).
      var debutNom = start;
      var finNom = end;
      if (hasFreeLastNameAfter && end == after.end) {
        final f = _finParticuleCapitales(text, after.start);
        if (f != null && !claimed.overlaps(after.start, f)) finNom = f;
      }
      if (hasFreeLastNameBefore && start == before.start) {
        final motAvant = text.substring(before.start, before.end);
        final d = _debutParticuleCapitales(
          text,
          before.start,
          before.end,
          titreParticules: motAvant == motAvant.toUpperCase()
              ? null
              : particulesDe(motAvant),
        );
        if (d != null && !claimed.overlaps(d, before.start)) debutNom = d;
      }
      if ((debutNom != start || finNom != end) &&
          !_sigleTouchePar(text, debutNom, finNom)) {
        start = debutNom;
        end = finNom;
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
      claimed.add(start, end);

      // « VERDIER, Sophie est suivie… » (P2-377) : le prénom vient d'être
      // posé comme sur `main` ; le patronyme en capitales qui le précède est
      // un candidat distinct, jamais un élargissement.
      if (before == null && !Interrupteurs.enVerification) {
        final patro =
            _matchPrevVirguleEnCapitales(text, match.start, match.end) ??
                _matchPrevVirguleEspacee(text, match.start, match.end) ??
                _matchPrevVirguleMixte(text, match.start, match.end);
        if (patro != null &&
            !claimed.overlaps(patro.start, patro.end) &&
            !_touche(voisins ??= _candidatsVoisins(text), patro)) {
          // P2-440 : « LE GALL, Pierre » — la particule en capitales fait partie
          // du patronyme.
          var debutPatro = patro.start;
          final motPatro = text.substring(patro.start, patro.end);
          final dp = _debutParticuleCapitales(
            text,
            patro.start,
            patro.end,
            titreParticules: motPatro == motPatro.toUpperCase()
                ? null
                : particulesDe(motPatro),
          );
          if (dp != null &&
              !claimed.overlaps(dp, patro.start) &&
              !_sigleTouchePar(text, dp, patro.end)) {
            debutPatro = dp;
          }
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

    // Parenté, puis prénom rare et patronyme (P2-1280).
    // Après les règles sur les prénoms connus : posée avant, elle réservait deux
    // mots et rendait lisible la suite d'un nom déjà masqué en entier (« Son
    // fils Priyan Martin Stelmont », sonde de #1889).
    for (final match in _parentePuisDeuxMots.allMatches(text)) {
      final premier = match.group(1)!;
      final second = match.group(2)!;
      if (!_peutNommerUnProche(premier) || !_peutNommerUnProche(second)) {
        continue;
      }
      // Le prénom est séparé du patronyme par une espace au moins.
      final start = text.lastIndexOf(
        premier,
        match.end - second.length - premier.length - 1,
      );
      // « Le fils Carte Vitale : absente » : une étiquette, pas une personne.
      if (claimed.overlaps(start, match.end) ||
          _deuxPointsDerriere.matchAsPrefix(text, match.end) != null) {
        continue;
      }
      var fin = match.end;
      // Troisième et quatrième noms.
      for (var n = 0; n < 2; n++) {
        final suite = _nomSuivantDeProche.matchAsPrefix(text, fin);
        if (suite == null ||
            !_peutNommerUnProche(suite.group(1)!) ||
            claimed.overlaps(fin, suite.end)) {
          break;
        }
        fin = suite.end;
      }
      final name = text.substring(start, fin);
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: fin,
          value: name,
          // Le patronyme est appris et repris, comme derrière une civilité.
          confidence: 0.9,
        ),
      );
      // « AUBVAUX Priyan » : les capitales désignent le patronyme.
      surnameSources.add(
        _estEnCapitales(premier) && !_estEnCapitales(second) ? premier : name,
      );
      claimed.add(start, fin);
    }

    // « NOM (Prénom) » et « Prénom (NOM) » (P2-1292). La parenthèse sépare les
    // deux mots, la règle prénom + patronyme ne les rapprochait pas, et le
    // patronyme partait en clair. Un prénom connu est exigé d'un côté :
    // « Doliprane (Sanofi) » a la même forme.
    if (text.contains('(')) {
      _nomsEntreParentheses(text, results, surnameSources, claimed);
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
      for (final (match, uniteLue, debutLu)
          in _candidatsContexte(re, avant, text)) {
        var unite = uniteLue;
        var start = debutLu;
        // Mot de rôle suivi d'un nom (« l'entretien avec Tante Quenelle ») :
        // seul le nom est candidat, le rôle reste lisible (P2-227).
        final premier = _ecart.firstMatch(unite);
        if (premier != null &&
            _estMotDeRole(unite.substring(0, premier.start))) {
          start += premier.end;
          unite = unite.substring(premier.end);
        }
        var end = start + unite.length;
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
                (_precedeParMotCapitalise(text, start) &&
                    !_precedeParRoleOuChez(text, start)))) {
          continue;
        }
        // P2-613 : une particule en minuscule en tête (« de ARS a été ») n'est
        // pas masquée avec le nom, sauf pour « a confirmé » (comportement de
        // P2-220, inchangé). Les gardes ci-dessus ont lu l'unité entière ; les
        // contrôles qui dépendent du nom seul sont refaits sur le nom retiré.
        final sansParticule = RegExp('^[$_majuscules]').hasMatch(unite);
        if (!avant &&
            !RegExp('confirm[ée]\$').hasMatch(match.group(0)!) &&
            !sansParticule) {
          final majuscule = RegExp('[$_majuscules]').firstMatch(unite);
          if (majuscule == null) continue;
          start += majuscule.start;
          unite = unite.substring(majuscule.start);
          end = start + unite.length;
          if (claimed.overlaps(start, end)) continue;
          if (_estOrganisme(text, start, end)) continue;
          if (!_motDeContexteEstUnNom(unite, exclureCommunes: false)) continue;
        }
        // P2-618 : un nom commun, une étiquette de formulaire, un sigle d'organisme
        // ou un pronom seul en tête (« Courriel a été envoyé », « CNIL a
        // validé ») n'est pas lu comme un nom. Seuls les mots de la liste
        // fermée [nomsCommunsSujet], dont aucun mot n'est un patronyme INSEE ; pas de
        // particule devant (« la fille de Courrier a été prévenue » reste
        // masqué) ; « a confirmé » garde son comportement de P2-220.
        if (!avant &&
            sansParticule &&
            !unite.contains(_ecart) &&
            !RegExp('confirm[ée]\$').hasMatch(match.group(0)!) &&
            nomsCommunsSujet.contains(
                _foldAccents(unite.toLowerCase().replaceAll('’', "'")))) {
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

    // « transmis à J. Marchetti » (P2-900). Comme pour la deuxième passe,
    // seul le patronyme est masqué : l'initiale reste, telle une civilité.
    // Placée après toutes les premières passes : elle ne fait qu'ajouter, et
    // ne réserve jamais un prénom que la règle prénom + nom aurait lu avec son
    // patronyme (« de M. Claude Petit »).
    // La liste se lit aussi derrière un nom à civilité (« avec M. Robert,
    // D. Marchetti »).
    bool ajouteApresInitiale(Match m) {
      final name = m.group(1)!;
      final debut = m.end - name.length;
      if (!_patronymeApresInitiale(name) || claimed.overlaps(debut, m.end)) {
        return false;
      }
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: debut,
          end: m.end,
          value: name,
          confidence: 0.6,
        ),
      );
      surnameSources.add(name);
      claimed.add(debut, m.end);
      // Le patronyme seul est rattrapé ensuite, comme derrière une tournure.
      contexteEtablis.add(name.toLowerCase());
      return true;
    }

    void ajouteListeDInitiales(int fin) {
      var m = _initialeSuivante.matchAsPrefix(text, fin);
      while (m != null && ajouteApresInitiale(m)) {
        m = _initialeSuivante.matchAsPrefix(text, m.end);
      }
    }

    for (final fin in [for (final e in results) e.end]) {
      ajouteListeDInitiales(fin);
    }
    for (final match in _initialeIntroduite.allMatches(text)) {
      // « envers A. Personnel soignant » (P2-1810) : ne retire rien aux autres
      // tournures, cet introducteur est le seul à écarter ces mots.
      if ((match.group(0)!.startsWith('envers') ||
              match.group(0)!.startsWith('Envers')) &&
          _groupesApresEnvers.contains(match.group(1)!.toLowerCase())) {
        continue;
      }
      if (ajouteApresInitiale(match)) ajouteListeDInitiales(match.end);
    }
    for (final match in _initialeSujet.allMatches(text)) {
      final mot = _foldAccents(match.group(1)!.toLowerCase());
      // « … hépatite B. Laboratoire a confirmé » : un nom commun n'est pas lu.
      if (nomsCommunsSujet.contains(mot)) continue;
      ajouteApresInitiale(match);
    }

    // Second nom en capitales derrière une naissance ou une parenté (P2-1054),
    // après les premières passes : « NÉE » demande un nom déjà lu devant lui.
    // Un patronyme déjà connu est laissé à la deuxième passe, qui prend aussi le
    // mot suivant : réserver « ZAVRILLEC » seul rendait « KERVELLA » lisible dans
    // « NÉE ZAVRILLEC KERVELLA » (décision 285).
    Set<int>? apresUnNom;
    Set<String>? dejaConnus;
    for (final match in _secondNomCapitales.allMatches(text)) {
      final name = match.group(3)!;
      final start = match.end - name.length;
      if (claimed.overlaps(start, match.end) ||
          !_estSecondNomEnCapitales(match.group(4)!)) {
        continue;
      }
      dejaConnus ??= {
        for (final nom in [
          ...this.knownSurnames,
          ...contexteEtablis,
          for (var i = 0; i < results.length; i++)
            _extractSurname(results[i].confidence, surnameSources[i]) ?? '',
        ])
          nom.toLowerCase(),
      };
      if (dejaConnus.contains(match.group(4)!.toLowerCase())) continue;
      if (match.group(1) == null) {
        if (!_suiteDeNom(text, match.end)) continue;
      } else if (match.group(2) == null &&
          !(apresUnNom ??= _positionsApresUnNom(text, results))
              .contains(match.start)) {
        continue;
      }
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

    // « Vve » et « fratrie » (P2-1774). Après toutes les premières lectures :
    // la règle ne fait qu'ajouter. Posée plus tôt, elle réservait deux mots,
    // rendait lisible le troisième et empêchait d'apprendre le patronyme de
    // « Vve Pochet Anne » (sonde de #2480).
    for (final match in _sansVveFratrie
        ? const <RegExpMatch>[]
        : _cueVveFratrie.allMatches(text)) {
      var name = match.group(2)!;
      final start = match.end - name.length;
      var mots = name.split(_blancDansNom);
      if (_jamaisApresVveFratrie.contains(mots.first) ||
          _motSansNomApresVveFratrie(mots.first)) {
        continue;
      }
      // « Vve Pochet Lundi », « Vve Pochet RPPS 1000… », « Vve Pochet
      // Tutelle » : le second mot n'est pas pris avec le nom.
      if (mots.length > 1 &&
          (_joursSemaine.contains(mots.last) ||
              // « N° SS » : l'étiquette d'un numéro.
              mots.last == 'N' && text.startsWith('°', start + name.length) ||
              _motSansNomApresVveFratrie(mots.last))) {
        name = name.substring(0, name.length - mots.last.length).trimRight();
        mots = mots.sublist(0, mots.length - 1);
      }
      // « Fratrie La mère », « Vve M. » : un article, une initiale ou une
      // abréviation seuls. « Le Gall » compte deux mots et reste lu.
      if (mots.length == 1) {
        final seul = normName(mots.first).toLowerCase().replaceAll('.', '');
        if (seul.length < 2 ||
            _abreviationsApresVveFratrie.contains(seul) ||
            _particulesCapitales.contains(seul.toUpperCase())) {
          continue;
        }
      }
      final end = start + name.length;
      if (claimed.overlaps(start, end)) continue;
      if (!match[1]!.startsWith(RegExp('[Vv]')) &&
          RegExp(r'(?:ée|és|ées)$').hasMatch(mots.first)) {
        continue;
      }
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: end,
          value: name,
          confidence: 0.7,
        ),
      );
      surnameSources.add(name);
      claimed.add(start, end);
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
    final knownSurnames = <String>{...this.knownSurnames, ...contexteEtablis};
    // P2-1162 : repris seuls, sans le mot qui suit (voir [_nomEnAux]).
    final enAux = <String>{};
    for (var i = 0; i < results.length; i++) {
      if (results[i].confidence == 0.9) {
        if (_nomEnAux(surnameSources[i].trim().split(_blancDansNom))
            case final nom?) {
          enAux.add(nom);
        }
      }
      final surname = _extractSurname(results[i].confidence, surnameSources[i]);
      // P2-1207 : repris seul, lui aussi.
      if (surname == null && results[i].confidence == 0.9) {
        if (_nomApresPrenom(surnameSources[i].trim().split(_blancDansNom))
            case final nom?) {
          enAux.add(nom);
        }
      }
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
        if (hasFreeWordAfter) {
          start = match.start;
          end = after.end;
        } else {
          start = match.start;
          end = match.end;
        }
        // P2-440 : la particule en capitales qui précède le patronyme établi
        // (« LE GALL rappelle ») fait partie du nom.
        var debutMention = start;
        final d = _debutParticuleCapitales(
          text,
          match.start,
          match.end,
          titreParticules: particulesDe(word),
        );
        if (d != null &&
            !claimed.overlaps(d, match.start) &&
            !_sigleTouchePar(text, d, end)) {
          debutMention = d;
        }
        results.add(
          DetectedEntity(
            type: EntityType.nom,
            start: debutMention,
            end: end,
            value: text.substring(debutMention, end),
            confidence: 0.6,
            provenance: tournureSeule.contains(word.toLowerCase())
                ? Provenance.tournure
                : null,
          ),
        );
        claimed.add(debutMention, end);
        // P2-429 : un patronyme établi, seul (aucun mot capitalisé libre
        // derrière lui), ouvre une énumération (« FABRE, COSTA sont venus »).
        if (!hasFreeWordAfter) {
          _enumeration(text, end, claimed, results, knownSurnames);
        }
      }
    }

    if (enAux.isNotEmpty) {
      for (final match in _capitalizedWord.allMatches(text)) {
        if (!enAux.contains(match.group(0))) continue;
        if (claimed.overlaps(match.start, match.end)) continue;
        results.add(DetectedEntity(
          type: EntityType.nom,
          start: match.start,
          end: match.end,
          value: match.group(0)!,
          confidence: 0.6,
        ));
        claimed.add(match.start, match.end);
      }
    }

    if (Interrupteurs.regleParticule) {
      _motApresParticule(text, claimed, results);
    }

    // P2-1720 : « Occupant » et « Qui ». En dernier : la case ne s'ajoute que là
    // où aucune règle n'a rien posé. Réservée plus tôt, elle empêchait la paire
    // « prénom + patronyme voisin » et laissait le voisin en clair. Confiance
    // 0,5 : un mot pris à tort n'est ni repris ni appris.
    for (final c in cellulesDOccupants(text)) {
      if (claimed.overlaps(c.start, c.end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.nom,
          start: c.start,
          end: c.end,
          value: text.substring(c.start, c.end),
          confidence: 0.5,
        ),
      );
      claimed.add(c.start, c.end);
    }

    results.sort((a, b) => a.start - b.start);
    return results;
  }

  /// P2-456 (décision 85, une seule règle) : le mot capitalisé collé derrière un
  /// patronyme à particule en capitales (« Claire LE FORT Dupont ») est masqué.
  /// Sur `main`, « Dupont » restait lisible.
  ///
  /// Additive par construction, comme P2-440 : la règle ne tourne que sous
  /// [Interrupteurs.regleParticule] (le plancher de [detect], règle éteinte,
  /// ne la connaît pas) ; elle AJOUTE une entité séparée sur le seul mot, sans toucher
  /// ni raccourcir ni fusionner l'entité du nom, donc sans changer l'état de
  /// dossier que `main` établissait (`patronymeEtabli` lit l'entité du nom
  /// seule). Le mot doit pouvoir être un nom (mêmes refus que
  /// [_motCapitalesPatronyme] : mot d'usage, début de phrase, rôle, commune
  /// importante), tenir sur la même ligne après des blancs horizontaux, ne
  /// chevaucher aucune entité (`claimed`) ni aucune entité d'un détecteur voisin
  /// ([_sigleTouchePar]). Coût : un motif ancré par nom à particule.
  static void _motApresParticule(
    String text,
    _Reserve claimed,
    List<DetectedEntity> results,
  ) {
    final ajouts = <DetectedEntity>[];
    for (final e in results) {
      if (e.type != EntityType.nom || e.end >= text.length) continue;
      final dernier = _dernierMotCapitales.firstMatch(e.value);
      if (dernier == null) continue;
      final mot = dernier.group(0)!;
      final debutMot = e.end - mot.length;
      if (!_motCapitalesPatronyme(mot) ||
          _debutParticuleCapitales(text, debutMot, e.end) == null) {
        continue;
      }
      final ecart = _ecart.matchAsPrefix(text, e.end);
      if (ecart == null) continue;
      final suivant = _capitalizedWord.matchAsPrefix(text, ecart.end);
      if (suivant == null) continue;
      final w = suivant.group(0)!;
      if (w.runes.length < 3 ||
          w == w.toUpperCase() ||
          _isExcludedAcronym(w) ||
          _estMotEcarte(w) ||
          _motDebutDePhrase.hasMatch(w) ||
          _motsDUsage.contains(_foldAccents(w.toLowerCase())) ||
          _lieuxEtServicesApresParticule.contains(_cleCommune(w)) ||
          _motDeFormulaireOuDUsage(w) ||
          !_motDeContexteEstUnNom(w, exclureCommunes: true) ||
          claimed.overlaps(suivant.start, suivant.end) ||
          _sigleTouchePar(text, suivant.start, suivant.end)) {
        continue;
      }
      ajouts.add(
        DetectedEntity(
          type: EntityType.nom,
          start: suivant.start,
          end: suivant.end,
          value: w,
          confidence: 0.5,
        ),
      );
    }
    for (final a in ajouts) {
      if (claimed.overlaps(a.start, a.end)) continue;
      results.add(a);
      claimed.add(a.start, a.end);
    }
  }

  /// P2-467 (décision 88) : le mot ajouté par [_motApresParticule] n'en est pas
  /// un quand c'est une étiquette de formulaire, un mot d'usage du soin ou du
  /// courrier, un type d'établissement ou un sigle en casse de titre. Sinon
  /// l'étiquette masquée emporte la lisibilité de sa donnée (« Claire LE FORT
  /// Adresse 12 rue… »).
  ///
  /// **Les communes ne sont PAS dans la liste** (reprise 2/5, arbitrage du
  /// pilote sur la sonde #826, principe 0 et décision 49) : un mot homonyme
  /// d'une commune (« Roux », « Bonnet », « Fontaine », « Lure ») derrière un
  /// nom à particule est un patronyme possible ; une fuite de nom est pire
  /// qu'un sur-masquage. Il reste masqué, comme sur `main`. La forme de lieu
  /// explicite (« à Lure », « née à Lure », « (Lure 70200) ») n'est jamais le mot
  /// collé au nom et n'est pas touchée par cette règle ; « Pontarlier est sa
  /// ville natale » n'en est pas une (lieu de naissance, quasi-identifiant).
  ///
  /// Les listes sont propres à cette règle et ne touchent ni [_motsDUsage] ni
  /// [_motsDeContexteNonNoms] : l'entité du nom ne change pas (additivité de
  /// P2-440), et aucun autre chemin ne change de lecture.
  static bool _motDeFormulaireOuDUsage(String mot) {
    final cle = _foldAccents(mot.toLowerCase());
    return _etiquettesDeFormulaire.contains(cle) ||
        _motsDUsageApresParticule.contains(cle) ||
        (_siglesDeStructure.contains(mot.toUpperCase()) &&
            !_siglesHomonymesDePatronymes.contains(mot.toUpperCase())) ||
        _siglesApresParticule.contains(cle);
  }

  /// Mots que la règle de [_motDeFormulaireOuDUsage] retire de l'empan du nom,
  /// en minuscules sans accent. **Invariant** (arbitrage du pilote sur #826,
  /// 2e et 3e passages) : aucun n'est un patronyme ni un prénom des TROIS
  /// fichiers INSEE du dépôt (`patronymes_effectifs.tsv.gz`,
  /// `first_names_effectifs.tsv.gz`, `first_names.txt.gz`) ; « Nir », « Adeli »,
  /// « Date » (et « Samu », sigle) en sont (prénoms rares) et restent donc dans
  /// l'empan du nom, masqués comme sur `main` (décision 94) ; « Pole » et « Had »
  /// en sont aussi, retirés des listes bien que `main` les laisse déjà lisibles
  /// (une autre liste les écarte) : le critère vaut pour tous les mots ;
  /// `mot_apres_particule_faux_positifs_test.dart` le vérifie contre ces
  /// fichiers. Exposé pour ce seul test.
  static Set<String> get motsRetiresDeLEmpanPourTest => {
        ..._etiquettesDeFormulaire,
        ..._motsDUsageApresParticule,
        ..._siglesApresParticule,
        for (final m in _siglesDeStructure)
          if (!_siglesHomonymesDePatronymes.contains(m)) m.toLowerCase(),
      };

  /// Sigles de [_siglesDeStructure] qui sont aussi un patronyme ou un prénom
  /// INSEE (« Mas », « Ars », « Esat », « Fam », « Chu », « Samu ») : ils restent dans
  /// l'empan du nom, comme sur `main` (principe 0).
  static const Set<String> _siglesHomonymesDePatronymes = {
    'ARS', 'ESAT', 'MAS', 'FAM', 'CHU', 'SAMU', //
  };

  /// Étiquettes de formulaire (liste fermée de la fiche P2-467), sans accent et
  /// en minuscules, avec celles de naissance que la sonde sur #812 a vues
  /// masquées en casse de titre (« Né Le », « Date De naissance », « Lieu De
  /// naissance », « Nom De naissance »).
  static const Set<String> _etiquettesDeFormulaire = {
    'adresse', 'telephone', 'courriel',
    'rpps', 'finess', 'ipp', 'service', 'lit',
    'nom', 'naissance', //
  };

  /// Mots d'usage du soin, du courrier et de l'administration, et types
  /// d'établissements, écrits avec une majuscule en début de segment.
  static const Set<String> _motsDUsageApresParticule = {
    'hospitalisation', 'ordonnance', 'prescription',
    'rapport', 'synthese', 'transfert', 'traitement',
    'pediatrie', 'alzheimer', 'doliprane', 'consultation', 'sortie',
    'urgences', 'objet', 'motif', 'suivi', 'certificat',
    'observation', 'evolution', 'resultat', 'resultats', 'analyse',
    'diagnostic', 'conclusion', 'antecedents', 'allergies', 'contact',
    'atelier', 'institut', 'prefecture', 'tribunal', 'gendarmerie',
    'residence', 'clinique', 'pharmacie', 'centre',
    'lycee', 'college', 'commissariat', 'cabinet',
    'laboratoire', 'unite', 'antenne', //
  };

  /// Sigles du médico-social écrits en casse de titre (« Savs », « Ifsi »),
  /// sans accent et en minuscules ; ceux de [_siglesDeStructure] sont lus en
  /// capitales.
  static const Set<String> _siglesApresParticule = {
    'ifsi', 'usld', 'smr', 'ssr', 'cmp', 'cmpp', 'cattp', 'camsp', 'samsah',
    'savs', 'sessad', 'ssiad', 'ehpad', 'itep', 'ime',
    'uhr', 'spasad', 'csapa', 'chrs', 'mecs', 'iem', 'eeap', //
  };

  /// Dernier mot en capitales d'une valeur d'entité (P2-456).
  static final RegExp _dernierMotCapitales = RegExp(r'[A-ZÀ-Þ][A-ZÀ-Þ\-]*$');

  /// Particules écrites en capitales (« DE FABRE », « LE GALL »), que la
  /// particule de [_unite] (minuscules ou casse de titre) ne reconnaît pas
  /// (P2-440). Les formes élidées (« D'ANGELO ») sont déjà un seul mot.
  static const Set<String> _particulesCapitales = {
    'DE', 'DU', 'DES', 'LE', 'LA', 'LES', 'VAN', 'VON', 'DER', 'DEN', 'DEL',
    'DELLA', 'DI', 'DA', 'TER', 'TEN', 'EL', 'AL', 'BEN', 'BIN', //
  };

  static final RegExp _motDebutDePhrase = RegExp('^(?:$_debutsDePhrase)\$');

  /// Mot tout en capitales (deux lettres au moins) qui peut être un patronyme :
  /// ni particule, ni sigle exclu ou de structure, ni mot de cadre, d'usage ou
  /// d'établissement, ni mot écarté des noms, ni type de voie, ni commune (mêmes
  /// refus que l'énumération de P2-429 : « Claire DE RETOUR », « Claire DE
  /// PARIS » ne sont pas prolongés).
  ///
  /// [tolereHomonyme] (P2-457) : le mot peut être un des [_lieuxPatronymes]
  /// (« VAL », « ROSIERS ») que la liste des lieux refuse ; l'appelant ne le
  /// donne que si la particule qui touche le mot est DE, DU ou DES et qu'un
  /// prénom est voisin (voir [_particuleOuvreHomonyme]).
  static bool _motCapitalesPatronyme(String mot,
      {bool tolereHomonyme = false}) {
    // Fonction pure d'un mot : mémorisée (mémoire bornée) car chaque nom à
    // particule la rappelle (3e reprise de #793, coût), le temps d'une lecture
    // seulement (P2-1195).
    final cle = tolereHomonyme ? '$mot\u0000' : mot;
    final connu = _motsPatronymes[cle];
    if (connu != null) return connu;
    if (_motsPatronymes.length >= 4096) _motsPatronymes.clear();
    return _motsPatronymes[cle] =
        _lireMotCapitalesPatronyme(mot, tolereHomonyme);
  }

  static final Map<String, bool> _motsPatronymes = {};

  /// P2-1195 : vrai si un cache de ce détecteur garde encore un mot ou le
  /// texte d'une lecture. Rend un booléen, jamais les valeurs.
  static bool get retientDuTextePourTest =>
      _motsPatronymes.isNotEmpty ||
      _communeTexte != null ||
      _communeMemo.isNotEmpty ||
      _empansVoisinsTexte != null;

  /// P2-457 : mots de [_lieuxEtServicesApresParticule] qui sont aussi des
  /// patronymes (« DU VAL », « DES ROSIERS », « DES CHENES »), lus comme noms
  /// derrière DE, DU ou DES quand un prénom est voisin. Ni commune (« LA
  /// ROCHELLE »), ni service (« LA POSTE », « LA GARE », « LA MAIRIE »).
  /// Une particule « LA » ou « LES » (« DE LA SOURCE », « LES TILLEULS ») ne
  /// l'ouvre pas : c'est un lieu. Clés au format de [_cleCommune].
  static const Set<String> _lieuxPatronymes = {
    'VAL', 'VALLEE', 'FORET', 'ROSIERS', 'TILLEULS', 'CHENES', 'PEUPLIERS',
    'ACACIAS', 'CHARMILLES', 'BRUYERES', 'MARRONNIERS', 'MIMOSAS', 'GLYCINES',
    'HIRONDELLES', 'MOUETTES', 'ORMEAUX', 'CERISIERS', 'OLIVIERS', //
  };

  /// P2-457 : vrai si [particule] (la plus proche du mot) ouvre la lecture d'un
  /// [_lieuxPatronymes] comme patronyme : DE, DU ou DES seulement.
  static bool _particuleOuvreHomonyme(String particule) =>
      const {'DE', 'DU', 'DES'}.contains(particule.toUpperCase());

  /// Vrai si [mot] est un [_lieuxPatronymes] (clé de [_cleCommune]).
  static bool _estLieuPatronyme(String mot) =>
      _lieuxPatronymes.contains(_cleCommune(mot));

  static bool _lireMotCapitalesPatronyme(String mot, bool tolereHomonyme) {
    if (mot.runes.length < 2 ||
        mot != mot.toUpperCase() ||
        mot == mot.toLowerCase() ||
        _particulesCapitales.contains(mot) ||
        _isExcludedAcronym(mot) ||
        _siglesDeStructure.contains(mot) ||
        _motsCadreCapitales.contains(mot) ||
        _estMotDEtablissement(mot) ||
        _estMotEcarte(mot) ||
        (_lieuxEtServicesApresParticule.contains(_cleCommune(mot)) &&
            !(tolereHomonyme && _estLieuPatronyme(mot)))) {
      return false;
    }
    final bas = mot.toLowerCase();
    return !_typesDeVoie.contains(bas) &&
        !_motsDeStructure.contains(bas) &&
        !_motsDUsage.contains(_foldAccents(bas)) &&
        !_motDebutDePhrase.hasMatch(mot) &&
        _motDeContexteEstUnNom(mot, exclureCommunes: true);
  }

  static final RegExp _particuleCapitalesMot = RegExp(
    '(?:${_particulesCapitales.join('|')})(?![\\wÀ-ÿ\'’-])',
  );

  /// Lieux, établissements et services qui s'écrivent avec un article ou une
  /// particule en capitales (« LE CREUSOT », « LA POSTE », « DE LA SOURCE »)
  /// et que la règle de P2-440 ne prend pas pour un patronyme (reprise de #793 :
  /// sans cette liste, « Claire LA ROCHELLE » perdait « ROCHELLE » au LLM).
  /// Clés au format de [_cleCommune]. Ne contient **aucun** mot qui soit aussi un
  /// patronyme courant (« LE BLANC », « LE ROUX », « LE MAIRE », « LA FONTAINE »,
  /// « DU BOIS » restent des noms : dans le doute on masque, `LIMITES.md`), même
  /// si le référentiel des communes les connaît. Liste courte et assumée : un
  /// lieu absent d'ici est masqué comme un nom, jamais l'inverse.
  static const Set<String> _lieuxEtServicesApresParticule = {
    // Communes à article ou grandes villes que le référentiel n'écrit pas en
    // plusieurs mots (les communes composées sont lues par
    // [_commenceParUneCommune]).
    'CREUSOT', 'CANNET', 'CIOTAT', 'ULIS', 'ROCHELLE', 'HAVRE', 'MANS',
    'BAULE', 'TOUQUET', 'BOUSCAT', 'LILAS', 'COURNEUVE', 'DEFENSE', 'TAMPON',
    'TRONCHE', 'RICAMARIE', 'LONDRES', 'BRUXELLES', 'GENEVE', 'MADRID',
    'BERLIN', 'LISBONNE', 'MONTREAL',
    // Services et noms d'établissements « Les Tilleuls », « La Poste ».
    'POSTE', 'GARE', 'MAIRIE', 'ECOLE', 'SOURCE', 'VAL', 'VALLEE', 'PLAGE',
    'FORET', 'COLLINE', 'TILLEULS', 'ATELIERS', 'CHENES', 'PEUPLIERS',
    'ACACIAS', 'CHARMILLES', 'BRUYERES', 'ROSIERS', 'MARRONNIERS', 'MIMOSAS',
    'GLYCINES', 'HIRONDELLES', 'MOUETTES', 'ORMEAUX', 'CERISIERS', 'OLIVIERS',
  };

  /// Toutes les communes du référentiel écrites en plusieurs mots (article
  /// initial retiré) : « PUY EN VELAY », « ROCHE SUR YON », « BLANC MESNIL ».
  static final Set<String> _communesComposees = {
    for (final lot in communesParDepartement.values)
      for (final k in lot.split('\n'))
        if (k.contains(' ')) k,
  };

  static final RegExp _motBrut = RegExp("[\\wÀ-ÿ'’-]+");

  /// P2-440 : vrai si les mots qui commencent en [debut] forment, en les prenant
  /// deux à six, le nom d'une grande commune (« LE HAVRE ») ou d'une commune
  /// composée du référentiel (« LE PUY EN VELAY », « LA ROCHE-SUR-YON »), avec
  /// ou sans les particules du début : la particule en fait alors partie, le
  /// nom n'est pas prolongé (repris de #793 : le garde-fou ne couvrait que les
  /// communes de 100 000 habitants). Les communes d'un seul mot sont lues par
  /// [_lieuxEtServicesApresParticule], car beaucoup sont aussi des patronymes
  /// (« LE BLANC »).
  static bool _commenceParUneCommune(String text, int debut) {
    // Mémorisé par texte et par position : la même position est relue par les
    // quatre branches de la règle (coût, 3e reprise de #793).
    if (!identical(_communeTexte, text)) {
      _communeTexte = text;
      _communeMemo.clear();
    }
    return _communeMemo[debut] ??= _lireCommune(text, debut);
  }

  static String? _communeTexte;
  static final Map<int, bool> _communeMemo = {};

  /// Premiers mots de toutes les communes lues par [_lireCommune] (articles
  /// compris) : un début de fenêtre absent d'ici ne peut pas ouvrir une commune,
  /// ce qui évite de composer et normaliser les fenêtres de six mots.
  static final Set<String> _premiersMotsCommunes = {
    'LE', 'LA', 'LES', 'L', //
    for (final k in communesGrandes) k.split(' ').first,
    for (final k in _communesComposees) k.split(' ').first,
  };

  static bool _lireCommune(String text, int debut) {
    final mots = <String>[];
    var i = debut;
    for (var n = 0; n < 6; n++) {
      final m = _motBrut.matchAsPrefix(text, i);
      if (m == null) break;
      mots.add(m.group(0)!);
      final e = _ecart.matchAsPrefix(text, m.end);
      if (e == null) break;
      i = e.end;
    }
    for (var k = 0; k < mots.length; k++) {
      if (k > 0 && !_particulesCapitales.contains(mots[k - 1])) break;
      if (!_premiersMotsCommunes
          .contains(_cleCommune(mots[k]).split(' ').first)) {
        continue;
      }
      for (var n = k + 1; n <= mots.length; n++) {
        final cle = _cleCommune(mots.sublist(k, n).join(' '));
        if (n - k >= 2 && communesGrandes.contains(cle)) return true;
        final jetons = cle.split(' ');
        final sansArticle = jetons.length > 1 &&
                const {'LE', 'LA', 'LES', 'L'}.contains(jetons.first)
            ? jetons.sublist(1)
            : jetons;
        if (sansArticle.length >= 2 &&
            _communesComposees.contains(sansArticle.join(' '))) {
          return true;
        }
      }
    }
    return false;
  }

  /// P2-440 : fin du nom qui commence en [debut] par une à trois particules en
  /// capitales (« DE FABRE », « DE LA ROCHE ») suivies d'un mot en capitales
  /// qui peut être un patronyme, ou `null`. Blancs horizontaux seulement.
  static int? _finParticuleCapitales(String text, int debut) {
    if (!Interrupteurs.regleParticule) return null;
    var i = debut;
    var nb = 0;
    var derniere = '';
    while (nb < 3) {
      final p = _particuleCapitalesMot.matchAsPrefix(text, i);
      if (p == null) break;
      derniere = p.group(0)!;
      final ecart = _ecart.matchAsPrefix(text, p.end);
      if (ecart == null) return null;
      i = ecart.end;
      nb++;
    }
    if (nb == 0 || _commenceParUneCommune(text, debut)) return null;
    final mot = _capitalizedWord.matchAsPrefix(text, i);
    // P2-457 : la particule qui touche le mot décide de la tolérance.
    if (mot == null ||
        !_motCapitalesPatronyme(mot.group(0)!,
            tolereHomonyme: _particuleOuvreHomonyme(derniere))) {
      return null;
    }
    return mot.end;
  }

  /// Motifs « particules juste avant » déjà compilés (clé : les formes).
  static final Map<String, RegExp> _avantParticule = {};

  /// P2-440 : début du nom quand le patronyme [debut, fin) est précédé d'une à
  /// trois particules en capitales (« LE GALL »), ou `null`. [titreParticules] :
  /// les particules (en minuscules, dans l'ordre) de la première mention en
  /// capitales qui a établi ce patronyme (« Claire DE FABRE » : `['de']`) ; ses
  /// mentions suivantes (« De Fabre », « Van Der Berg ») portent alors aussi leur
  /// particule en casse de titre, que `main` masquait par accident (la
  /// particule était prise pour le patronyme établi). Seules sont lues celles
  /// qui terminent la liste établie, dans l'ordre : l'article d'une phrase
  /// (« Le FABRE rappelle » après « DE FABRE ») n'est pas une particule
  /// (reprise de #793).
  static int? _debutParticuleCapitales(
    String text,
    int debut,
    int fin, {
    List<String>? titreParticules,
  }) {
    if (!Interrupteurs.regleParticule) return null;
    // P2-457 : un homonyme de lieu (« VAL ») n'est lu comme patronyme que si la
    // particule qui le touche est DE, DU ou DES (vérifié après la lecture).
    var homonyme = false;
    var proche = '';
    if (titreParticules == null) {
      final mot = text.substring(debut, fin);
      if (!_motCapitalesPatronyme(mot)) {
        if (!_estLieuPatronyme(mot) ||
            !_motCapitalesPatronyme(mot, tolereHomonyme: true)) {
          return null;
        }
        homonyme = true;
      }
    }
    var d = debut;
    for (var nb = 0; nb < 3; nb++) {
      final String formes;
      if (titreParticules == null) {
        formes = _particulesCapitales.join('|');
      } else {
        // La particule attendue est la plus proche du patronyme qui reste dans
        // la liste établie ; une particule qui n'y est pas arrête la lecture.
        final restant = titreParticules.length - nb;
        if (restant <= 0) break;
        final p = titreParticules[restant - 1];
        formes = '${p.toUpperCase()}|${p[0].toUpperCase()}${p.substring(1)}';
      }
      final re = _avantParticule.putIfAbsent(
        formes,
        () => RegExp("(?<![\\wÀ-ÿ'’-])(?:$formes)$_h+\$"),
      );
      final fen = d > 16 ? d - 16 : 0;
      final m = re.firstMatch(text.substring(fen, d));
      if (m == null) break;
      if (nb == 0) proche = m.group(0)!.trim();
      d = fen + m.start;
    }
    if (d == debut || _commenceParUneCommune(text, d)) return null;
    if (homonyme && !_particuleOuvreHomonyme(proche)) return null;
    return d;
  }

  /// P2-440 : patronyme d'un nom à particule en capitales lu en mots : prénom
  /// connu, particules, patronyme (« Claire DE FABRE ») ou particules, patronyme,
  /// prénom connu (« LE GALL Claire »). Le patronyme est le mot qui n'est pas une
  /// particule ; `null` sinon (les noms à deux mots gardent leur règle).
  static String? _patronymeAParticuleCapitales(List<String> mots) =>
      _nomAParticuleCapitales(mots)?.$1;

  /// Comme [_patronymeAParticuleCapitales], avec les particules (en
  /// minuscules, dans l'ordre) qui le précèdent dans cette première mention.
  static (String, List<String>)? _nomAParticuleCapitales(List<String> mots) {
    if (!Interrupteurs.regleParticule) return null;
    if (mots.length < 3) return null;
    final premier = mots.first;
    final dernier = mots.last;
    if (_looksLikeKnownFirstName(premier) &&
        !_particulesCapitales.contains(premier) &&
        mots.sublist(1, mots.length - 1).every(_particulesCapitales.contains) &&
        _motCapitalesPatronyme(dernier,
            tolereHomonyme: _particuleOuvreHomonyme(mots[mots.length - 2]))) {
      return (
        dernier,
        [for (final p in mots.sublist(1, mots.length - 1)) p.toLowerCase()],
      );
    }
    if (_looksLikeKnownFirstName(dernier) &&
        !_particulesCapitales.contains(dernier) &&
        _particulesCapitales.contains(premier) &&
        mots.sublist(0, mots.length - 2).every(_particulesCapitales.contains) &&
        _motCapitalesPatronyme(mots[mots.length - 2],
            tolereHomonyme: _particuleOuvreHomonyme(mots[mots.length - 3]))) {
      return (
        mots[mots.length - 2],
        [for (final p in mots.sublist(0, mots.length - 2)) p.toLowerCase()],
      );
    }
    return null;
  }

  /// Sigles de structure qu'un patronyme peut porter (« Mas », « Fam »),
  /// reconnus en capitales seulement : les mots-clés d'établissement qui sont
  /// eux-mêmes des sigles (P2-439).
  static final Set<String> _siglesPortables = {
    for (final k in etablissementKeywords)
      if (k == k.toUpperCase() && RegExp(r'^[A-Z]{2,5}$').hasMatch(k)) k,
  };

  /// Ce qui, derrière un sigle, en fait le début d'un nom d'établissement (« MAS
  /// Les Tilleuls », « MAS des Tilleuls », « MAS de la Roche », « MAS au Bois
  /// Joli », « MAS sur Ognon », « MAS « Les Tilleuls » ») et non un patronyme :
  /// un mot capitalisé (chiffres romains compris), un article de nom propre, un
  /// trait d'union, une apostrophe d'élision (« d'Ognon », « l'Étang »), un
  /// connecteur de lieu suivi d'un mot capitalisé, ou un guillemet ouvrant.
  /// Reprise 1 (sonde #777) : la première version ne connaissait que la
  /// majuscule, les articles et le trait d'union ; l'établissement que `main`
  /// reconnaissait derrière « au / aux / en / sur » ou des guillemets chevauchait
  /// alors le nom et faisait repasser en clair civilité et prénom, ou la fin de
  /// l'établissement. La liste suit la grammaire de `EtablissementDetector`
  /// (connecteurs, guillemets) ; le filet de [_sigleTouchePar] couvre ce
  /// que cette liste oublierait.
  ///
  /// Sans `^` : lu avec `matchAsPrefix(text, fin)` (P2-452, voir
  /// [_motCapitaliseSuit]).
  static final RegExp _suiteDEtablissement = RegExp(
    '(?:-'
    '|$_h*["\u00AB\u201C\u2018\u2039\u201E]'
    '|$_h+(?:'
    '(?:de|du|des|la|le|les)(?![\\wÀ-ÿ])'
    '|[dl][\'\u2019]'
    '|(?:au|aux|en|sur|sous|l\u00E8s|lez)$_h+[A-ZÀ-Þ]'
    '|[\'\u2019][A-ZÀ-Þ]'
    '|[A-ZÀ-Þ]))',
  );

  /// Détecteurs dont une entité sur le sigle change la résolution des
  /// chevauchements : établissement (« MAS sur Ognon »), adresse (« CH » est
  /// aussi « chemin » : « CH en congé⏎70000 Vesoul » est une adresse pour
  /// `AdresseDetector`), puis les formes à valeur propre.
  static const List<EntityDetector> _voisinsDuSigle = [
    EtablissementDetector(),
    AdresseDetector(),
    EmailDetector(),
    TelephoneDetector(),
    IdentifiantDetector(),
  ];

  /// Filet (reprise 1, décision du pilote ; étendu en reprise 2) : vrai si une
  /// entité d'un autre détecteur ([_voisinsDuSigle]) touche l'empan COMPLET que
  /// la règle produirait `[debut, fin)` (civilité + prénom + sigle) sur le même
  /// texte. Reprise 2 (sonde #777, 2e passage) : la première version ne
  /// regardait que le sigle ; or « 12 rue du M » (adresse) ou « Clinique M »
  /// (établissement) finissent sur la civilité abrégée « M. » : sur `main` cette
  /// entité l'emporte sur « M. Paul », et le nom allongé jusqu'au sigle, plus
  /// long, l'emportait à son tour et laissait en clair le DÉBUT de l'adresse ou
  /// de l'établissement. Toute entité voisine sur l'empan entier : sortie de
  /// `main`. La règle du sigle ne s'applique alors pas : la sortie reste celle de
  /// `main`, plutôt que de laisser le chevauchement faire perdre un caractère
  /// que `main` masquait (le nom allongé jusqu'au sigle gagne ou perd contre
  /// l'entité voisine selon sa longueur). Corriger le mécanisme (le
  /// chevauchement) et non la liste des suites (la garde) : toute suite que la
  /// garde ignorerait encore tombe ici. Sans cet appel, aucune lecture de plus :
  /// il n'a lieu que lorsque la règle du sigle allait s'appliquer.
  static bool _sigleTouchePar(String text, int debut, int fin) {
    if (Interrupteurs.filetEnCours) return false;
    // Les voisins relisent le texte ENTIER à chaque appel : sur un long texte
    // plein de noms à particule, cela coûtait un temps quadratique (3e reprise
    // de #793 : × 72 à 16 Kio). Ils sont purs : leurs empans sont calculés une
    // fois par texte (même objet) et relus ensuite.
    var debuts = _debutsVoisins;
    var finsMax = _finsMaxVoisins;
    if (debuts == null ||
        finsMax == null ||
        !identical(_empansVoisinsTexte, text)) {
      final lus = memoire<(List<int>, List<int>)>(
          'sigle', text, () => _lisEmpansVoisinsDuSigle(text),
          empreinte: (r) => '${r.$1} ${r.$2}', repere: (r) => r.$1);
      debuts = lus.$1;
      finsMax = lus.$2;
      _debutsVoisins = debuts;
      _finsMaxVoisins = finsMax;
      _empansVoisinsTexte = text;
    } else {
      depend(debuts);
    }
    // Nombre d'empans qui commencent avant `fin` : parmi eux, un seul qui finit
    // après `debut` suffit, donc la plus grande fin du préfixe.
    var bas = 0;
    var haut = debuts.length;
    while (bas < haut) {
      final milieu = (bas + haut) >> 1;
      if (debuts[milieu] < fin) {
        bas = milieu + 1;
      } else {
        haut = milieu;
      }
    }
    return bas > 0 && finsMax[bas - 1] > debut;
  }

  /// Débuts triés des empans que les voisins du sigle lisent dans [text], et
  /// plus grande fin jusqu'à chaque rang.
  static (List<int>, List<int>) _lisEmpansVoisinsDuSigle(String text) {
    final empans = <(int, int)>[];
    Interrupteurs.filetEnCours = true;
    try {
      for (final d in _voisinsDuSigle) {
        for (final e in d.detect(text)) {
          empans.add((e.start, e.end));
        }
      }
    } finally {
      Interrupteurs.filetEnCours = false;
    }
    // Coût linéaire en nombre d'occurrences (P2-452) : relire la liste
    // entière à chaque appel coûtait un temps quadratique (« Mme Claire MAS »
    // répété : 1 s à 256 Kio, 9 s à 512 Kio). Triée par début, avec la plus
    // grande fin des empans qui précèdent : « un empan touche [debut, fin) »
    // devient une recherche dichotomique et une comparaison.
    empans.sort((a, b) => a.$1 - b.$1);
    final debuts = List<int>.filled(empans.length, 0);
    final finsMax = List<int>.filled(empans.length, 0);
    var maxFin = -1;
    for (var i = 0; i < empans.length; i++) {
      debuts[i] = empans[i].$1;
      if (empans[i].$2 > maxFin) maxFin = empans[i].$2;
      finsMax[i] = maxFin;
    }
    return (debuts, finsMax);
  }

  /// Empans des voisins du sigle pour [_empansVoisinsTexte], vidés à la fin de
  /// [detect] (aucun texte conservé entre deux appels).
  static List<int>? _debutsVoisins;

  /// Plus grande fin des empans de [_debutsVoisins] jusqu'à chaque rang.
  static List<int>? _finsMaxVoisins;
  static String? _empansVoisinsTexte;

  /// P2-439 (décision 77) : fin du sigle de structure qui suit immédiatement un
  /// prénom connu [prenom] (un seul mot, déjà reconnu derrière une civilité),
  /// ou `null`. Une seule règle : prénom connu + sigle en capitales, collés par
  /// des blancs sans saut de ligne, et rien derrière qui ouvre un nom
  /// d'établissement. Sur `main` le sigle restait en clair : le motif de
  /// civilité refuse tout mot-clé d'établissement comme patronyme. Un sigle
  /// sans prénom devant (« Mme MAS ») ou derrière une virgule n'est pas touché.
  /// Réservé aux tests (prouver le filet seul) : jamais à `false` en production.
  static bool get gardeSuiteActive => Interrupteurs.gardeSuite;
  static set gardeSuiteActive(bool v) => Interrupteurs.gardeSuite = v;

  static int? _finSigleCommePatronyme(
    String text,
    String prenom,
    int debut,
    int fin,
  ) {
    if (prenom.contains(_ecart) || !_looksLikeKnownFirstName(prenom)) {
      return null;
    }
    final ecart = _ecart.matchAsPrefix(text, fin);
    if (ecart == null) return null;
    final mot =
        RegExp('[A-Z]{2,5}(?![\\wÀ-ÿ-])').matchAsPrefix(text, ecart.end);
    if (mot == null || !_siglesPortables.contains(mot.group(0)!)) return null;
    if (gardeSuiteActive &&
        _suiteDEtablissement.matchAsPrefix(text, mot.end) != null) {
      return null;
    }
    if (_sigleTouchePar(text, debut, mot.end)) return null;
    return mot.end;
  }

  /// Mots de service ou d'usage (sans accent, en minuscules) qu'une liste de
  /// patronymes ne contient jamais : ils sont des mots du document (« FABRE,
  /// Chambre 12 », « FABRE, URGENT »), pas des noms de personnes (P2-429).
  static const Set<String> _motsDUsage = {
    'urgent', 'urgente', 'urgents', 'rappeler', 'rappel', 'vu', 'vue',
    'confidentiel', 'confidentielle', 'important', 'importante', 'mutuelle',
    'entree', 'sortie', 'ras', 'nb', 'pdf', 'todo', 'objet', 'note', 'notes',
    'compagnie', 'psychiatrie', 'geriatrie', 'cardiologie', 'pharmacie',
    'accueil', 'urgences', 'service', 'services', 'diabete', 'ref',
    'reference', 'presente', 'present', 'lit', 'chambre', 'secretariat',
    'direction', 'garde', 'nuit', 'permanence', 'retour', 'astreinte',
    'dossier', 'suivi', 'famille', 'cordialement', 'bonjour', //
  };

  /// Sigles de structure et d'organisme en capitales que [_isExcludedAcronym]
  /// ne connaît pas toujours (« FABRE, SAVS, SESSAD », « CMP », « ARS »).
  static const Set<String> _siglesDeStructure = {
    'CMP', 'CATTP', 'SAVS', 'SAMSAH', 'SESSAD', 'ARS', 'CPAM', 'SAMU', 'SMUR',
    'ESAT', 'MAS', 'FAM', 'EHPAD', 'IME', 'ITEP', 'MDPH', 'CAF', 'CHU', 'CH',
    'HDJ', 'UMD', 'USIC', 'SSR', 'SSIAD', 'CMPP', 'CAMSP', 'CRP', 'UHCD', //
  };

  static final RegExp _virguleDeListe = RegExp('$_h*,$_h*');
  static final RegExp _liaisonDeListe = RegExp('$_h+(?:et|ou)$_h+');
  static final RegExp _nombreDevant = RegExp('$_h*\\.?$_h*\\d');

  /// Énumération derrière un patronyme établi (P2-429, décision 77) :
  /// « FABRE, COSTA sont venus », « FABRE, COSTA et VERDIER sont cités ».
  ///
  /// Une seule règle : après une mention seule d'un patronyme déjà établi, une
  /// virgule introduit la liste (« Martin et Associés » n'en est pas une), puis
  /// virgule, « et » ou « ou ». Chaque élément est un mot capitalisé que rien
  /// ne désigne comme autre chose : ni prénom, ni sigle ou mot d'établissement
  /// ou de structure, ni type de voie (« Martin, Rue de Paris »), ni grande
  /// commune, ni mot d'usage, de statut ou de cadre (« Merci », « URGENT »),
  /// ni mot suivi d'un nombre (abréviation de voie) ou d'un autre mot
  /// capitalisé (nom d'établissement, titre). La liste s'arrête au premier
  /// élément refusé, sans rien retirer de ce que `main` masquait. Un élément
  /// retenu devient un patronyme établi pour les mentions qui le suivent.
  /// Confiance 0.5 : la preuve est la seule position dans la liste.
  static void _enumeration(
    String text,
    int fin,
    _Reserve claimed,
    List<DetectedEntity> results,
    Set<String> knownSurnames,
  ) {
    var premier = true;
    for (var i = 0; i < 6; i++) {
      final sep = _virguleDeListe.matchAsPrefix(text, fin) ??
          (premier ? null : _liaisonDeListe.matchAsPrefix(text, fin));
      if (sep == null) return;
      final mot = _capitalizedWord.matchAsPrefix(text, sep.end);
      if (mot == null) return;
      final valeur = mot.group(0)!;
      final bas = valeur.toLowerCase();
      if (claimed.overlaps(mot.start, mot.end) ||
          valeur.runes.length < 2 ||
          _isExcludedAcronym(valeur) ||
          _looksLikeKnownFirstName(valeur) ||
          RegExp('^(?:$_debutsDePhrase|$_avantVirgule)\$').hasMatch(valeur) ||
          _motsCadreCapitales.contains(valeur.toUpperCase()) ||
          _typesDeVoie.contains(bas) ||
          _motsDeStructure.contains(bas) ||
          _motsDUsage.contains(_foldAccents(bas)) ||
          _siglesDeStructure.contains(valeur.toUpperCase()) ||
          !_motDeContexteEstUnNom(valeur, exclureCommunes: true) ||
          _nombreDevant.matchAsPrefix(text, mot.end) != null ||
          _suiteCapitalisee(text, mot.end)) {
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
      claimed.add(mot.start, mot.end);
      if (!repriseEcartee(bas)) knownSurnames.add(bas);
      fin = mot.end;
      premier = false;
    }
  }

  /// Un mot capitalisé ou une particule suit [fin] après des blancs : le mot
  /// précédent est le début d'un nom plus long (établissement, titre).
  static bool _suiteCapitalisee(String text, int fin) {
    final ecart = RegExp('$_h+').matchAsPrefix(text, fin);
    if (ecart == null) return false;
    return _uniteAt.matchAsPrefix(text, ecart.end) != null;
  }

  /// [value] sans sa civilité ni son titre de tête (P2-960).
  static String sansCivilite(String value) {
    final words = value.trim().split(RegExp(r'\s+'));
    return words.length > 1 &&
            (estCiviliteDeGenre(words.first) ||
                _titresProfessionnels.contains(words.first))
        ? value.trim().substring(words.first.length).trim()
        : value.trim();
  }

  /// Patronyme d'un « Prénom I. Nom » (P2-1040), lu seulement quand
  /// [patronymeEtabli] ne trouve rien. Le dossier le garde à part : il complète
  /// la lecture d'une pièce suivante, il ne la remplace jamais.
  /// Une civilité (0,9) est un indice à elle seule ; « K.Quorvaux » collé se
  /// lit comme « K. Quorvaux ».
  static String? patronymeCentral(String value, double confidence) {
    if (confidence != 0.6 && confidence != 0.9) return null;
    var mots = value
        .trim()
        .replaceAllMapped(_initialeCollee, (m) => '${m[0]} ')
        .split(RegExp(r'\s+'));
    if (mots.length > 1 &&
        (estCiviliteDeGenre(mots.first) ||
            _titresProfessionnels.contains(mots.first))) {
      mots = mots.sublist(1);
    }
    return _patronymeApresInitialeCentrale(mots,
        sousCivilite: confidence == 0.9);
  }

  /// Mots qui ouvrent une phrase de transmission (P2-1748). Comparés tels
  /// qu'écrits : « VU » en capitales suit la convention « NOM Prénom ».
  static const Set<String> _tetesDeTransmission = {
    'Vu', 'Vue', 'Revu', 'Revue', 'Reçu', 'Reçue', 'Appelé', 'Appelée', //
    'Rdv', 'RDV', 'Patient', 'Patiente',
  };

  /// P2-1748 : « Vu Lucie Talnedon » est un seul nom, dont rien n'établissait
  /// le patronyme. Le troisième mot est repris, sans rien démasquer : « Vu »
  /// est aussi un patronyme. Un mot d'usage derrière le prénom (« Vu Julie
  /// Infirmière ») n'est jamais repris.
  static String? _apresMotDeTete(double confidence, List<String> mots) {
    if (confidence != 0.6 || mots.length != 3) return null;
    if (!_tetesDeTransmission.contains(mots[0])) return null;
    final nom = mots[2];
    if (!_looksLikeKnownFirstName(mots[1]) || _looksLikeKnownFirstName(nom)) {
      return null;
    }
    final plat = _plat(nom);
    if (_estMotEcarte(nom) ||
        _estMotDeService(nom) ||
        estMotCourant(plat) ||
        nomsCommunsSujet.contains(plat) ||
        _suitesDeTransmission.contains(plat) ||
        communesGrandes.contains(nom.toUpperCase()) ||
        communesGrandes.contains(plat.toUpperCase())) {
      return null;
    }
    return repriseEcartee(nom) ? null : nom;
  }

  /// Ce qui suit souvent le prénom dans une transmission sans être son nom, et
  /// qu'aucune liste ci-dessus ne connaît. Sans accent.
  static const Set<String> _suitesDeTransmission = {
    'present', 'presente', 'ne', 'nee', 'retour', 'midi', 'domicile', //
    'batiment', 'cardiologie', 'pediatrie',
  };

  /// Patronyme (casse d'origine) qu'une entité `nom` déjà détectée établit
  /// sans ambiguïté, ou `null` (P2-14). Sert à amorcer les documents suivants
  /// d'un dossier. [value] peut commencer par une civilité de genre
  /// (« Mme Nadia Costa », P2-343), qui est écartée. Retient : un mot après une civilité
  /// (confiance 0.9) et un couple de deux mots dont **un seul** est un prénom
  /// connu (confiance 0.6). Un prénom seul, un mot isolé ou un couple dont
  /// aucun ou les deux mots sont des prénoms n'établissent rien.
  static String? patronymeEtabli(String value, double confidence) {
    try {
      return _lisPatronymeEtabli(value, confidence);
    } finally {
      // P2-1195 : appelé aussi hors d'une lecture (apprentissage du dossier).
      _motsPatronymes.clear();
    }
  }

  static String? _lisPatronymeEtabli(String value, double confidence) {
    var words = value.trim().split(RegExp(r'\s+'));
    if (words.length > 1 &&
        (estCiviliteDeGenre(words.first) ||
            _titresProfessionnels.contains(words.first))) {
      words = words.sublist(1);
    }
    final name = words.join(' ');
    // P2-1063 : « MME VAN DER X », et « SA FEMME L’X » (second nom, 0,7),
    // établissent le nom composé entier quand rien d'autre n'en sort. Clé
    // marquée : voir [_marqueCompose].
    final compose =
        confidence == 0.9 || confidence == 0.7 ? _nomComposeEnTete(name) : null;
    // P2-1073 : de même un second nom simple en capitales (0,7).
    final entier = compose == name && name == name.toUpperCase() ||
            confidence == 0.7 && _estNomSimpleAppris(name)
        ? '$_marqueCompose$name'
        : null;
    if (confidence == 0.7) return entier;
    if (confidence == 0.9) {
      if (_nomEnAux(words) case final nom?) return nom;
      final appris = _extractSurname(confidence, name);
      final avantLeVerbe = _nomAvantVerbe(words);
      if (appris != null) {
        // P2-1072 : le patronyme en plus, rien de moins (voir [_cleDEtat]).
        return avantLeVerbe != null && appris == words[1]
            ? '$avantLeVerbe$_sepEtat$appris'
            : appris;
      }
      // Sans repli sur la liaison que le dossier apprend déjà de ce nom.
      return PrenomInseeDetector.patronymeALiaison(name) == null &&
              patronymeCentral(value, confidence) == null
          ? avantLeVerbe ?? entier ?? _seulApresPrenom(words)
          : null;
    }
    if (confidence == 0.6) {
      final aParticule = _patronymeAParticuleCapitales(words);
      if (aParticule != null) return _cleDEtat(aParticule, value);
    }
    if (_apresMotDeTete(confidence, words) case final nom?) return nom;
    if (confidence == 0.6 && words.length == 2) {
      final firstIsFirstName = _looksLikeKnownFirstName(words[0]);
      final secondIsFirstName = _looksLikeKnownFirstName(words[1]);
      if (firstIsFirstName == secondIsFirstName) return null;
      return firstIsFirstName ? words[1] : words[0];
    }
    return null;
  }

  /// P2-1106 : nom masqué derrière « Nom : », « Sa fille », « née » ou sous
  /// une formule de clôture, que [patronymeEtabli] ne retient pas (un mot seul,
  /// confiance 0,6 ou 0,7) : il partait en clair dans la pièce suivante. Rend le
  /// nom à reprendre **tel quel, avec sa capitale** (jamais comme amorce des
  /// détecteurs), ou `null`. [start] et [end] situent l'entité dans [text].
  static String? patronymeDeVoie(
      String text, int start, int end, String value) {
    // P2-1208 : « Quorvaux J. » porte sa preuve dans sa forme.
    if (patronymeDevantInitiale(value) case final nom?) return nom;
    final nom = sansCivilite(value);
    final mots = nom.split(RegExp(r'[ \t\u00A0\u202F]+'));
    final dernier = mots.last;
    if (mots
            .take(mots.length - 1)
            .any((m) => !_particulesDeVoie.contains(m.toLowerCase())) ||
        !_formeDeNomDeVoie.hasMatch(dernier)) {
      return null;
    }
    final cle = _foldAccents(dernier.toLowerCase());
    final bas = dernier.toLowerCase();
    if (_jamaisAvantVerbe(dernier) ||
        _motsDeRole.contains(cle) ||
        _suffixesDeMetier.hasMatch(cle) ||
        _courantsSurUneVoie.contains(cle) ||
        MetierPatronymeDetector.motsNonPatronymes
            .contains(cle.replaceAll('’', "'")) ||
        estMotNeutre(bas) ||
        verbesDeConsigne.contains(bas) ||
        estVerbeConjugue(bas) ||
        (dernier == dernier.toUpperCase() && estSigleExclu(dernier))) {
      return null;
    }
    // P2-1086 : la particule d'un nom double n'est jamais apprise (« DOS »
    // est aussi le dos).
    if (mots.length == 1 &&
        _ouvrentUnNomDouble.contains(dernier) &&
        _precedeUnNom(text, end)) {
      return null;
    }
    return _estSurUneVoie(text, start, end) ||
            _estDerriereCiviliteBasDeCasse(text, start, dernier)
        ? nom
        : null;
  }

  /// P2-1769 : « mme X » est repris dans le même texte par
  /// [_nomsDerriereBasDeCasse] ; le dossier l'apprend aussi, sinon la pièce
  /// suivante l'enverrait en clair. Mêmes gardes que la lecture : il n'apprend
  /// que ce qu'elle reprend. « pr » veut aussi dire « pour » : écarté.
  static bool _estDerriereCiviliteBasDeCasse(
          String text, int start, String nom) =>
      _nomDerriereBasDeCasse(nom) &&
      _civiliteApprise
          .hasMatch(text.substring(start > 80 ? start - 80 : 0, start));

  /// La civilité, des initiales puis au plus un premier mot du nom
  /// (« mme Zelgof Quorvaux »). « dr » veut aussi dire « droit » et « DR »
  /// « direction régionale » : ils n'apprennent que derrière un mot qui
  /// annonce une personne, ou en tête de phrase.
  static final RegExp _civiliteApprise = RegExp(
    r'(?:(?<![\wÀ-ÿ.’/'
    r"'"
    r'-])(?:mlle|mme|mr)|(?:(?<=(?:^|[\n.!?…])[ \t\u00A0\u202F]*(?:[-•*][ \t]*)?)'
    r'|(?<=(?<![\wÀ-ÿ’'
    r"'"
    r'-])(?:[Pp]ar|[Aa]vec|[Aa]u|[Dd]u|[Ll]e|[Vv]oir|[Aa]ppeler)[ \t\u00A0\u202F]+))'
    r'(?:dr\.?|DR))'
    '$_h+(?:$_initiales){0,3}(?:$_unite$_h+)?\$',
  );

  /// P2-1208 : rend X quand [value] est « X I. » (un seul mot, puis une
  /// initiale) et que X peut être un patronyme : sans quoi « Quorvaux J. :
  /// pansement fait. Quorvaux dort. » laissait la seconde mention en clair. Un
  /// mot courant, un mot de rôle, un verbe, un prénom connu ou une chose qui
  /// porte une lettre (« Feuille B. ») ne sont jamais repris.
  static String? patronymeDevantInitiale(String value) {
    final m = _nomEtInitiale.firstMatch(value);
    if (m == null) return null;
    final nom = m[1]!;
    final bas = nom.toLowerCase();
    final cle = _foldAccents(bas);
    if (nom.length < 3 ||
        !_formeDeNomDeVoie.hasMatch(nom) ||
        _looksLikeKnownFirstName(nom) ||
        _jamaisAvantVerbe(nom) ||
        _motsDeRole.contains(cle) ||
        _suffixesDeMetier.hasMatch(cle) ||
        _courantsSurUneVoie.contains(cle) ||
        _portentUneLettre.contains(cle) ||
        vocabulaireCourant.contains(cle) ||
        MetierPatronymeDetector.motsNonPatronymes
            .contains(cle.replaceAll('’', "'")) ||
        nomsCommunsSujet.contains(cle) ||
        estMotNeutre(bas) ||
        verbesDeConsigne.contains(bas) ||
        estVerbeConjugue(bas) ||
        repriseEcartee(nom) ||
        (nom == nom.toUpperCase() && estSigleExclu(nom))) {
      return null;
    }
    return nom;
  }

  static final RegExp _nomEtInitiale = RegExp(
      '^([^\\s.]+)[ \\t\u00A0\u202F]+\\p{Lu}(?:\\.-\\p{Lu})?\\.\$',
      unicode: true);

  /// Choses qu'un écrit désigne par une lettre (« Feuille B. »).
  static final Set<String> _portentUneLettre = ('annexe salle lettre courrier '
          'compartiment feuille planning tableau carnet registre couloir lot '
          'bon classeur dossier casier porte bureau bloc zone aile box '
          'vitamine hepatite groupe fiche formulaire article chapitre page '
          'document note avis fiche bac sac boite carton etagere tiroir '
          'armoire chariot chambre lit table poste unite service secteur '
          'batiment pavillon entree sortie escalier ascenseur parking quai '
          'hall atelier magasin local cabine vestiaire guichet borne prise '
          'vanne clef cle badge code liste grille rang ligne colonne case '
          'onglet rubrique section partie volet phase etape niveau type '
          'categorie classe modele option plan schema photo figure point '
          'item piece cahier livret notice affiche panneau ecran imprimante '
          'ordinateur tablette telephone vehicule camion bus navette '
          'toilette reunion douche repas soin visite sieste gouter')
      .split(' ')
      .toSet();

  static bool _estSurUneVoie(String text, int start, int end) {
    // Fenêtre bornée (P2-50) : le libellé ou la parenté touche le nom.
    final avant = text.substring(start > 80 ? start - 80 : 0, start);
    final ligne = avant.substring(avant.lastIndexOf('\n') + 1);
    if (_parenteDeVoie.hasMatch(ligne) || _naissanceDeVoie.hasMatch(ligne)) {
      return true;
    }
    // Le libellé ouvre sa ligne : « Le nom : … » d'une phrase n'en est pas un.
    if ((start - ligne.length == 0 || text[start - ligne.length - 1] == '\n') &&
        _libelleNomDeVoie.hasMatch(ligne)) {
      return true;
    }
    // Signature : le nom finit sa ligne, sous une formule de clôture.
    final finDeLigne = text.indexOf('\n', end);
    if (text
        .substring(end, finDeLigne < 0 ? text.length : finDeLigne)
        .trim()
        .isNotEmpty) {
      return false;
    }
    final lignes = avant.trimRight().split('\n');
    final precedente = (ligne.trim().isEmpty ? lignes.last : ligne)
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'[ \t]*[,.!]+$'), '');
    return _formulesCloture.contains(precedente);
  }

  static final RegExp _formeDeNomDeVoie = RegExp(
      "^(?:[dlDL]['’])?[A-ZÀ-ÖØ-ÞŒ][A-Za-zÀ-ÖØ-öø-ÿŒœ'’-]*[A-Za-zÀ-ÖØ-öø-ÿŒœ]\$");

  static const Set<String> _particulesDeVoie = {
    'le', 'la', 'de', 'du', 'des', 'van', 'von', 'der', 'del', 'di', 'da', //
    'el', 'ben',
  };

  static final RegExp _parenteDeVoie = RegExp(
    r'(?<![\wÀ-ÿ])(?:sa|son|ma|mon)[ \t\u00A0\u202F]+'
    '(?:fille|fils|femme|mari|épouse|époux|sœur|soeur|frère|mère|père|'
    'compagne|compagnon|conjointe|conjoint|nièce|neveu|tante|oncle|'
    'petite-fille|petit-fils|voisine|voisin|amie|ami)'
    r'[ \t\u00A0\u202F]+$',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _naissanceDeVoie = RegExp(
    r'(?<![\wÀ-ÿ])(?:née|épouse|ép\.|veuve|divorcée|nom de jeune fille)'
    r'[ \t\u00A0\u202F]*:?[ \t\u00A0\u202F]*$',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _libelleNomDeVoie = RegExp(
    r'^[ \t\u00A0\u202F]*(?:[-•*>][ \t]*)?(?:nom'
    '(?:[ \t]+(?:de naissance|de famille|de jeune fille|d[\'’]usage|marital|'
    'du patient|de la patiente|du résident|de la résidente))?'
    // P2-1252 : « Patient : X », « Résidente : X ».
    r'|patient(?:e|\(e\))?|résident(?:e|\(e\))?)'
    r'[ \t\u00A0\u202F]*:[ \t\u00A0\u202F]*$',
    caseSensitive: false,
    unicode: true,
  );

  /// Mots qu'un formulaire, une parenté ou une signature porte à la place d'un
  /// nom : repris, ils disparaîtraient des pièces suivantes. Liste fermée, sans
  /// accent ; un mot absent est tenu pour un nom. Coût : un patronyme homonyme
  /// (« Juge ») n'est pas repris, comme avant P2-1106.
  static final Set<String> _courantsSurUneVoie = ('absent absente present '
          'presente agite agitee calme confus confuse douloureux douloureuse '
          'epuise epuisee fatigue fatiguee febrile stable souriant souriante '
          'triste opposant opposante somnolent somnolente refuse bien malade '
          'medecin infirmier infirmiere juge psychologue educateur educatrice '
          'veilleur veilleuse cuisinier cuisiniere secretaire pharmacien '
          'brancardier animateur animatrice comptable directeur directrice '
          'repas dejeuner diner gouter soupe compote puree yaourt pain cafe '
          'tisane dessert potage collation eau lever coucher marcher manger '
          'boire dormir sortir appeler prevenir surveiller noter classer '
          'signer envoyer attendre inconnu inconnue neant aucun aucune oui non '
          'confidentiel anonyme equipe service direction secretariat accueil '
          'famille '
          // Services, lieux et fonctions qui signent ou remplissent une case.
          'infirmerie pharmacie administration comptabilite restauration '
          'lingerie animation bureau mairie tribunal prefecture hopital '
          'clinique foyer residence unite pole cadre coiffeur pedicure '
          'dentiste ophtalmo cardio notaire avocat '
          // Réponses, états et formules.
          'decede decedee hospitalise hospitalisee transfere transferee sorti '
          'sortie rentre rentree parti partie venu venue content contente '
          'mecontent mecontente inquiet inquiete urgent important personnel '
          'divers autre rien suite voir ci-joint ok ras bientot merci bonjour '
          'cordialement '
          // Objets du courrier et moments.
          'bilan devis fiche liste planning horaire lieu entree repos conge '
          'maladie matin soir nuit midi lundi mardi mercredi jeudi vendredi '
          'samedi dimanche janvier fevrier avril juin juillet aout septembre '
          'octobre novembre decembre '
          // Objets et matériel d'un inventaire (« Nom : Fauteuil »).
          'fauteuil table lit chambre salle chaise lampe armoire matelas '
          'medicament medicaments traitement paracetamol doliprane vacances '
          'refus malvoyante malentendante diabetique aveugle sourde valide '
          'autonome mariee veuve celibataire divorcee retraite retraitee')
      .split(' ')
      .toSet();

  /// Mots grammaticaux et noms communs qu'une civilité peut précéder devant un
  /// verbe : « MME NE DORT PAS. » apprenait « NE », et « Il ne faut pas la
  /// lever. » perdait sa négation dans la pièce suivante (décision 295).
  static bool _jamaisAvantVerbe(String nom) {
    final cle = _foldAccents(nom.toLowerCase());
    return _grammaticauxAvantVerbe.contains(cle) ||
        nomsCommunsSujet.contains(cle);
  }

  /// P2-1105 : mots grammaticaux que le dossier apprend quand un patronyme
  /// s'écrit ainsi (« Sans », « Deux », « Pas »), et qui ne sont repris qu'avec
  /// une capitale qui parle (voir [repriseRefusee]). Les particules (« de »,
  /// « la », « les ») n'y sont pas : sans elles, « DE LA TOUR » repris d'une
  /// pièce à l'autre serait moins masqué.
  static const Set<String> _motsGrammaticaux = {
    'actuellement', 'afin', 'ainsi', 'alors', 'apres', 'assez', 'au', //
    'aucun', 'aucune', 'aussi', 'aussitot', 'autant', 'aux', 'avant', //
    'avec', 'beaucoup', 'bien', 'bientot', 'car', 'ce', 'celle', 'celles', //
    'celui', 'cependant', 'certaines', 'certains', 'ces', 'cet', 'cette', //
    'ceux', 'chacun', 'chacune', 'chaque', 'chez', 'cinq', 'combien', //
    'comme', 'comment', 'contre', 'dans', 'davantage', 'deja', 'demain', //
    'depuis', 'desormais', 'deux', 'donc', 'dont', 'dorenavant', //
    'doucement', 'egalement', 'elle', 'elles', 'en', 'encore', 'enfin', //
    'ensemble', 'ensuite', 'entre', 'envers', 'environ', 'et', 'eux', //
    'guere', 'hier', 'hors', 'ici', 'il', 'jamais', 'je', 'jusque', //
    'laquelle', 'lentement', 'lequel', 'lesquels', 'leur', 'leurs', //
    'longtemps', 'lors', 'lorsque', 'lui', 'maintenant', 'mais', 'malgre', //
    'me', 'meme', 'memes', 'mes', 'mieux', 'moins', 'mon', 'ne', //
    'neanmoins', 'ni', 'non', 'nos', 'nous', 'on', 'ou', 'oui', 'outre', //
    'par', 'parce', 'parfois', 'parmi', 'partout', 'pas', 'pendant', 'peu', //
    'plus', 'plusieurs', 'plutot', 'pour', 'pourquoi', 'pourtant', //
    'presque', 'puis', 'puisque', 'quand', 'quasi', 'quasiment', 'quatre', //
    'que', 'quelque', 'quelquefois', 'quelques', 'qui', 'quoi', 'quoique', //
    'rarement', 'rien', 'sa', 'sans', 'sauf', 'se', 'selon', 'ses', //
    'seule', 'seulement', 'si', 'sinon', 'son', 'sous', 'souvent', 'sur', //
    'surtout', 'ta', 'tantot', 'tard', 'te', 'tellement', 'tot', //
    'toujours', 'tous', 'tout', 'toute', 'toutes', 'tres', 'trois', 'trop', //
    'tu', 'un', 'une', 'uniquement', 'vers', 'vite', 'voici', 'voila', //
    'vos', 'vous', 'vraiment', //
  };

  /// Mots grammaticaux qui sont aussi un patronyme d'au moins 30 naissances au
  /// fichier INSEE des noms : tout en capitales, une particule voisine ne suffit
  /// pas à écarter leur reprise (« DOSSIER DE SANS », « VOIR DEUX LE 12 »).
  /// Exclus : « pour » (« RÉGLÉ POUR LA NUIT ») et les négations (« PAS DE SEL »,
  /// « PLUS DE VIANDE »), dont dépend une consigne.
  static const Set<String> _grammaticauxAttestes = {
    'assez', 'au', 'autant', 'beaucoup', 'bien', 'car', 'ce', 'celle', //
    'celles', 'ces', 'cette', 'chacun', 'cinq', 'comme', 'comment', //
    'contre', 'dans', 'deja', 'demain', 'depuis', 'desormais', 'deux', //
    'dont', 'doucement', 'elle', 'elles', 'guere', 'hors', //
    'lentement', 'leur', 'leurs', 'lui', 'maintenant', 'mais', 'meme', //
    'memes', 'mieux', 'moins', 'mon', 'nos', 'nous', 'on', //
    'ou', 'oui', 'outre', 'parce', 'partout', 'pendant', 'peu', //
    'plutot', 'puis', 'quatre', 'quoi', 'rien', 'sa', 'sans', //
    'selon', 'son', 'sous', 'souvent', 'sur', 'ta', 'tantot', 'tard', //
    'te', 'tot', 'tous', 'tout', 'tres', 'trois', 'tu', 'un', 'une', //
    'vers', 'vite', 'vos',
  };

  /// Particules : voisines grammaticales, sans être elles-mêmes écartées.
  static const Set<String> _particulesVoisines = {
    'a', 'd', 'de', 'des', 'du', 'l', 'la', 'le', 'les', //
  };

  /// Infinitifs des consignes de soin. Liste fermée : une terminaison en
  /// « -er » désignerait aussi « BERGER » ou « MERCIER ».
  static const Set<String> _infinitifsDeConsigne = {
    'alimenter', 'aller', 'arreter', 'asseoir', 'assoir', 'attacher', //
    'attendre', 'boire', 'bouger', 'changer', 'contenir', 'contrarier', //
    'coucher', 'couper', 'crier', 'deplacer', 'descendre', 'donner', //
    'dormir', 'doucher', 'enlever', 'entrer', 'faire', 'fermer', 'forcer', //
    'fumer', 'habiller', 'hydrater', 'insister', 'installer', 'isoler', //
    'laisser', 'laver', 'lever', 'manger', 'marcher', 'mettre', //
    'mobiliser', 'monter', 'oublier', 'ouvrir', 'parler', 'peser', //
    'porter', 'prendre', 'rester', 'retirer', 'reveiller', 'servir', //
    'sortir', 'stimuler', 'toucher', 'tourner', 'transferer', 'venir', //
  };

  /// « SANS SEL » : compléments de « sans » dans une consigne.
  static const Set<String> _complementsDeSans = {
    'aide', 'gluten', 'lactose', 'sel', 'sucre', //
  };

  static String _cleGrammaticale(String mot) => _foldAccents(mot.toLowerCase())
      .replaceAll(RegExp(r'\p{M}', unicode: true), '');

  /// P2-1105 : vrai si [mot] est un mot grammatical.
  static bool estGrammatical(String mot) =>
      _motsGrammaticaux.contains(_cleGrammaticale(mot));

  static const Set<String> _grammaticauxAvantVerbe = {
    'actuellement', 'ainsi', 'alors', 'assez', 'au', 'aucun', 'aucune', //
    'aussi', 'aux', 'avec', 'bien', 'car', 'ce', 'celle', 'celles', //
    'celui', 'cependant', 'ces', 'cet', 'cette', 'ceux', 'chacun', //
    'chacune', 'chez', 'comme', 'dans', 'de', 'deja', 'demain', 'depuis', //
    'des', 'donc', 'dont', 'du', 'egalement', 'elle', 'elles', 'en', //
    'encore', 'enfin', 'ensuite', 'et', 'eux', 'hier', 'il', 'jamais', //
    'je', 'la', 'laquelle', 'le', 'lequel', 'les', 'lesquels', 'leur', //
    'leurs', 'lui', 'maintenant', 'mais', 'me', 'mes', 'mieux', 'moins', //
    'mon', 'ne', 'neanmoins', 'ni', 'non', 'nos', 'nous', 'on', 'ou', //
    'par', 'parfois', 'pas', 'peu', 'plus', 'plutot', 'point', 'pour', //
    'pourtant', 'presque', 'puis', 'quasi', 'que', 'qui', 'quoi', //
    'rarement', 'sa', 'sans', 'se', 'ses', 'seule', 'si', 'son', 'sous', //
    'souvent', 'stagiaire', 'sur', 'surtout', 'ta', 'tantot', 'te', //
    'toujours', 'tous', 'tout', 'toute', 'toutes', 'tres', 'trop', 'tu', //
    'un', 'une', 'vers', 'veuve', 'voisine', 'vos', 'vous', 'vraiment', //
  };

  /// P2-1162 : « MME QUORVAUX EST LÀ » : la civilité désigne QUORVAUX, mais la
  /// mention a avalé la suite, et la terminaison « -aux » écarte ce mot de
  /// l'apprentissage en minuscules (`NomMinusculesDetector`, « -aux » d'un
  /// adjectif : « LOCAUX »). Rend le premier mot de [mots] (la mention sans sa
  /// civilité) qui n'est pas un prénom, s'il est en capitales, finit par
  /// « AUX », n'est pas un mot courant et précède d'autres mots. Un mot seul
  /// (« MME QUORVAUX. ») est déjà appris par ailleurs.
  static String? _nomEnAux(List<String> mots) {
    var i = 0;
    while (i < mots.length - 1 && _looksLikeKnownFirstName(mots[i])) {
      i++;
    }
    if (i >= mots.length - 1) return null;
    final nom = mots[i];
    if (nom.length < 4 ||
        !nom.endsWith('AUX') ||
        nom != nom.toUpperCase() ||
        !_nomSimpleCapitales.hasMatch(nom) ||
        _motsCourantsEnAux.contains(_foldAccents(nom.toLowerCase())) ||
        !_estSecondNomEnCapitales(nom) ||
        repriseEcartee(nom)) {
      return null;
    }
    return nom;
  }

  /// Noms communs et adjectifs en « -aux » d'un écrit de soin ou de bureau,
  /// sans accents. Liste fermée : un mot absent est tenu pour un nom quand une
  /// civilité le désigne.
  static final Set<String> _motsCourantsEnAux = ('travaux journaux locaux '
          'animaux chevaux hopitaux tribunaux bureaux bocaux canaux signaux '
          'metaux mineraux vegetaux cristaux capitaux materiaux coraux '
          'vitraux emaux baux coteaux cadeaux bateaux chateaux gateaux '
          'couteaux marteaux manteaux plateaux rideaux tableaux niveaux '
          'reseaux oiseaux ciseaux morceaux drapeaux anneaux panneaux '
          'tonneaux rouleaux bandeaux fardeaux fuseaux museaux oripeaux '
          'peaux eaux veaux maux taux faux chaux joyaux tuyaux boyaux noyaux '
          'aloyaux etaux preaux beaux nouveaux jumeaux royaux loyaux moraux '
          'oraux nasaux dorsaux lombaires centraux generaux normaux medicaux '
          'sociaux familiaux speciaux initiaux partiaux martiaux cordiaux '
          'filiaux nuptiaux spatiaux glaciaux vitaux fatals totaux brutaux '
          'mentaux dentaux frontaux horizontaux verticaux inguinaux '
          'abdominaux intestinaux vaginaux cervicaux buccaux digitaux '
          'vocaux radicaux tropicaux musicaux lacrymaux thermaux anormaux '
          'matinaux finaux banaux nationaux regionaux communaux '
          'departementaux principaux municipaux ideaux egaux legaux illegaux '
          'inegaux provinciaux commerciaux raciaux sacerdotaux sanitaux '
          'hospitaliers vertebraux cerebraux sternaux costaux arteriaux '
          'veineux visceraux palliatifs')
      .split(' ')
      .toSet();

  /// P2-1072 : « MME X APPELLE. » est lu comme un nom de deux mots, et le
  /// dossier apprenait « APPELLE » : « X RAPPELLERA. » partait en clair dans la
  /// pièce suivante. Rend X quand [mots] est un nom en capitales suivi d'un
  /// verbe conjugué en capitales, puis éventuellement d'un complément.
  static String? _nomAvantVerbe(List<String> mots) {
    if (mots.length < 2) return null;
    final nom = mots[0];
    final verbe = mots[1];
    if (nom != nom.toUpperCase() ||
        verbe != verbe.toUpperCase() ||
        !estVerbeConjugue(verbe.toLowerCase()) ||
        _looksLikeKnownFirstName(nom) ||
        _jamaisAvantVerbe(nom) ||
        !_motCapitalesPatronyme(nom)) {
      return null;
    }
    return nom;
  }

  /// P2-1207 : « M. JEAN X DORT. » : la civilité lit trois mots en un seul nom,
  /// dont aucun patronyme n'était tiré, et « X RAPPELLE. » partait en clair.
  /// Rend X quand, en capitales, il suit un prénom connu et précède un verbe
  /// ou un mot de [_apresLeNom]. Un mot que la langue connaît comme verbe
  /// (« CHUTE »), comme nom commun ou comme mot du soin n'est pas retenu :
  /// « M. MARTIN SELLES CE MATIN. » ne doit pas faire de « SELLES » un nom.
  static String? _nomApresPrenom(List<String> mots) {
    if (mots.length < 3) return null;
    final prenom = mots[0];
    final nom = mots[1];
    final suite = mots[2];
    if (prenom != prenom.toUpperCase() ||
        suite != suite.toUpperCase() ||
        !_looksLikeKnownFirstName(prenom) ||
        _looksLikeKnownFirstName(nom) ||
        _jamaisAvantVerbe(nom) ||
        repriseEcartee(nom) ||
        estVerbeConjugue(nom.toLowerCase()) ||
        _motsDuSoinApresPrenom
            .contains(_foldAccents(nom.toLowerCase()).replaceAll('œ', 'oe')) ||
        !_motCapitalesPatronyme(nom) ||
        !(estVerbeConjugue(suite.toLowerCase()) ||
            _apresLeNom.contains(
                _foldAccents(suite.toLowerCase()).replaceAll('’', "'")) ||
            // « SE LÈVE », « NE DORT PAS » : derrière un prénom et un nom.
            suite == 'SE' ||
            suite == 'NE')) {
      return null;
    }
    return nom;
  }

  /// [_nomApresPrenom] sous la marque « repris seul, tel quel » du dossier
  /// (`_marqueMetier`, `ecluse.dart`) : appris comme un patronyme ordinaire, il
  /// emporterait le mot suivant (« X NE DOIT PAS » perdrait sa négation).
  static String? _seulApresPrenom(List<String> mots) {
    final nom = _nomApresPrenom(mots);
    return nom == null ? null : '$_marqueSeul$nom';
  }

  /// Même caractère que `_marqueMetier` de `ecluse.dart` (test dédié).
  static const String _marqueSeul = '\u0001';

  /// Mots du soin qu'un écrit met derrière « M. SIMON », Simon étant alors le
  /// patronyme. Liste fermée, donc incomplète (voir `LIMITES.md`).
  static final Set<String> _motsDuSoinApresPrenom = ('agitation alimentation '
          'angoisse anxiete appareil appetit bain bandage bas bilan biologie '
          'bouche boisson cannes chambre chimio collation comportement '
          'constipation coucher crise deambulateur dejeuner delire dextro '
          'diabete diarrhee diner diurese dose douche douleur douleurs '
          'dyspnee eau ecg encombrement entretien equilibre escarre etat '
          'famille fauteuil fievre fils glycemie gouter hematome humeur '
          'hydratation hygiene injection insuline kine lever lit marche '
          'matelas medecin memoire morphine nursing oedeme oxygene pansement '
          'patch perfusion peau pilulier plaie plateau poids pouls prise '
          'prothese radio rasage refus rendez repas respiration retour '
          'sang saturation scanner selles sieste soin soins sommeil sonde '
          'sortie surveillance tensions tension texture toilette toux '
          'traitement traitements transfert transit transmission '
          'urines vaccin vertiges visite vomissement')
      .split(' ')
      .toSet();

  /// P2-1183 : « M. X EST LÀ. » : la mention derrière la civilité avale la
  /// suite, et X partait en clair dans la pièce suivante. Rend X quand, en
  /// capitales, il précède un mot de [_apresLeNom] que [_nomAvantVerbe] ne
  /// tient pas pour un verbe. À reprendre seul et tel quel : appris comme un
  /// patronyme ordinaire, il emporterait le mot suivant (« X NE DOIT PAS »
  /// perdrait sa négation).
  static String? patronymeDevantSuite(String value, double confidence) {
    // P2-1246 : « M. JEAN X DORT À LA CHAMBRE. » : la mention, prolongée
    // jusqu'au verbe, sort à 0,7, et la forme de P2-1207 n'était pas apprise.
    if (confidence == 0.7) {
      final reste = sansCivilite(value);
      return reste == value
          ? null
          : _nomApresPrenom(reste.split(_blancDansNom));
    }
    if (confidence != 0.9) return null;
    final mots = sansCivilite(value).split(_blancDansNom);
    if (mots.length < 2 ||
        _extractSurname(confidence, mots.join(' ')) != null) {
      return null;
    }
    final nom = mots[0];
    final suite = mots[1];
    if (nom != nom.toUpperCase() ||
        suite != suite.toUpperCase() ||
        !_apresLeNom
            .contains(_foldAccents(suite.toLowerCase()).replaceAll('’', "'")) ||
        _looksLikeKnownFirstName(nom) ||
        _jamaisAvantVerbe(nom) ||
        repriseEcartee(nom) ||
        !_motCapitalesPatronyme(nom)) {
      return null;
    }
    return nom;
  }

  /// Ce qui s'écrit après un nom sans en faire partie : « EST LÀ », « A BIEN
  /// DORMI », « ET SA FILLE », « CE MATIN ».
  static const Set<String> _apresLeNom = {
    'a', 'ont', 'est', 'sont', 'etait', 'avait', 'sera', 'aura', 'va', //
    'vient', "s'est", "s'etait", "n'a", "n'est", "m'a", "l'a", //
    'ce', 'cet', 'cette', 'et', 'hier', 'depuis', //
  };

  /// Clé d'état de dossier d'un nom à particule en capitales : le patronyme que
  /// lit la règle de P2-440 (« FABRE »), suivi de ceux que `main` aurait établis
  /// avec la même mention (« DE » pour « Claire DE FABRE », lu comme « Claire
  /// DE ») : sans eux, la lecture sans règle du message suivant d'un dossier
  /// (« De Fabre rappelle. ») n'est plus celle de `main` et masque moins
  /// (3e reprise de #793). Voir [etatsDePatronymes]. Un nom que `main` lisait
  /// pareil (« LE GALL Claire ») garde une clé simple.
  static String _cleDEtat(String patronyme, String value) {
    final anciens = <String>{};
    final avant = Interrupteurs.regleParticule;
    try {
      Interrupteurs.regleParticule = false;
      for (final e in const NameDetector()._detectLecture(value)) {
        if (e.type != EntityType.nom) continue;
        final a = _lisPatronymeEtabli(e.value, e.confidence);
        if (a != null) anciens.add(a);
      }
    } finally {
      Interrupteurs.regleParticule = avant;
    }
    anciens.remove(patronyme);
    if (anciens.isEmpty) return patronyme;
    return [patronyme, ...anciens].join(_sepEtat);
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
    final nom = _patronymeDe(confidence, value);
    return nom == null || repriseEcartee(nom) ? null : nom;
  }

  static String? _patronymeDe(double confidence, String value) {
    if (value.trim().isEmpty) return null;
    final words = value.trim().split(RegExp(r'\s+'));
    final aParticule = _patronymeAParticuleCapitales(words);
    if (aParticule != null) return aParticule;
    if (_apresMotDeTete(confidence, words) case final nom?) return nom;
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
    return null;
  }

  /// [word] est-il un prénom français connu, tel quel ou via l'un de ses
  /// segments s'il s'agit d'un prénom composé (« Jean-Marc », « Anne-
  /// Sophie ») ? Le motif capitalisé englobe déjà le tiret dans un seul
  /// jeton (voir [_capitalizedWord]), donc un prénom composé n'apparaît
  /// jamais tel quel dans [frenchFirstNames] : il faut regarder ses
  /// segments plutôt que le jeton entier.
  /// Prénom du gazetteer, composé compris (P2-1043, `tete_de_nom.dart`).
  static bool estPrenomConnu(String mot) => _looksLikeKnownFirstName(mot);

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

  /// Article élidé « L' » collé à une fonction de la liste fermée du rapport de
  /// risque (« L'AES », « l'AMP » ; P2-483, mesure P2-477). `_cap` admet
  /// l'apostrophe dans le mot : sans cette lecture, « L'AMP » faisait un seul
  /// mot, absent de la liste des sigles exclus, et le sigle partait dans l'empan
  /// du nom.
  ///
  /// Volontairement étroite (reprise de la sonde de #873, décision 94 : tout
  /// caractère masqué sur `main` le reste) : ni « D' », ni les autres sigles
  /// exclus. « D'EVA Sophie », « L'IRA Marc », « D'HTA Lucie » sont des
  /// patronymes à particule écrits en capitales, et le reste de la liste n'a
  /// aucune lecture de fonction ; ils gardent le comportement de `main`.
  static final RegExp _articleFonction = RegExp(r"^[Ll]['’](?:AES|AMP)$");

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
        _articleFonction.hasMatch(word) ||
        _motsVoisinsNeutres.contains(word.toLowerCase()) ||
        // Une tabulation sépare deux cellules : « Aussi⇥Julie » est alors un
        // nom et un prénom, et le mot masque un nom voisin s'il revient.
        (motsDeTeteHorsNom.contains(word.toLowerCase().replaceAll('’', "'")) &&
            !head.substring(match.start + word.length).contains('\t')) ||
        _estSalutation(text, debut + match.start, word)) {
      return null;
    }
    // Le groupe capturé est en tête du motif : son début coïncide avec
    // celui du match entier.
    return _WordSpan(debut + match.start, debut + match.start + word.length);
  }

  /// Salutations absentes de [_motsVoisinsNeutres] (P2-927 : « Coucou
  /// Marine » partait en un seul jeton). Écrites ainsi seulement : « CHER » et
  /// « RE » en capitales sont aussi des patronymes.
  static const Set<String> _salutations = {
    'Coucou', 'Hello', 'Cher', 'Chère', 'Chers', 'Chères', 'Re', //
  };

  /// Salutations reconnues aussi en capitales (P2-935), mais seulement devant
  /// un « ! » : « COUCOU Julien ! » s'adresse à quelqu'un, alors qu'une liste
  /// « NOM Prénom » n'a pas cette ponctuation et reste masquée en entier.
  static const Set<String> _salutationsCapitales = {'COUCOU', 'HELLO'};

  /// Ce qui suit une salutation en capitales : un ou deux mots puis « ! ».
  static final RegExp _adresseExclamee = RegExp(
    '(?:$_h+$_cap){1,2}$_h*!',
  );

  /// Mots qui peuvent ouvrir la phrase devant « , Cher X » (P2-935). Liste
  /// fermée : derrière un autre mot (« Dupont, Cher Julien »), « Cher » peut
  /// être un patronyme et reste masqué.
  static const Set<String> _ouvreursDeSalutation = {
    'Oui', 'Non', 'Bonjour', 'Bonsoir', 'Salut', 'Merci', 'Alors', 'Bien', //
    'Ok', 'OK', 'Voilà', 'Coucou', 'Hello', //
  };

  /// Puces d'une liste, en tête de ligne (« - Cher X », « * Hello X »).
  static const String _puces = '-*•–—·>';

  /// [word], commençant en [start], est-il une salutation ? Seulement en tête
  /// de ligne ou de phrase (puce ou mot d'ouverture admis devant) : au milieu
  /// d'une phrase, « Re » ou « Cher » reste lu comme un nom.
  static bool _estSalutation(String text, int start, String word) {
    if (_salutationsCapitales.contains(word)) {
      if (_adresseExclamee.matchAsPrefix(text, start + word.length) == null) {
        return false;
      }
    } else if (!_salutations.contains(word)) {
      return false;
    }
    final i = _avantBlancs(text, start);
    if (_enTete(text, i)) return true;
    if (text[i] != ',') return false;
    final fin = _avantBlancs(text, i) + 1;
    var debut = fin;
    while (debut > 0 && fin - debut <= 7 && _lettre.hasMatch(text[debut - 1])) {
      debut--;
    }
    return _ouvreursDeSalutation.contains(text.substring(debut, fin)) &&
        _enTete(text, _avantBlancs(text, debut));
  }

  static final RegExp _lettre = RegExp(r'\p{L}', unicode: true);

  /// Indice du dernier caractère avant [fin] qui n'est pas un blanc, ou -1.
  static int _avantBlancs(String text, int fin) {
    var i = fin - 1;
    while (i >= 0 && ' \t\u00A0\u202F'.contains(text[i])) {
      i--;
    }
    return i;
  }

  /// La position [i] (dernier caractère qui précède) ouvre-t-elle une ligne ou
  /// une phrase ? Une puce n'est admise que si elle ouvre elle-même la ligne.
  static bool _enTete(String text, int i) {
    if (i < 0 || '\n\r.!?…'.contains(text[i])) return true;
    if (!_puces.contains(text[i])) return false;
    final j = _avantBlancs(text, i);
    return j < 0 || '\n\r'.contains(text[j]);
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

  /// Plages que les autres détecteurs de texte retiendraient sur [text] :
  /// adresse, établissement, courriel, téléphone, identifiants, date de
  /// naissance, numéros à clé. Sert à ne jamais poser le patronyme de P2-377
  /// sur un autre candidat, quel que soit son type.
  /// Mémorisé le temps d'un appel à `redact` (P2-1082) : la liste rendue ne
  /// doit pas être modifiée.
  static List<(int, int)> _candidatsVoisins(String text) =>
      memoire('voisins', text, () => _lisCandidatsVoisins(text),
          empreinte: (plages) => '$plages');

  static List<(int, int)> _lisCandidatsVoisins(String text) {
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
    Interrupteurs.enVerification = true;
    try {
      for (final d in detecteurs) {
        for (final e in d.detect(text)) {
          plages.add((e.start, e.end));
        }
      }
    } finally {
      Interrupteurs.enVerification = false;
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

/// P2-1105 : dans un texte, les passages où un mot grammatical appris comme
/// nom n'est pas repris. Derrière une civilité, toujours. Sinon : en
/// minuscules, jamais ; avec sa capitale, toujours ;
/// dans une phrase toute en capitales, sauf à côté d'un autre mot grammatical
/// ou d'un infinitif (« NE PAS LEVER », « SANS SEL »). Ne garde que des
/// positions.
final class ReprisesRefusees {
  ReprisesRefusees(this._text);

  final String _text;

  static final RegExp _mot = RegExp(r'\p{L}[\p{L}\p{M}]*', unicode: true);
  static final RegExp _finDePhrase = RegExp(r'[.!?;:\n\r]');
  static final RegExp _minuscule = RegExp(r'\p{Ll}', unicode: true);
  static final RegExp _motAvant =
      RegExp(r"(\p{L}[\p{L}\p{M}]*)[ \t\u00A0\u202F'’-]+$", unicode: true);
  static final RegExp _motApres =
      RegExp(r"[ \t\u00A0\u202F'’-]+(\p{L}[\p{L}\p{M}]*)", unicode: true);

  /// « mme sans » : derrière une civilité, c'est un nom, quelle que soit sa
  /// casse. « me » n'en est pas une ici : « il me sans… » reste un pronom.
  static final RegExp _civiliteAvant = RegExp(
      r'(?<![\p{L}\p{M}])(?:m|mm|mr|mme|mlle|madame|monsieur|mademoiselle|dr|'
      r'docteur|pr|professeur|maître|maitre)\.?[ \t\u00A0\u202F]+$',
      caseSensitive: false,
      unicode: true);

  /// Fins de phrase, et phrases qui portent une minuscule : un seul parcours.
  late final List<int> _fins = [
    for (final m in _finDePhrase.allMatches(_text)) m.start,
  ];
  late final Set<int> _enProse = {
    for (final m in _minuscule.allMatches(_text)) _phrase(m.start),
  };

  int _phrase(int position) {
    var bas = 0;
    var haut = _fins.length;
    while (bas < haut) {
      final milieu = (bas + haut) >> 1;
      if (_fins[milieu] < position) {
        bas = milieu + 1;
      } else {
        haut = milieu;
      }
    }
    return bas;
  }

  /// Vrai si l'empan contient un mot grammatical et qu'aucun de ceux qu'il
  /// contient ne peut être repris.
  bool refuse(int start, int end) {
    var refus = false;
    for (final m in _mot.allMatches(_text.substring(start, end))) {
      if (!NameDetector.estGrammatical(m[0]!)) continue;
      if (_reprenable(start + m.start, start + m.end)) return false;
      refus = true;
    }
    return refus;
  }

  bool _reprenable(int debut, int fin) {
    final mot = _text.substring(debut, fin);
    final devant = _text.substring(debut > 40 ? debut - 40 : 0, debut);
    if (_civiliteAvant.hasMatch(devant)) return true;
    if (mot == mot.toLowerCase()) return false;
    if (mot != mot.toUpperCase() || _enProse.contains(_phrase(debut))) {
      return true;
    }
    final atteste = NameDetector._grammaticauxAttestes
        .contains(NameDetector._cleGrammaticale(mot));
    final avant = _motAvant.firstMatch(devant)?.group(1);
    if (avant != null && _voisinRefusant(avant, atteste)) return false;
    final apres = _motApres.matchAsPrefix(_text, fin)?.group(1);
    if (apres == null) return true;
    if (_voisinRefusant(apres, atteste)) return false;
    return !(NameDetector._cleGrammaticale(mot) == 'sans' &&
        NameDetector._complementsDeSans
            .contains(NameDetector._cleGrammaticale(apres)));
  }

  static bool _voisinRefusant(String mot, bool atteste) {
    final cle = NameDetector._cleGrammaticale(mot);
    return NameDetector._motsGrammaticaux.contains(cle) ||
        !atteste && NameDetector._particulesVoisines.contains(cle) ||
        NameDetector._infinitifsDeConsigne.contains(cle);
  }
}
