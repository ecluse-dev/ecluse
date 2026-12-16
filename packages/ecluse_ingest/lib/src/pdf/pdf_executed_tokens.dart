import 'dart:typed_data';

import 'package:pdf_cos/pdf_cos.dart';
import 'package:pdf_graphics/pdf_graphics.dart';

import 'pdf_text_source.dart';

/// Contenu d'un formulaire, d'une cellule de motif ou d'une procédure de
/// glyphe, tel que la marche l'a mesuré : octets décodés (null : illisible,
/// la bibliothèque le lit vide) et nombre de lexèmes (P2-503).
typedef ExecutedContent = ({Uint8List? bytes, int tokens});

/// Poids d'un affichage de texte sous un motif de pavage quand la police ne
/// remplit pas par la cellule (police substituée, sans contours), pour la
/// cellule [cell] (P2-629, sonde de #1027 ; P2-630, sonde de #1034).
///
/// Pourquoi : `pdf_graphics` 16.2.0 (`_showText`) ne passe par
/// `_fillWithTilingPattern` que si la police a des contours ou est Type3.
/// Sinon, `_tilingPatternColor` tire une couleur unie de la cellule en
/// parcourant toutes ses opérations, à chaque affichage, sans rien carreler.
/// Le poids d'un remplissage de pavage (40 unités, P2-620) refusait 8 000
/// `(a) Tj` × 30 pages (T16, lu en 0,37 à 0,40 s) ; il ne voyait pas, à
/// l'inverse, une cellule de 20 000 opérations, lue en 3 s par page de 8 000
/// affichages (environ 20 ns par opération, mesure de la PR).
///
/// 8 unités (2 µs) par affichage : mesuré, T16 coûte environ 1,3 µs de
/// plus par affichage que le même texte en couleur unie.
///
/// Reprise P2-630 (décision 138, sonde de #1034) : le parcours ne coûte
/// rien pour un motif **non coloré** (`/PaintType` lu comme l'entier 2,
/// comme la bibliothèque) : elle prend la couleur des opérandes de `scn`
/// sans lire la cellule. Pour un motif coloré, il coûte par **opération**,
/// pas par lexème : la cellule est analysée une fois (`_opsCache`), puis
/// chaque affichage parcourt la liste des opérations. Mesures de la PR
/// (machine où 1 unité vaut environ 0,21 µs), par opération et par
/// affichage : 12 à 13 ns pour `n`, `q`, `Q`, `re`, `f`, `cm`, `d` ou un
/// opérateur inconnu ; 15 à 20 ns pour `g`, 25 ns pour `rg`, 41 à 45 ns
/// pour `k`, seuls opérateurs que la bibliothèque convertit en couleur. Le
/// poids par lexème (1 unité par 16) pesait 5 fois un `re` (5 lexèmes) :
/// B1 et B2 (cellule de 200 carrés, lues en moins de 0,6 s) étaient
/// refusés. D'où [_tilingWalkWeight], en seizièmes d'unité par
/// opération : 1 (13 à 16 ns), comme un lexème avant P2-630 ; 2 pour `g`
/// (26 à 31 ns), 3 pour `rg` (39 à 47 ns), 4 pour `k` (52 à 62 ns). Une
/// opération bien formée ne pèse jamais plus que ses lexèmes ne pesaient
/// (aucun refus nouveau), et jamais moins que sa mesure. La marge est mince
/// pour `n` (1,1 à 1,3 fois la mesure), comme avant P2-630 : la relever
/// refusait une cellule de 200 `n` sous 8 000 `(a) Tj` × 30 pages, lue en
/// 0,95 s sur `main`.
///
/// [cell] : le flux du motif (`/PatternType 1`) ; [content] : sa mesure
/// ([ExecutedContent]). Cellule illisible pour le curseur de `pdf_cos`
/// (exception), ou octets inconnus : le poids par lexème d'avant (P2-629),
/// par prudence.
int tilingTextColorCost(
    CosStream cell, ExecutedContent content, CosDocument cos) {
  final paintType = cos.resolve(cell.dictionary['PaintType']);
  if (paintType is CosInteger && paintType.value == 2) return _tilingTextBase;
  return _tilingWalkWeights[cell] ??= _tilingWalkWeight(content);
}

/// Poids fixe d'un affichage de texte sous un pavage (P2-629) : 8 unités.
const int _tilingTextBase = 8;

/// Poids mémorisé du parcours de chaque cellule (P2-630) : la cellule est
/// la même pour tout le document, ses octets aussi (`pdf_cos` garde le
/// flux décodé).
final Expando<int> _tilingWalkWeights = Expando('poids du parcours');

/// Poids d'un affichage qui parcourt la cellule [content] (P2-630, voir
/// [tilingTextColorCost]) : opérations lues par le curseur de `pdf_cos`
/// 16.4, celui de `ContentStreamParser.parse` qu'appelle la bibliothèque.
int _tilingWalkWeight(ExecutedContent content) {
  final bytes = content.bytes;
  final byTokens = _tilingTextBase + content.tokens ~/ 16;
  if (bytes == null) return byTokens;
  var ops = 0;
  // Seizièmes d'unité de plus pour les opérations de couleur.
  var colors = 0;
  try {
    final cursor = ContentStreamParser.cursor(bytes);
    for (var op = cursor.nextOperation();
        op != null;
        op = cursor.nextOperation()) {
      ops++;
      colors += switch (op.operator) { 'g' => 1, 'rg' => 2, 'k' => 3, _ => 0 };
    }
  } on Exception {
    return byTokens;
  }
  return _tilingTextBase + (ops + colors) ~/ 16;
}

/// Lexèmes **exécutés** par une page, ré-exécutions comprises (P2-564,
/// spec P2-562, décision 113).
///
/// Le budget de P2-503 comptait chaque contenu une fois : un formulaire une
/// fois par marche, un glyphe Type3 une fois par code. Or `pdf_graphics`
/// 16.2.0 ré-exécute :
///
/// - un formulaire à **chaque** `Do` (`_doXObject`, sans cache de rendu) :
///   un formulaire de 900 000 lexèmes dessiné 30 fois épuisait la mémoire
///   (témoin de la fiche P2-554) ;
/// - un glyphe Type3 pour chaque **état** nouveau (`_drawType3Glyph`, clé de
///   `_Type3Cell.matches` : code, partie linéaire de la matrice du glyphe,
///   couleurs de remplissage et de trait, alphas, épaisseur), à chaque
///   affichage sous un motif ou un masque souple (`cacheable` faux), et
///   au-delà de 1 024 cellules par page (`_maxType3Cells`) : un glyphe de
///   400 000 lexèmes affiché en 20 tailles était lu en plus de 4 s ;
/// - la cellule d'un motif de pavage, jusqu'à 3 fois par remplissage
///   (multiplicateur de #921) ;
/// - les passages de texte de cette cellule, **rejoués sur chaque carreau**
///   de la zone remplie (P2-580, voir [_paint]).
///
/// Cette classe fait une **exécution à blanc** des contenus de la page : elle
/// suit l'état graphique qui décide des ré-exécutions, ajoute les lexèmes de
/// chaque contenu exécuté, et s'arrête dès que le compte dépasse le budget.
/// Elle ne dessine rien, ne décode rien : les octets et les lexèmes viennent
/// de la mesure de la page ([formContent], [glyph]).
///
/// **Toujours au moins aussi fine que la bibliothèque.** La clé d'un glyphe
/// est approchée : couleur lue comme (espace, opérandes), alpha et épaisseur
/// lus comme les valeurs écrites. Deux écritures d'une même couleur font deux
/// clés : on peut compter une exécution de trop, jamais une de moins. La
/// partie linéaire est calculée dans l'ordre de la bibliothèque, opérandes
/// non numériques lus 0 comme `_num`.
///
/// **Bornée.** Un formulaire (ou une cellule) est relu pour chaque état
/// d'entrée nouveau ; pour un état déjà vu, on ajoute le coût mémorisé d'une
/// nouvelle exécution (ses glyphes déjà gardés ne coûtent plus rien). Chaque
/// relecture ajoute au compte au moins ses lexèmes, et la marche s'arrête au
/// budget : le travail est borné par le budget, plus les opérations gardées
/// d'un contenu (analysé une fois par page, comme `_parsedOps`).
final class PdfExecutedTokens {
  PdfExecutedTokens({
    required this.cos,
    required this.maxTokens,
    required this.maxRuns,
    required this.formContent,
    required this.glyph,
    required this.glyphPaints,
    required this.type3Procs,
    required this.glyphsFill,
    required this.shadingWeight,
    required this.patternWeight,
    this.maxGlyphShows = defaultMaxGlyphShows,
  });

