import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

/// P2-442 : contrôle d'hôte du sas, éprouvé par de vraies requêtes HTTP sur
/// 127.0.0.1 (et non par des `Request` construits à la main), car le défaut
/// tient à la façon dont `dart:io` construit `requestedUri` : à partir de
/// `X-Forwarded-Host` quand cet en-tête est présent, ou de la ligne de
/// requête quand elle porte une adresse absolue.
///
/// Cas 11 et 12 du rapport de la sonde sur #784 : une page de « DNS
/// rebinding » (même origine une fois rebindée) envoie `Host: evil.example`
/// et pose `X-Forwarded-Host: 127.0.0.1`. Sur `main`, le sas répondait 200 et
/// `/v1/restore` rendait en clair les valeurs d'une session connue.
///
/// Données synthétiques : nom inventé, NIR à clé calculée (mod 97).
const _nom = 'Mme Odile Varnier-Testaud';
const _nir = '1 85 05 25 123 456 65';
const _session = 'sess-victime';

late HttpServer _server;
int get _port => _server.port;

/// Envoie une requête HTTP brute et renvoie `(statut, corps)`.
///
/// [lignes] : ligne de requête puis en-têtes, sans le corps ni
/// `Content-Length` (calculé ici). Une socket brute permet les en-têtes
/// qu'un client HTTP normaliserait (doublons, absence de `Host`).
Future<(int, String)> _brut(List<String> lignes, {String corps = ''}) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, _port);
  final octets = utf8.encode(corps);
  final requete = StringBuffer();
  for (final l in lignes) {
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
  final statut = int.parse(reponse.split(' ')[1]);
  final debutCorps = reponse.indexOf('\r\n\r\n');
  return (statut, debutCorps < 0 ? '' : reponse.substring(debutCorps + 4));
}

String _json(String texte) => jsonEncode({'session': _session, 'text': texte});

List<String> _post(String route, List<String> entetes) => [
      'POST /v1/$route HTTP/1.1',
      ...entetes,
      'Content-Type: application/json',
    ];

/// Masquage légitime : crée la session de la victime.
Future<String> _masquerLegitime() async {
  final (statut, corps) = await _brut(
    _post('redact', ['Host: 127.0.0.1:$_port']),
    corps: _json('$_nom, NIR $_nir, est hospitalisée.'),
  );
  expect(statut, 200);
  return (jsonDecode(corps) as Map<String, dynamic>)['text'] as String;
}

void _sansFuite(String corps) {
  expect(corps, isNot(contains('Varnier')));
  expect(corps, isNot(contains('123 456')));
  expect(corps, isNot(contains(_session)));
  expect(corps, isNot(contains('evil')));
}

