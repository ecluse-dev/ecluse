import 'dart:convert';
import 'dart:io';

import 'package:ecluse_lexique/ecluse_lexique.dart';
import 'package:test/test.dart';

void main() {
  test('lecture : formes, lignes # et vides ignorées, blancs retirés', () {
    final f =
        FormesVerbales.depuisTexte('# source\n\navise\n  félicite \navise\n');
    expect(f.formes, {'avise', 'félicite'});
    expect(f.nombre, 2);
  });

  test('refus explicite d\'un lexique vide, sans citer de contenu', () {
    expect(
      () => FormesVerbales.depuisTexte('# rien\n\n'),
      throwsA(isA<FormatException>().having((e) => e.message, 'message',
          'lexique de formes verbales vide ou illisible')),
    );
  });

  test('fichier remplaçable : texte simple et gzip', () async {
    final d = Directory.systemTemp.createTempSync('lexique_test');
    addTearDown(() => d.deleteSync(recursive: true));
    File('${d.path}/a.txt').writeAsStringSync('# x\navise\n');
    File('${d.path}/b.txt.gz')
        .writeAsBytesSync(gzip.encode(utf8.encode('# x\nfélicite\nrince\n')));
    expect((await FormesVerbales.charger('${d.path}/a.txt')).formes, {'avise'});
    expect((await FormesVerbales.charger('${d.path}/b.txt.gz')).formes,
        {'félicite', 'rince'});
  });

  // P2-720 : ni chemin (il peut porter un nom de compte), ni contenu, y
  // compris dans les champs `path`, `osError` et `source` de l'exception.
  group('refus au motif fixe, sans chemin ni contenu', () {
    const illisible = 'lexique de formes verbales absent ou illisible';
    const invalide = 'lexique de formes verbales : gzip invalide ou tronqué, '
        'ou texte non UTF-8';
    late Directory d;
    setUp(() => d = Directory.systemTemp.createTempSync('marqueur_compte'));
    tearDown(() => d.deleteSync(recursive: true));

    Future<Object> refus(String nom, [List<int>? octets]) async {
      final chemin = '${d.path}/$nom';
      if (octets != null) File(chemin).writeAsBytesSync(octets);
      try {
        await FormesVerbales.charger(chemin);
      } catch (e) {
        expect('$e', isNot(contains('marqueur')));
        return e;
      }
      fail('$nom accepté');
    }

    void verifieLecture(Object e) {
      expect(e, isA<FileSystemException>());
      e as FileSystemException;
      expect(e.message, illisible);
      expect(e.path, anyOf(isNull, isEmpty));
      expect(e.osError, isNull);
    }

    void verifieContenu(Object e) {
      expect(e, isA<FormatException>());
      e as FormatException;
      expect(e.message, invalide);
      expect(e.source, isNull);
      expect(e.offset, isNull);
    }

    test('fichier absent', () async => verifieLecture(await refus('a.txt')));

    test('dossier', () async {
      Directory('${d.path}/dossier').createSync();
      verifieLecture(await refus('dossier'));
    });

    test('UTF-8 invalide, en clair et en gzip', () async {
      final octets = [...utf8.encode('marqueur\n'), 0xff, 0xfe];
      verifieContenu(await refus('a.txt', octets));
      verifieContenu(await refus('a.txt.gz', gzip.encode(octets)));
    });

    test('nom en .gz qui n\'est pas du gzip', () async {
      verifieContenu(await refus('a.txt.gz', utf8.encode('marqueur\n')));
    });

    test('gzip tronqué, à chaque octet', () async {
      final entier = gzip.encode(utf8.encode('marqueur\navise\nrince\n' * 9));
      for (var n = 1; n < entier.length; n++) {
        verifieContenu(await refus('a.txt.gz', entier.sublist(0, n)));
      }
    });

    test('lexique livré tronqué : moitié, et dernier octet', () async {
      final livre = File('assets/formes_verbales.txt.gz').readAsBytesSync();
      for (final n in [livre.length ~/ 2, livre.length - 1]) {
        verifieContenu(await refus('a.txt.gz', livre.sublist(0, n)));
      }
    });
  });

  test('gzip en deux membres accolés : toujours accepté', () async {
    final d = Directory.systemTemp.createTempSync('lexique_test');
    addTearDown(() => d.deleteSync(recursive: true));
    File('${d.path}/a.txt.gz').writeAsBytesSync([
      ...gzip.encode(utf8.encode('avise\n')),
      ...gzip.encode(utf8.encode('rince')),
    ]);
    expect((await FormesVerbales.charger('${d.path}/a.txt.gz')).formes,
        {'avise', 'rince'});
  });

  test('le fichier livré se charge (taille et cohérence)', () async {
    final f = await FormesVerbales.charger('assets/formes_verbales.txt.gz');
    expect(f.nombre, 511245);
    expect(f.formes, containsAll(['avise', 'félicite', 'rappelle']));
    expect(f.formes.any((m) => m != m.toLowerCase()), isFalse);
  });
}
