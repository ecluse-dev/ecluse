import '../detector.dart';
import '../entity.dart';
import '../luhn.dart';

/// Détecteur de cartes bancaires (P2-1007, décision 270).
///
/// Un numéro est reconnu à trois conditions réunies : 13 à 19 chiffres, écrits
/// collés ou en groupes (espaces, tirets), un préfixe d'un réseau connu à la
/// longueur que ce réseau émet, et une clé de Luhn juste (confiance 0,9).
/// Luhn seul laisse passer un numéro sur dix : la confiance n'est pas celle
/// d'une clé modulo 97.
///
/// **Clé fausse** derrière « carte », « carte bancaire » ou « CB » : masquée
/// quand même à confiance [confianceCleFausse], comme l'IBAN à clé invalide ;
/// `Ecluse.redact` l'accompagne de l'avertissement « à vérifier ».
///
/// **Date d'expiration et cryptogramme** : lus seulement à la suite d'une carte
/// masquée, jamais seuls.
///
/// Ce n'est pas un SIRET : quatorze chiffres collés commençant par 3, dont les
/// neuf premiers ont eux-mêmes une clé de Luhn juste (un SIREN) et les deux
/// suivants sont « 00 » (le début habituel d'un numéro d'établissement), sont
/// laissés, sauf derrière un libellé de carte.
final class CarteBancaireDetector implements EntityDetector {
  const CarteBancaireDetector();

  /// Confiance d'un numéro à préfixe de réseau et clé justes.
  static const double confiance = 0.9;

  /// Confiance d'un numéro à clé fausse annoncé par un libellé de carte.
  static const double confianceCleFausse = 0.3;

  /// Confiance de la date d'expiration et du cryptogramme d'une carte masquée.
  static const double _confianceAnnexe = 0.8;

  @override
  EntityType get type => EntityType.carteBancaire;

  static const String _blanc = r'[^\S\r\n]';
  static const String _sep = '(?:$_blanc{1,3}|-)';

  /// Écritures d'un numéro, de la plus longue à la plus courte : collée ;
  /// groupes de quatre et reste ; 4-6-5 (American Express) ; 4-6-4 (Diners).
  static final List<RegExp> _formes = [
    for (final corps in [
      r'\d{13,19}',
      '\\d{4}(?:$_sep\\d{4}){3}$_sep\\d{1,3}',
      '\\d{4}(?:$_sep\\d{4}){3}',
      '\\d{4}(?:$_sep\\d{4}){2}$_sep\\d{1,3}',
      '\\d{4}$_sep\\d{6}$_sep\\d{4,5}',
    ])
      RegExp('(?<![A-Za-z0-9])(?<![+]|\\d[.,])$corps(?![A-Za-z0-9]|[.,]\\d)'),
  ];

  /// Un chiffre juste avant : le candidat n'est que la fin d'une suite plus
  /// longue (IBAN, référence).
  static final RegExp _chiffreAvant = RegExp('\\d$_sep\$');

  /// Un groupe de quatre chiffres juste après : de même, un début de suite.
  static final RegExp _groupeApres = RegExp('$_sep\\d{4}(?!\\d)');

