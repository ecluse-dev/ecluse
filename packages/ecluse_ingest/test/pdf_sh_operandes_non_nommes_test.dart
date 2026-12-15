import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-621 (décision 135) : opérandes qui ne sont pas des noms autour d'un
/// `sh`, jugés jusqu'ici par raisonnement (compte rendu de #1020).
///
/// Ce que fait la bibliothèque (`pdf_cos` 16.2.0, `ContentStreamParser`,
/// puis `pdf_graphics` 16.2.0, `_applyShading`, qui peint `o[0]` s'il est
/// un nom, et rien sinon) :
///
/// - une chaîne `(x)`, un tableau `[ ]` et un dictionnaire `<< >>` restent
///   des opérandes : `/S1 (x) /S0 sh` donne `sh [/S1, (x), /S0]` et peint
///   **S1**, alors que le dernier nom lu avant `sh` est S0 ;
/// - `{` est un opérateur inconnu : `/S0 { /S1 sh` donne `{ [/S0]` puis
///   `sh [/S1]`, et peint **S1** ;
/// - `1e12` est lu `1` puis l'opérateur `e12` : `/S0 1e12 /S1 sh` donne
///   `e12 [/S0, 1]` puis `sh [/S1]`, et peint **S1**.
///
/// Dans chaque forme, S1 est l'ombre lourde (fonction PostScript de 3 000
/// opérations) et S0 un dégradé simple, déjà peint une fois par `/S0 sh`
/// pour que son poids soit connu : un relevé qui prendrait S0 pour l'ombre
/// peinte compterait 1 000 dégradés simples, et lirait la page. Chaque
/// forme est peinte 1 000 fois : la page doit être refusée par la marche,
/// sans être remise à la bibliothèque. Les mêmes formes, où les deux noms
/// désignent le dégradé simple, sont lues : c'est bien l'ombre lourde qui
/// fait le refus.
///
/// Jugé sans horloge (P2-601, P2-603), comme les tests de P2-617 : l'issue,
/// et le nombre de pages remises à `pdf_graphics`
/// ([PdfMeasureWork.pagesExtracted]).
///
/// Contenu synthétique : seul « Patient ZORGLUB Norbert », inventé.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';
const _lu = 'texte:Patient ZORGLUB Norbert';

/// Les cinq formes de la fiche ; S1 y est l'ombre que la bibliothèque
/// peint.
const _formes = {
  'chaîne (x)': '/S1 (x) /S0 sh',
  'tableau [ ]': '/S1 [ ] /S0 sh',
  'dictionnaire << >>': '/S1 << >> /S0 sh',
  'accolade {': '/S0 { /S1 sh',
  'nombre 1e12': '/S0 1e12 /S1 sh',
};

/// Une page qui peint une fois S0, puis [forme] 1 000 fois. S1 est une
/// ombre axiale à fonction PostScript de 3 000 opérations si [lourde],
/// le même dégradé simple que S0 sinon.
Uint8List _page(String forme, {required bool lourde}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  int ajouteFlux(List<int> contenu, {String dict = ''}) {
    final z = zlibOctets(contenu);
    return ajoute('<< $dict /Filter /FlateDecode /Length ${z.length} >>', z);
  }

  final helv = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final simple = ajoute('<< /ShadingType 2 /ColorSpace /DeviceRGB '
      '/Coords [0 0 595 0] /Function << /FunctionType 2 /Domain [0 1] '
      '/C0 [1 0 0] /C1 [0 0 1] /N 1 >> /Extend [true true] >>');
  var s1 = simple;
  if (lourde) {
    final corps = List.filled(1500, '0.5 mul 0.25 add').join(' ');
    final f = ajouteFlux(latin1.encode('{ $corps dup dup }'),
        dict: '/FunctionType 4 /Domain [0 1] /Range [0 1 0 1 0 1]');
    s1 = ajoute('<< /ShadingType 2 /ColorSpace /DeviceRGB '
        '/Coords [0 0 595 0] /Function $f 0 R /Extend [true true] >>');
  }
  final c = ajouteFlux(latin1.encode('$_entete\n/S0 sh ${'$forme ' * 1000}'));
  final page = objets.length + 1;
  ajoute('<< /Type /Page /Parent ${page + 1} 0 R /MediaBox [0 0 595 842] '
      '/Resources << /Font << /F1 $helv 0 R >> '
      '/Shading << /S0 $simple 0 R /S1 $s1 0 R >> >> /Contents $c 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages ${page + 1} 0 R >>';
  return pdfObjets(objets, flux);
}

/// Ingestion avec relevé du travail : (code ou `texte:…`, relevé).
(String, PdfMeasureWork) _ingere(Uint8List pdf) {
  final w = PdfMeasureWork();
  final r = ingestPdf(pdf, source: PdfGraphicsTextSource(work: w));
  final code = switch (r) {
    IngestRefused(:final code) => code ?? 'refus sans motif',
    IngestedText(:final text) => 'texte:$text',
  };
  return (code, w);
}

void main() {
  group('l\'ombre peinte est la lourde : page refusée', () {
    for (final MapEntry(key: nom, value: forme) in _formes.entries) {
      test('$nom : « $forme » × 1 000', () {
        final (code, w) = _ingere(_page(forme, lourde: true));
        expect(code, _motif);
        expect(w.pagesExtracted, 0);
      });
    }
  });

  group('témoins : les deux noms désignent le dégradé simple, page lue', () {
    for (final MapEntry(key: nom, value: forme) in _formes.entries) {
      test('$nom : « $forme » × 1 000', () {
        final (code, w) = _ingere(_page(forme, lourde: false));
        expect(code, startsWith(_lu));
        expect(w.pagesExtracted, 1);
      });
    }
  });
}
