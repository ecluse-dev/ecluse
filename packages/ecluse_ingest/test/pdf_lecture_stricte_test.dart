import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// P2-484, reprise 2 : la règle est additive par construction.
///
/// - Un PDF que la marche ordinaire accepte est lu comme avant.
/// - Un PDF qu'elle refuse pour imbrication (ici : neuf polices Type3 de
///   tracés, sans `/Resources`, sur une page) n'est lu que si **rien** n'en
///   est perdu ; sinon le refus est gardé.
///
/// L'oracle compte les textes affichés : chaque contenu affiche un mot qui
/// n'appartient qu'à lui, et tout mot atteignable en suivant les dessins doit
/// être dans le texte lu. Il ne dépend pas du code testé. Contenu synthétique.

const _trop = pdfRefusalTooDeep;
const _tete = 'Ligne de texte synthetique pour la page';
const _trait = '0 0 m 1 1 l S';

/// PDF en construction : l'objet 1 est le catalogue, l'objet 2 l'arbre des
/// pages, l'objet 3 une police ordinaire.
final class _Pdf {
  final objets = <String>[
    '',
    '',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding >>'
  ];
  final flux = <List<int>?>[null, null, null];
  final pages = <int>[];

  int ajoute(String dict, [String? contenu]) {
    objets.add(contenu == null
        ? dict
        : '<< $dict /Length ${latin1.encode(contenu).length} >>');
    flux.add(contenu == null ? null : latin1.encode(contenu));
    return objets.length;
  }

  int formulaire(String contenu, String? ressources, {String autres = ''}) =>
      ajoute(
          '/Type /XObject /Subtype /Form /BBox [0 0 600 850] $autres '
          '${ressources == null ? '' : '/Resources $ressources'}',
          contenu);

  /// Police Type3 d'un glyphe, de code [code] et de nom [nom].
  int type3(String procedure,
      {String? ressources, int code = 97, String nom = 'a'}) {
    final g = ajoute('', '1000 0 d0 $procedure');
    return ajoute('<< /Type /Font /Subtype /Type3 /FontBBox [0 0 1000 1000] '
        '/FontMatrix [0.001 0 0 0.001 0 0] /CharProcs << /$nom $g 0 R >> '
        '/Encoding << /Type /Encoding /Differences [$code /$nom] >> '
        '/FirstChar $code /LastChar $code /Widths [1000] '
        '${ressources == null ? '' : '/Resources $ressources'} >>');
  }

  void page(String contenu, String ressources) {
    final c = ajoute('', 'BT /F 12 Tf 40 800 Td ($_tete) Tj ET\n$contenu');
    pages.add(ajoute('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 600 850] '
        '/Resources $ressources /Contents $c 0 R >>'));
  }

  /// Page qui dessine neuf polices Type3 de tracés ([plates]) puis [contenu].
  void pagePlate(String contenu,
      {String fonts = '',
      String xobjets = '',
      String autres = '',
      int plates = 9}) {
    final t = [for (var i = 0; i < plates; i++) type3(_trait)];
    page(
        '${[
          for (var i = 0; i < plates; i++) 'BT /Z$i 1 Tf (a) Tj ET\n'
        ].join()}'
            '$contenu',
        '<< /Font << /F 3 0 R $fonts '
            '${[
          for (var i = 0; i < plates; i++) '/Z$i ${t[i]} 0 R'
        ].join(' ')} >> '
            '/XObject << $xobjets >> $autres >>');
  }

  Uint8List octets() {
    objets[0] = '<< /Type /Catalog /Pages 2 0 R >>';
    objets[1] = '<< /Type /Pages /Count ${pages.length} '
        '/Kids [${pages.map((p) => '$p 0 R').join(' ')}] >>';
    return pdfObjets(objets, flux);
  }
}

String _mot(String m) => 'BT /F 12 Tf 40 400 Td ($m) Tj ET\n';
const _police = '/Font << /F 3 0 R >>';

/// Chaîne de [n] formulaires à ressources propres ; le dernier affiche [mot].
int _chaine(_Pdf pdf, int n, String mot) {
  var id = pdf.formulaire(_mot(mot), '<< $_police >>');
  for (var i = 1; i < n; i++) {
    id = pdf.formulaire('/N Do\n', '<< /XObject << /N $id 0 R >> >>');
  }
  return id;
}

