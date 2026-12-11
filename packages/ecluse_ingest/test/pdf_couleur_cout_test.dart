import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import '../tool/sonde_p2_499.dart' show Pdf, fluxPiege;
import 'support/pdf_construction.dart';

/// P2-501, reprise 1/5 (sonde de la PR #872) : coût de la marche des espaces
/// de couleur.
///
/// La première version parcourait le graphe d'objets sous un espace de
/// couleur à chaque page, et en entier, y compris ce qui ne relève pas de la
/// couleur. Un DeviceN partagé par 200 pages, dont les attributs portent un
/// tableau d'un million de nombres (PDF de 2 Mo sans piège, lu en 32 ms sur
/// `main`), était refusé `plafond_duree` après 30 s ; des attributs qui
/// pointent vers le catalogue faisaient compter les contenus de toutes les
/// pages pour une seule (refus `plafond_taille` sans piège).
///
/// Les tests de coût comptent les objets examinés par la marche
/// ([pdfColorWalkSteps]) au lieu de chronométrer : le compte est le même sur
/// toute machine. Données synthétiques, construites ici.

/// Texte d'une page : assez de lettres pour qu'elle compte comme une page de
/// texte.
String _texte(int i) => 'Texte synthetique de la page $i pour la mesure';

/// PDF de [pages] pages qui partagent un même dictionnaire de ressources,
/// dont le DeviceN `/C0`, utilisé par chaque page (`cs`), a pour attributs
/// [attributs]. Chaque contenu porte en plus [remplissage] octets
/// d'opérateurs neutres, compressés.
Uint8List _partage(int pages, String attributs, {int remplissage = 0}) {
  final p = Pdf();
  p.add('<< /Type /Catalog /Pages 2 0 R >>');
  p.add(''); // arbre des pages, posé à la fin
  p.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final fonction = latin1.encode('{ 1 exch sub }');
  final fn = p.add(
      '<< /FunctionType 4 /Domain [0 1] /Range [0 1] '
      '/Length ${fonction.length} >>',
      fonction);
  final attr = p.add(attributs);
  final ressources = p.add('<< /Font << /F1 3 0 R >> /ColorSpace << '
      '/C0 [/DeviceN [/Encre] /DeviceGray $fn 0 R $attr 0 R] >> >>');
  final kids = <int>[];
  for (var i = 0; i < pages; i++) {
    final ops = StringBuffer('BT /F1 12 Tf 72 720 Td (${_texte(i)}) Tj ET\n'
        '/C0 cs 1 sc 0 0 10 10 re f\n');
    for (var k = 0; k < remplissage ~/ 4; k++) {
      ops.write('q Q\n');
    }
    final contenu = p.content(ops.toString(), flate: remplissage > 0);
    kids.add(p.add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
        '/Resources $ressources 0 R /Contents $contenu 0 R >>'));
  }
  p.set(
      2,
      '<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
      '/Count $pages >>');
  return p.bytes();
}

/// Tableau direct de [n] nombres.
String _nombres(int n) => '[${List.filled(n, '1').join(' ')}]';

/// Lit [pdf] dans l'isolat du test et rend le verdict et le nombre d'objets
/// examinés par la marche des couleurs.
(String, int) _lire(Uint8List pdf, {int maxPerPage = 32 * 1024 * 1024}) {
  pdfColorWalkSteps = 0;
  final r = ingestPdf(pdf,
      source: PdfGraphicsTextSource(
          maxDecodedBytesPerPage: maxPerPage,
          maxDecodedBytesTotal: 4 * maxPerPage));
  final verdict = switch (r) {
    IngestRefused(:final code) => code ?? 'refus sans motif',
    IngestedText() => 'texte',
  };
  return (verdict, pdfColorWalkSteps);
}