  /// Plafond par défaut de [maxGlyphShows] (P2-589).
  static const int defaultMaxGlyphShows = 2000000;

  final CosDocument cos;

  /// Budget de lexèmes exécutés de la page (`maxTokensPerPage`).
  final int maxTokens;

  /// Budget d'exécutions de formulaires de la page (P2-502).
  final int maxRuns;

  /// Contenu mesuré d'un formulaire ou d'une cellule ; null si la marche ne
  /// l'a pas mesuré (rien n'est compté : elle mesure tout ce que la page peut
  /// citer).
  final ExecutedContent? Function(CosStream) formContent;

  /// Coût d'une procédure de glyphe, en lexèmes pondérés (P2-574) : à sa
  /// première exécution sur la page (la bibliothèque l'analyse alors, cache
  /// `_opsCache` de l'interpréteur de la page), puis à chaque exécution
  /// suivante ; [popsCaller] : elle exécute un `Q` de plus que ses `q`
  /// (P2-592, voir [_unbalanced]), relevé dans la même lecture.
  final ({int first, int again, bool popsCaller}) Function(CosStream) glyph;

  /// Procédures déjà exécutées sur la page : les suivantes coûtent
  /// `again`.
  final Set<CosStream> _glyphsRun = Set.identity();

  /// Remplissages faits par une procédure de glyphe (relevé large), pour un
  /// glyphe affiché sous un motif de pavage hérité (P2-565).
  final int Function(CosStream) glyphPaints;

  /// Code → procédure d'une police Type3 (`/Differences`).
  final Map<int, CosStream> Function(CosDictionary) type3Procs;

  /// Une police (non Type3) remplit-elle son texte avec le motif (#921) ?
  final bool Function(CosDictionary) glyphsFill;

  /// Poids d'un `sh` qui nomme l'ombre [name] dans [resources], les
  /// ressources du flux qui l'exécute (P2-617) ; [name] null : premier
  /// opérande absent ou qui n'est pas un nom.
  final int Function(CosDictionary resources, String? name) shadingWeight;

  /// Poids d'une peinture sous le motif [name] de [resources] (P2-617) : 0
  /// pour un motif de pavage.
  final int Function(CosDictionary resources, String? name) patternWeight;

  /// Budget d'affichages de glyphes Type3 de la page, rejeux compris
  /// (P2-589, décision 122).
  ///
  /// Pourquoi un second budget : le modèle de #943 compte une **exécution**
  /// de procédure par état, juste pour la bibliothèque, qui garde le glyphe
  /// dessiné. Mais chaque code affiché coûte encore son placement et
  /// l'extraction de son caractère : mesure de #971
  /// (`bench/mesure_affichages_repetes.py`, graine 42), environ 520 ns et
  /// 120 octets par code, 10 000 000 de codes lus en 5 à 6 s et 1,2 Go sans
  /// refus. À 2 000 000, la droite de cette mesure donne environ 1 s et
  /// 260 Mo ; les documents de 1 000 000 de codes ou moins restent lus.
  /// Chaque code compte, qu'il ait une procédure ou non, quel que soit le
  /// mode de rendu : on peut compter un affichage de trop, jamais un de
  /// moins.
  final int maxGlyphShows;

  /// Un contenu imbriqué exécuté (formulaire, cellule de motif, procédure de
  /// glyphe Type3) a un `Q` de plus que ses `q` (P2-592, sonde de #965, S1
  /// et S2) : la page est refusée après la marche, si le budget tient.
  ///
  /// `pdf_graphics` 16.2.0 n'a qu'une pile d'états pour toute la page, et
  /// `_restoreState` ne teste que `_stateStack.isEmpty` : un tel `Q` dépile
  /// un état de l'appelant, que la sortie du contenu ne rétablit pas
  /// (`_doXObject` reprend même pour état courant le dernier état restant).
  /// Le `Q` suivant de l'appelant rétablit alors un état plus ancien : une
  /// taille, un motif, une police, un mode ou une matrice que ce compteur,
  /// qui suit sa pile, ne voit pas. Mesuré sur `main` (30f355f) : 50
  /// affichages sous un motif lourd lus en 5 s au lieu d'être refusés, et
  /// une ligne perdue sans refus (taille 0 rétablie côté bibliothèque).
  ///
  /// Non couvert : le groupe d'un masque souple, que cette marche n'exécute
  /// pas (relevé ici, une lecture de plus d'un groupe sain de 22 Mo sortait
  /// du critère de la décision 100).
  bool _unbalanced = false;

  int _tokens = 0;
  int _runs = 0;

  /// Codes affichés en police Type3 jusqu'ici, rejeux compris (P2-589).
  int _glyphShows = 0;

  /// Lexèmes de glyphes exécutés pour une clé nouvelle (cas (a) de la spec) :
  /// retirés du coût mémorisé d'un sous-arbre, la bibliothèque les retrouve
  /// dans ses cellules.
  int _newKeyTokens = 0;

  final Set<String> _glyphKeys = <String>{};
  static const int _maxGlyphKeys = 1024;

  /// Passages de texte (`Tj`, chaque chaîne d'un `TJ`, `'`, `"`) émis
  /// jusqu'ici, rejeux de cellules compris (P2-580).
  int _shows = 0;

  /// Caractères de ces passages (P2-588) : octets de chaîne, ou, dans une
  /// cellule de motif, unités produites par la police si elles sont plus
  /// nombreuses (P2-598, voir [_cellChars]).
  int _chars = 0;

  /// Opérateurs `sh` exécutés jusqu'ici (P2-610, [shadings]).
  int _shadings = 0;

  /// Opérateurs `Tf` exécutés jusqu'ici (P2-611, [fontSets]).
  int _fontSets = 0;

  /// Peintures sous un motif exécutées jusqu'ici (P2-616, [patternPaints]).
  int _patternPaints = 0;

  /// Poids des `sh` et des peintures sous un motif exécutés jusqu'ici, au
  /// poids de leur propre ombre (P2-617, [shadingCost]).
  int _shadingCost = 0;

  /// Borne de [_shadingCost] : bien au-delà de tout plafond, loin du
  /// débordement.
  static const int _maxShadingCost = 1 << 60;

  void _addShadingCost(int weight) {
    final total = _shadingCost + weight;
    _shadingCost = total > _maxShadingCost ? _maxShadingCost : total;
  }

  /// Profondeur d'exécution de cellules de motif par [_paint] (P2-598).
  int _inCell = 0;

  final Map<String, (int, int, int, int, int, int, int, int, int)> _memo =
      <String, (int, int, int, int, int, int, int, int, int)>{};
  final Map<CosStream, List<_Op>> _ops = Map.identity();
  final Map<Object, int> _ids = Map.identity();
  final Set<CosStream> _active = Set.identity();
  int _depth = 0;

  /// Profondeur de formulaires au-delà de laquelle la bibliothèque n'exécute
  /// plus rien (`_maxFormDepth`).
  static const int _maxDepth = 16;

  int get tokens => _tokens;
  int get runs => _runs;

  /// Passages de texte et leurs caractères ([_shows], [_chars]), rejeux
  /// compris : le budget du document les pèse (P2-602, reprise 1 de #999).
  int get shows => _shows;
  int get chars => _chars;

  /// Opérateurs `sh` exécutés, rejeux de formulaires et de cellules compris :
  /// le budget du document les pèse (P2-610).
  int get shadings => _shadings;

  /// Opérateurs `Tf` exécutés, rejeux de formulaires et de cellules compris :
  /// le budget du document pèse les chargements de police (P2-611).
  int get fontSets => _fontSets;

