import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_redact/ecluse_redact.dart' show DecisionApercu;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-680 (constats A12 b et c de P2-677) : un fichier refusé à
/// l'ingestion, un texte refusé pour NUL et un aperçu inconnu laissent une
/// entrée `ingest_refused` (motif fixe), comptée dans « Fichiers refusés
/// (non lus) » du rapport DPO. Ni nom de fichier ni contenu dans le journal.
/// Données synthétiques.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

// Un nom de fichier qui porte un nom de personne : il ne doit jamais
// atteindre le journal.
const _nomDeFichier = 'Dossier_Perrot_Rosalie.png';

void main() {
  late Directory web;
  late SessionAudit audit;
  late RedactService service;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_refus_ingest_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    audit = SessionAudit(simulee: false);
    service = RedactService(_Echo(), audit: audit);
    handler = buildHandler(redactService: service, webDirectory: web);
  });

  tearDown(() {
    service.apercus.fermerTout();
    web.deleteSync(recursive: true);
  });

  List<Map<String, dynamic>> entrees() => [
        for (final l in const LineSplitter().convert(audit.journalJsonl()))
          jsonDecode(l) as Map<String, dynamic>,
      ];

  List<Map<String, dynamic>> refus() =>
      entrees().where((e) => e['op'] == 'ingest_refused').toList();

  Future<Map<String, dynamic>> post(String chemin, Object corps) async {
    final r = await handler(Request(
        'POST', Uri.parse('http://localhost/$chemin'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(corps)));
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> depose(String nom, List<int> octets) =>
      post('api/ingest', {'filename': nom, 'bytes': base64Encode(octets)});

  void sansValeur() {
    final brut = audit.journalJsonl();
    for (final v in ['Perrot', 'Rosalie', 'Dossier_', '.png', 'NUL']) {
      expect(brut, isNot(contains(v)));
    }
  }

  test('fichier refusé à l\'ingestion : une entrée, motif fixe, sans nom',
      () async {
    final r = await depose(_nomDeFichier, [0x89, 0x50, 0x4e, 0x47]);
    expect(r['error'], isNotNull);
    expect(refus(), hasLength(1));
    expect(refus().single['reason'], 'unsupported_format');
    expect(refus().single['counts'], isEmpty);
    sansValeur();
  });

  // P2-685 : un motif précis par cause, jamais le nom ni le contenu.
  Future<void> attendMotif(String nom, List<int> octets, String motif) async {
    final r = await depose(nom, octets);
    expect(r['error'], isNotNull);
    expect(refus(), hasLength(1));
    expect(refus().single['reason'], motif);
    expect(refus().single['counts'], isEmpty);
    sansValeur();
  }

  List<int> pdf(String n) => File('../../bench/pdf/$n').readAsBytesSync();

  test('PDF image : motif pdf_image', () async {
    await attendMotif(
        'Dossier_Perrot_Rosalie.pdf', pdf('scan_pur.pdf'), 'pdf_image');
  });

  test('PDF chiffré : motif encrypted', () async {
    await attendMotif(
        'Dossier_Perrot_Rosalie.pdf', pdf('chiffre.pdf'), 'encrypted');
  });

  // Le plafond du serveur (20 Mio de corps, base64 compris) joue avant celui
  // du PDF (50 Mo) : c'est lui qu'un fichier trop gros atteint dans la démo.
  test('fichier trop gros pour le serveur : motif too_large', () async {
    final r = await post('api/ingest', {
      'filename': 'Dossier_Perrot_Rosalie.pdf',
      'bytes': base64Encode(List<int>.filled(16 * 1024 * 1024, 0)),
    });
    expect(r['error'], isNotNull);
    expect(refus(), hasLength(1));
    expect(refus().single['reason'], 'too_large');
    sansValeur();
  });

  test('refus sans motif précis : other', () async {
    await attendMotif(
        'Dossier_Perrot_Rosalie.pdf', pdf('tronque.pdf'), 'other');
  });

  test('fichier accepté : rien n\'est journalisé', () async {
    final r = await depose('note.txt', utf8.encode('Bonjour.'));
    expect(r['error'], isNull);
    expect(entrees(), isEmpty);
  });

  test('requête malformée (nom manquant) : pas de refus de fichier journalisé',
      () async {
    await post('api/ingest', {'filename': '', 'bytes': ''});
    expect(refus(), isEmpty);
  });

  test('texte refusé pour NUL : une entrée, sans le texte', () async {
    final r = await post('api/process', {
      'text': 'Mme Rosalie Perrot\u0000.',
      'instruction': 'Résume.',
    });
    expect(r['error'], isNotNull);
    expect(refus(), hasLength(1));
    expect(refus().single['reason'], 'other');
    sansValeur();
  });

  test('aperçu inconnu : une entrée, sans l\'identifiant ni le texte',
      () async {
    final r = await post('api/process', {
      'text': 'Mme Rosalie Perrot.',
      'instruction': 'Résume.',
      'apercuId': 'ff' * 16,
      'refusees': <int>[],
      'ajouts': <Object>[],
    });
    expect(r['error'], isNotNull);
    expect(refus(), hasLength(1));
    expect(audit.journalJsonl(), isNot(contains('ffff')));
    sansValeur();
  });

  test('le rapport DPO compte ces refus dans « Fichiers refusés (non lus) »',
      () async {
    await depose(_nomDeFichier, [1, 2, 3]);
    await post('api/process', {'text': 'a\u0000b', 'instruction': 'Résume.'});
    expect(audit.rapportDpoLisibleHtml(),
        contains('Fichiers refusés (non lus) : <strong>2</strong>'));
    sansValeur();
  });

  test('un aperçu valide n\'est pas compté comme refus', () async {
    final a = await service.propose('Texte neutre.', instruction: 'Résume.');
    await service.processApercu(a.apercuId, const DecisionApercu(),
        text: 'Texte neutre.', instruction: 'Résume.');
    expect(refus(), isEmpty);
  });
}
