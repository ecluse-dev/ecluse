import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-565 (décision 113) : motif de pavage hérité par un formulaire ou par
/// un glyphe Type3.
///
/// Sonde de #921, 3e passage (I01 à I07) : le relevé `_contentOps` comptait
/// les remplissages par un motif **dans le flux qui choisit le motif**. Un
/// formulaire hérite du motif de remplissage de son appelant, une procédure
/// de glyphe Type3 aussi, et leurs remplissages n'étaient comptés nulle
/// part : le motif valait un remplissage. Avec une cellule qui dessine une
/// chaîne de 4 680 formulaires, ces PDF étaient lus en 3,4 à 6,8 s.
///
/// L'exécution à blanc de P2-564 ([PdfExecutedTokens]) suit l'état
/// graphique, motif compris, dans les formulaires et les glyphes : chaque
/// remplissage hérité exécute la cellule (3 fois au plus, comme #921).
///
/// Contenu synthétique : textes inventés.

const _phrase = 'Ligne de texte synthetique pour une feuille';

/// Constructeur : le catalogue est l'objet 1.
final class _Pdf {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];

  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(String contenu, {String dict = ''}) {
    final z = zlibOctets(latin1.encode(contenu));
    return ajoute('<< $dict /Filter /FlateDecode /Length ${z.length} >>', z);
  }

  int formulaire(String contenu, {String? ressources}) => ajouteFlux(contenu,
      dict: '/Type /XObject /Subtype /Form /BBox [0 0 10 10] '
          '${ressources == null ? '' : '/Resources << $ressources >>'}');

  late final int helvetica =
      ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>');

  /// Motif /P dont la cellule dessine une chaîne de 4 formulaires, chacun
  /// dessinant 8 fois le suivant (8 + 64 + 512 + 4 096 = 4 680 exécutions).
  int motifEnChaine() {
    var suivant = formulaire('0 0 1 1 re f');
    for (var i = 0; i < 3; i++) {
      suivant = formulaire(List.filled(8, '/F Do').join(' '),
          ressources: '/XObject << /F $suivant 0 R >>');
    }
    return ajouteFlux(List.filled(8, '/F Do').join(' '),
        dict: '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
            '/BBox [0 0 10 10] /XStep 10 /YStep 10 '
            '/Resources << /XObject << /F $suivant 0 R >> >>');
  }

  /// Police Type3 dont le glyphe `a` remplit un carré, après [entete]
  /// (`d0` ou `d1`).
  int type3(String entete) {
    final g = ajouteFlux('$entete\n0 0 500 500 re f');
    return ajoute('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
        '/CharProcs << /a $g 0 R >> '
        '/Encoding << /Type /Encoding /Differences [97 /a] >> '
        '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
  }

  /// Police TrueType déclarée incorporée (programme factice) : la
  /// bibliothèque la remplirait avec le motif (#921).
  int trueTypeIncorporee() {
    final prog = ajouteFlux('programme factice');
    final d = ajoute('<< /Type /FontDescriptor /FontName /Synth '
        '/Flags 32 /FontBBox [0 0 1000 1000] /ItalicAngle 0 /Ascent 800 '
        '/Descent -200 /CapHeight 700 /StemV 80 /FontFile2 $prog 0 R >>');
    return ajoute('<< /Type /Font /Subtype /TrueType /BaseFont /Synth '
        '/FirstChar 0 /LastChar 255 /Widths [${'500 ' * 256}] '
        '/FontDescriptor $d 0 R >>');
  }

  Uint8List page(String contenu, {String ressources = ''}) {
    final c = ajouteFlux('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu\n');
    final pages = objets.length + 2;
    final p = ajoute('<< /Type /Page /Parent $pages 0 R '
        '/MediaBox [0 0 600 850] '
        '/Resources << /Font << /F1 $helvetica 0 R >> $ressources >> '
        '/Contents $c 0 R >>');
    ajoute('<< /Type /Pages /Kids [$p 0 R] /Count 1 >>');
    objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
    return pdfObjets(objets, flux);
  }
}

final _remplit50 = List.filled(50, '0 0 10 10 re f').join('\n');

