// Mesure P2-388 : texte extrait des PDF par `ingestFile`, pour comparer deux
// versions des bibliothèques `pdf_*` (celle de `main` et celle de #633).
//
// Chemin mesuré : `ingestFile` de `ecluse_ingest` (celui d'Écluse avant toute
// détection). Rien n'est corrigé, aucune ligne de `lib/` n'est touchée.
//
// Sortie : un fichier par PDF dans le dossier de sortie, nommé `<pdf>.txt`
// (texte extrait en UTF-8, octet pour octet) ou `<pdf>.refus` (code et motif
// du refus), et `<pdf>.avertissements` (un par ligne). Les PDF sont les jeux
// synthétiques de `bench/pdf` ; la console n'affiche que des comptes.
//
// Usage (depuis la racine d'un arbre amorcé par `melos bootstrap`) :
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_extraction_pdf.dart DOSSIER_PDF [DOSSIER_PDF...] -- SORTIE
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_ingest/ecluse_ingest.dart';

void main(List<String> args) {
  final coupe = args.indexOf('--');
  if (coupe < 1 || coupe != args.length - 2) {
    stderr.writeln('usage : mesure_extraction_pdf.dart DOSSIER... -- SORTIE');
    exitCode = 64;
    return;
  }
  final sortie = Directory(args.last)..createSync(recursive: true);
  var acceptes = 0, refuses = 0, exceptions = 0;
  for (final d in args.sublist(0, coupe)) {
    final fichiers =
        Directory(d)
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.pdf'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final f in fichiers) {
      final nom = f.uri.pathSegments.last;
      final IngestResult res;
      try {
        res = ingestFile(f.readAsBytesSync(), filename: nom);
      } catch (e) {
        // Une exception de plus que `ingestFile` ne devrait pas laisser passer :
        // notée par son seul type (jamais son message, qui peut citer du texte).
        exceptions++;
        File(
          '${sortie.path}/$nom.exception',
        ).writeAsStringSync('${e.runtimeType}\n');
        continue;
      }
      switch (res) {
        case IngestedText(:final text, :final warnings):
          acceptes++;
          File('${sortie.path}/$nom.txt').writeAsBytesSync(utf8.encode(text));
          File(
            '${sortie.path}/$nom.avertissements',
          ).writeAsStringSync(warnings.map((w) => '$w\n').join());
        case IngestRefused(:final code, :final reason):
          refuses++;
          File(
            '${sortie.path}/$nom.refus',
          ).writeAsStringSync('code=$code\nmotif=$reason\n');
      }
    }
  }
  stdout.writeln(
    'extraction PDF : $acceptes acceptés, $refuses refusés, '
    '$exceptions exceptions',
  );
}
