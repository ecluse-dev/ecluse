import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1005 : un numéro écrit avec « + » ou « 00 » et un indicatif réel est
/// masqué quel que soit le pays, parenthèses, tirets et points compris.
/// Numéros tirés au sort (graine fixe), jamais copiés.
void main() {
  const detector = TelephoneDetector();

  /// Chiffres en clair dans [texte] après résolution des chevauchements.
  String reste(String texte) {
    var sortie = texte;
    for (final e in resolveOverlaps(detector.detect(texte)).reversed) {
      sortie = sortie.replaceRange(e.start, e.end, '¤');
    }
    return sortie;
  }

  const indicatifs = [
    '1', '7', '20', '27', '30', '31', '43', '45', '46', '47', //
    '48', '52', '55', '61', '81', '86', '90', '91', '351', '358',
  ];

  final hasard = Random(1005);
  String chiffres(int n) => [
        1 + hasard.nextInt(9),
        for (var i = 1; i < n; i++) hasard.nextInt(10),
      ].join();

  final ecritures = <String, String Function(String)>{
    '+CC(0)AA-NNNNNNN': (cc) => '+$cc(0)${chiffres(2)}-${chiffres(7)}',
    '+CC (NNN) NNN-NNNN': (cc) =>
        '+$cc (${chiffres(3)}) ${chiffres(3)}-${chiffres(4)}',
    '+CC-NN-NNNN-NNNN': (cc) =>
        '+$cc-${chiffres(2)}-${chiffres(4)}-${chiffres(4)}',
    '+CC.NN.NNN.NNNN': (cc) =>
        '+$cc.${chiffres(2)}.${chiffres(3)}.${chiffres(4)}',
    '+CC NNN NNN NNN': (cc) =>
        '+$cc ${chiffres(3)} ${chiffres(3)} ${chiffres(3)}',
    '+CCNNNNNNNNN': (cc) => '+$cc${chiffres(9)}',
    '(+CC) NN NN NN NN': (cc) => '(+$cc) ${chiffres(2)} ${chiffres(2)} '
        '${chiffres(2)} ${chiffres(2)}',
    '+(CC) NNNN NNNNN': (cc) => '+($cc) ${chiffres(4)} ${chiffres(5)}',
    '00CC NN NNNNNNN': (cc) => '00$cc ${chiffres(2)} ${chiffres(7)}',
    '00 CC (NNN) NNNNNN': (cc) => '00 $cc (${chiffres(3)}) ${chiffres(6)}',
  };

  for (final MapEntry(key: forme, value: ecrire) in ecritures.entries) {
    test('200 numéros « $forme » : aucun chiffre en clair', () {
      final fuites = <String>[];
      var n = 0;
      for (final cc in indicatifs) {
        for (var i = 0; i < 10; i++) {
          final texte = 'Joindre le ${ecrire(cc)} avant midi.';
          if (RegExp('[0-9]').hasMatch(reste(texte))) fuites.add(texte);
          n++;
        }
      }
      expect(n, 200);
      expect(fuites, isEmpty, reason: fuites.take(3).join(' | '));
    });
  }

  test('forme de la fiche', () {
    expect(reste('Tél : +31(0)55-1120314.'), 'Tél : ¤.');
  });

  test('témoins : références, montants, calculs et dimensions, au plus 10 %',
      () {
    final temoins = <String>[
      for (var i = 0; i < 10; i++) ...[
        'Référence 00${chiffres(8)} à rappeler.',
        'Commande n° 00${chiffres(10)}.',
        'Dossier 00 ${chiffres(2)} ${chiffres(3)} classé.',
        'Solde : +${chiffres(2)} ${chiffres(3)} ${chiffres(3)} € au bilan.',
        'Écart de +${chiffres(2)} ${chiffres(3)} ${chiffres(3)} euros.',
        'Calcul : ${chiffres(3)}+${chiffres(2)} ${chiffres(3)} = total.',
        'Cote +${chiffres(4)}.${chiffres(2)} mm sur ${chiffres(3)} x '
            '${chiffres(3)}.',
        'Gain de +${chiffres(2)}.${chiffres(3)}.${chiffres(3)} unités.',
        'Lot 00-${chiffres(4)}-${chiffres(2)} réceptionné.',
        'Indice +${chiffres(3)} % en ${chiffres(4)}.',
      ],
    ];
    final masques = [
      for (final t in temoins)
        if (detector.detect(t).isNotEmpty) t,
    ];
    print('témoins masqués : ${masques.length} / ${temoins.length}');
    expect(masques.length * 10, lessThanOrEqualTo(temoins.length),
        reason: masques.take(5).join(' | '));
  });

  test('une référence écrite en « 00 » reste lisible', () {
    for (final texte in [
      'Référence 0045 821345678',
      'Réf. 0046 701234567 à rappeler.',
      'Dossier n° 0047 912345678.',
      'Commande : 0031 612345678',
    ]) {
      expect(reste(texte), texte, reason: texte);
    }
  });

  test('derrière « + » ou un mot du téléphone, le numéro reste masqué', () {
    expect(reste('Référence : +45 82 13 45 67'), 'Référence : ¤');
    expect(reste('Tél n° 0045 82134567'), 'Tél n° ¤');
    expect(reste('Contact du dossier : 0045 82134567'),
        'Contact du dossier : ¤');
  });

  test('un pays déjà listé garde sa longueur, sauf parenthèses', () {
    for (final texte in ['+32 475 123456789', '+41 79 123 45']) {
      expect(reste(texte), texte, reason: texte);
    }
  });

  test('indicatif inconnu : rien', () {
    for (final indicatif in ['28', '83', '89', '999', '800']) {
      expect(detector.detect('Voir +$indicatif 123 456 789.'), isEmpty,
          reason: indicatif);
    }
  });

  test('une date qui suit le numéro n\'est pas avalée', () {
    expect(reste('+31 55 1120314 01/03/2026'), '¤ 01/03/2026');
    expect(reste('+45 12 34 56 78 le 3 mai'), '¤ le 3 mai');
  });

  test('coût linéaire sur de longues suites', () {
    final chrono = Stopwatch()..start();
    detector.detect('+31 ${'12 ' * 50000}');
    detector.detect('+31(1)' * 20000);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 20)));
  });
}
