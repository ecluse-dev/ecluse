import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-797 (choix D2 de `agent/specs/P2-791.md`) : la démo et le sas refusent
/// tout texte de plus de 500 000 caractères, avec un motif fixe. Sans borne,
/// un texte de 2 millions de caractères occupe le moteur près de 30 s et bloque
/// le serveur pour tout le monde. Données synthétiques.
final class _Espion implements LlmClient {
  int appels = 0;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    return 'ok';
  }
}

/// Texte d'exactement [n] caractères, qui commence par un nom : un message de
/// refus qui recopierait un extrait le montrerait.
String _texte(int n) =>
    'M. Jean Dupont est là. ${'a ' * (n ~/ 2)}'.substring(0, n);

void main() {
  test('aide de test : longueur exacte', () {
    expect(_texte(500000).length, 500000);
    expect(_texte(500001).length, 500001);
  });

  late Directory web;
  late SessionAudit audit;
  late RedactService service;
  late _Espion llm;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_borne_texte_');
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

  List<Map<String, dynamic>> journal() => [
        for (final l in const LineSplitter().convert(audit.journalJsonl()))
          jsonDecode(l) as Map<String, dynamic>,
      ];

  void verifieRefusJournalise() {
    final e = journal().single;
    expect(e['op'], 'ingest_refused');
    expect(e['reason'], 'too_large');
    expect(audit.journalJsonl(), isNot(contains('Dupont')));
  }

  for (final route in ['api/process', 'api/apercu']) {
    group('démo, $route', () {
      test('texte de 500 001 caractères : refus fixe, journalisé', () async {
        final (code, r) = await poste(
            route, {'text': _texte(500001), 'instruction': 'Résume.'});
        expect(code, 413);
        expect(r, {'error': messageTexteTropLong});
        expect(llm.appels, 0);
        verifieRefusJournalise();
      });

      test('consigne de 500 001 caractères : même refus', () async {
        final (code, r) = await poste(
            route, {'text': 'Texte court.', 'instruction': _texte(500001)});
        expect(code, 413);
        expect(r, {'error': messageTexteTropLong});
        expect(llm.appels, 0);
        verifieRefusJournalise();
      });

      test('corps au-delà de 2 Mio : refus journalisé aussi', () async {
        final (code, _) = await poste(
            route, {'text': _texte(3 << 20), 'instruction': 'Résume.'});
        expect(code, 413);
        expect(llm.appels, 0);
        verifieRefusJournalise();
      });

      test('texte de 500 000 caractères : traité', () async {
        final (code, r) = await poste(
            route, {'text': _texte(500000), 'instruction': 'Résume.'});
        expect(code, 200);
        expect(r['error'], isNull);
        expect(journal().where((e) => e['op'] == 'ingest_refused'), isEmpty);
        // Plus de 30 s sur une machine chargée. Avant P2-1505, l'analyse
        // bloquait aussi le minuteur du test : la limite ne s'appliquait pas.
      }, timeout: const Timeout(Duration(minutes: 3)));
    });
  }

  test('démo : un envoi trop long ne consomme pas l\'aperçu en attente',
      () async {
    const texte = 'M. Jean Dupont est là.';
    final (_, a) =
        await poste('api/apercu', {'text': texte, 'instruction': 'Résume.'});
    final id = a['apercuId'] as String;
    final (code, _) = await poste('api/process',
        {'text': _texte(500001), 'instruction': 'Résume.', 'apercuId': id});
    expect(code, 413);
    final (ok, r) = await poste('api/process',
        {'text': texte, 'instruction': 'Résume.', 'apercuId': id});
    expect(ok, 200);
    expect(r['error'], isNull);
  });

  test('le message dit la borne et quoi faire', () {
    expect(messageTexteTropLong, contains('500 000 caractères'));
    expect(messageTexteTropLong, contains('plusieurs parties'));
  });

  group('sas', () {
    Future<Response> sas(Handler h, String route, String text) async =>
        h(Request('POST', Uri.parse('http://127.0.0.1:8787/v1/$route'),
            headers: {
              'content-type': 'application/json',
              'host': '127.0.0.1:8787'
            },
            body: jsonEncode({'session': 's', 'text': text})));

    test('texte de 500 001 caractères : 413, motif fixe, aucune session',
        () async {
      final store = SasStore();
      final r =
          await sas(buildSasHandler(store: store), 'redact', _texte(500001));
      expect(r.statusCode, 413);
      expect(await r.readAsString(), messageTexteTropLong);
      expect(store.existing('s'), isNull);
    });

    test('texte de 500 000 caractères : masqué', () async {
      final r = await sas(buildSasHandler(), 'redact', _texte(500000));
      expect(r.statusCode, 200);
      expect(await r.readAsString(), contains('[NOM_1]'));
    });

    test('restauration : aucun masquage, pas de borne ajoutée', () async {
      final r = await sas(buildSasHandler(), 'restore', _texte(500001));
      expect(r.statusCode, 200);
    });
  });
}
