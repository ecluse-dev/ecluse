import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-546 : trois contournements du budget d'exécutions de formulaires
/// (P2-502), relevés par la sonde de #907 et présents avant P2-502 aussi.
///
/// 1. `/X` et son `Do` dans deux flux de `/Contents` : la bibliothèque les
///    joint en un seul flux logique (`PdfPage.contentBytes`, séparateur
///    0x0A), le relevé des `Do` lisait chaque flux à part. Un même flux cité
///    plusieurs fois dans `/Contents` n'était relu qu'une fois.
/// 2. Motif de pavage dont la cellule dessine des formulaires, rempli par
///    plusieurs opérations de peinture : `pdf_graphics` exécute la cellule à
///    chaque remplissage (jusqu'à 3 fois quand moins de 4 carreaux), il était
///    compté une fois.
/// 3. Formulaire qui se cite lui-même (directement ou par un cycle) : la
///    bibliothèque le ré-exécute jusqu'à 16 niveaux, il comptait pour une
///    exécution. Refusé comme imbrication excessive (au-delà de 8 niveaux,
///    P2-466).
///
/// Sur `main`, les témoins piégés durent plus de 18 s ou bouclent (sonde de
/// #907) ; ici, les verdicts sont pris avant toute exécution par la
/// bibliothèque, sans horloge. Textes inventés.

const _plafond = 'plafond_executions_formulaires';
const _imbrication = 'imbrication_excessive';

(String, PdfMeasureWork) _lire(Uint8List pdf) {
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

/// Constructeur minimal : objets numérotés à partir de 1, le catalogue
/// (objet 1) et l'arbre des pages posés par [finir].
final class _Pdf {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];

  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int contenu(String texte) {
    final o = latin1.encode(texte);
    return ajoute('<< /Length ${o.length} >>', o);
  }

  late final int police =
      ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>');

  /// Formulaire ; [ressources] null : pas de `/Resources` (hérite de
  /// l'appelant).
  int formulaire(String contenu, String? ressources) {
    final o = latin1.encode(contenu);
    final r = ressources == null ? '' : '/Resources << $ressources >> ';
    return ajoute(
        '<< /Type /XObject /Subtype /Form /BBox [0 0 10 10] $r'
        '/Length ${o.length} >>',
        o);
  }

  /// Chaîne de [k] formulaires, chacun dessinant [m] fois le suivant, le
  /// dernier affichant « x » : 1 + m + … + m^(k-1) exécutions par `Do`.
  int chaine(int k, int m) {
    var suivant =
        formulaire('BT /F1 1 Tf (x) Tj ET', '/Font << /F1 $police 0 R >>');
    for (var i = 1; i < k; i++) {
      suivant = formulaire(
          List.filled(m, '/X Do').join(' '), '/XObject << /X $suivant 0 R >>');
    }
    return suivant;
  }

  /// Motif de pavage colorié, cellule 10 × 10.
  int motif(String contenu, String ressources) {
    final o = latin1.encode(contenu);
    return ajoute(
        '<< /Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
        '/BBox [0 0 10 10] /XStep 10 /YStep 10 '
        '/Resources << $ressources >> /Length ${o.length} >>',
        o);
  }

  /// Police composite (Type0, Identity-H) dont la police descendante
  /// incorpore un programme TrueType ([_ttfCarre]) : `pdf_graphics` a les
  /// contours de ses glyphes et remplit le texte avec le motif de pavage en
  /// exécutant la cellule (reprise 2, sonde de #921). Le code `<0001>`
  /// affiche un carré.
  late final int policeIncorporee = () {
    final f = _ttfCarre();
    final programme = ajoute('<< /Length ${f.length} >>', f);
    final descripteur = ajoute('<< /Type /FontDescriptor /FontName /Carre '
        '/Flags 4 /FontBBox [0 0 1000 1000] /ItalicAngle 0 /Ascent 1000 '
        '/Descent 0 /CapHeight 1000 /StemV 80 /FontFile2 $programme 0 R >>');
    final cid = ajoute('<< /Type /Font /Subtype /CIDFontType2 '
        '/BaseFont /Carre /CIDSystemInfo << /Registry (Adobe) '
        '/Ordering (Identity) /Supplement 0 >> '
        '/FontDescriptor $descripteur 0 R /CIDToGIDMap /Identity /DW 1000 >>');
    return ajoute('<< /Type /Font /Subtype /Type0 /BaseFont /Carre '
        '/Encoding /Identity-H /DescendantFonts [$cid 0 R] >>');
  }();

  /// [contents] : texte à mettre après `/Contents` (référence ou tableau) ;
  /// [polices] : entrées ajoutées au dictionnaire `/Font` de la page.
  Uint8List finir(String ressources, String contents, {String polices = ''}) {
    final parent = objets.length + 2;
    final page = ajoute('<< /Type /Page /Parent $parent 0 R '
        '/MediaBox [0 0 612 792] /Resources << /Font << /F1 $police 0 R '
        '$polices>> $ressources >> /Contents $contents >>');
    ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
    objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
    return pdfObjets(objets, flux);
  }
}

/// Programme TrueType minimal (synthétique) : deux glyphes, `.notdef` vide
/// et un carré de 1 000 unités en glyphe 1. Tables `head`, `hhea`, `hmtx`,
/// `loca` (longue), `glyf` et `maxp` : ce que lit `pdf_graphics` 16.2.0
/// (`TrueTypeFont.parse`) pour donner les contours.
Uint8List _ttfCarre() {
  void u16(BytesBuilder o, int v) => o.add([(v >> 8) & 255, v & 255]);
  void u32(BytesBuilder o, int v) {
    u16(o, (v >> 16) & 0xFFFF);
    u16(o, v & 0xFFFF);
  }

  final head = Uint8List(54);
  head[18] = 0x03; // unitsPerEm = 1 000
  head[19] = 0xE8;
  head[51] = 1; // indexToLocFormat : loca longue
  final maxp = BytesBuilder();
  u32(maxp, 0x00005000);
  u16(maxp, 2);
  final hhea = Uint8List(36)..[35] = 2; // numberOfHMetrics
  final hmtx = BytesBuilder();
  for (var i = 0; i < 2; i++) {
    u16(hmtx, 1000);
    u16(hmtx, 0);
  }
  final g = BytesBuilder();
  for (final v in [1, 0, 0, 1000, 1000, 3, 0]) {
    u16(g, v); // contours, boîte, fin du contour, instructions
  }
  g.add([1, 1, 1, 1]); // quatre points sur la courbe, deltas sur 16 bits
  for (final d in [0, 1000, 0, -1000, 0, 0, 1000, 0]) {
    u16(g, d & 0xFFFF);
  }
  final glyf = g.takeBytes();
  final loca = BytesBuilder();
  for (final v in [0, 0, glyf.length]) {
    u32(loca, v);
  }
  final tables = <String, Uint8List>{
    'glyf': glyf,
    'head': head,
    'hhea': hhea,
    'hmtx': hmtx.takeBytes(),
    'loca': loca.takeBytes(),
    'maxp': maxp.takeBytes(),
  };
  final out = BytesBuilder();
  u32(out, 0x00010000);
  u16(out, tables.length);
  out.add(Uint8List(6));
  var position = 12 + 16 * tables.length;
  final corps = BytesBuilder();
  for (final MapEntry(key: tag, value: octets) in tables.entries) {
    out.add(ascii.encode(tag));
    u32(out, 0);
    u32(out, position);
    u32(out, octets.length);
    final bourrage = (4 - octets.length % 4) % 4;
    corps
      ..add(octets)
      ..add(Uint8List(bourrage));
    position += octets.length + bourrage;
  }
  out.add(corps.takeBytes());
  return out.takeBytes();
}

