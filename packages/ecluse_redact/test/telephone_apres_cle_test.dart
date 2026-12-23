import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-949 : derrière un identifiant dont la clé va de « 01 » à « 09 », la
/// fenêtre du téléphone commençait sur la clé (« 05 06 39 98 41 ») et les deux
/// derniers chiffres du vrai numéro restaient lisibles. NIR à clé calculée,
/// IBAN à clé calculée, numéros inventés : données synthétiques.

/// NIR né en mai 1985 dont la clé vaut [cle], écrit en groupes, clé à part.
String _nir(int cle) {
  for (var i = 1;; i++) {
    final b = '1850525${'$i'.padLeft(3, '0')}001';
    if (97 - int.parse(b) % 97 == cle) {
      return '1 85 05 25 ${b.substring(7, 10)} 001 ${'$cle'.padLeft(2, '0')}';
    }
  }
}

/// IBAN français dont la clé RIB (les deux derniers chiffres, écrits à part)
/// vaut [cle] ; la clé de contrôle IBAN est calculée.
String _iban(int cle) {
  final corps = '30006000011234567890';
  final bban = '$corps${'1'}${'$cle'.padLeft(2, '0')}';
  var reste = 0;
  for (final c in '${bban}152700'.split('')) {
    reste = (reste * 10 + int.parse(c)) % 97;
  }
  final controle = '${98 - reste}'.padLeft(2, '0');
  return 'FR$controle $corps${'1'} ${'$cle'.padLeft(2, '0')}';
}

/// Groupes de chiffres du numéro d'indice [i] (100 numéros distincts).
List<String> _numero(int i) => [
      '06',
      '${10 + i % 80}'.padLeft(2, '0'),
      '${11 + (i * 7) % 80}',
      '${12 + (i * 3) % 80}',
      '${13 + (i * 11) % 80}',
    ];

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

/// Chiffres de [masque] hors des jetons.
String _chiffresLisibles(String masque) => masque
    .replaceAll(RegExp(r'\[[A-Z_]+_[0-9]+\]'), '')
    .replaceAll(RegExp('[^0-9]'), '');

void main() {
  for (final (nom, porteur) in [('NIR', _nir), ('IBAN', _iban)]) {
    test('200 numéros derrière un $nom à clé 01 à 09 : aucun chiffre lisible',
        () async {
      final fuites = <String>[];
      var n = 0;
      for (var i = 0; i < 67; i++) {
        for (final sep in [' ', '.', '-']) {
          if (n == 200) break;
          n++;
          final t = 'Réf ${porteur(1 + i % 9)} ${_numero(i).join(sep)}';
          final m = await _masque(t);
          final reste = _chiffresLisibles(m);
          if (reste.isNotEmpty) fuites.add('$t => $m');
        }
      }
      expect(n, 200);
      expect(fuites, isEmpty, reason: '${fuites.length} / 200');
    });
  }

  test('même fuite derrière un nombre à deux chiffres quelconque', () async {
    final m = await _masque('Bâtiment 05 06 39 98 41 27');
    expect(_chiffresLisibles(m), isEmpty);
  });

  test('derrière un NIR : une date rendue lisible par P2-941 le reste',
      () async {
    for (var cle = 1; cle <= 9; cle++) {
      for (final date in ['12/03/2024', '12 03 2024', '01-12-2026']) {
        final m = await _masque('NIR ${_nir(cle)} $date');
        expect(m, contains(date), reason: '$cle $date');
      }
    }
  });

  test('une date suivie d’une heure n’est pas relue comme un numéro', () async {
    final m = await _masque('05 01/1999 04 54 patients');
    expect(m, contains('54'));
  });
}
