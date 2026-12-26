import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/odp_extractor.dart';
import 'package:test/test.dart';

import 'zip_test_utils.dart';

/// P2-1187 : chaque ligne des tableaux « porte du texte » et « refus » de
/// `agent/specs/P2-982.md` a son test. Contenus inventés ; les archives sont
/// fabriquées en mémoire, avec les balises que LibreOffice écrit.
const _odf = 'urn:oasis:names:tc:opendocument:xmlns';
const _espaces = 'xmlns:office="$_odf:office:1.0" '
    'xmlns:style="$_odf:style:1.0" xmlns:text="$_odf:text:1.0" '
    'xmlns:table="$_odf:table:1.0" xmlns:draw="$_odf:drawing:1.0" '
    'xmlns:presentation="$_odf:presentation:1.0" '
    'xmlns:svg="$_odf:svg-compatible:1.0" '
    'xmlns:officeooo="http://openoffice.org/2009/office"';

const _mime = 'application/vnd.oasis.opendocument.presentation';

String _p(String texte) => '<text:p>$texte</text:p>';
String _zone(String contenu, [String attributs = '']) =>
    '<draw:frame $attributs><draw:text-box>$contenu</draw:text-box>'
    '</draw:frame>';
String _page(String contenu, [String style = 'dp1']) =>
    '<draw:page draw:style-name="$style">$contenu</draw:page>';
String _notes(String contenu) =>
    '<presentation:notes><draw:page-thumbnail/>${_zone(contenu)}'
    '</presentation:notes>';
const _image = '<draw:frame><draw:image/></draw:frame>';
const _objet = '<draw:frame><draw:object/><draw:image/></draw:frame>';

const _styles = '<office:automatic-styles>'
    '<style:style style:name="dp3" style:family="drawing-page">'
    '<style:drawing-page-properties presentation:visibility="hidden"/>'
    '</style:style></office:automatic-styles>';

Map<String, String> _parties(String pages,
        {String masque = '',
        String avant = '',
        Map<String, String> autres = const {}}) =>
    {
      'mimetype': _mime,
      'content.xml': '<office:document-content $_espaces>$_styles<office:body>'
          '<office:presentation>$avant$pages<presentation:settings/>'
          '</office:presentation></office:body></office:document-content>',
      'styles.xml': '<office:document-styles $_espaces><office:master-styles>'
          '<style:master-page>$masque</style:master-page>'
          '</office:master-styles></office:document-styles>',
      'meta.xml': '<x/>',
      ...autres,
    };

List<int> _odp(String pages,
        {String masque = '',
        String avant = '',
        Map<String, String> autres = const {}}) =>
    buildStoredZip(
        _parties(pages, masque: masque, avant: avant, autres: autres));

IngestResult _ingere(List<int> octets) =>
    ingestFile(octets, filename: 'a.odp', formats: formatsPresentations);

IngestedText _lu(List<int> octets) {
  final r = _ingere(octets);
  expect(r, isA<IngestedText>(), reason: r is IngestRefused ? r.reason : null);
  return r as IngestedText;
}

IngestRefused _refuse(List<int> octets, [String? code = refusXmlMalforme]) {
  final r = _ingere(octets);
  expect(r, isA<IngestRefused>());
  expect((r as IngestRefused).code, code, reason: r.reason);
  // Le filet de sécurité d'`ingestFile` masquerait un oubli du lecteur.
  expect(r.reason, isNot(contains('erreur interne')));
  expect(r.reason, isNot(contains('Zeltner')));
  return r;
}

