import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

import '../tool/sonde_p2_499.dart' as sonde;
import 'support/pdf_construction.dart';

/// P2-502 (décision 97) : nombre d'exécutions de formulaires par page.
///
/// Sonde P2-499, § 2 : k formulaires imbriqués, chacun dessinant m fois le
/// suivant, font m^k exécutions pour un fichier de 2 Ko. La profondeur
/// (≤ 8) et les octets décodés restent sous les plafonds, parce que chaque
/// formulaire n'est mesuré qu'une fois par page. Sur `main` : F^6×10 lu en
/// 3,3 s, F^5×17 en 4,8 s, F^7×8 en 7,1 s ; F^7×10 et au-delà tués à 15 s,
/// F^7×10 refusé `plafond_duree` après 46 s et 4,5 Go.
///
/// Les verdicts sont vérifiés sans horloge ; le compteur
/// [PdfMeasureWork.formExecutions] donne le nombre d'exécutions compté.
///
/// Témoins : ceux de `tool/sonde_p2_499.dart` (synthétiques, graine 499),
/// rejoués tels quels, et un losange construit ici. Textes inventés.

const _motif = 'plafond_executions_formulaires';

/// Ingestion de [pdf] dans ce processus, travail de la mesure compté.
(String, PdfMeasureWork) _lire(Uint8List pdf) {
  final work = PdfMeasureWork();
  final r = ingestPdf(pdf, source: PdfGraphicsTextSource(work: work));
  return (
    switch (r) {
      IngestRefused(:final code) => code ?? 'refus sans motif',
      IngestedText(:final text) => 'texte:$text',
    },
    work,
  );
}

/// Losange : [couches] couches de deux formulaires ; chacun dessine [m] fois
/// chacun des deux de la couche suivante, la dernière affiche du texte. Un
/// formulaire est atteint par deux chemins : la marche, qui ne le parcourt
/// qu'une fois, doit pourtant compter ses exécutions pour les deux.
Uint8List _losange(int couches, int m) {
  final objets = <String>['<< >>'];
  final flux = <List<int>?>[null];
  int ajoute(String dict, [List<int>? octets]) {
    objets.add(dict);
    flux.add(octets);
    return objets.length;
  }

  final f1 = ajoute('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  int formulaire(String contenu, String ressources) {
    final o = latin1.encode(contenu);
    return ajoute(
        '<< /Type /XObject /Subtype /Form /BBox [0 0 10 10] '
        '/Resources << $ressources >> /Length ${o.length} >>',
        o);
  }

  const texte = 'BT /F1 1 Tf (x) Tj ET';
  var a = formulaire(texte, '/Font << /F1 $f1 0 R >>');
  var b = formulaire(texte, '/Font << /F1 $f1 0 R >>');
  final dessins = List.filled(m, '/A Do /B Do').join(' ');
  for (var i = 1; i < couches; i++) {
    final ressources = '/XObject << /A $a 0 R /B $b 0 R >>';
    a = formulaire(dessins, ressources);
    b = formulaire(dessins, ressources);
  }
  final contenu = latin1.encode(
      'BT /F1 12 Tf 72 720 Td (Patient ZORGLUB Norbert) Tj ET\n$dessins');
  final c = ajoute('<< /Length ${contenu.length} >>', contenu);
  final parent = objets.length + 2;
  final page = ajoute('<< /Type /Page /Parent $parent 0 R '
      '/MediaBox [0 0 612 792] /Resources << /Font << /F1 $f1 0 R >> '
      '/XObject << /A $a 0 R /B $b 0 R >> >> /Contents $c 0 R >>');
  ajoute('<< /Type /Pages /Kids [$page 0 R] /Count 1 >>');
  objets[0] = '<< /Type /Catalog /Pages $parent 0 R >>';
  return pdfObjets(objets, flux);
}

void main() {
  group('éventails de plus de 2 s sur main : refusés avec motif', () {
    for (final (nom, k, m) in const [
      ('eventail_formulaires_6x10', 6, 10),
      ('hasard_0_formulaires_5x17', 5, 17),
      ('eventail_formulaires_7x8', 7, 8),
      ('eventail_formulaires_7x10', 7, 10),
      ('eventail_formulaires_7x15', 7, 15),
      ('eventail_formulaires_8x8', 8, 8),
      ('hasard_2_formulaires_8x7', 8, 7),
      ('hasard_5_formulaires_7x19', 7, 19),
    ]) {
      test(nom, () {
        final (code, _) = _lire(sonde.eventailFormulaires(k, m));
        expect(code, _motif);
      });
    }

    test('losange de 6 couches, 5 dessins de chaque : 1 111 110 exécutions',
        () {
      final (code, _) = _lire(_losange(6, 5));
      expect(code, _motif);
    });
  });

  group('éventails lus en moins de 1 s sur main : toujours lus', () {
    for (final (nom, k, m, executions) in const [
      ('eventail_formulaires_5x10', 5, 10, 111110),
      ('hasard_1_formulaires_4x5', 4, 5, 780),
      ('hasard_4_formulaires_6x4', 6, 4, 5460),
      ('hasard_6_formulaires_4x17', 4, 17, 88740),
      ('hasard_7_formulaires_3x18', 3, 18, 6174),
    ]) {
      test(nom, () {
        final (code, w) = _lire(sonde.eventailFormulaires(k, m));
        expect(code, startsWith('texte:'));
        expect(w.formExecutions, executions);
      });
    }

    test(
        'hasard_3_formulaires_4x20 : refusé par les lexèmes exécutés '
        '(P2-564)', () {
      // Sous le budget d'exécutions (168 420), mais environ 1,6 million de
      // lexèmes exécutés (160 000 formulaires de 6 lexèmes, 8 420 de 80),
      // au-delà du budget de la page compté ré-exécutions comprises (spec
      // P2-562). Lu en 0,4 à 0,6 s sur `main` : refus d'une structure
      // extrême, motivé et listé dans la PR (décision 100).
      final (code, w) = _lire(sonde.eventailFormulaires(4, 20));
      expect(code, 'plafond_operateurs');
      expect(w.formExecutions, 168420);
    });

    test('témoin de la sonde', () {
      final (code, w) = _lire(sonde.cas()['temoin']!());
      expect(code, startsWith('texte:'));
      expect(w.formExecutions, 0);
    });

    test('losange de 4 couches, 3 dessins de chaque : compté par chemin', () {
      final (code, w) = _lire(_losange(4, 3));
      expect(code, startsWith('texte:Patient ZORGLUB Norbert'));
      // 6 + 36 + 216 + 1 296 exécutions, chaque couche atteinte par les
      // deux formulaires de la précédente.
      expect(w.formExecutions, 6 + 36 + 216 + 1296);
    });
  });

  test('budget réglable, motif stable', () {
    final pdf = sonde.eventailFormulaires(3, 10);
    final work = PdfMeasureWork();
    final r = ingestPdf(pdf,
        source:
            PdfGraphicsTextSource(work: work, maxFormExecutionsPerPage: 1000));
    expect(r, isA<IngestRefused>());
    expect((r as IngestRefused).code, pdfRefusalTooManyFormRuns);
    expect(pdfRefusalTooManyFormRuns, _motif);
    // Message fixe : aucun nombre lu dans le fichier.
    expect(r.reason, isNot(contains(RegExp(r'\d'))));
  });
}
