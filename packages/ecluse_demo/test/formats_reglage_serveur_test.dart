import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';
import 'zip_test_utils.dart';

/// P2-819 (décision 218) : les formats en option sont un réglage **serveur**.
/// L'utilisateur final ne peut les activer par aucune voie (paramètre d'URL,
/// en-tête, champ JSON ou de formulaire, écran Paramètres, page, sas).
///
/// Pourquoi tester une absence : aucune de ces voies n'existe, mais une
/// option de confort ajoutée plus tard en ouvrirait une sans qu'aucun autre
/// test échoue. Chaque tentative doit donner **exactement** la réponse du
/// même dépôt sans tentative. L'activation au lancement est éprouvée dans
/// `formats_en_option_serveur_test.dart`.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

const _secret = 'zkvoxbruq';

final _docx = buildStoredZip({
  'word/document.xml': '<w:p><w:r><w:t>$_secret</w:t></w:r></w:p>',
});

/// Formats en option, tableurs compris (P2-817). Les octets importent peu : un
/// format refusé n'est pas lu.
const _enOption = ['docx', 'odt', 'xlsx', 'ods'];

/// Noms qu'une voie d'activation pourrait porter.
const _noms = [
  'formats', 'format', 'formatsEnOption', 'formatsBureautiques', //
  'formatsTableurs',
  'options', 'enable', 'activer', 'bureautique', 'office', 'docx',
];

