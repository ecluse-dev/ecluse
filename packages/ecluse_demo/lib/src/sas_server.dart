import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart' show DetectedEntity, EntityType;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:shelf/shelf.dart';

import 'server.dart'
    show
        hoteAutorise,
        maxCaracteresTexte,
        messageTableauAmbigu,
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
/// clair.
///
/// La détection passe aussi par un [Dossier] gardé avec la session (P2-1313),
/// qui apprend un nom seul lu par son contexte (« que Zebesque a chuté »). La
/// session numérote d'abord par valeur écrite : avec les seuls numéros du
/// dossier, une mention ambiguë (deux « Quorvaux ») en recevrait un nouveau à
/// chaque message. Une écriture nouvelle que le dossier reconnaît comme la
/// même personne (« Julie Zorbel » après « Mme Julie Zorbel ») devient la
/// variante suivante de son numéro de session (P2-1564). Limite assumée :
/// « Kowalski » seul reçoit un jeton distinct du nom complet.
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

  /// Jeton de base `NOM` du dossier de la session → jeton de base de la
  /// session (P2-1564). Des numéros seulement, aucune valeur.
  final Map<String, String> _baseParDossier = {};

  /// Dernière utilisation (masquage ou restauration) : sert à l'expiration
  /// par inactivité de [SasStore].
  late DateTime lastUse;

  /// Mémoire de détection de la session (P2-1313), ouverte au premier texte
  /// masqué avec succès. Elle porte des valeurs : [clear] la ferme.
  Dossier? _dossier;

  /// Vide la table de correspondance de cette session (P2-647). Appelé quand
  /// la session expire, est fermée ou évincée : la table jeton ↔ valeur est
  /// ce qui permet de ré-identifier, elle ne reste pas en mémoire plus
  /// longtemps que nécessaire. Un objet de session conservé par erreur par un
  /// appelant ne restaure plus rien, et ne masque plus : son dossier, fermé,
  /// refuse ([DossierFermeException]). Les patronymes retenus sont effacés
  /// aussi ; seuls les derniers numéros attribués restent (dans [SasStore]),
  /// pour qu'un numéro déjà donné à Claude ne désigne jamais une autre
  /// personne : ils ne portent aucune valeur.
  void clear() {
    _valueByToken.clear();
    _tokenByIdentity.clear();
    _variantesParBase.clear();
    _baseParDossier.clear();
    _patronymes.clear();
    _dossier?.fermer();
  }

  /// Masque [text] et renvoie le texte masqué avec des jetons de session,
  /// ainsi que le nombre d'entités détectées.
  Future<({String text, int entities})> redact(String text) async {
    lastUse = _maintenant();
    final dossier = _dossier ?? Dossier();
    final result = await _masque(
        text, datesDeduites ? _horloge() : null, _patronymesConnus(), dossier);
    _garde(dossier);
    return _attribue(result, text, duDossier: identical(_dossier, dossier));
  }

  /// Attache [dossier] à la session après un masquage réussi : un texte refusé
  /// n'en laisse aucun (P2-807). Un dossier fermé entre-temps (session effacée
  /// pendant la détection) n'est pas repris, et celui d'un premier message
  /// simultané déjà attaché reste.
  void _garde(Dossier dossier) {
    if (dossier.estFerme) return;
    if (_dossier == null) {
      _dossier = dossier;
    } else if (!identical(_dossier, dossier)) {
      dossier.fermer();
    }
  }

  /// Détection et masquage par le moteur, sans aucune table de session : ce
  /// qui peut refuser le texte passe ici, avant [_attribue] (P2-807). La
  /// détection lit [dossier] (P2-1313) et, avec [connus], les noms que la
  /// session a retenus : le dossier n'apprend que le patronyme d'une mention
  /// complète, la session retient aussi les prénoms. Les jetons du dossier
  /// sont ensuite remplacés par ceux de la session.
  static Future<RedactResult> _masque(String text, DateTime? jour,
      PatronymesConnus? connus, Dossier dossier) async {
    final date = jour == null ? null : (jour.year, jour.month, jour.day);
    try {
      if (connus != null) {
        dossier
          ..ajouterPatronymes(connus)
          // P2-1279 : ces noms ont déjà été masqués dans la session,
          // « quorvaux » en minuscules compris.
          ..ajouterNomsDejaMasques(connus);
      }
      final avec =
          await Ecluse.redact(text, dossier: dossier, dateDeReference: date);
      // La seconde lecture ne coûte que si un ajout est à vérifier.
      if (!avec.entities.any(_aVerifier)) return avec;
      return _sansAjoutsDouteux(
          avec, await _masqueSansMemoire(text, date, connus));
    } finally {
      connus?.vider();
    }
  }

  /// Masquage sans le dossier de la session : les seuls noms retenus, lus par
  /// un dossier d'un seul texte fermé aussitôt (P2-243).
  static Future<RedactResult> _masqueSansMemoire(
      String text, (int, int, int)? date, PatronymesConnus? connus) async {
    if (connus == null) return Ecluse.redact(text, dateDeReference: date);
    final seul = Dossier(patronymesConnus: connus)
      ..ajouterNomsDejaMasques(connus);
    try {
      return await Ecluse.redact(text, dossier: seul, dateDeReference: date);
    } finally {
      seul.fermer();
    }
  }

  /// Un nom que [PatronymesConnus] refuse (sigle clinique « EVA », mot d'une
  /// lettre) : la mémoire du dossier ne suffit pas à le masquer.
  ///
  /// Un nom écrit tout en minuscules n'est pas vérifié (P2-1605, choix C du
  /// mainteneur) : il reste masqué comme dans la bibliothèque, au prix du mot
  /// ordinaire homonyme (« un petit pain » après « Mme Petit »), qui se
  /// restaure. Une fuite ne se rattrape pas.
  ///
  /// Un sigle tapé en minuscules (« eva », « ide », « gir ») reste un sigle :
  /// il est jugé sur ses capitales, seule forme que [PatronymesConnus] refuse.
  static bool _aVerifier(DetectedEntity e) {
    if (e.type != EntityType.nom) return false;
    final enMinuscules = e.value == e.value.toLowerCase();
    try {
      PatronymesConnus([enMinuscules ? e.value.toUpperCase() : e.value])
          .vider();
      return false;
    } on PatronymesRefusesException {
      return true;
    }
  }

  /// [avec] moins les noms à vérifier que [sans] ne touche à aucun caractère :
  /// ils repartent en clair, comme avant le dossier. Les jetons `[NOM_…]` du
  /// texte masqué suivent l'ordre des entités ; au moindre écart entre les
  /// deux, le jeton reste.
  static RedactResult _sansAjoutsDouteux(RedactResult avec, RedactResult sans) {
    final noms = [
      for (final e in avec.entities)
        if (e.type == EntityType.nom) e
    ];
    final valeurs = {for (final (jeton, v) in avec.mapping.entrees) jeton: v};
    final rendus = <DetectedEntity>{};
    final gardes = <String>{};
    var rang = 0;
    final texte = avec.maskedText.replaceAllMapped(_tokenPattern, (m) {
      final jeton = m[0]!;
      if (m[1] != entityTypeLabel(EntityType.nom)) {
        gardes.add(jeton);
        return jeton;
      }
      final e = rang < noms.length ? noms[rang] : null;
      rang++;
      if (e != null &&
          valeurs[jeton] == e.value &&
          _aVerifier(e) &&
          !sans.entities.any((s) => s.start < e.end && s.end > e.start)) {
        rendus.add(e);
        return e.value;
      }
      gardes.add(jeton);
      return jeton;
    });
    return RedactResult(
      maskedText: texte,
      mapping: TableDeCorrespondance.depuis({
        for (final (jeton, v) in avec.mapping.entrees)
          if (gardes.contains(jeton)) jeton: v
      }),
      entities: [
        for (final e in avec.entities)
          if (!rendus.contains(e)) e
      ],
    );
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
  /// n'est écrite nulle part. La ponctuation collée est retirée (« Quenelec,
  /// Odette », « (née Quenelec) ») et un nom de fichier est découpé
  /// ([_motsDeFichier]).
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
    final mots = [
      for (final m in _normalise(valeur).split(RegExp(r'\s+')))
        ..._motsDeFichier(_sansPonctuation(m)),
    ]..removeWhere((m) => m.isEmpty);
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
    final mot = _motPrecedent.firstMatch(_normalise(avant))?.group(1);
    final precedent = mot == null ? null : _sansPonctuation(mot);
    final complete = noms.length >= 2 ||
        mots.any(_estCiviliteOuTitre) ||
        (precedent != null &&
            (_marqueursDeNaissance.contains(precedent.toLowerCase()) ||
                (_majusculeInitiale.hasMatch(precedent) &&
                    _estCiviliteOuTitre(precedent))));
    if (!complete) return;
    for (final mot in noms) {
      for (final candidat in {mot, ...mot.split('-')}) {
        if (candidat.isEmpty ||
            _particules.contains(candidat.toLowerCase()) ||
            _patronymes.contains(candidat)) {
          continue;
        }
        try {
          PatronymesConnus([candidat]);
          _patronymes.add(candidat);
        } on PatronymesRefusesException {
          // Écarté seul ; l'exception ne porte que des comptes.
        }
      }
    }
  }

  /// Note à quel numéro de session correspond chaque numéro `NOM` du dossier.
  /// Le premier lien reste : un numéro déjà montré ne change pas de personne.
  void _retiensBases(Map<String, String> sessionTokenByLocal) {
    final nom = entityTypeLabel(EntityType.nom);
    for (final MapEntry(key: local, value: session)
        in sessionTokenByLocal.entries) {
      final duDossier = _tokenPattern.matchAsPrefix(local)!;
      if (duDossier[1] != nom) continue;
      _baseParDossier.putIfAbsent('[${nom}_${duDossier[2]}]',
          () => '[${nom}_${_tokenPattern.matchAsPrefix(session)![2]}]');
    }
  }

  /// Remplace les jetons du moteur par ceux de la session. Synchrone : deux
  /// prompts simultanés ne se mélangent pas. [duDossier] : [result] numérote
  /// avec le dossier gardé par la session. De deux premiers messages simultanés,
  /// un seul dossier est gardé ; les numéros de l'autre ne rattachent rien.
  ({String text, int entities}) _attribue(RedactResult result, String texte,
      {required bool duDossier}) {
    lastUse = _maintenant();
    // P2-1870 : une rangée « Prénom→Nom » donne un jeton par cellule, mais se
    // retient comme une seule mention.
    for (final e in Ecluse.mentionsEntieres(result.entities)) {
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
      // Variante : rattachée au numéro de sa base, lue dans le même texte ou
      // dans un message précédent du dossier (P2-1564). Base inconnue de la
      // session : numéro neuf.
      final baseLocale = '[${label}_${match.group(2)}]';
      final jetonDeBase = sessionTokenByLocal[baseLocale] ??
          (duDossier ? _baseParDossier[baseLocale] : null);
      if (jetonDeBase == null) {
        sessionTokenByLocal[jeton] = _tokenByIdentity.putIfAbsent(identity, () {
          final token = '[${label}_${_numeros.suivant(label)}]';
          _valueByToken[token] = valeur;
          return token;
        });
        continue;
      }
      // La base locale peut être elle-même une variante de session (« QUENELEC
      // et Quenelec » après « M. Quenelec, QUENELEC ») : on remonte à sa racine.
      // `[NOM_1.2.2]` ne serait reconnu ni par la restauration ni par le mod.
      final racine = _tokenPattern.matchAsPrefix(jetonDeBase)!;
      final baseSession = '[${racine.group(1)}_${racine.group(2)}]';
      sessionTokenByLocal[jeton] = _tokenByIdentity.putIfAbsent(identity, () {
        final j = (_variantesParBase[baseSession] ?? 1) + 1;
        _variantesParBase[baseSession] = j;
        final token = '${baseSession.substring(0, baseSession.length - 1)}.$j]';
        _valueByToken[token] = valeur;
        return token;
      });
    }

    if (duDossier) _retiensBases(sessionTokenByLocal);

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
    return _restaure(text, _valueByToken);
  }
}

