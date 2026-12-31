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

  test('un nom derrière la « M » reste masqué', () async {
    for (final (texte, nom) in [
      ('Civilité\tNom\nM\tZelgof', 'Zelgof'),
      ('ZELGOF M\tQuorvaux', 'Quorvaux'),
      ('ZELGOF M\tmartin', 'martin'),
      ('ZELGOF M\tRas Morvaux', 'Morvaux'),
    ]) {
      expect(await masque(texte), isNot(contains(nom)), reason: texte);
    }
  });
}
