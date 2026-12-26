/// P2-1272 : deux tableaux de largeurs différentes à la suite, sans ligne vide,
/// étaient refusés. Noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  const lus = {
    'formulaire puis liste': 'Nom\tPerrquin\nService\tAccueil\n'
        'Chambre\tNom\tObservation\n101\tTassvaux\tRAS\n102\tGauvoni\tRAS',
    'liste puis liste plus large': 'Nom;Poste\nPerrquin;IDE\nTassvaux;AS\n'
        'Chambre;Nom;Observation\n101;Gauvoni;RAS',
    'liste puis liste plus étroite':
        'Chambre;Nom;Observation\n101;Perrquin;RAS\n'
            'Nom;Poste\nTassvaux;AS\nGauvoni;IDE',
    'trois tableaux': 'Nom;Poste\nPerrquin;IDE\n'
        'Chambre;Nom;Observation\n101;Tassvaux;RAS\n'
        'Nom;Poste\nGauvoni;AS',
    'formulaire à date puis liste':
        'Nom\tPerrquin\nDate de naissance\t14/07/1941\n'
            'Chambre\tNom\tObservation\n101\tTassvaux\tRAS',
    'second tableau sans colonne de noms': 'Nom;Poste\nPerrquin;IDE\n'
        'Heure;Service;Observation\n8 h;Accueil;RAS',
  };
  for (final MapEntry(key: cas, value: texte) in lus.entries) {
    test('lu, noms masqués : $cas', () async {
      final r = await Ecluse.redact(texte);
      for (final nom in ['Perrquin', 'Tassvaux', 'Gauvoni']) {
        expect(r.maskedText, isNot(contains(nom)));
      }
      expect(r.maskedText.split('\n').length, texte.split('\n').length);
    });
  }

  const refus = {
    'premier en-tête inconnu': 'Nom;Zorglub\nPerrquin;x\n'
        'Chambre;Nom;Observation\n101;Tassvaux;RAS',
    'rang tronqué': 'Chambre;Nom;Observation\n101;Perrquin;RAS\n102;Tassvaux',
    'rang tronqué fait d’en-têtes, des rangs ensuite':
        'Chambre;Nom;Observation\n101;Perrquin;RAS\nService;Poste\n'
            '103;Gauvoni;RAS',
    'rang tronqué fait d’en-têtes, en dernier':
        'Chambre;Nom;Observation\n101;Perrquin;RAS\nService;Poste',
    'un rang juste puis un rang d’une autre largeur sous le second en-tête':
        'Nom;Poste\nPerrquin;IDE\nHeure;Service;Observation\n8 h;Accueil;RAS\n'
            'Tassvaux;AS',
    'second en-tête inconnu': 'Nom;Poste\nPerrquin;IDE\n'
        'Chambre;Zorglub;Observation\n101;Tassvaux;RAS',
    'une cellule du second en-tête n’est pas un en-tête':
        'Nom;Poste\nPerrquin;IDE\n101;Tassvaux;RAS\n102;Gauvoni;RAS',
  };
  for (final MapEntry(key: cas, value: texte) in refus.entries) {
    test('toujours refusé : $cas', () async {
      await expectLater(
          Ecluse.redact(texte), throwsA(isA<TableauAmbiguException>()));
    });
  }
}
