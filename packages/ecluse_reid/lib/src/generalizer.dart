import 'package:ecluse_reference/ecluse_reference.dart';

import 'age_bands.dart';
import 'estimator.dart';
import 'qi.dart';
import 'risk_band.dart';

/// Une généralisation suggérée : le QI avant/après, F avant/après, bande
/// avant/après (spec §4, §8).
class Generalization {
  const Generalization(this.from, this.to, this.fBefore, this.fAfter,
      this.bandBefore, this.bandAfter);

  final Qi from;
  final Qi to;
  final double fBefore;
  final double fAfter;
  final RiskBand bandBefore;
  final RiskBand bandAfter;

  @override
  bool operator ==(Object other) =>
      other is Generalization &&
      other.from == from &&
      other.to == to &&
      other.fBefore == fBefore &&
      other.fAfter == fAfter &&
      other.bandBefore == bandBefore &&
      other.bandAfter == bandAfter;

  @override
  int get hashCode =>
      Object.hash(from, to, fBefore, fAfter, bandBefore, bandAfter);

  /// [from] et [to] s'écrivent par `Qi.toString` : type, niveau et longueur,
  /// jamais la valeur (P2-170). Les tranches de risque, jamais [fBefore] ni
  /// [fAfter] : un effectif peut désigner une commune (P2-176, voir
  /// `ReidEstimate.toString`).
  @override
  String toString() => 'Generalization($from -> $to, '
      '${bandBefore.name} -> ${bandAfter.name})';
}

/// Un candidat de généralisation simulé pour un QI présent (§4) — retenu ou
/// non selon `simulateOneStep`.
class GeneralizationCandidate {
  const GeneralizationCandidate({
    required this.type,
    required this.from,
    this.to,
    required this.fBefore,
    this.fAfter,
    this.bandAfter,
    required this.retenu,
    required this.raison,
  });

  final QiType type;
  final Qi from;

  /// `null` si aucun palier de généralisation n'est disponible pour ce QI.
  final Qi? to;
  final double fBefore;

  /// `null` si [to] est `null`.
  final double? fAfter;

  /// `null` si [to] est `null`.
  final RiskBand? bandAfter;
  final bool retenu;

  /// Pourquoi le candidat est retenu ou écarté. Ce texte part tel quel dans
  /// la trace d'audit (`raisonDuChoix`) : il cite les tranches de risque,
  /// jamais un effectif (P2-176). Les effectifs sont dans [fBefore] et
  /// [fAfter].
  final String raison;
}

/// Palier suivant d'un QI selon son échelle propre, ou `null` si aucun
/// palier supplémentaire n'est disponible/calculable ce jalon.
///
/// Un âge illisible ou hors bornes lève un [ArgumentError] au motif fixe,
/// sans la valeur (P2-707).
Qi? nextRung(EcluseReference ref, Qi qi) {
  switch (qi.type) {
    case QiType.lieu:
      return _nextLieuRung(ref, qi);
    case QiType.age:
      return _nextAgeRung(qi);
    case QiType.profession:
      return _nextProfessionRung(qi);
  }
}

/// Échelle lieu : commune(0) -> département(1) -> région(2) -> France(4).
///
/// Le palier région n'est proposé que si la région est **calculable**
/// (P2-447 : somme des départements, refusée quand l'un d'eux a une population
/// incomplète : 06, 11, 84, 93) et **apporte quelque chose** : une région d'un
/// seul département (971 à 974) a la même population que lui, l'étape serait
/// vide. Dans les deux cas l'échelle reste commune -> département -> France,
/// comme avant. La grande zone(3) reste sautée (non agrégeable).
Qi? _nextLieuRung(EcluseReference ref, Qi qi) {
  switch (qi.level) {
    case 0:
      final commune = ref.geo.communeByCode(qi.value);
      if (commune == null) return null;
      return Qi(QiType.lieu, commune.dep, level: 1);
    case 1:
      final region = _regionAvecGain(ref, qi.value);
      if (region != null) return Qi(QiType.lieu, region, level: 2);
      return Qi(QiType.lieu, lieuFrance, level: 4);
    case 2:
      return Qi(QiType.lieu, lieuFrance, level: 4);
    default:
      return null;
  }
}

/// Code de la région du département [dep] si sa population se calcule et
/// dépasse celle du département ; `null` sinon.
String? _regionAvecGain(EcluseReference ref, String dep) {
  final region = ref.geo.regionOfDep(dep);
  if (region == null) return null;
  try {
    if (ref.geo.populationOfRegion(region) <= ref.geo.populationOfDep(dep)) {
      return null;
    }
  } on ArgumentError {
    return null;
  }
  return region;
}

/// Âge exact maximal accepté : la même borne que l'estimateur.
const int _maxAge = 120;

/// Échelle âge : exact(0) -> tranche 5 ans(1) -> tranche 10 ans(2) ->
/// senior(3) -> retrait(4).
///
/// La valeur est contrôlée ici aussi : quand une profession est présente,
/// l'estimateur ignore l'âge et ne l'a donc pas validé (P2-706, C1).
Qi? _nextAgeRung(Qi qi) {
  switch (qi.level) {
    case 0:
      final age = int.tryParse(qi.value);
      if (age == null || age < 0 || age > _maxAge) {
        throw ArgumentError('age: valeur illisible ou hors de [0, $_maxAge].');
      }
      return Qi(QiType.age, formatAgeRange(band5(age)), level: 1);
    case 1:
      final lo = parseAgeRange(qi.value).$1;
      return Qi(QiType.age, formatAgeRange(band10(lo)), level: 2);
    case 2:
      final range = parseAgeRange(qi.value);
      // La tranche de 10 ans peut chevaucher le seuil « senior » (60-69 avec
      // un seuil à 65) : ni « 0-64 » ni « 65-130 » ne contient alors à coup
      // sûr la personne (son âge exact n'est plus connu à ce palier). Une
      // « généralisation » dont la classe ne contient pas la personne fausse
      // F ; on passe donc directement au retrait.
      if (range.$2 < seniorThreshold) {
        return Qi(QiType.age, formatAgeRange(seniorBand(range.$1)), level: 3);
      }
      if (range.$1 >= seniorThreshold) {
        return Qi(QiType.age, formatAgeRange(seniorBand(range.$1)), level: 3);
      }
      return const Qi(QiType.age, qiRetraitValue, level: 4);
    case 3:
      parseAgeRange(qi.value); // refuse une tranche illisible
      return const Qi(QiType.age, qiRetraitValue, level: 4);
    default:
      return null;
  }
}

