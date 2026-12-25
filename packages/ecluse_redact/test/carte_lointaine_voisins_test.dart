import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1092, règle 1 : la lecture à distance prenait le début de la donnée
// voisine (téléphone, SIREN, voie, commune, date). Numéros fabriqués.

String _luhn(String debut, int n, Random alea) {
  final d = [...debut.codeUnits.map((c) => c - 48)];
  while (d.length < n - 1) {
    d.add(alea.nextInt(10));
  }
  var somme = 0;
  for (var i = 0; i < d.length; i++) {
    var v = d[d.length - 1 - i];
    if (i.isEven) v = v * 2 > 9 ? v * 2 - 9 : v * 2;
    somme += v;
  }
  d.add((10 - somme % 10) % 10);
  return d.join();
}

String _paquets(String s, List<int> tailles) {
  var i = 0;
  return [for (final t in tailles) s.substring(i, i += t)].join(' ');
}

// (préfixe, longueur, groupes)
const _cartes = [
  ('4', 16, [4, 4, 4, 4]),
  ('4', 16, [3, 5, 2, 6]),
  ('37', 15, [4, 6, 5]),
  ('4', 13, [13]),
  ('6304', 19, [4, 4, 4, 4, 3]),
];

const _libelles = [
  'Visa : ',
  'Amex ',
  'Mastercard : ',
  'Carte bancaire : ',
  'Carte de crédit ',
  'Credit card: ',
];

// Voisin, et le type attendu de son jeton (null : reste lisible).
const _voisins = [
  (' 06 39 98 41 27', 'TELEPHONE'),
  ('\n06 39 98 41 27', 'TELEPHONE'),
  (' 732 829 320 00074', 'SIREN'),
  (' 12 rue des Lilas', 'ADRESSE'),
  ('\n25000 Besançon', 'ADRESSE'),
  ('', null),
];

void main() {
  test('200 cartes × 6 libellés : aucun chiffre en clair, voisin entier',
      () async {
    final alea = Random(1092);
    var clair = 0;
    var amputes = 0;
    for (var i = 0; i < 200; i++) {
      final (prefixe, n, groupes) = _cartes[i % _cartes.length];
      final carte = _paquets(_luhn(prefixe, n, alea), groupes);
      for (final (j, libelle) in _libelles.indexed) {
        final (voisin, type) = _voisins[(i + j) % _voisins.length];
        final r = await Ecluse.redact('$libelle$carte$voisin');
        final sans = r.maskedText.replaceAll(RegExp(r'\[[A-Z_]+\d+\]'), '');
        final seul = await Ecluse.redact('x$voisin');
        final attendu = seul.maskedText.substring(1);
        // Le voisin sort comme s'il était seul.
        if (type != null && !r.maskedText.contains(attendu.trim())) {
          final jeton = RegExp('\\[${type}_\\d+\\]');
          if (!jeton.hasMatch(r.maskedText)) amputes++;
        }
        if (sans.contains(carte.split(' ').last)) clair++;
        if (RegExp(r'\[CARTE_BANCAIRE_1\]').hasMatch(r.maskedText) == false) {
          clair++;
        }
      }
    }
    expect((clair: clair, amputes: amputes), (clair: 0, amputes: 0));
  });

  test('la valeur du jeton est la carte, rien de plus', () async {
    final alea = Random(2092);
    var defauts = 0;
    for (var i = 0; i < 200; i++) {
      final (prefixe, n, groupes) = _cartes[i % _cartes.length];
      final carte = _paquets(_luhn(prefixe, n, alea), groupes);
      for (final (voisin, _) in _voisins) {
        // Hors sujet : par hasard, carte et voisin forment un NIR à clé juste.
        if (const NirDetector().detect('$carte$voisin').isNotEmpty) continue;
        final r = await Ecluse.redact('Visa : $carte$voisin');
        final valeurs = [
          for (final e in r.entities)
            if (e.type == EntityType.carteBancaire) e.value
        ];
        if (valeurs.length != 1 || valeurs.single != carte) defauts++;
      }
    }
    expect(defauts, 0);
  });

  test('deux téléphones ne font pas une carte', () async {
    final r = await Ecluse.redact('Visa : 06 39 98 41 27 07 00 55 82 19');
    expect(r.maskedText, 'Visa : [TELEPHONE_1] [TELEPHONE_2]');
  });

  test('une date devant la carte ne la coupe pas', () async {
    final r = await Ecluse.redact('Visa née le 12 03 1985 416 79840 58 208030');
    expect(r.maskedText, endsWith('[CARTE_BANCAIRE_1]'));
    expect(r.maskedText, isNot(contains('208030')));
  });
}
