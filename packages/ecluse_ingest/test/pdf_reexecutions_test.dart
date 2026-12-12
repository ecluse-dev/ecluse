import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-564 (décision 113, spec P2-562) : le budget de lexèmes de la page
/// (P2-503) compte les lexèmes **exécutés**, ré-exécutions comprises.
///
/// - Un glyphe Type3 est ré-exécuté par `pdf_graphics` 16.2.0 pour chaque
///   état nouveau (partie linéaire de la matrice, couleurs, alpha,
///   épaisseur), à chaque affichage sous un motif ou un masque souple, et
///   au-delà de 1 024 glyphes gardés. Sur `main`, il comptait une fois :
///   un glyphe de 400 000 lexèmes affiché en 20 tailles (8 millions de
///   lexèmes exécutés) était lu en plus de 4 s.
/// - Un formulaire est ré-exécuté à chaque `Do` : un formulaire de 900 000
///   lexèmes dessiné 30 fois comptait 900 000 lexèmes (plantage mémoire,
///   témoin de la fiche P2-554).
/// - Seuls les glyphes affichés **dans la police Type3** comptent. Sonde de
///   #932 (familles F4 et C2) : le relevé « toutes polices confondues »
///   refusait une page dont le code d'un glyphe lourd jamais exécuté
///   n'apparaissait qu'en Helvetica.
///
/// Contenu synthétique : textes et noms inventés.

/// Sans « a » : le code du glyphe lourd des témoins.
const _phrase = 'Ligne de texte synthetique pour une feuille';
const _motif = 'plafond_operateurs';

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

  int formulaire(String contenu,
          {String ressources = '', String matrice = ''}) =>
      ajouteFlux(contenu,
          dict: '/Type /XObject /Subtype /Form /BBox [0 0 600 850] $matrice '
              '${ressources.isEmpty ? '' : '/Resources << $ressources >>'}');

  late final int helvetica =
      ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>');

  /// Police Type3 : chaque glyphe ([glyphes], nom → procédure après
  /// `1000 0 d0`) a pour code celui de la lettre de son nom. [matrice] :
  /// l'entrée `/FontMatrix` écrite telle quelle (vide : absente).
  int type3(Map<String, String> glyphes,
      {String matrice = '/FontMatrix [0.001 0 0 0.001 0 0]'}) {
    final procs = StringBuffer();
    final diff = StringBuffer();
    for (final MapEntry(key: nom, value: proc) in glyphes.entries) {
      final g = ajouteFlux('1000 0 d0\n$proc');
      procs.write('/$nom $g 0 R ');
      diff.write('${nom.codeUnitAt(0)} /$nom ');
    }
    return ajoute('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] $matrice '
        '/CharProcs << $procs>> '
        '/Encoding << /Type /Encoding /Differences [$diff] >> '
        '/FirstChar 0 /LastChar 255 /Widths [${'1000 ' * 256}] >>');
  }

  final _pages = <int>[];

  void page(String contenu, {String polices = '', String ressources = ''}) {
    final c = ajouteFlux('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu\n');
    _pages.add(ajoute('<< /Type /Page /Parent PAGES /MediaBox [0 0 600 850] '
        '/Resources << /Font << /F1 $helvetica 0 R $polices >> $ressources >> '
        '/Contents $c 0 R >>'));
  }

  Uint8List fin() {
    final pages = objets.length + 1;
    for (final p in _pages) {
      objets[p - 1] = objets[p - 1].replaceFirst('PAGES', '$pages 0 R');
    }
    ajoute('<< /Type /Pages /Kids [${_pages.map((p) => '$p 0 R').join(' ')}] '
        '/Count ${_pages.length} >>');
    objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
    return pdfObjets(objets, flux);
  }
}

String _lire(Uint8List pdf) => switch (ingestPdf(pdf)) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:$text',
    };

/// Page qui affiche le glyphe `a` (procédure [proc]) de /T3 une fois par
/// élément de [etats], chaque état écrit avant l'affichage.
Uint8List _glypheEnEtats(String proc, Iterable<String> etats,
    {String ressources = '', String avant = ''}) {
  final pdf = _Pdf();
  final t3 = pdf.type3({'a': proc});
  final contenu = StringBuffer(avant);
  for (final e in etats) {
    contenu.write('q $e BT /T3 12 Tf 40 600 Td (a) Tj ET Q\n');
  }
  pdf.page('$contenu', polices: '/T3 $t3 0 R', ressources: ressources);
  return pdf.fin();
}

/// Même chose, la taille passée par `Tf` dans l'état. [matrice] : entrée
/// `/FontMatrix` de la police, calculée à partir du constructeur (objets
/// indirects possibles).
Uint8List _glypheEnTailles(String proc, int tailles,
    {String Function(_Pdf pdf)? matrice}) {
  final pdf = _Pdf();
  final t3 = matrice == null
      ? pdf.type3({'a': proc})
      : pdf.type3({'a': proc}, matrice: matrice(pdf));
  pdf.page(_tailles(tailles), polices: '/T3 $t3 0 R');
  return pdf.fin();
}