const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';

/// Cas 1 : `/X` en fin de premier flux, [n] - 1 fois le flux `Do /X` (le
/// même objet, ou [distincts] objets), puis `Do`. X = chaîne 5 × 8
/// (4 681 exécutions par `Do`).
Uint8List _doCoupe(int n, {bool distincts = false, int k = 5, int m = 8}) {
  final p = _Pdf();
  final x = p.chaine(k, m);
  final debut = p.contenu('$_entete\n/X');
  final milieu = distincts ? -1 : p.contenu('Do /X');
  final refs = <String>['$debut 0 R'];
  for (var i = 1; i < n; i++) {
    refs.add('${distincts ? p.contenu('Do /X') : milieu} 0 R');
  }
  refs.add('${p.contenu('Do')} 0 R');
  return p.finir('/XObject << /X $x 0 R >>', '[${refs.join(' ')}]');
}

/// Cas 2 : motif `/P` dont la cellule dessine X (chaîne [k] × [m]), rempli
/// [remplissages] fois.
Uint8List _motifReutilise(int remplissages, {int k = 5, int m = 8}) {
  final p = _Pdf();
  final x = p.chaine(k, m);
  final motif = p.motif('/X Do', '/XObject << /X $x 0 R >>');
  final c = p.contenu('$_entete\n/Pattern cs /P scn\n'
      '${List.filled(remplissages, '0 0 10 10 re f').join('\n')}');
  return p.finir('/Pattern << /P $motif 0 R >>', '$c 0 R');
}

/// Reprise (sonde de #921, S7 à S9, T01 à T09) : ressources partagées. Le
/// formulaire Fm0 a pour `/Resources` le dictionnaire de la page, qui le
/// contient ; son contenu est [contenuFm0], celui de la page `/Fm0 Do`
/// après l'en-tête. Une police, un état graphique et un espace de couleur
/// portent aussi le nom `Fm0`.
Uint8List _ressourcesPartagees(String contenuFm0) {
  final p = _Pdf();
  final police = p.police;
  final r = p.objets.length + 1;
  final f = r + 1;
  expect(
      p.ajoute('<< /Font << /F1 $police 0 R /Fm0 $police 0 R >> '
          '/ExtGState << /Fm0 << /CA 1 >> >> '
          '/ColorSpace << /Fm0 /DeviceRGB >> '
          '/XObject << /Fm0 $f 0 R >> >>'),
      r);
  final o = latin1.encode(contenuFm0);
  expect(
      p.ajoute(
          '<< /Type /XObject /Subtype /Form /BBox [0 0 10 10] '
          '/Resources $r 0 R /Length ${o.length} >>',
          o),
      f);
  final c = p.contenu('$_entete\n/Fm0 Do');
  final parent = p.objets.length + 2;
  final page = p.ajoute('<< /Type /Page /Parent $parent 0 R '
      '/MediaBox [0 0 612 792] /Resources $r 0 R /Contents $c 0 R >>');
  p.ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  p.objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
  return pdfObjets(p.objets, p.flux);
}

/// Reprise (sonde de #921, S10, S11) : page dont le contenu, après
/// l'en-tête, est [contenu] ; motif `/P` dont la cellule dessine une fois X,
/// formulaire qui dessine [traits] fois un formulaire de traits (cellule :
/// 1 + 1 + [traits] exécutions).
Uint8List _motifUnique(String contenu, int traits) {
  final p = _Pdf();
  final trait = p.formulaire('0 0 m 1 1 l S', '');
  final x = p.formulaire(
      List.filled(traits, '/T Do').join(' '), '/XObject << /T $trait 0 R >>');
  final motif = p.motif('/X Do', '/XObject << /X $x 0 R >>');
  final c = p.contenu('$_entete\n$contenu');
  return p.finir('/Pattern << /P $motif 0 R >>', '$c 0 R');
}

/// Motif `/P` dont la cellule dessine X (chaîne 5 × 8, 4 681 exécutions),
/// choisi par [choix], puis 50 fois [remplissage]. La page a `/F1`
/// (Helvetica, non incorporée) et `/F2` ([_Pdf.policeIncorporee]).
Uint8List _piege50(String choix, String remplissage) {
  final p = _Pdf();
  final x = p.chaine(5, 8);
  final motif = p.motif('/X Do', '/XObject << /X $x 0 R >>');
  final f2 = p.policeIncorporee;
  final c = p.contenu('$_entete\n$choix\n'
      '${List.filled(50, remplissage).join('\n')}');
  return p.finir('/Pattern << /P $motif 0 R >>', '$c 0 R',
      polices: '/F2 $f2 0 R ');
}

