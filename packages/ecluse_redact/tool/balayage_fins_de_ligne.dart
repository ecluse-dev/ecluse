// Balayage des fins de ligne autour d'un code postal (P2-435, P2-453).
//
// Usage : dart run tool/balayage_fins_de_ligne.dart
//
// Chaque séparateur (\r, \n, \r\n, U+2028, U+2029, U+0085, \f, \v) est placé
// en tête de texte, avant et après un code postal, dans des gabarits
// synthétiques (« 75001⏎Paris », « Courrier : 75001⏎Mme Durand »…). Chaque
// texte passe par `Ecluse.redact`, puis `Ecluse.restore`. Le balayage compte
// les exceptions (par type, jamais leur message) et les restaurations qui ne
// rendent pas le texte d'origine. Code de sortie 1 s'il y en a.
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';

/// Séparateurs balayés, avec leur nom imprimable.
const separateurs = {
  r'\r': '\r',
  r'\n': '\n',
  r'\r\n': '\r\n',
  'U+2028': ' ',
  'U+2029': ' ',
  'U+0085': '\u0085',
  r'\f': '\f',
  r'\v': '\v',
};

/// Gabarits : `{s}` est remplacé par le séparateur.
const gabarits = [
  '{s}75001\nParis',
  '{s}75001{s}Paris',
  '75001{s}Paris',
  '{s}{s}75001\nMme Durand',
  'Courrier :{s}75001\nParis',
  'Texte{s}75001\nParis',
  'BP 62{s}75001\nParis',
  'x {s}75001\nParis',
  '{s}75001 PARIS CEDEX 01',
  '12 rue des Lilas{s}75001{s}Paris{s}',
];

/// Textes du balayage, avec leur description (séparateur, gabarit).
Iterable<(String, String)> textesDuBalayage() sync* {
  for (final MapEntry(key: nom, value: s) in separateurs.entries) {
    for (final g in gabarits) {
      yield (
        '$nom dans « ${g.replaceAll('\n', r'\n')} »',
        g.replaceAll('{s}', s)
      );
    }
  }
}

Future<void> main() async {
  var textes = 0;
  final exceptions = <String, int>{};
  var restaurationsFausses = 0;
  for (final (_, texte) in textesDuBalayage()) {
    textes++;
    try {
      final r = await Ecluse.redact(texte);
      if (Ecluse.restore(r.maskedText, r.mapping) != texte) {
        restaurationsFausses++;
      }
    } catch (e) {
      final type = e.runtimeType.toString();
      exceptions[type] = (exceptions[type] ?? 0) + 1;
    }
  }
  print('$textes textes, '
      '${exceptions.values.fold(0, (a, b) => a + b)} exceptions $exceptions, '
      '$restaurationsFausses restaurations fausses');
  if (exceptions.isNotEmpty || restaurationsFausses > 0) exitCode = 1;
}
