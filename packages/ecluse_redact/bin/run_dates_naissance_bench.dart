import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

/// Mesure P2-445 : date de naissance relâchée sur demande
/// (`proposerGeneralisationsDates` puis `appliquerGeneralisationsDates`).
/// Mesure seulement. Chemin mesuré : `Ecluse.redact` (avec référence de
/// risque) puis la fonction d'application ; c'est le texte qui part au LLM.
///
/// Corpus : un `.jsonl` avec `text` et `entities` (types, positions) comme les
/// corpus `bench/flou/`. Pour chaque palier : part des dates lisibles, refus
/// par motif, **dates restées exactes** dans le texte appliqué (la valeur
/// annotée est encore dans le texte, attendu 0), jetons restés (refus), et F
/// avant/après (rapport de risque recalculé sur le texte appliqué).
///
/// Option `--ajoute-date` : ajoute à la fin de chaque document une ligne
/// « Née le JJ/MM/AAAA. » **synthétique et déterministe** (fonction de l'indice
/// du document, aucune graine ni horloge). Les corpus de quasi-identifiants
/// n'ont aucune date de naissance : sans elle, F ne peut pas être comparé
/// avant/après.
///
/// Usage (depuis `packages/ecluse_redact`) :
///   dart run bin/run_dates_naissance_bench.dart `<corpus.jsonl>` [AAAA-MM-JJ] [--ajoute-date]
/// La date de référence est un argument (défaut : 2026-12-08).
Future<void> main(List<String> argv) async {
  var args = argv;
  final ajoute = args.contains('--ajoute-date');
  args = [
    for (final a in args)
      if (a != '--ajoute-date') a
  ];
  if (args.isEmpty || args.length > 2) {
    stderr.writeln('Usage : dart run bin/run_dates_naissance_bench.dart '
        '<corpus.jsonl> [AAAA-MM-JJ]');
    exitCode = 64;
    return;
  }
  final p = (args.length == 2 ? args[1] : '2026-12-08')
      .split('-')
      .map(int.parse)
      .toList();
  final reference = (p[0], p[1], p[2]);
  final ref =
      EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
  await ref.preload();

  final annotees0 = <String>[];
  var documents = 0;
  var avecDate = 0;
  var dates = 0;
  var lisibles = 0;
  final refus = <String, int>{};
  final exactes = {for (final x in PalierDate.values) x: 0};
  final jetonsRestes = {for (final x in PalierDate.values) x: 0};
  final fMoins = {for (final x in PalierDate.values) x: 0};
  final fPlus = {for (final x in PalierDate.values) x: 0};
  final fEgal = {for (final x in PalierDate.values) x: 0};
  final erreurs = {for (final x in PalierDate.values) x: 0};
  var baseFinie = 0;
  final statutsAvant = <String, int>{};
  final statutsApres = {for (final x in PalierDate.values) x: <String, int>{}};

  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    var texte = doc['text'] as String;
    final annoteesTexte = texte;
    documents++;
    if (ajoute) {
      final i = documents;
      final a = 1930 + (i * 7) % 70;
      final m = 1 + i % 12;
      final j = 1 + (i * 5) % 28;
      String d2(int n) => n.toString().padLeft(2, '0');
      texte = '$texte\nNée le ${d2(j)}/${d2(m)}/$a.\n';
      annotees0.add('${d2(j)}/${d2(m)}/$a');
    }
    final annotees = [
      for (final e in (doc['entities'] as List).cast<Map<String, dynamic>>())
        if (e['type'] == 'date_naissance')
          annoteesTexte.substring(e['start'] as int, e['end'] as int),
      ...annotees0,
    ];
    annotees0.clear();
    final base = await Ecluse.redact(texte, riskReference: ref);
    final prop = proposerGeneralisationsDates(base, reference: reference);
    final nbDates = prop.suggestions.length + prop.refusees.length;
    if (nbDates == 0) continue;
    avecDate++;
    dates += nbDates;
    lisibles += prop.suggestions.length;
    for (final r in prop.refusees) {
      refus[r.motif] = (refus[r.motif] ?? 0) + 1;
    }
    final st0 = base.risque!.evaluation.statut.name;
    statutsAvant[st0] = (statutsAvant[st0] ?? 0) + 1;
    final f0 = base.risque!.evaluation.estimate?.f;
    if (f0 != null) baseFinie++;
    for (final palier in PalierDate.values) {
      try {
        final g = appliquerGeneralisationsDates(
            base, [for (final s in prop.suggestions) ChoixDate(s, palier)],
            reference: reference, referenceRisque: ref);
        for (final v in annotees) {
          if (v.isNotEmpty && g.maskedText.contains(v)) {
            exactes[palier] = exactes[palier]! + 1;
          }
        }
        jetonsRestes[palier] = jetonsRestes[palier]! +
            RegExp(r'\[DATE_NAISSANCE_\d+\]').allMatches(g.maskedText).length;
        final st1 = g.risque!.evaluation.statut.name;
        statutsApres[palier]![st1] = (statutsApres[palier]![st1] ?? 0) + 1;
        final f1 = g.risque!.evaluation.estimate?.f;
        if (f0 != null && f1 != null) {
          if (f1 < f0) {
            fMoins[palier] = fMoins[palier]! + 1;
          } else if (f1 > f0) {
            fPlus[palier] = fPlus[palier]! + 1;
          } else {
            fEgal[palier] = fEgal[palier]! + 1;
          }
        }
      } on GeneralisationException {
        erreurs[palier] = erreurs[palier]! + 1;
      }
    }
  }
  String pct(int a, int b) =>
      b == 0 ? 'n/a' : '${(100 * a / b).toStringAsFixed(1)} %';
  print('corpus : ${args[0]} ; référence $reference');
  print('documents : $documents ; avec date de naissance : $avecDate');
  print('dates : $dates ; lisibles : $lisibles (${pct(lisibles, dates)}) ; '
      'refusées : ${dates - lisibles}');
  refus.forEach((m, n) => print('  refus « $m » : $n'));
  print(
      'documents où F est évalué avant : $baseFinie ; statuts avant : $statutsAvant');
  for (final x in PalierDate.values) {
    print('palier ${x.name} : dates restées exactes ${exactes[x]} ; '
        'jetons restés ${jetonsRestes[x]} ; exceptions ${erreurs[x]} ; '
        'F baisse ${fMoins[x]} / monte ${fPlus[x]} / égal ${fEgal[x]} ; '
        'statuts après : ${statutsApres[x]}');
  }
}
