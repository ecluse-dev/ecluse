import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1363 : un PDF à deux colonnes écrites rang par rang réunit deux adresses
/// sur une ligne, séparées par une tabulation, au-dessus de deux codes postaux.
/// Tout est inventé, tiré avec une graine explicite.
void main() {
  const voies = [
    'rue du Moulin', 'rue de la Fontaine', 'rue des Tanneurs', //
    'avenue des Vergers', 'chemin des Aulnes', 'impasse du Lavoir',
    'allée des Charmes', 'route de la Forge',
  ];
  const villes = [
    '70000 Vesoul', '39100 Dole', '25000 Besançon', '90000 Belfort', //
    '25200 Montbéliard', '39000 Lons-le-Saunier',
  ];

  String tire(Random r, List<String> l) => l[r.nextInt(l.length)];
  String numero(Random r) =>
      '${r.nextInt(89) + 2}${tire(r, ['', '', '', ' bis', ' B'])}'
      '${tire(r, ['', '', ','])}';

  Future<String> redige(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('200 lignes à deux adresses : la première est masquée comme la seconde',
      () async {
    final r = Random(1363);
    final clairs = <String>[];
    for (var i = 0; i < 200; i++) {
      final gauche = tire(r, voies), droite = tire(r, voies);
      final tab = tire(r, ['\t', '\t', '\t\t', ' \t ']);
      final fin = tire(r, ['\n', '\r\n']);
      final texte = '${numero(r)} $gauche$tab${numero(r)} $droite$fin'
          '${tire(r, villes)}$tab${tire(r, villes)}';
      final sortie = await redige(texte);
      if (sortie.contains(gauche) || sortie.contains(droite)) {
        clairs.add('$texte => $sortie');
      }
    }
    expect(clairs, isEmpty, reason: '${clairs.length} / 200');
  });

  test('colonne de gauche sans numéro, ou droite sans voie : masquée',
      () async {
    for (final gauche in [
      'rue des Tanneurs',
      '27 rue du Sacré-Cœur',
      '4 Grande Rue',
    ]) {
      final sortie =
          await redige('$gauche\tDestinataire :\n70000 Vesoul\t39100 Dole');
      expect(sortie, isNot(contains(gauche)), reason: sortie);
      expect(sortie, contains('Destinataire :'), reason: sortie);
    }
  });

  test('200 témoins sans adresse : aucune adresse lue', () async {
    final r = Random(13630);
    const colonnes = [
      '3 places en ESAT', '12 cours de natation', 'Passage à 8 h', //
      'La rue est fermée', '2 routes de tournée', 'Allée et venue',
      'Lot 4 reçu', 'Chemin clinique à revoir', 'Impasse budgétaire',
      '5 avenues à étudier',
    ];
    const dessous = [
      'Budget 70000 euros\tsolde 39100', // deux nombres, aucune commune
      'Réunion à 14 h\tSalle 2',
      'Départ 7 h\tun seul code : 70000', // un seul code postal
      'Total : 25000\tReste : 39000',
    ];
    final touches = <String>[];
    for (var i = 0; i < 200; i++) {
      final texte = '${tire(r, colonnes)}\t${tire(r, colonnes)}\n'
          '${tire(r, dessous)}';
      final sortie = await redige(texte);
      if (sortie.contains('[ADRESSE')) touches.add(sortie);
    }
    expect(touches, isEmpty, reason: '${touches.length} / 200');
  });
}
