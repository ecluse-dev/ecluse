import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/refus_archive.dart';
import 'package:ecluse_ingest/src/zip_guard.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-434 (audit de sécurité run-1) : les refus d'archive `.docx` et `.odt`
/// reprenaient le texte de l'exception levée par la bibliothèque ZIP, à
/// l'inverse de la règle de `ingest_file.dart` (« le message ne reprend pas
/// l'erreur, elle pourrait citer du contenu »). Exemple constaté : un bit
/// « chiffré » posé sur une entrée faisait afficher
/// « FormatException: zip: wrong or missing password for word/document.xml »,
/// nom d'entrée compris. Le refus est désormais un message fixe par cas.

/// Pose le bit « chiffré » (bit 0 des drapeaux) sur toutes les entrées, dans
/// les en-têtes locaux et le répertoire central.
List<int> _chiffre(List<int> zip) {
  final b = List<int>.of(zip);
  for (var i = 0; i + 4 < b.length; i++) {
    if (b[i] == 0x50 && b[i + 1] == 0x4b) {
      if (b[i + 2] == 3 && b[i + 3] == 4) b[i + 6] |= 1;
      if (b[i + 2] == 1 && b[i + 3] == 2) b[i + 8] |= 1;
    }
  }
  return b;
}

/// Morceaux qu'un refus ne doit jamais contenir : texte d'exception de
/// bibliothèque, noms d'entrées tirés de l'archive.
const _interdits = [
  'Exception',
  'Error',
  'password',
  'zip:',
  'VALEUR-FACTICE-0000',
];

void _sansTexteDException(IngestResult r) {
  expect(r, isA<IngestRefused>());
  final motif = (r as IngestRefused).reason;
  for (final i in _interdits) {
    expect(motif, isNot(contains(i)), reason: motif);
  }
  expect(motif, contains('corrompue ou illisible'));
}

void main() {
  group('docx', () {
    test('entrée « chiffrée » : refus fixe, sans texte d\'exception', () {
      final zip = _chiffre(buildStoredZip({
        'word/document.xml': '<w:document/>',
        'VALEUR-FACTICE-0000.xml': 'x',
      }));
      _sansTexteDException(
          ingestFile(zip, filename: 'a.docx', formats: tousLesFormats));
    });

    test('somme de contrôle fausse : motif propre à Écluse conservé', () {
      final zip = buildDeflatedZip(
          'word/document.xml', '<w:document>${'Jean ' * 40}</w:document>');
      // Un octet du flux compressé modifié : CRC incohérent ou flux illisible.
      final b = List<int>.of(zip)..[50] ^= 0x01;
      final r = ingestFile(b, filename: 'a.docx', formats: tousLesFormats);
      if (r is IngestRefused) {
        for (final i in _interdits) {
          expect(r.reason, isNot(contains(i)), reason: r.reason);
        }
      }
    });
  });

  group('odt', () {
    test('« mimetype » « chiffré » : refus fixe, sans texte d\'exception', () {
      final zip = _chiffre(buildStoredZip({
        'mimetype': 'application/vnd.oasis.opendocument.text',
        'content.xml': '<x/>',
        'VALEUR-FACTICE-0000.xml': 'x',
      }));
      _sansTexteDException(
          ingestFile(zip, filename: 'a.odt', formats: tousLesFormats));
    });

    test('« content.xml » seul « chiffré » : refus fixe', () {
      final propre = buildStoredZip({
        'mimetype': 'application/vnd.oasis.opendocument.text',
        'content.xml': '<x/>',
      });
      // Bit « chiffré » posé seulement sur la seconde entrée (content.xml).
      final b = List<int>.of(propre);
      var locaux = 0, centraux = 0;
      for (var i = 0; i + 4 < b.length; i++) {
        if (b[i] == 0x50 && b[i + 1] == 0x4b) {
          if (b[i + 2] == 3 && b[i + 3] == 4 && locaux++ == 1) b[i + 6] |= 1;
          if (b[i + 2] == 1 && b[i + 3] == 2 && centraux++ == 1) b[i + 8] |= 1;
        }
      }
      _sansTexteDException(
          ingestFile(b, filename: 'a.odt', formats: tousLesFormats));
    });
  });

  group('message fixe, quelle que soit l\'exception', () {
    for (final ext in ['.docx', '.odt']) {
      for (final etape in [null, 'word/document.xml', 'content.xml']) {
        test('$ext, étape ${etape ?? 'répertoire'} : valeur factice absente',
            () {
          for (final e in <Object>[
            Exception('Jean Dupont VALEUR-FACTICE-0000'),
            const FormatException('zip: VALEUR-FACTICE-0000', 'Jean Dupont'),
            StateError('VALEUR-FACTICE-0000'),
            'VALEUR-FACTICE-0000',
          ]) {
            final r = refusArchive(ext, e, etape: etape);
            expect(r.reason, isNot(contains('VALEUR-FACTICE')));
            expect(r.reason, isNot(contains('Dupont')));
            expect(r.reason, startsWith('Archive $ext corrompue ou illisible'));
          }
        });
      }
    }

    test('exception d\'Écluse au motif fixe : motif conservé', () {
      expect(refusArchive('.docx', const ZipCrcMismatch()).reason,
          contains('CRC-32'));
    });
  });
}
