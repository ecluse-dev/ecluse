import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1166 : « mme du quorvaux », « mme de la quorvaux » et le second nom de
/// « mme de marie brelin perrot » restaient en clair.
void main() {
  test('le nom derrière « du, des, de la » est masqué et restauré', () async {
    for (final t in [
      'vu mme du quorvaux a mal dormi.',
      'appel de monsieur des zavrillec, chambre 4.',
      'mr de la drouvane rappelle demain.',
      'm. du thibvaux ce matin.',
    ]) {
      final r = await Ecluse.redact(t);
      for (final nom in ['quorvaux', 'zavrillec', 'drouvane', 'thibvaux']) {
        expect(r.maskedText, isNot(contains(nom)), reason: t);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('le second nom est masqué et le premier reste repris seul', () async {
    const t = 'mme de marie brelin perrot est sortie. brelin rappelle demain.';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, isNot(contains('brelin')));
    expect(r.maskedText, isNot(contains('perrot')));
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });

  test('un lieu, un service ou un soin reste lisible', () async {
    for (final t in [
      'mme de la chambre 4 a sonné.',
      'm. du premier étage est sorti.',
      'mme des urgences rappelle.',
      'mme de la tension ce matin.',
      'informer mme du décès.',
      'prévenir à mr du report.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
  });
}
