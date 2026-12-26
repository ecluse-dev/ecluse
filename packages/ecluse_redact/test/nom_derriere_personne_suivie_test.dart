import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Relevé de l'agent E (25 décembre) : « La patiente Quorvaux dort » laissait
/// le nom en clair, 200 fois sur 200.
void main() {
  const personnes = [
    'Patient', 'Patiente', 'La patiente', 'le patient', 'Résident', //
    'La résidente', 'Usager', 'Usagère', 'Bénéficiaire', 'Résidents',
  ];

  test('le nom derrière une personne suivie est masqué et restauré', () async {
    for (final p in personnes) {
      for (final nom in ['Quorvaux', 'Zavrillec', 'El Drouvane', 'QUORVAUX']) {
        final t = '$p $nom vu ce matin.';
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains(nom.split(' ').last)), reason: t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('le nom est repris seul, dans le texte et la pièce suivante', () async {
    final d = Dossier();
    final un = await Ecluse.redact(
        'La résidente Quorvaux dort. Quorvaux a mangé.',
        dossier: d);
    expect(un.maskedText, isNot(contains('Quorvaux')));
    final deux = await Ecluse.redact('Quorvaux a mangé.', dossier: d);
    expect(deux.maskedText, isNot(contains('Quorvaux')));
  });

  test('un état ou un qualificatif reste lisible', () async {
    for (final t in [
      'Résidente Agitée ce soir.',
      'Usager Absent ce jour.',
      'Résident Alzheimer en chambre 4.',
      'Résidente Diabétique sous insuline.',
      'Bénéficiaire Concerné par la mesure.',
      'La patiente dort.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
  });
}
