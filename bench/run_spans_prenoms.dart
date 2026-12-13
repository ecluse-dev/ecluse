// Mesure P2-595 : empans masqués par `Ecluse.redact` (ce que reçoit le LLM),
// option désactivée (`defaut`, `PrenomsInsee.desactive` depuis P2-615), puis avec l'option `prenomsInsee` au seuil par
// défaut (`prenoms_insee`). Un texte par ligne du corpus. Aucune correction.
// La sortie ne contient que des positions et des types, jamais le texte.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_spans_prenoms.dart <corpus.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

List<List<Object>> _spans(RedactResult r) => [
  for (final e in r.entities) [e.type.name, e.start, e.end],
];

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('Usage : dart ... run_spans_prenoms.dart <corpus> <sortie>');
    exitCode = 64;
    return;
  }
  final effectifs = EcluseReference(
    fileAssets(assetsDir: 'packages/ecluse_reference/assets'),
  ).firstNameFrequencies;
  await effectifs.load();
  final option = PrenomsInsee(effectifs);
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = d['text'] as String;
    // Depuis P2-615 l'option est active par défaut : « sans option » est
    // désormais la désactivation explicite.
    final defaut = await Ecluse.redact(
      texte,
      prenomsInsee: PrenomsInsee.desactive,
    );
    final insee = await Ecluse.redact(texte, prenomsInsee: option);
    out.writeln(
      jsonEncode({
        'id': d['id'],
        'defaut': _spans(defaut),
        'prenoms_insee': _spans(insee),
      }),
    );
  }
  await out.close();
}
