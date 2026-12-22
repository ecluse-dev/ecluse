import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart' show EntityType;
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
/// Les mots des noms déjà masqués dans la session sont retenus comme
/// patronymes connus (`PatronymesConnus`, P2-243) : « Kowalski » seul, après
/// « M. Kowalski » dans un prompt précédent, est masqué au lieu de partir en
/// clair. Limite assumée : il reçoit un jeton **distinct** (l'identité d'un nom
/// entre deux prompts repose sur la valeur exacte, comme la règle N1 d'un
/// `Dossier`), et un mot retenu écrit en minuscules n'est pas rattrapé.
final class SasSession {
  SasSession({
    bool datesDeduites = false,
    DateTime Function()? horloge,
    DateTime Function()? maintenant,
  }) : this._numerotee(_Numerotation(0),
            datesDeduites: datesDeduites,
            horloge: horloge,
            maintenant: maintenant);

  /// Session dont les numéros viennent de [_numeros], que [SasStore] garde
  /// après l'effacement de la table.
  SasSession._numerotee(
    this._numeros, {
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

  /// Derniers numéros attribués : **non** vidés par [clear] (défaut A).
  final _Numerotation _numeros;

  /// Mots des noms masqués dans cette session, retenus comme patronymes
  /// connus pour les textes suivants. Vidés par [clear], avec la table.
  final Set<String> _patronymes = {};

  /// Dernier numéro de variante attribué par jeton de base de session.
  final Map<String, int> _variantesParBase = {};

  /// Dernière utilisation (masquage ou restauration) : sert à l'expiration
  /// par inactivité de [SasStore].
  late DateTime lastUse;

  /// Vide la table de correspondance de cette session (P2-647). Appelé quand
  /// la session expire, est fermée ou évincée : la table jeton ↔ valeur est
  /// ce qui permet de ré-identifier, elle ne reste pas en mémoire plus
  /// longtemps que nécessaire. Un objet de session conservé par erreur par un
  /// appelant ne restaure plus rien. Les patronymes retenus sont effacés
  /// aussi ; seuls les derniers numéros attribués restent (dans [SasStore]),
  /// pour qu'un numéro déjà donné à Claude ne désigne jamais une autre
  /// personne : ils ne portent aucune valeur.
  void clear() {
    _valueByToken.clear();
    _tokenByIdentity.clear();
    _variantesParBase.clear();
    _patronymes.clear();
  }

  /// Masque [text] et renvoie le texte masqué avec des jetons de session,
  /// ainsi que le nombre d'entités détectées.
  Future<({String text, int entities})> redact(String text) async {
    lastUse = _maintenant();
    return _attribue(
        await _masque(
            text, datesDeduites ? _horloge() : null, _patronymesConnus()),
        text);
  }

  /// Détection et masquage par le moteur, sans aucune table de session : ce
  /// qui peut refuser le texte passe ici, avant [_attribue] (P2-807). Avec
  /// [connus], la détection passe par un `Dossier` d'un seul texte, fermé
  /// aussitôt : c'est la voie de la bibliothèque pour une liste de patronymes
  /// (P2-243). Les jetons de ce dossier sont ensuite remplacés par ceux de la
  /// session, comme sans liste.
  static Future<RedactResult> _masque(
      String text, DateTime? jour, PatronymesConnus? connus) async {
    final date = jour == null ? null : (jour.year, jour.month, jour.day);
    if (connus == null) return Ecluse.redact(text, dateDeReference: date);
    final dossier = Dossier(patronymesConnus: connus);
    try {
      return await Ecluse.redact(text, dossier: dossier, dateDeReference: date);
    } finally {
      dossier.fermer();
      connus.vider();
    }
  }

  /// Copie des patronymes retenus, ou `null` s'il n'y en a aucun.
  PatronymesConnus? _patronymesConnus() =>
      _patronymes.isEmpty ? null : PatronymesConnus(_patronymes);

  /// Retient les mots de [valeur] (valeur d'un nom masqué) comme patronymes
  /// connus, quel que soit leur ordre (« KOWALSKI Paul », « Paul Kowalski ») :
  /// le dernier mot n'est pas toujours le patronyme. Prénoms compris : un
  /// prénom déjà masqué dans la session est masqué aussi quand il revient
  /// seul (surmasquage mesuré par `bench/mesure_sas_session.dart prenoms`).
  ///
  /// Apostrophes et tirets sont d'abord ramenés à leur forme simple (’ et ʼ
  /// en ', tiret insécable U+2011 et trait d'union U+2010 en -). Sont écartés :
  /// civilités et titres, en toute casse (« MME », « DR », « Mr. »), lus dans
  /// les listes de `NameDetector` ; particules (« de La Fontaine » ne retient
  /// que « Fontaine », jamais « La ») ; initiales (« K. »). Une particule
  /// élidée est détachée (« d'Artigues » retient « Artigues »). Un nom
  /// composé est retenu en entier et par parties (« Durand-Lefèvre »,
  /// « Durand », « Lefèvre »). Chaque mot est validé **seul** par
  /// `PatronymesConnus` : un mot refusé (sigle clinique « EVA », mot d'une
  /// lettre) est écarté sans bloquer les autres ni la session, et sa valeur
  /// n'est écrite nulle part.
  ///
  /// Seule une mention **complète** est retenue, comme le patronyme établi
  /// d'un `Dossier` (P2-14) : civilité ou titre dans la valeur, deux mots de
  /// nom au moins, ou, juste avant l'entité sur la même ligne ([avant] est le
  /// texte qui la précède), une civilité ou un titre écrit avec une majuscule
  /// (« DR KOWALSKI » : le titre reste hors de la valeur) ou un mot de nom de
  /// naissance (« née Kowalski »). Un mot détecté seul sans ce contexte peut
  /// être un faux positif du détecteur (« Contact » en tête de ligne) : le
  /// retenir le masquerait dans toute la session.
  void _retiensPatronymes(String valeur, String avant) {
    final mots = _normalise(valeur).split(RegExp(r'\s+'))
      ..removeWhere((m) => m.isEmpty);
    final noms = <String>[];
    for (final m in mots) {
      if (_estCiviliteOuTitre(m) ||
          _particules.contains(m.toLowerCase()) ||
          m.endsWith('.')) {
        continue;
      }
      final elision = _particuleElidee.firstMatch(m);
      noms.add(elision == null ? m : m.substring(elision.end));
    }
    final precedent = _motPrecedent.firstMatch(_normalise(avant))?.group(1);
    final complete = noms.length >= 2 ||
        mots.any(_estCiviliteOuTitre) ||
        (precedent != null &&
            (_marqueursDeNaissance.contains(precedent.toLowerCase()) ||
                (_majusculeInitiale.hasMatch(precedent) &&
                    _estCiviliteOuTitre(precedent))));
    if (!complete) return;
    for (final mot in noms) {
      for (final candidat in {mot, ...mot.split('-')}) {
        if (candidat.isEmpty || _patronymes.contains(candidat)) continue;
        try {
          PatronymesConnus([candidat]);
          _patronymes.add(candidat);
        } on PatronymesRefusesException {
          // Écarté seul ; l'exception ne porte que des comptes.
        }
      }
    }
  }

  /// Remplace les jetons du moteur par ceux de la session. Synchrone : deux
  /// prompts simultanés ne se mélangent pas.
  ({String text, int entities}) _attribue(RedactResult result, String texte) {
    lastUse = _maintenant();
    for (final e in result.entities) {
      if (e.type != EntityType.nom) continue;
      _retiensPatronymes(
          e.value, texte.substring(max(0, e.start - 40), e.start));
    }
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
          final token = '[${label}_${_numeros.suivant(label)}]';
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

/// Civilité de genre ou titre professionnel des listes de `NameDetector`,
/// quelle que soit la casse : le mot tel quel, puis avec une seule majuscule
/// initiale (« DR » → « Dr », « MR. » → « Mr. », « MME » → « Mme »).
bool _estCiviliteOuTitre(String mot) {
  if (mot.isEmpty) return false;
  final casseDeTitre = mot[0].toUpperCase() + mot.substring(1).toLowerCase();
  return NameDetector.estCiviliteDeGenre(mot) ||
      NameDetector.estTitreProfessionnel(mot) ||
      NameDetector.estCiviliteDeGenre(casseDeTitre) ||
      NameDetector.estTitreProfessionnel(casseDeTitre);
}

/// Apostrophes typographiques et tirets insécables ramenés à la forme simple.
String _normalise(String s) =>
    s.replaceAll(RegExp('[’ʼ]'), "'").replaceAll(RegExp('[‐‑]'), '-');

/// Particule élidée collée à un nom : « d'Artigues », « L'Hermitte ».
final _particuleElidee = RegExp(r"^[dDlL]'(?=\p{Lu})", unicode: true);

/// Dernier mot avant l'entité, sur la même ligne.
final _motPrecedent = RegExp(r'(\S+)[ \t ]+$');

final _majusculeInitiale = RegExp(r'^\p{Lu}', unicode: true);

/// Mots qui annoncent un nom de naissance ou d'usage : « Mme Martin née
/// Kowalski ». Comparés en minuscules.
const _marqueursDeNaissance = {'né', 'née', 'épouse', 'ép.', 'veuve'};

/// Particules, jamais retenues comme patronymes. Comparées en minuscules.
const _particules = {
  'de', 'du', 'des', 'd\'', 'le', 'la', 'les', 'l\'', 'van', 'von', 'der', //
  'den', 'di', 'da', 'del', 'della',
};

/// Numérotation d'une session : dernier numéro attribué par libellé de jeton,
/// à partir d'un décalage. [SasStore] la garde après l'effacement de la table
/// (expiration, fermeture, éviction) : un numéro donné à Claude n'est jamais
/// réattribué dans la même session (défaut A). Ne contient aucune valeur.
final class _Numerotation {
  _Numerotation(this._depart);

  final int _depart;
  final Map<String, int> _derniers = {};

  int suivant(String libelle) =>
      _derniers[libelle] = (_derniers[libelle] ?? _depart) + 1;
}

/// Bornes du décalage tiré au hasard pour une session (option
/// `numerotationDecalee` de [SasStore]), celles du `Dossier` de P2-652.
const _decalageMinimal = 1000;
const _decalageMaximal = 9000;

/// Sessions en mémoire uniquement : rien n'est jamais écrit sur disque ni
/// journalisé. Une session disparaît, **table vidée**, dans trois cas : elle
/// est inactive depuis [inactivite] (60 min par défaut, option A de la spec
/// P2-643, décision 141), elle est fermée par [ferme], ou, au-delà de
/// [maxSessions], c'est la moins récemment utilisée. Ses jetons ne sont alors
/// plus restaurables : une restauration sur une session disparue se comporte
/// comme sur une session inconnue (rien n'est restauré, chaque jeton de forme
/// connue est signalé).
///
/// Les **derniers numéros** de chaque session (jamais ses valeurs) survivent à
/// sa disparition : la même session, rouverte, continue sa numérotation au
/// lieu de repartir de 1. Avec [numerotationDecalee] (`Random.secure()` au
/// lancement réel, `bin/sas.dart`), chaque session part d'un décalage tiré dans
/// [1000, 9000] : après un redémarrage du sas, un jeton d'avant ne désigne une
/// personne d'après que si les plages de numéros se recouvrent (probabilité
/// dans `LIMITES.md`, « Restauration »). Sans aléa (tests), les numéros partent
/// de 1. Limite : une entrée de numérotation par identifiant de session déjà
/// vu, sans plafond, pour la durée du processus.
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
    Random? numerotationDecalee,
  })  : _horloge = horloge,
        _maintenant = maintenant ?? DateTime.now,
        _alea = numerotationDecalee {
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
  final Random? _alea;
  final Map<String, SasSession> _sessions = {};

  /// Numérotation de chaque session déjà ouverte, gardée après sa disparition.
  final Map<String, _Numerotation> _numerotations = {};

  _Numerotation _numerotation(String id) => _numerotations.putIfAbsent(id, () {
        final alea = _alea;
        return _Numerotation(alea == null
            ? 0
            : _decalageMinimal +
                alea.nextInt(_decalageMaximal - _decalageMinimal + 1));
      });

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
        SasSession._numerotee(_numerotation(id),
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
    // Ses patronymes retenus servent à la détection ; une session absente ou
    // périmée n'en a aucun.
    final ouverte = existing(id);
    if (ouverte != null) sessionFor(id).lastUse = _maintenant();
    final result = await SasSession._masque(
        text,
        datesDeduites ? (_horloge ?? DateTime.now)() : null,
        ouverte?._patronymesConnus());
    return sessionFor(id)._attribue(result, text);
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