  /// Peintures sous un motif (P2-616), rejeux de formulaires et de cellules
  /// compris : remplissages et affichages de texte quand le remplissage est
  /// un motif, `SC`/`SCN` qui nomment un motif. `pdf_graphics` 16.2.0 y
  /// refait l'ombre d'un motif d'ombre comme pour un `sh` ; le budget du
  /// document les pèse au poids de l'ombre de motif la plus lourde de la
  /// page.
  int get patternPaints => _patternPaints;

  /// `sh` et peintures sous un motif, rejeux compris, chacun au poids de sa
  /// propre ombre ([shadingWeight], [patternWeight]) (P2-617, décision
  /// 134) : P2-616 les pesait tous au poids de l'ombre la plus lourde de la
  /// page, et refusait une page qui peint une fois un maillage puis des
  /// dégradés simples (sonde de #1014).
  int get shadingCost => _shadingCost;

  /// Codes affichés en police Type3, rejeux compris ([maxGlyphShows]) : le
  /// budget du document les pèse aussi (P2-609).
  int get glyphShows => _glyphShows;

  int _id(Object o) => _ids[o] ??= _ids.length + 1;

  /// Exécution à blanc de la page : [content] (flux de `/Contents` joints),
  /// de [contentTokens] lexèmes, avec ses [resources]. Lève
  /// [PdfTooManyFormRuns] ou [PdfTooManyOperators] au-delà d'un budget.
  void run(Uint8List content, int contentTokens, CosDictionary resources) {
    try {
      _add(contentTokens, 0);
      _exec(_parse(content), resources, _State(), nested: false);
    } on _Over {
      // Le budget dépassé est dit ci-dessous.
    }
    if (_runs > maxRuns) throw const PdfTooManyFormRuns();
    if (_tokens > maxTokens) throw const PdfTooManyOperators();
    if (_glyphShows > maxGlyphShows) throw const PdfTooManyOperators();
    // Après les budgets : un piège qui les dépasse garde son motif (R01 à
    // R04 de #965, refusés `plafond_executions_formulaires`).
    if (_unbalanced) throw const PdfUnbalancedRestore();
  }

  /// [n] affichages de glyphes Type3 de plus ([maxGlyphShows]).
  void _addGlyphShows(int n) {
    _glyphShows += n;
    if (_glyphShows > maxGlyphShows) throw const _Over();
  }

  void _add(int tokens, int runs) {
    _tokens += tokens;
    _runs += runs;
    if (_tokens > maxTokens || _runs > maxRuns) throw const _Over();
  }

  /// Opérations gardées de [bytes]. Chaque remplissage porte la boîte de son
  /// tracé dans l'espace de l'utilisateur du moment ([_Box], P2-580) : les
  /// points de `m`, `l`, `c`, `v`, `y` et `re`, lus comme `_num` (0 pour un
  /// opérande absent). Boîte inconnue (null) si un opérande n'est pas un
  /// nombre, ou si `cm`, `Q` ou `Do` interviennent au milieu du tracé (les
  /// points suivants ne seraient plus dans le même repère). `S`, `s`, `n`
  /// et les remplissages ferment le tracé.
  ///
  /// Compte aussi, dans [_pathTokens], les lexèmes de construction et de
  /// peinture de tracé de [bytes] (rabais d'un formulaire redessiné,
  /// P2-590), et note dans [_clips] un flux qui découpe.
  List<_Op> _parse(Uint8List bytes) {
    final ops = <_Op>[];
    final cursor = ContentStreamParser.cursor(bytes);
    var box = _PathBox();
    var path = 0;
    var clips = false;
    // Opérateur de tracé et, s'ils sont tous des nombres, au plus [arity]
    // de ses opérandes (comme `glyphCost`) : un nombre en trop garde le
    // prix plein.
    void pathOp(int arity) {
      path++;
      if (arity > 0 && cursor.pendingIsNumeric) {
        final n = cursor.numberCount;
        path += n < arity ? n : arity;
      }
    }

    void points(int pairs) {
      if (!cursor.pendingIsNumeric) {
        box.unknown = true;
        return;
      }
      final n = cursor.numberCount;
      final v = cursor.numbers;
      for (var i = 0; i < pairs; i++) {
        box.add(2 * i < n ? v[2 * i] : 0, 2 * i + 1 < n ? v[2 * i + 1] : 0);
      }
    }

    try {
      for (var op = cursor.nextOperator();
          op != null;
          op = cursor.nextOperator()) {
        switch (op) {
          case 'm' || 'l':
            pathOp(2);
            points(1);
          case 'c':
            pathOp(6);
            points(3);
          case 'v' || 'y':
            pathOp(4);
            points(2);
          case 'h':
            pathOp(0);
          case 'W' || 'W*':
            clips = true;
          case 're':
            pathOp(4);
            if (!cursor.pendingIsNumeric) {
              box.unknown = true;
            } else {
              final n = cursor.numberCount;
              final v = cursor.numbers;
              final x = n > 0 ? v[0] : 0.0;
              final y = n > 1 ? v[1] : 0.0;
              final w = n > 2 ? v[2] : 0.0;
              final h = n > 3 ? v[3] : 0.0;
              box
                ..add(x, y)
                ..add(x + w, y + h);
            }
          case 'S' || 's' || 'n':
            pathOp(0);
            box = _PathBox();
            // Un trait peut exécuter une cellule de motif : gardé pour la
            // pile (reprise 1 de P2-579), sans autre effet.
            if (op != 'n') ops.add(_Op.stroke);
          case 'sh':
            // Opérandes gardés : l'ombre nommée est pesée (P2-617).
            ops.add(_Op('sh', cursor.takeOperation().operands));
          case 'q':
            ops.add(_Op.q);
          case 'Q':
            if (box.any) box.unknown = true;
            ops.add(_Op.bigQ);
          case 'BT':
            ops.add(_Op.bt);
          case 'f' || 'F' || 'f*' || 'B' || 'B*' || 'b' || 'b*':
            // Remplir et tracer (`B`, `b`) n'a pas été mesuré : prix plein.
            if (op == 'f' || op == 'F' || op == 'f*') pathOp(0);
            ops.add(_Op('f', const <CosObject>[], box.result));
            box = _PathBox();
          case 'cm' || 'Do':
            if (box.any) box.unknown = true;
            ops.add(_Op(op, cursor.takeOperation().operands));
          case 'Tm' ||
                'Tf' ||
                'Tz' ||
                'Tc' ||
                'Tw' ||
                'Tr' ||
                'w' ||
                'gs' ||
                'g' ||
                'rg' ||
                'k' ||
                'cs' ||
                'sc' ||
                'scn' ||
                'G' ||
                'RG' ||
                'K' ||
                'CS' ||
                'SC' ||
                'SCN' ||
                'Tj' ||
                'TJ' ||
                "'" ||
                '"':
            ops.add(_Op(op, cursor.takeOperation().operands));
        }
      }
    } on Exception {
      // La bibliothèque s'arrête aussi sur une erreur de syntaxe : ce qui
      // précède est exécuté.
    }
    _lastPathTokens = path;
    _lastClips = clips;
    return ops;
  }

  int _lastPathTokens = 0;
  bool _lastClips = false;

  /// Lexèmes de tracé de chaque formulaire analysé ([_parse]).
  final Map<CosStream, int> _pathTokens = Map.identity();

  /// Formulaires qui découpent (`W`, `W*`) : aucun rabais.
  final Set<CosStream> _clips = Set.identity();

  /// Formulaires déjà exécutés sur la page (P2-590).
  final Set<CosStream> _formsRun = Set.identity();

  /// Coût, en lexèmes, d'une exécution de plus du formulaire [object] de
  /// [tokens] lexèmes, une fois analysé (P2-590, décision 122).
  ///
  /// Pourquoi : la bibliothèque garde les opérations analysées d'un
  /// formulaire (`_opsCache`, par page) et ne fait, à chaque `Do` suivant,
  /// que les réinterpréter. Mesure de #970 (`mesure_formulaires_traces.py`,
  /// graine 42, budget levé) : chaque dessin supplémentaire d'un formulaire
  /// de traits (`l … S`), de courbes (`c … S`) ou de rectangles pleins
  /// (`re f`) coûte 7 à 12 % du premier ; compté au prix plein, un
  /// formulaire sain de 100 000 lexèmes dessiné 10 fois (34 ms, 30 Mo) était
  /// refusé. Les lexèmes de construction et de peinture d'un tracé comptent
  /// donc un huitième (12,5 %) à partir du deuxième dessin ; tout autre
  /// lexème (`q`, `Q`, `cm`, couleurs, texte, `Do`…) garde le prix plein, et
  /// un formulaire qui découpe n'a aucun rabais : ces familles n'ont pas été
  /// mesurées en redessin, et `q` répété (témoin de P2-554) épuisait la
  /// mémoire. Les cellules de motif ne sont pas concernées.
  int _againTokens(CosStream object, int tokens) {
    if (_clips.contains(object)) return tokens;
    final path = _pathTokens[object] ?? 0;
    if (path <= 0 || path > tokens) return tokens;
    return tokens - path + (path + 7) ~/ 8;
  }

