import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-378 (décision du 5 décembre, point 42) : une civilité longue suivie d'un
/// mot qui est lui-même une civilité ou un titre est un nom, pas deux
/// civilités. Avant la correction, « Monsieur Me Paul.Me@exemple.fr » donnait
/// « Monsieur Me [EMAIL_1] » : le patronyme restait en clair. Textes
/// synthétiques ; chemin mesuré : `Ecluse.redact`, puis `Ecluse.restore`.
void main() {
  const longues = ['Monsieur', 'MONSIEUR', 'Madame'];
  const mots = ['Me', 'Mr', 'Pr', 'Dr', 'Mme', 'Mlle'];

  for (final civ in longues) {
    for (final mot in mots) {
      test('« $civ $mot Paul.$mot@exemple.fr » : $mot ne reste pas en clair',
          () async {
        final t = '$civ $mot Paul.$mot@exemple.fr';
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains(mot)), reason: 'cas $civ/$mot');
        expect(r.maskedText, isNot(contains('exemple.fr')));
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      });
    }
  }

  test('« Monsieur Me Paul.Me@exemple.fr ; Monsieur Me viendra. »', () async {
    const t = 'Monsieur Me Paul.Me@exemple.fr ; Monsieur Me viendra.';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, isNot(contains('Me')));
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });
}
