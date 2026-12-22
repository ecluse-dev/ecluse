import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-911 : « 87, rue X à Ville », avec ou sans code postal derrière la ville.
// Noms de voies inventés par syllabes, graine 42, 200 cas par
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
    for (final (nom, suite) in [
      ('Ville CP', (String v) => '$v 70000'),
      ('Ville (CP)', (String v) => '$v (70000)'),
      ('Ville, CP', (String v) => '$v, 70000'),
      ('Ville - CP', (String v) => '$v - 70000'),
    ]) ...{
      'n rue X à $nom': (m, v) => (
            texte: 'Domicile : 12 rue des $m à ${suite(v)}.',
            sensibles: [m, v, '70000'],
          ),
      'voie en minuscules à $nom': (m, v) => (
            texte: 'Domicile : 5 allée des ${m.toLowerCase()} à ${suite(v)}.',
            sensibles: [m.toLowerCase(), v, '70000'],
          ),
    },
  };

  group('en clair sur 200', () {
    for (final MapEntry(key: nom, value: modele) in formes.entries) {
      test(nom, () async => expect(await _enClair(modele), 0));
    }
  });

  group('rapport de sonde : le code postal suit la commune', () {
    for (final (texte, secrets) in [
      ('12 rue des Pontal à Gray (70100)', ['Gray', '70100']),
      ('12 rue des Pontal à Vesoul 70000', ['Vesoul', '70000']),
      ('12 rue des Pontal à Vesoul 70000.', ['Vesoul', '70000']),
      ('12 rue des Pontal à Vesoul (70000)', ['Vesoul', '70000']),
      (
        '12 rue des Pontal à Saint-Loup-sur-Semouse 70800',
        ['Semouse', '70800']
      ),
      ('12 rue des Pontal, à Lure 70200, escalier 2', ['Lure', '70200']),
      ('12 rue des vieilles forges à Héricourt 70400', ['forges', '70400']),
      ('12 rue des Pontal à Vesoul\u00A070000', ['Vesoul', '70000']),
      ('12 rue des Pontal à Vesoul, 70000.', ['Vesoul', '70000']),
      ('12 rue des Pontal à Vesoul - 70000', ['Vesoul', '70000']),
      ('8 boulevard Brilmon à Héricourt, 70400', ['Héricourt', '70400']),
      ('12 avenue Brilmon à Belfort 90000 le 12/03/1950', ['Belfort', '90000']),
      ('12 chemin Brilmon à Montbéliard (25200)', ['Montbéliard', '25200']),
      (
        'Jean Vasperlac, 12 rue des Pontal à Gray 70100, 06 39 98 41 27',
        ['Vasperlac', 'Pontal', 'Gray', '70100', '98 41']
      ),
      (
        'Mme Seurdru - 5 allée des roses à Pontarlier 25300',
        ['Seurdru', 'roses', 'Pontarlier', '25300']
      ),
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        for (final secret in secrets) {
          expect(r.maskedText, isNot(contains(secret)));
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('jamais un patronyme à moitié', () {
    for (final (texte, patronyme) in [
      ('12 rue de la Gare à Jean Vasperlac', 'Vasperlac'),
      ('12 rue des Pontal à Gray Vasperlac@exemple.fr', 'Vasperlac'),
    ]) {
      test(texte, () async {
        expect((await Ecluse.redact(texte)).maskedText,
            isNot(contains(patronyme)));
      });
    }
  });

  group('témoins intacts', () {
    for (final texte in [
      'rendez-vous rue Haute à 14 h',
      'Les patients de 87 à 90 ans.',
      'Le bâtiment C est fermé.',
      'Le code 70000 désigne Vesoul.',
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
