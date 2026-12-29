import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1668 (mesure `agent/specs/P2-1658.md`) : « BP 525 » et « CS 40001 »
/// restaient en clair devant une commune masquée.
void main() {
  test('la boîte postale part avec l’adresse', () async {
    for (final bp in [
      'BP 525',
      'B.P. 525',
      'CS 40001',
      'Boîte postale 525',
      'boite postale 525',
      'TSA 40001',
    ]) {
      for (final t in [
        'Adresse : $bp, 25000 Besançon.',
        '$bp 25000 Besançon',
        'Écrire à la mairie,\n$bp – 25000 Besançon',
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains(bp.split(' ').last)), reason: t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('sans code postal derrière, rien ne change', () async {
    for (final t in [
      'La BP est à 12 mmHg.',
      'CS de garde : 3 appels.',
      'Lot BP 525 reçu.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t, reason: t);
    }
  });
}
