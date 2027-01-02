import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Erreur renvoyée par un [LlmClient] — jamais une exception non gérée :
/// la démo doit afficher un message clair plutôt que planter en pleine
/// présentation.
final class LlmError implements Exception {
  const LlmError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Contrat commun à tous les clients LLM d'Écluse.
///
/// Le prompt envoyé au fournisseur ne doit **jamais** contenir que le
/// texte déjà masqué par `Ecluse.redact` — jamais le texte original, jamais
/// la table de correspondance. C'est la responsabilité de l'appelant
/// (`RedactService`), pas de l'implémentation de [LlmClient].
abstract interface class LlmClient {
  /// Envoie [maskedText] au LLM avec la consigne [instruction] et retourne
  /// sa réponse brute (jetons `[NOM_1]` etc. toujours présents).
  Future<String> complete(String maskedText, {required String instruction});
}

/// Consigne système rappelant au LLM de préserver les jetons Écluse tels
/// quels. Indispensable : sans elle, un LLM reformule ou traduit
/// spontanément `[NOM_1]` et la restauration échoue silencieusement.
const String tokenPreservationSystemPrompt =
    'Le texte contient des identifiants entre crochets, par exemple '
    "[NOM_1]. Conserve-les strictement à l'identique dans ta réponse, sans "
    'jamais les reformuler ni les remplacer. Un identifiant tel que [NOM_1.2] '
    'désigne la même personne que [NOM_1], écrite autrement : recopie-le tel '
    'quel, point compris.';

/// Taille maximale lue d'une réponse du fournisseur (4 Mio). Une réponse
/// d'IA à une consigne de démo tient en quelques kilo-octets ; au-delà, le
/// corps est refusé avant d'être entièrement chargé en mémoire (P2-431).
const int maxLlmResponseBytes = 4 << 20;

/// P2-1862 : le même client sert une IA sur ce poste et une IA en ligne, et ne
/// sait pas laquelle. Le message vaut pour les deux, dit quoi faire, et ne
/// promet pas que rien n'est parti.
const LlmError _iaMuette = LlmError(
  'L\'IA n\'a pas répondu. Vérifiez qu\'elle est démarrée (IA sur ce poste) '
  'ou que le réseau fonctionne (IA en ligne), puis appuyez de nouveau sur '
  '« Vérifier ce qui part ».',
);

/// Envoie [body] en POST JSON et renvoie le corps décodé, ou lève une
/// [LlmError] lisible. Commun aux trois clients : la démo doit réagir de la
/// même façon à une panne, quel que soit le fournisseur choisi.
///
/// Les messages d'erreur ne reprennent jamais le corps de la réponse : un
/// fournisseur peut y renvoyer une partie du prompt, et l'interface les
/// affiche tels quels.
///
/// Les redirections ne sont **jamais** suivies (P2-431) : `dart:io` suit un
/// « 303 See Other » reçu sur un POST et recopie alors les en-têtes vers la
/// nouvelle adresse, même sur un autre hôte, sauf une courte liste
/// (`authorization`, `cookie`…) qui ne contient ni `x-api-key` (Anthropic)
/// ni `x-goog-api-key` (Gemini). Une réponse 3xx est donc une erreur, sans
/// l'adresse proposée dans le message.
Future<Map<String, dynamic>> _postJson(
  http.Client client,
  Uri endpoint, {
  required Map<String, String> headers,
  required Map<String, Object?> body,
  required Duration timeout,
}) async {
  final request = http.Request('POST', endpoint)
    ..followRedirects = false
    ..headers.addAll({...headers, 'content-type': 'application/json'})
    ..body = jsonEncode(body);

  final List<int> bytes;
  try {
    bytes = await _sendBounded(client, request).timeout(timeout);
  } on LlmError {
    rethrow;
  } on TimeoutException {
    throw _iaMuette;
  } catch (_) {
    // Le texte brut de l'erreur n'est jamais repris : il peut contenir
    // l'adresse complète, voire un en-tête (audit run-1, durcissement).
    throw _iaMuette;
  }

  try {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is Map<String, dynamic>) return decoded;
  } on FormatException {
    // Traité juste en dessous, comme un objet absent.
  }
  throw const LlmError(
    'Réponse de l\'IA illisible (format inattendu).',
  );
}

/// Envoie [request] et lit au plus [maxLlmResponseBytes] octets du corps.
/// Le flux est abandonné dès que le plafond est dépassé : une réponse
/// démesurée n'est jamais chargée en entier.
Future<List<int>> _sendBounded(
    http.Client client, http.BaseRequest request) async {
  final response = await client.send(request);
  final status = response.statusCode;
  if (status != 200) {
    // Le corps n'est pas lu : on libère la connexion sans l'attendre.
    unawaited(response.stream.listen(null).cancel());
    if (status >= 300 && status < 400) {
      throw LlmError(
        'L\'IA a demandé une redirection, refusée '
        '(HTTP $status) : vérifiez l\'adresse de l\'API.',
      );
    }
    throw LlmError(
      'L\'IA a renvoyé une erreur (HTTP $status).',
    );
  }
  final declared = response.contentLength;
  if (declared != null && declared > maxLlmResponseBytes) {
    unawaited(response.stream.listen(null).cancel());
    throw _tropVolumineuse;
  }
  final builder = BytesBuilder(copy: false);
  await for (final chunk in response.stream) {
    if (builder.length + chunk.length > maxLlmResponseBytes) {
      // Sortir de la boucle annule l'abonnement au flux.
      throw _tropVolumineuse;
    }
    builder.add(chunk);
  }
  return builder.takeBytes();
}

