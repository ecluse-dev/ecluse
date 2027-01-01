// P2-1534 : « Mme David marche » — le verbe masqué avec le nom. Mesure seule.
//   dart --packages=.dart_tool/package_config.json \
//       bench/mesure_verbe_avec_le_nom.dart
// Chemin mesuré : `Ecluse.redact`. Graine 1534. Données inventées.
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';

const verbes = [
  'marche', 'mange', 'dort', 'tombe', 'refuse', 'boit', 'chute', 'crie', //
  'pleure', 'tousse', 'vomit', 'saigne', 'urine', 'déambule', 'somnole', //
  'refait', 'reste', 'sort', 'rentre', 'participe', 'demande', 'appelle', //
  'frappe', 'souffre', 'respire', 'avale', 'parle', 'reconnaît', 'accepte', //
  'proteste',
];

/// Patronymes de la seconde ligne, par famille.
const familles = {
  'patronyme aussi prénom': ['David', 'Martin', 'Thomas', 'Robert', 'Simon'],
  'patronyme courant': ['Moreau', 'Lefevre', 'Girard', 'Mercier', 'Fontaine'],
  'patronyme inventé': ['Zorvanec', 'Quilmarrec', 'Brenholec', 'Kervadoc'],
};

/// Avale : un jeton couvre le verbe, il n'est plus dans le texte rendu.
Future<List<bool>> avales(List<(String, String)> lignes) async {
  final texte = lignes.map((l) => l.$1).join('\n');
  final r = await Ecluse.redact(texte);
  if (Ecluse.restore(r.maskedText, r.mapping) != texte) {
    throw StateError('restauration fausse');
  }
  final rendues = r.maskedText.split('\n');
  return [
    for (var i = 0; i < lignes.length; i++) !rendues[i].contains(lignes[i].$2),
  ];
}

Future<void> main() async {
  const suite = 'avec le déambulateur.';
  stdout.writeln('## 100 paires, 30 verbes, graine 1534');
  for (final f in familles.entries) {
    for (final civ in const ['Mme', 'M.']) {
      final rng = Random(1534);
      var l1 = 0, l2 = 0, seule = 0, autreVerbe = 0;
      for (var i = 0; i < 100; i++) {
        final v = verbes[i % verbes.length];
        final w = verbes[(i + 7) % verbes.length];
        final a = 'Pralinser', b = f.value[rng.nextInt(f.value.length)];
        final x = ('M. $a $v $suite', v), y = ('$civ $b $v $suite', v);
        final p = await avales([x, y]);
        if (p[0]) l1++;
        if (p[1]) l2++;
        if ((await avales([y]))[0]) seule++;
        if ((await avales([('M. $a $w $suite', w), y]))[0]) autreVerbe++;
      }
      stdout.writeln(
        '${f.key}, « $civ » : ligne 1 $l1 ; ligne 2 $l2 ; '
        'ligne 2 seule $seule ; ligne 1 à autre verbe $autreVerbe / 100',
      );
    }
  }

  stdout.writeln('## Par verbe : « M. Pralinser V… / Mme David V… »');
  final oui = <String>[], non = <String>[];
  for (final v in verbes) {
    final p = await avales([
      ('M. Pralinser $v $suite', v),
      ('Mme David $v $suite', v),
    ]);
    (p[0] ? oui : non).add(v);
  }
  stdout.writeln('avalés (${oui.length}) : ${oui.join(', ')}');
  stdout.writeln('lisibles (${non.length}) : ${non.join(', ')}');

  // Le verbe est-il un patronyme de l'Insee ?
  final insee = {
    for (final l in const LineSplitter().convert(
      utf8.decode(
        gzip.decode(
          File(
            'packages/ecluse_reference/assets/patronymes_effectifs.tsv.gz',
          ).readAsBytesSync(),
        ),
      ),
    ))
      l.split('\t').first.toUpperCase(),
  };
  String cle(String v) =>
      v.toUpperCase().replaceAll(RegExp('[ÉÈÊ]'), 'E').replaceAll('Î', 'I');
  for (final g in {'avalés': oui, 'lisibles': non}.entries) {
    final n = g.value.where((v) => insee.contains(cle(v))).length;
    stdout.writeln(
      '${g.key} qui sont des patronymes de l’Insee : $n / '
      '${g.value.length}',
    );
  }

  stdout.writeln('## Une condition changée à la fois (verbe « marche »)');
  const v = 'marche';
  final base1 = 'M. Pralinser $v $suite', base2 = 'Mme David $v $suite';
  final cas = <String, List<String>>{
    'référence': [base1, base2],
    'ordre inversé': [base2, base1],
    'sans la ligne 1': [base2],
    'deux fois la ligne 2': [base2, base2],
    'ligne 1 sans civilité': ['Pralinser $v $suite', base2],
    'ligne 1 sans le nom': ['Il $v $suite', base2],
    'ligne 1 : le verbe seul': ['La $v reste possible.', base2],
    'ligne 2 sans civilité': [base1, 'David $v $suite'],
    'ligne 2 avec « Dr »': [base1, 'Dr David $v $suite'],
    'ligne vide entre les deux': [base1, '', base2],
    'même ligne': ['$base1 $base2'],
    'suite différente': ['M. Pralinser $v seul.', base2],
    'sans suite': ['M. Pralinser $v.', 'Mme David $v.'],
    'verbe à majuscule': [base1, 'Mme David Marche $suite'],
  };
  for (final c in cas.entries) {
    final texte = c.value.join('\n');
    final r = await Ecluse.redact(texte);
    final avant = RegExp(v, caseSensitive: false).allMatches(texte).length;
    final apres = RegExp(
      v,
      caseSensitive: false,
    ).allMatches(r.maskedText).length;
    stdout.writeln(
      '${c.key} : ${avant - apres} « $v » avalé(s) sur $avant — '
      '${r.maskedText.replaceAll('\n', ' ⏎ ')}',
    );
  }
}
