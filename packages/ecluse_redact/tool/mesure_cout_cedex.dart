// Mesure du coût de « 70000 VESOUL CEDEX 9 » répété (P2-364).
//
// Usage : dart run tool/mesure_cout_cedex.dart [--max 40000] [--motif TEXTE]
//                                              [--detecteurs]
//
// Pour chaque taille (nombre de lignes, doublée de 1 250 à --max), imprime la
// médiane de 3 essais (après un passage de chauffe sur une petite taille) :
//
// - `redact` : `Ecluse.redact` de bout en bout (ce que reçoit le LLM) ;
// - `adresse, lignes` : le détecteur d'adresse seul sur le texte tel quel
//   (une ligne par motif) ;
// - `adresse, une ligne` : le même détecteur sur le même texte dont les fins
//   de ligne sont remplacées par des espaces. C'est ce que lit le détecteur
//   dans `Ecluse.redact` : la vue de détection recolle « 9\n70000 » en une
//   seule ligne (`_vueDeDetection`) ;
// - avec `--detecteurs`, chaque autre détecteur par défaut, sur les lignes.
//
// Pour chaque taille après la première : le rapport de temps avec la taille
// précédente et l'exposant estimé log2(rapport) (1 si linéaire, 2 si
// quadratique). Le texte mesuré est le motif répété : aucune valeur de
// document n'est lue ni imprimée.
import 'dart:io';
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

Future<int> _mediane(Future<void> Function() f) async {
  final t = <int>[];
  for (var i = 0; i < 3; i++) {
    final sw = Stopwatch()..start();
    await f();
    t.add(sw.elapsedMicroseconds);
  }
  t.sort();
  return t[1];
}

Future<void> main(List<String> args) async {
  var max = 40000;
  var motif = '70000 VESOUL CEDEX 9';
  var detecteurs = false;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--max') max = int.parse(args[++i]);
    if (args[i] == '--motif') motif = args[++i];
    if (args[i] == '--detecteurs') detecteurs = true;
  }
  final tailles = [for (var n = 1250; n <= max; n *= 2) n];
  final adresse =
      Ecluse.defaultDetectors.firstWhere((d) => d.name == 'adresse');
  final autres = detecteurs
      ? [
          for (final d in Ecluse.defaultDetectors)
            if (d != adresse) d
        ]
      : <Detector>[];
  final lignes = <String, List<int>>{
    'redact': [],
    'adresse, lignes': [],
    'adresse, une ligne': [],
    for (final d in autres) '${d.name}, lignes': [],
  };
  // Chauffe : compilation des motifs, hors mesure.
  final chauffe = List.filled(300, motif).join('\n');
  await Ecluse.redact(chauffe);
  for (final n in tailles) {
    final nl = List.filled(n, motif).join('\n');
    final sp = List.filled(n, motif).join(' ');
    lignes['redact']!.add(await _mediane(() async {
      await Ecluse.redact(nl);
    }));
    final vNl = NormalizedText.identity(nl);
    final vSp = NormalizedText.identity(sp);
    lignes['adresse, lignes']!.add(await _mediane(() async {
      await adresse.detect(vNl);
    }));
    lignes['adresse, une ligne']!.add(await _mediane(() async {
      await adresse.detect(vSp);
    }));
    for (final d in autres) {
      lignes['${d.name}, lignes']!.add(await _mediane(() async {
        await d.detect(vNl);
      }));
    }
  }
  stdout.writeln('motif répété : ${motif.length} caractères ; '
      'tailles en lignes : ${tailles.join(', ')}');
  stdout.writeln('temps en ms, (rapport avec la taille précédente, exposant)');
  for (final MapEntry(key: nom, value: t) in lignes.entries) {
    final sortie = StringBuffer(nom.padRight(24));
    for (var i = 0; i < t.length; i++) {
      sortie.write((t[i] / 1000).toStringAsFixed(0).padLeft(8));
      if (i > 0 && t[i - 1] > 0) {
        final r = t[i] / t[i - 1];
        // Sous 20 ms le rapport est du bruit.
        sortie.write(t[i] < 20000
            ? '  (-)'
            : ' (x${r.toStringAsFixed(1)}, ${(log(r) / ln2).toStringAsFixed(2)})');
      }
    }
    stdout.writeln(sortie);
  }
}
