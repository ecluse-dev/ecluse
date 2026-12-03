import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

/// Coût du lexique de formes verbales dans le chemin par défaut (P2-349,
/// mesure ; rien n'est changé dans `lib/`).
///
/// Mesure : taille du fichier, temps de chargement, mémoire résidente et temps
/// de `Ecluse.redact` par document, sans puis avec le lexique, sur un corpus
/// JSONL (champ `text`). Chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM).
/// Le lexique est lu ici comme `run_redact_bench.dart` le lit, sans importer
/// `ecluse_lexique` (LGPL-LR). Sortie : des nombres seulement, jamais un texte.
///
/// Usage, depuis `packages/ecluse_redact` :
///   dart run bin/mesure_cout_lexique.dart LEXIQUE.txt.gz CORPUS.jsonl [N] [REPETITIONS]
Future<void> main(List<String> argv) async {
  if (argv.length < 2) {
    stderr.writeln(
        'usage : mesure_cout_lexique LEXIQUE CORPUS [N] [REPETITIONS]');
    exitCode = 64;
    return;
  }
  final chemin = argv[0];
  final n = argv.length > 2 ? int.parse(argv[2]) : 200;
  final repetitions = argv.length > 3 ? int.parse(argv[3]) : 3;

  final brut = File(chemin).readAsBytesSync();
  final octets = chemin.endsWith('.gz') ? gzip.decode(brut) : brut;
  print(
      'fichier : ${brut.length} octets compressés, ${octets.length} décompressés');

  // Chargement : lecture disque + gunzip + découpe + ensemble.
  Set<String> charge() {
    final b = File(chemin).readAsBytesSync();
    final o = chemin.endsWith('.gz') ? gzip.decode(b) : b;
    return {
      for (final l in const LineSplitter().convert(utf8.decode(o)))
        if (l.trim().isNotEmpty && !l.startsWith('#')) l.trim()
    };
  }

  final rssAvant = ProcessInfo.currentRss;
  final sw = Stopwatch()..start();
  var formes = charge();
  sw.stop();
  final rssApres = ProcessInfo.currentRss;
  print('chargement 1 : ${sw.elapsedMilliseconds} ms, ${formes.length} formes, '
      'RSS +${((rssApres - rssAvant) / 1048576).toStringAsFixed(1)} Mo');
  for (var i = 2; i <= repetitions; i++) {
    final s = Stopwatch()..start();
    formes = charge();
    s.stop();
    print('chargement $i : ${s.elapsedMilliseconds} ms');
  }

  final textes = <String>[];
  for (final l in File(argv[1]).readAsLinesSync()) {
    if (l.trim().isEmpty) continue;
    textes.add((jsonDecode(l) as Map<String, dynamic>)['text'] as String);
    if (textes.length >= n) break;
  }
  final caracteres = textes.fold<int>(0, (a, t) => a + t.length);
  print('corpus : ${textes.length} documents, $caracteres caractères');

  // Passes alternées (sans, avec, sans, avec…) : l'ordre ne favorise aucun des
  // deux (l'échauffement du JIT profiterait à la seconde série). Échauffement
  // de 5 passes alternées, non comptées.
  final temps = {false: <double>[], true: <double>[]};
  for (var r = 1; r <= repetitions + 5; r++) {
    for (final avec in [false, true]) {
      final s = Stopwatch()..start();
      for (final t in textes) {
        if (avec) {
          await Ecluse.redact(t, formesVerbales: formes);
        } else {
          await Ecluse.redact(t);
        }
      }
      s.stop();
      if (r > 5) temps[avec]!.add(s.elapsedMicroseconds / 1000 / textes.length);
    }
  }
  for (final avec in [false, true]) {
    final t = [...temps[avec]!]..sort();
    print('${avec ? "avec" : "sans"} lexique : médiane '
        '${t[t.length ~/ 2].toStringAsFixed(2)} ms par document '
        '(min ${t.first.toStringAsFixed(2)}, max ${t.last.toStringAsFixed(2)}, '
        '${t.length} passes)');
  }
  print(
      'RSS final : ${(ProcessInfo.currentRss / 1048576).toStringAsFixed(0)} Mo');
}
