import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:ecluse_core/ecluse_core.dart' show EntityType;

/// Opérations journalisées — énumération fermée (spec §1).
enum AuditOp {
  redact('redact'),
  ingestRefused('ingest_refused'),

  /// Envoi refusé parce que le texte contenait au moins un secret
  /// (`Ecluse.redact(refuseSecrets: true)`). Ajouté au schéma version 2
  /// (décision P2-96a n° 3) ; seul compte admis : `secret`.
  secretsRefused('secrets_refused'),

  /// Généralisations appliquées sur demande de l'application (âge, lieu,
  /// profession, pathologie, date de naissance), P2-446. Ajouté au schéma
  /// version 3 ; ses comptes sont par **dimension et palier**
  /// ([FormesAudit.cleGeneralisation]), jamais par valeur.
  generalisation('generalisation'),

  /// Détections refusées par l'utilisateur à l'aperçu (P2-637). Ajouté au
  /// schéma version 4 ; comptes **par type d'entité** seulement : ni valeur,
  /// ni position, ni longueur. Un refus laisse la valeur en clair chez le
  /// tiers : le journal en garde la trace, sans rien dire de la valeur.
  apercuRefus('apercu_refus');

  const AuditOp(this.wire);

  /// Valeur écrite dans le journal.
  final String wire;
}

/// Motifs de refus — **codes** d'une liste fermée, jamais le message libre
/// d'un refus (il peut citer du contenu du document, spec §3).
enum AuditReason {
  pdfImage('pdf_image'),
  encrypted('encrypted'),
  unsupportedFormat('unsupported_format'),
  unreadable('unreadable'),
  tooLarge('too_large'),
  other('other');

  const AuditReason(this.wire);

  /// Valeur écrite dans le journal.
  final String wire;
}

/// Version du schéma des entrées. Toute évolution du format canonique
/// l'incrémente : la canonicalisation est figée par version.
///
/// Version 2 (P2-96) : opération `secrets_refused`. La forme canonique ne
/// change pas ; une entrée de version 1 reste vérifiable telle quelle, car sa
/// version fait partie de ce qui est haché.
///
/// Version 3 (P2-446) : opération `generalisation`. La forme canonique ne
/// change pas non plus : les entrées des versions 1 et 2 restent vérifiables.
///
/// Version 4 (P2-637) : opération `apercu_refus`. Même forme canonique.
///
/// [auditSchemaVersion] est la plus haute version **lue**. Une entrée est
/// écrite à la plus basse version qui la décrit ([auditSchemaVersionBase], 2,
/// sauf `generalisation`, 3, et `apercu_refus`, 4) : les entrées `redact`,
/// `ingest_refused`, `secrets_refused` et `generalisation` gardent donc
/// exactement les octets, et les hachages, qu'elles avaient avant le schéma 4.
const int auditSchemaVersion = 4;

/// Version d'écriture des opérations d'avant le schéma 3.
const int auditSchemaVersionBase = 2;

/// Valeur de `prev` de la première entrée (`seq` 0) : 64 zéros hexadécimaux.
final String auditGenesisHash = '0' * 64;

/// Une entrée du journal, immuable et sérialisable.
///
/// Ne contient **jamais** : texte d'entrée, valeur détectée, jeton de
/// substitution, position ou longueur d'entité, empreinte du texte,
/// identité de l'utilisateur, nom de fichier (spec §3). Les champs
/// libres sont validés par [AuditChain] avant fabrication.
///
/// L'empreinte du texte (`digest`) du schéma de la spec §1 est volontairement
/// **absente** en v0 (décision du mainteneur : jamais de hash simple).
final class AuditEntry {
  const AuditEntry({
    required this.seq,
    required this.ts,
    required this.engine,
    required this.op,
    required this.counts,
    required this.reason,
    required this.prev,
    required this.hash,
    this.version = auditSchemaVersion,
  });

