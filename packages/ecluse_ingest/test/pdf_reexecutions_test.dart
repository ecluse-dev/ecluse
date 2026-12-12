import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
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

/// Refus par la seule marche de la page, sans horloge (P2-601).
///
/// Les contournements de la sonde de #957 exigeaient un refus en moins de
/// 1 s, mesuré à l'horloge murale. Le seuil a été dépassé une fois en CI
/// (1,34 s et 1,03 s, décision 125), puis le test est passé au rejeu ; sur
/// une machine de 2 cœurs chargée de 4 boucles actives, 3 des 30 cas
/// dépassaient 1 s (1,04 à 1,50 s). La durée dépend de la charge ; ce
/// qu'elle gardait n'en dépend pas :
///
/// - le refus a son motif (`plafond_operateurs`) ;
/// - il tombe **avant** toute exécution par la bibliothèque
///   ([PdfMeasureWork.pagesExtracted] à 0) : c'est l'exécution par
///   `pdf_graphics` qui coûtait 1,2 à 14,5 s sur la tête fautive de #957 ;
/// - chaque relevé de la marche reste sous le plafond décodé d'une page
///   (32 Mio, valeur par défaut de [PdfGraphicsTextSource]) : le refus vient
///   de la première page, sans relecture page après page. Le pire cas actuel
///   (8 glyphes distincts de 150 000 `re f`) mesure 27,6 Mo, lus en 0,16 à
///   0,38 s sans charge ;
/// - la règle n'examine pas plus de procédures Type3 que la mesure n'en
///   parcourt (critère de la décision 100, comme
///   `pdf_type3_cout_formulaires_test.dart`).
///
/// Non couvert : un passage de lexique de plus sur des octets déjà comptés
/// ne change aucun de ces relevés (les lexiques ne comptent pas leurs
/// lexèmes).
void _refuseParLaMarche(Uint8List pdf) {
  const plafondPage = 32 * 1024 * 1024;
  final w = PdfMeasureWork();
  final r = ingestPdf(pdf, source: PdfGraphicsTextSource(work: w));
  expect(
      switch (r) {
        IngestRefused(:final code) => code,
        IngestedText() => 'lu',
      },
      _motif);
  expect(w.pagesExtracted, 0, reason: 'refus après exécution de la page');
  // Réserve M1 de la sonde de #988 (P2-603) : aucune page remise avant
  // son jugement, voir `pdf_extraction_apres_jugement_test.dart`.
  expect(w.pagesExtractedBeforeJudgment, 0);
  expect(w.measuredBytes, lessThanOrEqualTo(plafondPage));
  expect(w.ruleDecodedBytes, lessThanOrEqualTo(plafondPage));
  expect(w.prefilteredBytes, lessThanOrEqualTo(plafondPage));
  expect(w.scannedBytes, lessThanOrEqualTo(plafondPage));
  expect(w.type3ProcsJudged, lessThanOrEqualTo(w.type3ProcsWalked));
}

