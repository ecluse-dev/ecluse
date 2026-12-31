import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';
import 'zip_test_utils.dart';

/// P2-1188 : la démo lit les présentations parce qu'elle le demande, et la
/// page dit avec des mots de présentation ce qui n'a pas été lu. Contenus
/// inventés.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

const _odf = 'urn:oasis:names:tc:opendocument:xmlns';

/// Une page visible, une page masquée, une image.
final _odp = buildStoredZip({
  'mimetype': 'application/vnd.oasis.opendocument.presentation',
  'content.xml': '<office:document-content '
      'xmlns:office="$_odf:office:1.0" xmlns:style="$_odf:style:1.0" '
      'xmlns:text="$_odf:text:1.0" xmlns:draw="$_odf:drawing:1.0" '
      'xmlns:presentation="$_odf:presentation:1.0">'
      '<office:automatic-styles>'
      '<style:style style:name="dp2" style:family="drawing-page">'
      '<style:drawing-page-properties presentation:visibility="hidden"/>'
      '</style:style></office:automatic-styles>'
      '<office:body><office:presentation>'
      '<draw:page><draw:frame><draw:text-box><text:p>Bonjour</text:p>'
      '</draw:text-box></draw:frame><draw:frame><draw:image/></draw:frame>'
      '</draw:page>'
      '<draw:page draw:style-name="dp2"><draw:frame><draw:text-box>'
      '<text:p>Cache</text:p></draw:text-box></draw:frame></draw:page>'
      '</office:presentation></office:body></office:document-content>',
});

void main() {
  late Directory web;
  setUp(() => web = Directory.systemTemp.createTempSync('ecluse_pres_'));
  tearDown(() => web.deleteSync(recursive: true));

  Handler serveur([Set<IngestFormat>? formats]) {
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    final service = RedactService(_Echo(), audit: SessionAudit(simulee: true));
    return formats == null
        ? buildHandler(redactService: service, webDirectory: web)
        : buildHandler(
            redactService: service, webDirectory: web, formats: formats);
  }

  Future<Map<String, dynamic>> depose(Handler h) async {
    final r = await h(Request('POST', Uri.parse('http://l/api/ingest'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'filename': 'a.odp', 'bytes': base64Encode(_odp)})));
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  test('sans réglage : présentation refusée', () async {
    final b = await depose(serveur());
    expect(b['text'], isNull);
    expect(b['error'], contains('non activé'));
  });

  test('activées : lue, page masquée et image signalées', () async {
    final h = serveur({...formatsParDefaut, ...formatsPresentations});
    final b = await depose(h);
    expect(b['text'], 'Bonjour\n');
    expect(b['format'], 'odp');
    expect(b['avertissements'],
        unorderedEquals(['images_non_lues', 'contenu_masque_non_lu']));
    final r = await h(Request('GET', Uri.parse('http://l/api/etat')));
    final etat = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
    expect(etat['formatsEnOption'], ['pptx', 'odp']);
  });

  test('bin/serve.dart les active et le dit', () {
    final source = File('bin/serve.dart').readAsStringSync();
    expect(source, contains('...formatsPresentations,'));
    expect(source, contains('présentations (.pptx, .odp)'));
  });

  test('la page a des mots de présentation pour ces formats', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains("pptx: 'PowerPoint', odp: 'LibreOffice'"));
    // P2-1621 : la phrase de dépôt cite toute la liste du serveur.
    expect(html, contains("'Formats lus (' + lus.map"));
    expect(html, contains('AVERTISSEMENTS_PRESENTATION = {'));
    expect(html, contains('diapositives, formes ou cases masquées'));
    expect(html, contains('formatDepose = data.format;'));
  });
}
