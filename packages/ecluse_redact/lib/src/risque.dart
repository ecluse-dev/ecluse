import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';

/// Rapport de risque de ré-identification d'un texte masqué (P2-04, option A de
/// `agent/specs/P2-03.md`). **Il ne change jamais le texte envoyé** : la
/// généralisation, irréversible, relève de l'appelant.
final class RiskReport {
  const RiskReport({
    required this.evaluation,
    required this.limites,
    this.suggestions = const [],
    this.pathologies = const [],
    this.suggestionsPathologie = const [],
  });

  /// Évaluation des quasi-identifiants restés dans le **texte masqué** (c'est
  /// lui qui quitte la machine) : statut explicite, estimation ou motifs,
  /// QI repérés avec leur position **dans `maskedText`**, notes d'honnêteté.
  final Evaluation evaluation;

  /// Ce que ce rapport ne voit pas. Toujours présent, quel que soit le statut :
  /// un statut « aucun QI détecté » n'est pas un risque faible.
  final List<String> limites;

  /// Généralisations d'un cran proposées pour faire remonter F (P2-91),
  /// candidat retenu en premier. Vide si rien n'a été évalué, si F atteint
  /// déjà le seuil *Standard* hors borne haute, ou si aucun palier ne fait
  /// remonter F. **Ce sont des propositions** : rien n'est appliqué au texte
  /// (décision P2-03 n° 1, le moteur ne généralise jamais de lui-même).
  final List<SuggestionPositionnee> suggestions;

  /// Pathologies **rattachées à une personne** restées dans le texte masqué
  /// (P2-127), positions dans `maskedText`. **Information seulement** : elles
  /// ne comptent pas dans l'estimation (aucune prévalence ne permet de
  /// chiffrer F) et rien n'est généralisé. Sans elles, un rapport « risque
  /// faible » se taisait sur « atteinte de la maladie de Huntington ». Les
  /// maladies rares ne sont repérées que si `reference.rareDiseases` a été
  /// chargé par l'appelant.
  final List<PathologieMention> pathologies;

  /// Généralisations proposées pour [pathologies] (P2-135), un palier par
  /// suggestion, du plus précis au plus général. **Suggestions de dernier
  /// recours, sans F** : aucune prévalence ne dit si elles suffisent. Rien
  /// n'est appliqué ; l'application choisit et appelle
  /// `appliquerGeneralisationsPathologie`.
  final List<SuggestionPathologie> suggestionsPathologie;

