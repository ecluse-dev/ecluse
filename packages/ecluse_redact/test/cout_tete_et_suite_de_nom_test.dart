import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Décision 281 : les règles qui rognent la tête (P2-1043) et la suite
/// (P2-989, P2-1039) d'un nom relisaient la ligne entière pour chaque nom.
/// 65 000 caractères sur une ligne prenaient 21 s au lieu de 2.
void main() {
  for (final phrase in [
    'Vu Nora Quorvaux et Hugo Vautrin. ',
    'MME VERDELLET REFUSE LE REPAS. ',
    'MME VERDELLET DEMANDE LE GOFF. ',
    'LE FRERE DE HUGO VAUTRIN. ',
  ]) {
    test('une seule ligne, coût linéaire : $phrase', () async {
      await expectCroissanceLineaire((n) async {
        final texte = phrase * n;
        final r = await Ecluse.redact(texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }, n: phrase == 'MME VERDELLET DEMANDE LE GOFF. ' ? 230 : 500);
    });
  }
}