/// Reprise 2 (sonde de #921, H01 à H11) : page qui affiche [lignes] fois
/// [ligne] en Helvetica (non incorporée), texte rempli avec le motif `/P`
/// choisi par [avant] ; cellule de 1 + [traits] formulaires. [flux] : le
/// texte est réparti dans autant de flux de page.
Uint8List _texteMotif(int lignes, int traits,
    {String ligne = '(ligne) Tj 0 -1 Td',
    String avant = '/Pattern cs /P scn',
    String apres = '',
    int flux = 1}) {
  final p = _Pdf();
  final trait = p.formulaire('0 0 m 1 1 l S', '');
  final x = p.formulaire(
      List.filled(traits, '/T Do').join(' '), '/XObject << /T $trait 0 R >>');
  final motif = p.motif('/X Do', '/XObject << /X $x 0 R >>');
  final refs = <String>['${p.contenu('$_entete\n$avant')} 0 R'];
  for (var i = 0; i < flux; i++) {
    refs.add('${p.contenu('BT /F1 1 Tf 12 TL 72 700 Td\n'
        '${List.filled(lignes ~/ flux, ligne).join('\n')}\nET')} 0 R');
  }
  if (apres.isNotEmpty) refs.add('${p.contenu(apres)} 0 R');
  return p.finir('/Pattern << /P $motif 0 R >>', '[${refs.join(' ')}]');
}

/// P2-579 : comme [_piege50], la page ayant aussi `/F3`, police Type3 dont
/// le glyphe `a` remplit un carré (avec la couleur, donc le motif, héritée).
Uint8List _piege50Type3(String choix, String remplissage) {
  final p = _Pdf();
  final x = p.chaine(5, 8);
  final motif = p.motif('/X Do', '/XObject << /X $x 0 R >>');
  final f2 = p.policeIncorporee;
  final glyphe = p.contenu('1000 0 d0 0 0 500 500 re f');
  final f3 = p.ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $glyphe 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
  final c = p.contenu('$_entete\n$choix\n'
      '${List.filled(50, remplissage).join('\n')}');
  return p.finir('/Pattern << /P $motif 0 R >>', '$c 0 R',
      polices: '/F2 $f2 0 R /F3 $f3 0 R ');
}

/// Reprise 1 de P2-579 (sonde de #965, R01 à R04) : comme [_piege50Type3],
/// avec trois contenus imbriqués à `Q` déséquilibrés possibles : le
/// formulaire `/Fm` ([formulaire], sans `/Resources` : il hérite de ceux de
/// la page), le glyphe `a` de `/F3` ([glyphe]) et la cellule du motif `/P2`
/// ([cellule]). [repetitions] affichages de [remplissage].
Uint8List _piegePile(String choix, String remplissage,
    {String formulaire = '',
    String glyphe = '1000 0 d0',
    String cellule = '0 0 1 1 re f',
    int repetitions = 50}) {
  final p = _Pdf();
  final x = p.chaine(5, 8);
  final motif = p.motif('/X Do', '/XObject << /X $x 0 R >>');
  final motif2 = p.motif(cellule, '');
  final f2 = p.policeIncorporee;
  final fm = p.formulaire(formulaire, null);
  final g = p.contenu(glyphe);
  final f3 = p.ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $g 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
  final c = p.contenu('$_entete\n$choix\n'
      '${List.filled(repetitions, remplissage).join('\n')}');
  return p.finir(
      '/Pattern << /P $motif 0 R /P2 $motif2 0 R >> '
          '/XObject << /Fm $fm 0 R >>',
      '$c 0 R',
      polices: '/F2 $f2 0 R /F3 $f3 0 R ');
}

/// Témoin piégé : lu dans un isolat tué après 10 s (sur `main`, il dure
/// plus de 18 s ou boucle) ; refusé avec [motif] en moins de 1 s.
Future<void> _refuse(Uint8List pdf, String motif) async {
  final (code, duree) = await ingestionSousDelai(pdf);
  expect(code, motif);
  expect(duree, lessThan(const Duration(seconds: 1)));
}

