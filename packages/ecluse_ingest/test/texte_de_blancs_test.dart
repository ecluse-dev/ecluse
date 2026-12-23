import 'dart:convert';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

// P2-867 : un `.txt` ou un `.md` fait de blancs était chargé sans aucun
// avertissement, alors qu'un `.docx` ou un `.odt` de blancs porte `empty`.

IngestedText _lu(String contenu, String nom) {
  final r = ingestFile(utf8.encode(contenu), filename: nom);
  return r as IngestedText;
}

void main() {
  const cas = {
    'blancs ASCII': '    \t \n  \r\n',
    // U+00A0, U+3000, U+2003, espace, U+202F, fin de ligne.
    'blancs Unicode': '\u00a0\u3000\u2003 \u202f\n',
  };

  for (final ext in ['txt', 'md']) {
    for (final MapEntry(key: nom, value: contenu) in cas.entries) {
      test('.$ext fait de $nom : avertissement empty, texte inchangé', () {
        final r = _lu(contenu, 'fictif.$ext');
        expect(r.warnings, ['empty']);
        expect(r.text, contenu);
      });
    }

    test('.$ext avec un seul caractère visible : aucun avertissement', () {
      expect(_lu('   a   \n', 'fictif.$ext').warnings, isEmpty);
    });
  }
}
