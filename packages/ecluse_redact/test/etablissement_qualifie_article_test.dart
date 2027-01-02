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

  test('un métier, une étiquette ou une tabulation finit le nom', () async {
    for (final metier in [
      'Tuteur', 'Directeur', 'Directrice', 'Curateur', 'Curatrice', //
      'Éducateur', 'Éducatrice', 'Infirmier', 'Infirmière', 'Psychologue',
      'Animatrice', 'Animateur', 'Médecin', 'Secrétaire',
    ]) {
      for (final avant in [
        'centre social Les Tilleuls ',
        'Maison de quartier La Ruche ',
        'Maison de quartier La Ruche\t',
      ]) {
        final dossier = Dossier();
        final premiere =
            await Ecluse.redact('$avant$metier Zelgof', dossier: dossier);
        expect(premiere.maskedText, isNot(contains('Zelgof')),
            reason: '$avant$metier');
        final suite = await Ecluse.redact('Zelgof rappelle.', dossier: dossier);
        expect(suite.maskedText, isNot(contains('Zelgof')),
            reason: '$avant$metier');
      }
    }
    for (final suite in [
      'Nom : Zelgof',
      'Prénom : Julie',
      'Date de naissance : 03/05/1950',
      'Assistante sociale Zelgof',
      'Tél : à venir',
      'Référent Zelgof',
      'Bénéficiaire Zelgof',
    ]) {
      final sortie = await masque('Maison de quartier La Ruche $suite');
      expect(sortie, startsWith('[ETABLISSEMENT_1] ${suite.split(' ').first}'),
          reason: suite);
    }
  });

  test('une étiquette suivie de deux-points finit le nom (arbitrage)',
      () async {
    for (final etiquette in [
      'Né le : ',
      'Née le : ',
      'Personne de confiance : ',
      'Code postal : ',
      'N° CAF : ',
      'Lieu de naissance : ',
      'Numéro de sécurité sociale : ',
      'Chambre : ',
    ]) {
      for (final sep in [' ', '\t']) {
        final sortie = await masque('Maison de quartier La Ruche$sep$etiquette'
            'à venir');
        expect(sortie, '[ETABLISSEMENT_1]$sep$etiquetteà venir',
            reason: etiquette);
      }
    }
  });

  test('« maison des usagers La X » reste lu comme avant : le nom est appris',
      () async {
    for (final nom in ['La Zelgof', 'Le Zelgof', 'La Zelgof-Quorvaux']) {
      final dossier = Dossier();
      await Ecluse.redact('Vu à la maison des usagers $nom hier.',
          dossier: dossier);
      final suite = await Ecluse.redact('Zelgof rappelle.', dossier: dossier);
      expect(suite.maskedText, isNot(contains('Zelgof')), reason: nom);
    }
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
