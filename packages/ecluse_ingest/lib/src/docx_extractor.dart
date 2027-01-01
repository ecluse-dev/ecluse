import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'docx_xml.dart';
import 'ingest_result.dart';
import 'magic_bytes.dart';
import 'motif_refus.dart';
import 'refus_archive.dart';
import 'xml_guards.dart';
import 'zip_guard.dart';

/// Budget d'octets décompressés, **commun** à toutes les parties non lues
/// d'un `.docx` (P2-741).
///
/// Pourquoi : on ne décompresse ces parties que pour savoir si elles
/// contiennent du texte. Un plafond par partie ne borne rien quand leur
/// nombre est libre : 60 en-têtes de 49 Mio de blancs tiennent dans 3 Mo et
/// gelaient la démo plus de 60 s (mesure P2-730). Au-delà du budget,
/// l'avertissement `ignored_parts` est levé sans lire la suite, par prudence :
/// le corps du document, lui, reste lu.
const int maxSafeIgnoredPartsBytes = 8 * 1024 * 1024;

/// Extrait le texte d'un fichier `.docx` (dézippage + lecture de
/// `word/document.xml`).
///
/// [maxEntryBytes] et [maxIgnoredPartsBytes] sont des paramètres de test
/// (valeurs par défaut = les vraies limites de production) : `ingestDocx`
/// n'est pas exporté publiquement, seul [ingestFile] l'est, donc les exposer
/// ici n'élargit pas l'API du package.
IngestResult ingestDocx(List<int> bytes,
    {int maxEntryBytes = maxSafeZipEntryBytes,
    int maxIgnoredPartsBytes = maxSafeIgnoredPartsBytes}) {
  if (!bytesStartWith(bytes, zipLocalFileSignature)) {
    return const IngestRefused(
      'Le fichier .docx est illisible : signature ZIP absente en tête de '
      'fichier (extension et contenu incohérents), fichier refusé.',
    );
  }

  // `Archive` ne garde que la dernière de deux entrées du même nom : le
  // doublon n'est visible que pendant la lecture du répertoire (P2-743). La
  // casse est ignorée : d'autres lecteurs peuvent tenir ces noms pour égaux.
  var entreesLues = 0;
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes, callback: (entree) {
      if (entree.name.toLowerCase() == 'word/document.xml') entreesLues++;
    });
  } catch (error) {
    return refusArchive('.docx', error);
  }

  // Selon la version du package `archive`, un répertoire central illisible
  // lève une exception (cas ci-dessus) ou produit une archive vide sans
  // erreur. Un .docx sans aucune entrée n'est jamais valide : on le refuse
  // comme corrompu, pour que le motif ne dépende pas de la version de la
  // dépendance.
  if (archive.isEmpty) {
    return const IngestRefused(
      'Archive .docx corrompue ou illisible : aucune entrée lisible.',
    );
  }

  if (entreesLues > 1) {
    return const IngestRefused(
      'Fichier .docx refusé : « word/document.xml » figure plusieurs fois '
      "dans l'archive (contenu ambigu).",
    );
  }

  final documentFile = archive.findFile('word/document.xml');
  if (documentFile == null) {
    return const IngestRefused(
      'Fichier .docx invalide : « word/document.xml » introuvable dans '
      "l'archive.",
    );
  }

  // Garde-fou zip bomb, couche 1 : rejet rapide sur la taille annoncée par
  // l'en-tête ZIP, avant toute décompression — capte la grande majorité
  // des cas (générateurs de zip bomb usuels, fichiers énormes par erreur)
  // sans le moindre coût de décompression.
  if (documentFile.size > maxEntryBytes) {
    return const IngestRefused(
      'Fichier .docx refusé : « word/document.xml » déclare une taille '
      'décompressée excessive (protection zip bomb).',
      code: refusArchiveTropDense,
    );
  }

  // Garde-fou zip bomb, couche 2 : plafond appliqué PENDANT la
  // décompression elle-même, sur les octets réellement produits — au cas
  // où l'en-tête mentirait sur la taille déclarée (couche 1 seule fait
  // confiance à une métadonnée du fichier, jamais garantie honnête).
  final Uint8List content;
  try {
    content = decompressBounded(documentFile, maxEntryBytes);
  } on ZipBombDetected {
    return const IngestRefused(
      'Fichier .docx refusé : « word/document.xml » dépasse la taille '
      'maximale autorisée une fois décompressé (protection zip bomb).',
      code: refusArchiveTropDense,
    );
  } catch (error) {
    return refusArchive('.docx', error, etape: 'word/document.xml');
  }

  if (tropDeBalises(content)) {
    return const IngestRefused(
      'Fichier .docx refusé : « word/document.xml » contient trop de balises '
      '(document trop dense).',
      code: refusArchiveTropDense,
    );
  }

  final String xml;
  try {
    xml = utf8.decode(content);
  } on FormatException {
    return const IngestRefused(
      'Contenu de « word/document.xml » illisible (encodage inattendu).',
    );
  }

  // Extraction avant les contrôles du XML (P2-763) : un texte trop long est
  // refusé au plafond, sans payer leurs parcours complets. Toute autre erreur
  // attend ces contrôles, dont le motif est plus précis.
  String? texte;
  // Suivi des modifications : du texte du fichier est resté de côté (P2-1442).
  var texteEcarte = false;
  try {
    texte = extractDocxPlainText(xml, surTexteEcarte: () => texteEcarte = true);
  } on ListeEncadreeADates {
    return const IngestRefused(
      'Fichier .docx refusé : une liste à dates de naissance est placée dans un '
      'autre tableau (encadré), ses dates ne peuvent pas être lues ligne par '
      'ligne. Sortez la liste de l’encadré, puis déposez à nouveau le fichier.',
    );
  } on ExtractedTextTooLong {
    return const IngestRefused(
      'Fichier .docx refusé : le texte extrait dépasse la longueur maximale '
      'autorisée (document trop dense).',
      code: refusArchiveTropDense,
    );
  } catch (_) {
    texte = null;
  }

  final refusal = namespacePrefixRefusal(
        xml,
        namespace: _wordNamespace,
        expectedPrefix: 'w',
        format: '.docx',
      ) ??
      unsupportedXmlRefusal(xml, format: '.docx');
  // Même code que le XML malformé : pour le journal, le texte n'a pas pu être
  // lu (P2-744).
  if (refusal != null) return IngestRefused(refusal, code: refusXmlMalforme);
  // Balises coupées ou mal emboîtées (P2-670) : sans ce contrôle, un
  // document tronqué était lu en partie, sans signal.
  if (!xmlEquilibre(xml)) {
    return const IngestRefused(_refusMalforme, code: refusXmlMalforme);
  }

  final text = texte;
  if (text == null) {
    return const IngestRefused(_refusMalforme, code: refusXmlMalforme);
  }

  return IngestedText(
    text: text,
    format: IngestFormat.docx,
    warnings: [
      if (text.trim().isEmpty) 'empty',
      if (texteEcarte ||
          _hasContenuAffiche(xml) ||
          _hasIgnoredText(archive, maxIgnoredPartsBytes))
        'ignored_parts',
      if (_hasImage(archive, xml)) 'images_non_traitees',
    ],
  );
}

