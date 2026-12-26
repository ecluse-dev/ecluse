import 'docx_extractor.dart';
import 'ingest_result.dart';
import 'motif_refus.dart';
import 'odp_extractor.dart';
import 'ods_extractor.dart';
import 'odt_extractor.dart';
import 'pdf/pdf_guard.dart';
import 'plain_text_extractor.dart';
import 'pptx_extractor.dart';
import 'xlsx_extractor.dart';

/// Formats lus quand l'application ne demande rien : texte et PDF.
const Set<IngestFormat> formatsParDefaut = {
  IngestFormat.txt, IngestFormat.md, //
  IngestFormat.csv, IngestFormat.tsv, IngestFormat.json,
  IngestFormat.html, IngestFormat.xml,
  IngestFormat.pdf,
};

/// Word et LibreOffice Writer : jamais lus sans demande explicite.
///
/// Pourquoi à part : ce sont des archives. Une application qui n'en a pas
/// besoin n'a pas à décompresser un fichier choisi par un tiers (P2-777).
const Set<IngestFormat> formatsBureautiques = {
  IngestFormat.docx,
  IngestFormat.odt,
};

/// Tableurs : jamais lus sans demande explicite (P2-810, P2-816).
///
/// Pourquoi distincts de [formatsBureautiques] : les y ajouter les activerait
/// sans le dire dans toute application qui emploie déjà cet ensemble.
const Set<IngestFormat> formatsTableurs = {
  IngestFormat.xlsx,
  IngestFormat.ods,
};

/// Présentations : jamais lues sans demande explicite (P2-1243). Hors de
/// [formatsBureautiques] pour la même raison que [formatsTableurs].
const Set<IngestFormat> formatsPresentations = {
  IngestFormat.pptx,
  IngestFormat.odp,
};

/// Extensions connues et leur format, dans l'ordre fixe des messages. Liste
/// fermée : une extension citée dans un refus vient d'ici, jamais du nom du
/// fichier (règle de P2-696).
const Map<String, IngestFormat> _formatParExtension = {
  'txt': IngestFormat.txt,
  'md': IngestFormat.md,
  'csv': IngestFormat.csv,
  'tsv': IngestFormat.tsv,
  'json': IngestFormat.json,
  'html': IngestFormat.html,
  'htm': IngestFormat.html,
  'xml': IngestFormat.xml,
  'docx': IngestFormat.docx,
  'odt': IngestFormat.odt,
  'pdf': IngestFormat.pdf,
  'xlsx': IngestFormat.xlsx,
  'ods': IngestFormat.ods,
  'pptx': IngestFormat.pptx,
  'odp': IngestFormat.odp,
};

/// Extensions (sans point, ordre fixe) des [formats] donnés ; `html` rend
/// `html` et `htm`. Sert au sélecteur de fichiers et aux messages.
List<String> extensionsDe(Set<IngestFormat> formats) => [
      for (final MapEntry(key: extension, value: format)
          in _formatParExtension.entries)
        if (formats.contains(format)) extension,
    ];

/// Ingère un fichier déposé par nom [filename] et contenu [bytes].
///
/// [formats] est l'ensemble des formats lus : il **remplace** le défaut
/// ([formatsParDefaut], texte et PDF) et ne s'y ajoute pas. Pour lire aussi
/// Word : `{...formatsParDefaut, IngestFormat.docx}`. Un format connu mais non
/// activé est refusé avant toute lecture de [bytes]. Un ensemble vide refuse
/// tout fichier.
///
/// Ne renvoie jamais un [IngestedText] vide pour un fichier qui n'a pas pu
/// être lu : tout format hors périmètre (dont le PDF image ou numérisé), ou
/// tout contenu incohérent avec l'extension déclarée, produit un
/// [IngestRefused] explicite.
IngestResult ingestFile(
  List<int> bytes, {
  required String filename,
  Set<IngestFormat> formats = formatsParDefaut,
}) {
  try {
    return _ingest(bytes, filename, formats);
  } catch (_) {
    // Filet de sécurité : quoi qu'il arrive dans un extracteur, l'appelant
    // reçoit un refus explicite, jamais une exception ni un texte vide. Le
    // message ne reprend pas l'erreur (elle pourrait citer du contenu).
    return const IngestRefused(
      'Fichier illisible : erreur interne pendant la lecture. Fichier '
      'refusé.',
    );
  }
}

