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
/// P2-599 (sonde de #983), deux pertes de plus, du même refus :
/// - un formulaire appelé par `Do` depuis une cellule de motif sans
///   /Resources : la bibliothèque exécute la cellule avec des ressources
///   vides et ne le rend jamais ; tout son texte non vide est perdu ;
/// - une procédure de glyphe Type3 affichée qui affiche une chaîne non
///   vide : sans `Tf` (une procédure qui cite une police est déjà refusée,
///   `type3_ressource_citee`), la bibliothèque ne l'extrait pas.
///
/// P2-604 (sonde de #990), trois pertes de plus, du même refus :
/// - un motif choisi (`scn`, `SCN`) depuis une cellule sans /Resources :
///   comme pour `Do`, la bibliothèque ne le trouve pas et n'exécute jamais
///   sa cellule ;
/// - un motif choisi pour le trait (`SC`, `SCN`) : `_paint` ne remplit par
///   motif que les remplissages, la cellule n'est jamais exécutée (relevé
///   large : refus dès le choix, même si le motif sert aussi à remplir) ;
/// - un code Type3 absent de `/Differences`, qu'un lecteur conforme relie
///   à sa procédure par l'encodage de base, et que la bibliothèque
///   n'exécute pas.
///
/// Non couverts (relevés comme incertains dans la PR) : les groupes de
/// masque souple (tout texte y est déjà refusé, `texte_masque_souple`) et
/// les apparences d'annotation (non lues, avertissement
/// `annotations_non_extraites`).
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
/// Chaque procédure de glyphe Type3 affichée est décodée et relue au plus
/// une fois par page (P2-599), comme la bibliothèque l'exécute au moins une
/// fois.
///
/// [pdfZeroSizeScans] compte les flux lus par ce relevé, pour les tests de
/// coût (P2-603).
bool showsZeroSizeText(
    CosDocument cos, Uint8List content, CosDictionary resources) {
  return _ZeroSizeScan(cos).scan(content, resources, perdu: true, depth: 0);
}

/// Flux (contenu de page, formulaire, cellule de motif) lus par
/// [showsZeroSizeText], cumulés sur l'isolat (P2-603). Compteur
/// d'opérations pour les tests de coût, déterministe là où une durée ne
/// l'est pas (seuil de 1 s à l'horloge, décision 127) ; aucun effet sur la
/// lecture. Remis à zéro par le test qui le lit.
int pdfZeroSizeScans = 0;

final class _ZeroSizeScan {
  _ZeroSizeScan(this.cos);

  final CosDocument cos;

  /// Résultat par flux (formulaire ou cellule), par ressources effectives
  /// et par état hérité ([_Herite]). Les clés flux et ressources sont
  /// comparées par identité : un flux ou un dictionnaire résolu est le même
  /// objet à chaque `resolve`.
  final Map<CosStream, Map<CosDictionary, Map<_Herite, bool>>> _memo =
      Map.identity();

  /// Ressources d'une cellule de motif sans /Resources, une par appelant
  /// (P2-599) : vides pour les recherches, comme celles que lui donne la
  /// bibliothèque, mais propres à l'appelant, pour que [_callerOf] retrouve
  /// le formulaire qu'un `Do` de la cellule voulait dessiner. Le mémo d'une
  /// cellule sert d'une cellule à l'autre pour un même appelant.
  final Map<CosDictionary, CosDictionary> _noneFor = Map.identity();
  final Map<CosDictionary, CosDictionary> _callerOf = Map.identity();

  /// Procédures de glyphe Type3 par code (`/Differences`), par police
  /// (P2-599).
  final Map<CosDictionary, Map<int, CosStream>> _procsOf = Map.identity();

  /// Codes nommés par `/Differences`, avec ou sans procédure, par police
  /// (P2-604) : les autres passent par l'encodage de base.
  final Map<CosDictionary, Set<int>> _namedOf = Map.identity();

  /// Verdict de [_unmappedShowsText] par police et par code ASCII, -1 pour
  /// tous les codes hors ASCII (P2-604).
  final Map<CosDictionary, Map<int, bool>> _unmappedOf = Map.identity();

  /// Procédure de glyphe qui affiche une chaîne non vide (P2-599).
  final Map<CosStream, bool> _procShows = Map.identity();

