import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

// P2-941 : derrière un NIR ou un IBAN dont la clé commence par « 0 », la date
// qui suit est lue comme la fin d'un téléphone commençant sur la clé. Depuis
// P2-913, ce reste était masqué. Données synthétiques : NIR à clé calculée.

/// NIR né en mai 1985 (« 1 85 05 … ») dont la clé vaut [cle].
String _nir(int cle) {
  for (var i = 1;; i++) {
    final b = '1850525${'$i'.padLeft(3, '0')}001';
    if (97 - int.parse(b) % 97 == cle) return '$b${'$cle'.padLeft(2, '0')}';
  }
}

DetectedEntity _e(EntityType t, String texte, int debut, int fin, double c,
        DetectorTier tier) =>
    DetectedEntity(
      type: t,
      start: debut,
      end: fin,
      value: texte.substring(debut, fin),
      confidence: c,
      tier: tier,
    );

/// Le NIR, puis [suite] ; le téléphone écarté couvre la clé et toute la suite.
List<String> _restes(int cle, String suite,
    {EntityType type = EntityType.nir}) {
  final nir = _nir(cle);
  final texte = '$nir $suite';
  final entites = [
    _e(type, texte, 0, nir.length, 1.0, DetectorTier.structural),
    _e(EntityType.telephone, texte, nir.length - 2, texte.length, 0.8,
        DetectorTier.pattern),
  ];
  return [
    for (final e in resolveOverlaps(entites))
      if (e.type == EntityType.telephone) e.value
  ];
}

void main() {
  test('clés 01 à 09 : la date récente redevient lisible', () {
    for (var cle = 1; cle <= 9; cle++) {
      for (final date in ['12/03/2024', '12 03 2024', '01-12-2026']) {
        expect(_restes(cle, date), isEmpty, reason: '$cle $date');
      }
    }
  });

  test('même chose derrière un IBAN', () {
    expect(_restes(5, '12/03/2024', type: EntityType.iban), isEmpty);
  });

  for (final (nom, suite) in [
    ('date de naissance du NIR (mois et année)', '12/05/1985'),
    ('date ancienne, peut-être une naissance', '12/03/1950'),
    ('année avant 2020', '12/03/2019'),
    ('fin d’un téléphone', '39 98 41 27'),
    ('téléphone qui ressemble à une date courte', '12 03 20 24'),
    ('jour impossible', '39 03 2024'),
    ('mois impossible', '12 19 2024'),
    ('séparateurs mêlés', '12/03 2024'),
  ]) {
    test('$nom : reste masqué', () {
      expect(_restes(5, suite), [suite]);
    });
  }

  test('naissance du même mois que le NIR, en 2085 comme en 1985', () {
    expect(_restes(5, '12/05/2085'), ['12/05/2085']);
  });

  test('empan écarté plus court que la clé : aucune erreur', () {
    final texte = _nir(5);
    for (final fin in [14, 15]) {
      final entites = [
        _e(EntityType.nir, texte, 0, 15, 1.0, DetectorTier.structural),
        _e(EntityType.telephone, texte, 13, fin, 0.8, DetectorTier.pattern),
      ];
      expect(resolveOverlaps(entites), hasLength(1));
    }
  });

  test('téléphone qui ne commence pas sur la clé : rien ne change', () {
    final texte = '${_nir(5)} 12/03/2024';
    final entites = [
      _e(EntityType.nir, texte, 0, 15, 1.0, DetectorTier.structural),
      _e(EntityType.telephone, texte, 10, texte.length, 0.8,
          DetectorTier.pattern),
    ];
    expect([for (final e in resolveOverlaps(entites)) e.value], hasLength(2));
  });
}