/// Restaure [text] avec [table] et rend les jetons à signaler : ceux du rapport
/// du moteur, plus les jetons **déformés** que ce rapport ne voit pas
/// (`[nom-1]`, `[NOM 99]`, `[NOM_1.2.2]`, `NOM\_1`). Sans eux, le mod écrirait
/// un jeton sur le disque sans rien signaler. Le libellé d'un type connu est
/// rendu dans sa forme émise (`nom` → `NOM`) : le mod distingue ainsi un jeton
/// d'un indice de code (`[idx_1]`), que le moteur signale aussi.
///
/// La recherche se fait sur le texte **avant** restauration, où chaque jeton
/// restaurable est effacé : une valeur ou un littéral de forme jeton rendu par
/// `[LITTERAL_n]` n'est jamais signalé.
(String, List<JetonNonRestaure>) _restaure(
    String text, Map<String, String> table) {
  final (restaure, rapport) =
      Ecluse.restoreAvecRapport(text, TableDeCorrespondance.depuis(table));
  final squelette = Ecluse.restoreAvecRapport(text,
      TableDeCorrespondance.depuis({for (final j in table.keys) j: '[]'})).$1;
  final vide = TableDeCorrespondance.depuis(const {});
  return (
    restaure,
    [
      for (final j in rapport)
        if (j == JetonNonRestaure.reponseJsonInvalide)
          j
        else
          JetonNonRestaure(_libelleEmis(j.type) ?? j.type, j.numero,
              parRepli: j.parRepli),
      for (final motif in [_jetonDeforme, _jetonEchappeSansCrochets])
        for (final m in motif.allMatches(squelette))
          if (Ecluse.restoreAvecRapport(m[0]!, vide).$2.isEmpty)
            JetonNonRestaure(_libelleEmis(m[1]!)!, m[2]!),
    ],
  );
}

