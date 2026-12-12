import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-569 : « maison de retraite », « institut » et « établissement » suivis
/// de « entre X et Y » restaient en clair, sans casse comme en casse normale
/// (sonde de #929, 2e passage : 9 cas sur 9 en minuscules, « ET DOUBS » en
/// capitales). Sur `main`, le motif d'un nom d'établissement ne lisait pas
/// « entre » (minuscule) après ces types : « foyer entre loue et doubs » était
/// masqué en entier depuis P2-544, pas eux. Règle qui AJOUTE du masquage.
///
/// Chemin testé : `Ecluse.redact` (ce que reçoit le LLM) et `Ecluse.detect`
/// (même résultat final). Données synthétiques : rivières, communes et noms
/// inventés. ⍽ = espace insécable.
void main() {
  const types = ['maison de retraite', 'institut', 'établissement'];
  const paires = [
    ('loue', 'doubs'),
    ('seille', 'brenne'),
    ('saône', 'ognon'),
    ('cèdres', 'tilleuls'),
    ('monts', 'vallées'),
    ('lison', 'dessoubre'),
    ('orain', 'cuisance'),
    ('clauge', 'vallière'),
    ('ain', 'valouse'),
    ('drugeon', 'cusancin'),
  ];

  String capitalise(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  group('au moins 20 témoins par forme masquent le nom entier', () {
    for (final t in types) {
      for (final (x, y) in paires) {
        test('minuscules : $t entre $x et $y', () async {
          final r = await Ecluse.redact('elle vit à $t entre $x et $y depuis '
              'mars.');
          expect(r.maskedText, isNot(contains(x)));
          expect(r.maskedText, isNot(contains(y)));
          expect(r.maskedText, contains('depuis mars'));
          expect(r.entities.any((e) => e.type == EntityType.etablissement),
              isTrue);
        });
        test(
            'capitales : ${t.toUpperCase()} ENTRE ${x.toUpperCase()} ET '
            '${y.toUpperCase()}', () async {
          final xx = x.toUpperCase(), yy = y.toUpperCase();
          final r = await Ecluse.redact(
              'ELLE VIT À ${t.toUpperCase()} ENTRE $xx ET $yy DEPUIS MARS.');
          expect(r.maskedText, isNot(contains(xx)));
          expect(r.maskedText, isNot(contains(yy)));
          expect(r.maskedText, contains('DEPUIS MARS'));
        });
        test(
            'casse normale : ${capitalise(t)} entre ${capitalise(x)} et '
            '${capitalise(y)}', () async {
          final r = await Ecluse.redact('Elle vit à ${capitalise(t)} entre '
              '${capitalise(x)} et ${capitalise(y)} depuis mars.');
          expect(r.maskedText, isNot(contains(capitalise(x))));
          expect(r.maskedText, isNot(contains(capitalise(y))));
          expect(r.maskedText, contains('depuis mars'));
        });
      }
    }
  });

  group('variantes de forme', () {
    test('sans accent : etablissement', () async {
      final r = await Ecluse.redact(
          'elle vit a l\'etablissement entre loue et doubs depuis mars.');
      expect(r.maskedText, isNot(contains('doubs')));
      expect(r.maskedText, contains('depuis mars'));
    });

    test('espace insécable avant « et » et avant le dernier mot', () async {
      for (final t in types) {
        final r = await Ecluse.redact(
            'elle vit à $t entre loue et⍽doubs depuis mars.'
                .replaceAll('⍽', ' '));
        expect(r.maskedText, isNot(contains('doubs')), reason: t);
      }
    });

    test('apostrophe typographique : « à l’institut »', () async {
      final r = await Ecluse.redact(
          'elle est suivie à l’institut entre seille et brenne depuis mars.');
      expect(r.maskedText, isNot(contains('brenne')));
      expect(r.maskedText, contains('depuis mars'));
    });

    test('pluriel ou autre mot : « établissements entre » n\'est pas lu',
        () async {
      final r = await Ecluse.redact(
          'les établissements entre loue et doubs sont fermés.');
      // Aucune lecture ajoutée : la phrase est celle de `main`.
      expect(r.maskedText, contains('établissements'));
    });
  });

  group('voisins : aucun nom de personne ou donnée voisine en clair', () {
    final phrases = <String, List<String>>{
      'elle vit à la maison de retraite entre loue et doubs, avec madame '
          'ferrandou.': ['ferrandou', 'doubs'],
      'ehpad entre ognon et marie ferrandou a signé.': ['ferrandou'],
      'à l\'institut entre seille et brenne, m. girardot, 39000 lons.': [
        'girardot',
        'brenne',
        '39000',
      ],
      'mme perrin habite l\'établissement entre monts et vallées, 25000 '
          'besançon.': ['perrin', 'vallées', '25000'],
      'transférée de l\'institut entre monts et vallées vers le foyer les '
          'cèdres, dr vuillemin.': ['vuillemin', 'vallées', 'cèdres'],
      'LE DR VUILLEMIN SUIT MME PERRIN À LA MAISON DE RETRAITE ENTRE LOUE ET '
          'DOUBS, 25000 BESANÇON.': ['VUILLEMIN', 'PERRIN', 'DOUBS', '25000'],
      'jean ferrandou est à l\'établissement entre aube et ornans.': [
        'ferrandou',
        'ornans',
      ],
    };
    for (final e in phrases.entries) {
      test(e.key, () async {
        final r = await Ecluse.redact(e.key);
        for (final secret in e.value) {
          expect(r.maskedText, isNot(contains(secret)), reason: secret);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), e.key);
      });
    }
  });

  group('additif : rien de masqué sans la règle ne devient lisible', () {
    List<bool> masques(String texte, List<DetectedEntity> entites) {
      final m = List<bool>.filled(texte.length, false);
      for (final e in entites) {
        for (var i = e.start; i < e.end; i++) {
          m[i] = true;
        }
      }
      return m;
    }

    // Référence : les détecteurs par défaut seuls, sans la lecture ajoutée
    // (l'union finale de `Ecluse._detecter` ne s'applique pas quand
    // `detectors` est fourni). Tout ce que cette lecture masque doit rester
    // masqué dans le résultat final.
    Future<void> verifie(String texte) async {
      final tete = masques(texte, await Ecluse.detect(texte));
      final base = masques(texte,
          await Ecluse.detect(texte, detectors: Ecluse.defaultDetectors));
      for (var i = 0; i < texte.length; i++) {
        expect(!base[i] || tete[i], isTrue,
            reason: 'position $i démasquée : $texte');
      }
    }

    const prenoms = ['marie', 'jean', 'camille', 'lucas'];
    const noms = ['ferrandou', 'girardot', 'vuillemin', 'perrin'];
    test('600 textes mélangés, graine fixe', () async {
      var s = 20261212;
      int suivant(int n) {
        s = (s * 1103515245 + 12345) & 0x7fffffff;
        return s % n;
      }

      for (var k = 0; k < 600; k++) {
        final t = types[suivant(types.length)];
        final (x, y) = paires[suivant(paires.length)];
        final p = prenoms[suivant(prenoms.length)];
        final n = noms[suivant(noms.length)];
        final gabarits = [
          'elle vit à $t entre $x et $y depuis mars.',
          '$t entre $x et $p $n a signé.',
          'm. $n suit mme $p $n à $t entre $x et $y, 25000 besançon.',
          'le $t entre $x et $y, dr $n, nom : $n.',
          'à $t entre $x et $y$p $n présent.',
          'à $t entre $x et $y $p $n.',
        ];
        var texte = gabarits[suivant(gabarits.length)];
        switch (suivant(3)) {
          case 1:
            texte = texte.toUpperCase();
          case 2:
            texte = capitalise(texte);
        }
        await verifie(texte);
      }
    });
  });

  group('témoins sans nom : mots d\'usage, nombres, sigles', () {
    // Même garde que pour « foyer » (P2-544, mode prudent) : durée, nombre,
    // groupe, mot courant ou sigle de part ou d'autre de « et » : pas un lieu.
    const temoins = [
      ('midi', 'deux'),
      ('hommes', 'femmes'),
      ('noel', 'nouvel'),
      ('lundi', 'vendredi'),
      ('quatorze', 'seize'),
      ('treize', 'dix-sept'),
      ('ville', 'campagne'),
      ('ciel', 'terre'),
      ('internes', 'externes'),
      ('caf', 'mdph'),
      ('ars', 'cpam'),
      ('mars', 'avril'),
    ];
    for (final t in types) {
      for (final (x, y) in temoins) {
        test('$t entre $x et $y : « $y » reste lisible', () async {
          final r = await Ecluse.redact('le $t entre $x et $y est fermé.');
          expect(r.maskedText, contains(y));
        });
      }
    }

    test(
        'une étiquette de formulaire, un jour ou un mois après « et » n\'est '
        'pas absorbé', () async {
      for (final t in types) {
        for (final mot in ['adresse', 'tél', 'lundi', 'mars']) {
          final r = await Ecluse.redact('le $t entre loue et $mot dernier.');
          expect(r.maskedText, contains(mot), reason: '$t / $mot');
        }
      }
    });
  });

  group('sans « entre » ou sans « et » : lecture de main inchangée', () {
    for (final t in types) {
      test('$t sans « entre … et … »', () async {
        final r = await Ecluse.redact('le $t ouvre à huit heures.');
        expect(r.maskedText, contains('huit heures'));
      });
    }
  });
}
