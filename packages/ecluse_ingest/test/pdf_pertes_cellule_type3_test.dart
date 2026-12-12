import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-599 (décision 125, règle 4 de CLAUDE.md) : deux pertes de texte
/// anciennes, sans refus, relevées par la sonde de #983.
///
/// 1. Formulaire appelé depuis une cellule de motif sans /Resources.
///    `pdf_graphics` 16.2.0 exécute une telle cellule avec un dictionnaire
///    de ressources vide (`_fillWithTilingPattern`) : son `/Fx Do` ne trouve
///    rien et le formulaire n'est jamais rendu, quelle que soit la taille
///    de son texte. Le relevé de P2-587 cherchait lui aussi `/Fx` dans ces
///    ressources vides, n'y trouvait rien, et le document était accepté
///    sans le texte du formulaire.
/// 2. Texte sans `Tf` dans une procédure de glyphe Type3. La procédure ne
///    peut pas citer de police (`type3_ressource_citee`) ; sans `Tf`, son
///    texte n'est pas extrait. Le document était accepté avec le seul code
///    affiché par la page.
///
/// Contenu synthétique : noms inventés.

const _phrase = 'Ligne de texte synthetique pour la page';
const _cache = 'Mme ZORGLUB Odile';
const _refus = 'texte_taille_nulle';

String _lire(Uint8List pdf) => switch (ingestPdf(pdf)) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:$text',
    };

/// Page : [_phrase] en `/F1` taille 12, puis `/Pattern cs /P0 scn`, une
/// zone remplie, et [apres]. Ressources de la page : `/F1`, `/Fx`
/// (formulaire de contenu [fx]) et `/P0`, motif de cellule [cellule], avec
/// [ressourcesCellule] pour /Resources (vide : aucune entrée).
Uint8List _motif(
    {required String cellule,
    String fx = 'BT /F1 12 Tf 40 700 Td ($_cache) Tj ET',
    String ressourcesCellule = '',
    String apres = ''}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? donnees]) {
    objets.add(dict);
    flux.add(donnees);
    return objets.length;
  }

  int ajouteFlux(String contenu, {String dict = ''}) {
    final o = latin1.encode(contenu);
    return ajoute('<< $dict /Length ${o.length} >>', o);
  }

  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final x = ajouteFlux(fx,
      dict: '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
          '/Resources << /Font << /F1 $f1 0 R >> >>');
  final ressources = ressourcesCellule
      .replaceAll('F1REF', '$f1 0 R')
      .replaceAll('FXREF', '$x 0 R');
  final p0 = ajouteFlux(cellule,
      dict: '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
          '/BBox [0 0 600 850] /XStep 600 /YStep 850 '
          '${ressources.isEmpty ? '' : '/Resources << $ressources >>'}');
  final c = ajouteFlux('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n'
      '/Pattern cs /P0 scn 0 0 600 850 re f\n$apres');
  final pages = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] /Resources << /Font << /F1 $f1 0 R >> '
      '/XObject << /Fx $x 0 R >> /Pattern << /P0 $p0 0 R >> >> '
      '/Contents $c 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

/// Page : [_phrase] en `/F1`, puis [contenu] ; `/T3` : police Type3 dont le
/// glyphe `a` a la procédure [procA] et le glyphe `b` la procédure [procB].
Uint8List _type3(String contenu,
    {required String procA, String procB = '0 0 10 10 re f'}) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? donnees]) {
    objets.add(dict);
    flux.add(donnees);
    return objets.length;
  }

  int ajouteFlux(String contenu) {
    final o = latin1.encode(contenu);
    return ajoute('<< /Length ${o.length} >>', o);
  }

  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final a = ajouteFlux(procA);
  final b = ajouteFlux(procB);
  final t3 = ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $a 0 R /b $b 0 R >> '
      '/Encoding << /Type /Encoding /Differences [97 /a /b] >> '
      '/FirstChar 97 /LastChar 98 /Widths [1000 1000] >>');
  final c = ajouteFlux('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n$contenu');
  final pages = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $pages 0 R '
      '/MediaBox [0 0 600 850] '
      '/Resources << /Font << /F1 $f1 0 R /T3 $t3 0 R >> >> '
      '/Contents $c 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
  return pdfObjets(objets, flux);
}

