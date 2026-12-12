import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:pdf_cos/pdf_cos.dart';
import 'package:test/test.dart';

/// P2-455 : contournements du plafond des octets décodés posé par P2-430,
/// relevés par la sonde sur #797 (cas H08, H21, H22, H23, L10, L16).
///
/// - H08 : `/Contents [4 0 R 4 0 R …]` répète le même flux ; la mesure le
///   comptait une fois, la bibliothèque le concatène autant de fois qu'il
///   est cité.
/// - H21 à H23 : `CCITTFaxDecode` dans un flux de contenu ; la mesure
///   s'arrêtait à ce filtre (« la bibliothèque ne le décode pas »), alors
///   que `pdf_cos` le décode, en remplissant jusqu'à `/Rows`.
/// - L16 : une page de texte en `LZWDecode` de plus de 8 Kio bruts était
///   refusée (pire gonflement 4 096 × la taille brute).
/// - L10 : des XObjects de formulaire déclarés dans des ressources
///   partagées, mais non dessinés par la page, étaient comptés pour chaque
///   page.
///
/// Les PDF sont construits ici, en mémoire, avec du contenu synthétique
/// (jamais versionnés en binaire).

const _mio = 1 << 20;

/// Budget de lexèmes du document levé (P2-602).
const _sansBudgetDocument = 1 << 40;

