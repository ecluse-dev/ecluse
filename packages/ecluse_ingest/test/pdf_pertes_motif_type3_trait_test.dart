import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-604 (décision 128, règle 4 de CLAUDE.md) : trois pertes de texte
/// anciennes, sans refus, relevées par la sonde de #990.
///
/// 1. Motif choisi (`scn`, `SCN`) depuis une cellule de motif sans
///    /Resources (C07, R1-15). `pdf_graphics` 16.2.0 exécute la cellule avec
///    des ressources vides : le motif `/P1` n'y est pas trouvé, et la
///    cellule de P1, qui affiche le texte, n'est jamais exécutée. P2-599 ne
///    traitait ce cas que pour `Do`.
/// 2. Police Type3 sans `/Differences` (R2-09, R2-10, N-05) : la
///    bibliothèque ne relie un code à sa procédure de glyphe que par
///    `/Differences` (`PdfFontInfo._loadType3Procs`). Une procédure qu'un
///    lecteur conforme trouve par l'encodage de base (code 97 → `/a`) n'est
///    jamais exécutée, et son texte est perdu.
/// 3. Motif de trait (W4-8) : `_paint` ne remplit par motif que les
///    remplissages ; un trait (`S`) sous un motif choisi par `SCN` n'exécute
///    pas la cellule, dont le texte est perdu.
///
/// Contenu synthétique : noms inventés.

const _phrase = 'Ligne de texte synthetique pour la page';
const _cache = 'Mme ZORGLUB Odile';
const _refus = 'texte_taille_nulle';

String _lire(Uint8List pdf) => switch (ingestPdf(pdf)) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:$text',
    };

/// Constructeur d'objets numérotés à partir de 2 (1 : catalogue).
final class _Pdf {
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

  /// Page unique de contenu [contenu] et de ressources [ressources].
  Uint8List page(String contenu, String ressources) {
    final c = ajouteFlux(contenu);
    final pages = objets.length + 2;
    final page = ajoute('<< /Type /Page /Parent $pages 0 R '
        '/MediaBox [0 0 600 850] /Resources << $ressources >> '
        '/Contents $c 0 R >>');
    ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
    objets[0] = '<< /Type /Catalog /Pages $pages 0 R >>';
    return pdfObjets(objets, flux);
  }
}

const _motifDict = '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
    '/BBox [0 0 600 850] /XStep 600 /YStep 850';

const _entete = 'BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n';

/// Règle 1 : la page remplit avec `/P0`, dont la cellule, sans /Resources,
/// fait [cellule0] ; `/P1` (cellule [cellule1], ressources propres sauf si
/// [p1SansRessources]) et `/Fx` (texte caché) sont des ressources de la
/// page. [ressourcesP0] donne des /Resources à P0 (témoin).
Uint8List _imbrique(
    {String cellule0 = '/Pattern cs /P1 scn 0 0 600 850 re f',
    String cellule1 = 'BT /F1 12 Tf 40 700 Td ($_cache) Tj ET',
    bool p1SansRessources = false,
    bool ressourcesP0 = false}) {
  final d = _Pdf();
  final f1 = d.ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final fx = d.ajouteFlux('BT /F1 12 Tf 40 700 Td ($_cache) Tj ET',
      dict: '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
          '/Resources << /Font << /F1 $f1 0 R >> >>');
  final p1 = d.ajouteFlux(cellule1,
      dict: '$_motifDict ${p1SansRessources ? '' : '/Resources << '
          '/Font << /F1 $f1 0 R >> /XObject << /Fx $fx 0 R >> >>'}');
  final p0 = d.ajouteFlux(cellule0,
      dict: '$_motifDict ${ressourcesP0 ? '/Resources << '
          '/Pattern << /P1 $p1 0 R >> >>' : ''}');
  return d.page(
      '$_entete/Pattern cs /P0 scn 0 0 600 850 re f',
      '/Font << /F1 $f1 0 R >> /XObject << /Fx $fx 0 R >> '
          '/Pattern << /P0 $p0 0 R /P1 $p1 0 R >>');
}

/// Règle 2 : `/T3`, police Type3 d'encodage [encodage], dont le glyphe `a`
/// a la procédure [procA] et `b` une procédure de tracé ; la page affiche
/// [affiche] en `/T3`.
Uint8List _type3(String encodage,
    {String procA = _procTexte, String affiche = '(a)'}) {
  final d = _Pdf();
  final f1 = d.ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final a = d.ajouteFlux(procA);
  final b = d.ajouteFlux('1000 0 0 0 1000 1000 d1 0 0 10 10 re f');
  final t3 = d.ajoute('<< /Type /Font /Subtype /Type3 '
      '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
      '/CharProcs << /a $a 0 R /b $b 0 R >> /Encoding $encodage '
      '/FirstChar 97 /LastChar 98 /Widths [1000 1000] >>');
  return d.page('${_entete}BT /T3 12 Tf 40 600 Td $affiche Tj ET',
      '/Font << /F1 $f1 0 R /T3 $t3 0 R >>');
}

const _procTexte = '1000 0 0 0 1000 1000 d1 BT 40 700 Td ($_cache) Tj ET';

