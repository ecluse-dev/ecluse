import 'dart:convert';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

const _moteur = 'ecluse_redact 0.2.0 [nir,iban]';
DateTime _horloge() => DateTime.utc(2026, 12, 8, 10, 30);

/// P2-446 : opération `generalisation` (schéma 3), comptes par dimension et
/// palier, jamais de valeur.
void main() {
  group('fabrication et lecture', () {
    test('entrée de schéma 3, comptes par dimension.palier', () {
      final e = AuditChain.next(
        at: _horloge(),
        engine: _moteur,
        op: AuditOp.generalisation,
        counts: {'lieu.1': 2, 'age.2': 1},
      );
      expect(e.version, 3);
      expect(e.op.wire, 'generalisation');
      expect(e.counts, {'lieu.1': 2, 'age.2': 1});
      expect(AuditEntry.fromJson(e.toJson()).computeHash(), e.hash);
    });

    test('vecteur fixe : la canonicalisation ne change pas', () {
      final e = AuditChain.next(
        at: _horloge(),
        engine: _moteur,
        op: AuditOp.generalisation,
        counts: {'lieu.1': 1},
      );
      expect(
          e.toCanonicalJson(),
          '{"counts":{"lieu.1":1},"engine":"$_moteur","hash":"${e.hash}",'
          '"op":"generalisation","prev":"${'0' * 64}","reason":null,'
          '"seq":0,"ts":"2026-12-08T10:30:00Z","v":3}');
    });

    test('les autres opérations gardent leur version 2 et leurs octets', () {
      final e = AuditChain.next(
          at: _horloge(),
          engine: _moteur,
          op: AuditOp.redact,
          counts: {'nir': 1});
      expect(e.version, 2);
    });

    test('refus : clé libre, type d\'entité, palier hors échelle, vide', () {
      for (final comptes in [
        {'Jean Dupont': 1},
        {'nir': 1},
        {'lieu.9': 1},
        {'lieu.0': 1},
        {'lieu': 1},
        <String, int>{},
        {'lieu.1': 0},
      ]) {
        expect(
            () => AuditChain.next(
                at: _horloge(),
                engine: _moteur,
                op: AuditOp.generalisation,
                counts: comptes),
            throwsArgumentError,
            reason: '$comptes');
      }
    });

    test('une clé de généralisation n\'est pas admise pour redact', () {
      expect(
          () => AuditChain.next(
              at: _horloge(),
              engine: _moteur,
              op: AuditOp.redact,
              counts: {'lieu.1': 1}),
          throwsArgumentError);
    });

    test('generalisation avant le schéma 3 : refusée à la lecture', () {
      final e = AuditChain.next(
          at: _horloge(),
          engine: _moteur,
          op: AuditOp.generalisation,
          counts: {'lieu.1': 1});
      for (final v in [1, 2]) {
        expect(() => AuditEntry.fromJson({...e.toJson(), 'v': v}),
            throwsFormatException);
      }
    });

    test('cleGeneralisation : liste fermée, message sans valeur', () {
      expect(FormesAudit.cleGeneralisation('age', 3), 'age.3');
      expect(
          () => FormesAudit.cleGeneralisation('Jean Dupont', 1),
          throwsA(isA<ArgumentError>().having(
              (e) => e.toString(), 'message', isNot(contains('Jean')))));
    });
  });

  group('chaîne mixte schémas 1, 2 et 3', () {
    test('toujours vérifiable, écrite par le journal', () async {
      final sink = InMemoryAuditSink();
      final j = JournalAudit(sink: sink, horloge: _horloge);
      await j.enregistrerMasquage(moteur: _moteur, comptes: {'nir': 1});
      await j
          .enregistrerGeneralisations(moteur: _moteur, comptes: {'lieu.1': 1});
      await j.enregistrerRefusSecrets(moteur: _moteur, nombre: 1);
      expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
      expect([for (final e in sink.entries) e.version], [2, 3, 2]);
      final relu = [
        for (final e in sink.entries)
          AuditEntry.fromJson(
              jsonDecode(e.toCanonicalJson()) as Map<String, Object?>)
      ];
      expect(AuditVerifier.verify(relu), isA<AuditIntact>());
    });

    test('un échec d\'écriture n\'avance pas la chaîne', () async {
      final j = JournalAudit(sink: _Casse(), horloge: _horloge);
      await expectLater(
          j.enregistrerGeneralisations(moteur: _moteur, comptes: {'age.1': 1}),
          throwsStateError);
      expect(j.derniere, isNull);
    });
  });

  group('sorties : JSON, texte, AIPD, rapport DPO', () {
    List<AuditEntry> journal(int lieu1, int age2) {
      final sink = InMemoryAuditSink();
      final j = JournalAudit(sink: sink, horloge: _horloge);
      // Écriture synchrone pour le test : on enchaîne à la main.
      AuditEntry? prev;
      final out = <AuditEntry>[];
      void ajoute(AuditOp op, Map<String, int> c) {
        prev = AuditChain.next(
            previous: prev, at: _horloge(), engine: _moteur, op: op, counts: c);
        out.add(prev!);
      }

      for (var i = 0; i < 6; i++) {
        ajoute(AuditOp.redact, {'nir': 1, 'nom': 2});
      }
      ajoute(AuditOp.generalisation,
          {if (lieu1 > 0) 'lieu.1': lieu1, if (age2 > 0) 'age.2': age2});
      ajoute(AuditOp.generalisation, {'lieu.1': 1});
      j.hashCode; // le journal n'est pas utilisé ici, seulement la forme
      return out;
    }

    test('les quatre sorties montrent le compte, jamais une valeur', () {
      final x = AuditExporter.agrege(journal(7, 6), seuil: 5);
      expect(x.parOperation['generalisation'], isNotNull);
      expect(x.generalisations['lieu.1'], 8);
      expect(x.generalisations['age.2'], 6);
      // Les généralisations ne se mélangent pas aux entités détectées.
      expect(x.entites.keys, isNot(contains('lieu.1')));
      expect(x.typesNonReconnus, 0);
      final json = jsonEncode(x.toJson());
      expect(json, contains('"generalisations":{"lieu.1":8,"age.2":6}'));
      expect(x.toTexte(), contains('lieu.1 : 8'));
      expect(AipdRendu.markdown(x), contains('lieu.1 : 8'));
      expect(AipdRendu.texte(x), contains('age.2 : 6'));
      expect(RapportDpo.html(x), contains('lieu.1'));
      expect(RapportDpo.html(x), contains('Généralisations appliquées'));
    });

    test('faible effectif : « moins de 5 » comme pour les entités', () {
      final x = AuditExporter.agrege(journal(1, 2), seuil: 5);
      expect(x.generalisations['age.2'], 'moins de 5');
      expect(x.toTexte(), contains('age.2 : moins de 5'));
    });

    test('sans généralisation : aucune ligne nouvelle, sorties inchangées', () {
      final sink = <AuditEntry>[];
      AuditEntry? prev;
      for (var i = 0; i < 6; i++) {
        prev = AuditChain.next(
            previous: prev,
            at: _horloge(),
            engine: _moteur,
            op: AuditOp.redact,
            counts: {'nir': 1});
        sink.add(prev);
      }
      final x = AuditExporter.agrege(sink, seuil: 5);
      expect(x.generalisations, isEmpty);
      expect(jsonEncode(x.toJson()), isNot(contains('generalisations')));
      expect(x.toTexte(), isNot(contains('Généralisations')));
      expect(AipdRendu.markdown(x), isNot(contains('Généralisations')));
      expect(RapportDpo.html(x), isNot(contains('Généralisations')));
    });

    test('une entrée ne contient ni texte, ni position, ni valeur', () {
      final e = AuditChain.next(
          at: _horloge(),
          engine: _moteur,
          op: AuditOp.generalisation,
          counts: {'lieu.1': 1, 'age.1': 1});
      final json = e.toCanonicalJson();
      expect(e.toJson().keys.toSet(), {
        'v', 'seq', 'ts', 'engine', 'op', 'counts', 'reason', 'prev', 'hash' //
      });
      expect(json, isNot(contains('Thionville')));
      expect(json, isNot(contains('57')));
      expect(
          RegExp(r'"(start|end|position|value|text)"').hasMatch(json), isFalse);
    });
  });
}

final class _Casse implements AuditSink {
  @override
  Future<void> append(AuditEntry entry) async =>
      throw StateError('stockage indisponible');
}
