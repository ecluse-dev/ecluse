import 'dart:typed_data';

import 'package:pdf_cos/pdf_cos.dart';

/// P2-587 (décision 120, règle 4 de CLAUDE.md) : la page affiche-t-elle du
/// texte en taille de police nulle ?
///
/// Mesuré sur `main` (29b06f5) avec `pdf_graphics` 16.2.0 : un `Tj` affiché
/// après `/F1 0 Tf` (ou `0.0`, taille absente ou non numérique, que
/// `_setFont` lit 0 par `_num(o, 1)`) est absent de l'extraction, et le
/// document était accepté sans ce texte (sonde de #955, perte ancienne). La
/// bibliothèque ne lit pas non plus le texte affiché avant tout `Tf` (pas de
/// police) : en tête de page, ou dans la cellule d'un motif de pavage, qui
/// s'exécute avec un état graphique neuf. Ne perdent rien, mesuré : `0 Tz`,
/// une taille minuscule (1e-6) ou négative, une matrice `Tm` ou `cm` nulle.
///
/// La perte suit donc un seul état, « taille nulle ou aucune police »
/// (`perdu`), que la bibliothèque tient ainsi :
/// - vrai en tête de page et de cellule de motif (état neuf) ;
/// - fixé par chaque `Tf` (taille numérique non nulle : faux) ;
/// - sauvé par `q`, rétabli par `Q` (un `Q` sans `q` est ignoré) ;
/// - hérité par un formulaire dessiné par `Do`, qui lit ses ressources
///   propres ou, à défaut, celles de l'appelant ; rétabli après le `Do`.
///
/// Un affichage (`Tj`, `'` : opérande 0 ; `"` : opérande 2 ; `TJ` : chaînes
/// du tableau) d'au moins une chaîne non vide sous cet état est une perte.
/// Toute chaîne non vide compte, même faite d'espaces : ses octets ne disent
/// rien du texte sans la police (prudence : un refus de trop, jamais une
/// perte tue).
///
/// Relevé large pour les motifs : une cellule est relue dès que son nom est
/// choisi par `sc`, `scn`, `SC` ou `SCN`, qu'elle soit peinte ou non.
///
/// Non couverts (relevés comme incertains dans la PR) : les procédures de
/// glyphe des polices Type3 (une procédure qui cite une police est déjà
/// refusée, `type3_ressource_citee`), les groupes de masque souple (tout
/// texte y est déjà refusé, `texte_masque_souple`) et les apparences
/// d'annotation (non lues, avertissement `annotations_non_extraites`).
///
/// Mémo (P2-593, sonde de #976) : un formulaire sans /Resources lit celles
/// de son appelant, si bien que le même flux, dessiné depuis deux
/// appelants, peut résoudre `/Fx` vers deux formulaires différents. Le
/// verdict est donc mémorisé par flux, par ressources effectives (identité
/// de l'objet résolu) et par état hérité. Indexé par flux seul, le « rien »
/// d'un premier appelant était resservi au second, et sa ligne en taille 0
/// était perdue sans refus.
///
/// Coût : chaque flux est relu au plus deux fois (une par état hérité) par
/// jeu de ressources effectives, soit au plus autant que la bibliothèque,
/// qui le rejoue à chaque `Do` ; cela après le budget de lexèmes et
/// d'exécutions de la page (P2-502, P2-503), déjà vérifié par l'appelant. Un flux illisible ici l'est aussi pour la
/// bibliothèque, qui le lit vide : il ne compte pas.
bool showsZeroSizeText(
    CosDocument cos, Uint8List content, CosDictionary resources) {
  return _ZeroSizeScan(cos).scan(content, resources, perdu: true, depth: 0);
}

final class _ZeroSizeScan {
  _ZeroSizeScan(this.cos);

  final CosDocument cos;

  /// Résultat par flux (formulaire ou cellule), par ressources effectives
  /// et par état hérité. Les clés sont comparées par identité : un flux ou
  /// un dictionnaire résolu est le même objet à chaque `resolve`.
  final Map<CosStream, Map<CosDictionary, Map<bool, bool>>> _memo =
      Map.identity();

  /// Ressources d'une cellule de motif sans /Resources : un seul objet,
  /// pour que son mémo serve d'une cellule à l'autre.
  final CosDictionary _none = CosDictionary();

