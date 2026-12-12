import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Nom de famille isolé après « avec » ou un mot du récit (P2-545, mesure
/// P2-543, décision 114). Sur `main`, « Elle est venue avec Ferrandou » laissait
/// le nom en clair (79/80). Règle de forme : un mot capitalisé après « avec »,
/// « puis », « ensuite », « aussi » ou « enfin » est masqué comme nom, même
/// quand c'est aussi un mot courant (« avec Patience ») : principe 0, le
/// sur-masquage est accepté et écrit dans `LIMITES.md`.
///
/// Noms inventés ou génériques, aucune donnée réelle. Chemin : `Ecluse.redact`.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('le nom capitalisé après un introducteur est masqué', () {
    const noms = ['Ferrandou', 'Zorglub', 'Quenelle', 'Patience', 'Tendresse'];
    for (final nom in noms) {
      test('avec $nom', () async {
        final m = await masque('Elle est venue avec $nom ce matin.');
        expect(m, isNot(contains(nom)));
        expect(m, contains('[NOM'));
      });
      test('puis $nom', () async {
        final m = await masque('Le groupe est parti, puis $nom est rentré.');
        expect(m, isNot(contains(nom)));
      });
    }
    for (final intro in ['ensuite', 'aussi', 'enfin']) {
      test('$intro Zorglub', () async {
        final m = await masque('Il est arrivé, $intro Zorglub a parlé.');
        expect(m, isNot(contains('Zorglub')));
      });
    }
  });

  group('un nom de deux mots est masqué en entier', () {
    for (final nom in ['Zorglub Quenelle', 'Ferrandou Brisemotte']) {
      test('enfin $nom', () async {
        final m = await masque('Enfin $nom a signé.');
        for (final mot in nom.split(' ')) {
          expect(m, isNot(contains(mot)));
        }
      });
    }
  });

  group('ce que la règle ne masque pas', () {
    test('jours et mois', () async {
      for (final mot in ['Lundi', 'Samedi', 'Mars', 'Décembre']) {
        final m = await masque('Elle est venue avec $mot ce matin.');
        expect(m, contains(mot), reason: 'jour ou mois écarté');
        expect(m, isNot(contains('[NOM')));
      }
    });
    test('le témoin sans nom', () async {
      final m = await masque('Elle est venue avec ce matin, puis est partie.');
      expect(m, isNot(contains('[NOM')));
    });
    test('minuscules : hors de la règle (la forme exige la capitale)',
        () async {
      final m = await masque('Elle est venue avec ferrandou ce matin.');
      expect(m, isNot(contains('[NOM')));
    });
    test('sigle et grande commune', () async {
      final m = await masque('Elle est venue avec SAMU, puis Paris.');
      expect(m, isNot(contains('[NOM')));
    });
  });

  group('un nom déjà couvert par main ne change pas', () {
    test('civilité et prénom', () async {
      final m = await masque('Entretien avec Madame Ferrandou puis Sophie '
          'Zorglub.');
      expect(m, isNot(contains('Ferrandou')));
      expect(m, isNot(contains('Zorglub')));
    });
  });

  group('additivité du résultat final', () {
    /// Pour chaque caractère : masqué ou non, par `Ecluse.redact`.
    Future<List<bool>> couverture(String texte) async {
      final r = await Ecluse.redact(texte);
      final c = List<bool>.filled(texte.length, false);
      for (final e in r.entities) {
        for (var i = e.start; i < e.end && i < c.length; i++) {
          c[i] = true;
        }
      }
      return c;
    }

    Future<String> ecart(String texte) async {
      NameDetector.regleIntroducteurActive = false;
      final List<bool> main;
      try {
        main = await couverture(texte);
      } catch (_) {
        return ''; // défaut existant de main : hors de cet invariant
      } finally {
        NameDetector.regleIntroducteurActive = true;
      }
      final tete = await couverture(texte);
      for (var i = 0; i < texte.length; i++) {
        if (main[i] && !tete[i]) return 'caractère $i en clair';
      }
      return '';
    }

    test('phrases synthétiques autour de la règle', () async {
      const introducteurs = ['avec', 'puis', 'ensuite', 'aussi', 'enfin'];
      const mots = [
        'Ferrandou',
        'Patience',
        'Lundi',
        'Madame',
        'Dr',
        'Paris',
        'Zorglub Quenelle',
        'SAMU',
        'ferrandou',
        'Jean-Pierre',
      ];
      const suites = [
        '',
        ' au 12 rue des Lilas 25000 Besançon',
        ' (CMP Vesoul)',
        ', née le 04/11/1948',
        ' NIR 2 84 12 25 123 456 78',
      ];
      final defauts = <String>[];
      for (final i in introducteurs) {
        for (final w in mots) {
          for (final s in suites) {
            for (final pre in ['Reçue ', 'Mme Dubois reçue ']) {
              final t = '$pre$i $w$s.';
              final e = await ecart(t);
              if (e.isNotEmpty) defauts.add(e);
            }
          }
        }
      }
      expect(defauts, isEmpty);
    });

    test('témoins de la sonde 824', () async {
      final lignes = File('test/donnees/temoins_sonde_824.txt')
          .readAsLinesSync()
          .where((l) => l.isNotEmpty)
          .map((l) => l.replaceAll(r'\n', '\n'))
          .toList();
      expect(lignes.length, greaterThan(300));
      final defauts = <int>[];
      for (var i = 0; i < lignes.length; i++) {
        if ((await ecart(lignes[i])).isNotEmpty) defauts.add(i);
      }
      expect(defauts, isEmpty);
    });
  });
}
