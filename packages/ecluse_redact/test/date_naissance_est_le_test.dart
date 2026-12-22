import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-917 : « Sa date de naissance est le … » laissait la date en clair.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('la date est masquée quand le libellé est une phrase', () async {
    for (final texte in [
      'Sa date de naissance est le 12/03/1950, à vérifier.',
      'La date de naissance est 12/03/1950.',
      'La date de naissance est fixée au 12 mars 1950.',
      'La date de naissance est du 12/03/1950.',
      'Sa date de naissance\nest le 12/03/1950.',
      'Sa date de naissance est\r\nle 12/03/1950.',
    ]) {
      expect(await masque(texte), isNot(contains('1950')), reason: texte);
    }
  });

  test('une autre date reste intacte', () async {
    for (final texte in [
      'La date du rendez-vous est le 12/03/2024.',
      "Sa date d'entrée est le 12/03/2024.",
      'La date de naissance du projet est le 12/03/2024.',
      'Indiquer la date de naissance. Le 12/03/2024, réunion.',
      'Date de naissance\nLe 12/03/2024, visite du service.',
      'Date de naissance\n\nest le 12/03/2024.',
    ]) {
      expect(await masque(texte), contains('12/03/2024'), reason: texte);
    }
  });
}
