import 'dart:convert';
import 'dart:io' show gzip;

import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// Asset mal formé (P2-682, voies V9 et V10 de P2-678) : la
/// [FormatException] donne la clé d'asset et, pour un fichier par lignes, le
/// numéro de ligne, jamais le contenu. Un [AssetBytes] injecté par
/// l'application peut rendre autre chose qu'un asset livré (mauvais fichier,
/// erreur de configuration) : la ligne recopiée sortirait alors avec
/// l'exception, jusque dans un outil de suivi d'erreurs.
void main() {
  // Nom inventé, sentinelle de fuite.
  const sentinelle = 'Zorbalec';

  AssetBytes assets(Map<String, List<int>> table) =>
      (String key) async => table[key]!;

  List<int> gz(String texte) => gzip.encode(utf8.encode(texte));

  Matcher refus(String cle, {String? ligne}) {
    var m = isA<FormatException>()
        .having((e) => e.toString(), 'texte', contains(cle))
        .having((e) => e.toString(), 'texte', isNot(contains(sentinelle)))
        .having((e) => e.source, 'source', isNull);
    if (ligne != null) {
      m = m.having((e) => e.toString(), 'texte', contains('ligne $ligne'));
    }
    return throwsA(m);
  }

  const enteteCommunes = 'COM;DEP;REG;PMUN;NORM;LIBELLE\n';
  const communeValide = '25056;25;27;1000;BESANCON;Besançon\n';
  const hierarchieValide = '{"dep_reg":{"25":"27"},"reg_label":{"27":"BFC"}}';

  group('FirstNameFrequencies (V9)', () {
    test('ligne sans effectif : clé et numéro de ligne, sans la ligne',
        () async {
      final f = FirstNameFrequencies(assets({
        FirstNameFrequencies.assetKey:
            gz('# en-tête\nLEA\t12\n$sentinelle sans tabulation\n'),
      }));
      await expectLater(
          f.load(), refus(FirstNameFrequencies.assetKey, ligne: '3'));
    });

    test('effectif illisible : sans la ligne', () async {
      final f = FirstNameFrequencies(assets({
        FirstNameFrequencies.assetKey: gz('LEA\t$sentinelle\n'),
      }));
      await expectLater(
          f.load(), refus(FirstNameFrequencies.assetKey, ligne: '1'));
    });
  });

  group('AgeRarity (V10)', () {
    test('JSON illisible : clé, sans le contenu', () async {
      final a = AgeRarity(assets({
        'age_pyramide.json': utf8.encode('{"40": 12, $sentinelle'),
      }));
      await expectLater(a.load(), refus('age_pyramide.json'));
    });

    test('âge illisible : clé, sans la valeur', () async {
      final a = AgeRarity(assets({
        'age_pyramide.json': utf8.encode('{"$sentinelle": 12}'),
      }));
      await expectLater(a.load(), refus('age_pyramide.json'));
    });
  });

  group('GeoHierarchy (V10)', () {
    test('population illisible : clé et numéro de ligne, sans la ligne',
        () async {
      final g = GeoHierarchy(assets({
        'geo_communes.csv.gz': gz('$enteteCommunes$communeValide'
            '25057;25;27;$sentinelle;X;Y\n'),
        'geo_hierarchie.json': utf8.encode(hierarchieValide),
      }));
      await expectLater(g.load(), refus('geo_communes.csv.gz', ligne: '3'));
    });

    test('ligne tronquée : refus avec motif, sans la ligne', () async {
      final g = GeoHierarchy(assets({
        'geo_communes.csv.gz': gz('$enteteCommunes$sentinelle;25\n'),
        'geo_hierarchie.json': utf8.encode(hierarchieValide),
      }));
      await expectLater(g.load(), refus('geo_communes.csv.gz', ligne: '2'));
    });

    test('hiérarchie JSON illisible : clé, sans le contenu', () async {
      final g = GeoHierarchy(assets({
        'geo_communes.csv.gz': gz('$enteteCommunes$communeValide'),
        'geo_hierarchie.json': utf8.encode('{"dep_reg": $sentinelle'),
      }));
      await expectLater(g.load(), refus('geo_hierarchie.json'));
    });

    test('asset valide : chargé sans erreur (témoin)', () async {
      final g = GeoHierarchy(assets({
        'geo_communes.csv.gz': gz('$enteteCommunes$communeValide'),
        'geo_hierarchie.json': utf8.encode(hierarchieValide),
      }));
      await g.load();
      expect(g.populationOfDep('25'), 1000);
    });
  });
}
