// Mesure P2-1647 : `Ecluse.redact` (ce que reçoit le LLM), sans `Dossier`
// (`seul`), puis, pour les cas, avec un `Dossier` qui a d'abord lu la
// présentation de la personne (`dossier`). Aucune correction ; textes
// inventés seulement. Usage : voir `mesure_listes_sans_civilite.py`.
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('Usage : dart ... <corpus.jsonl> <sortie.jsonl>');
    exitCode = 64;
    return;
  }
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = d['text'] as String;
    final sortie = <String, Object?>{
      'id': d['id'],
      'seul': (await Ecluse.redact(texte)).maskedText,
    };
    if (d['cas'] as bool) {
      final dossier = Dossier();
      await Ecluse.redact(d['avant'] as String, dossier: dossier);
      sortie['dossier'] = (await Ecluse.redact(
        texte,
        dossier: dossier,
      )).maskedText;
    }
    out.writeln(jsonEncode(sortie));
  }
  await out.close();
}
