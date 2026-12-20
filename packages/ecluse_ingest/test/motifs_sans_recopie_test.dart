import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/docx_extractor.dart';
import 'package:ecluse_ingest/src/magic_bytes.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/odt_extractor.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:ecluse_ingest/src/pdf/pdf_text_source.dart';
import 'package:ecluse_ingest/src/refus_archive.dart';
import 'package:ecluse_ingest/src/ods_extractor.dart';
import 'package:ecluse_ingest/src/xlsx_extractor.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';
import 'support/classeur_ods.dart';
import 'support/formats.dart';
import 'support/pdf_construction.dart';
import 'zip_test_utils.dart';

/// P2-703 (suite de P2-696 et P2-697) : aucun motif de refus d'ingestion ne
/// recopie l'entrée.
///
/// Pourquoi un test transversal : le motif est affiché tel quel et peut finir
/// dans un journal. L'audit P2-691 a trouvé deux recopies (extension, préfixe
/// XML), corrigées une à une. Ici, chaque motif atteignable est déclenché par
/// un fichier qui porte le même marqueur inventé dans tout ce que son auteur
/// choisit (nom, extension, noms d'entrées ZIP, contenu), et le motif rendu
/// ne doit en contenir aucun morceau.
///
/// Chaque cas cite un extrait du motif visé : sans cela, un cas qui
/// tomberait sur un autre refus passerait sans rien prouver.
const _m = 'zkvoxbruq';

/// Un cas : le refus obtenu, l'extrait attendu du motif et son code.
typedef _Cas = ({String extrait, String? code, IngestResult Function() lire});

_Cas _cas(String extrait, IngestResult Function() lire, {String? code}) =>
    (extrait: extrait, code: code, lire: lire);

/// [octets] lus sous un nom de fichier qui porte le marqueur ; le contenu
/// doit le porter aussi.
IngestResult _fichier(List<int> octets, String extension) {
  _porteLeMarqueur(octets);
  return ingestFile(octets,
      filename: 'Dossier $_m.$extension', formats: tousLesFormats);
}

void _porteLeMarqueur(List<int> octets) =>
    expect(latin1.decode(octets), contains(_m),
        reason: 'le cas ne prouve rien : marqueur absent des octets');

/// Aucun morceau de quatre lettres du marqueur : une recopie tronquée est
/// une recopie.
void _sansMarqueur(String motif) {
  final bas = motif.toLowerCase();
  for (var i = 0; i + 4 <= _m.length; i++) {
    expect(bas, isNot(contains(_m.substring(i, i + 4))), reason: motif);
  }
}

// --- Archives -------------------------------------------------------------

const _mimeOdt = 'application/vnd.oasis.opendocument.text';
const _nsW = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _nsText = 'urn:oasis:names:tc:opendocument:xmlns:text:1.0';

/// Entrées d'un `.docx` ou d'un `.odt` de contenu [xml], plus une entrée au
/// nom marqué.
Map<String, String> _entrees(String ext, String xml) => {
      if (ext == 'odt') 'mimetype': _mimeOdt,
      _partie(ext): xml,
      '$_m/$_m.xml': _m,
    };

String _partie(String ext) =>
    ext == 'odt' ? 'content.xml' : 'word/document.xml';

List<int> _zip(String ext, String xml) => buildStoredZip(_entrees(ext, xml));

/// Remplace, dans un ZIP non compressé, le premier octet de [contenu] par
/// [octet] ; la somme de contrôle est recalculée si [crcJuste].
List<int> _altere(List<int> zip, String contenu, int octet,
    {required bool crcJuste}) {
  final b = Uint8List.fromList(zip);
  final avant = utf8.encode(contenu);
  final debut = latin1.decode(b).indexOf(latin1.decode(avant));
  b[debut] = octet;
  if (crcJuste) {
    final ancien = _u32(getCrc32(avant));
    final nouveau = _u32(getCrc32(b.sublist(debut, debut + avant.length)));
    for (var i = 0; i + 4 <= b.length; i++) {
      if ([0, 1, 2, 3].every((k) => b[i + k] == ancien[k])) {
        b.setRange(i, i + 4, nouveau);
      }
    }
  }
  return b;
}

