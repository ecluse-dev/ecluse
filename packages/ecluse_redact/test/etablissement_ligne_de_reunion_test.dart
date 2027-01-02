// P2-1864 : « Réunion », « Séance », « Synthèse » ou « Tenue » en tête de la
// ligne suivante étaient pris dans le nom de l'établissement.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String texte) async {
  final r = await Ecluse.redact(texte);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  return r.maskedText;
}

void main() {
  const titre = 'Établissement : ESAT Les Ateliers du Sillon';

  test('la ligne suivante reste entière', () async {
    const suites = [
      'Réunion du 5 février',
      'Séance de travail',
      'Synthèse d’équipe',
      'Synthèse d\'équipe',
      'Tenue des dossiers',
      'Réunion : ordre du jour',
      'Réunion',
      'RÉUNION DU 5 FÉVRIER',
      'Réunion\u00A0du 5 février',
      'Réunion\nOrdre du jour',
    ];
    for (final suite in suites) {
      expect(await _masque('$titre\n$suite'),
          'Établissement : [ETABLISSEMENT_1]\n$suite',
          reason: suite);
    }
    expect(await _masque('$titre\r\nRéunion du 5 février'),
        'Établissement : [ETABLISSEMENT_1]\r\nRéunion du 5 février');
  });

  test('un nom coupé sur deux lignes reste masqué en entier', () async {
    const coupes = [
      'ESAT Les Ateliers\ndu Sillon',
      'ESAT Les Ateliers du\nSillon',
      'ESAT Les Ateliers\nDurand',
      'ESAT\nRéunion du Sillon',
      'Foyer Les Amis\nRéunion Zorvor',
      'Foyer Saint\nTenue-Zorvor',
    ];
    for (final nom in coupes) {
      expect(
          await _masque('Accueil à l’$nom.'), 'Accueil à l’[ETABLISSEMENT_1].',
          reason: nom);
    }
  });
}