/// Règle 3 : `/P0`, motif dont la cellule (avec /Resources) dessine `/Fx`
/// (texte caché) ; la page fait [peinture] après l'en-tête.
Uint8List _trait(String peinture, {String cellule = '/Fx Do'}) {
  final d = _Pdf();
  final f1 = d.ajoute('<< /Type /Font /Subtype /Type1 '
      '/BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  final fx = d.ajouteFlux('BT /F1 12 Tf 40 700 Td ($_cache) Tj ET',
      dict: '/Type /XObject /Subtype /Form /BBox [0 0 600 850] '
          '/Resources << /Font << /F1 $f1 0 R >> >>');
  final p0 = d.ajouteFlux(cellule,
      dict: '$_motifDict /Resources << /Font << /F1 $f1 0 R >> '
          '/XObject << /Fx $fx 0 R >> >>');
  return d.page('$_entete$peinture',
      '/Font << /F1 $f1 0 R >> /Pattern << /P0 $p0 0 R >>');
}

Matcher get _luAvecCache => allOf(startsWith('texte:'), contains(_cache));

void main() {
  group('1. motif choisi depuis une cellule sans /Resources : refusé', () {
    test('C07 : scn de /P1, cellule de P1 à texte', () {
      expect(_lire(_imbrique()), _refus);
    });
    test('C07c : cellule de P1 qui dessine /Fx', () {
      expect(_lire(_imbrique(cellule1: '/Fx Do')), _refus);
    });
    test('C07d : P1 choisi pour le trait (SCN … S)', () {
      expect(
          _lire(_imbrique(cellule0: '/Pattern CS /P1 SCN 0 0 m 600 850 l S')),
          _refus);
    });
    test('C07e : P1 lui-même sans /Resources', () {
      expect(
          _lire(_imbrique(
              p1SansRessources: true,
              cellule1: 'BT 40 700 Td ($_cache) Tj ET')),
          _refus);
    });
    test('témoin C07b : P0 avec /Resources qui citent P1 : lu', () {
      expect(_lire(_imbrique(ressourcesP0: true)), _luAvecCache);
    });
    test('témoin : cellule de P1 sans texte : lue', () {
      expect(_lire(_imbrique(cellule1: '0 0 10 10 re f')),
          allOf(startsWith('texte:$_phrase'), isNot(contains(_cache))));
    });
  });

  group('2. Type3 sans /Differences : refusé', () {
    for (final (nom, encodage) in [
      ('R2-09 : /Encoding /WinAnsiEncoding', '/WinAnsiEncoding'),
      (
        'R2-10 : /BaseEncoding sans /Differences',
        '<< /Type /Encoding /BaseEncoding /WinAnsiEncoding >>'
      ),
      ('N-05 : /Encoding /StandardEncoding', '/StandardEncoding'),
      (
        'dictionnaire sans /BaseEncoding ni /Differences',
        '<< /Type /Encoding >>'
      ),
      (
        '/Differences qui ne nomme pas le code affiché',
        '<< /Type /Encoding /Differences [98 /b] >>'
      ),
    ]) {
      test(nom, () => expect(_lire(_type3(encodage)), _refus));
    }
    test('code hors ASCII sans /Differences : refusé par prudence', () {
      expect(_lire(_type3('/WinAnsiEncoding', affiche: '<e9>')), _refus);
    });
    test('témoin : procédure de tracé sans /Differences : lu', () {
      expect(
          _lire(_type3('/WinAnsiEncoding',
              procA: '1000 0 0 0 1000 1000 d1 0 0 10 10 re f')),
          startsWith('texte:$_phrase'));
    });
    test('témoin : seul b (tracé) affiché sans /Differences : lu', () {
      expect(_lire(_type3('/WinAnsiEncoding', affiche: '(b)')),
          startsWith('texte:$_phrase'));
    });
  });

  group('témoins Type3 (familles W1 et W2 de la sonde de #990) : lus', () {
    const differences = '<< /Type /Encoding /Differences [97 /a /b] >>';
    const trace = '1000 0 0 0 1000 1000 d1 0 0 10 10 re f';
    for (final (nom, encodage, procA, affiche) in [
      ('W1 : tracé, /Differences, Tj', differences, trace, '(ab)'),
      ('W1 : tracé, /Differences, hexadécimal', differences, trace, '<6162>'),
      ('W1 : tracé, WinAnsi, Tj', '/WinAnsiEncoding', trace, '(ab)'),
      (
        'W2 : texte jamais affiché, /Differences',
        differences,
        _procTexte,
        '(b)'
      ),
      (
        'W2 : texte jamais affiché, StandardEncoding',
        '/StandardEncoding',
        _procTexte,
        '(bbb)'
      ),
      (
        'W2 : code sans glyphe (espace), WinAnsi',
        '/WinAnsiEncoding',
        _procTexte,
        '( )'
      ),
    ]) {
      test(nom, () {
        expect(_lire(_type3(encodage, procA: procA, affiche: affiche)),
            startsWith('texte:$_phrase'));
      });
    }
  });

  group('3. motif de trait dont la cellule affiche du texte : refusé', () {
    test('W4-8 : /Pattern CS /P0 SCN 0 0 m 10 10 l S', () {
      expect(_lire(_trait('/Pattern CS /P0 SCN 0 0 m 10 10 l S')), _refus);
    });
    test('SC et trait fermé (s)', () {
      expect(_lire(_trait('/Pattern CS /P0 SC 0 0 m 10 10 l s')), _refus);
    });
    test('témoin W4 : même motif en remplissage : lu avec le texte', () {
      expect(
          _lire(_trait('/Pattern cs /P0 scn 0 0 600 850 re f')), _luAvecCache);
    });
    test('témoin : motif de trait sans texte : lu', () {
      expect(
          _lire(_trait('/Pattern CS /P0 SCN 0 0 m 10 10 l S',
              cellule: '0 0 10 10 re f')),
          startsWith('texte:$_phrase'));
    });
  });
}
