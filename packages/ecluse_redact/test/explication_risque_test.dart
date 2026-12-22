/// P2-862 : `RiskReport.expliquer`, sans voie de fuite nouvelle (T1 de
/// `agent/specs/P2-854.md`). Textes inventés.
library;

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

const _infirmiere = 'Une infirmière de 61 ans, à Rioz, témoigne.';

void main() {
  late EcluseReference ref;
  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
  });

  Future<RiskReport> rapport(String texte) async =>
      (await Ecluse.redact(texte, riskReference: ref)).risque!;

  test('évalué : le récit avec F, puis les limites', () async {
    final r = await rapport(_infirmiere);
    expect(r.evaluation.statut, EvaluationStatut.evalue);
    final texte = r.expliquer(ref);
    expect(texte, contains('F ≈ '));
    expect(texte, contains('Limites :'));
    for (final limite in r.limites) {
      expect(texte, contains(limite));
    }
  });

  test('aucun quasi-identifiant : ni F ni bande', () async {
    final r = await rapport('Rien de particulier.');
    expect(r.evaluation.statut, EvaluationStatut.aucunQi);
    final texte = r.expliquer(ref);
    expect(texte, contains('rien n\'a été évalué'));
    expect(texte, isNot(contains('F ≈')));
    expect(texte, isNot(contains('FAIBLE')));
    expect(texte, contains('Limites :'));
  });

  test('deux communes : non évaluable, les motifs, rien n\'est levé', () async {
    final r = await rapport(
        'Deux voisins, 61 ans et 34 ans, à Rioz et à Vesoul, témoignent.');
    expect(r.evaluation.statut, EvaluationStatut.nonEvaluable);
    final texte = r.expliquer(ref);
    expect(texte, startsWith('Non évaluable'));
    for (final motif in r.evaluation.motifs) {
      expect(texte, contains(motif));
    }
    expect(texte, isNot(contains('F ≈')));
  });

  test('les indices non chiffrés sont comptés, sans valeur', () async {
    final r = await rapport('L\'éducateur spécialisé évoque la tutelle.');
    final texte = r.expliquer(ref);
    expect(
        texte, contains('Indice non chiffré (fonction du médico-social) : 1'));
    expect(texte, contains('Indice non chiffré (mesure de protection) : 1'));
    expect(texte, isNot(contains('tutelle')));
  });

  test('l\'appel ne change rien au résultat', () async {
    final r = await Ecluse.redact(_infirmiere, riskReference: ref);
    final masque = r.maskedText;
    final table = r.mapping.entrees.toList().toString();
    final entites = [for (final e in r.entities) (e.type, e.start, e.end)];
    r.risque!.expliquer(ref);
    expect(r.maskedText, masque);
    expect(r.mapping.entrees.toList().toString(), table);
    expect([for (final e in r.entities) (e.type, e.start, e.end)], entites);
  });

  test('référence non chargée : StateError sans valeur du texte', () async {
    final r = await rapport(_infirmiere);
    final vide =
        EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    expect(
      () => r.expliquer(vide),
      throwsA(isA<StateError>()
          .having((e) => e.message, 'message', isNot(contains('Rioz')))
          .having((e) => e.message, 'message', isNot(contains('61')))
          .having((e) => e.message, 'message', isNot(contains('infirm')))),
    );
  });

  test('le journal d\'audit ne reçoit ni commune, ni âge, ni F', () async {
    final sink = InMemoryAuditSink();
    final journal =
        JournalAudit(sink: sink, horloge: () => DateTime.utc(2026, 12, 22, 12));
    final r =
        await Ecluse.redact(_infirmiere, riskReference: ref, journal: journal);
    final f = r.risque!.evaluation.estimate!.f.toStringAsFixed(2);
    r.risque!.expliquer(ref);
    final ecrit = sink.entries.map((e) => e.toJson()).toList().toString();
    expect(sink.entries, hasLength(1));
    for (final valeur in ['Rioz', '61 ans', 'infirm', f]) {
      expect(ecrit, isNot(contains(valeur)));
    }
  });
}
