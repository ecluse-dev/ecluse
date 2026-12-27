import 'package:ecluse_core/ecluse_core.dart';

/// Heure du jour (P2-1023), pour le masquage étendu seulement : « 14h »,
/// « 14 h 30 », « 11H45 », « 08:30 », « à 14 heures », « à midi ».
///
/// Une heure seule identifie peu ; jointe à une date et à un lieu, elle désigne
/// un passage ou un rendez-vous. La difficulté est la **durée**, écrite pareil
/// (« 3 h de route », « pendant 2 h ») : sans minutes écrites derrière « : »,
/// le mot qui précède ou qui suit décide. Un moment annonce une heure (« à »,
/// « vers », « dès »), une mesure annonce une durée (« pendant », « toutes
/// les »). Détecteur pur : il ne lit que le texte.
final class HeureDetector {
  const HeureDetector();

  static const String _e = r'[ \t\u00A0\u202F]';
  // « : » derrière un mot est une étiquette (« Heure:14:30 »), et la virgule
  // derrière une date la sépare de l'heure (« 12/03/2026,14h30 »).
  static const String _avant = r'(?:(?<![\p{L}\p{N}.,/:_\-])'
      r'|(?<=\p{L}[ \u00A0\u202F]?:)'
      r'|(?<=/\d\d,)|(?<=/(?:19|20)\d\d,))';
  // Derrière : « - » et « / » ne passent que devant une autre heure (plages
  // « 8h-12h », plannings « 10h/18h ») ; « 24h/24 » et « 12H-45 » ne passent
  // pas.
  static const String _apres = r'(?![\p{L}\p{N}_]|[.:]\p{N}|,(?!\d\d?/\d)\p{N}'
      r'|[\-/](?!\d{1,2}[ \u00A0\u202F]?[hH:]))';
  static const String _h24 = r'(?:[01]?\d|2[0-3])';
  static const String _quart =
      '(?:$_e+(?:et$_e+(?:quart|demie?)|moins$_e+(?:le$_e+)?quart))?';

  /// « 14h », « 14 h 30 », « 11H45 », « 14h07min », « 8 h et demie ».
  static final RegExp _enH = RegExp(
      '(?:$_avant|(?<=[hH][\\-/])|(?<=[hH][0-5]\\d[\\-/]))$_h24$_e?[hH]'
      '(?:$_e?[0-5]\\d(?:$_e?(?:min|mn|m))?)?$_quart$_apres',
      unicode: true);

  /// « 08:30 », « 14:05:12 ». Deux chiffres de minutes : « 2:1 » est un score.
  static final RegExp _enDeuxPoints = RegExp(
      '(?:$_avant|(?<=:[0-5]\\d[\\-/]))$_h24:[0-5]\\d(?::[0-5]\\d)?$_apres',
      unicode: true);

  /// Ce qui ouvre une heure écrite avec « heures », « midi » ou « minuit » :
  /// « 3 heures » seul est une durée.
  static const String _annonce =
      '(?<=(?<![\\p{L}])(?:[àÀ]|[Vv]ers|[Dd]ès|[Jj]usqu[\'’]à|[Aa]vant|'
      '[Aa]près|[Pp]our|[Dd]epuis|[Àà]$_e+partir$_e+de)$_e+)';

  /// « à 14 heures (30) », « avant midi ».
  static final RegExp _enMots = RegExp(
      '$_annonce(?:$_h24$_e+heures?(?:$_e+[0-5]\\d(?![\\p{N}]))?|midi|minuit)'
      '$_quart(?![\\p{L}\\p{N}_\\-])',
      unicode: true);

  /// Le premier nombre d'une plage elliptique : « entre 14 et 16 h ».
  static final RegExp _debutDePlage = RegExp(
      '(?:(?<![\\p{L}])(?:de|entre)$_e+|(?<![\\p{L}\\p{N}.,/\\-])(?=(?:[6-9]|1\\d|2[0-3])-))'
      '($_h24(?:$_e+(?:à|et)$_e+|-))\$',
      caseSensitive: false,
      unicode: true);

  /// La seconde borne d'une plage : « entre 22 h et 2 h ».
  static final RegExp _apresUneHeure =
      RegExp('[hH](?:[0-5]\\d)?$_e*(?:à|et|-|/)$_e*\$', unicode: true);

  /// « 3h15 du matin » : une heure, même très tôt.
  static final RegExp _suiteDeNuit = RegExp(
      '$_e+(?:du$_e+(?:matin|soir)|de$_e+(?:la$_e+nuit|l[\'’]après-midi))',
      unicode: true);

