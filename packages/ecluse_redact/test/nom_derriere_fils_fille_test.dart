import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1680 (mesure `agent/specs/P2-1645.md`) : « fils Zelgof » laissait le
/// patronyme en clair 199 fois sur 200, « fille Zelgof » de même.
void main() {
  test('le nom derrière « fils » ou « fille » est masqué et restauré',
      () async {
    for (final p in ['Fils', 'Fille', 'son fils', 'sa fille', 'la fille']) {
      for (final t in [
        '$p Zelgof passé ce matin.',
        'Entretien avec $p Zelgof à 14 h.',
        'Rappeler $p Zelgof',
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('Zelgof')), reason: t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('ce qui n’est pas une personne reste lisible', () async {
    for (final t in [
      'Fils résorbables posés.',
      'Fils Vicryl à retirer à J10.',
      'La fille de salle est passée.',
      'Ne pas toucher aux fils. Il ne faut pas la lever.',
      'Fils Électriques à vérifier.',
      'Sa fille Unique passe demain.',
      'Durand et Fils Menuiserie',
      'Martin & Fils Maçonnerie',
      'Son fils Très Agité.',
    ]) {
      final r = (await Ecluse.redact(t)).maskedText;
      expect(r, contains(t.split(' ').last), reason: t);
    }
  });
}
