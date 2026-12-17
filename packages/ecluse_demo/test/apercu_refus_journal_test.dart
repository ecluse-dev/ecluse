import 'dart:convert';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart' show DecisionApercu;
import 'package:test/test.dart';

/// P2-679 (constat A12 a de P2-677) : une détection refusée à l'aperçu laisse
/// la valeur en clair ; le journal de la session, donc le dossier de preuve,
/// doit le dire (type et compte, jamais la valeur). Données synthétiques.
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

  test('un refus à l\'aperçu est journalisé : type et compte, sans valeur',
      () async {
    final a = await service.propose(_texte, instruction: _consigne);
    final ids = await refusables(a);
    expect(ids, isNotEmpty, reason: 'le nom doit être détecté');

    await service.processApercu(
        a.apercuId, DecisionApercu(refusees: ids.toSet()),
        text: _texte, instruction: _consigne);

    final refus =
        _entrees(audit).where((e) => e['op'] == 'apercu_refus').toList();
    expect(refus, hasLength(1));
    expect(refus.single['counts'], {'nom': ids.length});
    final brut = audit.journalJsonl();
    for (final valeur in ['Claire', 'Martin']) {
      expect(brut, isNot(contains(valeur)));
    }
  });

  test('le dossier de preuve compte les refus de l\'aperçu', () async {
    final a = await service.propose(_texte, instruction: _consigne);
    final ids = await refusables(a);
    await service.processApercu(
        a.apercuId, DecisionApercu(refusees: ids.toSet()),
        text: _texte, instruction: _consigne);

    // Export AIPD imprimable : l'opération figure dans « Appels par
    // opération » (un refus par envoi concerné).
    expect(audit.aipdImprimableHtml(), contains('apercu_refus'));
    // LISEZ-MOI du dossier : le nombre de détections laissées en clair.
    final zip = utf8.decode(audit.dossierDePreuve(), allowMalformed: true);
    expect(
        zip,
        contains('Détections laissées en clair par l\'utilisateur '
            'à l\'aperçu : ${ids.length}'));
    for (final valeur in ['Claire', 'Martin']) {
      expect(zip, isNot(contains(valeur)));
    }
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
