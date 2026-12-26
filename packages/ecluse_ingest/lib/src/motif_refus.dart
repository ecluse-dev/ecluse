import 'ingest_result.dart';
import 'pdf/pdf_guard.dart';

/// Code stable d'un refus pour format non traité (extension absente ou hors
/// de la liste gérée). Même famille que les codes `pdfRefusal*`.
const String refusFormatNonTraite = 'format_non_traite';

/// Code stable d'un refus pour format connu mais non activé par l'application
/// (P2-780). Distinct de [refusFormatNonTraite] : l'application sait ainsi
/// qu'elle peut l'activer. Le journal d'audit, lui, garde un seul motif.
const String refusFormatNonActive = 'format_non_active';

/// Code stable d'un refus d'archive `.docx`, `.odt` ou `.xlsx` dont l'entrée lue est
/// trop volumineuse une fois décompressée (taille déclarée ou octets réels
/// au-dessus du plafond : protection contre l'archive trop dense).
const String refusArchiveTropDense = 'archive_trop_dense';

/// Code stable d'un refus pour XML de `.docx`, `.odt` ou `.xlsx` tronqué, mal
/// emboîté ou incohérent : le texte ne peut pas être lu en entier.
const String refusXmlMalforme = 'xml_malforme';

/// Code stable d'un refus de tableur dont une formule n'a pas de valeur
/// enregistrée : l'utilisateur voit un résultat que le fichier ne contient pas
/// (P2-810, choix D5 de la spec P2-809).
const String refusValeurFormuleAbsente = 'valeur_formule_absente';

/// Code stable du refus d'une présentation où aucun texte n'est lu alors
/// qu'elle porte des images, des graphiques ou des objets (P2-1243). Distinct du
/// `sans_texte` du PDF, que le journal traduit en `pdf_image` : ici il reste
/// `other`, faute de motif exact dans la liste fermée.
const String refusPresentationSansTexte = 'sans_texte_presentation';

/// Motif **fermé** d'un refus d'ingestion, pour le journal d'audit (P2-685).
///
/// Pourquoi une liste fermée de valeurs plus `other` : le message
/// [IngestRefused.reason] est un texte libre qui peut citer le fichier ; le
/// journal n'accepte que des codes. La fonction ne lit que le [IngestRefused.code]
/// (jamais le message, le nom ni le contenu). Un refus sans code reconnu reste
/// `other` : mieux vaut un motif large qu'un motif deviné.
///
/// Valeurs rendues : `pdf_image`, `encrypted`, `unsupported_format`,
/// `too_large`, `unreadable`, `other`. `too_large` couvre aussi le plafond de
/// pages d'un PDF et l'archive trop dense (P2-693) ; `unreadable` couvre le
/// texte illisible d'un PDF et le XML malformé d'un document (P2-693).
String motifRefusIngestion(IngestRefused refus) => switch (refus.code) {
      pdfRefusalNoText ||
      pdfRefusalPartial ||
      pdfRefusalOcrLayer =>
        'pdf_image',
      pdfRefusalEncrypted => 'encrypted',
      pdfRefusalTooLarge ||
      pdfRefusalTooManyPages ||
      refusArchiveTropDense =>
        'too_large',
      pdfRefusalUnreadableText ||
      refusXmlMalforme ||
      refusValeurFormuleAbsente =>
        'unreadable',
      refusFormatNonTraite || refusFormatNonActive => 'unsupported_format',
      _ => 'other',
    };
