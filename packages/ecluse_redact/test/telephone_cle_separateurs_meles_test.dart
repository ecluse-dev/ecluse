import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-968 : « … 05 06 39.98.41 27 » : la fenêtre commence sur la clé « 05 »
/// et s'arrête à « 41 » ; la seconde lecture de P2-949 exigeait un même
/// séparateur partout, les deux derniers chiffres restaient donc lisibles.
/// NIR à clé calculée, numéros inventés : données synthétiques.

/// NIR né en mai 1985 dont la clé vaut [cle], écrit en groupes, clé à part.
String _nir(int cle) {
  for (var i = 1;; i++) {
    final b = '1850525${'$i'.padLeft(3, '0')}001';
    if (97 - int.parse(b) % 97 == cle) {
      return '1 85 05 25 ${b.substring(7, 10)} 001 ${'$cle'.padLeft(2, '0')}';
    }
  }
}

/// Paires du numéro d'indice [i] (100 numéros distincts).
List<String> _numero(int i) => [
      '06',
      '${10 + i % 80}'.padLeft(2, '0'),
      '${11 + (i * 7) % 80}',
      '${12 + (i * 3) % 80}',
      '${13 + (i * 11) % 80}',
    ];

/// Écrit [paires] avec les quatre séparateurs [seps].
String _ecrit(List<String> paires, List<String> seps) =>
    '${paires[0]}${seps[0]}${paires[1]}${seps[1]}${paires[2]}'
    '${seps[2]}${paires[3]}${seps[3]}${paires[4]}';

/// Cent quadruplets de séparateurs non tous identiques.
const _meles = [' ', '.', '-', '/', '\u00A0', '\u202F'];

List<String> _sepsMeles(int i) {
  var a = i % 6;
  final b = (i ~/ 6) % 6;
  final c = (i ~/ 2) % 6;
  final d = (i ~/ 3 + 1) % 6;
  if (a == b && b == c && c == d) a = (a + 1) % 6;
  return [_meles[a], _meles[b], _meles[c], _meles[d]];
}

/// Groupes collés : une ou deux des trois premières jointures sont vides.
List<String> _sepsColles(int i) {
  const vides = [
    [0],
    [1],
    [2],
    [0, 1],
    [0, 2],
    [1, 2],
  ];
  final s = _sepsMeles(i);
  for (final v in vides[i % vides.length]) {
    s[v] = '';
  }
  return s;
}

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

/// Chiffres de [masque] hors des jetons.
String _chiffresLisibles(String masque) => masque
    .replaceAll(RegExp(r'\[[A-Z_]+_[0-9]+\]'), '')
    .replaceAll(RegExp('[^0-9]'), '');

void main() {
  for (final (forme, seps) in [
    ('séparateurs mêlés', _sepsMeles),
    ('groupes collés', _sepsColles),
  ]) {
    test('100 numéros derrière un NIR à clé 01 à 09, $forme', () async {
      final fuites = <String>[];
      for (var i = 0; i < 100; i++) {
        final t = 'NIR ${_nir(1 + i % 9)} ${_ecrit(_numero(i), seps(i))}';
        final m = await _masque(t);
        if (_chiffresLisibles(m).isNotEmpty) fuites.add('$t => $m');
      }
      expect(fuites, isEmpty, reason: '${fuites.length} / 100');
    });
  }

  test('le cas de la fiche, derrière un nombre quelconque', () async {
    for (final t in [
      '05 06 39.98.41 27',
      'Bâtiment 05 06-39 98/41.27',
      'Réf 05 0639.98.41 27',
    ]) {
      expect(_chiffresLisibles(await _masque(t)), isEmpty, reason: t);
    }
  });

  test('témoins : 40 dates suivies de nombres, au plus 10 % de masqués',
      () async {
    const dates = [
      '01/1999',
      '03.2024',
      '11-2025',
      '12 2026',
      '05/01/1999',
      '08 03 2006',
      '01.12.2024',
      '31-07-2023',
      '06/1987',
      '09 09 2019',
    ];
    const suites = ['04 54', '12 30', '08.15', '17-42'];
    final masques = <String>[];
    var n = 0;
    for (final date in dates) {
      for (final suite in suites) {
        n++;
        final t = '05 $date $suite patients';
        final m = await _masque(t);
        final fin = suite.substring(suite.length - 2);
        if (!m.contains('$fin patients')) masques.add('$t => $m');
      }
    }
    expect(n, 40);
    // ignore: avoid_print
    print('témoins date suivie de nombres : ${masques.length} / 40');
    expect(masques.length, lessThanOrEqualTo(4), reason: masques.join('\n'));
  });
}
