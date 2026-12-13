import 'dart:convert';
import 'dart:io';

import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reference/src/prenoms_effectifs_integres.dart';
import 'package:test/test.dart';

/// P2-615 (décision 133) : la table compilée dans le code est la même que
/// l'asset `first_names_effectifs.tsv.gz` filtré à l'effectif >= 20. Le test
/// échoue si l'un change sans l'autre (relancer
/// `dart run tools/generer_prenoms_integres.dart`).
void main() {
  Map<String, int> asset() {
    final texte = utf8.decode(gzip
        .decode(File('assets/first_names_effectifs.tsv.gz').readAsBytesSync()));
    final table = <String, int>{};
    for (final ligne in texte.split('\n')) {
      if (ligne.isEmpty || ligne.startsWith('#')) continue;
      final champs = ligne.split('\t');
      table[champs[0]] = int.parse(champs[1]);
    }
    return table;
  }

  test(
      'la table compilée égale l\'asset filtré à >= 20 (mêmes prénoms, mêmes '
      'effectifs)', () {
    final attendu = {
      for (final e in asset().entries)
        if (e.value >= prenomsEffectifsIntegresSeuil) e.key: e.value,
    };
    final integre = FirstNameFrequencies.integre();
    expect(prenomsEffectifsIntegresNombre, attendu.length);
    for (final e in attendu.entries) {
      expect(integre.effectif(e.key), e.value,
          reason: 'prénom #${e.key.length}');
    }
    // Lecture de la table brute : aucune ligne en trop.
    final lignes = prenomsEffectifsIntegres
        .split('\n')
        .where((l) => l.isNotEmpty)
        .toList();
    expect(lignes.length, attendu.length);
    expect({
      for (final l in lignes) l.split('\t')[0]: int.parse(l.split('\t')[1]),
    }, attendu);
  });

  test('un prénom d\'effectif < 20 de l\'asset est absent de la table (0)', () {
    final integre = FirstNameFrequencies.integre();
    var rares = 0;
    for (final e in asset().entries) {
      if (e.value >= prenomsEffectifsIntegresSeuil) continue;
      rares++;
      expect(integre.effectif(e.key), 0);
    }
    expect(rares, greaterThan(0));
  });

  test(
      'instance intégrée : chargée sans load(), insensible à la casse et aux '
      'accents', () async {
    final f = FirstNameFrequencies.integre();
    expect(f.isLoaded, isTrue);
    await f.load(); // sans effet, sans asset
    expect(f.effectif('Souleymane'), greaterThanOrEqualTo(20));
    expect(f.effectif('SOULEYMANE'), f.effectif('souleymane'));
    expect(f.effectif('Mot Inexistant Xyz'), 0);
    expect(
        identical(FirstNameFrequencies.integre().effectif('ANNE'),
            f.effectif('anne')),
        isTrue);
  });

  test(
      'importer la bibliothèque ne lit aucun fichier (aucun accès disque '
      'caché)', () {
    final src = File('lib/src/first_name_frequencies.dart').readAsStringSync();
    expect(src.contains('dart:io'), isFalse);
    final gen =
        File('lib/src/prenoms_effectifs_integres.dart').readAsStringSync();
    expect(gen.contains('import '), isFalse);
  });
}
