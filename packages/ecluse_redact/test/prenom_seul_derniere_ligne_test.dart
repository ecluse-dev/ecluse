import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1448 : un prénom seul sur la dernière ligne (la signature) partait en
/// clair quand la liste écrite à la main ne le connaissait pas.
void main() {
  for (final (texte, prenom) in const [
    ('Merci pour tout.\nNathan', 'Nathan'),
    ('Bien à vous,\nFrance', 'France'),
    ('Merci pour tout.\r\nManon\r\n\r\n', 'Manon'),
    ('A plus tard\n— Kylian', 'Kylian'),
    ('Bonne soirée,\nTiméo.', 'Timéo'),
    ('À bientôt.\nPatience', 'Patience'),
    ('Voici le planning.\n\u00A0LILOU\u00A0', 'LILOU'),
  ]) {
    test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(prenom)));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  for (final texte in const [
    'Merci pour tout.\nBisous',
    'On se voit.\nDemain',
    'Bien reçu.\nMerci',
    'Planning\nAvril',
    'Planning\nMars.',
    'Timéo', // un mot seul n'est pas une signature
    'Merci pour tout.\nTiméo est là',
    'Nom;Poste\nIDE',
    'ALLARD\nTiméo',
  ]) {
    test('inchangé : ${texte.replaceAll('\n', '⏎')}', () async {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    });
  }

  test('« France » qui finit une adresse reste lisible', () async {
    final r = await Ecluse.redact('Domicile inchangé.\n39100 Dole\nFrance');
    expect(r.maskedText, endsWith('\nFrance'));
  });
}