  /// Reconstruit une entrée depuis son JSON ; refuse tout champ inconnu ou
  /// mal typé (`FormatException`) plutôt que de l'ignorer en silence.
  factory AuditEntry.fromJson(Map<String, Object?> json) {
    const known = {
      'v',
      'seq',
      'ts',
      'engine',
      'op',
      'counts',
      'reason',
      'prev',
      'hash',
    };
    // Aucun message ne reprend une clé ou une valeur lue : un journal forgé
    // ne doit rien pouvoir faire remonter dans une trace (P2-423).
    if (json.keys.any((k) => !known.contains(k))) {
      throw const FormatException('champ inconnu');
    }
    T field<T>(String key) {
      final value = json[key];
      if (value is! T) throw FormatException('champ invalide : $key');
      return value;
    }

    final op = AuditOp.values.where((o) => o.wire == field<String>('op'));
    if (op.isEmpty) throw const FormatException('champ invalide : op');
    final rawCounts = field<Map<String, Object?>>('counts');
    final counts = <String, int>{};
    for (final e in rawCounts.entries) {
      final v = e.value;
      if (v is! int) throw const FormatException('compte invalide');
      if (v < 0 || v > auditCompteMaximal) {
        throw const FormatException('compte hors bornes');
      }
      counts[e.key] = v;
    }
    final reasonWire = json['reason'];
    AuditReason? reason;
    if (reasonWire != null) {
      final found = AuditReason.values.where((r) => r.wire == reasonWire);
      if (found.isEmpty) throw const FormatException('champ invalide : reason');
      reason = found.single;
    }
    final version = field<int>('v');
    if (version < 1 || version > auditSchemaVersion) {
      throw const FormatException('version de schéma inconnue');
    }
    if (op.single == AuditOp.secretsRefused && version < 2) {
      throw const FormatException('secrets_refused avant le schéma 2');
    }
    if (op.single == AuditOp.generalisation && version < 3) {
      throw const FormatException('generalisation avant le schéma 3');
    }
    if (op.single == AuditOp.apercuRefus && version < 4) {
      throw const FormatException('apercu_refus avant le schéma 4');
    }
    return AuditEntry(
      version: version,
      seq: field<int>('seq'),
      ts: field<String>('ts'),
      engine: field<String>('engine'),
      op: op.single,
      counts: Map.unmodifiable(counts),
      reason: reason,
      prev: field<String>('prev'),
      hash: field<String>('hash'),
    );
  }

  final int version;

  /// Numéro d'ordre, 0 pour la première entrée, +1 ensuite.
  final int seq;

  /// Horodatage UTC RFC 3339 **à la minute** (secondes forcées à `00`),
  /// tiré de l'horloge de l'appareil : pas un horodatage qualifié
  /// (RFC 3161 / eIDAS).
  final String ts;

  /// Version du moteur et noms des détecteurs actifs (texte validé).
  final String engine;

  final AuditOp op;

  /// Nombre d'entités par type (`EntityType.name`), jamais de valeur.
  final Map<String, int> counts;

  /// Code de motif, pour `ingest_refused` uniquement (`secrets_refused` porte
  /// son motif dans l'opération elle-même).
  final AuditReason? reason;

  /// `hash` de l'entrée précédente ; [auditGenesisHash] pour `seq` 0.
  final String prev;

  /// SHA-256 (hex) de la forme canonique de l'entrée **sans** ce champ.
  final String hash;

  /// Entrée sans son `hash` : la matière à hacher.
  Map<String, Object?> toHashableJson() => {
        'v': version,
        'seq': seq,
        'ts': ts,
        'engine': engine,
        'op': op.wire,
        'counts': counts,
        'reason': reason?.wire,
        'prev': prev,
      };

  Map<String, Object?> toJson() => {...toHashableJson(), 'hash': hash};

  /// Forme canonique de l'entrée complète : une ligne, clés triées.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Recalcule le hash attendu d'après le contenu courant.
  String computeHash() => hashEntryJson(toHashableJson());

