import 'dart:async';

import 'package:ecluse_core/ecluse_core.dart';

import 'prolongation_particule.dart';

/// 2e reprise de #893 (P2-522, décision 49) : une règle qui démasque du récit
/// (« au foyer après la sortie ») est additive sur le RÉSULTAT FINAL
/// d'`Ecluse.redact`, au dernier niveau, après la résolution des chevauchements
/// et tous les détecteurs. La règle signale les plages qu'elle laisse lisibles
/// (le récit, jamais ce qui le suit) ; si elle a joué, seconde lecture complète
/// sans elle (main), puis [unionAdditive] : tout caractère masqué sans la règle
/// reste masqué, hors les plages signalées. Ce fichier est interne.
final class RegleAdditive {
  final Object _cleEteinte = Object();
  final Object _cleTemoin = Object();

  /// Vrai si la règle est éteinte dans la zone courante (lecture de main).
  bool get eteinte => Zone.current[_cleEteinte] == true;

  /// Signale la plage [debut, fin) que la règle laisse lisible (sans effet hors
  /// témoin ou si la règle est éteinte). Ne lit que des positions.
  void signale(int debut, int fin) {
    if (eteinte || fin <= debut) return;
    final t = Zone.current[_cleTemoin];
    if (t is TemoinRegle) {
      t.appliquee = true;
      t.plages.add((debut, fin));
    }
  }

  /// Lecture de [corps] avec la règle appliquée, puis, si elle a joué, union
  /// avec la lecture sans elle.
  Future<List<DetectedEntity>> additive(
      Future<List<DetectedEntity>> Function() corps) async {
    final t = TemoinRegle();
    final tete = await runZoned(corps, zoneValues: {_cleTemoin: t});
    if (!t.appliquee) return tete;
    final main = await runZoned(corps, zoneValues: {_cleEteinte: true});
    return unionAdditive(main, tete, tolere: t.plages);
  }
}

/// Témoin d'une [RegleAdditive] : a-t-elle joué, et quelles plages laisse-t-elle
/// lisibles.
class TemoinRegle {
  bool appliquee = false;
  final List<(int, int)> plages = [];
}

/// Récit coupé de P2-522 (type d'établissement suivi d'un mot du récit).
final RegleAdditive coupeRecit522 = RegleAdditive();

/// Exécute [corps] avec la coupe de P2-522 éteinte (lecture de `main`).
Future<T> sansCoupeRecit522<T>(Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {coupeRecit522._cleEteinte: true});
