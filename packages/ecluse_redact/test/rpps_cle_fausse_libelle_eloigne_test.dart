import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1518 : un RPPS à clé fausse reste masqué quand son libellé est à la
/// ligne précédente, quand il est collé, entre parenthèses, ou coupé à la
/// ligne. Numéros fabriqués, à clé volontairement fausse.
void main() {
  const n = '10000000000';
  const masques = [
    'N° RPPS\n$n',
    'N° RPPS\r\n$n',
    'RPPS :\n$n\nSuite.',
    'RPPS$n',
    'RPPS($n)',
    'RPPS : ($n)',
    'RPPS ($n), médecin',
    'RPPS : 100000\n00000',
    'N° RPPS\n100 000\n000 00',
  ];
  for (final t in masques) {
    test('masqué : ${t.replaceAll('\n', '⏎').replaceAll('\r', '')}', () async {
      final r = await Ecluse.redact(t);
      expect(r.maskedText.replaceAll(RegExp(r'\[[A-Z]+_\d+\]'), ''),
          isNot(matches(RegExp('[0-9]'))));
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });
  }

  test('un nombre d’un autre objet reste lisible', () async {
    const temoins = [
      // En-tête de tableau : la première cellule est d'une autre colonne.
      'Référence;RPPS\n$n;x',
      'Référence | RPPS\n$n | x',
      // Libellé deux lignes plus haut.
      'RPPS\n\n$n',
      // Numéro incomplet suivi d'un compte, d'une date.
      'RPPS : 123456789\n12 patients',
      'RPPS : 123456\n12/03/2026',
      'RPPS\n123456789',
    ];
    for (final t in temoins) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });

  test('cinq chiffres suivis d’un nom : le nom reste masqué', () async {
    for (final t in [
      'RPPS : 100000\n00000 Sophie Lambert',
      'N° RPPS\n100000 00000 Sophie Lambert',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('Lambert')));
    }
  });
}
