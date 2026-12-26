import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1189 : « Nom : Absent » et « M. Absent est venu. » laissaient le
/// patronyme en clair.
void main() {
  test('un mot d’état écrit comme un nom est masqué et restauré', () async {
    for (final t in [
      'Nom : Absent',
      'Nom : ABSENT',
      'Nom : Absente',
      'Nom : Repas',
      'Nom : REPAS',
      'M. Absent est venu.',
      'Mme Absent a appelé.',
      'M. Absente est venu.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText.toLowerCase(), isNot(contains('absent')), reason: t);
      expect(r.maskedText.toLowerCase(), isNot(contains('repas')), reason: t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('un état sans verbe ou en minuscules reste lisible', () async {
    for (final t in [
      'M. Absent ce matin',
      'Mme Retraitée depuis 2010.',
      'Mme Absente ce jour.',
      'Nom : absent',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
    expect((await Ecluse.redact('M. absent ce matin')).maskedText,
        '[NOM_1] ce matin');
  });
}
