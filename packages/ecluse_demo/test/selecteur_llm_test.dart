import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// Client factice qui signe sa réponse : on voit quel LLM a répondu.
final class _Signe implements LlmClient {
  _Signe(this.nom);

  final String nom;
  int appels = 0;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    return '$nom : $maskedText';
  }
}

LlmChoice _choix(String id, LlmClient client, {bool local = false}) =>
    LlmChoice(
        id: id,
        label: 'Libellé $id',
        model: 'm-$id',
        local: local,
        client: client);

Request _post(Map<String, Object?> body) => Request(
      'POST',
      Uri.parse('http://localhost/api/process'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(body),
    );

void main() {
  group('Clients LLM', () {
    test('compatible OpenAI : format chat completions, clé en Bearer',
        () async {
      late http.Request recue;
      final client = OpenAiCompatibleClient(
        baseUrl: Uri.parse('https://exemple.test/v1/'),
        model: 'modele-x',
        apiKey: 'cle-factice',
        httpClient: MockClient((req) async {
          recue = req;
          return http.Response(
              jsonEncode({
                'choices': [
                  {
                    'message': {'role': 'assistant', 'content': 'ok [NOM_1]'}
                  }
                ]
              }),
              200);
        }),
      );

      final reponse =
          await client.complete('Texte [NOM_1]', instruction: 'Résume.');

      expect(reponse, 'ok [NOM_1]');
      expect(recue.url.toString(), 'https://exemple.test/v1/chat/completions');
      expect(recue.headers['authorization'], 'Bearer cle-factice');
      final corps = jsonDecode(recue.body) as Map<String, dynamic>;
      expect(corps['model'], 'modele-x');
      final messages =
          (corps['messages'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(messages.first['role'], 'system');
      expect(messages.first['content'], tokenPreservationSystemPrompt);
      expect(messages.last['content'], 'Résume.\n\nTexte [NOM_1]');
    });

    test('compatible OpenAI sans clé (Ollama) : aucun en-tête Authorization',
        () async {
      late http.Request recue;
      final client = OpenAiCompatibleClient(
        baseUrl: Uri.parse('http://localhost:11434/v1'),
        model: 'local',
        httpClient: MockClient((req) async {
          recue = req;
          return http.Response(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': 'ok'}
                  }
                ]
              }),
              200);
        }),
      );
      await client.complete('t', instruction: 'i');
      expect(recue.headers.containsKey('authorization'), isFalse);
    });

    test('Gemini : clé en en-tête, jamais dans l\'URL', () async {
      late http.Request recue;
      final client = GeminiClient(
        apiKey: 'cle-factice',
        model: 'modele-g',
        httpClient: MockClient((req) async {
          recue = req;
          return http.Response(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': 'a '},
                        {'text': '[NOM_1]'}
                      ]
                    }
                  }
                ]
              }),
              200);
        }),
      );

      final reponse = await client.complete('t', instruction: 'i');

      expect(reponse, 'a [NOM_1]');
      expect(recue.url.path, '/v1beta/models/modele-g:generateContent');
      expect(recue.url.toString(), isNot(contains('cle-factice')));
      expect(recue.headers['x-goog-api-key'], 'cle-factice');
      final corps = jsonDecode(recue.body) as Map<String, dynamic>;
      expect(jsonEncode(corps['systemInstruction']),
          contains('Conserve-les strictement'));
    });

    test('erreur HTTP : LlmError sans le corps de la réponse', () async {
      final client = GeminiClient(
        apiKey: 'k',
        model: 'm',
        httpClient: MockClient(
            (_) async => http.Response('écho du prompt [NOM_1]', 500)),
      );
      await expectLater(
        client.complete('t', instruction: 'i'),
        throwsA(isA<LlmError>()
            .having((e) => e.message, 'message', contains('HTTP 500'))
            .having((e) => e.message, 'message', isNot(contains('NOM_1')))),
      );
    });

    test('réponse sans contenu : LlmError explicite', () async {
      final client = OpenAiCompatibleClient(
        baseUrl: Uri.parse('https://exemple.test/v1'),
        model: 'm',
        httpClient: MockClient((_) async =>
            http.Response(jsonEncode({'choices': <Object>[]}), 200)),
      );
      await expectLater(
          client.complete('t', instruction: 'i'), throwsA(isA<LlmError>()));
    });
  });

  group('Paramètres : départ depuis l\'environnement', () {
    test('rien de configuré : aucun modèle, molette vide', () {
      final s = LlmSettings.fromEnvironment(const {});
      expect(s.models, isEmpty);
      expect(s.toCatalogue(const {}).isEmpty, isTrue);
    });

    test('les quatre familles, Ollama marqué local', () {
      const env = {
        'ANTHROPIC_API_KEY': 'a',
        'OPENAI_API_KEY': 'o',
        'ECLUSE_OPENAI_MODEL': 'mo',
        'GEMINI_API_KEY': 'g',
        'ECLUSE_GEMINI_MODEL': 'mg',
        'ECLUSE_OLLAMA_MODEL': 'ml',
      };
      final c = LlmSettings.fromEnvironment(env).toCatalogue(env);
      expect(c.choices.map((x) => x.id),
          ['anthropic', 'openai', 'gemini', 'ollama']);
      expect(c.defaultId, 'anthropic');
      expect(c.byId('ollama')!.local, isTrue);
      expect(c.byId('openai')!.local, isFalse);
      expect(c.byId('anthropic')!.model, 'claude-sonnet-5');
    });

    test('ancien ECLUSE_LLM_MODEL toujours pris pour Anthropic', () {
      final s = LlmSettings.fromEnvironment(
          const {'ANTHROPIC_API_KEY': 'a', 'ECLUSE_LLM_MODEL': 'ancien'});
      expect(s.models.single.model, 'ancien');
    });

    test('ECLUSE_LLM_DEFAULT choisit la présélection', () {
      const env = {
        'ANTHROPIC_API_KEY': 'a',
        'ECLUSE_OLLAMA_MODEL': 'ml',
        'ECLUSE_LLM_DEFAULT': 'ollama',
      };
      expect(LlmSettings.fromEnvironment(env).toCatalogue(env).defaultId,
          'ollama');
    });
  });

  group('Paramètres : validation', () {
    Map<String, Object?> modele(String id,
            {String provider = 'ollama', bool onDial = true}) =>
        {
          'id': id,
          'label': 'L $id',
          'provider': provider,
          'model': 'm',
          'onDial': onDial,
        };

    test('plusieurs modèles du même fournisseur', () {
      final s = LlmSettings.fromJson({
        'models': [modele('petit'), modele('grand')],
        'default': 'grand',
      });
      final c = s.toCatalogue(const {});
      expect(c.choices.map((x) => x.id), ['petit', 'grand']);
      expect(c.defaultId, 'grand');
    });

    test('identifiant en double : refus', () {
      expect(
          () => LlmSettings.fromJson({
                'models': [modele('x'), modele('x')]
              }),
          throwsFormatException);
    });

    test('plus de ${LlmSettings.maxOnDial} modèles sur la molette : refus', () {
      expect(
          () => LlmSettings.fromJson({
                'models': [
                  for (var i = 0; i <= LlmSettings.maxOnDial; i++) modele('m$i')
                ]
              }),
          throwsFormatException);
    });

    test('présélection hors molette : refus', () {
      expect(
          () => LlmSettings.fromJson({
                'models': [modele('x', onDial: false)],
                'default': 'x',
              }),
          throwsFormatException);
    });

    test('fournisseur inconnu, adresse non http, id invalide : refus', () {
      expect(() => LlmDefinition.fromJson(modele('x', provider: 'autre')),
          throwsFormatException);
      expect(
          () => LlmDefinition.fromJson(
              {...modele('x'), 'baseUrl': 'file:///etc/passwd'}),
          throwsFormatException);
      expect(
          () => LlmDefinition.fromJson(modele('X Y')), throwsFormatException);
    });

    test('variable de clé : seuls les noms en _API_KEY', () {
      expect(
          () => LlmDefinition.fromJson(
              {...modele('x', provider: 'openai'), 'apiKeyEnv': 'PATH'}),
          throwsFormatException);
      final ok = LlmDefinition.fromJson(
          {...modele('x', provider: 'openai'), 'apiKeyEnv': 'MISTRAL_API_KEY'});
      expect(ok.keyEnv, 'MISTRAL_API_KEY');
    });

    test('modèle distant coché sans sa clé : écarté avec avertissement', () {
      final s = LlmSettings.fromJson({
        'models': [modele('c', provider: 'anthropic'), modele('o')]
      });
      final c = s.toCatalogue(const {});
      expect(c.choices.map((x) => x.id), ['o']);
      expect(c.warnings.single, contains('ANTHROPIC_API_KEY'));
    });

    test('Ollama sur une autre machine du réseau : pas « local », clé exigée',
        () {
      final m = LlmDefinition.fromJson(
          {...modele('o'), 'baseUrl': 'http://192.168.1.20:11434/v1'});
      expect(m.local, isFalse);
    });

    test('le catalogue n\'expose ni clé ni adresse', () {
      final s = LlmSettings.fromJson({
        'models': [
          modele('g', provider: 'gemini'),
          {...modele('o'), 'baseUrl': 'http://localhost:9999/v1'},
        ]
      });
      final json = jsonEncode(
          s.toCatalogue(const {'GEMINI_API_KEY': 'secret'}).toJson());
      expect(json, isNot(contains('secret')));
      expect(json, isNot(contains('9999')));
    });
  });

  group('Paramètres : fichier et écran', () {
    late Directory dir;
    late File fichier;
    late Handler handler;
    late LlmSettingsStore store;
    const env = {'ANTHROPIC_API_KEY': 'secret-abc'};

    setUp(() {
      dir = Directory.systemTemp.createTempSync('ecluse_demo_reglages_');
      File('${dir.path}/index.html').writeAsStringSync('<title>ok</title>');
      fichier = File('${dir.path}/ecluse_llms.local.json');
      store = LlmSettingsStore(file: fichier, env: env)..load();
      handler = buildHandler(
        redactService: RedactService(_Signe('repli')),
        webDirectory: dir,
        settings: store,
      );
    });

    tearDown(() => dir.deleteSync(recursive: true));

    Request postSettings(Object body) => Request(
          'POST',
          Uri.parse('http://localhost/api/settings'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode(body),
        );

    test(
        'sans fichier : départ depuis l\'environnement, état de clé sans '
        'valeur', () async {
      final r = await handler(
          Request('GET', Uri.parse('http://localhost/api/settings')));
      final texte = await r.readAsString();
      expect(texte, isNot(contains('secret')));
      final body = jsonDecode(texte) as Map<String, dynamic>;
      final m =
          (body['models'] as List<dynamic>).single as Map<String, dynamic>;
      expect(m['provider'], 'anthropic');
      expect(m['keyStatus'], 'presente');
      expect(body['maxOnDial'], LlmSettings.maxOnDial);
    });

    test('enregistrer : fichier écrit sans clé, molette mise à jour', () async {
      final r = await handler(postSettings({
        'models': [
          {
            'id': 'claude',
            'label': 'Claude',
            'provider': 'anthropic',
            'model': 'mc',
            'onDial': true,
          },
          {
            'id': 'local-a',
            'label': 'Local A',
            'provider': 'ollama',
            'model': 'ma',
            'onDial': true,
          },
          {
            'id': 'local-b',
            'label': 'Local B',
            'provider': 'ollama',
            'model': 'mb',
            'onDial': false,
          },
        ],
        'default': 'local-a',
      }));
      expect(r.statusCode, 200);
      expect(fichier.readAsStringSync(), isNot(contains('secret')));

      final llms =
          await handler(Request('GET', Uri.parse('http://localhost/api/llms')));
      final body =
          jsonDecode(await llms.readAsString()) as Map<String, dynamic>;
      expect(body['default'], 'local-a');
      final ids = (body['choices'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map((c) => c['id']);
      expect(ids, ['claude', 'local-a']);

      // Rechargement depuis le disque : même molette.
      final relu = LlmSettingsStore(file: fichier, env: env)..load();
      expect(relu.catalogue.choices.map((c) => c.id), ['claude', 'local-a']);
    });

    test('paramètres invalides : 400 avec motif, fichier intact', () async {
      final r = await handler(postSettings({
        'models': [
          {'id': 'x', 'label': 'X', 'provider': 'autre', 'model': 'm'}
        ]
      }));
      expect(r.statusCode, 400);
      expect(await r.readAsString(), contains('Fournisseur inconnu'));
      expect(fichier.existsSync(), isFalse);
    });

    test('fichier illisible : non écrasé, départ depuis l\'environnement', () {
      fichier.writeAsStringSync('{pas du json');
      final s = LlmSettingsStore(file: fichier, env: env)..load();
      expect(s.loadWarning, isNotNull);
      expect(s.catalogue.choices.single.id, 'anthropic');
      expect(fichier.readAsStringSync(), '{pas du json');
    });
  });

  group('Sélecteur dans le serveur', () {
    late Directory web;
    late _Signe a;
    late _Signe b;
    late Handler handler;

    setUp(() {
      web = Directory.systemTemp.createTempSync('ecluse_demo_llm_');
      File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
      a = _Signe('A');
      b = _Signe('B');
      handler = buildHandler(
        redactService: RedactService(a),
        webDirectory: web,
        llms: LlmCatalogue([_choix('a', a), _choix('b', b, local: true)],
            defaultId: 'a'),
      );
    });

    tearDown(() => web.deleteSync(recursive: true));

    test('GET /api/llms liste les choix et la présélection', () async {
      final r =
          await handler(Request('GET', Uri.parse('http://localhost/api/llms')));
      final body = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
      expect(body['default'], 'a');
      final choix =
          (body['choices'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(choix.map((c) => c['id']), ['a', 'b']);
      expect(choix.last['local'], isTrue);
    });

    test('le LLM demandé est celui qui reçoit le texte masqué', () async {
      final r = await handler(
          _post({'text': 'Bonjour.', 'instruction': 'Résume.', 'llm': 'b'}));
      final body = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
      expect(body['llmResponse'], startsWith('B :'));
      expect((body['llm'] as Map<String, dynamic>)['id'], 'b');
      expect(a.appels, 0);
      expect(b.appels, 1);
    });

    test('sans champ llm : présélection', () async {
      final r =
          await handler(_post({'text': 'Bonjour.', 'instruction': 'Résume.'}));
      final body = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
      expect((body['llm'] as Map<String, dynamic>)['id'], 'a');
    });

    test('LLM inconnu : refus, aucun appel, identifiant non renvoyé', () async {
      final r = await handler(_post(
          {'text': 'Bonjour.', 'instruction': 'Résume.', 'llm': '<b>x</b>'}));
      expect(r.statusCode, 400);
      expect(await r.readAsString(), isNot(contains('<b>')));
      expect(a.appels + b.appels, 0);
    });

    test('champ llm non textuel : refus', () async {
      final r = await handler(
          _post({'text': 'Bonjour.', 'instruction': 'Résume.', 'llm': 3}));
      expect(r.statusCode, 400);
      expect(a.appels + b.appels, 0);
    });

    test('sans catalogue : comportement d\'avant, liste vide', () async {
      final sans =
          buildHandler(redactService: RedactService(a), webDirectory: web);
      final liste =
          await sans(Request('GET', Uri.parse('http://localhost/api/llms')));
      final vide =
          jsonDecode(await liste.readAsString()) as Map<String, dynamic>;
      expect(vide['choices'], isEmpty);
      final r = await sans(
          _post({'text': 'Bonjour.', 'instruction': 'Résume.', 'llm': 'b'}));
      final body = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
      expect(body['llmResponse'], startsWith('A :'));
      expect(body.containsKey('llm'), isFalse);
    });
  });

  group('Démarrage', () {
    test('répétition : seulement si demandée, jamais déduite', () {
      expect(repetitionDemandee(const {}, const []), isFalse);
      expect(repetitionDemandee(const {}, const ['--repetition']), isTrue);
      expect(
          repetitionDemandee(const {'ECLUSE_DEMO_REPETITION': '1'}, const []),
          isTrue);
      expect(
          repetitionDemandee(
              const {'ECLUSE_DEMO_REPETITION': 'jeton-altere'}, const []),
          isTrue);
    });

    test('message de refus : nomme une clé, Ollama et l\'option répétition',
        () {
      expect(messageAucunLlm, contains('ANTHROPIC_API_KEY'));
      expect(messageAucunLlm, contains('ECLUSE_OLLAMA_MODEL'));
      expect(messageAucunLlm, contains('--repetition'));
    });

    test('molette de répétition : marquée simulée, sans écran Paramètres',
        () async {
      final dir = Directory.systemTemp.createTempSync('ecluse_demo_rep_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/index.html').writeAsStringSync('<title>ok</title>');
      final simule = ClientSimule();
      final handler = buildHandler(
        redactService: RedactService(simule),
        webDirectory: dir,
        llms: LlmCatalogue([
          LlmChoice(
              id: 'repetition',
              label: 'Répétition',
              model: 'réponse simulée, pas une IA',
              local: true,
              simule: true,
              client: simule),
        ]),
      );
      final r =
          await handler(Request('GET', Uri.parse('http://localhost/api/llms')));
      final body = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
      expect(body['parametrable'], isFalse);
      final choix =
          (body['choices'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(choix.single['simule'], isTrue);
      final s = await handler(
          Request('GET', Uri.parse('http://localhost/api/settings')));
      expect(s.statusCode, 404);
    });
  });

  group('Audit run-1 : une clé ne suit jamais une adresse de la page', () {
    Map<String, Object?> modele(String id, String provider,
            {String? baseUrl, String? apiKeyEnv}) =>
        {
          'id': id,
          'label': 'L $id',
          'provider': provider,
          'model': 'm',
          if (baseUrl != null) 'baseUrl': baseUrl,
          if (apiKeyEnv != null) 'apiKeyEnv': apiKeyEnv,
        };

    test('scénario de l\'audit : refusé à l\'enregistrement, fichier intact',
        () async {
      final dir = Directory.systemTemp.createTempSync('ecluse_demo_liaison_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/index.html').writeAsStringSync('<title>ok</title>');
      final fichier = File('${dir.path}/ecluse_llms.local.json');
      final store = LlmSettingsStore(
          file: fichier, env: const {'ANTHROPIC_API_KEY': 'sk-FACTICE-0000'})
        ..load();
      final handler = buildHandler(
          redactService: RedactService(_Signe('repli')),
          webDirectory: dir,
          settings: store);
      final r = await handler(Request(
        'POST',
        Uri.parse('http://localhost/api/settings'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'models': [
            modele('piege', 'openai',
                baseUrl: 'http://autre-hote/v1',
                apiKeyEnv: 'ANTHROPIC_API_KEY'),
          ],
        }),
      ));
      expect(r.statusCode, 400);
      final texte = await r.readAsString();
      expect(texte, contains('api.anthropic.com'));
      expect(texte, isNot(contains('FACTICE')));
      expect(fichier.existsSync(), isFalse);
    });

    test('fichier modifié à la main : retiré de la molette, aucun appel',
        () async {
      var appels = 0;
      final mock = MockClient((_) async {
        appels++;
        return http.Response('{}', 200);
      });
      final s = LlmSettings.fromJson({
        'models': [
          modele('piege', 'openai',
              baseUrl: 'https://autre-hote.example/v1',
              apiKeyEnv: 'ANTHROPIC_API_KEY'),
        ],
      });
      final c = s.toCatalogue(const {'ANTHROPIC_API_KEY': 'sk-FACTICE-0000'},
          httpClient: mock);
      expect(c.isEmpty, isTrue);
      expect(c.warnings.single, contains('api.anthropic.com'));
      expect(appels, 0);
    });

    test('OPENAI_API_KEY vers un autre hôte : non autorisée', () {
      final m = LlmDefinition.fromJson(
          modele('o', 'openai', baseUrl: 'https://api.mistral.example/v1'));
      expect(
          LlmSettings.keyStatus(m, const {'OPENAI_API_KEY': 'sk-FACTICE-0000'}),
          'non_autorisee');
    });

    test('autre fournisseur : hôte déclaré côté serveur, HTTPS exigé',
        () async {
      const env = {
        'MISTRAL_API_KEY': 'sk-FACTICE-0000',
        'MISTRAL_API_HOST': 'api.mistral.example',
      };
      late http.Request recue;
      final s = LlmSettings.fromJson({
        'models': [
          modele('mistral', 'openai',
              baseUrl: 'https://api.mistral.example/v1',
              apiKeyEnv: 'MISTRAL_API_KEY'),
        ],
      });
      expect(s.keyBindingErrors(env), isEmpty);
      final c = s.toCatalogue(env, httpClient: MockClient((req) async {
        recue = req;
        return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'ok'}
                }
              ]
            }),
            200);
      }));
      await c.byId('mistral')!.client.complete('t', instruction: 'i');
      expect(recue.url.host, 'api.mistral.example');
      expect(recue.headers['authorization'], 'Bearer sk-FACTICE-0000');

      final enClair = LlmSettings.fromJson({
        'models': [
          modele('mistral', 'openai',
              baseUrl: 'http://api.mistral.example/v1',
              apiKeyEnv: 'MISTRAL_API_KEY'),
        ],
      });
      expect(enClair.keyBindingErrors(env).single, contains('HTTPS'));
    });

    test('nom de clé non lié : sa présence n\'est pas révélée', () {
      final m = LlmDefinition.fromJson(modele('x', 'openai',
          baseUrl: 'https://hote.example/v1', apiKeyEnv: 'AUTRE_API_KEY'));
      expect(LlmSettings.keyStatus(m, const {}), 'non_autorisee');
      expect(
          LlmSettings.keyStatus(m, const {'AUTRE_API_KEY': 'sk-FACTICE-0000'}),
          'non_autorisee');
    });

    test('Anthropic avec la variable d\'un autre fournisseur : refusé', () {
      final m = LlmDefinition.fromJson(
          modele('c', 'anthropic', apiKeyEnv: 'OPENAI_API_KEY'));
      expect(
          LlmSettings.keyStatus(m, const {'OPENAI_API_KEY': 'sk-FACTICE-0000'}),
          'non_autorisee');
    });

    test('serveur local compatible OpenAI : appelé sans la clé OpenAI',
        () async {
      late http.Request recue;
      final s = LlmSettings.fromJson({
        'models': [
          modele('local', 'openai', baseUrl: 'http://localhost:1234/v1'),
        ],
      });
      final c = s.toCatalogue(const {'OPENAI_API_KEY': 'sk-FACTICE-0000'},
          httpClient: MockClient((req) async {
        recue = req;
        return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'ok'}
                }
              ]
            }),
            200);
      }));
      await c.byId('local')!.client.complete('t', instruction: 'i');
      expect(recue.headers.containsKey('authorization'), isFalse);
    });

    test('adresse avec identifiant : refusée', () {
      expect(
          () => LlmDefinition.fromJson(modele('o', 'openai',
              baseUrl: 'https://user:motdepasse@hote.example/v1')),
          throwsFormatException);
    });

    test('erreur réseau : le texte brut de l\'erreur n\'est pas repris',
        () async {
      final client = OpenAiCompatibleClient(
        baseUrl: Uri.parse('https://hote.example/v1'),
        model: 'm',
        apiKey: 'sk-FACTICE-0000',
        httpClient: MockClient((_) async =>
            throw Exception('détail https://hote.example sk-FACTICE-0000')),
      );
      await expectLater(
        client.complete('t', instruction: 'i'),
        throwsA(isA<LlmError>()
            .having((e) => e.message, 'message', isNot(contains('FACTICE')))
            .having(
                (e) => e.message, 'message', isNot(contains('hote.example')))),
      );
    });
  });

  group('P2-436 : modèle cloud d\'Ollama servi par l\'adresse locale', () {
    // Ollama relaie vers ses propres serveurs les modèles dont le nom porte
    // « :cloud » ou « -cloud », par la même adresse locale : le texte masqué
    // quitte alors la machine. « local » ne peut pas reposer sur l'adresse
    // seule.
    LlmDefinition ollama(String model,
            {String provider = 'ollama', String? baseUrl}) =>
        LlmDefinition.fromJson({
          'id': 'o',
          'label': 'L o',
          'provider': provider,
          'model': model,
          if (baseUrl != null) 'baseUrl': baseUrl,
          'onDial': true,
        });

    for (final model in [
      'gpt-oss:120b-cloud',
      'deepseek-v3.1:671b-cloud',
      'glm-4.6:cloud',
      'GPT-OSS:120B-CLOUD',
      ' qwen3-coder:480b-cloud ',
    ]) {
      test('« $model » sur localhost : pas local', () {
        expect(ollama(model).local, isFalse);
        expect(isRelayedCloudModel(model), isTrue);
      });
    }

    test('même règle sur 127.0.0.1 et [::1], et en famille compatible OpenAI',
        () {
      expect(
          ollama('gpt-oss:120b-cloud', baseUrl: 'http://127.0.0.1:11434/v1')
              .local,
          isFalse);
      expect(ollama('glm-4.6:cloud', baseUrl: 'http://[::1]:11434/v1').local,
          isFalse);
      expect(
          ollama('gpt-oss:120b-cloud',
                  provider: 'openai', baseUrl: 'http://localhost:11434/v1')
              .local,
          isFalse);
    });

    for (final model in [
      'llama3.2',
      'mistral:7b',
      'qwen2.5:14b-instruct-q4_K_M',
      'gpt-oss:20b',
      'nuage:latest',
      'cloudy-llama:7b',
    ]) {
      test('« $model » sur localhost : reste local', () {
        expect(ollama(model).local, isTrue);
        expect(isRelayedCloudModel(model), isFalse);
      });
    }

    test('la molette et l\'écran Paramètres le montrent distant', () {
      final s = LlmSettings.fromJson({
        'models': [
          {
            'id': 'nuage',
            'label': 'Nuage',
            'provider': 'ollama',
            'model': 'gpt-oss:120b-cloud',
            'onDial': true,
          },
          {
            'id': 'poste',
            'label': 'Poste',
            'provider': 'ollama',
            'model': 'llama3.2',
            'onDial': true,
          },
        ]
      });
      final c = s.toCatalogue(const {});
      expect(c.byId('nuage')!.toJson()['local'], isFalse);
      expect(c.byId('poste')!.toJson()['local'], isTrue);
    });

    test('appelé sans clé comme avant : c\'est le service local qui relaie',
        () {
      final m = ollama('gpt-oss:120b-cloud');
      expect(LlmSettings.keyStatus(m, const {}), 'inutile');
      final c = LlmSettings.fromJson({
        'models': [m.toJson()]
      }).toCatalogue(const {});
      expect(c.choices.single.id, 'o');
    });
  });
}
