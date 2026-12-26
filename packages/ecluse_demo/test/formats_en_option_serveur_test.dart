import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';
import 'zip_test_utils.dart';

/// P2-780 (spec P2-777, § 5) : `buildHandler` ne lit ni Word ni LibreOffice
/// sans réglage ; `bin/serve.dart` les active, et `/api/etat` le dit.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

final _docx = buildStoredZip({
  'word/document.xml': '<w:p><w:r><w:t>Bonjour</w:t></w:r></w:p>',
});

const _parDefaut = [
  'txt', 'md', 'csv', 'tsv', 'json', 'html', 'htm', 'xml', 'pdf', //
];

void main() {
  late Directory web;
  late SessionAudit audit;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_formats_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    audit = SessionAudit(simulee: true);
  });
  tearDown(() => web.deleteSync(recursive: true));

  Handler serveur([Set<IngestFormat>? formats]) {
    final service = RedactService(_Echo(), audit: audit);
    return formats == null
        ? buildHandler(redactService: service, webDirectory: web)
        : buildHandler(
            redactService: service, webDirectory: web, formats: formats);
  }

  Future<Map<String, dynamic>> depose(Handler h, String nom) async {
    final r = await h(Request('POST', Uri.parse('http://l/api/ingest'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'filename': nom, 'bytes': base64Encode(_docx)})));
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> etat(Handler h) async {
    final r = await h(Request('GET', Uri.parse('http://l/api/etat')));
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  test('sans réglage : .docx refusé, une entrée au journal', () async {
    final b = await depose(serveur(), 'zkvoxbruq.docx');
    expect(b['text'], isNull);
    expect(b['error'], contains('non activé'));
    expect(b['error'], isNot(contains('zkvoxbruq')));
    final ligne = jsonDecode(audit.journalJsonl().trim()) as Map;
    expect(ligne['op'], 'ingest_refused');
    expect(ligne['reason'], 'unsupported_format');
    for (final v in ['zkvoxbruq', 'docx']) {
      expect(audit.journalJsonl(), isNot(contains(v)));
    }
  });

  test('activé : .docx lu, aucun refus au journal', () async {
    final b = await depose(
        serveur({...formatsParDefaut, ...formatsBureautiques}), 'a.docx');
    expect(b['error'], isNull);
    expect(b['text'], 'Bonjour\n');
    expect(audit.journalJsonl(), isNot(contains('ingest_refused')));
  });

  test('/api/etat rend les formats lus et ceux en option', () async {
    final prudent = await etat(serveur());
    expect(prudent['formats'], _parDefaut);
    expect(prudent['formatsEnOption'], isEmpty);

    final demo =
        await etat(serveur({...formatsParDefaut, ...formatsBureautiques}));
    expect(demo['formats'], [..._parDefaut.take(8), 'docx', 'odt', 'pdf']);
    expect(demo['formatsEnOption'], ['docx', 'odt']);
  });

  test('bin/serve.dart active Word, Excel, LibreOffice et les présentations',
      () async {
    // Le vrai programme, en répétition (aucun appel réseau), port libre choisi
    // par le système : sans ce test, retirer le réglage de `serve.dart`
    // priverait la démo de Word sans qu'aucun test ne le voie.
    final p = await Process.start(
      Platform.resolvedExecutable,
      ['run', 'bin/serve.dart'],
      environment: {'ECLUSE_DEMO_REPETITION': '1', 'PORT': '0'},
    );
    addTearDown(() async {
      p.kill(ProcessSignal.sigkill);
      await p.exitCode;
    });
    unawaited(p.stderr.drain<void>());
    final sortie = StringBuffer();
    final port = Completer<int>();
    p.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen(
      (ligne) {
        sortie.writeln(ligne);
        final m =
            RegExp(r'disponible sur http://[^:]+:(\d+)').firstMatch(ligne);
        if (m != null) port.complete(int.parse(m.group(1)!));
      },
      onDone: () {
        if (!port.isCompleted) port.completeError(StateError('arrêt'));
      },
    );
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final requete = await client
        .getUrl(Uri.parse('http://127.0.0.1:${await port.future}/api/etat'));
    final reponse = await requete.close();
    final corps = jsonDecode(await utf8.decodeStream(reponse)) as Map;
    expect(corps['formatsEnOption'],
        ['docx', 'odt', 'xlsx', 'ods', 'pptx', 'odp']);
    expect(
        sortie.toString(),
        contains('formats lus : texte, PDF ; en option, activés ici : '
            'Word (.docx), Excel (.xlsx), LibreOffice (.odt, .ods), '
            'présentations (.pptx, .odp)'));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
