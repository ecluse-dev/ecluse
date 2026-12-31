import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1698 : « 8⇥ZELGOF M⇥RAS » sortait « 8⇥ZELGOF [NOM_1] » : l'initiale
/// « M » était lue « Monsieur » (282 fois sur 282). Données synthétiques.
void main() {
  Future<String> masque(String t) async {
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
    return r.maskedText;
  }

  test('la mention reste lisible', () async {
    for (final t in [
      '8\tZELGOF M\tRAS',
      'ZELGOF M\tRAS',
      'QUORVAUX\u00A0M\tOK',
      'ZELGOF M\tNéant\t12',
      'ZELGOF M\tRAS.\nMORVAUX M\tNC',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('une « M » devant autre chose qu’une mention reste une civilité',
      () async {
    expect(await masque('Civilité\tNom\nM\tZelgof'), isNot(contains('Zelgof')));
  });
}
