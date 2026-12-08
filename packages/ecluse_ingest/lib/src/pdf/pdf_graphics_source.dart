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
  /// pour [page] (contenu, XObjects de formulaire des ressources, sur huit
  /// niveaux) dépassent le plafond de la page, ou portent le document
  /// au-delà du plafond total.
  ///
  /// Mesure, pas extraction : chaque flux est décodé ici sous plafond, puis
  /// relâché ; la bibliothèque le décode ensuite elle-même. Un XObject
  /// déclaré mais jamais dessiné est compté aussi : excès de prudence, pas
  /// de manque.
  void _checkDecodedSize(PdfPage page) {
    final cos = _doc.cos;
    final seenOnPage = Set<CosStream>.identity();
    var pageBytes = 0;
    var newForDocument = 0;

    void count(CosStream stream) {
      if (!seenOnPage.add(stream)) return;
      final firstTime = !_countedForDocument.contains(stream);
      final budget = _maxPerPage - pageBytes;
      final totalBudget =
          firstTime ? _maxTotal - _decodedTotal - newForDocument : budget;
      final size = decodedSizeBounded(
        stream,
        budget < totalBudget ? budget : totalBudget,
        resolve: cos.resolve,
      );
      pageBytes += size;
      if (firstTime) {
        _countedForDocument.add(stream);
        newForDocument += size;
      }
    }

    void forms(CosObject? resources, int depth) {
      final dict = cos.resolve(resources);
      if (depth > 8 || dict is! CosDictionary) return;
      final xObjects = cos.resolve(dict['XObject']);
      if (xObjects is! CosDictionary) return;
      for (final entry in xObjects.entries.values) {
        final object = cos.resolve(entry);
        if (object is! CosStream || seenOnPage.contains(object)) continue;
        final subtype = object.dictionary['Subtype'];
        if (subtype is! CosName || subtype.value != 'Form') continue;
        count(object);
        forms(object.dictionary['Resources'], depth + 1);
      }
    }

    final contents = cos.resolve(page.dict['Contents']);
    if (contents is CosStream) count(contents);
    if (contents is CosArray) {
      for (final item in contents.items) {
        final stream = cos.resolve(item);
        if (stream is CosStream) count(stream);
      }
    }
    forms(page.resources, 0);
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

/// Taille décodée de [stream], en appliquant sa chaîne de filtres sous le
/// plafond [maxBytes] : lève [PdfDecodedTooLarge] au dépassement, pendant
/// le décodage et non après (P2-430).
///
/// - `FlateDecode` : décompression bornée ([inflateZlibBounded]) ;
/// - `ASCIIHexDecode`, `ASCII85Decode` : la sortie est plus courte que
///   l'entrée, décodée par `pdf_cos` ;
/// - `LZWDecode`, `RunLengthDecode` : pas de décodeur borné ici ; décodés
///   par `pdf_cos` seulement si le pire gonflement possible (4 096 et 64
///   fois) tient sous le plafond, refus sinon. Un vieux PDF à contenu LZW
///   volumineux est donc refusé : refus explicite plutôt que mémoire non
///   bornée ;
/// - tout autre filtre (images, chiffrement) : la bibliothèque ne le décode
///   pas pour le texte ; la chaîne s'arrête là.
///
/// Un flux illisible compte pour ce qui a été décodé : la bibliothèque le
/// traitera comme vide.
int decodedSizeBounded(CosStream stream, int maxBytes,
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
  var data = stream.rawBytes;
  if (data.length > maxBytes && names.isEmpty) {
    throw const PdfDecodedTooLarge();
  }
  for (final name in names) {
    try {
      switch (name) {
        case 'FlateDecode' || 'Fl':
          data = inflateZlibBounded(data, maxBytes);
        case 'ASCIIHexDecode' || 'AHx':
          data = const AsciiHexFilter().decode(data, null);
        case 'ASCII85Decode' || 'A85':
          data = const Ascii85Filter().decode(data, null);
        case 'LZWDecode' || 'LZW':
          if (data.length * 4096 > maxBytes) throw const PdfDecodedTooLarge();
          data = const LzwFilter().decode(data, null);
        case 'RunLengthDecode' || 'RL':
          if (data.length * 64 > maxBytes) throw const PdfDecodedTooLarge();
          data = const RunLengthFilter().decode(data, null);
        default:
          return data.length;
      }
    } on ZipBombDetected {
      throw const PdfDecodedTooLarge();
    } on PdfDecodedTooLarge {
      rethrow;
    } catch (_) {
      return data.length; // flux abîmé : la bibliothèque le lira vide
    }
    if (data.length > maxBytes) throw const PdfDecodedTooLarge();
  }
  return data.length;
}
