/// P2-1130 (spec P2-1110) : les e-mails dictés ne sont cherchés que dans un
/// texte qui porte « @ » ou « obase ». Une expression ajoutée sans ce signe
/// serait muette sans bruit : ce test la refuse. Adresses inventées.
library;

import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _fichier = 'lib/src/email_dicte.dart';

/// Une adresse par graphie et par casse du signe.
const _adresses = [
  'zelvina point quorvaux arobase example point fr',
  'ZELVINA POINT QUORVAUX AROBASE EXAMPLE POINT FR',
  'zelvina point quorvaux Arrobase example point fr',
  'zelvina point quorvaux a robase example point fr',
  'zelvina point quorvaux A ROBASE example point fr',
  // « ſ » (U+017F) vaut « s » sans distinction de casse.
  'zelvina point quorvaux arobaſe example point fr',
  'zelvina quorvaux@example fr',
];

void main() {
  test('chaque expression du fichier exige « @ » ou « obase »', () {
    final source = File(_fichier).readAsStringSync();
    final declarations =
        RegExp(r'^final RegExp (_\w+) =([^;]*);', multiLine: true)
            .allMatches(source)
            .where((m) => m[1] != '_signeDArobase')
            .toList();
    expect(declarations.length, greaterThanOrEqualTo(8));
    for (final d in declarations) {
      expect(
          d[2],
          anyOf(
              contains('arobase'), contains(r'$_arobaseDictee'), contains('@')),
          reason: '${d[1]} ne porte pas le signe que la garde exige');
    }
    // Chaque graphie que la constante admet porte elle aussi le signe.
    final graphies = RegExp(r"const String _arobaseDictee =\s*'([^']*)';")
        .firstMatch(source);
    expect(graphies, isNotNull);
    expect(graphies![1],
        r'$_sepDicte(?:arr?obase|a${_blancsDictes}robase)$_sepDicte');
  });

  test('les expressions du fichier sont toutes passées derrière la garde', () {
    final source = File(_fichier).readAsStringSync();
    final corps =
        source.substring(source.indexOf('_emailsDictes(String text)'));
    expect(corps, contains('if (!_signeDArobase.hasMatch(text))'));
    // Aucune lecture d'une de ces expressions ailleurs, avant la garde.
    expect(
        RegExp(r'_email\w*\.(allMatches|hasMatch|firstMatch)').allMatches(
            source.substring(0, source.indexOf('_emailsDictes(String text)'))),
        isEmpty);
  });

  test('chaque graphie et chaque casse du signe reste masquée', () async {
    for (final adresse in _adresses) {
      final r = await Ecluse.redact('Le mail : $adresse merci.');
      expect(r.maskedText, isNot(contains('example')), reason: adresse);
    }
  });
}
