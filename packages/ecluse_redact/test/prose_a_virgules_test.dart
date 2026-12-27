import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1338 : un solde de tout compte ou une assignation dont les lignes
/// finissent par des virgules était refusé comme « tableau de noms » : « né le
/// 03/04/1980 », sans ses chiffres, se lisait comme l'en-tête « Né le ».
/// Tout est inventé.
void main() {
  group('P2-1338 : la prose à virgules n’est plus refusée', () {
    const textes = {
      'reçu': 'Je soussigné Julien Vastrelambert, né le 03/04/1980,\n'
          'demeurant 12 rue Pasteur, 39100 Dole, numéro 42,\n'
          'reconnais avoir reçu la somme de 1 240,00 euros par virement.',
      'assignation': 'À la requête de Julien Vastrelambert, né le 03/04/1980,\n'
          'à Dole, de nationalité française, profession aide-soignant,\n'
          'j’ai, commissaire de justice, donné assignation à Lucie '
          'Quorvaudelmas, à comparaître.',
      'déclaration': 'Le soussigné Julien Vastrelambert, né le 03/04/1980,\n'
          'déclare, sur l’honneur, que les faits sont exacts,\n'
          'et que Lucie Quorvaudelmas, témoin, était là, ce soir-là, avec lui.',
      'guillemet ouvert': 'Julien Vastrelambert, né le 03/04/1980,\n'
          'demeurant 12 rue Pasteur, 39100 Dole,\n'
          'gérant de "la société,\n'
          'ci-après désignée.',
    };
    for (final MapEntry(key: cas, value: texte) in textes.entries) {
      test(cas, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains('Vastrelambert')));
        expect(r.maskedText, isNot(contains('Quorvaudelmas')));
        expect(r.maskedText, isNot(contains('03/04/1980')));
      });
    }
  });

  group('P2-1338 : un vrai tableau reste lu et refusé', () {
    for (final entete in [
      'Date de naissance;Chambre;Étage',
      'Né le;Chambre;Étage',
    ]) {
      test(entete, () {
        expect(
          () => Ecluse.redact('$entete\n03/04/1980;12;2\n05/06/1975;14'),
          throwsA(isA<TableauAmbiguException>()),
        );
      });
    }

    for (final virgule in ['', ',']) {
      test('une liste sans en-tête reste refusée « $virgule »', () {
        expect(
          () => Ecluse.redact(
              'VASTRELAMBERT, né le 03/04/1950, chambre 36$virgule\n'
              'Quorvaudelmas, née le 05/06/1951, chambre 5$virgule\n'
              'Pelloridourgne, né le 07/08/1952$virgule\n'
              'Drouvichevrier, née le 09/10/1953, chambre 3'),
          throwsA(isA<TableauAmbiguException>()),
        );
      });
    }

    test('un nom sous l’en-tête garde son refus', () {
      expect(
        () => Ecluse.redact('Nom;Né le 03/04/1980;Étage\n'
            'Vastrelambert;12;2\nQuorvaudelmas;14'),
        throwsA(isA<TableauAmbiguException>()),
      );
    });
  });
}
