import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'zip_test_utils.dart';

// P2-875 : le texte que l'utilisateur ne voit plus à l'écran (suppression
// suivie, commentaire) ne part pas avec le texte lu. Données synthétiques.

IngestedText _odt(String contentXml, {String? stylesXml}) {
  final result = ingestFile(
    buildStoredZip({
      'mimetype': 'application/vnd.oasis.opendocument.text',
      'content.xml': contentXml,
      if (stylesXml != null) 'styles.xml': stylesXml,
    }),
    filename: 'essai.odt',
    formats: formatsBureautiques,
  );
  return result as IngestedText;
}

IngestedText _docx(String corps) {
  final result = ingestFile(
    buildStoredZip({
      'word/document.xml': '<w:document><w:body>$corps</w:body></w:document>',
    }),
    filename: 'essai.docx',
    formats: formatsBureautiques,
  );
  return result as IngestedText;
}

const _infos = '<office:change-info><dc:creator>Hervé Moreau</dc:creator>'
    '<dc:date>2026-12-22T07:32:22</dc:date></office:change-info>';

const _suppression = '<text:tracked-changes>'
    '<text:changed-region text:id="ct1"><text:deletion>$_infos'
    '<text:p>Phrase supprimée fictive sur Mme Claire Vasseur.</text:p>'
    '</text:deletion></text:changed-region></text:tracked-changes>';

const _commentaire = '<office:annotation office:name="c1">'
    '<dc:creator>Hervé Moreau</dc:creator>'
    '<dc:date>2026-12-22T07:32:22</dc:date>'
    '<text:p>À confirmer avec la famille.</text:p></office:annotation>';

