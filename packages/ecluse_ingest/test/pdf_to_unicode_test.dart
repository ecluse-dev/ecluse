import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

/// P2-459 : la table `/ToUnicode` d'une police est décodée par la
/// bibliothèque hors de la mesure posée par P2-430 et P2-455.
///
/// Sonde sur #803 (2e passage), cas P1 : un `/ToUnicode` en `FlateDecode`
/// avec `/DecodeParms << /Predictor 2 /Colors 0 >>` fait tourner sans fin le
/// prédicteur TIFF de `pdf_cos` (ligne de 0 octet). Le plafond de durée ne
/// joue pas : il n'est vérifié qu'entre deux pages, et l'extraction d'une
/// page est synchrone.
///
/// Chaque cas s'exécute dans un isolat tué après un délai explicite : sur un
/// arbre qui boucle, le test échoue par dépassement, il ne bloque jamais la
/// CI. Les PDF sont construits en mémoire, contenu synthétique.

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

Uint8List _zlib(List<int> data) => Uint8List.fromList(zlib.encode(data));

const _phrase = 'Ligne de texte synthetique pour la page';

/// Contenu de page qui affiche [_phrase] avec la police `/F1`.
final List<int> _contenu =
    latin1.encode('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n');

/// CMap `/ToUnicode` identité sur l'ASCII imprimable.
final List<int> _cmapIdentite = latin1.encode('''
/CIDInit /ProcSet findresource begin
12 dict begin
begincmap
/CMapName /Synthetique def
/CMapType 2 def
1 begincodespacerange
<00> <FF>
endcodespacerange
1 beginbfrange
<20> <7E> <0020>
endbfrange
endcmap
CMapName currentdict /CMap defineresource pop
end
end
''');

/// Police Type1 standard dont `/ToUnicode` est l'objet [ref].
String _police(int ref) => '<< /Type /Font /Subtype /Type1 '
    '/BaseFont /Helvetica /ToUnicode $ref 0 R >>';

/// Page unique : police `/F1` portant un `/ToUnicode` de dictionnaire
/// [dictToUnicode] et d'octets [toUnicode].
Uint8List _pagePolice(String dictToUnicode, List<int> toUnicode) => _pdf([
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>',
      '<< /Length ${_contenu.length} >>',
      _police(6),
      '<< /Length ${toUnicode.length} $dictToUnicode >>',
    ], [
      null,
      null,
      null,
      _contenu,
      null,
      toUnicode,
    ]);

/// Page qui dessine un formulaire `/Fx` ; la police `/F1` (et son
/// `/ToUnicode`) n'est déclarée que dans les ressources du formulaire.
Uint8List _pageFormulaire(String dictToUnicode, List<int> toUnicode) {
  final page = latin1.encode('q /Fx Do Q\n');
  return _pdf([
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents 4 0 R /Resources << /XObject << /Fx 5 0 R >> >> >>',
    '<< /Length ${page.length} >>',
    '<< /Type /XObject /Subtype /Form /BBox [0 0 595 842] '
        '/Resources << /Font << /F1 6 0 R >> >> /Length ${_contenu.length} >>',
    _police(7),
    '<< /Length ${toUnicode.length} $dictToUnicode >>',
  ], [
    null,
    null,
    null,
    page,
    _contenu,
    null,
    toUnicode,
  ]);
}