/// Échelle profession : spécialité(0) -> « médecin toute spécialité »(1) ->
/// « professionnel de santé »(2) -> retrait(3).
Qi? _nextProfessionRung(Qi qi) {
  switch (qi.level) {
    case 0:
      return const Qi(QiType.profession, professionToutesSpecialites, level: 1);
    case 1:
      return const Qi(QiType.profession, professionnelDeSante, level: 2);
    case 2:
      return const Qi(QiType.profession, qiRetraitValue, level: 3);
    default:
      return null;
  }
}

/// Simule la généralisation d'un cran de chaque QI présent dans [qis], et
/// désigne le candidat qui fait le plus remonter F (spec §4 — UN levier,
/// pas de boucle multi-crans).
///
/// Priorité de départage en cas d'égalité stricte de `fAfter` : profession >
/// lieu > age (choix arbitraire mais fixe et documenté).
///
/// Note de conception : certains candidats ne changent pas F (ex.
/// généraliser `lieu` de commune à département en Cas A, alors que le
/// département était déjà résolu identiquement) ou ne sont plus
/// recalculables du tout (ex. généraliser `lieu` au-delà du département en
/// Cas A, qui casse la résolution du département) — dans les deux cas, ce
/// candidat ne gagne jamais face à un candidat qui améliore réellement F ;
/// pas besoin de cas particulier, la simulation uniforme (avec capture des
/// combinaisons non calculables, voir plus bas) est sûre.
List<GeneralizationCandidate> simulateOneStep(
  EcluseReference ref,
  List<Qi> qis,
  ReidEstimate baseline,
) {
  final candidates = <GeneralizationCandidate>[];
  for (final qi in qis) {
    final rung = nextRung(ref, qi);
    if (rung == null) {
      candidates.add(GeneralizationCandidate(
        type: qi.type,
        from: qi,
        fBefore: baseline.f,
        retenu: false,
        raison: 'Aucun palier de généralisation disponible (déjà au maximum '
            'calculable ce jalon).',
      ));
      continue;
    }
    final modified = [
      for (final q in qis) q.type == qi.type ? rung : q,
    ];
    // Certaines combinaisons généralisées ne sont pas recalculables (ex. le
    // lieu passé au-delà du département casse la résolution du département
    // exigée par le Cas A profession) : ce candidat n'est alors simplement
    // pas exploitable, pas une erreur de la simulation elle-même.
    ReidEstimate? after;
    try {
      after = estimate(ref, modified);
    } on ArgumentError {
      after = null;
    }
    candidates.add(GeneralizationCandidate(
      type: qi.type,
      from: qi,
      to: rung,
      fBefore: baseline.f,
      fAfter: after?.f,
      bandAfter: after?.band,
      retenu: false,
      raison: after == null
          ? 'Généralisation non applicable dans cette combinaison '
              '(recalcul impossible).'
          : '${after.f > baseline.f ? 'F remonte' : 'F ne remonte pas'} '
              '(tranche de risque : ${baseline.band.name} -> '
              '${after.band.name}).',
    ));
  }
  return _markWinner(candidates);
}

/// Priorité de départage des égalités (spec §4 : un seul candidat retenu).
const List<QiType> _tieBreakPriority = [
  QiType.profession,
  QiType.lieu,
  QiType.age,
];

List<GeneralizationCandidate> _markWinner(
  List<GeneralizationCandidate> candidates,
) {
  // Seul un candidat qui fait réellement remonter F peut gagner : une
  // « généralisation » dont F baisse ou reste égal n'est jamais suggérée.
  final withResult = candidates
      .where((c) => c.fAfter != null && c.fAfter! > c.fBefore)
      .toList();
  if (withResult.isEmpty) return candidates;

  GeneralizationCandidate winner = withResult.first;
  for (final candidate in withResult.skip(1)) {
    final better = candidate.fAfter! > winner.fAfter! ||
        (candidate.fAfter == winner.fAfter &&
            _tieBreakPriority.indexOf(candidate.type) <
                _tieBreakPriority.indexOf(winner.type));
    if (better) winner = candidate;
  }

  return [
    for (final candidate in candidates)
      if (identical(candidate, winner))
        GeneralizationCandidate(
          type: candidate.type,
          from: candidate.from,
          to: candidate.to,
          fBefore: candidate.fBefore,
          fAfter: candidate.fAfter,
          bandAfter: candidate.bandAfter,
          retenu: true,
          raison: candidate.raison,
        )
      else if (candidate.fAfter != null)
        GeneralizationCandidate(
          type: candidate.type,
          from: candidate.from,
          to: candidate.to,
          fBefore: candidate.fBefore,
          fAfter: candidate.fAfter,
          bandAfter: candidate.bandAfter,
          retenu: false,
          raison: 'F après généralisation moins élevé que le candidat '
              'retenu (${winner.type.name}).',
        )
      else
        candidate,
  ];
}
