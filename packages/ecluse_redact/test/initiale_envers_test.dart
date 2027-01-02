import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1810 (spec `agent/specs/P2-1780.md`) : « Colère répétée envers
/// Z. Zelgof » laissait le patronyme en clair.
void main() {
  test('« envers » introduit le nom derrière son initiale', () async {
    for (final nom in [
      'Brinenec', 'Kerlilin', 'Berger', 'Petit', 'Marchand', 'Blanc', //
    ]) {
      for (final t in [
        'Colère répétée envers Z. $nom.',
        'Envers Z. $nom, ton agressif.',
        'Méfiance envers M.-L. $nom ce soir.',
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('ce qui suit « envers » sans nommer personne reste lisible', () async {
    for (final t in [
      'Agressivité envers A. Personnel soignant.',
      'Respect envers B. Autrui.',
      'Violence envers C. Soignants.',
      'Méfiance envers D. Tous.',
      'Colère envers E. Lui.',
      'Étiquette mise à l’envers B. Peau.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });
}
