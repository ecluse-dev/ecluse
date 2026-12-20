import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-775 (constat 5 de la revue P2-773) : un fichier dont le texte extrait
/// dépasse ce que l'envoi accepte (500 000 caractères depuis P2-797, et un
/// corps JSON de 2 Mio) est refusé dès le dépôt, par un message fixe qui donne la limite. Avant, un `.txt` de 2,5 Mo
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
    expect(r['error'], contains('500 000 caractères'));
    expect(r['error'], isNot(contains('synthétique')));
    expect(refus(), hasLength(1));
    expect(refus().single['reason'], 'too_large');
  });

  test('la borne compte des caractères, pas des octets de JSON', () async {
    // 499 999 retours à la ligne pèsent le double une fois échappés, mais
    // restent sous la borne. Le plafond de 2 Mio du corps n'est plus
    // atteignable par un .txt : il faudrait plus de 4 octets par caractère.
    final r = await depose('lignes.txt', 'a${'\n' * 499999}');
    expect(r['error'], isNull);
    expect((r['text'] as String).length, 500000);
  });

  test('500 000 caractères sont lus, 500 001 sont refusés (P2-797)', () async {
    final lu = await depose('limite.txt', 'a' * 500000);
    expect(lu['error'], isNull);
    expect((lu['text'] as String).length, 500000);
    expect(refus(), isEmpty);

    final r = await depose('limite.txt', 'a' * 500001);
    expect(r['text'], isNull);
    expect(r['error'], contains('500 000 caractères'));
    expect(refus().single['reason'], 'too_large');
  });

  test('un compte rendu ordinaire reste lu', () async {
    final r = await depose('cr.txt', 'Compte rendu synthétique du 12 mars.');
    expect(r['text'], 'Compte rendu synthétique du 12 mars.');
  });
}
