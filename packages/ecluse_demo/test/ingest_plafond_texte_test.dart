import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-775 (constat 5 de la revue P2-773) : un fichier dont le texte extrait
/// dépasse ce que l'envoi accepte (corps JSON de 2 Mio) est refusé dès le
/// dépôt, par un message fixe qui donne la limite. Avant, un `.txt` de 2,5 Mo
/// était accepté au dépôt puis refusé (413) à l'aperçu. Données synthétiques.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  late Directory web;
  late SessionAudit audit;
  late RedactService service;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_plafond_texte_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    audit = SessionAudit(simulee: false);
    service = RedactService(_Echo(), audit: audit);
    handler = buildHandler(redactService: service, webDirectory: web);
  });

  tearDown(() {
    service.apercus.fermerTout();
    web.deleteSync(recursive: true);
  });

  Future<Map<String, dynamic>> depose(String nom, String contenu) async {
    final r = await handler(Request(
        'POST', Uri.parse('http://localhost/api/ingest'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(
            {'filename': nom, 'bytes': base64Encode(utf8.encode(contenu))})));
    expect(r.statusCode, 200);
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  List<Map<String, dynamic>> refus() => [
        for (final l in const LineSplitter().convert(audit.journalJsonl()))
          jsonDecode(l) as Map<String, dynamic>,
      ].where((e) => e['op'] == 'ingest_refused').toList();

  test('un .txt de 2,5 Mo est refusé au dépôt, message fixe qui dit la limite',
      () async {
    final r = await depose('gros.txt', 'Ligne de texte synthétique. ' * 90000);
    expect(r['text'], isNull);
    expect(r['error'], contains('2 Mio'));
    expect(r['error'], isNot(contains('synthétique')));
    expect(refus(), hasLength(1));
    expect(refus().single['reason'], 'too_large');
  });

  test('la taille se mesure en JSON : des retours à la ligne comptent double',
      () async {
    // 1,2 million de caractères seulement, mais 2,4 Mo une fois échappés.
    final r = await depose('lignes.txt', '\n' * 1200000);
    expect(r['text'], isNull);
    expect(r['error'], contains('2 Mio'));
  });

  test('un texte juste sous le plafond reste lu', () async {
    final r = await depose('limite.txt', 'a' * (2 * 1024 * 1024 - 20 * 1024));
    expect(r['error'], isNull);
    expect((r['text'] as String).length, 2 * 1024 * 1024 - 20 * 1024);
    expect(refus(), isEmpty);
  });

  test('un compte rendu ordinaire reste lu', () async {
    final r = await depose('cr.txt', 'Compte rendu synthétique du 12 mars.');
    expect(r['text'], 'Compte rendu synthétique du 12 mars.');
  });
}
