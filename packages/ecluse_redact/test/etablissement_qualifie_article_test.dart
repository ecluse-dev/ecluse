import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1859 : « centre social Les Tilleuls », « maison de quartier La Ruche ».
/// Noms inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('le type, le qualificatif et le nom sont masqués', () async {
    for (final type in [
      'centre social',
      'centre d’accueil',
      'maison d’enfants',
      'maison d’accueil',
      'maison des adolescents',
      'maison des usagers',
      'maison de quartier',
    ]) {
      for (final nom in ['Les Tilleuls', 'La Ruche', 'Le Verger', 'L’Escale']) {
        expect(await masque('Vu au $type $nom hier.'),
            'Vu au [ETABLISSEMENT_1] hier.',
            reason: '$type $nom');
      }
    }
  });

  test('le nom d’une personne qui suit reste un nom', () async {
    for (final texte in [
      'La maison de quartier La Ruche M. Quorvaux référent.',
      'Au centre social Les Tilleuls Julie Zelgof attend.',
    ]) {
      final sortie = await masque(texte);
      expect(sortie, contains('[ETABLISSEMENT_1]'), reason: texte);
      expect(sortie, contains('[NOM_1]'), reason: texte);
    }
    final dossier = Dossier();
    await Ecluse.redact('Au centre social Les Tilleuls Mme Zelgof attend.',
        dossier: dossier);
    final suite = await Ecluse.redact('Zelgof rappelle.', dossier: dossier);
    expect(suite.maskedText, isNot(contains('Zelgof')));
  });

  test('sans qualificatif, sans article à majuscule ou sans nom : lisible',
      () async {
    for (final texte in [
      'Elle quitte la maison Le Gall demain.',
      'Au centre social. La semaine commence.',
      'Le centre de jour Le Matin est fermé.',
      'la maison de santé la plus proche',
      'Le centre social La Direction demande un bilan.',
    ]) {
      expect(await masque(texte), texte);
    }
  });
}
