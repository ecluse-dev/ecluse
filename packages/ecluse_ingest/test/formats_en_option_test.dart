import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';
import 'support/classeur_ods.dart';
import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-780 (spec P2-777, § 6) : Écluse lit par défaut le texte et le PDF ; Word,
/// LibreOffice et les tableurs (P2-810) seulement si l'application les active. Un format non activé
/// est refusé sans lire un octet. Contenus synthétiques.
final Map<IngestFormat, List<int>> _valides = {
  for (final f in [
    IngestFormat.txt, IngestFormat.md, IngestFormat.csv, //
    IngestFormat.tsv, IngestFormat.json, IngestFormat.html, IngestFormat.xml,
  ])
    f: utf8.encode('Bonjour'),
  IngestFormat.docx: buildStoredZip({
    'word/document.xml': '<w:p><w:r><w:t>Bonjour</w:t></w:r></w:p>',
  }),
  IngestFormat.odt: buildStoredZip({
    'mimetype': 'application/vnd.oasis.opendocument.text',
    'content.xml': '<text:p>Bonjour</text:p>',
  }),
  IngestFormat.xlsx: classeur(ligne(1, [texte('A1', 'Bonjour')])),
  IngestFormat.ods: classeurOds(ligneOds([texteOds('Bonjour')])),
  IngestFormat.pptx: buildStoredZip({
    '_rels/.rels': '<Relationships xmlns="http://schemas.openxmlformats.org/'
        'package/2006/relationships"><Relationship Id="r1" Type="http://'
        'schemas.openxmlformats.org/officeDocument/2006/relationships/'
        'officeDocument" Target="ppt/presentation.xml"/></Relationships>',
    'ppt/presentation.xml': '<p:presentation xmlns:p="http://schemas.'
        'openxmlformats.org/presentationml/2006/main"/>',
  }),
  IngestFormat.odp: buildStoredZip({
    'mimetype': 'application/vnd.oasis.opendocument.presentation',
    'content.xml': '<office:document-content xmlns:office="urn:oasis:names:'
        'tc:opendocument:xmlns:office:1.0"><office:body><office:presentation/>'
        '</office:body></office:document-content>',
  }),
  IngestFormat.pdf:
      File('../../bench/pdf/metadonnees_annotation.pdf').readAsBytesSync(),
};

const _enOption = {
  ...formatsBureautiques,
  ...formatsTableurs,
  ...formatsPresentations,
};

/// Lève une erreur à tout accès : prouve qu'aucun octet n'est lu.
final class _OctetsInterdits extends ListBase<int> {
  int acces = 0;

  Never _interdit() {
    acces++;
    throw StateError('octet lu');
  }

  @override
  int get length => _interdit();
  @override
  set length(int _) => _interdit();
  @override
  int operator [](int _) => _interdit();
  @override
  void operator []=(int _, int __) => _interdit();
}

void _attendNonActive(IngestResult r, {String? raison}) {
  expect(r, isA<IngestRefused>(), reason: raison);
  final refus = r as IngestRefused;
  expect(refus.code, refusFormatNonActive, reason: raison);
  expect(motifRefusIngestion(refus), 'unsupported_format', reason: raison);
}