/// Document de [pages] pages qui partagent un même objet `/ToUnicode`
/// (P2-459, sonde sur #808). Avec [policeParPage], chaque page a sa police
/// `/F1`, et toutes les polices citent la même table (cas H22) ; sinon deux
/// polices `/F1` et `/F2`, citées par toutes les pages, la partagent (cas
/// L11). Le contenu de page est un seul objet, cité par toutes les pages.
Uint8List _pagesPartagees(
    {required int pages,
    required bool policeParPage,
    required String dictToUnicode,
    required List<int> toUnicode}) {
  final contenu = latin1.encode(policeParPage
      ? 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n'
      : 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj '
          '/F2 12 Tf 0 -20 Td ($_phrase) Tj ET\n');
  // 1 catalogue, 2 arbre des pages, 3 contenu, 4 /ToUnicode, 5 et 6 les
  // polices partagées, puis les pages (et leur police si [policeParPage]).
  final objets = <String>[];
  final flux = <List<int>?>[];
  final premiere = 7;
  final pas = policeParPage ? 2 : 1;
  final kids = [for (var i = 0; i < pages; i++) '${premiere + i * pas} 0 R'];
  objets
    ..add('<< /Type /Catalog /Pages 2 0 R >>')
    ..add('<< /Type /Pages /Kids [${kids.join(' ')}] /Count $pages >>')
    ..add('<< /Length ${contenu.length} >>')
    ..add('<< /Length ${toUnicode.length} $dictToUnicode >>')
    ..add(_police(4))
    ..add(_police(4));
  flux.addAll([null, null, contenu, toUnicode, null, null]);
  for (var i = 0; i < pages; i++) {
    final numero = premiere + i * pas;
    final polices =
        policeParPage ? '/F1 ${numero + 1} 0 R' : '/F1 5 0 R /F2 6 0 R';
    objets.add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents 3 0 R /Resources << /Font << $polices >> >> >>');
    flux.add(null);
    if (policeParPage) {
      objets.add(_police(4));
      flux.add(null);
    }
  }
  return _pdf(objets, flux);
}

/// Construction C4096 de la sonde sur #808 (2e passage), reconstruite
/// d'après sa description : une première page cite [petites] polices, chacune
/// avec sa propre petite `/ToUnicode` non compressée (ce qui remplissait le
/// cache de 4 096 entrées), puis [pages] pages ont chacune leur police `/F1`,
/// toutes sur une même `/ToUnicode` de dictionnaire [dictToUnicode] et
/// d'octets [toUnicode] (cas H22). Sans [policeParPage], les pages citent
/// toutes les deux mêmes polices `/F1` et `/F2`, qui partagent la table : la
/// bibliothèque la décode alors une fois, et seule la mesure peut la
/// redécoder à chaque page (forme du cas L11).
Uint8List _cachePuisPartagee(
    {required int petites,
    required int pages,
    required String dictToUnicode,
    required List<int> toUnicode,
    bool policeParPage = true}) {
  // 1 catalogue, 2 arbre des pages, 3 contenu partagé, 4 /ToUnicode partagée,
  // 5 page 1, 6 son contenu, puis les polices de la page 1 et leur table,
  // puis les pages suivantes et leur police.
  final contenuPremiere = latin1.encode([
    'BT',
    for (var i = 0; i < petites; i++) '/G$i 12 Tf 40 800 Td ($_phrase) Tj',
    'ET',
    '',
  ].join('\n'));
  final contenu = policeParPage
      ? _contenu
      : latin1.encode('BT /F1 12 Tf 40 800 Td ($_phrase) Tj '
          '/F2 12 Tf 0 -20 Td ($_phrase) Tj ET\n');
  final objets = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '', // arbre des pages, rempli à la fin
    '<< /Length ${contenu.length} >>',
    '<< /Length ${toUnicode.length} $dictToUnicode >>',
    '', // page 1, remplie quand ses polices sont numérotées
    '<< /Length ${contenuPremiere.length} >>',
  ];
  final flux = <List<int>?>[
    null,
    null,
    contenu,
    toUnicode,
    null,
    contenuPremiere,
  ];
  final polices = StringBuffer();
  for (var i = 0; i < petites; i++) {
    final police = objets.length + 1;
    objets
      ..add(_police(police + 1))
      ..add('<< /Length ${_cmapIdentite.length} >>');
    flux
      ..add(null)
      ..add(_cmapIdentite);
    polices.write('/G$i $police 0 R ');
  }
  objets[4] = '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
      '/Contents 6 0 R /Resources << /Font << $polices>> >> >>';
  final kids = ['5 0 R'];
  final partagees = objets.length + 1;
  if (!policeParPage) {
    objets
      ..add(_police(4))
      ..add(_police(4));
    flux
      ..add(null)
      ..add(null);
  }
  for (var i = 0; i < pages; i++) {
    final page = objets.length + 1;
    kids.add('$page 0 R');
    final polices = policeParPage
        ? '/F1 ${page + 1} 0 R'
        : '/F1 $partagees 0 R /F2 ${partagees + 1} 0 R';
    objets.add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents 3 0 R /Resources << /Font << $polices >> >> >>');
    flux.add(null);
    if (policeParPage) {
      objets.add(_police(4));
      flux.add(null);
    }
  }
  objets[1] =
      '<< /Type /Pages /Kids [${kids.join(' ')}] /Count ${kids.length} >>';
  return _pdf(objets, flux);
}

