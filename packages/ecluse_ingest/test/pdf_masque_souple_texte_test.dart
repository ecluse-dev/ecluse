import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:ecluse_ingest/src/pdf/pdf_text_source.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-518 (décision 100) : texte placé dans le groupe d'un masque souple
/// (`/SMask << /G formulaire >>` d'un état graphique), perdu sans refus.
///
/// Sonde de #872 (« PERTE ANCIENNE »), reproduite par l'agent C sur `main`
/// (9ba5dbe, compte rendu sur #882) : le formulaire du groupe affiche du
/// texte par `Tj` ou `TJ` ; `pdf_graphics` l'exécute pour calculer le
/// masque, pas pour la page, et ce texte est absent de l'extraction. Le
/// document était accepté. Règle 4 : refus avec motif plutôt que perte.
///
/// Le cas du motif de pavage, signalé par la même sonde, n'est pas
/// reproduit : le texte d'un motif `/PaintType 1` est lu (voir la PR).
///
/// Reprise 1 (sonde de #898) : un groupe sain qui ne contient qu'une image
/// en ligne était refusé (octets d'image lus comme des opérateurs), et le
/// coût d'un groupe de 17 Mo et plus sortait du critère de la décision 100.
///
/// Reprise 2 (sonde de #898, 2e passage) : le relevé lisait le flux avec un
/// second lexique qui découpait autrement que `CosLexer` (nombre collé à
/// l'opérateur, `ID` isolé, `EI` collé à une image DCT) : 15 constructions
/// de texte restaient acceptées sans ce texte. Le flux est désormais découpé
/// par le curseur de `pdf_cos`.
///
/// Contenu synthétique : noms et textes inventés.

const _phrase = 'Ligne de texte synthetique pour la page';
const _profond = 'Patient VALQUIN Norbert';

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

  int helvetica() => ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');

  /// Formulaire de groupe de transparence de contenu [contenu].
  int groupe(String contenu, {String ressources = ''}) => ajouteFlux(
      '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
      '/Group << /S /Transparency /CS /DeviceGray >> '
      '/Resources << $ressources >>',
      contenu);

  /// État graphique à masque souple de groupe [groupe].
  int masque(int groupe) => ajoute('<< /Type /ExtGState '
      '/SMask << /Type /Mask /S /Luminosity /G $groupe 0 R >> >>');
}

/// Page qui affiche [_phrase] avec /F1, puis [contenu], avec [ressources].
Uint8List _page(_Pdf pdf, int f1, String contenu, String ressources) {
  final c =
      pdf.ajouteFlux('', 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu\n');
  final pages = pdf.objets.length + 2;
  final page = pdf.ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R >> '
      '$ressources >> /Contents $c 0 R >>');
  pdf.ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  pdf.objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(pdf.objets, pdf.flux);
}

const _peint = '/GS0 gs 0 0 600 850 re f';

/// Témoin : le groupe du masque affiche [texte] (opérateur compris).
Uint8List _temoin(String texte) {
  final pdf = _Pdf();
  final f1 = pdf.helvetica();
  final g = pdf.groupe('BT /F1 24 Tf 40 400 Td $texte ET',
      ressources: '/Font << /F1 $f1 0 R >>');
  return _page(pdf, f1, _peint, '/ExtGState << /GS0 ${pdf.masque(g)} 0 R >>');
}

/// Variante : le groupe dessine un formulaire qui affiche le texte.
Uint8List _temoinImbrique() {
  final pdf = _Pdf();
  final f1 = pdf.helvetica();
  final interne = pdf.ajouteFlux(
      '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
          '/Resources << /Font << /F1 $f1 0 R >> >>',
      'BT /F1 24 Tf 40 400 Td ($_profond) Tj ET');
  final g = pdf.groupe('/X0 Do', ressources: '/XObject << /X0 $interne 0 R >>');
  return _page(pdf, f1, _peint, '/ExtGState << /GS0 ${pdf.masque(g)} 0 R >>');
}

/// Variante : le formulaire qui affiche le texte est aussi dessiné par la
/// page, hors du masque (son texte y est lu), puis sert de groupe.
Uint8List _formulairePartage() {
  final pdf = _Pdf();
  final f1 = pdf.helvetica();
  final g = pdf.groupe('BT /F1 24 Tf 40 400 Td ($_profond) Tj ET',
      ressources: '/Font << /F1 $f1 0 R >>');
  return _page(pdf, f1, 'q /X0 Do Q $_peint',
      '/XObject << /X0 $g 0 R >> /ExtGState << /GS0 ${pdf.masque(g)} 0 R >>');
}

