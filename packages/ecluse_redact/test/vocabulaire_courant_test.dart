import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/vocabulaire_courant.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;
import 'package:test/test.dart';

/// Décision 318 : mots ordinaires laissés lisibles derrière « la famille »,
/// « née », « la salariée »…
void main() {
  test('aucun mot n’est un nom de famille ni un prénom de l’Insee', () {
    final connus = <String>{};
    for (final fichier in const [
      'patronymes_effectifs.tsv.gz',
      'first_names_effectifs.tsv.gz',
      'first_names.txt.gz',
    ]) {
      final f = File('../ecluse_reference/assets/$fichier');
      final texte = utf8.decode(gzip.decode(f.readAsBytesSync()));
      connus.addAll([
        for (final l in const LineSplitter().convert(texte))
          normName(l.split('\t').first),
      ]);
    }
    expect(vocabulaireCourant.length, greaterThan(5000));
    expect(connus.length, greaterThan(200000));
    expect(vocabulaireCourant.map(normName).where(connus.contains), isEmpty);
  });

  for (final t in [
    'la famille inquiète appelle',
    'la salariée souffrante est absente',
    'le client mécontent rappelle',
    'veuve courageuse, elle dort',
    'Vie en couple Oui',
    'La petite Section : 3 ans',
  ]) {
    test('reste lisible : $t', () async {
      expect((await Ecluse.redact(t)).maskedText, t);
    });
  }

  for (final t in [
    'la famille quorvaux appelle',
    'LA FAMILLE QUORVAUX APPELLE',
    'la salariée quorvaux est absente',
    'née quorvaux, elle dort',
    'La petite Quorvaux dort.',
  ]) {
    test('masqué : $t', () async {
      expect((await Ecluse.redact(t)).maskedText.toLowerCase(),
          isNot(contains('quorvaux')));
    });
  }
}
