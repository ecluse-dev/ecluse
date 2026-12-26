import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/pptx_extractor.dart';
import 'package:test/test.dart';

import 'zip_test_utils.dart';

/// P2-1243 : chaque ligne des tableaux « porte du texte » et « refus » de
/// `agent/specs/P2-982.md` a son test. Contenus inventés, présentations
/// fabriquées en mémoire.
const _r =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _espaces =
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
    'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" '
    'xmlns:r="$_r"';

String _rels(Map<String, (String, String)> r, {bool externe = false}) =>
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/'
    'relationships">${[
      for (final MapEntry(:key, :value) in r.entries)
        '<Relationship Id="$key" Type="$_r/${value.$1}" Target="${value.$2}"'
            '${externe ? ' TargetMode="External"' : ''}/>'
    ].join()}</Relationships>';

String _page(String racine, String formes, [String attributs = '']) =>
    '<p:$racine $_espaces $attributs><p:cSld><p:spTree><p:nvGrpSpPr/>'
    '<p:grpSpPr/>$formes</p:spTree></p:cSld></p:$racine>';

String _para(List<String> fragments) =>
    '<a:p>${fragments.map((f) => '<a:r><a:t>$f</a:t></a:r>').join()}</a:p>';

String _forme(String texte, {String cnv = '', String ph = ''}) =>
    '<p:sp><p:nvSpPr><p:cNvPr id="1" name="n" $cnv/><p:cNvSpPr/><p:nvPr>$ph'
    '</p:nvPr></p:nvSpPr><p:spPr/><p:txBody><a:bodyPr/>${_para([
          texte
        ])}</p:txBody></p:sp>';

String _cellule(String texte, [String attributs = '']) =>
    '<a:tc $attributs><a:txBody><a:bodyPr/>${_para([texte])}</a:txBody></a:tc>';

String _cadre(String uri, String contenu) =>
    '<p:graphicFrame><p:nvGraphicFramePr><p:cNvPr id="2" name="c"/>'
    '</p:nvGraphicFramePr><a:graphic><a:graphicData uri="$uri">$contenu'
    '</a:graphicData></a:graphic></p:graphicFrame>';

const _uriTableau = 'http://schemas.openxmlformats.org/drawingml/2006/table';

const _image = '<p:pic><p:nvPicPr><p:cNvPr id="3" name="i"/></p:nvPicPr>'
    '<p:blipFill><a:blip r:embed="rId9"/></p:blipFill></p:pic>';

/// Parties d'une présentation ; les diapositives sont rangées en ordre
/// **inverse** des noms de fichiers, pour éprouver l'ordre annoncé.
Map<String, String> _parties(List<String> diapositives,
    {Map<int, String> notes = const {},
    Map<String, String> autres = const {}}) {
  final n = diapositives.length;
  String nom(int i) => 'slide${n - i}.xml';
  return {
    '_rels/.rels': _rels({'rId1': ('officeDocument', 'ppt/presentation.xml')}),
    'ppt/presentation.xml': '<p:presentation $_espaces><p:sldIdLst>${[
      for (var i = 0; i < n; i++)
        '<p:sldId id="${256 + i}" r:id="rId${i + 2}"/>'
    ].join()}</p:sldIdLst></p:presentation>',
    'ppt/_rels/presentation.xml.rels': _rels({
      for (var i = 0; i < n; i++) 'rId${i + 2}': ('slide', 'slides/${nom(i)}')
    }),
    for (var i = 0; i < n; i++) 'ppt/slides/${nom(i)}': diapositives[i],
    for (final MapEntry(:key, :value) in notes.entries) ...{
      'ppt/slides/_rels/${nom(key)}.rels':
          _rels({'rId1': ('notesSlide', '../notesSlides/notesSlide$key.xml')}),
      'ppt/notesSlides/notesSlide$key.xml': _page('notes', value),
    },
    ...autres,
  };
}

List<int> _pptx(List<String> diapositives,
        {Map<int, String> notes = const {},
        Map<String, String> autres = const {}}) =>
    buildStoredZip(_parties(diapositives, notes: notes, autres: autres));

