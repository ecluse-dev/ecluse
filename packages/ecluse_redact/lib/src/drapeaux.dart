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
/// d'ici. Aucune mémoire, aucun texte conservé.
library;

import 'dart:async';

/// Valeur posée par la zone courante sous [cle], ou `null`.
Object? drapeau(Object cle) => Zone.current[cle];

/// Applique [effet] au témoin que la zone courante porte sous [cle] ; sans
/// effet hors témoin.
void signale<T extends Object>(Object cle, void Function(T temoin) effet) {
  final temoin = Zone.current[cle];
  if (temoin is T) effet(temoin);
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
