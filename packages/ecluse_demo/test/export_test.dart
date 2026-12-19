import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// Valeurs sensibles des trois documents d'exemple : aucune ne doit figurer
/// dans l'export (comptes seulement).
const _valeurs = [
  'Souleymane',
  'Keita',
  'Maëlys',
  'Quéré',
  'Anouar',
  'Benali',
  'Lambert',
  'Rosalie',
  'Perrot',
  'Garnier',
  '14 mars 1958',
  'Rett',
  '06 12 34 56 78',
  '056 123',
  'Lilas',
  'Lorient',
  '56100',
  'ATELIER',
];

void main() {
  late Directory web;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_export_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
  });

  tearDown(() => web.deleteSync(recursive: true));

  Future<Handler> session({required bool simulee}) async {
    final service = RedactService(simulee ? const ClientSimule() : _Echo(),
        audit: SessionAudit(simulee: simulee));
    for (final s in exemplesMedicoSocial) {
      await service.process(s.text, instruction: s.instruction);
    }
    return buildHandler(redactService: service, webDirectory: web);
  }

  Future<Response> get(Handler h, String chemin) => Future.sync(
      () => h(Request('GET', Uri.parse('http://localhost/$chemin'))));

  for (final format in ['md', 'txt']) {
    group('export $format', () {
      test('en-tête « session de démonstration » et « simulée »', () async {
        final r = await get(
            await session(simulee: true), 'api/export?format=$format');
        expect(r.statusCode, 200);
        final corps = await r.readAsString();
        expect(corps, contains('SESSION DE DÉMONSTRATION'));
        expect(corps, contains('SESSION SIMULÉE'));
        expect(corps, contains('Seuil d\'agrégation abaissé à 1'));
        // Le seuil utilisé est écrit dans le fichier par le rendu lui-même.
        expect(corps, contains('un compte inférieur à 1'));
      });

      test('session réelle : pas de mention « simulée »', () async {
        final r = await get(
            await session(simulee: false), 'api/export?format=$format');
        final corps = await r.readAsString();
        expect(corps, contains('SESSION DE DÉMONSTRATION'));
        expect(corps, isNot(contains('SIMULÉE')));
        expect(r.headers['content-disposition'], isNot(contains('simulee')));
      });

      test('aucune valeur, aucun texte, aucun jeton', () async {
        final r = await get(
            await session(simulee: true), 'api/export?format=$format');
        final corps = await r.readAsString();
        for (final v in _valeurs) {
          expect(corps, isNot(contains(v)), reason: v);
        }
        // Seuls les deux jetons d'illustration du texte type (« [NOM_1],
        // [NOM_1.2] ») figurent : aucun jeton de la session.
        final jetons = RegExp(r'\[[A-Z_]+_\d+(?:\.\d+)?\]')
            .allMatches(corps)
            .map((m) => m.group(0))
            .toSet();
        expect(jetons, {'[NOM_1]', '[NOM_1.2]'});
        expect(corps.toLowerCase(), isNot(contains('anonymis')));
      });

      test('nom de fichier : lettres, chiffres et . _ - seulement', () async {
        final r = await get(
            await session(simulee: true), 'api/export?format=$format');
        final d = r.headers['content-disposition']!;
        final nom = RegExp(r'filename="([^"]+)"').firstMatch(d)!.group(1)!;
        expect(nom, matches(RegExp(r'^[A-Za-z0-9._-]+$')));
        expect(nom, endsWith('.$format'));
        expect(nom, contains('demo'));
        expect(r.headers['cache-control'], 'no-store');
      });
    });
  }

  test('format inconnu : refus explicite', () async {
    final r = await get(await session(simulee: false), 'api/export?format=pdf');
    expect(r.statusCode, 400);
  });

  test('sans journal : 404 explicite, pas de fichier vide', () async {
    final h =
        buildHandler(redactService: RedactService(_Echo()), webDirectory: web);
    expect((await get(h, 'api/export')).statusCode, 404);
  });

  test('GET /api/etat : booléens et listes fermées, rapport DPO inactif',
      () async {
    final h = await session(simulee: true);
    final r = await get(h, 'api/etat');
    final j = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
    expect(j['simule'], isTrue);
    expect(j['referenceChargee'], isFalse);
    expect(j['rapportDpo'], isFalse);
    // Seules exceptions aux booléens (P2-780) : deux listes d'extensions, tirées
    // d'une liste fermée et jamais d'un fichier déposé.
    expect(j.remove('formats'), extensionsDe(formatsParDefaut));
    expect(j.remove('formatsEnOption'), isEmpty);
    expect(j.values.every((v) => v is bool), isTrue);
  });

  test('l\'export hors boucle locale est refusé (garde d\'hôte)', () async {
    final h = await session(simulee: true);
    final r = await h(Request(
        'GET', Uri.parse('http://evil.example/api/export'),
        headers: {'host': 'evil.example'}));
    expect(r.statusCode, 403);
  });
}

final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText, {required String instruction}) =>
      Future.value(maskedText);
}
