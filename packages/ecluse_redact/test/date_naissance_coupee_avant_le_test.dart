import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-907 : une fin de ligne entre « né » et « le » (texte extrait d'un PDF)
/// laissait la date de naissance en clair.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('la date est masquée malgré la coupure', () async {
    for (final texte in [
      'Le patient, né\nle 12/03/1958, est admis.',
      'La patiente, née\r\nle 12/03/1958, est admise.',
      'Né(e) \n le 12/03/1958',
      'Il est né à Dole\nle 12/03/1958.',
      'né\nle 12 mars 1958',
    ]) {
      final m = await masque(texte);
      expect(m, isNot(contains('1958')), reason: texte);
    }
  });

  test('une date sans rapport avec une naissance reste intacte', () async {
    for (final texte in [
      'La livraison est prévue\nle 12/03/2024.',
      'Le collectif est né.\nLe 12/03/2024, réunion.',
      'Le journal est né\n\nle 12/03/2024.',
      'Le rendez-vous est donné\nle 12/03/2024.',
    ]) {
      expect(await masque(texte), contains('12/03/2024'), reason: texte);
    }
  });
}
