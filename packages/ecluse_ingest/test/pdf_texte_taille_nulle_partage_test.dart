import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:ecluse_ingest/src/pdf/pdf_texte_taille_nulle.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-593 (décision 123, règle 4 de CLAUDE.md) : texte en taille 0 perdu
/// sans refus quand il passe par un formulaire partagé sans /Resources.
///
/// Sonde de #976 : la page dessine `/A1` puis `/A2`. Chacun dessine le même
/// formulaire `S`, sans /Resources, qui dessine `/Fx`. Un formulaire sans
/// /Resources lit celles de son appelant : depuis `A1`, `/Fx` est un
/// formulaire sain ; depuis `A2`, un formulaire qui affiche en taille 0. Le
/// relevé de P2-587 mémorisait son verdict par flux et par état hérité,
/// sans les ressources : le « rien » de `S` sous `A1` était resservi sous
/// `A2`, et la ligne en taille 0 était perdue sans refus. Reproduit sur
/// `main` (30f355f) avant toute correction.
///
/// Contenu synthétique : noms inventés, NIR à clé calculée.

const _phrase = 'Ligne de texte synthetique pour la page';
const _sain = 'Ligne saine du formulaire';
const _cache = 'Mme ZORGLUB Odile';
const _refus = 'texte_taille_nulle';

/// NIR synthétique : 13 chiffres inventés, clé calculée (97 − n mod 97).
String _nir() {
  const base = '2870639412318';
  final cle = 97 - (BigInt.parse(base) % BigInt.from(97)).toInt();
  return '${base.substring(0, 1)} ${base.substring(1, 3)} '
      '${base.substring(3, 5)} ${base.substring(5, 7)} '
      '${base.substring(7, 10)} ${base.substring(10)} '
      '${cle.toString().padLeft(2, '0')}';
}

