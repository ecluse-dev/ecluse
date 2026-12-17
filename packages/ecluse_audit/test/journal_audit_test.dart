import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

const _moteur = 'ecluse_redact 0.1.0 [nir,iban]';

/// Horloge injectée : aucun test ne lit l'heure réelle.
DateTime _horloge() => DateTime.utc(2026, 11, 3, 21, 30, 12);

/// Sink qui échoue tant que [echoue] est vrai.
final class _SinkFragile implements AuditSink {
  bool echoue = true;
  final List<AuditEntry> entrees = [];

  @override
  Future<void> append(AuditEntry entry) async {
    if (echoue) throw StateError('stockage indisponible');
    entrees.add(entry);
  }
}

/// `JournalAudit` (P2-96) : il garde la dernière entrée, sérialise les
/// écritures et n'avance jamais la chaîne sur un échec d'écriture.
void main() {
  test('cent écritures concurrentes : chaîne linéaire et intacte', () async {
    final sink = InMemoryAuditSink();
    final journal = JournalAudit(sink: sink, horloge: _horloge);
    await Future.wait([
      for (var i = 0; i < 100; i++)
        journal.enregistrerMasquage(moteur: _moteur, comptes: {'nir': i + 1}),
    ]);
    final verif = AuditVerifier.verify(sink.entries);
    expect(verif, isA<AuditIntact>());
    expect((verif as AuditIntact).count, 100);
    final seqs = [for (final e in sink.entries) e.seq];
    expect(seqs, List.generate(100, (i) => i));
    expect(journal.derniere, same(sink.entries.last));
  });

  test('l\'ordre des appels est l\'ordre de la chaîne', () async {
    final sink = InMemoryAuditSink();
    final journal = JournalAudit(sink: sink, horloge: _horloge);
    const motif = AuditReason.pdfImage;
    await Future.wait([
      journal.enregistrerMasquage(moteur: _moteur, comptes: {'nir': 1}),
      journal.enregistrerRefusSecrets(moteur: _moteur, nombre: 2),
      journal.enregistrerRefusIngestion(moteur: _moteur, motif: motif),
    ]);
    final ops = [for (final e in sink.entries) e.op];
    const attendus = [
      AuditOp.redact,
      AuditOp.secretsRefused,
      AuditOp.ingestRefused,
    ];
    expect(ops, attendus);
    expect(sink.entries[1].counts, {'secret': 2});
  });

  test('échec d\'écriture : exception, chaîne inchangée, même numéro ensuite',
      () async {
    final sink = _SinkFragile();
    final journal = JournalAudit(sink: sink, horloge: _horloge);
    await expectLater(
      journal.enregistrerMasquage(moteur: _moteur, comptes: {'nir': 1}),
      throwsStateError,
    );
    expect(journal.derniere, isNull);
    sink.echoue = false;
    await journal.enregistrerMasquage(moteur: _moteur, comptes: {'nir': 1});
    expect(journal.derniere!.seq, 0);
    expect(AuditVerifier.verify(sink.entrees), isA<AuditIntact>());
  });

  test('reprise d\'une chaîne existante avec derniere', () async {
    final sink = InMemoryAuditSink();
    final a = JournalAudit(sink: sink, horloge: _horloge);
    await a.enregistrerMasquage(moteur: _moteur, comptes: {'nir': 1});
    final b = JournalAudit(sink: sink, horloge: _horloge, derniere: sink.last);
    await b.enregistrerMasquage(moteur: _moteur, comptes: {'nir': 2});
    expect(sink.entries.map((e) => e.seq), [0, 1]);
    expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
  });

  test('entrée invalide : refus explicite, rien n\'est écrit', () async {
    final sink = InMemoryAuditSink();
    final journal = JournalAudit(sink: sink, horloge: _horloge);
    await expectLater(
      journal.enregistrerRefusSecrets(moteur: _moteur, nombre: 0),
      throwsArgumentError,
    );
    await expectLater(
      journal.enregistrerMasquage(moteur: 'étrange', comptes: const {}),
      throwsArgumentError,
    );
    expect(sink.entries, isEmpty);
  });

  // P2-651 (constat 1 de P2-644) : un nom de détecteur qui tient dans la forme
  // admise (`{1,40}`) pouvait être un identifiant de 13 chiffres. L'écriture
  // refuse désormais tout moteur dont un nom n'est pas dans `detecteursConnus`.
  group('moteur de forme stricte (P2-651)', () {
    // NIR synthétique à clé calculée, assemblé à l'exécution.
    final nir = () {
      const base = 1850575112345;
      return '$base${97 - base % 97}';
    }();

    test(
        'un nom de détecteur qui n\'est pas un nom connu est refusé, sans '
        'valeur dans le message', () async {
      final sink = InMemoryAuditSink();
      final journal = JournalAudit(sink: sink, horloge: _horloge);
      for (final moteur in [
        'ecluse_core 0.1.0 [nir,$nir]',
        'ecluse_redact 0.2.0 [nir,mon_detecteur]',
        'ecluse_redact 0.2.0 [Vautrin.Odile]',
      ]) {
        final futurs = <Future<AuditEntry>>[
          journal.enregistrerMasquage(moteur: moteur, comptes: {'nir': 1}),
          journal.enregistrerRefusSecrets(moteur: moteur, nombre: 1),
          journal.enregistrerGeneralisations(
              moteur: moteur, comptes: {'lieu.1': 1}),
          journal.enregistrerRefusApercu(moteur: moteur, comptes: {'nir': 1}),
          journal.enregistrerRefusIngestion(
              moteur: moteur, motif: AuditReason.other),
        ];
        for (final f in futurs) {
          await expectLater(
              f,
              throwsA(isA<ArgumentError>().having((e) => e.toString(),
                  'message', allOf(isNot(contains(nir)), contains('engine')))));
        }
      }
      expect(sink.entries, isEmpty);
    });

    test('les moteurs construits par Écluse restent acceptés', () async {
      final sink = InMemoryAuditSink();
      final journal = JournalAudit(sink: sink, horloge: _horloge);
      for (final moteur in [
        'ecluse_core 0.1.0 [nir,iban]',
        'ecluse_redact 0.2.0 [nir,rpps,iban,nom_minuscules]',
        'ecluse_redact 0.2.0 [57 detecteurs]',
        'ecluse_redact 0.2.0 []',
      ]) {
        await journal.enregistrerMasquage(moteur: moteur, comptes: {'nir': 1});
      }
      expect(sink.entries.map((e) => e.engine).length, 4);
    });
  });
}
