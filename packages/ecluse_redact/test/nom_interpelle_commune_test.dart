// P2-1818 : un mot d'approbation interpellé (« Validé c'est bon ») n'est pas
// un nom. Une commune interpellée reste masquée : elle est aussi un nom de
// famille, et rien dans la phrase ne les distingue. Noms inventés.
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

const _suites = [
  ', tu peux venir ?',
  " c'est bon.",
  ', peux-tu vérifier ?',
  ', je te laisse.',
];

const _approbations = [
  'Impeccable', 'Validé', 'Affirmatif', 'Entendu', //
  'Convenu', 'Adjugé', 'Formidable', 'Excellent',
];

void main() {
  group('reste lisible', () {
    for (final mot in _approbations) {
      for (final suite in _suites) {
        test('$mot$suite',
            () async => expect(await _masque('$mot$suite'), '$mot$suite'));
      }
    }
  });

  // Cas de la sonde de #2510 : noms de famille qui sont aussi une commune ou
  // un mot d'approbation.
  group('reste masqué', () {
    for (final (texte, nom) in [
      for (final n in [
        'Bessières', 'Montaigu', 'Thouars', 'Marsan', 'Lavaur', 'Brassac', //
        'Vesoul', 'Belfort',
      ])
        ('$n, tu peux venir ?', n),
      for (final n in [
        'Pareil', 'Bingo', 'Extra', 'Chouette', 'Merveilleux', 'Banco', //
      ])
        ('Julie, $n, tu peux venir ?', n),
      ('Infirmière : Lavaur\nLavaur, tu peux venir ?', '\nLavaur'),
    ]) {
      test(texte,
          () async => expect(await _masque(texte), isNot(contains(nom))));
    }
  });

  test('aucun mot d’approbation ajouté n’est un nom de famille de l’Insee', () {
    final octets = gzip.decode(
        File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
            .readAsBytesSync());
    final noms = {
      for (final l in const LineSplitter().convert(utf8.decode(octets)))
        if (!l.startsWith('#')) l.split('\t')[0],
    };
    final source =
        File('lib/src/heuristics/name_detector.dart').readAsStringSync();
    final debut = source.indexOf('// P2-1818 : approbations');
    final bloc = source.substring(debut, source.indexOf('};', debut));
    final mots = [
      for (final m in RegExp("'([^' ]+)',").allMatches(bloc)) m[1]!,
    ];
    expect(mots, isNotEmpty);
    // Le fichier est sans accents ; « Validé » accentué n'est pas l'écriture
    // du patronyme « Valide », qui reste masqué.
    expect([
      for (final m in mots)
        if (!m.contains(RegExp('[éè]')) && noms.contains(m.toUpperCase())) m,
    ], isEmpty);
  });
}
