/// P2-1893 (décision 422) : dans un seul texte, « M. Dorvik-Kermel dort. Vu
/// Dorvik-Lemel ce matin. » laissait le second nom en clair. Noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _debuts = [
  'Dorv', 'Kerm', 'Brin', 'Zelg', 'Quorv', 'Talv', 'Marv', 'Vorz', 'Balz',
  'Pelv', //
];
const _fins = [
  'ik', 'el', 'enec', 'of', 'aux', 'imbert', 'ezin', 'ec', 'uc', 'andre', //
  'ot', 'ac', 'ignon', 'evel', 'ouarn', 'elec', 'imer', 'oudec', 'anic', 'iau',
];
final noms = [
  for (final d in _debuts)
    for (final f in _fins) '$d$f'
];

/// (texte, moitié à ne pas voir).
(String, String) forme(String f, String a, String b, String c) => switch (f) {
      'autre moitié droite' => ('M. $a-$b dort. Vu $a-$c ce matin.', c),
      'autre moitié gauche' => ('M. $a-$b dort. Vu $c-$a ce matin.', c),
      'capitales' => (
          'M. $a-$b dort. VU ${a.toUpperCase()}-${c.toUpperCase()} CE MATIN.',
          c.toUpperCase()
        ),
      'liste' => ('Résidents :\n- $a-$b Julie\n\nVu $a-$c ce matin.', c),
      _ => ('M. $a-$b dort. Vu $a–$c ce matin.', c),
    };

void main() {
  for (final f in const [
    'autre moitié droite',
    'autre moitié gauche',
    'capitales',
    'liste',
    'demi-cadratin',
  ]) {
    test('$f : 0 moitié en clair sur 200', () async {
      final fuites = <int>[];
      for (var i = 0; i < 200; i++) {
        final (texte, moitie) =
            forme(f, noms[i], noms[(i + 67) % 200], noms[(i + 131) % 200]);
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(moitie) ||
            Ecluse.restore(r.maskedText, r.mapping) != texte) {
          fuites.add(i);
        }
      }
      expect(fuites, isEmpty);
    });
  }

  test('rien de plus n\'est appris par le dossier', () async {
    final d = Dossier();
    await Ecluse.redact('M. Dorvik-Kermel dort. Vu Dorvik-Lemel ce matin.',
        dossier: d);
    expect((await Ecluse.redact('Lemel est noté.', dossier: d)).maskedText,
        'Lemel est noté.');
  });

  test('saints, jours, mots courants, adresses : laissés tels quels', () async {
    for (final reste in const [
      'Saint-Drouvier',
      'Drouvier-Lundi',
      'Drouvier-pêcheur',
      'Drouvier-Mère',
      'Lemel-Talnek',
      'jean.Drouvier-Lemel@exemple.fr',
    ]) {
      final r = await Ecluse.redact('M. Drouvier-Kermel dort. Vu $reste.');
      if (reste.contains('@')) {
        expect(r.maskedText, isNot(contains('Lemel')), reason: reste);
      } else {
        expect(r.maskedText, contains(reste), reason: reste);
      }
    }
  });
}
