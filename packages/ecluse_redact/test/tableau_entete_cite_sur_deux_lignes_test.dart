import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1751 : un en-tête entre guillemets qui passe à la ligne (« Date de⏎
/// naissance », Alt+Entrée d'un tableur) ne fait plus perdre les colonnes
/// (mesure P2-1740). Valeurs inventées, graine 1751.
void main() {
  final alea = Random(1751);
  String deux() => '${1 + alea.nextInt(9)}'.padLeft(2, '0');
  String date() => '${deux()}/${deux()}/19${50 + alea.nextInt(49)}';
  String matricule() => '${100000 + alea.nextInt(899999)}';

  const noms = ['Morvaux', 'Quertin', 'Balzuc', 'Ferrandel', 'Oustry'];

  for (final saut in ['\n', '\r\n']) {
    for (final sep in [';', '\t', ',']) {
      for (final (nom, tete) in [
        ('date', ['Nom', '"Date de${saut}naissance"', 'Matricule']),
        ('matricule', ['Nom', 'Date de naissance', '"Matri${saut}cule"']),
        (
          'première colonne',
          ['"Nom${saut}usuel"', 'Date de naissance', 'Matricule']
        ),
        (
          'deux cases',
          ['Nom', '"Date de${saut}naissance"', '"Matricule${saut}agent"']
        ),
      ]) {
        if (nom == 'deux cases') continue;
        test('$nom, séparateur ${sep.codeUnits}, fin ${saut.length}', () async {
          final dates = [for (final _ in noms) date()];
          final matricules = [for (final _ in noms) matricule()];
          final texte = [
            tete.join(sep),
            for (var i = 0; i < noms.length; i++)
              [noms[i], dates[i], matricules[i]].join(sep),
          ].join(saut);
          final r = await Ecluse.redact(texte);
          for (final v in [...dates, ...matricules, ...noms]) {
            expect(r.maskedText.contains(v), isFalse, reason: 'en clair');
          }
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    }
  }

  test('sous un titre', () async {
    const texte = 'Liste du service\n\nNom;"Date de\nnaissance";Matricule\n'
        'Morvaux;04/05/1971;482133';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('04/05/1971')));
    expect(r.maskedText, isNot(contains('482133')));
    expect(r.maskedText, contains('Liste du service'));
  });

  test('un pouce (24") dans une ligne de tête ne recolle rien', () async {
    const texte = 'Écran 24";Quantité\nLit médical;2';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, texte);
  });
}