/// Libellés des jetons émis : ceux des types, et celui des littéraux protégés.
final _libelles = [
  for (final t in EntityType.values) entityTypeLabel(t),
  'LITTERAL',
];

String _cleDeLibelle(String s) =>
    s.toUpperCase().replaceAll(RegExp(r'[\s_\\]'), '');

final _libelleParCle = {for (final l in _libelles) _cleDeLibelle(l): l};

/// Libellé émis que [vu] déforme (casse, blancs, échappement), ou `null`.
String? _libelleEmis(String vu) => _libelleParCle[_cleDeLibelle(vu)];

/// Jeton entre crochets d'un libellé connu, séparateur et casse quelconques.
final _jetonDeforme = RegExp(
  '\\\\?\\[\\s*(${_libelles.map((l) => l.replaceAll('_', r'[\s_\\]*')).join('|')})'
  r'[\s_\\:#–—-]*([0-9]+(?:\.[0-9]+)*)\s*\\?\]',
  caseSensitive: false,
);

/// `NOM\_1` : crochets perdus, soulignement échappé (Markdown). En capitales
/// seulement, comme le signalement du moteur : sans crochets, `nom_1` est un
/// nom de variable ordinaire.
final _jetonEchappeSansCrochets = RegExp(
  '(?<![\\[\\w])(${_libelles.join('|')})'
  r'\\_([0-9]+(?:\.[0-9]+)*)(?!\w)',
);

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

