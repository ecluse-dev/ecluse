import 'dart:async';

import 'package:test/test.dart';

import 'support/cout.dart';

// Garde de `expectCroissanceLineaire` (P2-358) : l'assistant doit rester
// robuste à la charge SANS cesser de refuser une croissance quadratique. Les
// fonctions ci-dessous sont synthétiques ; les à-coups de charge sont simulés
// par du travail supplémentaire à des appels précis, pas par des pauses (un
// `sleep` ne chargerait pas le processeur comme le fait un voisin).

int _puits = 0;

/// Unités de travail faites depuis le début : l'horloge des essais de refus
/// (P2-945), qui ne dépend ni de la machine ni de sa charge.
int _unites = 0;

/// Travail pur proportionnel à [unites], sans effet visible.
void _travail(int unites) {
  var s = 0;
  for (var i = 0; i < unites; i++) {
    s = (s + i * 31) & 0xffff;
  }
  _puits ^= s;
  _unites += unites;
}

/// « Temps » d'une fonction : les unités qu'elle a fait travailler, 1 = 1 µs.
Future<int> _chronoEnUnites(FutureOr<void> Function() f) async {
  final avant = _unites;
  await f();
  return _unites - avant;
}

const _plancherTest = 5; // ms : les fonctions d'essai sont courtes

/// Coût cubique : 64 fois plus à la taille 4n, marge pour que le bruit sur la
/// petite taille ne le fasse pas passer sous le seuil.
void _cubique(int n) => _travail(n * n * n ~/ 4);

/// Coût quadratique : n × n unités (même ordre de grandeur que la
/// version linéaire à la taille n, 16 fois plus à la taille 4n).
void _quadratique(int n) => _travail(n * n);

/// Horloge virtuelle : le « temps » est un compteur d'unités que les fonctions
/// simulées incrémentent, 1 unité = 1 µs. Même rapports que le temps réel
/// (linéaire : ×4, quadratique : ×16), sans bruit.
class _Horloge {
  int us = 0;

  void lineaire(int m) => us += m;
  void quadratique(int m) => us += m * m ~/ 100;

  Future<int> mesure(FutureOr<void> Function() f) async {
    final avant = us;
    await f();
    return us - avant;
  }
}

void main() {
  const n = 3000;

  test('un coût linéaire passe', () async {
    final h = _Horloge();
    await expectCroissanceLineaire(h.lineaire,
        n: n, plancherMs: _plancherTest, raison: 'linéaire', chrono: h.mesure);
  });

  // La fonction fautive est réellement exécutée, mais mesurée en unités de
  // travail et non en millisecondes : en temps réel, ces deux refus ont rendu
  // la CI rouge sans défaut du code (P2-945).
  test('une fonction volontairement quadratique est détectée', () async {
    await expectLater(
        expectCroissanceLineaire(_quadratique,
            n: n ~/ 3,
            plancherMs: _plancherTest,
            raison: 'quadratique',
            chrono: _chronoEnUnites),
        throwsA(isA<TestFailure>()));
  });

  test('un coût cubique est toujours refusé', () async {
    await expectLater(
        expectCroissanceLineaire(_cubique,
            n: 200,
            plancherMs: _plancherTest,
            raison: 'cubique',
            chrono: _chronoEnUnites),
        throwsA(isA<TestFailure>()));
  });

  // Les deux tests suivants rejouent le verdict sur un coût SIMULÉ (horloge
  // virtuelle, voir `_Horloge`) : aucun temps réel, donc aucun échec possible
  // sous charge (P2-389).
  test(
      'un à-coup de charge isolé sur la grande taille ne fait pas échouer '
      'un coût linéaire', () async {
    final h = _Horloge();
    var appelsGrands = 0;
    await expectCroissanceLineaire((m) {
      h.lineaire(m);
      // Les 3 essais du premier tour sur la grande taille sont ralentis ×4,
      // comme par un voisin qui occupe le processeur pendant ce tour.
      if (m == 4 * n && ++appelsGrands <= 3) h.lineaire(m * 3);
    },
        n: n,
        plancherMs: _plancherTest,
        raison: 'linéaire avec à-coup',
        chrono: h.mesure);
    expect(appelsGrands, greaterThan(3),
        reason: 'les tours suivants ont eu lieu');
  });

  test('un coût quadratique simulé est refusé, sans aucun bruit', () async {
    final h = _Horloge();
    await expectLater(
        expectCroissanceLineaire(h.quadratique,
            n: n,
            plancherMs: _plancherTest,
            raison: 'quadratique simulé',
            chrono: h.mesure),
        throwsA(isA<TestFailure>()));
  });

  test(
      'un coût quadratique reste refusé quand un à-coup gonfle un tour '
      'de la grande taille', () async {
    final h = _Horloge();
    var appelsGrands = 0;
    await expectLater(
        expectCroissanceLineaire((m) {
          h.quadratique(m);
          if (m == 4 * n && ++appelsGrands <= 3) h.quadratique(m);
        },
            n: n,
            plancherMs: _plancherTest,
            raison: 'quadratique avec à-coup',
            chrono: h.mesure),
        throwsA(isA<TestFailure>()));
  });

  test('sous le plancher, le rapport n\'est pas évalué', () async {
    await expectCroissanceLineaire(_quadratique, n: 10, plancherMs: 5000);
    expect(_puits, isNonNegative);
  });
}
