import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-795 (`agent/specs/P2-791.md`, étape T2) : un texte qui dépasse le budget
/// des nombres dictés est refusé par la démo et le sas avec un motif lisible,
/// au lieu d'une « Erreur interne ». Sans chronomètre. Données synthétiques.
final class _Espion implements LlmClient {
  int appels = 0;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    return 'ok';
  }
}

/// Texte hostile de la spec P2-791 (« contournement »), raccourci à ce qui
/// suffit pour dépasser le budget. Il commence par un nom : un refus qui
/// recopierait un extrait le montrerait.
final String _lourd = 'M. Jean Dupont est là. ${'dossier dix cinquante quatre '
    'vingt neuf quatre vingt deux quatre vingt seize huit praticien zéro '
    'huit cinq zéro cinq deux quatre six deux; ' * 300}';

const String _leger = 'M. Jean Dupont est là.';

void main() {
  late Directory web;
  late SessionAudit audit;
  late RedactService service;
  late _Espion llm;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_budget_dictes_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    audit = SessionAudit(simulee: false);
    llm = _Espion();
    service = RedactService(llm, audit: audit);
    handler = buildHandler(redactService: service, webDirectory: web);
  });

  tearDown(() {
    service.apercus.fermerTout();
    web.deleteSync(recursive: true);
  });

  Future<(int, Map<String, dynamic>)> poste(
      String route, Map<String, Object> corps) async {
    final r = await handler(Request(
        'POST', Uri.parse('http://localhost/$route'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(corps)));
    return (
      r.statusCode,
      jsonDecode(await r.readAsString()) as Map<String, dynamic>
    );
  }

  /// Refus fixe (l'égalité exclut tout extrait), rien d'envoyé, et un seul
  /// refus `too_large` au journal, sans valeur du texte.
  void verifieRefus((int, Map<String, dynamic>) reponse) {
    final (code, r) = reponse;
    expect(code, 413);
    expect(r, {'error': TexteTropLourdException.message});
    expect(llm.appels, 0);
    final refus = [
      for (final l in const LineSplitter().convert(audit.journalJsonl()))
        jsonDecode(l) as Map<String, dynamic>,
    ].where((e) => e['op'] == 'ingest_refused');
    expect(refus.single['reason'], 'too_large');
    expect(audit.journalJsonl(), isNot(contains('Dupont')));
    expect(audit.journalJsonl(), isNot(contains('praticien')));
  }

  group('démo', () {
    for (final route in ['api/process', 'api/apercu']) {
      test('$route, texte trop lourd : refus lisible, journalisé', () async {
        verifieRefus(
            await poste(route, {'text': _lourd, 'instruction': 'Résume.'}));
      });
    }

    test('consigne trop lourde : même refus, rien d\'envoyé', () async {
      verifieRefus(
          await poste('api/process', {'text': _leger, 'instruction': _lourd}));
    });

    test('consigne trop lourde après un aperçu : même refus, dossier fermé',
        () async {
      final (_, a) =
          await poste('api/apercu', {'text': _leger, 'instruction': 'Résume.'});
      final id = a['apercuId'] as String;
      verifieRefus(await poste('api/process',
          {'text': _leger, 'instruction': _lourd, 'apercuId': id}));
      // Usage unique, comme après tout refus : on refait l'aperçu.
      expect(service.apercus.consulte(id), isNull);
    });
  });

  test('sas : 413 au motif fixe, table de la session inchangée', () async {
    final store = SasStore();
    final h = buildSasHandler(store: store);
    Future<Response> redact(String text) async =>
        h(Request('POST', Uri.parse('http://127.0.0.1:8787/v1/redact'),
            headers: {
              'content-type': 'application/json',
              'host': '127.0.0.1:8787',
            },
            body: jsonEncode({'session': 's', 'text': text})));

    expect(await (await redact(_leger)).readAsString(), contains('[NOM_1]'));

    final r = await redact('Mme Claire Martin. $_lourd');
    expect(r.statusCode, 413);
    expect(await r.readAsString(), TexteTropLourdException.message);

    // La personne du texte refusé n'a reçu aucun jeton.
    final apres = await redact('Mme Sophie Bernard est là.');
    expect(await apres.readAsString(), contains('[NOM_2]'));
  });
}
