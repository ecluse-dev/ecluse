import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';
import 'support/travail.dart';

/// P2-529 (décision 103) : profil ICC de `/OutputIntents`
/// (`/DestOutputProfile`) décodé par la bibliothèque hors de toute mesure.
///
/// Sur `main` (9ba5dbe, compte rendu de l'agent C sur #882), un PDF d'une
/// page dont le profil de sortie est un flux Flate à `/Predictor 2
/// /Colors 0` dépassait le délai de 15 s sans motif : `pdf_graphics`
/// décode ce profil en résolvant le contexte de couleur du document
/// (`PdfColorContext.forDocument`), et le prédicteur TIFF à ligne vide de
/// `pdf_cos` y boucle sans fin. Le même PDF sans prédicteur était lu en
/// 44 ms. Le minuteur, vérifié entre deux pages, n'y pouvait rien.
///
/// Contenu synthétique : textes inventés.

/// Profil de [octets] octets décodés.
Uint8List _profilBrut(int octets) {
  final brut = Uint8List(octets);
  for (var i = 0; i < brut.length; i++) {
    brut[i] = (i * 13 + (i >> 7)) & 0xFF;
  }
  return brut;
}

/// PDF de [pages] pages de texte dont le catalogue porte un `/OutputIntents`
/// à un profil de sortie : flux Flate de [octets] octets décodés, avec
/// [parametres] comme `/DecodeParms` s'ils sont donnés. Avec [intentions]
/// > 1, le même profil est cité par plusieurs intentions.
Uint8List _pdf({
  int octets = 4096,
  String? parametres,
  int pages = 1,
  int intentions = 1,
}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String d, [List<int>? o]) {
    objets.add(d);
    flux.add(o);
    return objets.length;
  }

  final z = zlibOctets(_profilBrut(octets));
  final dp = parametres == null ? '' : ' /DecodeParms $parametres';
  final profil =
      ajoute('<< /N 4 /Filter /FlateDecode$dp /Length ${z.length} >>', z);
  final intention = ajoute('<< /Type /OutputIntent /S /GTS_PDFX '
      '/OutputConditionIdentifier (Synthetique) '
      '/DestOutputProfile $profil 0 R >>');
  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final parent = objets.length + 2 * pages + 1;
  final kids = <int>[];
  for (var k = 0; k < pages; k++) {
    final c = latin1.encode('0 0 0 1 k 0 0 10 10 re f '
        'BT /F1 12 Tf 40 800 Td (Texte synthetique page $k) Tj ET');
    final ci = ajoute('<< /Length ${c.length} >>', c);
    kids.add(ajoute('<< /Type /Page /Parent $parent 0 R '
        '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R >> >> '
        '/Contents $ci 0 R >>'));
  }
  final racine = ajoute('<< /Type /Pages '
      '/Kids [${kids.map((k) => '$k 0 R').join(' ')}] /Count $pages >>');
  assert(racine == parent);
  final liste = List.filled(intentions, '$intention 0 R').join(' ');
  objets[0] = '<< /Type /Catalog /Pages $parent 0 R /OutputIntents [$liste] >>';
  return pdfObjets(objets, flux);
}

/// PDF de deux pages dont le profil de sortie est aussi la table
/// `/ToUnicode` d'une police : citée dès la page 1 si [policeEnPage1], sinon
/// seulement à la page 2. Le profil est un flux Flate à [parametres].
Uint8List _pdfProfilPartage(String parametres, {bool policeEnPage1 = false}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String d, [List<int>? o]) {
    objets.add(d);
    flux.add(o);
    return objets.length;
  }

  // Table qui ferait lire « ABCDEFGH » comme « synthetiqu » : si elle est
  // ignorée, le texte sort faux.
  final cmap = latin1.encode('/CIDInit /ProcSet findresource begin '
      '12 dict begin begincmap /CMapName /Synthetique def '
      '1 begincodespacerange <00> <FF> endcodespacerange '
      '1 beginbfrange <41> <48> <0061> endbfrange '
      'endcmap CMapName currentdict /CMap defineresource pop end end');
  final z = zlibOctets(Uint8List.fromList(cmap));
  final profil = ajoute(
      '<< /N 4 /Filter /FlateDecode /DecodeParms $parametres '
      '/Length ${z.length} >>',
      z);
  final intention = ajoute('<< /Type /OutputIntent /S /GTS_PDFX '
      '/OutputConditionIdentifier (Synthetique) '
      '/DestOutputProfile $profil 0 R >>');
  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final f2 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/ToUnicode $profil 0 R >>');
  final parent = objets.length + 5;
  final c1 = latin1.encode(policeEnPage1
      ? 'BT /F2 12 Tf 40 800 Td (ABCDEFGH) Tj ET'
      : 'BT /F1 12 Tf 40 800 Td (Texte synthetique page 0) Tj ET');
  final ci1 = ajoute('<< /Length ${c1.length} >>', c1);
  final p1 = ajoute('<< /Type /Page /Parent $parent 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R '
      '${policeEnPage1 ? '/F2 $f2 0 R ' : ''}>> >> /Contents $ci1 0 R >>');
  final c2 = latin1.encode('BT /F2 12 Tf 40 800 Td (ABCDEFGH) Tj ET');
  final ci2 = ajoute('<< /Length ${c2.length} >>', c2);
  final p2 = ajoute('<< /Type /Page /Parent $parent 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << /F2 $f2 0 R >> >> '
      '/Contents $ci2 0 R >>');
  final racine = ajoute('<< /Type /Pages /Kids [$p1 0 R $p2 0 R] /Count 2 >>');
  assert(racine == parent);
  objets[0] = '<< /Type /Catalog /Pages $parent 0 R '
      '/OutputIntents [$intention 0 R] >>';
  return pdfObjets(objets, flux);
}