  /// Explique le rapport en clair, pour la personne qui a soumis le texte
  /// (T1 de `agent/specs/P2-854.md`). [reference] est celle qui a servi au
  /// rapport. Calculé à la demande : [RiskReport] ne garde rien de plus.
  ///
  /// Trois cas : évalué (le récit, avec F et la bande), aucun
  /// quasi-identifiant, non évaluable (les motifs). Les deux derniers ne
  /// donnent ni F ni bande : rien n'y a été estimé. Les [limites] suivent
  /// toujours, et les indices non chiffrés sont comptés par type.
  ///
  /// **Le texte rendu contient des valeurs** (commune, âge, profession,
  /// pathologie restées dans le texte masqué, et F, qui peut désigner une
  /// commune). Il est destiné à l'écran de l'utilisateur : ne l'envoyez pas à
  /// un LLM, ne l'écrivez ni dans un journal ni sur disque. Écluse ne le fait
  /// pas et ne peut pas l'empêcher chez l'appelant.
  ///
  /// Lève [StateError], à message fixe, si le rapport est évalué et que
  /// [reference] ne permet pas de refaire le calcul (non chargée).
  String expliquer(EcluseReference reference) {
    final lignes = <String>[];
    switch (evaluation.statut) {
      case EvaluationStatut.evalue:
        try {
          final recit = ReidLoop(reference)
              .explain(evaluation.qis)
              .explainNarrative(reference);
          // Le récit recalcule la bande sur F seul : le plafond de P2-1452
          // doit y être reporté.
          lignes.add(evaluation.indicesNonComptes.isEmpty
              ? recit
              : recit
                  .replaceAll('risque FAIBLE', 'risque au mieux MOYEN')
                  .replaceAll('devient FAIBLE', 'devient au mieux MOYEN'));
        } catch (_) {
          // La cause est tue : elle pourrait citer une valeur du texte.
          throw StateError('explication impossible : la référence fournie ne '
              'permet pas de refaire le calcul (est-elle chargée ?)');
        }
      case EvaluationStatut.aucunQi:
        lignes.add('Aucun quasi-identifiant repéré : rien n\'a été évalué. '
            'Ce n\'est pas un risque faible. Écluse réduit le risque, ne '
            'l\'annule pas.');
      case EvaluationStatut.nonEvaluable:
        lignes
          ..add('Non évaluable : aucun risque n\'a été estimé. Ce n\'est pas '
              'un risque faible.')
          ..addAll([for (final m in evaluation.motifs) '- $m']);
    }
    for (final type in TypeIndiceMedicoSocial.values) {
      final n =
          evaluation.indicesNonChiffres.where((i) => i.type == type).length;
      if (n == 0) continue;
      final nom = switch (type) {
        TypeIndiceMedicoSocial.fonction => 'fonction du médico-social',
        TypeIndiceMedicoSocial.mesureProtection => 'mesure de protection',
      };
      lignes.add('Indice non chiffré ($nom) : $n, resté dans le texte et '
          'absent de l\'estimation.');
    }
    if (evaluation.indicesNonComptes.isNotEmpty) {
      lignes.add('Resté dans le texte et pas compté dans l\'estimation : '
          '${evaluation.indicesNonComptes.map((t) => t.libelle).join(', ')}. '
          'Le risque est au mieux moyen.');
    }
    if (limites.isNotEmpty) {
      lignes
        ..add('Limites :')
        ..addAll([for (final l in limites) '- $l']);
    }
    return lignes.join('\n');
  }
}

/// Une pathologie du texte masqué et le libellé qui la remplacerait (P2-135).
final class SuggestionPathologie {
  const SuggestionPathologie({
    required this.mention,
    required this.libelle,
    required this.palier,
  });

  /// La mention, positions dans le texte masqué.
  final PathologieMention mention;

  /// Libellé de remplacement, sans article (« maladie neurologique rare »).
  final String libelle;

  /// 1 = catégorie ou système, 2 = « maladie rare » / « maladie chronique ».
  final int palier;
}

/// Une généralisation proposée et les occurrences du QI concerné dans le
/// **texte masqué** (P2-91).
///
/// Pourquoi le texte masqué : c'est lui qui quitte la machine et que
/// l'appelant généraliserait (option B de P2-03, P2-92). Les positions
/// d'origine n'ont pas de sens ici, les jetons ayant déjà décalé le texte.
final class SuggestionPositionnee {
  const SuggestionPositionnee({
    required this.candidat,
    required this.positions,
  });

  /// Le QI avant et après, F avant et après, et si c'est le candidat retenu
  /// (`retenu`) parmi les autres.
  final GeneralizationCandidate candidat;

  /// Chaque occurrence de `candidat.from` dans le texte masqué. Une commune
  /// ambiguë (QI indéterminé) n'y figure pas : elle n'est pas généralisable
  /// sans savoir laquelle est visée.
  final List<QiSpan> positions;
}

/// Limites de l'extraction actuelle, sans NER (spec P2-03 § 4). À mettre à jour
/// quand le NER (P2-01) sera branché.
const List<String> limitesSansNer = [
  'Rappel limité : les quasi-identifiants ne sont repérés que par des règles '
      '(treize spécialités médicales et quatre professions par mot-clé, '
      'communes par nom capitalisé, âge en chiffres). Un indice formulé '
      "autrement n'est pas vu.",
  'Le rapport porte sur le texte masqué : un quasi-identifiant déjà masqué '
      "par un détecteur (adresse, date de naissance) n'est pas évalué.",
];

