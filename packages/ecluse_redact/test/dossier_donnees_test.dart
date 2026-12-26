import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1253 : un nom masqué dans un JSON, un SQL, un HL7, un FHIR ou une adresse
/// électronique partait en clair dans la pièce suivante du dossier (mesure
/// P2-1245 : 100 noms sur 100). Noms inventés.
void main() {
  const voies = {
    'JSON': '{"nom": "Quorvaux", "prenom": "Odile", "chambre": 12}',
    'SQL': 'INSERT INTO patients (nom, prenom) VALUES '
        "('Quorvaux', 'Odile');",
    'HL7': 'MSH|^~\\&|APP|FAC|||202612260800||ADT^A01|1|P|2.5\n'
        'PID|1||12345||QUORVAUX^ODILE',
    'FHIR': '{"resourceType": "Patient", '
        '"name": [{"family": "Quorvaux", "given": ["Odile"]}]}',
    'adresse': 'Écrire à odile.quorvaux@example.org pour la visite.',
  };
  for (final MapEntry(key: voie, value: piece) in voies.entries) {
    for (final suite in ['Vu Quorvaux ce matin.', 'QUORVAUX DORT.']) {
      test('$voie puis « $suite »', () async {
        final dossier = Dossier();
        await Ecluse.redact(piece, dossier: dossier);
        final r = await Ecluse.redact(suite, dossier: dossier);
        expect(r.maskedText.toLowerCase(), isNot(contains('quorvaux')),
            reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), suite);
      });
    }
  }

  // Ce qui ne doit pas suivre le dossier : un produit, un mot de service, une
  // moitié d'adresse qui est un prénom, un domaine.
  const intacts = [
    ('{"nom": "Ventoline", "dosage": "100"}', 'Ventoline donnée ce matin.'),
    ('{"name": "Ecluse", "version": "1"}', 'Ecluse est installée.'),
    (
      "INSERT INTO produits (nom, prix) VALUES ('Morphine', 3);",
      'Morphine à 8 h.'
    ),
    ('Écrire à contact.technique@example.org.', 'Technique à voir.'),
    ('Écrire à marie.claire@example.org.', 'Claire est venue.'),
    ('Écrire à odile.compta@example.org.', 'Compta fermée.'),
    ('Écrire à odile.hopital@example.org.', 'Hopital complet.'),
    ('Écrire à odile.quorvaux@example.org.', 'Example à voir.'),
  ];
  for (final (piece, suite) in intacts) {
    test('non repris : $suite', () async {
      final dossier = Dossier();
      await Ecluse.redact(piece, dossier: dossier);
      final r = await Ecluse.redact(suite, dossier: dossier);
      // La pièce est lue comme si elle était seule.
      expect(r.maskedText, (await Ecluse.redact(suite)).maskedText);
    });
  }
}
