import 'package:ecluse_core/ecluse_core.dart';

import 'tableau_csv.dart';

/// Numéro dont un tableur a perdu le zéro de tête (P2-818, étape T4 de
/// `agent/specs/P2-809.md`).
///
/// Saisi dans une cellule ordinaire, `0612345678` devient le nombre
/// `612345678`, et le fichier n'en garde aucune trace : le texte rendu ne
/// contient plus que neuf chiffres, que ni [TelephoneDetector] (dix chiffres)
/// ni `FinessDetector` (clé de Luhn sur neuf chiffres, zéro compris) ne lisent.
/// Un `.csv` aux zéros perdus laissait ainsi 449 téléphones et 500 FINESS en
/// clair sur 500 (mesure de P2-809, § 3).
///
/// Le contexte est l'**en-tête** de la colonne (tableau à en-tête, comme P2-61
/// et P2-78) : sans lui, neuf chiffres sont un nombre ordinaire et rien ne
/// change. Sous un en-tête de téléphone, neuf chiffres qui commencent par 1 à 9
/// redeviennent un numéro français avec leur zéro (`0` + `[1-9]` + 8 chiffres).
/// Sous un en-tête FINESS, huit chiffres dont la clé de Luhn est juste une fois
/// le zéro rendu sont un FINESS (comme le détecteur de FINESS : confiance
/// basse sans plus de contexte que l'en-tête). Une cellule qui ne remplit pas
/// ces conditions est laissée telle quelle.
///
/// Règle additive : ne rend que des entités sur des cellules entières ; elle
/// ne retire rien à ce que les autres détecteurs masquent. Un tableau à
/// colonnes incohérentes n'est pas lu ici (la lecture des autres détecteurs
/// reste celle de `main`) ; ne lit que des positions, aucun message ne cite une
/// valeur.
final class ZeroDeTeteDetector implements EntityDetector {
  const ZeroDeTeteDetector();

  @override
  EntityType get type => EntityType.telephone;

  static final RegExp _neufChiffres = RegExp(r'^[1-9][0-9]{8}$');
  static final RegExp _huitChiffres = RegExp(r'^[0-9]{8}$');

  @override
  List<DetectedEntity> detect(String text) {
    final sortie = <DetectedEntity>[];
    for (final c in _lire(() => cellulesDeTelephone(text))) {
      final valeur = text.substring(c.start, c.end);
      if (!_neufChiffres.hasMatch(valeur)) continue;
      sortie.add(DetectedEntity(
        type: EntityType.telephone,
        start: c.start,
        end: c.end,
        value: valeur,
        confidence: 0.7,
      ));
    }
    for (final c in _lire(() => cellulesDeFiness(text))) {
      final valeur = text.substring(c.start, c.end);
      if (!_huitChiffres.hasMatch(valeur) || !isLuhnValid('0$valeur')) continue;
      sortie.add(DetectedEntity(
        type: EntityType.finess,
        start: c.start,
        end: c.end,
        value: valeur,
        confidence: 0.7,
      ));
    }
    return sortie..sort((a, b) => a.start - b.start);
  }

  /// Tableau ambigu : cette règle ne lit rien (ce qu'elle ajoute est un
  /// supplément, jamais la raison d'un refus nouveau).
  static List<CelluleNom> _lire(List<CelluleNom> Function() f) {
    try {
      return f();
    } on TableauAmbiguException {
      return const [];
    }
  }
}
