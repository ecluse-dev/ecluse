/// P2-1544 (spec P2-1512) : une police Type3 faite d'émojis en images est
/// lue ; tout le reste demeure refusé. Contenu inventé.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

const _phrase =
    'Ligne de texte synthetique pour la page, assez longue pour que les '
    'symboles restent rares parmi les lettres du document de test';

/// Une page : [_phrase], puis le glyphe `a` d'une police Type3 de procédure
/// [glyphe]. [table] est le caractère annoncé par `/ToUnicode` en UTF-16
/// hexadécimal (`null` : pas de table), [objet] ce que désigne `/X0`.
Uint8List _pdf({
  String glyphe = '1000 0 d0 q 1000 0 0 1000 0 0 cm /X0 Do Q',
  String? table = '26A0',
  String objet = '/Subtype /Image /Width 1 /Height 1 /ColorSpace /DeviceGray '
      '/BitsPerComponent 8',
  String? ressources,
}) {
  final objets = <String>[''];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [String? contenu]) {
    final octets = contenu == null ? null : latin1.encode(contenu);
    objets.add(octets == null ? dict : '<< $dict /Length ${octets.length} >>');
    flux.add(octets);
    return objets.length;
  }

  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final x0 = ajoute('/Type /XObject $objet', 'a');
  final g = ajoute('', glyphe);
  final cmap = table == null
      ? null
      : ajoute('', 'begincmap 1 beginbfchar <61> <$table> endbfchar endcmap');
  final t3 = ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $g 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a] >> '
      '/FirstChar 97 /LastChar 97 /Widths [1000] '
      '/Resources << ${ressources ?? '/XObject << /X0 $x0 0 R >>'} >> '
      '${cmap == null ? '' : '/ToUnicode $cmap 0 R '}>>');
  final c = ajoute(
      '',
      'BT /F1 12 Tf 40 800 Td (${_phrase.substring(0, 60)}) Tj ET\n'
          'BT /F1 12 Tf 40 780 Td (${_phrase.substring(60)}) Tj ET\n'
          'BT /T3 12 Tf 40 600 Td (a) Tj ET\n');
  final pages = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R '
      '/T3 $t3 0 R >> >> /Contents $c 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

IngestResult _lire(Uint8List pdf) => ingestFile(pdf, filename: 'a.pdf');

void main() {
  test('un émoji en image est lu, avec l\'avertissement des images', () {
    final r = _lire(_pdf()) as IngestedText;
    expect(r.text, contains(_phrase.substring(0, 30)));
    expect(r.text, contains('⚠'));
    expect(r.warnings, contains('images_non_traitees:1'));
  });

  test('teinte et sélecteur de variante admis', () {
    expect(_lire(_pdf(table: 'D83DDC4DD83CDFFDFE0F')), isA<IngestedText>());
  });

  final refus = <String, Uint8List>{
    'table absente': _pdf(table: null),
    'une lettre pour caractère': _pdf(table: '0041'),
    'un chiffre pour caractère': _pdf(table: '0037'),
    'un symbole suivi d\'une lettre': _pdf(table: '26A00041'),
    'une entrée vide': _pdf(table: ''),
    'un formulaire':
        _pdf(objet: '/Subtype /Form /BBox [0 0 10 10] /Resources << >>'),
    'un nom absent des ressources': _pdf(glyphe: '1000 0 d0 /X9 Do'),
    'une police citée': _pdf(glyphe: '1000 0 d0 /X0 Do BT /F9 12 Tf (x) Tj ET'),
    'un état graphique': _pdf(glyphe: '1000 0 d0 /G0 gs /X0 Do'),
    'un tracé': _pdf(glyphe: '1000 0 d0 /X0 Do 0 0 m 1 1 l S'),
  };
  for (final cas in refus.entries) {
    test('refusé : ${cas.key}', () {
      final r = _lire(cas.value) as IngestRefused;
      expect(r.code, 'type3_ressource_citee');
    });
  }
}