Uint8List _u32(int v) =>
    (ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List();

/// Pose le bit « chiffré » sur l'entrée [nom] : elle ne se décompresse pas.
List<int> _chiffre(List<int> zip, String nom) {
  final b = List<int>.of(zip);
  final s = latin1.decode(b);
  for (var i = s.indexOf(nom); i >= 0; i = s.indexOf(nom, i + 1)) {
    if (i >= 30 && s.startsWith('PK\x03\x04', i - 30)) b[i - 24] |= 1;
    if (i >= 46 && s.startsWith('PK\x01\x02', i - 46)) b[i - 38] |= 1;
  }
  return b;
}

/// Motifs communs aux `.docx` et aux `.odt`.
Map<String, _Cas> _archives(String ext) {
  final partie = _partie(ext);
  final ns = ext == 'odt' ? _nsText : _nsW;
  final prefixe = ext == 'odt' ? 'text' : 'w';
  IngestResult plafond(List<int> octets) {
    _porteLeMarqueur(octets);
    return ext == 'odt'
        ? ingestOdt(octets, maxEntryBytes: 100)
        : ingestDocx(octets, maxEntryBytes: 100);
  }

  final gros = '$_m ' * 100;
  return {
    'signature ZIP absente':
        _cas('signature ZIP absente', () => _fichier(utf8.encode(_m), ext)),
    'répertoire illisible': _cas('corrompue ou illisible',
        () => _fichier([...zipLocalFileSignature, ...utf8.encode(_m)], ext)),
    // Aucun fichier altéré n'a fait lever la bibliothèque ZIP à l'ouverture
    // (elle rend une archive vide) : le refus est appelé directement.
    'erreur de la bibliothèque ZIP': _cas("répertoire de l'archive illisible",
        () => refusArchive('.$ext', const FormatException(_m, _m))),
    'partie principale absente': _cas(
        '« $partie » introuvable',
        () => _fichier(
            buildStoredZip({
              if (ext == 'odt') 'mimetype': _mimeOdt,
              '$_m.xml': _m,
            }),
            ext)),
    'taille déclarée excessive': _cas(
        'déclare une taille', () => plafond(_zip(ext, gros)),
        code: refusArchiveTropDense),
    'taille réelle excessive': _cas(
        'dépasse la taille',
        () => plafond(buildZip([
              if (ext == 'odt') const ZipTestEntry('mimetype', _mimeOdt),
              ZipTestEntry(partie, gros,
                  compression: ZipCompression.deflated,
                  declaredUncompressedSize: 10),
              const ZipTestEntry('$_m.xml', _m),
            ])),
        code: refusArchiveTropDense),
    'somme de contrôle fausse': _cas(
        'CRC-32',
        () => _fichier(
            _altere(_zip(ext, '<a>$_m</a>'), '<a>$_m</a>', 0x20,
                crcJuste: false),
            ext)),
    'entrée chiffrée': _cas('« $partie » ne se décompresse pas',
        () => _fichier(_chiffre(_zip(ext, '<a>$_m</a>'), partie), ext)),
    'encodage inattendu': _cas(
        'encodage inattendu',
        () => _fichier(
            _altere(_zip(ext, '<a>$_m</a>'), '<a>$_m</a>', 0xFF,
                crcJuste: true),
            ext)),
    'autre préfixe XML': _cas('un autre préfixe',
        () => _fichier(_zip(ext, '<$_m:p xmlns:$_m="$ns">$_m</$_m:p>'), ext),
        code: refusXmlMalforme),
    'espace de noms par défaut': _cas('un espace de noms par défaut',
        () => _fichier(_zip(ext, '<$_m xmlns="$ns">$_m</$_m>'), ext),
        code: refusXmlMalforme),
    'section CDATA': _cas(
        'CDATA',
        () => _fichier(
            _zip(ext, '<$prefixe:p><![CDATA[$_m]]></$prefixe:p>'), ext),
        code: refusXmlMalforme),
    // Un `.odt` tronqué est aujourd'hui lu sans refus (signalé dans la PR) :
    // pas de motif à contrôler, donc pas de cas.
    if (ext == 'docx')
      'XML tronqué': _cas(
          'malformé', () => _fichier(_zip(ext, '<w:p $_m="$_m">$_m<$_m'), ext),
          code: refusXmlMalforme),
    'entité hors d\'Unicode': _cas(
        'malformé',
        () => _fichier(
            _zip(
                ext,
                ext == 'odt'
                    ? '<text:p>$_m &#x99999999;</text:p>'
                    : '<w:p><w:r><w:t>$_m &#x99999999;</w:t></w:r></w:p>'),
            ext),
        code: refusXmlMalforme),
  };
}

/// Motifs propres à l'entrée `mimetype` d'un `.odt`.
Map<String, _Cas> _mimetype() {
  List<int> odt(ZipTestEntry mimetype) =>
      buildZip([mimetype, const ZipTestEntry('content.xml', _m)]);
  return {
    'mimetype absent': _cas('« mimetype » introuvable',
        () => _fichier(buildStoredZip({'$_m.xml': _m}), 'odt')),
    'mimetype trop gros': _cas('« mimetype » de taille inattendue',
        () => _fichier(odt(ZipTestEntry('mimetype', _m * 100)), 'odt')),
    'mimetype trop gros, taille déclarée fausse': _cas(
        '« mimetype » de taille inattendue',
        () => _fichier(
            odt(ZipTestEntry('mimetype', _m * 100,
                compression: ZipCompression.deflated,
                declaredUncompressedSize: 10)),
            'odt')),
    'mimetype chiffré': _cas(
        '« mimetype » ne se décompresse pas',
        () => _fichier(
            _chiffre(odt(const ZipTestEntry('mimetype', _mimeOdt)), 'mimetype'),
            'odt')),
    'mimetype inconnu': _cas('type MIME OpenDocument absent',
        () => _fichier(odt(const ZipTestEntry('mimetype', _m)), 'odt')),
  };
}

// --- PDF ------------------------------------------------------------------

/// PDF construit en mémoire : noms de ressources et textes marqués.
final class _Pdf {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];

  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(String extra, String contenu) {
    final o = latin1.encode(contenu);
    return ajoute('<< $extra /Length ${o.length} >>', o);
  }

  late final int police = ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');

  /// Formulaire nommable, qui dispose de la police /F[_m].
  int formulaire(String contenu, {String extra = '', String autres = ''}) =>
      ajouteFlux(
          '/Type /XObject /Subtype /Form /BBox [0 0 600 850] $extra '
          '/Resources << /Font << /F$_m $police 0 R >> $autres >>',
          contenu);

  /// Document d'une page par élément de [contenus].
  Uint8List pages(List<String> contenus,
      {String polices = '', String autres = ''}) {
    final f = police;
    final parent = objets.length + 2 * contenus.length + 1;
    final kids = <int>[];
    for (final contenu in contenus) {
      final c = ajouteFlux('', contenu);
      kids.add(ajoute('<< /Type /Page /Parent $parent 0 R '
          '/MediaBox [0 0 600 850] /Resources << /Font << /F$_m $f 0 R '
          '$polices >> $autres >> /Contents $c 0 R >>'));
    }
    ajoute('<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
        '/Count ${kids.length} >>');
    objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
    return pdfObjets(objets, flux);
  }
}

