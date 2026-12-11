// Mesure P2-539 : empans masqués par `Ecluse.redact` (ce que reçoit le LLM),
// sans option puis avec `dateDeReference` (option « date + âge », B7),
// un texte par ligne du corpus. Aucune correction. La sortie ne contient que
// des positions et des types, jamais le texte.
//
// La date de référence est fixée au 31/12/2026 (aucune horloge) : un témoin
// « date 12/03/2016 + 10 ans » est donc cohérent, le cas le plus défavorable
// pour le sur-masquage de l'option.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_spans_date_ref.dart <corpus.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

List<List<Object>> _spans(RedactResult r) => [
  for (final e in r.entities) [e.type.name, e.start, e.end],
];

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... run_spans_date_ref.dart <corpus> <sortie>',
    );
    exitCode = 64;
    return;
  }
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = d['text'] as String;
    final defaut = await Ecluse.redact(texte);
    final option = await Ecluse.redact(texte, dateDeReference: (2026, 12, 31));
    out.writeln(
      jsonEncode({
        'id': d['id'],
        'defaut': _spans(defaut),
        'option': _spans(option),
      }),
    );
  }
  await out.close();
}
