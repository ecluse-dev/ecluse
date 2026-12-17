import 'ingest_result.dart';
import 'pdf/pdf_guard.dart';

/// Code stable d'un refus pour format non traité (extension absente ou hors
/// de la liste gérée). Même famille que les codes `pdfRefusal*`.
const String refusFormatNonTraite = 'format_non_traite';

/// Motif **fermé** d'un refus d'ingestion, pour le journal d'audit (P2-685).
///
/// Pourquoi une liste fermée de quatre valeurs plus `other` : le message
/// [IngestRefused.reason] est un texte libre qui peut citer le fichier ; le
/// journal n'accepte que des codes. La fonction ne lit que le [IngestRefused.code]
/// (jamais le message, le nom ni le contenu). Un refus sans code reconnu reste
/// `other` : mieux vaut un motif large qu'un motif deviné.
///
/// Valeurs rendues : `pdf_image`, `encrypted`, `unsupported_format`,
/// `too_large`, `other`.
String motifRefusIngestion(IngestRefused refus) => switch (refus.code) {
      pdfRefusalNoText ||
      pdfRefusalPartial ||
      pdfRefusalOcrLayer =>
        'pdf_image',
      pdfRefusalEncrypted => 'encrypted',
      pdfRefusalTooLarge => 'too_large',
      refusFormatNonTraite => 'unsupported_format',
      _ => 'other',
    };
