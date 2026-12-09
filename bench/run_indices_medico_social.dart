// Mesure P2-476 (et P2-477) : ce que le rapport de risque signale comme
// indices médico-sociaux (P2-471). Chemin mesuré : `Ecluse.redact` avec
// `riskReference` (le texte masqué est ce que reçoit le LLM ; le rapport est
// calculé sur lui). Ne corrige rien.
//
// Usage (depuis la racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_indices_medico_social.dart <corpus.jsonl> <sortie.jsonl>
//
// Le corpus est synthétique. La sortie contient, pour chaque texte, le texte
// masqué et les indices (type, extrait du texte masqué) : l'extrait n'est
// écrit que pour des textes fabriqués, jamais pour un document réel.
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... run_indices_medico_social.dart '
      '<corpus.jsonl> <sortie.jsonl>',
    );
    exitCode = 64;
    return;
  }
  final ref = EcluseReference(
    fileAssets(assetsDir: 'packages/ecluse_reference/assets'),
  );
  await ref.preload();
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final r = await Ecluse.redact(
      d['text'] as String,
      dossier: Dossier(regle: RegleNoms.inclusion),
      riskReference: ref,
    );
    final masque = r.maskedText;
    final ev = r.risque!.evaluation;
    out.writeln(
      jsonEncode({
        'id': d['id'],
        'masque': masque,
        'statut': ev.statut.name,
        'indices': [
          for (final i in ev.indicesNonChiffres)
            {'type': i.type.name, 'extrait': masque.substring(i.start, i.end)},
        ],
      }),
    );
  }
  await out.close();
}