void main() {
  _p2592();
  group('1. Do coupé entre deux flux de page', () {
    test('même flux cité 99 fois : 100 Do comptés, refusé',
        () => _refuse(_doCoupe(100), _plafond));

    test('99 flux distincts : refusé',
        () => _refuse(_doCoupe(100, distincts: true), _plafond));

    test('400 flux : refusé', () => _refuse(_doCoupe(400), _plafond));

    test('témoin sain à plusieurs flux : lu, Do comptés à travers les flux',
        () {
      // 3 Do de X = chaîne 3 × 2 (7 exécutions chacun).
      final (code, w) = _lire(_doCoupe(3, k: 3, m: 2));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.formExecutions, 3 * 7);
    });
  });

  group('2. motif de pavage réutilisé', () {
    test('50 remplissages d\'un motif qui dessine une chaîne 5 × 8 : refusé',
        () => _refuse(_motifReutilise(50), _plafond));

    test('400 remplissages : refusé',
        () => _refuse(_motifReutilise(400), _plafond));

    test('un seul remplissage : lu (3 exécutions de cellule au plus)', () {
      final (code, w) = _lire(_motifReutilise(1));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      // Le motif lui-même, puis 4 681 par exécution de cellule : 3 pour le
      // seul remplissage fait avec le motif (le `Tj` de l'en-tête, fait
      // avant de le choisir, ne compte plus : reprise, sonde de #921).
      expect(w.formExecutions, 1 + 3 * 4681);
    });

    test('témoin sain : motif sans formulaire, 2 000 remplissages, lu', () {
      final p = _Pdf();
      final motif = p.motif('0 0 5 5 re f', '');
      final c = p.contenu('$_entete\n/Pattern cs /P scn\n'
          '${List.filled(2000, '0 0 10 10 re f').join('\n')}');
      final (code, w) =
          _lire(p.finir('/Pattern << /P $motif 0 R >>', '$c 0 R'));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(w.formExecutions, 1);
    });

    group('un seul remplissage, beaucoup de peintures (sonde de #921)', () {
      // Sur la tête de #921, refusés `plafond_executions_formulaires` :
      // toute peinture de la page multipliait la cellule. Sur `main` : lus.
      test('S10 : 5 000 Tj, fond rempli une fois, cellule de 15 formulaires',
          () {
        final lignes = List.filled(5000, '(ligne) Tj 0 -1 Td').join('\n');
        final (code, w) = _lire(_motifUnique(
            'q /Pattern cs /P scn 0 0 612 792 re f Q\n'
            'BT /F1 1 Tf 72 700 Td\n$lignes\nET',
            14));
        expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
        // Le motif, puis 3 exécutions de cellule (15 formulaires) pour le
        // seul remplissage fait avec lui.
        expect(w.formExecutions, 1 + 3 * 15);
      });

      test('S11 : 1 000 re f en couleur unie, une zone hachurée (71)', () {
        final cases = List.filled(1000, '0 0 5 5 re f').join('\n');
        final (code, w) = _lire(_motifUnique(
            '0.5 g\n$cases\n/Pattern cs /P scn 0 0 50 50 re f\n0 g\n$cases',
            70));
        expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
        // Cellule : X et ses 70 formulaires de traits, 71 exécutions.
        expect(w.formExecutions, 1 + 3 * 71);
      });
    });

    group('remplissages faits avec le motif : toujours comptés', () {
      // X = chaîne 5 × 8 : 50 remplissages avec le motif, quelle que soit la
      // façon de le choisir, dépassent le plafond.
      Uint8List piege(String choix, String remplissage) =>
          _piege50(choix, remplissage);

      test(
          'choisi par sc',
          () =>
              _refuse(piege('/Pattern cs /P sc', '0 0 10 10 re f'), _plafond));
      test(
          'motif non colorié (composantes puis nom)',
          () => _refuse(
              piege('/Pattern cs 0.2 0.4 0.6 /P scn', '0 0 10 10 re f*'),
              _plafond));
      test(
          'remplissages dans q … Q',
          () => _refuse(
              piege('/Pattern cs /P scn', 'q 0 0 10 10 re f Q'), _plafond));
      test(
          'choisi dans q, rempli après une couleur unie rétablie par Q',
          () => _refuse(
              piege(
                  '/Pattern cs /P scn q 0 g 0 0 1 1 re f Q', '0 0 10 10 re B'),
              _plafond));
    });

    group('texte rempli par un motif (reprise 2, sonde de #921)', () {
      // `pdf_graphics` 16.2.0 (`_showText`) n'exécute la cellule pour un
      // texte que si la police a des contours (programme incorporé) ou est
      // Type3, en mode de rendu qui remplit (0, 2, 4, 6). Sur la tête de
      // #921, toute police comptait : ces PDF, lus sur `main` en 0 à 21 ms,
      // étaient refusés `plafond_executions_formulaires`.
      final cas = <String, Uint8List Function()>{
        'H01 : 1 000 Tj, cellule 71': () => _texteMotif(1000, 70),
        'H02 : 2 500 Tj, cellule 31': () => _texteMotif(2500, 30),
        'H03 : 5 000 Tj, cellule 15': () => _texteMotif(5000, 14),
        'H04 : 1 200 TJ, cellule 71': () =>
            _texteMotif(1200, 70, ligne: '[(li) -20 (gne)] TJ 0 -1 Td'),
        "H05 : 1 500 ', cellule 51": () =>
            _texteMotif(1500, 50, ligne: "(ligne) '"),
        'H06 : 3 000 Tj, cellule 25': () => _texteMotif(3000, 24),
        'H07 : 600 Tj, cellule 121': () => _texteMotif(600, 120),
        'H08 : 2 000 Tj sur deux autres flux, cellule 41': () =>
            _texteMotif(2000, 40, flux: 2),
        'H09 : q … 1 000 Tj … Q, cellule 71': () =>
            _texteMotif(1000, 70, avant: 'q /Pattern cs /P scn', apres: 'Q'),
        'H10 : 7 000 Tj, cellule 11': () => _texteMotif(7000, 10),
        'H11 : 800 lignes de nom, cellule 91': () =>
            _texteMotif(800, 90, ligne: '(Mme QUIBBLE Ernestine) Tj 0 -1 Td'),
        'D08 : 50 Tj, cellule chaîne 5 × 8': () =>
            _piege50('/Pattern cs /P scn BT /F1 1 Tf', '(x) Tj'),
        'D11 : 50 ", cellule chaîne 5 × 8': () =>
            _piege50('/Pattern cs /P scn BT /F1 1 Tf', '0 0 (x) "'),
        'police incorporée en mode trait (1 Tr)': () =>
            _piege50('/Pattern cs /P scn BT /F2 1 Tf 1 Tr', '<0001> Tj'),
        'police incorporée, Tf effacé par une couleur unie': () =>
            _piege50('/Pattern cs /P scn 0 g BT /F2 1 Tf', '<0001> Tj'),
      };
      for (final MapEntry(key: nom, value: pdf) in cas.entries) {
        test('$nom : lu', () {
          final (code, w) = _lire(pdf());
          expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
          // Aucun remplissage relevé avec le motif : compté comme un
          // remplissage (motif cité, au plus 3 exécutions de cellule).
          expect(w.formExecutions, lessThan(20000));
        });
      }

      test('H01 : le motif compte pour un seul remplissage', () {
        final (_, w) = _lire(_texteMotif(1000, 70));
        expect(w.formExecutions, 1 + 3 * 71);
      });

      // Police incorporée : la cellule est exécutée à chaque affichage (10
      // `Tj` avec la chaîne 5 × 8 : plus d'une seconde, mesuré).
      final pieges = <String, (String, String)>{
        'police incorporée, 50 Tj': (
          '/Pattern cs /P scn BT /F2 1 Tf',
          '<0001> Tj'
        ),
        'police incorporée, 50 TJ': (
          '/Pattern cs /P scn BT /F2 1 Tf',
          '[<0001> -10 <0001>] TJ'
        ),
        'police incorporée en mode 2 (remplit et trace)': (
          '/Pattern cs /P scn BT /F2 1 Tf 2 Tr',
          '<0001> Tj'
        ),
        'police incorporée rétablie par Q': (
          'BT /F2 1 Tf ET q BT /F1 1 Tf 1 Tr ET Q /Pattern cs /P scn BT',
          '<0001> Tj'
        ),
        'police incorporée choisie avant le motif, dans BT … ET répétés': (
          'BT /F2 1 Tf ET /Pattern cs /P scn',
          'BT <0001> Tj ET'
        ),
      };
      for (final MapEntry(key: nom, value: (choix, remplissage))
          in pieges.entries) {
        test('$nom : refusé',
            () => _refuse(_piege50(choix, remplissage), _plafond));
      }

      // P2-572 (sonde de #921, 3e passage, E11 et E12) : `_showText` de
      // `pdf_graphics` 16.2.0 ne construit aucun glyphe quand la taille de
      // police est nulle (`emScale == 0`), et une chaîne vide n'a aucun
      // contour (`_glyphOutlinePath` nul) : la cellule n'est pas exécutée.
      // Lus en 0 ms sur `main` d'avant #921, refusés `plafond` ensuite.
      final sains = <String, (String, String)>{
        'E11 : police incorporée de taille 0, 50 Tj': (
          '/Pattern cs /P scn BT /F2 0 Tf',
          '<0001> Tj'
        ),
        'E12 : police incorporée, 50 Tj de chaîne vide': (
          '/Pattern cs /P scn BT /F2 1 Tf',
          '<> Tj'
        ),
        'taille 0.0 (réel), 50 TJ': (
          '/Pattern cs /P scn BT /F2 0.0 Tf',
          '[<0001> -10 <0001>] TJ'
        ),
        'taille absente (lue 0 par la bibliothèque)': (
          '/Pattern cs /P scn BT /F2 Tf',
          '<0001> Tj'
        ),
        'TJ de chaînes vides': (
          '/Pattern cs /P scn BT /F2 1 Tf',
          '[<> -10 <>] TJ'
        ),
        "' et \" de chaîne vide": (
          '/Pattern cs /P scn BT /F2 1 Tf',
          "<> ' 0 0 <> \""
        ),
      };
      // P2-587 (décision 120, règle 4) : une chaîne non vide affichée en
      // taille nulle n'est pas extraite par la bibliothèque ; ces trois PDF
      // ne sont plus lus sans elle, mais refusés avec motif, toujours sans
      // exécuter la cellule et en moins de 1 s.
      const tailleNulle = {
        'E11 : police incorporée de taille 0, 50 Tj',
        'taille 0.0 (réel), 50 TJ',
        'taille absente (lue 0 par la bibliothèque)',
      };
      for (final MapEntry(key: nom, value: (choix, remplissage))
          in sains.entries) {
        final refus = tailleNulle.contains(nom);
        test('$nom : ${refus ? 'refusé' : 'lu'} en moins de 1 s', () async {
          final pdf = _piege50(choix, remplissage);
          final attendu = refus
              ? equals(pdfRefusalZeroSizeText)
              : startsWith('texte:Patient ZORGLUB Norbert');
          final (code, w) = _lire(pdf);
          expect(code, attendu);
          // Aucun remplissage relevé : le motif compte pour un (1 + 3 × 4 681).
          expect(w.formExecutions, 1 + 3 * 4681);
          final (verdict, duree) = await ingestionSousDelai(pdf);
          expect(verdict, attendu);
          expect(duree, lessThan(const Duration(seconds: 1)));
        });
      }

      // Contre-témoins : la règle de #921 reste en place dès qu'une taille
      // non nulle ou une chaîne non vide affiche un glyphe, y compris pour
      // les variantes des pièges de la reprise 2 de #921 que la suite ne
      // couvrait pas encore.
      final toujours = <String, (String, String)>{
        "piège de #921 en '": ('/Pattern cs /P scn BT /F2 1 Tf', "<0001> '"),
        'piège de #921 en mode 4': (
          '/Pattern cs /P scn BT /F2 1 Tf 4 Tr',
          '<0001> Tj'
        ),
        'piège de #921 en mode 6': (
          '/Pattern cs /P scn BT /F2 1 Tf 6 Tr',
          '<0001> Tj'
        ),
        'piège de #921 en mode 2.0': (
          '/Pattern cs /P scn BT /F2 1 Tf 2.0 Tr',
          '<0001> Tj'
        ),
        'piège de #921, nom échappé /F#32': (
          '/Pattern cs /P scn BT /F#32 1 Tf',
          '<0001> Tj'
        ),
        'piège de #921, Tr avant Tf': (
          '/Pattern cs /P scn BT 2 Tr /F2 1 Tf',
          '<0001> Tj'
        ),
        'taille 0 puis 1': (
          '/Pattern cs /P scn BT /F2 0 Tf /F2 1 Tf',
          '<0001> Tj'
        ),
        'taille 0 dans q … Q, taille 1 rétablie': (
          '/Pattern cs /P scn BT /F2 1 Tf q /F2 0 Tf Q',
          '<0001> Tj'
        ),
        'taille négative': ('/Pattern cs /P scn BT /F2 -1 Tf', '<0001> Tj'),
        'taille minuscule (0.001)': (
          '/Pattern cs /P scn BT /F2 0.001 Tf',
          '<0001> Tj'
        ),
        'TJ dont une seule chaîne est non vide': (
          '/Pattern cs /P scn BT /F2 1 Tf',
          '[<> -10 <0001>] TJ'
        ),
        'chaîne vide puis chaîne pleine': (
          '/Pattern cs /P scn BT /F2 1 Tf',
          '<> Tj <0001> Tj'
        ),
        '" dont la chaîne est pleine': (
          '/Pattern cs /P scn BT /F2 1 Tf',
          '0 0 <0001> "'
        ),
      };
      for (final MapEntry(key: nom, value: (choix, remplissage))
          in toujours.entries) {
        test('$nom : refusé',
            () => _refuse(_piege50(choix, remplissage), _plafond));
      }
    });

    test('témoin sain : motif à un logo, 50 remplissages, lu', () {
      final (code, w) = _lire(_motifReutilise(50, k: 1, m: 1));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      // 50 `f` faits avec le motif, 3 exécutions de cellule chacun.
      expect(w.formExecutions, 1 + 50 * 3);
    });
  });

  group('3. formulaire qui se cite', () {
    test('formulaire qui se dessine 10 fois : refusé', () async {
      final p = _Pdf();
      // Objet suivant : le formulaire lui-même.
      final soi = p.objets.length + 2;
      final police = p.police;
      final x = p.formulaire(
          'BT /F1 1 Tf (x) Tj ET ${List.filled(10, '/X Do').join(' ')}',
          '/Font << /F1 $police 0 R >> /XObject << /X $soi 0 R >>');
      expect(x, soi);
      final c = p.contenu('$_entete\n${List.filled(10, '/X Do').join(' ')}');
      await _refuse(
          p.finir('/XObject << /X $x 0 R >>', '$c 0 R'), _imbrication);
    });

    test('formulaire qui ne se dessine qu\'une fois : refusé aussi', () async {
      final p = _Pdf();
      final soi = p.objets.length + 2;
      final police = p.police;
      p.formulaire('BT /F1 1 Tf (x) Tj ET /X Do',
          '/Font << /F1 $police 0 R >> /XObject << /X $soi 0 R >>');
      final c = p.contenu('$_entete\n/X Do');
      await _refuse(
          p.finir('/XObject << /X $soi 0 R >>', '$c 0 R'), _imbrication);
    });

    test('cycle A → B → A, 10 Do à chaque niveau : refusé', () async {
      final p = _Pdf();
      final police = p.police;
      final a = p.objets.length + 1;
      final b = a + 1;
      String dix(String n) => List.filled(10, '/$n Do').join(' ');
      expect(p.formulaire(dix('B'), '/XObject << /B $b 0 R >>'), a);
      expect(
          p.formulaire('BT /F1 1 Tf (x) Tj ET ${dix('A')}',
              '/Font << /F1 $police 0 R >> /XObject << /A $a 0 R >>'),
          b);
      final c = p.contenu('$_entete\n${dix('A')}');
      await _refuse(
          p.finir('/XObject << /A $a 0 R >>', '$c 0 R'), _imbrication);
    });

    test('formulaire sans /Resources qui se dessine par la page : refusé',
        () async {
      final p = _Pdf();
      final x = p.formulaire(
          'BT /F1 1 Tf (x) Tj ET ${List.filled(10, '/X Do').join(' ')}', null);
      final c = p.contenu('$_entete\n${List.filled(10, '/X Do').join(' ')}');
      await _refuse(
          p.finir('/XObject << /X $x 0 R >>', '$c 0 R'), _imbrication);
    });

    test('cycle fermé par un motif : la bibliothèque le coupe, lu', () {
      // X remplit avec P, dont la cellule dessine X : `pdf_graphics` voit P
      // déjà actif et remplit en couleur unie (`_activeTilingPatterns`).
      final p = _Pdf();
      final police = p.police;
      final motif = p.objets.length + 1;
      final x = motif + 1;
      expect(p.motif('/X Do', '/XObject << /X $x 0 R >>'), motif);
      expect(
          p.formulaire(
              'BT /F1 1 Tf (x) Tj ET /Pattern cs /P scn 0 0 10 10 re f',
              '/Font << /F1 $police 0 R >> /Pattern << /P $motif 0 R >>'),
          x);
      final c = p.contenu('$_entete\n/X Do');
      final (code, _) = _lire(p.finir('/XObject << /X $x 0 R >>', '$c 0 R'));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
    });

    group('ressources partagées, nom mentionné sans Do (sonde de #921)', () {
      // Sur la tête de #921, refusés `imbrication_excessive` : la mention du
      // nom, sans exécution, était prise pour un cycle. Sur `main` : lus.
      const texte = 'BT /F1 1 Tf (dans Fm0) Tj ET';
      final cas = <String, String>{
        'T01 police du même nom': 'BT /Fm0 9 Tf (a) Tj ET',
        'T02 chaîne': 'BT /F1 1 Tf (Voir /Fm0) Tj ET',
        'T03 BMC': '/Fm0 BMC $texte EMC',
        'T04 BDC': '/Artifact << /Type /Fm0 >> BDC $texte EMC',
        'T05 ExtGState': '/Fm0 gs $texte',
        'T06 ColorSpace': '/Fm0 cs 0 0 0 sc $texte',
        'T07 commentaire': '% gabarit /Fm0\n$texte',
        'T08 TJ': 'BT /F1 1 Tf [(Ref /Fm0) -200 (fin)] TJ ET',
        'T09 nom échappé': '/Fm#30 BMC $texte EMC',
        'chaîne qui écrit « /Fm0 Do »': 'BT /F1 1 Tf (voir /Fm0 Do) Tj ET',
        'commentaire qui écrit « /Fm0 Do »': '% /Fm0 Do\n$texte',
      };
      for (final MapEntry(key: nom, value: contenu) in cas.entries) {
        test('$nom : lu', () {
          final (code, _) = _lire(_ressourcesPartagees(contenu));
          expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
        });
      }

      test('un vrai Do de soi-même reste refusé', () async {
        await _refuse(_ressourcesPartagees('$texte /Fm0 Do'), _imbrication);
      });

      test('un vrai Do après une chaîne qui le mentionne : refusé', () async {
        await _refuse(_ressourcesPartagees('BT /F1 1 Tf (/Fm0) Tj ET /Fm0 Do'),
            _imbrication);
      });
    });

    test('losange (un formulaire atteint deux fois, sans cycle) : lu', () {
      final p = _Pdf();
      final feuille = p.formulaire(
          'BT /F1 1 Tf (x) Tj ET', '/Font << /F1 ${p.police} 0 R >>');
      final a = p.formulaire('/L Do', '/XObject << /L $feuille 0 R >>');
      final b = p.formulaire(
          '/L Do /A Do', '/XObject << /L $feuille 0 R /A $a 0 R >>');
      final c = p.contenu('$_entete\n/A Do /B Do');
      final (code, w) =
          _lire(p.finir('/XObject << /A $a 0 R /B $b 0 R >>', '$c 0 R'));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      // A (2) + B (1 + 1 + 2).
      expect(w.formExecutions, 2 + 4);
    });
  });

  // P2-579 : échelle horizontale nulle. Dans `pdf_graphics` 16.2.0
  // (`_showText`), `emScale = taille × Tz / 100` ; à 0, aucun glyphe n'est
  // construit, `_fillWithPattern` n'est pas appelé, la cellule n'est pas
  // exécutée. Sur `main` d'avant #921, ces PDF étaient lus (1,2 ms pour le
  // premier, sonde de #955) ; la règle de #921 les refusait.
  group('échelle horizontale nulle, texte rempli par un motif (P2-579)', () {
    final lus = <String, (String, String)>{
      '0 Tz, 50 Tj': ('/Pattern cs /P scn BT /F2 1 Tf 0 Tz', '<0001> Tj'),
      '0 Tz avant Tf, 50 Tj': (
        '/Pattern cs /P scn BT 0 Tz /F2 1 Tf',
        '<0001> Tj'
      ),
      '0.0 Tz, 50 TJ': (
        '/Pattern cs /P scn BT /F2 1 Tf 0.0 Tz',
        '[<0001> -10 <0001>] TJ'
      ),
      "0 Tz, 50 ' et \"": (
        '/Pattern cs /P scn BT /F2 1 Tf 0 Tz <0001> \'',
        '0 0 <0001> "'
      ),
      '0 Tz posé avant le motif, hors BT': (
        '0 Tz /Pattern cs /P scn BT /F2 1 Tf ET',
        'BT <0001> Tj ET'
      ),
      'Tz sans opérande numérique (lu 0)': (
        '/Pattern cs /P scn BT /F2 1 Tf /Z Tz',
        '<0001> Tj'
      ),
      '0 Tz en mode 2': (
        '/Pattern cs /P scn BT /F2 1 Tf 0 Tz 2 Tr',
        '<0001> Tj'
      ),
    };
    for (final MapEntry(key: nom, value: (choix, remplissage)) in lus.entries) {
      test('$nom : lu', () async {
        final pdf = _piege50(choix, remplissage);
        final (code, duree) = await ingestionSousDelai(pdf);
        expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
        expect(duree, lessThan(const Duration(seconds: 1)));
        final (_, w) = _lire(pdf);
        // Le motif cité vaut un remplissage (3 exécutions de cellule).
        expect(w.formExecutions, 1 + 3 * 4681);
      });
    }

    final refuses = <String, (String, String)>{
      '1 Tz': ('/Pattern cs /P scn BT /F2 1 Tf 1 Tz', '<0001> Tj'),
      '-100 Tz': ('/Pattern cs /P scn BT /F2 1 Tf -100 Tz', '<0001> Tj'),
      '0.001 Tz': ('/Pattern cs /P scn BT /F2 1 Tf 0.001 Tz', '<0001> Tj'),
      '0 Tz puis 100 Tz': (
        '/Pattern cs /P scn BT /F2 1 Tf 0 Tz 100 Tz',
        '<0001> Tj'
      ),
      '0 Tz dans q … Q, échelle rétablie': (
        '/Pattern cs /P scn q 0 Tz Q BT /F2 1 Tf',
        '<0001> Tj'
      ),
      '0 Tz alterné avec 100 Tz': (
        '/Pattern cs /P scn BT /F2 1 Tf',
        '0 Tz <0001> Tj 100 Tz <0001> Tj'
      ),
    };
    for (final MapEntry(key: nom, value: (choix, remplissage))
        in refuses.entries) {
      test('$nom : refusé',
          () => _refuse(_piege50(choix, remplissage), _plafond));
    }

    // Une police Type3 exécute ses procédures de glyphe même à `0 Tz`
    // (`drawType3` ne teste que la taille) : le carré du glyphe est rempli
    // avec le motif hérité.
    test('Type3 à 0 Tz : refusé', () async {
      await _refuse(
          _piege50Type3('/Pattern cs /P scn BT /F3 1 Tf 0 Tz', '(a) Tj'),
          _plafond);
    });
  });

  // Reprise 1 de P2-579 (sonde de #965). `pdf_graphics` 16.2.0 n'a qu'une
  // pile d'états pour toute la page : `_restoreState` ne teste que
  // `_stateStack.isEmpty`. Un `Q` en trop dans un formulaire (`_doXObject`),
  // une procédure de glyphe Type3 (`_executeType3Proc`) ou une cellule de
  // motif dépile donc les états **de l'appelant** ; le `finally` de ces
  // fonctions ne rétablit pas ce qu'il a dépilé (et `_doXObject` reprend
  // pour état courant le dernier état restant). Le `Q` suivant de l'appelant
  // rétablit alors un état plus ancien, ici un `Tz` non nul, alors qu'un
  // compteur qui suit sa propre pile y lit encore `0 Tz`. Avant cette
  // reprise, ces PDF étaient lus en 4,9 à 6,4 s (25,6 s avec 200 `Tj`).
  group(
      'échelle nulle et pile q/Q désaccordée par un contenu imbriqué '
      '(P2-579, reprise 1)', () {
    const tj = '<0001> Tj';
    final refuses = <String, Uint8List>{
      'R01 : Q en trop dans un formulaire': _piegePile(
          '100 Tz q q 0 Tz /Fm Do /Pattern cs /P scn BT /F2 1 Tf', tj,
          formulaire: 'Q'),
      'R01 avec 200 Tj': _piegePile(
          '100 Tz q q 0 Tz /Fm Do /Pattern cs /P scn BT /F2 1 Tf', tj,
          formulaire: 'Q', repetitions: 200),
      'R02 : Q en trop dans une procédure de glyphe Type3': _piegePile(
          'q 0 Tz q BT /F3 1 Tf (a) Tj ET Q '
          '/Pattern cs /P scn BT /F2 1 Tf',
          tj,
          glyphe: '1000 0 d0 Q'),
      'R03 : Q en trop dans une cellule de motif': _piegePile(
          'q 0 Tz q /Pattern cs /P2 scn 0 0 1 1 re f Q '
          '/Pattern cs /P scn BT /F2 1 Tf',
          tj,
          cellule: 'Q 0 0 1 1 re f'),
      'R04 : deux Q en trop dans un formulaire': _piegePile(
          '100 Tz q q q 0 Tz /Fm Do /Pattern cs /P scn BT /F2 1 Tf', tj,
          formulaire: 'Q Q'),
      'formulaire : Q en trop, puis Q de la page': _piegePile(
          'q 0 Tz q /Fm Do Q /Pattern cs /P scn BT /F2 1 Tf', tj,
          formulaire: 'Q'),
      // Sans `q` sur la page, le `finally` de `_doXObject` dépile une pile
      // vide : la bibliothèque lève, le PDF est refusé « malforme ».
      'formulaire : 0 Tz puis Q en trop, texte dans le formulaire':
          _piegePile('100 Tz q /Fm Do Q', '',
              formulaire: '0 Tz Q /Pattern cs /P scn BT /F2 1 Tf '
                  '${List.filled(50, tj).join(' ')} ET',
              repetitions: 0),
      'Type3 : deux Q en trop': _piegePile(
          'q 0 Tz q q BT /F3 1 Tf (a) Tj ET Q '
          '/Pattern cs /P scn BT /F2 1 Tf',
          tj,
          glyphe: '1000 0 d0 Q Q'),
      'Type3 : Q en trop, glyphe affiché sous le motif': _piegePile(
          'q 0 Tz q /Pattern cs /P2 scn BT /F3 1 Tf (a) Tj ET Q '
          '/Pattern cs /P scn BT /F2 1 Tf',
          tj,
          glyphe: '1000 0 d0 Q'),
      'cellule : deux Q en trop': _piegePile(
          'q 0 Tz q q /Pattern cs /P2 scn 0 0 1 1 re f Q '
          '/Pattern cs /P scn BT /F2 1 Tf',
          tj,
          cellule: 'Q Q 0 0 1 1 re f'),
      'cellule : Q en trop, motif peint par du texte': _piegePile(
          'q 0 Tz q /Pattern cs /P2 scn BT /F2 1 Tf <0001> Tj ET Q '
          '/Pattern cs /P scn BT /F2 1 Tf',
          tj,
          cellule: 'Q 0 0 1 1 re f'),
    };
    for (final MapEntry(key: nom, value: pdf) in refuses.entries) {
      test('$nom : refusé', () => _refuse(pdf, _plafond));
    }

    // Témoin équilibré : le formulaire `q Q` ne désaccorde rien, mais un
    // `Do` peut toujours le faire ; l'échelle rétablie après lui n'est plus
    // tenue pour sûre (refus de trop accepté). Sans `Do` ni contenu
    // imbriqué entre `q` et `Q`, `0 Tz` reste lu.
    test('0 Tz rétabli par Q sans contenu imbriqué entre-temps : lu', () async {
      final pdf = _piegePile(
          '100 Tz q 0 Tz q 100 Tz Q /Pattern cs /P scn BT /F2 1 Tf', tj);
      final (code, duree) = await ingestionSousDelai(pdf);
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      expect(duree, lessThan(const Duration(seconds: 1)));
    });
  });
}

