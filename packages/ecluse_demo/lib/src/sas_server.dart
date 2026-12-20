import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:shelf/shelf.dart';

import 'server.dart'
    show
        hoteAutorise,
        maxCaracteresTexte,
        messageTexteTropLong,
        origineAutorisee,
        readBoundedBody;

/// Jeton typé tel que produit par `Ecluse.redact` : `[NOM_1]`, `[NIR_2]`…, ou
/// variante d'écriture d'un nom `[NOM_1.2]` (P2-400, groupe 3).
final _tokenPattern = RegExp(r'\[([A-Z_]+)_(\d+)(?:\.(\d+))?\]');

/// Table de correspondance d'une session du sas.
///
/// `Ecluse.redact` renumérote ses jetons à chaque appel : sans cette table,
/// `[NOM_1]` désignerait une personne au premier prompt et une autre au
/// suivant. La session attribue donc des jetons stables sur toute la
/// conversation : une même valeur garde le même jeton, une nouvelle valeur
/// reçoit le numéro suivant de son type.
///
/// Limite assumée : entre deux prompts, l'identité d'un nom repose sur la
/// valeur exacte. « Dupont » seul, après « Jean Dupont » dans un prompt
/// précédent, reçoit un jeton distinct (la fusion des mentions partielles
/// d'`Ecluse.redact` ne joue qu'à l'intérieur d'un même texte).
final class SasSession {
  SasSession({
    this.datesDeduites = false,
    DateTime Function()? horloge,
    DateTime Function()? maintenant,
  })  : _horloge = horloge ?? DateTime.now,
        _maintenant = maintenant ?? DateTime.now {
    lastUse = _maintenant();
  }

  /// Masquer aussi les dates de naissance déduites d'un âge. Désactivé par
  /// défaut : la règle masque trop de dates qui ne sont pas des naissances
  /// (décision 94, P2-488).
  final bool datesDeduites;

  /// Date du jour, lue seulement avec [datesDeduites], à la frontière du sas et jamais dans le moteur
  /// (P2-475) ; injectable pour des tests reproductibles.
  final DateTime Function() _horloge;

  /// Horloge de l'inactivité (P2-647), distincte de [_horloge] : celle des
  /// dates n'est jamais lue sans `--dates-deduites` (P2-475), celle-ci l'est à
  /// chaque utilisation. Injectable pour des tests à horloge virtuelle.
  final DateTime Function() _maintenant;

  final Map<String, String> _valueByToken = {};
  final Map<String, String> _tokenByIdentity = {};
  final Map<String, int> _counterByLabel = {};

  /// Dernier numéro de variante attribué par jeton de base de session.
  final Map<String, int> _variantesParBase = {};

  /// Dernière utilisation (masquage ou restauration) : sert à l'expiration
  /// par inactivité de [SasStore].
  late DateTime lastUse;

  /// Vide la table de correspondance de cette session (P2-647). Appelé quand
  /// la session expire, est fermée ou évincée : la table jeton ↔ valeur est
  /// ce qui permet de ré-identifier, elle ne reste pas en mémoire plus
  /// longtemps que nécessaire. Un objet de session conservé par erreur par un
  /// appelant ne restaure plus rien.
  void clear() {
    _valueByToken.clear();
    _tokenByIdentity.clear();
    _counterByLabel.clear();
    _variantesParBase.clear();
  }

  /// Masque [text] et renvoie le texte masqué avec des jetons de session,
  /// ainsi que le nombre d'entités détectées.
  Future<({String text, int entities})> redact(String text) async {
    lastUse = _maintenant();
    return _attribue(await _masque(text, datesDeduites ? _horloge() : null));
  }

  /// Détection et masquage par le moteur, sans aucune table de session : ce
  /// qui peut refuser le texte passe ici, avant [_attribue] (P2-807).
  static Future<RedactResult> _masque(String text, DateTime? jour) =>
      Ecluse.redact(text,
          dateDeReference:
              jour == null ? null : (jour.year, jour.month, jour.day));

