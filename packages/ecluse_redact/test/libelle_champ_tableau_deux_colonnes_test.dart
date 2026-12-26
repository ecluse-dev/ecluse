import 'dart:math';
import 'package:ecluse_redact/src/heuristics/libelle_champ_detector.dart';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1236 (décision 316) : « | Nom | X | », libellé dans la première cellule
/// d'un tableau à deux colonnes. Tout est synthétique.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  /// 100 patronymes inventés, hors des listes, tirés avec une graine fixe.
  List<String> inventes() {
    const debuts = ['Quor', 'Brel', 'Drou', 'Vaur', 'Tess', 'Molv', 'Gaz'];
    const milieux = ['a', 'i', 'ou', 'é', 'o', 'u'];
    const fins = ['vaux', 'nard', 'vier', 'lec', 'quet', 'zon', 'drin', 'mont'];
    final hasard = Random(42);
    final noms = <String>{};
    while (noms.length < 100) {
      noms.add('${debuts[hasard.nextInt(debuts.length)]}'
          '${milieux[hasard.nextInt(milieux.length)]}'
          '${fins[hasard.nextInt(fins.length)]}');
    }
    return noms.toList();
  }

  for (final libelle in ['Nom', 'Manager']) {
    test('« | $libelle | X | » masque les 100 noms', () async {
      final enClair = <String>[];
      for (final nom in inventes()) {
        final sortie = await masque('| $libelle | $nom |');
        if (sortie.contains(nom) || !sortie.startsWith('| $libelle | [')) {
          enClair.add(sortie);
        }
      }
      expect(enClair, isEmpty);
    });
  }

  test('écritures : gras, sans espaces, capitales, particule, CRLF', () async {
    for (final (saisi, nom) in [
      ('| **Nom** | Quorvaux |', 'Quorvaux'),
      ('|Nom|Quorvaux|', 'Quorvaux'),
      ('| Nom | **Quorvaux** |', 'Quorvaux'),
      ('| NOM | QUORVAUX Tymea |', 'QUORVAUX'),
      ('| Nom de famille : | Quorvaux |', 'Quorvaux'),
      ('| Nom | de Quorvaux |', 'Quorvaux'),
      ('| Champ | Valeur |\r\n|---|---|\r\n| Nom | Quorvaux |\r\n', 'Quorvaux'),
    ]) {
      expect(await masque(saisi), isNot(contains(nom)), reason: saisi);
    }
  });

  test('la civilité reste lisible et n’est pas apprise comme un nom', () async {
    for (final civilite in ['Dr', 'Me', 'Docteur']) {
      final sortie = await masque(
          '| Nom | $civilite Quorvaux |\nLe $civilite Brelard passe.');
      expect(sortie, startsWith('| Nom | $civilite [NOM_1] |'));
      expect(sortie, contains('Le $civilite ['));
    }
  });

  test('un en-tête, une chose ou une réponse d’attente restent lisibles',
      () async {
    for (final t in [
      '| Nom | Fonction |',
      '| Nom | Fonction |\n|---|---|',
      '| Nom | Prénom |',
      '| Manager | Poste |',
      '| Nom | Date de naissance |',
      '| Nom | Adresse |',
      '| Nom | Affectation |',
      '| Nom | Valeur |',
      '| Nom | Surnom |',
      '| Nom | Coordonnées |',
      '| Nom | Désignation |',
      '| Manager | Directrice adjointe |',
      '| Manager | Chef de service |',
      '| Manager | Responsable |',
      '| Nom | Paracétamol |',
      '| Nom | Salle 12 |',
      '| Nom | obligatoire |',
      '| Nom | à préciser |',
      '| Nom | Non renseigné |',
      '| Nom | Matricule | Service |',
      '| Ancien nom | Nom | Fonction |',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('de longs blancs ne coûtent pas leur carré', () {
    final blancs = ' ' * 200000;
    final chrono = Stopwatch()..start();
    const detecteur = LibelleChampDetector();
    for (final t in ['| Nom$blancs', '| Nom |$blancs', '| Nom | Q$blancs']) {
      expect(detecteur.detect(t), isEmpty);
    }
    expect(chrono.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
