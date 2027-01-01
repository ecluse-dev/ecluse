import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-822 : les avertissements du moteur sont renvoyés à la page sous forme
/// de codes fermés, et la page affiche une phrase fixe par code, rédigée pour
/// un soignant et renvoyant au document des limites. Aucun caractère de la valeur
/// avertie ne passe par la page, la console ni le journal.
///
/// Textes synthétiques seulement. La suite dictée ci-dessous est une série de
/// mots-nombres sans clé valide : le moteur la masque et avertit.
const _suite = 'six zéro cinq six un six sept six sept';

final class _EchoClient implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  group('codesAvertissementsMoteur', () {
    test('chaque avertissement réel du moteur a son code, pas « autre »',
        () async {
      final cas = <String, String>{
        'Le tarif est de $_suite.': 'dicte_masque',
        'le code $_suite.': 'dicte_code_masque',
        'ok mon nir est 2 85 05 78 006 084 36 et x': 'cle_invalide_masque',
        'ok merci pour tout': 'sans_majuscule',
      };
      for (final e in cas.entries) {
        final r = await Ecluse.redact(e.key);
        final codes = codesAvertissementsMoteur(r.warnings);
        expect(codes, contains(e.value), reason: e.value);
        expect(codes, isNot(contains('autre_moteur')), reason: e.value);
      }
    });

    test('un avertissement inconnu devient le code générique', () {
      expect(codesAvertissementsMoteur(['quelque chose de neuf : 0612345678']),
          ['autre_moteur']);
    });

    test('sans doublon, dans l\'ordre, et aucun contenu recopié', () {
      final codes = codesAvertissementsMoteur([
        'nombre dicté non reconnu, masqué : à vérifier (1 passage, position 4).',
        'nombre dicté non reconnu, masqué : à vérifier (2 passages, positions 9, 30).',
      ]);
      expect(codes, ['dicte_masque']);
      for (final c in codesAvertissementsMoteurConnus) {
        expect(c, matches(RegExp(r'^[a-z_]+$')));
      }
    });
  });

  group('serveur et page', () {
    late Directory web;
    late Handler handler;
    setUp(() {
      web = Directory.systemTemp.createTempSync('ecluse_demo_web_');
      File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
      handler = buildHandler(
          redactService: RedactService(_EchoClient()), webDirectory: web);
    });
    tearDown(() => web.deleteSync(recursive: true));

    test('/api/process renvoie les codes, sans valeur ni position', () async {
      final r = await handler(Request('POST', Uri.parse('http://l/api/process'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({
            'text': 'Le tarif est de $_suite.',
            'instruction': 'Résume.',
          })));
      final body = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
      expect(body['avertissementsMoteur'], ['dicte_masque']);
      expect(jsonEncode(body['avertissementsMoteur']),
          isNot(anyOf(contains('six'), contains('16'))));
    });

    final html = File('web/index.html').readAsStringSync();

    test('une phrase par code, qui renvoie au document des limites', () {
      final debut = html.indexOf('const AVERTISSEMENTS_MOTEUR');
      expect(debut, isNonNegative);
      final bloc = html.substring(debut, html.indexOf('};', debut));
      for (final code in codesAvertissementsMoteurConnus) {
        expect(bloc, contains('$code:'), reason: code);
      }
      // P2-1621 : le document est nommé en mots, sans nom de fichier.
      expect(RegExp('Voir le document des limites').allMatches(bloc).length,
          greaterThanOrEqualTo(codesAvertissementsMoteurConnus.length),
          reason: 'chaque phrase renvoie au document des limites');
      expect(html, contains('data.avertissementsMoteur'));
    });

    test('la page n\'affiche plus la chaîne brute du moteur', () {
      expect(html, isNot(contains('data.warnings')));
    });
  });
}
