import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1206 (décision 313) : un intitulé de poste derrière un métier n'est pas
/// un nom. Textes inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('les intitulés de poste restent lisibles', () async {
    for (final texte in const [
      'Infirmière Puéricultrice Hématologie présente ce matin.',
      'Le poste de médecin Pédiatrie reste vacant.',
      'Aide-soignante Vacataire.',
      'Psychologue Addictologie.',
      'Éducateur Remplaçant.',
      'Infirmière Expérimenté.',
      'Directeur Adjoint.',
    ]) {
      expect(await masque(texte), texte, reason: texte);
    }
  });

  test('un nom derrière un métier reste masqué, même homonyme d’un poste',
      () async {
    // « Long », « Court », « Greffier », « Retraité » sont au fichier des noms.
    // « Placé », aussi une commune, restait déjà lisible avant P2-1206.
    for (final nom in const [
      'Quorvaux', 'Long', 'Court', 'Greffier', 'Retraité', //
    ]) {
      final texte = "L'infirmière $nom a fait le pansement.";
      expect(await masque(texte), isNot(contains(nom)), reason: texte);
    }
  });
}
