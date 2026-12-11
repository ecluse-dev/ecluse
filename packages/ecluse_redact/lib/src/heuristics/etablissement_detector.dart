import 'package:ecluse_core/ecluse_core.dart';

import 'communes_par_departement.dart';
import 'etablissement_keywords.dart';
import 'french_first_names.dart';
import 'mots_neutres.dart';
import '../regle_additive.dart';

/// Détecteur heuristique de noms d'établissements — **v0 de
/// démonstration**.
///
/// Motif : un mot-clé caractéristique du secteur médico-social (`Foyer`,
/// `Résidence`, `IME`, `ITEP`, `ESAT`, `EHPAD`, `MAS`, `FAM`, `Centre`,
/// `CH`, `SSIAD`, `Clinique`, `Hôpital`, `Lycée`) suivi d'un nom propre. Un
/// établissement nommé participe au pouvoir d'identification d'une
/// personne (« le directeur de l'EHPAD Les Tilleuls ») au même titre
/// qu'un nom de personne — voir la philosophie du README racine sur le
/// faisceau d'indices. Confiance modérée (0.7) : le mot-clé est un indice
/// fort, mais le nom propre qui suit n'est pas validé (pas d'annuaire des
/// établissements embarqué).
///
/// Le nom qui suit le mot-clé est capté par une **règle de frontière**,
/// pas par un plafond numérique de mots (voir le corpus de mesure du
/// 31/07 : un plafond `{0,3}` tronque les noms légitimes longs et ne
/// protège pas contre l'absorption d'un mot sans rapport — les deux
/// défauts sont les deux faces du même plafond arbitraire). Le nom
/// s'étend tant que le token suivant est un mot en casse de titre ou en
/// capitales, ou un connecteur d'une liste fermée (`de`, `du`, `des`,
/// `le`, `la`, `les`, `d'`, `l'`, `sur`, `en`, `aux`, `au`) — le connecteur
/// n'est jamais absorbé seul : s'il n'est suivi d'aucun mot valide, il
/// n'est pas non plus capté (« Centre Hospitalier de garde » s'arrête à
/// `Hospitalier`, pas de connecteur qui traîne). Il s'arrête à la première
/// ponctuation, au premier saut de ligne, ou au premier mot en minuscule
/// hors liste de connecteurs.
///
/// **Mots génériques (P2-301).** Un type écrit en toutes lettres (« Résidence »,
/// « Foyer », « Centre »…) suivi *seulement* de mots de [motsGeneriques]
/// (« Résidence Autonomie », « Foyer D'accueil Médicalisé », « Centre
/// Social ») désigne une catégorie, pas un établissement : il n'est pas
/// masqué. Sans cette garde, 2 063 documents sur 200 000 phrases du soin sans
/// personne portaient ce masquage (P2-295). La garde ne vaut ni pour un sigle
/// (« CH Services » reste masqué), ni pour un nom entre guillemets, ni dès
/// qu'un mot hors liste figure dans le nom (« Résidence Autonomie Horizon »
/// est masqué en entier). **Limite assumée** : la liste ne connaît que ce
/// qu'elle contient ; un établissement réellement nommé « Résidence
/// Autonomie » ne serait pas masqué (voir `LIMITES.md`, 5.2).
///
/// **Texte abîmé (P2-328, décision du 29 novembre, point 4).** La comparaison
/// se fait sans accents et avec la confusion d'OCR « 1 » lu pour « l » :
/// « Medicalise » et « Médica1isé » sont le même mot générique que
/// « Médicalisé ». Sans cela, un texte relu par OCR ou saisi sans accents
/// voyait son foyer d'accueil masqué à tort (6 sur 2 880 documents abîmés,
/// P2-326). La liste ne s'élargit pas : une forme n'est reconnue que si sa
/// forme normalisée est exactement celle d'un mot de [motsGeneriques].
final class EtablissementDetector implements EntityDetector {
  /// [lectureAjoutee] faux (défaut) : la lecture de `main`, octet pour octet
  /// (même motif, mêmes filtres). Vrai : la lecture de P2-462 (insécables,
  /// mot outil devant le sigle, garde des voies, mots qui ne sont pas des
  /// lieux). `Ecluse.redact` en fait l'UNION avec la lecture de `main`
  /// (additive par construction, reprise 3/5 de #824) : la seconde instance ne
  /// retire jamais un caractère que la première ou un autre détecteur masque.
  const EtablissementDetector({this.lectureAjoutee = false});

  /// Voir le constructeur.
  final bool lectureAjoutee;

  /// Mots génériques (en minuscules) qui, seuls derrière un type en toutes
  /// lettres, ne forment pas un nom d'établissement. Liste fermée et
  /// extensible : y ajouter un mot revient à parier qu'aucun établissement ne
  /// porte ce seul mot comme nom (P2-295, question 2). Les deux écritures de
  /// l'apostrophe sont présentes.
  static const Set<String> motsGeneriques = {
    'autonomie',
    "d'accueil",
    'd’accueil',
    'médicalisé',
    'médicalisée',
    'services',
    'social',
    'agricole',
  };

  /// Formes normalisées de [motsGeneriques] (voir [_normalise]), calculées une
  /// fois : la liste publique reste celle des formes accentuées.
  static final Set<String> _motsGeneriquesNormalises =
      motsGeneriques.map(_normalise).toSet();

  static const String _accentuees = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœ';
  static const String _sansAccent = 'aaaaaaceeeeiiiinooooouuuuyyo';

  /// Minuscules, sans accents, « 1 » lu « l » (confusion d'OCR). Ne change ni
  /// l'apostrophe ni la longueur utile : « d'accuei1 » devient « d'accueil ».
  /// « œ » devient « o » (et non « oe ») : aucun mot de la liste n'en contient,
  /// la forme n'a donc aucun effet sur la liste actuelle.
  static String _normalise(String mot) {
    final b = StringBuffer();
    for (final c in mot.toLowerCase().split('')) {
      final i = _accentuees.indexOf(c);
      if (i >= 0) {
        b.write(_sansAccent[i]);
      } else if (c == '1') {
        b.write('l');
      } else {
        b.write(c);
      }
    }
    return b.toString();
  }

  @override
  EntityType get type => EntityType.etablissement;

