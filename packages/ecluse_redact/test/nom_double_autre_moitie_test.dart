/// P2-1865 (décision 420) : après « M. Dorvik-Kermel dort. », « Vu
/// Dorvik-Lemel » laissait « -Lemel » en clair : la moitié apprise passait
/// devant la lecture du nom entier. Noms inventés.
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

/// (forme, établissement du nom, phrase suivante, moitié à ne pas voir).
(String, String, String) forme(String f, String a, String b, String c) =>
    switch (f) {
      'une faute' => (
          'Mme Julie $a-$c${c[c.length - 1]} est là.',
          'Vu $a-$c ce matin.',
          c
        ),
      'autre moitié droite' => ('M. $a-$b dort.', 'Vu $a-$c ce matin.', c),
      'autre moitié gauche' => ('M. $a-$b dort.', 'Vu $c-$a ce matin.', c),
      'capitales' => (
          'M. $a-$b dort.',
          'VU ${a.toUpperCase()}-${c.toUpperCase()} CE MATIN.',
          c.toUpperCase()
        ),
      'liste' => (
          'Résidents :\n- $a-$b Julie\n',
          'Vu $a-$c ce matin.',
          c,
        ),
      _ => ('M. $a-$b dort.', 'Vu $a–$c ce matin.', c),
    };

Future<String> _masque(String t, Dossier d) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

void main() {
  for (final f in const [
    'une faute',
    'autre moitié droite',
    'autre moitié gauche',
    'capitales',
    'liste',
    'demi-cadratin',
  ]) {
    test('$f : 0 moitié en clair sur 200', () async {
      final fuites = <int>[];
      for (var i = 0; i < 200; i++) {
        final (etablit, suite, moitie) =
            forme(f, noms[i], noms[(i + 67) % 200], noms[(i + 131) % 200]);
        final d = Dossier();
        await _masque(etablit, d);
        final r = await Ecluse.redact(suite, dossier: d);
        if (r.maskedText.contains(moitie) ||
            Ecluse.restore(r.maskedText, r.mapping) != suite) {
          fuites.add(i);
        }
      }
      expect(fuites, isEmpty);
    });
  }

  test('le mot collé n\'est pas appris', () async {
    final d = Dossier();
    await _masque('M. Dorvik-Kermel dort.', d);
    await _masque('Vu Dorvik-Lemel ce matin.', d);
    expect(await _masque('Lemel est noté.', d), 'Lemel est noté.');
  });

  test('saints, communes, jours : rien de plus', () async {
    final d = Dossier();
    await _masque('M. Drouvier-Kermel dort.', d);
    for (final (phrase, reste) in const [
      ('Sortie à Saint-Drouvier.', 'Saint-'),
      ('Vu Drouvier-Lundi.', '-Lundi'),
      ('Vu Drouvier-pêcheur.', '-pêcheur'),
    ]) {
      expect(await _masque(phrase, d), contains(reste), reason: phrase);
    }
  });
}
