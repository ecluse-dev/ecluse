/// P2-1081 (spec P2-1067, fiche 1) : point de passage unique de ce qui change
/// la lecture d'un détecteur. Ce fichier est interne (non exporté).
///
/// La façade relit le texte sous plusieurs réglages (« sans ma règle »), portés
/// par la zone ou par un interrupteur. Une mémoire des lectures (P2-1082) ne
/// sera juste que si sa clé contient chacun d'eux : un réglage lu ailleurs
/// ferait passer un résultat d'un réglage à l'autre sans que rien ne le montre.
/// D'où trois gestes, et eux seuls : [drapeau] pour lire la zone, [signale]
/// pour prévenir un témoin, [Interrupteurs] pour les réglages statiques.
/// `test/drapeaux_test.dart` refuse une lecture ou une variable ajoutée hors
/// d'ici.
///
/// P2-1082 et P2-1083 : la mémoire des lectures coûteuses ([memoire]). Elle
/// contient du texte et des positions lues : elle vit dans la zone d'UN appel à
/// `redact` ([avecMemoire]) et est vidée à la fin de cet appel. Rien en global,
/// rien dans un message ni un `toString`.
library;

import 'dart:async';

/// Valeur posée par la zone courante sous [cle], ou `null`.
Object? drapeau(Object cle) {
  final valeur = Zone.current[cle];
  _memoireCourante?._trace?.lus[cle] = valeur;
  return valeur;
}

/// Applique [effet] au témoin que la zone courante porte sous [cle] ; sans
/// effet hors témoin. Dans un calcul mémorisé, le geste est noté, témoin ou
/// non : la reprise le rejoue pour le témoin qui sera alors posé.
void signale<T extends Object>(Object cle, void Function(T temoin) effet) {
  _memoireCourante?._trace?.effets.add((cle, () => _applique(cle, effet)));
  _applique(cle, effet);
}

void _applique<T extends Object>(Object cle, void Function(T temoin) effet) {
  final temoin = Zone.current[cle];
  if (temoin is T) effet(temoin);
}

final Object _cleMemoire = Object();
final Object _cleObservateur = Object();

Memoire? get _memoireCourante => Zone.current[_cleMemoire] as Memoire?;

/// Ce qu'un calcul mémorisé a lu et fait : sa reprise n'est juste que si les
/// mêmes drapeaux se lisent encore, et elle doit refaire les mêmes gestes.
class _Trace {
  final Map<Object, Object?> lus = {};
  final List<(Object cle, void Function() geste)> effets = [];

  /// Lectures mémorisées déjà reportées dans celle-ci ([depend]).
  final Set<_Trace> incluses = Set.identity();

  /// La coupure devant une civilité a joué pendant ce calcul.
  bool coupeTitre = false;

  bool vaut() => lus.entries.every((e) => Zone.current[e.key] == e.value);
}

/// Mémoire des lectures d'un appel à `redact`. Aucun `toString` : elle porte du
/// texte en clair.
class Memoire {
  /// [verifie] : réservé aux tests, chaque résultat repris est recalculé et
  /// comparé ; les écarts sont comptés dans [divergences].
  Memoire({this.verifie = false});

  final bool verifie;
  int reprises = 0;
  int divergences = 0;

  /// Résultats gardés, par nature de lecture, réglages et texte.
  final Map<(String, String, String), List<(_Trace, Object)>> _resultats = {};

  /// P2-1129 : résultats des détecteurs du moteur, par instance de détecteur,
  /// réglages et texte.
  final Map<(Object, String, String), List<(_Trace, Object)>> _moteur = {};
  int reprisesDuMoteur = 0;
  final Map<Object, _Trace> _parResultat = Map.identity();
  _Trace? _trace;

  int get entrees =>
      [..._resultats.values, ..._moteur.values].fold(0, (n, l) => n + l.length);

  void _vide() {
    _resultats.clear();
    _moteur.clear();
    _parResultat.clear();
    _trace = null;
  }
}

/// Exécute [corps], un appel à `redact`, avec une mémoire neuve, vidée à la fin.
Future<T> avecMemoire<T>(Future<T> Function() corps) {
  final observateur =
      Zone.current[_cleObservateur] as Memoire Function()? ?? Memoire.new;
  final neuve = observateur();
  return runZoned(() async {
    try {
      return await corps();
    } finally {
      neuve._vide();
    }
  }, zoneValues: {_cleMemoire: neuve});
}