  static const _keywords = etablissementKeywords;

  /// Tous les mots-clés lus par l'une ou l'autre lecture, dans l'ordre de
  /// priorité (les types de P2-454 en dernier : un mot-clé déjà connu garde la
  /// main à la même position). Une seule liste, lue par [_patternMain],
  /// [_pattern] et [_typeEtMotsGeneriques] : avant P2-482 elle était recopiée
  /// à trois endroits (#824, #826, #828).
  static final List<String> _tousLesMotsCles = [
    ..._keywords,
    ...etablissementKeywordsMinuscules,
    ...etablissementTypesDuSoin,
  ];

  /// Liste fermée de connecteurs — jamais absorbés seuls, uniquement
  /// lorsqu'ils sont suivis d'un mot valide (voir [_segment]).
  static const String _connector =
      "(?:de|du|des|le|la|les|sur|en|aux|au|d['’]|l['’])";

  static const String _word = "[A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÿ'’\\-]*";

  /// Un connecteur optionnel obligatoirement suivi d'un mot. Si un
  /// connecteur est présent mais qu'aucun mot valide ne suit (mot en
  /// minuscule, ponctuation, saut de ligne, fin de texte), tout le
  /// segment échoue — pas seulement la partie connecteur — et la
  /// répétition dans [_pattern] s'arrête avant, sans l'absorber.
  static const String _segment = '(?:$_connector[ \\t]+)?$_word';

  // Frontière de mot à gauche : évite qu'un mot-clé court (« CH ») ne matche
  // comme sous-chaîne d'un mot plus long (ex. « SANDWICH ») — les mots-clés
  // plus longs étaient déjà protégés de fait par l'espace obligatoire qui
  // suit, mais pas côté gauche. Écrite `(?<![\wÀ-ÿ])` et non `\b` : `\b` ne
  // connaît pas les lettres accentuées, « CH » était trouvé au milieu de
  // « BUËCH » et « VAL BUË » restait en clair (P2-207).
  //
  // `[ \t]` plutôt que `\s` entre le mot-clé et le nom, et entre chaque
  // segment du nom : un nom d'établissement ne traverse jamais un saut de
  // ligne dans un document réel — `\s` matcherait aussi le saut de ligne
  // et fusionnerait deux entités sans rapport (bug corrigé précédemment).
  /// Lecture de `main` (avant P2-462), **inchangée** : c'est la lecture par
  /// défaut de toutes les instances, y compris celles que `NameDetector`,
  /// `AdresseDetector` et `MinusculesRecapitaliseDetector` construisent.
  static final RegExp _patternMain = RegExp(
    r'(?<![\wÀ-ÿ])'
    // Les types de P2-454 en dernier : un mot-clé déjà connu garde la main à
    // la même position.
    '(?:${_tousLesMotsCles.join('|')})'
    // Nom entre guillemets (« Les Tilleuls », "Les Tilleuls") ou nu.
    '[ \\t]+(?:["«“][ \\t]?$_segment(?:[ \\t]+$_segment)*[ \\t]?["»”]'
    '|$_segment(?:[ \\t]+$_segment)*)',
  );

  /// Lecture ajoutée par P2-462 ([lectureAjoutee]). L'espace insécable
  /// (U+00A0) et l'insécable fine (U+202F) sont tolérées entre un SIGLE du soin
  /// et son nom, et à l'intérieur des guillemets français (« Les Tilleuls »).
  /// Après un mot-clé qui n'est pas un sigle (« Centre », « Clinique »,
  /// « Foyer »…), elles ne sont admises que HORS d'un nom de voie (P2-487) :
  /// dans « 12 rue du Centre⍽Hospitalier » le mot-clé est un nom de voie, la
  /// garde [_commenceDansUneVoie] écarte la lecture et l'adresse garde la main
  /// (sonde de #824, Q1 à Q10). Le blanc entre les segments du nom ne change
  /// pas.
  static final RegExp _pattern = RegExp(
    r'(?<![\wÀ-ÿ])'
    '(?:${_tousLesMotsCles.join('|')})'
    '[ \\t\u00A0\u202F]+'
    '(?:["«“][ \\t\u00A0\u202F]?$_segment(?:[ \\t]+$_segment)*'
    '[ \\t\u00A0\u202F]?["»”]'
    '|$_segment(?:[ \\t]+$_segment)*)',
  );

  /// Formes lues de [etablissementTypesNommes] et
  /// [etablissementTypesNommesTitre] (P2-482) : minuscules, initiale capitale,
  /// titre, apostrophe droite et typographique. Les plus longues d'abord (la
  /// première alternative qui convient l'emporte).
  static final List<String> _typesNommes = (() {
    final formes = <String>{};
    for (final t in etablissementTypesNommes) {
      for (final f in [t, t[0].toUpperCase() + t.substring(1)]) {
        formes
          ..add(f)
          ..add(f.replaceAll("'", '’'));
      }
    }
    for (final t in etablissementTypesNommesTitre) {
      formes
        ..add(t)
        ..add(t.replaceAll("'", '’'));
    }
    return formes.toList()..sort((a, b) => b.length - a.length);
  })();

  /// Type sans sigle suivi d'un nom propre capitalisé (P2-482) : « le foyer Les
  /// Tilleuls », « la clinique des Cerisiers », « Maison d'Accueil Spécialisée
  /// Les Hirondelles ». Même forme de nom que [_pattern].
  static final RegExp _patternTypesNommes = RegExp(
    r'(?<![\wÀ-ÿ])'
    '(?:${_typesNommes.join('|')})'
    '[ \\t]+(?:["«“][ \\t]?$_segment(?:[ \\t]+$_segment)*[ \\t]?["»”]'
    '|$_segment(?:[ \\t]+$_segment)*)',
  );

  /// Qualificatifs d'un lieu de vie ou de soin (formes normalisées) qui, seuls
  /// derrière un type sans sigle, ne nomment pas un établissement (« foyer
  /// Fiscal », « résidence Principale », « clinique Vétérinaire »). Liste
  /// fermée, sans nom de lieu ni prénom (P2-482).
  static const Set<String> _qualificatifsDeType = {
    'fiscal', 'fiscale', 'principal', 'principale', 'secondaire',
    'veterinaire', 'familial', 'familiale', 'social', 'sociale', //
  };