/// Témoins I01 à I07 de la sonde de #921 (3e passage), reconstruits d'après
/// leur description.
Map<String, Uint8List Function()> temoins() => {
      'I01 : Fm0 à ressources propres, sans motif, 50 remplissages': () {
        final pdf = _Pdf();
        final p = pdf.motifEnChaine();
        final fm0 = pdf.formulaire(_remplit50, ressources: '');
        return pdf.page('/Pattern cs /P scn /Fm0 Do',
            ressources: '/Pattern << /P $p 0 R >> '
                '/XObject << /Fm0 $fm0 0 R >>');
      },
      'I02 : Fm0 sans /Resources, 50 remplissages': () {
        final pdf = _Pdf();
        final p = pdf.motifEnChaine();
        final fm0 = pdf.formulaire(_remplit50);
        return pdf.page('/Pattern cs /P scn /Fm0 Do',
            ressources: '/Pattern << /P $p 0 R >> '
                '/XObject << /Fm0 $fm0 0 R >>');
      },
      'I03 : 50 × /Fm0 Do, Fm0 = un seul remplissage': () {
        final pdf = _Pdf();
        final p = pdf.motifEnChaine();
        final fm0 = pdf.formulaire('0 0 10 10 re f', ressources: '');
        return pdf.page(
            '/Pattern cs /P scn ${List.filled(50, '/Fm0 Do').join(' ')}',
            ressources: '/Pattern << /P $p 0 R >> '
                '/XObject << /Fm0 $fm0 0 R >>');
      },
      'I04 : Fm0 affiche 50 Tj en TrueType incorporée': () {
        final pdf = _Pdf();
        final p = pdf.motifEnChaine();
        final tt = pdf.trueTypeIncorporee();
        final fm0 = pdf.formulaire(
            'BT /T1 12 Tf ${List.filled(50, '<0001> Tj').join(' ')} ET',
            ressources: '/Font << /T1 $tt 0 R >>');
        return pdf.page('/Pattern cs /P scn /Fm0 Do',
            ressources: '/Pattern << /P $p 0 R >> '
                '/XObject << /Fm0 $fm0 0 R >>');
      },
      'I05 : glyphe Type3 d1 qui remplit, un Tj de 50 glyphes': () {
        final pdf = _Pdf();
        final p = pdf.motifEnChaine();
        final t3 = pdf.type3('1000 0 0 0 1000 1000 d1');
        return pdf.page(
            '/Pattern cs /P scn BT /T3 12 Tf 40 600 Td (${'a' * 50}) Tj ET',
            ressources: '/Pattern << /P $p 0 R >> /Font << /T3 $t3 0 R >>');
      },
      'I06 : glyphe Type3 d0 qui remplit, un Tj de 50 glyphes': () {
        final pdf = _Pdf();
        final p = pdf.motifEnChaine();
        final t3 = pdf.type3('1000 0 d0');
        return pdf.page(
            '/Pattern cs /P scn BT /T3 12 Tf 40 600 Td (${'a' * 50}) Tj ET',
            ressources: '/Pattern << /P $p 0 R >> /Font << /T3 $t3 0 R >>');
      },
      'I07 : comme I01, sous q … Q des deux côtés': () {
        final pdf = _Pdf();
        final p = pdf.motifEnChaine();
        final fm0 = pdf.formulaire('q\n$_remplit50\nQ', ressources: '');
        return pdf.page('q /Pattern cs /P scn /Fm0 Do Q',
            ressources: '/Pattern << /P $p 0 R >> '
                '/XObject << /Fm0 $fm0 0 R >>');
      },
    };

void main() {
  group('témoins I01 à I07 de la sonde de #921 : refusés avec motif', () {
    for (final MapEntry(key: nom, value: pdf) in temoins().entries) {
      test(nom, () async {
        final (code, duree) =
            await ingestionSousDelai(pdf(), delai: const Duration(seconds: 30));
        expect(code,
            anyOf('plafond_executions_formulaires', 'plafond_operateurs'));
        // Fiche : moins de 1 s ; borne large pour une CI chargée. Le refus
        // vient d'un compteur, sans horloge.
        expect(duree, lessThan(const Duration(seconds: 5)));
      });
    }
  });

  group('sains : lus', () {
    test('formulaire hérité du motif, 5 remplissages, cellule légère', () {
      final pdf = _Pdf();
      final p = pdf.ajouteFlux('0 0 5 5 re f',
          dict: '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
              '/BBox [0 0 10 10] /XStep 10 /YStep 10 /Resources << >>');
      final fm0 = pdf.formulaire(List.filled(5, '0 0 10 10 re f').join('\n'));
      final r = ingestPdf(pdf.page('/Pattern cs /P scn /Fm0 Do',
          ressources: '/Pattern << /P $p 0 R >> /XObject << /Fm0 $fm0 0 R >>'));
      expect(r, isA<IngestedText>());
    });

    test('Type3 sous motif léger, 200 glyphes', () {
      final pdf = _Pdf();
      final p = pdf.ajouteFlux('0 0 5 5 re f',
          dict: '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
              '/BBox [0 0 10 10] /XStep 10 /YStep 10 /Resources << >>');
      final t3 = pdf.type3('1000 0 d0');
      final r = ingestPdf(pdf.page(
          '/Pattern cs /P scn BT /T3 12 Tf 40 600 Td (${'a' * 200}) Tj ET',
          ressources: '/Pattern << /P $p 0 R >> /Font << /T3 $t3 0 R >>'));
      expect(r, isA<IngestedText>());
    });

    test('motif effacé par g avant le formulaire', () {
      final pdf = _Pdf();
      final p = pdf.motifEnChaine();
      final fm0 = pdf.formulaire(_remplit50);
      final r = ingestPdf(pdf.page('/Pattern cs /P scn 0 g /Fm0 Do',
          ressources: '/Pattern << /P $p 0 R >> /XObject << /Fm0 $fm0 0 R >>'));
      expect(r, isA<IngestedText>());
    });
  });
}
