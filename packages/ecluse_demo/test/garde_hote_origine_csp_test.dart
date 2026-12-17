import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

/// P2-664 : les cas 7, 14 et 17 de la mesure P2-662, rejoués sur de vrais
/// serveurs HTTP en boucle locale (le port de `Host` et l'`Origin` se
/// comparent au port d'écoute, que seul `shelf_io` fournit).
///
/// - cas 7 : `Host` de boucle avec un autre port → 403 (écart G) ;
/// - cas 14 : `Origin` étranger avec `application/json` → 403 (constat H) ;
/// - cas 17 : CSP de la page complète (constat I).
///
/// Données synthétiques : nom inventé, aucune valeur réelle.
final class _Echo implements LlmClient {
  int appels = 0;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    return maskedText;
  }
}

const _nom = 'Mme Odile Varnier-Testaud';

/// Envoie une requête HTTP brute à [port] et renvoie `(statut, en-têtes en
/// minuscules, corps)`. Une socket brute permet de poser `Host` et `Origin`
/// sans qu'un client HTTP les corrige.
Future<(int, Map<String, String>, String)> _brut(
  int port,
  String methode,
  String chemin,
  List<String> entetes, {
  String corps = '',
}) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  final octets = utf8.encode(corps);
  final requete = StringBuffer('$methode $chemin HTTP/1.1\r\n');
  for (final l in entetes) {
    requete.write('$l\r\n');
  }
  requete
    ..write('Content-Length: ${octets.length}\r\n')
    ..write('Connection: close\r\n\r\n');
  socket
    ..add(utf8.encode(requete.toString()))
    ..add(octets);
  await socket.flush();
  final reponse = await utf8.decoder
      .bind(socket)
      .join()
      .timeout(const Duration(seconds: 20));
  socket.destroy();
  final fin = reponse.indexOf('\r\n\r\n');
  final lignes = reponse.substring(0, fin).split('\r\n');
  final statut = int.parse(lignes.first.split(' ')[1]);
  final enTetes = <String, String>{
    for (final l in lignes.skip(1))
      l.substring(0, l.indexOf(':')).toLowerCase():
          l.substring(l.indexOf(':') + 1).trim(),
  };
  return (statut, enTetes, reponse.substring(fin + 4));
}

