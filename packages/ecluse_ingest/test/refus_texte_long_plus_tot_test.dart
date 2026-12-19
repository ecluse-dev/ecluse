import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/docx_xml.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/odt_xml.dart';
import 'package:ecluse_ingest/src/zip_guard.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-763 (cause B de la mesure P2-759) : un `.docx` ou un `.odt` de 49 Mio de
/// texte dense n'était refusé qu'après cinq lectures complètes du XML, en
/// 2,5 s, dans l'isolat unique de la démo.
///
/// Le défaut est montré sans horloge, par le motif : chaque document porte un
/// second défaut que seule une lecture de trop pouvait voir. S'il ressort, la
/// lecture a eu lieu.
const _ns = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _odtNs = 'urn:oasis:names:tc:opendocument:xmlns:text:1.0';

List<int> _docx(String corps) => buildZip([
      ZipTestEntry('word/document.xml',
          '<w:document xmlns:w="$_ns"><w:body>$corps</w:body></w:document>',
          compression: ZipCompression.deflated),
    ]);

List<int> _odt(String corps) => buildZip([
      const ZipTestEntry('mimetype', 'application/vnd.oasis.opendocument.text'),
      ZipTestEntry(
          'content.xml',
          '<office:document-content xmlns:text="$_odtNs">$corps'
              '</office:document-content>',
          compression: ZipCompression.deflated),
    ]);

String _par(String t) => '<w:p><w:r><w:t>$t</w:t></w:r></w:p>';
String _parOdt(String t) => '<text:p>$t</text:p>';

IngestRefused _refus(List<int> octets, String nom) =>
    ingestFile(octets, filename: nom, formats: tousLesFormats) as IngestRefused;

const _tropLongDocx = 'Fichier .docx refusé : le texte extrait dépasse la '
    'longueur maximale autorisée (document trop dense).';
const _tropLongOdt = 'Fichier .odt refusé : le texte extrait dépasse la '
    'longueur maximale autorisée (document trop dense).';

/// Défauts que l'extracteur ne voit pas : chacun est trouvé par un autre
/// parcours complet du XML.
const _autresDefauts = {
  'section CDATA': '<![CDATA[x]]>',
  'entité déclarée': '<!ENTITY e "x">',
  'préfixe inattendu': '<a:p xmlns:a="$_ns"/><a:p xmlns:a="$_odtNs"/>',
};

void main() {
  final long = 'a' * maxSafeExtractedChars;

  group('texte trop long : refusé avant les autres parcours du XML', () {
    _autresDefauts.forEach((nom, defaut) {
      test('docx, $nom', () {
        final r = _refus(_docx('${_par(long)}$defaut'), 'a.docx');
        expect(r.reason, _tropLongDocx);
        expect(r.code, refusArchiveTropDense);
      });

      test('odt, $nom', () {
        final r = _refus(_odt('${_parOdt(long)}$defaut'), 'a.odt');
        expect(r.reason, _tropLongOdt);
        expect(r.code, refusArchiveTropDense);
      });
    });

    test('docx, balise jamais fermée', () {
      final r = _refus(_docx('${_par(long)}<w:p>'), 'a.docx');
      expect(r.reason, _tropLongDocx);
    });
  });

  group('texte court : le motif des autres défauts ne change pas', () {
    // L'entité illisible fait échouer l'extraction, désormais faite en premier :
    // elle ne doit pas cacher le motif plus précis.
    const illisible = '&#99999999999999999999;';
    for (final t in ['Bonjour', illisible]) {
      test('texte « $t »', () {
        expect(_refus(_docx('${_par(t)}<![CDATA[x]]>'), 'a.docx').reason,
            contains('section CDATA'));
        expect(_refus(_docx('${_par(t)}<!ENTITY e "x">'), 'a.docx').reason,
            contains('entité XML déclarée'));
        expect(
            _refus(_docx('${_par(t)}<a:p xmlns:a="$_ns"/>'), 'a.docx').reason,
            contains('espace de noms XML'));
        expect(_refus(_odt('${_parOdt(t)}<![CDATA[x]]>'), 'a.odt').reason,
            contains('section CDATA'));
        expect(_refus(_odt('${_parOdt(t)}<!ENTITY e "x">'), 'a.odt').reason,
            contains('entité XML déclarée'));
        expect(
            _refus(_odt('${_parOdt(t)}<a:p xmlns:a="$_odtNs"/>'), 'a.odt')
                .reason,
            contains('espace de noms XML'));
      });
    }

    test('entité illisible seule : malformé', () {
      for (final r in [
        _refus(_docx(_par(illisible)), 'a.docx'),
        _refus(_odt(_parOdt(illisible)), 'a.odt'),
      ]) {
        expect(r.reason, contains('malformé'));
        expect(r.code, refusXmlMalforme);
      }
    });
  });

  group('un seul long texte : arrêt au plafond, sans décoder la suite', () {
    // Même texte, pas le suivant : la référence illisible est après le
    // plafond, donc jamais décodée.
    final texte = '${'a' * 20}&#99999999999999999999;';
    test('docx', () {
      expect(() => extractDocxPlainText(_par(texte), maxChars: 10),
          throwsA(isA<ExtractedTextTooLong>()));
    });

    test('odt', () {
      expect(() => extractOdtPlainText(_parOdt(texte), maxChars: 10),
          throwsA(isA<ExtractedTextTooLong>()));
    });

    // Le XML d'un caractère échappé est plus long que le caractère : c'est le
    // texte rendu qui compte, pas sa source.
    test('entités : la longueur comptée est celle du texte rendu', () {
      final source = '&amp;&#x1F600;&b' * 2; // 10 unités UTF-16 rendues
      const rendu = '&\u{1F600}&b&\u{1F600}&b\n';
      expect(extractDocxPlainText(_par(source), maxChars: 11), rendu);
      expect(extractOdtPlainText(_parOdt(source), maxChars: 11), rendu);
      for (final max in [1, 5, 9, 10]) {
        expect(() => extractDocxPlainText(_par(source), maxChars: max),
            throwsA(isA<ExtractedTextTooLong>()));
        expect(() => extractOdtPlainText(_parOdt(source), maxChars: max),
            throwsA(isA<ExtractedTextTooLong>()));
      }
    });
  });

  test('balisesXml rend les mêmes balises que le motif `<[^<>]*>`', () {
    final motif = RegExp('<[^<>]*>');
    const morceaux = ['<', '>', 'a', ' ', '/', '<w:t>', '</w:t>', '<<', '&lt;'];
    var graine = 763;
    for (var essai = 0; essai < 2000; essai++) {
      final b = StringBuffer();
      for (var i = 0; i < 12; i++) {
        graine = (graine * 1103515245 + 12345) & 0x7fffffff;
        b.write(morceaux[(graine >> 8) % morceaux.length]);
      }
      final xml = b.toString();
      expect([
        for (final m in balisesXml(xml)) (m.start, m[0])
      ], [
        for (final m in motif.allMatches(xml)) (m.start, m[0])
      ], reason: xml);
    }
  });
}