void main() {
  final simple = _page(_zone(_p('Zeltner')));

  test('non activé par défaut ni avec les autres bureautiques', () {
    for (final formats in [
      formatsParDefaut,
      {...formatsBureautiques, ...formatsTableurs}
    ]) {
      final r = ingestFile(_odp(simple), filename: 'a.odp', formats: formats)
          as IngestRefused;
      expect(r.code, refusFormatNonActive);
    }
    expect(_lu(_odp(simple)).text, 'Zeltner\n');
    expect(_lu(_odp(simple)).format, IngestFormat.odp);
    expect(_lu(_odp(simple)).warnings, isEmpty);
  });

  group('texte rendu', () {
    test('titre, corps en liste, formes, groupe, notes, ordre des pages', () {
      final page = _page('${_zone(_p('Titre'))}'
          '${_zone('<text:list><text:list-item>${_p('Puce')}'
              '</text:list-item></text:list>')}'
          '<draw:rect>${_p('Rectangle')}</draw:rect>'
          '<draw:g><draw:custom-shape>${_p('Groupe')}'
          '<draw:enhanced-geometry/></draw:custom-shape></draw:g>'
          '${_notes(_p('Note'))}');
      expect(_lu(_odp('$page${_page(_zone(_p('Seconde')))}')).text,
          'Titre\nPuce\nRectangle\nGroupe\nNote\n\nSeconde\n');
    });

    test('exécutions collées, espaces, tabulation, saut, entités', () {
      final page = _page(_zone(_p('Zelt<text:span>ner</text:span>'
          ' <text:s/>a<text:s text:c="2"/>b<text:tab/>c<text:line-break/>'
          'l&apos;unité &amp; <text:a>lien</text:a>')));
      expect(_lu(_odp(page)).text, "Zeltner  a  b\tc\nl'unité & lien\n");
    });

    test('tableau : rangées, cellules, fusion, répétition, aperçu ignoré', () {
      final page = _page('<draw:frame><table:table><table:table-column/>'
          '<table:table-row><table:table-cell>${_p('a')}</table:table-cell>'
          '<table:table-cell table:number-columns-repeated="2">${_p('b')}'
          '</table:table-cell></table:table-row>'
          '<table:table-row><table:table-cell>${_p('c')}</table:table-cell>'
          '<table:covered-table-cell>${_p('cachée')}'
          '</table:covered-table-cell></table:table-row>'
          '</table:table><draw:image/></draw:frame>');
      final lu = _lu(_odp(page));
      expect(lu.text, 'a\tb\tb\nc\t\n');
      expect(lu.warnings, ['contenu_masque_non_lu:1']);
    });
  });

  group('non lu, signalé', () {
    void signale(String nom, String pages,
        {String masque = '', String avant = '', Map<String, String>? autres}) {
      test(nom, () {
        final lu = _lu(_odp(pages,
            masque: masque, avant: avant, autres: autres ?? const {}));
        expect(lu.text, isNot(contains('Zeltner')));
        expect(lu.warnings, contains('ignored_parts'));
      });
    }

    final visible = _page(_zone(_p('Vu')));
    signale(
        'commentaire de LibreOffice',
        _page('${_zone(_p('Vu'))}<officeooo:annotation>${_p('Zeltner')}'
            '</officeooo:annotation>'));
    signale(
        'commentaire dans un paragraphe',
        _page(_zone(_p('Vu<office:annotation>${_p('Zeltner')}'
            '</office:annotation>'))));
    signale(
        'texte de remplacement',
        _page('${_zone(_p('Vu'))}<draw:rect><svg:title>Zeltner</svg:title>'
            '<text:p/></draw:rect>'));
    signale('masque avec un texte propre', visible,
        masque: _zone(_p('Zeltner')));
    signale('pied de page', visible,
        avant: '<presentation:footer-decl>Zeltner'
            '</presentation:footer-decl>');
    signale(
        'élément inconnu porteur de texte',
        _page(
            '${_zone(_p('Vu'))}<draw:inconnu>${_p('Zeltner')}</draw:inconnu>'));
    signale('graphique ou objet', _page('${_zone(_p('Vu'))}$_objet'),
        autres: {'Object 1/content.xml': '<x>Zeltner</x>'});
    signale('partie inconnue', visible, autres: {'notes.txt': 'Zeltner'});

    test('masque ordinaire : champs et zones réservées, rien à signaler', () {
      final lu = _lu(_odp(simple,
          masque: '<draw:frame presentation:class="title" '
              'presentation:placeholder="true"><draw:text-box/></draw:frame>'
              '${_zone(_p('<text:page-number>&lt;number&gt;</text:page-number>'
                  '<presentation:footer/>'))}'));
      expect(lu.warnings, isEmpty);
    });

    test('page masquée : non lue, comptée', () {
      final lu = _lu(_odp('$simple${_page(_zone(_p('Secret')), 'dp3')}'));
      expect(lu.text, 'Zeltner\n');
      expect(lu.warnings, ['contenu_masque_non_lu:1']);
    });

    test('image : signalée', () {
      expect(_lu(_odp(_page('${_zone(_p('Vu'))}$_image'))).warnings,
          ['images_non_traitees']);
    });
  });

  group('refus', () {
    test('mot de passe', () {
      _refuse(
          _odp(simple, autres: {
            'META-INF/manifest.xml': '<manifest:manifest>'
                '<manifest:encryption-data/></manifest:manifest>'
          }),
          'chiffre');
    });

    test('signature absente, archive tronquée, mauvais type', () {
      expect(ingestOdp('Zeltner'.codeUnits), isA<IngestRefused>());
      final octets = _odp(simple);
      expect(
          _ingere(octets.sublist(0, octets.length ~/ 2)), isA<IngestRefused>());
      expect(_ingere(_odp(simple, autres: {'mimetype': 'application/zip'})),
          isA<IngestRefused>());
    });

    test('plafonds : octets, balises, caractères, espaces répétées', () {
      for (final r in [
        ingestOdp(_odp(simple), maxOctets: 200),
        ingestOdp(_odp(simple), maxBalises: 5),
        ingestOdp(_odp(simple), maxCaracteres: 3),
        ingestOdp(_odp(_page(_zone(_p('a<text:s text:c="999999999"/>'))))),
      ]) {
        expect((r as IngestRefused).code, refusArchiveTropDense,
            reason: r.reason);
      }
    });

    test('XML tronqué, mal emboîté, préfixe inattendu, entité déclarée', () {
      for (final contenu in [
        '<office:document-content $_espaces><office:body>',
        '<office:document-content $_espaces><a></b></office:document-content>',
        '<office:document-content $_espaces '
            'xmlns:d="$_odf:drawing:1.0"></office:document-content>',
        '<!DOCTYPE x [<!ENTITY e "Zeltner">]>'
            '<office:document-content $_espaces/>',
        '<office:document-content $_espaces/>',
      ]) {
        _refuse(_odp(simple, autres: {'content.xml': contenu}));
      }
    });

    test('aucun texte et une image ou un objet : sans_texte', () {
      _refuse(_odp(_page(_image)), 'sans_texte');
      _refuse(_odp(_page(_objet)), 'sans_texte');
    });

    test('présentation vide : lue, signalée vide', () {
      expect(_lu(_odp(_page(''))).warnings, ['empty']);
    });
  });

  test('le temps reste proportionnel au nombre de pages', () {
    int duree(int n) {
      final octets = _odp(
          [for (var i = 0; i < n; i++) _page(_zone(_p('Ligne $i')))].join());
      final chrono = Stopwatch()..start();
      expect(_lu(octets).text, contains('Ligne ${n - 1}'));
      return chrono.elapsedMilliseconds;
    }

    duree(10);
    final petit = duree(100);
    final grand = duree(1000);
    expect(grand, lessThan(petit * 30 + 2000));
  });
}