/// Dernier mot avant l'entité, sur la même ligne (espaces insécables compris,
/// U+00A0 et U+202F).
final _motPrecedent = RegExp(r'(\S+)[^\S\r\n]+$');

final _ponctuationCollee =
    RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}.]+$', unicode: true);

/// [mot] sans la ponctuation collée (« Quenelec, », « (née », « « Dr »). Le
/// point final reste : il distingue une initiale (« K. ») et « ép. ».
String _sansPonctuation(String mot) => mot.replaceAll(_ponctuationCollee, '');

/// Séparateurs de mots d'un nom de fichier : `_`, et `.` devant une majuscule.
final _separateurDeFichier = RegExp(r'_|\.(?=\p{Lu})', unicode: true);

/// Mots de [mot] s'il a la forme d'un nom de fichier (« Bilan_Pierre_Dupont »),
/// sinon [mot] seul. Les mots de document **en tête** (« Bilan », « Rendu »)
/// sont écartés : retenus, ils seraient masqués dans toute la session.
/// Ailleurs ils restent : « Pierre_Petit » nomme peut-être M. Petit.
Iterable<String> _motsDeFichier(String mot) {
  final mots = mot.split(_separateurDeFichier);
  return mots.length == 1
      ? mots
      : mots.skipWhile((m) => m.isEmpty || NameDetector.estMotDeFichier(m));
}

