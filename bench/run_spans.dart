// Mesure P2-533 : empans masqués par `Ecluse.redact` (ce que reçoit le LLM),
// sans option puis avec `Dossier(regle: RegleNoms.inclusion)`, un texte par
// ligne du corpus. Aucune correction. La sortie ne contient que des positions
// et des types (jamais le texte) : le corpus est fabriqué et reste dans le
// fichier d'entrée.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_spans.dart <corpus.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

List<List<Object>> _spans(RedactResult r) => [
  for (final e in r.entities) [e.type.name, e.start, e.end],
];

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('Usage : dart ... run_spans.dart <corpus.jsonl> <sortie>');
    exitCode = 64;
    return;
  }
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = d['text'] as String;
    final defaut = await Ecluse.redact(texte);
    final inclusion = await Ecluse.redact(
      texte,
      dossier: Dossier(regle: RegleNoms.inclusion),
    );
    out.writeln(
      jsonEncode({
        'id': d['id'],
        'defaut': _spans(defaut),
        'inclusion': _spans(inclusion),
      }),
    );
  }
  await out.close();
}
