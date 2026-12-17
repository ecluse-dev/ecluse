import 'dart:io';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

/// P2-685 : le motif fermé d'un refus d'ingestion, pour le journal d'audit.
/// Fichiers synthétiques de `bench/pdf/`, aucun nom ni contenu réel.
IngestRefused _refus(List<int> octets, String nom) {
  final r = ingestFile(octets, filename: nom);
  expect(r, isA<IngestRefused>());
  return r as IngestRefused;
}

List<int> _pdf(String nom) => File('../../bench/pdf/$nom').readAsBytesSync();

void main() {
  test('PDF image (scan pur) : pdf_image', () {
    expect(motifRefusIngestion(_refus(_pdf('scan_pur.pdf'), 'a.pdf')),
        'pdf_image');
  });

  test('PDF partiellement numérisé : pdf_image', () {
    expect(
        motifRefusIngestion(_refus(_pdf('mixte.pdf'), 'a.pdf')), 'pdf_image');
  });

  test('PDF chiffré : encrypted', () {
    expect(
        motifRefusIngestion(_refus(_pdf('chiffre.pdf'), 'a.pdf')), 'encrypted');
  });

  test('PDF trop gros : too_large', () {
    final gros = List<int>.filled(50 * 1024 * 1024 + 1, 0);
    expect(motifRefusIngestion(_refus(gros, 'a.pdf')), 'too_large');
  });

  test('format inconnu et fichier sans extension : unsupported_format', () {
    expect(
        motifRefusIngestion(_refus([1, 2, 3], 'a.png')), 'unsupported_format');
    expect(motifRefusIngestion(_refus([1, 2, 3], 'sansextension')),
        'unsupported_format');
  });

  test('refus sans code reconnu : other, jamais un motif deviné', () {
    expect(motifRefusIngestion(_refus(_pdf('tronque.pdf'), 'a.pdf')), 'other');
    expect(motifRefusIngestion(const IngestRefused('message libre')), 'other');
    expect(motifRefusIngestion(_refus([0, 1, 2], 'a.txt')), 'other');
  });

  test('le motif ne dépend ni du nom ni du message', () {
    final a = IngestRefused('Dossier_Perrot.png', code: 'chiffre');
    expect(motifRefusIngestion(a), 'encrypted');
    expect(motifRefusIngestion(const IngestRefused('chiffre')), 'other');
  });
}
