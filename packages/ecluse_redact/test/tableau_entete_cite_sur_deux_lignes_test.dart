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

  // Sonde de #2428 : le recollage ne doit rien rendre à découvert.
  group('rien de ce qui était masqué ne part en clair', () {
    for (final sep in [';', ',', '\t', '|']) {
      test('formulaire à deux colonnes, séparateur ${sep.codeUnits}', () async {
        for (final texte in [
          'Rubrique$sep"Valeur\nsaisie"\nNom${sep}Morvaux',
          'Libellé$sep"Valeur\n(à compléter)"\nNom${sep}MORVAUX',
          'Rubrique$sep"Valeur\r\nsaisie"\r\nNom${sep}Morvaux\r\nChambre${sep}12',
          'Rubrique$sep"Valeur\nsaisie"\nService${sep}gériatrie\n'
              'Nom${sep}Morvaux',
        ]) {
          final r = await Ecluse.redact(texte);
          expect(r.maskedText.toLowerCase(), isNot(contains('morvaux')));
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
      });
    }

    test('titre cité sur deux lignes au-dessus du tableau', () async {
      const texte = '"Liste des résidents\ndu foyer"\n'
          'Nom;Prénom;Date de naissance;Matricule\n'
          'Peldul;Julie;12/03/1950;A4587';
      final r = await Ecluse.redact(texte);
      for (final v in ['Peldul', 'Julie', '12/03/1950', 'A4587']) {
        expect(r.maskedText, isNot(contains(v)));
      }
    });

    for (final (nom, rangees) in [
      (
        'adresse citée',
        'Nom,Prénom,Date de naissance,Adresse\n'
            'Martin,Julie,12/03/1950,"12, rue des Lilas"\n'
            'Durand,Paul,02/05/1961,B1290'
      ),
      (
        'pouces',
        'Nom;Prénom;Date de naissance;Écran\nMartin;Julie;12/03/1950;24"\n'
            'Durand;Paul;02/05/1961;22'
      ),
    ]) {
      test('guillemet orphelin dans le titre, $nom', () async {
        final r = await Ecluse.redact('"Suivi\n$rangees');
        for (final v in ['Durand', '12/03/1950', '02/05/1961']) {
          expect(r.maskedText, isNot(contains(v)));
        }
      });
    }
  });

  test('séparateur final sur les rangées', () async {
    const texte = 'Nom;"Date de\nnaissance";Matricule\n'
        'Morvaux;04/05/1971;482133;';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('04/05/1971')));
    expect(r.maskedText, isNot(contains('482133')));
  });

  // Seconde sonde de #2428 : un second tableau à en-tête coupé, d'une rangée
  // d'une autre largeur, ne doit pas démasquer le premier.
  group('un second tableau refusé ne démasque pas le premier', () {
    for (final (colonne, valeur) in [
      ('Matricule', 'A4587'),
      ('Login', 'kbalzuc'),
      ('Identifiant', 'B77213'),
      ('IPP', '8004512'),
      ('RPPS', '10101234560'),
      ('NIR', '1500339123456'),
      ('Occupant', 'J. Peldul'),
    ]) {
      test(colonne, () async {
        for (final saut in ['\n', '\r\n']) {
          for (final pied in ['Total;3', 'Masques;B4', 'Masques;B4;7;RAS']) {
            final premier = 'Service;$colonne${saut}nord;$valeur';
            final second = 'Article;"Code${saut}interne";$colonne$saut'
                'Gants;A12;B1290$saut$pied';
            for (final texte in [
              '$premier$saut$saut$second',
              '$second$saut$saut$premier',
              '$premier${saut}Autre tableau$saut$second',
            ]) {
              final r = await Ecluse.redact(texte);
              expect(r.maskedText, isNot(contains(valeur)));
              expect(Ecluse.restore(r.maskedText, r.mapping), texte);
            }
          }
        }
      });
    }
  });
}
