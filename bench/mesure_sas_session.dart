// Mesure du sas Claude Code par session (`SasStore`, `packages/ecluse_demo`) :
// ce que reçoit Claude quand les documents d'un dossier arrivent l'un après
// l'autre dans une même session du sas.
//
// Deux modes, sur des corpus synthétiques déjà versionnés par leurs
// générateurs :
//
// - `corpus` : un corpus au format de `generate_corpus_dossiers.py` (dont
//   `generate_corpus_patronymes.py`). Une session par dossier, documents dans
//   l'ordre du fichier. Écrit les prédictions au format de
//   `packages/ecluse_redact/bin/run_dossiers_bench.dart`
//   (`{"id", "mentions": [{"type","start","end","jeton"}], "restaure"}`), lues
//   par `score_patronymes.py` et `score_dossiers.py`. Les positions sont
//   retrouvées dans le texte masqué : chaque jeton est restauré seul par la
//   session, sa valeur donne la longueur du passage d'origine. `[LITTERAL_n]`
//   protège un passage du texte, ce n'est pas une entité : il n'est pas
//   écrit dans `mentions`.
// - `prenoms` : surmasquage dû aux prénoms retenus. Corpus de
//   `generate_corpus_faux_amis_prenoms.py` (prénoms qui sont aussi des mots
//   courants). Pour chaque document, une session neuve masque d'abord
//   « Mme <Prénom> Testard est arrivée. » pour chaque faux ami du document,
//   puis le document où ces mots sont écrits avec une majuscule (cas le plus
//   défavorable : début de phrase, titre). Compte les documents où une
//   entité `nom` est posée sur ce texte qui ne parle d'aucune personne, et la
//   même chose sur le document en minuscules d'origine.
//
// Rien n'est écrit sur la console hormis les comptes.
//
// Usage (depuis la racine du dépôt, après `melos bootstrap`) :
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_sas_session.dart corpus CORPUS.jsonl SORTIE.jsonl
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_sas_session.dart prenoms CORPUS_FAUX_AMIS.jsonl
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

final _jeton = RegExp(r'\[([A-Z_]+)_\d+(?:\.\d+)?\]');

final _typeParLibelle = {
  for (final t in EntityType.values) entityTypeLabel(t): t.name,
};

/// Entités posées par la session [id] de [store] sur [texte] : positions
/// dans [texte], retrouvées à partir du texte masqué.
Future<(List<Map<String, Object>>, bool)> _masque(
  SasStore store,
  String id,
  String texte,
) async {
  final masque = (await store.redact(id, texte)).text;
  final session = store.existing(id)!;
  final mentions = <Map<String, Object>>[];
  final jetons = _jeton.allMatches(masque).toList();
  // Un jeton non restaurable (secret) ne dit pas la longueur de son passage :
  // elle est retrouvée en alignant le texte masqué sur le texte d'origine.
  final motif = StringBuffer('^');
  var fin = 0;
  for (final m in jetons) {
    final (valeur, non) = session.restore(m[0]!);
    motif
      ..write(RegExp.escape(masque.substring(fin, m.start)))
      ..write(non.isEmpty ? '(${RegExp.escape(valeur)})' : r'([\s\S]+?)');
    fin = m.end;
  }
  motif.write('${RegExp.escape(masque.substring(fin))}\$');
  final alignement = RegExp(motif.toString()).firstMatch(texte);
  if (alignement == null) throw StateError('Texte masqué non alignable.');
  var origine = 0;
  fin = 0;
  for (final (i, m) in jetons.indexed) {
    origine += m.start - fin;
    fin = m.end;
    final valeur = alignement[i + 1]!;
    final libelle = m[1]!;
    if (libelle != 'LITTERAL') {
      mentions.add({
        'type': _typeParLibelle[libelle] ?? libelle.toLowerCase(),
        'start': origine,
        'end': origine + valeur.length,
        'jeton': m[0]!,
      });
    }
    origine += valeur.length;
  }
  final restaure = session.restore(masque).$1 == texte;
  return (mentions, restaure);
}

Future<void> _corpus(String entree, String sortie) async {
  final store = SasStore(maxSessions: 1 << 20);
  final out = File(sortie).openWrite();
  var documents = 0;
  var nonRestaures = 0;
  for (final ligne in File(entree).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final (mentions, restaure) = await _masque(
      store,
      'd${doc['dossier']}',
      doc['text'] as String,
    );
    documents++;
    if (!restaure) nonRestaures++;
    out.writeln(
      jsonEncode({'id': doc['id'], 'mentions': mentions, 'restaure': restaure}),
    );
  }
  await out.close();
  stdout.writeln(
    '$entree : $documents documents, '
    '$nonRestaures restauration(s) non identique(s)',
  );
}

const _fauxAmis = [
  'claire', 'rose', 'iris', 'blanche', 'marine', 'pierre', 'fleur', //
  'aurore', 'victoire', 'violette', 'capucine', 'constance', 'noël',
];

/// [mot] entier : ni « clairement » pour « claire », ni « rosée » pour « rose »
/// (`\b` ne connaît pas les lettres accentuées).
RegExp _motEntier(String mot) =>
    RegExp('(?<![\\p{L}\\p{N}])$mot(?![\\p{L}\\p{N}])', unicode: true);

String _capitale(String mot) => mot[0].toUpperCase() + mot.substring(1);

Future<void> _prenoms(String entree) async {
  var documents = 0;
  var touchesMaj = 0;
  var entitesMaj = 0;
  var touchesMin = 0;
  var i = 0;
  for (final ligne in File(entree).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final texte = (jsonDecode(ligne) as Map<String, dynamic>)['text'] as String;
    final presents = [
      for (final w in _fauxAmis)
        if (_motEntier(w).hasMatch(texte)) w,
    ];
    if (presents.isEmpty) continue;
    documents++;
    for (final (variante, capitales) in [(texte, false), (null, true)]) {
      final store = SasStore();
      final id = 's${i++}';
      for (final w in presents) {
        await store.redact(id, 'Mme ${_capitale(w)} Testard est arrivée.');
      }
      var cible = variante ?? texte;
      if (capitales) {
        for (final w in presents) {
          cible = cible.replaceAll(_motEntier(w), _capitale(w));
        }
      }
      final (mentions, _) = await _masque(store, id, cible);
      final noms = mentions.where((m) => m['type'] == 'nom').length;
      if (capitales) {
        entitesMaj += noms;
        if (noms > 0) touchesMaj++;
      } else if (noms > 0) {
        touchesMin++;
      }
    }
  }
  stdout.writeln('$entree : $documents documents avec un faux ami');
  stdout.writeln(
    '  minuscules (texte d\'origine) : $touchesMin document(s) '
    'avec une entité nom',
  );
  stdout.writeln(
    '  faux amis en capitale : $touchesMaj document(s) avec une '
    'entité nom ($entitesMaj entité(s))',
  );
}

Future<void> main(List<String> args) async {
  if (args.length == 3 && args[0] == 'corpus') return _corpus(args[1], args[2]);
  if (args.length == 2 && args[0] == 'prenoms') return _prenoms(args[1]);
  stderr.writeln(
    'usage : mesure_sas_session.dart corpus <corpus> <sortie> | '
    'prenoms <corpus_faux_amis>',
  );
  exitCode = 64;
}
