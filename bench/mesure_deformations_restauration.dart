// Mesure P2-635 : restauration face aux déformations de jetons qu'un LLM
// produit, sans appel à un LLM (décision 139).
//
// Deux modes, encadrant le générateur Python
// `generate_deformations_restauration.py` :
//
//   masque CORPUS.jsonl SORTIE.jsonl
//     `Ecluse.redact` de chaque document ; écrit le texte masqué découpé en
//     segments (texte / jeton) et la table jeton -> valeur. Les valeurs sont
//     celles du corpus synthétique lu ; la sortie reste un fichier de travail,
//     jamais versionné.
//
//   restaure CAS.jsonl SORTIE.jsonl
//     Pour chaque cas (réponse simulée + table), applique `Ecluse.restore` et
//     `Ecluse.restoreAvecRapport` et écrit les deux textes et le rapport
//     (type, numéro, parRepli : jamais de valeur dans le rapport).
//
// Rien n'est écrit sur la console hors message d'usage ; aucune ligne de
// `lib/` n'est touchée ; aucun réseau.
//
// Usage (depuis la racine du dépôt, après `melos bootstrap`) :
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_deformations_restauration.dart masque|restaure ENTREE SORTIE
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';

/// Jeton posé par `redact` : `[TYPE_N]` ou `[NOM_N.K]`.
final _jeton = RegExp(r'\[[A-Z_]+_[0-9]+(?:\.[0-9]+)?\]');

/// Avec `ECLUSE_NUMEROTATION_DECALEE=1` (P2-652), chaque document est masqué
/// dans son propre `Dossier` à numérotation décalée, tirée d'un `Random(42)`
/// partagé : même corpus, même ordre, même résultat. Sans la variable, rien ne
/// change : `Ecluse.redact` sans dossier, jetons à partir de 1.
final Random? _alea = Platform.environment['ECLUSE_NUMEROTATION_DECALEE'] == '1'
    ? Random(42)
    : null;

Future<void> main(List<String> args) async {
  if (args.length != 3 || !const {'masque', 'restaure'}.contains(args[0])) {
    stderr.writeln(
      'usage : mesure_deformations_restauration.dart '
      'masque|restaure entree sortie',
    );
    exitCode = 64;
    return;
  }
  final sortie = File(args[2]).openWrite();
  for (final ligne in File(args[1]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final resultat = args[0] == 'masque' ? await _masque(doc) : _restaure(doc);
    sortie.writeln(jsonEncode(resultat));
  }
  await sortie.close();
}

Future<Map<String, dynamic>> _masque(Map<String, dynamic> doc) async {
  final alea = _alea;
  final r = await Ecluse.redact(
    doc['text'] as String,
    dossier: alea == null ? null : Dossier(numerotationDecalee: alea),
  );
  final masque = r.maskedText;
  final table = {for (final (j, v) in r.mapping.entrees) j: v};
  // Segments alternés : ne retenir comme jeton qu'une forme présente dans la
  // table (un crochet du texte d'origine reste du texte).
  final segments = <Map<String, String>>[];
  var pos = 0;
  for (final m in _jeton.allMatches(masque)) {
    final j = m.group(0)!;
    if (!table.containsKey(j)) continue;
    if (m.start > pos) {
      segments.add({'texte': masque.substring(pos, m.start)});
    }
    segments.add({'jeton': j});
    pos = m.end;
  }
  if (pos < masque.length) segments.add({'texte': masque.substring(pos)});
  return {
    'id': doc['id'],
    'source': doc['source'],
    'segments': segments,
    'table': table,
  };
}

Map<String, dynamic> _restaure(Map<String, dynamic> cas) {
  final table = TableDeCorrespondance.depuis(
    (cas['table'] as Map<String, dynamic>).cast<String, String>(),
  );
  final reponse = cas['reponse'] as String;
  final simple = Ecluse.restore(reponse, table);
  final (avecRapport, rapport) = Ecluse.restoreAvecRapport(reponse, table);
  return {
    'id': cas['id'],
    'famille': cas['famille'],
    'forme': cas['forme'],
    'attendu': cas['attendu'],
    'restore': simple,
    'restore_avec_rapport': avecRapport,
    'rapport': [
      for (final j in rapport)
        {'type': j.type, 'numero': j.numero, 'par_repli': j.parRepli},
    ],
  };
}