  /// « échelle 1:50 » : un rapport.
  static final RegExp _rapport = RegExp(
      '(?<![\\p{L}])(?:échelle|ratio|rapport|score|proportion)[^.;!?\\n\\r\\p{N}]{0,8}\$',
      caseSensitive: false,
      unicode: true);

  /// « Salle 14H », « clé n° 14H », « taille 8H » : un code, écrit avec un
  /// H majuscule et sans minutes.
  static final RegExp _code = RegExp(
      '(?<![\\p{L}])(?:[Ss]alle|[Cc]ase|[Vv]estiaire|[Cc]lé|[Tt]aille|[Rr]ayon|'
      '[Pp]orte|[Bb]ureau|[Cc]hambre|[Bb]ât\\.?|[Bb]âtiment)'
      '(?:$_e+n°)?$_e+\$',
      unicode: true);
  static final RegExp _enHMajuscule = RegExp(r'^\d{1,2}H$');

  /// Ce qui précède et fait lire un moment, même devant « de » (« de 8 h à »).
  static final RegExp _moment = RegExp(
      '(?<![\\p{L}])(?:à|vers|dès|jusqu[\'’]à|jusqu[\'’]au|avant|après|entre|'
      'à partir de|à compter de|rdv|rendez-vous)$_e*(?::$_e*)?\$',
      caseSensitive: false,
      unicode: true);

  /// Ce qui précède et fait lire une durée.
  static final RegExp _duree = RegExp(
      '(?<![\\p{L}])(?:pendant|durant|toutes$_e+les|'
      '(?:durée|amplitude|compteur|jeûne)(?:$_e+[\\p{L}]+){0,2}|journée$_e+type|'
      'chaque|en|dans|sous|plus$_e+de|moins$_e+de|au$_e+bout$_e+de|'
      'au$_e+moins|au$_e+plus|total(?:$_e+de)?|soit|duré|dure|durent|'
      'attendu|attend|attendre|dormi|resté|restée|reste|respecter|met|fait|'
      'postes?$_e+de|solde|moins|encore|prévois|'
      'prévoir|compter|tient|atteint|atteignent|travaillée?s?|travaille|'
      'comptée?s?|payée?s?|manque|(?:journées?|nuits?|postes?|vacations?)$_e+de|'
      'solde$_e+d[\'’]heures(?:$_e+\\p{L}+)?|autonomie[^.;!?\\n\\r\\p{N}]{0,30}|'
      'temps$_e+(?:de$_e+|d[\'’])[^.;!?\\n\\r\\p{N}]{0,24}|'
      'durée$_e+(?:de$_e+|d[\'’]|de$_e+l[\'’]|du$_e+)\\p{L}+)'
      '(?:$_e+de)?$_e*(?::$_e*)?\$',
      caseSensitive: false,
      unicode: true);

  /// « 3 h de route », « 2 h par jour », « 24 h sur 24 », « 2 h d'attente ».
  static final RegExp _suiteDeDuree = RegExp(
      '$_e+(?:(?:après|entre|mensuelles?|réparties|disponibles|maximum|minimum)'
      '(?![\\p{L}])|(?:de|par)$_e+(?!\\p{N})\\p{L}|d[\'’]\\p{L}|sur$_e+(?:24|7)|'
      '(?:hebdomadaires?|quotidiennes?|consécutives?|supplémentaires?)'
      '(?![\\p{L}]))',
      unicode: true);

  /// Une durée même derrière un mot de moment (« à 3 h de récupération »),
  /// et « 14 H et 16 F », un compte d'hommes et de femmes.
  static final RegExp _suiteSansDoute = RegExp(
      '$_e+(?:de$_e+(?:présence|travail|repos|sommeil|récupération)'
      '(?![\\p{L}])|sans$_e+pause(?![\\p{L}])|'
      // « à 6 à 8 heures d’intervalle » (P2-1384).
      'd[\'’]intervalle(?![\\p{L}])|'
      'et$_e+\\d+$_e*F(?![\\p{L}\\p{N}]))',
      unicode: true);

  /// « de 2 h à 4 h » : une plage, pas une durée.
  static final RegExp _suiteDePlage =
      RegExp('$_e*(?:à|au|jusqu[\'’]à|-|–)$_e*\\p{N}', unicode: true);

  /// Le premier nombre, nu, d'un intervalle : « 4 à » devant « 6 heures ».
  static final RegExp _nombreNu =
      RegExp('(?<![\\p{L}\\p{N}.,:/])\\d{1,2}$_e*(?:à|-)$_e*\$', unicode: true);

