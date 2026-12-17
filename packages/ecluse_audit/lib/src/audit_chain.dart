import 'package:ecluse_core/ecluse_core.dart';

import 'audit_entry.dart';

/// Fabrique les entrées successives du journal. **Sans état** : la
/// dernière entrée (`seq`, `hash`) est fournie par l'application, qui est
/// seule à stocker quoi que ce soit.
abstract final class AuditChain {
  /// Caractères admis dans [AuditEntry.engine] : de quoi écrire
  /// `ecluse_core 0.1.0 [nir,iban]`, rien qui permette d'y glisser une
  /// phrase, un chemin ou un identifiant (la forme est contrôlée, pas
  /// seulement la longueur).
  static final RegExp _engineShape = RegExp(r'^[A-Za-z0-9_.,+\- \[\]]{1,200}$');

  /// Forme stricte d'un moteur (P2-651, constat 1 de P2-644) : celle que
  /// construit `Ecluse.descriptionMoteur`, soit `paquet version [noms]` avec
  /// des noms de [FormesAudit.detecteursConnus] seulement, ou
  /// `paquet version [N detecteurs]`. La forme [_engineShape] seule laisse
  /// passer un nom de 13 chiffres (un NIR) : un nom fourni par l'application
  /// est un texte libre, il ne s'écrit jamais dans une entrée.
  static bool _moteurAdmis(String engine) {
    final a = FormesAudit.moteurAnalyse(engine);
    return a != null && a.noms.every(FormesAudit.detecteursConnus.contains);
  }

  /// Borne haute d'un compte par entrée (voir [auditCompteMaximal]).
  static const int compteMaximal = auditCompteMaximal;

  /// Entrée suivant [previous] (`null` pour la première).
  ///
  /// [at] est converti en UTC et tronqué à la minute. Lève [ArgumentError]
  /// si [engine] est mal formé, si [counts] contient un type inconnu, un
  /// compte négatif ou un compte au-dessus de [compteMaximal], si [reason] est incohérent avec [op] (obligatoire pour
  /// `ingestRefused`, interdit sinon), ou si un `secretsRefused` porte
  /// autre chose qu'un compte de `secret` d'au moins 1, ou un `apercuRefus`
  /// aucun compte.
  static AuditEntry next({
    AuditEntry? previous,
    required DateTime at,
    required String engine,
    required AuditOp op,
    Map<String, int> counts = const {},
    AuditReason? reason,
  }) {
    if (!_engineShape.hasMatch(engine)) {
      // Aucun message ne reprend une valeur reçue (P2-423) : ArgumentError.value
      // l'écrirait dans son toString.
      throw ArgumentError('engine : forme non admise');
    }
    if (!_moteurAdmis(engine)) {
      throw ArgumentError('engine : nom de détecteur non admis');
    }
    final knownTypes = op == AuditOp.generalisation
        ? FormesAudit.generalisationsConnues
        : EntityType.values.map((t) => t.name).toSet();
    for (final e in counts.entries) {
      if (!knownTypes.contains(e.key)) {
        throw ArgumentError(op == AuditOp.generalisation
            ? 'counts : généralisation inconnue'
            : 'counts : type d\'entité inconnu');
      }
      if (e.value < 0) throw ArgumentError('counts : compte négatif');
      if (e.value > compteMaximal) {
        throw ArgumentError('counts : compte au-dessus de la borne');
      }
    }
    if (op == AuditOp.ingestRefused && reason == null) {
      throw ArgumentError.value(reason, 'reason', 'requis pour ingest_refused');
    }
    if (op != AuditOp.ingestRefused && reason != null) {
      throw ArgumentError.value(reason, 'reason', 'interdit pour ${op.wire}');
    }

    // Les comptes nuls sont omis : une seule écriture canonique par contenu.
    final cleaned = <String, int>{
      for (final e in counts.entries)
        if (e.value > 0) e.key: e.value,
    };
    final secretSeul =
        cleaned.length == 1 && cleaned.containsKey(EntityType.secret.name);
    if (op == AuditOp.secretsRefused && !secretSeul) {
      throw ArgumentError('counts : un compte de secret requis');
    }
    if (op == AuditOp.generalisation && cleaned.isEmpty) {
      throw ArgumentError('counts : au moins une généralisation requise');
    }
    if (op == AuditOp.apercuRefus && cleaned.isEmpty) {
      throw ArgumentError('counts : au moins un refus requis');
    }
    final version = switch (op) {
      AuditOp.apercuRefus => 4,
      AuditOp.generalisation => 3,
      _ => auditSchemaVersionBase,
    };
    final hashable = AuditEntry(
      version: version,
      seq: previous == null ? 0 : previous.seq + 1,
      ts: _minuteStamp(at),
      engine: engine,
      op: op,
      counts: Map.unmodifiable(cleaned),
      reason: reason,
      prev: previous?.hash ?? auditGenesisHash,
      hash: '',
    );
    return AuditEntry(
      version: version,
      seq: hashable.seq,
      ts: hashable.ts,
      engine: engine,
      op: op,
      counts: hashable.counts,
      reason: reason,
      prev: hashable.prev,
      hash: hashable.computeHash(),
    );
  }

  /// Comptes par type à partir des entités détectées : uniquement des
  /// nombres, ni valeur, ni position, ni longueur.
  static Map<String, int> countsOf(Iterable<DetectedEntity> entities) {
    final counts = <String, int>{};
    for (final e in entities) {
      counts.update(e.type.name, (n) => n + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  /// `AAAA-MM-JJThh:mm:00Z`, UTC, secondes forcées à zéro.
  static String _minuteStamp(DateTime at) {
    final u = at.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year.toString().padLeft(4, '0')}-${two(u.month)}-${two(u.day)}'
        'T${two(u.hour)}:${two(u.minute)}:00Z';
  }
}
