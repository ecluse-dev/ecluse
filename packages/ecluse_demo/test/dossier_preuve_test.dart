import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-667 : le dossier de preuve de la session (`GET /api/dossier-preuve`),
/// une archive ZIP qui réunit le rapport DPO, l'export AIPD imprimable et le
/// journal d'audit.
///
/// Fini quand : le téléchargement contient les trois pièces, et qu'aucune
/// valeur détectée de la session n'y figure (entière ou par morceau, dans
/// chaque pièce et dans l'archive brute). Données synthétiques : les trois
/// documents d'exemple de la démo.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

/// Contenu d'une archive « stored » écrite par la démo : nom → octets. Lit le
/// répertoire central, refuse tout ce que l'écrivain ne produit pas (autre
/// méthode, entrée hors fichier) et vérifie la taille et le CRC-32 de chaque
/// entrée, pour que le test échoue sur une archive que `unzip` refuserait.
Map<String, Uint8List> lisZip(List<int> octets) {
  final d = ByteData.sublistView(Uint8List.fromList(octets));
  expect(d.getUint32(octets.length - 22, Endian.little), 0x06054b50,
      reason: 'fin de répertoire central');
  final n = d.getUint16(octets.length - 22 + 10, Endian.little);
  var p = d.getUint32(octets.length - 22 + 16, Endian.little);
  final sortie = <String, Uint8List>{};
  for (var i = 0; i < n; i++) {
    expect(d.getUint32(p, Endian.little), 0x02014b50);
    expect(d.getUint16(p + 10, Endian.little), 0, reason: 'méthode stored');
    final crc = d.getUint32(p + 16, Endian.little);
    final taille = d.getUint32(p + 24, Endian.little);
    final lNom = d.getUint16(p + 28, Endian.little);
    final lExtra = d.getUint16(p + 30, Endian.little);
    final lCom = d.getUint16(p + 32, Endian.little);
    final local = d.getUint32(p + 42, Endian.little);
    final nom = utf8.decode(octets.sublist(p + 46, p + 46 + lNom));
    expect(d.getUint32(local, Endian.little), 0x04034b50);
    final lNomLocal = d.getUint16(local + 26, Endian.little);
    final lExtraLocal = d.getUint16(local + 28, Endian.little);
    final debut = local + 30 + lNomLocal + lExtraLocal;
    final contenu = Uint8List.fromList(octets.sublist(debut, debut + taille));
    expect(crc32(contenu), crc, reason: 'CRC-32 de $nom');
    sortie[nom] = contenu;
    p += 46 + lNom + lExtra + lCom;
  }
  return sortie;
}

