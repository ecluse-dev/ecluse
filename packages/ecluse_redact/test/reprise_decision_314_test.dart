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

  // Sonde de P2-1167 : mots du soin, homographes d'un prénom de l'Insee.
  for (final t in [
    'pronostic vital engagé',
    'aide manuelle au lever',
    'toilette et barbe faites',
    'dosage de la sérine',
    'surveiller la constance des prises',
    'le manuel est rangé',
    'la conception du planning avance',
  ]) {
    test('reste lisible : $t', () async {
      expect((await Ecluse.redact(t)).maskedText, t);
    });
  }

  test('le prénom derrière un verbe reste masqué', () async {
    final r = await Ecluse.redact('elle voit constance ce soir');
    expect(r.maskedText, isNot(contains('constance')));
  });
}
