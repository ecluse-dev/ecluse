import 'package:ecluse_core/ecluse_core.dart' show EntityType;

import 'aipd_rubriques.dart';
import 'audit_entry.dart';
import 'audit_verifier.dart';

/// Un moteur rencontré dans le journal, dans l'ordre de sa première
/// apparition (P2-202, recommandations de `agent/specs/P2-198.md`).
///
/// Ni compte ni rang d'entrée : ils donneraient le nombre d'entrées de chaque
/// version, que le masquage de faible effectif (P2-26) retrouverait par
/// soustraction. [rang] est l'ordre de première apparition (1, 2, …) ; [depuis]
/// est le **jour** (`AAAA-MM-JJ`) de la première entrée, jamais la minute.
final class MoteurExport {
  const MoteurExport({
    required this.rang,
    required this.moteur,
    required this.depuis,
  });

  /// Ordre de première apparition, à partir de 1.
  final int rang;

  /// Valeur de `engine` : version du moteur et noms des détecteurs actifs.
  final String moteur;

  /// Jour de la première entrée portant ce moteur.
  final String depuis;

  Map<String, Object> toJson() =>
      {'rang': rang, 'moteur': moteur, 'depuis': depuis};
}

/// Agrégat factuel d'un journal d'audit, à reprendre dans un registre des
/// activités de traitement ou une analyse d'impact (P2-15, spec P2-09).
///
/// C'est une **matière première**, pas un registre : le journal ne sait ni qui
/// est concerné, ni la finalité, ni le destinataire (le fournisseur du LLM), ni
/// la durée de conservation. Voir [mentions], toujours présentes.
///
/// Les comptes inférieurs au [seuil] sont remplacés par « moins de N » (un
/// agrégat de très faible effectif se confond avec une entrée : comptes et
/// horodatage rapproché peuvent relier une entrée à une personne,
/// `LIMITES.md` § 8). Un compte nul reste `0`. Le seuil est **provisoire**.
///
/// **Recoupement** (P2-26) : un compte masqué ne doit pas se retrouver par
/// soustraction. Le total des opérations (et le nombre d'entrées de la chaîne,
/// qui est la même quantité) n'est donc communiqué que si aucune opération n'est
/// masquée ; et dès qu'un code de refus est masqué, le nombre de refus exact
/// devient [nonCommunique] (P2-719), et le total avec lui. Masquer plutôt un
/// second code ne suffisait pas : sur 6 refus, « moins de 5 » et un code
/// retenu parce qu'il vaut 5 ou plus ne laissent que 1 et 5.
final class AuditExport {
  const AuditExport._({
    required this.seuil,
    required this.operations,
    required this.parOperation,
    required this.entites,
    required this.generalisations,
    required this.refusApercu,
    required this.typesNonReconnus,
    required this.refus,
    required this.moteurs,
    required this.changementsDeMoteur,
    required this.premiere,
    required this.derniere,
    required this.periodeAuJour,
    required this.verification,
  });

  /// Seuil de faible effectif utilisé.
  final int seuil;

  /// Nombre d'entrées : entier, ou « moins de N ».
  final Object operations;

  /// Entrées par opération (`redact`, `ingest_refused`).
  final Map<String, Object> parOperation;

  /// Entités détectées par type (`EntityType.name`). **Types connus
  /// seulement** (P2-423) : une clé de `counts` qui n'est pas un type d'entité
  /// est un texte libre, qui peut être un nom ou un identifiant.
  final Map<String, Object> entites;

  /// Généralisations appliquées par `dimension.palier` (P2-446), comptes de
  /// l'opération `generalisation` seulement, masqués sous le seuil comme les
  /// entités. Vide pour un journal sans généralisation : les sorties ne
  /// mentionnent alors rien, et restent identiques à celles d'avant.
  final Map<String, Object> generalisations;

  /// Détections refusées à l'aperçu par type d'entité (P2-637), comptes de
  /// l'opération `apercu_refus` seulement, masqués sous le seuil. Séparé de
  /// [entites] : un refus n'est pas un masquage. Vide pour un journal sans
  /// refus : les sorties ne mentionnent alors rien, et restent identiques à
  /// celles d'avant.
  final Map<String, Object> refusApercu;

