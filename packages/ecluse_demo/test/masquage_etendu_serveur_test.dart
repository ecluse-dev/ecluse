import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// Champ `etendu` des routes et cases de la page (P2-1037). Données inventées.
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

const _texte = 'Mme Quorvaux habite à Besançon et sera reçue le 12 mars 2026.';
const _consigne = 'Résume le rendez-vous du 12 mars 2026.';

void main() {
  late Directory web;
  late _Espion llm;
  late RedactService service;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_etendu_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    llm = _Espion();
    service = RedactService(llm);
    handler = buildHandler(redactService: service, webDirectory: web);
  });

  tearDown(() {
    service.apercus.fermerTout();
    web.deleteSync(recursive: true);
  });

  Future<(int, Map<String, dynamic>)> poste(
      String route, Map<String, Object?> champs) async {
    final r = await handler(Request(
        'POST', Uri.parse('http://localhost/api/$route'),
        headers: {'content-type': 'application/json'},
        body:
            jsonEncode({'text': _texte, 'instruction': _consigne, ...champs})));
    return (
      r.statusCode,
      jsonDecode(await r.readAsString()) as Map<String, dynamic>
    );
  }

  group('/api/process', () {
    test('« dates » et « communes » masquent texte et consigne', () async {
      final (code, d) = await poste('process', {
        'etendu': ['dates', 'communes']
      });
      expect(code, 200);
      expect(llm.texte, isNot(contains('12 mars 2026')));
      expect(llm.texte, isNot(contains('Besançon')));
      expect(llm.consigne, isNot(contains('12 mars 2026')));
      expect(d['restoredText'], _texte);
    });

    test('champ absent ou liste vide : même envoi qu\'avant', () async {
      for (final champs in [
        <String, Object?>{},
        {'etendu': <String>[]},
      ]) {
        await poste('process', champs);
        expect(llm.texte, contains('12 mars 2026'));
        expect(llm.texte, contains('Besançon'));
        expect(llm.consigne, _consigne);
      }
    });

    test('une seule famille n\'allume pas l\'autre', () async {
      await poste('process', {
        'etendu': ['communes']
      });
      expect(llm.texte, contains('12 mars 2026'));
      expect(llm.texte, isNot(contains('Besançon')));
    });
  });

  test('aperçu puis envoi : les familles cochées valent jusqu\'à l\'envoi',
      () async {
    final (_, a) = await poste('apercu', {
      'etendu': ['dates']
    });
    final types = [for (final e in a['entites'] as List) (e as Map)['type']];
    expect(types, contains('date'));
    expect(types, isNot(contains('lieu')));
    final (code, d) =
        await poste('process', {'apercuId': a['apercuId'] as String});
    expect(code, 200);
    expect(llm.texte, isNot(contains('12 mars 2026')));
    expect(d['restoredText'], _texte);
  });

  test('journal et export : les types date et lieu, jamais une valeur',
      () async {
    final audit = SessionAudit(simulee: false);
    service = RedactService(llm, audit: audit);
    handler = buildHandler(redactService: service, webDirectory: web);
    await poste('process', {
      'etendu': ['dates', 'communes']
    });
    final sorties = '${audit.markdown()}\n${audit.texte()}';
    for (final valeur in [
      'Quorvaux',
      'Besançon',
      '12 mars',
      'LIEU_',
      'DATE_'
    ]) {
      expect(sorties, isNot(contains(valeur)));
    }
  });

  group('refus en 400, sans appel au LLM ni valeur recopiée', () {
    // Chaque valeur porte « zorglub » : la réponse ne doit pas le contenir.
    const refus = <String, Object?>{
      'nom inconnu': ['zorglub'],
      'famille non proposée (heures)': ['heures'],
      'famille non proposée (pays)': ['pays'],
      'famille non proposée (organisations)': ['organisations'],
      'connue puis inconnue': ['dates', 'zorglub'],
      'texte au lieu d\'une liste': 'zorglub',
      'objet au lieu d\'une liste': {'zorglub': true},
      'nombre dans la liste': [1],
      'null': null,
    };
    for (final route in ['process', 'apercu']) {
      for (final cas in refus.entries) {
        test('$route : ${cas.key}', () async {
          final (code, d) = await poste(route, {'etendu': cas.value});
          expect(code, 400);
          expect(d.keys, ['error']);
          final erreur = d['error'] as String;
          expect(erreur, contains('etendu'));
          for (final interdit in [
            'zorglub',
            'heures',
            'pays',
            'organisations',
          ]) {
            expect(erreur, isNot(contains(interdit)));
          }
          expect(llm.appels, 0);
          expect(service.apercus.taille, 0);
        });
      }
    }

    test('process : « etendu » avec « apercuId », même vide', () async {
      final (_, a) = await poste('apercu', {});
      for (final valeur in [
        ['dates'],
        <String>[],
      ]) {
        final (code, d) = await poste(
            'process', {'apercuId': a['apercuId'] as String, 'etendu': valeur});
        expect(code, 400);
        expect(d['error'], contains('refaire l\'aperçu'));
      }
      expect(llm.appels, 0);
    });
  });

  group('page', () {
    final html = File('web/index.html').readAsStringSync();

    for (final famille in ['dates', 'communes']) {
      test('case « $famille » : décochée, étiquetée, avec sa limite', () {
        final id = 'etendu-$famille';
        final input =
            RegExp('<input[^>]*id="$id"[^>]*>').firstMatch(html)?.group(0);
        expect(input, isNotNull);
        expect(input, contains('type="checkbox"'));
        expect(input, contains('autocomplete="off"'));
        expect(input, isNot(contains(' checked')));
        expect(input, contains('aria-describedby="$id-limite"'));
        expect(html, contains('for="$id"'));
        expect(html, contains('id="$id-limite"'));
      });
    }

    test('aucune case pour les familles non proposées', () {
      for (final famille in ['heures', 'pays', 'organisations']) {
        expect(html, isNot(contains('etendu-$famille')));
      }
    });

    test('les types « date » et « lieu » ont un libellé et une couleur', () {
      for (final attendu in [
        "date: 'dates'",
        "lieu: 'communes'",
        "date: 'date'",
        "lieu: 'commune'",
        '.tag-date {',
        '.tag-lieu {',
      ]) {
        expect(html, contains(attendu));
      }
    });
  });
}
