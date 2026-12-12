import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-598 (décision 125) : cellule de motif dont la police a une
/// `/ToUnicode` expansive.
///
/// Sonde de #980 : une cellule `BT /F1 9 Tf (a × 2 000) Tj ET` en
/// Helvetica, dont la `/ToUnicode` associe l'octet `<61>` à 100 unités
/// (U+0041 répété), rejouée sur 3 969 carreaux (zone de 600 × 600 au pas
/// 10), était lue en 6,8 s ; à 1 000 unités par octet, en 10,6 s. Défaut
/// ancien : présent avant et après #980.
///
/// Cause : depuis P2-588, chaque tranche de 100 **octets** de chaîne
/// rejoués compte un lexème. Mais un passage rejoué refait l'extraction de
/// ses caractères (`charFor`), et c'est le nombre d'**unités** produites qui
/// coûte : une `/ToUnicode` le multiplie par 1 000 pour le même octet.
/// Dans une cellule, les caractères sont désormais comptés en unités
/// produites par la police, comme les extrait la bibliothèque (jamais moins
/// que les octets).
///
/// Contenu synthétique : textes inventés.

const _motif = 'plafond_operateurs';
const _phrase = 'Fiche de liaison synthetique';

/// Table `/ToUnicode` qui associe l'octet `<61>` à [unites] fois U+0041.
String _cmap(int unites) => '/CIDInit /ProcSet findresource begin\n'
    '12 dict begin\nbegincmap\n'
    '/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> '
    'def\n/CMapName /Synthetique def\n/CMapType 2 def\n'
    '1 begincodespacerange\n<00> <FF>\nendcodespacerange\n'
    '1 beginbfchar\n<61> <${'0041' * unites}>\nendbfchar\n'
    'endcmap\nCMapName currentdict /CMap defineresource pop\nend\nend\n';

/// Page : une ligne en Helvetica, puis une zone de [cote] × [cote] remplie
/// par un motif de pas [pas] dont la cellule affiche [octets] fois `a` en
/// `/F1`. `/F1` : Helvetica, avec une `/ToUnicode` de [unites] unités par
/// `a` si [unites] est donné.
Uint8List _page(
    {required int octets, int? unites, int pas = 10, int cote = 600}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? donnees]) {
    objets.add(dict);
    flux.add(donnees);
    return objets.length;
  }

  var tu = '';
  if (unites != null) {
    final c = zlibOctets(latin1.encode(_cmap(unites)));
    final t = ajoute('<< /Filter /FlateDecode /Length ${c.length} >>', c);
    tu = '/ToUnicode $t 0 R';
  }
  final helv = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding $tu >>');
  final simple = ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final cellule = latin1.encode('BT /F1 9 Tf 0 2 Td (${'a' * octets}) Tj ET');
  final motif = ajoute(
      '<< /Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
      '/BBox [0 0 $pas $pas] /XStep $pas /YStep $pas '
      '/Resources << /Font << /F1 $helv 0 R >> >> '
      '/Length ${cellule.length} >>',
      cellule);
  final p = latin1.encode('BT /F0 12 Tf 72 740 Td ($_phrase) Tj ET\n'
      '/Pattern cs /P scn 0 0 $cote $cote re f\n');
  final contenu = ajoute('<< /Length ${p.length} >>', p);
  final pages = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 612 792] /Resources << /Font << /F0 $simple 0 R >> '
      '/Pattern << /P $motif 0 R >> >> /Contents $contenu 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

void main() {
  group('cellule à /ToUnicode expansive (sonde de #980) : refusée', () {
    for (final (octets, unites) in const [
      (2000, 100),
      (1000, 256),
      (500, 500),
      (300, 1000),
      (1000, 50),
    ]) {
      test('$octets octets, <61> → $unites unités, 3 969 carreaux', () async {
        final (code, duree) = await ingestionSousDelai(
            _page(octets: octets, unites: unites),
            delai: const Duration(seconds: 60));
        expect(code, _motif);
        expect(duree, lessThan(const Duration(seconds: 1)));
      });
    }
  });

  // Témoin de contrôle de la sonde de #980 lu en 970 ms sur la base :
  // 200 000 unités sur 400 carreaux (484 comptés, borne haute), soit
  // 968 484 lexèmes avec les passages, au-delà du budget de 1 000 000 une
  // fois ajoutés les lexèmes de la page et les 3 exécutions directes. Refusé
  // par la prudence ×2 de P2-588 (100 caractères par lexème pour environ
  // 200 mesurés) : à arbitrer par le pilote, voir la PR.
  test('2 000 octets × 100 unités sur 400 carreaux : refusé', () async {
    final (code, _) = await ingestionSousDelai(
        _page(octets: 2000, unites: 100, pas: 30),
        delai: const Duration(seconds: 60));
    expect(code, _motif);
  });

  // Témoins de contrôle de la sonde de #980 (lus en 82 à 970 ms) et cellules
  // ordinaires : toujours lus.
  group('témoins : lus', () {
    Future<void> lu(Uint8List pdf) async {
      final (code, _) =
          await ingestionSousDelai(pdf, delai: const Duration(seconds: 60));
      expect(code, startsWith('texte:$_phrase'));
    }

    test('2 000 octets × 100 unités sur 1 carreau',
        () => lu(_page(octets: 2000, unites: 100, pas: 600)));
    test('2 000 octets × 100 unités sur 100 carreaux',
        () => lu(_page(octets: 2000, unites: 100, pas: 60)));
    test('2 000 octets sans /ToUnicode sur 3 969 carreaux',
        () => lu(_page(octets: 2000)));
    test('2 000 octets, /ToUnicode à 1 unité, 3 969 carreaux',
        () => lu(_page(octets: 2000, unites: 1)));
  });
}
