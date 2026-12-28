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
    r'[^\S\r\n]*(?:[:=]|est\b(?:[^\S\r\n]+(?:le|la)\b)?)?'
    r'[^\S\r\n]*(?:\r?\n[^\S\r\n]*)?["«]?[^\S\r\n]*',
    caseSensitive: false,
  );

  static final RegExp _value = RegExp(_shape);

  /// « est le », « est la » (P2-1496) : un nom suit aussi souvent qu'un code.
  static final RegExp _article = RegExp(
    r'est\b[^\S\r\n]+(?:le|la)\b',
    caseSensitive: false,
  );
  static final RegExp _blank = RegExp(r'[ \u00A0]');
  static final RegExp _digit = RegExp('[0-9]');
  static final RegExp _bicWithoutDigit = RegExp(
    r'^[A-Z]{6}(?:(?:PP|FF|BB|MM)(?:[A-Z]{3})?|[A-Z]{2}XXX)$',
    caseSensitive: false,
  );

  /// Derrière un article, un BIC sans blanc, ou dont un groupe porte un
  /// chiffre : « PAUL ROUX » a la forme d'un BIC, et lu comme tel, le dossier
  /// n'apprendrait plus le patronyme. Deux mots de quatre lettres suivis d'un
  /// numéro (« PAUL ROUX 250 ») restent un nom.
  static bool _plausibleAfterArticle(String value) {
    final groups = value.split(_blank);
    // P2-1595 : « DOCUMENT », « BESANCON », « VIREMENT » ont la forme d'un
    // BIC. D'un seul tenant, il faut ce qu'un mot n'a pas : un chiffre ou une
    // terminaison de BIC. « FR » en 5e et 6e lettres ne suffit pas :
    // « GEOFFROY », « CHIFFRES », « MONTFRIN » (décision 376).
    if (groups.length == 1) {
      return value.contains(_digit) || _bicWithoutDigit.hasMatch(value);
    }
    if (!value.contains(_digit)) return false;
    return !(groups[0].length == 4 &&
        groups[1].length == 4 &&
        !groups[1].contains(_digit));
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
      if (value != null &&
          _countries.contains(value.group(1)) &&
          (!_article.hasMatch(separator!.group(0)!) ||
              _plausibleAfterArticle(value.group(0)!))) {
        found[start] = value.end;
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
