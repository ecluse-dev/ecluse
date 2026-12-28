/// P2-1533 : trois fuites des plannings en PDF. Une date de naissance sous des
/// colonnes douteuses, un tableau refermé au changement de page quand seul le
/// matricule change d'une rangée à l'autre, et une cellule de nom repliée qui
/// refermait le tableau. Données inventées.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:ecluse_ingest/src/pdf/pdf_text_source.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

final class _Source implements PdfTextSource {
  _Source(this.doc);
  final PdfOpenDocument doc;
  @override
  PdfOpenDocument open(Uint8List bytes) => doc;
}

final class _Doc implements PdfOpenDocument {
  _Doc(this.pages);
  final List<PdfPageInfo> pages;
  @override
  bool get isEncrypted => false;
  @override
  int get pageCount => pages.length;
  @override
  PdfPageInfo page(int index) => pages[index];
  @override
  PdfExtras extras(bool Function() expired) => const PdfExtras();
}

PdfPageInfo _page(String texte, {bool douteuse = false}) => PdfPageInfo(
      text: texte,
      hasContent: true,
      hasImage: false,
      hasInvisibleText: false,
      hasTextOperators: true,
      hasDoubtfulColumns: douteuse,
    );

/// Structure minimale acceptée par le contrôle préalable.
final Uint8List _pdf =
    Uint8List.fromList(utf8.encode('%PDF-1.4\nxref\n0 1\n0000000000 65535 f \n'
        'trailer\n<< /Size 1 >>\nstartxref\n9\n%%EOF\n'));

IngestResult _lire(List<PdfPageInfo> pages) => ingestPdf(
      _pdf,
      source: _Source(_Doc(pages)),
    );

String _texte(List<PdfPageInfo> pages) => (_lire(pages) as IngestedText).text;

const _fondu = 'Planning du service\n'
    'Agent Matricule\tDate de naissance\tLundi\tMardi\n'
    'Tassvaux Karim A19262\t11/08/1961\tRTT\tMatin\n'
    'Gauvoni Nadia A74435\t11/04/1975\tSoir\tRTT';

void main() {
  group('dates de naissance sous des colonnes douteuses', () {
    test('le document est refusé avec son motif', () {
      final r = _lire([_page(_fondu, douteuse: true)]) as IngestRefused;
      expect(r.code, pdfRefusalUnreadableText);
      expect(r.reason, contains('naissance'));
      // Rien du document n'est cité.
      expect(r.reason, isNot(contains('Tassvaux')));
      expect(r.reason, isNot(contains('1961')));
    });

    test('« Date de » et « naissance » sur deux lignes aussi', () {
      expect(
        _lire([
          _page(
            'Agent Matricule Date de\nnaissance\n'
            'TASSVAUX\nKarim\nA19262\t11/08/1961\tMatin\n'
            'GAUVONI\nNadia\nA74435\t11/04/1975\tSoir',
            douteuse: true,
          ),
        ]),
        isA<IngestRefused>(),
      );
    });

    test('sans colonnes douteuses, le document est lu', () {
      expect(_lire([_page(_fondu)]), isA<IngestedText>());
    });

    test('douteux mais sans « naissance » : lu', () {
      expect(
        _lire([
          _page(
            'Agent\tDate d\'entrée\nTassvaux\t11/08/2001\nGauvoni\t11/04/2005',
            douteuse: true,
          ),
        ]),
        isA<IngestedText>(),
      );
    });

    test('douteux, « naissance » dans une lettre sans rangées datées : lu', () {
      expect(
        _lire([
          _page(
            'Dole, le 12/03/2026\nVotre date de naissance : 11/08/1961\n'
            'Objet\tvotre dossier',
            douteuse: true,
          ),
        ]),
        isA<IngestedText>(),
      );
    });
  });

  group('un tableau qui continue à la page suivante', () {
    test('le matricule suffit à le prouver, et il reste masqué', () async {
      final texte = _texte([
        _page('Agent\tMatricule\tLundi\n'
            'Tassvaux Karim\tA19262\tMatin\nGauvoni Nadia\tA74435\tSoir'),
        _page('Quorvaux Marc\tA33462\tRTT\nPellomard Sophie\tA61405\tNuit'),
      ]);
      expect(texte.contains('\n\n'), isFalse);
      final masque = (await Ecluse.redact(texte)).maskedText;
      expect(masque, isNot(contains('33462')));
      expect(masque, isNot(contains('A61405')));
    });

    test('deux tableaux sans valeur de donnée restent séparés', () {
      expect(
        _texte([
          _page('Poste\tLundi\nAccueil\tMatin'),
          _page('Salle\tMardi\nBleue\tSoir'),
        ]),
        contains('\n\n'),
      );
    });
  });

  group('une cellule de nom repliée sur deux lignes', () {
    const replie = 'Agent\tMatricule\tLundi\n'
        'Tassvaux Karim\tA19262\tMatin\n'
        'GAUVONI \nNadia \n\tA74435\tSoir\n'
        'Quorvaux Marc\tA33462\tRTT';

    test('est recollée, et la suite du tableau reste lue', () async {
      final texte = _texte([_page(replie)]);
      expect(texte, contains('GAUVONI Nadia\tA74435\tSoir'));
      final masque = (await Ecluse.redact(texte)).maskedText;
      expect(masque, isNot(contains('GAUVONI')));
      expect(masque, isNot(contains('A74435')));
      expect(masque, isNot(contains('A33462')));
    });

    test('pas quand le nombre de colonnes ne le prouve pas', () {
      const autre = 'Agent\tMatricule\tLundi\nRemarque\n\tvoir le cadre';
      expect(_texte([_page(autre)]), autre);
    });

    test('pas hors d\'un tableau', () {
      const autre = 'Compte rendu\nSuite\n\tA74435\tSoir';
      expect(_texte([_page(autre)]), autre);
    });
  });
}