  static double _num(List<CosObject> o, int i) {
    if (i >= o.length) return 0;
    final v = o[i];
    return v is CosInteger
        ? v.value.toDouble()
        : v is CosReal
            ? v.value
            : 0;
  }

  /// [_num] après résolution d'une référence indirecte (`/FontMatrix`).
  double _resolvedNum(List<CosObject> o, int i) =>
      i >= o.length ? 0 : _num([cos.resolve(o[i])], 0);

  static String _operands(List<CosObject> o) => o
      .map((v) => v is CosInteger
          ? '${v.value}'
          : v is CosReal
              ? '${v.value}'
              : v is CosName
                  ? '/${v.value}'
                  : '?')
      .join(' ');

  void _exec(List<_Op> ops, CosDictionary resources, _State s,
      {required bool nested}) {
    final saved = <_State>[];
    // Copie paresseuse : `q` empile l'état courant sans le copier ; la
    // première modification qui suit en fait une copie. Une suite de
    // 900 000 `q` (témoin de P2-554) n'alloue ainsi qu'une pile de
    // références, pas 900 000 états.
    var shared = false;
    _State w() {
      if (shared) {
        s = s.copy();
        shared = false;
      }
      return s;
    }

    // État du texte : hors de la pile q/Q.
    var tm = const _Lin(1, 0, 0, 1);
    // Pile désaccordée (reprise 1 de P2-579, sonde de #965, R01 à R04) :
    // `pdf_graphics` 16.2.0 n'a qu'une pile d'états pour la page, et un `Q`
    // en trop dans un formulaire, une procédure de glyphe Type3 ou une
    // cellule de motif dépile les états de ce contenu-ci, sans que le
    // `finally` de l'appelé les rétablisse ; `_doXObject` reprend même pour
    // état courant le dernier état restant. Les états de `saved` d'indice
    // inférieur à `unsafeBelow` ont pu être dépilés ainsi : en rétablir un,
    // ou dépiler une pile vide (état de l'appelant), rend l'échelle
    // horizontale inconnue (`hScaleUnknown`), qui ne dispense plus de
    // compter un texte rempli par le motif. Les autres champs de l'état
    // gardent leur suivi actuel.
    var unsafeBelow = 0;
    for (final op in ops) {
      final o = op.operands;
      switch (op.name) {
        case 'q':
          saved.add(s);
          shared = true;
        case 'Q':
          if (saved.isNotEmpty) {
            s = saved.removeLast();
            shared = true;
            if (saved.length < unsafeBelow) {
              w()
                ..hScaleUnknown = true
                ..geometryUnknown = true;
              unsafeBelow = saved.length;
            }
          } else {
            w()
              ..hScaleUnknown = true
              ..geometryUnknown = true;
            // P2-592 : un `Q` sans `q` dans un contenu imbriqué dépile un
            // état de l'appelant, sur tous ses champs (taille, motif,
            // police, mode, matrice…). Aucun compteur ne suit cette pile :
            // refus (`malforme`, la norme veut `q` et `Q` appariés dans un
            // même flux).
            if (nested) _unbalanced = true;
          }
        case 'BT':
          tm = const _Lin(1, 0, 0, 1);
        case 'cm':
          w().ctm =
              _Lin(_num(o, 0), _num(o, 1), _num(o, 2), _num(o, 3)).times(s.ctm);
        case 'Tm':
          tm = _Lin(_num(o, 0), _num(o, 1), _num(o, 2), _num(o, 3));
        case 'Tf':
          _fontSets++;
          final fonts = cos.resolve(resources['Font']);
          final first = o.isEmpty ? null : o.first;
          final font = first is CosName && fonts is CosDictionary
              ? cos.resolve(fonts[first.value])
              : null;
          w().font = font is CosDictionary ? font : null;
          w().size = _num(o, 1);
        case 'Tz':
          w()
            ..hScale = _num(o, 0) / 100
            ..hScaleUnknown = false;
        case 'Tc':
          w().charSpacing = _num(o, 0);
        case 'Tw':
          w().wordSpacing = _num(o, 0);
        case 'Tr':
          w().mode = _num(o, 0).toInt();
        case 'w':
          w().lineWidth = _num(o, 0);
        case 'g' || 'rg' || 'k':
          w().fill = '${op.name}:${_operands(o)}';
          w().fillPattern = null;
          w().fillWeight = 0;
          w().fillCell = null;
        case 'cs':
          w().fill = 'cs:${_operands(o)}';
          w().fillPattern = null;
          w().fillWeight = 0;
          w().fillCell = null;
        case 'sc' || 'scn':
          w().fill = '${s.fill.split('|').first}|sc:${_operands(o)}';
          final last = o.isEmpty ? null : o.last;
          w().fillPattern = last is CosName ? last.value : null;
          // Poids du motif résolu ici, comme sa cellule (P2-617).
          w().fillWeight =
              last is CosName ? patternWeight(resources, last.value) : 0;
          // Résolu ici, dans les ressources du flux qui le choisit : un
          // formulaire ou un glyphe hérite du motif lui-même, pas de son nom
          // (sonde de #921, I01 à I07 : Fm0 à ressources propres, sans
          // `/Pattern`, remplissait 50 fois avec le motif de la page).
          w().fillCell = null;
          if (last is CosName) {
            final patterns = cos.resolve(resources['Pattern']);
            final cell = patterns is CosDictionary
                ? cos.resolve(patterns[last.value])
                : null;
            if (cell is CosStream) {
              w().fillCell = cell;
              w().fillCellResources = resources;
            }
          }
        case 'G' || 'RG' || 'K' || 'CS':
          w().stroke = '${op.name}:${_operands(o)}';
        case 'SC' || 'SCN':
          w().stroke = '${s.stroke.split('|').first}|SC:${_operands(o)}';
          final strokeLast = o.isEmpty ? null : o.last;
          if (strokeLast is CosName) {
            _patternPaints++;
            _addShadingCost(patternWeight(resources, strokeLast.value));
          }
        case 'gs':
          _gs(o, resources, w());
        case 'f':
          if (s.fillPattern != null) {
            _patternPaints++;
            _addShadingCost(s.fillWeight);
          }
          _paint(s, op.box);
        case 'sh':
          _shadings++;
          // `_applyShading` lit le premier opérande (P2-617).
          final first = o.isEmpty ? null : o.first;
          _addShadingCost(
              shadingWeight(resources, first is CosName ? first.value : null));
        case 'Tj' || "'" || '"' || 'TJ' when s.fillPattern != null:
          _patternPaints++;
          _addShadingCost(_textPaintWeight(s));
      }
      switch (op.name) {
        case 'Tj':
          _show(o.isEmpty ? null : o.first, s, tm, resources);
        case "'":
          _show(o.isEmpty ? null : o.last, s, tm, resources);
        case '"':
          // `"` pose `Tw` et `Tc` avant d'afficher, comme la bibliothèque.
          w()
            ..wordSpacing = _num(o, 0)
            ..charSpacing = _num(o, 1);
          _show(o.length < 3 ? null : o[2], s, tm, resources);
        case 'TJ':
          final arr = o.isEmpty ? null : o.first;
          if (arr is CosArray) {
            for (final item in arr.items) {
              if (item is CosString) _show(item, s, tm, resources);
            }
          }
        case 'Do':
          final first = o.isEmpty ? null : o.first;
          if (first is! CosName) break;
          final xs = cos.resolve(resources['XObject']);
          if (xs is! CosDictionary) break;
          final x = cos.resolve(xs[first.value]);
          if (x is! CosStream) break;
          final sub = x.dictionary['Subtype'];
          if (sub is! CosName || sub.value != 'Form') break;
          _nested(x, resources, s, tm, form: true);
      }
      switch (op.name) {
        case 'Do':
          unsafeBelow = saved.length;
          w()
            ..hScaleUnknown = true
            ..geometryUnknown = true;
        case 'gs' || 'f' || 'S' || 'sh' || 'Tj' || 'TJ' || "'" || '"':
          unsafeBelow = saved.length;
      }
    }
  }

