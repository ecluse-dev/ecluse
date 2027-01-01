// P2-1818 : une commune ou un mot d'approbation interpellé (« Vesoul, tu
// peux venir ? », « Validé c'est bon ») n'est pas un nom. Noms inventés.
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/communes_par_departement.dart';
import 'package:ecluse_redact/src/heuristics/communes_portees.dart';
import 'package:test/test.dart';

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

const _suites = [
  ', tu peux venir ?',
  " c'est bon.",
  ', peux-tu vérifier ?',
  ', je te laisse.',
];

void main() {
  group('reste lisible', () {
    for (final mot in [
      'Vesoul', 'Belfort', 'Besançon', 'Pontarlier', 'Morteau', //
      'Saint-Vit', 'Impeccable', 'Validé', 'Affirmatif', 'Entendu', //
      'Convenu', 'Adjugé', 'Formidable', 'Excellent',
    ]) {
      for (final suite in _suites) {
        test('$mot$suite',
            () async => expect(await _masque('$mot$suite'), '$mot$suite'));
      }
    }
  });

  group('reste masqué', () {
    for (final (texte, nom) in [
      // Commune portée comme nom de famille par 5 000 naissances au moins.
      ('Bertrand, tu peux venir ?', 'Bertrand'),
      ('Mme Vesoul, tu peux venir ?', 'Vesoul'),
      ('Vu avec M. Belfort, je te laisse.', 'Belfort'),
      ('Vorlinet, tu peux venir ?', 'Vorlinet'),
      ('25000 Besançon. Vorlinet tu peux signer ?', 'Vorlinet'),
    ]) {
      test(texte,
          () async => expect(await _masque(texte), isNot(contains(nom))));
    }
  });

  test('la liste des communes gardées suit le fichier des noms de l’Insee', () {
    final octets = gzip.decode(
        File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
            .readAsBytesSync());
    final effectifs = {
      for (final l in const LineSplitter().convert(utf8.decode(octets)))
        if (!l.startsWith('#') && l.contains('\t'))
          l.split('\t')[0]: int.parse(l.split('\t')[1]),
    };
    final attendu = {
      for (final liste in communesParDepartement.values)
        for (final c in liste.split('\n'))
          if ((effectifs[c] ?? 0) >= 5000) c,
    };
    expect(communesPortees, attendu);
  });
}
