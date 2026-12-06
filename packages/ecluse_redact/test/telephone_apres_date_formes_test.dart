import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-414 (décision 65, note 2 de la sonde sur #733) : le vrai numéro qui suit
/// une date n'en laisse aucun groupe en clair dans ce que reçoit le LLM
/// (`Ecluse.redact`) quand la date a des espaces insécables, quand le numéro
/// est à tirets ou à points, ou quand il est groupé 4-3-3. Avant : la lecture
/// du numéro après la date (P2-404) ne reconnaissait qu'une date à espaces,
/// points, tirets ou barres, et la fenêtre qui commence dans « 08/03/2006 »
/// pour un numéro 4-3-3 démarre en « 03/2006 » (le jour restait en clair, le
/// numéro en partie). Numéros et dates synthétiques.

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  const nb = ' ';
  const fin = ' ';
  final dates = <String>[
    '08/03/2006',
    '08.03.2006',
    '08-03-2006',
    '08 03 2006',
    '08${nb}03${nb}2006',
    '08${fin}03${fin}2006',
    '08${nb}03/2006',
  ];
  final numeros = <String, List<String>>{
    '04 54 56 28 41': ['04', '54', '56', '28', '41'],
    '03-11-08-25-55': ['03', '11', '08', '25', '55'],
    '03.11.08.25.55': ['03', '11', '08', '25', '55'],
    '0311 082 555': ['0311', '082', '555'],
    '0311-082-555': ['0311', '082', '555'],
    '0311.082.555': ['0311', '082', '555'],
    '03${nb}11${nb}08${nb}25${nb}55': ['03', '11', '08', '25', '55'],
    '0311${nb}082${nb}555': ['0311', '082', '555'],
  };
  final blancs = <String, String>{
    'espace': ' ',
    'retour': '\n',
    'insécable': nb,
    'fine insécable': fin,
    'retour Windows': '\r\n',
  };

  for (final d in dates) {
    for (final n in numeros.entries) {
      for (final b in blancs.entries) {
        final t = 'Vu le $d${b.value}${n.key} 150 euros';
        test('numéro entièrement masqué : ${_v(t)}', () async {
          final m = await masque(t);
          for (final g in n.value) {
            expect(m.contains(g), isFalse, reason: 'groupe $g dans ${_v(m)}');
          }
          expect(m, contains('[TELEPHONE_1]'));
          // La date que la fenêtre masquait reste masquée, sans jour orphelin.
          expect(m.contains('08'), isFalse, reason: _v(m));
        });
      }
    }
  }

  test('lecture ajoutée : la fenêtre actuelle n\'est pas retirée', () {
    final e = const TelephoneDetector().detect('Vu le 08/03/2006 0311 082 555');
    // Reprise 1 : la lecture de `main` (la fenêtre) reste telle quelle ; la
    // nouvelle lecture n'ajoute que le jour et la fin du numéro, que rien
    // d'autre ne couvrait.
    expect(e.map((x) => x.value), contains('03/2006 0311'));
    expect(e.map((x) => x.value), containsAll(['08', '03/2006 0311 082 555']));
  });

  test('restauration à l\'octet près', () async {
    for (final t in [
      'Vu le 08${nb}03${nb}2006\n04 54 56 28 41 150 euros',
      'Vu le 08${nb}03${nb}2006 03-11-08-25-55, Jeanne Morel',
      'Vu le 08${nb}03${nb}2006 0311 082 555.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('voisins : nom, établissement et adresse restent masqués', () async {
    for (final num in ['0311 082 555', '03-11-08-25-55']) {
      final m = await masque(
          'Mme Hélène Garcia, Clinique du Parc, vu le 08${nb}03${nb}2006 '
          '$num, 25000 Besançon, Pierre Durand.');
      expect(m, isNot(contains('Garcia')), reason: _v(m));
      expect(m, isNot(contains('Durand')), reason: _v(m));
      expect(m, isNot(contains('Parc')), reason: _v(m));
      expect(m, isNot(contains('25000')), reason: _v(m));
      expect(m.contains('082'), isFalse, reason: _v(m));
      expect(m.contains('25-55'), isFalse, reason: _v(m));
    }
  });

  group('témoins : une date suivie d\'autre chose n\'est pas masquée', () {
    const temoins = [
      'Vu le 12/03/2024 150 patients.',
      'Vu le 12/03/2024\n15 patients.',
      'Vu le 12/03/2024 à 14 h 30.',
      'Vu le 12/03/2024 14:30.',
      'Vu le 12/03/2024 pour 3 600 euros.',
    ];
    for (final t in temoins) {
      test(_v(t), () async => expect(await masque(t), t));
      final u = t.replaceAll('/', nb);
      test(_v(u), () async => expect(await masque(u), u));
    }
  });
}

String _v(String s) => s
    .replaceAll(' ', '⍽')
    .replaceAll(' ', '⎵')
    .replaceAll('\r', '␍')
    .replaceAll('\n', '⏎');
