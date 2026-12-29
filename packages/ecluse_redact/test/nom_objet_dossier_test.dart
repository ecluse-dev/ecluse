import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1681 (mesure `agent/specs/P2-1646.md`) : « Objet : dossier Zelgof »
/// laissait le patronyme en clair, là où « dossier de Zelgof » le masque.
void main() {
  test('le nom derrière « Objet : dossier » est masqué et restauré', () async {
    for (final t in [
      'Objet : dossier Zelgof',
      'Objet : Dossier ZELGOF',
      'Objet : dossier Zelgof (né le 12/03/1950)',
      'Objet: dossier Le Zelgof - suite',
      'RE: Objet : dossier Zelgof',
      'Objet : TR : dossier Zelgof, à revoir',
    ]) {
      final r = await Ecluse.redact(t);
      expect(
          r.maskedText, isNot(contains(RegExp('zelgof', caseSensitive: false))),
          reason: t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('un objet de service reste lisible', () async {
    for (final t in [
      'Objet : dossier Archivage',
      'Objet : dossier Facturation Annuelle',
      'Objet : dossier Qualité',
      'Objet : dossier MDPH',
      'Objet : dossier Administratif',
      'Objet : dossier Social (suite)',
      'Objet : dossier Médical',
      'Objet : dossier Urgent',
      'Objet : dossier de presse',
      'Le dossier Zelgof est rangé.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t, reason: t);
    }
  });
}
