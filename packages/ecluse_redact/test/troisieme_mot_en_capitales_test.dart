import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1376 : le troisième mot d'un nom en capitales déjà lu à moitié.
/// Données inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('le troisième mot est masqué, à sa place exacte', () async {
    const texte = 'Bien à vous.\n\n  PAUL MARTIN QUINTANE  \n06 12 34 56 78\n';
    final r = await Ecluse.redact(texte);
    final debut = texte.indexOf('QUINTANE');
    expect(r.entities.where((e) => e.start == debut && e.end == debut + 8),
        isNotEmpty);
    expect(r.maskedText, isNot(contains('QUINTANE')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  for (final mot in [
    'ABSENT',
    'SORTIE',
    'PRÉSENT',
    'SIGNÉ',
    'HOSPITALISÉE',
    'RDV',
    'ERGO',
    'REPOS',
    'INFIRMIER',
  ]) {
    test('la mention « $mot » reste lisible', () async {
      expect(await masque('PAUL MARTIN $mot\nMerci.\n'), contains(mot));
    });
  }

  test('pas de troisième mot sans les deux premiers lus', () async {
    expect(await masque('TABLEAU NUTRITION QUINTANE\nMerci.\n'),
        contains('QUINTANE'));
  });

  test('une ligne de quatre mots est hors de la règle', () async {
    expect(await masque('PAUL MARTIN QUINTANE VALIDE\nMerci.\n'),
        contains('VALIDE'));
  });
}