  /// État graphique nommé : alphas et épaisseur (clé d'un glyphe), masque
  /// souple (glyphes ré-exécutés à chaque affichage).
  void _gs(List<CosObject> o, CosDictionary resources, _State s) {
    final first = o.isEmpty ? null : o.first;
    final states = cos.resolve(resources['ExtGState']);
    if (first is! CosName || states is! CosDictionary) return;
    final state = cos.resolve(states[first.value]);
    if (state is! CosDictionary) return;
    double? number(String key) {
      final v = cos.resolve(state[key]);
      return v is CosInteger
          ? v.value.toDouble()
          : v is CosReal
              ? v.value
              : null;
    }

    s.fillAlpha = number('ca') ?? s.fillAlpha;
    s.strokeAlpha = number('CA') ?? s.strokeAlpha;
    s.lineWidth = number('LW') ?? s.lineWidth;
    final mask = cos.resolve(state['SMask']);
    if (mask is CosDictionary) s.softMask = true;
    if (mask is CosName) s.softMask = false;
  }

  /// Remplissage avec le motif de pavage courant : cellule exécutée 3 fois
  /// au plus (#921), puis ses passages de texte rejoués sur chaque carreau
  /// (P2-580).
  ///
  /// `_fillWithTilingPattern` (`pdf_graphics` 16.2.0) couvre la zone remplie
  /// de `(i1 - i0 + 1) × (j1 - j0 + 1)` carreaux, bornes de la zone lues dans
  /// l'espace du motif. Dès 4 carreaux, la cellule est exécutée une fois
  /// dans un enregistreur puis rejouée sur chaque carreau : les tracés
  /// rejoués ne coûtent presque rien à l'extraction, mais chaque passage de
  /// texte rejoué refait un passage de texte (mesure de #958 : 1,5 s et
  /// 802 Mo pour un témoin compté 900 000 lexèmes). Chaque passage rejoué
  /// compte ici pour un lexème. [box] : boîte du tracé rempli dans l'espace
  /// de l'utilisateur ([_parse]) ; null si elle est inconnue (texte rempli,
  /// remplissage d'une procédure de glyphe) : 4 096 carreaux, le plus que
  /// la bibliothèque remplisse.
  ///
  /// Texte rempli (P2-588) : [text] donne, seulement si la cellule affiche
  /// du texte, la boîte des contours de la chaîne en espace du glyphe et la
  /// partie linéaire qui la porte dans la page ([_textBox]) ; seule la
  /// borne haute du nombre de carreaux est alors retenue.
  ///
  /// Caractères rejoués (P2-588) : un passage rejoué refait aussi
  /// l'extraction de chacun de ses caractères. Sonde de #966, A05 et A06 :
  /// cellule de 20 `Tj` de 3 000 caractères (ou 5 de 20 000) sur 3 969
  /// carreaux, comptée 79 380 lexèmes, lue en 1,8 à 2,9 s avec 230 à
  /// 384 millions de caractères extraits, soit environ 8 ns par caractère
  /// contre environ 1,6 µs par passage rejoué (#958). Chaque tranche de
  /// [_charsPerToken] octets de chaîne rejoués compte donc un lexème de
  /// plus.
  ///
  /// Exécutions de la cellule (P2-629, sonde de #1027) : une seule dès
  /// 4 carreaux, enregistrée puis rejouée ; 3 au plus en deçà. Les 3
  /// exécutions comptées pour tout remplissage, ajoutées au poids d'un
  /// remplissage de pavage (P2-620), refusaient 1 000 remplissages hachurés
  /// de 25 carreaux × 100 pages (S07, lu en 0,76 à 0,81 s).
  void _paint(_State s, _Box? box, {(_Box?, _Lin) Function()? text}) {
    final cell = s.fillCell;
    final cellResources = s.fillCellResources;
    if (cell == null || cellResources == null) return;
    // Motif déjà en cours d'exécution : la bibliothèque remplit en couleur
    // unie (`_activeTilingPatterns`).
    if (_active.contains(cell)) return;
    final int tiles;
    if (text != null) {
      final (textBox, toPage) = text();
      tiles = _tiles(cell, textBox, toPage, exact: false);
    } else {
      tiles = _tiles(cell, box, s.ctm);
    }
    var shows = 0;
    var chars = 0;
    var glyphShows = 0;
    _inCell++;
    try {
      for (var i = 0; i < (tiles < 4 ? 3 : 1); i++) {
        final before = _shows;
        final charsBefore = _chars;
        final glyphsBefore = _glyphShows;
        _nested(cell, cellResources, s, const _Lin(1, 0, 0, 1), form: false);
        if (i == 0) {
          shows = _shows - before;
          chars = _chars - charsBefore;
          glyphShows = _glyphShows - glyphsBefore;
        }
      }
    } finally {
      _inCell--;
    }
    // Moins de 4 carreaux : exécution directe, au plus 3 fois, déjà comptée.
    if (tiles < 4) return;
    // Carreaux rejoués (P2-620) : la bibliothèque rejoue la cellule
    // enregistrée sur chaque carreau, même quand elle ne dessine rien.
    _addShadingCost(tiles ~/ _tilesPerShadingUnit);
    if (shows == 0) return;
    final replayed =
        tiles * (shows + (chars + _charsPerToken - 1) ~/ _charsPerToken);
    _shows += tiles * shows;
    _chars += tiles * chars;
    _add(replayed, 0);
    // Chaque carreau refait aussi les affichages de glyphes Type3 de la
    // cellule (P2-589), au quart de leur prix : un affichage rejoué coûte
    // environ 150 ns et presque aucune mémoire (cellule de 1 000 à 3 000
    // codes sur 3 969 carreaux, lue en 0,6 à 1,8 s et 24 à 31 Mo sur
    // `main`), contre 520 ns et 120 octets pour un affichage direct. Les
    // compter au plein prix refusait la cellule de 1 000 codes, lue en
    // 0,6 s. Au quart, le plafond admet au plus 8 000 000 de rejeux, environ
    // 1,2 s.
    _addGlyphShows((tiles * glyphShows + 3) ~/ 4);
  }

  /// Poids d'un affichage de texte sous le motif courant (P2-629) : celui
  /// d'un remplissage ([_State.fillWeight]), sauf sous un motif de pavage
  /// quand la police connue n'a pas de contours et n'est pas Type3 : la
  /// bibliothèque ne carrelle rien, elle parcourt la cellule
  /// ([tilingTextColorCost] ; rien pour un motif non coloré, P2-630).
  /// Police inconnue ou cellule illisible pour la marche : le poids d'un
  /// remplissage (prudence).
  int _textPaintWeight(_State s) {
    final cell = s.fillCell;
    final font = s.font;
    if (cell == null || font == null) return s.fillWeight;
    final type = cos.resolve(cell.dictionary['PatternType']);
    if (type is! CosInteger || type.value != 1) return s.fillWeight;
    final subtype = cos.resolve(font['Subtype']);
    if (subtype is CosName && subtype.value == 'Type3') return s.fillWeight;
    if (glyphsFill(font)) return s.fillWeight;
    final content = formContent(cell);
    if (content == null) return s.fillWeight;
    return tilingTextColorCost(cell, content, cos);
  }

  /// Carreaux rejoués par unité du poids des ombres (P2-620, voir [_paint]) :
  /// 64, soit 1 unité (0,25 µs) pour 64 carreaux, 64 unités pour 4 096.
  ///
  /// Mesure de la PR : 100 000 remplissages de 244 pt d'une cellule `n` de
  /// 4 pt (près de 4 000 carreaux chacun) se lisent en 2,0 à 2,3 s, contre
  /// 0,87 s pour la même cellule sur 10 pt (moins de 25 carreaux) ; environ
  /// 3,7 ns par carreau, soit 1 unité pour 68. Un remplissage de ce genre
  /// pèse ainsi 6 + 40 + 62 = 108 unités, pour 80 à 92 mesurées.
  static const int _tilesPerShadingUnit = 64;

