// Mesure P2-988 : empans masqués sous trois réglages, et appartenance de
// chaque nom annoté aux listes de prénoms. La sortie ne contient que des
// positions, des types et des booléens, jamais le texte. Aucune correction.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_spans_reglages.dart <corpus.jsonl> <sortie.jsonl>
//
// `demo` reprend les réglages de `RedactService.process` : `Dossier` à règle
// d'inclusion et référentiel chargé depuis `packages/ecluse_reference/assets`.
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
// Liste écrite à la main, non exportée : lue ici pour classer, pas pour masquer.
import 'package:ecluse_redact/src/heuristics/french_first_names.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

List<List<Object>> _spans(RedactResult r) => [
  for (final e in r.entities) [e.type.name, e.start, e.end],
];

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... run_spans_reglages.dart <corpus> <sortie>',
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
  final integres = PrenomsInsee.integre();
  final mot = RegExp(r'[\p{L}]+(?:-[\p{L}]+)*', unicode: true);
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = d['text'] as String;
    final dossier = Dossier(regle: RegleNoms.inclusion);
    final demo = await Ecluse.redact(
      texte,
      dossier: dossier,
      riskReference: reference,
      maladiesRares: reference.rareDiseases,
      prenomsInsee: PrenomsInsee(reference.firstNameFrequencies),
    );
    dossier.fermer();
    out.writeln(
      jsonEncode({
        'id': d['id'],
        'defaut': _spans(await Ecluse.redact(texte)),
        'sans_insee': _spans(
          await Ecluse.redact(texte, prenomsInsee: PrenomsInsee.desactive),
        ),
        'demo': _spans(demo),
        // Pour le premier mot de chaque nom : [liste INSEE, liste écrite].
        'listes': [
          for (final p in d['personnes'] as List)
            () {
              final empan = p as List<dynamic>;
              final premier = mot
                  .firstMatch(
                    texte.substring(empan[0] as int, empan[1] as int),
                  )!
                  .group(0)!;
              return [
                integres.effectifs.effectif(normName(premier)) >=
                    integres.seuil,
                frenchFirstNames.contains(normName(premier).toLowerCase()),
              ];
            }(),
        ],
      }),
    );
  }
  await out.close();
}
