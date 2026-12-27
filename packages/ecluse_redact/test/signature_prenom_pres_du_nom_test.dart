// P2-1437 (fiche 3 de P2-1387) : le prénom hors des listes, près d'un nom en
// capitales, en signature. Noms, prénoms et numéros inventés.
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _noms = ['QUORVALEC', 'BRISVONEC', 'ZAVRILLEC', 'MORVAUDRON'];
const _prenoms = ['Ouandrine', 'Soazelig', 'Zorvaline', 'Tibalde'];
const _coordonnees = [
  '06 39 98 00 01',
  '06 39 98 00 01\n12 rue des Lilas',
  '12 rue des Lilas\n25000 Besançon',
  'Cabinet des Tilleuls\n70000 Vesoul',
];

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  test('nom puis prénom au-dessus d\'un téléphone : les deux masqués',
      () async {
    for (var i = 0; i < _noms.length; i++) {
      final s = await _masque(
          'Cordialement,\n\n${_noms[i]}\n${_prenoms[i]}\n${_coordonnees[i % 2]}');
      expect(s, isNot(contains(_noms[i])));
      expect(s, isNot(contains(_prenoms[i])));
    }
  });

  test('prénom puis nom au-dessus d\'un téléphone : les deux masqués',
      () async {
    for (var i = 0; i < _noms.length; i++) {
      final s = await _masque(
          '-- \n${_prenoms[i]}\n${_noms[i]}\n${_coordonnees[i % 2]}');
      expect(s, isNot(contains(_noms[i])));
      expect(s, isNot(contains(_prenoms[i])));
    }
  });

  test('les positions sont celles du prénom et du nom', () async {
    const t = 'Bonne journée.\n\nQUORVALEC\nOuandrine\n06 39 98 00 01';
    final r = await Ecluse.redact(t);
    final noms = [
      for (final e in r.entities)
        if (e.type == EntityType.nom) t.substring(e.start, e.end)
    ];
    expect(noms, containsAll(['QUORVALEC', 'Ouandrine']));
  });

  test('« SERVICE puis Accueil » et les mots de service restent lisibles',
      () async {
    for (final (a, b) in [
      ('SERVICE', 'Accueil'),
      ('MAIRIE', 'Nord'),
      ('CABINET', 'Orientation'),
      ('SECRÉTARIAT', 'Social'),
      ('MENU', 'Réservations'),
    ]) {
      for (final t in [
        '$a\n$b\n06 39 98 00 01',
        '$b\n$a\n06 39 98 00 01',
      ]) {
        expect(await _masque(t), contains(b), reason: t);
      }
    }
  });

  test('sans téléphone juste dessous, un en-tête reste lisible', () async {
    final s = await _masque(
        '--\nQUORVALEC\nOuandrine\n12 rue des Lilas\n25000 Besançon');
    expect(s, contains('Ouandrine'));
  });
}
