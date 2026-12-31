import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';
import 'zip_test_utils.dart';

/// P2-817 (spec P2-809, étape T3) : la démo lit les tableurs, et chaque
/// avertissement du lecteur arrive à la page sous un code qu'elle sait dire.
///
/// Pourquoi : sans code dédié, une feuille masquée non lue ou un numéro qui a
/// perdu son zéro s'affichait comme « une partie de ce fichier n'a pas été
/// lue », ce qui ne dit ni quoi ni quoi faire. Classeurs fabriqués en mémoire,
/// contenus inventés.
final class _Echo implements LlmClient {
  String? recu;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    recu = maskedText;
    return maskedText;
  }
}

const _x = 'http://schemas.openxmlformats.org';
const _r = '$_x/officeDocument/2006/relationships';
const _m = '$_x/spreadsheetml/2006/main';

String _t(String ref, String v) =>
    '<c r="$ref" t="inlineStr"><is><t>$v</t></is></c>';
String _n(String ref, String v, [int style = 0]) =>
    '<c r="$ref" s="$style"><v>$v</v></c>';

/// Une feuille lue ; [cachee] en ajoute une seconde, masquée. Style 1 : date,
/// style 2 : format conditionnel, que le lecteur n'applique pas.
List<int> _xlsx(String lignes,
        {String? cachee, Map<String, String> plus = const {}}) =>
    buildStoredZip({
      '[Content_Types].xml': '<Types/>',
      '_rels/.rels': '<Relationships xmlns="$_x/package/2006/relationships">'
          '<Relationship Id="a" Type="$_r/officeDocument" '
          'Target="xl/workbook.xml"/></Relationships>',
      'xl/workbook.xml': '<workbook xmlns="$_m" xmlns:r="$_r"><sheets>'
          '<sheet name="Suivi" sheetId="1" r:id="r1"/>'
          '${cachee == null ? '' : '<sheet name="SECRET-FEUILLE" sheetId="2" '
              'r:id="r2" state="hidden"/>'}</sheets></workbook>',
      'xl/_rels/workbook.xml.rels':
          '<Relationships xmlns="$_x/package/2006/relationships">'
              '<Relationship Id="r1" Type="$_r/worksheet" '
              'Target="worksheets/sheet1.xml"/>'
              '${cachee == null ? '' : '<Relationship Id="r2" '
                  'Type="$_r/worksheet" Target="worksheets/sheet2.xml"/>'}'
              '<Relationship Id="s" Type="$_r/styles" Target="styles.xml"/>'
              '</Relationships>',
      'xl/styles.xml': '<styleSheet xmlns="$_m"><numFmts>'
          '<numFmt numFmtId="164" formatCode="dd/mm/yyyy"/>'
          '<numFmt numFmtId="165" formatCode="[&gt;100]0.0%;0.00"/>'
          '</numFmts><cellXfs><xf numFmtId="0"/><xf numFmtId="164"/>'
          '<xf numFmtId="165"/></cellXfs></styleSheet>',
      'xl/worksheets/sheet1.xml': '<worksheet xmlns="$_m"><sheetData>$lignes'
          '</sheetData></worksheet>',
      if (cachee != null)
        'xl/worksheets/sheet2.xml': '<worksheet xmlns="$_m"><sheetData>'
            '$cachee</sheetData></worksheet>',
      ...plus,
    });

const _odf = 'urn:oasis:names:tc:opendocument:xmlns';

List<int> _ods(String lignes) => buildStoredZip({
      'mimetype': 'application/vnd.oasis.opendocument.spreadsheet',
      'META-INF/manifest.xml': '<manifest:manifest xmlns:manifest="m"/>',
      'content.xml': '<office:document-content '
          'xmlns:office="$_odf:office:1.0" xmlns:table="$_odf:table:1.0" '
          'xmlns:text="$_odf:text:1.0"><office:body><office:spreadsheet>'
          '<table:table table:name="Suivi">$lignes</table:table>'
          '</office:spreadsheet></office:body></office:document-content>',
    });

