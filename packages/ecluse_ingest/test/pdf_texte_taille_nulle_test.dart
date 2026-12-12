import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-587 (décision 120, règle 4 de CLAUDE.md) : texte affiché en taille de
/// police nulle, perdu sans motif.
///
/// Sonde de #955 (« perte ancienne, hors PR ») : `BT /F1 0 Tf (…) Tj ET`
/// n'est pas extrait par `pdf_graphics` 16.2.0, et le PDF était accepté
/// sans ce texte. Reproduit sur `main` (29b06f5) avant toute correction :
/// la ligne en taille 0 manque au texte lu, sans refus. Même perte mesurée
/// pour une taille `0.0`, absente ou non numérique, pour un formulaire qui
/// hérite de la taille 0 ou la pose, pour un affichage avant tout `Tf`
/// quand la page a déjà du texte, et pour une cellule de motif de pavage
/// sans `Tf` (état neuf) ou en taille 0. Aucune perte, mesuré : `0 Tz`,
/// taille 1e-6 ou négative, matrice `Tm` ou `cm` nulle.
///
/// Correction : refus avec le motif `texte_taille_nulle`, jamais une perte
/// tue. Contenu synthétique : noms et textes inventés.

const _phrase = 'Ligne de texte synthetique pour la page';
const _cache = 'Mme ZORGLUB Odile';
const _refus = 'texte_taille_nulle';

