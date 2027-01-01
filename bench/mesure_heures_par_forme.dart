/// P2-1631 : par forme, ce qu'une garde sur l'option « heures » ferait gagner
/// (témoins rendus lisibles) et perdre (vraies heures découvertes). Simulation
/// après coup sur les entités de `Ecluse.redact` : rien n'est corrigé.
///
/// ```bash
/// python3 bench/generate_corpus_temoins_heures.py --out /tmp/h1.jsonl
/// python3 bench/generate_corpus_temoins_dates_heures.py --out /tmp/h2.jsonl
/// python3 bench/generate_corpus_temoins_heures_formes.py --out /tmp/h3.jsonl
/// dart run bench/mesure_heures_par_forme.dart /tmp/h1.jsonl /tmp/h2.jsonl /tmp/h3.jsonl
/// ```
library;

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

typedef Garde = bool Function(String texte, int debut, int fin);

String _avant(String t, int d) => t.substring(d > 40 ? d - 40 : 0, d);
bool _derriere(String t, int d, String motif) =>
    RegExp(motif, caseSensitive: false, unicode: true).hasMatch(_avant(t, d));
bool _devant(String t, int f, String motif) =>
    RegExp(motif, caseSensitive: false, unicode: true).matchAsPrefix(t, f) !=
    null;
bool _rond(String v) => RegExp(
  r'^\d{1,2}[ \u00A0\u202F]?(?:h|heures?)$',
  caseSensitive: false,
).hasMatch(v);

final gardes = <String, Garde>{
  'F1 plage « N à M heures » à deux nombres nus': (t, d, f) =>
      t.substring(d, f).contains('heure') &&
      _derriere(t, d, r'(?<![\p{L}\p{N}:])\d{1,2}[ \u00A0]+à[ \u00A0]+$'),
  'F2 multiplication « 3 x 8 h »': (t, d, f) =>
      _derriere(t, d, r'\d[ \u00A0]*[x×][ \u00A0]*$'),
  'F3 « N h » suivi de « avant », « d’intervalle », « de pose »': (t, d, f) =>
      _rond(t.substring(d, f)) &&
      _devant(t, f, r"[ \u00A0]+(?:avant(?![\p{L}])|d['’]intervalle|de pose)"),
  'F4 « N h » rond derrière « sur », « environ », « près de », « après »':
      (t, d, f) =>
          _rond(t.substring(d, f)) &&
          _derriere(
            t,
            d,
            r'(?<![\p{L}])(?:sur|environ|près de|après)[ \u00A0]+$',
          ),
  'F5 « N h » rond derrière « de »': (t, d, f) =>
      _rond(t.substring(d, f)) && _derriere(t, d, r'(?<![\p{L}])de[ \u00A0]+$'),
  'F6 numéro : casier, place (de parking), article, formulaire': (t, d, f) =>
      _derriere(
        t,
        d,
        r'(?<![\p{L}])(?:casier|place(?: de parking)?|article|formulaire)[ \u00A0]+$',
      ),
  'F7 « H:MM » derrière score, indice, version, résultat, vote a donné':
      (t, d, f) =>
          t.substring(d, f).contains(':') &&
          _derriere(
            t,
            d,
            r'(?<![\p{L}])(?:score|indice|version|résultat|vote a donné)[^.\n\d]{0,30}$',
          ),
  'F3b comme F3, sauf derrière « à », « vers », « dès »': (t, d, f) =>
      _rond(t.substring(d, f)) &&
      !_derriere(t, d, r'(?<![\p{L}])(?:à|vers|dès)[ \u00A0]+$') &&
      _devant(t, f, r"[ \u00A0]+(?:avant(?![\p{L}])|d['’]intervalle|de pose)"),
  'F4b « N h » rond derrière « sur », « environ », « près de » (sans « après »)':
      (t, d, f) =>
          _rond(t.substring(d, f)) &&
          _derriere(t, d, r'(?<![\p{L}])(?:sur|environ|près de)[ \u00A0]+$'),
};

Future<void> main(List<String> args) async {
  for (final chemin in args) {
    final temoins = <(String, List<DetectedEntity>)>[];
    final vraies = <(String, List<(int, int)>, List<DetectedEntity>)>[];
    for (final ligne in File(chemin).readAsLinesSync()) {
      if (ligne.trim().isEmpty) continue;
      final doc = jsonDecode(ligne) as Map<String, dynamic>;
      final famille = doc['famille'] as String;
      if (!famille.endsWith('heure')) continue;
      final t = doc['text'] as String;
      final r = await Ecluse.redact(t, etendu: {FamilleEtendue.heures});
      if (famille.startsWith('temoin')) {
        temoins.add((t, r.entities));
        continue;
      }
      var depuis = 0;
      final spans = <(int, int)>[];
      for (final v in (doc['valeurs'] as List).cast<String>()) {
        var deb = t.indexOf(v, depuis);
        if (deb < 0) deb = t.indexOf(v);
        depuis = deb + v.length;
        spans.add((deb, depuis));
      }
      vraies.add((t, spans, r.entities));
    }
    (int, int) compte(Iterable<Garde> g) {
      List<DetectedEntity> gardees(String t, List<DetectedEntity> es) => [
        for (final e in es)
          if (e.type != EntityType.heure || !g.any((x) => x(t, e.start, e.end)))
            e,
      ];
      var fp = 0, ok = 0;
      for (final (t, es) in temoins) {
        if (gardees(t, es).any((e) => e.type == EntityType.heure)) fp++;
      }
      for (final (t, spans, es) in vraies) {
        final reste = gardees(t, es);
        for (final (d, f) in spans) {
          var couverte = true;
          for (var i = d; i < f; i++) {
            if (t[i].trim().isNotEmpty &&
                !reste.any((e) => e.start <= i && i < e.end)) {
              couverte = false;
            }
          }
          if (couverte) ok++;
        }
      }
      return (fp, ok);
    }

    final (fp0, ok0) = compte(const []);
    final nv = vraies.fold(0, (n, v) => n + v.$2.length);
    stdout.writeln(
      '== ${chemin.split('/').last} : faux positifs $fp0 / ${temoins.length} ; '
      'vraies heures masquées $ok0 / $nv',
    );
    for (final g in gardes.entries) {
      final (fp, ok) = compte([g.value]);
      stdout.writeln(
        '${g.key} : témoins gagnés ${fp0 - fp} ; vraies heures perdues ${ok0 - ok}',
      );
    }
    for (final lot in const [
      ['F1', 'F2', 'F6'],
      ['F1', 'F2', 'F6', 'F7'],
    ]) {
      final (fp, ok) = compte([
        for (final g in gardes.entries)
          if (lot.any((c) => g.key.startsWith('$c '))) g.value,
      ]);
      stdout.writeln(
        '${lot.join('+')} : faux positifs $fp / ${temoins.length} ; '
        'vraies heures masquées $ok / $nv',
      );
    }
  }
}