/// Exécute [ingestPdf] sur [pdf] dans un isolat tué après [delai]. Renvoie
/// le code de refus (ou `'texte:<texte lu>'`) et la durée de l'ingestion
/// mesurée dans l'isolat, ou `'délai dépassé'`.
Future<(String, Duration)> _sousDelai(Uint8List pdf,
    {int maxPerPage = 32 * 1024 * 1024,
    Duration delai = const Duration(seconds: 10)}) async {
  final port = ReceivePort();
  final isolat = await Isolate.spawn((List<Object> m) {
    final chrono = Stopwatch()..start();
    final r = ingestPdf(m[0] as Uint8List,
        source: PdfGraphicsTextSource(
            maxDecodedBytesPerPage: m[2] as int,
            maxDecodedBytesTotal: 4 * (m[2] as int)));
    chrono.stop();
    (m[1] as SendPort).send([
      switch (r) {
        IngestRefused(:final code) => code,
        IngestedText(:final text) => 'texte:$text',
      },
      chrono.elapsedMicroseconds,
    ]);
  }, [pdf, port.sendPort, maxPerPage]);
  try {
    final m = await port.first.timeout(delai) as List;
    return (m[0] as String, Duration(microseconds: m[1] as int));
  } on TimeoutException {
    return ('délai dépassé', delai);
  } finally {
    isolat.kill(priority: Isolate.immediate);
    port.close();
  }
}

