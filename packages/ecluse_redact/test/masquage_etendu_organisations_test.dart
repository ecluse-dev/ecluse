/// P2-1025 (`agent/specs/P2-1019.md`, tâche D) : masquage étendu des
/// organisations, éteint par défaut. Tout est inventé.
library;

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _orga = {FamilleEtendue.organisations};

Future<RedactResult> _masque(String texte,
    [Set<FamilleEtendue> etendu = _orga]) async {
  final r = await Ecluse.redact(texte, etendu: etendu);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte,
      reason: 'restauration inexacte');
  return r;
}

Iterable<String> _noms(String texte) =>
    const OrganisationDetector().detect(texte).map((e) => e.value);

void main() {
  group('collées à une forme juridique', () {
    for (final (texte, nom) in const [
      ('Devis de la SARL Brumelac reçu.', 'Brumelac'),
      ('La SCI Les Tourbelles augmente le loyer.', 'Les Tourbelles'),
      ('Contrat signé avec Vigilorme SAS hier.', 'Vigilorme'),
      ('Appel de Toitures Brumelac EURL demain.', 'Toitures Brumelac'),
      ('IMPAYÉ DE LA SARL BRUMELAC.', 'BRUMELAC'),
      ('La SNC « Brumelac » ferme.', 'Brumelac'),
    ]) {
      test('$texte → $nom', () => expect(_noms(texte), contains(nom)));
    }
  });

  group('laissés', () {
    for (final texte in const [
      'SA FILLE PASSE DEMAIN.',
      'La société Coopérative intéresse l\'équipe.',
      'Il rejoint le groupe Cuisine.',
      'Le SAS d\'entrée est fermé.',
      'Nous verrons la SCI demain.',
      'Envoyé à Brumelac ce matin.',
    ]) {
      test(texte, () => expect(_noms(texte), isEmpty));
    }
  });

  test('jeton [ORGANISATION_1] et restauration exacte', () async {
    final r = await _masque('Devis de la SARL Brumelac reçu.');
    expect(r.maskedText, 'Devis de la SARL [ORGANISATION_1] reçu.');
  });

  test('option éteinte : rien de masqué', () async {
    final r = await _masque('Devis de la SARL Brumelac reçu.', const {});
    expect(r.entities.where((e) => e.type == EntityType.organisation), isEmpty);
  });

  test('un « [ORGANISATION_1] » déjà écrit ne reçoit pas le même jeton',
      () async {
    final r = await _masque('Modèle [ORGANISATION_1] ; SARL Brumelac.');
    expect(r.maskedText, isNot(contains('[ORGANISATION_1] ;')));
    expect(r.maskedText, contains('[ORGANISATION_'));
  });

  test('le journal d\'audit porte le type et reste intact', () async {
    final sink = InMemoryAuditSink();
    final journal =
        JournalAudit(sink: sink, horloge: () => DateTime.utc(2026, 12, 23));
    await Ecluse.redact('SARL Brumelac.', etendu: _orga, journal: journal);
    expect(sink.entries.single.counts, {'organisation': 1});
    expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
  });

  test('longues listes : le temps reste borné', () {
    final chrono = Stopwatch()..start();
    _noms('Alpha Beta SARL Gamma ' * 3000);
    _noms('${'A-' * 20000} SA');
    expect(chrono.elapsed, lessThan(const Duration(seconds: 3)));
  });
}