IngestResult _ingest(
    List<int> bytes, String filename, Set<IngestFormat> formats) {
  final extension = _extensionOf(filename);
  if (extension == null) {
    return IngestRefused(
      'Fichier sans extension reconnaissable : formats gérés -> '
      '${_listeLisible(formats)}.',
      code: refusFormatNonTraite,
    );
  }

  final format = _formatParExtension[extension];
  if (format == null) {
    // L'extension vient du nom de fichier, que l'utilisateur choisit et qui
    // peut porter une donnée (P2-696, constat 1 de P2-691) : elle n'est
    // recopiée que si elle figure dans la liste fermée ci-dessous.
    final citee = _extensionsCitables.contains(extension)
        ? 'Format « .$extension »'
        : 'Format de fichier';
    return IngestRefused(
      '$citee non traité (formats gérés : ${_listeLisible(formats)}). Écluse '
      'ne traite ni l\'image, '
      'ni le scan, ni le manuscrit pour le moment.',
      code: refusFormatNonTraite,
    );
  }

  // Avant toute lecture de [bytes] : une archive piégée n'est ni ouverte ni
  // analysée quand son format n'est pas activé (P2-777, § 4). [extension] est
  // ici une clé de la liste fermée.
  if (!formats.contains(format)) {
    return IngestRefused(
      'Format « .$extension » non activé dans cette application : le fichier '
      'n\'a pas été lu. Formats activés : ${_listeLisible(formats)}.',
      code: refusFormatNonActive,
    );
  }

  return switch (format) {
    IngestFormat.docx => ingestDocx(bytes),
    IngestFormat.odt => ingestOdt(bytes),
    IngestFormat.pdf => ingestPdf(bytes),
    IngestFormat.xlsx => ingestXlsx(bytes),
    IngestFormat.ods => ingestOds(bytes),
    IngestFormat.pptx => ingestPptx(bytes),
    IngestFormat.odp => ingestOdp(bytes),
    // Formats texte structurés (P2-67) : lus comme du texte brut, mêmes
    // garde-fous (UTF-8 strict, pas de binaire déguisé, pas de NUL). La structure
    // (en-tête CSV, clés de données, tableaux HTML) est lue par la détection.
    IngestFormat.txt ||
    IngestFormat.md ||
    IngestFormat.csv ||
    IngestFormat.tsv ||
    IngestFormat.json ||
    IngestFormat.html ||
    IngestFormat.xml =>
      ingestPlainText(bytes, format),
  };
}

/// Les [formats] activés, pour un message de refus : « .txt, .md, … ».
String _listeLisible(Set<IngestFormat> formats) => formats.isEmpty
    ? 'aucun'
    : extensionsDe(formats)
        .map((e) => e == 'pdf' ? '.pdf à texte natif' : '.$e')
        .join(', ');

/// Extensions hors périmètre courantes, qu'un motif de refus peut citer sans
/// rien recopier de propre au fichier (P2-696). Toute autre extension donne
/// un message fixe.
const Set<String> _extensionsCitables = {
  'doc', 'xls', 'ppt', 'rtf', 'pages', //
  'png', 'jpg', 'jpeg', 'gif', 'bmp', 'tif', 'tiff', 'webp', 'heic', 'heif',
  'zip', 'eml', 'msg',
};

String? _extensionOf(String filename) {
  final dot = filename.lastIndexOf('.');
  if (dot < 0 || dot == filename.length - 1) return null;
  return filename.substring(dot + 1).toLowerCase();
}
