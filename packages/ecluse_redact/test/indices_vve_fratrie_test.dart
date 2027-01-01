import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1774 : « Vve » et « fratrie » comme indices. Noms inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('le nom est masqué', () async {
    for (final nom in ['Brilirc', 'Druvarc', 'Kermolin', 'Zelmorc', 'Pochet']) {
      for (final texte in [
        'Chambre | Occupant\n4 | Vve $nom',
        'Point sur la fratrie $nom avant vendredi.',
        'Vu avec Vve. $nom ce matin.',
      ]) {
        expect(await masque(texte), isNot(contains(nom)), reason: texte);
      }
    }
  });

  test('un mot d’usage reste lisible', () async {
    for (final texte in [
      'Fratrie Placée depuis mars.',
      'La fratrie Accueillie hier va bien.',
      'Fratrie Au complet.',
      'Fratrie Séparée.',
      'Vve Décédée.',
      'Chez les Aînés, atelier mardi.',
      'Chez les Petits, la sieste est à 13h.',
    ]) {
      expect(await masque(texte), texte);
    }
  });
}