/// PDF d'une page qui affiche [_phrase] en taille 12, puis [page].
///
/// Ressources de la page : police `/F1`, formulaires `/A1` et `/A2`.
/// `A1` et `A2` ont chacun leurs ressources : `/F1`, `/S0` (le même flux
/// partagé, sans /Resources, de contenu [partage]), `/T0` (un second flux
/// partagé sans /Resources, de contenu [partage2]), `/Fx` (formulaire de
/// contenu [fx1] pour `A1`, [fx2] pour `A2`) et `/P0` (motif de pavage de
/// cellule [cellule1] pour `A1`, [cellule2] pour `A2`). [a1] et [a2] : les
/// contenus de `A1` et `A2`.
Uint8List _pdf({
  String page = '/A1 Do /A2 Do',
  String a1 = '/S0 Do',
  String a2 = '/S0 Do',
  String partage = '/Fx Do',
  String partage2 = '/Fx Do',
  required String fx1,
  required String fx2,
  String cellule1 = 'BT /F1 12 Tf 40 760 Td (Motif) Tj ET',
  String cellule2 = 'BT /F1 12 Tf 40 760 Td (Motif) Tj ET',
}) {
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

  const form = '/Type /XObject /Subtype /Form /BBox [0 0 600 850]';
  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final polices = '/Font << /F1 $f1 0 R >>';
  final s = ajouteFlux(form, partage);
  final t = ajouteFlux(form, partage2);
  int motif(String cellule) => ajouteFlux(
      '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
      '/BBox [0 0 600 850] /XStep 600 /YStep 850 /Resources << $polices >>',
      cellule);
  int appelant(String contenu, String fx, String cellule) {
    final x = ajouteFlux('$form /Resources << $polices >>', fx);
    final p = motif(cellule);
    return ajouteFlux(
        '$form /Resources << $polices /XObject << /S0 $s 0 R /T0 $t 0 R '
        '/Fx $x 0 R >> /Pattern << /P0 $p 0 R >> >>',
        contenu);
  }

  final x1 = appelant(a1, fx1, cellule1);
  final x2 = appelant(a2, fx2, cellule2);
  final c = ajouteFlux('', 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$page\n');
  final pages = objets.length + 2;
  final p = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources << $polices '
      '/XObject << /A1 $x1 0 R /A2 $x2 0 R >> >> /Contents $c 0 R >>');
  ajoute('<< /Type /Pages /Kids [$p 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

String _lu(Uint8List pdf) =>
    switch (ingestPdf(pdf, source: const PdfGraphicsTextSource())) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:${text.replaceAll('\n', ' | ')}',
    };

String _affiche(String texte, {num taille = 0}) =>
    'BT /F1 $taille Tf 40 700 Td ($texte) Tj ET';

final _fxSain = 'BT /F1 12 Tf 40 750 Td ($_sain) Tj ET';
const _peint = '/Pattern cs /P0 scn 0 0 600 850 re f';

void main() {
  group('formulaire partagé sans /Resources : jamais perdu sans refus', () {
    final cas = <String, Uint8List>{
      // Les trois montages de la sonde de #976.
      'sain sous A1, taille 0 sous A2':
          _pdf(fx1: _fxSain, fx2: _affiche(_cache)),
      'A1 dessine le partagé deux fois':
          _pdf(a1: '/S0 Do /S0 Do', fx1: _fxSain, fx2: _affiche(_cache)),
      'étiquette saine, NIR en taille 0': _pdf(
          fx1: 'BT /F1 12 Tf 40 750 Td (NIR du patient :) Tj ET',
          fx2: _affiche(_nir())),
      // Variantes du même mécanisme.
      'deux niveaux partagés sans /Resources':
          _pdf(partage: '/T0 Do', fx1: _fxSain, fx2: _affiche(_cache)),
      'taille 0 héritée par le formulaire résolu': _pdf(
          a2: 'BT /F1 0 Tf ET /S0 Do',
          fx1: _fxSain,
          fx2: 'BT 40 700 Td ($_cache) Tj ET'),
      'motif résolu par le partagé': _pdf(
          partage: _peint,
          fx1: '',
          fx2: '',
          cellule2: 'BT /F1 0 Tf 40 700 Td ($_cache) Tj ET'),
    };
    for (final e in cas.entries) {
      test(e.key, () => expect(_lu(e.value), _refus));
    }
    test('ordre inverse (déjà refusé sur main)', () {
      expect(
          _lu(_pdf(page: '/A2 Do /A1 Do', fx1: _fxSain, fx2: _affiche(_cache))),
          _refus);
    });
  });

  group('témoins : lus comme sur main', () {
    test('même montage, taille 12 sous A2', () {
      expect(_lu(_pdf(fx1: _fxSain, fx2: _affiche(_cache, taille: 12))),
          'texte:$_phrase | $_sain | $_cache');
    });
    test('même montage, deux formulaires sains', () {
      expect(_lu(_pdf(fx1: _fxSain, fx2: _fxSain)),
          'texte:$_phrase | $_sain $_sain');
    });
    test('taille 0 sous A1, jamais dessinée par le partagé', () {
      expect(
          _lu(_pdf(a2: '0 0 10 10 re f', fx1: _fxSain, fx2: _affiche(_cache))),
          'texte:$_phrase | $_sain');
    });
  });

  // P2-603 : la lecture devait tenir sous 1 s à l'horloge, ce qui dépendait
  // de la charge. Les flux relus par le relevé de taille nulle sont
  // comptés : la page, chaque appelant, le partagé une fois par appelant et
  // par état hérité au plus, et le formulaire sain une fois par état.
  test(
      'coût : 200 appelants × un partagé sans /Resources, relus au plus '
      'une fois par appelant', () {
    // Chaque appelant a ses ressources : le partagé est relu une fois par
    // appelant (et par état hérité), jamais davantage.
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

    const form = '/Type /XObject /Subtype /Form /BBox [0 0 600 850]';
    final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding >>');
    final polices = '/Font << /F1 $f1 0 R >>';
    final s = ajouteFlux(form, '/Fx Do');
    final sain = ajouteFlux(
        '$form /Resources << $polices >>', 'BT /F1 12 Tf 40 750 Td (A) Tj ET');
    final noms = StringBuffer();
    final appel = StringBuffer();
    for (var i = 0; i < 200; i++) {
      final a = ajouteFlux(
          '$form /Resources << $polices /XObject << /S0 $s 0 R '
              '/Fx $sain 0 R >> >>',
          '/S0 Do');
      noms.write(' /A$i $a 0 R');
      appel.write('/A$i Do ');
    }
    final c = ajouteFlux('', 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$appel');
    final pages = objets.length + 2;
    final p = ajoute('<< /Type /Page /Parent $pages 0 R '
        '/MediaBox [0 0 600 850] /Resources << $polices '
        '/XObject <<$noms >> >> /Contents $c 0 R >>');
    ajoute('<< /Type /Pages /Kids [$p 0 R] /Count 1 >>');
    objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
    final pdf = pdfObjets(objets, flux);
    pdfZeroSizeScans = 0;
    final lu = _lu(pdf);
    expect(lu, startsWith('texte:$_phrase'));
    expect(pdfZeroSizeScans, greaterThan(200));
    expect(pdfZeroSizeScans, lessThanOrEqualTo(1 + 200 + 2 * 200 + 2));
  });
}
