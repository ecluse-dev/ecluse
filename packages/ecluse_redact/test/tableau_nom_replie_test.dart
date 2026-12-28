/// P2-1543 : dans un PDF de tableau, une cellule « Nom Prénom » repliée s'écrit
/// sur deux lignes, puis le reste de la rangée. Hors de la première ligne du
/// texte, le nom de famille restait en clair. Noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _tete = 'Planning du service, semaine 41\nAgent Matricule\tLundi\n';
const _rangee = 'MIRO Emma A2671\tMatin\n';
const _noms = [
  'Petit',
  'Durand',
  'Fournier',
  'Vinmimo',
  'Batanmi',
  'QUELBAPRA'
];

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  group('nom de famille replié au-dessus du prénom', () {
    final formes = <String, String Function(String)>{
      'après une rangée': (n) => '$_rangee$n \nAntoine\nA3975\tSoir\tRepos',
      'sous l’en-tête': (n) => '$_tete$n \nAntoine\nA3975\tSoir\tRepos',
      'fins de ligne Windows': (n) =>
          '$_tete$n\r\nAntoine\r\nA3975\tSoir\tRepos',
      'matricule sur la ligne du prénom': (n) =>
          '$_tete$n\nAntoine A3975\tSoir\tRepos',
      'rangée qui commence par une tabulation': (n) =>
          '$_tete$n\nAntoine\n\tA3975\tSoir',
    };
    for (final f in formes.entries) {
      test(f.key, () async {
        for (final n in _noms) {
          final m = await _masque(f.value(n));
          expect(m, isNot(contains(n)), reason: n);
          expect(m, isNot(contains('Antoine')), reason: n);
          expect(m, contains('Soir'), reason: n);
        }
      });
    }

    test('nom à particule', () async {
      final m = await _masque('${_tete}Le Vinmimo\nAntoine\nA3975\tSoir');
      expect(m, isNot(contains('Vinmimo')));
    });
  });

  group('hors d’un tableau, rien ne change', () {
    for (final texte in [
      'Compte rendu\nAccueil\nAntoine\nviendra demain.',
      'Compte rendu\nAccueil\nAntoine\nBureau 12, porte B',
      'Liste\nVestiaire\nAntoine',
      'Planning\nLundi\nAntoine\nA3975\tSoir',
      'Planning\nMatricule\nAntoine\nA3975\tSoir',
      'Planning\nVestiaire\nRéunion\nA3975\tSoir',
    ]) {
      test(texte.replaceAll('\n', '⏎').replaceAll('\t', '⇥'), () async {
        final premier = texte.split('\n')[1];
        expect(await _masque(texte), contains(premier));
      });
    }
  });
}