void main() {
  group('.odt : suppression suivie', () {
    test('le paragraphe supprimé n’est pas lu, et c’est signalé', () {
      final r = _odt('$_suppression<text:p><text:change text:change-id="ct1"/>'
          'Corps conservé.</text:p>');
      expect(r.text, 'Corps conservé.\n');
      expect(r.warnings, ['ignored_parts']);
    });

    test('le texte inséré et non encore accepté reste lu', () {
      final r = _odt('<text:tracked-changes><text:changed-region>'
          '<text:insertion>$_infos</text:insertion>'
          '</text:changed-region></text:tracked-changes>'
          '<text:p>Avant <text:change-start text:change-id="ct2"/>ajouté'
          '<text:change-end text:change-id="ct2"/> après.</text:p>');
      expect(r.text, 'Avant ajouté après.\n');
      expect(r.warnings, ['ignored_parts']);
    });

    test('tout supprimé : texte vide, signalé vide et non lu', () {
      final r = _odt(_suppression);
      expect(r.text, isEmpty);
      expect(r.warnings, ['empty', 'ignored_parts']);
    });

    test('bloc de suivi sans contenu : aucun avertissement', () {
      final r = _odt('<text:tracked-changes text:track-changes="false"/>'
          '<text:p>Corps conservé.</text:p>');
      expect(r.text, 'Corps conservé.\n');
      expect(r.warnings, isEmpty);
    });
  });

  group('.odt : commentaire', () {
    test('dans un paragraphe : absent du texte, signalé', () {
      final r = _odt('<text:p>Corps ${_commentaire}conservé.'
          '<office:annotation-end office:name="c1"/></text:p>');
      expect(r.text, 'Corps conservé.\n');
      expect(r.warnings, ['ignored_parts']);
    });

    test('dans une cellule de tableau, avec liste et tabulation', () {
      final r = _odt('<table:table><table:table-row><table:table-cell>'
          '<text:p>A<office:annotation><dc:creator>Hervé Moreau</dc:creator>'
          '<text:list><text:list-item><text:p>note<text:tab/>fictive</text:p>'
          '</text:list-item></text:list></office:annotation></text:p>'
          '</table:table-cell><table:table-cell><text:p>B</text:p>'
          '</table:table-cell></table:table-row></table:table>');
      expect(r.text, 'A\tB\n');
      expect(r.warnings, ['ignored_parts']);
    });

    test('dans un paragraphe supprimé : rien n’est lu', () {
      final r = _odt('<text:tracked-changes><text:changed-region>'
          '<text:deletion>$_infos<text:p>Ôté$_commentaire suite ôtée.</text:p>'
          '</text:deletion></text:changed-region></text:tracked-changes>'
          '<text:p>Corps conservé.</text:p>');
      expect(r.text, 'Corps conservé.\n');
      expect(r.warnings, ['ignored_parts']);
    });

    test('en-tête fait d’un seul commentaire : toujours signalé', () {
      final r = _odt('<text:p>Corps conservé.</text:p>',
          stylesXml: '<style:header><text:p>$_commentaire</text:p>'
              '</style:header>');
      expect(r.text, 'Corps conservé.\n');
      expect(r.warnings, ['ignored_parts']);
    });
  });

  test('.odt sans suivi ni commentaire : texte inchangé, aucun avertissement',
      () {
    final r = _odt('<text:h>Titre</text:h><text:p>Un<text:tab/>deux'
        '<text:line-break/>trois <text:span>quatre</text:span>.</text:p>');
    expect(r.text, 'Titre\nUn\tdeux\ntrois quatre.\n');
    expect(r.warnings, isEmpty);
  });

  group('.docx : texte supprimé ou déplacé', () {
    test('w:del n’est pas lu', () {
      final r =
          _docx('<w:p><w:del w:id="1"><w:r><w:delText>supprimé</w:delText>'
              '</w:r></w:del><w:r><w:t>Corps conservé.</w:t></w:r></w:p>');
      expect(r.text, 'Corps conservé.\n');
    });

    test('w:t ou tabulation égarés dans un w:del ne sont pas lus', () {
      final r = _docx('<w:p><w:del w:id="1"><w:r><w:tab/><w:t>supprimé</w:t>'
          '</w:r></w:del><w:r><w:t>Corps conservé.</w:t></w:r></w:p>');
      expect(r.text, 'Corps conservé.\n');
    });

    test('w:moveFrom n’est pas lu, w:moveTo l’est', () {
      final r = _docx('<w:p><w:moveFromRangeStart w:id="1"/>'
          '<w:moveFrom w:id="2"><w:r><w:t>Phrase déplacée. </w:t></w:r>'
          '</w:moveFrom><w:moveFromRangeEnd w:id="1"/>'
          '<w:r><w:t>Corps. </w:t></w:r>'
          '<w:moveTo w:id="3"><w:r><w:t>Phrase déplacée.</w:t></w:r>'
          '</w:moveTo></w:p>');
      expect(r.text, 'Corps. Phrase déplacée.\n');
    });

    test('marque de paragraphe supprimée (balise vide) : le texte reste', () {
      final r = _docx('<w:p><w:pPr><w:rPr><w:del w:id="1"/>'
          '<w:moveFrom w:id="2"/></w:rPr></w:pPr>'
          '<w:r><w:t>Corps conservé.</w:t></w:r></w:p>');
      expect(r.text, 'Corps conservé.\n');
    });
  });

  group('bloc sauté jamais refermé : refus, jamais un texte tronqué', () {
    test('.odt : ouverture citée dans un commentaire XML', () {
      final result = ingestFile(
        buildStoredZip({
          'mimetype': 'application/vnd.oasis.opendocument.text',
          'content.xml': '<text:p>A<!-- <office:annotation> --></text:p>'
              '<text:p>Suite.</text:p>',
        }),
        filename: 'essai.odt',
        formats: formatsBureautiques,
      );
      expect(result, isA<IngestRefused>());
    });

    test('.docx : ouverture citée dans un commentaire XML', () {
      final result = ingestFile(
        buildStoredZip({
          'word/document.xml': '<w:document><!-- <w:del> --><w:p><w:r>'
              '<w:t>Suite.</w:t></w:r></w:p></w:document>',
        }),
        filename: 'essai.docx',
        formats: formatsBureautiques,
      );
      expect(result, isA<IngestRefused>());
    });
  });
}