const _procTexte = '1000 0 0 0 1000 1000 d1 '
    'BT 40 700 Td ($_cache) Tj ET';

void main() {
  group('formulaire appelé depuis une cellule sans /Resources : refusé', () {
    test('sonde de #983 : /Fx en taille 0', () {
      expect(
          _lire(_motif(
              cellule: '/Fx Do', fx: 'BT /F1 0 Tf 40 700 Td ($_cache) Tj ET')),
          _refus);
    });

    test('sonde de #983, témoin : /Fx en taille 12', () {
      expect(_lire(_motif(cellule: '/Fx Do')), _refus);
    });

    test('/Fx en TJ d\'une chaîne seule (rien d\'affiché) : lu', () {
      expect(
          _lire(_motif(
              cellule: 'q /Fx Do Q',
              fx: 'BT /F1 12 Tf 40 700 Td ($_cache) TJ ET')),
          // `TJ` d'une chaîne seule n'affiche rien : la ligne n'est pas
          // perdue, rien à refuser.
          startsWith('texte:$_phrase'));
    });

    test('/Fx en TJ', () {
      expect(
          _lire(_motif(
              cellule: '/Fx Do',
              fx: 'BT /F1 12 Tf 40 700 Td [($_cache)] TJ ET')),
          _refus);
    });
  });

  group('cellules et formulaires sans perte : lus', () {
    test('cellule sans /Resources qui affiche en /F1 de la page', () {
      final lu = _lire(_motif(cellule: 'BT /F1 12 Tf 40 760 Td (Motif) Tj ET'));
      expect(lu, startsWith('texte:$_phrase'));
    });

    test('cellule avec /Resources qui dessine /Fx', () {
      final lu = _lire(_motif(
          cellule: '/Fx Do',
          ressourcesCellule: '/Font << /F1 F1REF >> /XObject << /Fx FXREF >>'));
      expect(lu, startsWith('texte:$_phrase'));
      expect(lu, contains(_cache));
    });

    test('cellule sans /Resources qui dessine un formulaire sans texte', () {
      final lu = _lire(_motif(cellule: '/Fx Do', fx: '0 0 10 10 re f'));
      expect(lu, startsWith('texte:$_phrase'));
    });

    test('cellule sans /Resources, nom absent des ressources de la page', () {
      final lu = _lire(_motif(cellule: '/Absent Do'));
      expect(lu, startsWith('texte:$_phrase'));
    });
  });

  group('texte sans Tf dans une procédure Type3 : refusé', () {
    test('sonde de #983 : glyphe a affiché', () {
      expect(
          _lire(_type3('BT /T3 12 Tf 40 600 Td (a) Tj ET', procA: _procTexte)),
          _refus);
    });

    test('glyphe a affiché par TJ', () {
      expect(
          _lire(
              _type3('BT /T3 12 Tf 40 600 Td [(ba)] TJ ET', procA: _procTexte)),
          _refus);
    });

    test('procédure en TJ', () {
      expect(
          _lire(_type3('BT /T3 12 Tf 40 600 Td (a) Tj ET',
              procA: '1000 0 0 0 1000 1000 d1 BT [($_cache)] TJ ET')),
          _refus);
    });
  });

  group('Type3 sans perte : lue', () {
    test('glyphe à texte jamais affiché (seul b l\'est)', () {
      final lu =
          _lire(_type3('BT /T3 12 Tf 40 600 Td (b) Tj ET', procA: _procTexte));
      expect(lu, startsWith('texte:$_phrase'));
    });

    test('glyphe à texte affiché en Helvetica seulement', () {
      final lu =
          _lire(_type3('BT /F1 12 Tf 40 600 Td (a) Tj ET', procA: _procTexte));
      expect(lu, startsWith('texte:$_phrase'));
    });

    test('procédures en tracés', () {
      final lu = _lire(
          _type3('BT /T3 12 Tf 40 600 Td (ab) Tj ET', procA: '0 0 5 5 re f'));
      expect(lu, startsWith('texte:$_phrase'));
    });
  });
}
