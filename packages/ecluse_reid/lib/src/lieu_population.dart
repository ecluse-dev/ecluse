import 'package:ecluse_reference/ecluse_reference.dart';

import 'qi.dart';

/// Résout la population correspondant à un QI `lieu`, selon son niveau
/// (convention : niveau lieu = niveau `GeoHierarchy.generalize` — 0=commune,
/// 1=département, 2=région, 3=grande zone, 4=France).
///
/// Le niveau 2 (région) est la somme des départements de la région
/// (`populationOfRegion`, P2-447) : il **refuse** (`ArgumentError`) les
/// régions dont un département a une population incomplète dans les données
/// (06, 11, 84, 93). Le niveau 3 (grande zone) n'est pas calculable : il lève
/// [ArgumentError] plutôt que de deviner silencieusement une population.
int populationForLieu(EcluseReference ref, Qi lieu) {
  if (lieu.level < 0) {
    throw ArgumentError('lieu: niveau ${lieu.level} invalide.');
  }
  switch (lieu.level) {
    case 0:
      final pop = ref.geo.population(lieu.value);
      if (pop == null) {
        // Motif fixe : le code de commune vient du texte (P2-170, F4).
        throw ArgumentError(
          'lieu: commune inconnue ou sans population (cf. Commune.pmun).',
        );
      }
      return pop;
    case 1:
      return ref.geo.populationOfDep(lieu.value);
    case 2:
      // Motif fixe côté `populationOfRegion` : le code vient du texte.
      return ref.geo.populationOfRegion(lieu.value);
    case 3:
      throw ArgumentError(
        'lieu: niveau 3 (grande zone) non calculable : pas de population '
        'agrégée disponible.',
      );
    default:
      return ref.age.totalPopulation; // niveau 4 (France) et au-delà
  }
}

/// Résout le code département à partir d'un QI `lieu`, pour le Cas A
/// (`medecinsCount(dep, ...)`/`professionCount(..., dep)` exigent un
/// département).
///
/// Niveaux supportés : 0 (commune, via `GeoHierarchy.communeByCode`), 1
/// (valeur = code département directement).
String depForLieu(EcluseReference ref, Qi lieu) {
  switch (lieu.level) {
    case 0:
      final commune = ref.geo.communeByCode(lieu.value);
      if (commune == null) {
        throw ArgumentError('lieu: commune inconnue.');
      }
      return commune.dep;
    case 1:
      return lieu.value;
    default:
      throw ArgumentError(
        'lieu: niveau ${lieu.level} ne permet pas de résoudre un '
        'département (Cas A exige un lieu de niveau commune ou '
        'département).',
      );
  }
}