void main() {
  late Directory web;
  late _Echo llm;
  late SessionAudit audit;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_tableurs_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    llm = _Echo();
    audit = SessionAudit(simulee: true);
    handler = buildHandler(
      redactService: RedactService(llm, audit: audit),
      webDirectory: web,
      formats: {
        ...formatsParDefaut,
        ...formatsBureautiques,
        ...formatsTableurs
      },
    );
  });
  tearDown(() => web.deleteSync(recursive: true));

  Future<Map<String, dynamic>> poste(String chemin, Object corps) async {
    final r = await handler(Request('POST', Uri.parse('http://l/$chemin'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(corps)));
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> depose(String nom, List<int> octets) =>
      poste('api/ingest', {'filename': nom, 'bytes': base64Encode(octets)});

  final tableau = '<row r="1">${_t('A1', 'Nom')}${_t('B1', 'Prénom')}'
      '${_t('C1', 'Date de naissance')}</row>'
      '<row r="2">${_t('A2', 'Zeltner')}${_t('B2', 'Odile')}'
      '${_n('C2', '18334', 1)}</row>';

  test('.xlsx : lu comme affiché, puis rien en clair vers le LLM', () async {
    final b = await depose('a.xlsx', _xlsx(tableau));
    expect(b['error'], isNull);
    expect(b['format'], 'xlsx');
    // Seul avertissement : le nom de la feuille n'est pas transmis (P2-829).
    expect(b['avertissements'], ['noms_de_feuilles_non_transmis']);
    expect(b['text'], contains('Zeltner\tOdile\t12/03/1950'));

    final r = await poste(
        'api/process', {'text': b['text'], 'instruction': 'Résume.'});
    expect(r['error'], isNull);
    for (final v in ['Zeltner', 'Odile', '12/03/1950']) {
      expect(llm.recu, isNot(contains(v)));
    }
  });

  test('.ods : même texte', () async {
    String c(String v) => '<table:table-cell office:value-type="string">'
        '<text:p>$v</text:p></table:table-cell>';
    final b = await depose(
        'a.ods',
        _ods('<table:table-row>${c('Nom')}${c('Prénom')}</table:table-row>'
            '<table:table-row>${c('Zeltner')}${c('Odile')}'
            '</table:table-row>'));
    expect(b['error'], isNull);
    expect(b['format'], 'ods');
    expect(b['text'], contains('Zeltner\tOdile'));
  });

  // P2-829 : un nom d'onglet peut être un nom de patient. La page reçoit
  // « Feuille 1 » et un code fixe, jamais le nom.
  group('nom de feuille non transmis', () {
    String c(String v) => '<table:table-cell office:value-type="string">'
        '<text:p>$v</text:p></table:table-cell>';
    final cas = {
      'a.xlsx': _xlsx(tableau),
      'a.ods': _ods('<table:table-row>${c('Zeltner')}</table:table-row>'),
    };
    for (final MapEntry(key: nom, value: octets) in cas.entries) {
      test(nom, () async {
        final b = await depose(nom, octets);
        expect(b['error'], isNull);
        expect(b['text'], startsWith('Feuille 1\n'));
        expect(b['avertissements'], ['noms_de_feuilles_non_transmis']);
        expect(codesAvertissementIngestionConnus,
            contains('noms_de_feuilles_non_transmis'));
        expect(jsonEncode(b), isNot(contains('Suivi')));
      });
    }
  });

  group('un avertissement du lecteur, un code', () {
    final cas = <String, List<int>>{
      'contenu_masque_non_lu':
          _xlsx(tableau, cachee: '<row r="1">${_t('A1', 'SECRET-CASE')}</row>'),
      'formules_non_lues': _xlsx('<row r="1"><c r="A1"><f>SECRET()</f>'
          '<v>12</v></c></row>'),
      'formats_non_appliques': _xlsx('<row r="1">${_n('A1', '12', 2)}</row>'),
      'nombres_arrondis':
          _xlsx('<row r="1">${_n('A1', '12345678901234567')}</row>'),
      'zeros_perdus': _xlsx('<row r="1">${_n('A1', '639989466')}</row>'),
      'parties_non_lues': _xlsx(tableau,
          plus: {'xl/pivotCache/pivotCacheDefinition1.xml': '<SECRET/>'}),
    };
    for (final MapEntry(key: code, value: octets) in cas.entries) {
      test(code, () async {
        final b = await depose('a.xlsx', octets);
        expect(b['error'], isNull);
        expect(b['avertissements'], contains(code));
        expect(b['avertissements'], isNot(contains('autre_non_lu')));
        expect(codesAvertissementIngestionConnus, contains(code));
        expect(jsonEncode(b), isNot(contains('SECRET')));
      });
    }
  });

  test('formule sans valeur : refusée, motif fixe au journal', () async {
    final b = await depose('zkvoxbruq.xlsx',
        _xlsx('<row r="1"><c r="A1"><f>SECRET()</f></c></row>'));
    expect(b.keys, ['error']);
    expect(b['error'], isNot(contains('SECRET')));
    expect(b['error'], isNot(contains('zkvoxbruq')));
    final ligne = jsonDecode(audit.journalJsonl().trim()) as Map;
    expect(ligne['reason'], 'unreadable');
  });

  test('la page nomme les tableurs et dit quoi faire', () {
    final html = File('web/index.html').readAsStringSync();
    // P2-1621 : la phrase de dépôt cite toute la liste du serveur.
    expect(html, contains("'Formats lus (' + lus.map"));
    expect(html, contains("xlsx: 'Excel'"));
    // Une phrase par code : `avertissements_ingestion_test.dart`.
  });
}