  /// Ce qui fait d'un intervalle une posologie ou une durée (P2-1384).
  static final RegExp _rythme = RegExp(
      '(?<![\\p{L}])(?:toutes$_e+les|chaque|pendant|durant|'
      '(?:intervalle|délai)$_e+de|espacée?s?$_e+de)$_e+\$',
      caseSensitive: false,
      unicode: true);

  /// « de 14 », « entre 14 » : le premier nombre ouvre une plage.
  static final RegExp _ouvrePlage = RegExp('(?<![\\p{L}])(?:de|entre)$_e+\$',
      caseSensitive: false, unicode: true);

  /// P2-1384 (garde G2 de P2-1355) : « toutes les 4 à 6 heures », « 4 à 6
  /// heures après la prise » sont des intervalles, pas des heures. Derrière un
  /// rythme, les deux écritures restent lisibles ; sinon seul « N à M
  /// heures » en toutes lettres, sans mot de moment ni « de » devant.
  bool _intervalle(String contexte, {required bool enMots}) {
    final premier = _nombreNu.firstMatch(contexte);
    if (premier == null) return false;
    final devant = contexte.substring(0, premier.start);
    return _rythme.hasMatch(devant) ||
        (enMots && !_moment.hasMatch(devant) && !_ouvrePlage.hasMatch(devant));
  }

  static final RegExp _petitChiffre = RegExp(r'^[0-5]:\d\d$');

  List<DetectedEntity> detect(String text) {
    final sortie = <DetectedEntity>[];
    void ajoute(int debut, int fin) => sortie.add(DetectedEntity(
          type: EntityType.heure,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.6,
        ));
    String avant(int debut) =>
        text.substring(debut > 48 ? debut - 48 : 0, debut);

    // Ajoute l'heure de [m], avec le début d'une plage elliptique.
    void heure(RegExpMatch m, String contexte) {
      final plage = _debutDePlage.firstMatch(contexte);
      ajoute(m.start - (plage?.group(1)!.length ?? 0), m.end);
    }

    for (final m in _enH.allMatches(text)) {
      if (_suiteSansDoute.matchAsPrefix(text, m.end) != null) continue;
      final contexte = avant(m.start);
      if (_intervalle(contexte, enMots: false)) continue;
      if (_enHMajuscule.hasMatch(m.group(0)!) && _code.hasMatch(contexte)) {
        continue;
      }
      // Une plage (« de 13h15 à 14h40 ») n'est pas une durée.
      final suivie = _suiteDePlage.matchAsPrefix(text, m.end) != null;
      if (!_debutDePlage.hasMatch(contexte) &&
          !_apresUneHeure.hasMatch(contexte) &&
          !_moment.hasMatch(contexte) &&
          !suivie) {
        if (contexte.endsWith('+') ||
            _duree.hasMatch(contexte) ||
            _suiteDeDuree.matchAsPrefix(text, m.end) != null) {
          continue;
        }
        // « 1h30 », « 3 h » : sans mot de moment, un petit nombre est le plus
        // souvent une durée. « 03h15 » garde son zéro d'horloge.
        final chiffres = m.group(0)!.split(RegExp(r'[^0-9]')).first;
        if (int.parse(chiffres) < 6 &&
            !(chiffres.length == 2 && chiffres.startsWith('0')) &&
            _suiteDeNuit.matchAsPrefix(text, m.end) == null) {
          continue;
        }
      }
      heure(m, contexte);
    }
    for (final m in _enDeuxPoints.allMatches(text)) {
      final contexte = avant(m.start);
      if (_rapport.hasMatch(contexte) ||
          (!_moment.hasMatch(contexte) &&
              (contexte.endsWith('+') ||
                  _duree.hasMatch(contexte) ||
                  // « 1:50 », « 3:16 » : une échelle, un rapport ou un verset
                  // plutôt qu'une heure, qui s'écrit alors « 03:16 ».
                  _petitChiffre.hasMatch(m.group(0)!)))) {
        continue;
      }
      ajoute(m.start, m.end);
    }
    for (final m in _enMots.allMatches(text)) {
      // « après 6 heures de travail » : une durée.
      if (_suiteSansDoute.matchAsPrefix(text, m.end) != null) continue;
      final contexte = avant(m.start);
      if (m.group(0)!.contains('heure') &&
          _intervalle(contexte, enMots: true)) {
        continue;
      }
      heure(m, contexte);
    }
    sortie
        .sort((a, b) => a.start != b.start ? a.start - b.start : b.end - a.end);
    var fin = 0;
    return [
      for (final e in sortie)
        if (e.start >= fin && (fin = e.end) > 0) e
    ];
  }
}
