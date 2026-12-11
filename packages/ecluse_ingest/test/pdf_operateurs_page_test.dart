import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:pdf_cos/pdf_cos.dart';
import 'package:test/test.dart';

import '../tool/sonde_p2_499.dart' as sonde;
import 'support/pdf_construction.dart';

/// P2-503 (décision 97) : nombre de lexèmes (opérateurs et opérandes) des
/// contenus d'une page borné.
///
/// Sonde P2-499, § 3 : le plafond de 32 Mio décodés par page borne les
/// octets, pas le travail de l'interpréteur. Sur `main`, un contenu de 30 Ko
/// compressés (15 000 000 × `q`) montait à 4 Go ; 4 300 000 × `(A) Tj` était
/// lu en 11 s et 2,2 Go ; 1 900 000 × `[(A) -1 (B)] TJ` en 16 s.
///
/// Les verdicts sont vérifiés sans horloge. Témoins : ceux de
/// `tool/sonde_p2_499.dart` (synthétiques), rejoués tels quels, et des
/// contenus construits ici. Textes inventés.

const _motif = 'plafond_operateurs';

/// Image en ligne DCT de la sonde (2e passage de #910) : JPEG minimal
/// (`FF D8 FF D9`) et `EI` collé à sa fin, que `pdf_cos` accepte.
const _dct = 'BI /W 1 /H 1 /BPC 8 /CS /G /F /DCT ID \xFF\xD8\xFF\xD9EI\n';

/// Verdict de [pdf] : motif du refus, ou `texte:` suivi du début du texte
/// (tronqué : un échec n'affiche pas des Mo de texte).
String _lire(Uint8List pdf) => switch (ingestPdf(pdf)) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) =>
        'texte:${text.length > 40 ? text.substring(0, 40) : text}',
    };

/// Page dont le contenu affiche une phrase puis dessine un formulaire dont
/// le contenu répète [motif] [n] fois (compressé).
Uint8List _formulaire(String motif, int n) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  final z = zlib.encode(latin1.encode(motif * n));
  final x = ajoute(
      '<< /Type /XObject /Subtype /Form /BBox [0 0 600 850] '
      '/Filter /FlateDecode /Resources << /Font << /F1 $f1 0 R >> >> '
      '/Length ${z.length} >>',
      z);
  final contenu = latin1
      .encode('BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET\n/X Do');
  final c = ajoute('<< /Length ${contenu.length} >>', contenu);
  final parent = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $parent 0 R '
      '/MediaBox [0 0 612 792] /Resources << /Font << /F1 $f1 0 R >> '
      '/XObject << /X $x 0 R >> >> /Contents $c 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
  return pdfObjets(objets, flux);
}