const _texte = 'BT /F$_m 12 Tf 40 700 Td (Madame $_m suivie depuis mars) Tj ET';

/// Dessin vectoriel seul : la page a un contenu, aucun texte.
const _dessin = '%$_m\n0 0 100 100 re f';

Uint8List _pages(List<String> contenus) => _Pdf().pages(contenus);

/// Page qui affiche du texte puis [niveaux] formulaires emboîtés.
Uint8List _emboites(int niveaux) {
  final pdf = _Pdf();
  var x = pdf.formulaire(_texte);
  for (var n = 1; n < niveaux; n++) {
    x = pdf.formulaire('/X$_m Do', autres: '/XObject << /X$_m $x 0 R >>');
  }
  return pdf.pages(['$_texte /X$_m Do'], autres: '/XObject << /X$_m $x 0 R >>');
}

/// Police Type3 dont le glyphe affiche du texte avec la police de la page.
Uint8List _type3() {
  final pdf = _Pdf();
  final g = pdf.ajouteFlux('', '1000 0 d0 BT /F$_m 12 Tf ($_m) Tj ET');
  final t3 = pdf.ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /$_m $g 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /$_m] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
  return pdf.pages(['$_texte BT /T$_m 12 Tf 40 600 Td (a) Tj ET'],
      polices: '/T$_m $t3 0 R');
}

