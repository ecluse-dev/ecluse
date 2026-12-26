import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Contrôle du pilote (décision 314) : une lecture ajoutée remplaçait celle qui
/// apprenait le nom, et la pièce suivante partait en clair.
void main() {
  for (final (un, nom) in [
    ('La toilette de josette DROUVIER est faite.', 'DROUVIER'),
  ]) {
    test('« $nom » reste repris dans la pièce suivante', () async {
      final d = Dossier();
      expect((await Ecluse.redact(un, dossier: d)).maskedText,
          isNot(contains(nom)));
      final deux = await Ecluse.redact('Revoir $nom ce matin.', dossier: d);
      expect(deux.maskedText, isNot(contains(nom)));
    });
  }
}
