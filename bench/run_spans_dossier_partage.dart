// Mesure P2-570 : empans masqués par `Ecluse.redact` quand les trois fragments
// d'un texte à trois établissements, puis le texte entier, passent **dans le
// même** `Dossier(regle: RegleNoms.inclusion)` (état partagé entre documents),
// au lieu d'un dossier neuf par texte (`run_spans.dart`). Aucune correction.
// La sortie ne contient que des positions et des types, jamais le texte : le
// corpus est fabriqué et reste dans le fichier d'entrée.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_spans_dossier_partage.dart <corpus.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

List<List<Object>> _spans(RedactResult r) => [
  for (final e in r.entities) [e.type.name, e.start, e.end],
];

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... run_spans_dossier_partage.dart '
      '<corpus.jsonl> <sortie>',
    );
    exitCode = 64;
    return;
  }
  final corpus = <String, Map<String, dynamic>>{};
  final ordre = <String>[];
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    corpus[d['id'] as String] = d;
    ordre.add(d['id'] as String);
  }
  final out = File(args[1]).openWrite();
  for (final id in ordre) {
    final t = corpus[id]!;
    if (t['serie'] != 'trois') continue;
    final dossier = Dossier(regle: RegleNoms.inclusion);
    final suite = [
      for (final p in t['parts'] as List)
        (p as Map<String, dynamic>)['id'] as String,
      id,
    ];
    for (final cible in suite) {
      final r = await Ecluse.redact(
        corpus[cible]!['text'] as String,
        dossier: dossier,
      );
      out.writeln(jsonEncode({'id': cible, 'partage': _spans(r)}));
    }
    dossier.fermer();
  }
  await out.close();
}