void main() {
  _contournementsSonde();
  _contournementsSonde2();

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

  // P2-574 (décision 117, sonde de #943, 2e passage) : un lexème de tracé de
  // glyphe Type3 comptait au prix d'un `q`. Mesuré sur `pdf_graphics`
  // 16.2.0 (budget levé) : `q` isolé 575 ns par lexème, construction de
  // tracé jamais peinte 46 à 56 ns, `m l l h f` 63 à 80 ns, `re S` 180 à
  // 220 ns. Les témoins « Type3 en tracés », lus sur `main` d'avant #943 en
  // 55 à 644 ms, étaient refusés `plafond_operateurs`.
  group('Type3 en tracés (sonde de #943) : lus', () {
    /// Police Type3 de 26 glyphes (a à z), chacun fait de [lexemes]
    /// lexèmes de tracés peints (`m l l h f`, 11 lexèmes), alphabet
    /// affiché en tailles 1 à [tailles].
    Uint8List alphabet(int lexemes, int tailles) {
      final pdf = _Pdf();
      final trace = ['0 0 m 10 0 l 10 10 l h f'];
      final proc = List.filled((lexemes / 11).ceil(), trace.first).join('\n');
      final t3 = pdf.type3({
        for (var c = 0x61; c <= 0x7A; c++) String.fromCharCode(c): proc,
      });
      pdf.page(
          [
            for (var t = 1; t <= tailles; t++)
              'BT /T3 $t Tf 40 600 Td (abcdefghijklmnopqrstuvwxyz) Tj ET'
          ].join('\n'),
          polices: '/T3 $t3 0 R');
      return pdf.fin();
    }

    for (final lexemes in [1000, 2000, 4000, 8000]) {
      for (final tailles in [5, 10, 20, 40]) {
        test('E$lexemes × $tailles tailles', () {
          expect(
              _lire(alphabet(lexemes, tailles)), startsWith('texte:$_phrase'));
        });
      }
    }

    test('S26 : 26 glyphes de ~7 850 lexèmes, 27 lettres en 10 tailles', () {
      final pdf = _Pdf();
      final proc =
          List.filled(714, '0 0 m 10 0 l 10 10 l h f').join('\n'); // 7 854
      final t3 = pdf.type3({
        for (var c = 0x61; c <= 0x7A; c++) String.fromCharCode(c): proc,
      });
      pdf.page(
          [
            for (var t = 1; t <= 10; t++)
              'BT /T3 ${t * 2} Tf 40 600 Td (lesgrandsvoyagesdhiverzqxk) Tj ET'
          ].join('\n'),
          polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });
  });

  // Contre-témoins : la pondération ne rabat que la construction de tracé
  // et le remplissage ; un tracé jamais peint, un trait ou des `q` restent
  // au prix mesuré.
  group('Type3 en tracés : charges lourdes toujours refusées', () {
    test('tracé jamais peint de 1 600 000 lexèmes en 20 tailles', () async {
      final (code, duree) = await ingestionSousDelai(
          _glypheEnTailles('0 0 m\n${'1 1 l\n' * 533334}', 20),
          delai: const Duration(seconds: 30));
      expect(code, _motif);
      expect(duree, lessThan(const Duration(seconds: 5)));
    });

    test('re S : 26 glyphes de 8 000 lexèmes en 40 tailles', () {
      final pdf = _Pdf();
      final proc = List.filled(1334, '0 0 10 10 re S').join('\n');
      final t3 = pdf.type3({
        for (var c = 0x61; c <= 0x7A; c++) String.fromCharCode(c): proc,
      });
      pdf.page(
          [
            for (var t = 1; t <= 40; t++)
              'BT /T3 $t Tf 40 600 Td (abcdefghijklmnopqrstuvwxyz) Tj ET'
          ].join('\n'),
          polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), _motif);
    });

    test('tracés peints mêlés de q : le q garde son prix', () {
      expect(
          _lire(_glypheEnTailles(
              List.filled(100000, '0 0 m 1 1 l h f q').join('\n'), 20)),
          _motif);
    });
  });
}

