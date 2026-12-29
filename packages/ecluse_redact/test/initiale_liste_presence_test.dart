import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1699 (mesure `agent/specs/P2-1648.md`) : « Présents : ZELGOF J,
/// QUORVAUX M » restait entière en clair.
void main() {
  test('nom en capitales puis initiale, en liste de présence', () async {
    for (final t in [
      'Présents : ZELGOF J, QUORVAUX M',
      'Présentes : ZELGOF J et QUORVAUX M.',
      'Excusés : ZELGOF J (maire) ; QUORVAUX M',
      'Compte rendu de la réunion.\n- Présents : ZELGOF J, QUORVAUX M\nRAS',
      'Participants : LE ZELGOF J, QUORVAUX M.-P.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('ZELGOF')), reason: t);
      expect(r.maskedText, isNot(contains('QUORVAUX')), reason: t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('un classement reste lisible', () async {
    for (final t in [
      'Présents : GROUPE B, BAT C',
      'Présents : HEPATITE B',
      'Présents : RAS J',
      'Absents : LITS B, DRAPS C',
      'Présents : IDE N, ASH M',
      'Germes présents : ECOLI A',
      'Matériel : ZELGOF J',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t, reason: t);
    }
  });
}
