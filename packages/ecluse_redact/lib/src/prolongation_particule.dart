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

/// Clé de zone : la règle P2-528 (onze mots non absorbés derrière une
/// particule) est éteinte dans cette zone (lecture « sans ma règle »).
final Object _cleSans528 = Object();

/// Témoin de la règle P2-528 : positions (début, fin) des mots qu'elle a
/// refusé d'absorber. Ce sont les seuls caractères que la règle a le droit de
/// démasquer par rapport à main (c'est son but : l'étiquette reste lisible).
class Temoin528 {
  bool appliquee = false;
  final List<(int, int)> refuses = [];
}

/// Clé de zone du témoin de la règle P2-528.
final Object _cleTemoin528 = Object();

/// Clé de zone : la prolongation d'établissement en minuscules ou capitales
/// (P2-544) est éteinte dans cette zone (lecture de `main`).
final Object _cleSans544 = Object();

/// Clé de zone du témoin de la prolongation P2-544.
final Object _cleTemoin544 = Object();

/// Témoin : mis à vrai quand la prolongation P2-544 a allongé un empan.
class Temoin544 {
  bool appliquee = false;
}

/// Vrai si la prolongation P2-544 est éteinte dans la zone courante.
bool prolongation544Eteinte() => Zone.current[_cleSans544] == true;

/// Signale que la prolongation P2-544 a allongé un empan (sans effet hors
/// témoin, et jamais quand la prolongation est éteinte).
void signaleProlongation544() {
  if (prolongation544Eteinte()) return;
  final t = Zone.current[_cleTemoin544];
  if (t is Temoin544) t.appliquee = true;
}

/// Exécute [corps] avec la prolongation P2-544 éteinte (lecture de `main`).
Future<T> sansProlongation544<T>(Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleSans544: true});

/// Exécute [corps] avec un témoin de la prolongation P2-544.
Future<T> avecTemoin544<T>(Temoin544 t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoin544: t});

/// Clé de zone du témoin des prénoms de l'INSEE (reprise 1 de #1015).
final Object _cleTemoinPrenoms = Object();

/// Témoin : mis à vrai quand le détecteur des prénoms de l'INSEE a trouvé au
/// moins une paire dans le texte (sans cela, la seconde lecture est inutile).
class TemoinPrenomsInsee {
  bool appliquee = false;
}

/// Signale que le détecteur des prénoms de l'INSEE a trouvé une paire (sans
/// effet hors témoin).
void signalePrenomsInsee() {
  final t = Zone.current[_cleTemoinPrenoms];
  if (t is TemoinPrenomsInsee) t.appliquee = true;
}

/// Exécute [corps] avec un témoin des prénoms de l'INSEE.
Future<T> avecTemoinPrenoms<T>(
        TemoinPrenomsInsee t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoinPrenoms: t});

/// Vrai si la règle P2-528 est éteinte dans la zone courante.
bool regle528Eteinte() => Zone.current[_cleSans528] == true;

/// Signale que la règle P2-528 a refusé d'absorber un mot (sans effet hors
/// témoin).
void signaleRegle528(int debut, int fin) {
  if (regle528Eteinte()) return;
  final t = Zone.current[_cleTemoin528];
  if (t is Temoin528) {
    t.appliquee = true;
    t.refuses.add((debut, fin));
  }
}

/// Exécute [corps] avec la règle P2-528 éteinte (lecture de `main`).
Future<T> sansRegle528<T>(Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleSans528: true});

