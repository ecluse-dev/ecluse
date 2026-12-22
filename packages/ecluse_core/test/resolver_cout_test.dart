import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Coût et équivalence de `resolveOverlaps` (P2-66). Chaque candidate était
/// comparée à toutes les entités déjà retenues : 80 000 entités (un tableau de
/// 40 000 rangées) prenaient 18 s. Les entités retenues sont disjointes : seule
/// celle qui commence juste avant la fin du candidat peut le chevaucher. Depuis
/// P2-913, ce qu'une candidate écartée couvrait seule reste couvert.
///
/// [_reference] est la même règle écrite naïvement (chaque candidate comparée à
/// tout, reste calculé caractère par caractère), gardée ici pour comparer.
List<DetectedEntity> _reference(List<DetectedEntity> entities) {
  bool cle(DetectedEntity e) =>
      e.tier == DetectorTier.structural &&
      e.confidence == 1.0 &&
      (e.type == EntityType.nir || e.type == EntityType.iban);
  int rang(DetectedEntity e) =>
      cle(e) || e.tier == DetectorTier.structural && e.type == EntityType.iban
          ? 1
          : 0;
  final byPriority = [...entities]..sort((a, b) {
      if (rang(a) != rang(b)) return rang(b) - rang(a);
      final lengthA = a.end - a.start;
      final lengthB = b.end - b.start;
      if (lengthA != lengthB) return lengthB - lengthA;
      final byConfidence = b.confidence.compareTo(a.confidence);
      if (byConfidence != 0) return byConfidence;
      final tierA = a.tier?.priority ?? -1;
      final tierB = b.tier?.priority ?? -1;
      if (tierA != tierB) return tierB - tierA;
      return a.start - b.start;
    });
  bool touche(DetectedEntity a, DetectedEntity b) =>
      a.start < b.end && b.start < a.end;
  final kept = <DetectedEntity>[];
  final ecartes = <DetectedEntity>[];
  for (final candidate in byPriority) {
    (kept.any((k) => touche(candidate, k)) ? ecartes : kept).add(candidate);
  }
  for (final e in ecartes) {
    if (e.tier == DetectorTier.structural &&
        (e.type == EntityType.rpps || e.type == EntityType.finess) &&
        kept.any((k) => cle(k) && touche(e, k))) {
      continue;
    }
    bool libre(int i) => !kept.any((k) => k.start <= i && i < k.end);
    var i = e.start;
    while (i < e.end) {
      if (!libre(i)) {
        i++;
        continue;
      }
      var j = i;
      while (j < e.end && libre(j)) {
        j++;
      }
      kept.add(_e(
          i, j, e.type == EntityType.nom ? 0.4 : e.confidence, e.tier, e.type));
      i = j;
    }
  }
  kept.sort((a, b) => a.start - b.start);
  return kept;
}

DetectedEntity _e(int start, int end, double confiance, DetectorTier? tier,
        EntityType type) =>
    DetectedEntity(
      type: type,
      start: start,
      end: end,
      value: 'x' * (end - start),
      confidence: confiance,
      tier: tier,
    );

String _signature(List<DetectedEntity> l) => l
    .map((e) => '${e.start}-${e.end}-${e.type.name}-${e.confidence}')
    .join(',');

void main() {
  test('équivalence avec la référence naïve (5 000 tirages)', () {
    const types = [
      EntityType.nir,
      EntityType.nom,
      EntityType.adresse,
      EntityType.telephone,
      EntityType.rpps,
      EntityType.iban
    ];
    const tiers = [
      null,
      DetectorTier.structural,
      DetectorTier.reference,
      DetectorTier.pattern
    ];
    for (var graine = 0; graine < 5000; graine++) {
      final r = Random(graine);
      final n = r.nextInt(40);
      final entites = [
        for (var i = 0; i < n; i++)
          () {
            final debut = r.nextInt(60);
            final fin = debut + 1 + r.nextInt(12);
            return _e(
              debut,
              fin,
              [0.5, 0.6, 0.7, 0.9, 1.0][r.nextInt(5)],
              tiers[r.nextInt(tiers.length)],
              types[r.nextInt(types.length)],
            );
          }()
      ];
      expect(
          _signature(resolveOverlaps(entites)), _signature(_reference(entites)),
          reason: 'graine $graine');
    }
  });

  // Coût mesuré par rapport de tailles (P2-100) : voir `support/cout.dart`.
  List<DetectedEntity> disjointes(int n) {
    return [
      for (var i = 0; i < n; i++)
        _e(i * 10, i * 10 + 8, 0.7, null, EntityType.nom),
    ];
  }

  List<DetectedEntity> parPaires(int n) {
    return [
      for (var i = 0; i < n; i++) ...[
        _e(i * 20, i * 20 + 12, 0.9, null, EntityType.nom),
        _e(i * 20 + 6, i * 20 + 16, 0.6, null, EntityType.adresse),
      ],
    ];
  }

  test('entités disjointes : coût linéaire, 80 000 conservées', () async {
    final cache = {20000: disjointes(20000), 80000: disjointes(80000)};
    await expectCroissanceLineaire((n) {
      resolveOverlaps(cache[n]!);
    }, n: 20000);
    expect(resolveOverlaps(cache[80000]!).length, 80000);
  });

  // Une longue entité écartée par secret recouvre toutes les courtes : le reste
  // ne doit pas être cherché en les reparcourant une à une pour chacune.
  List<DetectedEntity> longues(int n) {
    return [
      for (var i = 0; i < n; i++)
        _e(i * 10, i * 10 + 8, 1.0, DetectorTier.structural, EntityType.nir),
      for (var i = 0; i < n; i++)
        _e(0, n * 10, 0.6, DetectorTier.pattern, EntityType.adresse),
    ];
  }

  test('longues écartées sur de nombreuses retenues : coût linéaire', () async {
    final cache = {2000: longues(2000), 8000: longues(8000)};
    await expectCroissanceLineaire((n) {
      resolveOverlaps(cache[n]!);
    }, n: 2000);
  });

  test('entités qui se chevauchent par paires : coût linéaire', () async {
    final cache = {10000: parPaires(10000), 40000: parPaires(40000)};
    await expectCroissanceLineaire((n) {
      resolveOverlaps(cache[n]!);
    }, n: 10000);
    // Un morceau par paire : l'adresse dépasse du nom (P2-913).
    expect(resolveOverlaps(cache[40000]!).length, 80000);
  });
}
