// Mesure P2-1010 : positions masquées par `Ecluse.redact` et par les réglages
// de la démo, en comptant à part les textes refusés (tableau de noms ambigu)
// au lieu de s'arrêter. Positions seulement, jamais de texte.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_spans_initiales.dart <corpus.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

List<List<Object>> _empans(RedactResult r) => [
  for (final e in r.entities) [e.type.name, e.start, e.end],
];

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... run_spans_initiales.dart <corpus> <sortie>',
    );
    exitCode = 64;
    return;
  }
  final reference = EcluseReference(
    fileAssets(assetsDir: 'packages/ecluse_reference/assets'),
  );
  await reference.preload();
  await reference.rareDiseases.load();
  await reference.firstNameFrequencies.load();
  if (!reference.rareDiseases.isLoaded ||
      !reference.firstNameFrequencies.isLoaded) {
    stderr.writeln('référentiel non chargé : mesure refusée');
    exitCode = 2;
    return;
  }
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = d['text'] as String;
    final sortie = <String, Object?>{'id': d['id']};
    try {
      sortie['defaut'] = _empans(await Ecluse.redact(texte));
    } on TableauAmbiguException {
      sortie['refus_defaut'] = true;
    }
    final dossier = Dossier(regle: RegleNoms.inclusion);
    try {
      sortie['demo'] = _empans(
        await Ecluse.redact(
          texte,
          dossier: dossier,
          riskReference: reference,
          maladiesRares: reference.rareDiseases,
          prenomsInsee: PrenomsInsee(reference.firstNameFrequencies),
        ),
      );
    } on TableauAmbiguException {
      sortie['refus_demo'] = true;
    } finally {
      dossier.fermer();
    }
    out.writeln(jsonEncode(sortie));
  }
  await out.close();
}
