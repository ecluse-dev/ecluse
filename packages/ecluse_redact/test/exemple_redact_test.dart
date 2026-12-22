import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-851 : l'exemple livré avec le paquet est exécuté tel quel, pour qu'un
/// changement d'API ou de masquage ne le laisse pas mentir.
void main() {
  test('example/main.dart masque puis restaure', () async {
    final r = await Process.run(
      Platform.resolvedExecutable,
      ['run', 'example/main.dart'],
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect(const LineSplitter().convert(r.stdout as String), [
      'envoyé au LLM : [NOM_1], né le [DATE_NAISSANCE_1].',
      'restauré : Fiche de M. Jean Dupont, né le 1 janvier 1980.',
      'jetons non restaurés : 0',
    ]);
    // Un second processus Dart à compiler : sous charge, les 30 s par défaut
    // sont dépassées (P2-898).
  }, timeout: const Timeout(Duration(minutes: 2)));
}
