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

  /// Noms cités par une procédure de glyphe déjà mesurée, pour les flux de
  /// [_fontStreamSizes] (`null` : inconnus, voir [_namesIn]).
  final Map<CosStream, Set<String>?> _procNames = Map.identity();

  /// Noms encore admis dans [_procNames], pour tout le document : borne la
  /// mémoire du relevé. Au-delà, une procédure nouvelle est « inconnue ».
  ///
  /// La borne était de 256 noms **par procédure** : six polices Type3 aux
  /// glyphes de 300 noms passaient pour citer tout ce que déclare la page, et
  /// un PDF plat était refusé pour imbrication (P2-484, reprise 1).
  int _procNamesLeft = _maxGlyphNames;

  /// Noms cités par l'ensemble des procédures de glyphe d'un `/CharProcs`,
  /// gardés pour tout le document (voir [_GlyphNames]). Borné en nombre de
  /// noms par [_maxGlyphNames] : au-delà, la réunion n'est pas construite, et
  /// chaque procédure est interrogée à son tour. Le résultat est le même, seul
  /// le temps en dépend.
  final Map<CosDictionary, _GlyphNames> _glyphNames = Map.identity();
  int _glyphNamesCount = 0;
  static const int _maxGlyphNames = 1 << 20;

  /// Coût fixe compté par entrée du cache : de l'ordre de ce qu'occupe une
  /// entrée d'une table de hachage (clé, valeur, chaînage).
  static const int _fontStreamEntryCost = 64;

  @override
  bool get isEncrypted => _doc.cos.isEncrypted;

  @override
  int get pageCount => _doc.pageCount;

  @override
  PdfExtras extras(bool Function() expired) {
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
    _checkDecodedSize(page);
    final content = page.contentBytes();
    return PdfPageInfo(
      text: PdfTextExtractor.extract(_doc, index).text,
      hasContent: content.any((b) => b > 0x20),
      hasImage: _drawsImage(page, content),
      hasInvisibleText: _invisibleText.hasMatch(String.fromCharCodes(content)),
      hasTextOperators: _showText.hasMatch(String.fromCharCodes(content)),
    );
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
  void _checkDecodedSize(PdfPage page) {
    final cos = _doc.cos;
    final sizes = Map<CosStream, int>.identity();
    // Contenus déjà parcourus (formulaires, motifs, polices Type3), par
    // dictionnaire de ressources de résolution (sans `/Resources`, un contenu
    // emprunte celles de son appelant). Chacun est parcouru une fois ; les
    // citations, elles, sont toutes retenues, pour [_checkNesting].
    final walked = Map<CosObject, Map<CosDictionary, _Nested>>.identity();
    final root = _Nested(isType3: false);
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
    Uint8List? fontStream(CosObject? entry) {
      final stream = cos.resolve(entry);
      if (stream is! CosStream || sizes.containsKey(stream)) return null;
      final known = _fontStreamSizes[stream];
      if (known != null) {
        // Déjà mesuré sur une page précédente, filtres et paramètres
        // acceptés : compté pour cette page sans être redécodé.
        sizes[stream] = known;
        pageBytes += known;
        if (pageBytes > _maxPerPage) throw const PdfDecodedTooLarge();
        return null;
      }
      final bytes = measure(stream);
      final size = sizes[stream]!;
      final cost = size + _fontStreamEntryCost;
      if (_fontStreamCachedBytes + cost <= _maxTotal) {
        _fontStreamSizes[stream] = size;
        _fontStreamCachedBytes += cost;
      }
      return bytes;
    }

    // Noms cités par la procédure de glyphe [entry], mesurée comme un flux
    // de police ; `null` s'ils sont inconnus (tout est alors compté).
    final procNames = Map<CosStream, Set<String>?>.identity();
    Set<String>? namesOfProc(CosObject? entry) {
      final stream = cos.resolve(entry);
      if (stream is! CosStream) return const {};
      final bytes = fontStream(stream);
      if (procNames.containsKey(stream)) return procNames[stream];
      if (bytes == null) return procNames[stream] = _procNames[stream];
      final names = _namesIn(bytes, _procNamesLeft);
      if (_fontStreamSizes.containsKey(stream)) {
        _procNames[stream] = names;
        _procNamesLeft -= names?.length ?? 0;
      }
      return procNames[stream] = names;
    }

    // Noms cités par les procédures de [procs] (un `/CharProcs`). Les
    // procédures sont mesurées une fois par page, relevées une fois pour le
    // document (sonde sur #845 : réunir les noms à chaque glyphe, pour chaque
    // couple de police et de ressources et à chaque page, prenait 51 s pour
    // un PDF de 276 Ko).
    final pageGlyphNames = Map<CosDictionary, _GlyphNames>.identity();
    _GlyphNames glyphNames(CosDictionary procs) =>
        pageGlyphNames.putIfAbsent(procs, () {
          final known = _glyphNames[procs];
          if (known != null) {
            for (final proc in procs.entries.values) {
              fontStream(proc);
            }
            return known;
          }
          final names = _GlyphNames(
              [for (final proc in procs.entries.values) namesOfProc(proc)]);
          if (_glyphNamesCount + names.weight <= _maxGlyphNames) {
            _glyphNamesCount += names.weight;
            names.mergeable = true;
            _glyphNames[procs] = names;
          }
          return names;
        });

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

    // Le niveau [depth] est celui du premier chemin qui mène au contenu : il
    // borne la récursion. Un contenu déjà parcouru ne l'est pas de nouveau ;
    // un autre chemin, plus long, peut pourtant y mener, selon l'ordre des
    // noms. C'est [_checkNesting], une fois la page parcourue, qui mesure le
    // plus long (sonde sur #845).
    late final void Function(_Cites?, CosDictionary, int, _Nested) walk;

    // Contenu [object] cité par [from] avec les ressources [inner] : déjà
    // parcouru, ou à parcourir ([isNew]). La citation est retenue.
    ({_Nested node, bool isNew}) visit(
        CosObject object, CosDictionary inner, _Nested from,
        {required bool isType3}) {
      final nodes = walked.putIfAbsent(object, Map.identity);
      final known = nodes[inner];
      final node = known ?? (nodes[inner] = _Nested(isType3: isType3));
      from.cites.add(node);
      return (node: node, isNew: known == null);
    }

    // Vrai si [cites] désigne dans [resources] un formulaire, un motif de
    // pavage ou une police Type3 : du contenu, exécuté un niveau plus bas.
    // Avec [anyFont], une police ordinaire compte aussi.
    bool hasNested(CosDictionary resources, _Cites? cites,
        {required bool anyFont}) {
      bool some(String category, bool Function(CosObject?) test) {
        final entries = cos.resolve(resources[category]);
        if (entries is! CosDictionary) return false;
        final keys = entries.entries.keys;
        return (cites == null ? keys : cites(keys))
            .any((k) => test(cos.resolve(entries[k])));
      }

      bool subtype(CosObject? o, String name) =>
          o is CosDictionary &&
          switch (o['Subtype']) {
            CosName(:final value) => value == name,
            _ => false
          };
      return some('XObject',
              (o) => o is CosStream && subtype(o.dictionary, 'Form')) ||
          some('Pattern', (o) => o is CosStream) ||
          some('Font', (o) => anyFont || subtype(o, 'Type3'));
    }

    // Procédures de glyphe d'une police Type3 (`/CharProcs`), que la
    // bibliothèque exécute comme du contenu, et polices, formulaires et
    // motifs qu'elles citent (sonde sur #808, H11 : une police en P1 citée
    // par une procédure de glyphe faisait boucler la lecture). Les
    // procédures sont des flux de police : mesurées une fois pour le
    // document, toutes (le relevé des glyphes dessinés n'est pas fait ici).
    //
    // Niveau d'imbrication (P2-484, sonde sur #834) : seules comptent les
    // ressources que les procédures **citent**. Une police sans `/Resources`
    // emprunte celles de son appelant ; les prendre toutes pour dessinées
    // faisait de N polices sur une page plate N niveaux (les polices en
    // points des PDF de TeX ne citent rien). Sans `/Resources`, la police ne
    // compte donc pour un niveau que si un glyphe cite du contenu
    // (formulaire, motif, autre Type3), ou si elle est elle-même citée par un
    // glyphe, comme la dernière police d'une chaîne (sonde sur #845) : une
    // imbrication réelle, refusée au-delà de huit comme les autres.
    void type3(
        CosDictionary font, CosDictionary resources, int depth, _Nested from) {
      final own = cos.resolve(font['Resources']);
      final inner = own is CosDictionary ? own : resources;
      final (:node, :isNew) = visit(font, inner, from, isType3: true);
      if (!isNew) return;
      final procs = cos.resolve(font['CharProcs']);
      final cites = procs is CosDictionary
          ? glyphNames(procs).cites
          : (Iterable<String> keys) => const <String>[];
      node.nests = hasNested(inner, cites, anyFont: own is CosDictionary);
      if (node.countsUnder(from)) {
        if (depth >= maxDepth) throw const PdfNestingTooDeep();
        walk(cites, inner, depth + 1, node);
      } else {
        // Polices ordinaires empruntées : mesurées, sans niveau de plus.
        walk(cites, inner, depth, node);
      }
    }

    // Flux des polices citées par [cites] dans [resources], que la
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
        _Cites? cites, CosDictionary resources, int depth, _Nested from) {
      final fonts = cos.resolve(resources['Font']);
      if (fonts is! CosDictionary) return;
      final keys = fonts.entries.keys;
      final used = cites == null ? keys : cites(keys);
      for (final name in used) {
        final font = cos.resolve(fonts[name]);
        if (font is! CosDictionary) continue;
        fontStream(font['ToUnicode']);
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
          type3(font, resources, depth, from);
        }
      }
    }

    // Formulaire ou motif de pavage [object], cité depuis [resources] au
    // niveau [depth] : mesuré, puis parcouru au niveau suivant.
    void nested(
        CosStream object, CosDictionary resources, int depth, _Nested from) {
      final own = cos.resolve(object.dictionary['Resources']);
      final inner = own is CosDictionary ? own : resources;
      final (:node, :isNew) = visit(object, inner, from, isType3: false);
      if (!isNew) return;
      if (depth >= maxDepth) throw const PdfNestingTooDeep();
      // Mesuré une fois par page (la bibliothèque garde le contenu analysé
      // d'un formulaire dessiné plusieurs fois) ; ses octets sont gardés le
      // temps de la mesure de la page, pour un formulaire sans `/Resources`
      // atteint depuis d'autres ressources.
      final Uint8List? bytes = sizes.containsKey(object)
          ? formBytes[object]
          : (formBytes[object] = measure(object));
      // Illisible ici : tout ce qu'il pourrait citer est compté (prudence).
      walk(bytes == null ? null : (keys) => namesUsedIn([bytes], keys), inner,
          depth + 1, node);
    }

    walk = (_Cites? cites, CosDictionary resources, int depth, _Nested from) {
      fontStreams(cites, resources, depth, from);
      final xObjects = cos.resolve(resources['XObject']);
      if (xObjects is CosDictionary) {
        final keys = xObjects.entries.keys;
        final drawn = cites == null ? keys : cites(keys);
        for (final name in drawn) {
          final object = cos.resolve(xObjects[name]);
          if (object is! CosStream) continue;
          final subtype = object.dictionary['Subtype'];
          if (subtype is! CosName || subtype.value != 'Form') continue;
          nested(object, resources, depth, from);
        }
      }
      // Motifs de pavage (`/PatternType 1`) : un flux de contenu, avec ses
      // ressources, que la bibliothèque exécute pour remplir une forme
      // (sonde sur #808, H09 : une police en P1 citée par un motif faisait
      // boucler la lecture). Un motif de dégradé n'est pas un flux.
      final patterns = cos.resolve(resources['Pattern']);
      if (patterns is CosDictionary) {
        final keys = patterns.entries.keys;
        final used = cites == null ? keys : cites(keys);
        for (final name in used) {
          final object = cos.resolve(patterns[name]);
          if (object is CosStream) nested(object, resources, depth, from);
        }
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
      walk(opaque ? null : (keys) => namesUsedIn(parts, keys), resources, 0,
          root);
      _checkNesting(root, maxDepth);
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

/// Relevé des noms cités par un contenu parmi des clés de ressources.
typedef _Cites = Iterable<String> Function(Iterable<String> keys);

/// Jetons `/Nom` de [content], décodés comme dans [namesUsedIn] ; `null`
/// au-delà de [limit] noms distincts (tout est alors compté).
Set<String>? _namesIn(Uint8List content, int limit) {
  final names = <String>{};
  for (final m in _nameToken.allMatches(latin1.decode(content))) {
    names.add(_decodedName(m.group(1)!));
    if (names.length > limit) return null;
  }
  return names;
}

String _decodedName(String name) => name.contains('#')
    ? name.replaceAllMapped(_nameEscape,
        (e) => String.fromCharCode(int.parse(e.group(1)!, radix: 16)))
    : name;

/// Noms cités par les procédures de glyphe d'une police Type3.
final class _GlyphNames {
  /// [perProc] : noms de chaque procédure, `null` s'ils sont inconnus.
  _GlyphNames(List<Set<String>?> perProc)
      : _unknown = perProc.contains(null),
        _sets = [
          for (final names in perProc)
            if (names != null && names.isNotEmpty) names
        ];

  /// Une procédure au moins n'a pas pu être relevée : tout est compté.
  final bool _unknown;
  List<Set<String>> _sets;

  /// Noms à garder si les ensembles sont réunis ([merge]), répétitions
  /// comprises.
  int get weight =>
      _unknown ? 0 : _sets.fold(0, (total, names) => total + names.length);

  /// Vrai si la réunion des ensembles peut être construite et gardée : elle
  /// ne l'est qu'à la première recherche utile. La recherche d'un nom ne
  /// dépend plus alors du nombre de procédures.
  bool mergeable = false;

  Iterable<String> cites(Iterable<String> keys) {
    if (_unknown) return keys;
    if (keys.isEmpty || _sets.isEmpty) return const [];
    if (mergeable && _sets.length > 1) {
      _sets = [
        {for (final names in _sets) ...names}
      ];
    }
    return [
      for (final key in keys)
        if (_sets.any((names) => names.contains(key))) key
    ];
  }
}

/// Contenu exécuté un niveau plus bas que celui qui le cite (formulaire,
/// motif de pavage ou police Type3), avec les ressources où ses noms sont
/// cherchés. La page elle-même est la racine.
final class _Nested {
  _Nested({required this.isType3});

  final bool isType3;

  /// Vrai si le contenu compte pour un niveau où qu'il soit cité. Faux pour
  /// une police Type3 dont les glyphes ne citent pas de contenu.
  bool nests = true;

  /// Contenus cités, dans l'ordre de la marche.
  final List<_Nested> cites = [];

  /// Plus grand nombre de niveaux au-dessus du contenu (la page : -1, pour
  /// que ce qu'elle cite soit à 0).
  int level = -1;

  // Parcours de [_checkNesting].
  int order = -1;
  int low = 0;
  int group = -1;

  /// Vrai si le contenu, cité par [from], compte pour un niveau : toujours,
  /// sauf une Type3 sans contenu cité hors d'une chaîne de Type3 (P2-484).
  bool countsUnder(_Nested from) => nests || from.isType3;
}

/// Lève [PdfNestingTooDeep] si un chemin de citations depuis [root] compte
/// plus de [maxDepth] niveaux, quel que soit l'ordre dans lequel la marche a
/// rencontré les contenus (sonde sur #845 : des polices Type3 nommées de la
/// plus profonde à la moins profonde passaient chacune pour un niveau).
///
/// Des contenus qui se citent en cercle (composante fortement connexe,
/// algorithme de Tarjan) n'ont pas de plus long chemin : un cercle de n
/// contenus compte pour n niveaux, le plus qu'un chemin sans répétition
/// puisse en compter. Un contenu qui se cite lui-même compte donc pour un,
/// comme avant. Temps linéaire en nombre de citations.
void _checkNesting(_Nested root, int maxDepth) {
  final groups = <List<_Nested>>[];
  final stack = <_Nested>[];
  var order = 0;

  // Récursion bornée : le parcours suit les citations dans l'ordre de la
  // marche, qui refuse au-delà de [maxDepth].
  void connect(_Nested node) {
    node.order = node.low = order++;
    stack.add(node);
    for (final cited in node.cites) {
      if (cited.order < 0) {
        connect(cited);
        if (cited.low < node.low) node.low = cited.low;
      } else if (cited.group < 0 && cited.order < node.low) {
        node.low = cited.order;
      }
    }
    if (node.low != node.order) return;
    final group = <_Nested>[];
    _Nested member;
    do {
      member = stack.removeLast();
      member.group = groups.length;
      group.add(member);
    } while (!identical(member, node));
    groups.add(group);
  }

  connect(root);
  // Au plus un niveau par contenu : rien à mesurer sur une page ordinaire.
  if (order <= maxDepth + 1) return;

  // Tarjan rend les groupes après ceux qu'ils citent : à rebours, les
  // appelants d'abord.
  for (final group in groups.reversed) {
    var level = -1;
    for (final member in group) {
      if (member.level > level) level = member.level;
    }
    level += group.length - 1;
    if (group.length > 1 && level >= maxDepth) throw const PdfNestingTooDeep();
    for (final member in group) {
      for (final cited in member.cites) {
        if (cited.group == member.group) continue;
        if (level + 1 >= maxDepth && cited.countsUnder(member)) {
          throw const PdfNestingTooDeep();
        }
        if (level + 1 > cited.level) cited.level = level + 1;
      }
    }
  }
}

/// Parmi [keys], les noms qui apparaissent comme jeton `/Nom` dans l'un des
/// flux [content], décodés comme le fait `pdf_cos` (`#xx`, octets en
/// Latin-1). Relevé large : un nom cité ailleurs qu'avant `Do` (police,
/// chaîne de texte) est pris aussi.
Set<String> namesUsedIn(List<Uint8List> content, Iterable<String> keys) {
  final wanted = keys.toSet();
  final found = <String>{};
  for (final part in content) {
    for (final m in _nameToken.allMatches(latin1.decode(part))) {
      final name = _decodedName(m.group(1)!);
      if (wanted.contains(name)) found.add(name);
    }
  }
  return found;
}
