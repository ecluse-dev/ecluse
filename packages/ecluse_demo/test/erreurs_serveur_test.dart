import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-661 : sous erreur, le serveur de démo répond par un code juste et un
/// message fixe, et la console ne recopie ni message d'exception, ni pile,
/// ni texte de l'utilisateur (attaques 2, 14, 15 et 16 de P2-655).

// Canaris synthétiques : nom inventé, NIR à clé calculée (jamais réel).
const String _nom = 'Clairence Vautrin';
const String _nir = '2 15 03 25 056 123 33';
const String _texte = 'Mme $_nom, sécurité sociale $_nir, a été reçue.';
const List<String> _canaris = [_nom, 'Vautrin', _nir, '056 123', 'sécurité'];

/// LLM dont l'exception recopie le texte qu'il a reçu (déjà masqué) et un
/// nom : le pire cas pour une console qui afficherait `toString()`.
final class _LlmQuiLeveStateError implements LlmClient {
  @override
  Future<String> complete(String maskedText, {required String instruction}) =>
      throw StateError('état : $maskedText pour $_nom');
}

final class _LlmQuiLeveException implements LlmClient {
  @override
  Future<String> complete(String maskedText, {required String instruction}) =>
      throw FormatException('texte reçu : $maskedText', _nom);
}

/// Capture d'un flux de sortie : tout ce que `lib/` y écrit.
final class _Capture implements Stdout {
  final StringBuffer tampon = StringBuffer();

  @override
  void writeln([Object? object = '']) => tampon.writeln(object);

  @override
  void write(Object? object) => tampon.write(object);

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      tampon.writeAll(objects, separator);

  @override
  void writeCharCode(int charCode) => tampon.writeCharCode(charCode);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Request _post(Object body) => Request(
      'POST',
      Uri.parse('http://localhost/api/process'),
      headers: {'content-type': 'application/json'},
      body: body,
    );

void main() {
  late Directory dossierWeb;

  setUp(() {
    dossierWeb = Directory.systemTemp.createTempSync('ecluse_demo_err_');
    File('${dossierWeb.path}/index.html')
        .writeAsStringSync('<title>ok</title>');
  });

  tearDown(() => dossierWeb.deleteSync(recursive: true));

  /// Rejoue [requete] contre un serveur dont le LLM est [llm] ; renvoie
  /// le code, le corps et ce qui a été écrit sur la sortie standard et la
  /// sortie d'erreur.
  Future<({int code, String corps, String console})> joue(
      LlmClient llm, Request requete) async {
    final sortie = _Capture();
    final erreur = _Capture();
    late Response reponse;
    late String corps;
    await IOOverrides.runZoned(() async {
      final handler = buildHandler(
        redactService: RedactService(llm),
        webDirectory: dossierWeb,
      );
      reponse = await handler(requete);
      corps = await reponse.readAsString();
    }, stdout: () => sortie, stderr: () => erreur);
    return (
      code: reponse.statusCode,
      corps: corps,
      console: '${sortie.tampon}${erreur.tampon}',
    );
  }

  void sansFuite(String sortie, {required String voie}) {
    for (final canari in _canaris) {
      expect(sortie, isNot(contains(canari)), reason: '$voie : $canari');
    }
    // Ni nom de classe d'exception, ni pile (chemins de fichiers Dart).
    for (final trace in ['StateError', 'FormatException', '.dart', '#0']) {
      expect(sortie, isNot(contains(trace)), reason: '$voie : $trace');
    }
  }

  group('JSON illisible (attaque 2)', () {
    test('JSON invalide -> 400 au message fixe, sans écho', () async {
      final r = await joue(
          _LlmQuiLeveStateError(), _post('{"text": "$_nom", "instruction": '));
      expect(r.code, 400);
      expect(
          jsonDecode(r.corps), {'error': 'Requête illisible (JSON invalide).'});
      sansFuite(r.corps, voie: 'corps');
      sansFuite(r.console, voie: 'console');
    });

    test('UTF-8 invalide -> 400 au message fixe', () async {
      final r = await joue(_LlmQuiLeveStateError(),
          _post([...utf8.encode('{"text":"$_nom'), 0xff, 0xfe]));
      expect(r.code, 400);
      expect(
          jsonDecode(r.corps), {'error': 'Requête illisible (JSON invalide).'});
      sansFuite(r.corps, voie: 'corps');
    });
  });

  group('exception inattendue (attaques 14, 15 et 16)', () {
    final corpsValide = jsonEncode({'text': _texte, 'instruction': 'Résume.'});

    test('LLM qui lève une StateError chargée du texte masqué -> 500 fixe',
        () async {
      final r = await joue(_LlmQuiLeveStateError(), _post(corpsValide));
      expect(r.code, 500);
      expect(
          jsonDecode(r.corps), {'error': 'Erreur interne du serveur de démo.'});
      sansFuite(r.corps, voie: 'corps');
      sansFuite(r.console, voie: 'console');
      expect(r.console, contains('erreur interne'));
    });

    test('LLM qui lève une autre exception chargée du texte -> 500 fixe',
        () async {
      final r = await joue(_LlmQuiLeveException(), _post(corpsValide));
      expect(r.code, 500);
      expect(
          jsonDecode(r.corps), {'error': 'Erreur interne du serveur de démo.'});
      sansFuite(r.corps, voie: 'corps');
      sansFuite(r.console, voie: 'console');
    });

    test('réponse de fournisseur mal typée (text: 123) -> 500 fixe, sans pile',
        () async {
      final fournisseur = MockClient((_) async => http.Response(
          jsonEncode({
            'content': [
              {'type': 'text', 'text': 123},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'}));
      final r = await joue(
          AnthropicClient(apiKey: 'cle-fictive', httpClient: fournisseur),
          _post(corpsValide));
      expect(r.code, 500);
      expect(
          jsonDecode(r.corps), {'error': 'Erreur interne du serveur de démo.'});
      sansFuite(r.corps, voie: 'corps');
      sansFuite(r.console, voie: 'console');
      expect(r.console, isNot(contains('subtype')));
    });

    test('une erreur LlmError reste un refus motivé (comportement conservé)',
        () async {
      final r = await joue(_LlmQuiLeveLlmError(), _post(corpsValide));
      expect(r.code, 200);
      expect(jsonDecode(r.corps), {'error': 'Service indisponible.'});
    });
  });
}

final class _LlmQuiLeveLlmError implements LlmClient {
  @override
  Future<String> complete(String maskedText, {required String instruction}) =>
      throw const LlmError('Service indisponible.');
}