  /// Remplace les jetons du moteur par ceux de la session. Synchrone : deux
  /// prompts simultanés ne se mélangent pas.
  ({String text, int entities}) _attribue(RedactResult result) {
    lastUse = _maintenant();
    final sessionTokenByLocal = <String, String>{};
    // Les jetons de base d'abord : une variante locale `[NOM_n.k]` se rattache
    // au jeton de session de sa base locale `[NOM_n]`.
    final entrees = [...result.mapping.entrees];
    entrees.sort((a, b) =>
        (_tokenPattern.matchAsPrefix(a.$1)?.group(3) == null ? 0 : 1) -
        (_tokenPattern.matchAsPrefix(b.$1)?.group(3) == null ? 0 : 1));
    for (final (jeton, valeur) in entrees) {
      final match = _tokenPattern.matchAsPrefix(jeton);
      if (match == null || match.end != jeton.length) {
        // Jeton de forme inattendue : on refuse plutôt que de laisser
        // passer un texte au masquage incertain.
        throw StateError('Jeton de forme inattendue.');
      }
      final label = match.group(1)!;
      final identity = '$label:$valeur';
      if (match.group(3) == null) {
        sessionTokenByLocal[jeton] = _tokenByIdentity.putIfAbsent(identity, () {
          final next = (_counterByLabel[label] ?? 0) + 1;
          _counterByLabel[label] = next;
          final token = '[${label}_$next]';
          _valueByToken[token] = valeur;
          return token;
        });
        continue;
      }
      // Variante : sa base locale est toujours dans la même table (sans
      // `Dossier`, la variante naît dans le même texte que sa base). Sans elle,
      // refus : jamais de renumérotation au hasard.
      final baseLocale = '[${label}_${match.group(2)}]';
      final baseSession = sessionTokenByLocal[baseLocale];
      if (baseSession == null) {
        throw StateError('Variante de jeton sans base.');
      }
      sessionTokenByLocal[jeton] = _tokenByIdentity.putIfAbsent(identity, () {
        final j = (_variantesParBase[baseSession] ?? 1) + 1;
        _variantesParBase[baseSession] = j;
        final token = '${baseSession.substring(0, baseSession.length - 1)}.$j]';
        _valueByToken[token] = valeur;
        return token;
      });
    }

    // Une seule passe : pas d'enchaînement de remplacements
    // ([NOM_1] -> [NOM_2] -> [NOM_3]).
    final masked = result.maskedText.replaceAllMapped(
      _tokenPattern,
      (m) => sessionTokenByLocal[m[0]!] ?? m[0]!,
    );
    return (text: masked, entities: result.entities.length);
  }

  /// Restaure les jetons de cette session présents dans [text] et rend aussi
  /// les jetons de forme connue restés dans le texte (sans crochets, inventés,
  /// traduits : P2-192). Type et numéro seulement, jamais de valeur.
  (String, List<JetonNonRestaure>) restore(String text) {
    lastUse = _maintenant();
    return Ecluse.restoreAvecRapport(
      text,
      TableDeCorrespondance.depuis(_valueByToken),
    );
  }
}

/// Sessions en mémoire uniquement : rien n'est jamais écrit sur disque ni
/// journalisé. Une session disparaît, **table vidée**, dans trois cas : elle
/// est inactive depuis [inactivite] (60 min par défaut, option A de la spec
/// P2-643, décision 141), elle est fermée par [ferme], ou, au-delà de
/// [maxSessions], c'est la moins récemment utilisée. Ses jetons ne sont alors
/// plus restaurables : une restauration sur une session disparue se comporte
/// comme sur une session inconnue (rien n'est restauré, chaque jeton de forme
/// connue est signalé).
///
/// Limite : l'expiration est **paresseuse**, constatée à la prochaine
/// demande ([sessionFor], [existing], [purge]) ; il n'y a pas de minuterie.
/// Un sas sans aucune requête garde donc en mémoire la table d'une session
/// déjà périmée jusqu'à la requête suivante. Pas de chiffrement : voir
/// `agent/specs/P2-643.md`.
final class SasStore {
  SasStore({
    this.maxSessions = 64,
    this.datesDeduites = false,
    this.inactivite = const Duration(minutes: 60),
    DateTime Function()? horloge,
    DateTime Function()? maintenant,
  })  : _horloge = horloge,
        _maintenant = maintenant ?? DateTime.now {
    if (inactivite <= Duration.zero) {
      throw ArgumentError('La durée d\'inactivité doit être positive.');
    }
  }