void main() {
  group('chaque objet sous un espace de couleur est examiné une fois', () {
    test('coût indépendant du nombre de pages (attributs de 20 000 nombres)',
        () {
      final attributs = '<< /Colorants << >> /Bidon ${_nombres(20000)} >>';
      final (v1, une) = _lire(_partage(1, attributs));
      final (v50, cinquante) = _lire(_partage(50, attributs));
      expect(v1, 'texte');
      expect(v50, 'texte');
      // Un objet examiné au plus une fois pour le document : le tableau ne
      // compte qu'une fois, quel que soit le nombre de pages.
      expect(une, lessThanOrEqualTo(20000 + 50));
      expect(cinquante, lessThanOrEqualTo(une + 50 * 4));
    });

    test('200 pages, attributs de 200 000 nombres : lu, une seule marche', () {
      final attributs = '<< /Bidon ${_nombres(200000)} >>';
      final (v, pas) = _lire(_partage(200, attributs));
      expect(v, 'texte');
      expect(pas, lessThanOrEqualTo(200000 + 200 * 4 + 50));
    });

    test('attributs qui pointent vers le catalogue : arbre des pages ignoré',
        () {
      final (v, pas) = _lire(_partage(200, '<< /Bidon 1 0 R >>'));
      expect(v, 'texte');
      // Le catalogue est examiné, pas les pages ni leurs contenus.
      expect(pas, lessThanOrEqualTo(200 * 4 + 50));
    });
  });

  test(
      'attributs qui pointent vers le catalogue : les contenus des autres '
      'pages ne comptent pas pour la page (lu sur main)', () {
    // 4 pages de 400 000 octets décodés chacune, plafond de 1 Mo par page :
    // chaque page tient seule, toutes ensemble non.
    final pdf = _partage(4, '<< /Bidon 1 0 R >>', remplissage: 400 * 1000);
    final (v, _) = _lire(pdf, maxPerPage: 1000 * 1000);
    expect(v, 'texte');
  });

  group('mesure gardée', () {
    test(
        'fonction partagée par deux espaces : comptée pour chaque page qui '
        'l\'atteint', () {
      // Fonction de 700 000 octets décodés, atteinte par /C0 (Séparation)
      // sur la page 1 et par /C1 (DeviceN, fonction assemblée) sur la page
      // 2, qui a 400 000 octets de contenu. Plafond de 1 Mo par page : la
      // page 2 le dépasse si la fonction est comptée pour elle, comme il le
      // doit (la bibliothèque la décode pour dessiner avec /C1).
      final p = _nouveau();
      final gros = zlib.encode(List<int>.filled(700 * 1000, 0x20));
      final fn = p.add(
          '<< /FunctionType 4 /Domain [0 1] /Range [0 1] '
          '/Filter /FlateDecode /Length ${gros.length} >>',
          gros);
      final pdf = _deuxPages(
          p,
          '/C0 [/Separation /A /DeviceGray $fn 0 R] '
              '/C1 [/DeviceN [/B] /DeviceGray << /FunctionType 3 /Domain [0 1] '
              '/Functions [$fn 0 R] /Bounds [] /Encode [0 1] >>]',
          '/C0 cs 1 sc',
          '/C1 cs 1 sc',
          remplissage2: 400 * 1000);
      final (v, _) = _lire(pdf, maxPerPage: 1000 * 1000);
      expect(v, 'plafond_taille');
    });

    test('piège sous un espace partagé par 50 pages : toujours refusé',
        () async {
      final p = Pdf();
      p.add('<< /Type /Catalog /Pages 2 0 R >>');
      p.add('');
      p.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>');
      final icc = fluxPiege(p, '/N 1');
      final res = p.add('<< /Font << /F1 3 0 R >> /ColorSpace << '
          '/C0 [/ICCBased $icc 0 R] >> >>');
      final kids = <int>[];
      for (var i = 0; i < 50; i++) {
        final c = p.content('BT /F1 12 Tf 72 720 Td (${_texte(i)}) Tj ET\n'
            '/C0 cs 1 sc\n');
        kids.add(p.add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
            '/Resources $res 0 R /Contents $c 0 R >>'));
      }
      p.set(
          2,
          '<< /Type /Pages /Kids [${kids.map((k) => '$k 0 R').join(' ')}] '
          '/Count 50 >>');
      final (code, duree) = await ingestionSousDelai(p.bytes());
      expect(code, 'filtre_non_pris_en_charge');
      expect(duree, lessThan(const Duration(seconds: 1)));
    });

    test(
        'base d\'un Indexed nommée, absente du contenu, piégée : refusé '
        '(la bibliothèque la cherche dans les ressources)', () async {
      final p = _nouveau();
      final icc = fluxPiege(p, '/N 3');
      final pdf = _deuxPages(
          p,
          '/C0 [/Indexed /C1 1 <000000FFFFFF>] /C1 [/ICCBased $icc 0 R]',
          '/C0 cs 1 sc',
          '');
      final (code, duree) = await ingestionSousDelai(pdf);
      expect(code, 'filtre_non_pris_en_charge');
      expect(duree, lessThan(const Duration(seconds: 1)));
    });

    test('fonction assemblée qui se contient : refus, pas de récursion', () {
      final p = _nouveau();
      final fn = p.add('');
      p.set(
          fn,
          '<< /FunctionType 3 /Domain [0 1] /Functions [$fn 0 R] '
          '/Bounds [] /Encode [0 1] >>');
      final pdf = _deuxPages(
          p, '/C0 [/Separation /A /DeviceGray $fn 0 R]', '/C0 cs', '');
      final (v, _) = _lire(pdf);
      expect(v, 'imbrication_excessive');
    });

    test('66 niveaux de tableaux de fonctions : refusé ; 60 : lu', () {
      String espace(int n) => '/C0 [/Separation /A /DeviceGray '
          '${'[' * n}<< /FunctionType 2 /Domain [0 1] /C0 [0] /C1 [1] /N 1 >>'
          '${']' * n}]';
      final (v66, _) = _lire(_deuxPages(_nouveau(), espace(66), '/C0 cs', ''));
      final (v60, _) = _lire(_deuxPages(_nouveau(), espace(60), '/C0 cs', ''));
      expect(v66, 'imbrication_excessive');
      expect(v60, 'texte');
    });
  });

  group('ce que la bibliothèque ne lit pas n\'est pas parcouru (lu sur main)',
      () {
    test('/Alternate piégé d\'un profil ICC', () async {
      final p = _nouveau();
      final piege = fluxPiege(p, '/N 3');
      final data = latin1.encode('profil');
      final icc = p.add(
          '<< /N 3 /Alternate [/ICCBased $piege 0 R] '
          '/Length ${data.length} >>',
          data);
      final (code, _) = await ingestionSousDelai(
          _deuxPages(p, '/C0 [/ICCBased $icc 0 R]', '/C0 cs 1 1 1 sc', ''));
      expect(code, 'texte:${_texte(1)}\n\n${_texte(2)}');
    });

    test('attributs piégés d\'un DeviceN', () async {
      final p = _nouveau();
      final piege = fluxPiege(p, '/N 3');
      final (code, _) = await ingestionSousDelai(_deuxPages(
          p,
          '/C0 [/DeviceN [/A] /DeviceGray << /FunctionType 2 /Domain [0 1] '
              '/C0 [0] /C1 [1] /N 1 >> << /Colorants << /A [/ICCBased $piege 0 R] '
              '>> >>]',
          '/C0 cs 1 sc',
          ''));
      expect(code, 'texte:${_texte(1)}\n\n${_texte(2)}');
    });
  });
}