/// PDF dont les objets sont numérotés dans l'ordre à partir de 1.
Uint8List _pdf(List<String> objects, List<List<int>?> streams) {
  final out = BytesBuilder();
  final offsets = <int>[];
  out.add(latin1.encode('%PDF-1.7\n%\xe2\xe3\xcf\xd3\n'));
  for (var i = 0; i < objects.length; i++) {
    offsets.add(out.length);
    out.add(latin1.encode('${i + 1} 0 obj\n${objects[i]}'));
    final s = streams[i];
    if (s != null) {
      out.add(latin1.encode('\nstream\n'));
      out.add(s);
      out.add(latin1.encode('\nendstream'));
    }
    out.add(latin1.encode('\nendobj\n'));
  }
  final xref = out.length;
  final sb =
      StringBuffer('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    sb.write('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  sb.write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n');
  out.add(latin1.encode(sb.toString()));
  return out.takeBytes();
}

/// Police standard déclarée en ligne (aucun fichier de police).
const _police =
    '/Font << /F1 << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> >>';

/// Flux de contenu de texte d'au moins [octets] octets, lignes synthétiques.
Uint8List _texte(int octets, {String prefixe = ''}) {
  final sb = StringBuffer('${prefixe}BT /F1 9 Tf 40 800 Td 11 TL\n');
  var i = 0;
  while (sb.length < octets) {
    sb.write('(Ligne de texte synthetique numero $i pour la page.) Tj T*\n');
    i++;
  }
  sb.write('ET\n');
  return latin1.encode(sb.toString());
}

/// Flux de contenu de [octets] octets dans un commentaire `%`.
Uint8List _commentaire(int octets) => Uint8List(octets)
  ..fillRange(0, octets, 0x61)
  ..[0] = 0x25;

/// Tracé vectoriel de [octets] octets environ (aucun texte).
Uint8List _trace(int octets) {
  const motif = '10 10 m 20 20 l S\n';
  final sb = StringBuffer();
  while (sb.length < octets) {
    sb.write(motif);
  }
  return latin1.encode(sb.toString());
}

Uint8List _zlib(List<int> data) => Uint8List.fromList(zlib.encode(data));

/// Suite de (code, largeur en bits) écrite MSB d'abord, complétée par des
/// zéros jusqu'à l'octet.
Uint8List _bits(Iterable<(int, int)> codes) {
  final out = BytesBuilder();
  var acc = 0;
  var bits = 0;
  for (final (code, width) in codes) {
    acc = (acc << width) | code;
    bits += width;
    while (bits >= 8) {
      bits -= 8;
      out.addByte((acc >> bits) & 0xFF);
    }
    acc &= (1 << bits) - 1;
  }
  if (bits > 0) out.addByte((acc << (8 - bits)) & 0xFF);
  return out.takeBytes();
}

/// Largeur de chaque code de [codes] telle que la voit un lecteur LZW de
/// `pdf_cos` réglé sur [earlyChange], à partir d'une table vide.
List<(int, int)> _largeurs(List<int> codes, {int earlyChange = 1}) {
  final out = <(int, int)>[];
  var width = 9;
  var table = 0; // entrées ajoutées au-delà de 257
  var precedent = false;
  for (final code in codes) {
    out.add((code, width));
    if (code == 256) {
      table = 0;
      width = 9;
      precedent = false;
      continue;
    }
    if (precedent && 258 + table <= 4095) table++;
    precedent = true;
    if (width < 12 && 258 + table + earlyChange > (1 << width)) width++;
  }
  return out;
}

/// Écrit une suite de codes LZW comme les lit `pdf_cos` (MSB d'abord,
/// `/EarlyChange` [earlyChange], 1 par défaut), en suivant la taille de
/// table du décodeur.
Uint8List _lzwCodes(List<int> codes, {int earlyChange = 1}) =>
    _bits(_largeurs(codes, earlyChange: earlyChange));

/// [data] en LZW sans compression : un code littéral par octet, remise à
/// zéro de la table de temps en temps. Plus gros que l'original, comme un
/// vieux PDF mal compressé.
Uint8List _lzwLitteral(List<int> data, {int earlyChange = 1}) => _lzwCodes([
      for (var i = 0; i < data.length; i++) ...[
        if (i % 3000 == 0) 256,
        data[i],
      ],
      257,
    ], earlyChange: earlyChange);

/// Bombe LZW : une suite de `a` dont chaque code allonge la précédente
/// d'un octet, puis le code le plus long répété [repetitions] fois.
Uint8List _lzwBombe(int repetitions) => _lzwCodes([
      97,
      for (var c = 258; c <= 4095; c++) c,
      for (var i = 0; i < repetitions; i++) 4095,
      257,
    ]);

/// Flux LZW qui ne se lit pas de la même façon selon `/EarlyChange`
/// (sonde sur #803, cas H25).
///
/// Les 255 octets de [prefixe] sont écrits en codes littéraux de 9 bits :
/// la table compte alors 254 entrées et un lecteur `/EarlyChange 1` passe à
/// 10 bits, quand un lecteur `/EarlyChange 0` lit encore un code de 9 bits.
/// Les mêmes bits se lisent ensuite :
///
/// - avec `/EarlyChange 0` : les littéraux [c0] (≤ 127, 9 bits) et [x1]
///   (10 bits), puis 257, fin du flux. Sortie : [prefixe], [c0], [x1] ;
/// - avec `/EarlyChange 1` (décalés d'un bit) : les littéraux `2 × c0` et
///   `2 × x1`, le code 514 (défini à cet instant), une remise à zéro de la
///   table, puis [queue] (bombe).
Uint8List _lzwDivergent(List<int> prefixe, int c0, int x1, List<int> queue) {
  assert(prefixe.length == 255 && c0 <= 127 && x1 <= 255);
  return _bits([
    for (final b in prefixe) (b, 9),
    (c0, 9),
    (x1, 10),
    (257, 10),
    (0, 1), // dernier bit du code 514 lu en /EarlyChange 1
    (256, 10), // remise à zéro, lue seulement en /EarlyChange 1
    ..._largeurs(queue),
  ]);
}

/// Codes d'une bombe LZW `a…a` de 7,4 Mio plus [repetitions] × 3 839
/// octets, terminée par 257.
List<int> _codesBombe(int repetitions) => [
      97,
      for (var c = 258; c <= 4095; c++) c,
      for (var i = 0; i < repetitions; i++) 4095,
      257,
    ];

/// Contenu de texte d'exactement [octets] octets, chaîne de texte complétée
/// de mots.
List<int> _texteExact(int octets, String phrase) {
  const debut = 'BT /F1 9 Tf 40 800 Td (';
  const fin = ') Tj ET\n';
  final remplissage = octets - debut.length - fin.length - phrase.length;
  assert(remplissage >= 0);
  final mots = ' mots de remplissage' * (1 + remplissage ~/ 20);
  return latin1.encode('$debut$phrase${mots.substring(0, remplissage)}$fin');
}

/// [lignes] préfixées chacune de l'octet de filtre PNG 0 (aucun) : ce que
/// lit un prédicteur PNG (`/Predictor` 10 à 15) avec `/Columns 1`.
List<int> _lignesPng(List<int> lignes) => [
      for (final b in lignes) ...[0, b]
    ];

/// Inverse du prédicteur TIFF 2 sur une seule ligne d'octets (`/Colors 1`,
/// `/BitsPerComponent 8`, `/Columns` = longueur) : écart avec l'octet
/// précédent.
Uint8List _tiffInverse(List<int> data) => Uint8List.fromList([
      for (var i = 0; i < data.length; i++)
        (data[i] - (i == 0 ? 0 : data[i - 1])) & 0xFF
    ]);

/// Exécute [ingestPdf] sur [pdf] dans un isolat tué après [delai] : une
/// boucle sans fin de la bibliothèque ne bloque pas la suite de tests.
/// Renvoie le code de refus, `'texte'` ou `'délai dépassé'`.
Future<String> _codeSousDelai(Uint8List pdf,
    {Duration delai = const Duration(seconds: 20)}) async {
  final port = ReceivePort();
  final isolat = await Isolate.spawn((List<Object> m) {
    final r = ingestPdf(m[0] as Uint8List);
    (m[1] as SendPort).send(r is IngestRefused ? r.code : 'texte');
  }, [pdf, port.sendPort]);
  try {
    return await port.first.timeout(delai) as String;
  } on TimeoutException {
    return 'délai dépassé';
  } finally {
    isolat.kill(priority: Isolate.immediate);
    port.close();
  }
}

/// Page de texte unique dont le contenu est [contenu] avec le filtre
/// [filtre] (chaîne PDF, vide si aucun) et les paramètres [params].
Uint8List _pageUnique(List<int> contenu,
        {String filtre = '', String params = ''}) =>
    _pdf([
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Contents 4 0 R /Resources << $_police >> >>',
      '<< /Length ${contenu.length} $filtre $params >>',
    ], [
      null,
      null,
      null,
      contenu,
    ]);

/// Page dont `/Contents` cite [fois] fois le même flux Flate de [octets]
/// octets décodés.
Uint8List _contenuRepete(int octets, int fois) {
  final flux = _zlib(_commentaire(octets));
  return _pdf([
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents [${List.filled(fois, '4 0 R').join(' ')}] >>',
    '<< /Length ${flux.length} /Filter /FlateDecode >>',
  ], [
    null,
    null,
    null,
    flux,
  ]);
}

/// [pages] pages de texte qui partagent un même dictionnaire de ressources
/// déclarant [pages] XObjects de formulaire de [octetsForm] octets décodés ;
/// la page `i` ne dessine que le formulaire `Fm<i>`.
Uint8List _ressourcesPartagees(int pages, int octetsForm) {
  // 1 catalogue, 2 arbre, 3 ressources, puis pages, contenus, formulaires.
  final form = _zlib(_trace(octetsForm));
  final objets = <String>[];
  final flux = <List<int>?>[];
  final premierePage = 4;
  final premierContenu = premierePage + pages;
  final premierForm = premierContenu + pages;
  objets.add('<< /Type /Catalog /Pages 2 0 R >>');
  flux.add(null);
  objets.add('<< /Type /Pages /Kids [${[
    for (var i = 0; i < pages; i++) '${premierePage + i} 0 R'
  ].join(' ')}] /Count $pages >>');
  flux.add(null);
  objets.add('<< $_police /XObject << ${[
    for (var i = 0; i < pages; i++) '/Fm$i ${premierForm + i} 0 R'
  ].join(' ')} >> >>');
  flux.add(null);
  for (var i = 0; i < pages; i++) {
    objets.add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents ${premierContenu + i} 0 R /Resources 3 0 R >>');
    flux.add(null);
  }
  for (var i = 0; i < pages; i++) {
    final c = _zlib(_texte(2000, prefixe: 'q /Fm$i Do Q\n'));
    objets.add('<< /Length ${c.length} /Filter /FlateDecode >>');
    flux.add(c);
  }
  for (var i = 0; i < pages; i++) {
    objets.add('<< /Type /XObject /Subtype /Form /BBox [0 0 100 100] '
        '/Length ${form.length} /Filter /FlateDecode >>');
    flux.add(form);
  }
  return _pdf(objets, flux);
}