/// Évalue [texteMasque] avec [reference]. Ne lève jamais : toute erreur de la
/// référence ou de l'estimation devient un statut « non évaluable » avec son
/// motif, pour qu'un problème d'estimation ne fasse jamais échouer la
/// pseudonymisation (règle 4 : ni exception qui perd le texte, ni silence).
RiskReport evaluerRisque(EcluseReference reference, String texteMasque,
    {ReferenceDate? dateDeReference}) {
  Evaluation evaluation;
  try {
    evaluation =
        evaluateText(reference, texteMasque, dateDeReference: dateDeReference);
  } catch (e) {
    evaluation = Evaluation(
      statut: EvaluationStatut.nonEvaluable,
      motifs: ['évaluation impossible : ${e.runtimeType}'],
      notes: honestyNotes(upperBound: false),
    );
  }
  final pathologies = _pathologies(reference, texteMasque);
  return RiskReport(
    evaluation: evaluation,
    limites: [
      ...limitesSansNer,
      if (pathologies.isNotEmpty) _limitePathologies(pathologies),
    ],
    suggestions: _suggestions(reference, evaluation),
    pathologies: pathologies,
    suggestionsPathologie: [
      for (final m in pathologies)
        for (final (i, libelle) in paliersPathologie(m).indexed)
          SuggestionPathologie(mention: m, libelle: libelle, palier: i + 1),
    ],
  );
}

/// Pathologies rattachées à une personne (P2-127). Ne lève jamais.
List<PathologieMention> _pathologies(
    EcluseReference reference, String texteMasque) {
  try {
    final catalogue =
        reference.rareDiseases.isLoaded ? reference.rareDiseases : null;
    return [
      for (final m in extrairePathologies(texteMasque, catalogue: catalogue))
        if (m.rattachee) m,
    ];
  } catch (_) {
    return const [];
  }
}

String _limitePathologies(List<PathologieMention> pathologies) {
  final cites = [
    for (final m in pathologies) '« ${m.text} » (${m.categorie})',
  ].join(', ');
  final n = pathologies.length;
  return '$n pathologie${n > 1 ? 's' : ''} rattachée${n > 1 ? 's' : ''} à une '
      'personne reste${n > 1 ? 'nt' : ''} en clair : $cites. '
      '${n > 1 ? 'Elles ne sont pas comptées' : 'Elle n\'est pas comptée'} '
      "dans l'estimation ; une maladie rare peut suffire à désigner quelqu'un.";
}

/// Propositions de généralisation d'un cran (P2-91). Ne lève jamais : si la
/// simulation échoue, il n'y a pas de proposition, et l'évaluation elle-même
/// reste rendue (règle 4).
List<SuggestionPositionnee> _suggestions(
  EcluseReference reference,
  Evaluation evaluation,
) {
  if (evaluation.statut != EvaluationStatut.evalue) return const [];
  try {
    final candidats = ReidLoop(reference).explain(evaluation.qis).candidats;
    return _positionner(
      evaluation.indicesNonComptes.isEmpty
          ? candidats
          : [for (final c in candidats) _plafonne(c)],
      evaluation.spans,
    );
  } catch (_) {
    return const [];
  }
}

/// Un palier ne promet pas « faible » tant qu'un indice n'est pas compté.
GeneralizationCandidate _plafonne(GeneralizationCandidate c) =>
    c.bandAfter != RiskBand.faible
        ? c
        : GeneralizationCandidate(
            type: c.type,
            from: c.from,
            to: c.to,
            fBefore: c.fBefore,
            fAfter: c.fAfter,
            bandAfter: RiskBand.moyen,
            retenu: c.retenu,
            raison: c.raison,
          );

/// Seul un palier qui fait remonter F est une proposition. Le candidat retenu
/// par la simulation vient en premier ; les autres gardent leur ordre.
List<SuggestionPositionnee> _positionner(
  List<GeneralizationCandidate> candidats,
  List<QiSpan> spans,
) {
  bool utile(GeneralizationCandidate c) =>
      c.to != null && c.fAfter != null && c.fAfter! > c.fBefore;
  final ordonnes = [
    for (final c in candidats)
      if (c.retenu && utile(c)) c,
    for (final c in candidats)
      if (!c.retenu && utile(c)) c,
  ];
  return [
    for (final c in ordonnes)
      SuggestionPositionnee(
        candidat: c,
        positions: [
          for (final span in spans)
            if (span.qi == c.from) span,
        ],
      ),
  ];
}
