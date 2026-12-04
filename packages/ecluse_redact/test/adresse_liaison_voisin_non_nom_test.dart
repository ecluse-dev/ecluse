import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Une adresse qui finit sur une liaison ne prend jamais un mot qui appartient
/// à un candidat d'un autre type qui la dépasse (P2-361, décision du
/// 4 décembre, point 32).
///
/// Constat sur `main` (`Ecluse.redact`) : « 02494 BHUYS ET MORIN EN
/// Brie.Duprat@exemple.fr » donnait « [ADRESSE_1].Duprat@exemple.fr ». La
/// garde de P2-352 ne regardait que les noms et les établissements voisins ;
/// un courriel, un téléphone ou un identifiant collé après la commune était
/// coupé par l'adresse, plus longue au chevauchement. Textes synthétiques.
void main() {
  // Communes finissant sur une liaison, en capitales et en casse mixte.
  const communes = [
    '02494 BHUYS ET MORIN EN',
    '12000 LA CHAPELLE SUR',
    '12000 SAINT ERME OUTRE ET',
    '12000 VILLENEUVE LES',
    '12000 FONTAINE SOUS',
    '12000 BOURG EN',
    '12000 BEAUMONT SAINT',
    '12000 ROCHE MONT',
    '12000 VILLERS D',
    '12000 FLEURY L',
    '12000 LE SUR',
    '12000 Bourg-en',
    '12000 Bhuys et Morin en',
    '12000 Saint Erme Outre et',
  ];

  // (candidat voisin, fragments qui ne doivent plus rester en clair)
  const voisins = {
    'Brie.Duprat@exemple.fr': ['Duprat', 'exemple.fr', 'Brie.'],
    'Marie.Garnier@exemple.fr': ['Garnier', 'exemple.fr'],
    'Sophie@exemple.fr': ['exemple.fr', 'Sophie'],
    'Brie.Duprat@Exemple.FR': ['Duprat', 'Exemple'],
    '06 12 34 56 78': ['06 12', '34 56', '78'],
    '0612345678': ['0612345678'],
    '1 85 05 25 123 456 65': ['85 05', '123 456'],
    '1850525123456 65': ['1850525123456'],
    'DUPRAT, Marie': ['DUPRAT', 'Marie'],
    'Duprat, Marie': ['Duprat', 'Marie'],
  };

  for (final commune in communes) {
    voisins.forEach((voisin, fragments) {
      for (final entourage in const ['{}', 'Dépôt :\n{}\nMerci.']) {
        final entree = entourage.replaceFirst('{}', '$commune $voisin');
        test('${entree.replaceAll('\n', '⏎')} : voisin masqué', () async {
          final r = await Ecluse.redact(entree);
          for (final f in fragments) {
            expect(r.maskedText, isNot(contains(f)), reason: r.maskedText);
          }
          expect(Ecluse.restore(r.maskedText, r.mapping), entree);
        });
      }
    });
  }

  // Une prolongation légitime n'est pas perdue (garde non excessive).
  const prolonges = [
    '02494 BHUYS ET MORIN EN BRIE',
    '12000 LA CHAPELLE SUR SAULX',
    '70000 Villers sur Saulx',
  ];
  for (final texte in prolonges) {
    test('commune prolongée jusqu\'au bout : $texte', () async {
      final r = await Ecluse.redact('Courrier :\n$texte\nMerci.');
      expect(r.maskedText, 'Courrier :\n[ADRESSE_1]\nMerci.',
          reason: r.maskedText);
    });
  }

  test('coût linéaire : une ligne de communes à liaison suivies d\'un courriel',
      () async {
    await expectCroissanceLineaire(
      (n) => Ecluse.redact(
          List.filled(n, '02494 BHUYS ET MORIN EN Brie.Duprat@exemple.fr, ')
              .join()),
      n: 300,
    );
  });
}