  final int maxSessions;

  /// Transmis à chaque session (voir [SasSession.datesDeduites]).
  final bool datesDeduites;

  /// Durée sans utilisation au bout de laquelle une session est effacée.
  final Duration inactivite;
  final DateTime Function()? _horloge;
  final DateTime Function() _maintenant;
  final Map<String, SasSession> _sessions = {};

  bool _perimee(SasSession s) =>
      _maintenant().difference(s.lastUse) >= inactivite;

  void _oublie(String id) => _sessions.remove(id)?.clear();

  /// Efface toutes les sessions inactives depuis [inactivite].
  void purge() {
    for (final id in [
      for (final e in _sessions.entries)
        if (_perimee(e.value)) e.key
    ]) {
      _oublie(id);
    }
  }

  SasSession sessionFor(String id) {
    purge();
    final existing = _sessions.remove(id);
    final session = existing ??
        SasSession(
            datesDeduites: datesDeduites,
            horloge: _horloge,
            maintenant: _maintenant);
    _sessions[id] = session; // réinsertion = plus récente en fin de table
    while (_sessions.length > maxSessions) {
      _oublie(_sessions.keys.first);
    }
    return session;
  }

  /// Masque [text] dans la session [id], ouverte au besoin **après** la
  /// détection (P2-807) : un texte refusé par le moteur (budget des nombres
  /// dictés) ne crée aucune session et n'en efface aucune autre, comme un
  /// refus de taille. Avant, la session du texte refusé était ouverte d'abord,
  /// et 64 refus à la suite effaçaient toutes les tables en cours.
  Future<({String text, int entities})> redact(String id, String text) async {
    // Une session déjà ouverte est marquée utilisée dès maintenant : elle ne
    // doit être ni périmée ni évincée pendant la détection.
    if (existing(id) != null) sessionFor(id).lastUse = _maintenant();
    final result = await SasSession._masque(
        text, datesDeduites ? (_horloge ?? DateTime.now)() : null);
    return sessionFor(id)._attribue(result);
  }

  /// Session existante, ou `null` : une restauration ne crée jamais de
  /// session. Une session inactive depuis [inactivite] est effacée ici même.
  SasSession? existing(String id) {
    final s = _sessions[id];
    if (s != null && _perimee(s)) {
      _oublie(id);
      return null;
    }
    return s;
  }

  /// Ferme la session [id] : table vidée tout de suite. Vrai si elle existait.
  bool ferme(String id) {
    final existait = _sessions.containsKey(id);
    _oublie(id);
    return existait;
  }
}

/// Lit les arguments de lancement du sas : vrai si `--dates-deduites` est
/// présent. Tout autre argument est refusé : une option mal écrite, ignorée
/// en silence, ferait croire à un masquage qui n'a pas lieu. Le message ne
/// reprend pas l'argument reçu.
bool optionDatesDeduites(List<String> args) {
  if (args.any((a) => a != '--dates-deduites')) {
    throw const FormatException(
        'argument inconnu (seule option acceptée : --dates-deduites).');
  }
  return args.isNotEmpty;
}

/// Taille maximale du corps d'une requête au sas (8 Mio). Un prompt de
/// Claude Code, même avec des fichiers collés, tient très en dessous ; un
/// corps lu sans plafond laisserait un processus local épuiser la mémoire
/// du sas (P2-433). Au-delà : 413, et le mod bloque l'envoi du prompt.
const int maxSasBodyBytes = 8 << 20;

