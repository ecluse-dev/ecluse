import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-1582 : le tableau refusé d'un PDF appelle un autre conseil que celui
/// d'un texte saisi. Données inventées.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

const _tableau = 'Nom;Prénom\nQuorvaux;Ouandrine;x;y;z\n"Tassvaux';

Future<(int, String)> _poste(String route, Map<String, Object?> corps,
    {Set<IngestFormat> formats = formatsParDefaut}) async {
  final handler = buildHandler(
      redactService: RedactService(_Echo()),
      webDirectory: Directory('web'),
      formats: formats);
  final r = await handler(Request('POST', Uri.parse('http://l/$route'),
      headers: {'content-type': 'application/json'}, body: jsonEncode(corps)));
  final j = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  return (r.statusCode, j['error'] as String);
}

void main() {
  for (final route in ['api/process', 'api/apercu']) {
    test('$route : texte d\'un PDF, le message dit d\'exporter', () async {
      final (statut, message) = await _poste(route,
          {'text': _tableau, 'instruction': 'Résume.', 'origine': 'pdf'});
      expect(statut, 422);
      expect(message, contains('un tableau de ce PDF'));
      expect(message, contains('enregistrez-le en CSV et déposez'));
      for (final mot in ['Quorvaux', 'Ouandrine', 'Tassvaux', 'Nom;']) {
        expect(message, isNot(contains(mot)));
      }
    });

    test('$route : texte saisi, l\'ancien message', () async {
      final (statut, message) =
          await _poste(route, {'text': _tableau, 'instruction': 'Résume.'});
      expect(statut, 422);
      expect(message, messageTableauAmbigu);
    });
  }

  test('le message ne cite Word et Excel que si le serveur les lit', () {
    expect(
        messageTableauAmbiguPdf(
            {...formatsParDefaut, IngestFormat.docx, IngestFormat.xlsx}),
        contains('en CSV, Word ou Excel'));
    expect(messageTableauAmbiguPdf(formatsParDefaut), isNot(contains('Word')));
  });

  test('la page ne dit « pdf » que pour le texte d\'un PDF resté tel quel', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html,
        contains("document.getElementById('free-text').value === texteDuPdf"));
    expect(html, contains("texteDuPdf = data.format === 'pdf' ?"));
  });
}
