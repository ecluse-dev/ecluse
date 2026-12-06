import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart' show demoSamples;
import 'package:test/test.dart';

void main() {
  const texte = '[NOM_1] a vu [NOM_2], puis [NOM_1.2] et [DATE_NAISSANCE_1].';

  test('rend exactement les jetons reçus, une fois chacun, dans l\'ordre',
      () async {
    final r = await const ClientSimule()
        .complete(texte, instruction: 'Résume (consigne [TEL_9]).');
    final jetons = RegExp(r'\[[A-Z_]+_\d+(?:\.\d+)?\]')
        .allMatches(r)
        .map((m) => m.group(0))
        .toList();
    expect(jetons, ['[NOM_1]', '[NOM_2]', '[NOM_1.2]', '[DATE_NAISSANCE_1]']);
    // La consigne n'est pas recopiée : seuls les jetons du texte comptent.
    expect(r, isNot(contains('TEL_9')));
  });

  test('déterministe, et étiqueté comme simulé dans le texte même', () async {
    final a = await const ClientSimule().complete(texte, instruction: 'x');
    final b = await const ClientSimule().complete(texte, instruction: 'y');
    expect(a, b);
    expect(a, contains('simulée'));
    expect(a, contains('aucune IA'));
  });

  test('sans jeton : le dit, n\'invente rien', () async {
    final r = await const ClientSimule()
        .complete('Texte sans rien.', instruction: 'x');
    expect(r, contains('aucun jeton'));
  });

  test('aucun import réseau ni système dans le fichier (garantie hors ligne)',
      () {
    final source = File('lib/src/client_simule.dart').readAsStringSync();
    final imports = RegExp(r'^import .*$', multiLine: true)
        .allMatches(source)
        .map((m) => m.group(0)!)
        .toList();
    expect(imports, ["import 'llm_client.dart';"]);
    expect(source, isNot(contains('package:http')));
    expect(source, isNot(contains('dart:io')));
    expect(source, isNot(contains('dart:html')));
  });

  group('restauration sur chaque exemple', () {
    for (final s in [...demoSamples, ...exemplesMedicoSocial]) {
      test(s.title, () async {
        final r = await RedactService(const ClientSimule())
            .process(s.text, instruction: s.instruction);
        expect(r.simule, isTrue);
        expect(r.nonRestaures, isEmpty);
        // Chaque jeton rendu par le simulé a été remplacé par sa valeur.
        expect(RegExp(r'\[[A-Z_]+_\d+(?:\.\d+)?\]').hasMatch(r.restoredText),
            isFalse);
      });
    }
  });

  test('scénario « jeton altéré » : 1 jeton non restauré, hors défaut',
      () async {
    const s = courrierFamilleSample;
    final normal = await RedactService(const ClientSimule())
        .process(s.text, instruction: s.instruction);
    final altere = await RedactService(const ClientSimule(jetonAltere: true))
        .process(s.text, instruction: s.instruction);
    expect(normal.nonRestaures, isEmpty);
    expect(altere.nonRestaures, hasLength(1));
  });
}
