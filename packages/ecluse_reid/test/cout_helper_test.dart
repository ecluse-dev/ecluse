import 'package:test/test.dart';

import 'support/cout.dart';

// Garde de `expectCroissanceLineaire` (P2-358) : l'assistant doit rester
// robuste à la charge SANS cesser de refuser une croissance quadratique. Les
// fonctions ci-dessous sont synthétiques ; les à-coups de charge sont simulés
// par du travail supplémentaire à des appels précis, pas par des pauses (un
// `sleep` ne chargerait pas le processeur comme le fait un voisin).

int _puits = 0;

/// Travail pur proportionnel à [unites], sans effet visible.
void _travail(int unites) {
  var s = 0;
  for (var i = 0; i < unites; i++) {
    s = (s + i * 31) & 0xffff;
  }
  _puits ^= s;
}

const _plancherTest = 5; // ms : les fonctions d'essai sont courtes

/// Coût linéaire : 2 000 unités par élément.
void _lineaire(int n) => _travail(n * 2000);

/// Coût quadratique : n × n unités (même ordre de grandeur que la
/// version linéaire à la taille n, 16 fois plus à la taille 4n).
void _quadratique(int n) => _travail(n * n);

void main() {
  const n = 2000;

  test('un coût linéaire passe', () async {
    await expectCroissanceLineaire(_lineaire,
        n: n, plancherMs: _plancherTest, raison: 'linéaire');
  });

  test('une fonction volontairement quadratique est détectée', () async {
    await expectLater(
        expectCroissanceLineaire(_quadratique,
            n: n, plancherMs: _plancherTest, raison: 'quadratique'),
        throwsA(isA<TestFailure>()));
  });

  test(
      'un à-coup de charge isolé sur la grande taille ne fait pas échouer '
      'un coût linéaire', () async {
    var appelsGrands = 0;
    await expectCroissanceLineaire((m) {
      _lineaire(m);
      // Les 3 essais du premier tour sur la grande taille sont ralentis ×4,
      // comme par un voisin qui occupe le processeur pendant ce tour.
      if (m == 4 * n && ++appelsGrands <= 3) _lineaire(m * 3);
    }, n: n, plancherMs: _plancherTest, raison: 'linéaire avec à-coup');
    expect(appelsGrands, greaterThan(3),
        reason: 'les tours suivants ont eu lieu');
  });

  test(
      'un coût quadratique reste refusé quand un à-coup gonfle un tour '
      'de la grande taille', () async {
    var appelsGrands = 0;
    await expectLater(
        expectCroissanceLineaire((m) {
          _quadratique(m);
          if (m == 4 * n && ++appelsGrands <= 3) _quadratique(m);
        }, n: n, plancherMs: _plancherTest, raison: 'quadratique avec à-coup'),
        throwsA(isA<TestFailure>()));
  });

  test('un coût quadratique est refusé à chaque rejeu', () async {
    for (var i = 0; i < 5; i++) {
      await expectLater(
          expectCroissanceLineaire(_quadratique,
              n: n, plancherMs: _plancherTest, raison: 'rejeu $i'),
          throwsA(isA<TestFailure>()));
    }
  });

  test('sous le plancher, le rapport n\'est pas évalué', () async {
    await expectCroissanceLineaire(_quadratique, n: 10, plancherMs: 5000);
    expect(_puits, isNonNegative);
  });
}
