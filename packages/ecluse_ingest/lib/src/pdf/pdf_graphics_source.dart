import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf_cos/pdf_cos.dart';
import 'package:pdf_document/pdf_document.dart';
import 'package:pdf_graphics/pdf_graphics.dart';

import '../zip_guard.dart';
import 'pdf_text_source.dart';

/// Implémentation de [PdfTextSource] sur `pdf_graphics` (version fixée).
///
/// Les seuls appels à la bibliothèque du dépôt sont ici.
final class PdfGraphicsTextSource implements PdfTextSource {
  const PdfGraphicsTextSource({
    this.maxDecodedBytesPerPage = 32 * 1024 * 1024,
    this.maxDecodedBytesTotal = 128 * 1024 * 1024,
  });

  /// Octets décodés au plus pour une page : ses flux de contenu et les
  /// XObjects de formulaire de ses ressources (P2-430). Un flux de contenu
  /// ordinaire pèse quelques Ko à quelques Mo ; `pdf_cos` ne pose aucun
  /// plafond, et quelques centaines de Ko compressés suffisaient à en
  /// produire des centaines de Mo.
  final int maxDecodedBytesPerPage;

  /// Octets décodés au plus pour tout le document, chaque flux compté une
  /// fois : `pdf_cos` garde en cache les flux décodés.
  final int maxDecodedBytesTotal;

  @override
  PdfOpenDocument open(Uint8List bytes) {
    try {
      return _Open(PdfDocument.open(bytes), maxDecodedBytesPerPage,
          maxDecodedBytesTotal);
    } on CosPasswordException {
      throw const PdfSourceException(encrypted: true);
    } catch (_) {
      // Le message d'erreur d'une bibliothèque peut citer du contenu.
      throw const PdfSourceException();
    }
  }
}

/// Mode de rendu invisible (`3 Tr`), comme le fait la détection de scans de
/// `pdf_graphics`.
/// `/Nom Do` : dessin d'un XObject.
final RegExp _doOperator = RegExp(r'/([^\s/<>\[\]()%]+)\s+Do(?![A-Za-z])');

/// Opérateurs d'affichage de texte.
final RegExp _showText = RegExp(r'(^|[\s\]\)>])(Tj|TJ)(?![A-Za-z])');

final RegExp _invisibleText = RegExp(r'(^|[\s\]\)>])3\s+Tr(?![A-Za-z])');

final class _Open implements PdfOpenDocument {
  _Open(this._doc, this._maxPerPage, this._maxTotal);

  final PdfDocument _doc;
  final int _maxPerPage;
  final int _maxTotal;

  /// Flux déjà comptés dans [_decodedTotal] (identité des objets).
  final Set<CosStream> _countedForDocument = Set.identity();
  int _decodedTotal = 0;

  /// Taille décodée des flux de police déjà mesurés et acceptés : tables
  /// `/ToUnicode` (P2-459), programmes de police `/FontFile`, `/FontFile2`,
  /// `/FontFile3` et `/CIDToGIDMap` (P2-465), par objet (identité : `pdf_cos` rend le même objet pour une même
  /// référence). Sonde sur #808, cas H22 : une table de 26 Mio partagée par
  /// 60 pages était redécodée pour la mesure à chaque page, alors que la
  /// bibliothèque la garde en cache ; un PDF lu en 4,3 s était refusé en
  /// `plafond_duree`. Une table déjà mesurée n'est plus décodée : sa taille
  /// connue est comptée pour la page, comme avant ; pour le document, elle
  /// l'est une fois ([_countedForDocument]).
  ///
  /// Borné **par octets**, au plafond du document (P2-464) : chaque entrée
  /// compte la taille décodée de sa table plus [_fontStreamEntryCost], et la
  /// somme reste sous [_maxTotal]. Au-delà, une table nouvelle est mesurée à
  /// chaque page, comme avant ; la mesure n'est jamais relâchée, seul le
  /// temps en dépend.
  ///
  /// Le cache était borné à 4 096 entrées. Sonde sur #808 (2e passage), cas
  /// C4096 : 4 096 petites tables distinctes le remplissaient, puis une table
  /// partagée de 26 Mio était redécodée à chaque page (H22) ; un PDF valide,
  /// lu en 3,0 s sur la base, était refusé en `plafond_duree`. Une borne en
  /// nombre d'entrées laisse toujours un tel préfixe évincer les tables
  /// suivantes ; une borne en octets ne le peut pas : une table n'est mesurée
  /// pour la première fois qu'à l'intérieur du plafond du document
  /// ([_decodedTotal]), donc la somme des tailles en cache ne le dépasse
  /// jamais. Seul le coût fixe par entrée peut épuiser la borne, au-delà de
  /// deux millions d'entrées pour 128 Mio, plus que de tables dans un PDF
  /// sous le plafond de taille de fichier (50 Mo, quelques dizaines d'octets
  /// au moins par objet).
  ///
  /// Les programmes de police partagent ce cache et sa borne (P2-465) : un
  /// programme de police partagé par toutes les pages, comme le sont
  /// d'ordinaire les polices embarquées, n'est décodé qu'une fois.
  ///
  /// Le cache ne garde que des entiers : la table décodée, elle, est gardée
  /// par `pdf_cos`, et elle est comptée une fois dans [_decodedTotal]. La
  /// mémoire du cache reste donc bien en deçà de sa borne.
  final Map<CosStream, int> _fontStreamSizes = Map.identity();
  int _fontStreamCachedBytes = 0;

