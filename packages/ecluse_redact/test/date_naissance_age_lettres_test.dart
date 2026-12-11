import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-532 : un âge écrit en toutes lettres (« soixante-treize ans ») doit
/// ouvrir la règle par défaut « Âgée de N ans (D) » comme le fait un âge en
/// chiffres. Mesuré par P2-526 : 27/27 documents gardaient la date en clair
/// sans l'option, contre 0/24 avec l'âge en chiffres. Données synthétiques.
const _unites = [
  'zéro', 'un', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit',
  'neuf', 'dix', 'onze', 'douze', 'treize', 'quatorze', 'quinze', 'seize',
  'dix-sept', 'dix-huit', 'dix-neuf', //
];

/// Écrit 0 à 99 en toutes lettres, orthographe rectifiée ou non selon [trait].
/// Écrit ici indépendamment du détecteur : le test ne valide pas le code par
/// lui-même.
String enLettres(int n, {String trait = '-'}) {
  if (n < 20) return _unites[n];
  const dizaines = {
    20: 'vingt',
    30: 'trente',
    40: 'quarante',
    50: 'cinquante',
    60: 'soixante',
  };
  final d = n ~/ 10 * 10;
  final u = n % 10;
  if (n == 80) return 'quatre${trait}vingts';
  if (d == 20 || d == 30 || d == 40 || d == 50) {
    if (u == 0) return dizaines[d]!;
    if (u == 1) return '${dizaines[d]!}${trait}et${trait}un';
    return '${dizaines[d]!}$trait${_unites[u]}';
  }
  if (d == 60 || d == 70) {
    final r = n - 60;
    if (r == 0) return 'soixante';
    if (r == 1 || r == 11) {
      return 'soixante${trait}et$trait${_unites[r]}';
    }
    return 'soixante$trait${_unites[r]}';
  }
  return 'quatre${trait}vingt$trait${_unites[n - 80]}';
}

void main() {
  const detector = DateNaissanceDetector();

  group('P2-532 : âge en toutes lettres, règle par défaut', () {
    test('0 à 99 : « Âgée de N ans (D) », date masquée, position exacte', () {
      for (var n = 0; n < 100; n++) {
        final texte = 'Âgée de ${enLettres(n)} ans (12/03/1950), '
            'elle ne se déplace plus seule.';
        final e = detector.detect(texte);
        expect(e, hasLength(1), reason: 'âge $n');
        expect(e.single.value, '12/03/1950', reason: 'âge $n');
        expect(texte.substring(e.single.start, e.single.end), '12/03/1950');
      }
    });

    test('mêmes âges avec blancs à la place des traits d\'union', () {
      for (var n = 20; n < 100; n++) {
        final texte = 'Âgée de ${enLettres(n, trait: ' ')} ans (12/03/1950).';
        final e = detector.detect(texte);
        expect(e.map((x) => x.value), ['12/03/1950'], reason: 'âge $n');
      }
    });

    final formes = <String, String>{
      'âge : soixante-treize ans (12/09/1938)': '12/09/1938',
      'Âgé de quatre-vingt-dix-neuf ans (01/02/1927)': '01/02/1927',
      'ÂGÉE DE SOIXANTE ET ONZE ANS (12/09/1955)': '12/09/1955',
      'âgé de deux ans (12/09/2024)': '12/09/2024',
      'Âge : quarante-deux ans (3 mars 1984)': '3 mars 1984',
    };
    formes.forEach((texte, date) {
      test('« $texte »', () {
        expect(detector.detect(texte).map((e) => e.value), [date]);
      });
    });

    test('un âge en chiffres reste lu comme avant (non-régression)', () {
      final e = detector.detect('Âgée de 73 ans (12/03/1950).');
      expect(e.map((x) => x.value), ['12/03/1950']);
    });
  });

  group('P2-532 : durées en lettres, aucune date masquée', () {
    const durees = [
      'Mise en service : garantie dix ans (12/03/2016).',
      'Garantie de dix ans (12/03/2016).',
      'Bail signé pour neuf ans (12/03/2016).',
      'Contrat de vingt ans (12/03/2016).',
      'Âge du dossier dix ans (12/03/2016).',
      'Durée : trente ans (12/03/2016).',
      'Ancienneté : quinze ans (12/03/2016).',
      'Réunion dans dix ans (12/03/2036).',
      'Le projet a dix ans (12/03/2016).',
      'Il y a vingt ans (12/03/2006).',
      'Dix ans (12/03/2016) après la fondation.',
      'Prêt sur vingt-cinq ans (12/03/2016).',
    ];
    for (final t in durees) {
      test('« $t »', () {
        expect(detector.detect(t), isEmpty);
      });
    }

    test('mot voisin d\'un nombre : « soixantedix ans » n\'est pas un âge', () {
      expect(detector.detect('Âgée de soixantedix ans (12/03/1950).'), isEmpty);
    });

    test('âge en lettres sans date voisine : rien', () {
      expect(
          detector.detect('Âgée de soixante-treize ans, elle sort.'), isEmpty);
    });
  });

  group('P2-532 : taux de durées en lettres masquées (graine 42)', () {
    // Familles de durées synthétiques, chacune avec une date entre
    // parenthèses ; une durée en lettres de 1 à 99 ans. Mesuré avant la
    // correction (main) et après : les deux taux sont écrits dans la PR.
    const familles = <String, List<String>>{
      'garantie, contrat, bail': [
        'Garantie de {n} ans ({d}) sur la chaudière.',
        'Contrat signé pour {n} ans ({d}).',
        'Bail de {n} ans ({d}), renouvelable.',
        'Prêt sur {n} ans ({d}) auprès de la banque.',
        'Mandat de {n} ans ({d}) pour le conseil.',
      ],
      'âge d\'une chose': [
        'Âge du bâtiment : {n} ans ({d}).',
        'Âge de la chaudière {n} ans ({d}).',
        'Âge des locaux : {n} ans ({d}).',
        'Âge du dossier {n} ans ({d}).',
      ],
      'durée écoulée': [
        'Il y a {n} ans ({d}), le service ouvrait.',
        'Le projet a {n} ans ({d}).',
        'Après {n} ans ({d}), le bail prend fin.',
        'Ancienneté : {n} ans ({d}).',
      ],
    };

    familles.forEach((nom, gabarits) {
      test('famille « $nom » : au plus 10 % masquées', () {
        final alea = Random(42);
        var masquees = 0;
        var total = 0;
        for (var n = 1; n < 100; n++) {
          for (final g in gabarits) {
            final jour = '${1 + alea.nextInt(28)}'.padLeft(2, '0');
            final mois = '${1 + alea.nextInt(12)}'.padLeft(2, '0');
            final d = '$jour/$mois/${1990 + alea.nextInt(30)}';
            final texte =
                g.replaceAll('{n}', enLettres(n)).replaceAll('{d}', d);
            total++;
            if (detector.detect(texte).isNotEmpty) masquees++;
          }
        }
        expect(masquees / total, lessThanOrEqualTo(0.10),
            reason: '$masquees / $total');
      });
    });
  });
}
