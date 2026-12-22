import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-911 : « 87, rue X à Ville », lieu-dit ou hameau, « résidence …, bât. C ».
// Noms de voies et de lieux inventés par syllabes, graine 42, 200 cas par
// forme. Les communes sont des noms publics du référentiel.

const _syllabes = [
  'vas', 'seur', 'per', 'rot', 'bril', 'mon', 'tal', 'gue', 'dru', 'pon', //
  'lac', 'vin',
];

const _communes = [
  'Vesoul', 'Belfort', 'Lure', 'Héricourt', 'Gray', 'Luxeuil-les-Bains', //
  'Dole', 'Pontarlier', 'Montbéliard', 'Saint-Loup-sur-Semouse',
];

typedef _Cas = ({String texte, List<String> sensibles});

Future<int> _enClair(_Cas Function(String mot, String ville) modele) async {
  final r = Random(42);
  String mot() {
    final m = '${_syllabes[r.nextInt(_syllabes.length)]}'
        '${_syllabes[r.nextInt(_syllabes.length)]}';
    return '${m[0].toUpperCase()}${m.substring(1)}';
  }

  var clair = 0;
  for (var i = 0; i < 200; i++) {
    final cas = modele(mot(), _communes[r.nextInt(_communes.length)]);
    final res = await Ecluse.redact(cas.texte);
    if (cas.sensibles.any(res.maskedText.contains)) clair++;
    expect(Ecluse.restore(res.maskedText, res.mapping), cas.texte);
  }
  return clair;
}

void main() {
  final formes = <String, _Cas Function(String, String)>{
    'n, rue X à Ville': (m, v) => (
          texte: 'Elle habite 87, rue des $m à $v depuis mars.',
          sensibles: [m, v],
        ),
    'n rue X, à Ville': (m, v) => (
          texte: 'Domicile : 4 avenue $m, à $v.',
          sensibles: [m, v],
        ),
    'voie en minuscules à Ville': (m, v) => (
          texte: 'Domicile : 87, rue des vieilles ${m.toLowerCase()} à $v.',
          sensibles: [m.toLowerCase(), v],
        ),
    'lieu-dit': (m, v) => (
          texte: 'Il vit au lieu-dit Les $m Rouges.',
          sensibles: [m, 'Rouges'],
        ),
    'lieu-dit entre guillemets, Ville': (m, v) => (
          texte: 'Adresse : Lieu-dit « Le $m Neuf », $v',
          sensibles: [m, 'Neuf', v],
        ),
    'hameau': (m, v) => (
          texte: 'Il habite au hameau des $m.',
          sensibles: [m],
        ),
    'hameau de la X, à Ville': (m, v) => (
          texte: 'Il habite le hameau de la $m, à $v.',
          sensibles: [m, v],
        ),
    'résidence, bât. C': (m, v) => (
          texte: 'Elle loge résidence $m, bât. C, depuis mars.',
          sensibles: ['bât. C'],
        ),
    'résidence, bâtiment, appartement, à Ville': (m, v) => (
          texte: 'Résidence Les $m, bâtiment B, appartement 12, à $v',
          sensibles: ['bâtiment B', 'appartement 12', v],
        ),
  };

  group('en clair sur 200', () {
    for (final MapEntry(key: nom, value: modele) in formes.entries) {
      test(nom, () async => expect(await _enClair(modele), 0));
    }
  });

  group('jamais un patronyme à moitié', () {
    for (final (texte, patronyme) in [
      ('Au hameau des Buis Solène.Vasperlac@exemple.fr', 'Vasperlac'),
      ('Au hameau des Buis Solène+Vasperlac@exemple.fr', 'Vasperlac'),
      ('Au lieu-dit Les Granges Marie Vasperlac', 'Vasperlac'),
      ('Au hameau de Jean Vasperlac Brilmon', 'Brilmon'),
      ('Hameau Paul CHU Martin M. Vasperlac', 'Vasperlac'),
      ('au lieu-dit CHU M. Vasperlac', 'Vasperlac'),
      ('hameau Les Buis\n87 rue des Mme Lac+Vasperlac@exemple.fr', 'Vasperlac'),
      ('12 rue de la Gare à Jean Vasperlac', 'Vasperlac'),
    ]) {
      test(texte, () async {
        expect((await Ecluse.redact(texte)).maskedText,
            isNot(contains(patronyme)));
      });
    }
  });

  group('bâtiment : jamais le début d’une autre donnée', () {
    for (final (suite, reste) in [
      ('appartement 06 39 98 41 27', '39 98'),
      ('porte 06.39.98.41.27', '39.98'),
      ('appartement C.Vasperlac@exemple.fr', 'Vasperlac'),
      ('porte M. Seurdru', 'Seurdru'),
      ('escalier M. Seurdru', 'Seurdru'),
    ]) {
      test(suite, () async {
        final texte = 'Résidence Les Tilleuls, bât. C, $suite';
        expect((await Ecluse.redact(texte)).maskedText, isNot(contains(reste)));
      });
    }
  });

  test('une date derrière « appartement » n’est pas coupée', () async {
    const texte = 'Résidence Les Tilleuls, bât. C, appartement 12/03/1950';
    expect((await Ecluse.redact(texte)).maskedText, contains('12/03/1950'));
  });

  group('témoins intacts', () {
    for (final texte in [
      'rendez-vous rue Haute à 14 h',
      'Les patients de 87 à 90 ans.',
      'Le bâtiment C est fermé.',
      'La résidence est calme, le bâtiment C aussi.',
      'Un hameau isolé, sans commerce.',
      'Le lieu-dit indiqué est introuvable.',
      'Prévoir 2 cours de français à Besançon.',
      'Il reste 1 place de stage à Dijon.',
      'Il a 3 chemins à suivre.',
    ]) {
      test(texte, () async {
        expect((await Ecluse.redact(texte)).maskedText, texte);
      });
    }
  });
}
