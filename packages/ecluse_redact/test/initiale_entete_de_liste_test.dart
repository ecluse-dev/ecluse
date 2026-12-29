import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1695 (mesure `agent/specs/P2-1647.md`) : « Garde : J. Nom » restait en
/// clair, là où « Excusés : » masque la même écriture.
void main() {
  const entetes = [
    'Absents', 'Équipe de nuit', 'Garde', 'Astreinte', 'Chambres 1 à 5', //
    'Sortants', 'Entrants', 'À voir',
  ];

  test('chaque nom de la liste est masqué et restauré', () async {
    for (final e in entetes) {
      for (final t in [
        '$e : K. Zelgof, P. Quorvaux',
        '$e : K. Zelgof ; P. Quorvaux et S. Vabel',
        '$e :\n- K. Zelgof\n- P. Quorvaux (fièvre)\n- S. Vabel',
      ]) {
        final r = await Ecluse.redact(t);
        for (final nom in ['Zelgof', 'Quorvaux', 'Vabel']) {
          expect(r.maskedText, isNot(contains(nom)), reason: t);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('une liste lettrée, un germe et une mention restent lisibles', () async {
    for (final t in [
      'Garde : A. Gants, B. Masques, C. Charlottes',
      'Sortants :\n- A. Gants\n- B. Masques',
      'Entrants : E. Coli',
      'Astreinte : N. Néant',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t, reason: t);
    }
  });
}