  /// Nombre de clés distinctes de `counts` qui ne sont pas un type connu. Ni
  /// nom ni quantité : un nom libre peut être une valeur, et une somme serait
  /// un nombre dérivé (P2-26).
  final int typesNonReconnus;

  /// Refus par code de motif.
  final Map<String, Object> refus;

  /// Valeurs distinctes de `engine` rencontrées, **dans l'ordre de première
  /// apparition** (pas alphabétique : `0.10.0` suit `0.2.0`), avec rang et jour.
  /// Chaque valeur est celle de [FormesAudit.moteurAffichable] : le contenu
  /// d'un moteur de forme inconnue n'entre jamais dans l'export (P2-423).
  final List<MoteurExport> moteurs;

  /// Nombre de fois où `engine` diffère de celui de l'entrée précédente. La
  /// comparaison porte sur la chaîne entière (version et détecteurs) : un
  /// retour à une version antérieure compte pour un changement de plus.
  ///
  /// Nombre **exact**, à ne pas publier tel quel : N changements imposent au
  /// moins N + 1 entrées. [toJson] et [toTexte] le masquent sous le [seuil]
  /// (P2-719).
  final int changementsDeMoteur;

  Object get _changementsPublies =>
      AuditExporter._masque(changementsDeMoteur, seuil);

  /// Première et dernière entrée : à la minute, ou au jour quand le nombre
  /// d'opérations est inférieur au seuil. `null` pour un journal vide.
  final String? premiere;
  final String? derniere;
  final bool periodeAuJour;

  /// Résultat de [AuditVerifier.verify] sur les entrées fournies.
  final AuditVerification verification;

  /// Mentions d'honnêteté : présentes dans toute sortie, y compris pour un
  /// journal vide.
  List<String> get mentions => mentionsAudit;

  Map<String, Object?> toJson() => {
        'version': 3,
        'seuil': seuil,
        'operations': operations,
        'par_operation': parOperation,
        'entites': entites,
        if (generalisations.isNotEmpty) 'generalisations': generalisations,
        if (refusApercu.isNotEmpty) 'refus_apercu': refusApercu,
        if (typesNonReconnus > 0) 'types_non_reconnus': typesNonReconnus,
        'refus': refus,
        'moteurs': [for (final m in moteurs) m.toJson()],
        'changements_de_moteur': _changementsPublies,
        'periode': {
          'debut': premiere,
          'fin': derniere,
          'au_jour': periodeAuJour,
        },
        'chaine': switch (verification) {
          AuditIntact() => {'etat': 'intacte', 'entrees': operations},
          AuditBroken(:final index, :final kind) => {
              'etat': 'rompue',
              'rang': index,
              'nature': kind.name,
            },
        },
        'mentions': mentions,
      };