  /// Octets de chaîne rejoués par lexème compté (voir [_paint]) : 100, soit
  /// 2 fois la prudence sur le rapport mesuré (environ 200).
  static const int _charsPerToken = 100;

  /// Caractères extraits d'un passage [bytes] en [font] dans une cellule de
  /// motif (P2-598) : unités UTF-16 que produit `charFor` pour chaque code
  /// (`codesOf`), comme l'extraction de `pdf_graphics` 16.2.0, et jamais
  /// moins que les octets (le compte de P2-588).
  ///
  /// Pourquoi : sonde de #980, une `/ToUnicode` qui associe l'octet `<61>` à
  /// 100 à 1 000 unités multiplie d'autant le texte extrait à chaque rejeu.
  /// Une cellule de 2 000 octets ainsi étendue, rejouée sur 3 969 carreaux,
  /// était comptée 79 380 lexèmes et lue en 6,8 à 10,6 s (ou épuisait la
  /// mémoire) ; le coût suit les unités produites, pas les octets.
  ///
  /// Seulement dans une cellule : ailleurs, un passage est extrait une fois
  /// et son coût reste celui de la chaîne lue. Police qui ne se charge pas :
  /// les octets, comme avant (la bibliothèque ne l'affiche pas non plus).
  int _cellChars(CosDictionary font, Uint8List bytes) {
    final info = _fontInfo(font);
    if (info == null) return bytes.length;
    var units = 0;
    for (final code in info.codesOf(bytes)) {
      units += info.charFor(code).length;
    }
    return units > bytes.length ? units : bytes.length;
  }

  /// [PdfFontInfo] de [font], chargée une fois ([_fontInfos]).
  PdfFontInfo? _fontInfo(CosDictionary font) =>
      _fontInfos.putIfAbsent(font, () {
        try {
          return PdfFontInfo.load(cos, font);
        } on Object {
          return null;
        }
      });

  /// Police de la bibliothèque pour [font] (`PdfFontInfo.load`, ce que
  /// charge `_showText`) ; null si elle ne se charge pas.
  final Map<CosDictionary, PdfFontInfo?> _fontInfos = Map.identity();

  /// Boîte des points de contrôle de chaque contour de glyphe (espace du
  /// glyphe) ; [_Box.none] pour un contour sans point.
  final Map<PdfPath, _Box> _outlineBoxes = Map.identity();

