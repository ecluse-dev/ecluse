// P2-1346 (F2 de P2-1326) : la ligne de nom d'une signature sans courriel à son
// nom, au-dessus d'un téléphone ou d'une adresse. Noms et numéros inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Patronymes inventés, construits par syllabes.
final List<String> _noms = [
  for (final a in ['VAUR', 'KERV', 'QUORV', 'BRISV'])
    for (final b in ['A', 'E', 'I', 'O', 'U'])
      for (final c in ['LEC', 'VAULT', 'NEC', 'DRON', 'QUET']) '$a$b$c',
];

const _coordonnees = [
  '06 39 98 00 01',
  '12 rue des Lilas\n25000 Besançon',
  '70000 VESOUL',
];

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  test('les trois formes de la fiche sont masquées', () async {
    final restes = <String>[];
    for (var i = 0; i < _noms.length; i++) {
      final n = _noms[i];
      final ligne = [
        '$n\nClaire',
        '$n\nJULIE',
        'CLAIRE $n',
        'MAÎTRE JULIE $n',
      ][i % 4];
      final t = 'Cordialement,\n\n$ligne\nSecrétaire\n'
          '${_coordonnees[i % _coordonnees.length]}';
      if ((await _masque(t)).contains(n)) restes.add(t);
    }
    expect(restes, isEmpty);
  });

  test('les coordonnées sur la ligne juste dessous suffisent', () async {
    for (final c in _coordonnees) {
      final s = await _masque('--\nMAÎTRE ZORWANE QUORVALEC\n$c');
      expect(s, isNot(contains('QUORVALEC')), reason: c);
    }
  });

  test('un prénom absent des listes est admis devant une fonction', () async {
    final s = await _masque('--\nZORWANE QUORVALEC\nSecrétaire\n70000 VESOUL');
    expect(s, isNot(contains('QUORVALEC')));
    expect(s, isNot(contains('ZORWANE')));
  });

  test('les enseignes et rubriques ne sont pas lues comme des noms', () async {
    for (final t in [
      '--\nPLEIN CIEL\n06 39 98 00 01',
      '--\nINTENDANCE\nMarie\n06 39 98 00 01\n',
      '--\nLINGERIE\nFleur\n06 39 98 00 01',
    ]) {
      final r = await Ecluse.redact(t);
      for (final mot in ['PLEIN', 'CIEL', 'INTENDANCE', 'LINGERIE']) {
        if (t.contains(mot)) expect(r.maskedText, contains(mot), reason: t);
      }
    }
  });

  test('sans téléphone ni adresse, rien de plus n’est masqué', () async {
    expect(await _masque('--\nQUORVALEC\nClaire\nSecrétaire'),
        contains('QUORVALEC'));
  });

  test('le titre d\'un document au-dessus d\'un téléphone reste lisible',
      () async {
    for (final titre in [
      'BILAN SANGUIN',
      'COMPTE RENDU',
      'TABLEAU NUTRITION'
    ]) {
      final r = await Ecluse.redact('$titre\nService de jour\n03 81 22 33 44');
      expect(r.maskedText, startsWith('$titre\n'), reason: titre);
    }
  });
}