void main() {
  late Directory web;
  late HttpServer demo;
  late HttpServer sas;
  late _Echo llm;

  setUp(() async {
    web = Directory.systemTemp.createTempSync('ecluse_p2_664_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    llm = _Echo();
    demo = await shelf_io.serve(
      buildHandler(redactService: RedactService(llm), webDirectory: web),
      InternetAddress.loopbackIPv4,
      0,
    );
    sas = await shelf_io.serve(
      buildSasHandler(),
      InternetAddress.loopbackIPv4,
      0,
    );
  });

  tearDown(() async {
    await demo.close(force: true);
    await sas.close(force: true);
    web.deleteSync(recursive: true);
  });

  Future<(int, Map<String, String>, String)> postDemo(
    List<String> entetes,
  ) =>
      _brut(
        demo.port,
        'POST',
        '/api/process',
        [...entetes, 'Content-Type: application/json'],
        corps: jsonEncode({'text': '$_nom est là.', 'instruction': 'Résume.'}),
      );

  Future<(int, Map<String, String>, String)> postSas(List<String> entetes) =>
      _brut(
        sas.port,
        'POST',
        '/v1/redact',
        [...entetes, 'Content-Type: application/json'],
        corps: jsonEncode({'session': 's1', 'text': '$_nom est là.'}),
      );

  void sansEcho(String corps) {
    expect(corps, isNot(contains('Varnier')));
    expect(corps, isNot(contains('evil')));
    expect(corps, isNot(contains('localhost')));
  }

  group('cas 7 : Host de boucle avec un autre port (écart G)', () {
    test('démo : POST avec le port d\'écoute -> 200', () async {
      final (statut, _, _) = await postDemo(['Host: 127.0.0.1:${demo.port}']);
      expect(statut, 200);
      expect(llm.appels, 1);
    });

    for (final autre in ['localhost:1', '127.0.0.1:9', '[::1]:1']) {
      test('démo : POST avec Host $autre -> 403, rien de traité', () async {
        final (statut, _, corps) = await postDemo(['Host: $autre']);
        expect(statut, 403);
        expect(llm.appels, 0);
        sansEcho(corps);
      });

      test('démo : GET /api/etat avec Host $autre -> 403', () async {
        final (statut, _, corps) =
            await _brut(demo.port, 'GET', '/api/etat', ['Host: $autre']);
        expect(statut, 403);
        sansEcho(corps);
      });
    }

    test(
        'démo : Host sans port (port 80) refusé, le port d\'écoute étant autre',
        () async {
      final (statut, _, _) = await postDemo(['Host: localhost']);
      expect(statut, 403);
      expect(llm.appels, 0);
    });

    test('démo : userinfo, suffixe ou virgule dans Host -> refus', () async {
      // Deux de ces formes sont refusées par `dart:io` (500 de `shelf_io`)
      // avant notre garde : l'essentiel est que rien ne soit traité ni
      // renvoyé.
      for (final h in [
        'localhost:${demo.port}@evil.example',
        'localhost:${demo.port}.evil.example',
        'localhost.evil.example:${demo.port}',
        'localhost:${demo.port},evil.example',
      ]) {
        final (statut, _, corps) = await postDemo(['Host: $h']);
        expect(statut, anyOf(403, 500), reason: 'forme ${h.length}');
        sansEcho(corps);
      }
      expect(llm.appels, 0);
    });
  });

  group('cas 14 : Origin étranger avec application/json (constat H)', () {
    String hote() => 'Host: 127.0.0.1:${demo.port}';

    for (final origine in [
      'http://evil.example',
      'null',
      'http://localhost:3000',
      'https://localhost:PORT',
      'http://localhost.evil.example:PORT',
      'http://127.0.0.1',
    ]) {
      test('démo : POST avec Origin $origine -> 403, rien de traité', () async {
        final o = origine.replaceAll('PORT', '${demo.port}');
        final (statut, enTetes, corps) = await postDemo([hote(), 'Origin: $o']);
        expect(statut, 403);
        expect(llm.appels, 0);
        sansEcho(corps);
        expect(enTetes.keys.where((k) => k.startsWith('access-control-')),
            isEmpty);
      });
    }

    test('démo : GET avec Origin étranger -> 403', () async {
      final (statut, _, corps) = await _brut(demo.port, 'GET', '/api/etat',
          [hote(), 'Origin: http://evil.example']);
      expect(statut, 403);
      sansEcho(corps);
    });

    for (final origine in [
      'http://127.0.0.1:PORT',
      'http://localhost:PORT',
    ]) {
      test('démo : Origin local $origine (page de même origine) -> 200',
          () async {
        final o = origine.replaceAll('PORT', '${demo.port}');
        final (statut, _, _) = await postDemo([hote(), 'Origin: $o']);
        expect(statut, 200);
        expect(llm.appels, 1);
      });
    }

    test('démo : sans Origin (curl, tests) -> 200', () async {
      final (statut, _, _) = await postDemo([hote()]);
      expect(statut, 200);
    });

    test('sas : Origin étranger ou null -> 403, rien de traité', () async {
      for (final o in [
        'http://evil.example',
        'null',
        'http://localhost:3000'
      ]) {
        final (statut, _, corps) =
            await postSas(['Host: 127.0.0.1:${sas.port}', 'Origin: $o']);
        expect(statut, 403, reason: o.hashCode.toString());
        sansEcho(corps);
      }
    });

    test('sas : sans Origin ou Origin local -> 200', () async {
      final h = 'Host: 127.0.0.1:${sas.port}';
      expect((await postSas([h])).$1, 200);
      expect(
          (await postSas([h, 'Origin: http://127.0.0.1:${sas.port}'])).$1, 200);
    });
  });

  group('cas 17 : CSP complète de la page (constat I)', () {
    test('GET / porte les directives de confinement', () async {
      final (statut, enTetes, _) =
          await _brut(demo.port, 'GET', '/', ['Host: 127.0.0.1:${demo.port}']);
      expect(statut, 200);
      final directives = {
        for (final d in enTetes['content-security-policy']!.split(';'))
          d.trim().split(' ').first: d.trim(),
      };
      expect(directives['default-src'], "default-src 'self'");
      expect(directives['connect-src'], "connect-src 'self'");
      expect(directives['form-action'], "form-action 'self'");
      expect(directives['base-uri'], "base-uri 'none'");
      expect(directives['object-src'], "object-src 'none'");
      expect(directives['frame-ancestors'], "frame-ancestors 'none'");
      // Aucune ouverture vers un autre site : pas de joker ni d'hôte tiers.
      final csp = enTetes['content-security-policy']!;
      expect(csp, isNot(contains('*')));
      expect(csp, isNot(contains('http')));
      // Les réglages d'avant restent.
      expect(enTetes['x-frame-options'], 'DENY');
      expect(enTetes['x-content-type-options'], 'nosniff');
    });
  });
}
