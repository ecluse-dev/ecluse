import '../detector.dart';
import '../entity.dart';
import 'iban_detector.dart';

/// Détecteur de BIC (code SWIFT d'une banque), P2-1008, décision 270.
///
/// Huit ou onze caractères : quatre lettres (banque), un code pays réel, deux
/// caractères (lieu), trois facultatifs (agence). **Aucune clé de contrôle** :
/// un mot en capitales a souvent cette forme. Il n'est donc lu que derrière un
/// libellé (« BIC », « SWIFT », « code banque international ») ou à côté d'un
/// IBAN du même pays (« VIREMENT » a la forme d'un BIC monténégrin).
///
/// En minuscules (P2-1637), il n'est lu que derrière un libellé et d'un bloc.
/// Un mot ordinaire sur trois de huit ou onze lettres porte un code pays en
/// cinquième et sixième position : la liste [_words] écarte les plus probables,
/// et sans deux-points, « est » ou « n° », un pays autre que la France n'est lu
/// qu'en fin de ligne ou devant une ponctuation.
///
/// Rendu avec le type [EntityType.identifiant] : un type propre obligerait
/// chaque application qui énumère les types à le traiter (décision 279).
final class BicDetector implements EntityDetector {
  const BicDetector();

  @override
  EntityType get type => EntityType.identifiant;

  static const double _confidence = 0.75;

  static const Set<String> _countries = {
    'AD', 'AE', 'AF', 'AG', 'AI', 'AL', 'AM', 'AO', 'AQ', 'AR', 'AS', 'AT', //
    'AU', 'AW', 'AX', 'AZ', 'BA', 'BB', 'BD', 'BE', 'BF', 'BG', 'BH', 'BI',
    'BJ', 'BL', 'BM', 'BN', 'BO', 'BQ', 'BR', 'BS', 'BT', 'BV', 'BW', 'BY',
    'BZ', 'CA', 'CC', 'CD', 'CF', 'CG', 'CH', 'CI', 'CK', 'CL', 'CM', 'CN',
    'CO', 'CR', 'CU', 'CV', 'CW', 'CX', 'CY', 'CZ', 'DE', 'DJ', 'DK', 'DM',
    'DO', 'DZ', 'EC', 'EE', 'EG', 'EH', 'ER', 'ES', 'ET', 'FI', 'FJ', 'FK',
    'FM', 'FO', 'FR', 'GA', 'GB', 'GD', 'GE', 'GF', 'GG', 'GH', 'GI', 'GL',
    'GM', 'GN', 'GP', 'GQ', 'GR', 'GS', 'GT', 'GU', 'GW', 'GY', 'HK', 'HM',
    'HN', 'HR', 'HT', 'HU', 'ID', 'IE', 'IL', 'IM', 'IN', 'IO', 'IQ', 'IR',
    'IS', 'IT', 'JE', 'JM', 'JO', 'JP', 'KE', 'KG', 'KH', 'KI', 'KM', 'KN',
    'KP', 'KR', 'KW', 'KY', 'KZ', 'LA', 'LB', 'LC', 'LI', 'LK', 'LR', 'LS',
    'LT', 'LU', 'LV', 'LY', 'MA', 'MC', 'MD', 'ME', 'MF', 'MG', 'MH', 'MK',
    'ML', 'MM', 'MN', 'MO', 'MP', 'MQ', 'MR', 'MS', 'MT', 'MU', 'MV', 'MW',
    'MX', 'MY', 'MZ', 'NA', 'NC', 'NE', 'NF', 'NG', 'NI', 'NL', 'NO', 'NP',
    'NR', 'NU', 'NZ', 'OM', 'PA', 'PE', 'PF', 'PG', 'PH', 'PK', 'PL', 'PM',
    'PN', 'PR', 'PS', 'PT', 'PW', 'PY', 'QA', 'RE', 'RO', 'RS', 'RU', 'RW',
    'SA', 'SB', 'SC', 'SD', 'SE', 'SG', 'SH', 'SI', 'SJ', 'SK', 'SL', 'SM',
    'SN', 'SO', 'SR', 'SS', 'ST', 'SV', 'SX', 'SY', 'SZ', 'TC', 'TD', 'TF',
    'TG', 'TH', 'TJ', 'TK', 'TL', 'TM', 'TN', 'TO', 'TR', 'TT', 'TV', 'TW',
    'TZ', 'UA', 'UG', 'UM', 'US', 'UY', 'UZ', 'VA', 'VC', 'VE', 'VG', 'VI',
    'VN', 'VU', 'WF', 'WS', 'XK', 'YE', 'YT', 'ZA', 'ZM', 'ZW',
  };

  /// Territoires dont les comptes portent un IBAN « FR ».
  static const Set<String> _frenchIban = {
    'FR', 'GF', 'GP', 'MQ', 'RE', 'YT', 'PM', 'BL', 'MF', 'NC', 'PF', 'WF', //
    'TF', 'MC',
  };