/// Page de texte qui dessine, par le contenu [dessin], un formulaire `Fx1`
/// dont le contenu décode à [octetsBombe] octets. Si [relais] est vrai,
/// `Fx1` est un formulaire sans `/Resources` qui dessine à son tour `Fx2`,
/// la bombe, trouvée dans les ressources de la page (héritage).
Uint8List _pageAvecForm(List<String> dessin, int octetsBombe,
    {bool relais = false}) {
  final bombe = _zlib(_commentaire(octetsBombe));
  final contenus = [for (final d in dessin) _zlib(_texte(2000, prefixe: d))];
  final n = contenus.length;
  final refsContenu = [for (var i = 0; i < n; i++) '${4 + i} 0 R'];
  final objets = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents [${refsContenu.join(' ')}] '
        '/Resources << $_police /XObject << /Fx1 ${4 + n} 0 R '
        '${relais ? '/Fx2 ${5 + n} 0 R' : ''} >> >> >>',
    for (final c in contenus) '<< /Length ${c.length} /Filter /FlateDecode >>',
  ];
  final flux = <List<int>?>[null, null, null, ...contenus];
  if (relais) {
    final r = latin1.encode('q /Fx2 Do Q\n');
    objets.add('<< /Type /XObject /Subtype /Form /BBox [0 0 10 10] '
        '/Length ${r.length} >>');
    flux.add(r);
  }
  objets.add('<< /Type /XObject /Subtype /Form /BBox [0 0 10 10] '
      '/Length ${bombe.length} /Filter /FlateDecode >>');
  flux.add(bombe);
  return _pdf(objets, flux);
}

