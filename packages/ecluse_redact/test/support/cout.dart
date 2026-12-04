import 'dart:async';
import 'dart:math';

import 'package:test/test.dart';

/// Vérifie qu'un coût croît linéairement, sans borne en millisecondes (P2-100).
///
/// Pourquoi : une borne absolue (« moins de 3 s ») dépend de la machine. Sur
/// un serveur d'intégration continue partagé, elle échouait sans régression
/// du code (3 320 ms pour 3 000 le 2 novembre 2026, PR #242). Le défaut que ces
/// tests doivent attraper est une croissance quadratique ou pire : on compare
/// donc deux tailles. Quadrupler l'entrée multiplie le temps par environ 4 si
/// le coût est linéaire, par environ 16 s'il est quadratique ; le seuil de 8
/// passe le bruit et attrape la régression.
///
/// Le meilleur de plusieurs essais écarte la compilation des motifs au premier
/// passage. Sous [plancherMs] pour la grande taille, le coût est négligeable
/// quelle que soit sa croissance et le rapport, dominé par le bruit, n'est pas
/// évalué. Le plancher est de 250 ms : à 11 ms contre 113 ms, le résolveur a
/// donné un rapport de 10 sans régression (CI de `main`, 3 novembre 2026), le
/// ramasse-miettes et les caches pesant plus que l'algorithme. Les régressions
/// visées se comptaient en secondes.
///
/// Robustesse à la charge (P2-358). Sur une machine chargée (tests de plusieurs
/// paquets en parallèle, CI partagée), un seul tour de mesure peut être faussé
/// par un à-coup qui frappe la grande taille et pas la petite : trois tests de
/// coût ont échoué ainsi sans régression, puis passé rejoués seuls. Un rapport
/// sous les trois quarts du seuil au premier tour passe sans coût en plus.
/// Au-delà, le rapport est REMESURÉ : jusqu'à [tours] tours au total (les deux
/// tailles alternées, le meilleur de [essais] par taille), et le verdict suit la
/// majorité : échec dès que la moitié plus un des tours dépasse le seuil, succès
/// dès que la moitié plus un le respecte. Un à-coup isolé ne fait donc plus
/// échouer un coût linéaire ; une croissance quadratique, dont chaque tour
/// donne environ 16, échoue au troisième tour. Le seuil, le plancher et la
/// taille de départ ne changent pas. Limite : un premier
/// tour où la PETITE taille est gonflée de plus de 2,7 fois peut encore laisser
/// passer un coût quadratique ; `cout_helper_test.dart` garde une fonction quadratique que
/// l'assistant doit toujours refuser.
Future<void> expectCroissanceLineaire(
  FutureOr<void> Function(int n) f, {
  required int n,
  double seuil = 8,
  int essais = 3,
  int plancherMs = 250,
  int tours = 5,
  String raison = '',
}) async {
  final rapports = <double>[];
  final majorite = tours ~/ 2 + 1;
  var petit = 0;
  var grand = 0;
  while (rapports.length < tours) {
    petit = await _meilleurTemps(() => f(n), essais);
    grand = await _meilleurTemps(() => f(4 * n), essais);
    // Sous le plancher, la grande taille est négligeable quelle que soit sa
    // croissance : le rapport, dominé par le bruit, n'est pas évalué.
    if (grand < plancherMs * 1000) return;
    final rapport = grand / max(petit, 1);
    // Premier tour nettement sous le seuil (aux trois quarts) : sans mesure de
    // plus. Entre les trois quarts du seuil et le seuil, un rapport peut être
    // un coût quadratique dont la petite taille a été gonflée par la charge :
    // il est confirmé par les tours suivants (échec observé en CI, P2-358).
    if (rapports.isEmpty && rapport < seuil * 0.75) return;
    rapports.add(rapport);
    final bons = rapports.where((r) => r < seuil).length;
    if (bons >= majorite) return;
    if (rapports.length - bons >= majorite) break;
  }
  fail('$raison n = $n : rapports par tour '
          '${rapports.map((r) => r.toStringAsFixed(1)).join(", ")} '
          '(seuil ${seuil.toStringAsFixed(1)}) ; dernier tour $petit µs '
          'puis $grand µs'
      .trim());
}

Future<int> _meilleurTemps(FutureOr<void> Function() f, int essais) async {
  var meilleur = -1;
  for (var essai = 0; essai < essais; essai++) {
    final sw = Stopwatch()..start();
    await f();
    final us = sw.elapsedMicroseconds;
    if (meilleur < 0 || us < meilleur) meilleur = us;
  }
  return meilleur;
}
