import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-590 (décision 122) : dessins répétés d'un même formulaire de tracés.
///
/// Mesure de #970 (`bench/mesure_formulaires_traces.py`, graine 42) : un
/// formulaire sain de 100 000 lexèmes de tracés dessiné 10 fois était refusé
/// `plafond_operateurs` sur `main`, alors que, budget levé, il se lit en
/// 34 ms et 30 Mo. La bibliothèque garde les opérations analysées du
/// formulaire (`_opsCache`) : chaque dessin suivant ne coûte que 7 à 12 % du
/// premier pour des traits (`l … S`), des courbes (`c … S`) ou des
/// rectangles pleins (`re f`). Le modèle de #943 comptait chaque dessin au
/// prix plein. La construction et la peinture d'un tracé comptent désormais
/// un huitième par lexème à partir du deuxième dessin ; tout autre lexème
/// (dont `q`, `Q`, `cm`, `W`) garde le prix plein, et un formulaire qui
/// découpe (`W`, `W*`) n'a aucun rabais.
///
/// Contenu synthétique : coordonnées tirées d'une graine explicite.

const _motif = 'plafond_operateurs';
const _entete = 'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET';

/// Page qui dessine [dessins] fois le formulaire `/X` de contenu [corps].
Uint8List _page(String corps, int dessins) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final helv = ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final x = zlibOctets(latin1.encode(corps));
  final form = ajoute(
      '<< /Type /XObject /Subtype /Form /BBox [0 0 595 842] '
      '/Filter /FlateDecode /Length ${x.length} >>',
      x);
  final p =
      latin1.encode('$_entete\n${List.filled(dessins, '/X Do').join(' ')}');
  final contenu = ajoute('<< /Length ${p.length} >>', p);
  final pages = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 595 842] /Resources << /Font << /F1 $helv 0 R >> '
      '/XObject << /X $form 0 R >> >> /Contents $contenu 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

/// Environ [lexemes] lexèmes de traits (`x y l`, 3 lexèmes), un seul tracé
/// fermé par `S` (famille `l` de #970).
String _traits(int lexemes, {int graine = 42}) {
  final r = Random(graine);
  final n = lexemes ~/ 3;
  final b = StringBuffer('0 0 m ');
  for (var i = 0; i < n; i++) {
    b.write('${r.nextInt(595)} ${r.nextInt(842)} l ');
  }
  b.write('S');
  return b.toString();
}

/// Environ [lexemes] lexèmes de rectangles pleins (`x y w h re f`, 6).
String _rectangles(int lexemes, {int graine = 42}) {
  final r = Random(graine);
  final b = StringBuffer();
  for (var i = 0; i < lexemes ~/ 6; i++) {
    b.write('${r.nextInt(595)} ${r.nextInt(842)} 3 2 re f ');
  }
  return b.toString();
}

/// Environ [lexemes] lexèmes de courbes (`c`, 7 lexèmes), fermé par `S`.
String _courbes(int lexemes, {int graine = 42}) {
  final r = Random(graine);
  final b = StringBuffer('0 0 m ');
  for (var i = 0; i < lexemes ~/ 7; i++) {
    b.write('${List.generate(6, (_) => r.nextInt(595)).join(' ')} c ');
  }
  b.write('S');
  return b.toString();
}

Future<void> _lu(Uint8List pdf) async {
  final (code, duree) = await ingestionSousDelai(pdf);
  expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
  expect(duree, lessThan(const Duration(seconds: 1)));
}

Future<void> _refuse(Uint8List pdf) async {
  final (code, duree) = await ingestionSousDelai(pdf);
  expect(code, _motif);
  expect(duree, lessThan(const Duration(seconds: 1)));
}

void main() {
  group('formulaires sains de #970 : lus', () {
    test('traits, 100 000 lexèmes × 10 dessins',
        () => _lu(_page(_traits(100000), 10)));
    test('traits, 300 000 × 3', () => _lu(_page(_traits(300000), 3)));
    test('traits, 300 000 × 10', () => _lu(_page(_traits(300000), 10)));
    test('courbes, 100 000 × 30', () => _lu(_page(_courbes(100000), 30)));
    test('rectangles pleins, 100 000 × 30',
        () => _lu(_page(_rectangles(100000), 30)));
  });

  group('sans rabais : toujours refusés', () {
    test('formulaire de 1 100 000 lexèmes de traits dessiné une fois',
        () => _refuse(_page(_traits(1100000), 1)));
    test('q Q : 100 000 lexèmes × 11 dessins',
        () => _refuse(_page('q Q ' * 50000, 11)));
    test('traits découpés par W n : 100 000 × 11', () {
      return _refuse(
          _page(_traits(100000).replaceFirst(RegExp(r'S$'), 'W n'), 11));
    });
    test('cm à prix plein : 100 000 lexèmes de cm et un trait, × 11', () {
      return _refuse(
          _page('${'1 0 0 1 0 0 cm ' * (100000 ~/ 7)}0 0 m 1 1 l S', 11));
    });
    test('nombres en trop devant l : 30 par trait, 100 000 × 11', () {
      // Seuls `l` et les deux nombres qu'il lit sont rabattus.
      final b = StringBuffer('0 0 m ');
      for (var i = 0; i < 100000 ~/ 31; i++) {
        b.write('${List.filled(30, '7').join(' ')} l ');
      }
      b.write('S');
      return _refuse(_page(b.toString(), 11));
    });
  });
}
