import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Rend le texte reçu : la réponse est ce que le LLM a vu.
class _Echo implements LlmClient {
  final List<String> recus = [];

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    recus.addAll([maskedText, instruction]);
    return maskedText;
  }
}

/// P2-475 : la démo et le sas peuvent fournir la date du jour à leur frontière ;
/// P2-488 (décision 94) : seulement sur option, désactivée par défaut.
/// P2-1802 (décision 94 révisée) : la date collée à l'âge est masquée sans
/// l'option (P2-1851 : collée au nom aussi) ; l'essai de l'option met « : » après
/// le nom et un mot entre la date et l'âge.
/// L'horloge est injectée ici (tests indépendants de l'heure). Données
/// synthétiques.
void main() {
  const texte = 'Mme Quenelle : 14/03/1958, veuve, 68 ans, vit seule.';
  const date = '14/03/1958';
  DateTime en2026() => DateTime(2026, 12, 9, 23, 59);
  DateTime en1996() => DateTime(1996, 12, 9);

  group('démo', () {
    test('trajet direct : texte et consigne partent sans la date', () async {
      final llm = _Echo();
      final r = await RedactService(llm, horloge: en2026).process(texte,
          instruction: 'Résume pour M. Zorglub, 02/05/1960, 66 ans.',
          datesDeduites: true);
      expect(llm.recus, hasLength(2));
      expect(llm.recus[0], isNot(contains(date)));
      expect(llm.recus[1], isNot(contains('02/05/1960')));
      expect(r.restoredText, texte);
    });

    test('« Vérifier avant d\'envoyer » : même masquage', () async {
      final llm = _Echo();
      final s = RedactService(llm, horloge: en2026);
      final a =
          await s.propose(texte, instruction: 'Résume.', datesDeduites: true);
      expect([for (final e in a.proposition.entites) e.valeur], contains(date));
      final r = await s.processApercu(a.apercuId, const DecisionApercu(),
          text: texte, instruction: 'Résume.');
      expect(llm.recus.first, isNot(contains(date)));
      expect(r.restoredText, texte);
    });

    test('l\'horloge est lue à chaque requête, jamais figée', () async {
      final llm = _Echo();
      var maintenant = en1996();
      final s = RedactService(llm, horloge: () => maintenant);
      await s.process(texte, instruction: 'Résume.', datesDeduites: true);
      expect(llm.recus.first, contains(date));
      maintenant = en2026();
      llm.recus.clear();
      await s.process(texte, instruction: 'Résume.', datesDeduites: true);
      expect(llm.recus.first, isNot(contains(date)));
    });
  });

  group('démo, option désactivée par défaut (P2-488)', () {
    DateTime interdite() => throw StateError('horloge lue sans l\'option');

    test('trajet direct : sortie du moteur sans date, horloge jamais lue',
        () async {
      final llm = _Echo();
      final r = await RedactService(llm, horloge: interdite)
          .process(texte, instruction: 'Résume.');
      final moteur = await Ecluse.redact(texte,
          dossier: Dossier(regle: RegleNoms.inclusion));
      expect(r.maskedText, moteur.maskedText);
      expect(llm.recus.first, contains(date));
    });

    test('« Vérifier avant d\'envoyer » : date non proposée', () async {
      final s = RedactService(_Echo(), horloge: interdite);
      final a = await s.propose(texte, instruction: 'Résume.');
      s.apercus.fermerTout();
      expect([for (final e in a.proposition.entites) e.valeur],
          isNot(contains(date)));
    });
  });

  group('date collée à un âge (P2-1802)', () {
    const colle = 'Mme Quenelle, 14/03/1958, 68 ans, vit seule.';

    test('démo et sas : masquée sans l\'option, horloge jamais lue', () async {
      DateTime interdite() => throw StateError('horloge lue sans l\'option');
      final llm = _Echo();
      final r = await RedactService(llm, horloge: interdite)
          .process(colle, instruction: 'Résume.');
      expect(llm.recus.first, isNot(contains(date)));
      expect(r.restoredText, colle);

      final h = buildSasHandler(store: SasStore(horloge: interdite));
      final reponse = await h(Request(
        'POST',
        Uri.parse('http://127.0.0.1:8787/v1/redact'),
        headers: {'host': '127.0.0.1:8787', 'content-type': 'application/json'},
        body: jsonEncode({'session': 's', 'text': colle}),
      ));
      expect(await reponse.readAsString(), isNot(contains(date)));
    });
  });

  group('démo, champ « datesDeduites » des routes', () {
    Future<(int, Map<String, dynamic>)> poste(
        _Echo llm, String route, Map<String, Object?> corps) async {
      final h = buildHandler(
        redactService: RedactService(llm, horloge: en2026),
        webDirectory: Directory('web'),
      );
      final r = await h(Request(
        'POST',
        Uri.parse('http://localhost:8080/api/$route'),
        headers: {'host': 'localhost:8080', 'content-type': 'application/json'},
        body: jsonEncode({'text': texte, 'instruction': 'Résume.', ...corps}),
      ));
      return (
        r.statusCode,
        jsonDecode(await r.readAsString()) as Map<String, dynamic>
      );
    }

    bool dateProposee(Map<String, dynamic> d) =>
        (d['entites'] as List).any((e) => (e as Map)['value'] == date);

    test('absent ou faux : date en clair ; vrai : date masquée', () async {
      for (final (corps, masquee) in [
        (<String, Object?>{}, false),
        ({'datesDeduites': false}, false),
        ({'datesDeduites': true}, true),
      ]) {
        final llm = _Echo();
        await poste(llm, 'process', corps);
        expect(llm.recus.first.contains(date), !masquee);
        final (_, d) = await poste(_Echo(), 'apercu', corps);
        expect(dateProposee(d), masquee);
      }
    });

    test('valeur qui n\'est pas un booléen : refus, rien n\'est envoyé',
        () async {
      for (final valeur in ['true', 1, null, <Object>[]]) {
        for (final route in ['process', 'apercu']) {
          final llm = _Echo();
          final (code, d) = await poste(llm, route, {'datesDeduites': valeur});
          expect(code, 400);
          expect(d['error'], contains('datesDeduites'));
          expect(llm.recus, isEmpty);
        }
      }
    });

    test('avec un aperçu : refus, l\'option se choisit à l\'aperçu', () async {
      final llm = _Echo();
      final (code, d) =
          await poste(llm, 'process', {'apercuId': 'x', 'datesDeduites': true});
      expect(code, 400);
      expect(d['error'], contains('aperçu'));
      expect(llm.recus, isEmpty);
    });
  });

  group('page', () {
    final html = File('web/index.html').readAsStringSync();

    test('case visible, décochée au chargement', () {
      final m = RegExp(r'<input[^>]*id="dates-toggle"[^>]*>').firstMatch(html)!;
      expect(m.group(0), contains('type="checkbox"'));
      expect(m.group(0), isNot(contains('checked')));
      expect(m.group(0), contains('autocomplete="off"'));
      expect(
          html, contains('Masquer les dates de naissance déduites d\'un âge'));
    });

    test('la vérification transmet la case, la changer ferme l\'aperçu', () {
      expect('...optionDates()'.allMatches(html), hasLength(1));
      expect(html, contains("getElementById('dates-toggle').addEventListener"));
    });
  });

  group('sas', () {
    Future<Map<String, dynamic>> poste(
        Handler h, String route, String t) async {
      final r = await h(Request(
        'POST',
        Uri.parse('http://127.0.0.1:8787/v1/$route'),
        headers: {
          'host': '127.0.0.1:8787',
          'content-type': 'application/json',
        },
        body: jsonEncode({'session': 's', 'text': t}),
      ));
      expect(r.statusCode, 200);
      return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
    }

    test('la date est masquée puis restaurée', () async {
      final h = buildSasHandler(
          store: SasStore(datesDeduites: true, horloge: en2026));
      final masque = await poste(h, 'redact', texte);
      expect(masque['text'], isNot(contains(date)));
      expect(
          (await poste(h, 'restore', masque['text'] as String))['text'], texte);
    });

    test('la date suit l\'horloge injectée', () async {
      final h = buildSasHandler(
          store: SasStore(datesDeduites: true, horloge: en1996));
      expect((await poste(h, 'redact', texte))['text'], contains(date));
    });

    test('sans l\'option : date en clair, horloge jamais lue (P2-488)',
        () async {
      for (final store in [
        null,
        SasStore(horloge: () => throw StateError('horloge lue')),
      ]) {
        final h = buildSasHandler(store: store);
        final attendu = (await Ecluse.redact(texte)).maskedText;
        expect((await poste(h, 'redact', texte))['text'], attendu);
        expect(attendu, contains(date));
      }
    });

    test('option de lancement : absente, présente, argument inconnu', () {
      expect(optionDatesDeduites(const []), isFalse);
      expect(optionDatesDeduites(const ['--dates-deduites']), isTrue);
      for (final faux in ['--date-deduites', '--dates-deduites=non', 'x']) {
        expect(() => optionDatesDeduites([faux]), throwsFormatException);
      }
    });
  });
}