  /// Coût fixe compté par entrée du cache : de l'ordre de ce qu'occupe une
  /// entrée d'une table de hachage (clé, valeur, chaînage).
  static const int _fontStreamEntryCost = 64;

  /// Page à partir de laquelle le document est lu sous la lecture stricte
  /// (P2-484) ; `null` tant que la marche ordinaire accepte chaque page.
  ///
  /// La marche ordinaire compte trop de niveaux autour des polices Type3
  /// (celles des PDF de TeX, par exemple : neuf sur une page plate suffisent).
  /// Assouplir son compte laissait lire, à chaque essai, des PDF dont le texte
  /// profond était perdu sans avertissement. La règle est donc additive : ce
  /// que la marche ordinaire accepte n'est pas rejugé, et ce qu'elle refuse
  /// n'est lu que si la lecture stricte montre, sur **toutes** les pages du
  /// document, que rien n'en est perdu ([_checkNothingLost]).
  int? _strictFrom;

  /// Noms qu'un glyphe Type3 dessine (`Do`), pour l'ensemble des procédures
  /// d'un `/CharProcs` et pour chacune ; `null` si une procédure peut afficher
  /// du texte ou n'a pas pu être lue (voir [_drawnByGlyph]).
  final Map<CosDictionary, Set<String>?> _drawnByFont = Map.identity();
  final Map<CosStream, Set<String>?> _drawnByProc = Map.identity();

  /// Noms dessinés au plus par les glyphes d'une police : au-delà, la police
  /// n'est pas jugée (refus gardé), et le coût reste linéaire.
  static const int _maxDrawnNames = 64;

  /// Citations de polices Type3 et de formulaires encore admises sous la
  /// lecture stricte, pour tout le document : au-delà, le refus de la marche
  /// ordinaire est gardé. Sans cette borne, 6 Mo de 400 polices citées par 400
  /// formulaires, refusés en 0,1 s par la marche ordinaire, occupaient la
  /// lecture 20 s.
  int _strictVisitsLeft = 1 << 16;

  void _countStrictVisit() {
    if (--_strictVisitsLeft < 0) throw const PdfNestingTooDeep();
  }

  @override
  bool get isEncrypted => _doc.cos.isEncrypted;

  @override
  int get pageCount => _doc.pageCount;

  @override
  PdfExtras extras(bool Function() expired) {
    _checkEarlierPages(expired);
    final cos = _doc.cos;
    final catalog = _doc.catalog;
    var annotations = false;
    try {
      for (var i = 0; i < _doc.pageCount && !annotations; i++) {
        if (expired()) throw const PdfReadTooSlow();
        annotations = _doc.page(i).annotations.isNotEmpty;
      }
    } on PdfReadTooSlow {
      rethrow;
    } catch (_) {
      // Une page dont les annotations sont illisibles est comptée comme en
      // ayant : on avertit plutôt que de se taire.
      annotations = true;
    }
    final names = cos.resolve(catalog['Names']);
    final openAction = cos.resolve(catalog['OpenAction']);
    final aa = cos.resolve(catalog['AA']);
    final javascript =
        (names is CosDictionary && names.containsKey('JavaScript')) ||
            (openAction is CosDictionary && openAction.containsKey('JS')) ||
            aa is CosDictionary;
    return PdfExtras(
      hasMetadata: _doc.info.values.any((v) => v.trim().isNotEmpty),
      hasAnnotations: annotations,
      hasForms: cos.resolve(catalog['AcroForm']) is CosDictionary,
      hasJavaScript: javascript,
    );
  }

  @override
  PdfPageInfo page(int index) {
    final page = _doc.page(index);
    // Avant tout décodage par la bibliothèque : taille décodée mesurée avec
    // un plafond, flux par flux (P2-430).
    _checkPage(page, index);
    final content = page.contentBytes();
    return PdfPageInfo(
      text: PdfTextExtractor.extract(_doc, index).text,
      hasContent: content.any((b) => b > 0x20),
      hasImage: _drawsImage(page, content),
      hasInvisibleText: _invisibleText.hasMatch(String.fromCharCodes(content)),
      hasTextOperators: _showText.hasMatch(String.fromCharCodes(content)),
    );
  }

  /// Mesure [page] ([_checkDecodedSize]) avant tout décodage. Une page refusée
  /// pour imbrication est rejugée par la lecture stricte (P2-484), ainsi que
  /// toutes les suivantes ; les précédentes le sont par [_checkEarlierPages].
  void _checkPage(PdfPage page, int index) {
    if (_strictFrom == null) {
      try {
        _checkDecodedSize(page);
        return;
      } on PdfNestingTooDeep {
        _strictFrom = index;
      }
    }
    _checkDecodedSize(page, strict: true);
    _checkNothingLost(page);
  }

  /// Rejuge par la lecture stricte les pages lues avant la première page
  /// refusée par la marche ordinaire : le document entier est lu sans perte,
  /// ou il reste refusé. Fait à la fin, le minuteur consulté à chaque page.
  void _checkEarlierPages(bool Function() expired) {
    for (var i = 0; i < (_strictFrom ?? 0); i++) {
      if (expired()) throw const PdfReadTooSlow();
      try {
        final page = _doc.page(i);
        _checkDecodedSize(page, strict: true);
        _checkNothingLost(page);
      } catch (_) {
        throw const PdfNestingTooDeep();
      }
    }
  }

