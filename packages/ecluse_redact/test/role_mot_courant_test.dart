import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1251 : derrière « client », « salarié », « élève », « stagiaire », un mot
/// à capitale du vocabulaire courant reste lisible ; un nom reste masqué.
void main() {
  for (final t in const [
    'Le client Fauteuil est attendu.',
    'La salariée Bracelet : voir le stock.',
    'Notre stagiaire Lavabo est cassé.',
  ]) {
    test('reste lisible : $t', () async {
      expect((await Ecluse.redact(t)).maskedText, t);
    });
  }

  for (final t in const [
    'Le client Quorvaux est venu.',
    'La salariée Gardère est absente.',
    'Le client Gardère rappelle.',
    'La salariée Quorvaux-Bracelet est absente.',
    'Notre stagiaire De Quorvaux arrive.',
    'Le client\u00a0Quorvaux d’Ornans rappelle.',
  ]) {
    test('masqué et restauré : $t', () async {
      final r = await Ecluse.redact(t);
      for (final nom in const ['Quorvaux', 'Gardère']) {
        expect(r.maskedText, isNot(contains(nom)));
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });
  }

  test('devant un autre mot à capitale, le mot reste masqué', () async {
    final r = await Ecluse.redact('La salariée Bracelet Quorvaux est absente.');
    expect(r.maskedText, isNot(contains('Bracelet')));
  });
}
