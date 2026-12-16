import 'dart:convert';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

const _moteur = 'ecluse_redact 0.2.0 [nir,iban]';
DateTime _horloge() => DateTime.utc(2026, 12, 16, 10, 30);

/// P2-637 : opération `apercu_refus` (schéma 4), comptes par type d'entité,
/// jamais de valeur, de position ni de longueur.
void main() {
  group('fabrication et lecture', () {
    test('entrée de schéma 4, comptes par type', () {
      final e = AuditChain.next(
        at: _horloge(),
        engine: _moteur,
        op: AuditOp.apercuRefus,
        counts: {'nom': 2, 'telephone': 1},
      );
      expect(e.version, 4);
      expect(e.op.wire, 'apercu_refus');
      expect(e.counts, {'nom': 2, 'telephone': 1});
      expect(AuditEntry.fromJson(e.toJson()).computeHash(), e.hash);
    });

    test('vecteur fixe : la canonicalisation ne change pas', () {
      final e = AuditChain.next(
        at: _horloge(),
        engine: _moteur,
        op: AuditOp.apercuRefus,
        counts: {'nom': 1},
      );
      expect(
          e.toCanonicalJson(),
          '{"counts":{"nom":1},"engine":"$_moteur","hash":"${e.hash}",'
          '"op":"apercu_refus","prev":"${'0' * 64}","reason":null,'
          '"seq":0,"ts":"2026-12-16T10:30:00Z","v":4}');
    });

    test('les autres opérations gardent leur version et leurs octets', () {
      AuditEntry une(AuditOp op, Map<String, int> c) =>
          AuditChain.next(at: _horloge(), engine: _moteur, op: op, counts: c);
      expect(une(AuditOp.redact, {'nir': 1}).version, 2);
      expect(une(AuditOp.generalisation, {'lieu.1': 1}).version, 3);
    });

    test('refus : clé libre, comptes vides ou nuls, motif', () {
      for (final comptes in [
        {'Jean Dupont': 1},
        {'lieu.1': 1},
        <String, int>{},
        {'nom': 0},
        {'nom': -1},
        {'nom': auditCompteMaximal + 1},
      ]) {
        expect(
            () => AuditChain.next(
                at: _horloge(),
                engine: _moteur,
                op: AuditOp.apercuRefus,
                counts: comptes),
            throwsArgumentError,
            reason: '$comptes');
      }
      expect(
          () => AuditChain.next(
              at: _horloge(),
              engine: _moteur,
              op: AuditOp.apercuRefus,
              counts: {'nom': 1},
              reason: AuditReason.other),
          throwsArgumentError);
    });

    test('le message d\'erreur ne reprend pas la clé reçue', () {
      try {
        AuditChain.next(
            at: _horloge(),
            engine: _moteur,
            op: AuditOp.apercuRefus,
            counts: {'Jean Dupont': 1});
        fail('aurait dû refuser');
      } on ArgumentError catch (e) {
        expect(e.toString(), isNot(contains('Dupont')));
      }
    });

    test('relecture : apercu_refus avant le schéma 4 est refusé', () {
      final e = AuditChain.next(
          at: _horloge(),
          engine: _moteur,
          op: AuditOp.apercuRefus,
          counts: {'nom': 1});
      final json = {...e.toJson(), 'v': 3};
      expect(() => AuditEntry.fromJson(json), throwsFormatException);
    });
  });

  group('journal', () {
    test('enregistrerRefusApercu écrit une entrée sans valeur', () async {
      final sink = <AuditEntry>[];
      final j = JournalAudit(sink: _Memoire(sink), horloge: _horloge);
      final e =
          await j.enregistrerRefusApercu(moteur: _moteur, comptes: {'nom': 2});
      expect(e.op, AuditOp.apercuRefus);
      expect(sink.single, e);
      final ligne = jsonEncode(e.toJson());
      expect(ligne, isNot(contains('start')));
      expect(ligne, isNot(contains('length')));
    });
  });

  group('export', () {
    AuditEntry apercu(int n, [AuditEntry? prev]) => AuditChain.next(
        previous: prev,
        at: _horloge(),
        engine: _moteur,
        op: AuditOp.apercuRefus,
        counts: {'nom': n});

    test('bucket séparé : un refus n\'est pas une entité masquée', () {
      final a = AuditChain.next(
          at: _horloge(),
          engine: _moteur,
          op: AuditOp.redact,
          counts: {'nom': 10});
      var prev = a;
      final liste = [a];
      for (var i = 0; i < 5; i++) {
        prev = apercu(1, prev);
        liste.add(prev);
      }
      final x = AuditExporter.agrege(liste, seuil: 5);
      expect(x.entites['nom'], 10);
      expect(x.refusApercu, {'nom': 5});
      expect(x.parOperation['apercu_refus'], 5);
      expect(x.toJson()['refus_apercu'], {'nom': 5});
      expect(x.toTexte(), contains('Refus à l\'aperçu'));
    });

    test('faible effectif masqué comme les entités', () {
      final x = AuditExporter.agrege([apercu(1)], seuil: 5);
      expect(x.refusApercu['nom'], isA<String>());
    });

    test('sans refus, la sortie est celle d\'avant', () {
      final a = AuditChain.next(
          at: _horloge(),
          engine: _moteur,
          op: AuditOp.redact,
          counts: {'nom': 10});
      final x = AuditExporter.agrege([a], seuil: 5);
      expect(x.refusApercu, isEmpty);
      expect(x.toJson().containsKey('refus_apercu'), isFalse);
      expect(x.toTexte(), isNot(contains('Refus à l\'aperçu')));
    });
  });
}

final class _Memoire implements AuditSink {
  _Memoire(this.entrees);
  final List<AuditEntry> entrees;
  @override
  Future<void> append(AuditEntry entry) async => entrees.add(entry);
}
