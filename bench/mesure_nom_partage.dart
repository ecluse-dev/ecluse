// Mesure P2-370 : restauration des noms à jeton partagé (limite 5.3).
//
// Chemin mesuré : `Ecluse.redact` puis `Ecluse.restore` appliqué au texte
// masqué tel quel, comme si le LLM renvoyait le texte reçu sans le changer
// (« écho »). Tout écart entre le texte restauré et le texte d'origine est
// donc dû au seul mécanisme jeton -> forme, pas à un LLM. Rien n'est corrigé,
// aucune ligne de `lib/` n'est touchée.
//
// Sortie JSONL, une ligne par document : identifiant, texte masqué, texte
// restauré, nombre d'entités `nom` et leurs bornes. Les textes sont ceux du
// corpus lu (synthétiques) ; rien n'est écrit sur la console.
//
// Usage (depuis la racine du dépôt, après `melos bootstrap`) :
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_nom_partage.dart CORPUS.jsonl SORTIE.jsonl
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('usage : mesure_nom_partage.dart corpus sortie');
    exitCode = 64;
    return;
  }
  final sortie = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final r = await Ecluse.redact(doc['text'] as String);
    final restaure = Ecluse.restore(r.maskedText, r.mapping);
    sortie.writeln(
      jsonEncode({
        'id': doc['id'],
        'masque': r.maskedText,
        'restaure': restaure,
        'noms': [
          for (final e in r.entities)
            if (e.type == EntityType.nom) [e.start, e.end],
        ],
      }),
    );
  }
  await sortie.close();
}
