import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-1463 : la page écrit la taille maximale près de la zone de dépôt et
/// refuse un fichier plus gros **avant de le lire**. La borne est lue dans
/// `web/index.html`, puis confrontée au serveur : sans cela, la page et le
/// serveur pourraient diverger sans qu'aucun test ne le voie.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  final html = File('web/index.html').readAsStringSync();

  int borneDeLaPage() {
    final m = RegExp(r'const TAILLE_MAX_DEPOT = 15 \* 1024 \* 1024 - (\d+);')
        .firstMatch(html);
    expect(m, isNotNull, reason: 'borne de dépôt introuvable dans la page');
    return 15 * 1024 * 1024 - int.parse(m![1]!);
  }

  test('la zone de dépôt écrit la taille maximale', () {
    final debut = html.indexOf('id="depot-bornes"');
    expect(html.substring(debut, debut + 300), contains('moins de 15 Mio'));
  });

  test('un fichier trop gros est refusé avant toute lecture et tout envoi', () {
    final debut = html.indexOf('async function ingestFile(file)');
    final corps = html.substring(debut, debut + 1800);
    final controle = corps.indexOf('if (refuseTropGros(file)) return;');
    expect(controle, greaterThanOrEqualTo(0));
    expect(controle, lessThan(corps.indexOf('setBusy(true)')));
    expect(controle, lessThan(corps.indexOf('file.arrayBuffer()')));

    final f = html.indexOf('function refuseTropGros(file)');
    final refus = html.substring(f, debut);
    expect(refus, contains('file.size <= TAILLE_MAX_DEPOT'));
    expect(refus, contains('afficheRefusDepot(motif)'));
    // Ni lecture, ni envoi ; le motif ne reprend ni le nom ni le contenu.
    for (final interdit in ['arrayBuffer', 'fetch(', 'file.name']) {
      expect(refus, isNot(contains(interdit)));
    }
  });

  group('face au serveur', () {
    late Directory web;
    late Handler handler;

    setUp(() {
      web = Directory.systemTemp.createTempSync('ecluse_taille_');
      File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
      handler = buildHandler(
          redactService: RedactService(_Echo()), webDirectory: web);
    });

    tearDown(() => web.deleteSync(recursive: true));

    Future<int> statut(int octets) async {
      final r = await handler(Request(
        'POST',
        Uri.parse('http://l/api/ingest'),
        headers: {'content-type': 'application/json'},
        // Nom de 255 caractères, le plus long qu'un système de fichiers donne.
        body: jsonEncode({
          'filename': '${'é' * 251}.png',
          'bytes': base64Encode(List.filled(octets, 0)),
        }),
      ));
      return r.statusCode;
    }

    test('le plus gros fichier que la page envoie n\'est pas un 413', () async {
      expect(await statut(borneDeLaPage()), isNot(413));
    });

    test('à 15 Mio, le serveur refuse : la page ne promet pas davantage',
        () async {
      expect(await statut(15 * 1024 * 1024), 413);
    });
  });
}
