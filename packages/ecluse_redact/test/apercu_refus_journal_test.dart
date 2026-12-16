import 'dart:convert';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-637 : un refus à l'aperçu laisse une entrée de journal `apercu_refus`,
/// par type d'entité, sans valeur ni position ni longueur.
const _texte = 'Mme Sophie Verdier, née le 12/03/1950, joignable au '
    '01 99 00 12 34. Contact : sophie.verdier@example.fr';

JournalAudit _journal(InMemoryAuditSink sink) =>
    JournalAudit(sink: sink, horloge: () => DateTime.utc(2026, 12, 16, 10, 30));

void main() {
  test('un refus écrit une entrée par type, avant l\'application', () async {
    final sink = InMemoryAuditSink();
    final p = await Apercu.propose(_texte);
    final nom = p.entites.firstWhere((e) => e.type == EntityType.nom);
    final tel = p.entites.firstWhere((e) => e.type == EntityType.telephone);
    final r = await Apercu.applique(
        p, DecisionApercu(refusees: {nom.id, tel.id}),
        texteAEnvoyer: _texte, journal: _journal(sink));
    expect(r.maskedText, contains(nom.valeur));
    final e = sink.entries.singleWhere((e) => e.op == AuditOp.apercuRefus);
    expect(e.counts, {'nom': 1, 'telephone': 1});
    expect(e.engine, startsWith('ecluse_redact '));
  });

  test('aucune valeur, position ni longueur dans le journal', () async {
    final sink = InMemoryAuditSink();
    final p = await Apercu.propose(_texte);
    await Apercu.applique(
        p, DecisionApercu(refusees: {for (final e in p.entites) e.id}),
        texteAEnvoyer: _texte, journal: _journal(sink));
    final tout = sink.entries.map((e) => jsonEncode(e.toJson())).join('\n');
    for (final e in p.entites) {
      expect(tout, isNot(contains(e.valeur)), reason: e.type.name);
      expect(tout, isNot(contains(e.valeur.toLowerCase())));
    }
    expect(tout, isNot(contains('Verdier')));
    expect(tout, isNot(contains('start')));
    expect(tout, isNot(contains('length')));
    expect(tout, isNot(contains('longueur')));
    expect(tout, isNot(contains('position')));
    for (final e in sink.entries) {
      expect(e.counts.values.every((n) => n > 0 && n < 100), isTrue);
    }
  });

  test('sans refus : aucune entrée', () async {
    final sink = InMemoryAuditSink();
    final p = await Apercu.propose(_texte);
    await Apercu.applique(p, const DecisionApercu(),
        texteAEnvoyer: _texte, journal: _journal(sink));
    expect(sink.entries, isEmpty);
  });

  test('journal en échec : rien n\'est masqué ni attribué', () async {
    final dossier = Dossier();
    final p = await Apercu.propose(_texte, dossier: dossier);
    final nom = p.entites.firstWhere((e) => e.type == EntityType.nom);
    final journal = JournalAudit(
        sink: _SinkEnEchec(), horloge: () => DateTime.utc(2026, 12, 16));
    await expectLater(
        Apercu.applique(p, DecisionApercu(refusees: {nom.id}),
            texteAEnvoyer: _texte, journal: journal, dossier: dossier),
        throwsA(isA<StateError>()));
    // La proposition reste applicable : le dossier n'a pas bougé.
    final r = await Apercu.applique(p, const DecisionApercu(),
        texteAEnvoyer: _texte, dossier: dossier);
    expect(r.maskedText, isNot(contains(nom.valeur)));
  });

  test('décision invalide : aucune entrée écrite', () async {
    final sink = InMemoryAuditSink();
    final p = await Apercu.propose(_texte);
    await expectLater(
        Apercu.applique(p, const DecisionApercu(refusees: {9999}),
            texteAEnvoyer: _texte, journal: _journal(sink)),
        throwsA(isA<ApercuException>()));
    expect(sink.entries, isEmpty);
  });

  test('refus d\'un identifiant structurel non autorisé : rien d\'écrit',
      () async {
    final sink = InMemoryAuditSink();
    const t = 'Le NIR est 2 55 08 14 168 025 38.';
    final p = await Apercu.propose(t);
    final id = p.entites.firstWhere((e) => e.type == EntityType.nir).id;
    await expectLater(
        Apercu.applique(p, DecisionApercu(refusees: {id}),
            texteAEnvoyer: t, journal: _journal(sink)),
        throwsA(isA<ApercuException>()));
    expect(sink.entries, isEmpty);
  });
}

final class _SinkEnEchec implements AuditSink {
  @override
  Future<void> append(AuditEntry entry) async =>
      throw StateError('écriture impossible');
}
