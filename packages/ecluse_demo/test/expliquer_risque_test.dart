import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// P2-863 : la démo affiche, à la demande, l'explication du rapport de risque
/// (`RiskReport.expliquer`). Sans référence : ni rapport, ni explication.
final class _Echo implements LlmClient {
  String? recu;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    recu = '$maskedText\n$instruction';
    return maskedText;
  }
}

void main() {
  late Directory web;
  late EcluseReference reference;

  setUpAll(() async {
    reference =
        EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await reference.preload();
    await reference.rareDiseases.load();
  });
  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_web_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
  });
  tearDown(() => web.deleteSync(recursive: true));

  Future<Map<String, dynamic>> traiter(String texte,
      {EcluseReference? ref, _Echo? client}) async {
    final handler = buildHandler(
        redactService: RedactService(client ?? _Echo(), reference: ref),
        webDirectory: web);
    final r = await handler(Request('POST', Uri.parse('http://l/api/process'),
        headers: {'host': '127.0.0.1', 'content-type': 'application/json'},
        body: jsonEncode({'text': texte, 'instruction': 'Résume.'})));
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  test('évalué : récit et limites, rien de plus envoyé au LLM', () async {
    final client = _Echo();
    final body = await traiter('Une infirmière de 61 ans, à Rioz, témoigne.',
        ref: reference, client: client);
    final risque = body['risque'] as Map<String, dynamic>;
    final explication = risque['explication'] as String;
    expect(explication, contains('Rioz'));
    expect(explication, contains('Limites :'));
    expect(client.recu, isNot(contains('Limites :')));
  });

  test('aucun quasi-identifiant : ni bande ni F', () async {
    final body = await traiter('Rien de particulier.', ref: reference);
    final explication = (body['risque'] as Map)['explication'] as String;
    expect(explication, contains('Ce n\'est pas un risque faible'));
    expect(explication, isNot(contains('FAIBLE')));
    expect(explication, isNot(contains('F ≈')));
  });

  test('deux âges et deux communes : « non évaluable », pas d\'erreur',
      () async {
    final body = await traiter(
        'Deux voisins, 61 ans et 34 ans, à Rioz et à Vesoul.',
        ref: reference);
    final explication = (body['risque'] as Map)['explication'] as String;
    expect(explication, startsWith('Non évaluable'));
  });

  test('sans référence : aucun rapport, donc aucun bouton', () async {
    final body = await traiter('Une infirmière de 61 ans, à Rioz, témoigne.');
    expect(body['risque'], isNull);
  });

  test('l\'aperçu ne porte pas l\'explication (seul le résultat l\'affiche)',
      () async {
    final handler = buildHandler(
        redactService: RedactService(_Echo(), reference: reference),
        webDirectory: web);
    final r = await handler(Request('POST', Uri.parse('http://l/api/apercu'),
        headers: {'host': '127.0.0.1', 'content-type': 'application/json'},
        body: jsonEncode(
            {'text': 'Elle habite à Rioz.', 'instruction': 'Résume.'})));
    final body = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
    expect(body['risque'], isNotNull);
    expect((body['risque'] as Map).containsKey('explication'), isFalse);
  });

  test('page : bouton « Expliquer », texte posé par textContent', () {
    final html = File('web/index.html').readAsStringSync();
    final debut = html.indexOf('function renderRisque(');
    final bloc = html.substring(debut, html.indexOf('async function', debut));
    expect(bloc, contains("bouton.textContent = 'Expliquer'"));
    expect(bloc, contains('texte.textContent = r.explication'));
    expect(bloc, isNot(contains(RegExp(r'innerHTML[^\n]*explication'))));
    expect(bloc, isNot(contains('console.')));
    expect(bloc, isNot(contains('fetch(')));
  });
}
