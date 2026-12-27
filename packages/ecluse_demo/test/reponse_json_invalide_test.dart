/// P2-1516 : la démo et le sas disent avec leurs propres champs qu'une réponse
/// JSON a été rendue invalide ; ce n'est pas un jeton non restauré. Données
/// inventées.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Répond un JSON qui reprend le texte masqué entre guillemets.
final class _Json implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      '{"vu": "${RegExp(r'\[[A-Z]+_\d+\]').firstMatch(maskedText)![0]}"}';
}

/// Établissement entre guillemets : sa valeur casse un JSON.
const _texte = 'Elle vit à l’EHPAD "Les Zavrils" depuis mars.';

Future<Map<String, dynamic>> _sas(Handler h, String route, Object corps) async {
  final r = await h(Request('POST', Uri.parse('http://127.0.0.1:8787/$route'),
      body: jsonEncode(corps),
      headers: {
        'content-type': 'application/json',
        'host': '127.0.0.1:8787',
      }));
  return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
}

void main() {
  test('démo : signalé à part, aucun jeton compté', () async {
    final r = await RedactService(_Json()).process(_texte, instruction: 'x');
    expect(r.reponseJsonInvalide, isTrue);
    expect(r.nonRestaures, isEmpty);
  });

  test('démo : texte sans guillemet, rien à signaler', () async {
    final r = await RedactService(_Json())
        .process('M. Jean Dupont est là.', instruction: 'x');
    expect(r.reponseJsonInvalide, isFalse);
  });

  test('sas : champ à part, absent quand tout va bien, aucune valeur',
      () async {
    final h = buildSasHandler();
    final masque =
        (await _sas(h, 'v1/redact', {'session': 's', 'text': _texte}))['text']
            as String;
    final jeton = RegExp(r'\[[A-Z]+_\d+\]').firstMatch(masque)![0]!;
    final casse = await _sas(
        h, 'v1/restore', {'session': 's', 'text': '{"vu": "$jeton"}'});
    expect(casse['reponseJsonInvalide'], isTrue);
    expect(casse['nonRestaures'], isEmpty);
    final sain =
        await _sas(h, 'v1/restore', {'session': 's', 'text': 'Vu : $jeton'});
    expect(sain.keys, unorderedEquals(['text', 'nonRestaures']));
  });

  test('page : sa phrase, sans valeur ni compte', () {
    final page = File('web/index.html').readAsStringSync();
    expect(page, contains('data.reponseJsonInvalide'));
    expect(page, contains('La réponse était un JSON valide'));
  });
}
