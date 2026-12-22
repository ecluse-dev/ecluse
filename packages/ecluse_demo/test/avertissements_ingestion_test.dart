import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';
import 'zip_test_utils.dart';

/// P2-732 : la démo renvoie les avertissements d'ingestion sous forme de
/// codes fermés et la page affiche une phrase par code. LIMITES.md promet que
/// les parties non lues sont signalées ; sans cela, un client voit un texte
/// « propre » alors que l'en-tête d'un docx n'a jamais été lu ni masqué.
///
/// Tous les contenus sont synthétiques. Les marqueurs « SECRET… » servent à
/// vérifier qu'aucun contenu du fichier n'est recopié dans la réponse.
const _wns = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _ons = 'urn:oasis:names:tc:opendocument:xmlns:text:1.0';

final class _EchoClient implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

String _docXml(String corps) => '<w:document xmlns:w="$_wns"><w:body>'
    '<w:p><w:r><w:t>$corps</w:t></w:r></w:p></w:body></w:document>';

List<int> _docx(String corps, [Map<String, String> plus = const {}]) =>
    buildStoredZip({'word/document.xml': _docXml(corps), ...plus});

List<int> _odt(Map<String, String> plus) => buildStoredZip({
      'mimetype': 'application/vnd.oasis.opendocument.text',
      'content.xml': '<office:document-content xmlns:text="$_ons">'
          '<office:body><office:text><text:p>Corps</text:p></office:text>'
          '</office:body></office:document-content>',
      ...plus,
    });

void main() {
  late Directory tempWebDir;
  late Handler handler;

  setUp(() {
    tempWebDir = Directory.systemTemp.createTempSync('ecluse_demo_web_');
    File('${tempWebDir.path}/index.html')
        .writeAsStringSync('<title>ok</title>');
    handler = buildHandler(
      redactService: RedactService(_EchoClient()),
      webDirectory: tempWebDir,
      formats: {...formatsParDefaut, ...formatsBureautiques},
    );
  });

  tearDown(() => tempWebDir.deleteSync(recursive: true));

  Future<Map<String, dynamic>> post(String filename, List<int> bytes) async {
    final r = await handler(Request(
      'POST',
      Uri.parse('http://l/api/ingest'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'filename': filename, 'bytes': base64Encode(bytes)}),
    ));
    expect(r.statusCode, 200);
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  test('docx avec un en-tête -> parties_non_lues', () async {
    final b = await post(
        'a.docx',
        _docx('Corps', {
          'word/header1.xml': '<w:hdr xmlns:w="$_wns"><w:p><w:r>'
              '<w:t>SECRET-ENTETE</w:t></w:r></w:p></w:hdr>',
        }));
    expect(b['avertissements'], ['parties_non_lues']);
    expect(jsonEncode(b['avertissements']), isNot(contains('SECRET')));
  });

  test('odt avec un en-tête -> parties_non_lues', () async {
    final b = await post(
        'a.odt',
        _odt({
          'styles.xml': '<office:document-styles xmlns:text="$_ons">'
              '<style:master-page><style:header><text:p>SECRET-ENTETE'
              '</text:p></style:header></style:master-page>'
              '</office:document-styles>',
        }));
    expect(b['avertissements'], ['parties_non_lues']);
  });

  test('odt avec une suppression suivie -> parties_non_lues (P2-896)',
      () async {
    final b = await post(
        'a.odt',
        _odt({
          'content.xml': '<office:document-content xmlns:text="$_ons">'
              '<office:body><office:text><text:tracked-changes>'
              '<text:p>SECRET-SUPPRIME</text:p></text:tracked-changes>'
              '<text:p>Corps</text:p></office:text></office:body>'
              '</office:document-content>',
        }));
    expect(b['avertissements'], ['parties_non_lues']);
  });

  test('la page cite notes, commentaires et suivi des modifications (P2-896)',
      () {
    final html = File('web/index.html').readAsStringSync();
    final phrase = RegExp(r"^ *parties_non_lues: '(.*)',$", multiLine: true)
        .firstMatch(html)![1]!;
    for (final mot in [
      'notes',
      'commentaires',
      'texte supprimé en suivi des modifications',
    ]) {
      expect(phrase, contains(mot));
    }
  });

  test('docx et odt avec une image -> images_non_lues (P2-866)', () async {
    final d = await post(
        'a.docx', _docx('Corps', {'word/media/image1.png': 'SECRET-IMAGE'}));
    expect(d['avertissements'], ['images_non_lues']);
    final o = await post('a.odt', _odt({'Pictures/1.png': 'SECRET-IMAGE'}));
    expect(o['avertissements'], ['images_non_lues']);
  });

  test('docx vide -> fichier_vide', () async {
    final b = await post('a.docx', _docx(''));
    expect(b['avertissements'], ['fichier_vide']);
  });

  test('txt vide -> fichier_vide', () async {
    final b = await post('a.txt', const []);
    expect(b['avertissements'], ['fichier_vide']);
  });

  test('docx simple -> aucun avertissement, champ présent et vide', () async {
    final b = await post('a.docx', _docx('Compte rendu.'));
    expect(b['avertissements'], isEmpty);
    expect(b['text'], 'Compte rendu.\n');
  });

  test('PDF avec métadonnées et annotation -> deux codes', () async {
    final pdf = File('../../bench/pdf/metadonnees_annotation.pdf');
    final b = await post('a.pdf', pdf.readAsBytesSync());
    expect(b['error'], isNull);
    expect(b['avertissements'],
        containsAll(['metadonnees_non_lues', 'annotations_non_lues']));
    // Codes d'une liste fermée : aucun paramètre ni contenu du fichier.
    for (final c in b['avertissements'] as List) {
      expect(c, matches(RegExp(r'^[a-z_]+$')));
    }
  });

  test('un code inconnu devient « autre_non_lu », jamais recopié', () {
    expect(codesAvertissementsIngestion(['zzz:SECRET-1,2', 'empty', 'empty']),
        ['autre_non_lu', 'fichier_vide']);
    expect(codesAvertissementsIngestion(['images_non_traitees:3,4']),
        ['images_non_lues']);
    expect(
        codesAvertissementsIngestion(['pages_blanches:2']), ['pages_blanches']);
  });

  group('page', () {
    final html = File('web/index.html').readAsStringSync();

    test('une phrase par code, et le champ de la réponse est lu', () {
      for (final code in codesAvertissementIngestionConnus) {
        expect(html, contains('$code:'), reason: code);
      }
      expect(html, contains('data.avertissements'));
    });

    test('texte et consigne en autocomplete="off"', () {
      expect(html,
          matches(RegExp(r'<textarea id="free-text"[^>]*autocomplete="off"')));
      expect(
          html,
          matches(RegExp(
              r'<input type="text" id="instruction"[^>]*autocomplete="off"')));
    });
  });
}
