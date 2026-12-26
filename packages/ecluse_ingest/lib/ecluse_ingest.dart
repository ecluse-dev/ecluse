/// Ingestion de fichiers texte natifs pour Écluse — fichier -> texte brut
/// fiable (offsets stables), avec refus explicite hors périmètre.
///
/// Formats lus par défaut ([formatsParDefaut]) : le texte (`.txt`, `.md`,
/// `.csv`, `.tsv`, `.json`, `.html`, `.xml`) et le `.pdf` à texte natif. Word
/// et LibreOffice ([formatsBureautiques] : `.docx`, `.odt`) sont refusés tant
/// que l'application ne les active pas (`formats` d'[ingestFile]) ; de même les
/// tableurs `.xlsx` et `.ods` ([formatsTableurs]) et les présentations `.pptx`
/// ([formatsPresentations]). Un PDF image, numérisé, mixte,
/// chiffré, illisible ou malformé est refusé en entier, avec un motif
/// (`IngestRefused.code`) : voir `LIMITES.md` § 4.
///
/// Aucune détection ni pseudonymisation ici : le texte de [IngestedText]
/// est destiné à être transmis tel quel, sans transformation
/// intermédiaire, à `Ecluse.redact` (package `ecluse_redact`).
library;

export 'src/ingest_file.dart'
    show
        extensionsDe,
        formatsBureautiques,
        formatsParDefaut,
        formatsPresentations,
        formatsTableurs,
        ingestFile;
export 'src/ingest_result.dart'
    show IngestFormat, IngestResult, IngestedText, IngestRefused;
export 'src/motif_refus.dart' show motifRefusIngestion;