  /// Lève [PdfNestingTooDeep] si un glyphe que [page] affiche n'a pas de
  /// caractère connu : la bibliothèque l'omet du texte sans le dire (glyphe
  /// Type3 de code inférieur à 32, par exemple une ligature de TeX).
  ///
  /// La page est interprétée une fois de plus, seulement sous la lecture
  /// stricte. Les textes affichés par un glyphe ou par un motif y sont déjà
  /// exclus : ceux de la page et de ses formulaires suffisent.
  void _checkNothingLost(PdfPage page) {
    final device = RecordingPdfDevice();
    PdfInterpreter(cos: _doc.cos, device: device, resolveOverprint: false)
        .drawPage(page);
    for (final command in device.commands) {
      if (command is! PdfDrawTextCommand) continue;
      for (final glyph in command.run.glyphs ?? const <PdfGlyphPlacement>[]) {
        if (glyph.text?.isEmpty ?? true) throw const PdfNestingTooDeep();
      }
    }
  }

  /// Noms que dessine (`Do`) la procédure de glyphe [proc], ou `null` si elle
  /// peut afficher du texte, par elle-même ou par un motif, ou n'a pas pu être
  /// lue. Le contenu est analysé comme le fera la bibliothèque : les données
  /// d'une image en ligne n'y passent pas pour des opérateurs.
  Set<String>? _drawnByGlyph(CosStream proc) {
    if (_drawnByProc.containsKey(proc)) return _drawnByProc[proc];
    Set<String>? read() {
      final bytes =
          decodeBounded(proc, _maxPerPage, resolve: _doc.cos.resolve).bytes;
      if (bytes == null) return null;
      final drawn = <String>{};
      final cursor = ContentStreamParser.cursor(bytes);
      while (true) {
        final operation = cursor.nextOperation();
        if (operation == null) return drawn;
        switch (operation.operator) {
          case 'Tj' || 'TJ' || "'" || '"' || 'gs':
            return null;
          case 'scn' || 'SCN':
            if (operation.operands.any((o) => o is CosName)) return null;
          case 'Do':
            for (final o in operation.operands) {
              if (o is CosName) drawn.add(o.value);
            }
            if (drawn.length > _maxDrawnNames) return null;
        }
      }
    }

    try {
      return _drawnByProc[proc] = read();
    } catch (_) {
      return _drawnByProc[proc] = null;
    }
  }

  /// Vrai si aucun glyphe de la police Type3 [font] ne peut afficher de texte
  /// ni dessiner autre chose qu'une image, ses noms cherchés dans [resources].
  bool _drawsOnlyShapes(CosDictionary font, CosDictionary resources) {
    final cos = _doc.cos;
    final procs = cos.resolve(font['CharProcs']);
    if (procs is! CosDictionary) return true;
    final drawn = _drawnByFont.putIfAbsent(procs, () {
      final all = <String>{};
      for (final entry in procs.entries.values) {
        final proc = cos.resolve(entry);
        if (proc is! CosStream) continue;
        final names = _drawnByGlyph(proc);
        if (names == null) return null;
        all.addAll(names);
        if (all.length > _maxDrawnNames) return null;
      }
      return all;
    });
    if (drawn == null) return false;
    final xObjects = cos.resolve(resources['XObject']);
    if (xObjects is! CosDictionary) return true;
    return drawn.every((name) {
      final object = cos.resolve(xObjects[name]);
      if (object is! CosStream) return true;
      final subtype = object.dictionary['Subtype'];
      return subtype is CosName && subtype.value == 'Image';
    });
  }

  /// La page **dessine** une image : un opérateur `Do` dont le nom désigne
  /// un XObject de sous-type `Image`, ou une image en ligne. Un XObject
  /// simplement déclaré dans les ressources, mais jamais dessiné, ne compte
  /// pas (sinon tout PDF produit par un outil qui déclare ses ressources en
  /// bloc serait signalé à tort).
  bool _drawsImage(PdfPage page, Uint8List content) {
    final cos = _doc.cos;
    final xObjects = cos.resolve(page.resources['XObject']);
    if (xObjects is CosDictionary) {
      final source = String.fromCharCodes(content);
      for (final m in _doOperator.allMatches(source)) {
        final entry = xObjects[m.group(1)!];
        if (entry == null) continue;
        final object = cos.resolve(entry);
        if (object is CosStream) {
          final subtype = object.dictionary['Subtype'];
          if (subtype is CosName && subtype.value == 'Image') return true;
        }
      }
    }
    return _hasInlineImage(content);
  }