/// P2-592 (décision 123, sonde de #965, S1 et S2) : le même désaccord de
/// pile que R01 à R04, sur les autres champs de l'état. Un `Q` en trop dans
/// un formulaire, une procédure de glyphe Type3 ou une cellule de motif
/// dépile un état de l'appelant ; le `Q` suivant de l'appelant rétablit
/// côté bibliothèque un état plus ancien : taille non nulle (S1), motif de
/// remplissage (S2), police à contours, mode qui remplit. Les compteurs, qui
/// suivent leur propre pile, y lisaient encore la taille nulle, le gris, la
/// police substituée ou le mode invisible, et ne comptaient pas les 50
/// cellules exécutées. Reproduit sur `main` (30f355f) avant correction :
/// lus en plusieurs secondes au lieu d'être refusés. Correction : refus
/// `malforme` en moins de 1 s (la norme veut `q` et `Q` appariés dans un
/// même flux), sauf si un budget est dépassé avant (R01 à R04 gardent
/// `plafond_executions_formulaires`).
void _p2592() {
  group('pile q/Q désaccordée : taille, couleur, police, mode (P2-592)', () {
    const tj = '<0001> Tj';
    // Quatre états sauvés avant celui que la page croit rétablir : une
    // cellule de motif peut être exécutée jusqu'à 3 fois par remplissage,
    // chaque exécution dépilant un état.
    final refuses = <String, Uint8List>{
      'S1 : taille 0 puis q q, formulaire Q': _piegePile(
          'BT /F2 1 Tf ET q q BT /F2 0 Tf ET /Fm Do /Pattern cs /P scn BT', tj,
          formulaire: 'Q'),
      'S2 : couleur, formulaire Q': _piegePile(
          '/Pattern cs /P scn q q 0 g /Fm Do BT /F2 1 Tf', tj,
          formulaire: 'Q'),
      'S1 par une procédure de glyphe Type3': _piegePile(
          'BT /F2 1 Tf ET q q BT /F2 0 Tf ET q BT /F3 1 Tf (a) Tj ET Q '
          '/Pattern cs /P scn BT',
          tj,
          glyphe: '1000 0 d0 Q'),
      'S2 par une procédure de glyphe Type3': _piegePile(
          '/Pattern cs /P scn q q 0 g q BT /F3 1 Tf (a) Tj ET Q '
          'BT /F2 1 Tf',
          tj,
          glyphe: '1000 0 d0 Q'),
      'S1 par une cellule de motif': _piegePile(
          'BT /F2 1 Tf ET q q q q BT /F2 0 Tf ET q '
          '/Pattern cs /P2 scn 0 0 1 1 re f Q /Pattern cs /P scn BT',
          tj,
          cellule: 'Q 0 0 1 1 re f'),
      'S2 par une cellule de motif': _piegePile(
          '/Pattern cs /P scn q q q q 0 g q '
          '/Pattern cs /P2 scn 0 0 1 1 re f Q BT /F2 1 Tf',
          tj,
          cellule: 'Q 0 0 1 1 re f'),
      'police substituée puis q q, formulaire Q': _piegePile(
          'BT /F2 1 Tf ET q q BT /F1 1 Tf ET /Fm Do /Pattern cs /P scn BT', tj,
          formulaire: 'Q'),
      'mode invisible puis q q, formulaire Q': _piegePile(
          '/Pattern cs /P scn BT /F2 1 Tf ET q q 7 Tr /Fm Do BT', tj,
          formulaire: 'Q'),
      'S1, deux Q en trop dans le formulaire': _piegePile(
          'BT /F2 1 Tf ET q q q BT /F2 0 Tf ET /Fm Do /Pattern cs /P scn BT',
          tj,
          formulaire: 'Q Q'),
      // Sens inverse : la bibliothèque rétablit la taille 0, le relevé de
      // P2-587 lit encore 12 ; la ligne était perdue sans refus.
      'taille 0 rétablie côté bibliothèque, texte perdu': _piegePile(
          'BT /F1 0 Tf ET q q BT /F1 12 Tf ET /Fm Do '
              'BT 72 600 Td (Mme ZORGLUB Odile) Tj ET',
          '',
          formulaire: 'Q',
          repetitions: 0),
      'S1 avec 200 Tj': _piegePile(
          'BT /F2 1 Tf ET q q BT /F2 0 Tf ET /Fm Do /Pattern cs /P scn BT', tj,
          formulaire: 'Q', repetitions: 200),
    };
    for (final MapEntry(key: nom, value: pdf) in refuses.entries) {
      test('$nom : refusé', () => _refuse(pdf, pdfRefusalMalformed));
    }

    // Témoins : sans contenu imbriqué entre la sauvegarde et le `Q`, l'état
    // rétabli est sûr ; le texte n'est pas rempli par le motif, rien à
    // compter.
    final lus = <String, Uint8List>{
      'mode 7 rétabli par Q sans contenu imbriqué': _piegePile(
          '/Pattern cs /P scn BT /F2 1 Tf ET q 7 Tr q 0 Tr Q BT', tj),
      'gris rétabli par Q sans contenu imbriqué':
          _piegePile('q 0 g q /Pattern cs /P scn Q BT /F2 1 Tf', tj),
    };
    for (final MapEntry(key: nom, value: pdf) in lus.entries) {
      test('$nom : lu', () async {
        final (code, duree) = await ingestionSousDelai(pdf);
        expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
        expect(duree, lessThan(const Duration(seconds: 1)));
      });
    }
  });
}
