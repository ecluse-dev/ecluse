// Mesure P2-631 : comme `run_masque.dart` (même chemin, `Ecluse.redact` avec
// `Dossier(regle: RegleNoms.inclusion)`), mais la sortie ajoute la table
// jeton -> texte d'origine, pour voir ce que chaque jeton a couvert (et donc
// si un mot voisin a été avalé). Aucune correction ; corpus synthétique
// seulement : la table de correspondance n'est écrite que pour des textes
// fabriqués, jamais pour un document réel.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_masque_mapping.dart <corpus.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... run_masque_mapping.dart <corpus> <sortie>',
    );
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
    out.writeln(
      jsonEncode({
        'id': d['id'],
        'masque': r.maskedText,
        'mapping': {for (final (j, v) in r.mapping.entrees) j: v},
      }),
    );
  }
  await out.close();
}