/// Réservé aux tests : chaque appel à `redact` de [corps] prend la mémoire que
/// rend [neuve], appelée une fois par appel.
Future<T> observeMemoire<T>(
        Memoire Function() neuve, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleObservateur: neuve});

/// Résultat de [calcul], lecture de [texte] de la nature [nature] : repris s'il
/// a déjà été calculé, dans cet appel, sous les mêmes réglages. Hors d'un appel
/// à `redact`, simple calcul. [empreinte] sert au seul mode vérification ;
/// [remplaceCoupe] dit que [calcul] remet lui-même à faux le témoin de coupure
/// devant une civilité : après lui, la valeur d'avant ne compte plus ;
/// [repere] désigne l'objet que l'appelant garde, pour [depend].
/// Le résultat ne doit pas être modifié par l'appelant.
T memoire<T extends Object>(String nature, String texte, T Function() calcul,
    {required String Function(T resultat) empreinte,
    Object Function(T resultat)? repere,
    bool remplaceCoupe = false}) {
  final m = _memoireCourante;
  if (m == null) return calcul();
  final connus =
      m._resultats.putIfAbsent((nature, Interrupteurs.etat(), texte), () => []);
  for (final (trace, resultat) in connus) {
    if (!trace.vaut()) continue;
    m.reprises++;
    if (m.verifie) {
      final (neuve, recalcul) = _calcule(m, calcul);
      final gestes = {for (final (cle, _) in trace.effets) cle};
      final refaits = {for (final (cle, _) in neuve.effets) cle};
      if (empreinte(recalcul) != empreinte(resultat as T) ||
          neuve.coupeTitre != trace.coupeTitre ||
          refaits.length != gestes.length ||
          !refaits.containsAll(gestes)) {
        m.divergences++;
      }
      _poseCoupe(trace, remplaceCoupe);
      return resultat;
    }
    _rejoue(m, trace, remplaceCoupe);
    return resultat as T;
  }
  final (trace, resultat) = _calcule(m, calcul);
  if (remplaceCoupe) _poseCoupe(trace, true);
  connus.add((trace, resultat));
  m._parResultat[repere?.call(resultat) ?? resultat] = trace;
  return resultat;
}

/// Refait, pour le calcul englobant et les témoins posés, ce que la lecture
/// reprise avait fait.
void _rejoue(Memoire m, _Trace trace, bool remplaceCoupe) {
  final dehors = m._trace;
  if (dehors != null) _reporte(dehors, trace);
  for (final (_, geste) in trace.effets) {
    geste();
  }
  _poseCoupe(trace, remplaceCoupe);
}

/// P2-1129 : [calcul], la lecture de [texte] par [detecteur], reprise si ce
/// même détecteur (l'instance, donc ses réglages) l'a déjà faite dans cet
/// appel sous les mêmes drapeaux. Hors d'un appel à `redact`, simple calcul.
///
/// [calcul] doit avoir tout lu avant de rendre son futur : c'est le cas des
/// détecteurs d'Écluse, synchrones en interne. Ne pas y passer un détecteur de
/// l'application, ni un NER.
Future<T> memoireDuMoteur<T>(
    Object detecteur, String texte, Future<T> Function() calcul,
    {required String Function(T resultat) empreinte}) {
  final m = _memoireCourante;
  if (m == null) return calcul();
  final connus =
      m._moteur.putIfAbsent((detecteur, Interrupteurs.etat(), texte), () => []);
  for (final (trace, resultat) in connus) {
    if (!trace.vaut()) continue;
    m.reprisesDuMoteur++;
    if (m.verifie) {
      final (neuve, recalcul) = _calcule(m, calcul);
      _poseCoupe(trace, false);
      return _compare(
          m, resultat as Future<T>, recalcul, trace, neuve, empreinte);
    }
    _rejoue(m, trace, false);
    return resultat as Future<T>;
  }
  final (trace, resultat) = _calcule(m, calcul);
  connus.add((trace, resultat as Object));
  return resultat;
}

Future<T> _compare<T>(Memoire m, Future<T> gardee, Future<T> neuve,
    _Trace trace, _Trace refaite, String Function(T) empreinte) async {
  final avant = await gardee;
  final gestes = {for (final (cle, _) in trace.effets) cle};
  final refaits = {for (final (cle, _) in refaite.effets) cle};
  if (empreinte(avant) != empreinte(await neuve) ||
      refaite.coupeTitre != trace.coupeTitre ||
      refaits.length != gestes.length ||
      !refaits.containsAll(gestes)) {
    m.divergences++;
  }
  return avant;
}