  @override
  String toString() => toCanonicalJson();
}

/// SHA-256 (hex) de la forme canonique de [hashable].
String hashEntryJson(Map<String, Object?> hashable) =>
    sha256.convert(utf8.encode(canonicalJson(hashable))).toString();

/// JSON canonique : clés triées par ordre d'unités de code, sans espaces,
/// chaînes encodées par `jsonEncode` (UTF-8 non échappé, sauf caractères de
/// contrôle), entiers sans zéros inutiles, `null` explicite.
///
/// **Aucun flottant** n'est admis : leur représentation textuelle n'est pas
/// stable d'une plateforme à l'autre, ce qui casserait la vérification.
String canonicalJson(Object? value) {
  if (value == null) return 'null';
  if (value is int) return value.toString();
  if (value is String) return jsonEncode(value);
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return '{${keys.map((k) => '${jsonEncode(k)}:${canonicalJson(value[k])}').join(',')}}';
  }
  throw ArgumentError('type non canonicalisable : ${value.runtimeType}');
}

/// Borne haute d'un compte par entrée (P2-423). Un compte est un nombre
/// d'entités d'un type dans un appel : un million est très au-delà de tout
/// texte réel, et trop petit pour qu'un identifiant à 13 ou 15 chiffres (NIR,
/// IBAN, numéro de carte) passe pour un compte. Refusé à l'écriture
/// ([AuditChain.next]) et à la relecture ([AuditEntry.fromJson]), toujours avec
/// un motif fixe qui ne reprend pas la valeur.
const int auditCompteMaximal = 1000000;

/// Formes admises des champs libres du journal, partagées par toutes les
/// sorties (export texte et JSON, AIPD Markdown et texte, rapport DPO) pour
/// qu'aucune n'accepte ce qu'une autre refuse (P2-423, décisions 71 et 72).
///
/// Principe : une sortie n'affiche un champ libre que s'il a une forme connue ;
/// sinon elle le remplace par une mention fixe qui ne dit rien de son contenu.
abstract final class FormesAudit {
  /// Mention affichée à la place d'un moteur de forme inconnue.
  static const String moteurNonStandard = 'moteur non standard';

  /// Dimensions généralisables et nombre de paliers de chacune (P2-446). Les
  /// paliers sont ceux des échelles d'`ecluse_reid` : lieu 1 à 4 (département,
  /// région, grande zone, France), âge 1 à 4 (tranche de 5 ans, de 10 ans,
  /// seuil des grands âges, retrait), profession 1 à 3, pathologie 1 à 2,
  /// date de naissance 1 à 4 (mois-année, année, tranche d'âge, décennie).
  static const Map<String, int> dimensionsGeneralisables = {
    'lieu': 4,
    'age': 4,
    'profession': 3,
    'pathologie': 2,
    'date_naissance': 4,
  };

  /// Clés admises dans les comptes d'une entrée `generalisation` :
  /// `dimension.palier`. Liste fermée : une clé libre pourrait être une valeur.
  static final Set<String> generalisationsConnues = {
    for (final d in dimensionsGeneralisables.entries)
      for (var p = 1; p <= d.value; p++) '${d.key}.$p',
  };

  /// Clé de compte pour [dimension] au [palier] (`lieu.1`). Lève
  /// [ArgumentError] (message fixe) si le couple n'est pas dans la liste
  /// fermée.
  static String cleGeneralisation(String dimension, int palier) {
    final cle = '$dimension.$palier';
    if (!generalisationsConnues.contains(cle)) {
      throw ArgumentError('généralisation : dimension ou palier inconnu');
    }
    return cle;
  }

