import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Un nom de commune qui **finit** sur une liaison ne doit pas avaler le début
/// d'un nom voisin (P2-352, décision du 3 décembre, point 29).
///
/// Constat de P2-351 sur `main` : « 12000 LA CHAPELLE SUR Sophie Verdier »
/// donnait « [ADRESSE_1] Verdier ». La prolongation par une liaison finale
/// (`_prolongeLiaison`) prenait « Sophie » comme mot de commune ; l'adresse
/// plus longue l'emportait au chevauchement et la fin du nom restait en clair.
/// C'est une fuite : la garde de P2-351 (aucune entité voisine sur les mots
/// pris) doit couvrir aussi ce chemin. Textes synthétiques.
void main() {
  const voisins = {
    // Les deux exemples de la fiche.
    '12000 LA CHAPELLE SUR Sophie Verdier': 'Verdier',
    '12000 SAINT ERME OUTRE ET Jean Moulin': 'Moulin',
    // Variantes : prénom seul, tout en capitales, civilité, établissement,
    // autre liaison.
    '12000 LA CHAPELLE SUR SOPHIE VERDIER': 'VERDIER',
    '12000 LA CHAPELLE SUR Sophie': 'Sophie',
    '12000 LA CHAPELLE SUR Mme Verdier': 'Verdier',
    '12000 LA CHAPELLE SUR Dr Sophie Verdier': 'Verdier',
    '12000 LA CHAPELLE SUR Clinique du Parc': 'Parc',
    '12000 SAINT ERME OUTRE ET Marie Curie': 'Curie',
    '12000 BOURG EN Jean Moulin': 'Moulin',
    '12000 VILLENEUVE LES Sophie Verdier': 'Verdier',
  };
  voisins.forEach((texte, valeur) {
    for (final entourage in const [
      '{}',
      'Dépôt :\n{}\nMerci.',
      'Dépôt : {} rappelle.',
    ]) {
      final entree = entourage.replaceFirst('{}', texte);
      test('${entree.replaceAll('\n', '⏎')} : « $valeur » masqué', () async {
        final r = await Ecluse.redact(entree);
        expect(r.maskedText, isNot(contains(valeur)), reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    }
  });

  // Une prolongation légitime n'est pas perdue (garde non excessive).
  const prolonges = [
    '12000 LA CHAPELLE SUR SAULX',
    '70000 Villers sur Saulx',
    '12000 SAINT ERME OUTRE ET RAMECOURT',
  ];
  for (final texte in prolonges) {
    test('commune prolongée jusqu\'au bout : $texte', () async {
      final r = await Ecluse.redact('Courrier :\n$texte\nMerci.');
      expect(r.maskedText, 'Courrier :\n[ADRESSE_1]\nMerci.',
          reason: r.maskedText);
    });
  }

  test('un saut de ligne arrête la prolongation et le nom reste masqué',
      () async {
    final r = await Ecluse.redact('12000 LA CHAPELLE SUR\nSophie Verdier');
    expect(r.maskedText, isNot(contains('Verdier')), reason: r.maskedText);
    expect(r.maskedText, isNot(contains('Sophie')), reason: r.maskedText);
  });

  // Coût : la garde lit une fenêtre autour de l'adresse, jamais la ligne
  // entière ; une ligne très longue pleine de communes à liaison reste linéaire.
  test('coût linéaire : une ligne de communes à liaison suivies d\'un nom',
      () async {
    await expectCroissanceLineaire(
      (n) => Ecluse.redact(
          List.filled(n, '12000 LA CHAPELLE SUR Sophie Verdier, ').join()),
      n: 300,
    );
  });
}
