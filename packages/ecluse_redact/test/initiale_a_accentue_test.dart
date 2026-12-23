/// P2-1028 (décision 273) : « À » accentué n'est pas une initiale. Phrases
/// synthétiques.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  for (final texte in [
    'DOSSIER RÉUNION LA DE LA CONSIGNES À À. SEMAINE À UNE CONSIGNES LA FIN '
        'SANS SERVICE TRANSMIS EST. LE BILAN DE LA SEMAINE EST PRÉVU. LA '
        'SEMAINE PROCHAINE AUSSI.',
    'CONSIGNES À À. SEMAINE',
    'Il pense à À. Semaine.',
  ]) {
    test('reste lisible : $texte', () async {
      expect(await masque(texte), texte);
    });
  }

  test('« A. DUPONT » et « À M. DUPONT » restent masqués', () async {
    expect(await masque('Transmis à A. DUPONT.'), isNot(contains('DUPONT')));
    expect(
        await masque('Vu avec A. DUPONT ce matin.'), isNot(contains('DUPONT')));
    expect(await masque('À M. DUPONT'), isNot(contains('DUPONT')));
    expect(await masque('Remis à À M. DUPONT'), isNot(contains('DUPONT')));
  });
}
