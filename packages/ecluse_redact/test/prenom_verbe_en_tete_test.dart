import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Données synthétiques.
Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  group('P2-1712 : prénom en tête devant un verbe de personne', () {
    for (final texte in [
      'Julie a mal dormi cette nuit.',
      'Karim refuse la douche ce matin.',
      'Ginette dort au salon.',
      'Josette est très agitée ce soir.',
      'Nuit calme. Karim réclame sa fille.',
      'Julie va mieux.',
    ]) {
      test(texte, () async {
        expect(
            await _masque(texte),
            allOf(
                contains('[NOM_1]'),
                isNot(contains(RegExp('Julie|Karim|'
                    'Ginette|Josette')))));
      });
    }

    test('têtes de service et prénoms-mots lisibles', () async {
      for (final texte in [
        'Famille refuse le transfert.',
        'Alarme est agité ce soir.',
        'Rose : couleur du bracelet.',
        'Julie refusée à l’atelier.',
        'Parfait, pas de douleur.',
      ]) {
        expect(await _masque(texte), texte);
      }
    });
  });
}
