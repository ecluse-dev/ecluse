import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// P2-1762 (`agent/specs/P2-1700.md`) : les mots de métier restants. Hors de la
/// section « Pour les développeurs », une même chose a un seul mot : « demande »
/// (pas « consigne »), « courriel » (pas « email »), « maladie » (pas
/// « pathologie » dans le résultat) ; ni « LLM » ni « F ≈ » venus du serveur.
/// Lu dans les fichiers, sans navigateur.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  final html = File('web/index.html').readAsStringSync();
  final corps = html
      .substring(html.indexOf('</style>'), html.indexOf('<script'))
      .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  final debutDev = corps.indexOf('<details class="developpeurs repli"');
  final horsDev =
      corps.substring(0, debutDev) + corps.substring(corps.indexOf('</main>'));
  final texte = [
    horsDev.replaceAll(RegExp(r'<[^>]*>'), ' '),
    ...RegExp(r'(?:title|aria-label|placeholder)="([^"]*)"')
        .allMatches(horsDev)
        .map((m) => m[1]!),
  ].join(' | ').replaceAll(RegExp(r'\s+'), ' ');

  // Les phrases écrites par la page : les chaînes du script qui portent une
  // espace, sans les commentaires ni les motifs de `motsCourants`.
  final script = html
      .substring(html.indexOf('<script'), html.lastIndexOf('</script>'))
      .split('\n')
      .where((l) => !l.trimLeft().startsWith('//'))
      .join('\n');
  final phrases = RegExp(r"'((?:[^'\\\n]|\\.)*)'")
      .allMatches(script)
      .map((m) => m[1]!)
      .where((s) => s.contains(' '))
      .join(' | ');

  final interdits = RegExp(
      r'\b[Cc]onsigne\b(?!-)|\be-?mails?\b|\bpathologies?\b|'
      r'généralisations?\b|\bMarkdown\b|Charger un CSV|est signalé(?!e)|\bLLM\b',
      caseSensitive: false);

  test('le texte et les libellés de la page', () {
    expect(interdits.allMatches(texte).map((m) => m[0]).toList(), isEmpty);
  });

  test('les phrases écrites par le script', () {
    expect(interdits.allMatches(phrases).map((m) => m[0]).toList(), isEmpty);
    // Les libellés d'un seul mot, que le filtre ci-dessus ne voit pas.
    expect(script, isNot(contains("email: 'email")));
    expect(script, isNot(contains("EMAIL: 'E-mail'")));
    expect(corps, isNot(contains('>email<')));
  });

  group('les messages du serveur', () {
    late Directory web;
    late EcluseReference reference;

    setUpAll(() async {
      reference =
          EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
      await reference.preload();
      await reference.rareDiseases.load();
    });
    setUp(() {
      web = Directory.systemTemp.createTempSync('ecluse_demo_web_');
      File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    });
    tearDown(() => web.deleteSync(recursive: true));

    Future<Map<String, dynamic>> poste(
        String route, Map<String, Object> corps) async {
      final handler = buildHandler(
          redactService: RedactService(_Echo(), reference: reference),
          webDirectory: web);
      final r = await handler(Request('POST', Uri.parse('http://l/$route'),
          headers: {'host': '127.0.0.1', 'content-type': 'application/json'},
          body: jsonEncode(corps)));
      return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
    }

    test('demande vide', () async {
      for (final route in ['api/apercu', 'api/process']) {
        final r = await poste(route, {'text': 'Bonjour.', 'instruction': ' '});
        expect(r['error'], 'Écrivez votre demande à l\'IA.', reason: route);
      }
    });

    test('texte trop long', () {
      expect(messageTexteTropLong, startsWith('Texte ou demande de plus de'));
    });

    test('« Expliquer » dit le nombre de personnes, sans « F »', () async {
      final r = await poste('api/process', {
        'text': 'Une infirmière de 61 ans, à Rioz, témoigne.',
        'instruction': 'Résume.'
      });
      final recit = (r['risque'] as Map)['explication'] as String;
      expect(recit, isNot(matches(RegExp(r'F [≈≥:=]|\d\.\d\d|\bQI\b'))));
      // Le même nombre, écrit comme sur la carte (une décimale sous 1 000).
      final f = (r['risque'] as Map)['f'] as num;
      final dit =
          f.toStringAsFixed(1).replaceFirst('.0', '').replaceFirst('.', ',');
      expect(recit, contains('environ $dit personnes partagent ces indices'));
    });

    // Risque plafonné (« au mieux moyen ») et bande « élevé » : la sonde de
    // #2451 y a trouvé des « F ≈ » restés tels quels.
    test('« Expliquer » sans « F » quand la bande est plafonnée', () async {
      for (final texte in [
        'Une personne, infirmière de 61 ans, à Vesoul, témoigne.',
        'Une personne, enseignante de 61 ans, témoigne.',
        'Une personne, infirmière de 61 ans, à Saint-Rémy, témoigne.',
      ]) {
        final r = await poste(
            'api/process', {'text': texte, 'instruction': 'Résume.'});
        final recit = (r['risque'] as Map)['explication'] as String;
        expect(recit, isNot(matches(RegExp(r'F [≈≥:=]'))), reason: texte);
        expect(recit, isNot(matches(RegExp(r'FAIBLE|MOYEN|ELEVE|eleve'))),
            reason: texte);
      }
    });
  });

  test('les erreurs d\'une vraie IA et les refus ne disent pas « LLM »', () {
    for (final f in [
      'lib/src/llm_client.dart',
      'lib/src/server.dart',
      'lib/src/redact_service.dart',
    ]) {
      final messages = File(f)
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('//'))
          .expand((l) => RegExp(r'''(['"])((?:(?!\1)[^\\]|\\.)*)\1''')
              .allMatches(l)
              .map((m) => m[2]!))
          .where((s) => s.contains(' ') && !s.startsWith('Écluse démo'));
      expect(messages.where((s) => RegExp(r'\bLLM\b|\bconsigne\b').hasMatch(s)),
          isEmpty,
          reason: f);
    }
  });

  test('un fichier bureautique abîmé est dit en mots courants', () {
    final debut = html.indexOf('function motsCourants(message)');
    final f = html.substring(debut, html.indexOf('function setStatus', debut));
    expect(f, contains('est abîmé'));
  });
}
