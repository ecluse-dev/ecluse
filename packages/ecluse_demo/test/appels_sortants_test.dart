import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

/// P2-431 : appels sortants de la démo vers le fournisseur LLM (audit de
/// sécurité run-1, points restés ouverts après #767). Aucun réseau : tous
/// les appels passent par [MockClient], avec des clés factices.
void main() {
  const cle = 'sk-FACTICE-0000';

  /// Les trois clients, chacun avec l'en-tête qui porte sa clé.
  Map<String, LlmClient Function(http.Client)> clients() => {
        'Anthropic (x-api-key)': (h) =>
            AnthropicClient(apiKey: cle, httpClient: h),
        'Gemini (x-goog-api-key)': (h) =>
            GeminiClient(apiKey: cle, model: 'm', httpClient: h),
        'compatible OpenAI (authorization)': (h) => OpenAiCompatibleClient(
            baseUrl: Uri.parse('https://api.openai.com/v1'),
            model: 'm',
            apiKey: cle,
            httpClient: h),
      };

  /// Réponse valide pour chacun des trois formats, avec [texte] dedans.
  String reponse(String texte) => jsonEncode({
        'content': [
          {'type': 'text', 'text': texte}
        ],
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': texte}
              ]
            }
          }
        ],
        'choices': [
          {
            'message': {'content': texte}
          }
        ],
      });

  group('1. réponse du fournisseur bornée', () {
    for (final MapEntry(key: nom, value: fabrique) in clients().entries) {
      test('$nom : réponse de plus de 5 Mio refusée', () async {
        final client = fabrique(MockClient((_) async => http.Response(
            reponse('a' * (5 << 20)), 200,
            headers: {'content-type': 'application/json'})));
        await expectLater(
          client.complete('[NOM_1]', instruction: 'Résume.'),
          throwsA(isA<LlmError>().having(
              (e) => e.message, 'message', contains('trop volumineuse'))),
        );
      });

      test('$nom : réponse ordinaire toujours lue', () async {
        final client = fabrique(MockClient((_) async => http.Response.bytes(
            utf8.encode(reponse('ok é')), 200,
            headers: {'content-type': 'application/json'})));
        expect(
            await client.complete('[NOM_1]', instruction: 'Résume.'), 'ok é');
      });
    }

    test('flux de 64 Mio : lecture interrompue au plafond', () async {
      var envoyes = 0;
      final client = AnthropicClient(
        apiKey: cle,
        httpClient: MockClient.streaming((req, _) async {
          Stream<List<int>> sansFin() async* {
            final bloc = List<int>.filled(1 << 16, 0x20);
            // Borné à 64 Mio pour que le test finisse même sans plafond.
            while (envoyes < (64 << 20)) {
              envoyes += bloc.length;
              yield bloc;
            }
          }

          return http.StreamedResponse(sansFin(), 200);
        }),
      );
      await expectLater(
        client.complete('[NOM_1]', instruction: 'Résume.'),
        throwsA(isA<LlmError>()),
      );
      expect(envoyes, lessThan(64 << 20));
    });
  });

  group('2. aucune redirection suivie', () {
    for (final MapEntry(key: nom, value: fabrique) in clients().entries) {
      test('$nom : la requête ne suit pas les redirections', () async {
        final vues = <http.BaseRequest>[];
        final client = fabrique(MockClient((req) async {
          vues.add(req);
          return http.Response(reponse('ok'), 200);
        }));
        await client.complete('[NOM_1]', instruction: 'Résume.');
        expect(vues.single.followRedirects, isFalse);
      });

      for (final code in [301, 302, 303, 307, 308]) {
        test('$nom : HTTP $code refusé, sans l\'adresse cible', () async {
          final client = fabrique(MockClient((_) async => http.Response(
              '', code,
              headers: {'location': 'https://ailleurs.example/vol'})));
          await expectLater(
            client.complete('[NOM_1]', instruction: 'Résume.'),
            throwsA(isA<LlmError>()
                .having((e) => e.message, 'message', contains('$code'))
                .having((e) => e.message, 'message',
                    isNot(contains('ailleurs.example')))),
          );
        });
      }
    }
  });

  group('3. réglages du démarrage validés comme ceux de la page', () {
    for (final adresse in [
      'ftp://hote.example/v1',
      'http://jean:mdp@localhost:11434/v1',
      'file:///etc/passwd',
      'http://169.254.169.254/v1',
    ]) {
      test('ECLUSE_OLLAMA_URL = $adresse : modèle écarté, avertissement', () {
        final env = {'ECLUSE_OLLAMA_MODEL': 'm', 'ECLUSE_OLLAMA_URL': adresse};
        expect(LlmSettings.fromEnvironment(env).models, isEmpty);

        final dir = Directory.systemTemp.createTempSync('ecluse_p2_431_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final store =
            LlmSettingsStore(file: File('${dir.path}/absent.json'), env: env)
              ..load();
        expect(store.catalogue.isEmpty, isTrue);
        expect(store.loadWarning, contains('ECLUSE_OLLAMA_URL'));
        expect(store.loadWarning, isNot(contains('mdp')));
      });
    }

    for (final adresse in [
      'ftp://hote.example/v1',
      'http://jean:mdp@api.openai.com/v1',
    ]) {
      test('ECLUSE_OPENAI_BASE_URL = $adresse : modèle écarté', () {
        final env = {
          'OPENAI_API_KEY': cle,
          'ECLUSE_OPENAI_MODEL': 'm',
          'ECLUSE_OPENAI_BASE_URL': adresse,
        };
        expect(LlmSettings.fromEnvironment(env).models, isEmpty);
      });
    }

    test('réglages valides : rien ne change', () {
      final env = {
        'ECLUSE_OLLAMA_MODEL': 'm',
        'ECLUSE_OLLAMA_URL': 'http://localhost:11434/v1',
        'ANTHROPIC_API_KEY': cle,
      };
      expect(LlmSettings.fromEnvironment(env).models.map((m) => m.id),
          ['anthropic', 'ollama']);
    });

    test('fichier non UTF-8 : pas d\'arrêt, avertissement sans chemin', () {
      final dir = Directory.systemTemp.createTempSync('ecluse_p2_431_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final fichier = File('${dir.path}/ecluse_llms.local.json')
        ..writeAsBytesSync([0x7b, 0xff, 0xfe, 0x7d]);
      final store = LlmSettingsStore(
          file: fichier, env: const {'ECLUSE_OLLAMA_MODEL': 'm'});
      expect(store.load, returnsNormally);
      expect(store.loadWarning, isNotNull);
      expect(store.loadWarning, isNot(contains(dir.path)));
      expect(fichier.readAsBytesSync(), [0x7b, 0xff, 0xfe, 0x7d],
          reason: 'un fichier illisible n\'est jamais écrasé');
    });

    test('JSON invalide : avertissement sans extrait du fichier', () {
      final dir = Directory.systemTemp.createTempSync('ecluse_p2_431_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final fichier = File('${dir.path}/ecluse_llms.local.json')
        ..writeAsStringSync('{"models": [ VALEUR-FACTICE-0000');
      final store = LlmSettingsStore(
          file: fichier, env: const {'ECLUSE_OLLAMA_MODEL': 'm'})
        ..load();
      expect(store.loadWarning, isNotNull);
      expect(store.loadWarning, isNot(contains('VALEUR-FACTICE')));
      expect(store.loadWarning, isNot(contains(dir.path)));
    });
  });

  group('4. plages link-local et de métadonnées refusées', () {
    LlmDefinition definir(String baseUrl) => LlmDefinition.fromJson({
          'id': 'o',
          'label': 'L o',
          'provider': 'ollama',
          'model': 'm',
          'baseUrl': baseUrl,
        });

    for (final adresse in [
      'http://169.254.169.254/v1',
      'http://169.254.0.1:11434/v1',
      'http://169.254.255.255/',
      'http://169.254.169.254./v1', // point final
      'http://169.254.43518/v1', // IPv4 abrégée (a.b.c)
      'http://2852039166/v1', // décimale
      'http://0xA9FEA9FE/v1', // hexadécimale
      'http://0251.0376.0251.0376/v1', // octale
      'http://0xa9.0xfe.0xa9.0xfe/v1',
      'http://[fe80::1]/v1',
      'http://[FEBF:ffff::1]:11434/v1',
      'http://[::ffff:169.254.169.254]/v1', // IPv6 qui contient une IPv4
      'http://[::ffff:a9fe:a9fe]/v1',
      'http://[::169.254.169.254]/v1',
      'http://[64:ff9b::a9fe:a9fe]/v1',
    ]) {
      test('$adresse : refusée', () {
        expect(
          () => definir(adresse),
          throwsA(isA<FormatException>().having((e) => e.message, 'message',
              contains('link-local ou de métadonnées'))),
        );
      });
    }

    for (final adresse in [
      'http://localhost:11434/v1',
      'http://127.0.0.1:11434/v1',
      'http://[::1]:11434/v1',
      'http://192.168.1.20:11434/v1',
      'http://169.253.255.255/v1',
      'http://169.255.0.1/v1',
      'http://[fec0::1]/v1',
      'https://api.openai.com/v1',
      'http://169-254-169-254.example/v1',
    ]) {
      test('$adresse : acceptée', () {
        expect(() => definir(adresse), returnsNormally);
      });
    }
  });
}
