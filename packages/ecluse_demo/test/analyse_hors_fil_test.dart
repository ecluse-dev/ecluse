import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart' show DecisionApercu;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// P2-1505 : l'analyse sort du fil du serveur. Données synthétiques.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

/// Ne répond que lorsqu'on le lui dit.
final class _Retenu implements LlmClient {
  final Completer<void> liberer = Completer<void>();
  int appels = 0;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    await liberer.future;
    return maskedText;
  }
}

/// Prose de [longueur] caractères en mots inventés, noms repris d'une liste.
String _prose(int longueur) {
  final hasard = Random(1505);
  const syllabes = [
    'va',
    'lo',
    'ri',
    'ren',
    'zor',
    'bel',
    'quo',
    'vau',
    'tar',
    'pa',
    'dur',
    'el'
  ];
  String mot() =>
      List.generate(3, (_) => syllabes[hasard.nextInt(syllabes.length)]).join();
  String majuscule(String m) => m[0].toUpperCase() + m.substring(1);
  final noms = [
    for (var i = 0; i < 150; i++) '${majuscule(mot())} ${majuscule(mot())}'
  ];
  final mots = [for (var i = 0; i < 4000; i++) mot()];
  String m() => mots[hasard.nextInt(mots.length)];
  final b = StringBuffer();
  while (b.length < longueur) {
    b.write('Ensuite Mme ${noms[hasard.nextInt(noms.length)]} a vu le ${m()} '
        'à la ${m()}, puis son ${m()} et la ${m()} sont partis vers le ${m()} '
        'du ${m()}. ');
  }
  return b.toString().substring(0, longueur);
}

void main() {
  late SessionAudit audit;
  late RedactService service;

  setUp(() {
    audit = SessionAudit(simulee: false);
    service = RedactService(_Echo(), audit: audit);
  });

  tearDown(() => service.apercus.fermerTout());

  for (final (nom, analyse) in <(String, Future<void> Function())>[
    (
      'à l\'aperçu',
      () => service.propose(_prose(48000), instruction: 'Résume.')
    ),
    (
      'à l\'envoi',
      () => service.process(_prose(48000), instruction: 'Résume.')
    ),
  ]) {
    test('$nom, le fil du serveur reste disponible', () async {
      // Critère relatif, sans seuil d'horloge : le plus long silence du fil
      // principal reste sous la moitié de la durée de l'analyse. Sur ce fil,
      // l'analyse en faisait l'essentiel.
      final chrono = Stopwatch()..start();
      var dernier = 0;
      var silence = 0;
      void note() {
        final t = chrono.elapsedMicroseconds;
        if (t - dernier > silence) silence = t - dernier;
        dernier = t;
      }

      final battement =
          Timer.periodic(const Duration(milliseconds: 5), (_) => note());
      await analyse();
      note();
      battement.cancel();
      expect(silence, lessThan(chrono.elapsedMicroseconds ~/ 2));
    });
  }

  test('une troisième analyse est refusée, et le refus journalisé', () async {
    final issues = await Future.wait([
      for (var i = 0; i < 3; i++)
        service
            .propose('Mme Claire Martin est venue.', instruction: 'Résume.')
            .then<Object>((a) => a, onError: (Object e) => e),
    ]);
    expect(issues.whereType<AnalyseOccupeeException>(), hasLength(1));
    expect(issues.whereType<ApercuPropose>(), hasLength(2));
    expect(audit.journalJsonl(), contains('ingest_refused'));
    // La place est rendue : l'analyse suivante passe.
    await service.propose('Mme Claire Martin est venue.',
        instruction: 'Résume.');
  });

  test('attendre le LLM n\'occupe pas une place d\'analyse', () async {
    final llm = _Retenu();
    final s = RedactService(llm);
    addTearDown(s.apercus.fermerTout);
    final envois = [
      for (var i = 0; i < 2; i++)
        s.process('Mme Claire Martin est venue.', instruction: 'Résume.'),
    ];
    while (llm.appels < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await s.propose('Mme Claire Martin est venue.', instruction: 'Résume.');
    llm.liberer.complete();
    for (final r in await Future.wait(envois)) {
      expect(r.restoredText, 'Mme Claire Martin est venue.');
    }
  });

  test('HTTP : /api/etat répond pendant l\'analyse, la 3e reçoit 429',
      () async {
    final web = Directory.systemTemp.createTempSync('ecluse_demo_fil_');
    addTearDown(() => web.deleteSync(recursive: true));
    final handler = buildHandler(redactService: service, webDirectory: web);
    Future<Response> apercu() async =>
        handler(Request('POST', Uri.parse('http://localhost/api/apercu'),
            headers: {'content-type': 'application/json', 'host': 'localhost'},
            body: jsonEncode(
                {'text': _prose(48000), 'instruction': 'Résume le cas.'})));

    var finies = 0;
    final longues = [
      for (var i = 0; i < 2; i++)
        apercu().then((r) {
          finies++;
          return r;
        }),
    ];
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final etat = await handler(Request(
        'GET', Uri.parse('http://localhost/api/etat'),
        headers: {'host': 'localhost'}));
    expect(etat.statusCode, 200);
    expect(finies, 0, reason: 'les analyses doivent être encore en cours');

    final refus = await apercu();
    expect(refus.statusCode, 429);
    expect(await refus.readAsString(), contains('rien n\'a été envoyé'));
    for (final r in await Future.wait(longues)) {
      expect(r.statusCode, 200);
    }
  });

  test('fermer un aperçu arrête son fil : plus rien ne s\'y applique',
      () async {
    final a = await service.propose('Mme Claire Martin est venue.',
        instruction: 'Résume.');
    final fil = service.apercus.consulte(a.apercuId)!.dossier;
    service.apercus.fermerTout();
    expect(fil.estFerme, isTrue);
    await expectLater(service.risqueApercu(a.apercuId, const DecisionApercu()),
        throwsA(isA<Exception>()));
  });
}