  /// Lectures de [_patternTypesNommes] qui n'ajoutent rien à [deja] : celles
  /// qui chevauchent une entité déjà lue, qui commencent dans un nom de voie
  /// (l'adresse garde la main) ou dont le « nom » n'est que des mots génériques
  /// ou d'usage (« foyer Fiscal »). Ne lit que la forme, jamais n'imprime la
  /// valeur.
  static Iterable<DetectedEntity> _typesSansSigle(
      String text, List<DetectedEntity> deja) sync* {
    for (final match in _patternTypesNommes.allMatches(text)) {
      if (deja.any((e) => e.start < match.end && match.start < e.end)) {
        continue;
      }
      if (_commenceDansUneVoie(text, match)) continue;
      final nom = match.group(0)!;
      var type = '';
      for (final t in _typesNommes) {
        if (nom.startsWith(t)) {
          type = t;
          break;
        }
      }
      final mots = nom
          .substring(type.length)
          .split(RegExp('[ \\t]+'))
          .where((m) => m.isNotEmpty)
          .map(_normalise);
      if (mots.every((m) =>
          _motsGeneriquesNormalises.contains(m) ||
          _jourOuQualificatif.contains(m) ||
          _qualificatifsDeType.contains(m))) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: nom,
        confidence: 0.7,
      );
    }
  }

  /// Vrai si [nom] (mot-clé compris) est un type en toutes lettres suivi
  /// seulement de mots génériques. Ne lit que la forme, jamais n'imprime la
  /// valeur.
  static bool _typeEtMotsGeneriques(String nom) {
    var motCle = '';
    for (final k in _tousLesMotsCles) {
      if (nom.startsWith(k) && k.length > motCle.length) motCle = k;
    }
    if (motCle.isEmpty) return false;
    // Un sigle (« CH », « EHPAD », « IMPro ») n'est pas un type en toutes
    // lettres : il reste masqué quel que soit le mot qui suit.
    if (motCle == motCle.toUpperCase() || motCle == 'IMPro') return false;
    final mots = nom
        .substring(motCle.length)
        .split(RegExp('[ \\t\u00A0\u202F]+'))
        .where((m) => m.isNotEmpty)
        .toList();
    return mots.isNotEmpty &&
        mots.every((m) => _motsGeneriquesNormalises.contains(_normalise(m)));
  }

  /// Mots (sans accent, en minuscules) qui ne commencent jamais un nom
  /// d'établissement quand ils suivent un type (P2-522) : prépositions et
  /// adverbes du récit (« au foyer après la sortie »). Sur un texte sans
  /// majuscule ou en casse de phrase, `MinusculesRecapitaliseDetector` les
  /// capitalise (« Foyer Après la Sortie ») et le détecteur lisait « foyer
  /// après la sortie » comme un nom (témoin `temoin_sans_nom` de P2-478 : 9
  /// documents sur 30 masqués à tort).
  ///
  /// Liste fermée, vérifiée contre `patronymes_effectifs.tsv.gz` et
  /// `first_names_effectifs.tsv.gz` (test `etablissement_type_seul_test.dart`) :
  /// aucun de ces mots n'y figure. Un mot présent dans l'un des fichiers reste
  /// masqué, d'où l'absence de « jeudi » (336 naissances), « pendant », « sans »,
  /// « pour »… même s'ils ne nomment pas un lieu : dans le doute on masque
  /// (`LIMITES.md`).
  static const Set<String> _motsHorsNomApresType = {
    'apres', 'avant', 'avec', 'chez', 'ensuite', 'hier', 'malgre', 'hormis',
    'entre', //
  };

  /// Longueur de [nom] (mot-clé compris) une fois coupé devant le premier mot
  /// de [_motsHorsNomApresType] qui suit le type, ou la longueur entière s'il
  /// n'y en a pas ; 0 si seul le type reste (« Foyer Après la Sortie »). Ne lit
  /// que la forme, n'imprime jamais la valeur. Le texte coupé n'est pas
  /// retiré du masquage d'un autre détecteur : un nom de personne placé après
  /// le mot garde son propre détecteur.
  ///
  /// **Additive par construction (reprise 1/5 de #893, décision 94).** [ecrit]
  /// est le même empan tel que l'auteur l'a écrit (même longueur que [nom]).
  /// Un mot de la liste ne coupe que s'il y est écrit **sans majuscule
  /// initiale** : « foyer après la sortie » est du récit, « Maison de retraite
  /// Chez Nous », « EHPAD ENTRE DEUX LACS » et « Foyer Les Jardins Avant
  /// Seine » sont des noms propres (la sonde de #893 : 55 noms d'établissement
  /// laissés en clair, dont 33 dans une phrase portant un nom de personne). Un
  /// mot capitalisé, ou en capitales, ou dont on ne peut lire la casse, ne
  /// coupe jamais : la lecture est alors exactement celle de `main`.
  ///
  /// Retourne aussi, dans `finRecit`, la fin du récit coupé (mot et suite
  /// fermée de [_suiteDuRecit]) : la seule plage que la coupe laisse lisible
  /// (-1 sans coupe). Ce qui suit le récit n'est jamais tolérée.
  static ({int garde, int finRecit}) _coupeAvantMotHorsNom(
      String nom, String ecrit) {
    var motCle = '';
    for (final k in _tousLesMotsCles) {
      if (nom.startsWith(k) && k.length > motCle.length) motCle = k;
    }
    if (motCle.isEmpty) return (garde: nom.length, finRecit: -1);
    var finPrecedent = motCle.length;
    final mots = RegExp('[^ \\t\u00A0\u202F]+');
    for (final m in mots.allMatches(nom.substring(motCle.length))) {
      if (_motsHorsNomApresType.contains(_normalise(m.group(0)!)) &&
          _ecritEnMinuscule(ecrit, motCle.length + m.start)) {
        final suite =
            _suiteDuRecit.firstMatch(ecrit.substring(motCle.length + m.end));
        if (suite != null) {
          return (
            garde: finPrecedent == motCle.length ? 0 : finPrecedent,
            finRecit: motCle.length + m.end + suite.end,
          );
        }
      }
      finPrecedent = motCle.length + m.end;
    }
    return (garde: nom.length, finRecit: -1);
  }

  /// Ce qui suit un mot de la liste quand il ouvre du récit et non un nom :
  /// éventuellement un déterminant, puis un nom commun d'une liste **fermée**,
  /// le tout en minuscules (« après la sortie », « avec sa famille », « hier
  /// soir », « entre deux séjours »). Hors de cette liste, la lecture est celle
  /// de `main` : « foyer entre deux lacs » ou « foyer avant seine » écrits en
  /// minuscules restent masqués, car un texte sans majuscule ne dit pas si
  /// c'est un nom propre (dans le doute on masque, `LIMITES.md`).
  static final RegExp _suiteDuRecit = RegExp(
      r'^[ \t\u00A0\u202F]+(?:(?:la|le|les|sa|son|ses|leur|leurs|un|une|des|ce|'
      r"cette|deux|trois|quelques)[ \t\u00A0\u202F]+|l['’])?"
      r'(?:sortie|famille|s[ée]jours?|hospitalisation|visite|repas|week-end|'
      r'nuit|admission|transfert|r[ée]union|consultation|rendez-vous|mois|'
      r'vacances|accueil|soir|matin|midi|journ[ée]e|semaine)(?![\p{L}])',
      unicode: true);

  /// Vrai si le caractère de [ecrit] à [i] est une lettre minuscule (jamais
  /// vrai pour une majuscule, un chiffre ou une position hors du texte).
  static bool _ecritEnMinuscule(String ecrit, int i) {
    if (i < 0 || i >= ecrit.length) return false;
    final c = ecrit[i];
    return c != c.toUpperCase() && c == c.toLowerCase();
  }

  /// Blanc horizontal puis mot qui commence par une majuscule, juste avant la
  /// position (lu à rebours : jamais de copie du texte).
  static final RegExp _motCapitaliseAvant =
      RegExp(r"([A-ZÀ-ÖØ-ÞŒ][\wÀ-ÿ'’\-]*)[ \t\u00A0\u202F]+$");

  /// Mots outils qui ouvrent une phrase ou un syntagme (« Au CMP de Lure »,
  /// « Le CMP Vesoul », « Rendez-vous CMP Vesoul ») : un mot capitalisé de cette
  /// liste n'est pas un prénom ni un nom, la garde de P2-454 ne s'y applique
  /// pas (P2-462). Liste fermée, sans le moindre nom propre.
  static const Set<String> _motsOutils = {
    'au', 'aux', 'le', 'la', 'les', 'un', 'une', 'du', 'des', 'chez', 'vers', //
    'dans', 'sur', 'par', 'pour', 'depuis', 'après', 'avant', 'via', 'en', //
    'à', 'ce', 'cet', 'cette', 'notre', 'votre', 'rendez-vous', //
  };

  /// Vrai si [match] ouvre par l'un des types de P2-454 ET se lit derrière un
  /// mot capitalisé de la même ligne (« Mme Claire Martin CMP », « Léa SAVS
  /// Les Tilleuls »). Sur `main`, `NameDetector` lit alors le sigle comme un
  /// patronyme et masque « Claire Martin CMP » ; une entité d'établissement qui
  /// commencerait au sigle chevaucherait ce nom et, plus longue, le ferait
  /// disparaître (le prénom repasserait en clair). Règle additive : le sigle
  /// n'est pas lu ici, la sortie reste celle de `main`.
  static bool _typeDuSoinDerriereUnMot(String text, RegExpMatch match,
      {required bool lectureAjoutee}) {
    final nom = match.group(0)!;
    var estDuSoin = false;
    for (final k in etablissementTypesDuSoin) {
      if (nom.startsWith(k)) {
        estDuSoin = true;
        break;
      }
    }
    if (!estDuSoin) return false;
    // Un mot-clé déjà connu qui commence ici (« Hôpital » devant « de Jour
    // Vesoul ») garde sa lecture : seuls les nouveaux types sont gardés.
    for (final k in _keywords) {
      if (nom.startsWith(k) &&
          !etablissementTypesDuSoin.any((t) => t.startsWith(k) && t != k)) {
        return false;
      }
    }
    return _motCapitaliseDevant(text, match) != null &&
        (!lectureAjoutee || !_gardeLevee(text, match));
  }

  /// Mot capitalisé qui précède [match] sur la même ligne, ou `null`.
  static String? _motCapitaliseDevant(String text, RegExpMatch match) {
    final debut = match.start;
    final gauche = text.substring(debut - 40 < 0 ? 0 : debut - 40, debut);
    return _motCapitaliseAvant.firstMatch(gauche)?.group(1);
  }

  /// Vrai si la garde de P2-454 est levée parce que le mot capitalisé devant
  /// le sigle est un mot outil (P2-462).
  static bool _gardeLevee(String text, RegExpMatch match) {
    final mot = _motCapitaliseDevant(text, match);
    return mot != null && _motsOutils.contains(mot.toLowerCase());
  }

  /// Type du soin (sigle ou « Hôpital de jour ») qui ouvre [nom], le plus long
  /// d'abord, ou chaîne vide.
  static String _sigleDuSoin(String nom) {
    var sigle = '';
    for (final k in etablissementTypesDuSoin) {
      if (nom.startsWith(k) && k.length > sigle.length) {
        sigle = k;
      }
    }
    return sigle;
  }

  /// Voies : un établissement ne commence jamais DANS un nom de voie
  /// (« 12 rue du CMP⍽Vesoul » : l'adresse garde la main, sonde sur #824).
  static final RegExp _devantVoie = RegExp(
      '(?:rue|avenue|av|boulevard|bd|allée|allee|impasse|place|chemin|route|'
      'quai|cours|square|passage|chaussée|chaussee|ruelle|sentier|esplanade|'
      'voie|faubourg|rond-point|lotissement)\\.?[ \\t]+'
      '(?:(?:du|de la|de l[\'’]|des|de|d[\'’]|aux|au|le|la|les|l[\'’])[ \\t]*)?\$',
      caseSensitive: false);

  static bool _commenceDansUneVoie(String text, RegExpMatch match) {
    final debut = match.start;
    final gauche = text.substring(debut - 40 < 0 ? 0 : debut - 40, debut);
    return _devantVoie.hasMatch(gauche);
  }

  /// Vrai si [nom] ouvre par un mot-clé qui n'est pas un sigle, suivi d'une
  /// espace insécable (« Foyer⍽Les Tilleuls », P2-487). Seule forme ajoutée
  /// par P2-487 : elle ne passe que si elle ne commence pas dans une voie.
  /// Ne lit que la forme, jamais n'imprime la valeur.
  static bool _insecableApresMotCle(String nom) {
    var motCle = '';
    for (final k in [
      ..._keywords,
      ...etablissementKeywordsMinuscules,
      ...etablissementTypesDuSoin
    ]) {
      if (nom.startsWith(k) && k.length > motCle.length) motCle = k;
    }
    if (motCle.isEmpty || nom.length <= motCle.length) return false;
    if (motCle == motCle.toUpperCase()) return false;
    final c = nom[motCle.length];
    return c == '\u00A0' || c == '\u202F';
  }

  /// Mots qui qualifient un lieu ou une chose sans le nommer (sans accent, en
  /// minuscules) : « Centre Ville », « Foyer Fiscal », « Résidence
  /// Principale », « Clinique Vétérinaire ». Derrière un mot-clé collé par une
  /// espace insécable, ils ne forment pas un nom d'établissement (P2-487,
  /// reprise 1/5, sonde sur #854). Liste fermée, sans nom de lieu ni de
  /// personne : y ajouter un mot revient à parier qu'aucun établissement ne
  /// porte ce seul mot comme nom.
  static const Set<String> _qualificatifsGeneriques = {
    'ville', 'commercial', 'commerciale', 'medical', 'medicale', 'hospitalier',
    'hospitaliere', 'principal', 'principale', 'secondaire', 'logement',
    'fiscal', 'fiscale', 'veterinaire', 'aere', 'aeree', 'professionnel',
    'professionnelle', 'public', 'publique', 'dentaire', 'social', 'sociale',
    'familial', 'familiale', 'municipal', 'municipale', 'regional',
    'regionale', 'national', 'nationale', 'scolaire', 'agricole', 'prive',
    'privee', 'associatif', 'associative', 'sportif', 'sportive', 'culturel',
    'culturelle', 'technique', 'collectif', 'collective', 'individuel',
    'individuelle',
    'medico-social', 'medico-sociale', 'medicalise', 'medicalisee', //
  };

  /// Mots qui, malgré leur place dans une liste d'usage, peuvent nommer un lieu
  /// ou une personne (communes « Mars », « Avril », prénom « Rose ») : ils
  /// gardent la lecture (dans le doute on masque, `LIMITES.md`).
  /// Civilités et titres (sans accent, sans point, en minuscules) : le nom
  /// qui les suit est une personne, jamais la suite du nom d'établissement
  /// (« Foyer⍽Fiscal de Mme Rose Lambert »).
  static const Set<String> _civilites = {
    'm', 'mr', 'mme', 'mlle', 'mmes', 'dr', 'pr', 'me', 'madame', 'monsieur',
    'mademoiselle', 'docteur', 'professeur', 'maitre', //
  };

  static const Set<String> _ambigusLieuOuPersonne = {'mars', 'avril', 'rose'};

  /// Vrai si [mot] (capitalisé) peut être le nom propre d'un établissement :
  /// ni un mot d'usage, un mois, un jour, une étiquette, un sigle
  /// d'administration, un qualificatif générique ou un mot neutre.
  static bool _estNomPropre(String mot) {
    final cle = _normalise(mot);
    if (mot.length == 1) return false;
    if (_ambigusLieuOuPersonne.contains(cle)) return true;
    if (_motsDUsageApresSigle.contains(cle) ||
        _etiquettesDeFormulaire.contains(cle) ||
        _jourOuQualificatif.contains(cle) ||
        _qualificatifsGeneriques.contains(cle) ||
        estMotNeutre(mot.toLowerCase()) ||
        estMotNeutre(cle)) {
      return false;
    }
    if (mot == mot.toUpperCase() &&
        (_siglesDAdministration.contains(mot) ||
            etablissementTypesDuSoin.contains(mot) ||
            RegExp(r'^[A-ZÀ-ÖØ-ÞŒ]{2,4}$').hasMatch(mot))) {
      return false;
    }
    return !_adjectifOuSpecialite.hasMatch(cle);
  }

  /// P2-487, reprise 1/5 : pour « Mot-clé⍽Nom » (insécable après un mot-clé qui
  /// n'est pas un sigle), vrai si le nom contient au moins un mot capitalisé
  /// qui peut être un nom propre d'établissement ([_estNomPropre]). Sans lui,
  /// « Centre⍽Ville », « Foyer⍽Fiscal » ou « Clinique⍽Mercredi » sont des
  /// emplois génériques que `main` laissait en clair : on y revient. Ne lit
  /// que la forme, jamais n'imprime la valeur.
  static bool _nomPropreApresInsecable(String nom) {
    var motCle = '';
    for (final k in [
      ..._keywords,
      ...etablissementKeywordsMinuscules,
      ...etablissementTypesDuSoin
    ]) {
      if (nom.startsWith(k) && k.length > motCle.length) motCle = k;
    }
    final bruts = nom
        .substring(motCle.length)
        .replaceAll(RegExp('["«»“”]'), ' ')
        .split(RegExp('[ \\t\u00A0\u202F]+'))
        .where((m) => m.isNotEmpty)
        .toList();
    // Le nom s'arrête à une civilité : ce qui suit est une personne.
    final fin = bruts.indexWhere(
        (m) => _civilites.contains(_normalise(m.replaceAll('.', ''))));
    final mots = (fin < 0 ? bruts : bruts.sublist(0, fin))
        .where((m) => m[0] != m[0].toLowerCase());
    return mots.any(_estNomPropre);
  }

  /// Vrai si [match] n'est lu que depuis P2-462 : sigle du soin derrière un mot
  /// outil (garde levée) ou sigle suivi d'un nom nu après une espace
  /// insécable. Sur `main` ces deux formes n'étaient pas masquées ; seules
  /// elles passent par [_nonLieuApresSigle] et par la garde des voies.
  static bool _lectureAjoutee(String text, RegExpMatch match) {
    final nom = match.group(0)!;
    final sigle = _sigleDuSoin(nom);
    if (sigle.isEmpty || nom.length <= sigle.length) return false;
    final c = nom[sigle.length];
    if (c == '\u00A0' || c == '\u202F') {
      // Nom entre guillemets : un nom entre guillemets est un nom (sonde #824,
      // la forme nue est seule en cause).
      final suite = nom
          .substring(sigle.length)
          .replaceFirst(RegExp('^[ \\t\u00A0\u202F]+'), '');
      return !(suite.startsWith('"') ||
          suite.startsWith('«') ||
          suite.startsWith('“'));
    }
    return _gardeLevee(text, match);
  }

  /// Jours, mois et qualificatifs communs à [_motsDUsageApresSigle] et à
  /// [_jourOuQualificatif] (formes normalisées). Avant P2-482 ils étaient
  /// recopiés dans les deux listes (#826, #828). « mars » et « avril » n'y sont
  /// pas : ce sont aussi des communes, et chaque liste les traite à sa façon.
  static const Set<String> _joursDeLaSemaine = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
  };
  static const Set<String> _moisSansHomonyme = {
    'janvier', 'fevrier', 'juin', 'juillet', 'aout', 'septembre', 'octobre',
    'novembre', 'decembre', //
  };
  static const Set<String> _qualificatifsDeService = {
    'adulte', 'adultes', 'enfant', 'enfants', 'adolescent', 'adolescents',
    'specialise', 'specialisee', 'renforce', 'renforcee', 'polyvalent',
    'polyvalente', 'territorial', 'territoriale', 'departemental',
    'departementale', 'hivernal', 'ambulatoire', //
  };

  /// Étiquettes de formulaire connues (sans accent, en minuscules). Elles ne
  /// servent QU'À reconnaître un mot qui précède un nom propre (« Service
  /// Durand » : le nom reste masqué) ; une étiquette inconnue suivie de sa
  /// donnée est reconnue par la forme ([_donneeSuit]), pas par cette liste.
  static const Set<String> _etiquettesDeFormulaire = {
    'adresse', 'tel', 'telephone', 'fax', 'courriel', 'mail', 'email', 'mel',
    'portable', 'mobile', 'secretariat', 'date', 'ne', 'nee', 'nir', 'rpps',
    'finess', 'adeli', 'ipp', 'service', 'lit', 'chambre', 'contact',
    'standard', 'poste', 'ligne', 'horaires', 'accueil', 'bureau', 'etage',
    'salle', 'fixe', 'permanence', 'numero', 'entree', 'code', 'batiment',
    'aile', 'niveau', 'secteur', 'unite', 'pole', 'antenne', //
  };

  /// Jours, mois, qualificatifs, spécialités, mots d'usage et mots de liaison
  /// (sans accent, en minuscules). Liste fermée, sans nom de lieu : « Nord » et
  /// « Sud » n'y sont pas (dans le doute on masque, `LIMITES.md`). Un mot de
  /// cette liste qui est aussi une commune, un prénom (« Mars », « Avril ») ou
  /// qui n'est pas le dernier mot avant une donnée reste masqué : voir
  /// [_nonLieuApresSigle].
  static final Set<String> _motsDUsageApresSigle = {
    ..._joursDeLaSemaine,
    'lun', 'mer', 'jeu', 'ven', 'sam', 'dim', 'janv', 'fev', 'sept', 'oct',
    'nov', 'dec', 'paques', 'noel', 'prochain', 'prochaine', 'matin', 'soir',
    'midi', 'nuit', 'jour', 'semaine', 'mois', 'apres-midi', 'rose', //
    ..._moisSansHomonyme,
    'mars', 'avril', //
    ..._qualificatifsDeService,
    'ados', 'jeunes', 'jeune', 'enfance', 'rural', 'rurale', 'senior',
    'seniors', 'generaliste', 'universitaire',
    'intersectoriel', 'intersectorielle', 'perinatal', 'perinatale',
    'infanto-juvenile', 'locomoteur', 'alzheimer', 'autisme',
    'nutrition', 'insertion', 'accompagnement', 'equipe', 'bilan', 'courrier',
    'rapport', 'synthese', 'dossier', 'suivi', 'compte', 'objet', 'motif',
    'consultation', 'sortie', 'urgences', 'traitement', 'observation',
    'evolution', 'resultat', 'resultats', 'diagnostic', 'conclusion',
    'antecedents', 'allergies', 'atelier', 'ateliers', 'pneumologie',
    'cardiologie', 'neurologie', 'pediatrie', 'geriatrie', 'psychiatrie',
    'oncologie', 'rhumatologie', 'dermatologie', //
    ..._motsOutils.map(_normalise), 'de', //
  };

  /// Sigles d'administration et de soin, en capitales : jamais un lieu.
  static const Set<String> _siglesDAdministration = {
    'MDPH', 'ARS', 'CAF', 'CPAM', 'RQTH', 'PCH', 'AVC', 'RSA', 'IRM', 'APA',
    'AAH', 'ALD', 'AEEH', 'CDAPH', 'CMU', 'PMI', 'ASE', 'SAU', 'SMUR', 'IDE',
    'AES', 'AMP', 'PJJ', 'ASH', 'PAI', 'PPS', 'PAP', 'RGPD', 'CNIL', 'INSEE',
    'ECG', 'EEG', 'TDM', 'TCC', 'CCAS', 'CIAS', 'CLIC', 'MAIA', 'DAC', //
    'SAMU', 'MSA', 'URSSAF', 'HAS', 'CPTS', 'TSA', 'TDAH', 'RDV', 'GHT', 'DMP',
    'TCA', 'CRA', //
  };

  /// Adjectifs en « -ique » (psychiatrique, thérapeutique, clinique…) et
  /// spécialités en « -logie ». Ni « Dominique », « Véronique », « Frédérique »
  /// ni « Martinique », « Armorique » : ces terminaisons-là ne sont pas lues.
  static final RegExp _adjectifOuSpecialite =
      RegExp(r'(?:tiques?|atriques?|logiques?|peutiques?|logies?)$');

  /// Toutes les communes du référentiel en un seul mot (forme sans accent, en
  /// minuscules) : un mot qui en est une peut être un lieu, la lecture est
  /// gardée (« Rendez-vous SAVS Mars », « Le CMP Ligné »).
  static final Set<String> _communesUnMot = {
    for (final lot in communesParDepartement.values)
      for (final k in lot.split('\n'))
        if (k.isNotEmpty && !k.contains(' ')) k.toLowerCase(),
  };

  /// Mot qui peut désigner un lieu ou une personne : commune du référentiel ou
  /// prénom. Garde la lecture (dans le doute on masque).
  static bool _peutEtreUnLieuOuUnNom(String cle) =>
      _communesUnMot.contains(cle) || frenchFirstNames.contains(cle);

  /// Vrai si [mot] (sans espace) n'est pas un lieu, d'après les listes
  /// fermées, la forme « -ique/-logie » ou, hors ligne en capitales, la forme
  /// d'un sigle (2 à 4 capitales : « DURAND » n'en est pas un). Une donnée d'un caractère (« B », « 2 ») en
  /// est une aussi.
  static bool _estUnNonLieu(String mot, {required bool ligneEnCapitales}) {
    final cle = _normalise(mot);
    if (mot.length == 1) return true;
    if (_motsDUsageApresSigle.contains(cle) ||
        _etiquettesDeFormulaire.contains(cle)) {
      return true;
    }
    if (mot == mot.toUpperCase() &&
        (_siglesDAdministration.contains(mot) ||
            etablissementTypesDuSoin.contains(mot))) {
      return true;
    }
    // Forme d'un sigle : seulement dans une ligne qui n'est pas tout en
    // capitales (un patronyme en capitales n'est pas un sigle).
    if (!ligneEnCapitales &&
        mot == mot.toUpperCase() &&
        RegExp(r'^[A-ZÀ-ÖØ-ÞŒ]{2,4}$').hasMatch(mot)) {
      return true;
    }
    return _adjectifOuSpecialite.hasMatch(cle);
  }

  /// Donnée en forme d'étiquette suivie de sa valeur : juste après [apres]
  /// (blancs et « : » ignorés) vient un courriel, un téléphone, une heure, ou
  /// un petit nombre isolé (« Étage 2 », « Code 1234 »). Un code postal (5
  /// chiffres) ou un numéro de voie suivi d'un mot n'en est pas une.
  static final RegExp _donnee =
      RegExp(r'^[ \t\u00A0\u202F]*:?[ \t\u00A0\u202F]*(?:'
          r'[\w.+\-]+@'
          // Reprise 3/5 (sonde sur #824, 3e passage) : une donnée de toute
          // forme. Tout chiffre (date, nombre, identifiant, numéro de voie,
          // « 17 h »), un « + » (+33), une parenthèse ou un chevron ouvrant sur
          // une donnée, une adresse web.
          r'|\d'
          r'|\+\d'
          r'|[(<][ \t]*[+\w.\-]*[\d@]'
          r'|(?:https?:|www\.)'
          r')');

  static bool _donneeSuit(String text, int fin) {
    final f = fin + 40 > text.length ? text.length : fin + 40;
    return _donnee.hasMatch(text.substring(fin, f));
  }

  /// Pour une lecture ajoutée par P2-462 ([_lectureAjoutee]) : vrai si ce qui
  /// suit le sigle n'est pas un lieu et la lecture doit être abandonnée.
  /// Critère de forme (reprise 2/5, sonde sur #824) :
  ///  - le DERNIER mot capitalisé, suivi de sa donnée (téléphone, courriel,
  ///    heure, petit nombre) est une étiquette, quel qu'il soit
  ///    (« Horaires 9h-17h », « Bureau 3 », « Mél x@y ») ;
  ///  - un mot qui peut être une commune ou un prénom (« Mars », « Ligné »)
  ///    garde la lecture ;
  ///  - les autres mots doivent être des non-lieux ([_estUnNonLieu]) ; un mot
  ///    inconnu (patronyme, lieu) garde la lecture : « Service Durand » reste
  ///    masqué en entier. Une étiquette suivie d'un nom n'est donc pas relâchée.
  /// Ne lit que la forme, n'imprime rien.
  static bool _nonLieuApresSigle(String text, RegExpMatch match) {
    final nom = match.group(0)!;
    final sigle = _sigleDuSoin(nom);
    final mots = nom
        .substring(sigle.length)
        .split(RegExp('[ \\t\u00A0\u202F]+'))
        .where((m) => m.isNotEmpty && m[0] == m[0].toUpperCase())
        .where((m) => m[0] != m[0].toLowerCase())
        .toList();
    if (mots.isEmpty) return false;
    // Ligne lue dans une fenêtre bornée autour de la lecture (coût linéaire :
    // jamais de retour au début d'un texte d'une seule ligne).
    final lo = match.start > 200 ? match.start - 200 : 0;
    final hi = match.end + 200 < text.length ? match.end + 200 : text.length;
    final fenetre = text.substring(lo, hi);
    final dans = match.start - lo;
    final debutLigne = fenetre.lastIndexOf('\n', dans > 0 ? dans - 1 : 0);
    final finLigne = fenetre.indexOf('\n', match.end - lo);
    final ligne = fenetre.substring(
        debutLigne < 0 || dans == 0 ? 0 : debutLigne + 1,
        finLigne < 0 ? fenetre.length : finLigne);
    final ligneEnCapitales = ligne == ligne.toUpperCase();
    final donnee = _donneeSuit(text, match.end);
    for (var i = 0; i < mots.length; i++) {
      final mot = mots[i];
      final cle = _normalise(mot);
      if (i == mots.length - 1 && donnee && mot.length > 1) {
        // Dernier mot suivi de sa donnée : une étiquette, sauf un mot qui n'a
        // aucune forme d'étiquette (patronyme connu comme prénom).
        // Reprise 3/5 : une commune est un lieu AVANT d'être une étiquette
        // (« Le SAVS Vesoul 03 84… », « CMP Lure 9h » : la commune garde la
        // lecture). Une étiquette de la liste fermée reste une étiquette.
        final etiquette = _etiquettesDeFormulaire.contains(cle);
        if (!etiquette && _communesUnMot.contains(cle)) return false;
        if (!frenchFirstNames.contains(cle) || etiquette) {
          continue;
        }
      }
      if (!ligneEnCapitales && _siglesDAdministration.contains(mot)) continue;
      if (_peutEtreUnLieuOuUnNom(cle) &&
          !(_etiquettesDeFormulaire.contains(cle) &&
              mot == mot.toLowerCase())) {
        return false;
      }
      if (!_estUnNonLieu(mot, ligneEnCapitales: ligneEnCapitales)) return false;
    }
    return true;
  }

  /// Jours, mois et qualificatifs d'un service (formes normalisées par
  /// [_normalise]) : P2-463, sonde sur #813. Derrière un sigle du soin, ils ne
  /// nomment pas un établissement (« au CMP Lundi », « du SAMSAH Renforcé »).
  /// Liste fermée, sans nom de lieu ni point cardinal (« SAVS Nord » reste
  /// masqué : dans le doute on masque, `LIMITES.md`). « mars » et « avril »
  /// en sont absents : ce sont aussi des communes (07, 23, 42 ; 54), et
  /// « CMP Mars (07320) » nomme un lieu de domicile ; la sonde sur #828 a
  /// montré que les lire comme des mois les faisait sortir du masquage.
  /// Coût assumé : « CMP Mars prochain » reste masqué, comme avant P2-463.
  static final Set<String> _jourOuQualificatif = {
    ..._joursDeLaSemaine,
    ..._moisSansHomonyme,
    'mai',
    ..._qualificatifsDeService,
    'mobile', 'geriatrique', 'psychiatrique', 'pediatrique', 'therapeutique', //
  };

  /// Vrai si [nom] est un sigle de [etablissementTypesDuSoin] (en capitales)
  /// suivi SEULEMENT de jours, de mois ou de qualificatifs de
  /// [_jourOuQualificatif] (P2-463). Ne lit que la forme, jamais n'imprime la
  /// valeur. Règle SOUSTRACTIVE sur le seul ajout de P2-454 : avant #813 aucun
  /// de ces sigles n'était masqué, la lecture de `main` d'avant ne change pas.
  static bool _sigleDuSoinEtQualificatif(String nom) {
    var sigle = '';
    for (final k in etablissementTypesDuSoin) {
      if (k == k.toUpperCase() &&
          nom.startsWith(k) &&
          k.length > sigle.length &&
          nom.length > k.length &&
          (nom[k.length] == ' ' || nom[k.length] == '\t')) {
        sigle = k;
      }
    }
    if (sigle.isEmpty) return false;
    final mots = nom
        .substring(sigle.length)
        .split(RegExp(r'[ \t]+'))
        .where((m) => m.isNotEmpty)
        .toList();
    return mots.isNotEmpty &&
        mots.every((m) => _jourOuQualificatif.contains(_normalise(m)));
  }

  @override
  List<DetectedEntity> detect(String text) => detectEcrit(text, text);

  /// Comme [detect] sur [text], la casse du mot qui suit le type étant lue
  /// dans [ecrit] : le texte tel que l'auteur l'a écrit, de **même longueur**
  /// que [text] (`MinusculesRecapitaliseDetector` lit un texte d'ombre où tout
  /// est capitalisé, et ne sait plus ce qui l'était). Voir
  /// [_longueurAvantMotHorsNom].
  List<DetectedEntity> detectEcrit(String text, String ecrit) {
    if (ecrit.length != text.length) ecrit = text;
    final results = <DetectedEntity>[];
    for (final match
        in (lectureAjoutee ? _pattern : _patternMain).allMatches(text)) {
      if (_typeEtMotsGeneriques(match.group(0)!)) continue;
      if (_sigleDuSoinEtQualificatif(match.group(0)!)) continue;
      if (_typeDuSoinDerriereUnMot(text, match,
          lectureAjoutee: lectureAjoutee)) {
        continue;
      }
      // P2-487 : insécable après un mot-clé hors sigle, jamais dans une voie
      // (l'adresse garde la main, comme sur `main`) et seulement devant un nom
      // propre d'établissement (reprise 1/5 : « Centre⍽Ville » reste en clair).
      if (lectureAjoutee &&
          _insecableApresMotCle(match.group(0)!) &&
          (_commenceDansUneVoie(text, match) ||
              !_nomPropreApresInsecable(match.group(0)!))) {
        continue;
      }
      // P2-462, reprise 1/5 : une lecture que `main` ne faisait pas et dont le
      // « lieu » n'en est pas un (étiquette, jour, qualificatif, sigle) n'est
      // pas masquée : l'emploi générique reste en clair.
      if (lectureAjoutee && _lectureAjoutee(text, match)) {
        if (_commenceDansUneVoie(text, match)) continue;
        if (_nonLieuApresSigle(text, match)) continue;
      }
      // P2-522 : coupé devant « après », « avant »… (voir
      // [_motsHorsNomApresType]) ; rien si seul le type reste.
      // Lecture de `main` (coupe éteinte, voir `RegleAdditive`) : aucune coupe.
      final coupe = coupeRecit522.eteinte
          ? (garde: match.group(0)!.length, finRecit: -1)
          : _coupeAvantMotHorsNom(
              match.group(0)!, ecrit.substring(match.start, match.end));
      final garde = coupe.garde;
      final finRecit = match.start + coupe.finRecit;
      if (garde == 0) {
        // Rien ne reste : le récit lisible va du type à la fin du récit.
        coupeRecit522.signale(match.start, finRecit);
        continue;
      }
      final fin = match.start + garde;
      if (fin != match.end &&
          _typeEtMotsGeneriques(match.group(0)!.substring(0, garde))) {
        coupeRecit522.signale(match.start, finRecit);
        continue;
      }
      if (fin != match.end) coupeRecit522.signale(fin, finRecit);
      results.add(
        DetectedEntity(
          type: EntityType.etablissement,
          start: match.start,
          end: fin,
          value: text.substring(match.start, fin),
          confidence: 0.7,
        ),
      );
    }
    if (lectureAjoutee) {
      results.addAll(_typesSansSigle(text, results));
      results.sort((a, b) => a.start - b.start);
    }
    return results;
  }
}
