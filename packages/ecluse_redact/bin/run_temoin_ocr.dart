import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

/// P2-326 (mesure) : rejoue `Ecluse.redact` sur un corpus JSONL de texte abîmé
/// et écrit, par document : les entités masquées (type et bornes, jamais la
/// valeur), les avertissements de `RedactResult.warnings` (comptes et
/// positions : le code de `lib/` n'y met jamais de valeur, ce script ne fait
/// que les recopier) et, si `Ecluse.redact` refuse, le type de l'exception et
/// son motif. C'est le chemin du produit (`Ecluse.redact`), pas le moteur
/// seul. Rien n'est corrigé.
///
/// Usage (depuis `packages/ecluse_redact`) :
///   `dart run bin/run_temoin_ocr.dart corpus.jsonl sortie.jsonl`
Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('usage : run_temoin_ocr.dart corpus sortie');
    exitCode = 64;
    return;
  }
  final sortie = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final Map<String, Object?> res;
    try {
      final r = await Ecluse.redact(doc['text'] as String);
      res = {
        'entities': [
          for (final e in r.entities)
            {'type': e.type.name, 'start': e.start, 'end': e.end},
        ],
        'warnings': r.warnings,
      };
    } on TableauAmbiguException catch (e) {
      sortie.writeln(jsonEncode({
        'id': doc['id'],
        'refus': 'TableauAmbiguException',
        'motif': e.motif,
        'ligne': e.ligne,
      }));
      continue;
    } on Object catch (e) {
      // Autre exception : on n'écrit que son type, jamais son message.
      sortie.writeln(jsonEncode({
        'id': doc['id'],
        'refus': e.runtimeType.toString(),
      }));
      continue;
    }
    sortie.writeln(jsonEncode({'id': doc['id'], ...res}));
  }
  await sortie.close();
}
