import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-1396 : « Requête trop volumineuse » dit quoi faire.
void main() {
  test('413 : le message finit par le geste à faire', () async {
    final web = Directory.systemTemp.createTempSync('ecluse_demo_413_');
    addTearDown(() => web.deleteSync(recursive: true));
    final handler = buildHandler(
        redactService: RedactService(const ClientSimule()), webDirectory: web);
    final r = await handler(Request(
        'POST', Uri.parse('http://localhost/api/process'),
        headers: {'content-type': 'application/json'},
        body: 'a' * (2 * 1024 * 1024 + 1)));
    expect(r.statusCode, 413);
    final corps = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
    expect(corps['error'], endsWith('ou le texte en plusieurs parties.'));
  });
}