const String _refusMalforme =
    'Fichier .docx refusé : contenu XML de « word/document.xml » '
    'malformé (entité ou balise illisible).';

const String _wordNamespace =
    'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

/// Image dans le corps : une balise d'image incluse ou liée.
final RegExp _imageTag = RegExp(r'<(?:a:blip|v:imagedata)[\s/>]');

/// `true` si le document porte une image (P2-866). Elle n'est jamais lue ni
/// masquée : on la signale. Le dossier `word/media/` couvre aussi les images
/// des en-têtes et pieds de page ; la balise du corps couvre l'image liée,
/// absente de l'archive.
bool _hasImage(Archive archive, String xml) =>
    archive.files.any(
        (f) => f.name.startsWith('word/media/') && !f.name.endsWith('/')) ||
    _imageTag.hasMatch(xml);

/// Parties du `.docx` que l'extracteur ne lit pas (en-têtes, pieds de page,
/// notes de bas de page et de fin, commentaires, et depuis P2-1316 les données
/// des SmartArt et les graphiques). Signalées quand elles contiennent du texte :
/// leur contenu n'est ni extrait ni masqué.
final RegExp _ignoredPartName = RegExp(
  r'^word/(?:header\d*|footer\d*|footnotes|endnotes|comments'
  r'|diagrams/data\d*|charts/chart(?:Ex)?\d*)\.xml$',
);

