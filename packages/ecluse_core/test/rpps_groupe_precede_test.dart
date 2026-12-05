import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-384 : RPPS groupé précédé d'un nombre ou d'une date.
///
/// Mesure P2-381 (`Ecluse.redact`, graine 42) : 1-2-2-2-2-2 espacé 206 en clair
/// et 112 en partie sur 840, pointé 297 et 103, 5-5-1 après une date 22 et 4.
/// Cause : la fenêtre de onze chiffres du motif général prend les chiffres du
/// nombre qui précède (« 6282 1 97 66 10 54 15 » → « 6282 1 97 66 10 5 ») ;
/// la clé de Luhn la rejette, et le vrai RPPS, déjà passé, n'est plus lu.
/// Valeurs synthétiques : la clé est calculée ici, jamais copiée.
void main() {
  const detector = RppsDetector();

  /// Complète dix chiffres par la clé de Luhn qui rend le nombre valide.
  String avecCle(String dix) {
    for (var c = 0; c < 10; c++) {
      if (isLuhnValid('$dix$c')) return '$dix$c';
    }
    throw StateError('inatteignable');
  }

  final rpps = avecCle('1976610541');
  final g122222 = '${rpps[0]} ${rpps.substring(1, 3)} ${rpps.substring(3, 5)} '
      '${rpps.substring(5, 7)} ${rpps.substring(7, 9)} ${rpps.substring(9)}';
  final gPoint = g122222.replaceAll(' ', '.');
  final g551 = '${rpps.substring(0, 5)} ${rpps.substring(5, 10)} ${rpps[10]}';

  const avants = <String, String>{
    'nombre à 4 chiffres': '6282',
    'nombre à 2 chiffres': '72',
    'date en chiffres': '12/03/2026',
    'date pointée': '03.11.2022',
    'date en lettres': '12 mars 2026',
    'repère': 'Ch. 7085',
  };
  final formes = <String, String>{
    '1-2-2-2-2-2 espacé': g122222,
    '1-2-2-2-2-2 pointé': gPoint,
    '5-5-1': g551,
  };

  for (final f in formes.entries) {
    for (final e in avants.entries) {
      for (final sep in const [' ', '\n', ' ', '\t']) {
        final nom = switch (sep) {
          ' ' => 'espace',
          '\n' => 'saut de ligne',
          '\t' => 'tabulation',
          _ => 'NBSP',
        };
        test('${f.key}, ${e.key}, $nom : les onze chiffres, rien de plus', () {
          final text = 'RPPS ${e.value}$sep${f.value} noté au dossier.';
          final entites = detector.detect(text);
          expect(entites, hasLength(1), reason: 'un seul RPPS');
          final x = entites.single;
          expect(text.substring(x.start, x.end), f.value,
              reason: 'positions : l\'identifiant, pas le nombre voisin');
        });
      }
    }
  }

  test(
      'témoin : une date suivie d\'un téléphone en groupes de deux n\'est '
      'pas un RPPS', () {
    for (final tel in const ['06 12 34 56 78', '06.12.34.56.78']) {
      for (final avant in const ['12/03/2026', '03.11.2022', '12 mars 2026']) {
        final text = 'Le $avant, appeler le $tel.';
        expect(detector.detect(text), isEmpty, reason: '$avant + $tel');
      }
    }
  });

  test('clé fausse : pas de RPPS, quel que soit le nombre qui précède', () {
    final faux = [
      for (var c = 0; c < 10; c++)
        if (!isLuhnValid('1976610541$c')) '1976610541$c',
    ].first;
    final g = '${faux[0]} ${faux.substring(1, 3)} ${faux.substring(3, 5)} '
        '${faux.substring(5, 7)} ${faux.substring(7, 9)} ${faux.substring(9)}';
    final text = 'RPPS 6282 $g noté.';
    final debut = text.indexOf(g);
    for (final x in detector.detect(text)) {
      // Une fenêtre de onze chiffres sur le nombre voisin peut passer Luhn par
      // coïncidence (comportement de `main`) : seul l'identifiant à clé fausse
      // ne doit pas être lu comme un RPPS.
      expect((x.start, x.end), isNot((debut, debut + g.length)));
    }
  });

  test('sans nombre qui précède : un seul RPPS, comme avant', () {
    final text = 'RPPS $g122222 noté.';
    expect(detector.detect(text), hasLength(1));
    final brut = 'RPPS $rpps noté.';
    expect(detector.detect(brut), hasLength(1));
  });
}
