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
/// sous le seuil au premier tour passe comme avant, sans coût en plus.
/// Au-dessus, le rapport est REMESURÉ : jusqu'à [tours] tours au total (les deux
/// tailles alternées, le meilleur de [essais] par taille), et le verdict suit la
/// majorité : échec dès que la moitié plus un des tours dépasse le seuil, succès
/// dès que la moitié plus un le respecte. Un à-coup isolé ne fait donc plus
/// échouer un coût linéaire ; une croissance quadratique, dont chaque tour
/// donne environ 16, échoue au troisième tour. Le seuil, le plancher et la
/// taille de départ ne changent pas. Limite conservée de
/// l'ancien assistant : un premier tour où la PETITE taille est gonflée de plus
/// de 2 fois peut laisser passer un coût quadratique (rapport 16 → sous 8) ;
/// ne jamais le durcir sans mesurer `adresse_cedex_test`, déjà à 6 à 8,6 sans
/// charge ; `cout_helper_test.dart` garde une fonction quadratique que
/// l'assistant doit toujours refuser.
///
/// Mesure injectable (P2-389). [chrono] remplace l'horloge réelle : il exécute
/// la fonction et rend un coût en microsecondes. `cout_helper_test.dart` s'en
/// sert pour rejouer la logique de verdict (majorité, à-coup isolé) sur des
/// coûts SIMULÉS, donc sans aucune dépendance à la charge de la machine : le
/// test « un à-coup isolé ne fait pas échouer un coût linéaire » mesurait de
/// vraies millisecondes et échouait seul en CI (rapports de 8,4 et 9,4 sur des
/// tours linéaires, tailles de 4 ms). Les tests qui exigent un REFUS passent
/// eux aussi par une horloge simulée (P2-945) : en temps réel, une petite
/// taille gonflée par la charge faisait passer un coût quadratique, et la CI
/// échouait sans défaut du code.
Future<void> expectCroissanceLineaire(
  FutureOr<void> Function(int n) f, {
  required int n,
  double seuil = 8,
  int essais = 3,
  int plancherMs = 250,
  int tours = 5,
  String raison = '',
  Future<int> Function(FutureOr<void> Function())? chrono,
}) async {
  final mesure = chrono ?? _chronoReel;
  final rapports = <double>[];
  final majorite = tours ~/ 2 + 1;
  var petit = 0;
  var grand = 0;
  while (rapports.length < tours) {
    petit = await _meilleurTemps(() => f(n), essais, mesure);
    grand = await _meilleurTemps(() => f(4 * n), essais, mesure);
    // Sous le plancher, la grande taille est négligeable quelle que soit sa
    // croissance : le rapport, dominé par le bruit, n'est pas évalué.
    if (grand < plancherMs * 1000) return;
    final rapport = grand / max(petit, 1);
    // Premier tour sous le seuil : comme avant, sans mesure de plus.
    if (rapports.isEmpty && rapport < seuil) return;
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

Future<int> _chronoReel(FutureOr<void> Function() f) async {
  final sw = Stopwatch()..start();
  await f();
  return sw.elapsedMicroseconds;
}

Future<int> _meilleurTemps(FutureOr<void> Function() f, int essais,
    Future<int> Function(FutureOr<void> Function()) mesure) async {
  var meilleur = -1;
  for (var essai = 0; essai < essais; essai++) {
    final us = await mesure(f);
    if (meilleur < 0 || us < meilleur) meilleur = us;
  }
  return meilleur;
}
