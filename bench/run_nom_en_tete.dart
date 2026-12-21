// Mesure P2-830 : un nom masqué sous un en-tête « Nom » rattrape-t-il le même
// nom écrit seul plus loin ? Pour chaque entrée du manifeste
// (`generate_corpus_nom_en_tete.py`) : `ingestFile` avec les tableurs activés
// (ce que fait le sas devant un fichier déposé), puis `Ecluse.redact` sur le
// texte lu, sans dossier puis avec `Dossier(regle: RegleNoms.inclusion)` (le
// réglage de la démo). C'est le chemin que reçoit le LLM. Ne corrige rien.
// Fichiers synthétiques seulement.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_nom_en_tete.dart <manifeste.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... run_nom_en_tete.dart <manifeste> <sortie>',
    );
    exitCode = 64;
    return;
  }
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final e = jsonDecode(ligne) as Map<String, dynamic>;
    final f = File(e['fichier'] as String);
    final r = ingestFile(
      f.readAsBytesSync(),
      filename: f.path,
      formats: {...formatsParDefaut, ...formatsTableurs},
    );
    final Map<String, Object?> res = {'id': e['id']};
    switch (r) {
      case IngestedText(:final text):
        res['sans_dossier'] = (await Ecluse.redact(text)).maskedText;
        res['avec_dossier'] = (await Ecluse.redact(
          text,
          dossier: Dossier(regle: RegleNoms.inclusion),
        )).maskedText;
      case IngestRefused(:final code):
        res['refus'] = code ?? 'sans_code';
    }
    out.writeln(jsonEncode(res));
  }
  await out.close();
}