/// Ingestion de [pdf], travail de la mesure compté.
(String, PdfMeasureWork) _travail(Uint8List pdf) {
  final work = PdfMeasureWork();
  final r = ingestPdf(pdf, source: PdfGraphicsTextSource(work: work));
  return (
    switch (r) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:$text',
    },
    work,
  );
}

void main() {
  group('témoin de #882 : prédicteur que la mesure ne sait pas borner', () {
    for (final (nom, dp) in [
      ('Predictor 2, Colors 0', '<< /Predictor 2 /Colors 0 >>'),
      ('Predictor 2, Columns 0', '<< /Predictor 2 /Columns 0 >>'),
      ('Predictor 12, Colors 0', '<< /Predictor 12 /Colors 0 >>'),
    ]) {
      test('$nom : refus avec motif, travail borné', () async {
        final r = await ingestionComptee(_pdf(parametres: dp),
            delai: const Duration(seconds: 15));
        expect(r.verdict, pdfRefusalUnsupportedFilter);
        expectTravailBorne(r);
      });
    }
  });

  test('profil de sortie au-delà du plafond de la page : refus avec motif',
      () async {
    final (code, _) = await ingestionSousDelai(_pdf(octets: 2 * 1024 * 1024),
        maxPerPage: 1024 * 1024);
    expect(code, pdfRefusalTooLarge);
  });

  // Sonde sur #891 : `/Predictor 2` avec `/BitsPerComponent` autre que 8 ou
  // 16 (1 et 4 sont admis par la norme) était refusé
  // `filtre_non_pris_en_charge` sur le profil de sortie, alors que `main`
  // lisait le document : `pdf_cos` lève une erreur avant toute boucle sur ce
  // prédicteur et la bibliothèque ignore le profil, sans perte de texte.
  group('prédicteur TIFF que pdf_cos ne lit pas : document lu comme sur main',
      () {
    for (final dp in [
      '<< /Predictor 2 /BitsPerComponent 1 /Colors 1 /Columns 8 >>',
      '<< /Predictor 2 /BitsPerComponent 4 /Colors 4 /Columns 8 >>',
      '<< /Predictor 2 /BitsPerComponent 2 /Colors 3 /Columns 5 >>',
      '<< /Predictor 2 /BitsPerComponent 0 >>',
      '<< /Predictor 2 /BitsPerComponent 4 /Colors 0 /Columns 0 >>',
    ]) {
      test(dp, () async {
        final r = await ingestionComptee(_pdf(parametres: dp),
            delai: const Duration(seconds: 15));
        expect(r.verdict, 'texte:Texte synthetique page 0');
        expectTravailBorne(r);
      });
    }

    test('le profil reste décodé sous plafond : refus au-delà', () async {
      final (code, _) = await ingestionSousDelai(
          _pdf(
              octets: 2 * 1024 * 1024,
              parametres: '<< /Predictor 2 /BitsPerComponent 4 >>'),
          maxPerPage: 1024 * 1024);
      expect(code, pdfRefusalTooLarge);
    });

    test('et il est compté pour sa taille décodée', () {
      const mo = 1024 * 1024;
      final (code, travail) = _travail(_pdf(
          octets: mo, parametres: '<< /Predictor 2 /BitsPerComponent 1 >>'));
      expect(code, 'texte:Texte synthetique page 0');
      expect(travail.measuredBytes, inInclusiveRange(mo, mo + 200));
    });
  });

  // Sonde sur #891 : un profil sain de 20 Mio coûtait +560 ms (×15) sur la
  // machine de la sonde, +320 ms ici, hors du critère de la décision 100
  // (au plus 2 × `main` ou +300 ms) ; `main` le lit en 20 à 40 ms.
  // L'inflation bornée recopiait chaque morceau octet par octet.
  //
  // P2-603 : la médiane de 5 lectures sous 300 ms dépendait de la charge.
  // Le profil est décodé une fois (octets mesurés) et l'inflation lui remet
  // des morceaux, pas des octets un à un ([pdfBoundedChunkWrites], moins
  // d'une écriture par Kio). Non couvert : une copie lente à l'intérieur
  // d'une seule écriture.
  test('profil sain de 20 Mio : décodé une fois, par morceaux', () {
    const taille = 20 * 1024 * 1024;
    final pdf = _pdf(octets: taille);
    pdfBoundedChunkWrites = 0;
    final (code, travail) = _travail(pdf);
    expect(code, 'texte:Texte synthetique page 0');
    expect(travail.measuredBytes, inInclusiveRange(taille, taille + 200));
    expect(pdfBoundedChunkWrites, lessThan(taille ~/ 1024));
  });

  group('profil de sortie sain : lu comme sur main', () {
    test('sans prédicteur', () {
      final (code, _) = _travail(_pdf());
      expect(code, 'texte:Texte synthetique page 0');
    });

    test('prédicteur valide (Predictor 2, Colors 4, Columns 64)', () {
      final (code, _) = _travail(
          _pdf(parametres: '<< /Predictor 2 /Colors 4 /Columns 64 >>'));
      expect(code, 'texte:Texte synthetique page 0');
    });

    test('1 Mo, 200 pages, deux intentions : décodé une fois', () {
      const mo = 1024 * 1024;
      final (code1, une) = _travail(_pdf(octets: mo));
      final (code200, deux) = _travail(_pdf(octets: mo, pages: 200));
      final (code2, double) = _travail(_pdf(octets: mo, intentions: 2));
      expect(code1, 'texte:Texte synthetique page 0');
      expect(code200, contains('Texte synthetique page 199'));
      expect(code2, 'texte:Texte synthetique page 0');
      // Le profil compte une fois pour le document ; chaque page n'ajoute
      // que son contenu (moins de 200 octets).
      expect(une.measuredBytes, inInclusiveRange(mo, mo + 200));
      expect(deux.measuredBytes - une.measuredBytes, lessThan(199 * 200));
      expect(double.measuredBytes, une.measuredBytes);
    });
  });

  // Sonde sur #891, 2e passage (régression) : un flux à la fois profil de
  // sortie et `/ToUnicode` d'une police citée après la 1re page, Flate à
  // `/Predictor 2 /BitsPerComponent 1` ou `4`. `main` le refuse avec motif
  // (la table ne peut pas être lue). La tête l'acceptait : mesuré à la
  // page 1 comme profil (lu vide, toléré), il était repris du cache des flux
  // de police à la page 2 sans que la vérification de la table soit faite,
  // et le texte sortait sans sa table (« ABCDEFGH »), faux et sans motif.
  // Un flux partagé par deux usages est jugé pour chacun.
  group('flux à la fois profil de sortie et /ToUnicode : refusé comme sur main',
      () {
    for (final dp in [
      '<< /Predictor 2 /BitsPerComponent 1 /Colors 1 /Columns 8 >>',
      '<< /Predictor 2 /BitsPerComponent 4 /Colors 4 /Columns 8 >>',
    ]) {
      test('police citée à la page 2 : $dp', () {
        final (code, _) = _travail(_pdfProfilPartage(dp));
        expect(code, pdfRefusalUnsupportedFilter);
      });
      test('police citée dès la page 1 : $dp', () {
        final (code, _) = _travail(_pdfProfilPartage(dp, policeEnPage1: true));
        expect(code, pdfRefusalUnsupportedFilter);
      });
    }

    test('prédicteur lisible : table lue, texte juste', () {
      final (code, _) = _travail(_pdfProfilPartage('<< /Predictor 1 >>'));
      expect(code, isNot(contains('ABCDEFGH')));
      expect(code, startsWith('texte:'));
    });
  });
}
