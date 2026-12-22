import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-870 : l'exemple livré avec le paquet est exécuté tel quel, pour qu'un
/// changement d'API ou de motif de refus ne le laisse pas mentir.
void main() {
  test('example/main.dart lit un fichier texte et traite un refus', () async {
    final r = await Process.run(
      Platform.resolvedExecutable,
      ['run', 'example/main.dart'],
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect(const LineSplitter().convert(r.stdout as String), [
      'note.txt : lu (txt), 38 caractères, 0 avertissement.',
      'note.docx : refusé (format_non_active).',
      'motif : Format « .docx » non activé dans cette application : le fichier '
          'n\'a pas été lu. Formats activés : .txt, .md, .csv, .tsv, .json, '
          '.html, .htm, .xml, .pdf à texte natif.',
    ]);
    // Un second processus Dart à compiler : sous charge, les 30 s par défaut
    // sont dépassées (P2-898).
  }, timeout: const Timeout(Duration(minutes: 2)));
}
