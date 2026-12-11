// Mesure P2-547 : coût de lecture d'UN PDF par `ingestFile`, pour comparer
// deux révisions de `ecluse_ingest` (critère de la décision 100).
//
// Un PDF par processus : la mémoire maximale (`ProcessInfo.maxRss`) est
// celle de ce seul document. La durée est le minimum de N passes en série
// (le premier passage paie le chargement du code compilé).
//
// Sortie : une ligne TSV `nom<TAB>verdict<TAB>ms<TAB>Mo`, où le verdict est
// `lu` ou `refus:<code>`. Jamais de texte extrait ni de motif rédigé : seuls
// le code du refus et des nombres sortent.
//
// Usage (depuis la racine d'un arbre amorcé par `melos bootstrap`) :
//   dart compile exe --packages=.dart_tool/package_config.json \
//     bench/mesure_cout_pdf.dart -o mesure
//   ./mesure FICHIER.pdf [PASSES]
// ignore_for_file: depend_on_referenced_packages

import 'dart:io';

import 'package:ecluse_ingest/ecluse_ingest.dart';

void main(List<String> args) {
  if (args.isEmpty || args.length > 2) {
    stderr.writeln('usage : mesure_cout_pdf FICHIER.pdf [PASSES]');
    exitCode = 64;
    return;
  }
  final fichier = File(args[0]);
  final passes = args.length > 1 ? int.parse(args[1]) : 3;
  final octets = fichier.readAsBytesSync();
  final nom = fichier.uri.pathSegments.last;
  var meilleur = -1;
  var verdict = '';
  for (var k = 0; k < passes; k++) {
    final chrono = Stopwatch()..start();
    final res = ingestFile(octets, filename: nom);
    chrono.stop();
    final us = chrono.elapsedMicroseconds;
    if (meilleur < 0 || us < meilleur) meilleur = us;
    verdict = switch (res) {
      IngestedText() => 'lu',
      IngestRefused(:final code) => 'refus:$code',
    };
  }
  final mo = ProcessInfo.maxRss / (1024 * 1024);
  stdout.writeln(
    '$nom\t$verdict\t${(meilleur / 1000).toStringAsFixed(1)}'
    '\t${mo.toStringAsFixed(0)}',
  );
}