  /// Noms de détecteurs qu'une sortie peut recopier : les types d'entité et
  /// les variantes livrées avec Écluse. Un nom fourni par l'application est un
  /// texte libre (il peut être un nom de personne ou un identifiant) : il n'est
  /// jamais recopié, seul leur nombre l'est. Un test d'`ecluse_redact` tient
  /// cette liste égale aux détecteurs de tous les paquets livrés (défaut,
  /// options, `ecluse_ner`, `ecluse_core`) : un détecteur ajouté sans mise à
  /// jour ici ferait remplacer les noms par leur nombre dans le journal.
  static final Set<String> detecteursConnus = {
    for (final t in EntityType.values) t.name,
    'nom_minuscules',
    'nom_initiale',
    'nom_champ',
    'date_naissance',
    'adresse_minuscules',
    'etablissement_minuscules',
    'maladie_rare',
    'prenom_insee',
    // Détecteur statistique du paquet ecluse_ner (`NerDetector.name`).
    'ner',
    // Détecteurs d'ecluse_core dont le nom n'est pas celui d'un type
    // d'entité ; `finess`, `adeli` et `secret` en sont aussi, listés ici pour
    // que la liste ne dépende pas de l'ordre de l'énumération.
    'finess',
    'adeli',
    'secret',
  };

  static final RegExp _moteur =
      RegExp(r'^(ecluse_redact|ecluse_core) (\d{1,3}\.\d{1,3}\.\d{1,3}) '
          r'\[(?:([1-9]\d{0,2}) detecteurs|([A-Za-z0-9_.+\-]{1,40}'
          r'(?:,[A-Za-z0-9_.+\-]{1,40})*)?)\]$');

  /// Décompose un moteur de forme stricte : paquet, version (segments de 1 à 3
  /// chiffres) et nombre de détecteurs (1 à 999, ou la liste de leurs noms).
  /// `null` si la forme n'est pas celle-là. Les chiffres d'un NIR ne tiennent
  /// pas dans la version (9 chiffres au plus) ni avec le nombre (12 au plus).
  static ({String paquet, String version, int detecteurs, List<String> noms})?
      moteurAnalyse(String moteur) {
    final m = _moteur.firstMatch(moteur);
    if (m == null) return null;
    final noms = m[4]?.split(',') ?? const <String>[];
    final n = m[3] != null ? int.parse(m[3]!) : noms.length;
    return (paquet: m[1]!, version: m[2]!, detecteurs: n, noms: noms);
  }

  /// Ce qu'une sortie peut écrire d'un moteur : la valeur telle quelle quand
  /// elle est de forme stricte et ne contient que des noms connus (un journal
  /// produit par `Ecluse.redact` sort donc comme avant), `paquet version
  /// [N detecteurs]` quand un nom est inconnu, [moteurNonStandard] sinon.
  static String moteurAffichable(String moteur) {
    final a = moteurAnalyse(moteur);
    if (a == null) return moteurNonStandard;
    if (a.noms.every(detecteursConnus.contains)) return moteur;
    return '${a.paquet} ${a.version} [${a.detecteurs} detecteurs]';
  }

  static final RegExp _minute =
      RegExp(r'^(\d{4})-(\d{2})-(\d{2})T([01]\d|2[0-3]):[0-5]\d:[0-5]\dZ$');
  static final RegExp _jour = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  static bool _dateReelle(RegExpMatch m) {
    final an = int.parse(m[1]!), mois = int.parse(m[2]!), j = int.parse(m[3]!);
    final t = DateTime.utc(an, mois, j);
    return t.year == an && t.month == mois && t.day == j;
  }

  /// `AAAA-MM-JJTHH:MM:SSZ` d'une date qui existe : la forme que le journal
  /// écrit. Rien d'autre (ni suffixe, ni fuseau, ni saut de ligne).
  static bool horodatageValide(String ts) {
    final m = _minute.firstMatch(ts);
    return m != null && _dateReelle(m);
  }

  /// `AAAA-MM-JJ` d'une date qui existe.
  static bool jourValide(String jour) {
    final m = _jour.firstMatch(jour);
    return m != null && _dateReelle(m);
  }
}