  /// Lève [PdfDecodedTooLarge] si les flux que la bibliothèque va décoder
  /// pour [page] (contenu, XObjects de formulaire **dessinés**, motifs de
  /// pavage cités, procédures de glyphe des polices Type3, tables
  /// `/ToUnicode`, programmes de police et `/CIDToGIDMap` des polices
  /// citées) dépassent le plafond de la page, ou portent le document
  /// au-delà du plafond total. Lève [PdfNestingTooDeep] au-delà de huit
  /// niveaux d'imbrication (P2-466).
  ///
  /// Mesure, pas extraction : chaque flux est décodé ici sous plafond, gardé
  /// le temps de la mesure de la page (pour y relever les formulaires
  /// dessinés : au plus le plafond de la page), puis relâché ; la
  /// bibliothèque le décode ensuite elle-même.
  ///
  /// - Un flux cité plusieurs fois dans `/Contents` est compté à chaque
  ///   citation pour la page : `contentBytes()` le concatène autant de fois
  ///   (P2-455, cas H08). Pour le document, il est compté une fois
  ///   (`pdf_cos` garde le flux décodé en cache).
  /// - Les tables `/ToUnicode` des polices citées par la page et par ses
  ///   formulaires sont mesurées de même (P2-459), ainsi que leurs
  ///   programmes de police et la `/CIDToGIDMap` de leurs polices
  ///   descendantes (P2-465), mais décodés une seule fois pour le document :
  ///   un flux déjà mesuré compte sa taille connue pour la page sans être
  ///   redécodé (sonde sur #808, cas H22).
  /// - Seuls les formulaires dont le nom apparaît dans le contenu qui les
  ///   cite sont comptés (P2-455, cas L10 : 40 formulaires déclarés dans des
  ///   ressources partagées étaient comptés pour chaque page qui n'en dessine
  ///   qu'un). Le relevé est large (tout jeton `/Nom`, pas seulement ceux
  ///   suivis de `Do`) : un nom pris à tort fait compter un flux de trop,
  ///   jamais de moins. Si un contenu n'a pas pu être décodé ici, tous les
  ///   formulaires déclarés sont comptés, comme avant P2-455.
  ///
  /// Avec [strict] (P2-484), mêmes mesures, mais [PdfNestingTooDeep] est levée
  /// dès qu'un texte pourrait être perdu ; en contrepartie, une police Type3
  /// dont les glyphes ne sont que des tracés ne compte pas pour un niveau :
  ///
  /// - police Type3 dont un glyphe affiche du texte ou dessine un formulaire :
  ///   refus (sans `/Resources`, la bibliothèque l'exécute avec des ressources
  ///   vides, et ce qu'il cite est perdu) ;
  /// - motif de pavage, masque souple, calque, police composite sans
  ///   `/ToUnicode` : refus, leur texte n'est pas toujours lu ;
  /// - niveau d'un formulaire : celui du plus long chemin, et non du premier
  ///   rencontré, pour ne pas dépendre de l'ordre des noms.
  void _checkDecodedSize(PdfPage page, {bool strict = false}) {
    final cos = _doc.cos;
    final sizes = Map<CosStream, int>.identity();
    // Formulaires déjà parcourus, par dictionnaire de ressources de résolution
    // (un formulaire sans `/Resources` hérite de celles de son appelant).
    // La valeur est le niveau du plus long chemin vu : sous la lecture stricte,
    // un formulaire atteint plus bas qu'avant est parcouru de nouveau (huit
    // fois au plus).
    final walked = Map<CosStream, Map<CosDictionary, int>>.identity();
    final formBytes = Map<CosStream, Uint8List?>.identity();
    var pageBytes = 0;
    var newForDocument = 0;

    Uint8List? measure(CosStream stream) {
      final firstTime = !_countedForDocument.contains(stream);
      final budget = _maxPerPage - pageBytes;
      final totalBudget =
          firstTime ? _maxTotal - _decodedTotal - newForDocument : budget;
      final measured = decodeBounded(
        stream,
        budget < totalBudget ? budget : totalBudget,
        resolve: cos.resolve,
      );
      sizes[stream] = measured.size;
      pageBytes += measured.size;
      if (firstTime) {
        _countedForDocument.add(stream);
        newForDocument += measured.size;
      }
      return measured.bytes;
    }

    // Taille d'un flux de police (table `/ToUnicode`, programme de police,
    // `/CIDToGIDMap`) comptée pour la page : mesurée sous plafond la première
    // fois, puis reprise du cache du document ([_fontStreamSizes]).
    void fontStream(CosObject? entry) {
      final stream = cos.resolve(entry);
      if (stream is! CosStream || sizes.containsKey(stream)) return;
      final known = _fontStreamSizes[stream];
      if (known != null) {
        // Déjà mesuré sur une page précédente, filtres et paramètres
        // acceptés : compté pour cette page sans être redécodé.
        sizes[stream] = known;
        pageBytes += known;
        if (pageBytes > _maxPerPage) throw const PdfDecodedTooLarge();
        return;
      }
      measure(stream);
      final size = sizes[stream]!;
      final cost = size + _fontStreamEntryCost;
      if (_fontStreamCachedBytes + cost <= _maxTotal) {
        _fontStreamSizes[stream] = size;
        _fontStreamCachedBytes += cost;
      }
    }

    // Programmes de police d'un descripteur : `/FontFile` (Type1),
    // `/FontFile2` (TrueType), `/FontFile3` (CFF, OpenType).
    void descriptor(CosObject? entry) {
      final d = cos.resolve(entry);
      if (d is! CosDictionary) return;
      for (final key in const ['FontFile', 'FontFile2', 'FontFile3']) {
        fontStream(d[key]);
      }
    }

    // Niveau d'imbrication au plus (P2-466) : la page est au niveau 0, un
    // formulaire, un motif de pavage ou les procédures de glyphe d'une police
    // Type3 qu'elle cite au niveau 1, et ainsi de suite. Au-delà, refus avec
    // motif (décision du mainteneur du 9 décembre 2026) : la mesure
    // s'arrêtait là en silence, et la bibliothèque, qui ne lit pas le texte
    // plus profond, l'aurait perdu en silence (sonde sur #808, H05b et H07).
    const maxDepth = 8;

    // Polices Type3 déjà parcourues pour la page : une police citée par ses
    // propres ressources ne fait pas boucler la marche.
    final type3Walked = Set<CosDictionary>.identity();

    late final void Function(List<Uint8List>?, CosDictionary, int) walk;

    // Ressources qui citent quelque chose à parcourir plus profond.
    bool hasNested(CosDictionary resources) =>
        cos.resolve(resources['Font']) is CosDictionary ||
        cos.resolve(resources['XObject']) is CosDictionary ||
        cos.resolve(resources['Pattern']) is CosDictionary;

    // Procédures de glyphe d'une police Type3 (`/CharProcs`), que la
    // bibliothèque exécute comme du contenu, et polices, formulaires et motifs
    // de ses ressources (sonde sur #808, H11 : une police en P1 citée par une
    // procédure de glyphe faisait boucler la lecture). Les procédures sont
    // des flux de police : mesurées une fois pour le document. Toutes sont
    // mesurées (le relevé des glyphes dessinés n'est pas fait ici) ; leurs
    // ressources sont parcourues en entier (contenu inconnu : prudence, un
    // flux de trop, jamais de moins). Sans `/Resources` propres, la police
    // emprunte celles de son appelant.
    void type3(CosDictionary font, CosDictionary resources, int depth) {
      final isNew = type3Walked.add(font);
      if (!isNew && !strict) return;
      if (strict) _countStrictVisit();
      final procs = cos.resolve(font['CharProcs']);
      if (isNew && procs is CosDictionary) {
        for (final proc in procs.entries.values) {
          fontStream(proc);
        }
      }
      final own = cos.resolve(font['Resources']);
      final inner = own is CosDictionary ? own : resources;
      if (strict) {
        if (!_drawsOnlyShapes(font, inner)) throw const PdfNestingTooDeep();
        return;
      }
      if (!hasNested(inner)) return;
      if (depth >= maxDepth) throw const PdfNestingTooDeep();
      walk(null, inner, depth + 1);
    }

    // Flux des polices citées par [content] dans [resources], que la
    // bibliothèque décode en chargeant la police, hors de toute mesure
    // jusque-là. Un prédicteur TIFF à ligne vide y tournait sans fin, et le
    // minuteur, vérifié entre deux pages, n'y pouvait rien : P2-459 pour les
    // tables `/ToUnicode` (cas P1 de la sonde sur #803), P2-465 pour les
    // programmes de police et la `/CIDToGIDMap` des polices descendantes
    // (cas H12 à H15 de la sonde sur #808). Ils passent par la même mesure
    // que les flux de contenu : mêmes filtres, mêmes paramètres acceptés,
    // même plafond. Chaque flux est compté une fois par page, et décodé une
    // fois pour tout le document.
    void fontStreams(
        List<Uint8List>? content, CosDictionary resources, int depth) {
      final fonts = cos.resolve(resources['Font']);
      if (fonts is! CosDictionary) return;
      final keys = fonts.entries.keys;
      final used = content == null ? keys : namesUsedIn(content, keys);
      for (final name in used) {
        final font = cos.resolve(fonts[name]);
        if (font is! CosDictionary) continue;
        fontStream(font['ToUnicode']);
        if (strict &&
            font.entries.containsKey('DescendantFonts') &&
            cos.resolve(font['ToUnicode']) is! CosStream) {
          throw const PdfNestingTooDeep();
        }
        descriptor(font['FontDescriptor']);
        // Police composite (Type0) : la police descendante porte son propre
        // descripteur et, pour une CIDFontType2, la `/CIDToGIDMap`.
        final descendants = cos.resolve(font['DescendantFonts']);
        final list = descendants is CosArray
            ? descendants.items
            : descendants is CosDictionary
                ? [descendants]
                : const <CosObject>[];
        for (final item in list) {
          final descendant = cos.resolve(item);
          if (descendant is! CosDictionary) continue;
          descriptor(descendant['FontDescriptor']);
          fontStream(descendant['CIDToGIDMap']);
        }
        final subtype = font['Subtype'];
        if (subtype is CosName && subtype.value == 'Type3') {
          type3(font, resources, depth);
        }
      }
    }

    // Formulaire ou motif de pavage [object], cité depuis [resources] au
    // niveau [depth] : mesuré, puis parcouru au niveau suivant.
    void nested(CosStream object, CosDictionary resources, int depth) {
      final own = cos.resolve(object.dictionary['Resources']);
      final inner = own is CosDictionary ? own : resources;
      if (strict) _countStrictVisit();
      final seenWith = walked.putIfAbsent(object, Map.identity);
      final known = seenWith[inner];
      if (known != null && (!strict || known >= depth)) return;
      seenWith[inner] = depth;
      if (strict && object.dictionary.containsKey('OC')) {
        throw const PdfNestingTooDeep();
      }
      if (depth >= maxDepth) throw const PdfNestingTooDeep();
      // Mesuré une fois par page (la bibliothèque garde le contenu analysé
      // d'un formulaire dessiné plusieurs fois) ; ses octets sont gardés le
      // temps de la mesure de la page, pour un formulaire sans `/Resources`
      // atteint depuis d'autres ressources.
      final Uint8List? bytes = sizes.containsKey(object)
          ? formBytes[object]
          : (formBytes[object] = measure(object));
      // Illisible ici : tout ce qu'il pourrait citer est compté (prudence).
      walk(bytes == null ? null : [bytes], inner, depth + 1);
    }

    walk = (List<Uint8List>? content, CosDictionary resources, int depth) {
      fontStreams(content, resources, depth);
      final xObjects = cos.resolve(resources['XObject']);
      if (xObjects is CosDictionary) {
        final keys = xObjects.entries.keys;
        final drawn = content == null ? keys : namesUsedIn(content, keys);
        for (final name in drawn) {
          final object = cos.resolve(xObjects[name]);
          if (object is! CosStream) continue;
          final subtype = object.dictionary['Subtype'];
          if (subtype is! CosName || subtype.value != 'Form') continue;
          nested(object, resources, depth);
        }
      }
      // Motifs de pavage (`/PatternType 1`) : un flux de contenu, avec ses
      // ressources, que la bibliothèque exécute pour remplir une forme
      // (sonde sur #808, H09 : une police en P1 citée par un motif faisait
      // boucler la lecture). Un motif de dégradé n'est pas un flux.
      final patterns = cos.resolve(resources['Pattern']);
      if (patterns is CosDictionary) {
        final keys = patterns.entries.keys;
        final used = content == null ? keys : namesUsedIn(content, keys);
        for (final name in used) {
          final object = cos.resolve(patterns[name]);
          if (object is! CosStream) continue;
          if (strict) throw const PdfNestingTooDeep();
          nested(object, resources, depth);
        }
      }
      if (strict) {
        // Masque souple ou police posés par un état graphique, calque.
        void refuse(String category, bool Function(CosDictionary) test) {
          final entries = cos.resolve(resources[category]);
          if (entries is! CosDictionary) return;
          final keys = entries.entries.keys;
          for (final name
              in content == null ? keys : namesUsedIn(content, keys)) {
            final object = cos.resolve(entries[name]);
            if (object is CosDictionary && test(object)) {
              throw const PdfNestingTooDeep();
            }
          }
        }

        refuse(
            'ExtGState',
            (d) =>
                cos.resolve(d['SMask']) is CosDictionary ||
                d.containsKey('Font'));
        refuse('Properties', (d) {
          final type = cos.resolve(d['Type']);
          return type is CosName && type.value.startsWith('OC') ||
              d.containsKey('OCGs');
        });
      }
    };

    final parts = <Uint8List>[];
    var opaque = false;
    void part(CosStream stream) {
      final known = sizes[stream];
      if (known != null) {
        // Nouvelle citation du même flux : concaténé une fois de plus, avec
        // son séparateur.
        pageBytes += known + 1;
        if (pageBytes > _maxPerPage) throw const PdfDecodedTooLarge();
        return;
      }
      final bytes = measure(stream);
      if (bytes == null) {
        opaque = true;
      } else {
        parts.add(bytes);
      }
    }

    final contents = cos.resolve(page.dict['Contents']);
    if (contents is CosStream) part(contents);
    if (contents is CosArray) {
      for (final item in contents.items) {
        final stream = cos.resolve(item);
        if (stream is CosStream) part(stream);
      }
    }
    final resources = cos.resolve(page.resources);
    if (resources is CosDictionary) {
      try {
        walk(opaque ? null : parts, resources, 0);
      } on PdfNestingTooDeep {
        // Page rejugée ([_checkPage]) : ses flux restent comptés.
        _decodedTotal += newForDocument;
        rethrow;
      }
    }
    _decodedTotal += newForDocument;
  }

