import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-536 : un nom d'établissement que le motif coupait trop tôt est masqué
/// en entier — « Entre Loue » puis « et Doubs » (la conjonction minuscule
/// arrêtait le motif) et « Entre Nous » puis « Autres » (collé par une espace
/// insécable). Chemin testé : `Ecluse.redact` (ce que reçoit le LLM). Données
/// synthétiques.
void main() {
  const types = ['Foyer', 'Résidence', 'Clinique', 'Centre', 'Hôpital'];
  const paires = [
    ('Loue', 'Doubs'),
    ('Seille', 'Brenne'),
    ('Saône', 'Ognon'),
    ('Cèdres', 'Tilleuls'),
    ('Monts', 'Vallées'),
  ];

  group('« Entre X et Y »', () {
    for (final t in types) {
      for (final (x, y) in paires) {
        test('$t Entre $x et $y', () async {
          final r = await Ecluse.redact('Elle vit au $t Entre $x et $y depuis '
              'mars.');
          expect(r.maskedText, isNot(contains(x)));
          expect(r.maskedText, isNot(contains(y)));
          expect(r.maskedText, contains('depuis mars'));
        });
      }
    }

    test('une civilité après « et » n\'est pas absorbée', () async {
      final r = await Ecluse.redact('Foyer Entre Loue et Mme Ferrandou.');
      expect(r.maskedText, isNot(contains('Ferrandou')));
      expect(r.maskedText, isNot(contains('Loue')));
    });

    test('sans « Entre », « et » reste hors du nom', () {
      final e = const EtablissementDetector(lectureAjoutee: true)
          .detect('Foyer Les Tilleuls et Doubs.');
      expect(e.single.value, 'Foyer Les Tilleuls');
    });
  });

  group('espace insécable entre deux mots du nom', () {
    const noms = [
      ('Entre Nous', 'Autres'),
      ('Les Tilleuls', 'Fleuris'),
      ('Horizon', 'Levant'),
      ('Val', 'Clair'),
      ('La Source', 'Vive'),
    ];
    for (final t in types) {
      for (final (a, b) in noms) {
        test('$t $a⍽$b', () async {
          final r = await Ecluse.redact('Elle vit au $t $a $b depuis '
              'mars.');
          expect(r.maskedText, isNot(contains(b)));
          expect(r.maskedText, contains('depuis mars'));
        });
      }
    }

    test('une civilité après l\'insécable n\'est pas absorbée', () {
      final e = const EtablissementDetector(lectureAjoutee: true)
          .detect('Foyer Les Tilleuls Mme Ferrandou.');
      expect(e.single.value, 'Foyer Les Tilleuls');
    });

    test('un mois après l\'insécable n\'est pas absorbé', () {
      final e = const EtablissementDetector(lectureAjoutee: true)
          .detect('Foyer Les Tilleuls Mercredi.');
      expect(e.single.value, 'Foyer Les Tilleuls');
    });

    test('un nom entre guillemets n\'est jamais prolongé', () {
      final e = const EtablissementDetector(lectureAjoutee: true)
          .detect('Foyer « Les Tilleuls » Autres.');
      expect(e.single.value.endsWith('»'), isTrue);
    });
  });

  test('la lecture de main (sans lecture ajoutée) ne change pas', () {
    final e = const EtablissementDetector()
        .detect('Foyer Entre Loue et Doubs, Foyer Entre Nous Autres.');
    expect(e.map((x) => x.value), ['Foyer Entre Loue', 'Foyer Entre Nous']);
  });
}
