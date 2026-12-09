// Mesure P2-480 (T6 de agent/specs/P2-443.md) : documents à plusieurs
// personnes et rapport de risque. Chemin mesuré : `Ecluse.redact` avec
// `riskReference` (le rapport est calculé sur le texte masqué, ce que reçoit
// le LLM). Les « pistes » sont simulées ICI, dans le script, à partir des QI
// extraits du texte masqué (`extractQiSpans`) : rien n'est ajouté à `lib/`.
//
// Pour chaque texte :
//  - `actuel` : le statut et F du rapport tel qu'il est aujourd'hui ;
//  - `oracle` : chaque personne du corpus évaluée seule, avec ses vrais QI
//    (champ `groupes`, si le corpus le donne) ;
//  - `phrase` (piste 1a) : chaque QI attribué au jeton `[NOM_n]` précédent
//    **de la même phrase** (sinon : non attribué) ;
//  - `proche` (piste 1b) : chaque QI attribué au jeton `[NOM_n]` le plus
//    proche avant lui, sans limite de phrase (sinon le premier après).
// La piste 2 (refus explicite maintenu) est `actuel`.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/run_qi_plusieurs_personnes.dart <corpus.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';

Map<String, Object?> _ev(Evaluation e) => {
  'statut': e.statut.name,
  'f': e.estimate?.f,
  'motifs_pluriel': e.motifs.where((m) => m.startsWith('plusieurs ')).length,
};

String _cle(QiSpan s) => '${s.type.name}:${s.text}';

Map<String, Object?> _groupe(EcluseReference ref, List<QiSpan> spans) => {
  'spans': spans.map(_cle).toList()..sort(),
  ..._ev(evaluateQis(ref, [for (final s in spans) s.qi!])),
};

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... run_qi_plusieurs_personnes.dart '
      '<corpus.jsonl> <sortie.jsonl>',
    );
    exitCode = 64;
    return;
  }
  final ref = EcluseReference(
    fileAssets(assetsDir: 'packages/ecluse_reference/assets'),
  );
  await ref.preload();
  final jeton = RegExp(r'\[NOM_[0-9.]+\]');
  final finPhrase = RegExp(r'(?<!\bM)\.\s|\n');
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final r = await Ecluse.redact(
      d['text'] as String,
      dossier: Dossier(regle: RegleNoms.inclusion),
      riskReference: ref,
    );
    final masque = r.maskedText;
    final spans = [
      for (final s in extractQiSpans(ref, masque).spans)
        if (s.qi != null) s,
    ];
    final noms = [for (final m in jeton.allMatches(masque)) m.start];
    final res = <String, Object?>{
      'id': d['id'],
      'forme': d['forme'],
      'noms': noms.length,
      'actuel': _ev(r.risque!.evaluation),
    };
    // Oracle : les QI de chaque personne du corpus, retrouvés dans le masque.
    final groupes = d['groupes'] as List<dynamic>?;
    if (groupes != null) {
      final pris = <QiSpan>{};
      final oracle = <Map<String, Object?>>[];
      for (final g in groupes) {
        final mine = <QiSpan>[];
        for (final e in (g as List<dynamic>)) {
          final t = e['type'] as String;
          final x = e['texte'] as String;
          final trouves = spans
              .where(
                (s) => s.type.name == t && s.text == x && !pris.contains(s),
              )
              .toList();
          if (trouves.isNotEmpty) {
            pris.add(trouves.first);
            mine.add(trouves.first);
          }
        }
        oracle.add({
          'attendus': g.length,
          'vus': mine.length,
          ...(mine.isEmpty ? {'spans': <String>[]} : _groupe(ref, mine)),
        });
      }
      res['oracle'] = oracle;
    }
    // Piste 1a et 1b.
    for (final variante in ['phrase', 'proche']) {
      final par = <int, List<QiSpan>>{};
      var non = 0;
      for (final s in spans) {
        int? cible;
        final avant = [
          for (final n in noms)
            if (n < s.start) n,
        ];
        if (variante == 'phrase') {
          if (avant.isNotEmpty) {
            final n = avant.last;
            final entre = masque.substring(n, s.start);
            if (!finPhrase.hasMatch(entre)) cible = n;
          }
        } else {
          cible = avant.isNotEmpty
              ? avant.last
              : (noms.isNotEmpty ? noms.first : null);
        }
        if (cible == null) {
          non++;
        } else {
          par.putIfAbsent(cible, () => []).add(s);
        }
      }
      res[variante] = {
        'non_attribues': non,
        'groupes': [for (final g in par.values) _groupe(ref, g)],
      };
    }
    out.writeln(jsonEncode(res));
  }
  await out.close();
}