  /// Flux en cours de lecture : un formulaire qui se dessine lui-même n'est
  /// pas relu (la bibliothèque s'arrête à 16 niveaux ; au-delà de huit, la
  /// page est déjà refusée, `imbrication_excessive`).
  final Set<CosStream> _active = Set.identity();

  static const _maxDepth = 16;

  bool scan(Uint8List content, CosDictionary resources,
      {required bool perdu, required int depth}) {
    if (content.isEmpty) return false;
    final cursor = ContentStreamParser.cursor(content);
    final saved = <bool>[];
    try {
      for (var op = cursor.nextOperator();
          op != null;
          op = cursor.nextOperator()) {
        switch (op) {
          case 'q':
            saved.add(perdu);
          case 'Q':
            if (saved.isNotEmpty) perdu = saved.removeLast();
          case 'Tf':
            final o = cursor.takeOperation().operands;
            final size = o.length < 2 ? null : o[1];
            perdu = !(size is CosInteger
                ? size.value != 0
                : size is CosReal && size.value != 0);
          case 'Tj' || 'TJ' || "'" || '"':
            if (perdu && _showsString(op, cursor.takeOperation().operands)) {
              return true;
            }
          case 'Do':
            final o = cursor.takeOperation().operands;
            final first = o.isEmpty ? null : o.first;
            if (first is CosName &&
                _form(resources, first.value, perdu, depth)) {
              return true;
            }
          case 'sc' || 'scn' || 'SC' || 'SCN':
            final o = cursor.takeOperation().operands;
            final last = o.isEmpty ? null : o.last;
            if (last is CosName && _pattern(resources, last.value, depth)) {
              return true;
            }
        }
      }
    } on Exception {
      // Découpage impossible plus loin : la bibliothèque, qui découpe avec
      // le même curseur, n'en lit pas davantage.
      return false;
    }
    return false;
  }

  /// Formulaire [name] des ressources, dessiné sous l'état [perdu].
  bool _form(CosDictionary resources, String name, bool perdu, int depth) {
    final stream = _named(resources, 'XObject', name);
    if (stream == null) return false;
    final subtype = cos.resolve(stream.dictionary['Subtype']);
    if (subtype is! CosName || subtype.value != 'Form') return false;
    final own = cos.resolve(stream.dictionary['Resources']);
    return _run(stream, own is CosDictionary ? own : resources, perdu, depth);
  }

  /// Cellule du motif de pavage [name], exécutée avec un état neuf.
  bool _pattern(CosDictionary resources, String name, int depth) {
    final stream = _named(resources, 'Pattern', name);
    if (stream == null) return false;
    final own = cos.resolve(stream.dictionary['Resources']);
    return _run(stream, own is CosDictionary ? own : _none, true, depth);
  }

  CosStream? _named(CosDictionary resources, String kind, String name) {
    final group = cos.resolve(resources[kind]);
    if (group is! CosDictionary) return null;
    final object = cos.resolve(group[name]);
    return object is CosStream ? object : null;
  }

  bool _run(CosStream stream, CosDictionary resources, bool perdu, int depth) {
    if (depth >= _maxDepth || _active.contains(stream)) return false;
    final byResources =
        (_memo[stream] ??= Map.identity())[resources] ??= <bool, bool>{};
    final known = byResources[perdu];
    if (known != null) return known;
    Uint8List bytes;
    try {
      bytes = cos.decodeStreamData(stream);
    } on Exception {
      bytes = Uint8List(0);
    }
    _active.add(stream);
    final found = scan(bytes, resources, perdu: perdu, depth: depth + 1);
    _active.remove(stream);
    byResources[perdu] = found;
    return found;
  }
}

/// L'affichage [op] d'opérandes [operands] porte-t-il une chaîne non vide,
/// lue par `pdf_graphics` 16.2.0 ? `Tj` et `'` : opérande 0 ; `"` :
/// opérande 2 ; `TJ` : chaînes du tableau de l'opérande 0. Un opérande d'un
/// autre type n'affiche rien pour la bibliothèque.
bool _showsString(String op, List<CosObject> operands) {
  final index = op == '"' ? 2 : 0;
  final shown = index < operands.length ? operands[index] : null;
  if (op == 'TJ') {
    // Chaîne seule (sans tableau) : `TJ` n'affiche rien.
    return shown is CosArray &&
        shown.items.any((i) => i is CosString && i.bytes.isNotEmpty);
  }
  return shown is CosString && shown.bytes.isNotEmpty;
}