String? _code(IngestResult r) => r is IngestRefused ? r.code : null;

String _texteLu(IngestResult r) {
  expect(r, isA<IngestedText>(), reason: 'refus : ${_code(r)}');
  return (r as IngestedText).text;
}

void main() {
  group('H08 : flux de contenu cité plusieurs fois', () {
    test('40 citations d\'un flux de 1 Mio, plafond de page de 8 Mio : refus',
        () {
      final r = ingestPdf(_contenuRepete(_mio, 40),
          source:
              const PdfGraphicsTextSource(maxDecodedBytesPerPage: 8 * _mio));
      expect(_code(r), pdfRefusalTooLarge);
    });

    test('cas de la sonde : 40 citations d\'un flux de 16 Mio, refus', () {
      final r = ingestPdf(_contenuRepete(16 * _mio, 40));
      expect(_code(r), pdfRefusalTooLarge);
    });

    test('témoin : 2 citations d\'un flux de 1 Mio, sous le plafond', () {
      final r = ingestPdf(_contenuRepete(_mio, 2),
          source:
              const PdfGraphicsTextSource(maxDecodedBytesPerPage: 8 * _mio));
      expect(_code(r), pdfRefusalNoText);
    });
  });

  group('H21 à H23 : CCITTFaxDecode dans un flux de contenu', () {
    final seize = Uint8List(16);
    test('/Rows déclaré, 8 000 × 40 000 (40 Mo remplis) : refus', () {
      final r = ingestPdf(_pageUnique(seize,
          filtre: '/Filter /CCITTFaxDecode',
          params: '/DecodeParms << /K -1 /Columns 8000 /Rows 40000 >>'));
      expect(_code(r), pdfRefusalTooLarge);
    });

    test('cas de la sonde H21 : 8 000 × 400 000, refus sans décoder', () {
      final chrono = Stopwatch()..start();
      final r = ingestPdf(_pageUnique(seize,
          filtre: '/Filter /CCITTFaxDecode',
          params: '/DecodeParms << /K -1 /Columns 8000 /Rows 400000 >>'));
      expect(_code(r), pdfRefusalTooLarge);
      expect(chrono.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('H22 : sans /Rows, une ligne par bit : refus', () {
      final uns = Uint8List(1024)..fillRange(0, 1024, 0xFF);
      final r = ingestPdf(_pageUnique(uns,
          filtre: '/Filter /CCITTFaxDecode',
          params: '/DecodeParms << /K -1 /Columns 8000 >>'));
      expect(_code(r), pdfRefusalTooLarge);
    });

    test('H23 : [/FlateDecode /CCITTFaxDecode] sans paramètres : refus', () {
      final uns = Uint8List(4096)..fillRange(0, 4096, 0xFF);
      final r = ingestPdf(_pageUnique(_zlib(uns),
          filtre: '/Filter [/FlateDecode /CCITTFaxDecode]'));
      expect(_code(r), pdfRefusalTooLarge);
    });

    test('/Columns 0 et /Rows immense : refus (boucle sans fin évitée)', () {
      final r = ingestPdf(_pageUnique(seize,
          filtre: '/Filter /CCF',
          params: '/DecodeParms << /K -1 /Columns 0 /Rows 1099511627776 >>'));
      expect(_code(r), pdfRefusalTooLarge);
    });

    // Choix de P2-455 : CCITT n'a pas de sens dans un flux de contenu ;
    // même petit et borné par /Rows, il est refusé plutôt qu'estimé.
    test('petit flux CCITT borné par /Rows : refusé aussi, avec motif', () {
      final r = ingestPdf(_pageUnique(seize,
          filtre: '/Filter /CCITTFaxDecode',
          params: '/DecodeParms << /K -1 /Columns 80 /Rows 10 >>'));
      expect(_code(r), pdfRefusalTooLarge);
      expect((r as IngestRefused).reason, isNot(contains('CCITT')));
    });

    test('image CCITT dans les ressources, non dessinée : page lue', () {
      final pdf = _pdf([
        '<< /Type /Catalog /Pages 2 0 R >>',
        '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
            '/Contents 4 0 R /Resources << $_police '
            '/XObject << /Im1 5 0 R >> >> >>',
        '<< /Length ${_texte(2000).length} >>',
        '<< /Type /XObject /Subtype /Image /Width 80 /Height 10 '
            '/ImageMask true /Length 16 /Filter /CCITTFaxDecode '
            '/DecodeParms << /K -1 /Columns 80 /Rows 10 >> >>',
      ], [
        null,
        null,
        null,
        _texte(2000),
        seize,
      ]);
      expect(_texteLu(ingestPdf(pdf)), contains('synthetique numero 3 pour'));
    });
  });

  group('L16 et bombes : LZWDecode', () {
    test('le codeur de test produit ce que décode pdf_cos', () {
      final texte = _texte(10000);
      expect(const LzwFilter().decode(_lzwLitteral(texte), null), texte);
      final bombe = const LzwFilter().decode(_lzwBombe(3), null);
      expect(bombe.every((b) => b == 0x61), isTrue);
      expect(bombe.length, 1 + (2 + 3839) * 3838 ~/ 2 + 3 * 3839);
    });

    test('page de texte LZW de plus de 8 Kio bruts (~140 Kio) : lue', () {
      final texte = _texte(140 * 1024);
      final brut = _lzwLitteral(texte);
      expect(brut.length, greaterThan(8 * 1024));
      final r = ingestPdf(_pageUnique(brut, filtre: '/Filter /LZWDecode'));
      expect(_texteLu(r), contains('synthetique numero 1000 pour'));
    });

    test('bombe LZW de plus de 32 Mio décodés : refus', () {
      final brut = _lzwBombe(8000);
      expect(brut.length, lessThan(32 * 1024));
      final r = ingestPdf(_pageUnique(brut, filtre: '/Filter /LZWDecode'));
      expect(_code(r), pdfRefusalTooLarge);
    });

    test('bombe LZW sous Flate : refus', () {
      final r = ingestPdf(_pageUnique(_zlib(_lzwBombe(8000)),
          filtre: '/Filter [/FlateDecode /LZWDecode]'));
      expect(_code(r), pdfRefusalTooLarge);
    });
  });

  group('L10 : ressources partagées, seuls les formulaires dessinés comptent',
      () {
    // Ces cas jugent la mesure en octets : le budget de lexèmes du
    // document (P2-602), qu'ils dépassent (environ 408 000 lexèmes de tracé
    // par page), est levé ici ; son refus est vérifié à part ci-dessous.
    test('10 pages, 10 formulaires de 1 Mio déclarés, un dessiné par page', () {
      final r = ingestPdf(_ressourcesPartagees(10, _mio),
          source: const PdfGraphicsTextSource(
              maxDecodedBytesPerPage: 4 * _mio,
              maxTokensPerDocument: _sansBudgetDocument));
      expect(_texteLu(r), contains('synthetique numero 3 pour'));
    });

    test('cas de la sonde : 40 pages, 40 formulaires de 1 Mio', () {
      final r = ingestPdf(_ressourcesPartagees(40, _mio),
          source: const PdfGraphicsTextSource(
              maxTokensPerDocument: _sansBudgetDocument));
      expect(_texteLu(r), contains('synthetique numero 3 pour'));
    });

    test('le plafond total compte chaque formulaire une fois', () {
      final r = ingestPdf(_ressourcesPartagees(10, _mio),
          source: const PdfGraphicsTextSource(
              maxDecodedBytesPerPage: 4 * _mio,
              maxDecodedBytesTotal: 6 * _mio,
              maxTokensPerDocument: _sansBudgetDocument));
      expect(_code(r), pdfRefusalTooLarge);
    });

    // P2-602 : avec les budgets par défaut, le cas de la sonde (40 pages
    // d'environ 408 000 lexèmes, 16 millions en tout) dépasse le budget du
    // document à la 8e page (reprise 1 de #999 : 2 000 000 + 150 000 par
    // page) : refus motivé, écart toléré par la décision 100 et listé dans
    // la PR.
    test('budgets par défaut : 40 pages refusées plafond_operateurs', () {
      expect(_code(ingestPdf(_ressourcesPartagees(40, _mio))),
          pdfRefusalTooManyOperators);
    });

    // Un formulaire dessiné reste compté, quelle que soit l'écriture de son
    // appel : sinon la bombe passerait sous la mesure.
    for (final (nom, dessin, relais) in [
      ('appel direct', ['q /Fx1 Do Q\n'], false),
      ('nom échappé #31', ['q /Fx#31 Do Q\n'], false),
      ('commentaire avant Do', ['q /Fx1 % note\nDo Q\n'], false),
      ('nom et Do dans deux flux de /Contents', ['q /Fx1\n', 'Do Q\n'], false),
      ('formulaire sans /Resources (héritage)', ['q /Fx1 Do Q\n'], true),
    ]) {
      test('bombe de 64 Mio dessinée ($nom) : refus', () {
        final r = ingestPdf(_pageAvecForm(dessin, 64 * _mio, relais: relais));
        expect(_code(r), pdfRefusalTooLarge);
      });
    }

    test('témoin : bombe déclarée mais jamais dessinée, page lue', () {
      final r = ingestPdf(_pageAvecForm(['q Q\n'], 64 * _mio));
      expect(_texteLu(r), contains('synthetique numero 3 pour'));
    });
  });

  group(
      'H25 (sonde sur #803) : estimation et décodage avec les mêmes '
      'paramètres de filtre', () {
    const source8 = PdfGraphicsTextSource(maxDecodedBytesPerPage: 8 * _mio);
    const marque = 'Texte synthetique lu en EarlyChange zero';
    final texte255 = _texteExact(255, marque);
    final texte127 = _texteExact(127, marque);

    test('le flux de test se lit autrement selon /EarlyChange', () {
      final flux = _lzwDivergent(texte255, 10, 10, _codesBombe(1000));
      final ec0 = const LzwFilter()
          .decode(flux, CosDictionary({'EarlyChange': const CosInteger(0)}));
      expect(ec0, [...texte255, 10, 10]);
      final ec1 = const LzwFilter().decode(flux, null);
      expect(ec1.length, greaterThan(8 * _mio));
    });

    // La bibliothèque lit 255 octets (/EarlyChange 0) ; la mesure, qui
    // décodait sans paramètres dès qu'un prédicteur était déclaré, lisait
    // la bombe (/EarlyChange 1) : 2,1 Go de pointe sur le cas de la sonde.
    for (final (nom, params, prefixe) in [
      (
        '/Predictor 2',
        '/Predictor 2 /Colors 1 /BitsPerComponent 8 /Columns 1',
        texte255
      ),
      for (var p = 10; p <= 15; p++)
        (
          '/Predictor $p',
          '/Predictor $p /Columns 1',
          [..._lignesPng(texte127), 0]
        ),
    ]) {
      test('/EarlyChange 0 $nom : lu comme le lira la bibliothèque', () {
        final flux = _lzwDivergent(prefixe, 32, 10, _codesBombe(1000));
        final r = ingestPdf(
            _pageUnique(flux,
                filtre: '/Filter /LZWDecode',
                params: '/DecodeParms << /EarlyChange 0 $params >>'),
            source: source8);
        expect(_texteLu(r), contains(marque));
      });
    }

    test('/EarlyChange 0 sans prédicteur (H25b) : lu', () {
      final flux = _lzwDivergent(texte255, 10, 10, _codesBombe(1000));
      final r = ingestPdf(
          _pageUnique(flux,
              filtre: '/Filter /LZWDecode',
              params: '/DecodeParms << /EarlyChange 0 >>'),
          source: source8);
      expect(_texteLu(r), contains(marque));
    });

    test('/EarlyChange 1 /Predictor 2 : la bombe est refusée', () {
      final flux = _lzwDivergent(texte255, 10, 10, _codesBombe(1000));
      final r = ingestPdf(
          _pageUnique(flux,
              filtre: '/Filter /LZWDecode',
              params: '/DecodeParms << /EarlyChange 1 /Predictor 2 >>'),
          source: source8);
      expect(_code(r), pdfRefusalTooLarge);
    });

    for (final (nom, filtre, encode) in [
      ('[/FlateDecode /LZWDecode]', '[/FlateDecode /LZWDecode]', _zlib),
      (
        '[/ASCIIHexDecode /LZWDecode]',
        '[/ASCIIHexDecode /LZWDecode]',
        (List<int> d) => latin1.encode('${[
              for (final b in d) b.toRadixString(16).padLeft(2, '0')
            ].join()}>')
      ),
    ]) {
      test('chaîne $nom, /EarlyChange 0 /Predictor 2 sur LZW : lu', () {
        final flux = _lzwDivergent(texte255, 10, 10, _codesBombe(1000));
        final r = ingestPdf(
            _pageUnique(encode(flux),
                filtre: '/Filter $filtre',
                params: '/DecodeParms [null << /EarlyChange 0 '
                    '/Predictor 2 /Columns 1 >>]'),
            source: source8);
        expect(_texteLu(r), contains(marque));
      });
    }

    // Prédicteur sur le filtre antérieur : la bibliothèque passe au LZW la
    // sortie du prédicteur ; la mesure lui passait la sortie brute de Flate.
    for (final (nom, prefixeLigne, predicteur) in [
      ('TIFF 2', <int>[], 2),
      ('PNG 11 (Sub)', <int>[1], 11),
    ]) {
      test('prédicteur $nom sur Flate devant LZW, bombe de 11 Mio : refus', () {
        final bombe = _lzwCodes(_codesBombe(1000));
        final brut = _zlib([...prefixeLigne, ..._tiffInverse(bombe)]);
        final r = ingestPdf(
            _pageUnique(brut,
                filtre: '/Filter [/FlateDecode /LZWDecode]',
                params: '/DecodeParms [<< /Predictor $predicteur '
                    '/Columns ${bombe.length} >> null]'),
            source: source8);
        expect(_code(r), pdfRefusalTooLarge);
      });
    }

    // Paramètres que la mesure ne sait pas borner : refus à motif fixe,
    // jamais un décodage laissé à la bibliothèque (avec /Colors 0 ou
    // /Columns ≤ 0, son prédicteur TIFF tourne sans fin). Motif dédié depuis
    // P2-460 ; une ligne plus longue que le plafond reste `plafond_taille`.
    for (final (params, motif) in [
      ('/Predictor 2 /Colors 0', pdfRefusalUnsupportedFilter),
      ('/Predictor 2 /Columns 0', pdfRefusalUnsupportedFilter),
      ('/Predictor 2 /Columns -5', pdfRefusalUnsupportedFilter),
      ('/Predictor 12 /Columns -5', pdfRefusalUnsupportedFilter),
      ('/Predictor 7', pdfRefusalUnsupportedFilter),
      ('/Predictor 16', pdfRefusalUnsupportedFilter),
      ('/Predictor 12 /BitsPerComponent 3', pdfRefusalUnsupportedFilter),
      ('/Predictor 2 /BitsPerComponent 4', pdfRefusalUnsupportedFilter),
      ('/Predictor 12 /Colors 33', pdfRefusalUnsupportedFilter),
      ('/Predictor 12 /Columns 1099511627776', pdfRefusalTooLarge),
    ]) {
      test('Flate et LZW, $params : refus à motif fixe', () async {
        for (final (filtre, brut) in [
          ('/FlateDecode', _zlib(_texte(2000))),
          ('/LZWDecode', _lzwLitteral(_texte(2000))),
        ]) {
          final code = await _codeSousDelai(_pageUnique(brut,
              filtre: '/Filter $filtre', params: '/DecodeParms << $params >>'));
          expect(code, motif, reason: filtre);
        }
      });
    }

    test('paramètres pris en charge : texte lu', () async {
      final png = _lignesPng(_texte(2000));
      for (final (filtre, brut, params) in [
        ('/FlateDecode', _zlib(_texte(2000)), '/Predictor 1 /Columns 0'),
        ('/FlateDecode', _zlib(_texte(2000)), '/Predictor 2 /Columns 1'),
        ('/FlateDecode', _zlib(png), '/Predictor 12 /Columns 1'),
        ('/LZWDecode', _lzwLitteral(png), '/Predictor 15 /Columns 1'),
      ]) {
        final r = ingestPdf(_pageUnique(brut,
            filtre: '/Filter $filtre', params: '/DecodeParms << $params >>'));
        expect(_texteLu(r), contains('synthetique numero 3 pour'),
            reason: '$filtre $params');
      }
    });

    // Sur des flux pris au hasard (graine fixe), la mesure rend les octets
    // et la taille que rendra la bibliothèque, prédicteur compris.
    test('mesure et bibliothèque rendent les mêmes octets (graine 42)', () {
      final hasard = Random(42);
      List<int> octets(int n) =>
          [for (var i = 0; i < n; i++) hasard.nextInt(256)];
      for (var essai = 0; essai < 200; essai++) {
        final colors = 1 + hasard.nextInt(3);
        final columns = 1 + hasard.nextInt(40);
        final lignes = 1 + hasard.nextInt(30);
        final predicteur = [1, 2, 10, 11, 12, 13, 14, 15][hasard.nextInt(8)];
        final bpc = predicteur == 2
            ? [8, 16][hasard.nextInt(2)]
            : [1, 2, 4, 8, 16][hasard.nextInt(5)];
        final parLigne = (colors * bpc * columns + 7) ~/ 8;
        final data = <int>[
          for (var l = 0; l < lignes; l++) ...[
            if (predicteur >= 10) hasard.nextInt(5),
            ...octets(parLigne),
          ],
          // ligne incomplète en fin de flux, ignorée par le prédicteur
          ...octets(hasard.nextInt(parLigne)),
        ];
        final early = hasard.nextInt(2);
        final dp = CosDictionary({
          'Predictor': CosInteger(predicteur),
          'Colors': CosInteger(colors),
          'BitsPerComponent': CosInteger(bpc),
          'Columns': CosInteger(columns),
          'EarlyChange': CosInteger(early),
        });
        final (filtre, brut, dps) = switch (essai % 4) {
          0 => (
              CosName('FlateDecode') as CosObject,
              _zlib(data),
              dp as CosObject
            ),
          1 => (
              const CosName('LZWDecode'),
              _lzwLitteral(data, earlyChange: early),
              dp
            ),
          2 => (
              CosArray([const CosName('FlateDecode'), const CosName('LZW')]),
              _zlib(_lzwLitteral(data, earlyChange: early)),
              CosArray([CosNull.instance, dp])
            ),
          _ => (
              CosArray([const CosName('LZW'), const CosName('Fl')]),
              _lzwLitteral(_zlib(data)),
              CosArray([CosNull.instance, dp])
            ),
        };
        CosStream flux() => CosStream(
            CosDictionary({'Filter': filtre, 'DecodeParms': dps}),
            Uint8List.fromList(brut));
        final attendu = decodeStream(flux());
        final mesure = decodeBounded(flux(), 64 * _mio);
        expect(mesure.size, attendu.length, reason: 'essai $essai');
        expect(mesure.bytes, attendu, reason: 'essai $essai');
      }
    });
  });
}
