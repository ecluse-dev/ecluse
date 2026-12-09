import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-465 : les flux de police (`/FontFile`, `/FontFile2`, `/FontFile3`,
/// `/CIDToGIDMap`) sont décodés par la bibliothèque en chargeant la police,
/// hors de la mesure posée par P2-430, P2-455 et P2-459.
///
/// Sonde sur #808 (2e passage), cas H12 à H15 : un prédicteur TIFF
/// `/Predictor 2 /Colors 0` (P1) sur l'un de ces flux faisait boucler la
/// lecture plus de 12 s, sans motif. Le plafond de durée ne joue pas : il
/// n'est vérifié qu'entre deux pages.
///
/// Chaque cas s'exécute dans un isolat tué après un délai explicite
/// ([ingestionSousDelai]) : sur un arbre qui boucle, le test échoue par
/// dépassement, il ne bloque jamais la CI. Contenu synthétique.

const _phrase = 'Ligne de texte synthetique pour la page';

/// Octets d'un « programme de police » synthétique : la bibliothèque ne sait
/// pas l'analyser et retombe sur sa police de repli, mais elle le décode
/// d'abord, avec ses filtres.
final List<int> _programme =
    latin1.encode('programme de police synthetique ' * 64);

/// CMap `/ToUnicode` identité sur l'ASCII imprimable, codes sur [octets]
/// octets.
List<int> _cmapIdentite(int octets) {
  final bas = octets == 1 ? '00' : '0000';
  final haut = octets == 1 ? 'FF' : 'FFFF';
  final debut = octets == 1 ? '20' : '0020';
  final fin = octets == 1 ? '7E' : '007E';
  return latin1.encode('''
/CIDInit /ProcSet findresource begin
12 dict begin
begincmap
/CMapName /Synthetique def
/CMapType 2 def
1 begincodespacerange
<$bas> <$haut>
endcodespacerange
1 beginbfrange
<$debut> <$fin> <0020>
endbfrange
endcmap
CMapName currentdict /CMap defineresource pop
end
end
''');
}

/// Où se trouve le flux de police éprouvé.
enum Flux {
  /// `/CIDToGIDMap` d'une police CID descendante (H12).
  cidToGidMap,

  /// `/FontFile2` d'une police CID descendante (H13).
  fontFile2Cid,

  /// `/FontFile2` d'une police TrueType simple (H14).
  fontFile2TrueType,

  /// `/FontFile` d'une police Type1 (H15).
  fontFileType1,

  /// `/FontFile3` (Type1C) d'une police Type1.
  fontFile3Type1,

  /// `/FontFile3` (CIDFontType0C) d'une police CID descendante.
  fontFile3Cid,
}

bool _estCid(Flux f) =>
    f == Flux.cidToGidMap || f == Flux.fontFile2Cid || f == Flux.fontFile3Cid;

/// Contenu de page qui affiche [_phrase] avec `/F1`, en codes d'un octet ou,
/// pour une police CID (`/Identity-H`), de deux.
List<int> _contenu(bool cid) {
  if (!cid) return latin1.encode('BT /F1 12 Tf 40 800 Td ($_phrase) Tj ET\n');
  final hex =
      _phrase.codeUnits.map((c) => c.toRadixString(16).padLeft(4, '0')).join();
  return latin1.encode('BT /F1 12 Tf 40 800 Td <$hex> Tj ET\n');
}

/// Description d'une police `/F1` dont le flux [flux] a pour dictionnaire
/// [dictFlux] et pour octets [octets], numérotée à partir de l'objet
/// [premier]. Renvoie les objets et leurs flux, la police en tête.
(List<String>, List<List<int>?>) _police(
    Flux flux, String dictFlux, List<int> octets, int premier) {
  final descripteur = premier + 1, fichier = premier + 2;
  final table = premier + 3, descendante = premier + 4;
  final cid = _estCid(flux);
  final cleFichier = switch (flux) {
    Flux.fontFileType1 => 'FontFile',
    Flux.fontFile3Type1 || Flux.fontFile3Cid => 'FontFile3',
    _ => 'FontFile2',
  };
  final sousTypeFichier = switch (flux) {
    Flux.fontFile3Type1 => '/Subtype /Type1C ',
    Flux.fontFile3Cid => '/Subtype /CIDFontType0C ',
    _ => '',
  };
  // Pour H12, le flux éprouvé est la /CIDToGIDMap : le descripteur porte un
  // programme de police légitime, non compressé.
  final fichierEprouve = flux != Flux.cidToGidMap;
  final objets = <String>[
    if (cid)
      '<< /Type /Font /Subtype /Type0 /BaseFont /Synthetique '
          '/Encoding /Identity-H /DescendantFonts [$descendante 0 R] '
          '/ToUnicode $table 0 R >>'
    else
      '<< /Type /Font /Subtype '
          '${flux == Flux.fontFile2TrueType ? '/TrueType' : '/Type1'} '
          '/BaseFont /Synthetique /FirstChar 32 /LastChar 126 '
          '/FontDescriptor $descripteur 0 R /ToUnicode $table 0 R >>',
    '<< /Type /FontDescriptor /FontName /Synthetique /Flags 32 '
        '/FontBBox [0 0 1000 1000] /ItalicAngle 0 /Ascent 800 '
        '/Descent -200 /CapHeight 700 /StemV 80 '
        '/$cleFichier $fichier 0 R >>',
    fichierEprouve
        ? '<< $sousTypeFichier/Length ${octets.length} $dictFlux >>'
        : '<< $sousTypeFichier/Length ${_programme.length} >>',
    '<< /Length ${_cmapIdentite(cid ? 2 : 1).length} >>',
    if (cid)
      '<< /Type /Font '
          '/Subtype ${flux == Flux.fontFile3Cid ? '/CIDFontType0' : '/CIDFontType2'} '
          '/BaseFont /Synthetique /CIDSystemInfo << /Registry (Adobe) '
          '/Ordering (Identity) /Supplement 0 >> '
          '/FontDescriptor $descripteur 0 R '
          '${flux == Flux.cidToGidMap ? '/CIDToGIDMap ${premier + 5} 0 R' : '/CIDToGIDMap /Identity'} >>',
    if (flux == Flux.cidToGidMap) '<< /Length ${octets.length} $dictFlux >>',
  ];
  final flux_ = <List<int>?>[
    null,
    null,
    fichierEprouve ? octets : _programme,
    _cmapIdentite(cid ? 2 : 1),
    if (cid) null,
    if (flux == Flux.cidToGidMap) octets,
  ];
  return (objets, flux_);
}

/// Page unique dont la police `/F1` porte le flux éprouvé.
Uint8List _pagePolice(Flux flux, String dictFlux, List<int> octets) {
  final contenu = _contenu(_estCid(flux));
  final (objets, flux_) = _police(flux, dictFlux, octets, 5);
  return pdfObjets([
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>',
    '<< /Length ${contenu.length} >>',
    ...objets,
  ], [
    null,
    null,
    null,
    contenu,
    ...flux_,
  ]);
}

/// Page qui dessine un formulaire `/Fx` ; la police `/F1` n'est déclarée que
/// dans les ressources du formulaire.
Uint8List _pageFormulaire(Flux flux, String dictFlux, List<int> octets) {
  final contenu = _contenu(_estCid(flux));
  final page = latin1.encode('q /Fx Do Q\n');
  final (objets, flux_) = _police(flux, dictFlux, octets, 6);
  return pdfObjets([
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents 4 0 R /Resources << /XObject << /Fx 5 0 R >> >> >>',
    '<< /Length ${page.length} >>',
    '<< /Type /XObject /Subtype /Form /BBox [0 0 595 842] '
        '/Resources << /Font << /F1 6 0 R >> >> /Length ${contenu.length} >>',
    ...objets,
  ], [
    null,
    null,
    null,
    page,
    contenu,
    ...flux_,
  ]);
}

/// Document de [pages] pages qui partagent un même flux de police. Avec
/// [policeParPage], chaque page a son dictionnaire de police `/F1`, et tous
/// citent le même descripteur (forme H22 appliquée aux polices) ; sinon,
/// toutes les pages citent le même objet police, que la bibliothèque ne
/// charge qu'une fois. Le contenu est un seul objet.
Uint8List _pagesPartagees(
    {required int pages,
    bool policeParPage = false,
    required Flux flux,
    required String dictFlux,
    required List<int> octets}) {
  final contenu = _contenu(_estCid(flux));
  // 1 catalogue, 2 arbre, 3 contenu, puis la police partagée (5 ou 6 objets),
  // puis les pages et leur propre dictionnaire de police.
  final (objets, flux_) = _police(flux, dictFlux, octets, 4);
  final premiere = 4 + objets.length;
  final kids = [for (var i = 0; i < pages; i++) '${premiere + 2 * i} 0 R'];
  final tous = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${kids.join(' ')}] /Count $pages >>',
    '<< /Length ${contenu.length} >>',
    ...objets,
  ];
  final tousFlux = <List<int>?>[null, null, contenu, ...flux_];
  for (var i = 0; i < pages; i++) {
    final numero = premiere + 2 * i;
    final police = policeParPage ? numero + 1 : 4;
    tous.add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents 3 0 R /Resources << /Font << /F1 $police 0 R >> >> >>');
    tousFlux.add(null);
    // Dictionnaire de police propre à la page, qui cite les objets partagés
    // (descripteur, table, descendante) : copie de l'objet 4. Gardé sans
    // [policeParPage] pour que la numérotation ne change pas.
    tous.add(objets.first);
    tousFlux.add(null);
  }
  return pdfObjets(tous, tousFlux);
}