  /// Boîte de la chaîne [bytes] remplie par le motif, comme la construit
  /// `_showText` puis `_glyphOutlinePath` (`pdf_graphics` 16.2.0) : chaque
  /// contour de glyphe décalé de l'avance courante divisée par
  /// `taille × Tz`, avance qui suit les largeurs de la police, `Tc` et `Tw`.
  /// Renvoie la boîte en espace du glyphe et la partie linéaire
  /// `[taille × Tz, 0, 0, taille] · Tm · CTM` (la montée `Ts` ne fait que
  /// translater). Boîte inconnue (null, 4 096 carreaux) si la police ne se
  /// charge pas, n'a pas de contours, s'écrit verticalement, ou si l'état
  /// suivi a pu se désaccorder de celui de la bibliothèque
  /// ([_State.geometryUnknown], [_State.hScaleUnknown]). Une boîte plus
  /// grande que celle de la bibliothèque ne fait que compter plus de
  /// carreaux.
  (_Box?, _Lin) _textBox(
      CosDictionary font, Uint8List bytes, _State s, _Lin tm) {
    final toPage = _Lin(s.size * s.hScale, 0, 0, s.size).times(tm).times(s.ctm);
    if (s.geometryUnknown || s.hScaleUnknown) return (null, toPage);
    final info = _fontInfo(font);
    if (info == null || !info.hasOutlines || info.isVertical) {
      return (null, toPage);
    }
    final emScale = s.size * s.hScale;
    if (emScale == 0 || !emScale.isFinite) return (null, toPage);
    final List<int> codes;
    try {
      codes = info.codesOf(bytes);
    } on Object {
      return (null, toPage);
    }
    final wordSpacing = info.isCid ? 0.0 : s.wordSpacing;
    var advance = 0.0;
    var minX = double.infinity, minY = double.infinity;
    var maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final code in codes) {
      final outline = info.outlineFor(code);
      if (outline != null) {
        final b = _outlineBoxes[outline] ??= _outlineBox(outline);
        if (!b.empty) {
          final offset = advance / emScale;
          if (offset + b.minX < minX) minX = offset + b.minX;
          if (offset + b.maxX > maxX) maxX = offset + b.maxX;
          if (b.minY < minY) minY = b.minY;
          if (b.maxY > maxY) maxY = b.maxY;
        }
      }
      var tx = info.widthOf(code) * s.size + s.charSpacing;
      if (code == 0x20) tx += wordSpacing;
      advance += tx * s.hScale;
    }
    if (minX > maxX) return (_Box.none, toPage);
    if (!minX.isFinite || !maxX.isFinite || !minY.isFinite || !maxY.isFinite) {
      return (null, toPage);
    }
    return (_Box(minX, minY, maxX, maxY), toPage);
  }

  /// Boîte des points d'un contour, comme `_segmentPoints` (points de
  /// contrôle des courbes compris).
  static _Box _outlineBox(PdfPath outline) {
    var minX = double.infinity, minY = double.infinity;
    var maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    void add(double x, double y) {
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }

    for (final segment in outline.segments) {
      switch (segment) {
        case PdfMoveTo(:final x, :final y) || PdfLineTo(:final x, :final y):
          add(x, y);
        case PdfCubicTo():
          add(segment.x1, segment.y1);
          add(segment.x2, segment.y2);
          add(segment.x3, segment.y3);
        case PdfClosePath():
          break;
      }
    }
    return minX > maxX ? _Box.none : _Box(minX, minY, maxX, maxY);
  }

  /// Plus grand nombre de carreaux que `_fillWithTilingPattern` peut
  /// remplir pour la boîte [box] (espace de l'utilisateur, CTM de partie
  /// linéaire [ctm]) avec la cellule [cell] ; 0 si elle ne remplit rien.
  ///
  /// Les coins de la boîte passent dans l'espace de la page (partie linéaire
  /// de la CTM : seules les étendues comptent) puis dans celui du motif
  /// (inverse de `/Matrix`, lue comme `_patternMatrix`). Pour une étendue
  /// `d` (en pas), la bibliothèque prend `ceil(max) - floor(min) + 2`
  /// colonnes, entre `ceil(d) + 1` et `ceil(d) + 2` : la borne haute est
  /// comptée. Au-delà de 4 096 carreaux, elle ne remplit rien ; on ne
  /// retient ce cas que si la borne **basse** le dépasse et que la boîte est
  /// exacte (transformation qui garde les axes), sinon 4 096.
  ///
  /// [exact] faux (texte rempli, P2-588) : la boîte peut être plus grande
  /// que celle de la bibliothèque ; le cas « plus de 4 096 carreaux, rien
  /// n'est rempli » n'est alors jamais retenu.
  int _tiles(CosStream cell, _Box? box, _Lin ctm, {bool exact = true}) {
    const maxTiles = 4096;
    final dict = cell.dictionary;
    final m = cos.resolve(dict['Matrix']);
    final p = m is CosArray && m.length >= 6
        ? _Lin(_num(m.items, 0), _num(m.items, 1), _num(m.items, 2),
            _num(m.items, 3))
        : const _Lin(1, 0, 0, 1);
    final det = p.a * p.d - p.b * p.c;
    // `inverted()` de `pdf_cos` : null sous 1e-12, la bibliothèque ne
    // remplit rien.
    if (det.abs() < 1e-12) return 0;
    final inv = _Lin(p.d / det, -p.b / det, -p.c / det, p.a / det);
    final bboxObject = cos.resolve(dict['BBox']);
    if (bboxObject is! CosArray || bboxObject.length < 4) return 0;
    final bbox = [
      for (final item in bboxObject.items) _num([cos.resolve(item)], 0)
    ];
    double step(String key, double fallback) {
      final v = _num([cos.resolve(dict[key])], 0);
      return (v == 0 ? fallback : v).abs();
    }

    final xStep = step('XStep', (bbox[2] - bbox[0]).abs());
    final yStep = step('YStep', (bbox[3] - bbox[1]).abs());
    if (xStep == 0 || yStep == 0) return 0;
    if (box == null) return maxTiles;
    if (box.empty) return 0;
    // Point (x, y) de l'utilisateur vers le motif : (x, y) · CTM · inverse.
    final n = ctm.times(inv);
    var minX = double.infinity, minY = double.infinity;
    var maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final (x, y) in [
      (box.minX, box.minY),
      (box.maxX, box.minY),
      (box.minX, box.maxY),
      (box.maxX, box.maxY),
    ]) {
      final u = x * n.a + y * n.c;
      final v = x * n.b + y * n.d;
      if (u < minX) minX = u;
      if (u > maxX) maxX = u;
      if (v < minY) minY = v;
      if (v > maxY) maxY = v;
    }
    final dx = (maxX - minX) / xStep;
    final dy = (maxY - minY) / yStep;
    if (!dx.isFinite || !dy.isFinite) return maxTiles;
    // Marge d'arrondi : la bibliothèque calcule point par point, avec la
    // translation.
    const e = 1e-6;
    final axes = (n.b == 0 && n.c == 0) || (n.a == 0 && n.d == 0);
    if (exact && axes && dx < maxTiles && dy < maxTiles) {
      final low = ((dx - e).ceil() + 1) * ((dy - e).ceil() + 1);
      if (low > maxTiles) return 0;
    }
    if (dx >= maxTiles || dy >= maxTiles) return maxTiles;
    final high = ((dx + e).ceil() + 2) * ((dy + e).ceil() + 2);
    return high > maxTiles ? maxTiles : high;
  }

  void _show(CosObject? text, _State s, _Lin tm, CosDictionary resources) {
    if (text is! CosString) return;
    final font = s.font;
    final bytes = text.bytes;
    // Un passage de texte (P2-580) : compté même s'il n'affiche rien
    // (prudence, pour les rejeux de cellule).
    if (bytes.isNotEmpty) {
      _shows++;
      _chars +=
          _inCell > 0 && font != null ? _cellChars(font, bytes) : bytes.length;
    }
    if (font == null || bytes.isEmpty || s.size == 0) return;
    final subtype = cos.resolve(font['Subtype']);
    final fills = s.mode == 0 || s.mode == 2 || s.mode == 4 || s.mode == 6;
    if (subtype is! CosName || subtype.value != 'Type3') {
      // Police à contours remplie par le motif (#921) : une peinture par
      // affichage. À `emScale = taille × Tz / 100` nul, `_showText` ne
      // construit aucun glyphe et ne remplit rien (P2-579) ; une Type3, plus
      // bas, exécute ses procédures quelle que soit l'échelle.
      if (s.fillPattern != null &&
          fills &&
          (s.size * s.hScale != 0 || s.hScaleUnknown) &&
          glyphsFill(font)) {
        _paint(s, null, text: () => _textBox(font, bytes, s, tm));
      }
      return;
    }
    // Chaque code affiché coûte, glyphe gardé ou non (P2-589).
    _addGlyphShows(bytes.length);
    if (s.mode == 3 || s.mode == 7) return;
    final procs = type3Procs(font);
    if (procs.isEmpty) return;
    // Comme `font_info.dart` : `[0.001 0 0 0.001 0 0]` quand `/FontMatrix`
    // manque, n'est pas un tableau ou a moins de 6 éléments, et éléments
    // résolus. La bibliothèque exécute le glyphe dans tous ces cas ; ne rien
    // compter (B13c de la sonde de #943 : glyphe de 1,5 M lexèmes lu) ou
    // confondre les tailles (B13b : éléments indirects lus comme 0) laissait
    // passer « 20 tailles ».
    final fm = cos.resolve(font['FontMatrix']);
    final g = fm is CosArray && fm.length >= 6
        ? _Lin(_resolvedNum(fm.items, 0), _resolvedNum(fm.items, 1),
            _resolvedNum(fm.items, 2), _resolvedNum(fm.items, 3))
        : const _Lin(0.001, 0, 0, 0.001);
    // Partie linéaire de glyphToText · [sx 0 0 size] · Tm · CTM, dans
    // l'ordre de `_drawType3Glyph`.
    final sx = s.size * s.hScale;
    final size = s.size;
    final a1 = g.a * sx + g.b * 0.0;
    final b1 = g.a * 0.0 + g.b * size;
    final c1 = g.c * sx + g.d * 0.0;
    final d1 = g.c * 0.0 + g.d * size;
    final a2 = a1 * 1.0 + b1 * 0.0;
    final b2 = a1 * 0.0 + b1 * 1.0;
    final c2 = c1 * 1.0 + d1 * 0.0;
    final d2 = c1 * 0.0 + d1 * 1.0;
    final a3 = a2 * tm.a + b2 * tm.c;
    final b3 = a2 * tm.b + b2 * tm.d;
    final c3 = c2 * tm.a + d2 * tm.c;
    final d3 = c2 * tm.b + d2 * tm.d;
    final p = s.ctm;
    final a = a3 * p.a + b3 * p.c;
    final b = a3 * p.b + b3 * p.d;
    final c = c3 * p.a + d3 * p.c;
    final d = c3 * p.b + d3 * p.d;
    final uncached = s.fillPattern != null || s.softMask;
    final state = '${_id(font)}|$a|$b|$c|$d|${s.fill}|${s.stroke}|'
        '${s.fillAlpha}|${s.strokeAlpha}|${s.lineWidth}';
    for (final code in bytes) {
      final proc = procs[code];
      if (proc == null) continue;
      final costs = glyph(proc);
      // P2-592 : `_executeType3Proc` ne rétablit pas les états qu'un `Q` en
      // trop de la procédure a dépilés.
      if (costs.popsCaller) _unbalanced = true;
      final cost = _glyphsRun.add(proc) ? costs.first : costs.again;
      if (uncached) {
        _add(cost, 0);
        // Remplissages de la procédure sous le motif hérité (P2-565).
        if (s.fillPattern != null) {
          for (var i = glyphPaints(proc); i > 0; i--) {
            _paint(s, null);
          }
        }
        continue;
      }
      final key = '$code|$state';
      if (_glyphKeys.contains(key)) continue;
      if (_glyphKeys.length < _maxGlyphKeys) {
        _glyphKeys.add(key);
        _newKeyTokens += cost;
      }
      _add(cost, 0);
    }
  }

  /// Formulaire ([form]) ou cellule de motif [object], exécuté depuis
  /// [resources] dans l'état [s].
  void _nested(CosStream object, CosDictionary resources, _State s, _Lin tm,
      {required bool form}) {
    // Cycle (déjà jugé par la marche) ou profondeur de la bibliothèque :
    // rien de plus n'est exécuté.
    if (_active.contains(object) || _depth >= _maxDepth) return;
    final content = formContent(object);
    if (content == null) return;
    final own = cos.resolve(object.dictionary['Resources']);
    final inner = own is CosDictionary ? own : resources;
    // `_inCell` : les caractères d'un même contenu ne se comptent pas de la
    // même façon dans une cellule et hors cellule (P2-598).
    final key = '${_id(object)}|${_id(inner)}|${form ? 1 : 0}|'
        '${_inCell > 0 ? 1 : 0}|'
        '${s.key(s.font == null ? 0 : _id(s.font!), s.fillCell == null ? 0 : _id(s.fillCell!))}|${tm.a}|${tm.b}|${tm.c}|${tm.d}';
    final known = _memo[key];
    if (known != null) {
      _shows += known.$3;
      _chars += known.$4;
      _shadings += known.$6;
      _fontSets += known.$7;
      _patternPaints += known.$8;
      _addShadingCost(known.$9);
      _add(known.$1, known.$2);
      _addGlyphShows(known.$5);
      return;
    }
    final tokens0 = _tokens;
    final runs0 = _runs;
    final shows0 = _shows;
    final chars0 = _chars;
    final glyphShows0 = _glyphShows;
    final shadings0 = _shadings;
    final fontSets0 = _fontSets;
    final patternPaints0 = _patternPaints;
    final shadingCost0 = _shadingCost;
    final newKey0 = _newKeyTokens;
    final bytes = content.bytes;
    final ops = bytes == null
        ? null
        : _ops[object] ??= () {
            final parsed = _parse(bytes);
            _pathTokens[object] = _lastPathTokens;
            if (_lastClips) _clips.add(object);
            return parsed;
          }();
    // Formulaire déjà exécuté sur la page : ses opérations sont gardées par
    // la bibliothèque (P2-590). Sans octets lisibles, aucun rabais.
    final again =
        form && ops != null ? _againTokens(object, content.tokens) : null;
    final charged =
        again != null && !_formsRun.add(object) ? again : content.tokens;
    _add(charged, form ? 1 : 0);
    if (ops != null) {
      final inside = s.copy();
      // La bibliothèque ignore une `/Matrix` de moins de 6 éléments
      // (`matrix.length >= 6`) et lit ses éléments sans les résoudre. Une
      // `[0 0 0 0]` appliquée ici annulait la CTM et confondait toutes les
      // tailles de glyphe (B14 de la sonde de #943).
      final m = cos.resolve(object.dictionary['Matrix']);
      final matrix = m is CosArray && m.length >= 6
          ? _Lin(_num(m.items, 0), _num(m.items, 1), _num(m.items, 2),
              _num(m.items, 3))
          : null;
      if (form) {
        if (matrix != null) inside.ctm = matrix.times(inside.ctm);
      } else {
        // Cellule de motif : `_runPatternCell` part de la seule matrice du
        // motif (translation du carreau près), pas de la CTM de l'appelant
        // (P2-580 : un remplissage de motif dans la cellule se mesure dans
        // ce repère).
        inside.ctm = matrix ?? const _Lin(1, 0, 0, 1);
        // `_runPatternCell` part d'un état neuf (`Tc`, `Tw`, `Tz`, police) :
        // le texte rempli dans la cellule garde la boîte inconnue (P2-588).
        inside.geometryUnknown = true;
        // Le même état neuf n'a pas de motif de remplissage (P2-620) : la
        // cellule remplit en noir tant qu'elle n'en choisit pas un. Hérité,
        // chacun de ses remplissages pesait un remplissage de pavage de
        // plus (cellule `0 0 2 2 re f` sur 40 pt, 5 000 × 10 pages, lue en
        // 0,43 s, refusée dès la deuxième page).
        inside
          ..fillPattern = null
          ..fillWeight = 0
          ..fillCell = null
          ..fillCellResources = null;
      }
      _active.add(object);
      _depth++;
      try {
        _exec(ops, inner, inside, nested: true);
      } finally {
        _depth--;
        _active.remove(object);
      }
    }
    // Coût d'une nouvelle exécution dans le même état : tout, sauf les
    // glyphes gardés ici pour la première fois.
    // Le formulaire lui-même y compte au prix d'un redessin (P2-590).
    _memo[key] = (
      _tokens -
          tokens0 -
          (_newKeyTokens - newKey0) -
          (charged - (again ?? charged)),
      _runs - runs0,
      _shows - shows0,
      _chars - chars0,
      _glyphShows - glyphShows0,
      _shadings - shadings0,
      _fontSets - fontSets0,
      _patternPaints - patternPaints0,
      _shadingCost - shadingCost0,
    );
  }
}