const LlmError _tropVolumineuse = LlmError(
  'Réponse de l\'IA trop volumineuse (plus de 4 Mio), refusée.',
);

const LlmError _contenuAbsent =
    LlmError('Réponse de l\'IA illisible (contenu absent).');

/// Client pour l'API Messages d'Anthropic (Claude).
final class AnthropicClient implements LlmClient {
  AnthropicClient({
    required this.apiKey,
    this.model = 'claude-sonnet-5',
    this.timeout = const Duration(seconds: 30),
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  final String apiKey;
  final String model;
  final Duration timeout;
  final http.Client _httpClient;

  static final Uri _endpoint =
      Uri.parse('https://api.anthropic.com/v1/messages');

  @override
  Future<String> complete(
    String maskedText, {
    required String instruction,
  }) async {
    final decoded = await _postJson(
      _httpClient,
      _endpoint,
      headers: {'x-api-key': apiKey, 'anthropic-version': '2023-06-01'},
      body: {
        'model': model,
        'max_tokens': 1024,
        'system': tokenPreservationSystemPrompt,
        'messages': [
          {'role': 'user', 'content': '$instruction\n\n$maskedText'},
        ],
      },
      timeout: timeout,
    );

    final content = decoded['content'];
    if (content is! List) throw _contenuAbsent;
    final buffer = StringBuffer();
    for (final block in content) {
      if (block is Map<String, dynamic> && block['type'] == 'text') {
        buffer.write(block['text'] as String? ?? '');
      }
    }
    return buffer.toString();
  }
}

/// Client pour toute API au format « chat completions » d'OpenAI.
///
/// Un seul adaptateur couvre OpenAI et les fournisseurs qui reprennent ce
/// format (dont Ollama en local, via `http://localhost:11434/v1`) : seuls
/// [baseUrl], [model] et la clé changent. Sans [apiKey] (cas d'Ollama),
/// aucun en-tête `Authorization` n'est envoyé.
final class OpenAiCompatibleClient implements LlmClient {
  OpenAiCompatibleClient({
    required this.baseUrl,
    required this.model,
    this.apiKey,
    this.timeout = const Duration(seconds: 60),
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  /// Racine de l'API, sans `/chat/completions` (ex. `https://api.openai.com/v1`).
  final Uri baseUrl;
  final String model;
  final String? apiKey;
  final Duration timeout;
  final http.Client _httpClient;

  Uri get _endpoint {
    final racine = baseUrl.toString().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$racine/chat/completions');
  }

  @override
  Future<String> complete(
    String maskedText, {
    required String instruction,
  }) async {
    final key = apiKey;
    final decoded = await _postJson(
      _httpClient,
      _endpoint,
      headers: {
        if (key != null && key.isNotEmpty) 'authorization': 'Bearer $key',
      },
      body: {
        'model': model,
        'messages': [
          {'role': 'system', 'content': tokenPreservationSystemPrompt},
          {'role': 'user', 'content': '$instruction\n\n$maskedText'},
        ],
      },
      timeout: timeout,
    );

    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) throw _contenuAbsent;
    final first = choices.first;
    final message = first is Map<String, dynamic> ? first['message'] : null;
    final content = message is Map<String, dynamic> ? message['content'] : null;
    if (content is! String) throw _contenuAbsent;
    return content;
  }
}

/// Client pour l'API `generateContent` de Gemini (Google).
///
/// La clé part dans l'en-tête `x-goog-api-key`, jamais dans l'URL : une URL
/// finit volontiers dans un journal (proxy, message d'erreur).
final class GeminiClient implements LlmClient {
  GeminiClient({
    required this.apiKey,
    required this.model,
    this.timeout = const Duration(seconds: 60),
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  final String apiKey;
  final String model;
  final Duration timeout;
  final http.Client _httpClient;

  Uri get _endpoint => Uri.https(
        'generativelanguage.googleapis.com',
        '/v1beta/models/$model:generateContent',
      );

  @override
  Future<String> complete(
    String maskedText, {
    required String instruction,
  }) async {
    final decoded = await _postJson(
      _httpClient,
      _endpoint,
      headers: {'x-goog-api-key': apiKey},
      body: {
        'systemInstruction': {
          'parts': [
            {'text': tokenPreservationSystemPrompt},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': '$instruction\n\n$maskedText'},
            ],
          },
        ],
      },
      timeout: timeout,
    );

    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) throw _contenuAbsent;
    final first = candidates.first;
    final content = first is Map<String, dynamic> ? first['content'] : null;
    final parts = content is Map<String, dynamic> ? content['parts'] : null;
    if (parts is! List) throw _contenuAbsent;
    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is Map<String, dynamic>) {
        buffer.write(part['text'] as String? ?? '');
      }
    }
    return buffer.toString();
  }
}