void main() {
  setUp(() async {
    _server = await shelf_io.serve(
      buildSasHandler(),
      InternetAddress.loopbackIPv4,
      0,
    );
  });

  tearDown(() => _server.close(force: true));

  group('cas 11 et 12 de la sonde (#784)', () {
    test(
        'cas 11 : /v1/restore, Host evil.example, X-Forwarded-Host 127.0.0.1 '
        '-> 403, aucune valeur rendue', () async {
      final masque = await _masquerLegitime();
      expect(masque, isNot(contains('Varnier')));

      final (statut, corps) = await _brut(
        _post('restore', [
          'Host: evil.example:$_port',
          'X-Forwarded-Host: 127.0.0.1',
        ]),
        corps: _json('[NOM_1] [NIR_1]'),
      );
      expect(statut, 403);
      expect(corps, 'Hôte refusé.');
      _sansFuite(corps);
    });

    test(
        'cas 12 : /v1/redact, Host evil.example, X-Forwarded-Host 127.0.0.1 '
        '-> 403', () async {
      final (statut, corps) = await _brut(
        _post('redact', [
          'Host: evil.example',
          'X-Forwarded-Host: 127.0.0.1',
        ]),
        corps: _json('$_nom, NIR $_nir.'),
      );
      expect(statut, 403);
      expect(corps, 'Hôte refusé.');
      _sansFuite(corps);
    });
  });

  group('autres en-têtes de relais ignorés', () {
    for (final relais in [
      'X-Forwarded-Host: localhost',
      'X-Forwarded-Host: 127.0.0.1:PORT',
      'Forwarded: host=127.0.0.1',
      'X-Forwarded-Server: 127.0.0.1',
    ]) {
      test('Host evil.example + « $relais » -> 403', () async {
        final masque = await _masquerLegitime();
        expect(masque, contains('[NOM_1]'));
        final (statut, corps) = await _brut(
          _post('restore', [
            'Host: evil.example:$_port',
            relais.replaceAll('PORT', '$_port'),
          ]),
          corps: _json('[NOM_1] [NIR_1]'),
        );
        expect(statut, 403);
        _sansFuite(corps);
      });
    }

    test('Host légitime + X-Forwarded-Host evil.example : accepté', () async {
      // Le relais est ignoré dans les deux sens : seul `Host` décide.
      await _masquerLegitime();
      final (statut, corps) = await _brut(
        _post('restore', [
          'Host: 127.0.0.1:$_port',
          'X-Forwarded-Host: evil.example',
        ]),
        corps: _json('[NOM_1]'),
      );
      expect(statut, 200);
      expect(corps, contains('Varnier'));
    });
  });

  group('autres formes de Host refusées', () {
    test('ligne de requête absolue vers localhost, Host evil.example',
        () async {
      final (statut, corps) = await _brut(
        [
          'POST http://localhost:$_port/v1/redact HTTP/1.1',
          'Host: evil.example',
          'Content-Type: application/json',
        ],
        corps: _json('$_nom.'),
      );
      expect(statut, 403);
      _sansFuite(corps);
    });

    test('deux en-têtes Host (127.0.0.1 puis evil.example) -> 403', () async {
      // `dart:io` ne garde que la dernière valeur de `Host` : ici
      // evil.example, refusé.
      final (statut, corps) = await _brut(
        _post('redact', ['Host: 127.0.0.1:$_port', 'Host: evil.example']),
        corps: _json('$_nom.'),
      );
      expect(statut, 403);
      _sansFuite(corps);
    });

    test(
        'limite connue : deux en-têtes Host (evil.example puis 127.0.0.1), '
        'la dernière valeur seule est visible', () async {
      // `dart:io` écarte les premières valeurs avant shelf : le sas ne voit
      // que `127.0.0.1:<port>` et accepte. Un navigateur ne peut pas poser
      // `Host` (en-tête interdit à `fetch`), donc une page de « DNS
      // rebinding » ne produit pas ce cas ; seul un processus local le peut,
      // et il atteint déjà le sas directement. Ce test fige le
      // comportement pour qu'un changement de `dart:io` se voie.
      final (statut, _) = await _brut(
        _post('redact', ['Host: evil.example', 'Host: 127.0.0.1:$_port']),
        corps: _json('$_nom.'),
      );
      expect(statut, 200);
    });

    test('Host sans en-tête (HTTP/1.0)', () async {
      final (statut, corps) = await _brut(
        ['POST /v1/redact HTTP/1.0', 'Content-Type: application/json'],
        corps: _json('$_nom.'),
      );
      expect(statut, 403);
      _sansFuite(corps);
    });

    for (final hote in [
      'localhost:80@evil.example',
      'localhost.evil.example',
      '127.0.0.1.evil.example',
      '127.0.0.2',
      '0.0.0.0',
      '127.0.0.1:',
      '127.0.0.1:0',
      '127.0.0.1:99999',
    ]) {
      test('Host: $hote -> 403', () async {
        final (statut, corps) = await _brut(
          _post('redact', ['Host: $hote']),
          corps: _json('$_nom.'),
        );
        expect(statut, 403);
        _sansFuite(corps);
      });
    }

    // P2-449 : un `Host` unique portant une virgule (deux valeurs jointes,
    // dans les deux ordres) est refusé, sans écho. Quand la partie après le
    // dernier « : » n'est pas un port, `dart:io` ne sait pas construire
    // `requestedUri` et shelf_io répond 500 avant d'appeler le sas (même cas
    // que ci-dessous) ; sinon la forme stricte du sas répond 403.
    for (final hote in [
      '127.0.0.1:PORT, evil.example',
      'evil.example, 127.0.0.1:PORT',
      '127.0.0.1:PORT,127.0.0.1:PORT',
    ]) {
      test('P2-449 : Host: $hote (virgule) -> 403', () async {
        final (statut, corps) = await _brut(
          _post('redact', ['Host: ${hote.replaceAll('PORT', '$_port')}']),
          corps: _json('$_nom.'),
        );
        expect(statut, anyOf(403, 500));
        if (statut == 403) expect(corps, 'Hôte refusé.');
        _sansFuite(corps);
        expect(corps, isNot(contains('127.0.0.1')));
      });
    }

    for (final hote in ['evil.example#127.0.0.1', '127.0.0.1:abc']) {
      test('Host: $hote -> refusé avant le sas, sans écho', () async {
        // `dart:io` ne sait pas construire `requestedUri` (FormatException) :
        // shelf_io répond 500 avant d'appeler le sas. Refus quand même, et
        // corps générique.
        final (statut, corps) = await _brut(
          _post('redact', ['Host: $hote']),
          corps: _json('$_nom.'),
        );
        expect(statut, anyOf(400, 403, 500));
        _sansFuite(corps);
        expect(corps, isNot(contains('127.0.0.1')));
      });
    }

    test('Host de boucle locale mais autre port -> 403', () async {
      final autre = _port == 1 ? 2 : _port - 1;
      final (statut, corps) = await _brut(
        _post('redact', ['Host: 127.0.0.1:$autre']),
        corps: _json('$_nom.'),
      );
      expect(statut, 403);
      _sansFuite(corps);
    });

    test('Host de boucle locale sans port (port 80 implicite) -> 403',
        () async {
      // Le sas n'écoute jamais sur 80 dans ce test (port éphémère).
      final (statut, _) = await _brut(
        _post('redact', ['Host: localhost']),
        corps: _json('$_nom.'),
      );
      expect(statut, 403);
    });
  });

  group('appels légitimes inchangés', () {
    for (final hote in ['127.0.0.1', 'localhost', 'LOCALHOST', '[::1]']) {
      test('Host: $hote:<port> -> masquage puis restauration', () async {
        final (s1, c1) = await _brut(
          _post('redact', ['Host: $hote:$_port']),
          corps: _json('$_nom, NIR $_nir.'),
        );
        expect(s1, 200);
        final masque =
            (jsonDecode(c1) as Map<String, dynamic>)['text'] as String;
        expect(masque, isNot(contains('Varnier')));
        final (s2, c2) = await _brut(
          _post('restore', ['Host: $hote:$_port']),
          corps: _json(masque),
        );
        expect(s2, 200);
        expect((jsonDecode(c2) as Map<String, dynamic>)['text'],
            '$_nom, NIR $_nir.');
      });
    }
  });
}
