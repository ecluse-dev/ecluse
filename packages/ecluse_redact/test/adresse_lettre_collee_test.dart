import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1778 : « 12b rue ». Données inventées.
void main() {
  Future<String> masque(String texte, [Dossier? dossier]) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('200 adresses par écriture : 5 en clair au plus', () async {
    const voies = [
      'rue des Lilas',
      'avenue Victor Hugo',
      'allée Zelgof',
      'chemin Neuf',
      'impasse des Prés',
      'route de Belfort'
    ];
    final hasard = Random(1778);
    for (final (avant, apres) in [
      ('', ''),
      ('Il habite ', ', 25000 Besançon'),
      ('Adresse : ', '\n39100 Dole'),
    ]) {
      var clair = 0;
      for (var i = 0; i < 200; i++) {
        final numero = '${1 + hasard.nextInt(200)}${'abcdf'[i % 5]}';
        final voie = voies[i % voies.length];
        final m = await masque('$avant$numero $voie$apres');
        if (m.contains(numero) || m.contains(voie.split(' ').last)) clair++;
      }
      expect(clair, lessThanOrEqualTo(5), reason: '$avant…$apres');
    }
  });

  test('les cas des sondes de #2346 ne changent pas', () async {
    for (final texte in [
      'SIRET 81234567800013 b rue des Lilas',
      'La 12 a passage de l’IDE à 14 h.',
      'Le 15 a cours d’Anglais.',
      'Lot 5 f allée Centrale du magasin.',
      '03/04/1951 a rue des Lilas',
      'Annexe 12 b : voir page 3',
      'Il prend la 2e rue à droite.',
    ]) {
      expect(await masque(texte), isNot(contains('[ADRESSE')), reason: texte);
    }
  });

  test('une personne derrière l’adresse reste apprise', () async {
    for (final (piece, nom) in [
      ('9289d allée B Petit Dr Saint-Aubin Lucie', 'Saint-Aubin'),
      ('12b rue des Lilas Mme Talnedon', 'Talnedon'),
      ('Courrier au 3c chemin Neuf, M. Quorvaux', 'Quorvaux'),
    ]) {
      final avec = Dossier();
      await masque(piece, avec);
      final suite = await masque('Revoir $nom demain.', avec);
      final sans = Dossier();
      await masque(piece.replaceAll(RegExp(r'\d+[a-df] '), 'x '), sans);
      final temoin = await masque('Revoir $nom demain.', sans);
      expect(suite.contains(nom), temoin.contains(nom), reason: piece);
      avec.fermer();
      sans.fermer();
    }
  });
}