  /// Opérateur `BI` (image en ligne) isolé par des blancs.
  static bool _hasInlineImage(Uint8List c) {
    bool blank(int b) =>
        b == 0x20 || b == 0x0A || b == 0x0D || b == 0x09 || b == 0x0C;
    for (var i = 0; i + 1 < c.length; i++) {
      if (c[i] == 0x42 &&
          c[i + 1] == 0x49 &&
          (i == 0 || blank(c[i - 1])) &&
          (i + 2 >= c.length || blank(c[i + 2]))) {
        return true;
      }
    }
    return false;
  }
}

/// Taille décodée de [stream] sous le plafond [maxBytes] : voir
/// [decodeBounded].
int decodedSizeBounded(CosStream stream, int maxBytes,
        {CosObject Function(CosObject?)? resolve}) =>
    decodeBounded(stream, maxBytes, resolve: resolve).size;

/// Décode [stream] en appliquant sa chaîne de filtres sous le plafond
/// [maxBytes] : lève [PdfDecodedTooLarge] au dépassement, pendant le
/// décodage et non après (P2-430).
///
/// Renvoie la taille décodée et, quand la chaîne a été suivie jusqu'au bout
/// comme la suivra la bibliothèque, les octets décodés (sinon `null`) :
///
/// - `FlateDecode` : décompression bornée ([inflateZlibBounded]) ;
/// - `ASCIIHexDecode`, `ASCII85Decode` : la sortie est plus courte que
///   l'entrée, décodée par `pdf_cos` ;
/// - `LZWDecode` : taille exacte calculée d'abord sans rien produire
///   ([lzwDecodedLength], linéaire en entrée), décodage par `pdf_cos`
///   ensuite si elle tient sous le plafond (P2-455, cas L16 : l'ancien
///   critère du pire gonflement, 4 096 × la taille brute, refusait toute
///   page LZW de plus de 8 Kio bruts) ;
/// - `RunLengthDecode` : décodé par `pdf_cos` si le pire gonflement (64
///   fois) tient sous le plafond, refus sinon ;
/// - `CCITTFaxDecode` : **refus**. `pdf_cos` le décode, remplit jusqu'à
///   `/Rows` et, sans `/Rows`, produit une ligne par bit d'entrée (P2-455,
///   cas H21 à H23 : 672 octets décodés en 1,5 Go). Ce filtre d'image en
///   noir et blanc n'a pas de sens dans un flux de contenu ou de
///   formulaire : refus explicite plutôt qu'estimation ;
/// - tout autre filtre (images, chiffrement) : la bibliothèque ne le décode
///   pas et traite le flux comme vide ; la mesure s'arrête là.
///
/// Chaque filtre est appliqué avec **les mêmes paramètres** que ceux que
/// lira la bibliothèque (sonde sur #803, cas H25) : `/EarlyChange` pour
/// LZW, et le prédicteur (`/Predictor`, `/Colors`, `/BitsPerComponent`,
/// `/Columns`) après Flate et LZW, par la fonction même de `pdf_cos`
/// ([applyPredictor]). Les octets mesurés sont donc ceux que la bibliothèque
/// passera au filtre suivant, prédicteur compris. Avant, un prédicteur
/// faisait décoder LZW sans paramètres (`/EarlyChange 1`) : un flux construit
/// pour se lire en 32 Kio avec `/EarlyChange 0` et en bombe de 2 Go avec
/// `/EarlyChange 1` était estimé sur la première lecture et décodé sur la
/// seconde, sans borne. Un prédicteur porté par un filtre antérieur faisait
/// aussi mesurer LZW sur des octets qui n'étaient pas ceux de la
/// bibliothèque. Les paramètres de prédicteur que la mesure ne sait pas
/// borner sont refusés, sous un motif dédié : voir [checkPredictorParams].
///
/// Un flux illisible compte pour ce qui a été décodé : la bibliothèque le
/// traitera comme vide.
({int size, Uint8List? bytes}) decodeBounded(CosStream stream, int maxBytes,
    {CosObject Function(CosObject?)? resolve}) {
  CosObject? deref(CosObject? o) => resolve == null ? o : resolve(o);
  if (maxBytes < 0) throw const PdfDecodedTooLarge();
  final filter = deref(stream.dictionary['Filter']);
  final names = <String>[
    if (filter is CosName) filter.value,
    if (filter is CosArray)
      for (final f in filter.items)
        if (deref(f) case final CosName n) n.value,
  ];
  final paramsObject =
      deref(stream.dictionary['DecodeParms'] ?? stream.dictionary['DP']);
  final params = <CosDictionary?>[
    if (paramsObject is CosDictionary) paramsObject,
    if (paramsObject is CosArray)
      for (final p in paramsObject.items)
        if (deref(p) case final CosDictionary d) d else null,
  ];
  var data = stream.rawBytes;
  if (data.length > maxBytes && names.isEmpty) {
    throw const PdfDecodedTooLarge();
  }
  for (var i = 0; i < names.length; i++) {
    final param = i < params.length ? params[i] : null;
    try {
      switch (names[i]) {
        case 'FlateDecode' || 'Fl':
          checkPredictorParams(param, maxBytes);
          data = inflateZlibBounded(data, maxBytes);
          data = applyPredictor(data, param);
        case 'ASCIIHexDecode' || 'AHx':
          data = const AsciiHexFilter().decode(data, null);
        case 'ASCII85Decode' || 'A85':
          data = const Ascii85Filter().decode(data, null);
        case 'LZWDecode' || 'LZW':
          checkPredictorParams(param, maxBytes);
          // `/EarlyChange` lu comme `LzwFilter` le lit (entier 0, sinon 1),
          // pour l'estimation comme pour le décodage.
          final early = param?['EarlyChange'];
          final earlyChange = early is CosInteger && early.value == 0 ? 0 : 1;
          final size = lzwDecodedLength(data, earlyChange: earlyChange);
          if (size > maxBytes) throw const PdfDecodedTooLarge();
          // Décodage avec le seul `/EarlyChange` de l'estimation (le
          // prédicteur est appliqué ensuite, une fois ses paramètres
          // vérifiés) : il produit exactement [size] octets.
          data = const LzwFilter().decode(
              data, CosDictionary({'EarlyChange': CosInteger(earlyChange)}));
          if (data.length != size) throw const PdfDecodedTooLarge();
          data = applyPredictor(data, param);
        case 'RunLengthDecode' || 'RL':
          if (data.length * 64 > maxBytes) throw const PdfDecodedTooLarge();
          data = const RunLengthFilter().decode(data, null);
        case 'CCITTFaxDecode' || 'CCF':
          throw const PdfDecodedTooLarge();
        default:
          return (size: data.length, bytes: null);
      }
    } on ZipBombDetected {
      throw const PdfDecodedTooLarge();
    } on PdfDecodedTooLarge {
      rethrow;
    } on PdfUnsupportedFilterParams {
      rethrow;
    } catch (_) {
      // flux abîmé : la bibliothèque le lira vide
      return (size: data.length, bytes: null);
    }
    if (data.length > maxBytes) throw const PdfDecodedTooLarge();
  }
  return (size: data.length, bytes: data);
}

