import 'dart:math';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// Client LLM factice : renvoie le texte reçu tel quel, et enregistre ce
/// qu'il a effectivement reçu pour vérifier qu'aucun texte original ne
/// franchit la frontière `LlmClient`.
final class _EchoClient implements LlmClient {
  String? lastReceivedText;
  String? lastReceivedInstruction;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    lastReceivedText = maskedText;
    lastReceivedInstruction = instruction;
    return maskedText;
  }
}

/// Réponse de LLM simulée : un jeton connu, un jeton inventé et un jeton
/// dépouillé de ses crochets (P2-192).
final class _JetonsAbimesClient implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      '[NOM_1] a vu [NOM_3] et NOM_1.';
}

final class _FailingClient implements LlmClient {
  @override
  Future<String> complete(String maskedText, {required String instruction}) {
    throw const LlmError('Le fournisseur LLM a renvoyé une erreur.');
  }
}

void main() {
  group('RedactService', () {
    test('le LLM ne reçoit jamais le texte original, seulement le masqué',
        () async {
      final client = _EchoClient();
      final service = RedactService(client);

      const text = 'M. Jean Dupont, né le 1 janvier 1980.';
      final result = await service.process(text, instruction: 'Résume.');

      expect(client.lastReceivedText, isNot(contains('Jean Dupont')));
      expect(client.lastReceivedText, contains('[NOM_1]'));
      expect(result.restoredText, text);
    });

    test(
        'le résultat restauré correspond au texte original quand le LLM '
        'renvoie le texte masqué inchangé', () async {
      final client = _EchoClient();
      final service = RedactService(client);

      const text = 'Contactez julien.vasseur@example.fr pour plus '
          "d'informations.";
      final result = await service.process(text, instruction: 'Résume.');

      expect(result.restoredText, text);
      expect(result.maskedText, isNot(contains('julien.vasseur')));
    });

    test('texte en minuscules, consigne capitalisée : noms masqués (P2-137)',
        () async {
      final client = _EchoClient();
      final service = RedactService(client);
      const text = 'rdv avec m. julien chevrier au ssiad de gray demain';
      final result = await service.process(text, instruction: 'Résume.');
      expect(client.lastReceivedText, isNot(contains('chevrier')));
      expect(result.warnings.join(), contains('aucune majuscule'));
      expect(result.restoredText, text);
    });

    test('une personne citée dans la consigne garde le jeton du texte',
        () async {
      final client = _EchoClient();
      final service = RedactService(client);
      await service.process('M. Jean Dupont est arrivé.',
          instruction: 'Résume le cas de M. Dupont.');
      expect(client.lastReceivedInstruction, isNot(contains('Dupont')));
      // Même personne, autre écriture : même numéro et variante (P2-400).
      expect(client.lastReceivedInstruction, contains('[NOM_1.2]'));
    });

    test(
        'une personne écrite de deux façons, une par le texte et une par la '
        'consigne : restaurée exactement (P2-400)', () async {
      final client = _EchoClient();
      final service = RedactService(client);
      final result = await service.process('M. Jean Dupont est arrivé.',
          instruction: 'Résume le cas de M. Dupont.');
      expect(client.lastReceivedText, contains('[NOM_1]'));
      expect(client.lastReceivedInstruction, contains('[NOM_1.2]'));
      expect(result.restoredText, 'M. Jean Dupont est arrivé.');
    });

    test('avec référence : rapport de risque, maladie rare masquée (P2-143)',
        () async {
      final ref =
          EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
      await ref.preload();
      await ref.rareDiseases.load();
      final client = _EchoClient();
      final service = RedactService(client, reference: ref);
      const texte = 'Mme Sophie Verdier, 74 ans, pneumologue à Thionville, '
          'atteinte de la maladie de Huntington et suivie pour diabète de '
          'type 2.';
      final r = await service.process(texte, instruction: 'Résume.');
      expect(r.risque, isNotNull);
      expect(r.risque!.evaluation.spans, isNotEmpty);
      // La maladie rare ne part pas chez le tiers ; la pathologie fréquente
      // reste en clair et signalée (P2-141).
      expect(client.lastReceivedText, isNot(contains('Huntington')));
      expect(r.maskedText, contains('[MALADIE_RARE_1]'));
      expect(r.restoredText, texte);
      expect([for (final p in r.risque!.pathologies) p.text],
          ['diabète de type 2']);
    });

    test(
        'avec effectifs des prénoms : prénom INSEE + patronyme masqué '
        '(P2-151)', () async {
      final ref =
          EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
      await ref.firstNameFrequencies.load();
      final client = _EchoClient();
      final service = RedactService(client, reference: ref);
      const texte = 'Visite de Souleymane Aubry. Orienté vers France Travail.';
      final r = await service.process(texte,
          instruction: 'Résume le cas de Souleymane Aubry.');
      expect(client.lastReceivedText, isNot(contains('Souleymane')));
      expect(client.lastReceivedText, contains('France Travail'));
      expect(client.lastReceivedInstruction, isNot(contains('Souleymane')));
      expect(r.restoredText, texte);
    });

    // P2-615 : `Ecluse.redact` applique la table intégrée quand l'appelant ne
    // donne pas `prenomsInsee` ; des effectifs non chargés ne changent plus rien.
    test(
        'effectifs non chargés : la table intégrée s\'applique (défaut P2-615)',
        () async {
      final ref =
          EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
      final client = _EchoClient();
      await RedactService(client, reference: ref)
          .process('Visite de Souleymane Aubry.', instruction: 'Résume.');
      expect(client.lastReceivedText, isNot(contains('Souleymane')));
      expect(client.lastReceivedText, isNot(contains('Aubry')));
    });

    test('sans référence : aucun rapport', () async {
      final r = await RedactService(_EchoClient())
          .process('M. Jean Dupont, 74 ans.', instruction: 'Résume.');
      expect(r.risque, isNull);
    });

    test('une erreur LLM se propage sans planter (LlmError typée)', () async {
      final service = RedactService(_FailingClient());
      await expectLater(
        () => service.process('Texte quelconque.', instruction: 'Résume.'),
        throwsA(isA<LlmError>()),
      );
    });
  });

  group('jetons non restaurés (P2-192)', () {
    test('un jeton inventé et un jeton sans crochets sont signalés', () async {
      final service = RedactService(_JetonsAbimesClient());
      final r = await service.process('M. Jean Dupont est arrivé.',
          instruction: 'Résume.');
      expect(r.restoredText, 'M. Jean Dupont a vu [NOM_3] et NOM_1.');
      expect([for (final j in r.nonRestaures) '$j'], ['NOM_3', 'NOM_1']);
      // Jamais de valeur dans le rapport.
      expect(r.nonRestaures.join(), isNot(contains('Dupont')));
    });

    test('rien à signaler quand tout est restauré', () async {
      final r = await RedactService(_EchoClient())
          .process('M. Jean Dupont est arrivé.', instruction: 'Résume.');
      expect(r.nonRestaures, isEmpty);
    });
  });

  group('numérotation décalée (P2-652)', () {
    test('activée : jetons de quatre chiffres, texte restauré à l\'identique',
        () async {
      final client = _EchoClient();
      final r = await RedactService(client, numerotationDecalee: Random(4))
          .process('M. Jean Dupont est arrivé.', instruction: 'Résume.');
      expect(client.lastReceivedText, matches(RegExp(r'\[NOM_\d{4}\]')));
      expect(client.lastReceivedText, isNot(contains('[NOM_1]')));
      expect(r.restoredText, 'M. Jean Dupont est arrivé.');
      expect(r.nonRestaures, isEmpty);
    });

    test('désactivée par défaut : [NOM_1] comme avant', () async {
      final client = _EchoClient();
      await RedactService(client)
          .process('M. Jean Dupont est arrivé.', instruction: 'Résume.');
      expect(client.lastReceivedText, contains('[NOM_1]'));
    });
  });
}
