// Mesure P2-394 : restauration d'un patronyme qui revient sous plusieurs formes.
//
// Chemin mesuré : `Ecluse.redact` puis `Ecluse.restore` appliqué au texte
// masqué tel quel (« écho », comme le LLM qui renverrait le texte reçu). Tout
// écart entre le texte restauré et le texte d'origine vient donc du seul
// mécanisme jeton -> forme. Rien n'est corrigé, aucune ligne de `lib/` n'est
// touchée.
//
// Sortie JSONL, une ligne par document : identifiant, texte masqué, texte
// restauré, et pour chaque entité son type, ses bornes et le jeton posé dans
// le texte masqué (c'est ce qui permet de dire si deux mentions partagent un
// jeton). Les textes sont ceux du corpus lu (synthétiques) ; rien n'est écrit
// sur la console.
//
// Usage (depuis la racine du dépôt, après `melos bootstrap`) :
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_patronyme_repete.dart CORPUS.jsonl SORTIE.jsonl
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

final _jeton = RegExp(r'\[[^\]]+\]');

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('usage : mesure_patronyme_repete.dart corpus sortie');
    exitCode = 64;
    return;
  }
  final sortie = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = doc['text'] as String;
    Map<String, dynamic> ligneSortie;
    try {
      final r = await Ecluse.redact(texte);
      final restaure = Ecluse.restore(r.maskedText, r.mapping);
      // Décalage entre le texte d'origine et le texte masqué : chaque entité
      // remplacée change la longueur ; le jeton posé commence à
      // `start + decalage` dans le texte masqué.
      var decalage = 0;
      final entites = <Map<String, dynamic>>[];
      for (final e in r.entities) {
        final debut = e.start + decalage;
        final m = _jeton.matchAsPrefix(r.maskedText, debut);
        final jeton = m?.group(0);
        decalage += (jeton?.length ?? (e.end - e.start)) - (e.end - e.start);
        entites.add({
          'type': e.type.name,
          'start': e.start,
          'end': e.end,
          'jeton': jeton,
        });
      }
      ligneSortie = {
        'id': doc['id'],
        'masque': r.maskedText,
        'restaure': restaure,
        'entites': entites,
      };
    } on TableauAmbiguException {
      // Refus explicite (règle 4) : compté à part, jamais ignoré.
      ligneSortie = {'id': doc['id'], 'refuse': true};
    }
    sortie.writeln(jsonEncode(ligneSortie));
  }
  await sortie.close();
}