/// Masque souple dont le groupe affiche du texte.
Uint8List _masqueSouple() {
  final pdf = _Pdf();
  final g = pdf.formulaire(_texte,
      extra: '/Group << /S /Transparency /CS /DeviceGray >>');
  final gs = pdf.ajoute('<< /Type /ExtGState '
      '/SMask << /Type /Mask /S /Luminosity /G $g 0 R >> >>');
  return pdf.pages(['$_texte /G$_m gs 0 0 600 850 re f'],
      autres: '/ExtGState << /G$_m $gs 0 R >>');
}

/// Formulaire compressé avec un prédicteur hors norme.
Uint8List _filtre() {
  final pdf = _Pdf();
  final z = zlibOctets(latin1.encode(_texte));
  final x = pdf.ajoute(
      '<< /Type /XObject /Subtype /Form /BBox [0 0 600 850] '
      '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Colors 0 '
      '/$_m ($_m) >> /Length ${z.length} >>',
      z);
  return pdf.pages(['$_texte /X$_m Do'], autres: '/XObject << /X$_m $x 0 R >>');
}

/// Source factice, pour les motifs qui dépendent du texte rendu par la
/// bibliothèque : la page porte le marqueur, ou lève une erreur qui le cite
/// si [texte] est nul.
final class _Source implements PdfTextSource, PdfOpenDocument {
  const _Source(this.texte);
  final String? texte;

  @override
  PdfOpenDocument open(Uint8List bytes) => this;
  @override
  bool get isEncrypted => false;
  @override
  int get pageCount => 1;
  @override
  PdfExtras extras(bool Function() expired) => const PdfExtras();
  @override
  PdfPageInfo page(int index) => PdfPageInfo(
      text: texte ?? (throw StateError(_m)),
      hasContent: true,
      hasImage: false,
      hasInvisibleText: false,
      hasTextOperators: true);
}

/// Horloge arrêtée à une minute : aucun test ne dépend de l'heure réelle.
final class _UneMinute extends Stopwatch {
  @override
  Duration get elapsed => const Duration(minutes: 1);
}

/// [pdf] suivi d'un commentaire marqué, après `%%EOF`.
List<int> _marque(List<int> pdf) => [...pdf, ...latin1.encode('%$_m\n')];