final _majusculeInitiale = RegExp(r'^\p{Lu}', unicode: true);

/// Mots qui annoncent un nom de naissance ou d'usage : « Mme Martin née
/// Kowalski ». Comparés en minuscules.
const _marqueursDeNaissance = {'né', 'née', 'épouse', 'ép.', 'veuve'};

/// Particules, jamais retenues comme patronymes : celles que `NameDetector`
/// reconnaît dans un nom (« Dos Santos », « El Mansouri »). Comparées en
/// minuscules.
const _particules = {
  'de', 'du', 'des', 'd\'', 'le', 'la', 'les', 'l\'', 'van', 'von', 'der', //
  'den', 'di', 'da', 'del', 'della', 'das', 'do', 'dos', 'el', 'al', 'ben', //
  'bin', 'bint', 'ibn', 'ter', 'ten', 'zu', 'af',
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
    final dossier = ouverte?._dossier ?? Dossier();
    final result = await SasSession._masque(
        text,
        datesDeduites ? (_horloge ?? DateTime.now)() : null,
        ouverte?._patronymesConnus(),
        dossier);
    final session = sessionFor(id).._garde(dossier);
    return session._attribue(result, text,
        duDossier: identical(session._dossier, dossier));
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
///   `nonRestaures` liste `{type, numero}` des jetons de forme connue ou
///   déformés restés dans le texte (P2-192) ; le champ `text` est inchangé
///   pour les clients existants. `reponseJsonInvalide: true` s'ajoute quand la
///   réponse était un JSON valide que la restauration a rendu invalide
///   (P2-1516).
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
      } on TableauAmbiguException {
        // Refus explicite, même motif et même code que la démo (P2-966,
        // P2-975). L'exception n'est ni recopiée ni lue, et elle est levée
        // avant l'ouverture de la session.
        stdout.writeln('Écluse sas : tableau de noms ambigu, prompt refusé.');
        return Response(422, body: messageTableauAmbigu);
      } catch (_) {
        stdout.writeln('Écluse sas : échec du masquage, prompt refusé.');
        return Response.internalServerError(body: 'Échec du masquage.');
      }
    }

    final known = sessions.existing(session);
    // Session inconnue : rien n'est restauré, et tout jeton de forme connue
    // du texte est signalé comme tel.
    final (restaure, rapport) =
        known == null ? _restaure(text, const {}) : known.restore(text);
    // Le JSON rendu invalide (P2-1516) n'est pas un jeton resté : champ à part.
    final nonRestaures = [
      for (final j in rapport)
        if (j != JetonNonRestaure.reponseJsonInvalide) j,
    ];
    // Compteurs seulement : ni texte, ni type, ni numéro dans la sortie.
    stdout.writeln('Écluse sas : réponse restaurée '
        '(${nonRestaures.length} jeton(s) non restauré(s)).');
    return _json({
      'text': restaure,
      'nonRestaures': [
        for (final j in nonRestaures) {'type': j.type, 'numero': j.numero},
      ],
      if (nonRestaures.length < rapport.length) 'reponseJsonInvalide': true,
    });
  };
}

Response _json(Object payload) => Response.ok(
      jsonEncode(payload),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