/// Témoins : programmes de police légitimes, sans filtre, Flate, et Flate
/// avec un prédicteur accepté.
List<(String, String, List<int>)> _temoinsFlux() => [
      ('sans filtre', '', _programme),
      ('Flate', '/Filter /FlateDecode', zlibOctets(_programme)),
      (
        'Flate, /Predictor 12 /Columns 1',
        '/Filter /FlateDecode /DecodeParms << /Predictor 12 /Columns 1 >>',
        zlibOctets([
          for (final b in _programme) ...[0, b]
        ])
      ),
    ];

/// Programme de police synthétique de [mio] Mio décodés.
List<int> _gros(int mio) => zlibOctets(
    [..._programme, ...List.filled((mio << 20) - _programme.length, 0x20)]);

const _p1 = '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Colors 0 >>';

void main() {
  group('P2-465 : P1 dans un flux de police, refus en < 1 s', () {
    for (final (cas, flux) in [
      ('H12', Flux.cidToGidMap),
      ('H13', Flux.fontFile2Cid),
      ('H14', Flux.fontFile2TrueType),
      ('H15', Flux.fontFileType1),
      ('FontFile3 Type1C', Flux.fontFile3Type1),
      ('FontFile3 CID', Flux.fontFile3Cid),
    ]) {
      test('$cas (${flux.name}) : page', () async {
        final (code, duree) = await ingestionSousDelai(
            _pagePolice(flux, _p1, zlibOctets(_programme)));
        expect(code, pdfRefusalUnsupportedFilter);
        expect(duree, lessThan(const Duration(seconds: 1)));
      }, timeout: const Timeout(Duration(seconds: 30)));

      test('$cas (${flux.name}) : police d\'un formulaire dessiné', () async {
        final (code, duree) = await ingestionSousDelai(
            _pageFormulaire(flux, _p1, zlibOctets(_programme)));
        expect(code, pdfRefusalUnsupportedFilter);
        expect(duree, lessThan(const Duration(seconds: 1)));
      }, timeout: const Timeout(Duration(seconds: 30)));
    }
  });

  // Une police légitime donne le même texte que sur `main` (relevé sur `main`
  // avant la correction : texte lu pour les 36 combinaisons).
  group('P2-465 : témoins, programmes de police légitimes lus', () {
    for (final flux in Flux.values) {
      for (final (nom, dict, octets) in _temoinsFlux()) {
        test('${flux.name}, $nom : texte lu', () async {
          final (code, _) =
              await ingestionSousDelai(_pagePolice(flux, dict, octets));
          expect(code, 'texte:$_phrase');
          final (codeFormulaire, _) =
              await ingestionSousDelai(_pageFormulaire(flux, dict, octets));
          expect(codeFormulaire, 'texte:$_phrase');
        }, timeout: const Timeout(Duration(seconds: 30)));
      }
    }
  });

  group('P2-465 : flux de police partagé mesuré une seule fois', () {
    // 199 pages citent la même police, dont le programme fait 16 Mio
    // décodés : la bibliothèque le décode une fois. Mesuré une fois, le
    // document se lit en moins d'une seconde sur la machine de l'agent ;
    // redécodé à chaque page pour la mesure, 3,2 Gio à décompresser.
    for (final flux in [Flux.fontFile2TrueType, Flux.cidToGidMap]) {
      test('${flux.name} de 16 Mio partagé par 199 pages : < 8 s', () async {
        final (code, duree) = await ingestionSousDelai(
            _pagesPartagees(
                pages: 199,
                flux: flux,
                dictFlux: '/Filter /FlateDecode',
                octets: _gros(16)),
            delai: const Duration(seconds: 90));
        expect(code, 'texte:${List.filled(199, _phrase).join('\n\n')}');
        expect(duree, lessThan(const Duration(seconds: 8)));
      }, timeout: const Timeout(Duration(seconds: 120)));
    }

    // P1 sur un programme partagé par 199 pages : refus à la première page.
    test('P1 sur un programme de police partagé par 199 pages : refus',
        () async {
      final (code, duree) = await ingestionSousDelai(_pagesPartagees(
          pages: 199,
          policeParPage: true,
          flux: Flux.fontFile2TrueType,
          dictFlux: _p1,
          octets: zlibOctets(_programme)));
      expect(code, pdfRefusalUnsupportedFilter);
      expect(duree, lessThan(const Duration(seconds: 1)));
    }, timeout: const Timeout(Duration(seconds: 30)));

    // Le plafond de page vaut pour les programmes de police : un programme
    // de 2 Mio décodés sous un plafond de 1 Mio par page est refusé.
    test('programme de police au-delà du plafond de page : refus', () async {
      final (code, _) = await ingestionSousDelai(
          _pagePolice(Flux.fontFile2TrueType, '/Filter /FlateDecode', _gros(2)),
          maxPerPage: 1 << 20);
      expect(code, pdfRefusalTooLarge);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
