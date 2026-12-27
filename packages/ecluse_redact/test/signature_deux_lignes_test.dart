import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1549 : « Prénom⏎Nom » à prénom rare sous une formule de clôture. Noms
/// inventés.
void main() {
  const prenom = 'Kodoupeu';
  const nom = 'Mazrilvin';
  for (final formule in ['Cordialement,', 'Bien à vous', 'Bonne journée,']) {
    for (final suite in ['', '\n06 39 98 57 03']) {
      test('masqués sous « $formule »${suite.isEmpty ? '' : ', téléphone'}',
          () async {
        final texte = 'Le compte rendu est joint.\n\n$formule\n\n'
            '$prenom\n$nom$suite';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(prenom)), reason: r.maskedText);
        expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
      });
    }
  }

  test('positions : deux noms, un par ligne', () async {
    const texte = 'Cordialement,\n$prenom\n$nom';
    final r = await Ecluse.redact(texte);
    expect(
      [for (final e in r.entities) texte.substring(e.start, e.end)],
      [prenom, nom],
    );
  });

  test('inchangés : hors signature, mots courants, structure', () async {
    for (final texte in [
      '$prenom\n$nom\nvoilà la suite du texte.',
      'Le point du jour.\n\n$prenom\n$nom',
      'Cordialement,\nService\nComptabilité',
      'Cordialement,\nSecteur\nAccueil',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, endsWith(texte.substring(texte.length - 8)),
          reason: r.maskedText);
    }
  });
}
