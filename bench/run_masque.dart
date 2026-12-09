// Mesure P2-478 (et P2-479 côté texte brut) : texte masqué produit par
// `Ecluse.redact` (ce que reçoit le LLM), un texte par ligne du corpus.
// Aucune correction. Le corpus est synthétique ; la sortie reprend le texte
// masqué de textes fabriqués seulement.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_masque.dart <corpus.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('Usage : dart ... run_masque.dart <corpus.jsonl> <sortie>');
    exitCode = 64;
    return;
  }
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final r = await Ecluse.redact(
      d['text'] as String,
      dossier: Dossier(regle: RegleNoms.inclusion),
    );
    out.writeln(jsonEncode({'id': d['id'], 'masque': r.maskedText}));
  }
  await out.close();
}
