// Mesure P2-470 : dates plausibles sans indice de naissance.
//
// Chemin mesuré : `Ecluse.redact` (le texte masqué est ce que reçoit le LLM).
// Mesure seulement : rien n'est corrigé, aucune ligne de `lib/` n'est touchée.
//
// Sortie JSONL, une ligne par document : identifiant, texte masqué. Les
// textes sont ceux du corpus lu (synthétiques) ; rien n'est écrit sur la
// console.
//
// Usage (depuis la racine du dépôt, après `melos bootstrap`) :
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_dates_sans_naissance.dart CORPUS.jsonl SORTIE.jsonl
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('usage : mesure_dates_sans_naissance.dart corpus sortie');
    exitCode = 64;
    return;
  }
  final sortie = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final r = await Ecluse.redact(doc['text'] as String);
    sortie.writeln(jsonEncode({'id': doc['id'], 'masque': r.maskedText}));
  }
  await sortie.close();
}
