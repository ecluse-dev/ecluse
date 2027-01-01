import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Détecteur muet qui compte combien de fois la façade lui fait lire un texte.
class _Compteur implements Detector {
  int lectures = 0;
  int caracteres = 0;

  @override
  DetectorTier get tier => DetectorTier.pattern;

  @override
  String get name => 'compteur';

  @override
  Future<List<DetectedEntity>> detect(NormalizedText text) async {
    lectures++;
    caracteres += text.normalized.length;
    return const [];
  }
}

/// P2-1395 : garde de coût sans horloge. Le recul de P2-1223 (un texte long
/// deux fois plus lent) était passé inaperçu : il ajoutait des lectures. Ce
/// test échoue si leur nombre augmente sur un texte inventé fixe. S'il échoue
/// pour une relecture voulue, mesurer le temps (`agent/specs/P2-1352.md`) puis
/// relever les plafonds dans la même PR, avec le motif.
void main() {
  // Aucune donnée réelle. Une ligne par tournure qui peut faire relire.
  const texte = 'Transmissions de nuit, unité des Tilleuls.\n'
      'DÉPART : 9H\n'
      '1. Ronde faite, rien à signaler.\n'
      'Température 37,2 à 22h.\n'
      '212 : repos calme.\n'
      'Nom;Ville\n'
      'Quorvaux;Dole\n'
      'Adresse : 8 rue des\n'
      'Lilas, 25000 Besançon.\n'
      'Voir l\'œdème au talon, page 3.\n';

  test('le nombre de lectures du texte n\'augmente pas', () async {
    final compteur = _Compteur();
    await Ecluse.redact(texte, detectors: [compteur]);
    printOnFailure('lectures : ${compteur.lectures}, '
        'caractères relus : ${compteur.caracteres}');
    expect(compteur.lectures, lessThanOrEqualTo(plafondLectures));
    expect(compteur.caracteres, lessThanOrEqualTo(plafondCaracteres));
  });
}

const plafondLectures = 4;
const plafondCaracteres = 914;
