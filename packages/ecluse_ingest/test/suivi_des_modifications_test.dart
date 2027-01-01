import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'zip_test_utils.dart';

/// P2-875 (décision 242) : du texte que l'utilisateur ne voit plus à l'écran
/// partait au LLM. La mesure P2-871 (`agent/specs/P2-871.md` § 3.1 et 3.3) l'a
/// montré pour un paragraphe supprimé en suivi des modifications et pour un
/// commentaire d'un `.odt`. Contenus et noms inventés.
const _odf = 'urn:oasis:names:tc:opendocument:xmlns';
const _espaces = 'xmlns:office="$_odf:office:1.0" '
    'xmlns:text="$_odf:text:1.0" xmlns:style="$_odf:style:1.0"';

List<int> _octetsOdt(String corps, {String? styles}) => buildStoredZip({
      'mimetype': 'application/vnd.oasis.opendocument.text',
      'content.xml': '<office:document-content $_espaces><office:body>'
          '<office:text>$corps</office:text></office:body>'
          '</office:document-content>',
      if (styles != null) 'styles.xml': styles,
    });

IngestedText _odt(String corps, {String? styles}) =>
    ingestFile(_octetsOdt(corps, styles: styles),
        filename: 'a.odt', formats: {IngestFormat.odt}) as IngestedText;

IngestedText _docx(String corps) => ingestFile(
    buildStoredZip({
      'word/document.xml': '<w:document xmlns:w="http://schemas.'
          'openxmlformats.org/wordprocessingml/2006/main"><w:body>$corps'
          '</w:body></w:document>',
    }),
    filename: 'a.docx',
    formats: {IngestFormat.docx}) as IngestedText;

const _infos = '<office:change-info><dc:creator>Aline Quibrelot</dc:creator>'
    '<dc:date>2026-12-22T07:32:22</dc:date></office:change-info>';

const _suppression = '<text:tracked-changes>'
    '<text:changed-region text:id="c1"><text:deletion>$_infos'
    '<text:p>Phrase supprimée fictive sur Mme Claire Vasseur.</text:p>'
    '</text:deletion></text:changed-region></text:tracked-changes>';

const _commentaire = '<office:annotation><dc:creator>Hervé Moreau</dc:creator>'
    '<dc:date>2026-12-22T07:32:22</dc:date>'
    '<text:p>À confirmer avec la famille.</text:p></office:annotation>';