/// Le glyphe `a` de /T3 affiché en tailles 1 à [n].
String _tailles(int n) => [
      for (var t = 1; t <= n; t++) 'BT /T3 $t Tf 40 600 Td (a) Tj ET'
    ].join('\n');

/// ExtGState [n] fois, alpha de remplissage différent à chaque fois.
String _etatsAlpha(_Pdf pdf, int n) {
  final out = StringBuffer('/ExtGState << ');
  for (var i = 0; i < n; i++) {
    final g = pdf.ajoute('<< /Type /ExtGState /ca ${1 - i / 100} >>');
    out.write('/G$i $g 0 R ');
  }
  out.write('>>');
  return '$out';
}

/// Motif de pavage léger (un carré), nommé /P.
String _motifPavage(_Pdf pdf) {
  final p = pdf.ajouteFlux('0 0 5 5 re f',
      dict: '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
          '/BBox [0 0 10 10] /XStep 10 /YStep 10 /Resources << >>');
  return '/Pattern << /P $p 0 R >>';
}

/// Masque souple léger (groupe sans texte), nommé /SM.
String _masqueSouple(_Pdf pdf) {
  final g = pdf.formulaire('0 0 600 850 re f');
  final sm = pdf.ajoute('<< /Type /ExtGState /SMask << /Type /Mask '
      '/S /Luminosity /G $g 0 R >> >>');
  return '/ExtGState << /SM $sm 0 R >>';
}