/// PDF vide dont l'objet 1, le catalogue, est réservé pour [_deuxPages].
Pdf _nouveau() => Pdf()..add('');

/// Deux pages qui partagent un dictionnaire de ressources dont les espaces
/// de couleur sont [espaces], ajoutées à [p] (issu de [_nouveau], qui peut
/// déjà porter des objets) ; [ops1] et [ops2] suivent le texte de chaque page, et la page 2
/// porte en plus [remplissage2] octets d'opérateurs neutres compressés.
Uint8List _deuxPages(Pdf p, String espaces, String ops1, String ops2,
    {int remplissage2 = 0}) {
  const catalogue = 1; // réservé par [_nouveau]
  final arbre = p.add('');
  final police = p.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final res =
      p.add('<< /Font << /F1 $police 0 R >> /ColorSpace << $espaces >> >>');
  final c1 = p.content('BT /F1 12 Tf 72 720 Td (${_texte(1)}) Tj ET\n$ops1\n');
  final ops =
      StringBuffer('BT /F1 12 Tf 72 720 Td (${_texte(2)}) Tj ET\n$ops2\n');
  for (var k = 0; k < remplissage2 ~/ 4; k++) {
    ops.write('q Q\n');
  }
  final c2 = p.content(ops.toString(), flate: remplissage2 > 0);
  final kids = [
    for (final c in [c1, c2])
      p.add('<< /Type /Page /Parent $arbre 0 R /MediaBox [0 0 612 792] '
          '/Resources $res 0 R /Contents $c 0 R >>'),
  ];
  p.set(catalogue, '<< /Type /Catalog /Pages $arbre 0 R >>');
  p.set(arbre,
      '<< /Type /Pages /Kids [${kids[0]} 0 R ${kids[1]} 0 R] /Count 2 >>');
  return p.bytes();
}
