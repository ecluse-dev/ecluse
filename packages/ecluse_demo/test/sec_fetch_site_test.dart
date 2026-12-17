import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-690 (proposition 3 de P2-677, décision 159) : les deux téléchargements
/// de la session (`/api/dossier-preuve`, `/api/export`) refusent une requête
/// que le navigateur marque `Sec-Fetch-Site: cross-site`.
///
/// Pourquoi : un lien ou une balise d'une page tierce peut déclencher ces
/// `GET` sans `Origin` ; la page ne lit rien, mais le téléchargement part
/// quand même. `same-origin` (la page de la démo) et l'absence de l'en-tête
/// (`curl`, navigateur ancien) restent servis.
///
/// Données synthétiques : documents d'exemple de la démo, client simulé.
void main() {
  late Directory web;
  late Handler h;

  setUp(() async {
    web = Directory.systemTemp.createTempSync('ecluse_demo_sec_fetch_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    final service =
        RedactService(const ClientSimule(), audit: SessionAudit(simulee: true));
    for (final s in exemplesMedicoSocial) {
      await service.process(s.text, instruction: s.instruction);
    }
    h = buildHandler(redactService: service, webDirectory: web);
  });

  tearDown(() => web.deleteSync(recursive: true));

  Future<Response> get(String chemin, [String? secFetchSite]) =>
      Future.sync(() => h(Request(
            'GET',
            Uri.parse('http://localhost/$chemin'),
            headers: {if (secFetchSite != null) 'sec-fetch-site': secFetchSite},
          )));

  for (final chemin in ['api/dossier-preuve', 'api/export?format=md']) {
    test('$chemin : cross-site -> 403, message fixe', () async {
      final r = await get(chemin, 'cross-site');
      expect(r.statusCode, 403);
      final corps = await r.readAsString();
      expect(corps, isNot(contains('cross-site')));
      expect(r.headers['content-disposition'], isNull);
    });

    test('$chemin : casse indifférente (Cross-Site) -> 403', () async {
      expect((await get(chemin, 'Cross-Site')).statusCode, 403);
    });

    test('$chemin : same-origin -> 200', () async {
      expect((await get(chemin, 'same-origin')).statusCode, 200);
    });

    test('$chemin : sans en-tête -> 200', () async {
      expect((await get(chemin)).statusCode, 200);
    });
  }

  test('une autre route GET n\'est pas concernée', () async {
    expect((await get('api/etat', 'cross-site')).statusCode, 200);
  });
}
