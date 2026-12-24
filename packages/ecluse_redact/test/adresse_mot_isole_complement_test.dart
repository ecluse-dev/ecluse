import 'dart:convert';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/src/heuristics/adresse_detector.dart';
import 'package:test/test.dart';

/// P2-1060 : un mot d'usage isolé derrière un complément n'est pas une ville.
/// Données synthétiques.
const _detecteur = AdresseDetector();

String _masque(String texte) {
  final sortie = StringBuffer();
  var i = 0;
  for (final e in resolveOverlaps(_detecteur.detect(texte))) {
    sortie
      ..write(texte.substring(i, e.start))
      ..write('§');
    i = e.end;
  }
  sortie.write(texte.substring(i));
  return sortie.toString();
}

const _bases = [
  '12 rue des Lilas, Porte 3',
  'Adresse : 12 Calle Mayor, Piso 9',
  'Adresse : 4 Quorv Street, Suite 4',
];

void main() {
  test('un mot d\'usage derrière un complément reste lisible', () {
    for (final base in _bases) {
      final avant = _masque(base);
      for (final mot in ['Urgent', 'URGENT', 'Sonner', 'Fermée', 'Lundi']) {
        for (final fin in ['.', '', ' !', ', puis rien.', '\nSuite.']) {
          final texte = '$base, $mot$fin';
          expect(_masque(texte), '$avant, $mot$fin', reason: texte);
        }
      }
    }
  });

  test('un mot inconnu, un patronyme ou une commune restent masqués', () {
    for (final base in _bases) {
      for (final mot in [
        'Zavrillec', // inconnu
        'Cave', 'Gardien', 'Escalier', // patronymes
        'Vesoul', // commune
        'Urgent Zavrillec',
        'Zavrillec Urgent',
        'Urgent-Zavrillec',
      ]) {
        final texte = '$base, $mot.';
        expect(_masque(texte), isNot(contains(mot.split(' ').last)),
            reason: texte);
      }
    }
  });

  test('sans ponctuation derrière, ou devant un pays : inchangé', () {
    expect(_masque('12 rue des Lilas, Porte 3, Urgent 25000'),
        isNot(contains('Urgent')));
    expect(_masque('12 rue des Lilas, Porte 3, Urgent, France'),
        isNot(anyOf(contains('Urgent'), contains('France'))));
  });

  test('un morceau d\'adresse derrière le mot d\'usage : inchangé', () {
    for (final base in [_bases.last]) {
      for (final suite in ['Zavrillec', '25000 Zavrillec', '1011 AB']) {
        final texte = '$base, Livraison, $suite.';
        final sortie = _masque(texte);
        expect(sortie, isNot(contains(suite.split(' ').first)), reason: texte);
      }
    }
  });

  test('aucun mot de la liste n\'est un patronyme, un prénom ni une commune',
      () {
    String norme(String s) => s
        .toUpperCase()
        .replaceAll(RegExp('[ÀÂÄ]'), 'A')
        .replaceAll(RegExp('[ÉÈÊË]'), 'E')
        .replaceAll(RegExp('[ÎÏ]'), 'I')
        .replaceAll(RegExp('[ÔÖ]'), 'O')
        .replaceAll(RegExp('[ÙÛÜ]'), 'U')
        .replaceAll('Ç', 'C');
    Iterable<String> lignes(String fichier) => utf8
        .decode(gzip.decode(
            File('../ecluse_reference/assets/$fichier').readAsBytesSync()))
        .split('\n')
        .where((l) => l.isNotEmpty && !l.startsWith('#'));
    final interdits = <String>{
      for (final l in lignes('patronymes_effectifs.tsv.gz'))
        norme(l.split('\t').first),
      for (final l in lignes('first_names_effectifs.tsv.gz'))
        if (int.parse(l.split('\t')[1]) >= 20) norme(l.split('\t').first),
      for (final l in lignes('geo_communes.csv.gz').skip(1))
        norme(l.trim().split(';').last),
    };
    final source =
        File('lib/src/heuristics/adresse_detector.dart').readAsStringSync();
    final bloc = source.substring(source.indexOf('_motsDUsage = ('));
    final mots = RegExp("'([^']*)'")
        .allMatches(bloc.substring(0, bloc.indexOf(".split(' ')")))
        .map((m) => m.group(1)!)
        .join()
        .split(' ')
        .where((m) => m.isNotEmpty)
        .toList();
    expect(mots.length, greaterThan(200));
    expect(mots.where((m) => interdits.contains(norme(m))), isEmpty);
  });
}
