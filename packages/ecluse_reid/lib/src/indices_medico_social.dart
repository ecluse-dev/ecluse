/// Indices du médico-social signalés **sans être chiffrés** (P2-471,
/// décision 89 de `DECISIONS.md`).
///
/// Pourquoi : « Thierry L., moniteur d'atelier » ou « sous curatelle » ne
/// laissent aucun quasi-identifiant à l'estimation (profession de santé,
/// lieu, âge), et le rapport rendait « aucun quasi-identifiant » sur les trois
/// exemples médico-sociaux de la démo (constat P2-444). Or une fonction
/// rare dans une structure, ou une mesure de protection, désigne souvent une
/// personne.
///
/// Ce que ce module **ne fait pas** : aucun calcul de rareté (aucune donnée
/// d'effectifs de ces fonctions n'est disponible), aucune généralisation,
/// aucun effet sur le texte envoyé. Il repère une liste **fermée** de formes
/// et dit où. Le rappel est volontairement limité : une fonction absente de
/// la liste n'est pas vue (voir `LIMITES.md`).
library;

/// Famille d'indice. Seule cette information (jamais le texte repéré) sort
/// dans les notes et les messages.
enum TypeIndiceMedicoSocial {
  /// Fonction de la liste fermée (moniteur d'atelier, éducateur spécialisé,
  /// référent éducatif, AES, AMP, mandataire judiciaire, tuteur, curateur…).
  fonction,

  /// Mention d'une mesure de protection juridique (tutelle, curatelle,
  /// sauvegarde de justice, habilitation familiale, mesure de protection).
  mesureProtection,
}

/// Un indice repéré dans le texte analysé : type et bornes, **pas le texte**.
///
/// Les bornes sont celles du texte passé à [extraireIndicesMedicoSocial] ; le
/// rapport de risque les rend dans `maskedText`, comme les autres positions.
final class IndiceMedicoSocial {
  const IndiceMedicoSocial({
    required this.type,
    required this.start,
    required this.end,
  });

  final TypeIndiceMedicoSocial type;
  final int start;
  final int end;

  /// Type et bornes, jamais le texte repéré : une fonction rattachée à une
  /// personne est une donnée sensible et un `toString` finit dans un journal
  /// (P2-170, voie F3 de `agent/specs/P2-169.md`).
  @override
  String toString() => 'IndiceMedicoSocial(${type.name}, $start-$end)';
}

// Lookarounds Unicode : `\b` de Dart ne connaît que l'ASCII et couperait
// « éducateur » après son premier caractère.
const _avant = r'(?<![\p{L}\p{N}])';
const _apres = r'(?![\p{L}\p{N}])';
const _apos = r"['’ʼ]";

RegExp _insensible(List<String> formes) => RegExp(
      '$_avant(?:${formes.join('|')})$_apres',
      unicode: true,
      caseSensitive: false,
    );

final RegExp _fonctions = _insensible([
  '(?:moniteurs?|monitrices?)\\s+d${_apos}ateliers?',
  r'(?:moniteurs?\s+[ée]ducateurs?|monitrices?\s+[ée]ducatrices?)',
  r'[ée]ducat(?:eurs?|rices?)\s+(?:techniques?\s+)?sp[ée]cialis[ée]e?s?',
  r'r[ée]f[ée]rente?s?\s+[ée]ducati(?:fs?|ves?)',
  r'mandataires?\s+judiciaires?',
  r'tuteurs?',
  r'tutrices?',
  r'curateurs?',
  r'curatrices?',
]);

/// Sigles : majuscules exactes seulement (« aes » ou « amp » en minuscules
/// sont des syllabes ou des unités), et jamais collés à une lettre.
final RegExp _sigles = RegExp(
  '$_avant(?:AES|AMP)$_apres',
  unicode: true,
);

final RegExp _protections = _insensible([
  r'mesures?\s+de\s+protection(?:\s+juridique)?',
  r'protection\s+juridique\s+des\s+majeurs',
  r'tutelles?',
  r'curatelles?',
  r'sauvegarde\s+de\s+justice',
  r'habilitation\s+familiale',
]);

/// Repère les indices de la liste fermée dans [text], triés par position, sans
/// chevauchement (le plus long, puis le premier, l'emporte). Ne lève jamais.
List<IndiceMedicoSocial> extraireIndicesMedicoSocial(String text) {
  final bruts = <IndiceMedicoSocial>[
    for (final m in _fonctions.allMatches(text))
      IndiceMedicoSocial(
          type: TypeIndiceMedicoSocial.fonction, start: m.start, end: m.end),
    for (final m in _sigles.allMatches(text))
      IndiceMedicoSocial(
          type: TypeIndiceMedicoSocial.fonction, start: m.start, end: m.end),
    for (final m in _protections.allMatches(text))
      IndiceMedicoSocial(
          type: TypeIndiceMedicoSocial.mesureProtection,
          start: m.start,
          end: m.end),
  ]..sort((a, b) {
      final c = a.start.compareTo(b.start);
      return c != 0 ? c : (b.end - b.start).compareTo(a.end - a.start);
    });
  final retenus = <IndiceMedicoSocial>[];
  for (final i in bruts) {
    if (retenus.isEmpty || i.start >= retenus.last.end) retenus.add(i);
  }
  return retenus;
}

/// Note du rapport quand au moins un indice est repéré : le nombre par type,
/// jamais le texte, et la mention explicite « non chiffré ».
String noteIndicesNonChiffres(List<IndiceMedicoSocial> indices) {
  final f =
      indices.where((i) => i.type == TypeIndiceMedicoSocial.fonction).length;
  final p = indices.length - f;
  final parts = [
    if (f > 0) '$f fonction${f > 1 ? 's' : ''} du médico-social',
    if (p > 0) '$p mention${p > 1 ? 's' : ''} de mesure de protection',
  ].join(' et ');
  return 'Indice${indices.length > 1 ? 's' : ''} identifiant'
      '${indices.length > 1 ? 's' : ''} non chiffré'
      '${indices.length > 1 ? 's' : ''} : $parts. Aucune donnée '
      "d'effectifs ne permet de calculer F pour ces indices, et ils "
      "n'entrent pas dans l'estimation ; ils peuvent suffire à désigner "
      'quelqu\'un, même quand le risque estimé est faible ou absent.';
}
