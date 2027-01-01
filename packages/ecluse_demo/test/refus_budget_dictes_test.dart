// Ces refus se calculent en quelques secondes au repos, mais la borne de 30 s
// par défaut a coupé la CI quatre fois sur une machine chargée. Aucun de ces
// tests ne mesure le temps.
@Timeout(Duration(minutes: 3))
library;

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

    // La consigne est masquée dès la vérification (P2-1718).
    test('consigne trop lourde à la vérification : même refus, rien gardé',
        () async {
      verifieRefus(
          await poste('api/apercu', {'text': _leger, 'instruction': _lourd}));
      expect(service.apercus.taille, 0);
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

  // P2-807 (constat A de `agent/specs/P2-804.md`) : la session était ouverte
  // avant la détection, et chaque refus pouvait effacer la table d'une autre.
  group('sas, refus de budget et sessions', () {
    Future<Response> appelle(Handler h, String route, String id, String text) =>
        Future.value(
            h(Request('POST', Uri.parse('http://127.0.0.1:8787/v1/$route'),
                headers: {
                  'content-type': 'application/json',
                  'host': '127.0.0.1:8787',
                },
                body: jsonEncode({'session': id, 'text': text}))));

    test('plus de refus que de sessions gardées : aucune table perdue',
        () async {
      // Deux sessions et trois refus au lieu de 64 et 65 : chaque refus coûte
      // le budget entier, 65 durent plus de quatre minutes.
      final store = SasStore(maxSessions: 2);
      final h = buildSasHandler(store: store);
      // Le sas est plein : toute session de plus en effacerait une.
      for (var i = 0; i < store.maxSessions; i++) {
        expect(
            (await appelle(h, 'redact', 'vivante-$i', _leger)).statusCode, 200);
      }
      for (var i = 0; i <= store.maxSessions; i++) {
        final r = await appelle(h, 'redact', 'refusee-$i', _lourd);
        expect(r.statusCode, 413);
        expect(await r.readAsString(), TexteTropLourdException.message);
        expect(store.existing('refusee-$i'), isNull);
      }
      for (var i = 0; i < store.maxSessions; i++) {
        final r = await appelle(h, 'restore', 'vivante-$i', '[NOM_1]');
        expect(await r.readAsString(), contains('Jean Dupont'));
      }
    });

    test('refus de taille et de budget : même effet sur les sessions',
        () async {
      for (final refuse in ['a' * (maxCaracteresTexte + 1), _lourd]) {
        final store = SasStore(maxSessions: 1);
        final h = buildSasHandler(store: store);
        await appelle(h, 'redact', 'A', _leger);
        expect((await appelle(h, 'redact', 'B', refuse)).statusCode, 413);
        expect(store.existing('A'), isNotNull);
        expect(store.existing('B'), isNull);
      }
    });

    test('deux premiers prompts simultanés : une seule table', () async {
      // La session n'est ouverte qu'après la détection : les deux prompts
      // doivent quand même partager leurs jetons.
      final h = buildSasHandler(store: SasStore());
      final textes = await Future.wait([
        for (final nom in ['Claire Martin', 'Sophie Bernard'])
          appelle(h, 'redact', 's', 'Mme $nom est là.')
              .then((r) => r.readAsString()),
      ]);
      expect(textes.join(), allOf(contains('[NOM_1]'), contains('[NOM_2]')));
      final r = await appelle(h, 'restore', 's', '[NOM_1] [NOM_2]');
      expect(await r.readAsString(),
          allOf(contains('Claire Martin'), contains('Sophie Bernard')));
    });

    test('session vivante : protégée de l\'expiration pendant la détection',
        () async {
      // Horloge virtuelle : la détection du second prompt commence à 59 min et
      // finit à 61 min. La session servait, elle ne doit pas être effacée.
      var minutes = 0;
      final store = SasStore(
          maintenant: () => DateTime.utc(2026).add(Duration(minutes: minutes)));
      await store.redact('s', _leger);
      minutes = 59;
      final second = store.redact('s', 'Mme Claire Martin est là.');
      minutes = 61;
      expect((await second).text, contains('[NOM_2]'));
    });
  });
}
