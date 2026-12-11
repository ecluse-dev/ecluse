import 'dart:async';

import 'package:ecluse_core/ecluse_core.dart';

/// 3e reprise de #868 (décision 94) : la prolongation d'un nom jusqu'au
/// patronyme qui suit une particule en capitales (P2-489) est additive **par
/// construction, sur le résultat final** d'`Ecluse.redact`, et non par une
/// fenêtre de lecture des voisins. Ce fichier est interne (non exporté).
///
/// Pourquoi : la garde par fenêtre (`_prolongationTouche`) ne voyait pas une
/// adresse électronique dont les blancs ou le libellé de domaine dépassent la
/// fenêtre ; `resolveOverlaps` fusionnait alors le nom prolongé avec l'entité
/// EMAIL et la civilité repassait en clair. Une fenêtre a toujours une borne ;
/// l'union des empans n'en a pas.
///
/// Le mécanisme : le moteur calcule le résultat final avec la prolongation
/// (« tête »), puis, seulement si la prolongation a changé un empan, sans elle
/// (« main »). [unionAdditive] garde la tête sauf là où elle démasquerait un
/// caractère que main masquait.

/// Clé de zone : la prolongation est éteinte dans cette zone (lecture de main).
/// Une zone, et non une variable statique : la détection est asynchrone et deux
/// appels concurrents ne doivent jamais se voir.
final Object _cleSansProlongation = Object();

/// Clé de zone du témoin d'application de la prolongation.
final Object _cleTemoin = Object();

/// Témoin : mis à vrai quand la prolongation a allongé au moins un empan.
class TemoinProlongation {
  bool appliquee = false;
}

/// Vrai si la prolongation est éteinte dans la zone courante.
bool prolongationEteinte() => Zone.current[_cleSansProlongation] == true;

/// Signale que la prolongation a changé un empan (sans effet hors témoin).
void signaleProlongation() {
  final t = Zone.current[_cleTemoin];
  if (t is TemoinProlongation) t.appliquee = true;
}

/// Exécute [corps] avec la prolongation éteinte (lecture de `main`).
Future<T> sansProlongation<T>(Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleSansProlongation: true});

/// Exécute [corps] avec un témoin qui dit si la prolongation a été appliquée.
Future<T> avecTemoin<T>(TemoinProlongation t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoin: t});

/// Résultat final additif : [tete] (avec prolongation) et [main] (sans), deux
/// listes triées et sans chevauchement. Les entités des deux listes sont
/// regroupées en amas d'empans qui se chevauchent. Dans chaque amas, la tête est
/// retenue si l'union de ses empans recouvre l'union de ceux de main ; sinon
/// main est retenue pour cet amas. Tout caractère masqué par main reste donc
/// masqué, et la prolongation n'agit que là où elle ne démasque rien. Les amas
/// sont disjoints : le résultat est trié et sans chevauchement. Ne lit que des
/// positions ; coût O(n log n).
///
/// [tolere] : plages (début, fin) que la tête a le droit de laisser lisibles
/// bien que main les masque (les mots refusés par P2-528, lisibles par choix) ;
/// rien d'autre ne peut être démasqué.
List<DetectedEntity> unionAdditive(
    List<DetectedEntity> main, List<DetectedEntity> tete,
    {List<(int, int)> tolere = const []}) {
  final tous = <(DetectedEntity, bool)>[
    for (final e in main) (e, false),
    for (final e in tete) (e, true),
  ]..sort((a, b) {
      final c = a.$1.start - b.$1.start;
      return c != 0 ? c : a.$1.end - b.$1.end;
    });
  final resultat = <DetectedEntity>[];
  var i = 0;
  while (i < tous.length) {
    var fin = tous[i].$1.end;
    var j = i + 1;
    while (j < tous.length && tous[j].$1.start < fin) {
      if (tous[j].$1.end > fin) fin = tous[j].$1.end;
      j++;
    }
    final deMain = <DetectedEntity>[];
    final deTete = <DetectedEntity>[];
    for (var k = i; k < j; k++) {
      (tous[k].$2 ? deTete : deMain).add(tous[k].$1);
    }
    resultat.addAll(_recouvre(deTete, deMain, tolere) ? deTete : deMain);
    i = j;
  }
  return resultat;
}

/// Vrai si l'union des empans de [a] recouvre celle des empans de [b] (deux
/// empans contigus recouvrent ensemble ce qu'ils touchent). Listes triées.
bool _recouvre(List<DetectedEntity> a, List<DetectedEntity> b,
    [List<(int, int)> tolere = const []]) {
  if (b.isEmpty) return true;
  if (a.isEmpty && tolere.isEmpty) return false;
  final brutes = <(int, int)>[
    for (final e in a) (e.start, e.end),
    ...tolere,
  ]..sort((x, y) => x.$1 - y.$1);
  final plages = <(int, int)>[];
  for (final (d, f) in brutes) {
    if (plages.isNotEmpty && d <= plages.last.$2) {
      if (f > plages.last.$2) plages[plages.length - 1] = (plages.last.$1, f);
    } else {
      plages.add((d, f));
    }
  }
  for (final e in b) {
    final couvert = plages.any((p) => p.$1 <= e.start && e.end <= p.$2);
    if (!couvert) return false;
  }
  return true;
}