/// PDF d'une page qui affiche [_phrase] en taille 12 (sauf [sansPhrase]),
/// puis [contenu]. [formulaire] : contenu du formulaire `/X0` ;
/// [cellule] : contenu de la cellule du motif `/P0` ; [type3] : la page a
/// une police Type3 `/T3` d'un glyphe `a` (carré plein).
Uint8List _pdf(String contenu,
    {String formulaire = '',
    String cellule = '',
    bool type3 = false,
    bool sansPhrase = false}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(String extra, String texte) {
    final o = latin1.encode(texte);
    return ajoute('<< $extra /Length ${o.length} >>', o);
  }

  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  var polices = '/F1 $f1 0 R';
  if (type3) {
    final g = ajouteFlux('', '1000 0 0 0 1000 1000 d1 0 0 1000 1000 re f');
    final t3 = ajoute('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
        '/CharProcs << /a $g 0 R >> '
        '/Encoding << /Type /Encoding /Differences [97 /a] >> '
        '/FirstChar 97 /LastChar 97 /Widths [1000] >>');
    polices += ' /T3 $t3 0 R';
  }
  var autres = '';
  if (formulaire.isNotEmpty) {
    final x = ajouteFlux(
        '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
        '/Resources << /Font << /F1 $f1 0 R >> >>',
        formulaire);
    autres += ' /XObject << /X0 $x 0 R >>';
  }
  if (cellule.isNotEmpty) {
    final p = ajouteFlux(
        '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
        '/BBox [0 0 600 850] /XStep 600 /YStep 850 '
        '/Resources << /Font << /F1 $f1 0 R >> >>',
        cellule);
    autres += ' /Pattern << /P0 $p 0 R >>';
  }
  final c = ajouteFlux(
      '',
      sansPhrase
          ? '$contenu\n'
          : 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu\n');
  final pages = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << $polices >>$autres >> '
      '/Contents $c 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

String _lu(Uint8List pdf) =>
    switch (ingestPdf(pdf, source: const PdfGraphicsTextSource())) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:${text.replaceAll('\n', ' | ')}',
    };

const _lusDeux = 'texte:$_phrase | $_cache';
const _affiche = '40 700 Td ($_cache) Tj';
const _peint = '/Pattern cs /P0 scn 0 0 600 850 re f';

void main() {
  group('texte en taille nulle : refus avec motif, jamais perdu', () {
    final cas = <String, Uint8List>{
      '0 Tf': _pdf('BT /F1 0 Tf $_affiche ET'),
      '0.0 Tf': _pdf('BT /F1 0.0 Tf $_affiche ET'),
      '-0 Tf': _pdf('BT /F1 -0 Tf $_affiche ET'),
      '-.0 Tf': _pdf('BT /F1 -.0 Tf $_affiche ET'),
      'taille absente': _pdf('BT /F1 Tf $_affiche ET'),
      'taille non numérique': _pdf('BT /F1 /Z Tf $_affiche ET'),
      'TJ': _pdf('BT /F1 0 Tf 40 700 Td [(Mme) -250 (ZORGLUB)] TJ ET'),
      "'": _pdf("BT /F1 0 Tf 40 700 Td ($_cache) ' ET"),
      '"': _pdf('BT /F1 0 Tf 40 700 Td 0 0 ($_cache) " ET'),
      'Tf hors de BT': _pdf('/F1 0 Tf BT $_affiche ET'),
      'Tf avant un q': _pdf('BT /F1 0 Tf ET q BT $_affiche ET Q'),
      'affichage avant tout Tf': _pdf(
          'BT $_affiche ET BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET',
          sansPhrase: true),
      'formulaire qui hérite de 0': _pdf('BT /F1 0 Tf ET /X0 Do',
          formulaire: 'BT 40 700 Td ($_cache) Tj ET'),
      'formulaire en taille 0':
          _pdf('/X0 Do', formulaire: 'BT /F1 0 Tf 40 700 Td ($_cache) Tj ET'),
      'cellule de motif sans Tf': _pdf('BT /F1 12 Tf ET $_peint',
          cellule: 'BT 40 700 Td ($_cache) Tj ET'),
      'cellule de motif en taille 0':
          _pdf(_peint, cellule: 'BT /F1 0 Tf 40 700 Td ($_cache) Tj ET'),
      'Type3 en taille 0':
          _pdf('BT /T3 0 Tf 40 600 Td (aaaa) Tj ET', type3: true),
    };
    for (final e in cas.entries) {
      test(e.key, () => expect(_lu(e.value), _refus));
    }
  });

  group('témoins : lus comme sur main', () {
    test('taille 12', () {
      expect(_lu(_pdf('BT /F1 12 Tf $_affiche ET')), _lusDeux);
    });
    test('0 Tz (la bibliothèque lit ce texte)', () {
      expect(_lu(_pdf('BT /F1 12 Tf 0 Tz $_affiche ET')), _lusDeux);
    });
    test('taille minuscule ou négative', () {
      expect(_lu(_pdf('BT /F1 0.000001 Tf $_affiche ET')), _lusDeux);
      expect(_lu(_pdf('BT /F1 -12 Tf $_affiche ET')), _lusDeux);
    });
    test('matrices nulles', () {
      expect(_lu(_pdf('BT /F1 12 Tf 0 0 0 0 40 700 Tm ($_cache) Tj ET')),
          _lusDeux);
      expect(
          _lu(_pdf('q 0 0 0 0 0 0 cm BT /F1 12 Tf $_affiche ET Q')), _lusDeux);
    });
    test('taille 0 rétablie par Q', () {
      expect(_lu(_pdf('q BT /F1 0 Tf ET Q BT $_affiche ET')), _lusDeux);
    });
    test('taille 0 puis non nulle', () {
      expect(_lu(_pdf('BT /F1 0 Tf /F1 9 Tf $_affiche ET')), _lusDeux);
    });
    test('chaîne vide, tableau sans chaîne ou opérande non chaîne', () {
      for (final c in [
        '() Tj',
        '<> Tj',
        '[] TJ',
        '[-250 100] TJ',
        '[() <>] TJ',
        '/Nom Tj',
        '($_cache) TJ',
      ]) {
        expect(_lu(_pdf('BT /F1 0 Tf 40 700 Td $c ET')), 'texte:$_phrase',
            reason: c);
      }
    });
    test('formulaire qui hérite de la taille 12', () {
      expect(_lu(_pdf('/X0 Do', formulaire: 'BT 40 700 Td ($_cache) Tj ET')),
          _lusDeux);
    });
    test('formulaire en taille 0, jamais dessiné', () {
      expect(
          _lu(_pdf('0 0 10 10 re f',
              formulaire: 'BT /F1 0 Tf 40 700 Td ($_cache) Tj ET')),
          'texte:$_phrase');
    });
    test('taille 0 posée dans le formulaire, rétablie après le Do', () {
      expect(_lu(_pdf('/X0 Do BT $_affiche ET', formulaire: 'BT /F1 0 Tf ET')),
          _lusDeux);
    });
    test('cellule de motif avec sa taille', () {
      final lu =
          _lu(_pdf(_peint, cellule: 'BT /F1 12 Tf 40 700 Td ($_cache) Tj ET'));
      expect(lu, startsWith('texte:$_phrase'));
      expect(lu, contains(_cache));
    });
    test('Type3 en taille 10', () {
      final lu = _lu(_pdf('BT /T3 10 Tf 40 600 Td (aaaa) Tj ET', type3: true));
      expect(lu, startsWith('texte:$_phrase'));
    });
    test('mode invisible : motif inchangé (numerise_couche_ocr)', () {
      expect(_lu(_pdf('BT /F1 0 Tf 3 Tr $_affiche ET')), pdfRefusalOcrLayer);
    });
  });
}
