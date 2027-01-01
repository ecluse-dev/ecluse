import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// P2-433 : durcissements des deux serveurs locaux (démo et sas). Aucun de
/// ces points n'est atteignable par une page d'une autre origine ; ils
/// alignent les deux serveurs et ferment des voies pour un processus local.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  late Directory web;
  late Handler demo;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_p2_433_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    demo =
        buildHandler(redactService: RedactService(_Echo()), webDirectory: web);
  });

  tearDown(() {
    if (web.existsSync()) web.deleteSync(recursive: true);
  });

  group('1. en-tête Host absent refusé', () {
    test('démo : GET sans Host -> 403', () async {
      final r = await demo(Request('GET', Uri.parse('http://localhost/')));
      expect(r.statusCode, 403);
    });

    test('démo : POST sans Host -> 403, rien de traité', () async {
      final r = await demo(Request(
        'POST',
        Uri.parse('http://localhost/api/process'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'text': 'M. Jean Dupont', 'instruction': 'x'}),
      ));
      expect(r.statusCode, 403);
    });

    test('démo : Host localhost accepté', () async {
      final r = await demo(Request('GET', Uri.parse('http://localhost/'),
          headers: {'host': 'localhost:8080'}));
      expect(r.statusCode, 200);
    });

    test('sas : POST sans Host -> 403', () async {
      final r = await buildSasHandler()(Request(
        'POST',
        Uri.parse('http://127.0.0.1:8787/v1/redact'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'session': 's', 'text': 'M. Jean Dupont'}),
      ));
      expect(r.statusCode, 403);
    });
  });

  group('2. corps du sas borné', () {
    Request sas(Object body, {Map<String, String> extra = const {}}) => Request(
          'POST',
          Uri.parse('http://127.0.0.1:8787/v1/redact'),
          headers: {
            'content-type': 'application/json',
            'host': '127.0.0.1:8787',
            ...extra,
          },
          body: body,
        );

    test('corps de plus de 8 Mio -> 413', () async {
      final r = await buildSasHandler()(
          sas(jsonEncode({'session': 's', 'text': 'a' * ((8 << 20) + 1)})));
      expect(r.statusCode, 413);
    });

    test('flux de 64 Mio sans longueur annoncée : lecture interrompue',
        () async {
      var envoyes = 0;
      Stream<List<int>> flux() async* {
        yield utf8.encode('{"session":"s","text":"');
        final bloc = List<int>.filled(1 << 16, 0x61);
        while (envoyes < (64 << 20)) {
          envoyes += bloc.length;
          yield bloc;
        }
        // Jamais fermé : sans plafond, le corps entier est lu puis refusé
        // comme JSON invalide, sans être masqué.
      }

      final r = await buildSasHandler()(sas(flux()));
      expect(r.statusCode, 413);
      expect(envoyes, lessThan(64 << 20));
    });

    test('longueur annoncée trop grande -> 413 sans lecture', () async {
      var lu = false;
      Stream<List<int>> flux() async* {
        lu = true;
        yield utf8.encode('{}');
      }

      final r = await buildSasHandler()(
          sas(flux(), extra: {'content-length': '${(8 << 20) + 1}'}));
      expect(r.statusCode, 413);
      expect(lu, isFalse);
    });

    test('corps ordinaire toujours traité', () async {
      final r = await buildSasHandler()(
          sas(jsonEncode({'session': 's', 'text': 'M. Jean Dupont est là.'})));
      expect(r.statusCode, 200);
      expect(await r.readAsString(), contains('[NOM_1]'));
    });
  });

  group('3. en-têtes de la page', () {
    test('index.html : X-Frame-Options et CSP frame-ancestors', () async {
      final r = await demo(Request('GET', Uri.parse('http://localhost/'),
          headers: {'host': 'localhost'}));
      expect(r.statusCode, 200);
      expect(r.headers['x-frame-options'], 'DENY');
      expect(r.headers['content-security-policy'],
          contains("frame-ancestors 'none'"));
      expect(r.headers['x-content-type-options'], 'nosniff');
    });
  });

  group('4. erreur 500 sans chemin local', () {
    test('index.html absent : message générique', () async {
      File('${web.path}/index.html').deleteSync();
      final r = await demo(Request('GET', Uri.parse('http://localhost/'),
          headers: {'host': 'localhost'}));
      expect(r.statusCode, 500);
      final corps = await r.readAsString();
      expect(corps, isNot(contains(web.path)));
      expect(corps, isNot(contains('ecluse_p2_433_')));
    });
  });

  group('5. corps de la démo lu dans un tampon d\'octets', () {
    test('corps de 1,4 Mio sous le plafond : traité', () async {
      final r = await demo(Request(
        'POST',
        Uri.parse('http://localhost/api/process'),
        headers: {'content-type': 'application/json', 'host': 'localhost'},
        // Trois octets par caractère : la borne de 500 000 caractères
        // (P2-797) reste respectée.
        body: jsonEncode({'text': '€' * 500000, 'instruction': 'x'}),
      ));
      expect(r.statusCode, 200);
      // Environ 40 s sur 2 cœurs, avant comme après P2-1505. Avant, l'analyse
      // bloquait aussi le minuteur du test : la limite de 30 s ne s'appliquait
      // pas.
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  group('6. fichier temporaire de LlmSettingsStore.save', () {
    late Directory dir;
    late File fichier;
    late LlmSettingsStore store;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('ecluse_p2_433_save_');
      fichier = File('${dir.path}/ecluse_llms.local.json');
      store = LlmSettingsStore(
          file: fichier, env: const {'ECLUSE_OLLAMA_MODEL': 'm'})
        ..load();
    });

    tearDown(() => dir.deleteSync(recursive: true));

    test('un « .tmp » existant au nom prévisible n\'est pas touché', () {
      final piege = File('${fichier.path}.tmp')..writeAsStringSync('AUTRE');
      store.save(store.settings);
      expect(piege.readAsStringSync(), 'AUTRE');
      expect(
          jsonDecode(fichier.readAsStringSync()), isA<Map<String, dynamic>>());
    });

    test('un lien « .tmp » vers un autre fichier n\'est pas suivi', () {
      final cible = File('${dir.path}/cible.txt')..writeAsStringSync('INTACT');
      Link('${fichier.path}.tmp').createSync(cible.path);
      store.save(store.settings);
      expect(cible.readAsStringSync(), 'INTACT');
      expect(FileSystemEntity.isLinkSync(fichier.path), isFalse);
    }, skip: Platform.isWindows ? 'liens symboliques' : false);

    test('aucun fichier temporaire laissé dans le dossier', () {
      store.save(store.settings);
      final restes = dir
          .listSync()
          .map((e) => e.uri.pathSegments.lastWhere((s) => s.isNotEmpty))
          .where((n) => n != 'ecluse_llms.local.json');
      expect(restes, isEmpty);
    });
  });
}