void main() {
  final lourd400k = 'q\n' * 400000;

  group('« 20 tailles » et variantes (spec P2-562) : refusés avec motif', () {
    test('glyphe de 400 000 lexèmes en 20 tailles (Tf)', () async {
      final (code, duree) = await ingestionSousDelai(
          _glypheEnTailles(lourd400k, 20),
          delai: const Duration(seconds: 30));
      expect(code, _motif);
      // Fiche : moins de 1 s. Borne large pour une CI chargée ; le refus
      // vient d'un compteur, sans horloge.
      expect(duree, lessThan(const Duration(seconds: 5)));
    });

    test('20 couleurs (rg)', () {
      expect(
          _lire(_glypheEnEtats(
              lourd400k, [for (var i = 0; i < 20; i++) '${i / 20} 0 0 rg'])),
          _motif);
    });

    test('20 Tz', () {
      expect(
          _lire(_glypheEnEtats(
              lourd400k, [for (var i = 1; i <= 20; i++) '${50 + i} Tz'])),
          _motif);
    });

    test('20 cm de rotation', () {
      expect(
          _lire(_glypheEnEtats(lourd400k, [
            for (var i = 0; i < 20; i++)
              '${1 - i / 100} ${i / 100} ${-i / 100} ${1 - i / 100} 0 0 cm'
          ])),
          _motif);
    });

    test('20 gs (alpha)', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': lourd400k});
      final etats = _etatsAlpha(pdf, 20);
      pdf.page(
          [
            for (var i = 0; i < 20; i++)
              'q /G$i gs BT /T3 12 Tf 40 600 Td (a) Tj ET Q'
          ].join('\n'),
          polices: '/T3 $t3 0 R',
          ressources: etats);
      expect(_lire(pdf.fin()), _motif);
    });

    test('20 épaisseurs de trait (w)', () {
      expect(
          _lire(_glypheEnEtats(
              lourd400k, [for (var i = 1; i <= 20; i++) '$i w'])),
          _motif);
    });

    test('3 affichages sous motif, même état', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': lourd400k});
      final motif = _motifPavage(pdf);
      pdf.page('/Pattern cs /P scn BT /T3 12 Tf 40 600 Td (aaa) Tj ET',
          polices: '/T3 $t3 0 R', ressources: motif);
      expect(_lire(pdf.fin()), _motif);
    });

    test('3 affichages sous masque souple, même état', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': lourd400k});
      final masque = _masqueSouple(pdf);
      pdf.page('/SM gs BT /T3 12 Tf 40 600 Td (aaa) Tj ET',
          polices: '/T3 $t3 0 R', ressources: masque);
      expect(_lire(pdf.fin()), _motif);
    });

    test('1 025 tailles d\'un glyphe de 1 000 lexèmes', () {
      expect(_lire(_glypheEnTailles('q\n' * 1000, 1025)), _motif);
    });

    test('glyphe dans un formulaire dessiné en 20 tailles (cm)', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': lourd400k});
      final x = pdf.formulaire('BT /T3 12 Tf 40 600 Td (a) Tj ET',
          ressources: '/Font << /T3 $t3 0 R >>');
      pdf.page(
          [for (var i = 1; i <= 20; i++) 'q $i 0 0 $i 0 0 cm /X Do Q']
              .join('\n'),
          polices: '/T3 $t3 0 R',
          ressources: '/XObject << /X $x 0 R >>');
      expect(_lire(pdf.fin()), _motif);
    });
  });

  // Sonde de #943 (B13a à B14b) : `pdf_graphics` 16.2.0 exécute le glyphe
  // avec `/FontMatrix [0.001 0 0 0.001 0 0]` quand l'entrée manque, n'est
  // pas un tableau ou a moins de 6 éléments, et résout les éléments
  // indirects ; elle ignore la `/Matrix` d'un formulaire de moins de 6
  // éléments. L'exécution à blanc ne comptait rien (sans `/FontMatrix`) ou
  // confondait toutes les tailles (éléments indirects, `/Matrix [0 0 0 0]`).
  group('« 20 tailles », matrices atypiques (sonde de #943) : refusés', () {
    Future<void> refuseVite(Uint8List pdf) async {
      final (code, duree) =
          await ingestionSousDelai(pdf, delai: const Duration(seconds: 30));
      expect(code, _motif);
      // Fiche : moins de 1 s. Borne large pour une CI chargée.
      expect(duree, lessThan(const Duration(seconds: 5)));
    }

    test(
        'B13c : sans /FontMatrix, glyphe de 1 500 000 lexèmes affiché '
        'une fois (refusé avant #943)', () async {
      await refuseVite(
          _glypheEnTailles('q Q\n' * 750000, 1, matrice: (_) => ''));
    });

    test('B13a : sans /FontMatrix, 20 tailles', () async {
      await refuseVite(_glypheEnTailles(lourd400k, 20, matrice: (_) => ''));
    });

    test('B13b : /FontMatrix à éléments indirects, 20 tailles', () async {
      await refuseVite(_glypheEnTailles(lourd400k, 20, matrice: (pdf) {
        final r = pdf.ajoute('0.001');
        return '/FontMatrix [$r 0 R 0 0 $r 0 R 0 0]';
      }));
    });

    test('B13e : /FontMatrix nom, 20 tailles', () async {
      await refuseVite(_glypheEnTailles(lourd400k, 20,
          matrice: (_) => '/FontMatrix /Identite'));
    });

    test('/FontMatrix de 4 éléments, 20 tailles', () async {
      await refuseVite(_glypheEnTailles(lourd400k, 20,
          matrice: (_) => '/FontMatrix [0 0 0 0]'));
    });

    test('B13d : sans /FontMatrix, glyphe de 900 000 lexèmes en 60 tailles',
        () async {
      await refuseVite(
          _glypheEnTailles('q\n' * 900000, 60, matrice: (_) => ''));
    });

    for (final (nom, proc, n) in [
      ('B14 : 400 000 lexèmes, 20 tailles', 'q\n' * 400000, 20),
      ('B14b : 900 000 lexèmes, 60 tailles', 'q\n' * 900000, 60),
    ]) {
      test('$nom, dans un formulaire à /Matrix [0 0 0 0]', () async {
        final pdf = _Pdf();
        final t3 = pdf.type3({'a': proc});
        final x = pdf.formulaire(_tailles(n),
            ressources: '/Font << /T3 $t3 0 R >>',
            matrice: '/Matrix [0 0 0 0]');
        pdf.page('/Fm0 Do',
            polices: '/T3 $t3 0 R', ressources: '/XObject << /Fm0 $x 0 R >>');
        await refuseVite(pdf.fin());
      });
    }
  });

  group('« formulaire 900 k × 30 » (témoin de P2-554) : refusé avec motif', () {
    test('formulaire de 900 000 lexèmes dessiné 30 fois', () async {
      final pdf = _Pdf();
      final x = pdf.formulaire('q\n' * 900000);
      pdf.page(List.filled(30, '/X Do').join('\n'),
          ressources: '/XObject << /X $x 0 R >>');
      final (code, duree) = await ingestionSousDelai(pdf.fin(),
          delai: const Duration(seconds: 30));
      expect(code, _motif);
      expect(duree, lessThan(const Duration(seconds: 5)));
    });

    test('formulaire de 400 000 lexèmes dessiné 3 fois', () {
      final pdf = _Pdf();
      final x = pdf.formulaire('q\n' * 400000);
      pdf.page('/X Do /X Do /X Do', ressources: '/XObject << /X $x 0 R >>');
      expect(_lire(pdf.fin()), _motif);
    });

    test(
        'formulaire de 300 000 lexèmes dessiné 2 fois par un formulaire '
        'dessiné 2 fois', () {
      final pdf = _Pdf();
      final y = pdf.formulaire('q\n' * 300000);
      final x =
          pdf.formulaire('/Y Do /Y Do', ressources: '/XObject << /Y $y 0 R >>');
      pdf.page('/X Do /X Do', ressources: '/XObject << /X $x 0 R >>');
      expect(_lire(pdf.fin()), _motif);
    });
  });

  group('sonde de #932 (familles F4 et C2) : lus comme avant #932', () {
    test('F4 : glyphe lourd jamais affiché en Type3, code en Helvetica', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': 'q Q\n' * 1100000, 'c': '0 0 m 1 1 l S'});
      pdf.page(
          'BT /T3 12 Tf 40 600 Td (c) Tj ET '
          'BT /F1 12 Tf 40 500 Td (Madame Odile Vernacon 12 rue des Tilleuls) '
          'Tj ET',
          polices: '/T3 $t3 0 R');
      final lu = _lire(pdf.fin());
      expect(lu, startsWith('texte:$_phrase'));
      expect(lu, contains('Madame Odile Vernacon'));
    });

    test('C2 : 26 glyphes de 60 000 lexèmes, seuls x, y, z affichés', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({
        for (var c = 0x61; c <= 0x7A; c++)
          String.fromCharCode(c): 'j 0 m\n' * 20000,
      });
      pdf.page(
          'BT /T3 12 Tf 40 600 Td (xyz) Tj ET '
          'BT /F1 12 Tf 40 500 Td (Le patient est revu la semaine prochaine) '
          'Tj ET',
          polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });
  });

  group('sains : lus', () {
    final leger = '0 0 m 500 1000 l 1000 0 l h f\n' * 20;

    test('Type3 légère sans /FontMatrix, en 5 tailles', () {
      expect(_lire(_glypheEnTailles(leger, 5, matrice: (_) => '')),
          startsWith('texte:$_phrase'));
    });

    test('Type3 lourde (400 000) sans /FontMatrix, affichée 50 fois', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': lourd400k}, matrice: '');
      pdf.page(List.filled(50, 'BT /T3 12 Tf 40 600 Td (a) Tj ET').join('\n'),
          polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });

    test('formulaire à /Matrix [0 0 0 0] : Type3 lourde en une taille', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': lourd400k});
      final x = pdf.formulaire('BT /T3 12 Tf 40 600 Td (aaaa) Tj ET',
          ressources: '/Font << /T3 $t3 0 R >>', matrice: '/Matrix [0 0 0 0]');
      pdf.page('/Fm0 Do /Fm0 Do',
          polices: '/T3 $t3 0 R', ressources: '/XObject << /Fm0 $x 0 R >>');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });

    test('Type3 légère en 5 tailles', () {
      expect(_lire(_glypheEnTailles(leger, 5)), startsWith('texte:$_phrase'));
    });

    test('Type3 légère en 2 couleurs', () {
      expect(_lire(_glypheEnEtats(leger, ['0 g', '1 0 0 rg'])),
          startsWith('texte:$_phrase'));
    });

    test('Type3 légère sous motif, 300 affichages', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': leger});
      final motif = _motifPavage(pdf);
      pdf.page('/Pattern cs /P scn BT /T3 12 Tf 40 600 Td (${'a' * 300}) Tj ET',
          polices: '/T3 $t3 0 R', ressources: motif);
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });

    test('glyphe de 400 000 lexèmes affiché 50 fois dans le même état', () {
      // Réimprimé par la bibliothèque : exécuté une fois.
      expect(_lire(_glypheEnEtats(lourd400k, List.filled(50, ''))),
          startsWith('texte:$_phrase'));
    });

    test('alternance de deux tailles (A, B, A, B…) : deux exécutions', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': lourd400k});
      pdf.page(
          [for (var i = 0; i < 40; i++) 'BT /T3 ${10 + i % 2} Tf (a) Tj ET']
              .join('\n'),
          polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });

    test('en-tête en formulaire de 1 000 lexèmes dessiné 200 fois', () {
      final pdf = _Pdf();
      final x = pdf.formulaire('0 0 m 10 10 l S\n' * 200);
      pdf.page(
          [for (var i = 0; i < 200; i++) 'q 1 0 0 1 0 $i cm /X Do Q']
              .join('\n'),
          ressources: '/XObject << /X $x 0 R >>');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });

    test(
        'Type3 lourde (400 000) dans un formulaire dessiné 20 fois par '
        'translation', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': lourd400k});
      final x = pdf.formulaire('BT /T3 12 Tf 40 600 Td (a) Tj ET',
          ressources: '/Font << /T3 $t3 0 R >>');
      pdf.page(
          [for (var i = 1; i <= 20; i++) 'q 1 0 0 1 $i $i cm /X Do Q']
              .join('\n'),
          polices: '/T3 $t3 0 R',
          ressources: '/XObject << /X $x 0 R >>');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });
  });
}
