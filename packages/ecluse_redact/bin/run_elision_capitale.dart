import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/casse.dart';

/// P2-332 (mesure) : rejoue `Ecluse.redact` sur le corpus « élision devant une
/// capitale » (`bench/generate_corpus_elision_capitale.py`) et écrit, par
/// document : la casse rendue par `casseDuTexte` (elle ne dépend que du texte),
/// les entités masquées (type et bornes, jamais la valeur) et les
/// avertissements de `RedactResult.warnings`, recopiés tels quels. C'est le
/// chemin du produit (`Ecluse.redact`), pas le moteur seul. Rien n'est corrigé.
///
/// Usage (depuis `packages/ecluse_redact`) :
///   `dart run bin/run_elision_capitale.dart corpus.jsonl sortie.jsonl`
Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('usage : run_elision_capitale.dart corpus sortie');
    exitCode = 64;
    return;
  }
  final sortie = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = doc['text'] as String;
    try {
      final r = await Ecluse.redact(texte);
      sortie.writeln(jsonEncode({
        'id': doc['id'],
        'casse': casseDuTexte(texte).name,
        'entities': [
          for (final e in r.entities)
            {'type': e.type.name, 'start': e.start, 'end': e.end},
        ],
        'warnings': r.warnings,
      }));
    } on Object catch (e) {
      // On n'écrit que le type de l'exception, jamais son message.
      sortie.writeln(jsonEncode({
        'id': doc['id'],
        'refus': e.runtimeType.toString(),
      }));
    }
  }
  await sortie.close();
}
