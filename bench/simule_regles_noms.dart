// Mesure P2-988 : SIMULATION de règles candidates. Chaque règle ajoute ses
// empans à ceux de `Ecluse.redact` (union) : ce n'est pas une implémentation
// (ni résolveur, ni dossier, ni gardes) et aucun détecteur n'est modifié.
// Sortie : positions seulement, jamais de texte.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart --packages=.dart_tool/package_config.json \
//     bench/simule_regles_noms.dart <corpus.jsonl> <sortie.jsonl>
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;

final _mot = RegExp(r'\p{L}+(?:-\p{L}+)*', unicode: true);
final _minuscule = RegExp(r'\p{Ll}', unicode: true);
final _majuscule = RegExp(r'^\p{Lu}', unicode: true);
// Ce qui précède le mot ouvre une phrase, une ligne ou une puce.
final _debut = RegExp(r'(^|[.!?\n•]|(^|\n)\s*-)\s*$');
// Contexte de P3 : mot d'annonce ou séparateur de liste juste avant.
final _annonce = RegExp(
  r'(?:(?<!\p{L})(?:de|pour|chez|à|avec|voir|par|et|que)\s+|[,;:|\t]\s*)$',
  unicode: true,
);
// Contexte de P5 : préposition avant un patronyme.
final _preposition = RegExp(
  r'(?<!\p{L})(?:de|pour|chez|par|à|avec|concernant|sur)\s+$',
  unicode: true,
  caseSensitive: false,
);
final _separateurDeListe = RegExp(
  r'^\s*(?:[,;|\t\n]|et(?!\p{L}))\s*$',
  unicode: true,
);

final _prenoms = PrenomsInsee.integre();
bool _prenom(String m) =>
    _prenoms.effectifs.effectif(normName(m)) >= _prenoms.seuil;
bool _titre(String m) => _majuscule.hasMatch(m) && _minuscule.hasMatch(m);

Map<String, List<List<Object>>> _regles(String t, List<List<Object>> connus) {
  final mots = _mot.allMatches(t).toList();
  final capitales = !_minuscule.hasMatch(t);
  final r = {for (var i = 1; i <= 6; i++) 'P$i': <List<Object>>[]};
  void ajoute(String regle, Match m) => r[regle]!.add(['nom', m.start, m.end]);
  bool couvert(Match m) =>
      connus.any((e) => (e[1] as int) < m.end && m.start < (e[2] as int));
  for (var i = 0; i < mots.length; i++) {
    final m = mots[i];
    final mot = m.group(0)!;
    final avant = t.substring(0, m.start);
    if (_titre(mot) && _prenom(mot)) {
      ajoute('P1', m);
      if (!_debut.hasMatch(avant)) ajoute('P2', m);
      if (_annonce.hasMatch(avant)) ajoute('P3', m);
    }
    if (capitales && _prenom(mot) && mot.length > 1 && i + 1 < mots.length) {
      final suite = mots[i + 1];
      if (suite.group(0)!.length > 1 &&
          t.substring(m.end, suite.start) == ' ') {
        ajoute('P4', m);
        ajoute('P4', suite);
      }
    }
    if (_titre(mot) &&
        !_debut.hasMatch(avant) &&
        _preposition.hasMatch(avant)) {
      ajoute('P5', m);
    }
  }
  // P6 : un prénom voisin, dans une liste, d'un mot déjà masqué.
  final masques = [for (final m in mots) couvert(m)];
  for (var tour = 0; tour < mots.length; tour++) {
    var change = false;
    for (var i = 0; i < mots.length; i++) {
      if (masques[i] || !_titre(mots[i].group(0)!)) continue;
      if (!_prenom(mots[i].group(0)!)) continue;
      bool voisin(int j) =>
          j >= 0 &&
          j < mots.length &&
          masques[j] &&
          _separateurDeListe.hasMatch(
            j < i
                ? t.substring(mots[j].end, mots[i].start)
                : t.substring(mots[i].end, mots[j].start),
          );
      if (voisin(i - 1) || voisin(i + 1)) {
        masques[i] = true;
        change = true;
        ajoute('P6', mots[i]);
      }
    }
    if (!change) break;
  }
  return r;
}

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Usage : dart ... simule_regles_noms.dart <corpus> <sortie>',
    );
    exitCode = 64;
    return;
  }
  final out = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final d = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = d['text'] as String;
    final defaut = [
      for (final e in (await Ecluse.redact(texte)).entities)
        <Object>[e.type.name, e.start, e.end],
    ];
    out.writeln(
      jsonEncode({
        'id': d['id'],
        'defaut': defaut,
        for (final r in _regles(texte, defaut).entries)
          r.key: [...defaut, ...r.value],
      }),
    );
  }
  await out.close();
}
