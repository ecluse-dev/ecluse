import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:test/test.dart';

final class _Faux implements LlmClient {
  @override
  Future<String> complete(String maskedText, {required String instruction}) =>
      throw StateError('ne doit pas être appelé');
}

void main() {
  var construits = 0;
  LlmClient creer(String cle, String modele) {
    construits++;
    return _Faux();
  }

  setUp(() => construits = 0);

  test('sans clé ni option : refus, le message nomme l\'option', () {
    final c = choisirLlm({}, [], creerAnthropic: creer);
    expect(c, isA<LlmRefuse>());
    final m = (c as LlmRefuse).message;
    expect(m, contains('ECLUSE_DEMO_REPETITION=1'));
    expect(m, contains('--repetition'));
    expect(construits, 0);
  });

  test('jamais de bascule automatique : clé vide et option vide = refus', () {
    final c = choisirLlm(
        {'ANTHROPIC_API_KEY': '', 'ECLUSE_DEMO_REPETITION': ''}, [],
        creerAnthropic: creer);
    expect(c, isA<LlmRefuse>());
  });

  test('avec l\'option : simulé, aucun client réseau construit', () {
    for (final (env, args) in [
      (<String, String>{'ECLUSE_DEMO_REPETITION': '1'}, <String>[]),
      (<String, String>{}, ['--repetition']),
    ]) {
      final c = choisirLlm(env, args, creerAnthropic: creer);
      expect(c, isA<LlmChoisi>());
      expect((c as LlmChoisi).client, isA<ClientSimule>());
      expect(c.messages.join(), contains('MODE RÉPÉTITION'));
    }
    expect(construits, 0);
  });

  test('option et clé : l\'option l\'emporte, et le message le dit', () {
    final c = choisirLlm(
        {'ANTHROPIC_API_KEY': 'cle-de-test', 'ECLUSE_DEMO_REPETITION': '1'}, [],
        creerAnthropic: creer) as LlmChoisi;
    expect(c.client, isA<ClientSimule>());
    expect(c.messages.join('\n'), contains('NON utilisée'));
    // La clé elle-même n'est jamais affichée.
    expect(c.messages.join('\n'), isNot(contains('cle-de-test')));
    expect(construits, 0);
  });

  test('« jeton-altere » active le scénario, seulement sur demande', () {
    final c = choisirLlm({'ECLUSE_DEMO_REPETITION': 'jeton-altere'}, [],
        creerAnthropic: creer) as LlmChoisi;
    expect((c.client as ClientSimule).jetonAltere, isTrue);
    final d =
        choisirLlm({'ECLUSE_DEMO_REPETITION': '1'}, [], creerAnthropic: creer)
            as LlmChoisi;
    expect((d.client as ClientSimule).jetonAltere, isFalse);
  });

  test('avec une clé : client réel, la clé n\'est pas dans les messages', () {
    final c = choisirLlm({'ANTHROPIC_API_KEY': 'cle-de-test'}, [],
        creerAnthropic: creer) as LlmChoisi;
    expect(construits, 1);
    expect(c.messages.join('\n'), isNot(contains('cle-de-test')));
  });

  group('dossier de référence', () {
    test('ECLUSE_REFERENCE l\'emporte', () {
      expect(
          dossierReference({'ECLUSE_REFERENCE': '/x/y'},
              script: Uri.file('/a/b/bin/serve.dart'),
              repertoireCourant: '/ailleurs'),
          '/x/y');
    });

    test('résolu depuis le script, pas depuis le répertoire courant', () {
      final script = File('bin/serve.dart').absolute.uri;
      final d = dossierReference({},
          script: script, repertoireCourant: Directory.systemTemp.path);
      expect(Directory(d).existsSync(), isTrue);
      expect(d, endsWith('ecluse_reference/assets'));
    });

    test('introuvable : un chemin est quand même rendu, pour le message', () {
      final d = dossierReference({},
          script: Uri.parse('dart:core'), repertoireCourant: '/inexistant');
      expect(d, contains('ecluse_reference/assets'));
    });
  });

  test('serve.dart sans clé ni option : code 1 et message, pas de serveur',
      () async {
    final r = await Process.run(
      Platform.resolvedExecutable,
      ['run', 'bin/serve.dart'],
      environment: {'ANTHROPIC_API_KEY': '', 'ECLUSE_DEMO_REPETITION': ''},
    );
    expect(r.exitCode, 1);
    expect(r.stderr as String, contains('ECLUSE_DEMO_REPETITION=1'));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