/// Handler du sas Écluse pour Claude Code (mod `ecluse-sas`).
///
/// - `POST /v1/redact`  `{session, text}` → `{text, entities}`
/// - `POST /v1/restore` `{session, text}` → `{text, nonRestaures}`, où
///   `nonRestaures` liste `{type, numero}` des jetons de forme connue restés
///   dans le texte (P2-192) ; le champ `text` est inchangé pour les clients
///   existants.
///
/// Toute anomalie renvoie un code d'erreur HTTP : le mod bloque alors
/// l'envoi du prompt. La table de correspondance ne sort jamais du
/// processus. Aucun texte n'est journalisé, seulement des compteurs.
Handler buildSasHandler({SasStore? store}) {
  final sessions = store ?? SasStore();
  return (Request request) async {
    // En-tête Host exigé (P2-433) et lu brut (P2-442) : motif fixe, sans
    // écho de l'hôte reçu ni de quoi que ce soit de la requête.
    if (!hoteAutorise(request)) {
      return Response.forbidden('Hôte refusé.');
    }
    // `Origin` lu aussi (P2-664) : second verrou, après le `Content-Type`.
    if (!origineAutorisee(request)) {
      return Response.forbidden('Origine refusée.');
    }
    final path = request.url.path;
    if (request.method != 'POST' ||
        (path != 'v1/redact' && path != 'v1/restore')) {
      return Response.notFound('Route inconnue.');
    }
    // Un navigateur ne peut pas envoyer de JSON vers une autre origine
    // sans requête préalable CORS, que ce serveur ne valide jamais.
    final contentType = request.headers['content-type'] ?? '';
    if (!contentType.startsWith('application/json')) {
      return Response(415, body: 'JSON attendu.');
    }

    final String session;
    final String text;
    try {
      final bytes = await readBoundedBody(request, maxSasBodyBytes);
      if (bytes == null) {
        return Response(413, body: 'Requête trop volumineuse.');
      }
      final body = jsonDecode(utf8.decode(bytes));
      if (body is! Map<String, dynamic> ||
          body['session'] is! String ||
          body['text'] is! String) {
        return Response.badRequest(body: 'Champs session et text attendus.');
      }
      session = body['session'] as String;
      text = body['text'] as String;
    } on FormatException {
      return Response.badRequest(body: 'JSON invalide.');
    }
    if (session.isEmpty || session.length > 128) {
      return Response.badRequest(body: 'Identifiant de session invalide.');
    }

    if (path == 'v1/redact') {
      // Avant `sessionFor` : un refus ne crée ni n'évince aucune session. La
      // restauration ne lance pas le moteur, elle n'a pas cette borne.
      if (text.length > maxCaracteresTexte) {
        stdout.writeln('Écluse sas : texte trop long, prompt refusé.');
        return Response(413, body: messageTexteTropLong);
      }
      try {
        final out = await sessions.redact(session, text);
        stdout.writeln('Écluse sas : texte masqué (${out.entities} entités).');
        return _json({'text': out.text, 'entities': out.entities});
      } on TexteTropLourdException {
        // Motif lisible plutôt que « Échec du masquage » (P2-795). Levé avant
        // l'ouverture de la session : aucune table créée, changée ni effacée.
        stdout.writeln('Écluse sas : trop de nombres dictés, prompt refusé.');
        return Response(413, body: TexteTropLourdException.message);
      } catch (_) {
        stdout.writeln('Écluse sas : échec du masquage, prompt refusé.');
        return Response.internalServerError(body: 'Échec du masquage.');
      }
    }

    final known = sessions.existing(session);
    // Session inconnue : rien n'est restauré, et tout jeton de forme connue
    // du texte est signalé comme tel.
    final (restaure, nonRestaures) = known == null
        ? Ecluse.restoreAvecRapport(
            text, TableDeCorrespondance.depuis(const {}))
        : known.restore(text);
    // Compteurs seulement : ni texte, ni type, ni numéro dans la sortie.
    stdout.writeln('Écluse sas : réponse restaurée '
        '(${nonRestaures.length} jeton(s) non restauré(s)).');
    return _json({
      'text': restaure,
      'nonRestaures': [
        for (final j in nonRestaures) {'type': j.type, 'numero': j.numero},
      ],
    });
  };
}

Response _json(Object payload) => Response.ok(
      jsonEncode(payload),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
