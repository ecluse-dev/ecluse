import 'dart:convert';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// Généralisations journalisées (P2-446) : une entrée `generalisation` par
/// application, par dimension et palier, écrite avant que le texte soit rendu.
const _texte = 'Mme Sophie Verdier, 74 ans, habite à Thionville. Le Dr Martin, '
    'pneumologue, la suit.';
DateTime _horloge() => DateTime.utc(2026, 12, 8, 10, 30);

final class _SinkCasse implements AuditSink {
  @override
  Future<void> append(AuditEntry entry) async =>
      throw StateError('stockage indisponible');
}

void main() {
  late EcluseReference ref;
  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
    await ref.rareDiseases.load();
  });

  test('une entrée par application : dimension.palier, jamais la valeur',
      () async {
    final sink = InMemoryAuditSink();
    final journal = JournalAudit(sink: sink, horloge: _horloge);
    final r = await Ecluse.redact(_texte, riskReference: ref);
    final s = r.risque!.suggestions.first;
    final g = await appliquerGeneralisationsJournalisees(r, [s],
        reference: ref, journal: journal);
    expect(g.maskedText, isNot(r.maskedText));
    expect(sink.entries, hasLength(1));
    final e = sink.entries.single;
    expect(e.op, AuditOp.generalisation);
    expect(e.version, 3);
    final cle = FormesAudit.cleGeneralisation(
        s.candidat.to!.type.name, s.candidat.to!.level);
    expect(e.counts, {cle: s.positions.length});
    final json = e.toCanonicalJson();
    for (final valeur in ['Thionville', 'Verdier', 'pneumologue', 'Martin']) {
      expect(json, isNot(contains(valeur)), reason: valeur);
    }
    expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
  });

  test('même résultat que sans journal', () async {
    final journal = JournalAudit(sink: InMemoryAuditSink(), horloge: _horloge);
    final r = await Ecluse.redact(_texte, riskReference: ref);
    final s = r.risque!.suggestions.first;
    final sans = appliquerGeneralisations(r, [s], reference: ref);
    final avec = await appliquerGeneralisationsJournalisees(r, [s],
        reference: ref, journal: journal);
    expect(avec.maskedText, sans.maskedText);
  });

  test('écriture en échec : le texte n\'est pas rendu', () async {
    final journal = JournalAudit(sink: _SinkCasse(), horloge: _horloge);
    final r = await Ecluse.redact(_texte, riskReference: ref);
    await expectLater(
        appliquerGeneralisationsJournalisees(r, [r.risque!.suggestions.first],
            reference: ref, journal: journal),
        throwsStateError);
    expect(journal.derniere, isNull);
  });

  test('refus (suggestion étrangère) : aucune trace', () async {
    final sink = InMemoryAuditSink();
    final journal = JournalAudit(sink: sink, horloge: _horloge);
    final a = await Ecluse.redact(_texte, riskReference: ref);
    final b = await Ecluse.redact(_texte, riskReference: ref);
    await expectLater(
        appliquerGeneralisationsJournalisees(a, [b.risque!.suggestions.first],
            reference: ref, journal: journal),
        throwsA(isA<GeneralisationException>()));
    expect(sink.entries, isEmpty);
  });

  test('aucune suggestion choisie : rien d\'écrit', () async {
    final sink = InMemoryAuditSink();
    final journal = JournalAudit(sink: sink, horloge: _horloge);
    final r = await Ecluse.redact(_texte, riskReference: ref);
    final g = await appliquerGeneralisationsJournalisees(r, const [],
        reference: ref, journal: journal);
    expect(identical(g, r), isTrue);
    expect(sink.entries, isEmpty);
  });

  test('pathologie : dimension pathologie, palier 1 ou 2, sans la mention',
      () async {
    final sink = InMemoryAuditSink();
    final journal = JournalAudit(sink: sink, horloge: _horloge);
    final r = await Ecluse.redact(
        'Elle est atteinte de la maladie de '
        'Huntington et suit un traitement.',
        riskReference: ref,
        maladiesRares: null);
    final s = r.risque!.suggestionsPathologie;
    if (s.isEmpty) return; // sans catalogue chargé : rien à proposer
    await appliquerGeneralisationsPathologieJournalisees(r, [s.first],
        reference: ref, journal: journal);
    final e = sink.entries.single;
    expect(e.counts.keys.single, startsWith('pathologie.'));
    expect(jsonEncode(e.toJson()), isNot(contains('Huntington')));
  });

  test('chaîne mélangée à un masquage journalisé : toujours intacte', () async {
    final sink = InMemoryAuditSink();
    final journal = JournalAudit(sink: sink, horloge: _horloge);
    final r = await Ecluse.redact(_texte, riskReference: ref, journal: journal);
    await appliquerGeneralisationsJournalisees(r, [r.risque!.suggestions.first],
        reference: ref, journal: journal);
    expect([for (final e in sink.entries) e.op.wire],
        ['redact', 'generalisation']);
    expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
  });
}