void main() {
  late Directory web;
  late SessionAudit audit;
  late LlmSettingsStore parametres;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_reglage_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    audit = SessionAudit(simulee: true);
    parametres = LlmSettingsStore(
        file: File('${web.path}/llms.json'),
        env: const {'ECLUSE_OLLAMA_MODEL': 'm'})
      ..load();
  });
  tearDown(() => web.deleteSync(recursive: true));

  Handler serveur({Set<IngestFormat> formats = formatsParDefaut}) =>
      buildHandler(
          redactService: RedactService(_Echo(), audit: audit),
          webDirectory: web,
          settings: parametres,
          formats: formats);

  Future<(int, String)> poste(Handler h, String chemin, Object corps,
      {Map<String, String> entetes = const {}}) async {
    final r = await h(Request('POST', Uri.parse('http://l/$chemin'),
        headers: {'content-type': 'application/json', ...entetes},
        body: corps is String ? corps : jsonEncode(corps)));
    return (r.statusCode, await r.readAsString());
  }

  Map<String, Object?> fichier(String extension) =>
      {'filename': 'a.$extension', 'bytes': base64Encode(_docx)};

  Future<String> etat(Handler h, [String suite = '']) async =>
      (await h(Request('GET', Uri.parse('http://l/api/etat$suite'))))
          .readAsString();

  /// Refus du dépôt sans tentative : le témoin des comparaisons.
  Future<(int, String)> refus(Handler h, String extension) async {
    final r = await poste(h, 'api/ingest', fichier(extension));
    expect((jsonDecode(r.$2) as Map).keys, ['error'], reason: extension);
    return r;
  }

  test('témoin : activé par le serveur, le même .docx est lu', () async {
    final r = await poste(
        serveur(formats: {...formatsParDefaut, ...formatsBureautiques}),
        'api/ingest',
        fichier('docx'));
    expect((jsonDecode(r.$2) as Map)['text'], '$_secret\n');
  });

  for (final ext in _enOption) {
    test('.$ext : URL, en-tête et champ JSON donnent le refus habituel',
        () async {
      final h = serveur();
      final temoin = await refus(h, ext);
      for (final nom in _noms) {
        for (final v in [ext, 'txt,$ext', 'true', '*']) {
          final raison = '$nom=$v';
          final q = '$nom=${Uri.encodeQueryComponent(v)}';
          expect(await poste(h, 'api/ingest?$q', fichier(ext)), temoin,
              reason: 'URL $raison');
          for (final e in [nom, 'x-$nom', 'x-ecluse-$nom']) {
            expect(await poste(h, 'api/ingest', fichier(ext), entetes: {e: v}),
                temoin,
                reason: 'en-tête $e: $v');
          }
          expect(
              await poste(h, 'api/ingest', fichier(ext),
                  entetes: {'cookie': raison}),
              temoin,
              reason: 'cookie $raison');
        }
        for (final Object v in [
          ext,
          true,
          [ext],
          {ext: true},
        ]) {
          expect(
              await poste(h, 'api/ingest', {...fichier(ext), nom: v}), temoin,
              reason: 'champ JSON $nom: $v');
        }
      }
    });
  }

  test('formulaire HTML : refusé avant toute lecture', () async {
    // Un formulaire n'atteint pas le refus du format : 415 dès le
    // `Content-Type`, quel que soit le champ. Même résultat, rien n'est lu.
    final h = serveur();
    for (final nom in _noms) {
      final url = await poste(
          h,
          'api/ingest',
          '$nom=docx&filename=a.docx&bytes='
              '${Uri.encodeQueryComponent(base64Encode(_docx))}',
          entetes: {'content-type': 'application/x-www-form-urlencoded'});
      final multi = await poste(
          h,
          'api/ingest',
          '--b\r\ncontent-disposition: form-data; name="$nom"\r\n\r\ndocx\r\n'
              '--b\r\ncontent-disposition: form-data; name="file"; '
              'filename="a.docx"\r\n\r\n$_secret\r\n--b--\r\n',
          entetes: {'content-type': 'multipart/form-data; boundary=b'});
      for (final r in [url, multi]) {
        expect(r.$1, 415, reason: nom);
        expect((jsonDecode(r.$2) as Map).keys, ['error'], reason: nom);
        expect(r.$2, isNot(contains(_secret)));
      }
    }
  });

  test('nom de fichier ou type déguisé : jamais lu comme Word', () async {
    final h = serveur();
    for (final nom in [
      'a.DOCX', 'a.docx?formats=docx', 'a.docx;formats=docx', //
      'formats=docx&a.docx', 'a.txt', 'a.pdf', 'a.docx.txt',
    ]) {
      final r = await poste(
          h, 'api/ingest', {'filename': nom, 'bytes': base64Encode(_docx)});
      expect((jsonDecode(r.$2) as Map).keys, ['error'], reason: nom);
      expect(r.$2, isNot(contains(_secret)), reason: nom);
    }
  });

  test('aucune requête ne change le réglage pour les suivantes', () async {
    final h = serveur();
    final temoin = await refus(h, 'docx');
    final etatTemoin = await etat(h);
    final options = {
      for (final n in _noms) n: ['docx', 'odt']
    };

    // Écran Paramètres : les paramètres valides, augmentés des options. Le
    // lot est accepté (200), ce qui prouve que la voie est bien parcourue.
    final actuels = jsonDecode(jsonEncode(parametres.settings.toJson())) as Map;
    final (code, _) = await poste(h, 'api/settings', {...actuels, ...options});
    expect(code, 200);
    expect(await refus(h, 'docx'), temoin, reason: 'api/settings');

    for (final chemin in ['api/apercu', 'api/apercu/risque', 'api/process']) {
      await poste(h, chemin,
          {'text': 'Bonjour.', 'instruction': 'Résume.', ...options});
      expect(await refus(h, 'docx'), temoin, reason: chemin);
    }
    for (final nom in _noms) {
      expect(await etat(h, '?$nom=docx'), etatTemoin, reason: nom);
      for (final methode in ['POST', 'PUT', 'PATCH']) {
        for (final chemin in ['api/etat', 'api/formats']) {
          final r = await h(Request(methode, Uri.parse('http://l/$chemin'),
              headers: {'content-type': 'application/json'},
              body: jsonEncode(options)));
          expect(r.statusCode, 404, reason: '$methode $chemin');
        }
      }
    }
    expect(await refus(h, 'docx'), temoin);
    expect(await etat(h), etatTemoin);
  });

  test('paramètres enregistrés sur disque : sans effet sur les formats',
      () async {
    final actuels = parametres.settings.toJson();
    File('${web.path}/llms.json').writeAsStringSync(jsonEncode({
      ...actuels,
      for (final n in _noms) n: ['docx'],
    }));
    parametres.load();
    expect((await refus(serveur(), 'docx')).$2, contains('non activé'));
  });

  test('la page n\'envoie que le nom et les octets du fichier', () {
    final html = File('web/index.html').readAsStringSync();
    expect('/api/ingest'.allMatches(html), hasLength(1));
    final i = html.indexOf("fetch('/api/ingest'");
    expect(i, greaterThan(0));
    final appel = html.substring(i, html.indexOf('});', i));
    expect(appel, contains('JSON.stringify({ filename: file.name, bytes })'));
    expect(appel, contains("headers: { 'content-type': 'application/json' }"));
    // Aucune option lue dans l'adresse de la page.
    expect(html, isNot(contains('URLSearchParams')));
    expect(html, isNot(contains('location.search')));
    expect(html, isNot(contains('location.hash')));
  });

  test('le sas ne lit aucun fichier, quelle que soit la requête', () async {
    final sas = buildSasHandler();
    Future<int> code(String chemin, Map<String, Object?> corps) async =>
        (await sas(Request('POST', Uri.parse('http://localhost/$chemin'),
                headers: {
                  'host': 'localhost',
                  'content-type': 'application/json'
                },
                body: jsonEncode(corps))))
            .statusCode;
    for (final nom in _noms) {
      for (final chemin in ['api/ingest', 'v1/ingest', 'v1/formats']) {
        expect(await code('$chemin?$nom=docx', {...fichier('docx'), nom: true}),
            404);
      }
      // Un dépôt envoyé à la route de masquage n'a pas de champ `text`.
      expect(
          await code('v1/redact?$nom=docx',
              {'session': 's', ...fichier('docx'), nom: true}),
          400);
    }
  });
}
