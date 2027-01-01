/// P2-1678 (constat de #2301) : par la route, un ajout plus large qu'une
/// détection la remplaçait, et le nom repartait en clair dans la consigne ;
/// `refusees` retirait un masquage, ce que la décision 377 exclut. Noms
/// inventés.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

final class _Espion implements LlmClient {
  int appels = 0;
  String? texte;
  String? consigne;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    texte = maskedText;
    consigne = instruction;
    return maskedText;
  }
}

const _texte = 'M. Tassvaux absent. Tassvaux rappellera.';
const _consigne = 'Écris à Tassvaux.';

void main() {
  late Directory web;
  late _Espion espion;
  late RedactService service;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_ajout_');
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

  Map<String, Object> ajout(String dans, String passage, String type) {
    final i = dans.indexOf(passage);
    return {'start': i, 'end': i + passage.length, 'type': type};
  }

  Future<Map<String, dynamic>> envoie(
    Map<String, dynamic> a,
    String texte,
    String consigne, {
    List<Object>? refusees,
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
      if (refusees != null) 'refusees': refusees,
    });
  }

  for (final type in ['adresse', 'nom', 'etablissement']) {
    test('un ajout « $type » plus large qu\'un nom ne le remplace pas',
        () async {
      final a = await apercu(_texte, _consigne);
      final r = await envoie(a, _texte, _consigne,
          ajouts: [ajout(_texte, 'M. Tassvaux absent', type)]);
      expect(r['error'], isNull);
      expect(espion.consigne, isNot(contains('Tassvaux')));
      expect(espion.texte, isNot(contains('Tassvaux')));
      // Le reste du passage désigné est masqué aussi.
      expect(espion.texte, isNot(contains('absent')));
      final types = [for (final e in r['entities'] as List) (e as Map)['type']];
      expect(types, contains('nom'));
    });
  }

  test('un ajout égal à la détection, d\'un autre type, la laisse', () async {
    final a = await apercu(_texte, _consigne);
    final nom = (a['entites'] as List).cast<Map<String, dynamic>>().first;
    final r = await envoie(a, _texte, _consigne, ajouts: [
      {
        'start': nom['start'] as int,
        'end': nom['end'] as int,
        'type': 'adresse'
      }
    ]);
    expect(r['error'], isNull);
    expect(espion.texte, isNot(contains('Tassvaux')));
    expect(espion.consigne, isNot(contains('Tassvaux')));
  });

  test('même règle dans la consigne', () async {
    const texte = 'Il a mal dormi.';
    const consigne = 'Écris à M. Tassvaux demain, puis relance Tassvaux.';
    final a = await apercu(texte, consigne);
    final r = await envoie(a, texte, consigne,
        ajoutsConsigne: [ajout(consigne, 'M. Tassvaux demain', 'adresse')]);
    expect(r['error'], isNull);
    expect(espion.consigne, isNot(contains('Tassvaux')));
    expect(espion.consigne, isNot(contains('demain')));
  });

  // P2-1723 (mesure P2-1688) : deux ajouts qui ne partagent qu'un blanc de
  // bordure passaient pour chevauchants ici, mais pas pour le composant, qui
  // retire ces blancs : le premier remplaçait alors le nom détecté.
  for (final type in [
    'adresse',
    'telephone',
    'email',
    'dateNaissance',
    'etablissement',
    'maladieRare',
  ]) {
    for (final inverse in [false, true]) {
      test(
          'deux ajouts « $type » qui ne partagent qu\'un blanc, '
          '${inverse ? 'ordre inversé' : 'dans l\'ordre'} : le nom reste masqué',
          () async {
        const texte = 'Compte rendu : M. Tassvaux absent ce matin. '
            'Tassvaux dort encore.';
        const consigne = 'Que fait Tassvaux ?';
        final a = await apercu(texte, consigne);
        final deux = [
          ajout(texte, 'M. Tassvaux absent ', type),
          ajout(texte, ' ce', type),
        ];
        final r = await envoie(a, texte, consigne,
            ajouts: inverse ? deux.reversed.toList() : deux);
        expect(r['error'], isNull);
        expect(espion.texte, isNot(contains('Tassvaux')));
        expect(espion.consigne, isNot(contains('Tassvaux')));
        // Le reste des deux passages désignés est masqué aussi.
        expect(espion.texte, isNot(contains('absent')));
        expect(espion.texte, isNot(contains(' ce ')));
      });
    }
  }

  test('deux ajouts qui se chevauchent restent refusés', () async {
    final a = await apercu(_texte, _consigne);
    final r = await envoie(a, _texte, _consigne, ajouts: [
      ajout(_texte, 'M. Tassvaux absent', 'adresse'),
      ajout(_texte, 'Tassvaux absent', 'nom'),
    ]);
    expect(r['error'], isNotNull);
    expect(espion.appels, 0);
  });

  for (final route in ['api/process', 'api/apercu/risque']) {
    test('$route : un retrait demandé est refusé, avec un motif sans valeur',
        () async {
      final a = await apercu(_texte, _consigne);
      final r = await post(route, {
        'text': _texte,
        'instruction': _consigne,
        'apercuId': a['apercuId'],
        'refusees': [0],
      });
      expect(r['error'], contains('ne se retire pas'));
      expect(r['error'], isNot(contains('Tassvaux')));
      expect(espion.appels, 0);
      // L'aperçu n'est pas consommé : l'envoi reste possible.
      final ensuite = await envoie(a, _texte, _consigne);
      expect(ensuite['error'], isNull);
      expect(espion.texte, isNot(contains('Tassvaux')));
    });
  }

  test('une liste « refusees » vide est acceptée', () async {
    final a = await apercu(_texte, _consigne);
    final r = await envoie(a, _texte, _consigne, refusees: []);
    expect(r['error'], isNull);
  });
}