Map<String, _Cas> _pdfs() {
  IngestResult lire(Uint8List octets,
      {PdfTextSource source = const PdfGraphicsTextSource(),
      PdfLimits limits = const PdfLimits(),
      Stopwatch? clock}) {
    _porteLeMarqueur(octets);
    return ingestPdf(octets, source: source, limits: limits, clock: clock);
  }

  final sain = _pages([_texte]);
  final zonePrivee = String.fromCharCodes(List.filled(60, 0xE041));
  return {
    'sans en-tête': _cas('malformé', () => _fichier(utf8.encode(_m), 'pdf'),
        code: pdfRefusalMalformed),
    'tronqué': _cas(
        'malformé', () => _fichier(sain.sublist(0, sain.length - 40), 'pdf'),
        code: pdfRefusalMalformed),
    'ouverture en échec': _cas(
        'malformé',
        () => _fichier(
            latin1.encode('%PDF-1.4\n%$_m\nxref\n0 1\n'
                '0000000000 65535 f \ntrailer\n<< /Size 1 >>\n'
                'startxref\n20\n%%EOF\n'),
            'pdf'),
        code: pdfRefusalMalformed),
    'erreur pendant la lecture d\'une page': _cas(
        'malformé', () => lire(sain, source: const _Source(null)),
        code: pdfRefusalMalformed),
    'page hors de l\'arbre': _cas('malformé', () {
      final pdf = _Pdf()..ajoute('<< /Type /Page /$_m ($_m) >>');
      return _fichier(pdf.pages([_texte]), 'pdf');
    }, code: pdfRefusalMalformed),
    '« Q » orphelin': _cas('malformé', () {
      final pdf = _Pdf();
      final x = pdf.formulaire('Q Q $_texte');
      return _fichier(
          pdf.pages(['$_texte q /X$_m Do Q'],
              autres: '/XObject << /X$_m $x 0 R >>'),
          'pdf');
    }, code: pdfRefusalMalformed),
    'chiffré': _cas(
        'PDF chiffré',
        () => _fichier(
            _marque(File('../../bench/pdf/chiffre.pdf').readAsBytesSync()),
            'pdf'),
        code: pdfRefusalEncrypted),
    'fichier trop gros': _cas('PDF trop volumineux',
        () => lire(sain, limits: const PdfLimits(maxBytes: 100)),
        code: pdfRefusalTooLarge),
    'contenu décodé trop gros': _cas(
        'trop volumineux une fois décompressé',
        () => lire(sain,
            source: const PdfGraphicsTextSource(maxDecodedBytesPerPage: 10)),
        code: pdfRefusalTooLarge),
    'trop de pages': _cas(
        'PDF de 2 pages',
        () => lire(_pages([_texte, _texte]),
            limits: const PdfLimits(maxPages: 1)),
        code: pdfRefusalTooManyPages),
    'sans page': _cas(
        'PDF sans page', () => _fichier(_marque(_pages([])), 'pdf'),
        code: pdfRefusalUnreadableText),
    'trop lent': _cas('trop longue', () => lire(sain, clock: _UneMinute()),
        code: pdfRefusalTooSlow),
    'filtre non pris en charge': _cas(
        'paramètres de décompression', () => _fichier(_filtre(), 'pdf'),
        code: pdfRefusalUnsupportedFilter),
    'imbrication excessive': _cas(
        'plus de huit niveaux', () => _fichier(_emboites(10), 'pdf'),
        code: pdfRefusalTooDeep),
    'Type3 qui cite une ressource': _cas(
        'police Type3', () => _fichier(_type3(), 'pdf'),
        code: pdfRefusalType3CitesResource),
    'texte dans un masque souple': _cas(
        'masque de transparence', () => _fichier(_masqueSouple(), 'pdf'),
        code: pdfRefusalSoftMaskText),
    'trop d\'exécutions': _cas(
        'les uns les autres',
        () => lire(_emboites(5),
            source: const PdfGraphicsTextSource(maxFormExecutionsPerPage: 2)),
        code: pdfRefusalTooManyFormRuns),
    'trop d\'opérateurs': _cas(
        'nombre excessif',
        () => lire(sain,
            source: const PdfGraphicsTextSource(maxTokensPerPage: 3)),
        code: pdfRefusalTooManyOperators),
    'couche OCR': _cas(
        'reconnaissance', () => _fichier(_pages(['3 Tr $_texte']), 'pdf'),
        code: pdfRefusalOcrLayer),
    'texte en taille nulle': _cas(
        'taille de police nulle',
        () => _fichier(
            _pages(['$_texte BT /F$_m 0 Tf 40 600 Td ($_m) Tj ET']), 'pdf'),
        code: pdfRefusalZeroSizeText),
    'texte illisible': _cas('Texte du PDF illisible',
        () => lire(sain, source: _Source('${_m * 3} $zonePrivee')),
        code: pdfRefusalUnreadableText),
    'quelques caractères illisibles': _cas('Texte du PDF illisible',
        () => lire(sain, source: _Source('$_m \uE041')),
        code: pdfRefusalUnreadableText),
    'texte affiché, rien de lu': _cas(
        'Texte du PDF illisible', () => lire(sain, source: const _Source('')),
        code: pdfRefusalUnreadableText),
    'aucun texte': _cas(
        'scan ou image', () => _fichier(_pages([_dessin]), 'pdf'),
        code: pdfRefusalNoText),
    'pages blanches': _cas(
        'aucune page lue', () => _fichier(_marque(_pages([''])), 'pdf'),
        code: pdfRefusalNoText),
    'partiellement numérisé': _cas('partiellement numérisé',
        () => _fichier(_pages([_texte, _dessin]), 'pdf'),
        code: pdfRefusalPartial),
  };
}