IngestResult _ingere(List<int> octets) =>
    ingestFile(octets, filename: 'a.pptx', formats: formatsPresentations);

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
  final simple = _page('sld', _forme('Zeltner'));

  group('activation', () {
    test('non activé par défaut ni avec les autres bureautiques', () {
      for (final formats in [
        formatsParDefaut,
        {...formatsBureautiques, ...formatsTableurs}
      ]) {
        final r =
            ingestFile(_pptx([simple]), filename: 'a.pptx', formats: formats)
                as IngestRefused;
        expect(r.code, refusFormatNonActive);
      }
      expect(_lu(_pptx([simple])).text, 'Zeltner\n');
      expect(_lu(_pptx([simple])).format, IngestFormat.pptx);
      expect(_lu(_pptx([simple])).warnings, isEmpty);
    });

    test('les autres formats PowerPoint restent hors périmètre', () {
      for (final e in ['ppt', 'pptm', 'ppsx', 'potx']) {
        final r = ingestFile(_pptx([simple]),
            filename: 'a.$e', formats: formatsPresentations) as IngestRefused;
        expect(r.code, refusFormatNonTraite, reason: e);
      }
    });
  });

  group('texte rendu', () {
    test('ordre annoncé, une ligne vide entre deux, notes à leur suite', () {
      final t = _lu(_pptx([
        _page('sld', _forme('un')),
        _page('sld', _forme('deux')),
      ], notes: {
        0: _forme('note') +
            _forme('7', ph: '<p:ph type="sldNum"/>') +
            _forme('vignette', ph: '<p:ph type="sldImg"/>'),
      }));
      expect(t.text, 'un\nnote\n\ndeux\n');
      expect(t.warnings, isEmpty);
    });

    test('mot coupé, saut de ligne, groupe, entités', () {
      final t = _lu(_pptx([
        _page(
            'sld',
            '<p:sp><p:txBody><a:bodyPr/>${_para(['Zel', 'tner'])}'
                '<a:p><a:r><a:t>a &amp; b</a:t></a:r><a:br/><a:fld><a:t>c</a:t>'
                '</a:fld></a:p><a:p/></p:txBody></p:sp>'
                '<p:grpSp><p:nvGrpSpPr/><p:grpSpPr/>${_forme('groupe')}'
                '</p:grpSp>'),
      ]));
      expect(t.text, 'Zeltner\na & b\nc\ngroupe\n');
      expect(t.warnings, isEmpty);
    });

    test('tableau : une rangée par ligne, cellule recouverte comptée', () {
      final t = _lu(_pptx([
        _page(
            'sld',
            _cadre(
                _uriTableau,
                '<a:tbl><a:tblGrid/>'
                '<a:tr>${_cellule('A1')}${_cellule('B1')}</a:tr>'
                '<a:tr>${_cellule('A2')}${_cellule('cachée', 'hMerge="1"')}'
                '</a:tr></a:tbl>')),
      ]));
      expect(t.text, 'A1\tB1\nA2\t\n');
      expect(t.warnings, ['contenu_masque_non_lu:1']);
    });

    test('diapositive et forme masquées : non lues, comptées', () {
      final t = _lu(_pptx([
        _page('sld', _forme('visible') + _forme('X', cnv: 'hidden="1"')),
        _page('sld', _forme('Zeltner'), 'show="0"'),
      ], notes: {
        1: _forme('Zeltner')
      }));
      expect(t.text, 'visible\n');
      expect(t.warnings, ['contenu_masque_non_lu:2']);
    });
  });

  group('non lu, signalé', () {
    final cas = <String, List<int>>{
      'commentaires':
          _pptx([simple], autres: {'ppt/comments/comment1.xml': '<x/>'}),
      'graphique et classeur incorporé': _pptx([
        _page('sld', _forme('Zeltner') + _cadre('urn:graphique', ''))
      ], autres: {
        'ppt/charts/chart1.xml': '<x/>',
        'ppt/embeddings/a.xlsx': 'x'
      }),
      'SmartArt': _pptx([simple], autres: {'ppt/diagrams/data1.xml': '<x/>'}),
      'diapositive non annoncée':
          _pptx([simple], autres: {'ppt/slides/slide9.xml': simple}),
      'texte de remplacement':
          _pptx([_page('sld', _forme('Zeltner', cnv: 'descr="portrait"'))]),
      'texte propre du masque': _pptx([
        simple
      ], autres: {
        'ppt/slideMasters/slideMaster1.xml':
            _page('sldMaster', _forme('mention'))
      }),
      'contenu de remplacement': _pptx([
        _page(
            'sld',
            '${_forme('Zeltner')}<mc:AlternateContent>${_forme('autre')}'
                '</mc:AlternateContent>')
      ]),
    };
    for (final MapEntry(:key, :value) in cas.entries) {
      test(key, () {
        final t = _lu(value);
        expect(t.text, 'Zeltner\n');
        expect(t.warnings, contains('ignored_parts'));
      });
    }

    test('zone réservée d’une disposition : pas de signal', () {
      final t = _lu(_pptx([
        simple
      ], autres: {
        'ppt/slideLayouts/slideLayout1.xml': _page(
            'sldLayout', _forme('Cliquez ici', ph: '<p:ph type="title"/>'))
      }));
      expect(t.warnings, isEmpty);
    });

    test('image', () {
      final t = _lu(_pptx([_page('sld', _forme('Zeltner') + _image)],
          autres: {'ppt/media/image1.png': 'x'}));
      expect(t.text, 'Zeltner\n');
      expect(t.warnings, ['images_non_traitees']);
    });
  });

  group('refus', () {
    test('mot de passe (conteneur OLE)', () {
      _refuse([
        0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, //
        for (final c in 'EncryptedPackage'.codeUnits) ...[c, 0],
      ], 'chiffre');
    });

    test('signature absente, archive illisible, entrée en double', () {
      _refuse([1, 2, 3], null);
      _refuse([0x50, 0x4B, 0x03, 0x04, 0, 0], null);
      _refuse(_pptx([simple], autres: {'ppt/slides/SLIDE1.xml': simple}), null);
    });

    test('CRC faux', () {
      final octets = _pptx([simple]);
      final i = String.fromCharCodes(octets).indexOf('Zeltner');
      octets[i] = 0x5A + 1;
      _refuse(octets, null);
    });

    test('plafonds d’octets, de balises et de texte, toutes parties', () {
      final octets = _pptx([simple, simple]);
      for (final r in [
        ingestPptx(octets, maxOctets: 1500),
        ingestPptx(octets, maxBalises: 60),
        ingestPptx(octets, maxCaracteres: 12),
      ]) {
        expect((r as IngestRefused).code, refusArchiveTropDense);
      }
      expect(ingestPptx(octets), isA<IngestedText>());
    });

    final malformes = <String, String>{
      'tronqué': '<p:sld $_espaces><p:cSld>',
      'mal emboîté': '<p:sld $_espaces><p:cSld></p:sld></p:cSld>',
      'autre préfixe': simple.replaceAll('p:', 'q:').replaceAll(':p=', ':q='),
      'préfixe absent': simple.replaceFirst('xmlns:p=', 'xmlns:z='),
      'p redéfini plus bas':
          simple.replaceFirst('<p:cSld>', '<p:cSld xmlns:p="urn:z">'),
      'a redéfini plus bas':
          simple.replaceFirst('<p:cSld>', '<p:cSld xmlns:a="urn:z">'),
      'entité déclarée': '<!DOCTYPE x [<!ENTITY e "Zeltner">]>$simple',
      'CDATA': _page('sld', _forme('<![CDATA[Zeltner]]>')),
      'groupes trop emboîtés': _page(
          'sld', '${'<p:grpSp>' * 70}${_forme('Zeltner')}${'</p:grpSp>' * 70}'),
    };
    for (final MapEntry(:key, :value) in malformes.entries) {
      test(key, () => _refuse(_pptx([value])));
    }

    test('diapositive sans partie, relation absente ou vers l’extérieur', () {
      final sansPartie = _parties([simple])..remove('ppt/slides/slide1.xml');
      _refuse(buildStoredZip(sansPartie));
      _refuse(buildStoredZip(
          _parties([simple])..['ppt/_rels/presentation.xml.rels'] = _rels({})));
      _refuse(buildStoredZip(_parties([simple])
        ..['ppt/_rels/presentation.xml.rels'] = _rels(
            {'rId2': ('slide', 'https://exemple.invalid/s.xml')},
            externe: true)));
    });

    test('aucun texte et un contenu visuel : sans_texte', () {
      for (final octets in [
        _pptx([_page('sld', _image)]),
        _pptx([_page('sld', _cadre('urn:graphique', ''))]),
        _pptx([_page('sld', '')], autres: {'ppt/embeddings/a.bin': 'x'}),
      ]) {
        final r = _refuse(octets, refusPresentationSansTexte);
        expect(motifRefusIngestion(r), 'other');
      }
    });

    test('aucun texte et rien de visuel : lu, signalé vide', () {
      final t = _lu(_pptx([_page('sld', '')]));
      expect(t.text, isEmpty);
      expect(t.warnings, ['empty']);
    });
  });

  test('coût linéaire : 10, 100 et 1 000 diapositives', () {
    for (final n in [10, 100, 1000]) {
      final t = _lu(_pptx([for (var i = 0; i < n; i++) simple]));
      expect('Zeltner'.allMatches(t.text).length, n);
    }
  });
}