/// Budget dépassé : la marche s'arrête.
final class _Over implements Exception {
  const _Over();
}

/// Opération gardée par l'exécution à blanc. Tous les remplissages de
/// tracé ont un seul nom, `f`, et portent la boîte de leur tracé ([box]).
final class _Op {
  const _Op(this.name, this.operands, [this.box]);
  final String name;
  final List<CosObject> operands;
  final _Box? box;

  static const q = _Op('q', <CosObject>[]);
  static const bigQ = _Op('Q', <CosObject>[]);
  static const bt = _Op('BT', <CosObject>[]);

  /// Trait : ne compte rien, peut exécuter un contenu imbriqué (reprise 1
  /// de P2-579, voir [PdfExecutedTokens._exec]).
  static const stroke = _Op('S', <CosObject>[]);
}

/// Boîte d'un tracé dans l'espace de l'utilisateur ; [empty] : tracé sans
/// point (la bibliothèque ne remplit rien).
final class _Box {
  const _Box(this.minX, this.minY, this.maxX, this.maxY, {this.empty = false});
  final double minX, minY, maxX, maxY;
  final bool empty;

  static const none = _Box(0, 0, 0, 0, empty: true);
}

/// Boîte d'un tracé en construction ([PdfExecutedTokens._parse]).
final class _PathBox {
  double minX = double.infinity, minY = double.infinity;
  double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
  bool any = false;
  bool unknown = false;

  void add(double x, double y) {
    any = true;
    if (x < minX) minX = x;
    if (x > maxX) maxX = x;
    if (y < minY) minY = y;
    if (y > maxY) maxY = y;
  }

  /// Boîte du remplissage : null si inconnue.
  _Box? get result => unknown
      ? null
      : any
          ? _Box(minX, minY, maxX, maxY)
          : _Box.none;
}

/// Partie linéaire (a, b, c, d) d'une matrice.
final class _Lin {
  const _Lin(this.a, this.b, this.c, this.d);
  final double a, b, c, d;

  /// this · other, comme `PdfMatrix.concat`.
  _Lin times(_Lin o) => _Lin(a * o.a + b * o.c, a * o.b + b * o.d,
      c * o.a + d * o.c, c * o.b + d * o.d);
}

/// État graphique suivi (sauvé par `q`, rétabli par `Q`).
final class _State {
  _Lin ctm = const _Lin(1, 0, 0, 1);
  CosDictionary? font;
  double size = 0;
  double hScale = 1;

  /// Échelle horizontale peut-être autre que [hScale] : pile désaccordée par
  /// un contenu imbriqué (reprise 1 de P2-579, voir [PdfExecutedTokens]).
  bool hScaleUnknown = false;

  /// État peut-être désaccordé de celui de la bibliothèque (mêmes causes que
  /// [hScaleUnknown], plus l'état neuf d'une cellule de motif), sans retour
  /// par `Tz` : la boîte d'un texte rempli est alors inconnue (P2-588).
  bool geometryUnknown = false;

  /// `Tc` et `Tw` (P2-588), lus comme `_num`.
  double charSpacing = 0;
  double wordSpacing = 0;
  int mode = 0;
  String fill = 'g:0';
  String stroke = 'G:0';
  String? fillPattern;

  /// Poids d'une peinture sous [fillPattern], résolu dans les ressources du
  /// flux qui l'a choisi (P2-617) : un formulaire hérite du motif, pas de
  /// son nom.
  int fillWeight = 0;
  CosStream? fillCell;
  CosDictionary? fillCellResources;
  double fillAlpha = 1;
  double strokeAlpha = 1;
  double lineWidth = 1;
  bool softMask = false;

  _State copy() => _State()
    ..ctm = ctm
    ..font = font
    ..size = size
    ..hScale = hScale
    ..hScaleUnknown = hScaleUnknown
    ..geometryUnknown = geometryUnknown
    ..charSpacing = charSpacing
    ..wordSpacing = wordSpacing
    ..mode = mode
    ..fill = fill
    ..stroke = stroke
    ..fillPattern = fillPattern
    ..fillWeight = fillWeight
    ..fillCell = fillCell
    ..fillCellResources = fillCellResources
    ..fillAlpha = fillAlpha
    ..strokeAlpha = strokeAlpha
    ..lineWidth = lineWidth
    ..softMask = softMask;

  /// Clé d'entrée d'un formulaire : tout ce qui peut changer ce qu'il
  /// exécute.
  String key(int fontId, int cellId) => '${ctm.a}|${ctm.b}|${ctm.c}|${ctm.d}|'
      '$fontId|$cellId|$size|$hScale|$hScaleUnknown|$geometryUnknown|'
      '$charSpacing|$wordSpacing|$mode|$fill|$stroke|'
      '$fillPattern|$fillWeight|$fillAlpha|$strokeAlpha|$lineWidth|$softMask';
}