/// Contrôle : masque souple dont le groupe ne fait que peindre.
Uint8List _masqueSansTexte() {
  final pdf = _Pdf();
  final f1 = pdf.helvetica();
  final g = pdf.groupe('1 g 0 0 300 850 re f');
  return _page(pdf, f1, _peint, '/ExtGState << /GS0 ${pdf.masque(g)} 0 R >>');
}

/// Contrôle : état graphique à masque qui affiche du texte, jamais cité.
Uint8List _masqueNonCite() {
  final pdf = _Pdf();
  final f1 = pdf.helvetica();
  final g = pdf.groupe('BT /F1 24 Tf 40 400 Td ($_profond) Tj ET',
      ressources: '/Font << /F1 $f1 0 R >>');
  return _page(
      pdf, f1, '0 0 10 10 re f', '/ExtGState << /GS0 ${pdf.masque(g)} 0 R >>');
}

/// Image en ligne de 100 × 100 en gris : [octets] (10 000) tirés de la
/// graine [graine], aucun texte (sonde de #898, famille B).
String _imageEnLigne(int graine, {String donnees = ''}) {
  final r = Random(graine);
  final octets = String.fromCharCodes(
      [for (var k = 0; k < 10000 - donnees.length; k++) r.nextInt(256)]);
  return 'q 600 0 0 850 0 0 cm\n'
      'BI /W 100 /H 100 /CS /G /BPC 8 ID $donnees$octets\nEI Q';
}

/// Masque souple dont le groupe a pour contenu [contenu] (sans police).
Uint8List _masque(String contenu, {String ressources = ''}) {
  final pdf = _Pdf();
  final f1 = pdf.helvetica();
  final g = pdf.groupe(contenu, ressources: ressources);
  return _page(pdf, f1, _peint, '/ExtGState << /GS0 ${pdf.masque(g)} 0 R >>');
}

/// Groupe de masque sain de [traces] tracés `m l g S` (environ 28 octets
/// chacun), aucun texte ; [masque] faux : le même masque déclaré mais
/// jamais cité, référence de coût plus basse que `main` (le groupe n'y est
/// ni décodé ni parcouru).
Uint8List _groupeLourd(int traces, {required bool masque}) {
  final b = StringBuffer();
  for (var k = 0; k < traces; k++) {
    b.write('0 0 m 600 850 l 0.5 g S\n');
  }
  final pdf = _Pdf();
  final f1 = pdf.helvetica();
  final g = pdf.groupe(b.toString());
  if (masque) {
    return _page(pdf, f1, _peint, '/ExtGState << /GS0 ${pdf.masque(g)} 0 R >>');
  }
  return _page(
      pdf, f1, '0 0 10 10 re f', '/ExtGState << /GS0 ${pdf.masque(g)} 0 R >>');
}

/// Durée médiane de 5 lectures de [pdf], en millisecondes.
int _medianeMs(Uint8List pdf, String attendu, {PdfTextSource? source}) {
  final durees = <int>[];
  for (var k = 0; k < 5; k++) {
    final w = Stopwatch()..start();
    final lu = _lu(pdf, source: source);
    durees.add(w.elapsedMilliseconds);
    expect(lu, attendu);
  }
  durees.sort();
  return durees[2];
}

/// Sans budget de lexèmes (P2-503) : le test de coût ci-dessous mesure la
/// règle P2-518 sur un groupe de 7,2 millions de lexèmes, que le budget par
/// défaut refuse avant toute relecture (`plafond_operateurs`).
const _sansBudget = PdfGraphicsTextSource(maxTokensPerPage: 1 << 40);

String _lu(Uint8List pdf, {PdfTextSource? source}) =>
    switch (ingestPdf(pdf, source: source ?? const PdfGraphicsTextSource())) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:$text',
    };

