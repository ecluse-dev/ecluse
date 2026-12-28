import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/src/heuristics/vocabulaire_courant.dart';
import 'package:ecluse_redact/src/heuristics/vocabulaire_ecrit.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;
import 'package:test/test.dart';

/// P2-1515 : les mots écrits à la main ne sont le nom de personne.
void main() {
  const attendus = [
    'amicalement', 'bises', 'bisous', 'cordialement', 'ergotherapie',
    'evaluation', 'hydratation', 'isolement', 'kinesitherapie', 'podologue',
    'respectueusement', 'suspendue', 'urgent', 'vacante', //
  ];

  test('les quatorze mots sont lus comme courants, et eux seuls', () {
    expect(vocabulaireEcrit, unorderedEquals(attendus));
    expect(vocabulaireCourant, containsAll(attendus));
  });

  test('aucun n’est une clé ni une partie de clé de l’Insee', () {
    final connus = <String>{};
    for (final fichier in const [
      'patronymes_effectifs.tsv.gz',
      'first_names_effectifs.tsv.gz',
      'first_names.txt.gz',
    ]) {
      final f = File('../ecluse_reference/assets/$fichier');
      final texte = utf8.decode(gzip.decode(f.readAsBytesSync()));
      for (final l in const LineSplitter().convert(texte)) {
        final cle = normName(l.split('\t').first).toLowerCase();
        connus
          ..add(cle)
          ..addAll(cle.split(RegExp(r"[\s'’-]+")));
      }
    }
    expect(connus.length, greaterThan(200000));
    expect(vocabulaireEcrit.where(connus.contains), isEmpty);
  });
}