/// Bornes des paramètres de prédicteur que la mesure accepte : ceux de la
/// norme (ISO 32000-1, § 7.4.4.4). `/Colors` va jusqu'à 32 (nombre maximal
/// de composantes d'un espace `DeviceN`).
const int _maxPredictorColors = 32;

/// Vérifie que le prédicteur de [params] (s'il y en a un) est de ceux que
/// [applyPredictor] traite en temps et en mémoire bornés par la taille de
/// ses données, avant tout décodage.
///
/// Les valeurs sont lues comme les lit `pdf_cos` : une valeur qui n'est pas
/// un entier direct (référence, réel) prend la valeur par défaut. Refusés
/// par [PdfUnsupportedFilterParams] (paramètre non pris en charge) :
///
/// - `/Predictor` autre que 1 (ou moins : aucun prédicteur), 2 et 10 à 15 :
///   `pdf_cos` traiterait 3 à 9 et 16 et plus comme un prédicteur PNG ;
/// - `/Colors` hors de 1 à 32, `/BitsPerComponent` hors de 1, 2, 4, 8, 16
///   (8 ou 16 seulement pour le prédicteur TIFF 2, que `pdf_cos` ne traite
///   pas autrement), `/Columns` inférieur à 1 : avec une ligne de 0 octet ou
///   moins, le prédicteur TIFF de `pdf_cos` boucle sans fin et le
///   prédicteur PNG échoue.
///
/// Refusée par [PdfDecodedTooLarge] (plafond) : une ligne de plus de
/// [maxBytes] octets, le prédicteur PNG allouant une ligne entière avant de
/// lire la moindre donnée. Ce cas reste un plafond : le paramètre est pris
/// en charge, c'est la taille qui ne l'est pas, et [maxBytes] est le budget
/// restant de la page (la même ligne passe sur une page moins chargée).
///
/// Le motif des premiers cas est dédié (P2-460) : jusque-là, ils étaient
/// refusés comme un flux qui dépasse le plafond, ce qui induisait en erreur
/// sur la cause (sonde sur #803).
void checkPredictorParams(CosDictionary? params, int maxBytes) {
  int read(String key, int fallback) {
    final v = params?[key];
    return v is CosInteger ? v.value : fallback;
  }

  final predictor = read('Predictor', 1);
  if (predictor <= 1) return;
  if (predictor != 2 && (predictor < 10 || predictor > 15)) {
    throw const PdfUnsupportedFilterParams();
  }
  final colors = read('Colors', 1);
  final bitsPerComponent = read('BitsPerComponent', 8);
  final columns = read('Columns', 1);
  final bitsOk = predictor == 2
      ? bitsPerComponent == 8 || bitsPerComponent == 16
      : const [1, 2, 4, 8, 16].contains(bitsPerComponent);
  if (colors < 1 || colors > _maxPredictorColors || !bitsOk || columns < 1) {
    throw const PdfUnsupportedFilterParams();
  }
  // colors × bitsPerComponent ≤ 512 : le produit par columns ne déborde pas
  // tant que columns reste sous 2^50.
  if (columns > (maxBytes + 1) * 8) throw const PdfDecodedTooLarge();
  final bytesPerRow = (colors * bitsPerComponent * columns + 7) ~/ 8;
  if (bytesPerRow > maxBytes) throw const PdfDecodedTooLarge();
}

