import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1575 : « 12-mars-1950 » derrière un libellé de naissance. Chemin mesuré :
/// `Ecluse.redact`. Dates inventées.
void main() {
  const mois = [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', //
    'septembre', 'octobre', 'novembre', 'décembre', 'janv.', 'févr', 'avr.',
    'juil', 'sept.', 'sept', 'oct', 'nov.', 'déc.', 'MARS', 'FÉVRIER',
  ];
  const presentations = [
    ('Le résident, né le ', ', dort bien.'),
    ('DDN : ', '\nChambre 12'),
    ('Chambre\tNaissance\tRégime\n12\t', '\tnormal'),
  ];

  test('mois entre tirets : masqué derrière un libellé, restauré', () async {
    for (final m in mois) {
      for (final date in ['12-$m-1950', '1er-$m-50', '3\u2011$m\u20111948']) {
        for (final (avant, apres) in presentations) {
          final texte = '$avant$date$apres';
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, '$avant[DATE_NAISSANCE_1]$apres', reason: texte);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
      }
    }
  });

  test('sans libellé : inchangé', () async {
    for (final texte in [
      'À noter : 12-mars-1950 puis la suite.',
      '12-mars-1950',
      'Réunion du 12-sept-2026 en salle 3.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

  test('ni une plage de jours ni un mot à tiret ne passent pour une date',
      () async {
    for (final texte in [
      'DDN : 12-marsouin-1950',
      'Né le 12-mars-19500',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}
