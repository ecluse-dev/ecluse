import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart' show EntityType;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-425 : clé d'API au format `sk-ant-api03-…` plus courte que les clés
// d'émission (sonde sur #756 : 46 caractères après le préfixe), avec un
// téléphone détecté au milieu et le reste laissé en clair.
//
// Toutes les valeurs sont fabriquées à l'exécution (graine fixe) : aucune
// clé réelle, rien qui ressemble à un secret en clair dans le dépôt.

const _alnum = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

String _rand(Random rng, int n, [String alphabet = _alnum]) =>
    List.generate(n, (_) => alphabet[rng.nextInt(alphabet.length)]).join();

/// Clé de 46 caractères après le préfixe, avec au milieu une suite de dix
/// chiffres qui est un numéro de téléphone valide et une suite de quinze
/// chiffres (forme de NIR) : le moteur ne doit rien en retenir, la clé est
/// un seul secret.
String _cleCourte(Random rng) =>
    'sk-ant-api03-${_rand(rng, 8)}0612345678${_rand(rng, 6)}'
    '${_rand(rng, 8)}${_rand(rng, 14)}';

void main() {
  final rng = Random(425);
  final cle = _cleCourte(rng);

  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('la clé fabriquée fait bien 46 caractères après le préfixe', () {
    expect(cle.length - 'sk-ant-api03-'.length, 46);
    expect(cle, contains('0612345678'));
  });

  group('P2-425 — clé courte masquée en entier', () {
    test('cas de la sonde : « Clé API … pour le service »', () async {
      final result = await Ecluse.redact('Clé API $cle pour le service');
      expect(result.maskedText, 'Clé API [SECRET_1] pour le service');
      // Une seule entité : ni téléphone ni autre type à l'intérieur.
      expect(result.entities, hasLength(1));
      expect(result.entities.single.type, EntityType.secret);
      expect(result.maskedText, isNot(contains('TELEPHONE')));
      expect(result.maskedText, isNot(contains('sk-ant')));
    });

    test('restauration exacte avec restoreSecrets', () async {
      final texte = 'Clé API $cle pour le service';
      final result = await Ecluse.redact(texte, restoreSecrets: true);
      expect(Ecluse.restore(result.maskedText, result.mapping), texte);
    });

    test('mode strict : refus, sans écho de la clé', () async {
      await expectLater(
        Ecluse.redact('Clé API $cle', refuseSecrets: true),
        throwsA(isA<SecretsRefusedException>()
            .having((e) => e.toString(), 'message', isNot(contains(cle)))),
      );
    });

    test('clé de longueur d\'émission : toujours masquée (non-régression)',
        () async {
      final longue = 'sk-ant-api03-${_rand(rng, 93)}AA';
      expect(await masque('Clé API $longue pour le service'),
          'Clé API [SECRET_1] pour le service');
    });
  });

  group('P2-425 — voisins de la clé', () {
    test('texte collé avant et après', () async {
      expect(await masque('texte avant, $cle, texte après'),
          'texte avant, [SECRET_1], texte après');
      expect(await masque('clé:$cle.'), 'clé:[SECRET_1].');
      expect(await masque('($cle)'), '([SECRET_1])');
      // Lettres collées après : la clé les absorbe (l'alphabet des clés est
      // alphanumérique) ; le masque couvre tout le mot, jamais moins.
      expect(await masque('${cle}merci'), '[SECRET_1]');
      // Lettres collées avant : le préfixe est reconnu quand même.
      expect(await masque('clé$cle'), 'clé[SECRET_1]');
    });

    test('guillemets, fin de ligne, variable d\'environnement', () async {
      expect(await masque('clé "$cle"'), 'clé "[SECRET_1]"');
      expect(await masque("clé '$cle'"), "clé '[SECRET_1]'");
      expect(await masque('ligne 1\nANTHROPIC_API_KEY=$cle\nligne 3'),
          'ligne 1\nANTHROPIC_API_KEY=[SECRET_1]\nligne 3');
      expect(await masque('fin de ligne $cle\nsuite'),
          'fin de ligne [SECRET_1]\nsuite');
    });

    test('donnée voisine : nom et courriel restent traités', () async {
      final result = await Ecluse.redact(
          'M. Jean Dupont, jean.dupont@exemple.test, clé $cle');
      expect(result.maskedText, contains('[SECRET_1]'));
      expect(result.maskedText, isNot(contains('Dupont')));
      expect(result.maskedText, isNot(contains('jean.dupont@')));
      expect(result.maskedText, isNot(contains('sk-ant')));
    });

    test('deux clés : deux jetons distincts', () async {
      final autre = _cleCourte(Random(426));
      expect(await masque('a $cle b $autre c'), 'a [SECRET_1] b [SECRET_2] c');
    });

    test('clé tronquée : masquée dès 20 caractères après le préfixe', () async {
      final trente = cle.substring(0, 'sk-ant-api03-'.length + 30);
      expect(await masque('voir $trente fin'), 'voir [SECRET_1] fin');
      final vingt = cle.substring(0, 'sk-ant-api03-'.length + 20);
      expect(await masque('voir $vingt fin'), 'voir [SECRET_1] fin');
    });

    test('autres préfixes : comportement inchangé', () async {
      final ancien = 'sk-${_rand(rng, 48)}';
      expect(await masque('clé $ancien ici'), 'clé [SECRET_1] ici');
      final recent = 'sk-proj-${_rand(rng, 30)}T3BlbkFJ${_rand(rng, 30)}';
      expect(await masque('clé $recent ici'), 'clé [SECRET_1] ici');
    });
  });

  group('P2-425 — témoins sans secret', () {
    test('préfixe seul, point de suspension, trop court : inchangés', () async {
      for (final t in [
        'le préfixe sk-ant-api03- seul',
        'format sk-ant-api03-… (exemple)',
        'format sk-ant-api03-xxxx à compléter',
        'clé tronquée sk-ant-api03-${_rand(rng, 12)} fin',
      ]) {
        final result = await Ecluse.redact(t);
        expect(result.maskedText, t, reason: t);
        expect(result.warnings.where((w) => w.contains('secret')), isEmpty,
            reason: t);
      }
    });

    test('« sk » dans un mot, référence produit : inchangés', () async {
      for (final t in [
        'le task-antenne 03 est prêt',
        'référence SK-ANT-2024 du catalogue',
        'le disk-ant est plein',
        'sk-ant est un préfixe',
        'sk-8 et sk-ant-api0 ne sont pas des clés',
      ]) {
        final result = await Ecluse.redact(t);
        expect(result.maskedText, t, reason: t);
        expect(result.warnings.where((w) => w.contains('secret')), isEmpty,
            reason: t);
      }
    });
  });

  // P2-425, reprise 1 (sonde sur #764, décision 75) : un nom collé après la
  // clé n'est plus écarté avec elle. Sur `main`, un NOM qui chevauche un
  // secret était écarté en entier : « Marie Leroy » collé après une clé
  // passait en clair (clés de 80 caractères et plus), et la tête de #764
  // l'étendait aux clés de 20 à 79. Le NOM est rogné à la partie hors secret.
  group('P2-425 reprise — nom voisin de la clé', () {
    String cleDe(int n, int graine) =>
        'sk-ant-api03-${_rand(Random(graine), n)}';

    for (final n in [20, 46, 95]) {
      final k = cleDe(n, 764 + n);

      Future<void> verifie(String texte, List<String> noms) async {
        final r = await Ecluse.redact(texte, restoreSecrets: true);
        expect(r.maskedText, isNot(contains('sk-ant')), reason: '$n : clé');
        for (final nom in noms) {
          expect(r.maskedText, isNot(contains(nom)), reason: '$n : $nom');
        }
        expect(
            r.entities.where((e) => e.type == EntityType.secret), hasLength(1),
            reason: '$n : une seule clé');
        expect(Ecluse.restore(r.maskedText, r.mapping), texte,
            reason: '$n : restauration');
      }

      test('clé de $n : nom collé après (espace)', () async {
        await verifie('clé $k Marie Leroy', ['Marie', 'Leroy']);
        await verifie('clé $k Jean Dupont', ['Jean', 'Dupont']);
      });

      test('clé de $n : nom après une espace insécable', () async {
        await verifie('clé $k Marie Leroy', ['Marie', 'Leroy']);
      });

      test('clé de $n : nom entre deux civilités ou noms', () async {
        await verifie('Dr Paul Moreau $k Marie Leroy',
            ['Paul', 'Moreau', 'Marie', 'Leroy']);
      });

      test('clé de $n : nom collé par un tiret ou un souligné', () async {
        // Le tiret et le souligné font partie de l'alphabet des clés : le
        // premier mot est absorbé par la clé, le second doit être masqué.
        await verifie('clé $k-Marie Leroy', ['Leroy']);
        await verifie('clé $k-Marie Leroy suite', ['Leroy']);
        await verifie('clé ${k}_LEROY Marie', ['Marie']);
      });

      test('clé de $n : nom avant la clé', () async {
        await verifie('Marie Leroy $k', ['Marie', 'Leroy']);
        await verifie('M. Jean Dupont: $k', ['Jean', 'Dupont']);
      });

      test('clé de $n : nom de part et d\'autre, sur deux lignes', () async {
        await verifie('Marie Leroy\n$k\nJean Dupont', [
          'Marie',
          'Leroy',
          'Jean',
          'Dupont',
        ]);
      });
    }
  });

  group('P2-425 reprise — le préfixe ne commence pas au milieu d\'un mot', () {
    test('mots qui finissent par « sk » : inchangés', () async {
      for (final t in [
        'mask-ant-api03-documentation_generale_v2 du module',
        'risk-ant-admin01-evaluation_annuelle_2024 classée',
        'le kiosk-ant-api03-7Dr75LLSo0QcUW3WJQGbpi fin',
        'le task-ant-api03-7Dr75LLSo0QcUW3WJQGbpi fin',
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, t, reason: t);
      }
    });

    test('préfixe précédé d\'un séparateur ou d\'une lettre accentuée',
        () async {
      final k = 'sk-ant-api03-${_rand(Random(77), 30)}';
      expect(await masque('clé:$k'), 'clé:[SECRET_1]');
      expect(await masque('clé=$k'), 'clé=[SECRET_1]');
      expect(await masque('(clé)$k'), '(clé)[SECRET_1]');
      expect(await masque('clé$k'), 'clé[SECRET_1]');
      expect(await masque('-$k'), '-[SECRET_1]');
    });
  });
}
