// Mesure P2-479 : chemin tableau d'`ecluse_ingest` puis `Ecluse.redact`.
// Pour chaque entrée du manifeste : `ingestFile` (ce que fait le sas devant un
// fichier déposé), puis `Ecluse.redact` sur le texte lu (ce que reçoit le
// LLM). Le chemin « brut » relit le même fichier comme texte UTF-8 sans
// `ingestFile` (c'était le chemin de P2-470). Ne corrige rien. Fichiers
// synthétiques seulement.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_ingest_masque.dart <manifeste.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

Future<String> _masque(String texte) async => (await Ecluse.redact(
  texte,
  dossier: Dossier(regle: RegleNoms.inclusion),
)).maskedText;

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... run_ingest_masque.dart <manifeste> <sortie>',
    );
    exitCode = 64;
    return;
  }
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final e = jsonDecode(ligne) as Map<String, dynamic>;
    final f = File(e['fichier'] as String);
    final octets = f.readAsBytesSync();
    // Word et LibreOffice sont en option (P2-780) : sans ce réglage, la mesure
    // compterait des refus.
    final r = ingestFile(
      octets,
      filename: f.path,
      formats: {...formatsParDefaut, ...formatsBureautiques},
    );
    final Map<String, Object?> res = {'id': e['id']};
    switch (r) {
      case IngestedText(:final text):
        res['ingest'] = await _masque(text);
        res['texte_lu'] = text;
      case IngestRefused(:final code):
        res['refus'] = code ?? 'sans_code';
    }
    final fmt = e['format'] as String;
    if (fmt != 'docx') {
      res['brut'] = await _masque(utf8.decode(octets));
    }
    out.writeln(jsonEncode(res));
  }
  await out.close();
}