void main() {
  test('les cas couvrent tous les formats', () {
    expect(_valides.keys.toSet(), IngestFormat.values.toSet());
    expect(tousLesFormats, IngestFormat.values.toSet());
  });

  test('sans réglage : formats en option valides refusés, le reste lu', () {
    for (final MapEntry(key: format, value: octets) in _valides.entries) {
      final r = ingestFile(octets, filename: 'a.${format.name}');
      if (_enOption.contains(format)) {
        _attendNonActive(r, raison: format.name);
      } else {
        expect(r, isA<IngestedText>(), reason: format.name);
      }
    }
  });

  test('message fixe du refus par défaut', () {
    final r = ingestFile(_valides[IngestFormat.docx]!, filename: 'a.docx');
    expect(
      (r as IngestRefused).reason,
      'Format « .docx » non activé dans cette application : le fichier n\'a '
      'pas été lu. Formats activés : .txt, .md, .csv, .tsv, .json, .html, '
      '.htm, .xml, .pdf à texte natif.',
    );
  });

  test('le refus ne dépend pas du contenu, et aucun octet n\'est lu', () {
    for (final f in _enOption) {
      final nom = 'a.${f.name}';
      final attendu =
          (ingestFile(_valides[f]!, filename: nom) as IngestRefused).reason;
      final pieges = _OctetsInterdits();
      for (final octets in [
        utf8.encode('octets quelconques'),
        <int>[],
        pieges,
      ]) {
        final r = ingestFile(octets, filename: nom);
        _attendNonActive(r);
        expect((r as IngestRefused).reason, attendu);
      }
      // Compteur, et pas seulement le verdict : `ingestFile` rattrape les
      // erreurs, une lecture ne se verrait donc pas sans lui.
      expect(pieges.acces, 0);

      // Témoin : format activé, le même piège est bien touché.
      ingestFile(pieges, filename: nom, formats: tousLesFormats);
      expect(pieges.acces, greaterThan(0));
    }
  });

  test('chaque format activé seul : lui seul est lu', () {
    for (final active in IngestFormat.values) {
      for (final MapEntry(key: format, value: octets) in _valides.entries) {
        final r =
            ingestFile(octets, filename: 'a.${format.name}', formats: {active});
        final raison = '${format.name}, seul ${active.name} activé';
        if (format == active) {
          expect(r, isA<IngestedText>(), reason: raison);
        } else {
          _attendNonActive(r, raison: raison);
        }
      }
    }
  });

  test('ensemble vide : tout est refusé', () {
    for (final MapEntry(key: format, value: octets) in _valides.entries) {
      final r =
          ingestFile(octets, filename: 'a.${format.name}', formats: const {});
      _attendNonActive(r, raison: format.name);
      expect((r as IngestRefused).reason, endsWith('Formats activés : aucun.'));
    }
  });

  test('.DOCX et .htm : même verdict que .docx et .html', () {
    final docx = _valides[IngestFormat.docx]!;
    final html = _valides[IngestFormat.html]!;
    _attendNonActive(ingestFile(docx, filename: 'A.DOCX'));
    expect(ingestFile(docx, filename: 'A.DOCX', formats: {IngestFormat.docx}),
        isA<IngestedText>());
    expect(ingestFile(html, filename: 'a.htm'), isA<IngestedText>());
    _attendNonActive(
        ingestFile(html, filename: 'a.htm', formats: {IngestFormat.txt}));
  });

  test('activer Word et LibreOffice n\'active pas les tableurs', () {
    for (final f in formatsTableurs) {
      _attendNonActive(ingestFile(_valides[f]!,
          filename: 'a.${f.name}',
          formats: {...formatsParDefaut, ...formatsBureautiques}));
    }
  });

  test('.xls et .ots : format_non_traite, même tout activé', () {
    for (final formats in [formatsParDefaut, tousLesFormats]) {
      for (final nom in ['a.xls', 'a.ots']) {
        final r = ingestFile(_valides[IngestFormat.docx]!,
            filename: nom, formats: formats) as IngestRefused;
        expect(r.code, refusFormatNonTraite, reason: nom);
        expect(motifRefusIngestion(r), 'unsupported_format');
      }
    }
  });

  test('les messages citent les formats activés, jamais le nom du fichier', () {
    const marqueur = 'zkvoxbruq';
    final octets = utf8.encode('x');
    for (final (formats, presents, absents) in [
      (formatsParDefaut, ['.txt', '.pdf'], ['.docx', '.odt']),
      (tousLesFormats, ['.txt', '.docx', '.odt', '.pdf'], <String>[]),
      ({IngestFormat.txt}, ['.txt'], ['.docx', '.odt', '.pdf', '.md']),
    ]) {
      for (final nom in [
        marqueur, // sans extension
        '$marqueur.rtf',
        '$marqueur.$marqueur',
        if (!formats.contains(IngestFormat.docx)) '$marqueur.docx',
      ]) {
        final r = ingestFile(octets, filename: nom, formats: formats)
            as IngestRefused;
        expect(r.reason, isNot(contains(marqueur)));
        final liste = r.reason.substring(r.reason.lastIndexOf('ormats '));
        for (final e in presents) {
          expect(liste, contains(e), reason: r.reason);
        }
        for (final e in absents) {
          expect(liste, isNot(contains(e)), reason: r.reason);
        }
      }
    }
  });

  test('extensionsDe : ordre fixe, html rend html et htm', () {
    expect(extensionsDe({IngestFormat.pdf, IngestFormat.html}),
        ['html', 'htm', 'pdf']);
    expect(extensionsDe({IngestFormat.odt, IngestFormat.docx}), [
      'docx',
      'odt',
    ]);
    expect(extensionsDe(const {}), isEmpty);
  });
}