// --- Tableur ---------------------------------------------------------------

Map<String, _Cas> _xlsx() {
  final parties = partiesClasseur([
    FeuilleTest(ligne(1, [texte('A1', _m)]), nom: _m),
  ], chaines: [
    _m
  ]);
  IngestResult avec(Map<String, String> remplacees) =>
      _fichier(buildStoredZip({...parties, ...remplacees}), 'xlsx');
  IngestResult cellule(String c) => _fichier(classeur(ligne(1, [c])), 'xlsx');
  final sain = buildStoredZip(parties);
  const ole = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1];
  const relations = 'xl/_rels/workbook.xml.rels';
  return {
    'signature absente':
        _cas('signature ZIP absente', () => _fichier(utf8.encode(_m), 'xlsx')),
    'mot de passe': _cas(
        'protégé par mot de passe',
        () => _fichier([
              ...ole,
              for (final c in 'EncryptedPackage'.codeUnits) ...[c, 0],
              ...utf8.encode(_m),
            ], 'xlsx'),
        code: pdfRefusalEncrypted),
    'archive illisible': _cas('corrompue ou illisible',
        () => _fichier([0x50, 0x4B, 0x03, 0x04, ...utf8.encode(_m)], 'xlsx')),
    'partie en double': _cas('plusieurs fois',
        () => avec({'$_m.xml': 'a', '${_m.toUpperCase()}.xml': 'b'})),
    'partie absente': _cas(
        'absente de',
        () => avec({
              relations: parties[relations]!
                  .replaceFirst('worksheets/sheet1.xml', '$_m.xml'),
            })),
    'taille excessive': _cas(
        'taille maximale', () => ingestXlsx(sain, maxOctets: 100),
        code: refusArchiveTropDense),
    'trop de balises': _cas(
        'trop de balises', () => ingestXlsx(sain, maxBalises: 5),
        code: refusArchiveTropDense),
    'texte trop long': _cas(
        'texte extrait dépasse', () => ingestXlsx(sain, maxCaracteres: 5),
        code: refusArchiveTropDense),
    'formule sans valeur': _cas("n'a pas de valeur enregistrée",
        () => cellule('<c r="A1"><f>"$_m"</f></c>'),
        code: refusValeurFormuleAbsente),
    'CDATA': _cas('section CDATA',
        () => cellule('<c r="A1" t="str"><v><![CDATA[$_m]]></v></c>'),
        code: refusXmlMalforme),
    'entité déclarée': _cas(
        'entité XML déclarée',
        () => avec({
              'xl/styles.xml':
                  '<!DOCTYPE a [<!ENTITY $_m "$_m">]>${parties['xl/styles.xml']}',
            }),
        code: refusXmlMalforme),
    'préfixe inattendu': _cas(
        "au lieu de l'espace de noms par défaut",
        () => cellule('<$_m:c xmlns:$_m="http://schemas.openxmlformats.org/'
            'spreadsheetml/2006/main"/>'),
        code: refusXmlMalforme),
    for (final (nom, c) in [
      ('nombre illisible', '<c r="A1"><v>$_m</v></c>'),
      ('type inconnu', '<c r="A1" t="$_m"><v>1</v></c>'),
      ('référence illisible', '<c r="$_m"/>'),
      ('balise inconnue', '<$_m/>'),
      ('balise mal emboîtée', '<c r="A1"><$_m></c>'),
      ('entité inconnue', '<c r="A1" t="str"><v>&$_m;</v></c>'),
    ])
      nom: _cas('malformé ou incohérent', () => cellule(c),
          code: refusXmlMalforme),
  };
}

