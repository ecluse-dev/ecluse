import 'dart:io';

import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// Asset absent (P2-681, voie V14 de P2-678) : le message nomme la clé
/// d'asset, constante du paquet, jamais le dossier passé à [fileAssets], qui
/// peut porter un nom de personne (dossier utilisateur, nom de projet).
void main() {
  late Directory tmp;
  late String dossier;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ecluse_ref_');
    // Nom inventé, sentinelle de fuite.
    dossier = '${tmp.path}/Dossier_Sentinelle_Zorbalec/assets';
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  test('asset absent : motif fixe avec la clé, sans le chemin', () async {
    await expectLater(
      fileAssets(assetsDir: dossier)('geo_communes.csv.gz'),
      throwsA(isA<FileSystemException>()
          .having((e) => e.toString(), 'texte', contains('geo_communes.csv.gz'))
          .having((e) => e.toString(), 'texte', contains('absent'))
          .having((e) => e.toString(), 'texte', isNot(contains('Zorbalec')))
          .having((e) => e.toString(), 'texte', isNot(contains(tmp.path)))
          .having((e) => e.path, 'path', isNot(contains('Zorbalec')))),
    );
  });

  test('chargement de la référence sur un dossier absent : sans le chemin',
      () async {
    final geo = GeoHierarchy(fileAssets(assetsDir: dossier));
    await expectLater(
      geo.load(),
      throwsA(isA<FileSystemException>()
          .having((e) => e.toString(), 'texte', isNot(contains('Zorbalec')))
          .having((e) => e.toString(), 'texte', isNot(contains(tmp.path)))),
    );
  });

  test('asset présent : octets rendus tels quels', () async {
    Directory(dossier).createSync(recursive: true);
    File('$dossier/essai.txt').writeAsBytesSync([1, 2, 3]);
    expect(await fileAssets(assetsDir: dossier)('essai.txt'), [1, 2, 3]);
  });
}
