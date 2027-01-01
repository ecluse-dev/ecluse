import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1767 : « bonjour madame est-ce que… » masquait « madame est-ce ».
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('« est-ce que » reste lisible derrière madame et monsieur', () async {
    for (final civilite in ['madame', 'Madame', 'monsieur', 'Monsieur']) {
      for (final t in [
        'est-ce que je peux venir',
        'est-ce qu’il faut venir',
        "est-ce qu'on se voit",
      ]) {
        final texte = 'bonjour $civilite $t ?';
        expect(await masque(texte), texte);
      }
    }
  });

  // Sonde : ces suites restent masquées.
  for (final (texte, attendu) in const [
    ('Patient : mme comment', 'Patient : [NOM_1]'),
    ('rendez-vous avec Mme qu demain', 'rendez-vous avec [NOM_1] demain'),
    ('la fille de mme qu a appelé', 'la fille de [NOM_1] a appelé'),
    ('courrier pour mme comment.', 'courrier pour [NOM_1].'),
    ('mme comment julie est absente', '[NOM_1] [NOM_2] est absente'),
    ('m. comment julie est absente', '[NOM_1] [NOM_2] est absente'),
    ('madame comment sera reçue mardi', '[NOM_1] sera reçue mardi'),
    ('bonjour madame zelgofat', 'bonjour [NOM_1]'),
  ]) {
    test('reste masqué : $texte', () async {
      expect(await masque(texte), attendu);
    });
  }

  test('hors de la forme exacte, rien ne change', () async {
    for (final texte in [
      'bonjour mme est-ce que je peux venir ?',
      'bonjour madame est-ce possible ?',
      'bonjour madame est-ange',
      'bonjour madame zelgo-vous',
    ]) {
      expect(await masque(texte), startsWith('bonjour [NOM_1]'), reason: texte);
    }
  });
}
