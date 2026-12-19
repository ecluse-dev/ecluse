/// Ingestion de fichiers texte natifs pour Écluse — fichier -> texte brut
/// fiable (offsets stables), avec refus explicite hors périmètre.
///
/// Formats : `.txt`, `.md`, `.docx`, `.odt` et `.pdf` à texte natif. Un PDF
/// image, numérisé, mixte, chiffré, illisible ou malformé est refusé en
/// entier, avec un motif (`IngestRefused.code`) : voir `LIMITES.md` § 4.
///
/// Aucune détection ni pseudonymisation ici : le texte de [IngestedText]
/// est destiné à être transmis tel quel, sans transformation
/// intermédiaire, à `Ecluse.redact` (package `ecluse_redact`).
library;

export 'src/ingest_file.dart'
    show extensionsDe, formatsBureautiques, formatsParDefaut, ingestFile;
export 'src/ingest_result.dart'
    show IngestFormat, IngestResult, IngestedText, IngestRefused;
export 'src/motif_refus.dart' show motifRefusIngestion;