void main() {
  group('P2-459 : /ToUnicode mesuré avant la bibliothèque', () {
    // Cas P1 de la sonde : refus avec motif, en moins d'une seconde.
    test('P1 : /ToUnicode Flate /Predictor 2 /Colors 0, refus en < 1 s',
        () async {
      final (code, duree) = await _sousDelai(_pagePolice(
          '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Colors 0 >>',
          _zlib(_cmapIdentite)));
      expect(code, pdfRefusalUnsupportedFilter);
      expect(duree, lessThan(const Duration(seconds: 1)));
    }, timeout: const Timeout(Duration(seconds: 30)));

    // Les mêmes paramètres que ceux refusés pour un flux de contenu
    // (P2-455), sous les mêmes motifs (P2-460) : la liste est commune.
    for (final (params, motif) in [
      ('/Predictor 2 /Columns 0', pdfRefusalUnsupportedFilter),
      ('/Predictor 2 /Columns -5', pdfRefusalUnsupportedFilter),
      ('/Predictor 12 /Columns -5', pdfRefusalUnsupportedFilter),
      ('/Predictor 7', pdfRefusalUnsupportedFilter),
      ('/Predictor 12 /Columns 1099511627776', pdfRefusalTooLarge),
    ]) {
      test('/ToUnicode Flate, $params : refus à motif fixe', () async {
        final (code, _) = await _sousDelai(_pagePolice(
            '/Filter /FlateDecode /DecodeParms << $params >>',
            _zlib(_cmapIdentite)));
        expect(code, motif);
      }, timeout: const Timeout(Duration(seconds: 30)));
    }

    test('P1 dans un formulaire dessiné : refus en < 1 s', () async {
      final (code, duree) = await _sousDelai(_pageFormulaire(
          '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Colors 0 >>',
          _zlib(_cmapIdentite)));
      expect(code, pdfRefusalUnsupportedFilter);
      expect(duree, lessThan(const Duration(seconds: 1)));
    }, timeout: const Timeout(Duration(seconds: 30)));

    // Bombe de décompression dans un /ToUnicode : comptée dans le plafond
    // de la page, comme un flux de contenu.
    test('/ToUnicode de 8 Mio décodés, plafond de 1 Mio : refus', () async {
      final bombe = <int>[..._cmapIdentite, ...List.filled(8 << 20, 0x20)];
      final (code, _) = await _sousDelai(
          _pagePolice('/Filter /FlateDecode', _zlib(bombe)),
          maxPerPage: 1 << 20);
      expect(code, pdfRefusalTooLarge);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  // Sonde sur #808 : la même table /ToUnicode était redécodée pour la mesure
  // à chaque page qui la cite, alors que la bibliothèque la garde en cache.
  // Un PDF valide, lu en 4,3 s sur la base, était refusé en plafond_duree.
  group('P2-459 : /ToUnicode partagée mesurée une seule fois', () {
    // Cas H22 : 60 pages, une police par page, toutes sur une /ToUnicode
    // Flate de 26 Mio décodés (sous les plafonds de 32 Mio par page et de
    // 128 Mio par document). Plafond de durée par défaut (30 s).
    test('H22 : 60 pages, /ToUnicode de 26 Mio partagée : texte lu', () async {
      final table = <int>[..._cmapIdentite, ...List.filled(26 << 20, 0x20)];
      final (code, _) = await _sousDelai(
          _pagesPartagees(
              pages: 60,
              policeParPage: true,
              dictToUnicode: '/Filter /FlateDecode',
              toUnicode: _zlib(table)),
          delai: const Duration(seconds: 90));
      expect(code, startsWith('texte:'));
      expect(code, contains(_phrase));
    }, timeout: const Timeout(Duration(seconds: 120)));

    // 200 pages, deux polices citées par toutes les pages et partageant une
    // /ToUnicode de 4 Mio décodés (forme agrandie du cas L11). Mesurée une
    // fois : moins de 3 s ; redécodée par page : 800 Mio à décompresser.
    test('200 pages, /ToUnicode de 4 Mio partagée : lu en moins de 3 s',
        () async {
      final table = <int>[..._cmapIdentite, ...List.filled(4 << 20, 0x20)];
      final (code, duree) = await _sousDelai(
          _pagesPartagees(
              pages: 200,
              policeParPage: false,
              dictToUnicode: '/Filter /FlateDecode',
              toUnicode: _zlib(table)),
          delai: const Duration(seconds: 90));
      expect(code, startsWith('texte:'));
      expect(code, contains(_phrase));
      expect(duree, lessThan(const Duration(seconds: 3)));
    }, timeout: const Timeout(Duration(seconds: 120)));

    // Le cache ne relâche pas la mesure : une table partagée trop grande
    // pour la page reste refusée, dès la première page qui la cite.
    test('table partagée au-delà du plafond de page : refus', () async {
      final table = <int>[..._cmapIdentite, ...List.filled(2 << 20, 0x20)];
      final (code, _) = await _sousDelai(
          _pagesPartagees(
              pages: 20,
              policeParPage: true,
              dictToUnicode: '/Filter /FlateDecode',
              toUnicode: _zlib(table)),
          maxPerPage: 1 << 20);
      expect(code, pdfRefusalTooLarge);
    }, timeout: const Timeout(Duration(seconds: 30)));

    // P1 sur une table partagée par 200 pages : refus à la première page.
    test('P1 sur une /ToUnicode partagée par 200 pages : refus en < 1 s',
        () async {
      final (code, duree) = await _sousDelai(_pagesPartagees(
          pages: 200,
          policeParPage: true,
          dictToUnicode:
              '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Colors 0 >>',
          toUnicode: _zlib(_cmapIdentite)));
      expect(code, pdfRefusalUnsupportedFilter);
      expect(duree, lessThan(const Duration(seconds: 1)));
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  // P2-464, sonde sur #808 (2e passage), cas C4096 : le cache des tailles
  // de /ToUnicode était borné à 4 096 entrées. Une fois rempli par 4 096
  // petites tables distinctes, une table partagée de 26 Mio était de nouveau
  // redécodée à chaque page (H22) : un PDF valide, lu en 3,0 s sur la base,
  // était refusé en plafond_duree après 30 s.
  group('P2-464 : cache /ToUnicode borné par octets', () {
    final table = <int>[..._cmapIdentite, ...List.filled(26 << 20, 0x20)];

    // Cas de la sonde, reconstruits. Sur la machine de la sonde (2 cœurs),
    // C4096-40 et C4096-60 dépassaient tous deux le plafond de durée ; sur une
    // machine plus rapide, C4096-60 seul : le test chronométré qui suit
    // montre le défaut avec une marge qui ne dépend pas de la machine.
    for (final (petites, pages) in [(4096, 40), (4096, 60)]) {
      test(
          'C$petites-$pages : $petites petites tables, puis /ToUnicode de '
          '26 Mio partagée par $pages pages : texte lu', () async {
        final (code, _) = await _sousDelai(
            _cachePuisPartagee(
                petites: petites,
                pages: pages,
                dictToUnicode: '/Filter /FlateDecode',
                toUnicode: _zlib(table)),
            delai: const Duration(seconds: 90));
        expect(code, startsWith('texte:'));
        expect(code, contains(_phrase));
      }, timeout: const Timeout(Duration(seconds: 120)));
    }

    // 4 096 petites tables, puis 199 pages (plafond : 200 en tout) qui citent
    // deux polices partagées sur une table de 16 Mio : la bibliothèque la
    // décode une fois. Mesurée une fois, le document se lit en quelques
    // secondes ; redécodée à chaque page pour la mesure, 3,2 Gio à
    // décompresser (refus en plafond_duree avant P2-464).
    test('C4096, 199 pages, deux polices sur une table de 16 Mio : < 8 s',
        () async {
      final seize = <int>[..._cmapIdentite, ...List.filled(16 << 20, 0x20)];
      final (code, duree) = await _sousDelai(
          _cachePuisPartagee(
              petites: 4096,
              pages: 199,
              policeParPage: false,
              dictToUnicode: '/Filter /FlateDecode',
              toUnicode: _zlib(seize)),
          delai: const Duration(seconds: 90));
      expect(code, startsWith('texte:'));
      expect(code, contains(_phrase));
      expect(duree, lessThan(const Duration(seconds: 8)));
    }, timeout: const Timeout(Duration(seconds: 120)));

    // Le cache ne relâche pas la mesure, même après 5 000 tables : P1 sur la
    // table partagée reste refusé, à la première page qui la cite.
    test('C5000-P1 : P1 sur la table partagée après 5 000 tables : refus',
        () async {
      final (code, duree) = await _sousDelai(_cachePuisPartagee(
          petites: 5000,
          pages: 100,
          dictToUnicode:
              '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Colors 0 >>',
          toUnicode: _zlib(_cmapIdentite)));
      expect(code, pdfRefusalUnsupportedFilter);
      expect(duree, lessThan(const Duration(seconds: 3)));
    }, timeout: const Timeout(Duration(seconds: 30)));

    // Ni le plafond de page : une table partagée trop grande pour la page
    // reste refusée après saturation de l'ancien cache.
    test('C5000 : table partagée au-delà du plafond de page : refus', () async {
      // 5 000 petites tables : environ 1,3 Mio sur la page 1, sous le
      // plafond de 2 Mio ; la table partagée en fait 3.
      final grande = <int>[..._cmapIdentite, ...List.filled(3 << 20, 0x20)];
      final (code, _) = await _sousDelai(
          _cachePuisPartagee(
              petites: 5000,
              pages: 20,
              dictToUnicode: '/Filter /FlateDecode',
              toUnicode: _zlib(grande)),
          maxPerPage: 2 << 20);
      expect(code, pdfRefusalTooLarge);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  group('P2-459 : témoins, /ToUnicode légitimes lus', () {
    for (final (nom, dict, octets) in [
      ('sans filtre', '', _cmapIdentite),
      ('Flate', '/Filter /FlateDecode', _zlib(_cmapIdentite)),
      (
        'Flate, /Predictor 2 /Columns 1',
        '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Columns 1 >>',
        _zlib(_cmapIdentite) // une ligne d'un octet : inchangée
      ),
      (
        'Flate, /Predictor 12 /Columns 1',
        '/Filter /FlateDecode /DecodeParms << /Predictor 12 /Columns 1 >>',
        _zlib([
          for (final b in _cmapIdentite) ...[0, b]
        ])
      ),
    ]) {
      test('$nom : texte lu', () async {
        final (code, _) = await _sousDelai(_pagePolice(dict, octets));
        expect(code, 'texte:$_phrase');
        final (codeFormulaire, _) =
            await _sousDelai(_pageFormulaire(dict, octets));
        expect(codeFormulaire, 'texte:$_phrase');
      }, timeout: const Timeout(Duration(seconds: 30)));
    }
  });
}
