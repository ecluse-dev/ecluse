// Outil P2-656 : partie Dart du protocole de la spec P2-399 § 5 (jetons à
// variante `[NOM_1.2]` face à un vrai LLM). Deux modes, autour de
// `protocole_variantes_llm.py` qui, lui seul, appelle le LLM :
//
//   prepare SELECTION.jsonl SORTIE.jsonl
//     `Ecluse.redact` de chaque document. Écrit le texte masqué et la table
//     pour les conditions (a) et (b), et, pour le témoin (c), le même texte
//     où chaque variante `[T_n.k]` devient un numéro distinct `[T_m]`.
//
//   restaure CAS.jsonl SORTIE.jsonl
//     `Ecluse.restoreAvecRapport` de chaque réponse avec sa table ; écrit le
//     texte restauré et le rapport (type, numéro : jamais de valeur).
//
// Les fichiers écrits portent les valeurs synthétiques du corpus : ce sont des
// fichiers de travail, jamais versionnés (le script shell les efface). Rien
// n'est écrit sur la console hors message d'usage ; aucun réseau ici.
//
// Usage (depuis la racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/protocole_variantes_llm.dart prepare|restaure ENTREE SORTIE
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

/// Jeton posé par `redact` : `[TYPE_N]` ou variante `[NOM_N.K]`.
final _jeton = RegExp(r'^\[([A-Z_]+)_([0-9]+)(?:\.([0-9]+))?\]$');

Future<void> main(List<String> args) async {
  if (args.length != 3 || !const {'prepare', 'restaure'}.contains(args[0])) {
    stderr.writeln(
      'usage : protocole_variantes_llm.dart '
      'prepare|restaure entree sortie',
    );
    exitCode = 64;
    return;
  }
  final sortie = File(args[2]).openWrite();
  for (final ligne in File(args[1]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    sortie.writeln(
      jsonEncode(args[0] == 'prepare' ? await _prepare(doc) : _restaure(doc)),
    );
  }
  await sortie.close();
}

Future<Map<String, dynamic>> _prepare(Map<String, dynamic> doc) async {
  final r = await Ecluse.redact(doc['text'] as String);
  final table = {for (final (j, v) in r.mapping.entrees) j: v};
  final variantes = [
    for (final j in table.keys)
      if (_jeton.firstMatch(j)?.group(3) != null) j,
  ]..sort();

  // Témoin (c) : chaque variante reçoit le prochain numéro libre de son type,
  // comme si l'écriture différente était une autre personne. Une seule passe
  // de remplacement : pas d'enchaînement.
  final maxParType = <String, int>{};
  for (final j in table.keys) {
    final m = _jeton.firstMatch(j)!;
    final n = int.parse(m.group(2)!);
    if (n > (maxParType[m.group(1)!] ?? 0)) maxParType[m.group(1)!] = n;
  }
  final temoin = <String, String>{};
  for (final j in variantes) {
    final type = _jeton.firstMatch(j)!.group(1)!;
    final n = maxParType[type]! + 1;
    maxParType[type] = n;
    temoin[j] = '[${type}_$n]';
  }
  final masqueC = r.maskedText.replaceAllMapped(
    RegExp(r'\[[A-Z_]+_[0-9]+(?:\.[0-9]+)?\]'),
    (m) => temoin[m[0]] ?? m[0]!,
  );
  final tableC = {
    for (final e in table.entries) temoin[e.key] ?? e.key: e.value,
  };

  return {
    'id': doc['id'],
    'famille': doc['famille'],
    'masque': r.maskedText,
    'table': table,
    'variantes': variantes,
    'masque_temoin': masqueC,
    'table_temoin': tableC,
    'variantes_temoin': [for (final j in variantes) temoin[j]],
  };
}

Map<String, dynamic> _restaure(Map<String, dynamic> cas) {
  final table = TableDeCorrespondance.depuis(
    (cas['table'] as Map<String, dynamic>).cast<String, String>(),
  );
  final (restaure, rapport) = Ecluse.restoreAvecRapport(
    cas['reponse'] as String,
    table,
  );
  return {
    for (final k in const ['id', 'famille', 'condition', 'repetition'])
      k: cas[k],
    'reponse': cas['reponse'],
    'variantes': cas['variantes'],
    'types': [
      for (final j in table.entrees.map((e) => e.$1))
        _jeton.firstMatch(j)?.group(1),
    ].whereType<String>().toSet().toList()..sort(),
    'restaure': restaure,
    'rapport': [
      for (final j in rapport)
        {'type': j.type, 'numero': j.numero, 'par_repli': j.parRepli},
    ],
  };
}
