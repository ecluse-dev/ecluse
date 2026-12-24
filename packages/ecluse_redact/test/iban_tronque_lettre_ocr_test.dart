import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1088 : la lecture OCR complétait un IBAN tronqué avec le début du mot
/// suivant (« O. Vautrin », « l'agent »), parce que « O », « I » et « l » sont
/// des lettres d'OCR. IBAN tirés avec graine, aucun n'est réel.
bool _cleJuste(String tronque, String suite, int manque) {
  final lettres = suite.replaceAll(RegExp('[^A-Za-z0-9]'), '');
  final s = tronque.replaceAll(' ', '') + lettres.substring(0, manque);
  if (s.length != 27) return false;
  final chiffres = (s.substring(4) + s.substring(0, 4))
      .toUpperCase()
      .split('')
      .map((c) => int.parse(c, radix: 36))
      .join();
  return BigInt.parse(chiffres) % BigInt.from(97) == BigInt.one;
}

void main() {
  const suites = [
    'O. Vautrin',
    'I. Vautrin',
    'l\'agent confirme',
    'Il confirme',
    'O Vautrin',
    'Olivier Vautrin',
    'O. V. confirme',
  ];

  List<String> ibans(int combien) {
    final alea = Random(1088);
    String chiffres(int n) => List.generate(n, (_) => alea.nextInt(10)).join();
    String iban() {
      final bban = chiffres(23);
      // « FR » vaut 1527 ; clé ISO 7064.
      final cle =
          98 - (BigInt.parse('${bban}152700') % BigInt.from(97)).toInt();
      final s = 'FR${cle.toString().padLeft(2, '0')}$bban';
      return [
        for (var i = 0; i < s.length; i += 4)
          s.substring(i, min(i + 4, s.length)),
      ].join(' ');
    }

    return [for (var i = 0; i < combien; i++) iban()];
  }

  for (final manque in [1, 2]) {
    for (final libelle in ['IBAN ', 'Virement vers ']) {
      test('$manque signe(s) en moins, « $libelle » : aucun mot entamé',
          () async {
        var entames = 0;
        var chiffresEnClair = 0;
        for (final complet in ibans(200)) {
          final tronque =
              complet.substring(0, complet.length - manque).trimRight();
          for (final suite in suites) {
            // « Il » pris en entier reste masqué : règle de P2-1074 (un mot
            // court entier peut être un patronyme), pas la lecture OCR.
            if (manque == 2 && suite.startsWith('Il ')) continue;
            // Clé juste par hasard avec les lettres du mot (environ 1 sur
            // 97) : c'est un IBAN valide pour le détecteur strict.
            // Clé juste avec la lettre lue « 0 » ou « 1 » : la lettre est le
            // dernier signe de l'IBAN, elle reste masquée (sonde de #1674).
            final relue = suite
                .replaceFirst(RegExp('^O'), '0')
                .replaceFirst(RegExp('^[Il]'), '1');
            if (_cleJuste(tronque, suite, manque) ||
                manque == 1 && _cleJuste(tronque, relue, 1)) {
              continue;
            }
            final r = await Ecluse.redact('$libelle$tronque $suite');
            // Le premier mot reste lisible, ou est masqué en entier à part.
            final masque = r.maskedText;
            final mot = suite.split(RegExp('[ .\']')).first;
            final apres = masque.substring(masque.indexOf(']') + 1);
            if (!RegExp('^[ .]*(\\[[A-Z_]+_[0-9]+\\]|$mot(?![a-z]))')
                .hasMatch(apres)) {
              entames++;
            }
            if (RegExp(r'[0-9]{4}').hasMatch(masque)) chiffresEnClair++;
          }
        }
        expect(entames, 0);
        expect(chiffresEnClair, 0);
      });
    }
  }

  test('clé lue par OCR, collée à un chiffre : IBAN masqué en entier',
      () async {
    var vus = 0;
    for (final complet in ibans(2000)) {
      final dernier = complet.split(' ').last;
      if (dernier.length != 3 || !dernier.substring(1).contains('0')) continue;
      final lu = complet.substring(0, complet.length - 2) +
          complet.substring(complet.length - 2).replaceAll('0', 'O');
      final r = await Ecluse.redact('IBAN $lu.');
      expect(r.maskedText, matches(r'^IBAN \[[A-Z]+_1\]\.$'));
      vus++;
    }
    expect(vus, greaterThan(100));
  });

  test('compte à lettre et clé « 11 » lue « II » : IBAN masqué en entier',
      () async {
    // « YII » ne porte aucun chiffre et appartient pourtant à l'IBAN.
    var vus = 0;
    for (final complet in ibans(3000)) {
      final compact = complet.replaceAll(' ', '');
      if (!compact.endsWith('11')) continue;
      final debut = compact.substring(0, 24);
      final lu = '${debut.replaceRange(2, 4, '00')}YII';
      final r = await Ecluse.redact('IBAN $lu.');
      expect(r.maskedText.contains('YII'), isFalse);
      vus++;
    }
    expect(vus, greaterThan(5));
  });

  test('dernier signe séparé, clé juste ou non : rien de l’IBAN en clair',
      () async {
    for (final lu in [
      'FR81 5523 6632 2o01 4448 7600 75 o',
      'FR70 96403 04574 51596392204 2 l',
      'FR18 I643 5921 2447 3363 9082 1 O O',
      'FR62 4009 605o 7535 1424 O143 88 S',
      'FR28 6757 6589 9554 3421 0193 OI I',
    ]) {
      final r = await Ecluse.redact('IBAN $lu.');
      expect(r.maskedText, matches(r'^IBAN \[[A-Z]+_1\]\.$'), reason: lu);
    }
  });
}
