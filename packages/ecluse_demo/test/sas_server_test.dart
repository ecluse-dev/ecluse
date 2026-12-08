import 'dart:convert';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

Request _post(
  String path,
  Object body, {
  String host = '127.0.0.1:8787',
  String contentType = 'application/json',
}) =>
    Request(
      'POST',
      Uri.parse('http://$host/$path'),
      body: body is String ? body : jsonEncode(body),
      headers: {'content-type': contentType, 'host': host},
    );

Future<Map<String, dynamic>> _json(Response response) async =>
    jsonDecode(await response.readAsString()) as Map<String, dynamic>;

void main() {
  group('buildSasHandler', () {
    test('masque un prompt et ne renvoie jamais la table', () async {
      final handler = buildSasHandler();
      final response = await handler(_post('v1/redact', {
        'session': 's1',
        'text': 'M. Jean Dupont est présent.',
      }));
      final body = await _json(response);

      expect(response.statusCode, 200);
      expect(body['text'], '[NOM_1] est présent.');
      expect(body['entities'], 1);
      expect(body.keys, unorderedEquals(['text', 'entities']));
      expect(jsonEncode(body), isNot(contains('Dupont')));
    });

    test('jetons stables sur toute une session', () async {
      final handler = buildSasHandler();
      Future<String> redact(String text) async => (await _json(await handler(
              _post('v1/redact', {'session': 's1', 'text': text}))))['text']
          as String;

      expect(await redact('M. Jean Dupont arrive.'), '[NOM_1] arrive.');
      // Sans la table de session, Ecluse.redact aurait renvoyé [NOM_1].
      expect(await redact('Mme Alice Martin part.'), '[NOM_2] part.');
      expect(await redact('M. Jean Dupont revient.'), '[NOM_1] revient.');
    });

    test(
        'une personne écrite de deux façons : variante de session, restauration '
        'exacte, plus de StateError (P2-400)', () async {
      final handler = buildSasHandler();
      Future<String> redact(String text) async => (await _json(await handler(
              _post('v1/redact', {'session': 's1', 'text': text}))))['text']
          as String;

      expect(await redact('Mme Sophie Verdier arrive. Mme Verdier part.'),
          '[NOM_1] arrive. [NOM_1.2] part.');
      // Prompt suivant : autre personne, puis la même écriture que la
      // variante, puis une troisième écriture de la première personne.
      expect(await redact('M. Hugo Roux arrive. Mme Verdier part.'),
          '[NOM_2] arrive. [NOM_1.2] part.');
      expect(await redact('Mme Sophie Verdier arrive. Sophie Verdier part.'),
          '[NOM_1] arrive. [NOM_1.3] part.');
      final body = await _json(await handler(_post('v1/restore', {
        'session': 's1',
        'text': '[NOM_1] voit [NOM_1.2], [NOM_1.3] et [NOM_2].'
      })));
      expect(body['text'],
          'Mme Sophie Verdier voit Mme Verdier, Sophie Verdier et M. Hugo Roux.');
      expect(body['nonRestaures'], isEmpty);
    });

    group('littéral de forme jeton dans le prompt (P2-400, reprise 1)', () {
      // Cas de la sonde sur #725 : l'écho du texte masqué se restaure à
      // l'identique, jamais en nom de personne.
      Future<void> echo(List<String> prompts) async {
        final handler = buildSasHandler();
        for (final prompt in prompts) {
          final masque = (await _json(await handler(
              _post('v1/redact', {'session': 's1', 'text': prompt}))))['text'];
          final body = await _json(await handler(
              _post('v1/restore', {'session': 's1', 'text': masque})));
          expect(body['text'], prompt, reason: 'masqué : $masque');
        }
      }

      test('une écriture, littéral de variante', () async {
        await echo(['Gabarit [NOM_1.3]. Mme Albane Querlin arrive.']);
        await echo(['Gabarit [NOM_1]. Mme Albane Querlin arrive.']);
      });

      test('deux prompts, littéral au second', () async {
        await echo([
          'Mme Albane Querlin arrive.',
          'Gabarit [NOM_1.2] sans personne.',
          'Gabarit [NOM_1] sans personne.'
        ]);
      });

      test('littéraux dont la valeur a la forme d\'un autre jeton (P2-400)',
          () async {
        await echo([
          'Gabarits [LITTERAL_2] puis [NOM_5]. Mme Albane Querlin.',
          'Encore [LITTERAL_1] et [LITTERAL_2], Mme Querlin.'
        ]);
      });

      test('littéral et deux écritures de la personne', () async {
        await echo([
          'Gabarit [NOM_1.2]. Mme Albane Querlin arrive. Mme Querlin dort.'
        ]);
      });

      test(
          'le littéral garde un seul jeton de session, le même d\'un '
          'prompt à l\'autre', () async {
        final handler = buildSasHandler();
        Future<String> redact(String t) async => (await _json(await handler(
                _post('v1/redact', {'session': 's1', 'text': t}))))['text']
            as String;
        expect(await redact('A [NOM_1.2] B.'), 'A [LITTERAL_1] B.');
        expect(await redact('C [NOM_1.2] D [NOM_5].'),
            'C [LITTERAL_1] D [LITTERAL_2].');
      });
    });

    test('restaure avec la table de la session', () async {
      final handler = buildSasHandler();
      await handler(_post('v1/redact',
          {'session': 's1', 'text': 'M. Jean Dupont et Mme Alice Martin.'}));
      final body = await _json(await handler(_post('v1/restore',
          {'session': 's1', 'text': '[NOM_2] remplace [NOM_1].'})));

      expect(body['text'], 'Mme Alice Martin remplace M. Jean Dupont.');
    });

    test('signale les jetons non restaurés, sans valeur (P2-192)', () async {
      final handler = buildSasHandler();
      await handler(_post(
          'v1/redact', {'session': 's1', 'text': 'M. Jean Dupont arrive.'}));
      // [NOM_3] inventé, NOM_1 sans crochets, [NAME_1] traduit, [NOM_1] connu.
      final body = await _json(await handler(_post('v1/restore', {
        'session': 's1',
        'text': '[NOM_1] voit [NOM_3], NOM_1 et [NAME_1].',
      })));

      // Les champs existants ne changent pas pour les clients actuels.
      expect(body['text'], 'M. Jean Dupont voit [NOM_3], NOM_1 et [NAME_1].');
      expect(body['nonRestaures'], [
        {'type': 'NOM', 'numero': '3'},
        {'type': 'NAME', 'numero': '1'},
        {'type': 'NOM', 'numero': '1'},
      ]);
      expect(jsonEncode(body['nonRestaures']), isNot(contains('Dupont')));
    });

    test('tout restauré : liste vide', () async {
      final handler = buildSasHandler();
      await handler(_post(
          'v1/redact', {'session': 's1', 'text': 'M. Jean Dupont arrive.'}));
      final body = await _json(await handler(
          _post('v1/restore', {'session': 's1', 'text': '[NOM_1] part.'})));
      expect(body['text'], 'M. Jean Dupont part.');
      expect(body['nonRestaures'], isEmpty);
    });

    test('session inconnue : texte inchangé, jetons signalés', () async {
      final body = await _json(await buildSasHandler()(
          _post('v1/restore', {'session': 'x', 'text': '[NOM_1] part.'})));
      expect(body['text'], '[NOM_1] part.');
      expect(body['nonRestaures'], [
        {'type': 'NOM', 'numero': '1'},
      ]);
    });

    test('une session ne restaure pas les jetons d\'une autre', () async {
      final handler = buildSasHandler();
      await handler(_post(
          'v1/redact', {'session': 's1', 'text': 'M. Jean Dupont arrive.'}));
      final body = await _json(await handler(
          _post('v1/restore', {'session': 's2', 'text': '[NOM_1] arrive.'})));

      expect(body['text'], '[NOM_1] arrive.');
    });

    test('au-delà de maxSessions, la plus ancienne est oubliée', () async {
      final handler = buildSasHandler(store: SasStore(maxSessions: 1));
      await handler(_post(
          'v1/redact', {'session': 'a', 'text': 'M. Jean Dupont arrive.'}));
      await handler(_post(
          'v1/redact', {'session': 'b', 'text': 'Mme Alice Martin part.'}));
      final body = await _json(await handler(
          _post('v1/restore', {'session': 'a', 'text': '[NOM_1]'})));

      expect(body['text'], '[NOM_1]');
    });

    test('refuse un hôte qui n\'est pas la machine locale', () async {
      final response = await buildSasHandler()(_post(
        'v1/redact',
        {'session': 's1', 'text': 'x'},
        host: 'attaquant.example:8787',
      ));
      expect(response.statusCode, 403);
    });

    test('refuse un corps qui n\'est pas déclaré JSON', () async {
      final response = await buildSasHandler()(_post(
        'v1/redact',
        {'session': 's1', 'text': 'x'},
        contentType: 'text/plain',
      ));
      expect(response.statusCode, 415);
    });

    test('refuse un JSON invalide ou incomplet', () async {
      final handler = buildSasHandler();
      expect(
          (await handler(_post('v1/redact', '{pas du json'))).statusCode, 400);
      expect(
          (await handler(_post('v1/redact', {'text': 'x'}))).statusCode, 400);
      expect(
          (await handler(_post('v1/redact', {'session': '', 'text': 'x'})))
              .statusCode,
          400);
    });

    test('route inconnue ou mauvaise méthode : 404', () async {
      final handler = buildSasHandler();
      expect((await handler(_post('api/process', {}))).statusCode, 404);
      expect(
          (await handler(Request(
                  'GET', Uri.parse('http://127.0.0.1:8787/v1/redact'),
                  headers: {'host': '127.0.0.1:8787'})))
              .statusCode,
          404);
    });
  });
}
