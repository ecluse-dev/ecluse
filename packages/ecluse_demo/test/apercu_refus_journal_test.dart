import 'dart:convert';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart' show DecisionApercu;
import 'package:test/test.dart';

/// P2-679 (constat A12 a de P2-677) : le journal de la session, donc le dossier
/// de preuve, dit combien de détections ont été laissées en clair : zéro, la
/// démo ne permettant plus d'en retirer (P2-1678, P2-1718). Données
/// synthétiques.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

const _texte = 'Mme Claire Martin a été reçue à l\'accueil.';
const _consigne = 'Résume le cas.';

/// Entrées du journal d'une session, une par ligne JSON.
List<Map<String, dynamic>> _entrees(SessionAudit audit) => [
      for (final l in const LineSplitter().convert(audit.journalJsonl()))
        jsonDecode(l) as Map<String, dynamic>,
    ];

void main() {
  late SessionAudit audit;
  late RedactService service;

  setUp(() {
    audit = SessionAudit(simulee: false);
    service = RedactService(_Echo(), audit: audit);
  });

  tearDown(() => service.apercus.fermerTout());

  Future<List<int>> refusables(ApercuPropose a) async => [
        for (var i = 0; i < a.proposition.entites.length; i++)
          if (a.proposition.entites[i].type.name == 'nom') i,
      ];

  // Depuis P2-1718, l'envoi ne remasque rien : un retrait demandé au service
  // est refusé, comme le serveur le refuse depuis P2-1678. Aucune valeur ne
  // peut donc être laissée en clair par l'utilisateur.
  test('un retrait demandé à l\'envoi est refusé : rien au journal', () async {
    final a = await service.propose(_texte, instruction: _consigne);
    final ids = await refusables(a);
    expect(ids, isNotEmpty, reason: 'le nom doit être détecté');

    await expectLater(
        service.processApercu(a.apercuId, DecisionApercu(refusees: ids.toSet()),
            text: _texte, instruction: _consigne),
        throwsA(isA<Exception>().having((e) => '$e', 'motif sans valeur',
            isNot(anyOf(contains('Claire'), contains('Martin'))))));
    expect(_entrees(audit), isEmpty);
  });

  test('sans refus, aucune entrée apercu_refus et le compte est zéro',
      () async {
    final a = await service.propose(_texte, instruction: _consigne);
    await service.processApercu(a.apercuId, const DecisionApercu(),
        text: _texte, instruction: _consigne);

    expect(_entrees(audit).where((e) => e['op'] == 'apercu_refus'), isEmpty);
    final zip = utf8.decode(audit.dossierDePreuve(), allowMalformed: true);
    expect(zip, contains('à l\'aperçu : 0'));
  });

  test('un refus invalide (décision refusée) n\'écrit pas d\'entrée', () async {
    final a = await service.propose(_texte, instruction: _consigne);
    await expectLater(
        service.processApercu(a.apercuId, const DecisionApercu(refusees: {99}),
            text: _texte, instruction: _consigne),
        throwsA(isA<Exception>()));
    expect(_entrees(audit), isEmpty);
  });
}