// Reprise de #957 (sonde du 12 décembre) : la pondération des lexèmes de
// glyphe était contournable. Chacun de ces PDF est refusé sur `main`
// (`42b325d`) en moins de 120 ms ; sur la première tête de #957, il était
// lu en 1,4 à 8,1 s, jusqu'à 1,4 Go. Exigence du pilote : refusés en moins
// de 1 s.
//
// - Glyphes **distincts** affichés une fois : la bibliothèque décode et
//   analyse chaque procédure (`_opsCache`, par page) au prix plein d'un
//   lexème, que la pondération comptait au tarif d'un tracé.
// - `re f` sur de grands rectangles : environ 1,2 µs par groupe `re f`,
//   que la pondération comptait 0,75 lexème.
void _contournementsSonde() {
  group('Type3 en tracés : contournements de la pondération (sonde de #957)',
      () {
    const grandRect = '-1e6 -1e6 2e6 2e6 re f';

    /// Police de [glyphes] glyphes distincts (lettres a, b…), chacun de
    /// [n] fois [groupe], affichés une fois chacun en taille 50.
    Uint8List distincts(int glyphes, int n, String groupe) {
      final pdf = _Pdf();
      final lettres = [
        for (var i = 0; i < glyphes; i++) String.fromCharCode(0x61 + i)
      ];
      final t3 = pdf.type3({
        for (final l in lettres)
          l: List.filled(n, groupe).join('\n') + (l == 'a' ? '' : ' % $l'),
      });
      pdf.page('BT /T3 50 Tf 40 600 Td (${lettres.join()}) Tj ET',
          polices: '/T3 $t3 0 R');
      return pdf.fin();
    }

    /// Un glyphe de [n] fois [groupe] affiché en 8 tailles ([tailles]),
    /// sur [pages] pages.
    Uint8List enTailles(int n, String groupe, List<num> tailles,
        {int pages = 1}) {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': List.filled(n, groupe).join('\n')});
      for (var p = 0; p < pages; p++) {
        pdf.page(
            [for (final t in tailles) 'BT /T3 $t Tf 40 600 Td (a) Tj ET']
                .join('\n'),
            polices: '/T3 $t3 0 R');
      }
      return pdf.fin();
    }

    final huit = [for (var t = 1; t <= 8; t++) 50 * t];
    final cases = <String, Uint8List Function()>{
      '8 glyphes distincts de 150 000 re f (±1e6), une fois': () =>
          distincts(8, 150000, grandRect),
      '16 glyphes distincts de 75 000 re f (±1e6), une fois': () =>
          distincts(16, 75000, grandRect),
      '8 glyphes distincts de 110 000 m l l h f (1e6), une fois': () =>
          distincts(8, 110000, '0 0 m 1e6 0 l 1e6 1e6 l h f'),
      '8 glyphes distincts de 150 000 re f (10), une fois': () =>
          distincts(8, 150000, '0 0 10 10 re f'),
      '1 glyphe de 150 000 re f (±1e6), Tf 50 à 400': () =>
          enTailles(150000, grandRect, huit),
      '1 glyphe de 150 000 re f (±1e6), Tf 1 à 8': () =>
          enTailles(150000, grandRect, [for (var t = 1; t <= 8; t++) t]),
      '1 glyphe de 150 000 re f (±1e9), Tf 500 à 4 000': () => enTailles(150000,
          '-1e9 -1e9 2e9 2e9 re f', [for (var t = 1; t <= 8; t++) 500 * t]),
      '1 glyphe de 150 000 re f (±1e6), Tf 50 à 400, 5 pages': () =>
          enTailles(150000, grandRect, huit, pages: 5),
      '1 glyphe de 150 000 re f (±1e6), Tf 50 à 400, 20 pages': () =>
          enTailles(150000, grandRect, huit, pages: 20),
    };
    for (final MapEntry(key: nom, value: pdf) in cases.entries) {
      test(nom, () => _refuseParLaMarche(pdf()));
    }

    // Témoin de [_refuseParLaMarche] : le compteur de pages remises à la
    // bibliothèque n'est pas nul quand la page est lue (5 pages lues, 5
    // extractions), sinon « 0 » ne prouverait rien.
    test('témoin : 5 pages saines remises à la bibliothèque', () {
      final w = PdfMeasureWork();
      final r = ingestPdf(enTailles(1000, '0 0 10 10 re f', [10, 20], pages: 5),
          source: PdfGraphicsTextSource(work: w));
      expect(r, isA<IngestedText>());
      expect(w.pagesExtracted, 5);
    });

    // Pires cas admis par la première tête de #957, calibrés juste sous son
    // budget pondéré (`re f` à 0,75 lexème) : lus en 0,4 à 0,7 s avec
    // environ 500 Mo.
    test('1 glyphe de 30 000 re f en 40 tailles', () {
      _refuseParLaMarche(enTailles(
          30000, '0 0 10 10 re f', [for (var t = 1; t <= 40; t++) t]));
    });

    test('26 glyphes de 8 000 lexèmes de re f (±1e6) en 38 tailles', () {
      final pdf = _Pdf();
      final proc = List.filled(1334, grandRect).join('\n');
      final t3 = pdf.type3({
        for (var c = 0x61; c <= 0x7A; c++) String.fromCharCode(c): proc,
      });
      pdf.page(
          [
            for (var t = 1; t <= 38; t++)
              'BT /T3 $t Tf 40 600 Td (abcdefghijklmnopqrstuvwxyz) Tj ET'
          ].join('\n'),
          polices: '/T3 $t3 0 R');
      _refuseParLaMarche(pdf.fin());
    });
  });

  // Témoins voisins de la sonde de #957 (26 glyphes de 8 000 lexèmes en 20
  // tailles), reconstruits : remplissages `re f`, `f*` et courbes `c`,
  // toujours lus. (`re S` et `re B` ne le sont plus : un tracé tracé garde
  // le prix plein, comme sur `main`.)
  group('Type3 en tracés : voisins remplis lus', () {
    for (final groupe in [
      '0 0 10 10 re f',
      '0 0 10 10 re f*',
      '0 0 m 1 2 3 4 5 6 c h f',
    ]) {
      test(groupe, () {
        final pdf = _Pdf();
        final n = (8000 / groupe.split(' ').length).ceil();
        final proc = List.filled(n, groupe).join('\n');
        final t3 = pdf.type3({
          for (var c = 0x61; c <= 0x7A; c++) String.fromCharCode(c): proc,
        });
        pdf.page(
            [
              for (var t = 1; t <= 20; t++)
                'BT /T3 $t Tf 40 600 Td (abcdefghijklmnopqrstuvwxyz) Tj ET'
            ].join('\n'),
            polices: '/T3 $t3 0 R');
        expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
      });
    }
  });
}