void main() {
  group('texte dans le groupe d\'un masque souple : refus avec motif', () {
    test('Tj', () {
      expect(_lu(_temoin('($_profond) Tj')), pdfRefusalSoftMaskText);
    });

    test('TJ', () {
      expect(_lu(_temoin('[($_profond)] TJ')), pdfRefusalSoftMaskText);
    });

    test("' (apostrophe)", () {
      expect(_lu(_temoin("($_profond) '")), pdfRefusalSoftMaskText);
    });

    test('formulaire imbriqué dans le groupe', () {
      expect(_lu(_temoinImbrique()), pdfRefusalSoftMaskText);
    });

    test('formulaire dessiné par la page puis pris comme groupe', () {
      expect(_lu(_formulairePartage()), pdfRefusalSoftMaskText);
    });
  });

  group('lu comme sur main', () {
    test('masque souple sans texte', () {
      expect(_lu(_masqueSansTexte()), 'texte:$_phrase');
    });

    test('masque souple à texte déclaré, jamais cité', () {
      expect(_lu(_masqueNonCite()), 'texte:$_phrase');
    });
  });

  // Reprise 1 (sonde de #898) : la recherche des opérateurs de texte lisait
  // aussi les octets d'une image en ligne et ceux des chaînes.
  group('groupe de masque sain : lu, pas refusé (sonde de #898)', () {
    for (var graine = 0; graine < 6; graine++) {
      test('image en ligne de 10 Ko, graine $graine', () {
        expect(_lu(_masque(_imageEnLigne(graine))), 'texte:$_phrase');
      });
    }

    test('données d\'image qui ressemblent à du texte affiché', () {
      // La bibliothèque saute les données d'image : ce « texte » n'est
      // affiché nulle part, le document se lit comme sur main.
      expect(_lu(_masque(_imageEnLigne(7, donnees: ' ($_profond) Tj '))),
          'texte:$_phrase');
    });

    test("/ActualText ( ' ) dans un contenu marqué", () {
      expect(
          _lu(_masque("/Span << /ActualText ( ' ) >> BDC "
              '0 0 600 850 re f EMC')),
          'texte:$_phrase');
    });

    test('opérateur cité dans une chaîne ou un commentaire', () {
      expect(
          _lu(_masque('% ( x ) Tj " \'\n'
              '/Span << /ActualText (a Tj b) /Alt <54 6A> >> BDC '
              '0 0 600 850 re f EMC')),
          'texte:$_phrase');
    });
  });

  group('texte après une image en ligne : toujours refusé', () {
    test('image puis Tj', () {
      final f = '/Font << /F1 << /Type /Font /Subtype /Type1 '
          '/BaseFont /Helvetica >> >>';
      expect(
          _lu(_masque(
              '${_imageEnLigne(0)}\nBT /F1 24 Tf 40 400 Td ($_profond) Tj ET',
              ressources: f)),
          pdfRefusalSoftMaskText);
    });

    test('" (guillemet), sans blanc avant', () {
      expect(_lu(_temoin('0 0($_profond)"')), pdfRefusalSoftMaskText);
    });

    test("' collé à la chaîne", () {
      expect(_lu(_temoin("($_profond)'")), pdfRefusalSoftMaskText);
    });

    test('<hex> Tj', () {
      expect(_lu(_temoin('<4D6D65> Tj')), pdfRefusalSoftMaskText);
    });
  });

  // Reprise 2 (sonde de #898, 2e passage) : le relevé découpait le flux
  // autrement que `CosLexer`. Ces 15 constructions affichent le texte pour
  // la bibliothèque (le même contenu posé sur la page est extrait) ; elles
  // étaient acceptées sans lui.
  group('découpage du flux comme CosLexer : refus (2e passage de #898)', () {
    // Nombre collé à l'opérateur : `CosLexer` arrête le nombre au premier
    // octet qui n'est ni chiffre, ni `.`, ni signe.
    for (final texte in [
      '($_profond)0Tj',
      '($_profond) 0Tj',
      '[($_profond)]0TJ',
      "30 TL ($_profond)0'",
      '30 TL 0 0($_profond)1"',
      '($_profond)1.Tj',
      '($_profond)-1Tj',
      '($_profond).5Tj',
      '[($_profond)]+2TJ',
    ]) {
      test(texte.replaceAll(_profond, 'S'), () {
        expect(_lu(_temoin(texte)), pdfRefusalSoftMaskText);
      });
    }

    const tj = 'BT /F1 24 Tf 40 400 Td ($_profond) Tj ET';
    final police = '/Font << /F1 << /Type /Font /Subtype /Type1 '
        '/BaseFont /Helvetica >> >>';
    // `ID` hors de `BI … ID` : opérateur inconnu pour la bibliothèque, pas
    // un début de données d'image ; `EI` collé à la fin d'une image DCT.
    final jpeg = '\xFF\xD8\x01\x02\x03\x04\xFF\xD9';
    for (final (nom, contenu) in [
      ('ID isolé en tête', 'ID $tj'),
      ('ID isolé dans un tracé', '0 0 m ID 1 1 l S\n$tj'),
      ('ID isolé dans un contenu marqué', '/Span BMC ID EMC $tj'),
      ('ID isolé, EI collé plus loin', 'ID $tj\n0 0 m 1 1 lEI S'),
      (
        'EI collé à une image /DCT',
        'q BI /W 10 /H 10 /CS /G /BPC 8 /F /DCT ID ${jpeg}EI Q\n$tj'
      ),
      (
        'EI collé à une image /F [/DCT]',
        'q BI /W 10 /H 10 /CS /G /BPC 8 /F [/DCT] ID ${jpeg}EI Q\n$tj'
      ),
    ]) {
      test(nom, () {
        expect(
            _lu(_masque(contenu, ressources: police)), pdfRefusalSoftMaskText);
      });
    }
  });

  group('groupe que le curseur ne sait pas découper : pas accepté', () {
    // Image en ligne sans `EI` : la bibliothèque n'en lit rien de sûr ;
    // le document ne doit pas être accepté comme s'il n'y avait rien à lire.
    test('image en ligne sans fin, puis texte', () {
      final police = '/Font << /F1 << /Type /Font /Subtype /Type1 '
          '/BaseFont /Helvetica >> >>';
      expect(
          _lu(_masque(
              'BT /F1 24 Tf 40 400 Td ($_profond) Tj ET\n'
              'q BI /W 2 /H 1 /CS /G /BPC 8 ID ab',
              ressources: police)),
          isNot(startsWith('texte:')));
      expect(
          _lu(_masque(
              'q BI /W 2 /H 1 /CS /G /BPC 8 ID ab\n'
              'BT /F1 24 Tf 40 400 Td ($_profond) Tj ET',
              ressources: police)),
          isNot(startsWith('texte:')));
    });
  });

  group('images en ligne saines, autres formes : lues (2e passage)', () {
    final jpeg = '\xFF\xD8\x01\x02\x03\x04\xFF\xD9';
    for (final (nom, contenu) in [
      (
        'DCT, EI après un saut de ligne',
        'q BI /W 10 /H 10 /CS /G /BPC 8 /F /DCT ID $jpeg\nEI Q'
      ),
      ('/BPC 8ID collé', "q BI /W 2 /H 1 /CS /G /BPC 8ID ' \"\nEI Q"),
      ('ID suivi de CRLF', "q BI /W 2 /H 1 /CS /G /BPC 8 ID\r\n' \"\nEI Q"),
      ('/F /AHx', 'q BI /W 2 /H 1 /CS /G /BPC 8 /F /AHx ID 2722>\nEI Q'),
      ('opérateur inconnu 0ID', '0ID 0 0 600 850 re f'),
    ]) {
      test(nom, () {
        expect(_lu(_masque(contenu)), 'texte:$_phrase');
      });
    }
  });

  // Critère de coût de la décision 100 (« ≤ 2 × main OU ≤ +300 ms »).
  // Sonde de #898 : un groupe de masque sain de 17 Mo coûtait ×7,6
  // (+381 ms), 22,7 Mo ×7,0 (+510 ms). Référence : le même masque jamais
  // cité, plus rapide que main (groupe ni décodé ni parcouru) : la borne
  // est plus stricte que le critère.
  test('groupe de masque sain de 22 Mo : coût dans le critère', () {
    final reference = _medianeMs(
        _groupeLourd(800000, masque: false), 'texte:$_phrase',
        source: _sansBudget);
    final masque = _medianeMs(
        _groupeLourd(800000, masque: true), 'texte:$_phrase',
        source: _sansBudget);
    expect(masque <= 2 * reference || masque <= reference + 300, isTrue,
        reason: 'masque $masque ms, référence $reference ms');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('relecture du groupe comptée une fois', () {
    final work = PdfMeasureWork();
    ingestPdf(_groupeLourd(20000, masque: true),
        source: PdfGraphicsTextSource(work: work));
    expect(work.scannedBytes, lessThanOrEqualTo(work.measuredBytes));
    expect(work.scannedBytes, greaterThan(0));
  });
}