  /// Rendu lisible court, mentions d'honnêteté en tête, **faits du journal
  /// seulement**, regroupés sous les trois rubriques du modèle d'AIPD de la CNIL
  /// (P2-441, spec P2-420 § 5). Chaque rubrique dit ce que le journal ne
  /// contient pas : ce rendu ne se lit pas comme complet. Le rendu par case est
  /// `AipdRendu`.
  String toTexte() {
    final b = StringBuffer()
      ..writeln('Export du journal d\'audit Écluse (matière première, '
          'pas un registre)')
      ..writeln();
    for (final m in mentions) {
      b.writeln('- $m');
    }
    b
      ..writeln()
      ..writeln('Vue brève des faits du journal, sous les trois rubriques du '
          'modèle d\'AIPD de la CNIL. Le rendu complet, case par case, est '
          'celui de AipdRendu.');
    void horsJournalDe(String rubrique) =>
        b.writeln('$horsJournal ${horsJournalParRubrique[rubrique]}');

    b
      ..writeln()
      ..writeln(titreRubriqueContexte)
      ..writeln('Appels : $operations (une entrée du journal par appel)')
      ..writeln('Période : ${premiere ?? 'aucune entrée'}'
          '${derniere != null && derniere != premiere ? ' à $derniere' : ''}'
          '${periodeAuJour ? ' (au jour : faible effectif)' : ''}');
    _liste(b, 'Appels par opération', parOperation);
    _liste(b, 'Entités détectées par type', entites,
        horsListe: typesNonReconnus);
    if (generalisations.isNotEmpty) {
      _liste(
          b, 'Généralisations appliquées (dimension.palier)', generalisations);
    }
    if (refusApercu.isNotEmpty) {
      _liste(b, 'Refus à l\'aperçu par type (laissés en clair)', refusApercu);
    }
    horsJournalDe(titreRubriqueContexte);

    b.writeln();
    b.writeln(titreRubriquePrincipes);
    _liste(b, 'Refus par code de motif', refus);
    horsJournalDe(titreRubriquePrincipes);

    b.writeln();
    b.writeln(titreRubriqueRisques);
    if (moteurs.isEmpty) {
      b.writeln('Moteurs : aucun');
    } else {
      b.writeln('Moteurs (ordre de première apparition) :');
      for (final m in moteurs) {
        b.writeln('  ${m.rang}. ${m.moteur} (depuis le ${m.depuis})');
      }
    }
    if (changementsDeMoteur >= 1) {
      b.writeln('Le moteur a changé $_changementsPublies fois pendant la '
          'période.');
    }
    switch (verification) {
      case AuditIntact():
        b.writeln('Chaîne : intacte sur $operations appel(s) ; la troncature '
            'en fin de journal n\'est pas détectée.');
      case AuditBroken(:final index, :final kind):
        b.writeln('Chaîne : rompue à l\'entrée $index (${kind.name}).');
    }
    horsJournalDe(titreRubriqueRisques);
    return b.toString();
  }

  static void _liste(StringBuffer b, String titre, Map<String, Object> m,
      {int horsListe = 0}) {
    b.writeln('$titre :');
    if (m.isEmpty && horsListe == 0) {
      b.writeln('  (aucun)');
      return;
    }
    for (final k in m.keys.toList()..sort()) {
      b.writeln('  $k : ${m[k]}');
    }
    if (horsListe > 0) {
      b.writeln('  types non reconnus : $horsListe (nom et quantité non '
          'affichés)');
    }
  }
}

/// Valeur d'un compte exact retenu pour empêcher de retrouver, par différence
/// avec un total, un compte voisin masqué.
const String nonCommunique = 'non communiqué (recoupement)';

/// Mentions d'honnêteté de l'export (spec P2-09 § 6).
const List<String> mentionsAudit = [
  'Cet export n\'atteste pas la conformité au RGPD et ne remplace ni un '
      'registre des activités de traitement ni une analyse d\'impact.',
  'Les comptes sont ceux des entités détectées, pas des données présentes : un '
      'type jamais détecté n\'apparaît pas, ce qui ne signifie pas qu\'il n\'a '
      'pas été traité.',
  'Il ne dit rien du traitement après Écluse (fournisseur du LLM, '
      'conservation chez lui).',
  'La vérification de chaîne ne détecte ni la troncature en fin de journal ni '
      'une réécriture complète ; l\'horodatage vient de l\'horloge de '
      'l\'appareil.',
  'Un changement de version du moteur ne change pas les garanties du journal, '
      'mais les détections avant et après ne sont pas comparables.',
  'La nature juridique de ce journal n\'est pas établie (à valider par le '
      'responsable de traitement) : ne pas le publier comme une preuve.',
  mentionValeursEtNombres,
];

