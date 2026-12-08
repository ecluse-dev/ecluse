import 'ingest_result.dart';
import 'zip_guard.dart';

/// Refus d'une archive `.docx` ou `.odt` illisible, sans jamais reprendre le
/// texte de l'exception de la bibliothèque ZIP (P2-434).
///
/// Pourquoi : ce texte n'est pas sous notre contrôle. Il cite déjà le nom de
/// l'entrée en cause (« wrong or missing password for word/document.xml ») et
/// pourrait citer demain un extrait du contenu ; or le motif d'un refus est
/// affiché tel quel par la démo et peut finir dans un journal. Même règle que
/// le filet de sécurité de `ingest_file.dart`. Seules les exceptions
/// d'Écluse, au message fixe et sans valeur, gardent leur motif.
///
/// [extension] vaut `.docx` ou `.odt` ; [etape] distingue la lecture du
/// répertoire de l'archive (`null`) de la décompression d'une entrée au nom
/// fixe, choisi par l'appelant et jamais lu dans l'archive.
IngestRefused refusArchive(String extension, Object error, {String? etape}) {
  final String cause;
  if (error is ZipCrcMismatch) {
    cause = 'somme de contrôle (CRC-32) incohérente avec le contenu';
  } else if (etape == null) {
    cause = "répertoire de l'archive illisible";
  } else {
    cause = '« $etape » ne se décompresse pas (entrée abîmée, chiffrée ou '
        'compressée par une méthode non gérée)';
  }
  return IngestRefused('Archive $extension corrompue ou illisible : $cause.');
}
