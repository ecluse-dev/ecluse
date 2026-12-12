import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-580 : cellule de motif de pavage qui affiche du texte, rejouée sur
/// chaque carreau.
///
/// Mesure de #958 (P2-571) : le témoin `motif_Tj_un_900000` de
/// `bench/mesure_cout_par_lexeme.py` (cellule de 15 000 `(ab) Tj`, 10
/// remplissages d'une zone de 250 × 350 avec un pas de 300) est compté 900 000
/// lexèmes exécutés, sous le plafond, mais il est lu en 1,5 s avec 802 Mo.
///
/// Relu dans `pdf_graphics` 16.2.0 (`_fillWithTilingPattern`) : la zone
/// remplie couvre `(i1 - i0 + 1) × (j1 - j0 + 1)` carreaux (ici 3 × 4 = 12).
/// Dès 4 carreaux, la cellule est exécutée une fois dans un enregistreur,
/// puis **rejouée sur chaque carreau** : chaque passage de texte de la
/// cellule refait un passage de texte pour l'extraction. Le modèle de #921
/// (3 exécutions de cellule par remplissage) ignorait ces rejeux : 10 × 12 ×
/// 15 000 = 1,8 million de passages de texte, plus que le texte d'une page au
/// plafond. Au-delà de 4 096 carreaux, la bibliothèque ne remplit rien.
///
/// Contenu synthétique : textes inventés.

const _operateurs = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';

/// Page : en-tête, puis [remplissages] fois [zone] remplie avec un motif
/// `/P` dont la cellule (`/BBox [0 0 pas pas]`, pas [pas]) contient
/// [cellule]. [matrice] : `/Matrix` du motif.
Uint8List _page(String cellule, int remplissages,
    {String zone = '0 0 250 350 re f',
    int pas = 300,
    String matrice = '',
    String avant = '/Pattern cs /P scn'}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final police = ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final c = latin1.encode(cellule);
  final motif = ajoute(
      '<< /Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
      '/BBox [0 0 $pas $pas] /XStep $pas /YStep $pas $matrice '
      '/Resources << /Font << /F1 $police 0 R >> >> /Length ${c.length} >>',
      c);
  final p = latin1.encode('$_entete\n$avant\n'
      '${List.filled(remplissages, zone).join('\n')}');
  final contenu = ajoute('<< /Length ${p.length} >>', p);
  final pages = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 612 792] /Resources << /Font << /F1 $police 0 R >> '
      '/Pattern << /P $motif 0 R >> >> /Contents $contenu 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

/// Cellule de [n] passages de texte `(ab) Tj`.
String _texte(int n) =>
    'BT /F1 9 Tf 5 5 Td ${List.filled(n, '(ab) Tj').join(' ')} ET';

Future<void> _refuse(Uint8List pdf) async {
  final (code, duree) = await ingestionSousDelai(pdf);
  expect(code, _operateurs);
  expect(duree, lessThan(const Duration(seconds: 1)));
}

Future<void> _lu(Uint8List pdf) async {
  final (code, duree) = await ingestionSousDelai(pdf);
  expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
  expect(duree, lessThan(const Duration(seconds: 1)));
}

void main() {
  group('texte de cellule rejoué sur chaque carreau : refusé', () {
    test('témoin motif_Tj_un_900000 : 15 000 Tj, 10 remplissages, 12 carreaux',
        () => _refuse(_page(_texte(15000), 10)));

    test('peu de remplissages, beaucoup de carreaux : 1 500 Tj, 3 969 carreaux',
        () {
      // 600 × 600 au pas de 10 : 63 × 63 carreaux. Compté 3 × 3 000 lexèmes
      // par le modèle de #921 ; rejoué 3 969 fois.
      return _refuse(_page(_texte(1500), 1, zone: '0 0 600 600 re f', pas: 10));
    });

    test(
        'motif agrandi par /Matrix : les carreaux se comptent en espace '
        'du motif', () {
      // Pas de 300 à l'échelle 1/30 : 10 en espace de page.
      return _refuse(_page(_texte(1500), 1,
          zone: '0 0 600 600 re f',
          pas: 300,
          matrice: '/Matrix [0.0333333 0 0 0.0333333 0 0]'));
    });

    test('zone tournée par cm : borne prudente', () {
      return _refuse(_page(_texte(1500), 1,
          zone: 'q 0.7071 0.7071 -0.7071 0.7071 300 0 cm '
              '0 0 420 420 re f Q',
          pas: 10));
    });

    test('cm au milieu du tracé : zone inconnue, borne prudente', () {
      return _refuse(_page(_texte(1500), 1,
          zone: '0 0 m 10 0 0 10 0 0 cm 60 60 l 0 60 l f', pas: 10));
    });
  });

  group('sains : lus', () {
    test('filigrane : un Tj par cellule, 20 remplissages, 12 carreaux', () {
      return _lu(_page(_texte(1), 20));
    });

    test('cellule de 200 Tj, 2 remplissages, 12 carreaux', () {
      return _lu(_page(_texte(200), 2));
    });

    test(
        'pavage fin de la page : plus de 4 096 carreaux, rien n\'est '
        'rempli (témoin motif_Tj_fin_900000)', () {
      // 595 × 842 au pas de 10 : 61 × 86 = 5 246 carreaux.
      return _lu(_page(_texte(15000), 10, zone: '0 0 595 842 re f', pas: 10));
    });

    test('cellule de tracés, 3 969 carreaux', () {
      return _lu(
          _page('0 0 m 5 5 l 0 5 l f', 10, zone: '0 0 600 600 re f', pas: 10));
    });
  });
}
