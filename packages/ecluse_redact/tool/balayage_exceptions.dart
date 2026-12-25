// Balayage aléatoire d'exceptions de `Ecluse.redact` (P2-372).
//
// Usage : dart run tool/balayage_exceptions.dart [--n 20000] [--graine 42]
//
// Génère des textes SYNTHÉTIQUES de chiffres, d'espaces, de points, de sauts
// de ligne et de mots courts (types de voie, civilités, abréviations), les
// passe à `Ecluse.redact` et compte toute exception levée (règle 4 : un
// texte illisible est refusé avec un motif, jamais par un échec non motivé).
// Pour chaque exception distincte (type + première ligne de pile de lib/),
// imprime le premier texte qui la provoque, en notation échappée : ce sont
// des textes tirés au hasard par l'outil, jamais un document. Code de sortie
// 1 s'il y a au moins une exception.
import 'dart:io';
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';

const _jetons = <String>[
  '0',
  '1',
  '2',
  '3',
  '5',
  '8',
  '9',
  '50960',
  '70000',
  '80120',
  '75008',
  '829',
  '508',
  '521',
  '899',
  '12',
  '4',
  ' ',
  ' ',
  ' ',
  '  ',
  '\n',
  '\n',
  '\r\n',
  '.',
  ',',
  '-',
  '/',
  'Ch.',
  'Ch',
  'rue',
  'Rue',
  'RUE',
  'av.',
  'bd',
  'chemin',
  'CHEMIN',
  'place',
  'impasse',
  'cedex',
  'CEDEX',
  'M.',
  'Mme',
  'Dr',
  'né',
  'le',
  'de',
  'du',
  "d'",
  'la',
  'LE',
  'St',
  'Ste',
  'bis',
  'ter',
  'B',
  'A',
  'noté',
  'Vesoul',
  'VESOUL',
  'Dupont',
  'DUPONT',
  'Jean',
  'BP',
  'CS',
  'N°',
  'n°',
  'tél',
  '06',
  '01',
];

String _texte(Random r) {
  final n = 1 + r.nextInt(14);
  final b = StringBuffer();
  for (var i = 0; i < n; i++) {
    b.write(_jetons[r.nextInt(_jetons.length)]);
    if (r.nextInt(3) != 0) b.write(' ');
  }
  return b.toString();
}

String _echappe(String s) =>
    s.replaceAll('\\', '\\\\').replaceAll('\n', '\\n').replaceAll('\r', '\\r');

Future<void> main(List<String> args) async {
  var n = 20000;
  var graine = 42;
  for (var i = 0; i + 1 < args.length; i += 2) {
    if (args[i] == '--n') n = int.parse(args[i + 1]);
    if (args[i] == '--graine') graine = int.parse(args[i + 1]);
  }
  final r = Random(graine);
  final vus = <String, String>{};
  var total = 0;
  for (var i = 0; i < n; i++) {
    final t = _texte(r);
    try {
      await Ecluse.redact(t);
    } catch (e, pile) {
      total++;
      final ligne = pile
          .toString()
          .split('\n')
          .firstWhere((l) => l.contains('ecluse_'), orElse: () => '?');
      vus.putIfAbsent('${e.runtimeType} ${ligne.trim()}', () => _echappe(t));
    }
  }
  stdout.writeln('textes : $n, graine : $graine, exceptions : $total, '
      'distinctes : ${vus.length}');
  vus.forEach((k, v) => stdout.writeln('- $k\n    texte : $v'));
  exit(vus.isEmpty ? 0 : 1);
}
