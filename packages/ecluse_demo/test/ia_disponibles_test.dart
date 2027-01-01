/// `GET /api/ia` (P2-1655) : le serveur dit à la page quelles IA sont
/// disponibles, pour la question « Quelle IA répond ? ».
library;

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

Handler _handler({
  LlmClient client = const ClientSimule(),
  LlmCatalogue? llms,
  LlmSettingsStore? settings,
}) =>
    buildHandler(
      redactService: RedactService(client),
      webDirectory: Directory('web'),
      llms: llms,
      settings: settings,
    );

Future<String> _get(Handler handler, String route) async {
  final response =
      await handler(Request('GET', Uri.parse('http://localhost/$route')));
  expect(response.statusCode, 200, reason: route);
  return response.readAsString();
}

Future<List<Object?>> _ia(Handler handler) async =>
    (jsonDecode(await _get(handler, 'api/ia')) as Map<String, dynamic>)['ia']
        as List<Object?>;

LlmSettingsStore _store(Map<String, String> env) {
  final dossier = Directory.systemTemp.createTempSync('ecluse_ia_');
  addTearDown(() => dossier.deleteSync(recursive: true));
  return LlmSettingsStore(file: File('${dossier.path}/absent.json'), env: env)
    ..load();
}

const _simulee = {
  'genre': 'simulee',
  'libelle': 'Réponse simulée',
  'disponible': true,
};

/// Clé et adresses inventées, reconnaissables dans une réponse.
const _cle = 'cle-factice-tassvaux-0042';
const _environnement = {
  'ANTHROPIC_API_KEY': _cle,
  'ECLUSE_OLLAMA_MODEL': 'modele-local',
  'ECLUSE_OLLAMA_URL': 'http://127.0.0.1:11999/v1',
  'ECLUSE_OPENAI_MODEL': 'modele-distant',
  'ECLUSE_OPENAI_LABEL': 'Fournisseur Essai',
  'OPENAI_API_KEY': _cle,
};

void main() {
  test('sans clé ni Ollama, en répétition : la seule réponse simulée',
      () async {
    final molette = LlmCatalogue(const [
      LlmChoice(
          id: 'repetition',
          label: 'Répétition',
          model: 'réponse simulée, pas une IA',
          local: true,
          simule: true,
          client: ClientSimule()),
    ]);
    expect(await _ia(_handler(llms: molette)), [
      {..._simulee, 'llm': 'repetition'}
    ]);
  });

  test('client simulé sans molette : la seule réponse simulée', () async {
    expect(await _ia(_handler()), [_simulee]);
  });

  test('paramètres sans aucune IA : rien n\'est annoncé', () async {
    final store = _store(const {});
    expect(await _ia(_handler(settings: store)), isEmpty);
  });

  test('sur ce poste puis en ligne, avec le nom configuré', () async {
    final store = _store(_environnement);
    expect(await _ia(_handler(settings: store)), [
      {
        'genre': 'poste',
        'libelle': 'Une IA sur ce poste',
        'disponible': true,
        'llm': 'ollama',
      },
      {
        'genre': 'en-ligne',
        'libelle': 'Une IA en ligne : Claude',
        'disponible': true,
        'llm': 'anthropic',
      },
    ]);
  });

  test('une entrée par genre : la présélection l\'emporte sur l\'ordre',
      () async {
    final store =
        _store(const {..._environnement, 'ECLUSE_LLM_DEFAULT': 'openai'});
    final ia = await _ia(_handler(settings: store));
    expect(ia, hasLength(2));
    expect(ia.last, {
      'genre': 'en-ligne',
      'libelle': 'Une IA en ligne : Fournisseur Essai',
      'disponible': true,
      'llm': 'openai',
    });
  });

  test('ni clé, ni adresse, ni nom de variable ou de modèle', () async {
    final corps =
        await _get(_handler(settings: _store(_environnement)), 'api/ia');
    for (final interdit in [
      _cle,
      'tassvaux',
      'http',
      '127.0.0.1',
      '11999',
      'api.openai.com',
      'API_KEY',
      'modele-',
    ]) {
      expect(corps, isNot(contains(interdit)), reason: interdit);
    }
  });

  test('un modèle d\'Ollama relayé dans le nuage est « en ligne »', () async {
    final store = _store(const {'ECLUSE_OLLAMA_MODEL': 'modele:cloud'});
    final ia = await _ia(_handler(settings: store));
    expect((ia.single as Map)['genre'], 'en-ligne');
  });

  test('GET /api/llms rend la même chose qu\'avant', () async {
    final store = _store(_environnement);
    final corps = jsonDecode(await _get(_handler(settings: store), 'api/llms'))
        as Map<String, dynamic>;
    expect(corps.keys, ['default', 'choices', 'parametrable']);
    expect((corps['choices'] as List).first, {
      'id': 'anthropic',
      'label': 'Claude',
      'model': 'claude-sonnet-5',
      'local': false
    });
  });
}
