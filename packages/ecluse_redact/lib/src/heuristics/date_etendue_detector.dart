import 'package:ecluse_core/ecluse_core.dart';

/// Date écrite dans le texte (P2-1023), pour le masquage étendu seulement :
/// « 12/03/2026 », « 2026-03-12 », « 12 mars », « 1er janvier 2026 »,
/// « 3 au 7 février », « mars 2026 », « le 12/03 ».
///
/// La difficulté est ce qui s'écrit comme une date sans en être une : douleur
/// (« 5/10 »), tension (« 13/7 »), part (« 1/4 »), liste de jours
/// (« 14-15-16 »), version. D'où deux exigences : avec « - », « . » ou des
/// blancs, une **année à quatre chiffres** ; sans année, « jj/mm » sur deux
/// chiffres, ou un mois à zéro initial, ou un mot de date devant.
///
/// La date de naissance n'est pas lue ici comme telle : `DateNaissanceDetector`
/// la masque avec ou sans l'option, et l'emporte. Détecteur pur.
final class DateEtendueDetector {
  const DateEtendueDetector();

  static const String _e = r'[ \t\u00A0\u202F]';
  // Une virgule collée à une heure ne colle pas la date : « 14h30,12/03 ».
  static const String _avant =
      r'(?:(?<![\p{L}\p{N}_/\\]|\p{N}[.,:\-])|(?<=[hH][0-5]\d,))';
  static const String _apres =
      r'(?![\p{L}\p{N}_/\\]|[.:\-]\p{N}|,(?!\d{1,2}[ \u00A0\u202F]?[hH:])\p{N})';

  /// Tirets d'un traitement de texte : insécable, demi-cadratin, moins…
  static const String _tirets = r'\-\u2010-\u2015\u2212';
  static const String _jour = r'(?:3[01]|[12]\d|0?[1-9])';
  static const String _mm = r'(?:1[0-2]|0?[1-9])';
  static const String _annee = r'(?:19|20)\d\d';

  static const String _mois = '(?:janvier|février|fevrier|mars|avril|mai|juin|'
      'juillet|août|aout|septembre|octobre|novembre|décembre|decembre|'
      '(?:janv|févr|fevr|fév|avr|juil|sept|oct|nov|déc)(?![\\p{L}])\\.?)';

  static const String _quantieme = '(?:1er|1ᵉʳ|$_jour)';

  /// Formes qui se suffisent à elles-mêmes.
  static final List<RegExp> _completes = [
    // jj/mm/aaaa, jj/mm/aa (jour et mois sur deux chiffres pour « aa »).
    RegExp(
        '$_avant(?:$_jour/$_mm/$_annee|'
        '(?:3[01]|[12]\\d|0[1-9])/(?:1[0-2]|0[1-9])/\\d\\d)$_apres',
        unicode: true),
    // jj-mm-aaaa, jj.mm.aaaa, jj mm aaaa : même séparateur deux fois.
    RegExp(
        '$_avant$_jour([ .\u00A0\u202F$_tirets])(?:1[0-2]|0[1-9])\\1'
        '$_annee$_apres',
        unicode: true),
    // ISO et sa variante à barres.
    RegExp(
        '$_avant$_annee([/$_tirets])(?:1[0-2]|0[1-9])\\1'
        '(?:3[01]|[12]\\d|0[1-9])(?=T\\d|$_apres)',
        unicode: true),
    // mm/aaaa.
    RegExp('$_avant(?:1[0-2]|0[1-9])/$_annee$_apres', unicode: true),
    // « 12 mars », « 1er janvier 2026 », « 3 au 7 février », « 14 et 16 mai ».
    RegExp(
        // Répétition bornée : sans borne, chaque nombre d'une longue liste
        // la parcourait jusqu'au bout (temps quadratique, P2-1036). Un mois
        // a 31 jours.
        '$_avant(?:$_quantieme$_e*(?:au|et|à|,|[$_tirets])$_e*){0,30}'
        '$_quantieme$_e+'
        '$_mois(?![\\p{L}])(?:$_e+$_annee(?![\\p{N}]))?',
        caseSensitive: false, unicode: true),
    // « mars 2026 », « sept. 2025 ».
    RegExp('(?<![\\p{L}])$_mois$_e+$_annee(?![\\p{N}])',
        caseSensitive: false, unicode: true),
  ];

  /// « jj/mm » ; le groupe 1 est le jour, le 2 le mois.
  static final RegExp _courte = RegExp(
      '$_avant(3[01]|[12]\\d|0?[1-9])/(1[0-2]|0?[1-9])$_apres',
      unicode: true);

  static final RegExp _motDeDate = RegExp(
      '(?<![\\p{L}])(?:le|du|au|depuis|avant)$_e+\$',
      caseSensitive: false,
      unicode: true);

  /// « EVA 10/10 », « douleur cotée à 10/10 », « TA 12/08 » : une mesure.
  static final RegExp _mesure = RegExp(
      '(?<![\\p{L}])(?:eva|douleur|note|score|cotée?|évaluée?|tension|ta|'
      'glasgow|n°|version|v)(?![\\p{L}])[^.;!?\\n\\r\\p{N}]{0,20}\$',
      caseSensitive: false,
      unicode: true);

  List<DetectedEntity> detect(String text) {
    final sortie = <DetectedEntity>[];
    void ajoute(int debut, int fin) => sortie.add(DetectedEntity(
          type: EntityType.date,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.6,
        ));

    for (final motif in _completes) {
      for (final m in motif.allMatches(text)) {
        ajoute(m.start, m.end);
      }
    }
    for (final m in _courte.allMatches(text)) {
      final jour = m.group(1)!;
      final mois = m.group(2)!;
      final contexte = text.substring(m.start > 32 ? m.start - 32 : 0, m.start);
      if (_mesure.hasMatch(contexte)) continue;
      if ((jour.length == 2 && mois.length == 2) ||
          mois.startsWith('0') ||
          _motDeDate.hasMatch(contexte)) {
        ajoute(m.start, m.end);
      }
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