Map<String, _Cas> _ods() {
  final parties = partiesOds(feuilleOds(ligneOds([texteOds(_m)]), nom: _m));
  IngestResult avec(Map<String, String> remplacees) =>
      _fichier(buildStoredZip({...parties, ...remplacees}), 'ods');
  IngestResult lignes(String l) => _fichier(classeurOds(l), 'ods');
  final sain = buildStoredZip(parties);
  return {
    'signature absente':
        _cas('signature ZIP absente', () => _fichier(utf8.encode(_m), 'ods')),
    'archive illisible': _cas('corrompue ou illisible',
        () => _fichier([0x50, 0x4B, 0x03, 0x04, ...utf8.encode(_m)], 'ods')),
    'partie en double': _cas('plusieurs fois',
        () => avec({'$_m.xml': 'a', '${_m.toUpperCase()}.xml': 'b'})),
    'type MIME': _cas('type MIME', () => avec({'mimetype': _m})),
    'contenu absent': _cas(
        'introuvable',
        () => _fichier(
            buildStoredZip({...parties, _m: ''}..remove('content.xml')),
            'ods')),
    'mot de passe': _cas(
        'protégé par mot de passe',
        () => avec({
              'META-INF/manifest.xml': '<$_m:encryption-data/>',
            }),
        code: pdfRefusalEncrypted),
    'taille excessive': _cas(
        'taille maximale', () => ingestOds(sain, maxOctets: 100),
        code: refusArchiveTropDense),
    'trop de balises': _cas(
        'trop de balises', () => ingestOds(sain, maxBalises: 5),
        code: refusArchiveTropDense),
    'texte trop long': _cas(
        'texte extrait dépasse', () => ingestOds(sain, maxCaracteres: 5),
        code: refusArchiveTropDense),
    'formule sans valeur': _cas("n'a pas de valeur enregistrée",
        () => lignes(ligneOds([caseOds('', ' table:formula="$_m"')])),
        code: refusValeurFormuleAbsente),
    'CDATA': _cas('section CDATA', () => lignes('<![CDATA[$_m]]>'),
        code: refusXmlMalforme),
    'préfixe inattendu': _cas(
        'au lieu du préfixe « text: »',
        () => lignes('<$_m:p xmlns:$_m="urn:oasis:names:tc:opendocument:'
            'xmlns:text:1.0"/>'),
        code: refusXmlMalforme),
    for (final (nom, l) in [
      ('nombre illisible', ligneOds([valeurOds('float', _m, _m)])),
      ('type inconnu', ligneOds([valeurOds(_m, '1', '1')])),
      (
        'répétition illisible',
        ligneOds([], ' table:number-rows-repeated="$_m"')
      ),
      ('balise inconnue', ligneOds(['<$_m/>'])),
      ('balise mal emboîtée', '<$_m>'),
      ('entité inconnue', ligneOds([caseOds('<text:p>&$_m;</text:p>')])),
    ])
      nom: _cas('malformé ou incohérent', () => lignes(l),
          code: refusXmlMalforme),
  };
}