void main() {
  group('contenus de la sonde P2-499 § 3 : refusés avec motif', () {
    for (final nom in const [
      'gros_traits_30Mo',
      'gros_texte_30Mo',
      'gros_q_30Mo',
      'gros_tj_30Mo',
    ]) {
      test(nom, () => expect(_lire(sonde.cas()[nom]!()), _motif));
    }
  });

  group('au-delà du budget, plus petit que la sonde : refusés', () {
    test('600 000 × (A) Tj dans la page (1,2 million de lexèmes)', () {
      expect(_lire(sonde.grosContenu('(A) Tj\n', 600000)), _motif);
    });

    test('dans un formulaire dessiné une fois', () {
      expect(_lire(_formulaire('(A) Tj\n', 600000)), _motif);
    });
  });

  group('sous le budget : lus comme sur main', () {
    test('300 000 × (A) Tj dans la page', () {
      expect(_lire(sonde.grosContenu('(A) Tj\n', 300000)),
          startsWith('texte:Patient ZORGLUB Norbert'));
    });

    test('100 000 traits dans un formulaire', () {
      expect(_lire(_formulaire('0 0 m 1 1 l S\n', 100000)),
          startsWith('texte:Patient ZORGLUB Norbert'));
    });

    test(
        'chaînes, commentaires et tableaux : un lexème par chaîne et par crochet',
        () {
      // 150 000 lignes de 6 lexèmes : [ (A (b) \) c) -1 <4142> ] TJ (900 000,
      // sous le budget), plus un commentaire qui contient des mots.
      expect(
          _lire(sonde.grosContenu(
              '[(A (b) \\) c) -1 <4142>] TJ % un commentaire a b c d e\n',
              150000)),
          startsWith('texte:Patient ZORGLUB Norbert'));
    });

    test('témoin de la sonde', () {
      expect(_lire(sonde.cas()['temoin']!()), startsWith('texte:'));
    });
  });

  // Reprise de #910 (sonde du 11 décembre) : contournements du lexique.
  // `ID` hors d'une image en ligne arrêtait le compte jusqu'à un `EI` absent ;
  // `[]`, `<<>>` et `{}` n'étaient pas comptés, alors que la bibliothèque les
  // lit (objets, opérateurs `{` et `}`).
  group('contournements du lexique : refusés avec motif', () {
    test('le témoin gros_q_30Mo précédé de « ID⏎ »', () {
      expect(_lire(sonde.grosContenu('ID\n${'q\n' * 15000000}', 1)), _motif);
    });
    test('« ID⏎ » puis 2 000 000 × q', () {
      expect(_lire(sonde.grosContenu('ID\n${'q\n' * 2000000}', 1)), _motif);
    });
    test('« ID⏎ » puis 1 000 000 × (A) Tj', () {
      expect(
          _lire(sonde.grosContenu('ID\n${'(A) Tj\n' * 1000000}', 1)), _motif);
    });
    test('ID dans un tableau de TJ, puis 2 000 000 × q', () {
      expect(
          _lire(sonde.grosContenu(
              'BT /F1 10 Tf [(A) ID (B)] TJ ET\n${'q\n' * 2000000}', 1)),
          _motif);
    });
    test('BI dans un tableau (opérateur ignoré), puis 2 000 000 × q', () {
      expect(
          _lire(sonde.grosContenu(
              'BT /F1 10 Tf [(A) BI /W ID (B)] TJ ET\n${'q\n' * 2000000}', 1)),
          _motif);
    });
    test('10 000 000 × []', () {
      expect(_lire(sonde.grosContenu('[]\n', 10000000)), _motif);
    });
    test('9 000 000 × [] puis 900 000 × q', () {
      expect(
          _lire(sonde.grosContenu('${'[]\n' * 9000000}${'q\n' * 900000}', 1)),
          _motif);
    });
    test('6 000 000 × <<>>', () {
      expect(_lire(sonde.grosContenu('<<>>\n', 6000000)), _motif);
    });
    test('10 000 000 × {}', () {
      expect(_lire(sonde.grosContenu('{}\n', 10000000)), _motif);
    });
  });

  // Reprise 2 de #910 (sonde du 11 décembre, 2e passage) : fin d'image en
  // ligne. `pdf_cos` 16.2.0 (`_inlineImageEnd`) termine une image `/DCT` au
  // premier `EI` après la fin du JPEG (`FF D9`), même collé à elle, et
  // n'accepte ailleurs qu'un `EI` suivi d'un blanc. Le lexique exigeait un
  // blanc avant `EI` et acceptait un délimiteur après : il sautait la suite
  // du flux, que la bibliothèque exécute.
  group('fin d\'image en ligne : refusés avec motif', () {
    test('le témoin gros_q_30Mo précédé d\'une image DCT (EI collé)', () {
      expect(_lire(sonde.grosContenu('$_dct${'q\n' * 15000000}', 1)), _motif);
    });
    test('image DCT (EI collé) puis 2 000 000 × q et une date', () {
      expect(
          _lire(sonde.grosContenu(
              '$_dct${'q\n' * 2000000}'
              'BT /F1 10 Tf (Nee le 14/03/1965) Tj ET\n',
              1)),
          _motif);
    });
    test('image DCT (EI collé) puis 1 100 000 × q', () {
      expect(_lire(sonde.grosContenu('$_dct${'q\n' * 1100000}', 1)), _motif);
    });
    test('image DCT (EI collé) puis 1 000 000 × (A) Tj', () {
      expect(
          _lire(sonde.grosContenu('$_dct${'(A) Tj\n' * 1000000}', 1)), _motif);
    });
    test('filtre [/DCTDecode] puis 2 000 000 × q', () {
      expect(
          _lire(sonde.grosContenu(
              'BI /W 1 /H 1 /BPC 8 /CS /G /F [/DCTDecode] '
              'ID \xFF\xD8\xFF\xD9EI\n${'q\n' * 2000000}',
              1)),
          _motif);
    });
    test('nom de filtre échappé (/DC#54) puis 2 000 000 × q', () {
      expect(
          _lire(sonde.grosContenu(
              'BI /W 1 /H 1 /BPC 8 /CS /G /Filter /DC#54 '
              'ID \xFF\xD8\xFF\xD9EI\n${'q\n' * 2000000}',
              1)),
          _motif);
    });
    test('faux EI dans les données JPEG, chaîne ouverte, 15 000 000 × q', () {
      expect(
          _lire(sonde.grosContenu(
              'BI /W 1 /H 1 /BPC 8 /CS /G /F /DCT '
              'ID \xFF\xD8 EI (\xFF\xD9\nEI\n${'q\n' * 15000000})',
              1)),
          _motif);
    });
    test('faux EI dans les données JPEG, chaîne ouverte, 2 000 000 × q', () {
      expect(
          _lire(sonde.grosContenu(
              'BI /W 1 /H 1 /BPC 8 /CS /G /F /DCT '
              'ID \xFF\xD8 EI (\xFF\xD9\nEI\n${'q\n' * 2000000})',
              1)),
          _motif);
    });
    test('image sans filtre : « EI( » n\'est pas une fin, 2 000 000 × q', () {
      expect(
          _lire(sonde.grosContenu(
              'BI /W 1 /H 1 /BPC 8 /CS /G ID x EI(\nEI\n${'q\n' * 2000000}',
              1)),
          _motif);
    });
  });

  group('fin d\'image en ligne : PDF sains lus', () {
    test('image DCT terminée par « FF D9⏎EI », puis du texte', () {
      expect(
          _lire(sonde.grosContenu(
              'BI /W 1 /H 1 /BPC 8 /CS /G /F /DCT ID \xFF\xD8 EI \xFF\xD9\nEI\n'
              'BT /F1 10 Tf (Suite) Tj ET\n',
              1)),
          startsWith('texte:Patient ZORGLUB Norbert'));
    });
    test('image DCT (EI collé) puis 300 000 × q', () {
      expect(_lire(sonde.grosContenu('$_dct${'q\n' * 300000}', 1)),
          startsWith('texte:Patient ZORGLUB Norbert'));
    });
  });

  test('motif stable, message fixe', () {
    final r = ingestPdf(sonde.grosContenu('(A) Tj\n', 600000));
    expect(r, isA<IngestRefused>());
    expect((r as IngestRefused).code, pdfRefusalTooManyOperators);
    expect(pdfRefusalTooManyOperators, _motif);
    // Aucun nombre ni contenu lu dans le fichier.
    expect(r.reason, isNot(contains(RegExp(r'\d'))));
  });

  group('lexèmes comptés', () {
    int compte(String s) =>
        contentTokenCount(Uint8List.fromList(latin1.encode(s)), 1 << 30);
    test('opérateurs, nombres, noms', () {
      expect(compte('BT /F1 12 Tf 72 720 Td ET'), 8);
    });
    test('chaîne imbriquée et échappée : un lexème', () {
      expect(compte(r'(a (b) \) c) Tj'), 2);
    });
    test('hexadécimale, tableau, dictionnaire, commentaire', () {
      expect(compte('[<41> -1 (B)] TJ % x y z\n/P <</MCID 0>> BDC'), 12);
    });
    test('image en ligne : données sautées', () {
      expect(compte('BI /W 1 /H 1 ID \x28((( q q q EI Q'), 8);
    });
    test('ID hors image en ligne : un opérateur, la suite comptée', () {
      expect(compte('ID\nq q q'), 4);
      expect(compte('[(A) ID (B)] TJ q q'), 8);
    });
    test('BI dans un tableau ou un dictionnaire : pas d\'image en ligne', () {
      expect(compte('[BI ID (x)] TJ q q'), 8);
      expect(compte('/P <</K BI>> BDC ID q q'), 9);
    });
    test('image en ligne dont le dictionnaire contient ID dans un tableau', () {
      // La bibliothèque ignore `ID` dans le tableau, l'image commence au
      // second ; ses données ne sont pas comptées.
      expect(compte('BI /D [ID] ID q q q EI Q'), 8);
    });
    test('délimiteurs de tableau, de dictionnaire et accolades comptés', () {
      expect(compte('[]'), 2);
      expect(compte('<<>>'), 2);
      expect(compte('{}'), 2);
      expect(compte('] > )'), 3);
    });
    test('image DCT : fin au premier EI après FF D9, même collé', () {
      // BI /F /DCT ID | données | EI, puis q q q.
      expect(compte('BI /F /DCT ID \xFF\xD8\xFF\xD9EI q q q'), 8);
      expect(compte('BI /Filter [/AHx /DCTDecode] ID \xFF\xD9EI q q q'), 11);
      expect(compte('BI /Filter /DC#54 ID \xFF\xD9EI q q q'), 8);
      // Faux EI avant FF D9 : sauté avec les données.
      expect(compte('BI /F /DCT ID \xFF\xD8 EI ( \xFF\xD9\nEI q q q'), 8);
    });
    test('image non DCT : EI précédé d\'un blanc et suivi d\'un blanc', () {
      // `/Filter` l'emporte sur `/F` : pas DCT, fin au premier « ␠EI␠ ».
      expect(compte('BI /F /DCT /Filter /AHx ID \xFF\xD9EI x EI q q q'), 10);
      // « EI( » n'est pas une fin.
      expect(compte('BI /W 1 ID x EI(\nEI\nq q q'), 8);
    });
    test('séparateur ␍⏎ après ID, EI en tête des données', () {
      expect(compte('BI /W 1 ID\r\nEI q q q'), 8);
    });
    test(
        'toute image en ligne : jamais moins de lexèmes que d\'opérations '
        'exécutées par pdf_cos (tirage, graine 503)', () {
      // Différentiel : des images en ligne tirées au hasard (filtres,
      // séparateurs, octets proches de FF D9, EI, blancs, chaînes), suivies
      // de 50 × q. Le compte du lexique doit majorer le nombre d'opérations
      // que le curseur de la bibliothèque lit.
      final r = Random(503);
      // Morceaux composés pour tomber souvent sur les cas limites : fin de
      // JPEG suivie de `EI` collé, `EI` suivi d'un délimiteur, faux `EI`.
      const morceaux = [
        '\xFF\xD9EI',
        '\xFF\xD9EI\n',
        '\xFF\xD9 EI ',
        ' EI ',
        ' EI(',
        'EI\n',
        ' EI',
        '\xFF\xD9',
        'EI',
        '\xFF',
        '\xD9',
        'E',
        'I',
        ' ',
        '\n',
        '\r',
        '(',
        ')',
        '<',
        '[',
        'q',
        'x',
        '%',
        'BI',
        'ID',
        '/',
        '\\',
      ];
      const filtres = [
        '',
        '/F /DCT ',
        '/Filter /DCTDecode ',
        '/F [/DCTDecode] ',
        '/Filter [/AHx /DCT] ',
        '/Filter /DC#54 ',
        '/F /DCT /Filter /AHx ',
        '/Filter /AHx /F /DCT ',
        '/F /AHx ',
        '/F /DCT /F /AHx ',
      ];
      const separateurs = [' ', '\n', '\r\n', '\r', ''];
      for (var k = 0; k < 20000; k++) {
        final b = StringBuffer('BI /W 1 /H 1 ')
          ..write(filtres[r.nextInt(filtres.length)])
          ..write('ID')
          ..write(separateurs[r.nextInt(separateurs.length)]);
        for (var j = r.nextInt(8); j > 0; j--) {
          b.write(morceaux[r.nextInt(morceaux.length)]);
        }
        b.write('q\n' * 50);
        final octets = Uint8List.fromList(latin1.encode(b.toString()));
        var ops = 0;
        final curseur = ContentStreamParser.cursor(octets);
        try {
          while (curseur.nextOperation() != null) {
            ops++;
          }
        } on Exception {
          // La bibliothèque s'arrête : les opérations lues ont été exécutées.
        }
        expect(contentTokenCount(octets, 1 << 30), greaterThanOrEqualTo(ops),
            reason: 'cas $k : ${jsonEncode(b.toString())}');
      }
    });
    test('arrêt au budget', () {
      expect(
          contentTokenCount(Uint8List.fromList(latin1.encode('q ' * 100)), 10),
          10);
    });
  });
}