void main() {
  group('.odt : ce qui n’est plus à l’écran n’est pas lu, et se signale', () {
    test('paragraphe supprimé en suivi des modifications', () {
      final t = _odt('$_suppression<text:p>Corps conservé.</text:p>');
      expect(t.text, 'Corps conservé.\n');
      expect(t.warnings, ['ignored_parts']);
    });

    test('commentaire au milieu d’un paragraphe', () {
      final t = _odt('<text:p>Avant $_commentaire'
          'après<office:annotation-end/>.</text:p>');
      expect(t.text, 'Avant après.\n');
      expect(t.warnings, ['ignored_parts']);
    });

    test('insertion non encore acceptée : visible, donc lue', () {
      final t = _odt('<text:tracked-changes><text:changed-region text:id="c1">'
          '<text:insertion>$_infos</text:insertion></text:changed-region>'
          '</text:tracked-changes><text:p>Un <text:change-start '
          'text:change-id="c1"/>ajout<text:change-end text:change-id="c1"/>.'
          '</text:p>');
      expect(t.text, 'Un ajout.\n');
    });

    test('commentaire seul dans un en-tête : toujours signalé', () {
      final t = _odt('<text:p>Corps.</text:p>',
          styles: '<office:document-styles $_espaces><style:header>'
              '<text:p>$_commentaire</text:p></style:header>'
              '</office:document-styles>');
      expect(t.warnings, ['ignored_parts']);
    });

    test('sans suivi ni commentaire : même texte, aucun avertissement', () {
      final t = _odt('<text:tracked-changes text:track-changes="false"/>'
          '<text:p>Un <text:span>mot</text:span>.</text:p><text:p/>'
          '<text:p>Fin.</text:p>');
      expect(t.text, 'Un mot.\n\nFin.\n');
      expect(t.warnings, isEmpty);
    });

    test('préfixe inattendu pour « office » : refus, commentaire non lu', () {
      final r = ingestFile(
          buildStoredZip({
            'mimetype': 'application/vnd.oasis.opendocument.text',
            'content.xml': '<o:document-content xmlns:o="$_odf:office:1.0" '
                'xmlns:text="$_odf:text:1.0"><text:p>a<o:annotation>'
                '<text:p>caché</text:p></o:annotation></text:p>'
                '</o:document-content>',
          }),
          filename: 'a.odt',
          formats: {IngestFormat.odt});
      expect(r, isA<IngestRefused>());
    });
  });

  group('.docx : supprimé et déplacé', () {
    test('texte supprimé (w:del), tabulation comprise', () {
      final t = _docx(
          '<w:p><w:del w:id="1"><w:r><w:delText>supprimé</w:delText>'
          '<w:tab/><w:t>aussi</w:t></w:r></w:del><w:r><w:t>Gardé.</w:t></w:r>'
          '</w:p>');
      expect(t.text, 'Gardé.\n');
    });

    test('texte déplacé : lu à l’arrivée seulement', () {
      final t = _docx('<w:p><w:moveFrom w:id="1"><w:r><w:t>Déplacé. </w:t>'
          '</w:r></w:moveFrom><w:r><w:t>Gardé. </w:t></w:r></w:p>'
          '<w:p><w:moveTo w:id="2"><w:r><w:t>Déplacé.</w:t></w:r></w:moveTo>'
          '</w:p>');
      expect(t.text, 'Gardé. \nDéplacé.\n');
    });

    test('marque de paragraphe supprimée (balise vide) : rien de sauté', () {
      final t = _docx('<w:p><w:pPr><w:rPr><w:del w:id="1"/><w:moveFrom '
          'w:id="2"/></w:rPr></w:pPr><w:r><w:t>Gardé.</w:t></w:r></w:p>');
      expect(t.text, 'Gardé.\n');
    });
  });

  // P2-1442 : écarté, donc jamais envoyé ; mais l'utilisateur doit le savoir.
  group('.docx : le texte écarté du suivi des modifications se signale', () {
    const marque = 'w:id="1" w:author="Aline Quibrelot"';

    test('texte supprimé (w:delText)', () {
      final t = _docx('<w:p><w:del $marque><w:r><w:delText>Mme Claire Vasseur'
          '</w:delText></w:r></w:del><w:r><w:t>Gardé.</w:t></w:r></w:p>');
      expect(t.text, 'Gardé.\n');
      expect(t.warnings, ['ignored_parts']);
    });

    test('texte déplacé (w:moveFrom), sans w:delText', () {
      final t = _docx('<w:p><w:moveFrom $marque><w:r><w:t>Déplacé.</w:t></w:r>'
          '</w:moveFrom></w:p><w:p><w:moveTo w:id="2"><w:r><w:t>Déplacé.</w:t>'
          '</w:r></w:moveTo></w:p>');
      expect(t.text, '\nDéplacé.\n');
      expect(t.warnings, ['ignored_parts']);
    });

    test('insertion seule : visible, lue, aucun avertissement', () {
      final t = _docx('<w:p><w:ins $marque><w:r><w:t>Ajout.</w:t></w:r></w:ins>'
          '</w:p>');
      expect(t.text, 'Ajout.\n');
      expect(t.warnings, isEmpty);
    });

    test('suppression sans texte (marque, tabulation, blancs) : aucun', () {
      final t = _docx('<w:p><w:pPr><w:rPr><w:del $marque/></w:rPr></w:pPr>'
          '<w:del $marque><w:r><w:tab/><w:delText xml:space="preserve">  '
          '</w:delText></w:r></w:del><w:r><w:t>Gardé.</w:t></w:r></w:p>');
      expect(t.text, 'Gardé.\n');
      expect(t.warnings, isEmpty);
    });
  });
}
