import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1697 (mesure `agent/specs/P2-1648.md`) : « Référent : ZELGOF J »
/// laissait le patronyme en clair.
void main() {
  const libelles = [
    'Patient', 'Résident', 'Résidente', 'Usager', 'Nom', 'Salarié', //
    'Référent', 'Contact', 'Demandeur',
  ];

  test('le patronyme en capitales devant son initiale est masqué', () async {
    for (final l in libelles) {
      for (final nom in [
        'ZELGOF J',
        'ZELGOF J.',
        'PETIT M',
        'DE ZELGOF J',
        "D'ALVOREC J",
        'ZELGOF-VAUX J-P',
      ]) {
        final t = '$l : $nom';
        final r = await Ecluse.redact(t);
        for (final mot in ['ZELGOF', 'PETIT', 'ALVOREC', 'VAUX']) {
          expect(r.maskedText, isNot(contains(mot)), reason: r.maskedText);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('une chose suivie d’une lettre reste lisible', () async {
    for (final t in [
      'Nom : GROUPE B',
      'Contact : BAT C',
      'Résultat : HEPATITE B',
      'Contact : SERVICE A',
      'Référent : DE NUIT A',
      'Demandeur : ECG A',
      'Nom : LISTE A.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t, reason: t);
    }
  });
}