// --- Nom de fichier et texte brut -----------------------------------------

/// Octets dont la lecture lève une erreur qui cite le marqueur : filet de
/// sécurité de `ingestFile`.
final class _OctetsPieges extends ListBase<int> {
  @override
  int get length => throw StateError(_m);
  @override
  set length(int _) => throw StateError(_m);
  @override
  int operator [](int _) => throw StateError(_m);
  @override
  void operator []=(int _, int __) => throw StateError(_m);
}

Map<String, _Cas> _nomsEtTextes() {
  final octets = utf8.encode(_m);
  return {
    'sans extension': _cas(
        'sans extension', () => ingestFile(octets, filename: _m),
        code: refusFormatNonTraite),
    'nom terminé par un point': _cas(
        'sans extension', () => ingestFile(octets, filename: '$_m.'),
        code: refusFormatNonTraite),
    'extension inconnue': _cas('Format de fichier non traité',
        () => ingestFile(octets, filename: 'a.$_m'),
        code: refusFormatNonTraite),
    'extension inconnue en capitales': _cas('Format de fichier non traité',
        () => ingestFile(octets, filename: 'a.${_m.toUpperCase()}'),
        code: refusFormatNonTraite),
    'extension citable': _cas(
        'Format « .png » non traité', () => _fichier(octets, 'png'),
        code: refusFormatNonTraite),
    'format non activé': _cas('Format « .docx » non activé',
        () => ingestFile(octets, filename: 'Dossier $_m.docx'),
        code: refusFormatNonActive),
    'erreur interne': _cas('erreur interne',
        () => ingestFile(_OctetsPieges(), filename: '$_m.txt')),
    for (final f in knownBinarySignatures)
      'binaire déguisé, ${f.label}': _cas('correspond à un format ${f.label}',
          () => _fichier([...f.signature, ...octets], 'txt')),
    'UTF-16': _cas('UTF-16, pas en UTF-8',
        () => _fichier([...utf16LeBom, ...octets], 'md')),
    'encodage inconnu':
        _cas('Encodage non reconnu', () => _fichier([...octets, 0xE9], 'csv')),
    'caractère NUL':
        _cas('caractères NUL', () => _fichier([...octets, 0], 'json')),
  };
}

void main() {
  final groupes = {
    'nom et texte brut': _nomsEtTextes(),
    'docx': _archives('docx'),
    'odt': {..._archives('odt'), ..._mimetype()},
    'pdf': _pdfs(),
    'xlsx': _xlsx(),
    'ods': _ods(),
  };

  groupes.forEach((groupe, cas) {
    group(groupe, () {
      cas.forEach((nom, c) {
        test(nom, () {
          final r = c.lire();
          expect(r, isA<IngestRefused>());
          final refus = r as IngestRefused;
          expect(refus.reason, contains(c.extrait));
          expect(refus.code, c.code);
          _sansMarqueur(refus.reason);
        });
      });
    });
  });

  test('tous les codes de refus déclarés dans lib/ ont leur cas', () {
    final declares = {
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final d
              in RegExp(r"const String (?:pdfRefusal|refus)\w+\s*=\s*'([^']+)'")
                  .allMatches(f.readAsStringSync()))
            d.group(1)!,
    };
    expect(declares, hasLength(greaterThan(15)));
    final vus = {
      for (final cas in groupes.values)
        for (final c in cas.values)
          if (c.code != null) c.code,
    };
    expect(declares.difference(vus), isEmpty);
  });
}
