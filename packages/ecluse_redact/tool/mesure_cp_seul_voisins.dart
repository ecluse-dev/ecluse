// Rend le texte masqué de chaque document d'un corpus JSONL (P2-375).
//
// Usage : dart run tool/mesure_cp_seul_voisins.dart corpus.jsonl sortie.jsonl
//
// Chemin mesuré : `Ecluse.redact` (options par défaut), c'est-à-dire ce que
// reçoit le LLM. Une ligne de sortie par document : `{"id", "masked"}` ; la
// restauration est vérifiée (`restore` rend le texte d'origine), sinon
// `"restore_ok": false`. Le texte d'un document n'est jamais imprimé sur la
// console.
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('usage : mesure_cp_seul_voisins.dart corpus sortie');
    exit(64);
  }
  final sortie = File(args[1]).openWrite();
  var n = 0;
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = doc['text'] as String;
    final r = await Ecluse.redact(texte);
    sortie.writeln(jsonEncode({
      'id': doc['id'],
      'masked': r.maskedText,
      'restore_ok': Ecluse.restore(r.maskedText, r.mapping) == texte,
    }));
    n++;
  }
  await sortie.close();
  stdout.writeln('$n documents mesurés');
}
