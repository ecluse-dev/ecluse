import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-1390 (tâche T1 de `agent/specs/P2-1373.md`) : un nom manqué dans la
/// consigne partait sans avoir été vu. L'aperçu la montre et la laisse
/// compléter. Noms inventés.
final class _Espion implements LlmClient {
  String? texte;
  String? consigne;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    texte = maskedText;
    consigne = instruction;
    return maskedText;
  }
}

const String _sansNom = 'Il a mal dormi cette nuit.';
const String _nomManque = 'Écris un mot pour le voisin Tassvaux.';

void main() {
  late Directory web;
  late _Espion espion;
  late RedactService service;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_consigne_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    espion = _Espion();
    service = RedactService(espion, audit: SessionAudit(simulee: false));
    handler = buildHandler(redactService: service, webDirectory: web);
  });

  tearDown(() {
    service.apercus.fermerTout();
    web.deleteSync(recursive: true);
  });

  Future<Map<String, dynamic>> post(String chemin, Object corps) async {
    final r = await handler(Request(
        'POST', Uri.parse('http://localhost/$chemin'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(corps)));
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> apercu(String texte, String consigne) =>
      post('api/apercu', {'text': texte, 'instruction': consigne});

  Map<String, Object> ajout(String dans, String mot, [String type = 'nom']) {
    final i = dans.indexOf(mot);
    return {'start': i, 'end': i + mot.length, 'type': type};
  }

  List<String> valeurs(Map<String, dynamic> a) => [
        for (final e in (a['consigne'] as Map)['entites'] as List)
          (e as Map)['value'] as String
      ];

  Future<Map<String, dynamic>> envoie(
    Map<String, dynamic> a,
    String texte,
    String consigne, {
    List<Map<String, Object>> ajouts = const [],
    List<Map<String, Object>> ajoutsConsigne = const [],
  }) async {
    var id = a['apercuId'];
    // Un mot en plus refait la vérification (P2-1718).
    if (ajouts.isNotEmpty || ajoutsConsigne.isNotEmpty) {
      final v = await post('api/apercu', {
        'text': texte,
        'instruction': consigne,
        'ajouts': ajouts,
        'ajoutsConsigne': ajoutsConsigne,
      });
      if (v['error'] != null) return v;
      id = v['apercuId'];
    }
    return post('api/process', {
      'text': texte,
      'instruction': consigne,
      'apercuId': id,
    });
  }

  test('essai A : le nom de la seule consigne est montré', () async {
    const consigne = 'Écris un mot à Mme Quorvaux.';
    final a = await apercu(_sansNom, consigne);
    expect(valeurs(a).join(' '), contains('Quorvaux'));
    final r = await envoie(a, _sansNom, consigne);
    expect(r['maskedInstruction'], isNot(contains('Quorvaux')));
    expect(espion.consigne, r['maskedInstruction']);
  });

  test('essai B : un nom manqué s\'ajoute et ne part pas', () async {
    final a = await apercu(_sansNom, _nomManque);
    expect(a['consigne'], isA<Map<String, dynamic>>());
    expect(valeurs(a), isEmpty);
    final r = await envoie(a, _sansNom, _nomManque,
        ajoutsConsigne: [ajout(_nomManque, 'Tassvaux')]);
    expect(r['maskedInstruction'], isNot(contains('Tassvaux')));
    expect(r['maskedInstruction'], contains('[NOM_1]'));
    expect(espion.consigne, r['maskedInstruction']);
  });

  test('texte et consigne gardent les mêmes jetons', () async {
    const texte = 'Voisin Tassvaux absent.';
    final a = await apercu(texte, _nomManque);
    final r = await envoie(a, texte, _nomManque,
        ajouts: [ajout(texte, 'Tassvaux')],
        ajoutsConsigne: [ajout(_nomManque, 'Tassvaux')]);
    expect(r['maskedText'], 'Voisin [NOM_1] absent.');
    expect(r['maskedInstruction'], 'Écris un mot pour le voisin [NOM_1].');
  });

  test(
      'un nom connu par le texte est montré dans la consigne, comme à l\'envoi',
      () async {
    const texte = 'Mme Ouandrine Quorvaux est là.';
    const consigne = 'Résume pour Quorvaux.';
    final a = await apercu(texte, consigne);
    expect(valeurs(a), ['Quorvaux']);
    final r = await envoie(a, texte, consigne);
    expect(r['maskedInstruction'], isNot(contains('Quorvaux')));
  });

  test('consigne changée depuis l\'aperçu : envoi refusé, rien d\'envoyé',
      () async {
    final a = await apercu(_sansNom, _nomManque);
    final r = await envoie(a, _sansNom, 'Résume le dossier de Tassvaux.');
    expect(r['error'],
        startsWith('Aperçu refusé : le texte ou la consigne diffèrent'));
    expect(r['error'], isNot(contains('Tassvaux')));
    expect(espion.consigne, isNull);
  });

  test('ajout hors de la consigne : refusé, rien d\'envoyé, aucune valeur',
      () async {
    final a = await apercu(_sansNom, _nomManque);
    final r = await envoie(a, _sansNom, _nomManque, ajoutsConsigne: [
      {'start': 0, 'end': 500, 'type': 'nom'}
    ]);
    expect(r['error'], startsWith('Aperçu refusé : ajout hors bornes'));
    expect(r['error'], isNot(contains('Tassvaux')));
    expect(espion.consigne, isNull);
  });

  test('le journal compte le masquage ajouté, jamais sa valeur', () async {
    final a = await apercu(_sansNom, _nomManque);
    await envoie(a, _sansNom, _nomManque,
        ajoutsConsigne: [ajout(_nomManque, 'Tassvaux')]);
    final journal = service.audit!.journalJsonl();
    expect(journal, contains('"nom":1'));
    expect(journal, isNot(contains('Tassvaux')));
  });

  test('la page montre la consigne et la vide à la fermeture', () {
    final page = File('web/index.html').readAsStringSync();
    expect(page, contains('id="apercu-consigne"'));
    final debut = page.indexOf('function fermerApercu(');
    final fermer = page.substring(debut, page.indexOf('\n  }', debut));
    expect(fermer, contains("'apercu-consigne').replaceChildren()"));
  });
}
