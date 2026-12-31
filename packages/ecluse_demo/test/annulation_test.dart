import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// P2-1506 : annuler une analyse longue. Données synthétiques.
final class _Compte implements LlmClient {
  int appels = 0;
  Completer<void>? retenue;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    await retenue?.future;
    return maskedText;
  }
}

/// Assez long pour que l'annulation arrive en pleine analyse.
final _long =
    'Ensuite Mme Claire Martin a vu la porte, puis Paul Durand est parti. ' *
        600;

const _id = '0123456789abcdef0123456789abcdef';

void main() {
  late SessionAudit audit;
  late RedactService service;
  late _Compte llm;
  late Handler handler;

  setUp(() {
    audit = SessionAudit(simulee: false);
    llm = _Compte();
    service = RedactService(llm, audit: audit);
    final web = Directory.systemTemp.createTempSync('ecluse_demo_annule_');
    addTearDown(() => web.deleteSync(recursive: true));
    handler = buildHandler(redactService: service, webDirectory: web);
  });

  tearDown(() => service.apercus.fermerTout());

  Future<Response> post(String chemin, Map<String, Object> corps,
          {Map<String, String> entetes = const {}}) async =>
      handler(Request('POST', Uri.parse('http://localhost/$chemin'),
          headers: {
            'content-type': 'application/json',
            'host': 'localhost',
            ...entetes,
          },
          body: jsonEncode(corps)));

  Future<Map<String, Object?>> lu(Response r) async =>
      jsonDecode(await r.readAsString()) as Map<String, Object?>;

  Future<bool> annulable() async =>
      (await lu(await post('api/annulable', {'id': _id})))['annulable'] == true;

  Future<void> attendsAnnulable() async {
    final fin = DateTime.now().add(const Duration(seconds: 20));
    while (!await annulable()) {
      expect(DateTime.now().isBefore(fin), isTrue, reason: 'jamais annulable');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Map<String, Object> demande([String? texte]) => {
        'text': texte ?? _long,
        'instruction': 'Résume.',
        'annulationId': _id,
      };

  List<String> operations() => [
        for (final l in const LineSplitter().convert(audit.journalJsonl()))
          (jsonDecode(l) as Map<String, Object?>)['op']! as String
      ];

  for (final chemin in ['api/process', 'api/apercu']) {
    test('$chemin annulé : ni appel au LLM ni dossier, un refus journalisé',
        () async {
      final reponse = post(chemin, demande());
      await attendsAnnulable();
      expect((await lu(await post('api/annuler', {'id': _id})))['annulee'],
          isTrue);
      final corps = await lu(await reponse);
      expect(
          corps, {'error': 'Analyse annulée : rien n\'a été envoyé à l\'IA.'});
      expect(llm.appels, 0);
      expect(service.apercus.taille, 0);
      expect(operations(), ['ingest_refused']);
      expect(await annulable(), isFalse);
      // La place d'analyse est rendue.
      for (var i = 0; i < 2; i++) {
        final r = await post(
            chemin, {'text': 'Mme Claire Martin.', 'instruction': 'Résume.'});
        expect((await lu(r))['error'], isNull);
      }
    });
  }

  test('envoi d\'un aperçu : plus rien à analyser, pas annulable', () async {
    final apercu = await lu(await post('api/apercu',
        {'text': 'Mme Claire Martin.', 'instruction': 'Résume.'}));
    llm.retenue = Completer<void>();
    final reponse = post('api/process', {
      ...demande('Mme Claire Martin.'),
      'apercuId': apercu['apercuId']!,
    });
    while (llm.appels == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(await annulable(), isFalse);
    llm.retenue!.complete();
    expect((await lu(await reponse))['restoredText'], 'Mme Claire Martin.');
    expect(operations(), isNot(contains('ingest_refused')));
  });

  test('envoi commencé : plus annulable, et la réponse arrive', () async {
    llm.retenue = Completer<void>();
    final reponse = post('api/process', demande('Mme Claire Martin.'));
    while (llm.appels == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(await annulable(), isFalse);
    expect(
        (await lu(await post('api/annuler', {'id': _id})))['annulee'], isFalse);
    llm.retenue!.complete();
    expect((await lu(await reponse))['restoredText'], 'Mme Claire Martin.');
    expect(operations(), isNot(contains('ingest_refused')));
  });

  test('identifiant illisible : refusé, sans être répété', () async {
    for (final chemin in ['api/annuler', 'api/annulable']) {
      final r = await post(chemin, {'id': 'Claire Martin'});
      expect(r.statusCode, 400);
      expect(await r.readAsString(), isNot(contains('Claire')));
    }
    final r = await post('api/process',
        {'text': 'x', 'instruction': 'y', 'annulationId': 'Claire Martin'});
    expect(r.statusCode, 400);
    expect(llm.appels, 0);
  });

  test('annuler depuis une autre origine est refusé', () async {
    final r = await post('api/annuler', {'id': _id},
        entetes: {'origin': 'http://evil.example'});
    expect(r.statusCode, 403);
  });
}
