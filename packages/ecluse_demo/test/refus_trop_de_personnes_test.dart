import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-1389 : au-delà de 999 personnes, la démo rend un refus explicite au lieu
/// d'une « Erreur interne » (règle 4). Noms inventés, engendrés par syllabes.
final class _Espion implements LlmClient {
  int appels = 0;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    return 'ok';
  }
}

final class _Capture implements Stdout {
  final StringBuffer tampon = StringBuffer();

  @override
  void writeln([Object? object = '']) => tampon.writeln(object);

  @override
  void write(Object? object) => tampon.write(object);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// [n] personnes distinctes.
String _personnes(int n) {
  const s = ['ba', 'do', 'fi', 'gu', 'ke', 'mo', 'ni', 'pa', 'ru', 'ti'];
  String mot(int k) =>
      'Ser${s[k ~/ 100 % 10]}${s[k ~/ 10 % 10]}${s[k % 10]}lmi';
  return [for (var k = 0; k < n; k++) 'M. ${mot(k)} est venu.'].join('\n');
}

void main() {
  late Directory web;
  late SessionAudit audit;
  late RedactService service;
  late _Espion llm;
  late Handler handler;
  late _Capture console;

  late EcluseReference reference;

  setUpAll(() async {
    reference =
        EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await reference.preload();
  });

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_tableau_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    audit = SessionAudit(simulee: false);
    llm = _Espion();
    service = RedactService(llm,
        reference: reference, audit: audit, numerotationDecalee: Random(1389));
    handler = buildHandler(redactService: service, webDirectory: web);
    console = _Capture();
  });

  tearDown(() {
    service.apercus.fermerTout();
    web.deleteSync(recursive: true);
  });

  Future<(int, Map<String, dynamic>)> poste(
      String route, Map<String, Object> corps) async {
    late Response r;
    late String recu;
    await IOOverrides.runZoned(() async {
      r = await handler(Request('POST', Uri.parse('http://localhost/$route'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode(corps)));
      recu = await r.readAsString();
    }, stdout: () => console, stderr: () => console);
    return (r.statusCode, jsonDecode(recu) as Map<String, dynamic>);
  }

  for (final route in ['api/process', 'api/apercu']) {
    test('$route : 999 personnes acceptées, 1 000 refusées', () async {
      final (ok, _) = await poste(
          route, {'text': _personnes(999), 'instruction': 'Résume.'});
      expect(ok, 200);
      final appels = llm.appels;
      final (code, recu) = await poste(
          route, {'text': _personnes(1000), 'instruction': 'Résume.'});
      expect(code, 413);
      expect(recu, {'error': messageTropDePersonnes});
      expect(llm.appels, appels);
      final journal = audit.journalJsonl();
      expect(const LineSplitter().convert(journal).last, contains('too_large'));
      expect('${console.tampon}$journal', isNot(contains('Serba')));
    });
  }
}
