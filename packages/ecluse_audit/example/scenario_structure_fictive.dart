import 'package:ecluse_audit/ecluse_audit.dart';

/// Scénario **entièrement fictif** d'une structure médico-sociale (un foyer
/// d'accueil de quarante places, nom non donné) qui utilise Écluse pendant
/// quatre semaines (P2-640). Aucune valeur : des comptes, des types, des
/// versions et des dates inventés. Sert à produire l'exemple versionné
/// `aipd_structure_fictive.md` / `.html`, que `test/exemple_aipd_test.dart`
/// compare au rendu courant.
AuditExport exportStructureFictive() {
  final debut = DateTime.utc(2026, 11, 2, 8, 30);
  final entrees = <AuditEntry>[];
  void ajoute(AuditOp op, Map<String, int> comptes,
      {AuditReason? motif,
      String moteur = 'ecluse_core 0.1.0 [nir,iban,nom]'}) {
    entrees.add(AuditChain.next(
      previous: entrees.isEmpty ? null : entrees.last,
      at: debut.add(Duration(hours: 7 * entrees.length)),
      engine: moteur,
      op: op,
      counts: comptes,
      reason: motif,
    ));
  }

  // Notes de transmission quotidiennes : noms, dates de naissance, téléphones.
  for (var i = 0; i < 24; i++) {
    ajoute(AuditOp.redact, {'nom': 3, 'dateNaissance': 1, 'telephone': 1});
  }
  // Comptes rendus de synthèse : un NIR et parfois un IBAN.
  for (var i = 0; i < 9; i++) {
    ajoute(AuditOp.redact, {'nom': 2, 'nir': 1, if (i < 3) 'iban': 1});
  }
  // Mise à jour du moteur en cours de période (le rapport doit la montrer).
  for (var i = 0; i < 6; i++) {
    ajoute(AuditOp.redact, {'nom': 2, 'adresse': 1},
        moteur: 'ecluse_core 0.2.0 [nir,iban,nom,adresse]');
  }
  // Fichiers refusés : un scan et un document protégé.
  ajoute(AuditOp.ingestRefused, const {}, motif: AuditReason.pdfImage);
  ajoute(AuditOp.ingestRefused, const {}, motif: AuditReason.encrypted);
  return AuditExporter.agrege(entrees);
}