  /// Quatre lettres, pays (groupe 1), lieu, agence : d'un bloc ou par groupes
  /// séparés d'une espace (« AGRI FR PP 886 »).
  static const String _shape = r'[A-Z]{4}[ \u00A0]?([A-Z]{2})[ \u00A0]?'
      r'[A-Z0-9]{2}(?:[ \u00A0]?[A-Z0-9]{3})?(?![A-Za-z0-9_])';

  static final RegExp _candidate = RegExp('(?<![A-Za-z0-9_])$_shape');

  /// Libellé, précisions fermées, ponctuation. Le libellé se lit sans casse,
  /// la valeur en capitales seulement : d'où deux expressions.
  static final RegExp _label = RegExp(
    r'(?<![\p{L}\p{N}])(?:bic|swift|code[^\S\r\n]+banque[^\S\r\n]+'
    r'international)(?![\p{L}\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _separator = RegExp(
    r'(?:[^\S\r\n]*(?:[/()&-]|code\b|n°|bic\b|swift\b|de la banque\b))*'
    r'[^\S\r\n]*(?:[:=]|est\b(?:[^\S\r\n]+l[ea](?![A-Za-z0-9]))?)?[^\S\r\n]*(?:\r?\n[^\S\r\n]*)?["«]?[^\S\r\n]*',
    caseSensitive: false,
  );

  static final RegExp _value = RegExp(_shape);

  /// Valeur en minuscules : jamais par groupes, ni collée à la suite d'un mot
  /// (« communiqué », « demandez-le »).
  static final RegExp _lowerValue = RegExp(
    r'[a-z]{4}([a-z]{2})[a-z0-9]{2}(?:[a-z0-9]{3})?'
    r'(?![\p{L}\p{M}\p{N}_]|[-’\x27]\p{L})',
    unicode: true,
  );

  /// Mots qui peuvent suivre « BIC » et ont la forme d'un BIC.
  static const Set<String> _words = {
    'allemand', 'bancaire', 'belgique', 'chiffres', 'correcte', 'document', //
    'etranger', 'europeen', 'fluorescent', 'manquant', 'modifiee', 'monsieur',
    'obligatoire', 'paiement', 'relancer', 'societes', 'transmis', 'virement',
    'vraiment',
  };

  /// Ce qui annonce une valeur, au-delà d'une simple espace.
  static final RegExp _announces =
      RegExp(r'[:=]|n°|\best\b', caseSensitive: false);

  static final RegExp _closes = RegExp(
    r'[^\S\r\n]*(?:$|[\r\n.,;:!?()\[\]|/»"–—-])|\t',
  );

  int? _lowerEnd(String text, int start, String separator) {
    final value = _lowerValue.matchAsPrefix(text, start);
    if (value == null) return null;
    final country = value.group(1)!.toUpperCase();
    if (!_countries.contains(country) || _words.contains(value.group(0))) {
      return null;
    }
    final read = country == 'FR' ||
        _announces.hasMatch(separator) ||
        _closes.matchAsPrefix(text, value.end) != null;
    return read ? value.end : null;
  }

  /// Entre un IBAN et le BIC voisin : blancs, ponctuation, une fin de ligne.
  static final RegExp _between = RegExp(r'^[\s,;:/|()\[\]–—-]{0,12}$');

  @override
  List<DetectedEntity> detect(String text) {
    final found = <int, int>{};
    for (final label in _label.allMatches(text)) {
      final separator = _separator.matchAsPrefix(text, label.end);
      final start = separator?.end ?? label.end;
      if (start == label.end) continue;
      final value = _value.matchAsPrefix(text, start);
      if (value != null && _countries.contains(value.group(1))) {
        found[start] = value.end;
      } else if (separator != null) {
        final end = _lowerEnd(text, start, separator.group(0)!);
        if (end != null) found[start] = end;
      }
    }

    final ibans = const IbanDetector(cleInvalideFr: true).detect(text);
    if (ibans.isNotEmpty) {
      var next = 0;
      for (final m in _candidate.allMatches(text)) {
        final country = m.group(1)!;
        if (!_countries.contains(country)) continue;
        while (next < ibans.length && ibans[next].end <= m.start) {
          next++;
        }
        for (final iban in [
          if (next > 0) ibans[next - 1],
          if (next < ibans.length) ibans[next],
        ]) {
          final ibanCountry = iban.value.substring(0, 2).toUpperCase();
          if (ibanCountry != country &&
              !(ibanCountry == 'FR' && _frenchIban.contains(country))) {
            continue;
          }
          final gapStart = iban.end <= m.start ? iban.end : m.end;
          final gapEnd = iban.end <= m.start ? m.start : iban.start;
          if (gapStart <= gapEnd &&
              gapEnd - gapStart <= 12 &&
              _between.hasMatch(text.substring(gapStart, gapEnd))) {
            found[m.start] = m.end;
          }
        }
      }
    }

    return [
      for (final start in found.keys.toList()..sort())
        DetectedEntity(
          type: type,
          start: start,
          end: found[start]!,
          value: text.substring(start, found[start]!),
          confidence: _confidence,
        ),
    ];
  }
}