/// Exécute [corps] avec un témoin de la règle P2-528.
Future<T> avecTemoin528<T>(Temoin528 t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoin528: t});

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
/// masqué. Quand [texteNoms] est donné (union avec et sans les prénoms INSEE),
/// ou que main a lu un établissement dans l'amas, main est en plus complétée de
/// ce que la tête seule couvre : tout caractère lettre ou chiffre masqué par
/// l'une des deux lectures reste alors masqué. Les amas sont disjoints : le résultat est trié et sans chevauchement. Ne lit que des
/// positions ; coût O(n log n).
///
/// [tolere] : plages (début, fin) que la tête a le droit de laisser lisibles
/// bien que main les masque (les mots refusés par P2-528, lisibles par choix) ;
/// rien d'autre ne peut être démasqué.
///
/// [texteNoms] (reprise 1 de #1015) : quand il est donné et qu'un amas ne peut
/// pas être pris tel quel de la tête (elle démasquerait un caractère de main),
/// mais que **toutes** ses entités sont des NOM, l'amas devient un seul NOM qui
/// couvre l'**union** des empans de main et de la tête. Sans cela, la paire
/// « 2e prénom + patronyme » de l'INSEE (« Ange Dupuis »), qui chevauche la
/// paire de prénoms de main (« Marie Ange »), obligeait à choisir l'un des
/// deux : le prénom ou le patronyme restait en clair. L'union masque les deux.
List<DetectedEntity> unionAdditive(
    List<DetectedEntity> main, List<DetectedEntity> tete,
    {List<(int, int)> tolere = const [], String? texteNoms}) {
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
    if (_recouvre(deTete, deMain, tolere)) {
      resultat.addAll(deTete);
    } else if (texteNoms != null &&
        deTete.isNotEmpty &&
        [...deMain, ...deTete].every((e) => e.type == EntityType.nom)) {
      resultat.add(_fusionNoms(texteNoms, deMain, deTete));
    } else if (texteNoms != null ||
        deMain.any((e) => e.type == EntityType.etablissement)) {
      // P2-906 (décision 251) : ce que la tête seule couvre reste couvert.
      resultat.addAll(_avecLeReste(deMain, deTete));
    } else {
      resultat.addAll(deMain);
    }
    i = j;
  }
  return resultat;
}

/// Les entités de [deMain], intactes, et les morceaux de [deTete] qu'aucune ne
/// couvre : un caractère couvert par l'une des deux lectures reste couvert.
/// Sans cela, un NOM qui commence dans un établissement de main et finit après
/// lui (« … de Vaurimont Solène⍽Vasseur ») était abandonné, patronyme compris.
/// Le résultat est trié et sans chevauchement ; un morceau sans lettre ni
/// chiffre (un blanc, une ponctuation) n'est pas une entité.
List<DetectedEntity> _avecLeReste(
    List<DetectedEntity> deMain, List<DetectedEntity> deTete) {
  final resultat = [...deMain];
  for (final e in deTete) {
    var curseur = e.start;
    void garder(int debut, int fin) {
      if (debut >= fin) return;
      final brut = e.value.substring(debut - e.start, fin - e.start);
      final valeur = brut.trim();
      if (!_lettreOuChiffre.hasMatch(valeur)) return;
      final d = debut + brut.indexOf(valeur);
      resultat.add(DetectedEntity(
        type: e.type,
        start: d,
        end: d + valeur.length,
        value: valeur,
        confidence: e.confidence,
        tier: e.tier,
        provenance: e.provenance,
      ));
    }

    for (final m in deMain) {
      if (m.end <= curseur || m.start >= e.end) continue;
      garder(curseur, m.start);
      curseur = m.end;
    }
    garder(curseur, e.end);
  }
  return resultat..sort((a, b) => a.start - b.start);
}

final RegExp _lettreOuChiffre = RegExp(r'[\p{L}\p{N}]', unicode: true);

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

/// Un seul NOM qui couvre l'union des empans de [deMain] et [deTete] (un amas :
/// ses empans se chevauchent, donc l'union est d'un seul tenant). La valeur est
/// relue dans [texte] : le texte n'est jamais réécrit (invariant 3).
DetectedEntity _fusionNoms(
    String texte, List<DetectedEntity> deMain, List<DetectedEntity> deTete) {
  final toutes = [...deMain, ...deTete];
  final debut = toutes.map((e) => e.start).reduce((a, b) => a < b ? a : b);
  final fin = toutes.map((e) => e.end).reduce((a, b) => a > b ? a : b);
  final modele = deTete.first;
  return DetectedEntity(
    type: EntityType.nom,
    start: debut,
    end: fin,
    value: texte.substring(debut, fin),
    confidence: toutes.map((e) => e.confidence).reduce((a, b) => a > b ? a : b),
    tier: modele.tier,
    provenance: modele.provenance,
  );
}
