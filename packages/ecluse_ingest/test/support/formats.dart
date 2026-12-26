import 'package:ecluse_ingest/ecluse_ingest.dart';

/// Tous les formats qu'Écluse sait lire, formats en option compris.
///
/// Depuis P2-780, ceux-ci sont refusés par défaut : un test qui éprouve la
/// lecture d'un `.docx`, d'un `.odt` ou d'un `.xlsx` doit les activer, sinon un « attend un
/// refus » resterait vert sans que le lecteur ait été appelé.
const Set<IngestFormat> tousLesFormats = {
  ...formatsParDefaut,
  ...formatsBureautiques,
  ...formatsTableurs,
  ...formatsPresentations,
};
