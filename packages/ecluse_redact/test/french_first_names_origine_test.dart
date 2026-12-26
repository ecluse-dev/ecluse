import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/src/heuristics/french_first_names.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;
import 'package:test/test.dart';

/// Le NOTICE du paquet dit que chaque prénom de la liste figure dans le fichier
/// de l'Insee : ce test tient cette phrase vraie.
void main() {
  test('chaque prénom de frenchFirstNames est dans le fichier de l’Insee', () {
    final insee = {
      for (final ligne in const LineSplitter().convert(utf8.decode(gzip.decode(
          File('../ecluse_reference/assets/first_names.txt.gz')
              .readAsBytesSync()))))
        normName(ligne),
    };
    expect([
      for (final p in frenchFirstNames)
        if (!insee.contains(normName(p))) p,
    ], isEmpty);
  });
}