// Reprise 2 de #957 (2e passage de la sonde, 12 décembre) : chacun de ces PDF
// est refusé sur `main` (`1bc8ab5`) en moins de 50 ms ; sur la tête
// `52882f8`, il était lu en 1,2 à 14,5 s (machine de la sonde). Exigence du
// pilote : refusés en moins de 1 s.
//
// Cause commune : `1e12`, `1e6`, `2e6` ne sont pas des nombres PDF. Le
// lexique de `pdf_cos` 16.2.0 y lit un nombre (`1`) suivi d'un opérateur
// inconnu (`e12`), exécuté au prix plein d'un opérateur. Le compte pondéré y
// voyait un seul nombre, rabattu au tarif d'une coordonnée de tracé.
void _contournementsSonde2() {
  group('Type3 en tracés : contournements du 2e passage (sonde de #957)', () {
    String fois(int n, String s) => List.filled(n, s).join('\n');
    String repete(int n, String s) => List.filled(n, s).join(' ');

    const vy = '1e12 1e12 -1e12 1e12 v 1e12 -1e12 1 0 y';
    const cGeant = '1e12 1e12 -1e12 1e12 1 0 c';
    const grandRect = '-1e6 -1e6 2e6 2e6 re f';

    /// Glyphe [proc] affiché dans les tailles [tailles], sur [pages] pages,
    /// avec [matrice] en `/FontMatrix` si donnée.
    Uint8List glyphe(String proc, Iterable<num> tailles,
        {int pages = 1, String? matrice}) {
      final pdf = _Pdf();
      final t3 = matrice == null
          ? pdf.type3({'a': proc})
          : pdf.type3({'a': proc}, matrice: matrice);
      for (var p = 0; p < pages; p++) {
        pdf.page(
            [for (final t in tailles) 'BT /T3 $t Tf 40 600 Td (a) Tj ET']
                .join('\n'),
            polices: '/T3 $t3 0 R');
      }
      return pdf.fin();
    }

    final cent = [for (var t = 1; t <= 100; t++) t];
    final dixAMille = [for (var t = 10; t <= 1000; t += 10) t];
    const une = [50];

    final cases = <String, Uint8List Function()>{
      // Courbes « géantes », ré-exécutées (CONTOURNEMENT).
      '540 tracés de 25 v y géants + f, 100 tailles': () =>
          glyphe(fois(540, '0 0 m ${repete(25, vy)} f'), cent),
      '540 tracés de 25 v y à 1e30 + f, 100 tailles': () => glyphe(
          fois(540, '0 0 m ${repete(25, vy.replaceAll('e12', 'e30'))} f'),
          cent),
      '540 tracés de 25 v y géants + n, 100 tailles': () =>
          glyphe(fois(540, '0 0 m ${repete(25, vy)} n'), cent),
      '540 tracés de 25 v y géants + f, 100 tailles, 5 pages': () =>
          glyphe(fois(540, '0 0 m ${repete(25, vy)} f'), cent, pages: 5),
      '500 tracés de 50 c géants + f, 100 tailles': () =>
          glyphe(fois(500, '0 0 m ${repete(50, cGeant)} f'), cent),
      // Construction rabattue à la première exécution (1 affichage).
      '8 000 tracés de 50 × (l l) à 1e6 + f (2,4 M), une fois': () => glyphe(
          fois(8000, '0 0 m ${repete(50, '1e6 1e6 l -1e6 1e6 l')} f'), une),
      '7 000 tracés de 50 c géants + f, une fois': () =>
          glyphe(fois(7000, '0 0 m ${repete(50, cGeant)} f'), une),
      '9 000 tracés de 25 v y géants + f, une fois': () =>
          glyphe(fois(9000, '0 0 m ${repete(25, vy)} f'), une),
      // `re f`, `m l f`, `c f` sous le budget pondéré (LOURD).
      '7 400 re f (±1e6), 100 tailles': () =>
          glyphe(fois(7400, grandRect), cent),
      '1 880 re f (±1e6), 400 tailles': () =>
          glyphe(fois(1880, grandRect), [for (var t = 1; t <= 400; t++) t]),
      '7 400 re f (±1e9), Tf 10 à 1 000': () =>
          glyphe(fois(7400, '-1e9 -1e9 2e9 2e9 re f'), dixAMille),
      '7 400 re f (±1e6), 100 tailles, 5 pages': () =>
          glyphe(fois(7400, grandRect), cent, pages: 5),
      '10 800 m l f (1e6), 100 tailles': () =>
          glyphe(fois(10800, '0 0 m 1e6 1e6 l f'), cent),
      '8 000 m l l h f (1e6), 100 tailles': () =>
          glyphe(fois(8000, '0 0 m 1e6 0 l 1e6 1e6 l h f'), cent),
      '7 000 m c f géants, 100 tailles': () =>
          glyphe(fois(7000, '0 0 m $cGeant f'), cent),
      '7 000 m c f (±1e6), Tf 10 à 1 000': () => glyphe(
          fois(7000, '0 0 m ${cGeant.replaceAll('e12', 'e6')} f'), dixAMille),
      '7 000 m c f géants, /FontMatrix [1000 0 0 1000 0 0]': () => glyphe(
          fois(7000, '0 0 m $cGeant f'), cent,
          matrice: '/FontMatrix [1000 0 0 1000 0 0]'),
      // `n` rabattu.
      '300 000 m l n (1e6), une fois, 5 pages': () =>
          glyphe(fois(300000, '0 0 m 1e6 1e6 l n'), une, pages: 5),
    };
    for (final MapEntry(key: nom, value: pdf) in cases.entries) {
      test(nom, () => _refuseParLaMarche(pdf()));
    }

    test(
        'glyphe de 7 400 re f (±1e6) en 100 tailles dans un formulaire, '
        'Do × 10', () {
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': fois(7400, grandRect)});
      final x =
          pdf.formulaire(_tailles(100), ressources: '/Font << /T3 $t3 0 R >>');
      pdf.page(List.filled(10, '/X Do').join('\n'),
          polices: '/T3 $t3 0 R', ressources: '/XObject << /X $x 0 R >>');
      _refuseParLaMarche(pdf.fin());
    });
  });

  // Même construction en petites coordonnées (nombres PDF valides) : la
  // sonde la lit en 349 à 395 ms, sous l'étalon de `main` (900 000 `q`,
  // 575 ms). Elle reste lue : c'est la taille du lexème, pas la coordonnée,
  // qui coûte.
  group('Type3 en tracés : mêmes constructions en nombres valides, lues', () {
    test('540 tracés de 25 v y petits + f, 100 tailles', () {
      final proc = List.filled(540,
              '0 0 m ${List.filled(25, '1 2 3 4 v 5 6 1 0 y').join(' ')} f')
          .join('\n');
      final pdf = _Pdf();
      final t3 = pdf.type3({'a': proc});
      pdf.page(_tailles(100), polices: '/T3 $t3 0 R');
      expect(_lire(pdf.fin()), startsWith('texte:$_phrase'));
    });
  });
}
