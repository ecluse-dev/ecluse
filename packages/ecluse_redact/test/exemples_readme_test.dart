import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-997 : chaque exemple `dart` du README est exécuté tel quel, et sa sortie
/// est celle du bloc `text` qui le suit. L'exemple du commentaire de
/// `lib/ecluse_redact.dart` est exécuté aussi ; ses commentaires en `//`
/// donnent la sortie attendue.
void main() {
  final dossier = Directory('.dart_tool/exemples_readme');
  setUpAll(() => dossier.createSync(recursive: true));
  tearDownAll(() => dossier.deleteSync(recursive: true));

  Future<List<String>> execute(String nom, String code) async {
    final fichier = File('${dossier.path}/$nom.dart')..writeAsStringSync(code);
    final r = await Process.run(
      Platform.resolvedExecutable,
      ['run', fichier.path],
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return const LineSplitter().convert(r.stdout as String);
  }

  final readme = File('README.md').readAsStringSync().replaceAll('\r\n', '\n');
  final blocs = RegExp(r'^```(\w*)\n(.*?)^```$', multiLine: true, dotAll: true)
      .allMatches(readme)
      .map((m) => (m[1]!, m[2]!))
      .toList();
  final exemples = [
    for (var i = 0; i < blocs.length; i++)
      if (blocs[i].$1 == 'dart') i,
  ];

  test('le README a des exemples, chacun suivi de sa sortie', () {
    expect(exemples, isNotEmpty);
    for (final i in exemples) {
      expect(i + 1 < blocs.length && blocs[i + 1].$1 == 'text', isTrue,
          reason: 'exemple sans bloc de sortie :\n${blocs[i].$2}');
    }
  });

  for (final (n, i) in exemples.indexed) {
    test('exemple ${n + 1} du README', () async {
      expect(await execute('readme_$n', blocs[i].$2),
          const LineSplitter().convert(blocs[i + 1].$2));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  test('exemple du commentaire de la bibliothèque', () async {
    final doc = File('lib/ecluse_redact.dart')
        .readAsLinesSync()
        .takeWhile((l) => l.startsWith('///'))
        .map((l) => l.replaceFirst(RegExp(r'^/// ?'), ''))
        .join('\n');
    final code = doc.split('```dart\n')[1].split('```')[0];
    final attendu = [
      for (final l in const LineSplitter().convert(code))
        if (l.contains('// ')) l.substring(l.indexOf('// ') + 3),
    ];
    expect(attendu, isNotEmpty);
    expect(await execute('bibliotheque', code), attendu);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
