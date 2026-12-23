import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// P2-931 : le panneau et le récit « Expliquer » disent la même chose des
/// généralisations possibles.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  late Directory web;
  late EcluseReference reference;

  setUpAll(() async {
    reference =
        EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await reference.preload();
  });
  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_web_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
  });
  tearDown(() => web.deleteSync(recursive: true));

  Future<Map<String, dynamic>> risque(String texte) async {
    final handler = buildHandler(
        redactService: RedactService(_Echo(), reference: reference),
        webDirectory: web);
    final r = await handler(Request('POST', Uri.parse('http://l/api/process'),
        headers: {'host': '127.0.0.1', 'content-type': 'application/json'},
        body: jsonEncode({'text': texte, 'instruction': 'Résume.'})));
    final body = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
    return body['risque'] as Map<String, dynamic>;
  }

  test('avec une pathologie, « rien à généraliser » dit de quoi', () async {
    final r =
        await risque('Une personne de 45 ans, à Toulouse, atteinte de diabète, '
            'témoigne.');
    expect(r['suggestionsPathologie'], greaterThan(0));
    expect(r['suggestions'], r['suggestionsPathologie']);
    expect(r['explication'],
        contains('Rien à généraliser parmi les indices chiffrés ('));
  });

  test('sans pathologie, le récit est inchangé', () async {
    final r = await risque('Une personne de 45 ans, à Toulouse, témoigne.');
    expect(r['suggestionsPathologie'], 0);
    expect(r['explication'], contains('Rien à généraliser ('));
  });

  test('la page dit la part des pathologies', () {
    final page = File('web/index.html').readAsStringSync();
    expect(page, contains("' pour des pathologies (hors calcul)'"));
  });
}
