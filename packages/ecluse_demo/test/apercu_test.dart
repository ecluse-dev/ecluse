import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_redact/ecluse_redact.dart' show DecisionApercu;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

final class _Espion implements LlmClient {
  String? texte;
  String? consigne;
  int appels = 0;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    texte = maskedText;
    consigne = instruction;
    return maskedText;
  }
}

/// Capture de la sortie standard : tout ce que `lib/` y écrit.
final class _Capture implements Stdout {
  final StringBuffer tampon = StringBuffer();

  @override
  void writeln([Object? object = '']) => tampon.writeln(object);

  @override
  void write(Object? object) => tampon.write(object);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// Secret fabriqué à l'exécution (aucun secret réel dans le dépôt).
final String _secret =
    'ghp_${'aB3dE6gH9jK2mN5pQ8sT1vW4yZ7cF0hJ3kL6' * 2}'.substring(0, 4 + 36);

// NIR de l'exemple « courrier » : clé de contrôle calculée, jamais réelle.
const String _nir = '2 15 03 25 056 123 33';

final String _texte = 'Mme Claire Martin a été reçue à l\'accueil. Son numéro '
    'de sécurité sociale est $_nir. Merci de ne pas diffuser la clé '
    '$_secret.';
const String _consigne = 'Résume le cas de Mme Claire Martin.';

void main() {
  late Directory web;
  late _Espion espion;
  late RedactService service;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_apercu_');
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

  Future<Map<String, dynamic>> apercu([String? texte]) =>
      post('api/apercu', {'text': texte ?? _texte, 'instruction': _consigne});

  Future<Map<String, dynamic>> envoie(
    String id, {
    List<int> refusees = const [],
    List<Map<String, Object>> ajouts = const [],
    String? texte,
  }) async {
    var envoye = id;
    // Un mot en plus refait la vérification (P2-1718).
    if (ajouts.isNotEmpty) {
      final v = await post('api/apercu', {
        'text': texte ?? _texte,
        'instruction': _consigne,
        'ajouts': ajouts,
      });
      if (v['error'] != null) return v;
      envoye = v['apercuId'] as String;
    }
    return post('api/process', {
      'text': texte ?? _texte,
      'instruction': _consigne,
      'apercuId': envoye,
      'refusees': refusees,
    });
  }

  int idDe(Map<String, dynamic> a, String type) => (a['entites'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((e) => e['type'] == type)['id'] as int;

  group('premier temps : /api/apercu', () {
    test('masque sans appeler le LLM, sans rendre la table', () async {
      final a = await apercu();
      expect(a['apercuId'], matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(espion.appels, 0);
      final entites = (a['entites'] as List).cast<Map<String, dynamic>>();
      final types = [for (final e in entites) e['type']];
      expect(types, containsAll(['nom', 'nir', 'secret']));
      // Le texte qui partira est rendu (P2-1718), jamais la table de
      // correspondance.
      expect(a.keys, isNot(contains('mapping')));
      expect(a['maskedText'], isNot(contains('Martin')));
      expect(a['maskedText'], isNot(contains(_secret)));
      expect(a['maskedInstruction'], isNot(contains('Martin')));
      expect(entites.first.keys, containsAll(['id', 'start', 'end']));
    });

    test('NIR et secret : non refusables, avec motif ; un nom l\'est',
        () async {
      final a = await apercu();
      final parType = {
        for (final e in (a['entites'] as List).cast<Map<String, dynamic>>())
          e['type']: e
      };
      expect(parType['nir']!['refusable'], isFalse);
      expect(parType['nir']!['motif'], contains('toujours masqué'));
      expect(parType['secret']!['refusable'], isFalse);
      expect(parType['nom']!['refusable'], isTrue);
    });

    test('un dossier est conservé dans le magasin (usage unique)', () async {
      await apercu();
      expect(service.apercus.taille, 1);
    });
  });

  group('second temps : /api/process avec apercuId', () {
    test('tout accepté = même texte masqué que sans aperçu', () async {
      final direct =
          await post('api/process', {'text': _texte, 'instruction': _consigne});
      final a = await apercu();
      final avec = await envoie(a['apercuId'] as String);
      expect(avec['error'], isNull);
      expect(avec['maskedText'], direct['maskedText']);
      expect(avec['maskedInstruction'], direct['maskedInstruction']);
      expect(avec['restoredText'], direct['restoredText']);
      expect(service.apercus.taille, 0);
    });

    test('décocher un nom : refusé, rien n\'est envoyé (P2-1678)', () async {
      final a = await apercu();
      final r =
          await envoie(a['apercuId'] as String, refusees: [idDe(a, 'nom')]);
      expect(r['error'], contains('ne se retire pas'));
      expect(r['error'], isNot(contains('Martin')));
      expect(espion.appels, 0);
    });

    test('ajout manuel : le passage est masqué, restauration exacte', () async {
      const t = 'Le séjour a eu lieu au gîte des Mésanges en juillet.';
      final a = await apercu(t);
      final debut = t.indexOf('gîte des Mésanges');
      final r = await envoie(a['apercuId'] as String, texte: t, ajouts: [
        {
          'start': debut,
          'end': debut + 'gîte des Mésanges'.length,
          'type': 'etablissement'
        }
      ]);
      expect(r['error'], isNull);
      expect(espion.texte, isNot(contains('Mésanges')));
      expect(r['restoredText'], t);
    });

    test('ajout de type secret ou inconnu : refus, rien n\'est envoyé',
        () async {
      for (final type in ['secret', 'nir', 'inconnu']) {
        final a = await apercu('Texte neutre à vérifier.');
        final r = await envoie(a['apercuId'] as String,
            texte: 'Texte neutre à vérifier.',
            ajouts: [
              {'start': 0, 'end': 5, 'type': type}
            ]);
        expect(r['error'], isNotNull, reason: type);
      }
      expect(espion.appels, 0);
    });

    test('refuser un NIR ou un secret : refus, rien n\'est envoyé', () async {
      final a = await apercu();
      for (final type in ['nir', 'secret']) {
        final r =
            await envoie(a['apercuId'] as String, refusees: [idDe(a, type)]);
        expect(r['error'], contains('ne se retire pas'), reason: type);
        expect(r['error'], isNot(contains('056')), reason: type);
      }
      expect(espion.appels, 0);
    });

    test('texte modifié après l\'aperçu : refus', () async {
      final a = await apercu();
      final r = await envoie(a['apercuId'] as String, texte: '$_texte Ajout.');
      expect(r['error'], contains('refaire l\'aperçu'));
      expect(espion.appels, 0);
    });

    test('identifiant inconnu : refus explicite', () async {
      final r = await envoie('00' * 16);
      expect(r['error'], contains('inconnu, expiré ou déjà utilisé'));
      expect(espion.appels, 0);
    });

    test('usage unique : le second envoi est refusé', () async {
      final a = await apercu();
      final id = a['apercuId'] as String;
      expect((await envoie(id))['error'], isNull);
      expect((await envoie(id))['error'], contains('déjà utilisé'));
      expect(espion.appels, 1);
    });

    test('un refus consomme l\'aperçu et ferme son dossier', () async {
      final a = await apercu();
      final id = a['apercuId'] as String;
      final dossier = service.apercus.consulte(id)!.dossier;
      await envoie(id, texte: '$_texte Ajout.');
      expect(dossier.estFerme, isTrue);
      expect(service.apercus.taille, 0);
    });

    test('décision illisible : refus explicite', () async {
      final a = await apercu();
      final r = await post('api/process', {
        'text': _texte,
        'instruction': _consigne,
        'apercuId': a['apercuId'],
        'refusees': ['x'],
      });
      expect(r['error'], isNotNull);
      expect(espion.appels, 0);
    });

    test('le dossier est fermé après l\'envoi', () async {
      final a = await apercu();
      final id = a['apercuId'] as String;
      final dossier = service.apercus.consulte(id)!.dossier;
      await envoie(id);
      expect(dossier.estFerme, isTrue);
    });
  });

  group('ce qui est montré est ce qui part (P2-1718)', () {
    test('deux écritures d\'une personne : mêmes étiquettes aux deux étapes',
        () async {
      const t = 'Mme Ariane Zelgof est là. Zelgof Ariane sort. '
          'M. Bastien Quorvaux dort, M. Quorvaux aussi.';
      final v = await post(
          'api/apercu', {'text': t, 'instruction': 'Résume pour Mme Zelgof.'});
      final r = await post('api/process', {
        'text': t,
        'instruction': 'Résume pour Mme Zelgof.',
        'apercuId': v['apercuId'],
      });
      expect(r['maskedText'], v['maskedText']);
      expect(r['maskedInstruction'], v['maskedInstruction']);
      expect(espion.texte, v['maskedText']);
      expect(espion.consigne, v['maskedInstruction']);
      for (final nom in ['Zelgof', 'Ariane', 'Quorvaux', 'Bastien']) {
        expect(espion.texte, isNot(contains(nom)), reason: nom);
      }
    });

    test('la vérification seule n\'écrit rien au journal, l\'envoi une fois',
        () async {
      final a = await apercu();
      await apercu();
      expect(service.audit!.entrees, 0);
      await envoie(a['apercuId'] as String);
      expect(service.audit!.entrees, 2);
    });

    test('un mot donné à l\'envoi est refusé : rien ne part', () async {
      final a = await apercu();
      final r = await post('api/process', {
        'text': _texte,
        'instruction': _consigne,
        'apercuId': a['apercuId'],
        'ajouts': [
          {'start': 0, 'end': 3, 'type': 'nom'}
        ],
      });
      expect(r['error'], contains('se vérifie avant l\'envoi'));
      expect(espion.appels, 0);
    });

    test('consigne modifiée après la vérification : refus', () async {
      final a = await apercu();
      final r = await post('api/process', {
        'text': _texte,
        'instruction': 'Autre demande.',
        'apercuId': a['apercuId'],
      });
      expect(r['error'], contains('refaire l\'aperçu'));
      expect(espion.appels, 0);
    });
  });

  group('recalcul du risque', () {
    test('ne consomme pas l\'aperçu', () async {
      final a = await apercu();
      final r = await post('api/apercu/risque', {
        'apercuId': a['apercuId'],
        'refusees': <int>[],
        'ajouts': <Object>[]
      });
      expect(r['error'], isNull);
      expect(service.apercus.taille, 1);
    });

    test('refuse un NIR décoché comme l\'envoi', () async {
      final a = await apercu();
      final r = await post('api/apercu/risque', {
        'apercuId': a['apercuId'],
        'refusees': [idDe(a, 'nir')],
        'ajouts': <Object>[],
      });
      expect(r['error'], contains('ne se retire pas'));
    });

    test('identifiant inconnu : refus', () async {
      final r = await post('api/apercu/risque',
          {'apercuId': 'ab' * 16, 'refusees': <int>[], 'ajouts': <Object>[]});
      expect(r['error'], isNotNull);
    });
  });

  group('avertissement avant envoi (P2-639)', () {
    Future<Map<String, dynamic>> risque(Map<String, dynamic> a,
            {List<int> refusees = const [],
            List<Map<String, Object>> ajouts = const []}) =>
        post('api/apercu/risque', {
          'apercuId': a['apercuId'],
          'refusees': refusees,
          'ajouts': ajouts,
        });

    test('rien de refusé : pas d\'avertissement', () async {
      final a = await apercu();
      final r = await risque(a);
      expect(r.containsKey('avertissement'), isTrue);
      expect(r['avertissement'], isNull);
    });

    test('un retrait demandé : refus, pas d\'avertissement, aperçu gardé',
        () async {
      final a = await apercu();
      for (final type in ['nom', 'nir']) {
        final r = await risque(a, refusees: [idDe(a, type)]);
        expect(r['error'], contains('ne se retire pas'), reason: type);
        expect(r.containsKey('avertissement'), isFalse, reason: type);
      }
      expect(service.apercus.taille, 1);
      expect((await envoie(a['apercuId'] as String))['error'], isNull);
    });

    test('un ajout seul ne déclenche pas d\'avertissement', () async {
      final a = await apercu();
      final debut = _texte.indexOf('accueil');
      final r = await risque(a, ajouts: [
        {
          'start': debut,
          'end': debut + 'accueil'.length,
          'type': 'etablissement'
        }
      ]);
      expect(r['error'], isNull);
      expect(r['avertissement'], isNull);
    });
  });

  group('magasin', () {
    test('expire : inconnu ensuite, dossier fermé', () async {
      var maintenant = DateTime.utc(2026, 12, 6, 10);
      final store = ApercuStore(
          duree: const Duration(minutes: 10), horloge: () => maintenant);
      final s = RedactService(espion, apercus: store);
      final p = await s.propose('Mme Claire Martin est venue.',
          instruction: _consigne);
      final dossier = store.consulte(p.apercuId)!.dossier;
      maintenant = maintenant.add(const Duration(minutes: 9));
      expect(store.consulte(p.apercuId), isNotNull);
      maintenant = maintenant.add(const Duration(minutes: 2));
      expect(store.consulte(p.apercuId), isNull);
      expect(dossier.estFerme, isTrue);
      await expectLater(
          s.processApercu(p.apercuId, const DecisionApercu(),
              text: 'Mme Claire Martin est venue.', instruction: _consigne),
          throwsA(isA<Exception>()));
      expect(espion.appels, 0);
    });

    test('borné : au-delà du maximum, le plus ancien est fermé', () async {
      final store = ApercuStore(maxEntrees: 2);
      final s = RedactService(espion, apercus: store);
      final a = await s.propose('Texte un.', instruction: _consigne);
      final da = store.consulte(a.apercuId)!.dossier;
      await s.propose('Texte deux.', instruction: _consigne);
      await s.propose('Texte trois.', instruction: _consigne);
      expect(store.taille, 2);
      expect(store.consulte(a.apercuId), isNull);
      expect(da.estFerme, isTrue);
      store.fermerTout();
      expect(store.taille, 0);
    });

    test('identifiants aléatoires, distincts', () async {
      final ids = <String>{};
      for (var i = 0; i < 5; i++) {
        ids.add((await service.propose('Texte $i.', instruction: _consigne))
            .apercuId);
      }
      expect(ids, hasLength(5));
    });
  });

  group('journal et sortie console', () {
    test('aucune valeur dans la sortie console, comptes seulement', () async {
      final capture = _Capture();
      final tous = <Map<String, dynamic>>[];
      await IOOverrides.runZoned(() async {
        final a = await apercu();
        tous.add(a);
        tous.add(
            await envoie(a['apercuId'] as String, refusees: [idDe(a, 'nom')]));
        tous.add(await envoie('00' * 16));
        final b = await apercu();
        tous.add(
            await envoie(b['apercuId'] as String, refusees: [idDe(b, 'nir')]));
      }, stdout: () => capture);
      final sortie = capture.tampon.toString();
      expect(sortie, isNotEmpty);
      for (final secret in ['Claire', 'Martin', '056', _secret, 'sécurité']) {
        expect(sortie, isNot(contains(secret)), reason: secret);
      }
      expect(sortie, matches(RegExp(r'\d+ entités')));
    });

    test('le journal de session reçoit des comptes, jamais une valeur',
        () async {
      final a = await apercu();
      await envoie(a['apercuId'] as String);
      final audit = service.audit!;
      // Deux entrées par envoi : le texte et la consigne.
      expect(audit.entrees, 2);
      final md = audit.markdown();
      for (final valeur in ['Claire', 'Martin', '056', _secret]) {
        expect(md, isNot(contains(valeur)));
      }
    });
  });
}