/// Laisse le témoin de coupure comme le calcul que [trace] décrit le laisse.
void _poseCoupe(_Trace trace, bool remplace) {
  if (remplace) {
    Interrupteurs.coupeTitreAppliquee = trace.coupeTitre;
  } else if (trace.coupeTitre) {
    Interrupteurs.coupeTitreAppliquee = true;
  }
}

/// Le calcul englobant se sert d'un résultat mémorisé que son appelant a gardé
/// sous [repere], sans repasser par [memoire] : il dépend des mêmes drapeaux et
/// porte les mêmes gestes. Rien n'est rejoué maintenant.
void depend(Object repere) {
  final m = _memoireCourante;
  final dehors = m?._trace;
  final trace = m?._parResultat[repere];
  if (dehors != null && trace != null) _reporte(dehors, trace);
}

/// Ce qu'une lecture mémorisée a lu et fait appartient aussi à l'englobante.
/// Une fois par lecture : sinon les gestes s'accumuleraient à chaque reprise.
void _reporte(_Trace dehors, _Trace trace) {
  if (!dehors.incluses.add(trace)) return;
  dehors.lus.addAll(trace.lus);
  dehors.effets.addAll(trace.effets);
  dehors.coupeTitre |= trace.coupeTitre;
}

(_Trace, T) _calcule<T>(Memoire m, T Function() calcul) {
  final dehors = m._trace;
  final trace = _Trace();
  final coupeAvant = Interrupteurs.coupeTitreAppliquee;
  Interrupteurs.coupeTitreAppliquee = false;
  m._trace = trace;
  try {
    final resultat = calcul();
    trace.coupeTitre = Interrupteurs.coupeTitreAppliquee;
    return (trace, resultat);
  } finally {
    m._trace = dehors;
    Interrupteurs.coupeTitreAppliquee |= coupeAvant;
    if (dehors != null) _reporte(dehors, trace);
  }
}

/// Réglages statiques des détecteurs. La lecture est synchrone : chacun est
/// remis en place avant de rendre la main.
abstract final class Interrupteurs {
  /// Faux pendant la lecture sans la civilité « Prof » (P2-976).
  static bool regleProf = true;

  /// Faux pendant la lecture sans la coupure devant une civilité (P2-976).
  static bool coupeTitre = true;

  /// Effet, et non réglage : vrai dès que la coupure ci-dessus a joué.
  static bool coupeTitreAppliquee = false;

  /// Faux pendant la lecture sans la règle des particules en capitales.
  static bool regleParticule = true;

  /// Faux seulement dans les tests qui mesurent sans la règle.
  static bool regleListe = true;

  /// Faux seulement dans les tests qui mesurent sans la règle.
  static bool regleIntroducteur = true;

  /// Faux seulement dans les tests qui mesurent sans la règle.
  static bool regleEtiquette = true;

  /// Vrai pendant que la prolongation lit les détecteurs voisins (P2-489).
  /// Certains (adresse, date de naissance) appellent le détecteur de noms : ce
  /// passage-là ne prolonge rien, ce qui évite toute récursion.
  static bool lectureDesVoisins = false;

  /// Vrai pendant le filet du sigle : le détecteur d'adresses y relit les noms,
  /// ce qui rejouerait le filet sans fin (P2-439).
  static bool filetEnCours = false;

  /// Réservé aux tests (prouver le filet seul) : jamais faux en production.
  static bool gardeSuite = true;

  /// Vrai pendant que les autres détecteurs sont interrogés pour le patronyme
  /// de P2-377 : leur rappel du détecteur de noms ne doit ni boucler ni le voir.
  static bool enVerification = false;

  /// Tous les réglages, un caractère chacun : à mettre dans la clé de toute
  /// lecture mémorisée. Ne contient rien du texte lu.
  static String etat() => [
        regleProf,
        coupeTitre,
        regleParticule,
        regleListe,
        regleIntroducteur,
        regleEtiquette,
        lectureDesVoisins,
        filetEnCours,
        gardeSuite,
        enVerification,
      ].map((b) => b ? '1' : '0').join();
}
