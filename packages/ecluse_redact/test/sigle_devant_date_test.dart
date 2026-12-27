// P2-1498 : « UNESCO, 12/03/2016 » était lu comme un nom (règle de tête de
// P2-531). Seuls les sigles d'une liste fermée, ni clé ni partie d'une clé des
// fichiers de l'Insee, restent lisibles. Sigles publics, noms synthétiques.
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/name_detector.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;
import 'package:test/test.dart';

const _separateurs = [', ', ' - ', ' : ', ' | '];

Set<String> _clesEtParties() {
  final cles = <String>{};
  for (final fichier in [
    'patronymes_effectifs.tsv.gz',
    'first_names_effectifs.tsv.gz',
    'first_names.txt.gz',
  ]) {
    final octets =
        File('../ecluse_reference/assets/$fichier').readAsBytesSync();
    for (final l
        in const LineSplitter().convert(utf8.decode(gzip.decode(octets)))) {
      if (l.startsWith('#')) continue;
      final cle = normName(l.split('\t').first);
      cles
        ..add(cle)
        ..addAll(cle.split(RegExp(r"[ \-'’]+")));
    }
  }
  return cles;
}

void main() {
  test('aucun sigle de la liste n’est une clé ni une partie de clé', () {
    final cles = _clesEtParties();
    expect(cles.length, greaterThan(100000));
    for (final s in NameDetector.siglesLisiblesDevantDatePourTest) {
      expect(cles.contains(normName(s)), isFalse, reason: s);
    }
  });

  test('un sigle de la liste reste lisible devant une date', () async {
    for (final s in NameDetector.siglesLisiblesDevantDatePourTest) {
      for (final sep in _separateurs) {
        final texte = '$s${sep}12/03/2016.';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, startsWith(s), reason: texte);
      }
    }
  });

  test('ce qui reste masqué', () async {
    for (final nom in [
      'HAS', // patronyme de l'Insee
      'SAMU',
      'UMA', // partie de clé ou prénom
      'Unesco', // liste en capitales seulement
      'QUIBRANT',
      'UNESCO QUIBRANT',
      'Quibrant CNRS',
    ]) {
      final texte = '$nom, 12/03/2016.';
      final r = await Ecluse.redact(texte);
      for (final mot in nom.split(' ')) {
        expect(r.maskedText, isNot(contains(mot)), reason: texte);
      }
    }
  });
}