/// CRC-32 standard, recalculé ici (ne partage rien avec l'écrivain).
int crc32(List<int> octets) {
  var c = 0xFFFFFFFF;
  for (final o in octets) {
    c ^= o;
    for (var i = 0; i < 8; i++) {
      c = (c & 1) != 0 ? (c >> 1) ^ 0xEDB88320 : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}

/// Valeurs sensibles des documents d'exemple, relevées à la main (même liste
/// que `export_test.dart`) : filet pour ce que `Ecluse.redact` seul ne
/// détecterait pas.
const _valeursAMain = [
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
];

const _pieces = {
  'LISEZ-MOI.txt',
  'rapport-dpo.html',
  'export-aipd-imprimable.html',
  'journal-audit.jsonl',
};

void main() {
  late Directory web;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_dossier_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
  });

  tearDown(() => web.deleteSync(recursive: true));

  Future<(SessionAudit, Handler)> session({
    required bool simulee,
    bool envois = true,
  }) async {
    final audit = SessionAudit(simulee: simulee);
    final service =
        RedactService(simulee ? const ClientSimule() : _Echo(), audit: audit);
    if (envois) {
      for (final s in exemplesMedicoSocial) {
        await service.process(s.text, instruction: s.instruction);
      }
    }
    return (audit, buildHandler(redactService: service, webDirectory: web));
  }

  Future<Response> get(Handler h, String chemin) => Future.sync(
      () => h(Request('GET', Uri.parse('http://localhost/$chemin'))));

  Future<List<int>> octets(Response r) async =>
      [for (final c in await r.read().toList()) ...c];

  test('téléchargement : zip, nom sûr, pas de cache', () async {
    final (_, h) = await session(simulee: true);
    final r = await get(h, 'api/dossier-preuve');
    expect(r.statusCode, 200);
    expect(r.headers['content-type'], 'application/zip');
    expect(r.headers['cache-control'], 'no-store');
    final nom = RegExp(r'filename="([^"]+)"')
        .firstMatch(r.headers['content-disposition']!)!
        .group(1)!;
    expect(nom, matches(RegExp(r'^[A-Za-z0-9._-]+\.zip$')));
    expect(nom, contains('demo'));
    expect(nom, contains('simulee'));
  });

  test('le zip contient les trois pièces (et le LISEZ-MOI), lisibles',
      () async {
    final (audit, h) = await session(simulee: false);
    final zip = lisZip(await octets(await get(h, 'api/dossier-preuve')));
    expect(zip.keys.toSet(), _pieces);
    String texte(String nom) => utf8.decode(zip[nom]!);

    // Rapport DPO : page HTML locale du rapport d'activité.
    expect(texte('rapport-dpo.html'), contains('<html'));
    expect(texte('rapport-dpo.html'), contains('Écluse : résumé pour le DPO'));
    // Export AIPD imprimable : page A4.
    expect(texte('export-aipd-imprimable.html'), contains('@page'));
    expect(texte('export-aipd-imprimable.html'), contains('AIPD'));
    // Journal : une entrée JSON par ligne, autant que le journal de session.
    final lignes = const LineSplitter().convert(texte('journal-audit.jsonl'));
    expect(lignes.length, audit.entrees);
    expect(lignes.length, 2 * exemplesMedicoSocial.length);
    for (final l in lignes) {
      final j = jsonDecode(l) as Map<String, dynamic>;
      expect(j.keys, containsAll(['seq', 'op', 'counts', 'hash', 'prev']));
    }
    // Les pièces ne sont pas vides.
    for (final e in zip.entries) {
      expect(e.value.length, greaterThan(100), reason: e.key);
    }
  });

  test('aucune valeur détectée de la session dans le zip', () async {
    final (_, h) = await session(simulee: false);
    final brut = await octets(await get(h, 'api/dossier-preuve'));
    final zip = lisZip(brut);

    // Les valeurs détectées viennent de `Ecluse.redact` sur les mêmes textes,
    // complétées par la liste relevée à la main.
    //
    // `valeursRetrouvees` cherche aussi chaque morceau d'au moins trois
    // lettres : sur une valeur de plusieurs mots (« 31 rue des Lilas, … »), il
    // trouverait « rue » ou « des », mots ordinaires de tout texte français, et
    // non une fuite. Les valeurs de plusieurs mots sont donc cherchées en
    // entier ; leurs morceaux caractéristiques sont dans la liste à la main.
    final detectees = <String>{};
    for (final s in exemplesMedicoSocial) {
      final r = await Ecluse.redact(s.text);
      detectees.addAll(r.entities.map((e) => e.value));
    }
    final monoMots = detectees.where((v) => !v.trim().contains(RegExp(r'\s')));
    final multiMots = detectees.where((v) => v.trim().contains(RegExp(r'\s')));
    final valeurs = <String>{..._valeursAMain, ...monoMots};
    expect(detectees.length, greaterThan(10), reason: 'banc non vide');
    expect(multiMots, isNotEmpty);

    final sorties = [
      for (final e in zip.entries) utf8.decode(e.value),
      latin1.decode(brut), // l'archive brute, noms compris
    ];
    expect(valeursRetrouvees(valeurs, sorties), 0);
    for (final v in multiMots) {
      final entiere = v.trim().toLowerCase();
      expect(sorties.any((t) => t.toLowerCase().contains(entiere)), isFalse,
          reason: 'valeur de plusieurs mots (${v.length} caractères)');
    }

    // Le contrôle voit ce qu'il doit voir : une valeur glissée est retrouvée.
    expect(valeursRetrouvees(valeurs, [...sorties, 'x ${valeurs.first} y']),
        greaterThan(0));
  });

  test('valeurs dans le texte et dans la consigne : aucune dans le zip',
      () async {
    // Voisins du texte : IBAN, courriel, téléphone, nom d'établissement, et un
    // nom glissé dans la consigne (le journal compte la consigne aussi).
    final service = RedactService(_Echo(), audit: SessionAudit(simulee: false));
    final handler = buildHandler(redactService: service, webDirectory: web);
    const nom = 'Gaspard Lenoir-Fauvel';
    const textes = [
      'M. $nom, IBAN FR76 3000 6000 0112 3456 7890 189, est suivi par la '
          'Clinique des Tilleuls, 25000 Besançon.',
      'Contact : gaspard.lenoir@exemple.test, 03 81 00 00 00, '
          'NIR 1 85 05 25 123 456 65.',
    ];
    for (final t in textes) {
      await service.process(t, instruction: 'Résume le dossier de $nom.');
    }
    final brut = await octets(await get(handler, 'api/dossier-preuve'));
    final zip = lisZip(brut);
    final sorties = [
      for (final e in zip.entries) utf8.decode(e.value),
      latin1.decode(brut),
    ];
    final valeurs = [
      nom,
      'Lenoir',
      'Fauvel',
      'Gaspard',
      'FR76 3000 6000 0112 3456 7890 189',
      '3000 6000 0112',
      '03 81 00 00 00',
      '1 85 05 25 123 456 65',
      'Tilleuls',
      'Besançon',
      '25000',
    ];
    expect(valeursRetrouvees(valeurs, sorties), 0);
    // Le courriel est cherché en entier : par morceaux, « exemple » et « test »
    // sont des mots ordinaires, pas une fuite.
    for (final t in sorties) {
      expect(t.toLowerCase(), isNot(contains('gaspard.lenoir')));
      expect(t.toLowerCase(), isNot(contains('@exemple.test')));
    }
    expect(valeursRetrouvees(valeurs, ['x $nom y']), greaterThan(0));
  });

  test('LISEZ-MOI : bandeau de démonstration et nombre d\'entrées', () async {
    final (audit, h) = await session(simulee: true);
    final zip = lisZip(await octets(await get(h, 'api/dossier-preuve')));
    final t = utf8.decode(zip['LISEZ-MOI.txt']!);
    expect(t, contains('SESSION DE DÉMONSTRATION'));
    expect(t, contains('SESSION SIMULÉE'));
    expect(t, contains('Seuil d\'agrégation abaissé à 1'));
    expect(
        t,
        contains('Entrées du journal d\'audit de cette session : '
            '${audit.entrees}.'));
    expect(t, contains('ni une attestation'));
  });

  test('avant tout envoi : dossier vide, dit comme tel', () async {
    final (_, h) = await session(simulee: false, envois: false);
    final r = await get(h, 'api/dossier-preuve');
    expect(r.statusCode, 200);
    final zip = lisZip(await octets(r));
    expect(zip['journal-audit.jsonl'], isEmpty);
    final t = utf8.decode(zip['LISEZ-MOI.txt']!);
    expect(t, contains('(aucun envoi : ce dossier est vide'));
  });

  test('sans journal : 404 explicite, pas d\'archive vide', () async {
    final h =
        buildHandler(redactService: RedactService(_Echo()), webDirectory: web);
    final r = await get(h, 'api/dossier-preuve');
    expect(r.statusCode, 404);
    expect(r.headers['content-type'], isNot('application/zip'));
  });

  test('même session, même archive (aucune horloge dans le fichier)', () async {
    final (audit, _) = await session(simulee: false);
    expect(audit.dossierDePreuve(), audit.dossierDePreuve());
  });

  test('garde d\'hôte : refusé hors boucle locale', () async {
    final (_, h) = await session(simulee: true);
    final r = await h(Request(
        'GET', Uri.parse('http://evil.example/api/dossier-preuve'),
        headers: {'host': 'evil.example'}));
    expect(r.statusCode, 403);
    expect(r.headers['content-type'], isNot('application/zip'));
  });
}
