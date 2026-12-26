import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1154 : « sa fille yvette » laissait le prénom en clair.
void main() {
  test('le prénom derrière un lien de parenté est masqué', () async {
    for (final t in [
      'sa fille yvette a appelé, elle passera demain.',
      'son frère, simone, est passé ce soir.',
      'visite de sa petite-fille simone.',
      'sa petite fille yvette viendra.',
      'sa fille aînée yvette viendra.',
      'Visite de son frère, simone, hier.',
      'SA FILLE YVETTE A APPELÉ.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText.toLowerCase(), isNot(contains('yvette')), reason: t);
      expect(r.maskedText.toLowerCase(), isNot(contains('simone')), reason: t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('un état ou un mot courant reste lisible', () async {
    for (final t in [
      'sa fille aînée viendra demain.',
      'son frère, absent, sera rappelé.',
      'sa mère, inquiète, a téléphoné.',
      'sa tante, rose de colère, est partie.',
      'la mère et le père sont venus.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
  });
}
