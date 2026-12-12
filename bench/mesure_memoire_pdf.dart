// ignore_for_file: depend_on_referenced_packages, implementation_imports

// Mesure P2-578 / P2-582 / P2-583 : temps, mémoire de pointe et verdict d'un
// PDF lu par `ingestPdf` (package `ecluse_ingest`, lecture seule : ni
// détection ni masquage, ce n'est pas `Ecluse.redact`), avec le budget de
// lexèmes par défaut de `main` ou un budget levé. Un PDF par processus : la
// mémoire de pointe est celle du processus (`ProcessInfo.maxRss`).
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   mesure_memoire_pdf FICHIER.pdf [PASSES] [defaut|leve]
// Sortie : nom, verdict, ms (minimum des passes), Mo, séparés par des tabulations.
// Le budget levé ne change que `maxTokensPerPage` ; les autres plafonds de
// `PdfGraphicsTextSource` restent ceux de `main`.
import 'dart:io';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';

void main(List<String> args) {
  if (args.isEmpty || args.length > 3) {
    stderr.writeln(
      'usage : mesure_memoire_pdf FICHIER.pdf [PASSES] [defaut|leve]',
    );
    exitCode = 64;
    return;
  }
  final fichier = File(args[0]);
  final passes = args.length > 1 ? int.parse(args[1]) : 1;
  final leve = args.length > 2 && args[2] == 'leve';
  final source = leve
      ? const PdfGraphicsTextSource(maxTokensPerPage: 1 << 40)
      : const PdfGraphicsTextSource();
  final octets = fichier.readAsBytesSync();
  final nom = fichier.uri.pathSegments.last;
  var meilleur = -1;
  var verdict = '';
  for (var k = 0; k < passes; k++) {
    final chrono = Stopwatch()..start();
    final res = ingestPdf(octets, source: source);
    chrono.stop();
    final us = chrono.elapsedMicroseconds;
    if (meilleur < 0 || us < meilleur) meilleur = us;
    verdict = switch (res) {
      IngestedText() => 'lu',
      IngestRefused(:final code) => 'refus:${code ?? 'sans_motif'}',
    };
  }
  final mo = ProcessInfo.maxRss / (1024 * 1024);
  stdout.writeln(
    '$nom\t$verdict\t${(meilleur / 1000).toStringAsFixed(1)}'
    '\t${mo.toStringAsFixed(0)}',
  );
}
