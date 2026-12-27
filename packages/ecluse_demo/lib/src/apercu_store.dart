import 'dart:async';
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';

/// Un aperçu en attente de décision : la proposition, le dossier qui l'a
/// produite (il doit **survivre** jusqu'à l'envoi, sinon `Apercu.applique`
/// refuse la proposition) et le texte analysé.
final class ApercuEnCours {
  ApercuEnCours({
    required this.proposition,
    required this.dossier,
    required this.expire,
    required this.consigne,
    required this.dossierConsigne,
  });

  final Proposition proposition;
  final Dossier dossier;
  final DateTime expire;

  /// Détections de la consigne montrées à l'utilisateur (P2-1390), et le
  /// dossier à part qui les a produites : il ne sert qu'à valider les ajouts,
  /// jamais à masquer ce qui part.
  final Proposition consigne;
  final Dossier dossierConsigne;
  Timer? _minuteur;
}

/// Magasin en mémoire des aperçus entre `POST /api/apercu` et l'envoi
/// (P2-418, spec P2-417 § 1).
///
/// Garanties : identifiant aléatoire non devinable (16 octets), **usage
/// unique** ([prend] retire l'entrée), durée de vie courte, nombre borné (au
/// plus [maxEntrees] ; au-delà, la plus ancienne est fermée), et **fermeture
/// du dossier** à l'expiration, à l'éviction et à l'arrêt. La table de
/// correspondance vit dans le dossier : elle reste en mémoire, jamais sur
/// disque, jamais renvoyée ni journalisée.
final class ApercuStore {
  ApercuStore({
    this.maxEntrees = 8,
    this.duree = const Duration(minutes: 10),
    DateTime Function()? horloge,
    Random? hasard,
  })  : _horloge = horloge ?? DateTime.now,
        _hasard = hasard ?? Random.secure();

  final int maxEntrees;
  final Duration duree;
  final DateTime Function() _horloge;
  final Random _hasard;
  final Map<String, ApercuEnCours> _entrees = {};

  /// Nombre d'aperçus en attente (expirés exclus).
  int get taille {
    _purge();
    return _entrees.length;
  }

  /// Enregistre un aperçu et renvoie son identifiant.
  String ajoute(
    Proposition proposition,
    Dossier dossier, {
    required Proposition consigne,
    required Dossier dossierConsigne,
  }) {
    _purge();
    while (_entrees.length >= maxEntrees) {
      _retire(_entrees.keys.first);
    }
    final id = _nouvelId();
    final entree = ApercuEnCours(
      proposition: proposition,
      dossier: dossier,
      expire: _horloge().add(duree),
      consigne: consigne,
      dossierConsigne: dossierConsigne,
    );
    // Filet : même sans nouvel appel, le dossier est fermé à l'expiration.
    entree._minuteur = Timer(duree, () => _retire(id));
    _entrees[id] = entree;
    return id;
  }

  /// Consulte sans consommer (recalcul du risque). `null` si inconnu ou
  /// expiré.
  ApercuEnCours? consulte(String id) {
    _purge();
    return _entrees[id];
  }

  /// Retire l'aperçu pour l'envoyer : usage unique. `null` si inconnu, déjà
  /// utilisé ou expiré. Les dossiers ne sont **pas** fermés ici : l'appelant les
  /// ferme à la fin de son trajet.
  ApercuEnCours? prend(String id) {
    _purge();
    final e = _entrees.remove(id);
    e?._minuteur?.cancel();
    return e;
  }

  /// Ferme tous les dossiers en attente (arrêt du serveur, fin de test).
  void fermerTout() {
    for (final id in _entrees.keys.toList()) {
      _retire(id);
    }
  }

  void _purge() {
    final maintenant = _horloge();
    for (final id in _entrees.keys.toList()) {
      if (!maintenant.isBefore(_entrees[id]!.expire)) _retire(id);
    }
  }

  void _retire(String id) {
    final e = _entrees.remove(id);
    e?._minuteur?.cancel();
    e?.dossier.fermer();
    e?.dossierConsigne.fermer();
  }

  String _nouvelId() {
    final b = StringBuffer();
    for (var i = 0; i < 16; i++) {
      b.write(_hasard.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return b.toString();
  }
}
