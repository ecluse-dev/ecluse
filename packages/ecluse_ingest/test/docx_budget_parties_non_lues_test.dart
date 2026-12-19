import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/docx_extractor.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-741 (constat 1 de la mesure P2-730) : la recherche de texte dans les
/// parties non lues d'un `.docx` (en-têtes, pieds de page, notes,
/// commentaires) décompressait chaque partie sous un plafond de 50 Mio **par
/// partie**, sans limite sur leur nombre. 60 en-têtes de 49 Mio de blancs
/// tiennent dans 3 Mo et gelaient la démo plus de 60 s.
///
/// Le défaut est montré sans horloge : des parties sans texte, dont le total
/// dépasse le budget, étaient toutes lues (donc aucun avertissement). Elles
/// doivent maintenant être signalées non lues, document accepté.
const _ns = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _corps = '<w:document xmlns:w="$_ns"><w:body><w:p><w:r>'
    '<w:t>Corps</w:t></w:r></w:p></w:body></w:document>';

/// Document dont les parties non lues sont [parties] (nom -> contenu).
List<int> _docx(Map<String, String> parties, {int? tailleDeclaree}) =>
    buildZip([
      const ZipTestEntry('word/document.xml', _corps),
      for (final p in parties.entries)
        ZipTestEntry(p.key, p.value,
            compression: ZipCompression.deflated,
            declaredUncompressedSize: tailleDeclaree),
    ]);

Map<String, String> _entetes(int nombre, int octets) =>
    {for (var i = 1; i <= nombre; i++) 'word/header$i.xml': ' ' * octets};

void _attendLu(IngestResult r, {required bool signale}) {
  expect(r, isA<IngestedText>());
  final lu = r as IngestedText;
  expect(lu.text, 'Corps\n');
  expect(lu.warnings.contains('ignored_parts'), signale);
}

void main() {
  group('docx : budget commun des parties non lues (P2-741)', () {
    test('total sous le budget, sans texte : lu, non signalé', () {
      _attendLu(ingestDocx(_docx(_entetes(4, 100)), maxIgnoredPartsBytes: 400),
          signale: false);
    });

    test('chaque partie sous le budget, total au-dessus : signalé', () {
      _attendLu(ingestDocx(_docx(_entetes(5, 100)), maxIgnoredPartsBytes: 400),
          signale: true);
    });

    test('le budget est commun à tous les types de parties', () {
      final parties = {
        for (final nom in [
          'header1',
          'footer1',
          'footnotes',
          'endnotes',
          'comments'
        ])
          'word/$nom.xml': ' ' * 100,
      };
      _attendLu(ingestDocx(_docx(parties), maxIgnoredPartsBytes: 500),
          signale: false);
      _attendLu(ingestDocx(_docx(parties), maxIgnoredPartsBytes: 499),
          signale: true);
    });

    test('tailles déclarées mensongères : les octets réels comptent', () {
      _attendLu(
          ingestDocx(_docx(_entetes(5, 100), tailleDeclaree: 1),
              maxIgnoredPartsBytes: 400),
          signale: true);
    });

    test('une partie hors de la liste ne consomme pas le budget', () {
      _attendLu(
          ingestDocx(_docx({'word/styles.xml': ' ' * 1000}),
              maxIgnoredPartsBytes: 400),
          signale: false);
    });

    test('valeur de production : 3 en-têtes de 4 Mio de blancs signalés', () {
      _attendLu(
          ingestFile(_docx(_entetes(3, 4 * 1024 * 1024)),
              filename: 'a.docx', formats: tousLesFormats),
          signale: true);
    });

    test('valeur de production : 60 en-têtes de 10 ko vides, non signalés', () {
      _attendLu(
          ingestFile(_docx(_entetes(60, 10000)),
              filename: 'a.docx', formats: tousLesFormats),
          signale: false);
    });
  });
}