/// Balises qui portent du texte dans ces parties : Word, dessin (SmartArt,
/// titres de graphique), valeurs de graphique, ancien et nouveau format.
const _balisesDeTexte = ['w:t', 'a:t', 'c:v', 'cx:v', 'cx:pt'];

/// Contenu affiché par le corps que l'extracteur ne lit pas (P2-1316) : un
/// contenu importé (`altChunk`), dont Word affiche la partie jointe, ou le
/// texte d'une équation (`m:t`).
bool _hasContenuAffiche(String xml) =>
    _importe.hasMatch(xml) || _hasNonEmptyRun(xml, 'm:t');

final RegExp _importe = RegExp(r'<w:altChunk[\s/>]');

/// Un caractère autre qu'un blanc (même jeu que `\s` des expressions
/// régulières de Dart).
final RegExp _nonBlank = RegExp(r'[^\s]');
final RegExp _blank = RegExp(r'\s');

/// `true` si [xml] contient un élément `<[balise] …>texte</[balise]>` (un run
/// `<w:t>` pour Word) dont le texte n'est pas fait que de blancs.
///
/// Balayage linéaire (P2-429). L'ancien motif
/// `<w:t(?:\s[^<>]*)?>[^<]*[^<\s][^<]*</w:t>` revenait en arrière sur
/// chaque caractère d'un `<w:t>` non fermé suivi d'un long texte sans `<` :
/// coût quadratique (1,8 s pour 16 000 caractères, des heures pour une
/// partie de 50 Mio), dans l'isolate unique de la démo. Le balayage garde la
/// même définition : ouverture `<w:t>` ou `<w:t` + blanc + attributs sans
/// `<` ni `>` ; texte jusqu'au premier `<`, qui doit ouvrir `</w:t>`. Il ne
/// saute jamais un `<` : chaque début possible est examiné une fois, et la
/// position du prochain `>` ne recule jamais.
bool _hasNonEmptyRun(String xml, String balise) {
  var i = 0;
  var gt = -1; // premier `>` connu à partir de la position courante
  while (true) {
    final open = xml.indexOf('<$balise', i);
    if (open < 0) return false;
    final after = open + 1 + balise.length;
    if (after >= xml.length) return false;
    final c = xml[after];
    if (c != '>' && !_blank.hasMatch(c)) {
      i = after; // `<w:tab/>`, `<w:tbl>`… : pas un run de texte.
      continue;
    }
    // Mis en cache : sans cela, `<w:t <w:t <w:t … >` relirait la fin du
    // texte à chaque ouverture.
    if (gt < after) gt = xml.indexOf('>', after);
    final close = gt;
    if (close < 0) return false;
    final lt = xml.indexOf('<', after);
    if (lt >= 0 && lt < close) {
      i = lt; // ouverture coupée par un `<` : on repart de lui.
      continue;
    }
    final textEnd = xml.indexOf('<', close + 1);
    if (textEnd < 0) return false;
    if (xml.startsWith('</$balise>', textEnd) &&
        _nonBlank.hasMatch(xml.substring(close + 1, textEnd))) {
      return true;
    }
    i = textEnd;
  }
}

/// `true` si une partie non lue contient du texte, ou n'a pas pu être vérifiée
/// dans le budget commun [maxBytes] (P2-741).
bool _hasIgnoredText(Archive archive, int maxBytes) {
  var reste = maxBytes;
  for (final file in archive.files) {
    if (!_ignoredPartName.hasMatch(file.name)) continue;
    if (file.size > reste) return true; // budget épuisé : non vérifié
    try {
      // Octets réellement produits : la taille déclarée peut mentir.
      final octets = decompressBounded(file, reste);
      reste -= octets.length;
      final partie = utf8.decode(octets, allowMalformed: true);
      if (_balisesDeTexte.any((b) => _hasNonEmptyRun(partie, b))) {
        return true;
      }
    } catch (_) {
      return true; // illisible ou hors budget : par prudence, on signale
    }
  }
  return false;
}