void main() {
  Future<String> lit(Uint8List pdf) async => (await ingestionSousDelai(pdf)).$1;

  group('refusé par la marche ordinaire, du texte serait perdu : refus', () {
    Uint8List plate(void Function(_Pdf) fin) {
      final pdf = _Pdf();
      fin(pdf);
      return pdf.octets();
    }

    final cas = <(String, Uint8List)>[
      for (final n in [2, 3, 5])
        (
          'chaîne de $n Type3 sans /Resources',
          plate((p) {
            final t = [
              for (var i = 0; i < n; i++)
                p.type3(i == n - 1
                    ? _mot('PROFOND')
                    : 'BT /T${i + 1} 1000 Tf (a) Tj ET')
            ];
            p.pagePlate('BT /T0 12 Tf (a) Tj ET\n',
                fonts:
                    [for (var i = 0; i < n; i++) '/T$i ${t[i]} 0 R'].join(' '));
          })
        ),
      for (final n in [1, 2, 7])
        (
          'Type3 sans /Resources qui dessine $n formulaires',
          plate((p) => p.pagePlate('BT /T 12 Tf (a) Tj ET\n',
              fonts: '/T ${p.type3('/X Do')} 0 R',
              xobjets: '/X ${_chaine(p, n, 'PROFOND')} 0 R'))
        ),
      (
        'Type3 à /Resources propres qui affiche du texte',
        plate((p) => p.pagePlate('BT /T 12 Tf (a) Tj ET\n',
            fonts:
                '/T ${p.type3(_mot('X'), ressources: '<< $_police >>')} 0 R'))
      ),
      (
        'texte d\'un glyphe après une police absente',
        plate((p) => p.pagePlate('BT /T 12 Tf (a) Tj ET\n',
            fonts: '/T ${p.type3('BT /Absente 9 Tf (x) 5 Tj ET')} 0 R'))
      ),
      (
        'glyphe affiché sans caractère connu (code 12)',
        plate((p) => p.pagePlate('BT /T 12 Tf <0C> Tj ET\n',
            fonts: '/T ${p.type3(_trait, code: 12, nom: 'g12')} 0 R'))
      ),
      (
        'motif de pavage',
        plate((p) {
          final m = p.ajoute(
              '/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 '
              '/BBox [0 0 600 850] /XStep 600 /YStep 850 '
              '/Resources << $_police >>',
              _mot('PROFOND'));
          p.pagePlate('/Pattern CS /M SCN 0 0 9 9 re S\n',
              autres: '/Pattern << /M $m 0 R >>');
        })
      ),
      (
        'masque souple',
        plate((p) {
          final f = p.formulaire(_mot('PROFOND'), '<< $_police >>',
              autres: '/Group << /S /Transparency >>');
          p.pagePlate('/G gs $_trait\n',
              autres: '/ExtGState << /G << /SMask '
                  '<< /S /Luminosity /G $f 0 R >> >> >>');
        })
      ),
      (
        'calque',
        plate((p) => p.pagePlate('/OC /C BDC ${_mot('PROFOND')} EMC\n',
            autres: '/Properties << /C << /Type /OCG /Name (C) >> >>'))
      ),
      (
        'neuf formulaires imbriqués',
        plate((p) => p.pagePlate('/X Do\n',
            xobjets: '/X ${_chaine(p, 9, 'PROFOND')} 0 R'))
      ),
      (
        'dix-sept formulaires, nommés du plus profond au moins profond',
        plate((p) {
          final ids = <int>[];
          var id = p.formulaire(_mot('PROFOND'), '<< $_police >>');
          ids.add(id);
          for (var i = 1; i < 17; i++) {
            id = p.formulaire('/N Do\n', '<< /XObject << /N $id 0 R >> >>');
            ids.add(id);
          }
          p.pagePlate(
              '${[for (var i = 0; i < 16; i++) '/X$i /Perceptual ri\n'].join()}'
              '/X16 Do\n',
              xobjets: [for (var i = 0; i < 17; i++) '/X$i ${ids[i]} 0 R']
                  .join(' '));
        })
      ),
      // La marche ordinaire refuse la page plate : la perte d'une autre page,
      // acceptée seule, garde le document refusé, avant comme après.
      for (final avant in [true, false])
        (
          'perte sur la page ${avant ? 'd\'avant' : 'd\'après'}',
          plate((p) {
            void perte() => p.page(
                'BT /T 12 Tf (a) Tj ET\n',
                '<< /Font << /F 3 0 R /T ${p.type3('/X Do')} 0 R >> '
                    '/XObject << /X ${_chaine(p, 1, 'PROFOND')} 0 R >> >>');
            if (avant) perte();
            p.pagePlate('');
            if (!avant) perte();
          })
        ),
    ];
    for (final (nom, pdf) in cas) {
      test(nom, () async => expect(await lit(pdf), _trop));
    }
  });

  group('refusé par la marche ordinaire, rien n\'est perdu : lu', () {
    test('image en ligne aux clés homonymes de polices et de formulaires',
        () async {
      final pdf = _Pdf();
      final t = pdf.type3('BI /W 8 /H 1 /BPC 1 /IM true /D [1 0] ID x EI');
      final f = pdf.formulaire(_mot('MOT'), '<< $_police >>');
      pdf.pagePlate('BT /W 1 Tf (a) Tj ET\n/H Do\n',
          fonts: '/W $t 0 R /D 3 0 R', xobjets: '/H $f 0 R');
      expect(await lit(pdf.octets()), allOf(contains(_tete), contains('MOT')));
    });

    test('glyphe qui dessine une image', () async {
      final pdf = _Pdf();
      final image = pdf.ajoute(
          '/Type /XObject /Subtype /Image /Width 8 /Height 1 '
              '/ImageMask true /BitsPerComponent 1',
          'x');
      pdf.pagePlate('BT /T 1 Tf (a) Tj ET\n',
          fonts: '/T ${pdf.type3('/Im Do')} 0 R', xobjets: '/Im $image 0 R');
      expect(await lit(pdf.octets()), startsWith('texte:$_tete'));
    });

    test('page ordinaire, page plate, page ordinaire', () async {
      final pdf = _Pdf();
      pdf.page(_mot('AVANT'), '<< $_police >>');
      pdf.pagePlate('');
      pdf.page(_mot('APRES'), '<< $_police >>');
      expect(
          await lit(pdf.octets()), allOf(contains('AVANT'), contains('APRES')));
    });
  });

  // Sonde sur #845 (2e passage) : lus sur `main`, refusés par la reprise 1.
  group('homonymes, deux niveaux réels : lu comme sur main', () {
    for (final n in [9, 12]) {
      for (final (nom, ecrit, autres, fonts) in [
        ('police', 'BT /N0 10 Tf ET', '', '/N0 3 0 R'),
        (
          'calque',
          '/OC /N0 BDC EMC',
          '/Properties << /N0 << /Type /OCG /Name (C) >> >>',
          ''
        ),
        ('état graphique', '/N0 gs', '/ExtGState << /N0 << /LW 1 >> >>', ''),
      ]) {
        test('$n formulaires, $nom', () async {
          final pdf = _Pdf();
          final res = pdf.ajoute('');
          final ids = [
            for (var i = 0; i < n; i++)
              pdf.formulaire(
                  i == 0
                      ? [for (var k = 1; k < n; k++) '/N$k Do\n'].join()
                      : '$ecrit\n${_mot('MOT$i')}',
                  '$res 0 R')
          ];
          pdf.objets[res - 1] = '<< /Font << /F 3 0 R $fonts >> $autres '
              '/XObject << '
              '${[for (var i = 0; i < n; i++) '/N$i ${ids[i]} 0 R'].join(' ')}'
              ' >> >>';
          pdf.page('/N0 Do\n', '$res 0 R');
          final code = await lit(pdf.octets());
          for (var i = 1; i < n; i++) {
            expect(code, contains('MOT$i'));
          }
        });
      }
    }
  });

  // Sonde sur #845 (2e passage) : lu en 0,86 s sur `main`, refusé après 30 s
  // par la reprise 1, qui cherchait chaque clé dans chaque glyphe.
  test('coût : 60 polices Type3 de 1 000 glyphes, 500 clés, 20 pages',
      () async {
    final pdf = _Pdf();
    final glyphes = [
      for (var g = 0; g < 1000; g++)
        pdf.ajoute(
            '',
            '1000 0 d0 $_trait '
                '${[for (var k = 0; k < 30; k++) '/M${g * 30 + k}'].join()}')
    ];
    final procs =
        [for (var g = 0; g < 1000; g++) '/g$g ${glyphes[g]} 0 R'].join(' ');
    final res = pdf.ajoute('<< /ExtGState << '
        '${[for (var k = 0; k < 500; k++) '/K$k << >>'].join(' ')} >> >>');
    final t = [
      for (var i = 0; i < 60; i++)
        pdf.ajoute('<< /Type /Font /Subtype /Type3 /FontBBox [0 0 1 1] '
            '/FontMatrix [0.001 0 0 0.001 0 0] /CharProcs << $procs >> '
            '/Encoding << /Differences [97 /g0] >> /FirstChar 97 '
            '/LastChar 97 /Widths [1000] /Resources $res 0 R >>')
    ];
    for (var p = 0; p < 20; p++) {
      pdf.page(
          [for (var i = 0; i < 60; i++) 'BT /T$i 1 Tf (a) Tj ET\n'].join(),
          '<< /Font << /F 3 0 R '
          '${[for (var i = 0; i < 60; i++) '/T$i ${t[i]} 0 R'].join(' ')}'
          ' >> >>');
    }
    final (code, duree) = await ingestionSousDelai(pdf.octets(),
        delai: const Duration(seconds: 30));
    expect(code, startsWith('texte:$_tete'));
    expect(duree, lessThan(const Duration(seconds: 5)));
  });

  // Refusé d'emblée par la marche ordinaire : la lecture stricte ne doit pas
  // en faire un document qui occupe la lecture (20 s sans borne, 6 Mo).
  test('coût : 400 polices citées par 400 formulaires, refus rapide', () async {
    final pdf = _Pdf();
    final t = [for (var i = 0; i < 400; i++) pdf.type3(_trait)];
    final fonts = [for (var i = 0; i < 400; i++) '/T$i ${t[i]} 0 R'].join(' ');
    final dessin =
        [for (var i = 0; i < 400; i++) 'BT /T$i 1 Tf (a) Tj ET\n'].join();
    final f = [
      for (var i = 0; i < 400; i++)
        pdf.formulaire(dessin, '<< /Font << $fonts >> >>')
    ];
    pdf.pagePlate([for (var i = 0; i < 400; i++) '/X$i Do\n'].join(),
        xobjets: [for (var i = 0; i < 400; i++) '/X$i ${f[i]} 0 R'].join(' '));
    final (code, duree) = await ingestionSousDelai(pdf.octets(),
        delai: const Duration(seconds: 30));
    expect(code, _trop);
    expect(duree, lessThan(const Duration(seconds: 5)));
  });

  test('invariant : 200 PDF aléatoires à page plate, lus en entier ou refusés',
      () async {
    final alea = Random(484);
    var lus = 0, refuses = 0;
    for (var essai = 0; essai < 200; essai++) {
      final pdf = _Pdf();
      final n = 2 + alea.nextInt(12);
      final communes = alea.nextBool();
      final partT3 = alea.nextInt(3) == 0 ? 0.0 : alea.nextDouble() * 0.5;
      final res = pdf.ajoute('');
      // Contenu i : formulaire ou Type3 de texte ; ne cite que des suivants.
      final estT3 = [for (var i = 0; i < n; i++) alea.nextDouble() < partT3];
      final cite = [
        for (var i = 0; i < n; i++)
          [
            for (var j = i + 1; j < n; j++)
              if (j == i + 1 || alea.nextInt(5) == 0) j
          ]
      ];
      String dessine(int j) =>
          estT3[j] ? 'BT /C$j 9 Tf (a) Tj ET\n' : '/C$j Do\n';
      final ids = List.filled(n, 0);
      String ressources() {
        final rangs = [for (var i = 0; i < n; i++) i]..shuffle(alea);
        String refs(bool t3) => [
              for (final i in rangs)
                if (estT3[i] == t3 && ids[i] > 0) '/C$i ${ids[i]} 0 R'
            ].join(' ');
        return '<< /Font << /F 3 0 R ${refs(true)} >> '
            '/XObject << ${refs(false)} >> >>';
      }

      for (var i = n - 1; i >= 0; i--) {
        final contenu = '${_mot('MOT${i}FIN')}${cite[i].map(dessine).join()}';
        final propres = alea.nextInt(3) > 0;
        final r = communes ? '$res 0 R' : ressources();
        ids[i] = estT3[i]
            ? pdf.type3(contenu, ressources: propres ? r : null)
            : pdf.formulaire(contenu, r);
      }
      pdf.objets[res - 1] = ressources();
      final tous = ressources();
      final i = tous.indexOf('/XObject');
      pdf.pagePlate(
          '${alea.nextBool() ? [
              for (var k = n - 1; k >= 0; k--) '/C$k /Perceptual ri\n'
            ].join() : ''}${dessine(0)}',
          fonts: tous
              .substring(0, i)
              .replaceAll(RegExp('<< |>> |/Font '), '')
              .replaceFirst('/F 3 0 R', ''),
          xobjets: tous.substring(i).replaceAll(RegExp('/XObject|<<|>>'), ''));
      final atteints = <int>{};
      final hauteur = List.filled(n, 0);
      void suit(int k) {
        if (atteints.add(k)) cite[k].forEach(suit);
      }

      suit(0);
      for (var k = n - 1; k >= 0; k--) {
        hauteur[k] = 1 + cite[k].map((j) => hauteur[j]).fold(0, max);
      }
      final code = await lit(pdf.octets());
      if (code.startsWith('texte:')) {
        lus++;
        for (final k in atteints) {
          expect(code, contains('MOT${k}FIN'), reason: 'essai $essai');
        }
      } else {
        refuses++;
        expect(code, _trop, reason: 'essai $essai');
        // Rien que des formulaires, huit niveaux au plus : à lire.
        expect(hauteur[0] > 8 || estT3.contains(true), isTrue,
            reason: 'essai $essai');
      }
    }
    expect(lus, greaterThan(20));
    expect(refuses, greaterThan(20));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