/// Construit un [AuditExport].
abstract final class AuditExporter {
  /// Agrège [entries]. Lève [ArgumentError] si [seuil] est inférieur à 1.
  /// Ne modifie rien et n'écrit nulle part.
  static AuditExport agrege(Iterable<AuditEntry> entries, {int seuil = 5}) {
    if (seuil < 1) throw ArgumentError.value(seuil, 'seuil', 'au moins 1');
    final liste = entries.toList();
    // Refus avant toute agrégation (règle 4) : un horodatage qui n'a pas la
    // forme que le journal écrit est un texte libre, au milieu de la chaîne
    // comme en première ou en dernière position, et en mode « au jour ».
    if (liste.any((e) => !FormesAudit.horodatageValide(e.ts))) {
      throw const FormatException('horodatage du journal illisible');
    }
    final verification = AuditVerifier.verify(liste);

    final parOperation = <String, int>{};
    final entites = <String, int>{};
    final generalisations = <String, int>{};
    final refusApercu = <String, int>{};
    final refus = <String, int>{};
    final moteurs = <String, String>{}; // moteur -> jour de première entrée
    var changements = 0;
    String? precedent;
    for (final e in liste) {
      parOperation[e.op.wire] = (parOperation[e.op.wire] ?? 0) + 1;
      // Les comptes d'une généralisation sont des `dimension.palier`, pas des
      // types d'entité : ils ne se mélangent pas aux entités détectées.
      final cible = switch (e.op) {
        AuditOp.generalisation => generalisations,
        AuditOp.apercuRefus => refusApercu,
        _ => entites,
      };
      for (final c in e.counts.entries) {
        cible[c.key] = (cible[c.key] ?? 0) + c.value;
      }
      final r = e.reason;
      if (r != null) refus[r.wire] = (refus[r.wire] ?? 0) + 1;
      moteurs.putIfAbsent(e.engine, () => e.ts.substring(0, 10));
      if (precedent != null && precedent != e.engine) changements++;
      precedent = e.engine;
    }

    final auJour = liste.isNotEmpty && liste.length < seuil;
    String? jour(String ts) => auJour ? ts.substring(0, 10) : ts;
    final opsMasquees = _masqueTout(parOperation, seuil);
    final refusMasques = _masqueTout(refus, seuil);
    // Un nombre de refus exact borne les codes masqués, jusqu'à n'en laisser
    // qu'une valeur possible : il n'est donné que si tous les codes le sont.
    if (opsMasquees['ingest_refused'] is int &&
        refusMasques.values.any((v) => v is String)) {
      opsMasquees['ingest_refused'] = nonCommunique;
    }
    // Le total des opérations n'est exact que si aucune opération n'est
    // masquée : sinon `total - autres` redonnerait le compte masqué.
    final Object operations = liste.isNotEmpty && liste.length < seuil
        ? 'moins de $seuil'
        : opsMasquees.values.any((v) => v is String)
            ? nonCommunique
            : liste.length;
    return AuditExport._(
      seuil: seuil,
      operations: operations,
      parOperation: opsMasquees,
      entites: _masqueTout({
        for (final e in entites.entries)
          if (_typesConnus.contains(e.key)) e.key: e.value,
      }, seuil),
      generalisations: _masqueTout({
        for (final e in generalisations.entries)
          if (FormesAudit.generalisationsConnues.contains(e.key))
            e.key: e.value,
      }, seuil),
      refusApercu: _masqueTout({
        for (final e in refusApercu.entries)
          if (_typesConnus.contains(e.key)) e.key: e.value,
      }, seuil),
      typesNonReconnus:
          entites.keys.where((k) => !_typesConnus.contains(k)).length,
      refus: refusMasques,
      moteurs: [
        for (final (i, m) in moteurs.entries.indexed)
          MoteurExport(
              rang: i + 1,
              moteur: FormesAudit.moteurAffichable(m.key),
              depuis: m.value),
      ],
      changementsDeMoteur: changements,
      premiere: liste.isEmpty ? null : jour(liste.first.ts),
      derniere: liste.isEmpty ? null : jour(liste.last.ts),
      periodeAuJour: auJour,
      verification: verification,
    );
  }

  /// Types d'entité connus d'Écluse (`EntityType.name`).
  static final Set<String> _typesConnus = {
    for (final t in EntityType.values) t.name,
  };

  static Object _masque(int n, int seuil) =>
      n > 0 && n < seuil ? 'moins de $seuil' : n;

  static Map<String, Object> _masqueTout(Map<String, int> m, int seuil) => {
        for (final e in m.entries)
          if (e.value > 0) e.key: _masque(e.value, seuil),
      };
}