  static final RegExp _libelle = RegExp(
    '(?<![\\p{L}\\p{N}])(?:carte(?:$_blanc+(?:bancaire|bleue|visa|mastercard'
    '|de$_blanc+cr[ée]dit|de$_blanc+paiement))?|CB|mastercard)'
    '(?:$_blanc*(?:n[°o]\\.?|num[ée]ro))?(?:$_blanc*(?:[:=]|est))?$_blanc*\$',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _nonChiffres = RegExp(r'[^0-9]');

  static final RegExp _expiration = RegExp(
    '(?:exp(?:\\.|ire(?:$_blanc+(?:fin|le|en))?|iration)?'
    '|valable$_blanc+jusqu[\'’](?:au|à|en)|validit[ée])'
    '$_blanc*[:=]?$_blanc*((?:0[1-9]|1[0-2])$_blanc?[/\\-]$_blanc?'
    '(?:20\\d\\d|\\d\\d))(?![\\p{N}/\\-])',
    caseSensitive: false,
    unicode: true,
  );

  /// La date collée derrière le numéro, sans mot : « … 9012 08/29 ».
  static final RegExp _expirationNue = RegExp(
    '(?:$_blanc|[,;|]){1,3}((?:0[1-9]|1[0-2])/(?:20)?[2-4]\\d)(?![\\p{N}/])',
    unicode: true,
  );

  static final RegExp _cryptogramme = RegExp(
    '(?<![\\p{L}])(?:CVV2?|CVC2?|cryptogramme(?:$_blanc+visuel)?)'
    '$_blanc*(?:[:=]|est)?$_blanc*(\\d{3,4})(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Préfixe et longueur des réseaux connus.
  static bool _reseauConnu(String c) {
    final n = c.length;
    int tete(int k) => int.parse(c.substring(0, k));
    final deux = tete(2), trois = tete(3), quatre = tete(4);
    if (c[0] == '4') return n == 13 || n == 16 || n == 19; // Visa
    if (deux >= 51 && deux <= 55 || quatre >= 2221 && quatre <= 2720) {
      return n == 16; // Mastercard
    }
    if (deux == 34 || deux == 37) return n == 15; // American Express
    if (trois >= 300 && trois <= 305 ||
        deux == 36 ||
        deux == 38 ||
        deux == 39) {
      return n >= 14; // Diners
    }
    if (quatre == 6011 || trois >= 644 && trois <= 649 || deux == 65) {
      return n >= 16; // Discover
    }
    if (quatre >= 3528 && quatre <= 3589) return n >= 16; // JCB
    if (deux == 62) return n >= 16; // UnionPay
    if (deux == 50 || deux >= 56 && deux <= 58 || trois == 676) {
      return true; // Maestro
    }
    return quatre == 6759;
  }

  @override
  List<DetectedEntity> detect(String text) {
    final resultats = <DetectedEntity>[];
    final cartes = <(int, int)>[];
    bool pris(int a, int b) => cartes.any((c) => a < c.$2 && c.$1 < b);

    DetectedEntity entite(int a, int b, double c) => DetectedEntity(
          type: EntityType.carteBancaire,
          start: a,
          end: b,
          value: text.substring(a, b),
          confidence: c,
        );

    for (final (rang, forme) in _formes.indexed) {
      for (final m in forme.allMatches(text)) {
        if (pris(m.start, m.end)) continue;
        final chiffres = m[0]!.replaceAll(_nonChiffres, '');
        if (chiffres.length < 13 || chiffres.length > 19) continue;
        // Fenêtre bornée : le coût ne dépend pas de la place dans le texte.
        final avant = text.substring(m.start < 48 ? 0 : m.start - 48, m.start);
        final annonce = _libelle.hasMatch(avant);
        if (!annonce) {
          if (_chiffreAvant.hasMatch(avant)) continue;
          if (rang > 0 && _groupeApres.matchAsPrefix(text, m.end) != null) {
            continue;
          }
          if (rang == 0 &&
              chiffres.length == 14 &&
              chiffres.startsWith('3') &&
              chiffres.startsWith('00', 9) &&
              isLuhnValid(chiffres.substring(0, 9))) {
            continue;
          }
        }
        final juste = _reseauConnu(chiffres) && isLuhnValid(chiffres);
        if (!juste && !annonce) continue;
        // Derrière un libellé, une forme plus courte à clé juste peut suivre :
        // « carte 4… 123 » est le numéro puis son cryptogramme.
        if (!juste && rang == 1) continue;
        cartes.add((m.start, m.end));
        resultats.add(
            entite(m.start, m.end, juste ? confiance : confianceCleFausse));
      }
    }

    for (final (_, fin) in cartes) {
      var limite = fin + 90 < text.length ? fin + 90 : text.length;
      for (final (autre, _) in cartes) {
        if (autre > fin && autre < limite) limite = autre;
      }
      final suite = text.substring(fin, limite);
      void ajoute(RegExpMatch m) {
        final valeur = m[1]!;
        final a = fin + m.start + m[0]!.lastIndexOf(valeur);
        final entiteAnnexe = entite(a, a + valeur.length, _confianceAnnexe);
        if (!resultats.contains(entiteAnnexe)) resultats.add(entiteAnnexe);
      }

      final nue = _expirationNue.matchAsPrefix(suite);
      if (nue != null) ajoute(nue as RegExpMatch);
      for (final m in _expiration.allMatches(suite)) {
        ajoute(m);
      }
      for (final m in _cryptogramme.allMatches(suite)) {
        ajoute(m);
      }
    }
    resultats.sort((a, b) => a.start - b.start);
    return resultats;
  }
}
