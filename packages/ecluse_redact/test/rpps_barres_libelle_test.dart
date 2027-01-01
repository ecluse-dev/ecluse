import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1519 : un RPPS écrit avec des barres, derrière son libellé, est masqué.
/// Numéros fabriqués : « 10000000008 » (clé juste), « 10000000000 » (fausse).
void main() {
  for (final n in [
    '100/000/000/08',
    '100/000/000/00',
    '100 / 000 / 000 / 00'
  ]) {
    for (final t in [
      'RPPS : $n',
      'N° RPPS\n$n',
      'RPPS$n',
      'RPPS ($n)',
      'Nom;RPPS\nZorbavel;$n\n',
    ]) {
      test('masqué : ${t.replaceAll('\n', '⏎')}', () async {
        final r = await Ecluse.redact(t);
        expect(r.maskedText.replaceAll(RegExp(r'\[[A-Z]+_\d+\]'), ''),
            isNot(matches(RegExp('[0-9]'))));
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      });
    }
  }

  test('dates, fractions et références à barres restent lisibles', () async {
    for (final t in [
      'RPPS : 12/03/2026',
      'RPPS : 12/03/2026 et 14/04/2026',
      'RPPS : 3/4',
      'RPPS : 100/000/000/000',
      'RPPS : 100/000/000',
      'Référence : 100/000/000/00',
      '100/000/000/00',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
    // Autre colonne du tableau : le numéro reste, quel que soit le reste.
    final r =
        await Ecluse.redact('Nom;RPPS;Dossier\nZorbavel;;100/000/000/00\n');
    expect(r.maskedText, contains('100/000/000/00'));
  });

  test('cinq chiffres suivis d’un nom : le nom reste masqué', () async {
    final r = await Ecluse.redact('RPPS : 100/000/00000 Sophie Lambert');
    expect(r.maskedText, isNot(contains('Lambert')));
  });
}
