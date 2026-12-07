import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-427, reprise 4 (4e passage de la sonde sur #769 : 136 régressions).
/// « Prénom composé + NOM en capitales » suivi d'une grande commune ou d'un
/// mot de voie : `main` masquait la commune ou le second patronyme, la
/// prolongation du prénom composé (retirée) les laissait en clair. Chaque cas
/// exige que le mot voisin ne reste pas lisible. Textes synthétiques.
void main() {
  const noms = ['Jean Pierre MARTIN', 'JEAN PIERRE MARTIN'];
  const villes = [
    'Besançon', 'BESANÇON', 'Dijon', 'Strasbourg', 'Lyon', 'Paris', //
    'Marseille', 'Mulhouse', 'Metz',
  ];
  const fins = [
    '',
    '.',
    ' le 12/03',
    ' Cedex',
    '\nsuivi',
    ', hospitalisé',
  ];

  for (final nom in noms) {
    for (final v in villes) {
      for (final f in fins) {
        final texte = '$nom $v$f';
        test('commune masquée : ${texte.replaceAll('\n', '⏎')}', () async {
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    }
  }

  // Mots de voie ou d'établissement derrière le nom : `main` les masquait.
  const voies = [
    ('Jean Pierre MARTIN Chem des Prés 70000 Vesoul', 'Chem'),
    ('Jean Pierre MARTIN Lot Les Pins, 70000 Vesoul', 'Lot'),
    ('Jean Pierre MARTIN Res Les Iris\n70000 Vesoul', 'Res'),
    ('Jean Pierre MARTIN Ch des Vignes à Vesoul', 'Ch'),
    ('Jean Pierre MARTIN Ehpad Les Tilleuls', 'Ehpad'),
  ];
  for (final (texte, mot) in voies) {
    test('mot masqué comme sur main : ${texte.replaceAll('\n', '⏎')}',
        () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(mot)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