/// Nombre d'octets que produit le décodage LZW de [data] par `pdf_cos`
/// (`LzwFilter`, 16.2.0 : codes de 9 à 12 bits, MSB d'abord, table remise
/// à zéro par le code 256, fin au code 257), sans prédicteur.
///
/// Seules les longueurs des entrées de la table sont tenues : temps linéaire
/// en la taille de [data], mémoire bornée (4 096 entiers), quelle que soit
/// la taille décodée. Lève [FormatException] là où `pdf_cos` échouerait
/// (code cité avant d'être défini) : la bibliothèque lirait le flux vide.
int lzwDecodedLength(Uint8List data, {int earlyChange = 1}) {
  const clearCode = 256, eodCode = 257, firstFree = 258, maxCode = 4095;
  final lengths = <int>[];
  var codeWidth = 9;
  var previous = 0; // longueur de la séquence précédente, 0 si aucune
  var buffer = 0;
  var bitsInBuffer = 0;
  var position = 0;
  var total = 0;
  while (true) {
    while (bitsInBuffer < codeWidth && position < data.length) {
      buffer = ((buffer << 8) | data[position++]) & 0xFFFFFF;
      bitsInBuffer += 8;
    }
    if (bitsInBuffer < codeWidth) break;
    bitsInBuffer -= codeWidth;
    final code = (buffer >> bitsInBuffer) & ((1 << codeWidth) - 1);
    if (code == eodCode) break;
    if (code == clearCode) {
      lengths.clear();
      codeWidth = 9;
      previous = 0;
      continue;
    }
    final int length;
    if (code - firstFree == lengths.length && previous > 0) {
      length = previous + 1;
    } else if (code < 256) {
      length = 1;
    } else if (code - firstFree < lengths.length && code >= firstFree) {
      length = lengths[code - firstFree];
    } else {
      throw const FormatException('LZW');
    }
    total += length;
    if (previous > 0 && firstFree + lengths.length <= maxCode) {
      lengths.add(previous + 1);
    }
    previous = length;
    final next = firstFree + lengths.length;
    if (codeWidth < 12 && next + earlyChange > (1 << codeWidth)) {
      codeWidth++;
    }
  }
  return total;
}

/// Caractères qui terminent un nom PDF : blancs et délimiteurs du lexique
/// de `pdf_cos` (`CosLexer.isWhitespace`, `isDelimiter`).
final RegExp _nameToken = RegExp(r'/([^\x00\t\n\x0C\r ()<>\[\]{}/%]*)');
final RegExp _nameEscape = RegExp(r'#([0-9A-Fa-f]{2})');

/// Parmi [keys], les noms qui apparaissent comme jeton `/Nom` dans l'un des
/// flux [content], décodés comme le fait `pdf_cos` (`#xx`, octets en
/// Latin-1). Relevé large : un nom cité ailleurs qu'avant `Do` (police,
/// chaîne de texte) est pris aussi.
Set<String> namesUsedIn(List<Uint8List> content, Iterable<String> keys) {
  final wanted = keys.toSet();
  final found = <String>{};
  for (final part in content) {
    for (final m in _nameToken.allMatches(latin1.decode(part))) {
      var name = m.group(1)!;
      if (name.contains('#')) {
        name = name.replaceAllMapped(_nameEscape,
            (e) => String.fromCharCode(int.parse(e.group(1)!, radix: 16)));
      }
      if (wanted.contains(name)) found.add(name);
    }
  }
  return found;
}
