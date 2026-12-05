import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-391 : faux positifs de la table des communes (P2-386, décision 51).
/// Rapport de la sonde sur #696 : 62 cas où une commune homonyme d'un mot
/// courant suit un nombre qui commence par le bon département, 3 cas où une
/// grande commune suit un nombre sans contrôle du département, 109 communes à
/// « œ » absentes de la table. 3e tentative : seul le volet « œ » est corrigé ;
/// les deux autres sont des faux positifs assumés, testés comme masqués. Textes synthétiques ; chemin `Ecluse.redact`.
void main() {
  // (1) Homonymes de mots courants sous un libellé chiffré.
  const homonymes = <(String, String)>[
    ('41500', 'Mer'), ('76260', 'Eu'), ('80190', 'Y'), ('33710', 'Bourg'),
    ('70000', 'Pin'), ('01440', 'Port'), ('56380', 'Saint'), //
    ('80400', 'Ham'), ('37000', 'Tours'), ('53170', 'Pas'), //
    ('53440', 'Place'), ('71490', 'Château'), ('57490', 'Hôpital'), //
    ('73630', 'École'), ('26310', 'Prés'), ('25200', 'Val'), //
    ('84100', 'Orange'), ('47700', 'Cours'), ('21000', 'Pont'), //
    ('89100', 'Sens'), //
  ];
  const libelles = [
    'Total 3', 'Résultat du test', 'Bilan', 'Score final', 'Total général', //
    'Étape', 'Quantité livrée', 'Score', 'Lot n°', //
  ];
  // Retrait du filtre « libellé chiffré » (sonde sur #702 : 720 vraies adresses
  // repassaient en clair). Un homonyme sous un libellé chiffré reste masqué :
  // faux positif assumé (principe 0, LIMITES.md), la ligne d'avant ne sépare
  // pas sûrement un libellé d'une adresse.
  for (final l in libelles) {
    for (final (cp, commune) in homonymes) {
      final texte = '$l\n$cp\n$commune';
      test(
          'homonyme sous un libellé chiffré, masqué (faux positif assumé) : '
          '${texte.replaceAll('\n', '⏎')}', () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
        expect(r.maskedText, isNot(contains(commune)), reason: r.maskedText);
      });
    }
  }
  for (final (cp, commune) in homonymes) {
    final texte = 'Bilan 3 $cp\n$commune';
    test('forme « après un chiffre », masquée : ${texte.replaceAll('\n', '⏎')}',
        () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
    });
  }

  // Cas du rapport de la sonde sur #702 : une vraie adresse sous une ligne dont
  // le premier mot ressemble à un libellé chiffré reste masquée.
  // Hors de la liste : « Ligne directe 06 … », « Numéro 12 rue des Lilas » et
  // « Lot Les Prés » laissent une commune en clair sur `main` aussi (fuites
  // anciennes, signalées par la sonde, hors fiche).
  const lignesPiegees = [
    'Lot 3',
    'PAGE Inès',
    'Note : Mme Inès Durand',
    'Référence : Mme Durand',
    'Compte de Mme Durand',
    'Section B, appartement 4',
    'Mesure de protection : M. Roux',
    'Test Hugo',
    'Valeur Inès Durand',
  ];
  const communesPiegees = <(String, String)>[
    ('37000', 'Tours'), ('84100', 'Orange'), ('41500', 'Mer'), //
    ('89100', 'Sens'), ('76260', 'Eu'), ('80190', 'Y'), //
    ('33710', 'Bourg'), ('77181', 'Le Pin'), ('26310', 'Les Prés'), //
  ];
  for (final l in lignesPiegees) {
    for (final (cp, commune) in communesPiegees) {
      final texte = 'Mme Inès Durand\n$l\n$cp\n$commune';
      test('vraie adresse sous « $l », masquée : $cp $commune', () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
        expect(r.maskedText, isNot(contains(commune)), reason: r.maskedText);
      });
      final apres = 'Mme Inès Durand\n$l 3 $cp\n$commune';
      test('forme « après un chiffre » sous « $l », masquée : $cp $commune',
          () async {
        final r = await Ecluse.redact(apres);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
        expect(r.maskedText, isNot(contains(commune)), reason: r.maskedText);
      });
    }
  }

  // Le même couple derrière un nom, une voie, une BP ou « Adresse : » reste
  // une adresse : masqué (aucun code postal + commune réel ne repasse en clair).
  const vraiesLignes = [
    'Mme Durand',
    '12 rue des Lilas',
    'BP 42',
    'Adresse :',
    'EHPAD Les Tilleuls',
  ];
  for (final l in vraiesLignes) {
    for (final (cp, commune) in homonymes) {
      final texte = '$l\n$cp\n$commune';
      test(
          'homonyme sous une vraie ligne d\'adresse, masqué : '
          '${texte.replaceAll('\n', '⏎')}', () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
        expect(r.maskedText, isNot(contains(commune)), reason: r.maskedText);
      });
    }
  }

  test('commune ordinaire sous un libellé chiffré : masquée', () async {
    final r = await Ecluse.redact('Total 3\n25290\nMontfaucon');
    expect(r.maskedText, isNot(contains('Montfaucon')), reason: r.maskedText);
  });

  // (2) Grande commune après un nombre : le contrôle du département a été
  // retiré (sonde sur #702 : 696 adresses remises en clair, dont un code postal
  // mal tapé sous un nom). Tout est masqué. « RIB 30006 00001⏎Paris » est un
  // faux positif assumé (principe 0, LIMITES.md).
  const grandesMasquees = [
    // Faux positifs assumés : le nombre n'est pas un code du département.
    'RIB 30006 00001\nParis',
    'Population 2 15000\nParis',
    'Compte 12345 99999\nParis',
    'Total 4 13001\nParis',
    'Montant 7 69001\nMarseille',
    // Bon département.
    'BP 62 75001\nParis',
    'Compte 12345 75001\nParis',
    'BP 7 13001\nMarseille',
    'CS 3 69001\nLyon',
    'Tél 06 12 34 56 78\n13001\nMarseille',
    // Lignes 1 à 3 du rapport de la sonde sur #702 : vraies adresses dont le
    // code postal n'est pas celui du département (faute de frappe) ou n'est
    // pas dans la table : masquées.
    'Mme Inès Durand\nBP 42 17100\nAix-en-Provence',
    'DURAND, Inès\nCS 70012 13100\nAcoua',
    'M. Hugo Roux\nTSA 30012 30100\nAix-en-Provence',
    'Hugo ROUX\nAppt 12 28100\nAcoua',
    'Clinique des Tilleuls\nLot 3 33100\nAcoua',
    'EHPAD Les Glycines\nBât. 4 40100\nAcoua',
    'Hugo ROUX\nAppt 12 28100\nToulouse',
    'Mme Inès Durand\nBP 42 00100\nAcoua',
    'Mme Inès Durand\nBP 42 96100\nAcoua',
    'Mme Inès Durand\nBP 42 99100\nAcoua',
    'Mme Inès Durand\nBP 42 97700\nAcoua',
    'CS 70012 54100\nAcoua',
    'CS 70012 55100\nAmiens',
  ];
  for (final t in grandesMasquees) {
    test('grande commune après un nombre, masquée : ${t.replaceAll('\n', '⏎')}',
        () async {
      final r = await Ecluse.redact(t);
      const communes = ['Paris', 'Marseille', 'Lyon', 'Aix-en-Provence'];
      const petites = ['Acoua', 'Toulouse', 'Amiens'];
      for (final c in [...communes, ...petites]) {
        if (t.contains(c)) {
          expect(r.maskedText, isNot(contains(c)), reason: r.maskedText);
        }
      }
      final cp = RegExp(r'\b\d{5}\b').allMatches(t).last.group(0)!;
      expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
    });
  }

  // (3) Communes à « œ » : clé du référentiel sans le « œ » (NORM).
  const communesOe = <(String, String, String)>[
    ('02160', 'Œuilly', 'Œuilly'),
    ('51480', 'Œuilly', 'Œuilly'),
    ('02160', 'Oeuilly', 'Oeuilly'),
    ('02600', 'Cœuvres-et-Valsery', 'Cœuvres-et-Valsery'),
    ('14100', 'Bonnœil', 'Bonnœil'),
    ('14100', 'Cricquebœuf', 'Cricquebœuf'),
    ('19430', 'Mercœur', 'Mercœur'),
    ('43100', 'Mercœur', 'Mercœur'),
    ('21230', 'Saint-Jean-de-Bœuf', 'Saint-Jean-de-Bœuf'),
    ('22800', 'Le Fœil', 'Fœil'),
    ('16250', 'Vœuil-et-Giget', 'Vœuil-et-Giget'),
    ('02160', 'ŒUILLY', 'ŒUILLY'),
    ('21230', 'SAINT-JEAN-DE-BŒUF', 'SAINT-JEAN-DE-BŒUF'),
  ];
  for (final (cp, commune, reste) in communesOe) {
    final texte = 'Mme Durand\n$cp\n$commune';
    test('commune à « œ », masquée : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
      expect(r.maskedText, isNot(contains(reste)), reason: r.maskedText);
    });
  }
}
