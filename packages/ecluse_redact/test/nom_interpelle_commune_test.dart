// P2-1818 : un mot d'approbation interpellé (« Impeccable c'est bon ») n'est pas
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
  'Impeccable',
  'Affirmatif',
  'Entendu',
  'Convenu',
  'Adjugé',
  'Formidable',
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
      for (final n in [
        'Excellent', 'Magnifique', 'Splendide', 'Idem', 'Validé', //
      ]) ...[
        ('$n, tu peux venir ?', n),
        ('Julie, $n, tu peux venir ?', n),
        ('ZORVANEL, $n, tu peux venir ?', n),
        ('Bonjour Mme Zorvanel. $n, tu peux venir ?', n),
        ('$n peux-tu appeler Karim Zorvanel ?', n),
      ],
      ('Infirmière : Lavaur\nLavaur, tu peux venir ?', '\nLavaur'),
    ]) {
      test(texte,
          () async => expect(await _masque(texte), isNot(contains(nom))));
    }
  });

  test('aucun mot ajouté n’est un nom ou un prénom de l’Insee', () {
    String lire(String fichier) => utf8.decode(gzip
        .decode(File('../ecluse_reference/assets/$fichier').readAsBytesSync()));
    String plier(String s) => s
        .toUpperCase()
        .replaceAll(RegExp('[ÉÈÊË]'), 'E')
        .replaceAll(RegExp('[ÀÂ]'), 'A')
        .replaceAll(RegExp('[ÎÏ]'), 'I')
        .replaceAll(RegExp('[ÔÖ]'), 'O')
        .replaceAll(RegExp('[ÛÙÜ]'), 'U')
        .replaceAll('Ç', 'C');
    final attestes = {
      for (final f in ['patronymes_effectifs.tsv.gz', 'first_names.txt.gz'])
        for (final l in const LineSplitter().convert(lire(f)))
          if (!l.startsWith('#')) plier(l.split('\t')[0].trim()),
    };
    final source =
        File('lib/src/heuristics/name_detector.dart').readAsStringSync();
    final debut = source.indexOf('// P2-1818 : approbations');
    final bloc = source.substring(debut, source.indexOf('};', debut));
    final mots = [
      for (final m in RegExp("'([^' ]+)',").allMatches(bloc)) m[1]!,
    ];
    expect(mots, isNotEmpty);
    expect([
      for (final m in mots)
        if (attestes.contains(plier(m))) m,
    ], isEmpty);
  });
}
