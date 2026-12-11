import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-544 : « foyer entre loue et doubs » (minuscules) et « FOYER ENTRE LOUE ET
/// DOUBS » (capitales) étaient masqués jusqu'à « loue » seulement : « et doubs »
/// restait en clair, alors que la même phrase en casse normale est masquée en
/// entier depuis P2-536. Chemin testé : `Ecluse.redact` (ce que reçoit le
/// LLM). Données synthétiques.
void main() {
  const types = ['foyer', 'résidence', 'clinique', 'centre', 'hôpital'];
  const paires = [
    ('loue', 'doubs'),
    ('seille', 'brenne'),
    ('saône', 'ognon'),
    ('cèdres', 'tilleuls'),
    ('monts', 'vallées'),
  ];

  group('minuscules, « entre X et Y »', () {
    for (final t in types) {
      for (final (x, y) in paires) {
        test('$t entre $x et $y', () async {
          final r =
              await Ecluse.redact('elle vit au $t entre $x et $y depuis mars.');
          expect(r.maskedText, isNot(contains(x)));
          expect(r.maskedText, isNot(contains(y)));
          expect(r.maskedText, contains('depuis mars'));
        });
      }
    }
  });

  group('capitales, « ENTRE X ET Y »', () {
    for (final t in types) {
      for (final (x, y) in paires) {
        final tt = t.toUpperCase(), xx = x.toUpperCase(), yy = y.toUpperCase();
        test('$tt ENTRE $xx ET $yy', () async {
          final r = await Ecluse.redact(
              'ELLE VIT AU $tt ENTRE $xx ET $yy DEPUIS MARS.');
          expect(r.maskedText, isNot(contains(xx)));
          expect(r.maskedText, isNot(contains(yy)));
          expect(r.maskedText, contains('DEPUIS MARS'));
        });
      }
    }
  });

  group('minuscules, espace insécable dans le nom', () {
    const noms = [
      ('entre nous', 'autres'),
      ('les tilleuls', 'fleuris'),
      ('horizon', 'levant'),
      ('val', 'clair'),
      ('la source', 'vive'),
    ];
    for (final t in types) {
      for (final (a, b) in noms) {
        test('$t $a⍽$b', () async {
          final r = await Ecluse.redact('elle vit au $t $a $b depuis mars.');
          expect(r.maskedText, isNot(contains(b)));
          expect(r.maskedText, contains('depuis mars'));
        });
      }
    }
  });

  group('témoins sans nom : durées, nombres, groupes (budget de faux positifs)',
      () {
    // Chaque « et Y » comme sur `main` : la règle n'y ajoute aucun masquage.
    const fins = [
      ('ouvre entre midi et deux', 'et deux'),
      ('reste ferme entre noel et nouvel an', 'et nouvel an'),
      ('accueille entre dix et vingt personnes', 'et vingt personnes'),
      ('propose des soins entre hommes et femmes', 'et femmes'),
      ('ferme entre lundi et vendredi', 'lundi et vendredi'),
      ('est plein entre janvier et mars', 'janvier et mars'),
    ];
    for (final t in types) {
      for (final (f, reste) in fins) {
        test('le $t $f', () async {
          final r = await Ecluse.redact('le $t $f.');
          expect(r.maskedText, contains(reste));
        });
      }
    }
  });

  group('rien de plus que le nom', () {
    test('une civilité après « et » n\'est pas absorbée', () async {
      final r = await Ecluse.redact('foyer entre loue et madame ferrandou.');
      expect(r.maskedText, isNot(contains('ferrandou')));
      expect(r.maskedText, isNot(contains('loue')));
    });

    test('sans « entre », « et » reste hors du nom', () {
      final e = const MinusculesRecapitaliseDetector(EtablissementDetector(),
              bornerFin: true)
          .detect('foyer les tilleuls et doubs.');
      expect(e.single.value, 'foyer les tilleuls');
    });

    test('un texte en casse normale ne change pas', () async {
      final r = await Ecluse.redact('Elle vit au Foyer Entre Loue et Doubs.');
      expect(r.maskedText, isNot(contains('Doubs')));
    });
  });
}