  /// Flux en cours de lecture : un formulaire qui se dessine lui-même n'est
  /// pas relu (la bibliothèque s'arrête à 16 niveaux ; au-delà de huit, la
  /// page est déjà refusée, `imbrication_excessive`).
  final Set<CosStream> _active = Set.identity();

  static const _maxDepth = 16;

  /// [lost] : contenu que la bibliothèque n'exécute jamais (formulaire
  /// appelé depuis une cellule sans /Resources, P2-599) ; toute chaîne non
  /// vide y est perdue, quelle que soit la taille. [type3] : police Type3
  /// courante héritée, null sinon.
  bool scan(Uint8List content, CosDictionary resources,
      {required bool perdu,
      required int depth,
      bool lost = false,
      CosDictionary? type3}) {
    if (content.isEmpty) return false;
    pdfZeroSizeScans++;
    if (lost) perdu = true;
    final cursor = ContentStreamParser.cursor(content);
    final saved = <(bool, CosDictionary?)>[];
    try {
      for (var op = cursor.nextOperator();
          op != null;
          op = cursor.nextOperator()) {
        switch (op) {
          case 'q':
            saved.add((perdu, type3));
          case 'Q':
            if (saved.isNotEmpty) (perdu, type3) = saved.removeLast();
          case 'Tf':
            final o = cursor.takeOperation().operands;
            final size = o.length < 2 ? null : o[1];
            perdu = lost ||
                !(size is CosInteger
                    ? size.value != 0
                    : size is CosReal && size.value != 0);
            final name = o.isEmpty ? null : o.first;
            // Cellule sans /Resources : la sonde de #983 y voit lue une
            // police de la page ; elle est cherchée chez l'appelant.
            type3 = name is CosName
                ? _type3Font(_callerOf[resources] ?? resources, name.value)
                : null;
          case 'Tj' || 'TJ' || "'" || '"':
            final o = cursor.takeOperation().operands;
            if (perdu && _showsString(op, o)) return true;
            if (type3 != null && _glyphsShowText(type3, op, o)) return true;
          case 'Do':
            final o = cursor.takeOperation().operands;
            final first = o.isEmpty ? null : o.first;
            if (first is! CosName) break;
            if (_form(resources, first.value, perdu, depth, lost, type3)) {
              return true;
            }
            // P2-599 : `Do` d'une cellule sans /Resources. La bibliothèque
            // n'y trouve rien et ne rend pas le formulaire que l'appelant
            // nomme ainsi : tout son texte est perdu.
            final caller = _callerOf[resources];
            if (caller != null &&
                _named(resources, 'XObject', first.value) == null &&
                _form(caller, first.value, true, depth, true, null)) {
              return true;
            }
          case 'sc' || 'scn' || 'SC' || 'SCN':
            final o = cursor.takeOperation().operands;
            final last = o.isEmpty ? null : o.last;
            if (last is! CosName) break;
            // P2-604 : un motif choisi pour le trait n'est jamais exécuté
            // (`_paint` ne remplit par motif que les remplissages) ; tout le
            // texte de sa cellule est perdu.
            final stroke = op == 'SC' || op == 'SCN';
            if (_pattern(resources, last.value, depth, lost || stroke)) {
              return true;
            }
            // P2-604 : motif choisi depuis une cellule sans /Resources. Comme
            // pour `Do` (P2-599), la bibliothèque ne le trouve pas dans les
            // ressources vides de la cellule et ne l'exécute jamais.
            final caller = _callerOf[resources];
            if (caller != null &&
                _named(resources, 'Pattern', last.value) == null &&
                _pattern(caller, last.value, depth, true)) {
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
  bool _form(CosDictionary resources, String name, bool perdu, int depth,
      bool lost, CosDictionary? type3) {
    final stream = _named(resources, 'XObject', name);
    if (stream == null) return false;
    final subtype = cos.resolve(stream.dictionary['Subtype']);
    if (subtype is! CosName || subtype.value != 'Form') return false;
    final own = cos.resolve(stream.dictionary['Resources']);
    return _run(stream, own is CosDictionary ? own : resources,
        (perdu: perdu, lost: lost, type3: type3), depth);
  }

  /// Cellule du motif de pavage [name], exécutée avec un état neuf.
  bool _pattern(CosDictionary resources, String name, int depth, bool lost) {
    final stream = _named(resources, 'Pattern', name);
    if (stream == null) return false;
    final own = cos.resolve(stream.dictionary['Resources']);
    final cell = own is CosDictionary
        ? own
        : _noneFor.putIfAbsent(resources, () {
            final none = CosDictionary();
            _callerOf[none] = resources;
            return none;
          });
    return _run(stream, cell, (perdu: true, lost: lost, type3: null), depth);
  }

  CosStream? _named(CosDictionary resources, String kind, String name) {
    final group = cos.resolve(resources[kind]);
    if (group is! CosDictionary) return null;
    final object = cos.resolve(group[name]);
    return object is CosStream ? object : null;
  }

  /// Police Type3 [name] des ressources ; null pour une autre police.
  CosDictionary? _type3Font(CosDictionary resources, String name) {
    final fonts = cos.resolve(resources['Font']);
    if (fonts is! CosDictionary) return null;
    final font = cos.resolve(fonts[name]);
    if (font is! CosDictionary) return null;
    final subtype = cos.resolve(font['Subtype']);
    return subtype is CosName && subtype.value == 'Type3' ? font : null;
  }

  /// L'affichage [op] en Type3 [font] exécute-t-il une procédure de glyphe
  /// qui affiche une chaîne non vide (P2-599, sonde de #983) ?
  ///
  /// Une procédure ne peut pas citer de police (refus
  /// `type3_ressource_citee`) : son texte s'affiche sans `Tf`, et
  /// `pdf_graphics` 16.2.0 ne l'extrait pas. Seuls les codes affichés
  /// comptent, chacun relié à sa procédure par `/Differences`, comme le
  /// fait la bibliothèque (`PdfFontInfo._loadType3Procs`) : une procédure
  /// à texte jamais affichée ne perd rien.
  bool _glyphsShowText(CosDictionary font, String op, List<CosObject> o) {
    final index = op == '"' ? 2 : 0;
    final shown = index < o.length ? o[index] : null;
    final strings = switch (shown) {
      CosString() when op != 'TJ' => [shown],
      CosArray(:final items) when op == 'TJ' => items.whereType<CosString>(),
      _ => const <CosString>[],
    };
    final procs = _procsOf[font] ??= _type3Procs(font);
    for (final string in strings) {
      for (final code in string.bytes) {
        final proc = procs[code];
        if (proc != null) {
          if (_procShows[proc] ??= _procShowsText(proc)) return true;
        } else if (!_namedOf[font]!.contains(code) &&
            _unmappedShowsText(font, code)) {
          return true;
        }
      }
    }
    return false;
  }

  /// P2-604 (sonde de #990, R2-09, R2-10, N-05) : le code [code], absent de
  /// `/Differences`, désigne-t-il pour un lecteur conforme une procédure qui
  /// affiche du texte ?
  ///
  /// La bibliothèque n'exécute aucune procédure pour un tel code ; un
  /// lecteur conforme la trouve par l'encodage de base (97 → `/a`). Tout son
  /// texte est donc perdu, quelle que soit la taille. Noms candidats : ceux
  /// des encodages Standard, WinAnsi et MacRoman pour l'ASCII imprimable,
  /// qui ne diffèrent qu'en 39 et 96 ; hors de l'ASCII, où ils divergent,
  /// toute procédure de la police (prudence : un refus de trop, jamais une
  /// perte tue).
  ///
  /// Mémorisé par police et par code (au plus 256), et une seule fois pour
  /// tous les codes hors ASCII : une page qui affiche des millions de codes
  /// d'une police de milliers de procédures ne relit pas la liste à chaque
  /// code.
  bool _unmappedShowsText(CosDictionary font, int code) {
    final key = code >= 0x20 && code <= 0x7e ? code : -1;
    return (_unmappedOf[font] ??= <int, bool>{})[key] ??=
        _unmappedLookup(font, code);
  }

  bool _unmappedLookup(CosDictionary font, int code) {
    final procs = cos.resolve(font['CharProcs']);
    if (procs is! CosDictionary) return false;
    final names = code >= 0x20 && code <= 0x7e
        ? _asciiGlyphNames(code)
        : procs.entries.keys;
    for (final name in names) {
      final proc = cos.resolve(procs[name]);
      if (proc is CosStream && (_procShows[proc] ??= _procShowsText(proc))) {
        return true;
      }
    }
    return false;
  }

  /// Code (0 à 255) → procédure, par `/Encoding /Differences` seulement.
  /// Remplit aussi [_namedOf] (P2-604).
  Map<int, CosStream> _type3Procs(CosDictionary font) {
    final named = _namedOf[font] = <int>{};
    final procs = cos.resolve(font['CharProcs']);
    final encoding = cos.resolve(font['Encoding']);
    if (procs is! CosDictionary || encoding is! CosDictionary) return const {};
    final differences = cos.resolve(encoding['Differences']);
    if (differences is! CosArray) return const {};
    final result = <int, CosStream>{};
    var code = 0;
    for (final item in differences.items) {
      final entry = cos.resolve(item);
      if (entry is CosInteger) {
        code = entry.value;
      } else if (entry is CosName) {
        named.add(code);
        final proc = cos.resolve(procs[entry.value]);
        if (proc is CosStream && code >= 0 && code < 256) {
          result[code] = proc;
        }
        code++;
      }
    }
    return result;
  }

  /// La procédure [proc] affiche-t-elle une chaîne non vide ?
  bool _procShowsText(CosStream proc) {
    Uint8List bytes;
    try {
      bytes = cos.decodeStreamData(proc);
    } on Exception {
      return false;
    }
    if (bytes.isEmpty) return false;
    final cursor = ContentStreamParser.cursor(bytes);
    try {
      for (var op = cursor.nextOperator();
          op != null;
          op = cursor.nextOperator()) {
        if ((op == 'Tj' || op == 'TJ' || op == "'" || op == '"') &&
            _showsString(op, cursor.takeOperation().operands)) {
          return true;
        }
      }
    } on Exception {
      return false;
    }
    return false;
  }

  bool _run(
      CosStream stream, CosDictionary resources, _Herite etat, int depth) {
    if (depth >= _maxDepth || _active.contains(stream)) return false;
    final byResources =
        (_memo[stream] ??= Map.identity())[resources] ??= <_Herite, bool>{};
    final known = byResources[etat];
    if (known != null) return known;
    Uint8List bytes;
    try {
      bytes = cos.decodeStreamData(stream);
    } on Exception {
      bytes = Uint8List(0);
    }
    _active.add(stream);
    final found = scan(bytes, resources,
        perdu: etat.perdu,
        depth: depth + 1,
        lost: etat.lost,
        type3: etat.type3);
    _active.remove(stream);
    byResources[etat] = found;
    return found;
  }
}

/// État hérité par un contenu imbriqué : « taille nulle ou aucune police »
/// ([perdu]), contenu jamais exécuté ([lost], P2-599), police Type3
/// courante ([type3], comparée par identité, P2-599).
typedef _Herite = ({bool perdu, bool lost, CosDictionary? type3});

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

/// Noms de glyphe du code ASCII imprimable [code] (0x20 à 0x7E) dans les
/// encodages Standard, WinAnsi et MacRoman (P2-604) : identiques sauf en 39
/// (`quoteright`, `quotesingle`) et 96 (`quoteleft`, `grave`).
List<String> _asciiGlyphNames(int code) {
  if (code >= 0x30 && code <= 0x39) return [_digits[code - 0x30]];
  if ((code >= 0x41 && code <= 0x5a) || (code >= 0x61 && code <= 0x7a)) {
    return [String.fromCharCode(code)];
  }
  return switch (code) {
    0x27 => const ['quoteright', 'quotesingle'],
    0x60 => const ['quoteleft', 'grave'],
    _ => [_asciiSymbols[code] ?? ''],
  };
}

const _digits = [
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
];

const _asciiSymbols = <int, String>{
  0x20: 'space',
  0x21: 'exclam',
  0x22: 'quotedbl',
  0x23: 'numbersign',
  0x24: 'dollar',
  0x25: 'percent',
  0x26: 'ampersand',
  0x28: 'parenleft',
  0x29: 'parenright',
  0x2a: 'asterisk',
  0x2b: 'plus',
  0x2c: 'comma',
  0x2d: 'hyphen',
  0x2e: 'period',
  0x2f: 'slash',
  0x3a: 'colon',
  0x3b: 'semicolon',
  0x3c: 'less',
  0x3d: 'equal',
  0x3e: 'greater',
  0x3f: 'question',
  0x40: 'at',
  0x5b: 'bracketleft',
  0x5c: 'backslash',
  0x5d: 'bracketright',
  0x5e: 'asciicircum',
  0x5f: 'underscore',
  0x7b: 'braceleft',
  0x7c: 'bar',
  0x7d: 'braceright',
  0x7e: 'asciitilde',
};
