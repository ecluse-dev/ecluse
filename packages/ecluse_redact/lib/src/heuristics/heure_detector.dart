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
  static const String _avant = r'(?<![\p{L}\p{N}.,/:_\-])';
  // Derrière : « - » et « / » ne passent que devant une autre heure (plages
  // « 8h-12h », plannings « 10h/18h ») ; « 24h/24 » et « 12H-45 » ne passent
  // pas.
  static const String _apres =
      r'(?![\p{L}\p{N}_]|[.,:]\p{N}|[\-/](?!\d{1,2}[ \u00A0\u202F]?[hH:]))';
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
      'prévoir|compter)(?:$_e+de)?$_e*(?::$_e*)?\$',
      caseSensitive: false,
      unicode: true);

  /// « 3 h de route », « 2 h par jour », « 24 h sur 24 », « 2 h d'attente ».
  static final RegExp _suiteDeDuree = RegExp(
      '$_e+(?:(?:après|entre|mensuelles?|réparties|disponibles)(?![\\p{L}])|(?:de|par)$_e+(?!\\p{N})\\p{L}|d[\'’]\\p{L}|sur$_e+(?:24|7)|'
      '(?:hebdomadaires?|quotidiennes?|consécutives?|supplémentaires?)'
      '(?![\\p{L}]))',
      unicode: true);

  /// « de 2 h à 4 h » : une plage, pas une durée.
  static final RegExp _suiteDePlage =
      RegExp('$_e*(?:à|au|jusqu[\'’]à|-|–)$_e*\\p{N}', unicode: true);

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
        text.substring(debut > 24 ? debut - 24 : 0, debut);

    // Ajoute l'heure de [m], avec le début d'une plage elliptique.
    void heure(RegExpMatch m, String contexte) {
      final plage = _debutDePlage.firstMatch(contexte);
      ajoute(m.start - (plage?.group(1)!.length ?? 0), m.end);
    }

    for (final m in _enH.allMatches(text)) {
      final contexte = avant(m.start);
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
              (contexte.endsWith('+') || _duree.hasMatch(contexte)))) {
        continue;
      }
      ajoute(m.start, m.end);
    }
    for (final m in _enMots.allMatches(text)) {
      heure(m, avant(m.start));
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
