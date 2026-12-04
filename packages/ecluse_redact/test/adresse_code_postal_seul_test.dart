import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Code postal seul : devant un nom, ou sur sa ligne avant sa commune
/// (P2-363, décision du 4 décembre, point 32 ; mesure P2-360).
///
/// Constat sur `main` (`Ecluse.redact`) : « 75001 M. JEAN DUPONT » donnait
/// « 75001 [NOM_1] » (le code postal en clair, la paire « code postal + M »
/// perdant face au nom) ; « 75001⏎Paris » n'était pas masqué. Textes
/// synthétiques.
void main() {
  // Le code postal est masqué devant un nom, sur la même ligne.
  const devantNom = {
    '75001 M. JEAN DUPONT': ['75001', 'DUPONT'],
    '75001 M. Jean Dupont': ['75001', 'Dupont'],
    '75001 Mme Inès Schmitt': ['75001', 'Schmitt'],
    '75001 MME INÈS SCHMITT': ['75001', 'SCHMITT'],
    '75001 Mlle Durand': ['75001', 'Durand'],
    '75001 Madame Durand': ['75001', 'Durand'],
    '75001 Monsieur Yanis Schmitt': ['75001', 'Schmitt'],
    '75001 MONSIEUR YANIS SCHMITT': ['75001', 'SCHMITT'],
    '75001 Jean Dupont': ['75001', 'Dupont'],
    '69001 Dr Léa Petit': ['69001', 'Petit'],
  };
  devantNom.forEach((texte, valeurs) {
    for (final entourage in const ['{}', 'Courrier :\n{}\nMerci.']) {
      final entree = entourage.replaceFirst('{}', texte);
      test('${entree.replaceAll('\n', '⏎')} : masqué', () async {
        final r = await Ecluse.redact(entree);
        for (final v in valeurs) {
          expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    }
  });

  // Le titre professionnel reste en clair (décision du 30 novembre).
  test('« Dr » reste en clair derrière le code postal', () async {
    final r = await Ecluse.redact('75001 Dr Léa Petit');
    expect(r.maskedText, contains('Dr '), reason: r.maskedText);
  });

  // Le nom est un nom, pas une adresse : le jeton est le bon.
  test('« 75001 Madame Durand » : un jeton de nom', () async {
    final r = await Ecluse.redact('75001 Madame Durand');
    expect(r.maskedText, contains('[NOM_1]'), reason: r.maskedText);
  });

  // Code postal seul sur sa ligne, nom à la ligne suivante : seulement derrière
  // une civilité ou un titre (signature d'un bloc d'adresse).
  const ligneSuivante = [
    '75001\nM. JEAN DUPONT',
    '75001\nMadame Durand',
    '75001\nMme Inès Schmitt',
    '75001\nDr Léa Petit',
  ];
  for (final texte in ligneSuivante) {
    test('${texte.replaceAll('\n', '⏎')} : code postal masqué', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('75001')), reason: r.maskedText);
    });
  }

  // Code postal seul sur sa ligne, commune connue à la ligne suivante.
  const surDeuxLignes = [
    'Adresse :\n75001\nParis\nMerci.',
    '75001\nParis',
    '75001\nPARIS',
    '69001\nLyon',
    '35000\nRennes',
    '90000\nBelfort',
    '  75001  \n  Paris',
    // Commune connue par sa forme, derrière un libellé, une voie ou un début de
    // texte.
    'Courrier :\n90000\nBelfort',
    '12 rue des Lilas\n90000\nBelfort',
    '90000\nBelfort',
  ];
  for (final texte in surDeuxLignes) {
    test('${texte.replaceAll('\n', '⏎')} : adresse masquée', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('75001')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('69001')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('35000')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('90000')), reason: r.maskedText);
      for (final commune in const [
        'Paris',
        'PARIS',
        'Lyon',
        'Rennes',
        'Belfort'
      ]) {
        expect(r.maskedText, isNot(contains(commune)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Ce qui ne change pas (témoins).
  const inchanges = {
    // Une commune reste une adresse.
    '75001 Paris': '[ADRESSE_1]',
    '70160 Saint Rémy en Comté': '[ADRESSE_1]',
    '04190 Les Mées': '[ADRESSE_1]',
    '77186 Le Pré-Saint-Gervais': '[ADRESSE_1]',
    // Un nombre introduit par une quantité ou une référence n'est pas masqué.
    'Réf. 54321 M. Dupont': null,
    'Commande 54321 Madame Durand': null,
    // Un nombre seul sur sa ligne, puis un nom sans civilité : non masqué.
    'Chambre\n54321\nJean Dupont': null,
    // Un mot ordinaire sous un nombre seul, sans contexte d'adresse (P2-363).
    'Total\n54321\nRemarques\nà revoir': null,
    // Un nombre à cinq chiffres devant un mot ordinaire.
    '70000 euros HT': null,
  };
  inchanges.forEach((texte, attendu) {
    test('${texte.replaceAll('\n', '⏎')} : inchangé', () async {
      final r = await Ecluse.redact(texte);
      if (attendu != null) {
        expect(r.maskedText, attendu, reason: r.maskedText);
      } else {
        expect(r.maskedText, contains(RegExp(r'\d{5}')), reason: r.maskedText);
      }
    });
  });

  test('coût linéaire : des codes postaux seuls devant des noms', () async {
    await expectCroissanceLineaire(
      (n) => Ecluse.redact(List.filled(n, '75001 M. Jean Dupont, ').join()),
      n: 300,
    );
  });
  test('coût linéaire : des codes postaux seuls sur leur ligne', () async {
    await expectCroissanceLineaire(
      (n) => Ecluse.redact(List.filled(n, '75001\nParis\n').join()),
      n: 300,
    );
  });
}
