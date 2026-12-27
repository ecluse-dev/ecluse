import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1508 : signature en minuscules après « Cordialement, ». Personnes
/// inventées.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('le prénom et le nom en fin de message sont masqués', () async {
    for (final formule in [
      'Cordialement,',
      'cordialement',
      'Bien cordialement,',
    ]) {
      for (final nom in [
        'oluwaseun adeyemi',
        'thandiwe mbatha',
        'mirio quorvalo',
        'julie quorvaux',
      ]) {
        final rendu = await masque('Voici le document.\n\n$formule\n\n$nom');
        for (final mot in nom.split(' ')) {
          expect(rendu, isNot(contains(mot)), reason: '$formule $nom');
        }
      }
    }
  });

  test('une fin ordinaire reste lisible', () async {
    for (final fin in [
      'bonne journée',
      'bonne soirée',
      'bon courage',
      'bon weekend',
      'affaire suivre',
      'compte rendu',
      'à bientôt',
    ]) {
      final texte = 'Voici le document.\n\nCordialement,\n\n$fin';
      expect(await masque(texte), texte);
    }
  });

  test('sans formule, ou suivie d’une autre ligne, rien ne change', () async {
    for (final texte in [
      'Voici le document.\n\nmirio quorvalo',
      'Voici le document.\n\nCordialement,\n\nmirio quorvalo\nmerci de votre retour',
    ]) {
      expect(await masque(texte), contains('mirio quorvalo'));
    }
  });
}
